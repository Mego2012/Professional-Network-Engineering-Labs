"""Minimal RESTCONF client: credentials from the environment, TLS verification, timeouts.

Environment variables (never store credentials in files or on the command line):
    RESTCONF_HOST      router address (default 10.0.99.1)
    RESTCONF_USER      username (prompted if unset)
    RESTCONF_PASSWORD  password (prompted with getpass if unset)
    RESTCONF_VERIFY    "true" (default), a CA/cert PEM path, or "false" (lab only)
    RESTCONF_TIMEOUT   seconds per request (default 10)
"""
from __future__ import annotations

import getpass
import os
import sys
from urllib.parse import quote

import requests
import urllib3

YANG_JSON = "application/yang-data+json"


class RestconfError(Exception):
    """Raised for any non-success RESTCONF response or transport error."""


class RestconfClient:
    def __init__(self) -> None:
        self.host = os.environ.get("RESTCONF_HOST", "10.0.99.1")
        user = os.environ.get("RESTCONF_USER") or input("RESTCONF username: ")
        password = os.environ.get("RESTCONF_PASSWORD") or getpass.getpass("RESTCONF password: ")
        try:
            self.timeout = float(os.environ.get("RESTCONF_TIMEOUT", "10"))
        except ValueError:
            sys.exit("RESTCONF_TIMEOUT must be a number of seconds")
        self.session = requests.Session()
        self.session.auth = (user, password)
        self.session.verify = self._verify()
        self.session.headers.update({"Accept": YANG_JSON, "Content-Type": YANG_JSON})
        self.root = f"https://{self.host}/restconf/data"

    @staticmethod
    def _verify() -> bool | str:
        value = os.environ.get("RESTCONF_VERIFY", "true").strip()
        if value.lower() in {"true", "1", "yes"}:
            return True
        if value.lower() in {"false", "0", "no"}:
            urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)
            print("WARNING: TLS certificate verification is disabled (lab use only).", file=sys.stderr)
            return False
        if not os.path.isfile(value):
            sys.exit(f"RESTCONF_VERIFY points to a missing file: {value}")
        return value

    def iface_url(self, name: str) -> str:
        return f"{self.root}/ietf-interfaces:interfaces/interface={quote(name, safe='')}"

    def _call(self, method: str, url: str, body: dict | None = None) -> requests.Response:
        try:
            resp = self.session.request(method, url, json=body, timeout=self.timeout)
        except requests.RequestException as exc:
            raise RestconfError(f"{method} {url}: {exc}") from exc
        if resp.status_code >= 400 and not (method == "GET" and resp.status_code == 404):
            raise RestconfError(f"{method} {url}: HTTP {resp.status_code} {resp.reason}: {resp.text[:400]}")
        return resp

    def get_interface(self, name: str) -> dict | None:
        resp = self._call("GET", self.iface_url(name))
        return None if resp.status_code == 404 else resp.json()

    def get_all_interfaces(self) -> dict:
        return self._call("GET", f"{self.root}/ietf-interfaces:interfaces").json()

    def get_oper_status(self, name: str) -> str | None:
        url = f"{self.root}/ietf-interfaces:interfaces-state/interface={quote(name, safe='')}/oper-status"
        resp = self._call("GET", url)
        if resp.status_code == 404:
            return None
        return resp.json().get("ietf-interfaces:oper-status")

    def put_interface(self, name: str, body: dict) -> int:
        return self._call("PUT", self.iface_url(name), body).status_code

    def delete_interface(self, name: str) -> int:
        return self._call("DELETE", self.iface_url(name)).status_code
