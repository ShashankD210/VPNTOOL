import os
import sqlite3
import secrets
from datetime import datetime
from flask import Flask, request, render_template, redirect, url_for, flash, session, g, abort
from werkzeug.security import generate_password_hash, check_password_hash

app = Flask(__name__)
app.secret_key = os.environ.get("SECRET_KEY", secrets.token_hex(32))

DB_PATH = os.environ.get("DB_PATH", "/data/submissions.db")
ADMIN_USERNAME = os.environ.get("ADMIN_USERNAME", "admin")
# Set ADMIN_PASSWORD_HASH via env, or fall back to a default (CHANGE THIS)
ADMIN_PASSWORD_HASH = os.environ.get(
    "ADMIN_PASSWORD_HASH",
    generate_password_hash("changeme")
)

STATES = [
    "New", "Triaging", "Needs Info", "Accepted", "Duplicate",
    "Informative", "Not Applicable", "Fix In Progress", "Resolved",
    "Paid", "Closed",
]

SEVERITIES = ["Unassessed", "Critical", "High", "Medium", "Low", "Informational"]

PROGRAM_TYPES = ["VDP", "BBP"]


def get_db():
    if "db" not in g:
        g.db = sqlite3.connect(DB_PATH)
        g.db.row_factory = sqlite3.Row
    return g.db


@app.teardown_appcontext
def close_db(exception=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()


def init_db():
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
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
    return "SEC-" + datetime.utcnow().strftime("%Y%m%d") + "-" + secrets.token_hex(3).upper()


def login_required(f):
    def wrapper(*args, **kwargs):
        if not session.get("logged_in"):
            return redirect(url_for("login"))
        return f(*args, **kwargs)
    wrapper.__name__ = f.__name__
    return wrapper


# ---------- Public routes ----------

@app.route("/", methods=["GET"])
def index():
    return render_template("submit.html", program_types=PROGRAM_TYPES)


@app.route("/submit", methods=["POST"])
def submit():
    db = get_db()
    ticket_ref = generate_ticket_ref()
    now = datetime.utcnow().isoformat()

    db.execute(
        """INSERT INTO submissions
           (ticket_ref, program_type, researcher_name, researcher_email,
            title, asset, description, steps_to_reproduce, impact,
            created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            ticket_ref,
            request.form.get("program_type", "VDP"),
            request.form.get("researcher_name", "").strip(),
            request.form.get("researcher_email", "").strip(),
            request.form.get("title", "").strip(),
            request.form.get("asset", "").strip(),
            request.form.get("description", "").strip(),
            request.form.get("steps_to_reproduce", "").strip(),
            request.form.get("impact", "").strip(),
            now, now,
        ),
    )
    db.commit()
    return render_template("submitted.html", ticket_ref=ticket_ref)


# ---------- Admin auth ----------

@app.route("/admin/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        username = request.form.get("username", "")
        password = request.form.get("password", "")
        if username == ADMIN_USERNAME and check_password_hash(ADMIN_PASSWORD_HASH, password):
            session["logged_in"] = True
            return redirect(url_for("dashboard"))
        flash("Invalid credentials")
    return render_template("login.html")


@app.route("/admin/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


# ---------- Admin dashboard ----------

@app.route("/admin")
@login_required
def dashboard():
    db = get_db()
    state_filter = request.args.get("state", "")
    program_filter = request.args.get("program", "")

    query = "SELECT * FROM submissions WHERE 1=1"
    params = []
    if state_filter:
        query += " AND state = ?"
        params.append(state_filter)
    if program_filter:
        query += " AND program_type = ?"
        params.append(program_filter)
    query += " ORDER BY created_at DESC"

    submissions = db.execute(query, params).fetchall()

    counts = {}
    for s in STATES:
        counts[s] = db.execute(
            "SELECT COUNT(*) FROM submissions WHERE state = ?", (s,)
        ).fetchone()[0]

    return render_template(
        "dashboard.html",
        submissions=submissions,
        counts=counts,
        states=STATES,
        program_types=PROGRAM_TYPES,
        state_filter=state_filter,
        program_filter=program_filter,
    )


@app.route("/admin/submission/<int:sub_id>", methods=["GET", "POST"])
@login_required
def submission_detail(sub_id):
    db = get_db()

    if request.method == "POST":
        state = request.form.get("state")
        severity = request.form.get("severity")
        cvss_vector = request.form.get("cvss_vector", "")
        reward_amount = request.form.get("reward_amount", "")
        note = request.form.get("note", "").strip()
        now = datetime.utcnow().isoformat()

        db.execute(
            """UPDATE submissions
               SET state = ?, severity = ?, cvss_vector = ?,
                   reward_amount = ?, updated_at = ?
               WHERE id = ?""",
            (state, severity, cvss_vector, reward_amount, now, sub_id),
        )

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
        "detail.html",
        s=submission,
        activity=activity,
        states=STATES,
        severities=SEVERITIES,
    )


if __name__ == "__main__":
    init_db()
    app.run(host="0.0.0.0", port=5000)
else:
    init_db()
