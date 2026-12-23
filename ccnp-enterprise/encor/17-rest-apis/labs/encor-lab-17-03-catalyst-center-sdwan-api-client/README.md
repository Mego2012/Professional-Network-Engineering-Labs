# Lab 17-03 — Resilient Catalyst Center and SD-WAN Manager API Client

| Item | Value |
|---|---|
| Lab ID | `encor-lab-17-03-catalyst-center-sdwan-api-client` |
| Track / Module | CCNP ENCOR — [17 REST APIs](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any host with Python 3.10+ (offline mock with fault injection); optional DevNet sandboxes; optional CML, EVE-NG or GNS3 for Task 9 |
| Requirements | Python 3.10+, requests, jsonschema, pytest (free); optional free Cisco DevNet Catalyst Center / SD-WAN sandboxes; optional Catalyst 8000V 17.9+ (CML reference image or own licence) — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.4 Catalyst Center and SD-WAN Manager APIs; 6.5 Interpret response codes and payloads; 6.2 Construct valid JSON |
| Validation status | Static review — client, reconciliation tool and 18 pytest tests run offline against the mock and pass `ruff`; sandbox steps not executed |

## 1. Objective

- Implement a **status-code policy** in code: which responses are success, which are retried (429, 503 with
  `Retry-After`, bounded), which trigger re-authentication (401 on an expired Catalyst Center token), and which must
  fail fast (other 4xx), with the error payload turned into a readable exception.
- Handle the different authentication models of Catalyst Center (token) and SD-WAN Manager (session cookie + CSRF
  token), including the failed SD-WAN login that returns **200**.
- Page through Catalyst Center inventory correctly (`offset` starts at 1) and follow an asynchronous command-runner
  task to its result with a deadline.
- Build a reconciliation report from both controllers, validate it against a JSON Schema, and construct a request
  body file that passes the site-list schema before it is sent.
- Diagnose client bugs from logs and API-call counts.

## 2. Scenario

The WAN team keeps finding branch routers that are onboarded in SD-WAN Manager but missing in Catalyst Center, or
that run different software than the inventory claims. You are asked to turn last quarter's fragile scripts into a
client that survives rate limiting, token expiry and slow tasks, and to produce a daily JSON reconciliation report
plus a site list for the remediation change. The controllers are busy, so every behaviour is first proven against a
mock that injects the same failures.

## 3. Required Devices

| Device | Role | Image / software | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Runs the mock, the client library, the tool and the tests | Ubuntu 22.04/24.04 (or macOS/WSL), Python 3.10+ | 1 | Yes |
| SANDBOX | Optional real APIs | Cisco DevNet Catalyst Center and Catalyst SD-WAN sandboxes | — | Free Cisco account |
| BR2-CE1 | Optional device to check report evidence against (Task 9) | Catalyst 8000V 17.9+ | 1 | CML reference image or own licence |

`scripts/ccsd_mock.py` is the same teaching mock as in Lab 17-02 (localhost, plain HTTP, documented paths and codes,
invented texts). Fault flags: `rate-limit` (every 3rd call → 429), `expire-token` (token dies after 5 calls → 401),
`busy-once` (first inventory call → 503), `slow-task` (task needs 3 polls).

```bash
cd ccnp-enterprise/encor/17-rest-apis/labs/encor-lab-17-03-catalyst-center-sdwan-api-client
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
```

## 4. Topology

```mermaid
flowchart LR
    subgraph AUTOMATION["AUTOMATION host"]
        R["reconcile.py"] --> L["ccsd_client.py<br/>CatalystCenter / SdwanManager"]
        L -- "HTTP 127.0.0.1:8443" --> M["ccsd_mock.py --faults ..."]
        R --> J[("report.json<br/>reconcile-report.schema.json")]
    end
    L -. "HTTPS, optional" .-> S["DevNet sandboxes"]
```

```mermaid
flowchart TD
    A["response"] --> B{"status"}
    B -- "2xx expected" --> OK["return payload"]
    B -- "401 and Catalyst Center" --> RT["new token, repeat once"] --> B2{"status"}
    B2 -- "2xx" --> OK
    B2 -- "other" --> ERR
    B -- "429 / 503" --> W["sleep Retry-After<br/>attempt < max_retries"] --> A
    B -- "other 4xx/5xx" --> ERR["raise ApiError(status, message from payload)"]
```

## 5. IP Addressing Table

| Device | Interface | Address | Description |
|---|---|---|---|
| AUTOMATION | lo | 127.0.0.1:8443 | Mock serving both controller APIs |
| AUTOMATION | eth0 | DHCP / NAT | Optional Internet for sandboxes |
| AUTOMATION | eth1 | 10.2.99.50/24 | Optional, to BR2-CE1 (Task 9) |
| BR2-CE1 | GigabitEthernet1 | 10.2.99.1/24 | Optional device, same address as its record in the mock |

Data inside the mock: Catalyst Center routers `10.1.99.1` (BR1-CE1) and `10.2.99.1` (BR2-CE1); SD-WAN system IPs
`10.255.1.1`, `10.255.2.1`, `10.255.3.1` (sites 100, 200, 300).

## 6. VLAN Table

Not applicable — the lab works with controller northbound APIs only.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/ccsd_client.py](scripts/ccsd_client.py) | `BaseClient._send()` retry loop, `CatalystCenter` (token, pagination, command runner), `SdwanManager` (login check, CSRF, context manager), `ApiError` |
| [scripts/reconcile.py](scripts/reconcile.py) | Joins edges from both controllers, optional evidence collection, schema-validated report, exit codes |
| [scripts/schemas/reconcile-report.schema.json](scripts/schemas/reconcile-report.schema.json) | Report contract (`$defs`, `$ref`, `anyOf`, nullable types) |
| [scripts/schemas/site-list.schema.json](scripts/schemas/site-list.schema.json), [scripts/payloads/remediation-sites.json](scripts/payloads/remediation-sites.json) | Request-body contract and a reference body |
| [scripts/ccsd_mock.py](scripts/ccsd_mock.py) | Fault-injecting mock |
| [tests/test_17_03_client.py](tests/test_17_03_client.py) | 18 offline tests |
| [configs/final/BR2-CE1.cfg](configs/final/BR2-CE1.cfg) | Optional Task 9: the device behind one inventory record |

