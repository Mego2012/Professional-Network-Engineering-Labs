#!/usr/bin/env python3
"""Hunting toolkit for lab ccnacbr-lab-01-10 (standard library only).

  hunt.py pivot  --public 203.0.113.5:40112 --time 2026-11-17T11:42:07Z   NAT -> proxy -> DHCP -> logon
  hunt.py dns                                                            DNS tunnelling (sliding window)
  hunt.py volume                                                         large uploads (data-loss profile)
  hunt.py ti     --bundle data/ti-bundle.json                            match observables to a STIX 2.1 bundle
  hunt.py timeline --ip 10.0.10.57                                       merged UTC timeline for one address
Options: --config hunt.json (default) --data data/generated (default). Every threshold lives in the config.
"""
from __future__ import annotations

import argparse
import csv
import json
import math
from collections import Counter, defaultdict, deque
from datetime import datetime, timedelta, timezone
from pathlib import Path

LAB = Path(__file__).resolve().parent.parent


def utc(s: str) -> datetime:
    return datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)


def fmt(t: datetime) -> str:
    return t.strftime("%Y-%m-%dT%H:%M:%SZ")


class Evidence:
    def __init__(self, data: Path, cfg: dict) -> None:
        self.cfg = cfg
        def load(name: str) -> list[dict]:
            with open(data / name, encoding="utf-8") as fh:
                return list(csv.DictReader(fh))
        self.dhcp, self.auth, self.dns, self.nat = (load(n) for n in ("dhcp.csv", "auth.csv", "dns.csv", "nat.csv"))
        tz = timezone(timedelta(hours=cfg["proxy_tz_offset_hours"]))
        self.proxy = load("proxy.csv")
        for r in self.proxy:  # proxy logs local time without an offset: normalise to UTC here
            r["ts"] = datetime.strptime(r["ts_local"], "%Y-%m-%d %H:%M:%S").replace(tzinfo=tz).astimezone(timezone.utc)
        for rows in (self.dhcp, self.auth, self.dns, self.nat):
            for r in rows:
                r["ts"] = utc(r["ts_utc"])

    def host_for_ip(self, ip: str, when: datetime) -> dict | None:
        leases = [r for r in self.dhcp if r["ip"] == ip]
        if self.cfg["pivot"]["dhcp_mode"] == "latest":
            acks = [r for r in leases if r["event"] == "DHCPACK"]
            return acks[-1] if acks else None
        owner = None
        for r in leases:  # sorted by time: last event at or before 'when' decides
            if r["ts"] > when:
                break
            owner = r if r["event"] == "DHCPACK" else None
        return owner

    def logons(self, host: str, when: datetime) -> list[dict]:
        return [r for r in self.auth if r["host"] == host and r["ts"] <= when]


def registered(name: str, suffixes: list[str]) -> str:
    labels = name.lower().rstrip(".").split(".")
    for sfx in sorted(suffixes, key=len, reverse=True):
        if name.endswith("." + sfx):
            return ".".join(labels[-(sfx.count(".") + 2):])
    return ".".join(labels[-2:])


def entropy(s: str) -> float:
    c = Counter(s)
    return -sum(n / len(s) * math.log2(n / len(s)) for n in c.values()) if s else 0.0


def cmd_pivot(ev: Evidence, public: str, when_s: str) -> int:
    cfg = ev.cfg["pivot"]
    pip, pport = public.rsplit(":", 1)
    when, tol = utc(when_s), timedelta(seconds=cfg["time_tolerance_s"])
    nat = [r for r in ev.nat if r["outside_ip"] == pip and abs(r["ts"] - when) <= tol
           and (not cfg["match_port"] or r["outside_port"] == pport)]
    print(f"[1] NAT  {public} @ {when_s} -> {len(nat)} translation(s)")
    for r in nat:
        print(f"      {r['ts_utc']} {r['inside_ip']}:{r['inside_port']} -> {r['dst_ip']}:{r['dst_port']} out={r['bytes_out']}")
    if len(nat) != 1:
        print("    stop: the pivot must resolve to exactly one translation")
        return 1
    n = nat[0]
    inside = n["inside_ip"]
    if inside == ev.cfg["proxy_ip"]:
        cands = [r for r in ev.proxy if abs(r["ts"] - n["ts"]) <= tol and r["host_port"].endswith(":" + n["dst_port"])
                 and abs(int(r["bytes_out"]) + 600 - int(n["bytes_out"])) < 2000]
        print(f"[2] PROXY egress -> {len(cands)} matching proxy session(s) (time +/-{cfg['time_tolerance_s']}s, bytes)")
        for r in cands:
            print(f"      {fmt(r['ts'])} {r['client_ip']} user={r['user']} {r['method']} {r['host_port']} "
                  f"out={r['bytes_out']} cat={r['category']}")
        if len(cands) != 1:
            print("    stop: proxy session not found - check proxy time zone and tolerance")
            return 1
        inside = cands[0]["client_ip"]
    lease = ev.host_for_ip(inside, n["ts"])
    print(f"[3] DHCP {inside} @ {n['ts_utc']} ({cfg['dhcp_mode']}) -> "
          f"{lease['hostname'] + ' ' + lease['mac'] + ' lease ' + lease['ts_utc'] if lease else 'no lease'}")
    if not lease:
        return 1
    print(f"[4] LOGON on {lease['hostname']} before {n['ts_utc']}:")
    for r in ev.logons(lease["hostname"], n["ts"]):
        print(f"      {r['ts_utc']} {r['user']} {r['logon_type']} {r['result']}")
    return 0


