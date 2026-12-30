# Lab 05-05 — Secure Endpoint Response: Outbreak Control, Isolation and an API Playbook

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-05-secure-endpoint-api-isolation-outbreak-control` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any workstation (VMware Workstation, VirtualBox or a container); optional Windows 11 evaluation VM |
| Requirements | Python 3.10+, requests, pytest (free); optional Secure Endpoint evaluation with a read/write API credential |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.5, 5.6 |
| Validation status | Static review — `se_api.py` and `respond.py` were run here against `mock_se_api.py`; 6 tests pass (section 10 is real output); not run against a real Secure Endpoint cloud |

## 1. Objective

- Configure **Outbreak Control**: simple custom detections (SHA-256 lists), advanced custom detections (signatures),
  application blocking and allowed-application lists, network IP block/allow lists, endpoint IOCs.
- Configure **endpoint isolation** in policy (allow-list for management access) and start/stop it.
- Automate the response through **API v1** safely: event-type IDs, paging, dry run, idempotency, input validation.
- Interpret events to decide **which hosts need action** (detected-and-quarantined vs detected-only vs executed vs
  quarantine failure).

**Success criteria (measurable):** `pytest -q` prints `6 passed`; the dry run lists exactly 1 host to isolate, 1 already
isolated and 2 hashes to add; after two `--apply` runs the mock shows **one** isolation call and **two** list entries;
(optional console) WIN-EP shows *Isolated* and the SHA-256 appears in the `LAB-SOC-BLOCK` simple custom detection list.

## 2. Scenario

Lab 05-03 showed WS-AUDIT-07 executed the test file under an Audit policy, and a loader hash caused a quarantine
failure on WS-FIN-22. The SOC wants a playbook that acts within minutes: isolate every host where a threat was not
stopped and block the hash everywhere — but nothing may change without a dry-run review.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| SOAR-HOST | Runs API client, playbook, mock, tests | Ubuntu 24.04 + Python 3 | Yes | 1 |
| WIN-EP | Optional endpoint to isolate | Windows 11 evaluation + Secure Endpoint connector | Evaluation | 0–1 |
| Secure Endpoint console | Optional real cloud | Evaluation / dCloud, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
sequenceDiagram
    participant P as respond.py
    participant A as Secure Endpoint API v1
    P->>A: GET /v1/event_types (names -> ids)
    P->>A: GET /v1/events?event_type[]=..&start_date=.. (page 1)
    A-->>P: data + metadata.links.next
    P->>A: GET next ... until no next
    P->>P: plan(): hosts not protected, hashes to block
    P->>A: GET /v1/file_lists/simple_custom_detections (find list guid)
    loop each host
        P->>A: GET /v1/computers?hostname[]=.. -> connector_guid
        P->>A: GET /v1/computers/{guid}/isolation
        P->>A: PUT /v1/computers/{guid}/isolation (only with --apply, only if not isolated)
    end
    P->>A: POST /v1/file_lists/{list}/files/{sha256} (only with --apply)
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SOAR-HOST | eth0 | 10.0.10.60/24 | needs HTTPS to the regional API host (or 127.0.0.1 for the mock) |
| WIN-EP | eth0 | 10.0.10.51/24 | isolation allow-list must keep the console reachable |

## 6. VLAN Table

Not applicable — one flat lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/se_api.py](scripts/se_api.py) | API v1 client (Basic auth, paging, isolation, simple custom detections) |
| [scripts/respond.py](scripts/respond.py) | Playbook (dry run default) |
| [scripts/mock_se_api.py](scripts/mock_se_api.py) | Local mock with paging and isolation states |
| [scripts/test_respond.py](scripts/test_respond.py) | Tests |

## 8. Implementation Steps

**Task 1 — Outbreak control in the console (optional, labels as in the console at the time of writing).**

| Object | Console path | Use in this lab |
|---|---|---|
| Simple custom detection list `LAB-SOC-BLOCK` | Outbreak Control > Custom Detections - Simple | block hashes found by the SOC |
| Advanced custom detections | Outbreak Control > Custom Detections - Advanced | ClamAV-format signatures (patterns, not hashes) |
| Blocked applications / Allowed applications | Outbreak Control > Application Control | stop a vulnerable tool from running; allow a business tool that is falsely convicted |
| Network IP block/allow lists | Outbreak Control > Network - IP Block & Allow Lists | used by Device Flow Correlation |
| Endpoint IOCs | Outbreak Control > Endpoint IOC | OpenIOC-based scans (Windows) |

Attach `LAB-SOC-BLOCK` to the Windows policy (policy > Outbreak Control > Custom Detections - Simple). A list only acts
on endpoints whose policy references it.

**Task 2 — Isolation in policy.** Policy > Advanced Settings > Endpoint Isolation: enable, and allow-list the addresses
the SOC needs during isolation (for example the management/DNS servers). Isolation keeps the connector talking to the
cloud while blocking other traffic.

**Task 3 — API credential.** Accounts > API Credentials > new credential with **read & write** scope; the API key is
shown once — store it in a vault and export it only as `SE_API_KEY`. Use the API host of your region.

**Task 4 — Tests and mock.**

```bash
cd scripts
python3 -m pytest -q
python3 mock_se_api.py 8097 &
export SE_API_BASE=http://127.0.0.1:8097 SE_CLIENT_ID=lab-client SE_API_KEY=lab-key
python3 respond.py --since 2026-12-30T00:00:00+00:00 --scd-list LAB-SOC-BLOCK          # dry run
python3 respond.py --since 2026-12-30T00:00:00+00:00 --scd-list LAB-SOC-BLOCK --apply
python3 respond.py --since 2026-12-30T00:00:00+00:00 --scd-list LAB-SOC-BLOCK --apply  # idempotent re-run
```

**Task 5 — Read the decisions.** Explain why WS-PROTECT-01 is not isolated (Threat Detected + Threat Quarantined for the
same SHA-256), why WS-AUDIT-07 is (detected only + executed), why WS-FIN-22 is listed but not re-isolated (already
isolated), and why the retrospective event on WS-PROTECT-03 is **not** a trigger in this playbook (it needs scoping
first — lab 05-09).

**Task 6 — Release.** After investigation stop isolation (`DELETE .../isolation` or the console button) and watch the
state go `pending_stop` → `not_isolated`.

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 6 passed |
| Dry run | `WS-AUDIT-07: WOULD isolate`, `WS-FIN-22: already isolated`, two `WOULD add` lines |
| `--apply` twice | one isolation call, two list entries (mock state / console) |
| Console (optional) | WIN-EP isolation status *Isolated*; event *Endpoint isolation start* |

## 10. Expected Output

Real output captured here against the mock:

```text
$ python3 -m pytest -q -p no:cacheprovider
......                                                                   [100%]
6 passed in 3.17s

