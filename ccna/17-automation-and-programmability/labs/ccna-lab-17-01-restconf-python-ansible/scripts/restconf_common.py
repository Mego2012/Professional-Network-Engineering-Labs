"""Shared helpers for the RESTCONF lab scripts.

Connection settings come from environment variables so that no credential is ever
stored in the repository or typed on the command line:

    RESTCONF_HOST      router address (default 10.0.99.1)
    RESTCONF_USER      username (default: prompt)
    RESTCONF_PASSWORD  password (default: prompt with getpass)
    RESTCONF_VERIFY    "true" (default, use system CA store), a path to a CA/cert
                       PEM file exported from the router, or "false" (lab only)
    RESTCONF_TIMEOUT   seconds per request (default 10)
"""
from __future__ import annotations

import getpass
import os
import sys

import requests
import urllib3

YANG_JSON = "application/yang-data+json"


def tls_verify() -> bool | str:
    """Return the value for requests' ``verify`` argument."""
    value = os.environ.get("RESTCONF_VERIFY", "true").strip()
    if value.lower() in {"true", "1", "yes"}:
        return True
    if value.lower() in {"false", "0", "no"}:
        # Lab-only escape hatch for a self-signed router certificate.
        urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)
        print("WARNING: TLS certificate verification is disabled (lab use only).", file=sys.stderr)
        return False
    if not os.path.isfile(value):
        sys.exit(f"RESTCONF_VERIFY points to a missing file: {value}")
    return value


def timeout() -> float:
    try:
        return float(os.environ.get("RESTCONF_TIMEOUT", "10"))
    except ValueError:
        sys.exit("RESTCONF_TIMEOUT must be a number of seconds")


def session() -> tuple[requests.Session, str]:
    """Build an authenticated session and return it with the RESTCONF data root URL."""
    host = os.environ.get("RESTCONF_HOST", "10.0.99.1")
    user = os.environ.get("RESTCONF_USER") or input("RESTCONF username: ")
    password = os.environ.get("RESTCONF_PASSWORD") or getpass.getpass("RESTCONF password: ")
    s = requests.Session()
    s.auth = (user, password)
    s.verify = tls_verify()
    s.headers.update({"Accept": YANG_JSON, "Content-Type": YANG_JSON})
    return s, f"https://{host}/restconf/data"


def fail(resp: requests.Response) -> None:
    """Print a helpful error for a non-success RESTCONF response and exit."""
    hints = {
        400: "malformed request body or URI/body key mismatch",
        401: "authentication failed - check user/password and 'ip http authentication local'",
        403: "authorized user lacks privilege 15 or 'aaa authorization exec' is missing",
        404: "resource or YANG path not found",
        409: "resource already exists (POST) or conflicting change",
    }
    hint = hints.get(resp.status_code, "see the response body")
    sys.exit(f"HTTP {resp.status_code} {resp.reason}: {hint}\n{resp.text[:500]}")
