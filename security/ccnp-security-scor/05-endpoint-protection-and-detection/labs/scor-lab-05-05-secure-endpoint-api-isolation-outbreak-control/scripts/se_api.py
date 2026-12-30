#!/usr/bin/env python3
"""Small Cisco Secure Endpoint API v1 client for response automation (lab 05-05).

Credentials from the environment only:
  SE_API_BASE       e.g. https://api.amp.cisco.com (North America); EU/APJC clouds use their own regional host
  SE_CLIENT_ID      3rd-party API client ID
  SE_API_KEY        API key (shown once at creation; read/write scope needed for isolation and lists)
Calls used (HTTP Basic auth = client id : API key):
  GET  /v1/event_types                 GET  /v1/events?event_type[]=<id>&start_date=...  (paged: metadata.links.next)
  GET  /v1/computers?hostname[]=<h>    GET/PUT/DELETE /v1/computers/{guid}/isolation
  GET  /v1/file_lists/simple_custom_detections
  POST /v1/file_lists/{list_guid}/files/{sha256}
"""
from __future__ import annotations

import os

import requests

TIMEOUT = 20


class SecureEndpoint:
    def __init__(self, base: str, client_id: str, api_key: str) -> None:
        self.base = base.rstrip("/")
        self.s = requests.Session()
        self.s.auth = (client_id, api_key)
        self.s.headers["Accept"] = "application/json"

    @classmethod
    def from_env(cls) -> SecureEndpoint:
        try:
            return cls(os.environ["SE_API_BASE"], os.environ["SE_CLIENT_ID"], os.environ["SE_API_KEY"])
        except KeyError as exc:
            raise SystemExit(f"missing environment variable {exc}") from exc

    def _req(self, method: str, url: str, **kw) -> dict:
        if not url.startswith("http"):
            url = f"{self.base}{url}"
        r = self.s.request(method, url, timeout=TIMEOUT, **kw)
        r.raise_for_status()
        return r.json() if r.content else {}

    def _paged(self, path: str, params: dict | list | None = None) -> list[dict]:
        items: list[dict] = []
        page = self._req("GET", path, params=params)
        while True:
            items.extend(page.get("data", []))
            nxt = page.get("metadata", {}).get("links", {}).get("next")
            if not nxt:
                return items
            page = self._req("GET", nxt)

    def event_type_ids(self, names: list[str]) -> list[int]:
        table = {t["name"]: t["id"] for t in self._req("GET", "/v1/event_types")["data"]}
        missing = [n for n in names if n not in table]
        if missing:
            raise ValueError(f"unknown event types: {missing}")
        return [table[n] for n in names]

    def events(self, names: list[str], start_date: str) -> list[dict]:
        params = [("event_type[]", i) for i in self.event_type_ids(names)] + [("start_date", start_date)]
        return self._paged("/v1/events", params)

    def computer_guid(self, hostname: str) -> str:
        data = self._req("GET", "/v1/computers", params=[("hostname[]", hostname)])["data"]
        if len(data) != 1:
            raise LookupError(f"{hostname}: expected 1 computer, got {len(data)}")
        return data[0]["connector_guid"]

    def isolation_status(self, guid: str) -> str:
        return self._req("GET", f"/v1/computers/{guid}/isolation")["data"]["status"]

    def isolate(self, guid: str, comment: str) -> str:
        return self._req("PUT", f"/v1/computers/{guid}/isolation", json={"comment": comment})["data"]["status"]

    def unisolate(self, guid: str, comment: str) -> str:
        return self._req("DELETE", f"/v1/computers/{guid}/isolation", json={"comment": comment})["data"]["status"]

    def scd_list_guid(self, name: str) -> str:
        for fl in self._req("GET", "/v1/file_lists/simple_custom_detections")["data"]:
            if fl["name"] == name:
                return fl["guid"]
        raise LookupError(f"simple custom detection list {name!r} not found")

    def scd_add(self, list_guid: str, sha256: str, description: str) -> dict:
        if len(sha256) != 64 or any(c not in "0123456789abcdef" for c in sha256.lower()):
            raise ValueError("not a SHA-256")
        return self._req("POST", f"/v1/file_lists/{list_guid}/files/{sha256.lower()}", json={"description": description})
