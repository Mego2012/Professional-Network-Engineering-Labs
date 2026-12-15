#!/usr/bin/env python3
"""Optional live mode for Lab 17-08: poll 'show interfaces' on R1 with Netmiko and write the
same CSV format the model uses (util_pct from the 30-second input rate, in_errors as a delta).

  python3 scripts/collect.py --host 10.0.99.41 --interface GigabitEthernet0/1 --samples 20 --every 30

Credentials: IOS_USER / IOS_PASSWORD environment variables (getpass prompt if unset).
"""
from __future__ import annotations

import argparse
import csv
import getpass
import os
import re
import sys
import time
from datetime import datetime

RATE_RE = re.compile(r"(\d+) (?:second|minute) input rate (\d+) bits/sec")
BW_RE = re.compile(r"BW (\d+) Kbit/sec")
ERR_RE = re.compile(r"(\d+) input errors")


def parse_interface(text: str) -> dict:
    """Return bandwidth (kbit/s), input rate (bit/s) and the input error counter from 'show interfaces'."""
    bw, rate, err = BW_RE.search(text), RATE_RE.search(text), ERR_RE.search(text)
    if not (bw and rate and err):
        raise ValueError("unexpected 'show interfaces' output")
    return {"bw_kbps": int(bw.group(1)), "in_bps": int(rate.group(2)), "in_errors_total": int(err.group(1))}


def utilisation(sample: dict) -> float:
    return round(100.0 * sample["in_bps"] / (sample["bw_kbps"] * 1000), 3)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--host", default="10.0.99.41")
    ap.add_argument("--interface", default="GigabitEthernet0/1")
    ap.add_argument("--samples", type=int, default=20)
    ap.add_argument("--every", type=int, default=30)
    ap.add_argument("--out", default="data/live.csv")
    args = ap.parse_args()
    from netmiko import ConnectHandler

    user = os.environ.get("IOS_USER", "netadmin")
    password = os.environ.get("IOS_PASSWORD") or getpass.getpass(f"SSH password for {user}: ")
    previous = None
    with ConnectHandler(device_type="cisco_ios", host=args.host, username=user, password=password) as conn, \
            open(args.out, "w", encoding="utf-8", newline="") as fh:
        writer = csv.writer(fh)
        writer.writerow(["day", "minute", "hour", "util_pct", "in_errors", "label"])
        for _ in range(args.samples):
            sample = parse_interface(conn.send_command(f"show interfaces {args.interface}"))
            now = datetime.now()
            delta = 0 if previous is None else max(0, sample["in_errors_total"] - previous)
            previous = sample["in_errors_total"]
            writer.writerow([1, now.hour * 60 + now.minute, now.hour, utilisation(sample), delta, 0])
            print(f"{now:%H:%M:%S} util {utilisation(sample)} %  new input errors {delta}")
            time.sleep(args.every)
    return 0


if __name__ == "__main__":
    sys.exit(main())
