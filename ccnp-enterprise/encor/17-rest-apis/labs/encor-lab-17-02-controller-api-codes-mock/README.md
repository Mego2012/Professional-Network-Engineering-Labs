# Lab 17-02 — Catalyst Center and SD-WAN Manager APIs: Authentication, Status Codes and Payloads

| Item | Value |
|---|---|
| Lab ID | `encor-lab-17-02-controller-api-codes-mock` |
| Track / Module | CCNP ENCOR — [17 REST APIs](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Any host with Python 3.10+ and curl (offline mock); optional DevNet sandboxes; optional CML, EVE-NG or GNS3 for Task 11 |
| Requirements | Python 3.10+, requests, pytest, curl (free); optional free Cisco DevNet Catalyst Center / SD-WAN sandboxes; optional Catalyst 8000V 17.9+ (CML reference image or own licence) — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.4 APIs for Catalyst Center and SD-WAN Manager; 6.5 Interpret REST API response codes and results in payload |
| Validation status | Static review — the mock, explorer and 6 pytest tests run offline and pass `ruff`; DevNet sandbox steps not executed |

## 1. Objective

- Describe the API families and authentication models of **Catalyst Center** (Intent API, token in `X-Auth-Token`,
  `response` wrapper, asynchronous tasks) and **SD-WAN Manager** (`/dataservice` REST, `JSESSIONID` session cookie,
  `X-XSRF-TOKEN` for writes, `header`/`data` wrapper).
- Send requests with `curl` and Python `requests`, and interpret 200, 202, 400, 401, 403, 404, 405, 415, 429 and 503
  together with the headers (`Retry-After`, `Allow`, `Set-Cookie`, `Content-Type`) and error payloads.
- Extract the field that matters from a payload: token, device list, count, `taskId`, `progress` → `fileId`,
  `listId`, `error.details`.
- Calculate pagination with `offset`/`limit` and follow an asynchronous task to its result.

## 2. Scenario

Before the operations team writes any automation against its controllers, the architect wants every engineer to
know what each controller API answers in the good and the bad cases. Production controllers must not be used for
experiments, so you work against a local mock that follows the documented request flow of both APIs, and you can
repeat the exercise against Cisco's free DevNet sandboxes.

## 3. Required Devices

| Device | Role | Image / software | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Runs `controller_mock.py`, curl and the Python explorer | Ubuntu 22.04/24.04 (or macOS/WSL) with Python 3.10+ | 1 | Yes |
| SANDBOX | Optional real APIs | Cisco DevNet Catalyst Center and Catalyst SD-WAN sandboxes | — | Free Cisco account; always-on or reservable |
| BR1-CE1 | Optional managed device (Task 11) | Catalyst 8000V 17.9+ | 1 | CML reference image or own licence |

**About the mock.** It listens on `127.0.0.1:8443` over **plain HTTP** (real controllers use HTTPS with a certificate
you must verify). Paths, methods, headers, wrapper keys and status codes follow the public API documentation;
error message texts, ids and extra fields are invented and will differ on a real controller. Users: `netops`
(read-write) and `observer` (read-only); the password comes from `MOCK_CTRL_PASSWORD` (default `CHANGE_ME_LAB_ONLY`).

```bash
cd ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-02-controller-api-codes-mock
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
```

## 4. Topology

```mermaid
flowchart LR
    subgraph AUTOMATION["AUTOMATION host"]
        C["curl / api_explorer.py"] -- "HTTP 127.0.0.1:8443" --> M["controller_mock.py<br/>/dna/... Catalyst Center<br/>/j_security_check, /dataservice/... SD-WAN Manager"]
    end
    C -. "HTTPS (optional)" .-> S["DevNet sandboxes"]
```

```mermaid
sequenceDiagram
    participant C as Client
    participant CC as Catalyst Center
    participant VM as SD-WAN Manager
    C->>CC: POST /dna/system/api/v1/auth/token (Basic)
    CC-->>C: 200 {"Token": "..."}
    C->>CC: POST .../network-device-poller/cli/read-request (X-Auth-Token)
    CC-->>C: 202 {"response": {"taskId": ...}}
    C->>CC: GET .../task/{taskId}
    CC-->>C: 200 progress {"fileId": ...}
    C->>VM: POST /j_security_check (form j_username, j_password)
    VM-->>C: 200 + Set-Cookie JSESSIONID (failed login: 200 + HTML page)
    C->>VM: GET /dataservice/client/token
    VM-->>C: 200 text token
    C->>VM: POST /dataservice/... (cookie + X-XSRF-TOKEN)
    VM-->>C: 200 {"listId": ...}
```

## 5. IP Addressing Table

| Device | Interface | Address | Description |
|---|---|---|---|
| AUTOMATION | lo | 127.0.0.1:8443 | Mock controller (Catalyst Center and SD-WAN Manager paths on one port) |
| AUTOMATION | eth0 | DHCP / NAT | Optional Internet access for DevNet sandboxes |
| AUTOMATION | eth1 | 10.1.99.50/24 | Optional, to BR1-CE1 (Task 11) |
| BR1-CE1 | GigabitEthernet1 | 10.1.99.1/24 | Optional device, same address as its record in the mock |

Device data inside the mock uses `10.0.99.0/24`, `10.1.99.0/24`, `10.2.99.0/24` (Catalyst Center inventory) and
system IPs `10.255.x.x` with TLOC addresses in `198.51.100.0/24` and `203.0.113.0/24` (SD-WAN).

## 6. VLAN Table

Not applicable — the lab exercises controller northbound APIs only; no switching is configured.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/controller_mock.py](scripts/controller_mock.py) | Offline mock of both controller APIs with optional fault injection |
| [scripts/api_explorer.py](scripts/api_explorer.py) | Runs 25 annotated calls (CC-1…13, VM-1…12) and explains each response |
| [scripts/requirements.txt](scripts/requirements.txt) | requests, pytest |
| [tests/test_17_02_status_codes.py](tests/test_17_02_status_codes.py) | Offline tests that pin every status code used in the worksheet |

