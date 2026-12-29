"""invoice-api - deliberately vulnerable training service for lab ccnacbr-lab-01-07.

Run only inside the lab container on an isolated network. Flaws are intentional and listed in the lab
README (answer key). `# noqa` comments silence this repository's linter only; SAST tools still see them.
"""
import os
import sqlite3
import subprocess

from flask import Flask, jsonify, request

app = Flask(__name__)
DB = os.environ.get("INVOICE_DB", "/data/invoices.db")


def current_user() -> str:
    # Trusts a client-supplied header as identity (spoofing).
    return request.headers.get("X-User", "anonymous")


@app.get("/invoice/<int:invoice_id>")
def get_invoice(invoice_id: int):
    # No ownership check: any user can read any invoice (insecure direct object reference).
    con = sqlite3.connect(DB)
    row = con.execute("SELECT id, owner, amount FROM invoices WHERE id = ?", (invoice_id,)).fetchone()
    con.close()
    return jsonify({"id": row[0], "owner": row[1], "amount": row[2]}) if row else ("not found", 404)


@app.get("/search")
def search():
    # SQL built with string formatting (injection).
    term = request.args.get("q", "")
    con = sqlite3.connect(DB)
    rows = con.execute(f"SELECT id, owner FROM invoices WHERE owner LIKE '%{term}%'").fetchall()  # noqa: S608
    con.close()
    return jsonify(rows)


@app.get("/export")
def export():
    # User input reaches a shell (command injection).
    fmt = request.args.get("fmt", "csv")
    out = subprocess.run(f"sqlite3 -{fmt} {DB} 'SELECT * FROM invoices'", shell=True,  # noqa: S602, S608
                         capture_output=True, text=True)
    return out.stdout, 200, {"X-Exported-By": current_user()}


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080, debug=True)  # noqa: S104, S201
