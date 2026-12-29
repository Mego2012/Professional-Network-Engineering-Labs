#!/usr/bin/env python3
"""Reported-phish triage: authentication alignment, link/QR/attachment analysis, physical correlation.

Usage: python3 phish_triage.py --config ../config/good.json --mailbox mailbox --data ../data
"""
from __future__ import annotations

import argparse
import csv
import email
import io
import json
import re
import sys
import zipfile
from datetime import datetime, timedelta, timezone
from email import policy
from pathlib import Path


def org_domain(d: str) -> str:
    return ".".join(d.lower().split(".")[-3:])          # lab simplification: example.<tld> registrable domains


def analyse(path: Path, cfg: dict) -> tuple[int, list[str]]:
    m = email.message_from_bytes(path.read_bytes(), policy=policy.default)
    flags, score = [], 0
    ar = m.get("Authentication-Results", "")
    frm_addr = m.get(cfg["identity_header"], "")
    frm_dom = re.search(r"@([\w.-]+)", frm_addr).group(1).lower()
    dmarc_pass = "dmarc=pass" in ar
    if not dmarc_pass:
        flags.append("DMARC not pass")
        score += 2
    own = cfg["own_domain"]
    if frm_dom == own and not dmarc_pass:
        flags.append(f"exact-domain spoof: claims {own} but DMARC fails")
        score += 3
    disp = re.match(r'"?([^"<]+)"?\s*<', m["From"])
    if disp and re.search(r"(?i)ceo|cfo|it|hr|corp", disp.group(1)) and org_domain(frm_dom) != org_domain(own):
        if any(t in frm_dom for t in cfg["lookalike_tokens"]):
            flags.append(f"look-alike of {own}: {frm_dom}")
            score += 3
    rt = m.get("Reply-To")
    rt_dom = re.search(r"@([\w.-]+)", rt).group(1) if rt else ""
    if rt_dom and rt_dom != frm_dom:
        flags.append(f"Reply-To diverts to {rt_dom}")
        score += 2
    body = m.get_body(preferencelist=("html", "plain")).get_content()
    links = re.findall(r'href="([^"]+)"', body) if cfg["parse_html_hrefs"] else re.findall(r">(https?://[^<]+)<", body)
    if cfg["use_qr_header"] and m.get("X-Gateway-QR-Decoded"):
        links.append(m["X-Gateway-QR-Decoded"])
        flags.append("QR code in attachment (quishing)")
        score += 1
    for u in links:
        host = re.match(r"https?://([^/]+)", u).group(1).lower()
        if not any(host == a or host.endswith("." + a) for a in cfg["allowed_link_domains"]):
            flags.append(f"link to {host}")
            score += 2
    for part in m.iter_attachments():
        name, data = part.get_filename() or "", part.get_content()
        data = data if isinstance(data, bytes) else data.encode()
        if cfg["inspect_attachment_content"] and data[:2] == b"PK":
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                if any(n.endswith("vbaProject.bin") for n in z.namelist()):
                    flags.append(f"{name}: macro-enabled OOXML disguised as .{name.rsplit('.', 1)[-1]}")
                    score += 3
        elif name.lower().endswith((".docm", ".xlsm")):
            flags.append(f"{name}: macro extension")
            score += 3
    if re.search(r"(?i)discreet|today|urgent|action required|reply only", body + m["Subject"]):
        flags.append("pressure / secrecy language")
        score += 1
    return score, flags


def physical(data: Path, cfg: dict) -> list[str]:
    off = timedelta(hours=cfg["badge_utc_offset_hours"])
    badges = []
    for r in csv.DictReader(open(data / "badge-local.csv", encoding="utf-8")):
        t = datetime.fromisoformat(r["local_time"]).replace(tzinfo=timezone(off)).astimezone(timezone.utc)
        badges.append((t, r))
    out = []
    for c in csv.DictReader(open(data / "cctv-notes-utc.csv", encoding="utf-8")):
        tc = datetime.fromisoformat(c["utc_time"].replace("Z", "+00:00"))
        near = [r for t, r in badges if abs((t - tc).total_seconds()) <= 120 and r["door"] == c["door"]]
        for r in near:
            out.append(f"{c['utc_time']} {c['door']}: badge {r['badge']} ({r['holder']}) + CCTV '{c['note']}'")
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--config", required=True)
    ap.add_argument("--mailbox", required=True)
    ap.add_argument("--data", required=True)
    a = ap.parse_args()
    cfg = json.load(open(a.config, encoding="utf-8"))
    print("== Reported messages ==")
    for p in sorted(Path(a.mailbox).glob("*.eml")):
        s, f = analyse(p, cfg)
        verdict = "MALICIOUS" if s >= cfg["malicious_threshold"] else "suspicious" if s > 0 else "clean"
        print(f"{p.name:<24} score={s:<3} {verdict}")
        for x in f:
            print(f"    - {x}")
    print("\n== Physical correlation (badge vs CCTV, UTC) ==")
    hits = physical(Path(a.data), cfg)
    print("\n".join(hits) if hits else "no correlated events")
    return 0


if __name__ == "__main__":
    sys.exit(main())