| [configs/final/BR1-CE1.cfg](configs/final/BR1-CE1.cfg) | Optional Task 11: device-side prerequisites for controller management |

Tasks 1–10 need no device configuration.

## 8. Implementation Steps

Open two terminals in the lab directory. Terminal 1 runs the mock; terminal 2 sends requests.

**Task 1 — Start the mock and set the password once.**

```bash
# terminal 1
read -rsp "lab password: " MOCK_CTRL_PASSWORD && export MOCK_CTRL_PASSWORD
python3 scripts/controller_mock.py
# terminal 2
read -rsp "lab password: " LAB_CTRL_PASSWORD && export LAB_CTRL_PASSWORD   # same value
B=http://127.0.0.1:8443; API=$B/dna/intent/api/v1
```

**Task 2 — Catalyst Center authentication.** Record the status code and the key payload field of each call in a
worksheet (`-w` prints the code):

```bash
curl -s -w '\n%{http_code}\n' $API/network-device                                        # (a) no token
curl -s -w '\n%{http_code}\n' -X POST -u "netops:wrong" $B/dna/system/api/v1/auth/token    # (b) bad password
TOKEN=$(curl -s -X POST -u "netops:$LAB_CTRL_PASSWORD" $B/dna/system/api/v1/auth/token | python3 -c 'import json,sys;print(json.load(sys.stdin)["Token"])')
echo "$TOKEN"                                                                             # (c)
H="X-Auth-Token: $TOKEN"
```

Explain why (a) and (b) are both 401 although the causes differ, and which header carries the token afterwards.

**Task 3 — Read inventory and paginate.**

```bash
curl -s -H "$H" "$API/network-device/count" | python3 -m json.tool
curl -s -H "$H" "$API/network-device?offset=1&limit=3" | python3 -c 'import json,sys;[print(d["hostname"],d["reachabilityStatus"]) for d in json.load(sys.stdin)["response"]]'
```

Calculate the `offset` values that fetch the remaining devices with `limit=3` (offset starts at **1**), fetch them,
and write down the device that is `Unreachable` and its `softwareVersion`. Then filter on the server instead of in
Python: `curl -s -H "$H" "$API/network-device?family=Routers" | python3 -m json.tool`.

**Task 4 — Asynchronous command runner (202 → task → file).**

```bash
ID=$(curl -s -H "$H" "$API/network-device?hostname=HQ-CORE1" | python3 -c 'import json,sys;print(json.load(sys.stdin)["response"][0]["id"])')
curl -s -i -H "$H" -H "Content-Type: application/json" \
     -d "{\"commands\": [\"show clock\"], \"deviceUuids\": [\"$ID\"]}" \
     $API/network-device-poller/cli/read-request
TASK=<taskId from the response>
curl -s -H "$H" $API/task/$TASK | python3 -m json.tool
FILE=<fileId inside the progress string>
curl -s -H "$H" $API/file/$FILE | python3 -m json.tool
```

