#!/usr/bin/env python3
"""Render device configurations from YAML data + Jinja2 templates (GitOps source of truth).

  data/common.yml            site-wide values (VLANs, NTP, syslog, management ACL)
  data/devices/<HOST>.yml    per-device values
  templates/access-switch.j2 the configuration template

Validation happens before rendering (schema-like checks with clear messages),
and StrictUndefined makes a missing variable an error instead of an empty string.

Modes
  default   write rendered/<HOST>.cfg
  --check   render in memory and compare with the files already in --output-dir;
            exit 1 if any file is missing or differs (CI: "did someone edit the
            rendered configs by hand, or forget to re-render?")

Exit codes: 0 ok, 1 validation failure or drift, 2 usage/template error.
"""
from __future__ import annotations

import argparse
import ipaddress
import logging
import sys
from pathlib import Path
from typing import Any

import yaml
from jinja2 import Environment, FileSystemLoader, StrictUndefined, TemplateError

LOG = logging.getLogger("render")
EXIT_OK, EXIT_FAIL, EXIT_USAGE = 0, 1, 2
RESERVED_VLANS = {1, 1002, 1003, 1004, 1005}


def load_yaml(path: Path) -> dict[str, Any]:
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{path}: expected a mapping")
    return data


def validate(common: dict[str, Any], device: dict[str, Any]) -> list[str]:
    """Return a list of human-readable validation errors (empty = valid)."""
    errors: list[str] = []
    host = device.get("hostname", "?")
    vlan_ids = [v.get("id") for v in common.get("vlans", [])]
    if len(vlan_ids) != len(set(vlan_ids)):
        errors.append("common: duplicate VLAN ids")
    for vid in vlan_ids:
        if not isinstance(vid, int) or not 2 <= vid <= 4094 or vid in RESERVED_VLANS:
            errors.append(f"common: invalid/reserved VLAN id {vid}")
    for key in ("hostname", "mgmt_ip", "mgmt_mask", "default_gateway", "uplinks", "access_ports", "unused_ports"):
        if key not in device:
            errors.append(f"{host}: missing key '{key}'")
    if errors:
        return errors
    try:
        net = ipaddress.IPv4Interface(f"{device['mgmt_ip']}/{device['mgmt_mask']}").network
        if ipaddress.IPv4Address(device["default_gateway"]) not in net:
            errors.append(f"{host}: default gateway {device['default_gateway']} not in {net}")
    except ValueError as exc:
        errors.append(f"{host}: {exc}")
    ports = [u["name"] for u in device["uplinks"]] + [p["name"] for p in device["access_ports"]] + \
        list(device["unused_ports"])
    dupes = {p for p in ports if ports.count(p) > 1}
    if dupes:
        errors.append(f"{host}: interface used more than once: {sorted(dupes)}")
    defined = set(vlan_ids)
    for p in device["access_ports"]:
        for key in ("vlan", "voice_vlan"):
            if key in p and p[key] not in defined:
                errors.append(f"{host}: {p['name']} {key} {p[key]} is not defined in common.yml")
    for u in device["uplinks"]:
        missing = set(u.get("allowed_vlans", [])) - defined
        if missing:
            errors.append(f"{host}: {u['name']} allows undefined VLANs {sorted(missing)}")
    return errors


def render_all(base: Path, template_name: str = "access-switch.j2") -> tuple[dict[str, str], list[str]]:
    common = load_yaml(base / "data" / "common.yml")
    env = Environment(loader=FileSystemLoader(str(base / "templates")), undefined=StrictUndefined,
                      trim_blocks=True, lstrip_blocks=True, keep_trailing_newline=True,
                      autoescape=False)  # noqa: S701 - renders CLI text, not HTML
    template = env.get_template(template_name)
    rendered: dict[str, str] = {}
    errors: list[str] = []
    for path in sorted((base / "data" / "devices").glob("*.yml")):
        device = load_yaml(path)
        if device.get("hostname") != path.stem:
            errors.append(f"{path.name}: hostname '{device.get('hostname')}' must match the file name")
            continue
        errs = validate(common, device)
        if errs:
            errors.extend(errs)
            continue
        rendered[device["hostname"]] = template.render(d=device, c=common)
    return rendered, errors


def main(argv: list[str] | None = None) -> int:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description="Render configs from YAML data and Jinja2 templates.")
    p.add_argument("-b", "--base", type=Path, default=here, help="project directory with data/ and templates/")
    p.add_argument("-o", "--output-dir", type=Path, default=here / "rendered")
    p.add_argument("--check", action="store_true", help="compare with existing files instead of writing")
    args = p.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    try:
        rendered, errors = render_all(args.base)
    except (OSError, ValueError, yaml.YAMLError, TemplateError) as exc:
        LOG.error("%s", exc)
        return EXIT_USAGE
    for e in errors:
        LOG.error("validation: %s", e)
    if errors:
        return EXIT_FAIL
    drift = 0
    if not args.check:
        args.output_dir.mkdir(parents=True, exist_ok=True)
    for host, text in rendered.items():
        target = args.output_dir / f"{host}.cfg"
        if args.check:
            if not target.is_file() or target.read_text(encoding="utf-8") != text:
                LOG.error("%s is missing or out of date - run render_configs.py and commit the result", target)
                drift += 1
        else:
            target.write_text(text, encoding="utf-8")
            LOG.info("rendered %s (%d lines)", target, text.count("\n"))
    return EXIT_FAIL if drift else EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