## 8. Implementation Steps

**Task 1 — Baseline and reading.** Run `python3 -m pytest -q tests` and `ruff check scripts tests`. Read
`ccsd_client.py` and answer: (a) which codes does `_send()` retry and how is the delay chosen? (b) Why is the 401
handling in `CatalystCenter.request()` and not in `_send()`? (c) What stops `devices()` from looping forever?
(d) Why does `SdwanManager.login()` look at cookies and the body instead of the status code? (e) Why is `sleep`
injectable?

**Task 2 — Watch the policy work.** Terminal 1:

```bash
read -rsp "lab password: " MOCK_CTRL_PASSWORD && export MOCK_CTRL_PASSWORD
python3 scripts/ccsd_mock.py --faults rate-limit,expire-token,busy-once,slow-task
```

Terminal 2 (same password in both variables):

```bash
read -rsp "lab password: " LAB_CC_PASSWORD && export LAB_CC_PASSWORD LAB_VM_PASSWORD=$LAB_CC_PASSWORD
python3 scripts/reconcile.py --page-size 1 --collect -v -o /tmp/reconcile.json; echo "exit=$?"
```

From the `-v` log, list every non-2xx response, the action the client took and the delay. Explain the final line
`API calls: Catalyst Center N`: why is N larger than the number of pages + task polls?

**Task 3 — Interpret the result payloads.** In `/tmp/reconcile.json` find: the device in both controllers with a
version mismatch, the device known only to SD-WAN Manager and why it is also flagged unreachable, and the
command-runner evidence. Check the report contract:

```bash
python3 -c "import json,jsonschema;jsonschema.validate(json.load(open('/tmp/reconcile.json')),json.load(open('scripts/schemas/reconcile-report.schema.json')));print('report VALID')"
```

**Task 4 — Prove fail-fast for client errors.** In a Python shell:

```python
import os, ccsd_client as c      # run from scripts/
cc = c.CatalystCenter("http://127.0.0.1:8443", "netops", os.environ["LAB_CC_PASSWORD"], sleep=print)
cc.request("GET", "/network-device", params={"limit": 1000})     # ApiError 400, no sleep printed
cc.request("GET", "/network-device/does-not-exist")               # ApiError 404
c.CatalystCenter("http://127.0.0.1:8443", "observer", os.environ["LAB_CC_PASSWORD"]).run_commands(["x"], ["show clock"])  # 403
c.SdwanManager("http://127.0.0.1:8443", "netops", "wrong").login()  # ApiError: login failed although HTTP 200
```

Record each exception message and which payload field `ApiError.describe()` used.

**Task 5 — Add a feature: honour `Retry-After` as an HTTP date.** RFC 9110 allows `Retry-After` to be either
seconds or an HTTP-date. Extend `_send()` so that a date is converted with `email.utils.parsedate_to_datetime()`
into a delay (minimum 0, maximum 30 s). Add a unit test that monkeypatches `session.request` to return a 503 with
`Retry-After: <date 2 s in the future>` and asserts the recorded sleep is between 0 and 2.

