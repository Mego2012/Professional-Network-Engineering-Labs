#!/usr/bin/env python3
"""Multi-source intrusion reconstruction engine for lab 02-12 (stdlib only).

Normalises nine evidence sources to UTC, applies the detection rules and suppressions from a JSON config,
and prints a UTC timeline of detections with the Security+ topic of each.
Usage: python3 reconstruct.py --config ../config/handover.json --data ../data
"""
from __future__ import annotations

import argparse
import csv
import ipaddress
import json
import re
import statistics
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path


def ts(s: str, offset_h: float = 0) -> datetime:
    if s.endswith("Z"):
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    return datetime.fromisoformat(s).replace(tzinfo=timezone(timedelta(hours=offset_h))).astimezone(timezone.utc)


def load(d: Path, cfg: dict) -> list[dict]:
    ev = []

    def rows(name):
        with open(d / name, newline="", encoding="utf-8") as fh:
            return list(csv.DictReader(fh))
    off = cfg["source_utc_offsets"]
    for r in rows("mail.csv"):
        ev.append({"t": ts(r["utc"]), "src": "mail", "user": r["to"].split("@")[0], "ip": "", "kind": "mail", "text": " ".join(r.values())})
    for r in rows("proxy.csv"):
        ev.append({"t": ts(r["utc"]), "src": "proxy", "user": r["user"], "ip": r["src_ip"], "kind": "web", "host": r["host"],
                   "bytes": int(r["bytes_out"]), "text": " ".join(r.values())})
    for r in rows("vpn-local.csv"):
        ev.append({"t": ts(r["local_time"], off["vpn"]), "src": "vpn", "user": r["user"], "ip": r["src_ip"], "geo": r["geo"],
                   "kind": "login_success" if r["result"] == "success" else "login_fail", "text": " ".join(r.values())})
    for r in rows("idp.csv"):
        ev.append({"t": ts(r["utc"]), "src": "idp", "user": r["user"], "ip": r["src_ip"], "geo": r["geo"], "kind": r["event"],
                   "text": " ".join(r.values())})
    for line in open(d / "edr.jsonl", encoding="utf-8"):
        r = json.loads(line)
        ev.append({"t": ts(r["utc"]), "src": "edr", "user": "", "ip": r["ip"], "host": r["host"], "kind": r["kind"], "text": r["detail"]})
    for r in rows("badge-local.csv"):
        ev.append({"t": ts(r["local_time"], off["badge"]), "src": "badge", "user": r["holder"], "ip": "", "kind": r["result"],
                   "door": r["door"], "text": " ".join(r.values())})
    for r in rows("ndr.csv"):
        ev.append({"t": ts(r["utc"]), "src": "ndr", "user": "", "ip": "", "kind": r["kind"], "text": r["detail"]})
    return sorted(ev, key=lambda e: e["t"])


def suppressed(e: dict, sups: list[dict]) -> str | None:
    for s in sups:
        if s.get("until") and e["t"] > ts(s["until"]):
            continue
        if "cidr" in s and e["ip"] and ipaddress.ip_address(e["ip"]) in ipaddress.ip_network(s["cidr"]):
            return s["reason"]
        if "contains" in s and s["contains"] in e["text"]:
            return s["reason"]
    return None


