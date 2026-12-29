#!/usr/bin/env python3
"""Evaluate an endpoint policy against a purple-team replay, layer by layer (lab 03-11).

Every step is evaluated against every layer independently (as if the earlier layers had been bypassed), so the output shows how many
layers stop or see each attack step. Each layer prints the log line it would write in its own format.
Layers: host firewall, attack surface reduction (ASR), antimalware, application control, HIDS rules (only for forwarded events).
Usage: python3 did_eval.py POLICY.json REPLAY.json
"""
from __future__ import annotations

import ipaddress
import json
import sys
from fnmatch import fnmatch
from pathlib import Path

OFFICE = {"winword.exe", "excel.exe", "powerpnt.exe", "outlook.exe"}


def in_net(addr: str, net: str) -> bool:
    return net == "any" or ipaddress.ip_address(addr) in ipaddress.ip_network(net)


def fw(pol: dict, s: dict) -> list[tuple[str, str, str]]:
    f = pol["host_firewall"]
    if s["type"] == "inbound":
        rules, peer, default = f["inbound"], s["src"], "block"
    else:
        rules, peer, default = f["outbound"], s["dst"], f["outbound_default"]
    hit = next((r for r in rules if r["proto"] in ("any", s["proto"]) and r["port"] in ("any", s["port"])
                and in_net(peer, r.get("src", r.get("dst", "any")))), None)
    action, name = (hit["action"], hit["name"]) if hit else (default, f"default {s['type']}")
    if action == "allow":
        return [("allow", "firewall", f"allowed by '{name}'")]
    log = (f"HOSTFW DROP {s['type'].upper()} {s['proto'].upper()} {s.get('src', 'WS-FIN05')} -> {s.get('dst', 'WS-FIN05')}:{s['port']}"
           if f["log_dropped"] else "(drop not logged)")
    return [("prevent", "firewall", f"'{name}' {log}")]


def execs(pol: dict, s: dict) -> list[tuple[str, str, str]]:
    out = []
    asr = pol["attack_surface_reduction"]
    if s["parent"] in OFFICE and s["image"] not in asr.get("exclusions", []):
        mode = asr["block_office_child_processes"]
        eid = {"block": 1121, "audit": 1122}.get(mode)
        if eid:
            out.append(("prevent" if mode == "block" else "detect", "ASR",
                        f"Defender event {eid}: Office child process rule ({mode}) {s['parent']} -> {s['image'].rsplit(chr(92), 1)[-1]}"))
    ac = pol["application_control"]
    allowed = any(s["image"].lower().startswith(p.lower()) for p in ac["allow_paths"]) or (ac["allow_signed"] and s["signed"])
    if not allowed:
        mode = ac["mode"]
        out.append(("prevent" if mode == "enforce" else "detect", "app control",
                    f"event {8004 if mode == 'enforce' else 8003}: {s['image']} {'blocked' if mode == 'enforce' else 'would be blocked'}"))
    if 4688 in pol["log_forwarding"]["event_ids"]:
        out.append(("visible", "logging", f"4688 forwarded: {s.get('cmdline', s['image'])[:60]}"))
    return out


def file_write(pol: dict, s: dict) -> list[tuple[str, str, str]]:
    av = pol["antimalware"]
    excluded = next((e for e in av["exclusions"] if fnmatch(s["path"].lower(), e.lower() + "*")), None)
    if not av["realtime"] or not s["sig_known"]:
        return []
    if excluded:
        return [("note", "antimalware", f"path excluded by '{excluded}' - not scanned")]
    return [("prevent", "antimalware", f"Defender event 1116/1117: LAB.Loader.A quarantined {s['path']}")]


def event(pol: dict, s: dict) -> list[tuple[str, str, str]]:
    out = []
    asr = pol["attack_surface_reduction"]
    if s["event_id"] == 10 and "TargetImage=lsass.exe" in s["detail"]:
        mode = asr["block_lsass_credential_theft"]
        out.append(("prevent" if mode == "block" else "detect", "ASR",
                    f"Defender event {1121 if mode == 'block' else 1122}: LSASS credential theft rule ({mode})"))
    fwd = s["event_id"] in pol["log_forwarding"]["event_ids"]
    for r in pol["hids_rules"]:
        if r["event_id"] != s["event_id"] or ("match" in r and r["match"] not in s["detail"]):
            continue
        if not r["enabled"]:
            out.append(("note", "HIDS", f"rule {r['id']} matches but is disabled"))
        elif not fwd:
            out.append(("note", "HIDS", f"rule {r['id']} enabled but event {s['event_id']} is not forwarded - it can never fire"))
        else:
            out.append(("detect", "HIDS", f"Rule: {r['id']} (level {r['level']}) -> '{r['desc']}' {s['detail'][:60]}"))
    return out


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    pol = json.loads(Path(sys.argv[1]).read_text())
    steps = json.loads(Path(sys.argv[2]).read_text())["steps"]
    handler = {"inbound": fw, "outbound": fw, "exec": execs, "file_write": file_write, "event": event}
    summary, used = [], set()
    for s in steps:
        res = handler[s["type"]](pol, s)
        prev = [lay for k, lay, _ in res if k == "prevent"]
        det = [lay for k, lay, _ in res if k == "detect"]
        if s["kind"] == "legit":
            verdict = f"BROKEN by {'+'.join(prev)}" if prev else "ALLOWED"
        else:
            verdict = "PREVENTED" if prev else "DETECTED" if det else "MISSED"
            verdict += f" ({len(prev) + len(det)} layer{'s' if len(prev) + len(det) != 1 else ''})"
        print(f"[{s['id']}] {s['desc']}: {verdict}")
        for k, lay, msg in res:
            print(f"     {k:8} {lay:12} {msg}")
        summary.append(f"{s['id']}={verdict.split(' (')[0]}")
        used.update(prev + det if s["kind"] == "attack" else [])
    print("== summary: " + " ".join(summary))
    print(f"== layers that acted on the attack chain: {', '.join(sorted(used)) or 'none'}")


if __name__ == "__main__":
    main()
