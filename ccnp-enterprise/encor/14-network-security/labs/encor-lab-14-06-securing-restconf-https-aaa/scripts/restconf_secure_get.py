#!/usr/bin/env python3
"""Read interfaces over RESTCONF with certificate verification and no hard-coded secrets.

encor-lab-14-06. Standard library only (urllib + ssl), Python 3.10+.

Environment:
  RESTCONF_HOST   host name that matches the router certificate (default r1.lab.example.com)
  RESTCONF_USER   user name (default apiuser)
  RESTCONF_PASS   password; if unset you are prompted with getpass
  RESTCONF_CA     PEM file that contains the router certificate or its issuing CA (required)

The script refuses to disable certificate checks: there is deliberately no --insecure option.
"""
from __future__ import annotations

import base64
import getpass
import json
import os
import ssl
import sys
import urllib.error
import urllib.request

PATH = "/restconf/data/ietf-interfaces:interfaces"
HINTS = {
    200: "OK - authenticated, authorised, data returned",
    401: "Unauthorized - wrong credentials, or the user is not privilege 15 / exec authorisation failed",
    403: "Forbidden - authenticated but not allowed (authorisation)",
    404: "Not Found - wrong path or the YANG model is not supported",
    405: "Method Not Allowed - the resource does not accept this verb",
}


def tls_context(ca_file: str) -> ssl.SSLContext:
    ctx = ssl.create_default_context(cafile=ca_file)   # verifies chain and host name
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    return ctx


def main() -> int:
    host = os.environ.get("RESTCONF_HOST", "r1.lab.example.com")
    user = os.environ.get("RESTCONF_USER", "apiuser")
    ca_file = os.environ.get("RESTCONF_CA")
    if not ca_file or not os.path.isfile(ca_file):
        print("Set RESTCONF_CA to an existing PEM file with the router certificate", file=sys.stderr)
        return 2
    password = os.environ.get("RESTCONF_PASS") or getpass.getpass(f"Password for {user}: ")
    token = base64.b64encode(f"{user}:{password}".encode()).decode()
    req = urllib.request.Request(
        f"https://{host}{PATH}",
        headers={"Accept": "application/yang-data+json", "Authorization": f"Basic {token}"},
    )
    try:
        with urllib.request.urlopen(req, context=tls_context(ca_file), timeout=15) as resp:  # noqa: S310 (https only)
            body = json.load(resp)
            print(f"HTTP {resp.status}: {HINTS[200]}")
            for intf in body.get("ietf-interfaces:interfaces", {}).get("interface", []):
                print(f"  {intf.get('name'):<24} enabled={intf.get('enabled')}")
            return 0
    except urllib.error.HTTPError as exc:
        print(f"HTTP {exc.code}: {HINTS.get(exc.code, exc.reason)}")
        return 1
    except ssl.SSLCertVerificationError as exc:
        print(f"TLS verification failed: {exc.verify_message} - check RESTCONF_CA and the host name")
        return 1
    except (urllib.error.URLError, TimeoutError) as exc:
        print(f"Connection failed: {exc} - access-class, routing or HTTPS server disabled?")
        return 1


if __name__ == "__main__":
    sys.exit(main())
