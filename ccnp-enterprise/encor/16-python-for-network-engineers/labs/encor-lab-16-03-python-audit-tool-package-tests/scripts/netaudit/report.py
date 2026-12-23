"""Build, validate and serialise the JSON report."""
from __future__ import annotations

import json
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

from jsonschema import Draft202012Validator

from netaudit import __version__
from netaudit.model import Finding

SCHEMA_DIR = Path(__file__).resolve().parent.parent / "schemas"


def load_schema(name: str) -> dict:
    return json.loads((SCHEMA_DIR / name).read_text(encoding="utf-8"))


def validate(document: dict, schema_name: str) -> list[str]:
    validator = Draft202012Validator(load_schema(schema_name))
    return [f"{'/'.join(map(str, e.absolute_path)) or '<root>'}: {e.message}" for e in validator.iter_errors(document)]


def build_report(devices: list[str], findings: list[Finding], generated: datetime | None = None) -> dict:
    by_device = {name: [f.to_dict() for f in findings if f.device == name] for name in sorted(devices)}
    counts = Counter(f.severity.name for f in findings)
    return {
        "tool": "netaudit",
        "version": __version__,
        "generated": (generated or datetime.now(timezone.utc)).isoformat(timespec="seconds"),
        "summary": {
            "devices": len(devices),
            "compliant": sorted(d for d, items in by_device.items() if not items),
            "findings": {sev: counts.get(sev, 0) for sev in ("HIGH", "MEDIUM", "LOW")},
        },
        "devices": by_device,
    }


def dumps(report: dict) -> str:
    return json.dumps(report, indent=2, sort_keys=False) + "\n"