Note that `progress` is a **string that contains JSON**: it must be parsed a second time.

**Task 5 — Provoke and interpret client errors.** Predict each code first, then run:

```bash
curl -s -w '\n%{http_code}\n' -H "$H" "$API/network-device?limit=1000"                         # limit out of range
curl -s -w '\n%{http_code}\n' -H "$H" $API/network-device/00000000-0000-0000-0000-000000000000  # unknown id
curl -s -i -H "$H" $API/network-device-poller/cli/read-request | head -5                       # GET on a POST-only resource
curl -s -w '\n%{http_code}\n' -H "$H" -H "Content-Type: text/plain" -d 'show clock' $API/network-device-poller/cli/read-request
curl -s -w '\n%{http_code}\n' -H "$H" -H "Content-Type: application/json" -d '{"commands": ["show clock"]}' $API/network-device-poller/cli/read-request
curl -s -w '\n%{http_code}\n' -H "$H" -H "Content-Type: application/json" -d '{"commands": [show clock]}' $API/network-device-poller/cli/read-request
OBS=$(curl -s -X POST -u "observer:$LAB_CTRL_PASSWORD" $B/dna/system/api/v1/auth/token | python3 -c 'import json,sys;print(json.load(sys.stdin)["Token"])')
curl -s -w '\n%{http_code}\n' -H "X-Auth-Token: $OBS" -H "Content-Type: application/json" \
     -d "{\"commands\": [\"show clock\"], \"deviceUuids\": [\"$ID\"]}" $API/network-device-poller/cli/read-request
```

**Task 6 — Server-side and throttling responses.** Stop the mock (Ctrl+C) and restart it with faults:
`python3 scripts/controller_mock.py --faults rate-limit,busy-once`. Get a new token, then call
`curl -s -i -H "$H" "$API/network-device?limit=3"` four times. Record the 503 on the first call and the 429 on a
later one, and the value of `Retry-After` for both. Write down what a script must do for each and why it must not
retry a 400 the same way. Restart the mock without `--faults` afterwards.

**Task 7 — SD-WAN Manager session, CSRF token and payloads.**

```bash
curl -s -i -d "j_username=netops&j_password=wrong" $B/j_security_check | head -8          # (a) failed login
curl -s -i -c jar.txt --data-urlencode "j_username=netops" --data-urlencode "j_password=$LAB_CTRL_PASSWORD" $B/j_security_check | head -8
XSRF=$(curl -s -b jar.txt $B/dataservice/client/token); echo "$XSRF"
curl -s -b jar.txt $B/dataservice/device | python3 -c 'import json,sys;[print(d["host-name"],d["system-ip"],d["reachability"]) for d in json.load(sys.stdin)["data"]]'
curl -s -w '\n%{http_code}\n' -b jar.txt $B/dataservice/device/bfd/sessions                 # missing deviceId
curl -s -b jar.txt "$B/dataservice/device/bfd/sessions?deviceId=10.255.1.1" | python3 -m json.tool
BODY='{"name": "LAB-BRANCHES", "type": "site", "entries": [{"siteId": "100"}, {"siteId": "200"}]}'
curl -s -w '\n%{http_code}\n' -b jar.txt -H "Content-Type: application/json" -d "$BODY" $B/dataservice/template/policy/list/site
curl -s -w '\n%{http_code}\n' -b jar.txt -H "X-XSRF-TOKEN: $XSRF" -H "Content-Type: application/json" -d "$BODY" $B/dataservice/template/policy/list/site
curl -s -w '\n%{http_code}\n' -b jar.txt -H "X-XSRF-TOKEN: $XSRF" -H "Content-Type: application/json" -d "$BODY" $B/dataservice/template/policy/list/site
curl -s -b jar.txt $B/logout; rm -f jar.txt
```

Explain why the failed login (a) returns **200** and how a script must detect it (no `JSESSIONID` cookie, HTML
body). Identify which BFD session is down and its TLOC colour.

**Task 8 — Same flow in Python, then the tests.**

```bash
python3 scripts/api_explorer.py | tee /tmp/explorer.txt
python3 scripts/api_explorer.py --user observer --api cc
python3 -m pytest -q tests && ruff check scripts tests
```

Compare `/tmp/explorer.txt` with your worksheet; every code must match.

