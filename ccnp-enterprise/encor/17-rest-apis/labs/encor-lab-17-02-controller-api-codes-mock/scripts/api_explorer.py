#!/usr/bin/env python3
"""Walk through Catalyst Center and SD-WAN Manager API calls and explain every response (encor-lab-17-02).

Each step sends one request, prints the status code, its class, what it means for the client,
and the payload field that matters. The default target is the local mock
(python3 controller_mock.py); --base-url can point at a DevNet sandbox, where the same
steps apply but data, ids and error texts differ.

Password: env LAB_CTRL_PASSWORD, otherwise a getpass prompt. Users: netops (rw), observer (ro).
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys

import requests

MEANING = {
    200: "OK - success, body holds the result",
    201: "Created - resource created",
    202: "Accepted - work queued; poll the task URL",
    204: "No Content - success, empty body",
    400: "Bad Request - fix the payload or parameters",
    401: "Unauthorized - credentials/token/session missing or invalid",
    403: "Forbidden - authenticated, but this role or a missing CSRF token blocks it",
    404: "Not Found - wrong path or unknown id",
    405: "Method Not Allowed - see the Allow header",
    415: "Unsupported Media Type - wrong Content-Type",
    429: "Too Many Requests - wait Retry-After seconds",
    500: "Internal Server Error - server-side fault",
    503: "Service Unavailable - retry later (Retry-After)",
}


def status_class(code: int) -> str:
    return {2: "2xx success", 3: "3xx redirect", 4: "4xx client error", 5: "5xx server error"}.get(code // 100, "?")


def show(step: str, resp: requests.Response, key: str = "") -> None:
    print(f"\n[{step}] {resp.request.method} {resp.request.path_url}")
    print(f"  status : {resp.status_code} ({status_class(resp.status_code)}) - {MEANING.get(resp.status_code, resp.reason)}")
    for header in ("Retry-After", "Allow", "Set-Cookie", "Content-Type"):
        if header in resp.headers:
            print(f"  header : {header}: {resp.headers[header]}")
    ctype = resp.headers.get("Content-Type", "")
    if "json" in ctype:
        data = resp.json()
        print(f"  {key or 'body'} : {json.dumps(pick(data, key) if key else data)[:160]}")
    elif resp.content:
        print(f"  body   : ({ctype}) {resp.text[:80]!r}")
    else:
        print("  body   : (empty)")


def pick(data, dotted: str):
    for part in dotted.split("."):
        data = data[int(part)] if isinstance(data, list) else data[part]
    return data


def catalyst_center(base: str, user: str, password: str, timeout: float) -> None:
    s = requests.Session()
    api = f"{base}/dna/intent/api/v1"
    show("CC-1 no token", s.get(f"{api}/network-device", timeout=timeout), "response.message")
    show("CC-2 wrong password", s.post(f"{base}/dna/system/api/v1/auth/token", auth=(user, password + "x"), timeout=timeout))
    r = s.post(f"{base}/dna/system/api/v1/auth/token", auth=(user, password), timeout=timeout)
    show("CC-3 token", r, "Token")
    s.headers["X-Auth-Token"] = r.json()["Token"]
    r = s.get(f"{api}/network-device", params={"offset": 1, "limit": 3}, timeout=timeout)
    show("CC-4 device page 1", r, "response")
    first_id = r.json()["response"][0]["id"]
    show("CC-5 device count", s.get(f"{api}/network-device/count", timeout=timeout), "response")
    show("CC-6 bad limit", s.get(f"{api}/network-device", params={"limit": 1000}, timeout=timeout), "response.message")
    show("CC-7 unknown id", s.get(f"{api}/network-device/00000000-0000-0000-0000-000000000000", timeout=timeout),
         "response.message")
    show("CC-8 wrong method", s.get(f"{api}/network-device-poller/cli/read-request", timeout=timeout))
    show("CC-9 wrong media type", s.post(f"{api}/network-device-poller/cli/read-request", data="commands=show version",
                                         headers={"Content-Type": "text/plain"}, timeout=timeout), "response.message")
    show("CC-10 missing field", s.post(f"{api}/network-device-poller/cli/read-request", json={"commands": ["show clock"]},
                                       timeout=timeout), "response.message")
    r = s.post(f"{api}/network-device-poller/cli/read-request",
               json={"commands": ["show clock"], "deviceUuids": [first_id]}, timeout=timeout)
    show("CC-11 command runner", r, "response")
    if r.status_code != 202:
        print("  -> no task was created, so there is nothing to poll")
        return
    task_id = r.json()["response"]["taskId"]
    r = s.get(f"{api}/task/{task_id}", timeout=timeout)
    show("CC-12 task", r, "response")
    progress = r.json()["response"]["progress"]
    if progress.startswith("{"):
        file_id = json.loads(progress)["fileId"]
        show("CC-13 result file", s.get(f"{api}/file/{file_id}", timeout=timeout), "0.commandResponses.SUCCESS")


def sdwan(base: str, user: str, password: str, timeout: float) -> None:
    s = requests.Session()
    show("VM-1 no session", s.get(f"{base}/dataservice/device", timeout=timeout), "error")
    show("VM-2 wrong password", s.post(f"{base}/j_security_check",
                                       data={"j_username": user, "j_password": password + "x"}, timeout=timeout))
    show("VM-3 login", s.post(f"{base}/j_security_check", data={"j_username": user, "j_password": password},
                              timeout=timeout))
    r = s.get(f"{base}/dataservice/client/token", timeout=timeout)
    show("VM-4 XSRF token", r)
    xsrf = r.text
    show("VM-5 devices", s.get(f"{base}/dataservice/device", timeout=timeout), "data")
    show("VM-6 BFD without deviceId", s.get(f"{base}/dataservice/device/bfd/sessions", timeout=timeout), "error")
    show("VM-7 BFD sessions", s.get(f"{base}/dataservice/device/bfd/sessions", params={"deviceId": "10.255.1.1"},
                                    timeout=timeout), "data")
    body = {"name": "LAB-BRANCHES", "type": "site", "entries": [{"siteId": "100"}, {"siteId": "200"}]}
    show("VM-8 POST without XSRF", s.post(f"{base}/dataservice/template/policy/list/site", json=body, timeout=timeout),
         "error")
    s.headers["X-XSRF-TOKEN"] = xsrf
    r = s.post(f"{base}/dataservice/template/policy/list/site", json=body, timeout=timeout)
    show("VM-9 POST with XSRF", r)
    show("VM-10 POST duplicate", s.post(f"{base}/dataservice/template/policy/list/site", json=body, timeout=timeout),
         "error")
    if r.ok:
        show("VM-11 DELETE list", s.delete(f"{base}/dataservice/template/policy/list/site/{r.json()['listId']}",
                                           timeout=timeout))
    show("VM-12 logout", s.get(f"{base}/logout", timeout=timeout))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--base-url", default="http://127.0.0.1:8443")
    parser.add_argument("--user", default="netops")
    parser.add_argument("--api", choices=["cc", "sdwan", "both"], default="both")
    parser.add_argument("--timeout", type=float, default=10.0)
    args = parser.parse_args(argv)
    password = os.environ.get("LAB_CTRL_PASSWORD") or getpass.getpass("controller password: ")
    try:
        if args.api in ("cc", "both"):
            catalyst_center(args.base_url, args.user, password, args.timeout)
        if args.api in ("sdwan", "both"):
            sdwan(args.base_url, args.user, password, args.timeout)
    except requests.RequestException as exc:
        print(f"connection problem: {exc}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
