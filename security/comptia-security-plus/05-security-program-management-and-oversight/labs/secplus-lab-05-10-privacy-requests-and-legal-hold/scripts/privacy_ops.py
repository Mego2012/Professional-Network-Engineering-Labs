#!/usr/bin/env python3
"""Privacy operations on a synthetic customer database (SQLite): data subject requests, consent,
processing restriction, retention purge and legal holds, with an audit log.

Usage (DB defaults to ./customers.db):
    privacy_ops.py init [--seed 7]
    privacy_ops.py access CUST_ID                       # right of access: JSON export
    privacy_ops.py correct CUST_ID FIELD VALUE           # data correction (email, phone, address, name)
    privacy_ops.py erase CUST_ID                         # right to be forgotten, honouring retention + holds
    privacy_ops.py restrict CUST_ID | unrestrict CUST_ID # processing restriction
    privacy_ops.py object CUST_ID                        # processing prevention (objection to marketing/profiling)
    privacy_ops.py consent CUST_ID in|out                # marketing opt-in / opt-out
    privacy_ops.py campaign                              # recipients a processor may receive
    privacy_ops.py score                                 # profiling job (credit scoring) that must skip restricted
    privacy_ops.py hold add MATTER --customer ID | hold release MATTER
    privacy_ops.py purge --today YYYY-MM-DD [--apply] [--retention data/retention.json]
    privacy_ops.py log
Standard library only. All data is synthetic.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import random
import sqlite3
import sys
from pathlib import Path

SCHEMA = """
CREATE TABLE customers (id TEXT PRIMARY KEY, name TEXT, email TEXT, phone TEXT, address TEXT,
    created TEXT, marketing_consent INTEGER, objected INTEGER DEFAULT 0, restricted INTEGER DEFAULT 0,
    erased INTEGER DEFAULT 0);