**Task 6 — Construct and validate a request body (JSON).** From the report, build a site list that contains the
site of every flagged SD-WAN edge. Write it by hand first, then generate it:

```bash
python3 - <<'EOF'
import json
rep = json.load(open("/tmp/reconcile.json"))
sites = {"10.255.1.1": "100", "10.255.2.1": "200", "10.255.3.1": "300"}   # system-ip -> site-id from /dataservice/device
body = {"name": "REMEDIATION-SITES", "description": "Edges flagged by reconcile.py", "type": "site",
        "entries": [{"siteId": sites[d["system_ip"]]} for d in rep["devices"] if d["issues"] and d["system_ip"]]}
json.dump(body, open("/tmp/site-list.json", "w"), indent=2)
EOF
python3 -c "import json,jsonschema;jsonschema.validate(json.load(open('/tmp/site-list.json')),json.load(open('scripts/schemas/site-list.schema.json')));print('body VALID')"
diff <(python3 -m json.tool /tmp/site-list.json) <(python3 -m json.tool scripts/payloads/remediation-sites.json) && echo "matches reference"
```

Then send it with the client and interpret the second attempt:

```python
import json, os, ccsd_client as c
with c.SdwanManager("http://127.0.0.1:8443", "netops", os.environ["LAB_VM_PASSWORD"]) as vm:
    print(vm.post("/template/policy/list/site", json.load(open("/tmp/site-list.json"))))   # {'listId': ...}
    vm.post("/template/policy/list/site", json.load(open("/tmp/site-list.json")))          # ApiError 400 duplicate
```

**Task 7 — Pipeline contract.** Show the three exit codes: issues found (1, Task 2), controller unreachable
(`python3 scripts/reconcile.py --cc-url http://127.0.0.1:9`; expect 2), and a clean run — edit nothing, but explain
which data in the mock would have to change for exit 0.

**Task 8 (optional) — Sandboxes.** Run the read-only part against DevNet sandboxes over HTTPS with the system trust
store (no `--ca-bundle` needed for publicly signed certificates):

```bash
export LAB_CC_URL=https://<catalyst-center-sandbox> LAB_CC_USER=<user> LAB_VM_URL=https://<sdwan-sandbox> LAB_VM_USER=<user>
python3 scripts/reconcile.py -v -o /tmp/sandbox.json
```

Sandbox inventories rarely share hostnames, so expect every device to be flagged; the point is that pagination,
authentication and the report contract work unchanged.

**Task 9 (optional) — Verify evidence at the source.** Build BR2-CE1 from
[configs/final/BR2-CE1.cfg](configs/final/BR2-CE1.cfg) (replace every `CHANGE_ME_LAB_ONLY`; AUTOMATION gets
10.2.99.50/24 on a second interface). The report's command-runner evidence for BR2-CE1 (collected because of its version
mismatch, Task 2 with `--collect`) comes from the mock and is labelled representative. Run the same commands on the real device and compare:

```bash
python3 -c "import json;r=json.load(open('/tmp/reconcile.json'));print(json.dumps(r,indent=2))" | grep -n -A3 BR2-CE1
ssh netadmin@10.2.99.1 "show version | include Version"
ssh netadmin@10.2.99.1 "show ip interface brief"
```

Then write the rule your tool should follow when a controller and the device disagree (for example version or
reachability): which source is authoritative for which field, and how the report should show the conflict. Check the
controller prerequisites on the device too: `show snmp user`, `show netconf-yang status`, `show ip ssh`.

## 9. Verification

| Check | Command / evidence | Expected |
|---|---|---|
| Unit and integration tests | `python3 -m pytest -q tests` | 18 passed (19+ with your Task 5 test) |
| Retry policy | Task 2 log | 503 and 429 retried after `1s`; token renewed silently; run completes |
| Report contract | Task 3 one-liner | `report VALID` |
| Fail-fast | Task 4 | 400/404/403 raise immediately, no sleep printed; failed SD-WAN login raises despite HTTP 200 |
| Request body contract | Task 6 | `body VALID`, `matches reference`, POST → `listId`, repeat → `ApiError ... 400 ... Duplicate list name` |
| Exit codes | Task 7 | 1 with issues, 2 when a controller is unreachable |
| Lint | `ruff check scripts tests` | `All checks passed!` |
| Device evidence (optional) | Task 9 | Mock evidence vs real CLI compared; authority rule written; SNMPv3 user and NETCONF present |

## 10. Expected Output

Task 2 (representative):

