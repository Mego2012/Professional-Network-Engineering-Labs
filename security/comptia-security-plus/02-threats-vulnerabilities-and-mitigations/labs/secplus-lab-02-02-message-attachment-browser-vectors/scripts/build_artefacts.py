#!/usr/bin/env python3
"""Build a pack of SAFE, synthetic lure artefacts for threat-vector recognition (stdlib only).

Nothing here is executable malware: macros are plain text placeholders, scripts only echo a
lab string, all links point to reserved example domains. Output: ./artefacts/
"""
from __future__ import annotations

import json
import zipfile
from pathlib import Path

OUT = Path("artefacts")
LAB_CMD = "powershell -nop -c \"echo LAB-ONLY-DO-NOT-RUN\""


def main() -> None:
    OUT.mkdir(exist_ok=True)
    (OUT / "invoice-0412.eml").write_text(
        "Return-Path: <billing@examp1e-payments.example.net>\n"
        "Received: from mx.examp1e-payments.example.net (198.51.100.77) by mx1.corp.example.com\n"
        "Authentication-Results: mx1.corp.example.com; spf=fail smtp.mailfrom=examp1e-payments.example.net; "
        "dkim=none; dmarc=fail header.from=example-payments.example.com\n"
        "From: \"Example Payments\" <billing@example-payments.example.com>\n"
        "Reply-To: <payments.desk@freemail.example.org>\n"
        "To: ap-team@corp.example.com\nSubject: URGENT: overdue invoice 0412 - account suspension today\n"
        "MIME-Version: 1.0\nContent-Type: text/html\n\n"
        "<p>Your account will be suspended in 2 hours.</p>"
        "<img src=\"https://track.example.net/p.gif?u=ap-team\" width=1 height=1>"
        "<a href=\"https://login-microsoft.example.net/invoice\">View invoice on SharePoint</a>\n",
        encoding="utf-8")
    (OUT / "messages.json").write_text(json.dumps([
        {"channel": "sms", "from": "+1-555-0100", "text": "Parcel held. Pay 1.99 fee: https://parcel-fee.example.net/x"},
        {"channel": "rcs", "from": "Verified Bank (unverified sender)", "text": "Card locked, call 555-0199 now"},
        {"channel": "im", "from": "ceo.personal@chat.example.org", "text": "In a meeting, buy 5 gift cards, send codes"},
        {"channel": "collaboration", "from": "External: it-helpdesk (guest)", "text": "Teams update required: open https://teams-update.example.net"},
        {"channel": "collaboration", "from": "anna@corp.example.com", "text": "Agenda for Monday is in the shared folder"},
    ], indent=1), encoding="utf-8")
    (OUT / "qr-payload.txt").write_text("https://wifi-portal.example.net/login?next=corp-sso\n", encoding="utf-8")
    (OUT / "verify-human.html").write_text(
        "<html><body><h3>Verify you are human</h3><p>Press Win+R, paste (Ctrl+V) and press Enter.</p>"
        f"<script>navigator.clipboard.writeText('{LAB_CMD}');</script></body></html>\n", encoding="utf-8")
    (OUT / "logo.svg").write_text(
        "<svg xmlns='http://www.w3.org/2000/svg'><script>location='https://login-microsoft.example.net'</script></svg>\n",
        encoding="utf-8")
    (OUT / "contract.rtf").write_text(
        "{\\rtf1\\ansi Contract draft {\\object\\objemb\\objupdate{\\*\\objclass Package}"
        "{\\*\\objdata 0105000002000000}}}\n", encoding="utf-8")
    (OUT / "statement.pdf").write_text(
        "%PDF-1.7\n1 0 obj << /Type /Catalog /OpenAction 2 0 R >> endobj\n"
        "2 0 obj << /S /JavaScript /JS (app.alert('LAB-ONLY')) >> endobj\n"
        "3 0 obj << /Type /EmbeddedFile >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n", encoding="latin-1")
    with zipfile.ZipFile(OUT / "budget.docm", "w") as z:
        z.writestr("[Content_Types].xml",
                   "<Types><Override PartName='/word/document.xml' "
                   "ContentType='application/vnd.ms-word.document.macroEnabled.main+xml'/></Types>")
        z.writestr("word/document.xml", "<w:document>Enable content to view the budget</w:document>")
        z.writestr("word/vbaProject.bin", "PLACEHOLDER - not a real VBA project. Sub AutoOpen() Shell(...)")
    with zipfile.ZipFile(OUT / "report.docx", "w") as z:
        z.writestr("[Content_Types].xml", "<Types><Override PartName='/word/document.xml' "
                   "ContentType='application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml'/></Types>")
        z.writestr("word/document.xml", "<w:document>Quarterly report</w:document>")
    (OUT / "extension-manifest.json").write_text(json.dumps({
        "manifest_version": 3, "name": "PDF Converter Pro (sample)", "version": "2.1",
        "permissions": ["cookies", "webRequest", "scripting", "storage", "clipboardRead"],
        "host_permissions": ["<all_urls>"]}, indent=1), encoding="utf-8")
    (OUT / "cookies.txt").write_text(
        "# name\tdomain\tsecure\thttponly\tsamesite\tvalue\n"
        "SESSIONID\tapp.corp.example.com\tfalse\tfalse\tNone\tlab-session-token-1\n"
        "prefs\tapp.corp.example.com\ttrue\tfalse\tLax\ttheme=dark\n"
        "auth\tsso.corp.example.com\ttrue\ttrue\tStrict\tlab-session-token-2\n", encoding="utf-8")
    (OUT / "proxy.log").write_text("\n".join(
        f"2026-12-{d:02d}T09:{m:02d}:00Z {u} GET https://{h}{path} referer={ref}"
        for d, m, u, h, path, ref in [
            (14, 5, "anna", "industry-news.example.org", "/", "-"),
            (14, 5, "anna", "cdn-stats.example.net", "/s.js", "industry-news.example.org"),
            (14, 9, "omar", "industry-news.example.org", "/", "-"),
            (14, 9, "omar", "cdn-stats.example.net", "/s.js", "industry-news.example.org"),
            (15, 2, "li", "industry-news.example.org", "/", "-"),
            (15, 2, "li", "cdn-stats.example.net", "/s.js", "industry-news.example.org"),
            (15, 3, "li", "weather.example.com", "/", "-")]) + "\n", encoding="utf-8")
    (OUT / "physical-access.csv").write_text(
        "time,badge,holder,type,door,result,note\n"
        "2026-12-14T08:01,B-1001,anna,employee,HQ-MAIN,granted,\n"
        "2026-12-14T08:40,V-0042,visitor (escort omar),visitor,HQ-MAIN,granted,escort ended 10:00\n"
        "2026-12-14T12:15,V-0042,visitor (escort omar),visitor,SERVER-ROOM,denied,\n"
        "2026-12-14T21:30,C-0310,contractor (HVAC),contractor,HQ-LOADING,granted,contract ended 2026-11-30\n"
        "2026-12-14T21:31,FP-READER,server-room,biometric,SERVER-ROOM,granted,fallback PIN used\n", encoding="utf-8")
    print(f"built {len(list(OUT.iterdir()))} artefacts in {OUT}/")


if __name__ == "__main__":
    main()
