#!/usr/bin/env python3
"""Create the synthetic file share for Security+ lab 03-04 (all content is fake).

  make_share.py <dir>
"""
import os
import sys
import time
from pathlib import Path

FILES = {
    "marketing/brochure-2026.txt": ("Spring offers for all customers. Visit www.example.com", 1),
    "marketing/newsletter-list.csv": ("email,name\nlena.ortiz@example.com,Lena\nsam.okafor@example.com,Sam\n", 3),
    "invoices/2018/inv-0412.csv": ("invoice,customer,iban\n412,ACME Ltd,XX00LAB0000000000000009\n", 8),
    "invoices/2025/inv-1180.csv": ("invoice,customer,card\n1180,Mei Tanaka,4000 0012 3456 7899\n", 1),
    "hr/review-jonas.docx.txt": ("Performance review for Jonas Berg. Contact: jonas.berg@example.com", 2),
    "clinic/visit-notes-1003.txt": ("Patient 1003: diagnosis asthma, prescription inhaler.", 4),
    "clinic/kids-club-signup.csv": ("child,dob,parent_email\nNoah,2017-05-03,parent1@example.com\n", 1),
    "legal/settlement-draft.txt": ("PRIVILEGED & CONFIDENTIAL - attorney-client communication about case 22-114", 1),
    "rnd/formula-x.txt": ("TRADE SECRET - formula X mixing ratios 3:2:1", 5),
    "public/press-release.txt": ("Corp Example opens a new clinic in Springfield.", 0),
}


def main(root: str) -> int:
    now = time.time()
    for rel, (text, age_years) in FILES.items():
        p = Path(root) / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8")
        t = now - age_years * 365.25 * 86400
        os.utime(p, (t, t))
    print(f"created {len(FILES)} files in {root}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "share"))