def cmd_dns(ev: Evidence) -> int:
    c = ev.cfg["dns"]
    win = timedelta(seconds=c["window_s"])
    best: dict[tuple[str, str], dict] = {}
    windows: dict[tuple[str, str], deque] = defaultdict(deque)
    for r in ev.dns:
        dom = registered(r["query"], ev.cfg["public_suffixes"])
        sub = r["query"][: -len(dom)].rstrip(".")
        key = (r["client_ip"], dom)
        dq = windows[key]
        dq.append((r["ts"], sub, r["qtype"]))
        while dq and r["ts"] - dq[0][0] > win:
            dq.popleft()
        uniq = {s for _, s, _ in dq if s}
        if key not in best or len(uniq) > best[key]["unique"] or (not uniq and len(dq) > best[key]["n"]):
            best[key] = {"unique": len(uniq), "n": len(dq), "end": r["ts"],
                         "mean_len": sum(len(s.split(".")[0]) for s in uniq) / max(len(uniq), 1),
                         "entropy": entropy("".join(s.split(".")[0] for s in uniq)),
                         "txt": sum(q == "TXT" for _, _, q in dq) / len(dq)}
    print(f"window={c['window_s']}s  thresholds: unique>={c['min_unique_subdomains']} "
          f"mean_label>={c['min_mean_label_len']} entropy>={c['min_entropy']}")
    print(f"{'client':<12} {'domain':<28} {'uniq':>5} {'qry':>5} {'mlen':>5} {'H':>5} {'TXT%':>5}  verdict")
    hits = 0
    for (ip, dom), b in sorted(best.items(), key=lambda kv: (-kv[1]["unique"], -kv[1]["n"]))[:8]:
        bad = (b["unique"] >= c["min_unique_subdomains"] and b["mean_len"] >= c["min_mean_label_len"]
               and b["entropy"] >= c["min_entropy"])
        hits += bad
        print(f"{ip:<12} {dom:<28} {b['unique']:>5} {b['n']:>5} {b['mean_len']:>5.1f} {b['entropy']:>5.2f} "
              f"{b['txt'] * 100:>4.0f}%  {'TUNNEL? window ending ' + fmt(b['end']) if bad else '-'}")
    return 0 if hits else 1


def cmd_volume(ev: Evidence) -> int:
    v = ev.cfg["volume"]
    agg: dict[tuple[str, str], list[int]] = defaultdict(lambda: [0, 0, 0])
    for r in ev.proxy:
        host = r["host_port"].rsplit(":", 1)[0]
        a = agg[(r["client_ip"], host)]
        a[0] += int(r["bytes_out"])
        a[1] += int(r["bytes_in"])
        a[2] += 1
    direct: dict[tuple[str, str], int] = defaultdict(int)
    for r in ev.nat:
        if r["inside_ip"] not in (ev.cfg["proxy_ip"], ev.cfg["resolver_ip"]):
            direct[(r["inside_ip"], f"{r['dst_ip']}:{r['dst_port']}")] += 1
    print(f"Uploads >= {v['min_mb_out']} MB via proxy (allowlist: {', '.join(v['allowlist'])})")
    hits = 0
    for (ip, host), (o, i, n) in sorted(agg.items(), key=lambda kv: -kv[1][0]):
        if o < v["min_mb_out"] * 1_000_000:
            break
        allowed = any(host == a or host.endswith("." + a) for a in v["allowlist"])
        hits += not allowed
        print(f"  {ip:<12} {host:<32} out={o / 1e6:8.1f} MB in={i / 1e6:6.2f} MB ratio={o / max(i, 1):8.1f} "
              f"sessions={n:<3} {'allow-listed' if allowed else 'REVIEW'}")
    print("Direct egress that bypasses the proxy (inside address not proxy/resolver):")
    for (ip, dst), n in sorted(direct.items(), key=lambda kv: -kv[1]):
        print(f"  {ip:<12} -> {dst:<20} flows={n}")
    return 0 if hits else 1


