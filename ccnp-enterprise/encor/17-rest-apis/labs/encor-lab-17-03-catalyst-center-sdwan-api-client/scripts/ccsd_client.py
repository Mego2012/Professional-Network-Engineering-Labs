"""Resilient clients for the Catalyst Center Intent API and the SD-WAN Manager REST API (encor-lab-17-03).

What "resilient" means here, and which status code triggers it:
  401 (Catalyst Center)   token expired -> get a new token once, then repeat the request
  429 / 503               wait Retry-After seconds (or exponential back-off), at most max_retries times
  202                     asynchronous task -> poll /task/{id} until endTime, with an overall deadline
  4xx other               never retried: raise ApiError with the parsed error payload
  SD-WAN login            200 + HTML body means failure: detect it, do not trust the status code

Credentials are passed in by the caller (environment variables or getpass in reconcile.py);
TLS verification is on unless the caller passes a CA bundle path or, for an isolated lab only, False.
"""
from __future__ import annotations

import json
import logging
import time
from collections.abc import Callable, Iterator
from typing import Any

import requests

LOG = logging.getLogger("ccsd")
RETRY_CODES = {429, 503}


class ApiError(RuntimeError):
    """A non-retryable API error with the status code and the most useful message from the payload."""

    def __init__(self, status: int, method: str, url: str, payload: Any):
        self.status, self.method, self.url, self.payload = status, method, url, payload
        super().__init__(f"{method} {url} -> {status}: {self.describe(payload)}")

    @staticmethod
    def describe(payload: Any) -> str:
        if isinstance(payload, dict):
            if isinstance(payload.get("response"), dict) and "message" in payload["response"]:
                return payload["response"]["message"]           # Catalyst Center style
            if isinstance(payload.get("error"), dict):
                err = payload["error"]                           # SD-WAN Manager style
                return f"{err.get('message')}: {err.get('details')}"
            if "error" in payload:
                return str(payload["error"])
        return str(payload)[:200]


class BaseClient:
    def __init__(self, base_url: str, verify: bool | str = True, timeout: float = 15.0, max_retries: int = 4,
                 sleep: Callable[[float], None] = time.sleep):
        self.base = base_url.rstrip("/")
        self.session = requests.Session()
        self.session.verify = verify
        self.timeout = timeout
        self.max_retries = max_retries
        self.sleep = sleep                       # injectable so tests do not wait
        self.calls = 0

    def _send(self, method: str, path: str, **kwargs) -> requests.Response:
        """Send with timeout; retry 429/503 honouring Retry-After; never retry other codes."""
        url = f"{self.base}{path}"
        for attempt in range(self.max_retries + 1):
            self.calls += 1
            resp = self.session.request(method, url, timeout=self.timeout, **kwargs)
            LOG.debug("%s %s -> %s", method, path, resp.status_code)
            if resp.status_code not in RETRY_CODES or attempt == self.max_retries:
                return resp
            header = resp.headers.get("Retry-After", "")
            delay = float(header) if header.isdigit() else min(2 ** attempt, 30)
            LOG.warning("%s %s -> %s, retrying in %.0fs (%d/%d)", method, path, resp.status_code, delay,
                        attempt + 1, self.max_retries)
            self.sleep(delay)
        raise AssertionError("unreachable")

    @staticmethod
    def payload(resp: requests.Response) -> Any:
        if "json" in resp.headers.get("Content-Type", ""):
            try:
                return resp.json()
            except ValueError:
                pass
        return resp.text

    def check(self, resp: requests.Response, expected: tuple[int, ...] = (200,)) -> Any:
        if resp.status_code not in expected:
            raise ApiError(resp.status_code, resp.request.method or "?", resp.request.path_url, self.payload(resp))
        return self.payload(resp)


class CatalystCenter(BaseClient):
    API = "/dna/intent/api/v1"

    def __init__(self, base_url: str, user: str, password: str, **kwargs):
        super().__init__(base_url, **kwargs)
        self._auth = (user, password)
        self.token: str | None = None

    def login(self) -> None:
        resp = self._send("POST", "/dna/system/api/v1/auth/token", auth=self._auth)
        self.token = self.check(resp)["Token"]
        self.session.headers["X-Auth-Token"] = self.token

    def request(self, method: str, path: str, expected: tuple[int, ...] = (200,), **kwargs) -> Any:
        if self.token is None:
            self.login()
        resp = self._send(method, f"{self.API}{path}", **kwargs)
        if resp.status_code == 401:                     # expired token: one fresh login, one repeat
            LOG.info("401 on %s, renewing token", path)
            self.login()
            resp = self._send(method, f"{self.API}{path}", **kwargs)
        return self.check(resp, expected)

    def devices(self, page_size: int = 500, **filters: str) -> Iterator[dict]:
        """Yield every device, page by page (offset is 1-based); stop on a short page."""
        offset = 1
        while True:
            page = self.request("GET", "/network-device", params={**filters, "offset": offset, "limit": page_size})
            items = page["response"]
            yield from items
            if len(items) < page_size:
                return
            offset += page_size

    def run_commands(self, device_ids: list[str], commands: list[str], deadline: float = 60.0,
                     interval: float = 2.0) -> list[dict]:
        """Command runner: 202 -> poll task until endTime -> fetch the result file."""
        task_id = self.request("POST", "/network-device-poller/cli/read-request", expected=(202,),
                               json={"commands": commands, "deviceUuids": device_ids})["response"]["taskId"]
        waited = 0.0
        while True:
            task = self.request("GET", f"/task/{task_id}")["response"]
            if task.get("isError"):
                raise ApiError(200, "GET", f"/task/{task_id}", task.get("failureReason", task))
            if task.get("endTime"):
                file_id = json.loads(task["progress"])["fileId"]
                return self.request("GET", f"/file/{file_id}")
            if waited >= deadline:
                raise TimeoutError(f"task {task_id} not finished after {deadline:.0f}s")
            self.sleep(interval)
            waited += interval


class SdwanManager(BaseClient):
    def __init__(self, base_url: str, user: str, password: str, **kwargs):
        super().__init__(base_url, **kwargs)
        self._form = {"j_username": user, "j_password": password}

    def login(self) -> None:
        resp = self._send("POST", "/j_security_check", data=self._form)
        if resp.status_code != 200 or "JSESSIONID" not in self.session.cookies or "<html" in resp.text.lower():
            raise ApiError(401, "POST", "/j_security_check", "login failed (HTML login page returned, no session)")
        token = self._send("GET", "/dataservice/client/token")
        self.session.headers["X-XSRF-TOKEN"] = self.check(token)

    def logout(self) -> None:
        self._send("GET", "/logout")
        self.session.cookies.clear()
        self.session.headers.pop("X-XSRF-TOKEN", None)

    def __enter__(self) -> SdwanManager:
        self.login()
        return self

    def __exit__(self, *exc) -> None:
        self.logout()

    def get(self, path: str, **params: str) -> list[dict]:
        return self.check(self._send("GET", f"/dataservice{path}", params=params or None))["data"]

    def post(self, path: str, body: dict) -> Any:
        return self.check(self._send("POST", f"/dataservice{path}", json=body))
