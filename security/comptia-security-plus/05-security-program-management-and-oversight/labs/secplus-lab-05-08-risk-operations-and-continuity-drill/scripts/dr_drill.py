#!/usr/bin/env python3
"""Disaster recovery drill for a SQLite "order database": measure achieved RPO and RTO against BIA targets.

Steps performed:
  1. create a working database and insert orders continuously (simulated business activity)
  2. take online backups with the SQLite backup API at a fixed interval
  3. declare a disaster (the working database is destroyed) at a chosen moment
  4. restore the newest backup, run an integrity check and count lost orders
  5. compare achieved RPO (data loss window) and RTO (time to restored, verified service) with targets

Usage:
    python3 dr_drill.py WORKDIR [--orders-per-sec 20] [--backup-every 5] [--disaster-after 17]
                        [--rpo-target 10] [--rto-target 30] [--restore-delay 0]

Times are in seconds so the drill runs in under a minute; read them as minutes or hours for the real system.
--restore-delay simulates slow manual steps (finding the backup, approvals). Standard library only.
"""
from __future__ import annotations

import argparse
import sqlite3
import sys
import time
from pathlib import Path


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("workdir", type=Path)
    ap.add_argument("--orders-per-sec", type=int, default=20)
    ap.add_argument("--backup-every", type=float, default=5.0)
    ap.add_argument("--disaster-after", type=float, default=17.0)
    ap.add_argument("--rpo-target", type=float, default=10.0)
    ap.add_argument("--rto-target", type=float, default=30.0)
    ap.add_argument("--restore-delay", type=float, default=0.0)
    a = ap.parse_args()
    a.workdir.mkdir(parents=True, exist_ok=True)
    prod = a.workdir / "orders.db"
    bdir = a.workdir / "backups"
    bdir.mkdir(exist_ok=True)
    for old in [prod, *bdir.glob("*.db")]:
        old.unlink(missing_ok=True)

    db = sqlite3.connect(prod)
    db.execute("CREATE TABLE orders (id INTEGER PRIMARY KEY, created REAL, customer TEXT, amount REAL)")
    start = time.monotonic()
    last_backup, n, backups = start, 0, []
    while (now := time.monotonic()) - start < a.disaster_after:
        n += 1
        db.execute("INSERT INTO orders (created, customer, amount) VALUES (?, ?, ?)",
                   (now - start, f"CUST-{n % 97:03d}", 10.0 + n % 50))
        db.commit()
        if now - last_backup >= a.backup_every:
            target = bdir / f"orders-{now - start:06.2f}.db"
            with sqlite3.connect(target) as bk:
                db.backup(bk)
            backups.append((now - start, target))
            last_backup = now
            print(f"[t={now - start:5.1f}s] backup {target.name} ({n} orders)")
        time.sleep(1 / a.orders_per_sec)
    disaster_t = time.monotonic() - start
    db.close()
    prod.unlink()
    print(f"[t={disaster_t:5.1f}s] DISASTER: production database destroyed after {n} orders")

    t0 = time.monotonic()
    if not backups:
        print("No backup exists: data loss is total. RPO and RTO targets missed.")
        return 1
    time.sleep(a.restore_delay)
    btime, newest = backups[-1]
    restored = a.workdir / "orders-restored.db"
    restored.unlink(missing_ok=True)
    with sqlite3.connect(newest) as src, sqlite3.connect(restored) as dst:
        src.backup(dst)
    with sqlite3.connect(restored) as chk:
        integrity = chk.execute("PRAGMA integrity_check").fetchone()[0]
        recovered = chk.execute("SELECT COUNT(*) FROM orders").fetchone()[0]
    rto = time.monotonic() - t0
    rpo = disaster_t - btime
    print(f"Restored {newest.name}: integrity={integrity}, orders recovered={recovered}, lost={n - recovered}")
    ok_rpo, ok_rto = rpo <= a.rpo_target, rto <= a.rto_target
    print(f"Achieved RPO {rpo:5.1f}s (target {a.rpo_target:g}s) -> {'MET' if ok_rpo else 'MISSED'}")
    print(f"Achieved RTO {rto:5.1f}s (target {a.rto_target:g}s) -> {'MET' if ok_rto else 'MISSED'}")
    return 0 if ok_rpo and ok_rto and integrity == "ok" else 1


if __name__ == "__main__":
    sys.exit(main())