def cmd_ti(ev: Evidence, bundle: Path) -> int:
    objs = json.loads(bundle.read_text(encoding="utf-8"))["objects"]
    names = {o["id"]: o.get("name", o["id"]) for o in objs}
    rel = defaultdict(list)
    for o in objs:
        if o["type"] == "relationship":
            rel[o["source_ref"]].append(f"{o['relationship_type']} {names.get(o['target_ref'], o['target_ref'])}")
    seen_dom = {(registered(r["query"], ev.cfg["public_suffixes"]), r["client_ip"]) for r in ev.dns}
    seen_dom |= {(r["host_port"].rsplit(":", 1)[0], r["client_ip"]) for r in ev.proxy}
    seen_ip = {(r["dst_ip"], r["inside_ip"]) for r in ev.nat}
    hits = 0
    for o in objs:
        if o["type"] != "indicator":
            continue
        pat = o["pattern"].strip("[]")
        field, value = (x.strip().strip("'") for x in pat.split("="))
        pool = seen_ip if field.startswith("ipv4-addr") else seen_dom
        who = sorted({c for v, c in pool if v == value})
        hits += bool(who)
        print(f"{o['name']:<40} {value:<28} conf={o.get('confidence', '-'):<3} seen_by={','.join(who) or '-'}")
        for r in rel.get(o["id"], []):
            print(f"    {r}")
    return 0 if hits else 1


def cmd_timeline(ev: Evidence, ip: str) -> int:
    rows = []
    rows += [(r["ts"], "dhcp", f"{r['event']} {r['hostname']}") for r in ev.dhcp if r["ip"] == ip]
    host_names = {r["hostname"] for r in ev.dhcp if r["ip"] == ip}
    rows += [(r["ts"], "auth", f"{r['host']} {r['user']} {r['logon_type']} {r['result']}") for r in ev.auth
             if r["host"] in host_names]
    dns = [r for r in ev.dns if r["client_ip"] == ip]
    tunnel = [r for r in dns if r["qtype"] == "TXT"]
    rows += [(r["ts"], "dns", f"{r['qtype']} {r['query']}") for r in dns if r["qtype"] != "TXT"]
    if tunnel:
        rows += [(tunnel[0]["ts"], "dns", f"first of {len(tunnel)} TXT queries {tunnel[0]['query'][:40]}..."),
                 (tunnel[-1]["ts"], "dns", "last TXT query")]
    rows += [(r["ts"], "proxy", f"{r['method']} {r['host_port']} out={r['bytes_out']} {r['category']}")
             for r in ev.proxy if r["client_ip"] == ip]
    for t, src, text in sorted(rows, key=lambda x: x[0]):
        print(f"{fmt(t)}  {src:<5}  {text}")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--config", type=Path, default=LAB / "hunt.json")
    ap.add_argument("--data", type=Path, default=LAB / "data" / "generated")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("pivot")
    p.add_argument("--public", required=True)
    p.add_argument("--time", required=True)
    sub.add_parser("dns")
    sub.add_parser("volume")
    p = sub.add_parser("ti")
    p.add_argument("--bundle", type=Path, default=LAB / "data" / "ti-bundle.json")
    p = sub.add_parser("timeline")
    p.add_argument("--ip", required=True)
    a = ap.parse_args()
    ev = Evidence(a.data, json.loads(a.config.read_text(encoding="utf-8")))
    if a.cmd == "pivot":
        return cmd_pivot(ev, a.public, a.time)
    if a.cmd == "dns":
        return cmd_dns(ev)
    if a.cmd == "volume":
        return cmd_volume(ev)
    if a.cmd == "ti":
        return cmd_ti(ev, a.bundle)
    return cmd_timeline(ev, a.ip)


if __name__ == "__main__":
    raise SystemExit(main())