**Task 9 — Deliverable: API comparison card.** Fill in this table from your own observations, then check it against
the answer in section 10:

| Aspect | Catalyst Center Intent API | SD-WAN Manager API |
|---|---|---|
| Authentication call and result | | |
| How later requests prove identity | | |
| Extra protection for writes | | |
| Top-level wrapper of results | | |
| Long-running operations | | |
| How a failed login looks | | |

**Task 10 (optional) — Real sandboxes.** Point the explorer at a DevNet sandbox (HTTPS) and compare codes and
wrappers: `python3 scripts/api_explorer.py --base-url https://<sandbox-host> --api cc --user <sandbox-user>`.
Use the sandbox credentials from your DevNet reservation via `LAB_CTRL_PASSWORD`. Expect different data and
error texts, and do not run write steps on shared always-on sandboxes.

**Task 11 (optional) — The device behind the API record.** Build BR1-CE1 from
[configs/final/BR1-CE1.cfg](configs/final/BR1-CE1.cfg) (replace every `CHANGE_ME_LAB_ONLY`) and give AUTOMATION
10.1.99.50/24 on a second interface. A controller can only report what it can reach, so check the credentials
Catalyst Center discovery would use, then compare with the mock's record from Task 3:

```text
BR1-CE1# show ip ssh
BR1-CE1# show snmp user
BR1-CE1# show snmp group
BR1-CE1# show netconf-yang status
BR1-CE1# show version | include Version|uptime
```

```bash
ssh netadmin@10.1.99.1 "show version | include Version"
curl -s -H "$H" "$API/network-device?hostname=BR1-CE1" | python3 -m json.tool      # $H and $API from Tasks 2-3
```

