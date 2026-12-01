"""Shared HTTP helpers for the REST API lab scripts.

Security defaults
- Credentials come from environment variables (or a getpass prompt), never from files.
- TLS certificates are verified. Lab devices with self-signed certificates should be
  handled with --ca-bundle <exported-device-cert.pem>. --insecure exists only as a
  last resort for an isolated lab and prints a warning on every run; urllib3's own
  InsecureRequestWarning is deliberately left enabled.
- Every request has a (connect, read) timeout.
"""
from __future__ import annotations

import argparse
import getpass
import os
import sys
import time

import requests

DEFAULT_TIMEOUT = (5, 30)  # seconds: connect, read


def add_tls_args(parser: argparse.ArgumentParser) -> None:
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--ca-bundle", help="PEM file with the CA/self-signed certificate to trust")
    group.add_argument("--insecure", action="store_true",
                       help="DISABLE certificate verification (isolated lab only, prints a warning)")
    parser.add_argument("--timeout", type=float, default=DEFAULT_TIMEOUT[1], help="read timeout in seconds")
    parser.add_argument("-v", "--verbose", action="store_true", help="print every request and status code")


def tls_verify_setting(args: argparse.Namespace) -> bool | str:
    if args.insecure:
        print("WARNING: TLS certificate verification is DISABLED (--insecure). Credentials can be "
              "intercepted by anyone able to impersonate the server. Use --ca-bundle instead.",
              file=sys.stderr)
        return False
    if args.ca_bundle:
        return args.ca_bundle
    return os.environ.get("LAB_CA_BUNDLE") or True


def credentials(user_var: str, password_var: str) -> tuple[str, str]:
    user = os.environ.get(user_var, "")
    password = os.environ.get(password_var, "")
    if not user or not password:
        if not sys.stdin.isatty():
            raise RuntimeError(f"set {user_var} and {password_var} (no terminal available to prompt)")
        user = user or input(f"{user_var}: ").strip()
        password = password or getpass.getpass(f"{password_var}: ")
    return user, password


def build_session(args: argparse.Namespace, accept: str, auth: tuple[str, str] | None = None) -> requests.Session:
    s = requests.Session()
    s.verify = tls_verify_setting(args)
    s.headers.update({"Accept": accept})
    if auth:
        s.auth = auth
    return s


def call(session: requests.Session, method: str, url: str, args: argparse.Namespace,
         retries: int = 3, **kwargs) -> requests.Response:
    """Send a request with a timeout; retry on 429/503 honouring Retry-After."""
    kwargs.setdefault("timeout", (DEFAULT_TIMEOUT[0], args.timeout))
    for attempt in range(1, retries + 1):
        resp = session.request(method, url, **kwargs)
        if args.verbose:
            print(f"{method} {url} -> {resp.status_code} {resp.reason}", file=sys.stderr)
        if resp.status_code not in (429, 503) or attempt == retries:
            return resp
        wait = resp.headers.get("Retry-After", "")
        delay = int(wait) if wait.isdigit() else 2 ** attempt
        print(f"server busy ({resp.status_code}); retrying in {delay}s", file=sys.stderr)
        time.sleep(delay)
    return resp


def explain(resp: requests.Response) -> str:
    """Human-readable explanation of common API status codes."""
    hints = {
        200: "OK", 201: "created", 202: "accepted (asynchronous task)", 204: "success, no content",
        400: "bad request - check the payload against the YANG model / API schema",
        401: "unauthorized - credentials or token missing/invalid",
        403: "forbidden - authenticated but not permitted (privilege/role)",
        404: "not found - check URI, module prefix and URL-encoded keys",
        405: "method not allowed on this resource",
        406: "not acceptable - check the Accept header",
        409: "conflict - resource already exists (use PUT/PATCH)",
        415: "unsupported media type - check Content-Type",
        429: "rate limited - slow down",
    }
    return f"{resp.status_code} {hints.get(resp.status_code, resp.reason)}"
