#!/usr/bin/env python3
"""Compare two Cisco configurations — text diff and hierarchy-aware diff.

Modes
  unified       classic `diff -u` output (difflib.unified_diff)
  html          side-by-side HTML table (difflib.HtmlDiff)
  hierarchical  section-aware: reports added/removed lines *under their parent*
                (e.g. "interface GigabitEthernet0/2: - spanning-tree portfast"),
                ignoring section order, which plain diff cannot do

Sources: two files, or --running-from HOST to fetch the running config over SSH
(Netmiko, read-only) and compare it with a golden file.

If the optional `ciscoconfparse2` package is installed, --engine ciscoconfparse2
uses it to build the hierarchy; the built-in indentation parser is the default.

Exit codes (like diff): 0 identical, 1 different, 2 error.
"""
from __future__ import annotations

import argparse
import difflib
import getpass
import logging
import os
import re
import sys
from pathlib import Path

LOG = logging.getLogger("config_diff")
EXIT_SAME, EXIT_DIFF, EXIT_ERROR = 0, 1, 2
VOLATILE = re.compile(r"^(Building configuration|Current configuration|! Last configuration change|"
                      r"! NVRAM config last updated|ntp clock-period)")

Tree = dict[str, "Tree"]


def normalise(text: str, ignore_comments: bool = True) -> list[str]:
    lines = []
    for raw in text.replace("\r\n", "\n").split("\n"):
        line = raw.rstrip()
        if not line or VOLATILE.match(line):
            continue
        if ignore_comments and line.lstrip().startswith("!"):
            continue
        lines.append(line)
    return lines


def build_tree(lines: list[str]) -> Tree:
    """Build a nested dict from indentation (any depth). Keys are stripped lines."""
    root: Tree = {}
    stack: list[tuple[int, Tree]] = [(-1, root)]
    for line in lines:
        indent = len(line) - len(line.lstrip(" "))
        while stack and stack[-1][0] >= indent:
            stack.pop()
        node: Tree = {}
        stack[-1][1][line.strip()] = node
        stack.append((indent, node))
    return root


def build_tree_ccp(lines: list[str]) -> Tree:
    """Same tree built with ciscoconfparse2 (optional dependency)."""
    from ciscoconfparse2 import CiscoConfParse

    parse = CiscoConfParse(lines)

    def walk(objs) -> Tree:
        return {o.text.strip(): walk(o.children) for o in objs}

    return walk([o for o in parse.objs if o.parent is o or getattr(o, "indent", 0) == 0])


def diff_tree(old: Tree, new: Tree, path: tuple[str, ...] = ()) -> list[tuple[str, tuple[str, ...], str]]:
    """Return (sign, parent path, line) tuples; sign is '-' (only in old) or '+' (only in new)."""
    changes: list[tuple[str, tuple[str, ...], str]] = []
    for key in old:
        if key not in new:
            changes.append(("-", path, key))
    for key in new:
        if key not in old:
            changes.append(("+", path, key))
        else:
            changes.extend(diff_tree(old[key], new[key], path + (key,)))
    return changes


def render_hierarchical(changes: list[tuple[str, tuple[str, ...], str]], old_name: str, new_name: str) -> str:
    out = [f"--- {old_name}", f"+++ {new_name}"]
    current: tuple[str, ...] | None = None
    for sign, path, line in changes:
        if path != current:
            out.append("")
            out.append(" > ".join(path) if path else "[global]")
            current = path
        out.append(f"  {sign} {line}")
    return "\n".join(out) + "\n"


def remediation(changes: list[tuple[str, tuple[str, ...], str]]) -> str:
    """Commands that would turn the *new/running* config back into the *old/golden* one.

    Shown for review only — `no` forms are not always correct (e.g. for
    `ip address` you would re-apply the golden value), so a human must check them.
    """
    out = []
    for sign, path, line in changes:
        cmds = list(path)
        if sign == "+":  # present in running, not in golden -> remove
            cmds.append(line[3:] if line.startswith("no ") else f"no {line}")
        else:            # missing from running -> add
            cmds.append(line)
        out.append("\n".join(("" if i == 0 else " " * i) + c for i, c in enumerate(cmds)))
    return "\n!\n".join(out) + ("\n" if out else "")