def detect(ev: list[dict], cfg: dict, d: Path) -> list[tuple]:
    hits = []
    for rule in cfg["rules"]:
        t = rule["type"]
        if t == "match":
            for e in ev:
                if e["src"] == rule["source"] and re.search(rule["regex"], e["text"]):
                    hits.append((e["t"], rule, e, f"{e['src']}: {e['text']}"))
        elif t == "mfa_fatigue":
            for e in ev:
                if e["kind"] == "login_success":
                    win = [x for x in ev if x["user"] == e["user"] and x["kind"] == "mfa_denied"
                           and timedelta(0) < e["t"] - x["t"] <= timedelta(seconds=rule["window_s"])]
                    if len(win) >= rule["min_denials"]:
                        hits.append((e["t"], rule, e, f"{len(win)} push denials then approval for {e['user']} from {e['ip']}"))
        elif t == "impossible_travel":
            ok = [e for e in ev if e["kind"] == "login_success" and e.get("geo")]
            for a in ok:
                for b in ok:
                    gap = (b["t"] - a["t"]).total_seconds() / 60
                    if a["user"] == b["user"] and a["geo"] != b["geo"] and 0 < gap <= rule["max_minutes"]:
                        hits.append((b["t"], rule, b, f"{b['user']}: {a['geo']} ({a['src']}) -> {b['geo']} ({b['src']}) in {gap:.0f} min"))
        elif t == "session_reuse":
            seen = {}
            for e in ev:
                m = re.search(r"session=(\S+)", e["text"])
                if m:
                    if m.group(1) in seen and seen[m.group(1)] != e["ip"]:
                        hits.append((e["t"], rule, e, f"session {m.group(1)} reused from {e['ip']} (first {seen[m.group(1)]})"))
                    seen.setdefault(m.group(1), e["ip"])
        elif t == "tailgate":
            for a in ev:
                for b in ev:
                    if a["src"] == b["src"] == "badge" and a["kind"] == "denied" and b["kind"] == "granted" \
                            and a["door"] == b["door"] and timedelta(0) < b["t"] - a["t"] <= timedelta(seconds=rule["window_s"]):
                        hits.append((b["t"], rule, b, f"{a['user']} denied, {b['user']} granted at {b['door']} "
                                     f"{(b['t'] - a['t']).seconds} s later"))
        elif t == "beacon":
            groups: dict = {}
            for e in ev:
                if e["src"] == "proxy":
                    groups.setdefault((e["ip"], e["host"]), []).append(e)
            for (ip, host), es in groups.items():
                gaps = [(y["t"] - x["t"]).total_seconds() for x, y in zip(es, es[1:], strict=False)]
                if len(es) >= rule["min_count"] and statistics.pstdev(gaps) <= rule["max_jitter_s"]:
                    hits.append((es[-1]["t"], rule, es[-1], f"{ip} -> {host}: {len(es)} requests, interval {statistics.mean(gaps) / 3600:.1f} h"))
        elif t == "ioc":
            feed = json.load(open(d / rule["feed"], encoding="utf-8"))
            as_of = datetime.fromisoformat(cfg["as_of"]).date()
            active = {i["value"]: i for i in feed["indicators"]
                      if datetime.fromisoformat(i["valid_from"]).date() <= as_of <= datetime.fromisoformat(i["valid_until"]).date()}
            first = {}
            for e in ev:
                for v, i in active.items():
                    if v in e["text"] and v not in first:
                        first[v] = e
                        hits.append((e["t"], rule, e, f"IoC {v} ({i['actor']}) first seen in {e['src']}"))
        elif t == "volume":
            for e in ev:
                if e.get("bytes", 0) > rule["bytes_threshold"]:
                    hits.append((e["t"], rule, e, f"{e['ip']} sent {e['bytes'] / 1e9:.1f} GB to {e['host']}"))
    return hits


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--config", required=True)
    ap.add_argument("--data", required=True)
    a = ap.parse_args()
    cfg = json.load(open(a.config, encoding="utf-8"))
    d = Path(a.data)
    ev = load(d, cfg)
    shown, hidden = [], []
    for t, rule, e, msg in sorted(detect(ev, cfg, d), key=lambda h: h[0]):
        why = suppressed(e, cfg["suppressions"])
        (hidden if why else shown).append((t, rule, msg, why))
    for t, rule, msg, _ in shown:
        print(f"{t:%Y-%m-%d %H:%M}Z {rule['topic']:<18} {rule['name']:<23} {msg[:72]}")
    print(f"\n{len(shown)} detections shown, {len(hidden)} suppressed "
          f"({', '.join(sorted({w for *_, w in hidden})) or 'none'}); events loaded: {len(ev)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