Map each JSON field (`hostname`, `managementIpAddress`, `softwareVersion`, `reachabilityStatus`) to the CLI output
that a real controller would have derived it from, and note which field in the mock will not match your lab device
(the mock's `platformId` and version are invented).

## 9. Verification

| Step | Expected code | What it proves |
|---|---|---|
| Task 2 (a) / (b) / (c) | 401 / 401 / 200 with `Token` | Token-based auth; 401 = identity not established |
| Task 3 count, pages | 200, `response: 7`; offsets 1, 4, 7 | `response` wrapper; 1-based pagination |
| Task 4 POST / task / file | 202 → 200 (`endTime`, `progress` with `fileId`) → 200 | Asynchronous model |
| Task 5 | 400, 404, 405 (`Allow: POST`), 415, 400, 400, 403 | Client errors identify what to fix |
| Task 6 | 503 then 429, each with `Retry-After: 1` | Retry only these, after waiting |
| Task 7 | 200 HTML, 200 + `Set-Cookie`, 200 token, 200, 400, 200, 403, 200 `listId`, 400 duplicate | Session + CSRF model; `data` wrapper |
| Task 8 | Explorer output matches; `6 passed` | Same semantics from Python |
| Task 11 (optional) | — | `show snmp user` lists `ctrl-snmp` in group `CTRL-RO` with SHA/AES128; `show netconf-yang status` enabled; JSON fields mapped to CLI |

## 10. Expected Output

Explorer excerpt (representative; ids and tokens differ on each run):

```text
[CC-11 command runner] POST /dna/intent/api/v1/network-device-poller/cli/read-request
  status : 202 (2xx success) - Accepted - work queued; poll the task URL
  response : {"taskId": "fd019df2-...", "url": "/api/v1/task/fd019df2-..."}

[CC-12 task] GET /dna/intent/api/v1/task/fd019df2-...
  status : 200 (2xx success) - OK - success, body holds the result
  response : {"taskId": "fd019df2-...", "isError": false, "startTime": 1766400000000, "progress": "{\"fileId\": \"18e29f04-..."

[VM-2 wrong password] POST /j_security_check
  status : 200 (2xx success) - OK - success, body holds the result
  header : Content-Type: text/html
  body   : (text/html) '<html><head><title>Login</title></head><body>Invalid user or password</body></ht'

[VM-8 POST without XSRF] POST /dataservice/template/policy/list/site
  status : 403 (4xx client error) - Forbidden - authenticated, but this role or a missing CSRF token blocks it
  error : {"message": "Forbidden", "details": "missing or wrong X-XSRF-TOKEN header", "code": "LAB403"}
```

Task 3: the remaining pages use `offset=4&limit=3` and `offset=7&limit=3`; `HQ-ASW2` is `Unreachable` and runs
17.6.5. Task 7: the BFD session from `198.51.100.10` to `203.0.113.30` on colour `biz-internet` is `down`.

<details><summary>Task 9 answer</summary>

| Aspect | Catalyst Center Intent API | SD-WAN Manager API |
|---|---|---|
| Authentication | `POST /dna/system/api/v1/auth/token` with HTTP Basic → `{"Token": ...}` | `POST /j_security_check` with form fields `j_username`/`j_password` → `JSESSIONID` cookie |
| Later requests | `X-Auth-Token: <token>` header | Session cookie |
| Write protection | Role-based access (read-only role → 403) | `X-XSRF-TOKEN` from `/dataservice/client/token` on POST/PUT/DELETE, plus RBAC |
| Wrapper | `{"response": ..., "version": "1.0"}` | `{"header": {...}, "data": [...]}` |
| Long-running work | 202 + `taskId`, poll `/task/{id}`, result via `fileId` | Many reads are synchronous; device actions return an action id to poll |
| Failed login | 401 | 200 with an HTML login page and no session cookie |

</details>

## 11. Troubleshooting Scenarios

**Fault A — Every call after login returns 401.**
*Break it:* in Task 2 send the token as `-H "Authorization: Bearer $TOKEN"`.
*Symptom:* 401 `missing or invalid X-Auth-Token header` although the token is fresh.
*Diagnose:* `curl -v` shows which headers were sent; compare with the API documentation.
*Fix:* Catalyst Center expects `X-Auth-Token`. (In Task 6 with `--faults expire-token` the same 401 appears after
five calls because the token expired: get a new token.)

**Fault B — The SD-WAN script "logs in" but every call fails.**
*Break it:* use a wrong password and ignore the login response, as a naive script would.
*Symptom:* login returns **200**, then `GET /dataservice/device` returns 401.
*Diagnose:* `curl -i` on the login: `Content-Type: text/html`, no `Set-Cookie: JSESSIONID`.
*Fix:* treat login as failed unless a `JSESSIONID` cookie is set and the body is not HTML.

**Fault C — Writes return 403 even with the right user.**
*Break it:* reuse an `XSRF` value from an earlier session after logging in again.
*Symptom:* 403 `missing or wrong X-XSRF-TOKEN header`.
*Diagnose:* the CSRF token belongs to the session; compare `jar.txt` cookie and token timestamps.
*Fix:* fetch `/dataservice/client/token` after every new login.

**Fault D — `TypeError` when reading the command-runner result.**
*Break it:* in Python, read `r.json()["response"]["progress"]["fileId"]`.
*Symptom:* `TypeError: string indices must be integers` — `progress` is a string that contains JSON, not an object.
*Fix:* `json.loads(progress)["fileId"]` once `endTime` is present; until then keep polling.

## 12. Final Solution

The reference flow is [scripts/api_explorer.py](scripts/api_explorer.py); the Task 9 answer is in section 10.
A complete worksheet records: 401/401/200 (Task 2); 200, `7`, offsets 1/4/7 (Task 3); 202/200/200 (Task 4);
400/404/405/415/400/400/403 (Task 5); 503 and 429 with `Retry-After: 1` (Task 6); 200 HTML / 200 cookie / 200 token /
200 / 400 / 200 / 403 / 200 / 400 (Task 7).

## 13. Lessons Learned

- Two controllers, two authentication models: token header vs session cookie + CSRF token. Most "API is broken"
  tickets are authentication mistakes.
- Read the **class** first (2xx/4xx/5xx), then the code, then the payload: 4xx means change the request; only 429 and
  503 (and some 5xx) deserve a delayed retry, honouring `Retry-After`.
- 202 is success of *submission*, not of the work; the result arrives through the task.
- Do not trust 200 alone: a failed SD-WAN Manager login returns 200 with HTML.
- Pagination is part of the contract (`offset` is 1-based on Catalyst Center); scripts that ignore it silently miss
  devices.

## 14. Cleanup and Reset

```bash
# terminal 1: Ctrl+C stops the mock (all tokens, sessions and site lists are in memory only)
rm -f jar.txt /tmp/explorer.txt
unset LAB_CTRL_PASSWORD MOCK_CTRL_PASSWORD TOKEN OBS XSRF H B API
deactivate && rm -rf .venv
```

If you used a DevNet sandbox, delete anything you created there and release the reservation.
