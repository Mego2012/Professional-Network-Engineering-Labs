#!/usr/bin/env python3
"""Build the reported-phish mailbox for lab 02-08 (seven synthetic .eml files, stdlib only).

All domains are reserved example domains, attachments are inert placeholders.
Usage: python3 build_mailbox.py [outdir]
"""
from __future__ import annotations

import io
import sys
import zipfile
from email.message import EmailMessage
from pathlib import Path


def msg(frm, to, subject, auth, html, reply_to=None, return_path=None, extra=None):
    m = EmailMessage()
    m["Return-Path"] = return_path or frm.split("<")[-1].rstrip(">")
    m["Authentication-Results"] = f"mx1.corp.example.com; {auth}"
    m["From"], m["To"], m["Subject"] = frm, to, subject
    if reply_to:
        m["Reply-To"] = reply_to
    for k, v in (extra or {}).items():
        m[k] = v
    m.set_content("This message requires an HTML-capable client.")
    m.add_alternative(html, subtype="html")
    return m


def docm_bytes() -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("[Content_Types].xml", "<Types ContentType='application/vnd.ms-word.document.macroEnabled.main+xml'/>")
        z.writestr("word/vbaProject.bin", "PLACEHOLDER - not real VBA. Sub AutoOpen()")
    return buf.getvalue()


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "mailbox")
    out.mkdir(exist_ok=True)
    mails = {
        "01-wire-request.eml": msg(
            '"Lena Ortiz (CEO)" <lena.ortiz@corp-example.example.net>', "cfo@corp.example.com",
            "Confidential: acquisition payment before board meeting",
            "spf=pass smtp.mailfrom=corp-example.example.net; dkim=pass header.d=corp-example.example.net; "
            "dmarc=pass header.from=corp-example.example.net",
            "<p>I need a discreet wire of 48,500 today. Reply only to me.</p>",
            reply_to="lena.private@freemail.example.org"),
        "02-design-review.eml": msg(
            '"Project Falcon PMO" <pmo@falcon-review.example.net>', "omar@corp.example.com",
            "Falcon design review - comments from your manager Sara",
            "spf=softfail smtp.mailfrom=falcon-review.example.net; dkim=none; dmarc=none",
            '<p>Sara left comments on your Falcon diagram.</p>'
            '<a href="https://sso-corp.example.net/login?u=omar">https://sso.corp.example.com/review</a>'),
        "03-benefits.eml": msg(
            '"HR Benefits" <benefits@hr-notice.example.org>', "all-staff@corp.example.com",
            "Action required: confirm 2027 benefits",
            "spf=pass smtp.mailfrom=hr-notice.example.org; dkim=pass header.d=hr-notice.example.org; dmarc=pass header.from=hr-notice.example.org",
            "<p>Scan the QR code in the attached PDF with your phone to confirm.</p>",
            extra={"X-Gateway-QR-Decoded": "https://benefits-portal.example.net/c?id=all-staff"}),
        "04-purchase-order.eml": msg(
            '"Procurement" <po@supplier-orders.example.com>', "ap-team@corp.example.com",
            "PO 7781 attached",
            "spf=fail smtp.mailfrom=supplier-orders.example.com; dkim=fail header.d=supplier-orders.example.com; dmarc=fail",
            "<p>Please see the attached order and enable editing.</p>"),
        "05-crm-renewal.eml": msg(
            '"CRM Billing" <billing@crm-saas.example.com>', "it@corp.example.com",
            "Your CRM subscription renewal",
            "spf=pass smtp.mailfrom=crm-saas.example.com; dkim=pass header.d=crm-saas.example.com; dmarc=pass header.from=crm-saas.example.com",
            '<p>Your invoice is available.</p><a href="https://crm-saas.example.com/billing">Open billing</a>'),
        "06-shared-file.eml": msg(
            '"Mark (Northwind Logistics)" <mark@northwind.example.com>', "omar@corp.example.com",
            "Mark shared 'Delivery schedule Q1' with you",
            "spf=pass smtp.mailfrom=northwind.example.com; dkim=pass header.d=northwind.example.com; dmarc=pass header.from=northwind.example.com",
            '<p>Mark shared a file with you.</p><a href="https://northwind-share.example.org/doc/q1">Open in SharePoint</a>'
            '<p>Also: our printer technician will visit your office tomorrow at 08:00.</p>'),
        "07-password-expiry.eml": msg(
            '"IT Service Desk" <servicedesk@corp.example.com>', "li@corp.example.com",
            "Your password expires today",
            "spf=pass smtp.mailfrom=mailer.example.net; dkim=none; dmarc=fail header.from=corp.example.com",
            '<p>Keep your current password.</p><a href="https://corp.example.com.keep-pass.example.net/">https://corp.example.com/keep</a>',
            return_path="bounce@mailer.example.net"),
    }
    mails["03-benefits.eml"].add_attachment(b"%PDF-1.7\n% placeholder with an image of a QR code\n%%EOF\n",
                                            maintype="application", subtype="pdf", filename="benefits-2027.pdf")
    mails["04-purchase-order.eml"].add_attachment(docm_bytes(), maintype="application", subtype="msword", filename="PO-7781.doc")
    for name, m in mails.items():
        (out / name).write_bytes(bytes(m))
    print(f"wrote {len(mails)} messages to {out}/")


if __name__ == "__main__":
    main()
