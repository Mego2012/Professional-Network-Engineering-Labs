#!/usr/bin/env python3
"""Render a Catalyst Center Jinja2 CLI template locally and check it before it is provisioned.

Catalyst Center renders the same template server-side; rendering it here first catches undefined
variables and missing mandatory lines, and gives you the exact CLI to paste on a lab router.

Usage
  python3 render_template.py ../templates/branch-day-n.j2 ../templates/vars-br1.yaml
  python3 render_template.py ../templates/branch-day-n.j2 ../templates/vars-br1.yaml -o rendered-BR1-R1.txt
"""
from __future__ import annotations

import argparse
import ipaddress
import re
import sys
from pathlib import Path

import yaml
from jinja2 import Environment, FileSystemLoader, StrictUndefined, UndefinedError

# Lines every Day-N branch template must produce (simple regular expressions).
REQUIRED = [r"^ntp server \S+$", r"^logging host \S+$", r"^snmp-server location .+$",
            r"^ip access-list standard MGMT-STATIONS$", r"^ access-class MGMT-STATIONS in$"]
FORBIDDEN = [r"^ip http server$", r"^snmp-server community ", r"^ transport input (telnet|all)"]


def render(template: Path, variables: dict) -> str:
    # Output is device CLI, not HTML: HTML autoescaping would corrupt characters such as '<' or '&'.
    env = Environment(loader=FileSystemLoader(str(template.parent)), undefined=StrictUndefined,
                      trim_blocks=True, lstrip_blocks=True, keep_trailing_newline=True,
                      autoescape=False)  # noqa: S701
    return env.get_template(template.name).render(**variables)


def lint(text: str) -> list[str]:
    problems = []
    lines = text.splitlines()
    for pattern in REQUIRED:
        if not any(re.match(pattern, ln) for ln in lines):
            problems.append(f"missing required line matching /{pattern}/")
    for pattern in FORBIDDEN:
        problems += [f"forbidden line: {ln!r}" for ln in lines if re.match(pattern, ln)]
    for ln in lines:
        m = re.match(r"^ ip address (\S+) (\S+)$", ln)
        if m:
            try:
                ipaddress.IPv4Interface(f"{m.group(1)}/{m.group(2)}")
            except ValueError as exc:
                problems.append(f"bad interface address {ln.strip()!r}: {exc}")
    return problems


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("template", type=Path)
    p.add_argument("variables", type=Path)
    p.add_argument("-o", "--output", type=Path, help="write the rendered CLI to this file")
    args = p.parse_args(argv)
    variables = yaml.safe_load(args.variables.read_text(encoding="utf-8")) or {}
    try:
        text = render(args.template, variables)
    except UndefinedError as exc:
        print(f"RENDER FAILED: {exc} (a variable is missing from {args.variables.name})", file=sys.stderr)
        return 2
    problems = lint(text)
    if args.output:
        args.output.write_text(text, encoding="utf-8")
    else:
        print(text, end="")
    for prob in problems:
        print(f"LINT: {prob}", file=sys.stderr)
    print(f"{'FAILED' if problems else 'OK'}: {len(problems)} problem(s)", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