CREATE TABLE orders (id INTEGER PRIMARY KEY, customer_id TEXT, placed TEXT, amount REAL);
CREATE TABLE invoices (id INTEGER PRIMARY KEY, customer_id TEXT, issued TEXT, amount REAL, billing_name TEXT);
CREATE TABLE delivery_photos (id INTEGER PRIMARY KEY, customer_id TEXT, taken TEXT, path TEXT);
CREATE TABLE legal_holds (matter TEXT, customer_id TEXT, created TEXT, released TEXT);
CREATE TABLE audit_log (ts TEXT, action TEXT, customer_id TEXT, detail TEXT);
"""
FIRST = ["Alex", "Sam", "Noor", "Kim", "Lena", "Omar", "Iris", "Ravi", "Mia", "Yusuf", "Ana", "Theo"]
LAST = ["Stone", "Hale", "Park", "Silva", "Reyes", "Kaur", "Moreau", "Novak", "Ito", "Brandt"]


def log(db: sqlite3.Connection, action: str, cid: str, detail: str) -> None:
    db.execute("INSERT INTO audit_log VALUES (?,?,?,?)",
               (dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"), action, cid, detail))
    db.commit()


def active_hold(db: sqlite3.Connection, cid: str) -> str | None:
    row = db.execute("SELECT matter FROM legal_holds WHERE customer_id=? AND released IS NULL", (cid,)).fetchone()
    return row[0] if row else None


def cmd_init(db: sqlite3.Connection, a: argparse.Namespace) -> None:
    db.executescript(SCHEMA)
    rng = random.Random(a.seed)  # noqa: S311 — synthetic test data, not cryptography
    for i in range(1, 31):
        cid = f"C{i:03d}"
        first, last = rng.choice(FIRST), rng.choice(LAST)
        created = dt.date(2017 + rng.randint(0, 9), rng.randint(1, 12), rng.randint(1, 28))
        db.execute("INSERT INTO customers (id,name,email,phone,address,created,marketing_consent) VALUES (?,?,?,?,?,?,?)",
                   (cid, f"{first} {last}", f"{first.lower()}.{last.lower()}{i}@example.com",
                    f"+00 5550 {i:04d}", f"{i} Example Street, Exampletown", created.isoformat(),
                    1 if rng.random() < 0.5 else 0))
        for _ in range(rng.randint(1, 4)):
            d = created + dt.timedelta(days=rng.randint(0, (dt.date(2026, 12, 1) - created).days))
            amt = round(rng.uniform(20, 900), 2)
            cur = db.execute("INSERT INTO orders (customer_id,placed,amount) VALUES (?,?,?)", (cid, d.isoformat(), amt))
            db.execute("INSERT INTO invoices (customer_id,issued,amount,billing_name) VALUES (?,?,?,?)",
                       (cid, d.isoformat(), amt, f"{first} {last}"))
            db.execute("INSERT INTO delivery_photos (customer_id,taken,path) VALUES (?,?,?)",
                       (cid, d.isoformat(), f"photos/{cur.lastrowid}.jpg"))
    db.commit()
    log(db, "init", "-", f"seed {a.seed}")
    print("initialised 30 synthetic customers")


def cmd_access(db: sqlite3.Connection, a: argparse.Namespace) -> None:
    db.row_factory = sqlite3.Row
    out = {"customer": dict(db.execute("SELECT * FROM customers WHERE id=?", (a.cid,)).fetchone() or {})}
    for t in ("orders", "invoices", "delivery_photos"):
        out[t] = [dict(r) for r in db.execute(f"SELECT * FROM {t} WHERE customer_id=?", (a.cid,))]  # noqa: S608
    db.row_factory = None
    print(json.dumps(out, indent=2))
    log(db, "access", a.cid, "export produced")


def cmd_correct(db: sqlite3.Connection, a: argparse.Namespace) -> None:
    if a.field not in {"name", "email", "phone", "address"}:
        sys.exit("field must be one of name, email, phone, address")
    db.execute(f"UPDATE customers SET {a.field}=? WHERE id=?", (a.value, a.cid))  # noqa: S608 — field allow-listed
    log(db, "correct", a.cid, f"{a.field} updated")
    print(f"{a.cid}: {a.field} corrected; notify processors holding a copy")


def cmd_erase(db: sqlite3.Connection, a: argparse.Namespace, keep_years: int) -> None:
    matter = active_hold(db, a.cid)
    if matter:
        log(db, "erase-refused", a.cid, f"legal hold {matter}")
        print(f"{a.cid}: erasure REFUSED — legal hold '{matter}'. Restrict processing and inform the requester.")
        return
    limit = (a.as_of - dt.timedelta(days=365 * keep_years)).isoformat()
    kept = db.execute("SELECT COUNT(*) FROM invoices WHERE customer_id=? AND issued>=?", (a.cid, limit)).fetchone()[0]
    db.execute("DELETE FROM delivery_photos WHERE customer_id=?", (a.cid,))
    db.execute("DELETE FROM orders WHERE customer_id=?", (a.cid,))
    db.execute("DELETE FROM invoices WHERE customer_id=? AND issued<?", (a.cid, limit))
    db.execute("UPDATE customers SET name='[erased]', email=NULL, phone=NULL, address=NULL, marketing_consent=0, "
               "erased=1, restricted=? WHERE id=?", (1 if kept else 0, a.cid))
    log(db, "erase", a.cid, f"personal data erased; {kept} invoice(s) retained for legal retention")
    print(f"{a.cid}: erased; {kept} invoice(s) kept under the {keep_years}-year retention requirement and restricted")


def cmd_flag(db: sqlite3.Connection, cid: str, column: str, value: int, action: str) -> None:
    db.execute(f"UPDATE customers SET {column}=? WHERE id=?", (value, cid))  # noqa: S608 — internal constant
    log(db, action, cid, f"{column}={value}")
    print(f"{cid}: {column} set to {value}")


def cmd_campaign(db: sqlite3.Connection, _a: argparse.Namespace) -> None:
    rows = db.execute("SELECT id, email FROM customers WHERE marketing_consent=1 AND objected=0 AND restricted=0 "
                      "AND erased=0 ORDER BY id").fetchall()
    for cid, email in rows:
        print(f"{cid},{email}")
    print(f"# {len(rows)} recipient(s) may be shared with the mailing processor")


def cmd_score(db: sqlite3.Connection, _a: argparse.Namespace) -> None:
    rows = db.execute("SELECT c.id, COUNT(o.id), COALESCE(SUM(o.amount),0) FROM customers c LEFT JOIN orders o "
                      "ON o.customer_id=c.id WHERE c.restricted=0 AND c.objected=0 AND c.erased=0 GROUP BY c.id").fetchall()
    skipped = db.execute("SELECT COUNT(*) FROM customers WHERE restricted=1 OR objected=1 OR erased=1").fetchone()[0]
    print(f"scored {len(rows)} customers; skipped {skipped} (restricted, objected or erased)")


def cmd_hold(db: sqlite3.Connection, a: argparse.Namespace) -> None:
    if a.op == "add":
        db.execute("INSERT INTO legal_holds VALUES (?,?,?,NULL)", (a.matter, a.customer, dt.date.today().isoformat()))
        log(db, "hold-add", a.customer, a.matter)
        print(f"legal hold '{a.matter}' placed on {a.customer}")
    else:
        db.execute("UPDATE legal_holds SET released=? WHERE matter=?", (dt.date.today().isoformat(), a.matter))
        log(db, "hold-release", "-", a.matter)
        print(f"legal hold '{a.matter}' released")


def cmd_purge(db: sqlite3.Connection, a: argparse.Namespace) -> None:
    rules = json.loads(a.retention.read_text(encoding="utf-8"))
    today = dt.date.fromisoformat(a.today)
    held = {r[0] for r in db.execute("SELECT customer_id FROM legal_holds WHERE released IS NULL")}
    total = 0
    for table, rule in rules.items():
        cutoff = (today - dt.timedelta(days=rule["days"])).isoformat()
        rows = db.execute(f"SELECT id, customer_id FROM {table} WHERE {rule['date_column']} < ?",  # noqa: S608
                          (cutoff,)).fetchall()
        honour = rule.get("honour_legal_hold", True)
        victims = [r for r in rows if not (honour and r[1] in held)]
        spared = len(rows) - len(victims)
        print(f"{table:16} older than {cutoff}: {len(rows):3} record(s), {len(victims):3} to delete, {spared} on hold")
        if not honour and any(r[1] in held for r in rows):
            print(f"  WARNING: rule for {table} ignores legal holds — held records would be destroyed")
        if a.apply:
            db.executemany(f"DELETE FROM {table} WHERE id=?", [(r[0],) for r in victims])  # noqa: S608
        total += len(victims)
    if a.apply:
        log(db, "purge", "-", f"{total} record(s) deleted, cutoff date {a.today}")
    print(f"{'Deleted' if a.apply else 'Dry run:'} {total} record(s)")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("--db", type=Path, default=Path("customers.db"))
    ap.add_argument("--keep-invoice-years", type=int, default=7)
    ap.add_argument("--as-of", type=dt.date.fromisoformat, default=dt.date.today(), help="date used by erase")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("init")
    p.add_argument("--seed", type=int, default=7)
    for name in ("access", "erase", "restrict", "unrestrict", "object"):
        sub.add_parser(name).add_argument("cid")
    p = sub.add_parser("correct")
    p.add_argument("cid")
    p.add_argument("field")
    p.add_argument("value")
    p = sub.add_parser("consent")
    p.add_argument("cid")
    p.add_argument("choice", choices=["in", "out"])
    sub.add_parser("campaign")
    sub.add_parser("score")
    p = sub.add_parser("hold")
    p.add_argument("op", choices=["add", "release"])
    p.add_argument("matter")
    p.add_argument("--customer", default="-")
    p = sub.add_parser("purge")
    p.add_argument("--today", required=True)
    p.add_argument("--apply", action="store_true")
    p.add_argument("--retention", type=Path, default=Path(__file__).resolve().parent.parent / "data" / "retention.json")
    sub.add_parser("log")
    a = ap.parse_args()

    if a.cmd == "init" and a.db.exists():
        a.db.unlink()
    db = sqlite3.connect(a.db)
    if a.cmd == "init":
        cmd_init(db, a)
    elif a.cmd == "access":
        cmd_access(db, a)
    elif a.cmd == "correct":
        cmd_correct(db, a)
    elif a.cmd == "erase":
        cmd_erase(db, a, a.keep_invoice_years)
    elif a.cmd in ("restrict", "unrestrict"):
        cmd_flag(db, a.cid, "restricted", 1 if a.cmd == "restrict" else 0, a.cmd)
    elif a.cmd == "object":
        cmd_flag(db, a.cid, "objected", 1, "object")
    elif a.cmd == "consent":
        cmd_flag(db, a.cid, "marketing_consent", 1 if a.choice == "in" else 0, f"consent-{a.choice}")
    elif a.cmd == "campaign":
        cmd_campaign(db, a)
    elif a.cmd == "score":
        cmd_score(db, a)
    elif a.cmd == "hold":
        cmd_hold(db, a)
    elif a.cmd == "purge":
        cmd_purge(db, a)
    elif a.cmd == "log":
        for row in db.execute("SELECT * FROM audit_log ORDER BY rowid"):
            print(" | ".join(str(x) for x in row))
    db.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
