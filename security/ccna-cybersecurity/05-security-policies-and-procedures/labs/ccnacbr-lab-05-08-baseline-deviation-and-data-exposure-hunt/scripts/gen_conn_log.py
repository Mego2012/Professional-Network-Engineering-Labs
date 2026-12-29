#!/usr/bin/env python3
"""Generate a synthetic, deterministic Zeek-style conn.log for one clinic day (lab 05-08 copy).

With --inject the day also contains the lab 05-08 intrusion: a compromised workstation that tunnels
out, reaches the EHR database directly, and a bulk upload from the database to a new external host.

The output uses the Zeek conn.log TSV layout (subset of fields) so the same analysis works on a
real Zeek or Security Onion sensor. All addresses are RFC 1918 / RFC 5737. Nothing here is real
traffic. Standard library only.

  python3 scripts/gen_conn_log.py --date 2026-12-21 --seed 21 --inject > data/conn-day2.log
"""
from __future__ import annotations

import argparse
import random
from datetime import datetime, timezone

FIELDS = ["ts", "uid", "id.orig_h", "id.orig_p", "id.resp_h", "id.resp_p", "proto", "service",
          "duration", "orig_bytes", "resp_bytes", "conn_state"]

WORKSTATIONS = [f"172.20.10.{n}" for n in range(41, 61)]
DC01, PROXY, WEB01, FILE01, APP01, BACKUP = ("172.20.20.10", "172.20.20.5", "172.20.20.21",
                                             "172.20.20.30", "172.20.20.40", "172.20.20.60")
EHR_DB, PAY01, JUMP = "172.20.30.15", "172.20.30.40", "172.20.99.5"
PROCESSOR = "203.0.113.50"          # simulated payment processor (RFC 5737)
INTERNET_CLIENTS = [f"198.51.100.{n}" for n in range(10, 40)]

# business-hours weight per UTC hour (clinic opens 07:00, closes 19:00)
HOUR_WEIGHT = [1, 1, 1, 1, 1, 1, 2, 6, 10, 10, 10, 9, 8, 10, 10, 10, 9, 7, 4, 2, 1, 1, 1, 1]


def flow(rng, ts, orig, resp, port, proto, service, dur, ob, rb, state="SF"):
    return [f"{ts:.6f}", "C" + "".join(rng.choice("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789") for _ in range(17)),
            orig, str(rng.randint(49152, 65535)), resp, str(port), proto, service,
            f"{dur:.6f}", str(int(ob)), str(int(rb)), state]


def business_ts(rng, day0):
    hour = rng.choices(range(24), weights=HOUR_WEIGHT)[0]
    return day0 + hour * 3600 + rng.uniform(0, 3599)


