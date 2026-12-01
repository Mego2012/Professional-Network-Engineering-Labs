#!/usr/bin/env python3
"""Audit Cisco IOS / IOS-XE configurations against a YAML compliance policy.

Rule types (see policy.yml):
  required         an exact global line must be present        (service password-encryption)
  forbidden        an exact global line must be absent         (ip http server)
  required_regex   a regex must match somewhere (multiline)    (^logging host \\S+)
  forbidden_regex  a regex must not match anywhere             (^snmp-server community \\S+ RW)
  child_required   every block whose parent matches `parent` must contain a child matching `child`
  child_forbidden  no block whose parent matches `parent` may contain a child matching `child`

Configs come from files (*.cfg / *.txt in --configs) or, with --inventory, from
devices over SSH via Netmiko (read-only `show running-config`).

Reports: CSV, Markdown and JSON in --output-dir. Exit code 0 = compliant,
1 = at least one failure at or above --fail-on severity, 2 = usage/policy error.
"""
from __future__ import annotations

import argparse
import csv
import json
import logging
import os
import re
import sys
from dataclasses import asdict, dataclass
from pathlib import Path

import yaml

LOG = logging.getLogger("config_audit")
SEVERITIES = ["low", "medium", "high", "critical"]
RULE_TYPES = {"required", "forbidden", "required_regex", "forbidden_regex", "child_required", "child_forbidden"}
EXIT_OK, EXIT_FAIL, EXIT_USAGE = 0, 1, 2


class PolicyError(ValueError):
    """Invalid policy file."""


@dataclass
class Rule:
    id: str
    description: str
    type: str
    severity: str = "medium"
    pattern: str = ""
    parent: str = ""
    child: str = ""
    remediation: str = ""


@dataclass
class Finding:
    device: str
    rule_id: str
    severity: str
    status: str          # PASS / FAIL
    description: str
    detail: str
    remediation: str


def load_policy(path: Path) -> list[Rule]:
    data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    rules = []
    ids: set[str] = set()
    for raw in data.get("rules", []):
        try:
            rule = Rule(**raw)
        except TypeError as exc:
            raise PolicyError(f"{path}: bad rule {raw!r}: {exc}") from exc
        if rule.type not in RULE_TYPES:
            raise PolicyError(f"{rule.id}: unknown type '{rule.type}'")
        if rule.severity not in SEVERITIES:
            raise PolicyError(f"{rule.id}: unknown severity '{rule.severity}'")
        if rule.id in ids:
            raise PolicyError(f"duplicate rule id {rule.id}")
        if rule.type.startswith("child_") and not (rule.parent and rule.child):
            raise PolicyError(f"{rule.id}: child rules need 'parent' and 'child'")
        if not rule.type.startswith("child_") and not rule.pattern:
            raise PolicyError(f"{rule.id}: 'pattern' is required")
        for rx in (rule.parent, rule.child) if rule.type.startswith("child_") else (
                (rule.pattern,) if rule.type.endswith("_regex") else ()):
            try:
                re.compile(rx)
            except re.error as exc:
                raise PolicyError(f"{rule.id}: invalid regex {rx!r}: {exc}") from exc
        ids.add(rule.id)
        rules.append(rule)
    if not rules:
        raise PolicyError(f"{path}: no rules defined")
    return rules


def parse_blocks(config: str) -> list[tuple[str, list[str]]]:
    """Split a config into (parent line, [child lines]) using IOS indentation."""
    blocks: list[tuple[str, list[str]]] = []
    for line in config.splitlines():
        if not line.strip() or line.strip() == "!":
            continue
        if line[0] != " ":
            blocks.append((line.rstrip(), []))
        elif blocks:
            blocks[-1][1].append(line.strip())
    return blocks


def evaluate(device: str, config: str, rules: list[Rule]) -> list[Finding]:
    blocks = parse_blocks(config)
    global_lines = {parent.strip() for parent, _ in blocks}
    findings = []
    for r in rules:
        ok, detail = True, ""
        if r.type == "required":
            ok = r.pattern.strip() in global_lines
            detail = "present" if ok else f"missing: '{r.pattern}'"
        elif r.type == "forbidden":
            ok = r.pattern.strip() not in global_lines
            detail = "absent" if ok else f"found: '{r.pattern}'"
        elif r.type in ("required_regex", "forbidden_regex"):
            m = re.search(r.pattern, config, re.M)
            if r.type == "required_regex":
                ok, detail = bool(m), (f"matched: '{m.group(0).strip()}'" if m else f"no line matches /{r.pattern}/")
            else:
                ok, detail = not m, (f"found: '{m.group(0).strip()}'" if m else "no match")
        else:
            parents = [(p, kids) for p, kids in blocks if re.search(r.parent, p)]
            bad = []
            for p, kids in parents:
                has = any(re.search(r.child, k) for k in kids)
                if (r.type == "child_required" and not has) or (r.type == "child_forbidden" and has):
                    bad.append(p)
            ok = not bad
            if not parents:
                detail = f"no blocks match /{r.parent}/ (not applicable)"
            elif ok:
                detail = f"{len(parents)} block(s) compliant"
            else:
                detail = "non-compliant: " + "; ".join(bad)
        findings.append(Finding(device, r.id, r.severity, "PASS" if ok else "FAIL",
                                r.description, detail, "" if ok else r.remediation))
    return findings


def load_config_files(directory: Path) -> dict[str, str]:
    configs = {}
    for path in sorted(directory.iterdir()):
        if path.suffix.lower() in {".cfg", ".txt"} and path.is_file():
            configs[path.stem] = path.read_text(encoding="utf-8", errors="replace")
    return configs


