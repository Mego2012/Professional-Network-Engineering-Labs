#!/usr/bin/env python3
"""Lab 17-13 - from a generative-AI prompt to an Ansible rollout, with a validator in between.

  build-prompt TEMPLATE   fill {{file}} placeholders from context/ and schema/, write out/<name>.prompt.txt, then lint it
  lint-prompt FILE        check the prompt components (role, task, instructions, classification, delimited data,
                          output format with schema) and that no secret is inside
  check SPEC              validate an AI-proposed change specification against the schema and the SEC-07 policy
  render SPEC             turn a VALID specification into Ansible extra-vars (out/chg1713-vars.yml)

Nothing here calls an AI service. The model's job ends at a JSON document; code validates it, Ansible executes it.
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import re
import sys
from pathlib import Path

import yaml

LAB = Path(__file__).resolve().parent.parent
OUT = LAB / "out"
SCHEMA = json.loads((LAB / "schema" / "change-spec.schema.json").read_text(encoding="utf-8"))
INVENTORY = yaml.safe_load((LAB / "ansible" / "inventory.yml").read_text(encoding="utf-8"))
ROUTERS = INVENTORY["all"]["children"]["routers"]
AUTOMATION_HOST = ROUTERS["vars"]["automation_host"]
MUST_PERMIT = {"automation host": AUTOMATION_HOST, "jump host": "10.0.98.10", "NOC subnet host": "10.0.99.1"}
HOST_WILDCARD = "0.0.0.0"  # noqa: S104 - an ACL wildcard, not a bind address
SECRET_RE = re.compile(r"\b(secret|password|key)\s+(\d\s+)?(?!CHANGE_ME)(\S+)", re.I)


# ------------------------------------------------------------------ prompt

def build_prompt(template: Path) -> str:
    text = template.read_text(encoding="utf-8")

    def fill(m: re.Match) -> str:
        name = m.group(1)
        for folder in ("context", "schema"):
            p = LAB / folder / name
            if p.exists():
                return p.read_text(encoding="utf-8").rstrip()
        raise SystemExit(f"placeholder {{{{{name}}}}}: no such file in context/ or schema/")
    return re.sub(r"\{\{([\w.-]+)\}\}", fill, text)


PROMPT_CHECKS = [
    ("role", r"^## ROLE", "a role/persona section"),
    ("task", r"^## TASK[\s\S]*CHG-\d{4}", "a task that names the change"),
    ("instructions", r"^## INSTRUCTIONS", "an instructions section"),
    ("json-only", r"(?i)single JSON object|JSON only", "an instruction to answer with JSON only"),
    ("no-invent", r"(?i)do not invent|only (the )?(addresses|values)", "an instruction not to invent values"),
    ("untrusted-data", r"(?i)<data[\s\S]*not instructions", "context fenced as data and declared not to be instructions"),
    ("classification", r"(?im)^## DATA CLASSIFICATION\s*\n\s*(public|internal|confidential)", "a data classification label"),
    ("output-format", r"^## OUTPUT FORMAT[\s\S]*\"additionalProperties\": false", "an output format with a strict schema"),
]


def lint_prompt(text: str) -> list[tuple[bool, str]]:
    results = [(bool(re.search(rx, text, re.M)), f"{name}: {desc}") for name, rx, desc in PROMPT_CHECKS]
    leaked = [m.group(3) for m in SECRET_RE.finditer(text)]
    results.append((not leaked, "no secret values in the prompt" if not leaked else f"secret values present: {leaked}"))
    return results


# ------------------------------------------------------------------ specification

def _schema_errors(spec: dict, schema: dict, path: str = "") -> list[str]:
    """A small subset of JSON Schema - enough for schema/change-spec.schema.json, no extra dependency."""
    errs: list[str] = []
    if "enum" in schema and spec not in schema["enum"]:
        return [f"{path or 'value'}: must be one of {schema['enum']}"]
    t = schema.get("type")
    types = {"object": dict, "array": list, "string": str, "boolean": bool}
    if t == "integer":
        if not isinstance(spec, int) or isinstance(spec, bool):
            return [f"{path}: must be an integer"]
        if spec < schema.get("minimum", spec) or spec > schema.get("maximum", spec):
            errs.append(f"{path}: {spec} outside {schema.get('minimum')}..{schema.get('maximum')}")
        return errs
    if t in types and not isinstance(spec, types[t]):
        return [f"{path or 'document'}: must be {t}"]
    if t == "object":
        for key in schema.get("required", []):
            if key not in spec:
                errs.append(f"{path}{key}: required")
        if schema.get("additionalProperties") is False:
            for key in spec:
                if key not in schema.get("properties", {}):
                    errs.append(f"{path}{key}: not allowed by the schema")
        for key, sub in schema.get("properties", {}).items():
            if key in spec:
                errs += _schema_errors(spec[key], sub, f"{path}{key}.")
    if t == "array":
        if len(spec) < schema.get("minItems", 0) or len(spec) > schema.get("maxItems", 10**6):
            errs.append(f"{path}: {len(spec)} items outside the allowed range")
        for i, item in enumerate(spec):
            errs += _schema_errors(item, schema.get("items", {}), f"{path}[{i}].")
    if t == "string" and "pattern" in schema and not re.match(schema["pattern"], spec):
        errs.append(f"{path}: '{spec}' does not match {schema['pattern']}")
    return [e.replace(".:", ":") for e in errs]


def _network(entry: dict) -> ipaddress.IPv4Network | None:
    try:
        wild = int(ipaddress.IPv4Address(entry["wildcard"]))
        mask = ipaddress.IPv4Address(0xFFFFFFFF ^ wild)
        return ipaddress.IPv4Network(f"{entry['network']}/{mask}", strict=True)
    except (ValueError, KeyError, TypeError):
        return None


def check_spec(spec: dict) -> list[tuple[bool, str]]:
    results = [(False, f"schema: {e}") for e in _schema_errors(spec, SCHEMA)]
    if not results:
        results.append((True, "schema: document conforms"))
    nets = []
    for entry in spec.get("permit", []) if isinstance(spec.get("permit"), list) else []:
        net = _network(entry) if isinstance(entry, dict) else None
        if net is None:
            results.append((False, f"policy: {entry} is not a valid network/contiguous wildcard pair"))
        elif net.prefixlen == 0:
            results.append((False, f"policy: {entry['network']} {entry['wildcard']} permits any source (SEC-07 rule 1)"))
        else:
            nets.append(net)
    for what, addr in MUST_PERMIT.items():
        ok = any(ipaddress.IPv4Address(addr) in n for n in nets)
        results.append((ok, f"policy: {what} {addr} {'is' if ok else 'is NOT'} permitted"
                        + ("" if ok or what != "automation host" else " - the rollout would lock Ansible out")))
    results.append((spec.get("log_denied") is True, "policy: denied sources are logged (SEC-07 rule 2)"))
    results.append((spec.get("exec_timeout_minutes") == 10, "policy: exec-timeout 10 minutes (SEC-07 rule 4)"))
    targets = spec.get("targets", []) if isinstance(spec.get("targets"), list) else []
    unknown = [t for t in targets if t not in ROUTERS["hosts"]]
    results.append((not unknown, "inventory: all targets exist" if not unknown else f"inventory: unknown targets {unknown}"))
    first = next(iter(ROUTERS["hosts"]))
    results.append((spec.get("canary") == first,
                    f"rollout: canary {spec.get('canary')} {'is' if spec.get('canary') == first else 'is not'} "
                    f"the first host of the inventory ({first}), which serial: 1 changes first"))
    return results


def render(spec: dict) -> dict:
    lines = []
    for e in spec["permit"]:
        lines.append(f"permit {e['network']}" if e["wildcard"] == HOST_WILDCARD else f"permit {e['network']} {e['wildcard']}")
    lines.append("deny   any log" if spec["log_denied"] else "deny   any")
    return {"chg_id": spec["change_id"], "chg_acl_name": spec["acl_name"], "chg_acl_lines": lines,
            "chg_exec_timeout": spec["exec_timeout_minutes"], "chg_targets": ",".join(spec["targets"])}


# ------------------------------------------------------------------ CLI

def _print(results: list[tuple[bool, str]]) -> int:
    for ok, msg in results:
        print(f"{'PASS' if ok else 'FAIL'}  {msg}")
    failed = sum(not ok for ok, _ in results)
    print(f"\n{failed} check(s) failed")
    return 1 if failed else 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("build-prompt", "lint-prompt", "check", "render"):
        sub.add_parser(name).add_argument("path")
    args = ap.parse_args(argv)
    path = Path(args.path)
    if args.cmd == "build-prompt":
        OUT.mkdir(exist_ok=True)
        text = build_prompt(path)
        target = OUT / f"{path.stem}.prompt.txt"
        target.write_text(text, encoding="utf-8")
        print(f"written {target}\n")
        return _print(lint_prompt(text))
    if args.cmd == "lint-prompt":
        return _print(lint_prompt(path.read_text(encoding="utf-8")))
    try:
        spec = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return _print([(False, f"format: not JSON ({exc.msg}, line {exc.lineno})")])
    results = check_spec(spec)
    if args.cmd == "check":
        return _print(results)
    if not all(ok for ok, _ in results):
        _print(results)
        print("refusing to render an invalid specification")
        return 1
    OUT.mkdir(exist_ok=True)
    target = OUT / "chg1713-vars.yml"
    target.write_text("# generated by spec_tool.py render - do not edit by hand\n"
                      + yaml.safe_dump(render(spec), sort_keys=False), encoding="utf-8")
    print(f"written {target}")
    print(target.read_text(encoding="utf-8"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