def fetch_running(host: str, device_type: str, timeout: int) -> str:
    from netmiko import ConnectHandler  # lazy import

    params = {"device_type": device_type, "host": host,
              "username": os.environ.get("NET_USERNAME") or input("Username: "),
              "password": os.environ.get("NET_PASSWORD") or getpass.getpass("Password: "),
              "conn_timeout": timeout, "auth_timeout": timeout}
    with ConnectHandler(**params) as conn:
        return conn.send_command("show running-config", read_timeout=timeout * 4)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="Diff two Cisco configurations (text or hierarchy-aware).")
    p.add_argument("old", type=Path, help="golden / previous configuration file")
    p.add_argument("new", type=Path, nargs="?", help="running / candidate configuration file")
    p.add_argument("--running-from", metavar="HOST", help="fetch the running config from HOST instead of 'new'")
    p.add_argument("--device-type", default="cisco_ios")
    p.add_argument("-m", "--mode", choices=["unified", "html", "hierarchical"], default="hierarchical")
    p.add_argument("--engine", choices=["builtin", "ciscoconfparse2"], default="builtin")
    p.add_argument("--keep-comments", action="store_true", help="do not ignore '!' comment lines")
    p.add_argument("--remediation", action="store_true", help="also print suggested commands (hierarchical)")
    p.add_argument("-C", "--context", type=int, default=3, help="context lines for unified/html")
    p.add_argument("-o", "--output", type=Path, help="write to file instead of stdout")
    p.add_argument("-t", "--timeout", type=int, default=30)
    args = p.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    if (args.new is None) == (args.running_from is None):
        LOG.error("give exactly one of: a second file, or --running-from HOST")
        return EXIT_ERROR
    try:
        old_text = args.old.read_text(encoding="utf-8")
        if args.running_from:
            new_text, new_name = fetch_running(args.running_from, args.device_type, args.timeout), \
                f"{args.running_from} (running)"
        else:
            new_text, new_name = args.new.read_text(encoding="utf-8"), str(args.new)
    except OSError as exc:
        LOG.error("%s", exc)
        return EXIT_ERROR
    old_lines = normalise(old_text, not args.keep_comments)
    new_lines = normalise(new_text, not args.keep_comments)

    if args.mode == "unified":
        body = "\n".join(difflib.unified_diff(old_lines, new_lines, str(args.old), new_name,
                                              n=args.context, lineterm=""))
        body += "\n" if body else ""
        different = bool(body)
    elif args.mode == "html":
        different = old_lines != new_lines
        body = difflib.HtmlDiff(wrapcolumn=80).make_file(old_lines, new_lines, str(args.old), new_name,
                                                          context=True, numlines=args.context)
    else:
        builder = build_tree_ccp if args.engine == "ciscoconfparse2" else build_tree
        try:
            changes = diff_tree(builder(old_lines), builder(new_lines))
        except ImportError:
            LOG.error("ciscoconfparse2 is not installed (pip install ciscoconfparse2)")
            return EXIT_ERROR
        different = bool(changes)
        body = render_hierarchical(changes, str(args.old), new_name) if changes else ""
        if args.remediation and changes:
            body += "\n! Suggested commands to restore the golden config (REVIEW BEFORE USE)\n" + remediation(changes)

    if args.output:
        args.output.write_text(body, encoding="utf-8")
        LOG.info("wrote %s", args.output)
    else:
        sys.stdout.write(body)
    if not different:
        LOG.info("configurations are equivalent")
    return EXIT_DIFF if different else EXIT_SAME


if __name__ == "__main__":
    sys.exit(main())