$ python3 respond.py --since 2026-12-30T00:00:00+00:00 --scd-list LAB-SOC-BLOCK
WS-AUDIT-07: WOULD isolate (state not_isolated)
WS-FIN-22: already isolated
1111111111111111...: WOULD add to LAB-SOC-BLOCK
275a021bbfb6489e...: WOULD add to LAB-SOC-BLOCK

$ python3 respond.py --since 2026-12-30T00:00:00+00:00 --scd-list LAB-SOC-BLOCK --apply
WS-AUDIT-07: isolation -> pending_start
WS-FIN-22: already isolated
1111111111111111...: added to LAB-SOC-BLOCK
275a021bbfb6489e...: added to LAB-SOC-BLOCK
```

## 11. Troubleshooting Scenarios

**Fault 1 — 401 Unauthorized.** Break: `export SE_API_KEY=wrong`. Symptom: `HTTPError: 401`. Causes in real life: wrong
key, key regenerated, or the credential belongs to another organisation/region. Fix: regenerate; check region host.

**Fault 2 — Only part of the events processed.** Break: in `_paged` return after the first page. Symptom:
`test_paging_returns_all_trigger_events` fails (2 instead of 5). Real APIs page results; always follow
`metadata.links.next`.

**Fault 3 — `ValueError: unknown event types`.** Break: typo `"Threat Detcted"`. The client resolves names through
`/v1/event_types`; hard-coding numeric IDs or misspelling names silently returns nothing in many scripts — fail loudly.

**Fault 4 — Isolation returns 4xx.** Causes: read-only credential, connector version or OS without isolation support,
isolation not enabled in the policy. Diagnose with the error body; check policy and credential scope.

**Fault 5 — Hash added but endpoints still run the file.** Cause: the SCD list is not referenced by the group's policy,
or the policy has not been pulled yet. Check policy > Outbreak Control and the computer's policy serial.

## 12. Final Solution

Outbreak control list attached to the policy; isolation enabled with a management allow-list; playbook
[respond.py](scripts/respond.py) using [se_api.py](scripts/se_api.py): dry run by default, triggers = executed,
quarantine failure, or detection without quarantine; isolation only if not already isolated; SHA-256 validated before
POST.

## 13. Lessons Learned

- A detection followed by a quarantine for the same hash on the same host is a success; act on the others.
- Isolation is reversible containment; keep the console and IR tooling reachable through the allow-list.
- Outbreak lists work only through policies; check the binding.
- Security automation needs dry run, idempotency, paging and loud failure on bad input.

## 14. Cleanup and Reset

1. Stop the mock; `unset SE_API_BASE SE_CLIENT_ID SE_API_KEY`; delete `scripts/__pycache__`.
2. Console: stop isolation on WIN-EP, remove the lab hashes from `LAB-SOC-BLOCK`, detach and delete the list, revoke
   the API credential.