def fetch_from_devices(inventory: Path, timeout: int) -> dict[str, str]:
    """Collect running configs over SSH (read-only). Netmiko is imported lazily."""
    import getpass

    from netmiko import ConnectHandler

    data = yaml.safe_load(inventory.read_text(encoding="utf-8")) or {}
    defaults = data.get("defaults") or {}
    user = os.environ.get("NET_USERNAME") or input("Username: ")
    pwd = os.environ.get("NET_PASSWORD") or getpass.getpass("Password: ")
    configs = {}
    for raw in data.get("devices", []):
        dev = {**defaults, **raw}
        params = {"device_type": dev.get("device_type", "cisco_ios"), "host": dev["host"],
                  "port": int(dev.get("port", 22)), "username": user, "password": pwd,
                  "conn_timeout": timeout, "auth_timeout": timeout}
        try:
            with ConnectHandler(**params) as conn:
                configs[dev["name"]] = conn.send_command("show running-config", read_timeout=timeout * 4)
        except Exception as exc:  # noqa: BLE001 - report and continue with the other devices
            LOG.error("%s: %s", dev["name"], exc)
    return configs


def write_reports(findings: list[Finding], out_dir: Path, formats: list[str]) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    written = []
    if "csv" in formats:
        p = out_dir / "compliance-report.csv"
        with p.open("w", newline="", encoding="utf-8") as fh:
            w = csv.DictWriter(fh, fieldnames=list(Finding.__dataclass_fields__))
            w.writeheader()
            for f in findings:
                w.writerow(asdict(f))
        written.append(p)
    if "json" in formats:
        p = out_dir / "compliance-report.json"
        p.write_text(json.dumps({"summary": summarize(findings), "findings": [asdict(f) for f in findings]},
                                indent=2) + "\n", encoding="utf-8")
        written.append(p)
    if "md" in formats:
        p = out_dir / "compliance-report.md"
        p.write_text(to_markdown(findings), encoding="utf-8")
        written.append(p)
    return written


def summarize(findings: list[Finding]) -> dict[str, dict[str, int | float]]:
    summary: dict[str, dict[str, int | float]] = {}
    for f in findings:
        s = summary.setdefault(f.device, {"passed": 0, "failed": 0, "score": 0.0})
        s["passed" if f.status == "PASS" else "failed"] += 1
    for s in summary.values():
        total = s["passed"] + s["failed"]
        s["score"] = round(100.0 * s["passed"] / total, 1) if total else 100.0
    return summary


def to_markdown(findings: list[Finding]) -> str:
    lines = ["# Configuration Compliance Report", "", "| Device | Passed | Failed | Score |", "|---|---|---|---|"]
    for dev, s in summarize(findings).items():
        lines.append(f"| {dev} | {s['passed']} | {s['failed']} | {s['score']}% |")
    lines += ["", "## Failures", "", "| Device | Rule | Severity | Detail | Remediation |", "|---|---|---|---|---|"]
    fails = [f for f in findings if f.status == "FAIL"]
    for f in sorted(fails, key=lambda x: (x.device, -SEVERITIES.index(x.severity), x.rule_id)):
        detail = f.detail.replace("|", "\\|")
        lines.append(f"| {f.device} | {f.rule_id} | {f.severity} | {detail} | `{f.remediation}` |")
    if not fails:
        lines.append("| — | — | — | All rules passed | — |")
    return "\n".join(lines) + "\n"


def build_parser() -> argparse.ArgumentParser:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description="Audit device configurations against a YAML policy.")
    p.add_argument("-p", "--policy", type=Path, default=here / "policy.yml")
    src = p.add_mutually_exclusive_group()
    src.add_argument("-c", "--configs", type=Path, default=here / "sample-configs",
                     help="directory of <HOSTNAME>.cfg files (offline, default)")
    src.add_argument("--inventory", type=Path, help="collect configs from devices in this YAML inventory")
    p.add_argument("-o", "--output-dir", type=Path, default=here / "reports" / "output")
    p.add_argument("-f", "--format", action="append", choices=["csv", "md", "json"],
                   help="report format (repeatable, default: all)")
    p.add_argument("--fail-on", choices=SEVERITIES, default="low",
                   help="exit 1 if a failure has at least this severity (default low)")
    p.add_argument("-t", "--timeout", type=int, default=30)
    p.add_argument("-q", "--quiet", action="store_true")
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    logging.basicConfig(level=logging.WARNING if args.quiet else logging.INFO, format="%(levelname)s %(message)s")
    try:
        rules = load_policy(args.policy)
    except (OSError, PolicyError, yaml.YAMLError) as exc:
        LOG.error("policy: %s", exc)
        return EXIT_USAGE
    if args.inventory:
        configs = fetch_from_devices(args.inventory, args.timeout)
    elif args.configs.is_dir():
        configs = load_config_files(args.configs)
    else:
        LOG.error("config directory not found: %s", args.configs)
        return EXIT_USAGE
    if not configs:
        LOG.error("no configurations to audit")
        return EXIT_USAGE
    findings = [f for name, text in configs.items() for f in evaluate(name, text, rules)]
    for path in write_reports(findings, args.output_dir, args.format or ["csv", "md", "json"]):
        LOG.info("wrote %s", path)
    threshold = SEVERITIES.index(args.fail_on)
    for dev, s in summarize(findings).items():
        print(f"{dev:<12} passed={s['passed']:<3} failed={s['failed']:<3} score={s['score']}%")
    blocking = [f for f in findings if f.status == "FAIL" and SEVERITIES.index(f.severity) >= threshold]
    return EXIT_FAIL if blocking else EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