def generate(day: str, seed: int) -> list[list[str]]:
    rng = random.Random(seed)  # noqa: S311 - deterministic synthetic data, not security use
    day0 = datetime.fromisoformat(day).replace(tzinfo=timezone.utc).timestamp()
    out = []
    for _ in range(260):   # DNS, Kerberos, LDAP to the DC
        ws = rng.choice(WORKSTATIONS)
        kind = rng.choices(["dns", "krb", "ldap"], weights=[6, 2, 2])[0]
        ts = business_ts(rng, day0)
        if kind == "dns":
            out.append(flow(rng, ts, ws, DC01, 53, "udp", "dns", rng.uniform(0.001, 0.05), rng.randint(40, 80), rng.randint(60, 300)))
        elif kind == "krb":
            out.append(flow(rng, ts, ws, DC01, 88, "tcp", "krb_tcp", rng.uniform(0.01, 0.3), rng.randint(1400, 2200), rng.randint(1300, 2000)))
        else:
            out.append(flow(rng, ts, ws, DC01, 389, "tcp", "ldap", rng.uniform(0.02, 1.5), rng.randint(300, 3000), rng.randint(500, 9000)))
    for _ in range(120):   # web browsing through the proxy
        ws = rng.choice(WORKSTATIONS)
        out.append(flow(rng, business_ts(rng, day0), ws, PROXY, 3128, "tcp", "http",
                        rng.uniform(0.2, 45), rng.randint(500, 20000), rng.lognormvariate(11, 1.2)))
    for _ in range(60):    # file shares
        ws = rng.choice(WORKSTATIONS)
        out.append(flow(rng, business_ts(rng, day0), ws, FILE01, 445, "tcp", "smb",
                        rng.uniform(30, 3600), rng.lognormvariate(12, 1.0), rng.lognormvariate(14, 1.0)))
    for _ in range(80):    # EHR application tier -> database (pooled, long sessions)
        out.append(flow(rng, business_ts(rng, day0), APP01, EHR_DB, 5432, "tcp", "postgresql",
                        rng.uniform(600, 7200), rng.lognormvariate(13, 0.6), rng.lognormvariate(15, 0.6)))
    for _ in range(40):    # payment server -> processor
        out.append(flow(rng, business_ts(rng, day0), PAY01, PROCESSOR, 443, "tcp", "ssl",
                        rng.uniform(0.3, 2.0), rng.randint(2500, 6000), rng.randint(4000, 9000)))
    for _ in range(90):    # internet clients -> public web server (DMZ via NAT)
        out.append(flow(rng, business_ts(rng, day0), rng.choice(INTERNET_CLIENTS), WEB01, 443, "tcp", "ssl",
                        rng.uniform(0.5, 30), rng.randint(800, 6000), rng.lognormvariate(11.5, 1.0)))
    for host, gb in ((DC01, 3), (FILE01, 40), (EHR_DB, 25), (WEB01, 2), (PAY01, 1)):   # nightly backup
        ts = day0 + 3600 + rng.uniform(0, 1800)
        size = gb * 1e9 * rng.uniform(0.9, 1.1) / 10        # incremental ~10 % of the stated size
        out.append(flow(rng, ts, BACKUP, host, 22, "tcp", "ssh", size / 60e6, 4e5, size))
    for _ in range(6):     # administrators from the jump host
        dst, port, svc = rng.choice([(EHR_DB, 22, "ssh"), (PAY01, 22, "ssh"), (DC01, 3389, "rdp"), (FILE01, 3389, "rdp")])
        out.append(flow(rng, business_ts(rng, day0), JUMP, dst, port, "tcp", svc,
                        rng.uniform(120, 2400), rng.randint(40000, 400000), rng.randint(200000, 4000000)))
    return sorted(out, key=lambda r: float(r[0]))


def inject(day: str, seed: int) -> list[list[str]]:
    """Anomalies for lab 05-08 (all synthetic; RFC 5737 external addresses)."""
    rng = random.Random(seed + 1000)  # noqa: S311 - deterministic synthetic data, not security use
    day0 = datetime.fromisoformat(day).replace(tzinfo=timezone.utc).timestamp()
    ws, tunnel, drop, ext_dns = "172.20.10.57", "198.51.100.77", "203.0.113.99", "203.0.113.53"
    out = [flow(rng, day0 + 9 * 3600 + 120, ws, tunnel, 443, "tcp", "ssl", 6 * 3600 + 410, 3.1e6, 1.8e6)]   # 6 h session
    for i in range(14):                                     # workstation probes and logs in to the database
        port, svc = (5432, "postgresql") if i % 2 else (22, "ssh")
        out.append(flow(rng, day0 + 15 * 3600 + i * 40, ws, EHR_DB, port, "tcp", svc, rng.uniform(0.5, 4), 900, 1500))
    out.append(flow(rng, day0 + 15 * 3600 + 900, ws, EHR_DB, 8443, "tcp", "ssl", 1900, 2.2e5, 4.1e6))      # new service
    for i in range(30):                                     # database resolves names via an external DNS server
        out.append(flow(rng, day0 + 22 * 3600 + i * 60, EHR_DB, ext_dns, 53, "udp", "dns", 0.04, 70, 180))
    out.append(flow(rng, day0 + 23 * 3600 + 300, EHR_DB, drop, 443, "tcp", "ssl", 2950, 2.4e9, 6.0e5))    # bulk upload
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--date", default="2026-12-14")
    ap.add_argument("--seed", type=int, default=5)
    ap.add_argument("--inject", action="store_true", help="add the lab 05-08 intrusion")
    args = ap.parse_args()
    print("#separator \\x09")
    print("#path\tconn")
    print("#fields\t" + "\t".join(FIELDS))
    rows = generate(args.date, args.seed) + (inject(args.date, args.seed) if args.inject else [])
    for row in sorted(rows, key=lambda r: float(r[0])):
        print("\t".join(row))


if __name__ == "__main__":
    main()
