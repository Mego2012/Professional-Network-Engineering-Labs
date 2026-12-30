#!/usr/bin/env python3
"""Author a STIX 2.1 bundle from analyst observations (CSV) - standard library only.

IDs are UUIDv5 derived from the content, so re-running produces the same bundle (stable for sharing and diffing).
Marking: TLP:AMBER (STIX 2.1 predefined TLP 1.0 marking definition).
Usage: python3 stix_author.py data/observations.csv > bundle.json
"""
from __future__ import annotations

import csv
import json
import sys
import uuid
from datetime import datetime, timedelta, timezone

NS = uuid.UUID("6f0d3c3a-2b1e-4c55-9c1a-1a2b3c4d5e6f")  # lab namespace for deterministic ids
TLP_AMBER = "marking-definition--f88d31f6-486f-44da-b317-01333bde0b82"
NOW = datetime(2026, 12, 1, 8, 0, tzinfo=timezone.utc)  # fixed so the lab output is reproducible


def sid(kind: str, key: str) -> str:
    return f"{kind}--{uuid.uuid5(NS, kind + key)}"


def ts(d: datetime) -> str:
    return d.strftime("%Y-%m-%dT%H:%M:%S.000Z")


def main(path: str) -> int:
    ident = {"type": "identity", "spec_version": "2.1", "id": sid("identity", "corp-soc"), "created": ts(NOW),
             "modified": ts(NOW), "name": "Corp Example SOC", "identity_class": "organization"}
    campaign = {"type": "campaign", "spec_version": "2.1", "id": sid("campaign", "invoice-lure-2026-12"),
                "created": ts(NOW), "modified": ts(NOW), "name": "Invoice lure December 2026",
                "created_by_ref": ident["id"], "object_marking_refs": [TLP_AMBER]}
    objects = [ident, campaign]
    with open(path, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            value = row["value"].replace("'", "\\'")
            pattern = f"[{row['type']}:value = '{value}']" if not row["type"].startswith("file:") \
                else f"[{row['type']} = '{value}']"
            ind = {"type": "indicator", "spec_version": "2.1", "id": sid("indicator", row["value"]),
                   "created": ts(NOW), "modified": ts(NOW), "created_by_ref": ident["id"],
                   "name": row["description"], "indicator_types": ["malicious-activity"],
                   "pattern": pattern, "pattern_type": "stix", "valid_from": ts(NOW),
                   "valid_until": ts(NOW + timedelta(days=int(row["valid_days"]))),
                   "confidence": int(row["confidence"]), "object_marking_refs": [TLP_AMBER]}
            rel = {"type": "relationship", "spec_version": "2.1", "id": sid("relationship", row["value"]),
                   "created": ts(NOW), "modified": ts(NOW), "relationship_type": "indicates",
                   "source_ref": ind["id"], "target_ref": campaign["id"]}
            objects += [ind, rel]
    bundle = {"type": "bundle", "id": sid("bundle", path), "objects": objects}
    json.dump(bundle, sys.stdout, indent=2)
    print()
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1]))
