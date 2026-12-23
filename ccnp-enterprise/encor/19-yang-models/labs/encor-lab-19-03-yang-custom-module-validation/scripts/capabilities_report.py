#!/usr/bin/env python3
"""Summarise YANG modules, revisions, features and deviations announced in a NETCONF <hello> (encor-lab-19-03).

Offline: reads one capability URI per line (fixtures/hello-capabilities-sample.txt by default).
Live (optional): --live 10.0.99.11 connects with ncclient (port 830); credentials from
LAB_NET_USER / LAB_NET_PASSWORD or a getpass prompt; the SSH host key is checked against
~/.ssh/known_hosts (add it first with ssh-keyscan -p 830).
Output: a JSON document; --module filters by module-name substring.
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

DEFAULT = Path(__file__).resolve().parent / "fixtures" / "hello-capabilities-sample.txt"


def parse_capability(uri: str) -> dict | None:
    """Return {module, revision, namespace, features, deviations} for a YANG module capability, else None."""
    parts = urlsplit(uri)
    query = {k: v[-1] for k, v in parse_qs(parts.query).items()}
    if "module" not in query:
        return None
    return {
        "module": query["module"],
        "revision": query.get("revision"),
        "namespace": uri.split("?", 1)[0],
        "features": sorted(f for f in query.get("features", "").split(",") if f),
        "deviations": sorted(d for d in query.get("deviations", "").split(",") if d),
    }


def summarise(capabilities: list[str], name_filter: str = "") -> dict:
    modules = [m for m in (parse_capability(c.strip()) for c in capabilities) if m]
    modules = [m for m in modules if name_filter in m["module"]]
    protocol = sorted(c.strip() for c in capabilities if c.startswith("urn:ietf:params:netconf:"))
    return {
        "protocol_capabilities": protocol,
        "module_count": len(modules),
        "modules_with_deviations": {m["module"]: m["deviations"] for m in modules if m["deviations"]},
        "modules_with_features": {m["module"]: m["features"] for m in modules if m["features"]},
        "modules": sorted(modules, key=lambda m: m["module"]),
    }


def live_capabilities(host: str) -> list[str]:
    from ncclient import manager  # optional dependency

    user = os.environ.get("LAB_NET_USER") or input("NETCONF user: ").strip()
    password = os.environ.get("LAB_NET_PASSWORD") or getpass.getpass("NETCONF password: ")
    with manager.connect(host=host, port=830, username=user, password=password, hostkey_verify=True,
                         allow_agent=False, look_for_keys=False, timeout=30) as conn:
        return list(conn.server_capabilities)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--file", type=Path, default=DEFAULT)
    parser.add_argument("--live", metavar="HOST")
    parser.add_argument("--module", default="", help="substring filter on module names")
    args = parser.parse_args(argv)
    if args.live:
        caps = live_capabilities(args.live)
    else:
        caps = [line for line in args.file.read_text(encoding="utf-8").splitlines()
                if line.strip() and not line.startswith("#")]
    print(json.dumps(summarise(caps, args.module), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
