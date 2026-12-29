#!/usr/bin/env python3
"""Decode the MIME attachments of an .eml file exported from a PCAP (Wireshark: File > Export Objects > IMF).

Usage: python3 extract_eml_attachments.py "Invoice 4471.eml" -d attachments/
Prints the header fields an analyst checks first and the SHA-256 of every attachment.
"""
from __future__ import annotations

import argparse
import email
import hashlib
import pathlib
from email import policy


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("eml")
    ap.add_argument("-d", "--dest", default="attachments")
    args = ap.parse_args()
    msg = email.message_from_bytes(pathlib.Path(args.eml).read_bytes(), policy=policy.default)
    for h in ("From", "To", "Subject", "Date", "Message-ID", "Return-Path", "Reply-To"):
        if msg[h]:
            print(f"{h + ':':12} {msg[h]}")
    dest = pathlib.Path(args.dest)
    dest.mkdir(parents=True, exist_ok=True)
    for part in msg.iter_attachments():
        name = pathlib.Path(part.get_filename() or "unnamed.bin").name  # never trust a path in a filename
        data = part.get_payload(decode=True) or b""
        (dest / name).write_bytes(data)
        print(f"attachment  {name}  {len(data)} bytes  sha256={hashlib.sha256(data).hexdigest()}")


if __name__ == "__main__":
    main()
