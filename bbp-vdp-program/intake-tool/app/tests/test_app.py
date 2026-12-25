import os
import re
import tempfile
import sys

_TEST_DIR = tempfile.mkdtemp(prefix="intake-tests-")
sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))
os.environ.setdefault("SECRET_KEY", "test-only-secret-key-not-for-production")
os.environ.setdefault("ADMIN_USERNAME", "test-admin")
os.environ.setdefault("ADMIN_PASSWORD_HASH", "scrypt:32768:8:1$test$invalid")
os.environ["DB_PATH"] = os.path.join(_TEST_DIR, "test.sqlite")
os.environ["SESSION_COOKIE_SECURE"] = "false"
os.environ["RATELIMIT_STORAGE_URI"] = "memory://"

from werkzeug.security import generate_password_hash
import app as intake


intake.ADMIN_PASSWORD_HASH = generate_password_hash("test-password")
intake.app.config.update(TESTING=True, WTF_CSRF_ENABLED=True)


def csrf_token(client, path="/"):
    response = client.get(path)
    assert response.status_code == 200
    match = re.search(rb'name="csrf_token" value="([^"]+)"', response.data)
    assert match, f"CSRF token missing from {path}"
    return match.group(1).decode()


def test_admin_routes_require_login():
    client = intake.app.test_client()
    response = client.get("/admin")
    assert response.status_code == 302
    assert "/admin/login" in response.headers["Location"]


def test_login_rejects_missing_csrf():
    client = intake.app.test_client()
    response = client.post("/admin/login", data={"username": "test-admin", "password": "test-password"})
    assert response.status_code == 400


def test_login_and_logout_require_csrf_and_set_secure_cookie():
    client = intake.app.test_client()
    token = csrf_token(client, "/admin/login")
    response = client.post(
        "/admin/login",
        data={"csrf_token": token, "username": "test-admin", "password": "test-password"},
    )
    assert response.status_code == 302
    cookie = response.headers.get("Set-Cookie", "")
    assert "HttpOnly" in cookie
    assert "SameSite=Lax" in cookie

    token = csrf_token(client, "/admin")
    response = client.post("/admin/logout", data={"csrf_token": token})
    assert response.status_code == 302


def test_submission_requires_csrf_and_stores_report():
    client = intake.app.test_client()
    payload = {
        "program_type": "VDP",
        "researcher_email": "researcher@example.test",
        "title": "Test report",
        "asset": "https://example.test",
        "description": "Description",
        "steps_to_reproduce": "Steps",
        "impact": "Impact",
    }
    rejected = client.post("/submit", data=payload)
    assert rejected.status_code == 400

    payload["csrf_token"] = csrf_token(client, "/")
    accepted = client.post("/submit", data=payload)
    assert accepted.status_code == 200
    assert b"SEC-" in accepted.data


def test_security_headers_are_present():
    client = intake.app.test_client()
    response = client.get("/")
    assert response.headers["X-Content-Type-Options"] == "nosniff"
    assert response.headers["X-Frame-Options"] == "DENY"
    assert "frame-ancestors 'none'" in response.headers["Content-Security-Policy"]


def test_health_endpoint_is_live():
    response = intake.app.test_client().get("/healthz")
    assert response.status_code == 200
    assert response.json == {"status": "ok"}


def test_submission_rejects_invalid_program_and_oversized_fields():
    client = intake.app.test_client()
    token = csrf_token(client, "/")
    payload = {
        "csrf_token": token,
        "program_type": "INVALID",
        "researcher_email": "researcher@example.test",
        "title": "Test report",
        "asset": "https://example.test",
        "description": "Description",
        "steps_to_reproduce": "Steps",
        "impact": "Impact",
    }
    assert client.post("/submit", data=payload).status_code == 400

    payload["program_type"] = "VDP"
    payload["title"] = "x" * 201
    payload["csrf_token"] = csrf_token(client, "/")
    assert client.post("/submit", data=payload).status_code == 400


def test_oidc_callback_denies_non_admin_group(monkeypatch):
    from types import SimpleNamespace

    class FakeOIDC:
        @staticmethod
        def authorize_access_token():
            return {"userinfo": {"sub": "user-123", "groups": ["researchers"]}}

    monkeypatch.setattr(intake, "OIDC_ENABLED", True)
    monkeypatch.setattr(intake, "OIDC_ADMIN_GROUP", "security-admins")
    monkeypatch.setattr(intake, "oauth", SimpleNamespace(oidc=FakeOIDC()))
    response = intake.app.test_client().get("/admin/oidc/callback")
    assert response.status_code == 403


def test_oidc_callback_accepts_admin_group(monkeypatch):
    from types import SimpleNamespace

    class FakeOIDC:
        @staticmethod
        def authorize_access_token():
            return {"userinfo": {"sub": "admin-123", "groups": ["security-admins"]}}

    monkeypatch.setattr(intake, "OIDC_ENABLED", True)
    monkeypatch.setattr(intake, "OIDC_ADMIN_GROUP", "security-admins")
    monkeypatch.setattr(intake, "oauth", SimpleNamespace(oidc=FakeOIDC()))
    client = intake.app.test_client()
    response = client.get("/admin/oidc/callback")
    assert response.status_code == 302
    with client.session_transaction() as session:
        assert session["logged_in"] is True
        assert session["admin_sub"] == "admin-123"
