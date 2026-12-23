"""Command line: python3 -m netaudit [--live HOST ...] [--policy FILE] [--fail-on HIGH] [-o report.json]

Exit codes: 0 no finding at or above --fail-on, 1 findings at or above it, 2 input or validation error.
"""
from __future__ import annotations

import argparse
import json
import logging
from pathlib import Path

from netaudit import collect, report
from netaudit.model import Severity
from netaudit.parser import ParseError, parse_config
from netaudit.rules import run_rules

HERE = Path(__file__).resolve().parent.parent
LOG = logging.getLogger("netaudit")


def load_policy(path: Path | None) -> dict | None:
    if path is None:
        return None
    policy = json.loads(path.read_text(encoding="utf-8"))
    errors = report.validate(policy, "policy.schema.json")
    if errors:
        raise ValueError(f"{path} is not a valid policy: " + "; ".join(errors))
    return policy


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="netaudit", description="Configuration compliance audit")
    parser.add_argument("--configs", type=Path, default=HERE / "fixtures" / "running",
                        help="directory of saved running-configs (*.txt), offline mode")
    parser.add_argument("--live", nargs="+", metavar="HOST", help="collect over SSH instead (needs netmiko)")
    parser.add_argument("--policy", type=Path, default=HERE / "policy" / "baseline-policy.json")
    parser.add_argument("--fail-on", choices=[s.name for s in Severity], default="HIGH")
    parser.add_argument("-o", "--output", type=Path, help="write the JSON report here")
    parser.add_argument("-v", "--verbose", action="store_true")
    args = parser.parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.WARNING,
                        format="%(levelname)s %(name)s: %(message)s")

    try:
        policy = load_policy(args.policy)
        texts = collect.from_devices(args.live) if args.live else collect.from_directory(args.configs)
        configs = [parse_config(text) for text in texts.values()]
    except (OSError, ValueError, ParseError) as exc:
        LOG.error("%s", exc)
        return 2

    findings = [f for cfg in configs for f in run_rules(cfg, policy)]
    doc = report.build_report([c.hostname for c in configs], findings)
    schema_errors = report.validate(doc, "report.schema.json")
    if schema_errors:
        LOG.error("report does not match its schema: %s", schema_errors)
        return 2

    for f in findings:
        print(f"{f.device:<6}{f.rule_id:<9}{f.severity.name:<7}{f.message}")
    print(f"{len(configs)} device(s), {len(findings)} finding(s), compliant: {', '.join(doc['summary']['compliant']) or 'none'}")
    if args.output:
        args.output.write_text(report.dumps(doc), encoding="utf-8")
    threshold = Severity[args.fail_on]
    return 1 if any(f.severity >= threshold for f in findings) else 0
