import os
import secrets
import sqlite3
from datetime import datetime, timedelta, timezone
from functools import wraps

from flask import Flask, request, render_template, redirect, url_for, flash, session, g, abort
from flask_wtf.csrf import CSRFProtect
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address
from authlib.integrations.flask_client import OAuth
from werkzeug.middleware.proxy_fix import ProxyFix
from werkzeug.security import generate_password_hash, check_password_hash

app = Flask(__name__)
secret_key = os.environ.get("SECRET_KEY")
if not secret_key:
    raise RuntimeError("SECRET_KEY must be set; generate one with: python -c 'import secrets; print(secrets.token_hex(32))'")

app.config.update(
    SECRET_KEY=secret_key,
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SECURE=os.environ.get("SESSION_COOKIE_SECURE", "true").lower() == "true",
    SESSION_COOKIE_SAMESITE="Lax",
    PERMANENT_SESSION_LIFETIME=timedelta(minutes=30),
    MAX_CONTENT_LENGTH=1 * 1024 * 1024,
    WTF_CSRF_TIME_LIMIT=3600,
)

# The app is deployed behind exactly one Caddy reverse proxy on a private
# Compose network. Do not expose the Flask/Gunicorn port to the public internet.
app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1, x_proto=1, x_host=1)
CSRFProtect(app)

limiter = Limiter(
    get_remote_address,
    app=app,
    default_limits=["200 per day", "50 per hour"],
    storage_uri=os.environ.get("RATELIMIT_STORAGE_URI", "memory://"),
)

DB_PATH = os.environ.get("DB_PATH", "/data/submissions.db")
ADMIN_USERNAME = os.environ.get("ADMIN_USERNAME", "admin")
ADMIN_PASSWORD_HASH = os.environ.get("ADMIN_PASSWORD_HASH")
OIDC_ENABLED = os.environ.get("OIDC_ENABLED", "false").lower() == "true"
OIDC_ADMIN_GROUP = os.environ.get("OIDC_ADMIN_GROUP", "")
oauth = OAuth(app)
if OIDC_ENABLED:
    issuer = os.environ.get("OIDC_ISSUER_URL", "").rstrip("/")
    client_id = os.environ.get("OIDC_CLIENT_ID")
    client_secret = os.environ.get("OIDC_CLIENT_SECRET")
    if not all((issuer, client_id, client_secret, OIDC_ADMIN_GROUP)):
        raise RuntimeError("OIDC_ENABLED requires OIDC_ISSUER_URL, OIDC_CLIENT_ID, OIDC_CLIENT_SECRET, and OIDC_ADMIN_GROUP")
    oauth.register(
        name="oidc",
        server_metadata_url=f"{issuer}/.well-known/openid-configuration",
        client_id=client_id,
        client_secret=client_secret,
        client_kwargs={"scope": "openid profile email"},
    )
elif not ADMIN_PASSWORD_HASH:
    raise RuntimeError("ADMIN_PASSWORD_HASH must be set when OIDC_ENABLED is false")

STATES = [
    "New", "Triaging", "Needs Info", "Accepted", "Duplicate",
    "Informative", "Not Applicable", "Fix In Progress", "Resolved",
    "Paid", "Closed",
]
SEVERITIES = ["Unassessed", "Critical", "High", "Medium", "Low", "Informational"]
PROGRAM_TYPES = ["VDP", "BBP"]


def get_db():
    if "db" not in g:
        g.db = sqlite3.connect(DB_PATH, timeout=10)
        g.db.row_factory = sqlite3.Row
        g.db.execute("PRAGMA foreign_keys = ON")
        g.db.execute("PRAGMA busy_timeout = 10000")
    return g.db


