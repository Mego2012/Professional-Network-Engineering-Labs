"""Create the lab invoice database (three fictional rows)."""
import os
import sqlite3

con = sqlite3.connect(os.environ.get("INVOICE_DB", "/data/invoices.db"))
con.execute("CREATE TABLE IF NOT EXISTS invoices(id INTEGER PRIMARY KEY, owner TEXT, amount REAL)")
con.executemany("INSERT INTO invoices(owner, amount) VALUES (?, ?)", [("alice", 120.5), ("bob", 990.0), ("carol", 42.0)])
con.commit()
con.close()
