#!/usr/bin/env python3
"""Push a configuration snippet with Netmiko - dry run unless --commit is given.

For every target device the script:
  1. connects and saves the current running-config to backups/<device>_<timestamp>.txt
  2. in dry-run mode prints the lines that would be sent and stops
  3. with --commit sends the lines with send_config_set(), then fetches running-config again
  4. prints a unified diff of before/after and optionally saves (--save -> write memory)

Examples
  python3 push_config.py -f samples/ntp_logging.txt --limit R1            # dry run
  python3 push_config.py -f samples/ntp_logging.txt --limit R1 --commit --save
"""
from __future__ import annotations

import argparse
import difflib
import sys
from datetime import datetime, timezone
from pathlib import Path

from netlab_common import Device, get_credentials, load_inventory, netmiko_params, warn

FORBIDDEN = ("reload", "write erase", "erase ", "format ", "delete ", "crypto key zeroize")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("-i", "--inventory", type=Path, default=here / "inventory.yaml")
    p.add_argument("-l", "--limit", action="append", required=True,
                   help="device name or group (repeatable, required to avoid accidental fleet-wide pushes)")
    p.add_argument("-f", "--config-file", type=Path, required=True, help="text file with config lines")
    p.add_argument("--commit", action="store_true", help="actually apply the change (default: dry run)")
    p.add_argument("--save", action="store_true", help="write memory after a successful commit")
    p.add_argument("-t", "--timeout", type=int, default=10)
    p.add_argument("--read-timeout", type=int, default=60)
    p.add_argument("-b", "--backup-dir", type=Path, default=here / "backups")
    p.add_argument("--no-strict-host-key", action="store_true", help="accept unknown host keys (lab only)")
    return p.parse_args(argv)


def load_lines(path: Path) -> list[str]:
    lines = [ln.rstrip() for ln in path.read_text(encoding="utf-8").splitlines()]
    lines = [ln for ln in lines if ln.strip() and not ln.lstrip().startswith("!")]
    bad = [ln for ln in lines if ln.strip().lower().startswith(FORBIDDEN)]
    if bad:
        raise ValueError(f"refusing destructive commands: {bad}")
    return lines


def push(dev: Device, lines: list[str], args: argparse.Namespace, creds) -> bool:
    from netmiko import ConnectHandler, NetmikoAuthenticationException, NetmikoTimeoutException

    params = netmiko_params(dev, creds, args.timeout, strict_host_key=not args.no_strict_host_key)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    try:
        with ConnectHandler(**params) as conn:
            conn.enable()
            before = conn.send_command("show running-config", read_timeout=args.read_timeout)
            args.backup_dir.mkdir(parents=True, exist_ok=True)
            backup = args.backup_dir / f"{dev.name}_{stamp}.txt"
            backup.write_text(before, encoding="utf-8")
            print(f"[{dev.name}] backup saved: {backup}")
            if not args.commit:
                print(f"[{dev.name}] DRY RUN - would send:")
                for ln in lines:
                    print(f"    {ln}")
                return True
            output = conn.send_config_set(lines, read_timeout=args.read_timeout)
            if "% Invalid" in output or "% Incomplete" in output or "% Ambiguous" in output:
                print(f"[{dev.name}] device rejected a command:\n{output}", file=sys.stderr)
                return False
            after = conn.send_command("show running-config", read_timeout=args.read_timeout)
            diff = difflib.unified_diff(before.splitlines(), after.splitlines(),
                                        "before", "after", lineterm="", n=1)
            changes = [d for d in diff if not d.startswith(("--- ", "+++ "))
                       and "Last configuration change" not in d and "Current configuration" not in d]
            print(f"[{dev.name}] diff:\n" + ("\n".join(changes) if changes else "    (no change - already compliant)"))
            if args.save and changes:
                conn.save_config()
                print(f"[{dev.name}] configuration saved")
        return True
    except (NetmikoTimeoutException, NetmikoAuthenticationException) as exc:
        print(f"[{dev.name}] connection failed: {exc}", file=sys.stderr)
        return False


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        lines = load_lines(args.config_file)
    except (OSError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    devices = load_inventory(args.inventory, args.limit)
    if not devices:
        print("no devices matched --limit", file=sys.stderr)
        return 2
    if args.no_strict_host_key:
        warn("SSH host keys will NOT be verified. Use only in an isolated lab.")
    if args.save and not args.commit:
        warn("--save ignored without --commit")
    mode = "COMMIT" if args.commit else "DRY RUN"
    print(f"{mode}: {len(lines)} line(s) to {', '.join(d.name for d in devices)}")
    try:
        creds = get_credentials()
    except RuntimeError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    results = [push(d, lines, args, creds) for d in devices]  # serial on purpose: stop-and-look rollouts
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