@app.teardown_appcontext
def close_db(exception=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()


def init_db():
    db_dir = os.path.dirname(DB_PATH)
    if db_dir:
        os.makedirs(db_dir, exist_ok=True)
    conn = sqlite3.connect(DB_PATH, timeout=10)
    conn.execute("PRAGMA journal_mode = WAL")
    conn.execute("PRAGMA foreign_keys = ON")
    conn.execute("""
        CREATE TABLE IF NOT EXISTS submissions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            ticket_ref TEXT UNIQUE,
            program_type TEXT,
            researcher_name TEXT,
            researcher_email TEXT,
            title TEXT,
            asset TEXT,
            description TEXT,
            steps_to_reproduce TEXT,
            impact TEXT,
            cvss_vector TEXT,
            severity TEXT DEFAULT 'Unassessed',
            state TEXT DEFAULT 'New',
            reward_amount TEXT,
            internal_notes TEXT,
            created_at TEXT,
            updated_at TEXT
        )
    """)
    conn.execute("""
        CREATE TABLE IF NOT EXISTS activity_log (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            submission_id INTEGER,
            note TEXT,
            created_at TEXT,
            FOREIGN KEY (submission_id) REFERENCES submissions (id)
        )
    """)
    conn.commit()
    conn.close()


def generate_ticket_ref():
    return "SEC-" + datetime.now(timezone.utc).strftime("%Y%m%d") + "-" + secrets.token_hex(3).upper()


def login_required(f):
    @wraps(f)
    def wrapper(*args, **kwargs):
        if not session.get("logged_in"):
            return redirect(url_for("login"))
        return f(*args, **kwargs)
    return wrapper


@app.after_request
def add_security_headers(response):
    response.headers.setdefault("X-Content-Type-Options", "nosniff")
    response.headers.setdefault("X-Frame-Options", "DENY")
    response.headers.setdefault("Referrer-Policy", "strict-origin-when-cross-origin")
    response.headers.setdefault("Permissions-Policy", "camera=(), microphone=(), geolocation=()")
    response.headers.setdefault("Content-Security-Policy", "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'")
    response.headers.setdefault("Cache-Control", "no-store")
    return response


@app.route("/healthz", methods=["GET"])
def healthz():
    # Liveness only; readiness depends on Redis and SQLite and is monitored
    # through container health and application logs.
    return {"status": "ok"}


@app.route("/", methods=["GET"])
def index():
    return render_template("submit.html", program_types=PROGRAM_TYPES)


@app.route("/submit", methods=["POST"])
@limiter.limit("10 per hour")
def submit():
    required = ("researcher_email", "title", "asset", "description", "steps_to_reproduce", "impact")
    values = {key: request.form.get(key, "").strip() for key in required}
    if any(not values[key] for key in required):
        abort(400, description="Please complete all required report fields.")
    limits = {
        "researcher_email": 254, "title": 200, "asset": 500,
        "description": 20000, "steps_to_reproduce": 20000, "impact": 10000,
    }
    if any(len(values[key]) > limit for key, limit in limits.items()):
        abort(400, description="One or more fields exceed the allowed length.")
    program_type = request.form.get("program_type", "VDP")
    if program_type not in PROGRAM_TYPES:
        abort(400, description="Invalid program type.")

    db = get_db()
    ticket_ref = generate_ticket_ref()
    now = datetime.now(timezone.utc).isoformat()
    db.execute(
        """INSERT INTO submissions
           (ticket_ref, program_type, researcher_name, researcher_email,
            title, asset, description, steps_to_reproduce, impact,
            created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            ticket_ref, program_type,
            request.form.get("researcher_name", "").strip()[:200],
            values["researcher_email"], values["title"], values["asset"],
            values["description"], values["steps_to_reproduce"], values["impact"],
            now, now,
        ),
    )
    db.commit()
    return render_template("submitted.html", ticket_ref=ticket_ref)


@app.route("/admin/login", methods=["GET", "POST"])
@limiter.limit("5 per minute", methods=["POST"])
def login():
    if OIDC_ENABLED:
        if request.method != "GET":
            abort(405)
        callback_url = url_for("oidc_callback", _external=True)
        return oauth.oidc.authorize_redirect(callback_url)

    if request.method == "POST":
        username = request.form.get("username", "")
        password = request.form.get("password", "")
        if username == ADMIN_USERNAME and check_password_hash(ADMIN_PASSWORD_HASH, password):
            session.clear()
            session["logged_in"] = True
            session.permanent = True
            return redirect(url_for("dashboard"))
        flash("Invalid credentials")
    return render_template("login.html")


@app.route("/admin/oidc/callback", methods=["GET"])
def oidc_callback():
    if not OIDC_ENABLED:
        abort(404)
    token = oauth.oidc.authorize_access_token()
    userinfo = token.get("userinfo") or oauth.oidc.userinfo()
    groups = userinfo.get("groups", [])
    if isinstance(groups, str):
        groups = [groups]
    if not userinfo.get("sub") or OIDC_ADMIN_GROUP not in groups:
        abort(403, description="Your identity is not authorized for administrator access.")
    session.clear()
    session["logged_in"] = True
    session["admin_sub"] = userinfo["sub"]
    session.permanent = True
    return redirect(url_for("dashboard"))


@app.route("/admin/logout", methods=["POST"])
@login_required
def logout():
    session.clear()
    return redirect(url_for("login"))


@app.route("/admin")
@login_required
def dashboard():
    db = get_db()
    state_filter = request.args.get("state", "")
    program_filter = request.args.get("program", "")
    query = "SELECT * FROM submissions WHERE 1=1"
    params = []
    if state_filter in STATES:
        query += " AND state = ?"
        params.append(state_filter)
    if program_filter in PROGRAM_TYPES:
        query += " AND program_type = ?"
        params.append(program_filter)
    query += " ORDER BY created_at DESC"
    submissions = db.execute(query, params).fetchall()

    counts = {
        state: db.execute(
            "SELECT COUNT(*) FROM submissions WHERE state = ?", (state,)
        ).fetchone()[0]
        for state in STATES
    }
    return render_template(
        "dashboard.html", submissions=submissions, counts=counts, states=STATES,
        program_types=PROGRAM_TYPES, state_filter=state_filter, program_filter=program_filter,
    )


@app.route("/admin/submission/<int:sub_id>", methods=["GET", "POST"])
@login_required
def submission_detail(sub_id):
    db = get_db()
    if request.method == "POST":
        state = request.form.get("state", "")
        severity = request.form.get("severity", "")
        if state not in STATES or severity not in SEVERITIES:
            abort(400, description="Invalid triage state or severity.")
        cvss_vector = request.form.get("cvss_vector", "").strip()[:200]
        reward_amount = request.form.get("reward_amount", "").strip()[:100]
        note = request.form.get("note", "").strip()[:5000]
        now = datetime.now(timezone.utc).isoformat()

        result = db.execute(
            """UPDATE submissions
               SET state = ?, severity = ?, cvss_vector = ?,
                   reward_amount = ?, updated_at = ?
               WHERE id = ?""",
            (state, severity, cvss_vector, reward_amount, now, sub_id),
        )
        if result.rowcount == 0:
            abort(404)
        if note:
            db.execute(
                "INSERT INTO activity_log (submission_id, note, created_at) VALUES (?, ?, ?)",
                (sub_id, note, now),
            )
        db.commit()
        flash("Updated")
        return redirect(url_for("submission_detail", sub_id=sub_id))

    submission = db.execute(
        "SELECT * FROM submissions WHERE id = ?", (sub_id,)
    ).fetchone()
    if submission is None:
        abort(404)
    activity = db.execute(
        "SELECT * FROM activity_log WHERE submission_id = ? ORDER BY created_at DESC",
        (sub_id,),
    ).fetchall()
    return render_template(
        "detail.html", s=submission, activity=activity, states=STATES, severities=SEVERITIES,
    )


init_db()
