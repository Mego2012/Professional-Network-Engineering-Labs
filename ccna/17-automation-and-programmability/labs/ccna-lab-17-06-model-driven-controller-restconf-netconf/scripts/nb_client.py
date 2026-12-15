#!/usr/bin/env python3
"""Northbound client for mdctl: submit a batch of change requests and measure the outcome.

  python3 scripts/nb_client.py batch requests/batch.json     # PUT every request, tally accepted/rejected
  python3 scripts/nb_client.py deploy [--dry-run]            # POST /deployments, print per-device result
  python3 scripts/nb_client.py compliance                    # GET /compliance (drift report)

Environment: MDCTL_URL (default http://127.0.0.1:8080/api/v1) and CONTROLLER_TOKEN.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.request


def call(method: str, path: str, body: dict | None = None) -> tuple[int, object]:
    base = os.environ.get("MDCTL_URL", "http://127.0.0.1:8080/api/v1")
    if not base.startswith(("http://", "https://")):
        raise SystemExit("MDCTL_URL must start with http:// or https://")
    req = urllib.request.Request(base + path, method=method,  # noqa: S310 - scheme checked above
                                 data=None if body is None else json.dumps(body).encode())
    req.add_header("Authorization", f"Bearer {os.environ.get('CONTROLLER_TOKEN', '')}")
    if body is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:  # noqa: S310 - scheme checked above
            raw = resp.read()
            return resp.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as err:
        raw = err.read()
        return err.code, json.loads(raw) if raw else None


def batch(path: str) -> int:
    with open(path, encoding="utf-8") as fh:
        requests_ = json.load(fh)
    accepted = 0
    for req in requests_:
        status, body = call("PUT", f"/services/{req['name']}", req["service"])
        ok = status in (200, 201)
        accepted += ok
        detail = "" if ok else "; ".join(body.get("errors", [str(body)])) if isinstance(body, dict) else str(body)
        print(f"{req['ticket']:<8} {req['name']:<10} HTTP {status}  {'ACCEPTED' if ok else 'REJECTED ' + detail}")
    rejected = len(requests_) - accepted
    print(f"\n{len(requests_)} request(s): {accepted} accepted, {rejected} rejected before any device was touched "
          f"({rejected / len(requests_):.0%} caught by validation)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["batch", "deploy", "compliance"])
    ap.add_argument("file", nargs="?")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    if args.command == "batch":
        return batch(args.file or "requests/batch.json")
    if args.command == "deploy":
        status, body = call("POST", "/deployments", {"dry_run": args.dry_run})
    else:
        status, body = call("GET", "/compliance")
    print(f"HTTP {status}")
    print(json.dumps(body, indent=2))
    if args.command == "compliance" and isinstance(body, dict):
        return 0 if body.get("compliant") else 2
    return 0 if status < 300 else 1


if __name__ == "__main__":
    sys.exit(main())
