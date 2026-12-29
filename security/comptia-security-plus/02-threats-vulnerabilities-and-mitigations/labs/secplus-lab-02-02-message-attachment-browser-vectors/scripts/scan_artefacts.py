#!/usr/bin/env python3
"""Static triage of the lure artefacts: name the threat vector and the red flags (stdlib only).

Reads files only; never opens, renders or executes them. Usage: python3 scan_artefacts.py artefacts/
"""
from __future__ import annotations

import json
import re
import sys
import zipfile
from pathlib import Path

PDF_KEYS = ["/JavaScript", "/JS", "/OpenAction", "/AA", "/Launch", "/EmbeddedFile", "/URI"]
RTF_KEYS = ["\\object", "\\objdata", "\\objupdate", "\\objemb"]
RISKY_PERMS = {"cookies", "webRequest", "scripting", "clipboardRead", "<all_urls>", "debugger", "nativeMessaging"}
SE_WORDS = re.compile(r"(?i)urgent|suspend|today|gift card|locked|call .* now|update required|fee")


def flags_for(p: Path) -> tuple[str, list[str]]:
    data = p.read_bytes()
    text = data.decode("latin-1")
    suf = p.suffix.lower()
    if suf == ".eml":
        f = [m.group(0) for m in re.finditer(r"(spf|dkim|dmarc)=(fail|none|softfail)", text)]
        frm = re.search(r"^From:.*@([\w.-]+)", text, re.M).group(1)
        rep = re.search(r"^Reply-To:.*@([\w.-]+)", text, re.M)
        if rep and rep.group(1) != frm:
            f.append(f"reply-to domain {rep.group(1)} != from domain {frm}")
        if 'width=1 height=1' in text:
            f.append("remote 1x1 image (tracking pixel, embedded content)")
        for txt_href in re.finditer(r'href="https?://([^/"]+)[^"]*">([^<]+)<', text):
            f.append(f"link text '{txt_href.group(2)}' -> host {txt_href.group(1)}")
        if SE_WORDS.search(text):
            f.append("urgency / pressure language")
        return "message-based: email", f
    if suf == ".pdf":
        return "attachment-based: PDF", [f"{k} x{text.count(k)}" for k in PDF_KEYS if k in text]
    if suf == ".rtf":
        return "attachment-based: RTF", [k for k in RTF_KEYS if k in text]
    if suf in (".docm", ".docx"):
        with zipfile.ZipFile(p) as z:
            names = z.namelist()
            ct = z.read("[Content_Types].xml").decode()
        f = []
        if any(n.endswith("vbaProject.bin") for n in names):
            f.append("vbaProject.bin present (embedded macros)")
        if "macroEnabled" in ct:
            f.append("macro-enabled content type")
        return "attachment-based: Office document", f
    if suf == ".svg":
        return "image-based: embedded content (SVG)", ["<script> inside image"] if "<script" in text else []
    if suf == ".html":
        f = []
        if "clipboard.writeText" in text:
            f.append("page writes to the clipboard")
        if re.search(r"Win\+R|Ctrl\+V", text):
            f.append("asks user to paste into Run dialog (fake CAPTCHA / 'ClickFix' style)")
        return "image-based: CAPTCHA lure / browser-based: JavaScript", f
    if p.name == "qr-payload.txt":
        url = text.strip()
        host = re.match(r"https?://([^/]+)", url).group(1)
        return "image-based: QR code", [f"decoded URL host {host} is not corp.example.com", "QR hides the URL from the user"]
    if p.name == "extension-manifest.json":
        m = json.loads(text)
        perms = set(m.get("permissions", [])) | set(m.get("host_permissions", []))
        return "browser-based: extension", [f"risky permission {x}" for x in sorted(perms & RISKY_PERMS)]
    if p.name == "cookies.txt":
        f = []
        for line in text.splitlines():
            if line.startswith("#") or not line.strip():
                continue
            name, dom, sec, http, ss, _ = line.split("\t")
            miss = [n for n, ok in (("Secure", sec == "true"), ("HttpOnly", http == "true"),
                                    ("SameSite", ss in ("Lax", "Strict"))) if not ok]
            if miss and name.lower() in ("sessionid", "auth"):
                f.append(f"session cookie {name}@{dom} missing {', '.join(miss)} (session-token theft risk)")
        return "browser-based: cookies / session tokens", f
    if p.name == "messages.json":
        f = []
        for m in json.loads(text):
            hit = SE_WORDS.search(m["text"])
            ext = "External" in m["from"] or "corp.example.com" not in m["from"]
            if hit and ext:
                f.append(f"{m['channel']}: '{m['text'][:45]}...' from {m['from']}")
        return "message-based: SMS / RCS / IM / collaboration", f
    if p.name == "proxy.log":
        hits: dict[str, set[str]] = {}
        for line in text.splitlines():
            user, url, ref = line.split()[1], line.split()[3], line.split()[4]
            if ref != "referer=-":
                hits.setdefault(f"{ref[8:]} loads {url}", set()).add(user)
        return "human-based: watering hole", [f"{k} for users {sorted(v)}" for k, v in hits.items() if len(v) >= 3]
    if p.name == "physical-access.csv":
        f = []
        for row in text.splitlines()[1:]:
            t, badge, holder, typ, door, res, note = row.split(",")
            if typ == "visitor" and "escort ended" in note:
                f.append(f"{badge} visitor badge ({note}): any later use is unescorted")
            if typ == "visitor" and res == "denied":
                f.append(f"{badge} visitor tried {door} at {t}")
            if typ == "contractor" and "ended" in note:
                f.append(f"{badge} contractor badge used after {note} at {t}")
            if typ == "biometric" and "fallback" in note:
                f.append(f"biometric reader on {door} accepted {note} at {t} (one minute after contractor entry)")
        return "human-based: visitor / contractor / biometric", f
    return "unknown", []


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else "artefacts")
    for p in sorted(root.iterdir()):
        vector, flags = flags_for(p)
        verdict = "SUSPICIOUS" if flags else "no static red flags"
        print(f"{p.name:<24} {vector}\n  -> {verdict}")
        for fl in flags:
            print(f"     - {fl}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