```text
WARNING GET /dna/intent/api/v1/network-device -> 503, retrying in 1s (1/4)
WARNING GET /dna/intent/api/v1/network-device -> 429, retrying in 1s (1/4)
WARNING GET /dna/intent/api/v1/task/56670e94-... -> 429, retrying in 1s (1/4)
BR1-CE1    CC:yes  SD-WAN:yes  OK
BR2-CE1    CC:yes  SD-WAN:yes  version mismatch: Catalyst Center 17.12.2, SD-WAN 17.9.4
BR3-CE1    CC:no   SD-WAN:yes  not managed by Catalyst Center; unreachable in at least one controller
API calls: Catalyst Center 16, SD-WAN Manager 4
exit=1
```

Report excerpt:

```json
"summary": {"devices": 3, "in_both": 2, "with_issues": ["BR2-CE1", "BR3-CE1"]},
"evidence": {"BR2-CE1": "BR2-CE1# show version\n(representative output)"}
```

<details><summary>Task 1 answers</summary>

(a) 429 and 503; `Retry-After` seconds when present, otherwise 1, 2, 4 … capped at 30 s, at most `max_retries`
retries. (b) Only Catalyst Center uses renewable tokens; the SD-WAN session is renewed by logging in again, and
`_send()` is shared. Renewing exactly once prevents a loop when the credentials themselves are wrong. (c) A page
shorter than `page_size` ends the generator. (d) SD-WAN Manager answers a failed login with 200 and an HTML page.
(e) Tests run in milliseconds instead of waiting for real back-off.

</details>

## 11. Troubleshooting Scenarios

**Fault A — Duplicate and missing devices.**
*Break it:* start `devices()` with `offset = 0`.
*Symptom:* `ApiError ... 400 ... offset must be >= 1`. On controllers that accept 0, the first page repeats one device
and the count is off by one — `test_pagination_returns_every_device_once` catches both.
*Fix:* Catalyst Center offsets are 1-based; next offset = offset + page_size.

**Fault B — The script never finishes under rate limiting.**
*Break it:* in `_send()` replace `for attempt in range(self.max_retries + 1):` with
`for attempt in itertools.count():` (add `import itertools`) and drop `or attempt == self.max_retries`.
*Symptom:* with a controller that keeps answering 503, the log repeats `retrying in 1s` forever and the delay grows
to the 30 s cap; `test_retries_are_bounded` never returns (stop it with Ctrl+C).
*Fix:* bound retries and surface the last response as an `ApiError` so the pipeline fails visibly.

**Fault C — 401 storm after one hour.**
*Break it:* in `CatalystCenter.request()` remove the 401 branch.
*Symptom:* with `--faults expire-token`, after five calls every request fails with
`ApiError ... 401: token expired`; the API-call counter stops growing.
*Diagnose:* the first 401 appears after a run of successful calls, which points to expiry, not to bad credentials.
*Fix:* renew the token once and repeat; if the repeat is also 401, raise (the account itself is the problem).

**Fault D — SD-WAN write rejected after a re-login.**
*Break it:* in `SdwanManager.login()` cache the `X-XSRF-TOKEN` in a module-level variable and reuse it across
`SdwanManager` instances.
*Symptom:* the second `with SdwanManager(...)` block's POST fails with `403 ... missing or wrong X-XSRF-TOKEN header`.
*Fix:* the CSRF token is bound to the session; fetch it after every login and drop it at logout.

## 12. Final Solution

The supplied `ccsd_client.py` and `reconcile.py` are the reference implementation, extended by your Task 5 HTTP-date
handling and test. Reference request body: [scripts/payloads/remediation-sites.json](scripts/payloads/remediation-sites.json).
Remediation in production would be: onboard BR3-CE1 in Catalyst Center (discovery or PnP), and align BR2-CE1's
software image or correct the inventory after a resync.

## 13. Lessons Learned

- Write the status-code policy down (section 4 flowchart) and implement exactly that; retries without bounds and
  re-authentication without a limit both turn outages into hangs.
- A 2xx code is not proof of success: SD-WAN login and asynchronous tasks need payload checks.
- Validate JSON on both sides of the wire: request bodies before sending, reports before publishing.
- Inject time (`sleep`) and faults so the unhappy paths are tested every day, not discovered during an incident.
- Count API calls; the number tells you how much load your automation puts on a shared controller.

## 14. Cleanup and Reset

```bash
# terminal 1: Ctrl+C stops the mock; tokens, sessions and site lists exist only in memory
rm -f /tmp/reconcile.json /tmp/site-list.json /tmp/sandbox.json
git checkout -- scripts/ tests/            # remove your Task 5 changes if you want to repeat the lab
unset MOCK_CTRL_PASSWORD LAB_CC_PASSWORD LAB_VM_PASSWORD LAB_CC_URL LAB_CC_USER LAB_VM_URL LAB_VM_USER
deactivate && rm -rf .venv
```

On a sandbox, delete anything you created (site lists) and release the reservation.
