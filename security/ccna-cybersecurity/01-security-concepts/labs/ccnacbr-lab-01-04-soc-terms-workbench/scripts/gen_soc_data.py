#!/usr/bin/env python3
"""Generate the synthetic SOC data set for lab ccnacbr-lab-01-04 (standard library only).

Writes into the output directory:
  dns.csv    ts,client,query,answer
  proxy.csv  ts,client,user,method,host,path,status,bytes_out,bytes_in,user_agent
  auth.csv   ts,src_ip,user,result         (SSH authentication results on SRV-WEB01)
  ti-bundle.json   STIX 2.1 bundle: threat actor, malware, indicators, relationships (all invented)

All names use example.com/example.net/example.org; all addresses are RFC 1918 or RFC 5737.
Usage: python3 gen_soc_data.py --out ../data [--seed 11]
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import random
from datetime import datetime, timedelta, timezone
from pathlib import Path

T0 = datetime(2026, 11, 9, 8, 0, 0, tzinfo=timezone.utc)
USERS = {"10.0.10.101": "amal", "10.0.10.102": "ben", "10.0.10.103": "chen", "10.0.10.104": "dana",
         "10.0.10.105": "eli", "10.0.10.106": "farah"}
SITES = [("portal.example.com", "203.0.113.80"), ("cdn.example.net", "203.0.113.120"),
         ("news.example.org", "192.0.2.40"), ("mail.example.com", "203.0.113.25")]
UAS = ["Mozilla/5.0 (Windows NT 10.0; Win64; x64) Edge/131.0", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/131.0"]
BAD_DOMAIN, BAD_IP = "invoice-viewer.example.net", "198.51.100.66"
# The "second-stage" indicator is the SHA-256 of the inert lab sample, so the learner can match it.
SAMPLE = Path(__file__).resolve().parent.parent / "sample" / "inv-2231.bin"
BAD_HASH = hashlib.sha256(SAMPLE.read_bytes()).hexdigest()


def iso(t: datetime) -> str:
    return t.strftime("%Y-%m-%dT%H:%M:%SZ")


def build(seed: int):
    rng = random.Random(seed)  # noqa: S311 - reproducible synthetic data, not cryptography
    dns, proxy, auth = [], [], []
    for minute in range(0, 600, 3):  # 08:00-18:00
        for ip, user in USERS.items():
            if rng.random() < 0.35:
                t = T0 + timedelta(minutes=minute, seconds=rng.randint(0, 170))
                host, addr = rng.choice(SITES)
                dns.append([iso(t), ip, host, addr])
                proxy.append([iso(t + timedelta(seconds=1)), ip, user, "GET", host, "/", 200,
                              rng.randint(400, 1500), rng.randint(20_000, 400_000), rng.choice(UAS)])
    # Planted: dana opens an "invoice" at 10:42; the document fetches a payload and then beacons.
    t = T0 + timedelta(hours=2, minutes=42)
    dns.append([iso(t), "10.0.10.104", BAD_DOMAIN, BAD_IP])
    proxy.append([iso(t + timedelta(seconds=2)), "10.0.10.104", "dana", "GET", BAD_DOMAIN, "/view/inv-2231.bin",
                  200, 610, 48_211, "Microsoft Office/16.0"])
    for n in range(40):
        bt = t + timedelta(minutes=2 + n * 5, seconds=rng.randint(-4, 4))
        proxy.append([iso(bt), "10.0.10.104", "dana", "POST", BAD_IP, "/api/v2/status", 200, 312, 96,
                      "Go-http-client/1.1"])
    # SSH authentication: background failures and one burst from a lab "attacker" host.
    for _ in range(25):
        t = T0 + timedelta(minutes=rng.randint(0, 599), seconds=rng.randint(0, 59))
        auth.append([iso(t), rng.choice(list(USERS)), rng.choice(list(USERS.values())), "failure"])
    for _ in range(60):
        t = T0 + timedelta(minutes=rng.randint(0, 599), seconds=rng.randint(0, 59))
        auth.append([iso(t), rng.choice(list(USERS)), rng.choice(list(USERS.values())), "success"])
    burst = T0 + timedelta(hours=6, minutes=59, seconds=31)  # straddles the 15:00 bucket boundary
    for n in range(12):
        auth.append([iso(burst + timedelta(seconds=n * 5)), "10.0.10.250", rng.choice(["root", "admin", "test"]),
                     "failure"])
    for rows in (dns, proxy, auth):
        rows.sort(key=lambda r: r[0])
    return dns, proxy, auth


def ti_bundle() -> dict:
    created = "2026-11-01T00:00:00.000Z"
    actor = "threat-actor--5b0e1c3a-0000-4000-8000-000000000001"
    malware = "malware--5b0e1c3a-0000-4000-8000-000000000002"
    tlp_green = "marking-definition--34098fce-860f-48ae-8e50-ebd3cc5e41da"

    def indicator(n: int, name: str, pattern: str) -> dict:
        return {"type": "indicator", "spec_version": "2.1", "id": f"indicator--5b0e1c3a-0000-4000-8000-00000000010{n}",
                "created": created, "modified": created, "name": name, "pattern": pattern, "pattern_type": "stix",
                "valid_from": created, "indicator_types": ["malicious-activity"], "object_marking_refs": [tlp_green]}

    objs = [
        {"type": "threat-actor", "spec_version": "2.1", "id": actor, "created": created, "modified": created,
         "name": "LAB-SPIDER (fictional)", "threat_actor_types": ["crime-syndicate"],
         "primary_motivation": "personal-gain", "sophistication": "intermediate",
         "description": "Fictional actor for training. Sends invoice-themed lures to finance staff.",
         "object_marking_refs": [tlp_green]},
        {"type": "malware", "spec_version": "2.1", "id": malware, "created": created, "modified": created,
         "name": "InvoiceLoader (fictional)", "is_family": True, "malware_types": ["downloader", "backdoor"],
         "object_marking_refs": [tlp_green]},
        indicator(1, "Lure download domain", f"[domain-name:value = '{BAD_DOMAIN}']"),
        indicator(2, "C2 address", f"[ipv4-addr:value = '{BAD_IP}']"),
        indicator(3, "Second-stage file hash", f"[file:hashes.'SHA-256' = '{BAD_HASH}']"),
        indicator(4, "C2 user agent", "[network-traffic:extensions.'http-request-ext'.request_header.'User-Agent' "
                  "= 'Go-http-client/1.1']"),
        {"type": "relationship", "spec_version": "2.1", "id": "relationship--5b0e1c3a-0000-4000-8000-000000000201",
         "created": created, "modified": created, "relationship_type": "uses", "source_ref": actor,
         "target_ref": malware},
    ]
    for n in range(1, 5):
        objs.append({"type": "relationship", "spec_version": "2.1",
                     "id": f"relationship--5b0e1c3a-0000-4000-8000-00000000021{n}", "created": created,
                     "modified": created, "relationship_type": "indicates",
                     "source_ref": f"indicator--5b0e1c3a-0000-4000-8000-00000000010{n}", "target_ref": malware})
    return {"type": "bundle", "id": "bundle--5b0e1c3a-0000-4000-8000-000000000000", "objects": objs}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default="../data")
    ap.add_argument("--seed", type=int, default=11)
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    dns, proxy, auth = build(args.seed)
    headers = {"dns.csv": ["ts", "client", "query", "answer"],
               "proxy.csv": ["ts", "client", "user", "method", "host", "path", "status", "bytes_out", "bytes_in",
                             "user_agent"],
               "auth.csv": ["ts", "src_ip", "user", "result"]}
    for name, rows in (("dns.csv", dns), ("proxy.csv", proxy), ("auth.csv", auth)):
        with open(out / name, "w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh, lineterminator="\n")
            w.writerow(headers[name])
            w.writerows(rows)
    (out / "ti-bundle.json").write_text(json.dumps(ti_bundle(), indent=2) + "\n", encoding="utf-8")
    print(f"dns.csv {len(dns)} rows, proxy.csv {len(proxy)} rows, auth.csv {len(auth)} rows, ti-bundle.json")


if __name__ == "__main__":
    main()
