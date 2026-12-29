"""invoice-api - corrected version for lab ccnacbr-lab-01-07 (compare with ../app.py)."""
import csv
import io
import os
import sqlite3

from flask import Flask, abort, jsonify, request

app = Flask(__name__)
DB = os.environ.get("INVOICE_DB", "/data/invoices.db")


def current_user() -> str:
    # Identity comes from the authenticating reverse proxy, which strips any client-sent copy of this header.
    user = request.environ.get("HTTP_X_AUTHENTICATED_USER")
    if not user:
        abort(401)
    return user


@app.get("/invoice/<int:invoice_id>")
def get_invoice(invoice_id: int):
    user = current_user()
    con = sqlite3.connect(DB)
    row = con.execute("SELECT id, owner, amount FROM invoices WHERE id = ? AND owner = ?",
                      (invoice_id, user)).fetchone()
    con.close()
    return jsonify({"id": row[0], "owner": row[1], "amount": row[2]}) if row else ("not found", 404)


@app.get("/search")
def search():
    user = current_user()
    term = request.args.get("q", "")
    con = sqlite3.connect(DB)
    rows = con.execute("SELECT id, owner FROM invoices WHERE owner = ? AND owner LIKE ?",
                       (user, f"%{term}%")).fetchall()
    con.close()
    return jsonify(rows)


@app.get("/export")
def export():
    user = current_user()
    if request.args.get("fmt", "csv") != "csv":
        abort(400)
    con = sqlite3.connect(DB)
    rows = con.execute("SELECT id, owner, amount FROM invoices WHERE owner = ?", (user,)).fetchall()
    con.close()
    buf = io.StringIO()
    csv.writer(buf).writerows(rows)
    return buf.getvalue(), 200, {"Content-Type": "text/csv"}


if __name__ == "__main__":
    app.run(host=os.environ.get("BIND", "127.0.0.1"), port=8080)
