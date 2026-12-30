#!/usr/bin/env python3
"""Failover drill with measured RTO and RPO (Security+ lab 03-11).

  dr_sim.py <dr-config.yaml> <workdir>

An order service writes orders at a fixed rate into the primary database (SQLite). Replication copies the primary
to the replica (async: every interval with the SQLite backup API; sync: every order is written to both). At
fail_at_s the primary site fails. A monitor probes the primary every health_interval_s; after fail_threshold
failed probes it promotes the replica (promote_s) and the service resumes on the replica, limited by the
replica's capacity. The drill reports measured RTO, RPO (orders acknowledged to customers but missing after
failover), rejected orders, capacity shortfall, and site separation. Requires PyYAML.
"""
from __future__ import annotations

import sqlite3
import sys
import threading
import time
from pathlib import Path

import yaml


class Drill:
    def __init__(self, cfg: dict, work: Path) -> None:
        self.c = cfg
        self.primary = work / cfg["sites"]["primary"] / "orders.db"
        self.replica = work / cfg["sites"]["replica"] / "orders.db"
        for p in (self.primary, self.replica):
            p.parent.mkdir(parents=True, exist_ok=True)
            p.unlink(missing_ok=True)
            con = sqlite3.connect(p)
            con.execute("CREATE TABLE orders (id INTEGER PRIMARY KEY, t REAL)")
            con.commit()
            con.close()
        self.lock = threading.Lock()
        self.primary_up = True
        self.active = "primary"
        self.acked = 0                  # orders acknowledged to customers
        self.rejected = 0
        self.t_fail = self.t_restored = None
        self.stop = False
        self.next_id = 1

    def _write(self, path: Path, oid: int) -> None:
        con = sqlite3.connect(path, timeout=1)
        con.execute("INSERT INTO orders VALUES (?, ?)", (oid, time.time()))
        con.commit()
        con.close()

    def writer(self) -> None:
        rate = self.c["load"]["orders_per_s"]
        cap = self.c["capacity"]["replica_orders_per_s"]
        while not self.stop:
            t0 = time.time()
            with self.lock:
                oid = self.next_id
                try:
                    if self.active == "primary":
                        if not self.primary_up:
                            raise ConnectionError
                        self._write(self.primary, oid)
                        if self.c["replication"]["mode"] == "sync":
                            self._write(self.replica, oid)
                    else:
                        if self.t_restored is None:
                            self.t_restored = time.time()
                        self._write(self.replica, oid)
                    self.acked += 1
                    self.next_id += 1
                except (ConnectionError, sqlite3.Error):
                    self.rejected += 1
            interval = 1 / (min(rate, cap) if self.active == "replica" else rate)
            if self.active == "replica" and cap < rate:
                self.rejected += round((rate - cap) * interval)       # customers turned away: capacity shortfall
            time.sleep(max(0, interval - (time.time() - t0)))

    def replicator(self) -> None:
        if self.c["replication"]["mode"] != "async":
            return
        while not self.stop and self.primary_up:
            time.sleep(self.c["replication"]["interval_s"])
            with self.lock:
                if not self.primary_up:
                    break
                src, dst = sqlite3.connect(self.primary), sqlite3.connect(self.replica)
                src.backup(dst)
                src.close()
                dst.close()

    def monitor(self) -> None:
        f = self.c["failover"]
        fails = 0
        while not self.stop and self.active == "primary":
            time.sleep(f["health_interval_s"])
            fails = 0 if self.primary_up else fails + 1
            if fails >= f["fail_threshold"]:
                time.sleep(f["promote_s"])
                with self.lock:
                    self.active = "replica"

    def run(self) -> dict:
        threads = [threading.Thread(target=x, daemon=True) for x in (self.writer, self.replicator, self.monitor)]
        for t in threads:
            t.start()
        time.sleep(self.c["drill"]["fail_at_s"])
        with self.lock:
            self.primary_up = False
            self.t_fail = time.time()
            primary_max = self.next_id - 1
        time.sleep(self.c["drill"]["observe_s"])
        self.stop = True
        time.sleep(0.3)
        con = sqlite3.connect(self.replica)
        ids = {r[0] for r in con.execute("SELECT id FROM orders")}
        con.close()
        lost = len(set(range(1, primary_max + 1)) - ids)
        rto = (self.t_restored - self.t_fail) if self.t_restored else None
        return {"primary_max": primary_max, "lost": lost, "rto": rto, "rejected": self.rejected}


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    cfg = yaml.safe_load(open(argv[0], encoding="utf-8"))
    r = Drill(cfg, Path(argv[1])).run()
    t = cfg["targets"]
    rep = cfg["replication"]
    print(f"replication {rep['mode']}" + (f" every {rep['interval_s']} s" if rep["mode"] == "async" else "")
          + f"; failover after {cfg['failover']['fail_threshold']} x {cfg['failover']['health_interval_s']} s probes"
          + f" + {cfg['failover']['promote_s']} s promotion")
    print(f"orders acknowledged on primary before failure: {r['primary_max']}")
    rto = "not restored" if r["rto"] is None else f"{r['rto']:.1f} s"
    ok_rto = r["rto"] is not None and r["rto"] <= t["rto_s"]
    print(f"measured RTO: {rto:<14} target {t['rto_s']} s   {'OK' if ok_rto else 'MISS'}")
    print(f"measured RPO: {r['lost']} order(s) lost  target {t['rpo_orders']}   {'OK' if r['lost'] <= t['rpo_orders'] else 'MISS'}")
    print(f"orders rejected during outage/after failover: {r['rejected']}")
    cap, load = cfg["capacity"]["replica_orders_per_s"], cfg["load"]["orders_per_s"]
    print(f"replica capacity {cap}/s for load {load}/s   {'OK' if cap >= load else 'SHORTFALL'}")
    same = Path(cfg["sites"]["primary"]).parts[0] == Path(cfg["sites"]["replica"]).parts[0]
    print(f"sites: {cfg['sites']['primary']} / {cfg['sites']['replica']}   {'SAME SITE - not DR' if same else 'separate'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
