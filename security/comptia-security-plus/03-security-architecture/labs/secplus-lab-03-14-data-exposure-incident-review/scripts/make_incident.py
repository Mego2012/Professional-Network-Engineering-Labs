#!/usr/bin/env python3
"""Build the synthetic evidence bundle for Security+ lab 03-14 (deterministic; all people and numbers are fake).

  make_incident.py <evidence-dir>

Creates bucket/ (the exposed storage contents), logs/ (storage access, DLP, endpoint USB, IAM) and policy.yaml.
"""
from __future__ import annotations

import base64
import csv
import hashlib
import hmac
import json
import random
import sys
from pathlib import Path

FIRST = ["Lena", "Sam", "Mei", "Jonas", "Amira", "Tomas", "Noah", "Ines", "Ravi", "Olga"]
LAST = ["Ortiz", "Okafor", "Tanaka", "Berg", "Haddad", "Novak", "Silva", "Rao"]


def luhn_complete(prefix: str) -> str:
    digits = [int(c) for c in prefix]
    for check in range(10):
        ds = (digits + [check])[::-1]
        if sum(d if i % 2 == 0 else (d * 2 - 9 if d * 2 > 9 else d * 2) for i, d in enumerate(ds)) % 10 == 0:
            return prefix + str(check)
    raise ValueError


def main(root: Path) -> int:
    rnd = random.Random(1403)  # noqa: S311 - synthetic data
    b, lg = root / "bucket", root / "logs"
    b.mkdir(parents=True, exist_ok=True)
    lg.mkdir(parents=True, exist_ok=True)
    with open(b / "customers-export-2026-11.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["customer_id", "name", "email", "dob", "card_number", "country"])
        for i in range(120):
            y = 2011 + rnd.randint(0, 3) if i % 15 == 0 else rnd.randint(1950, 2004)
            w.writerow([f"C{5000 + i}", f"{rnd.choice(FIRST)} {rnd.choice(LAST)}", f"cust{i}@example.com",
                        f"{y}-{rnd.randint(1, 12):02d}-{rnd.randint(1, 28):02d}",
                        luhn_complete("4000" + "".join(str(rnd.randint(0, 9)) for _ in range(11))), "DE"])
    with open(b / "claims-2019.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["claim_id", "customer_id", "diagnosis", "amount", "closed"])
        for i in range(40):
            w.writerow([f"K{900 + i}", f"C{5000 + rnd.randint(0, 119)}",
                        rnd.choice(["fracture", "asthma", "dental surgery"]), rnd.randint(100, 5000), "2019-06-30"])
    key = bytes(rnd.getrandbits(8) for _ in range(32))
    vault = {}
    with open(b / "loyalty-tokens.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["customer_id", "iban_token"])
        for i in range(30):
            iban = f"XX{rnd.randint(10, 99)}LAB{rnd.randint(10**13, 10**14 - 1)}"
            tok = "tok_" + hmac.new(key, iban.encode(), hashlib.sha256).hexdigest()[:16]
            vault[tok] = iban
            w.writerow([f"C{5000 + i}", tok])
    (b / "token-vault-backup.json").write_text(json.dumps(
        {"note": "nightly vault backup - do not share", "key_b64": base64.b64encode(key).decode(), "map": vault}, indent=1))
    (b / "roadmap-2027.txt").write_text("INTERNAL - product roadmap 2027: launch of the Orion pricing engine in Q2.\n")
    (b / "litigation-hold-22-114.txt").write_text("Legal hold notice for case 22-114 - preserve all e-mails of the sales team.\n")
    (lg / "storage-access.log").write_text("""2026-11-28T16:02:11Z PUT  exports-tmp/customers-export-2026-11.csv  user=r.novak  src=10.40.10.23
2026-11-28T16:03:40Z ACL  exports-tmp  set=public-read  user=r.novak  src=10.40.10.23
2026-11-28T16:05:02Z PUT  exports-tmp/token-vault-backup.json  user=svc-vault-backup  src=10.40.100.31
2026-11-29T02:14:55Z LIST exports-tmp  user=anonymous  src=198.51.100.77
2026-11-29T02:15:03Z GET  exports-tmp/customers-export-2026-11.csv  user=anonymous  src=198.51.100.77
2026-11-29T02:15:09Z GET  exports-tmp/token-vault-backup.json  user=anonymous  src=198.51.100.77
2026-11-29T02:15:12Z GET  exports-tmp/loyalty-tokens.csv  user=anonymous  src=198.51.100.77
2026-11-29T02:15:20Z GET  exports-tmp/claims-2019.csv  user=anonymous  src=198.51.100.77
2026-12-02T09:30:00Z ACL  exports-tmp  set=private  user=secops  src=10.40.99.8
""")
    (lg / "dlp.log").write_text("""2026-11-28T15:58:30Z endpoint=LT-7731 user=r.novak action=export file=customers-export-2026-11.csv label=NONE verdict=ALLOW reason="no label; content inspection disabled for .csv exports (performance exception 2025-14)"
2026-11-28T16:01:12Z endpoint=LT-7731 user=r.novak action=copy dest=USB(Kingston-8GB) file=customers-export-2026-11.csv label=NONE verdict=ALLOW reason="USB allowed for marketing group"
""")
    (lg / "iam.csv").write_text("""principal,role,bucket_permissions,data_role
r.novak,marketing analyst,"read,write,set-acl",data operator
svc-vault-backup,service,"write",custodian (automated)
mei.tanaka,head of marketing,"read",data owner (customer data)
secops,security operations,"read,set-acl",-
""")
    (lg / "geo.txt").write_text("bucket exports-tmp region: us-east (company policy: customer data in eu-central only)\n")
    (root / "policy.yaml").write_text("""retention_years: {claims: 6, customer_exports: 0.1}
masking: "card numbers masked in the CRM user interface (first 6 / last 4)"
labels_required_for: [confidential, restricted]
""")
    print(f"evidence bundle written to {root}")
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1] if len(sys.argv) > 1 else "evidence")))
