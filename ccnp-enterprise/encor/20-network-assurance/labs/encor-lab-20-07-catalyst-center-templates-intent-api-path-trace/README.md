# Lab 20-07 — Catalyst Center Workflows: Day-N CLI Template, Issue Triage and Path Trace via the Intent API

**Scope:** Exam — ENCOR 350-401 v1.2 (4.5 Catalyst Center for configuration, monitoring and management; 6.4/6.5 Catalyst Center APIs and payloads)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-07-catalyst-center-templates-intent-api-path-trace` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Cat8000v 17.9+, IOSv 15.9, Ubuntu with Python 3.10+, two Linux containers (5 nodes, CML-Free); **no Catalyst Center appliance needed** — optional DevNet always-on sandbox. See lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.5, 6.4, 6.5 |
| Validation status | Static review — configs checked by `tools/lint_configs.py`; scripts pass `ruff` and the offline `pytest` suite was executed; not executed on an emulator or against a live Catalyst Center |

## 1. Objective

- Write a Catalyst Center **regular (Day-N) CLI template** in Jinja2 with loops and variables, render it, and lint it before provisioning.
- Apply the rendered template to an IOS XE router and verify it — the same result Catalyst Center's provisioning would produce.
- Authenticate to the Intent API with a token, list active **issues** and prioritise them (P1–P4, AI-driven flag).
- Run a **path trace** (flow-analysis: POST, poll, GET) and interpret the hop-by-hop ACL analysis in the JSON payload.
- Confirm the controller's finding on the devices, fix the fault, and verify the flow end to end.

## 2. Scenario

Branch-1 is being onboarded to Catalyst Center. Your first job is to standardise its Day-N settings
(banner, NTP, DNS, syslog, SNMP location, management ACL, user interface) in a template the
provisioning team can reuse for 40 branches. The same morning the help desk escalates: "Branch-1
users cannot open the HR application (10.0.100.10, TCP 443)". Catalyst Center already raised an
issue; you use its API rather than the GUI so the same steps can later run from a ticketing system.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 (BR1-R1) | Branch router, template target | Cat8000v 17.9+ | 1 |
| R2 (HQ-R2) | DC edge with `DC-PROTECT` ACL | IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SRV1 | Application on TCP 443 (`python3 -m http.server 443` is enough for a TCP test) | Alpine/Ubuntu container | 1 |
| PC1 | Branch user | Alpine/Ubuntu container | 1 |
| AUTOMATION | Python 3.10+, `pip install requests jinja2 pyyaml pytest`; NTP and syslog server | Ubuntu 22.04/24.04 | 1 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 10.0.10.10"] -- "10.0.10.0/24 — Gi2 .1" --- R1["R1 = BR1-R1 Cat8000v<br/>Lo0 10.0.0.1"]
    AUTO["AUTOMATION 10.0.99.50<br/>render_template.py · cc_api.py"] -- "10.0.99.0/24 — Gi3 .1" --- R1
    R1 -- "Gi1 .1 — 10.255.12.0/30 — Gi0/0 .2" --- R2["R2 = HQ-R2 IOSv<br/>Lo0 10.0.0.2"]
    R2 -- "Gi0/1 .1 (DC-PROTECT out) — 10.0.100.0/24" --- SRV1["SRV1 10.0.100.10<br/>TCP 443"]
    AUTO -. "HTTPS Intent API (live) or fixtures/ (offline)" .- CC["Catalyst Center<br/>(not emulated)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID / management address |
| R1 | Gi1 | 10.255.12.1/30 | WAN to R2 |
| R1 | Gi2 | 10.0.10.1/24 | Users (configured by the template) |
| R1 | Gi3 | 10.0.99.1/24 | Management |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | WAN to R1 |
| R2 | Gi0/1 | 10.0.100.1/24 | DC LAN, ACL `DC-PROTECT` outbound |
| SRV1 | eth0 | 10.0.100.10/24, gw .1 | Application, DNS |
| PC1 | eth0 | 10.0.10.10/24, gw .1 | User |
| AUTOMATION | eth0 | 10.0.99.50/24, gw .1 | Scripts, NTP, syslog |

## 6. VLAN Table

Not applicable — routed segments only.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [templates/branch-day-n.j2](templates/branch-day-n.j2) | Day-N CLI template (Jinja2) |
| [templates/vars-br1.yaml](templates/vars-br1.yaml) | Variables for BR1-R1 |
| [scripts/render_template.py](scripts/render_template.py) | Render with strict undefined variables, lint required/forbidden lines |
| [scripts/cc_api.py](scripts/cc_api.py) | Intent API client: token, `issues`, `path-trace` (live or `--offline`) |
| [fixtures/](fixtures/issues.json) | Representative API responses written for this lab (not captures) |
| [tests/test_lab_scripts.py](tests/test_lab_scripts.py) | Offline tests: `python3 -m pytest tests` |
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 base + rendered template |
| [configs/initial/R2.cfg](configs/initial/R2.cfg) / [configs/final/R2.cfg](configs/final/R2.cfg) | R2 with / without the ticket fault |

Start R1 with interfaces Gi1/Gi3, Loopback0, OSPF, the local user and SSH only (no Gi2 address).
Start R2 from `configs/initial/R2.cfg`.

## 8. Implementation Steps

**Task 1 — Read the template.** Open `templates/branch-day-n.j2`. Identify the scalar variables, the
two `{% for %}` loops, and the Jinja2 comment. Note: in Catalyst Center a template belongs to a
project, is committed (versioned) before it can be provisioned, and is attached to a device family
and software type; variables can be bound to network-settings values or entered at provisioning.

**Task 2 — Render and lint.**

```bash
cd scripts
python3 render_template.py ../templates/branch-day-n.j2 ../templates/vars-br1.yaml -o rendered-BR1-R1.txt
cat rendered-BR1-R1.txt
```

Then make two deliberate mistakes and observe the protection: delete `noc_contact` from the
variables file (strict undefined → `RENDER FAILED`), and add ` transport input telnet` to the
template (lint → `forbidden line`). Restore both. Write one sentence on why a template should fail
instead of rendering an empty value.

**Task 3 — Extend the template.** Add a second user interface to a copy of the variables file
(`vars-br1-lab.yaml`): `GigabitEthernet4`, `10.0.11.1/24`. Render it and confirm the loop generates
both interfaces. Introduce a bad mask (`255.255.0.255`) and confirm the linter reports it. Do not
apply this copy (R1 has no Gi4 in this topology).

**Task 4 — Provision.** Paste `rendered-BR1-R1.txt` into R1 in configuration mode (this is the
step Catalyst Center performs over SSH/NETCONF when you provision the template). Verify on R1:
`show running-config | section ntp|logging host|snmp-server location|MGMT-STATIONS`, `show ip
interface brief | include Gi2`, `show line vty 0 4 | include Access`, and from PC1 `ping 10.0.10.1`.

**Task 5 — Reproduce the ticket.** From PC1: `nc -vz -w 3 10.0.100.10 443` fails, `ping 10.0.100.10`
works. Write the problem statement (who, what, since when, scope) before touching anything.

**Task 6 — Issues through the API.** Run the offline client (or live against a Catalyst Center you
are allowed to use, with `CC_USER`/`CC_PASSWORD` and `--ca-bundle`):

```bash
python3 cc_api.py --offline ../fixtures issues
python3 cc_api.py --offline ../fixtures issues --priority P1 P2
```

Answer: which issue is P1 and why it is not your ticket; which issue is AI-driven and what that
means (raised by comparison with a learned baseline instead of a fixed threshold); which issue
matches the ticket. Open `fixtures/issues.json` and name the fields you used (`priority`,
`aiDriven`, `category`, `issue_occurence_count`, `last_occurence_time` in epoch milliseconds).

**Task 7 — Path trace.**

```bash
python3 cc_api.py --offline ../fixtures path-trace --src 10.0.10.10 --dst 10.0.100.10 --dport 443 --proto TCP
echo "exit code $?"
```

The client POSTs `/dna/intent/api/v1/flow-analysis`, receives a `flowAnalysisId`, polls `GET
/dna/intent/api/v1/flow-analysis/{id}` until `status` is `COMPLETED`, then walks
`networkElementsInfo`. Read the raw JSON (`fixtures/flow-analysis-result.json`) and locate the
`aclAnalysis` object with `"result": "DENY"`: device, interface, direction, ACL name and ACE.
Exit code 2 means "blocked".

**Task 8 — Confirm on the device and fix.** On R2:

```text
show ip access-lists DC-PROTECT
show ip interface GigabitEthernet0/1 | include access list
```

Repeat the `nc` test from PC1 and watch the line 20 counter increase. Two things are wrong: line 10
uses the wildcard `0.0.255.0` (it matches only sources ending in `.0`), and line 20 explicitly denies
the branch. Fix them:

```text
ip access-list extended DC-PROTECT
 no 10
 no 20
 10 permit tcp 10.0.0.0 0.0.255.255 host 10.0.100.10 eq 443
```

Verify with `nc -vz 10.0.100.10 443` from PC1 and the line 10 counter. In a live deployment you
would re-run the path trace and expect `RESULT: no ACL denies this flow`, and the issue would clear.

**Task 9 — Run the tests.** From the lab directory: `python3 -m pytest -q tests`. All four tests
must pass; read `test_path_trace_finds_blocking_acl` to see how the payload is asserted.

## 9. Verification

| Command / check | What it proves |
|---|---|
| `render_template.py ...` → `OK: 0 problem(s)` | Template renders with every variable defined and passes lint |
| `show running-config \| section ntp\|MGMT-STATIONS` (R1) | Rendered template provisioned |
| `show line vty 0 4 \| include Access` (R1) | Management ACL bound to the VTY lines |
| `cc_api.py ... issues` | Token obtained; issues listed P1 first, AI-driven flag visible |
| `cc_api.py ... path-trace` → exit code 2 | Flow-analysis payload parsed; first DENY located at HQ-R2 Gi0/1 out |
| `show ip access-lists DC-PROTECT` (R2) | Device evidence matches the controller finding |
| `nc -vz 10.0.100.10 443` (PC1, after fix) | Ticket resolved |
| `python3 -m pytest -q tests` | Script behaviour verified offline |

## 10. Expected Output

Produced by running the scripts against the bundled fixtures:

```text
$ python3 cc_api.py --offline ../fixtures issues
Pri  AI   Category      Count  Last seen (UTC)   Name
P1   No   Availability      1  2026-12-22 10:40  Device BR2-R1 unreachable
P2   No   Connectivity     14  2026-12-22 10:00  Users at Branch-1 cannot reach application 10.0.100.10 TCP 443
P3   No   Device            3  2026-12-22 09:00  Interface GigabitEthernet1/0/12 on HQ-ASW1 has high input errors
P3   Yes  Onboarding        1  2026-12-22 08:00  Excessive time to onboard wireless clients at HQ compared with the site baseline
```

```text
$ python3 cc_api.py --offline ../fixtures path-trace --src 10.0.10.10 --dst 10.0.100.10 --dport 443
Hop Device   IP           Ingress              In ACL             Egress               Out ACL
0   PC1      10.0.10.10   -                    -:-                -                    -:-
1   BR1-R1   10.0.0.1     GigabitEthernet2     -:PERMIT           GigabitEthernet1     -:PERMIT
2   HQ-R2    10.0.0.2     GigabitEthernet0/0   -:PERMIT           GigabitEthernet0/1   DC-PROTECT:DENY
3   SRV1     10.0.100.10  -                    -:-                -                    -:-

RESULT: BLOCKED at HQ-R2 GigabitEthernet0/1 outbound, ACL DC-PROTECT (20 deny tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq 443)
```

Representative device output before the fix:

```text
R2# show ip access-lists DC-PROTECT
Extended IP access list DC-PROTECT
    10 permit tcp 10.0.0.0 0.0.255.0 host 10.0.100.10 eq 443 (0 matches)
    20 deny tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq 443 (6 matches)
    30 permit icmp 10.0.0.0 0.0.255.255 10.0.100.0 0.0.0.255 (10 matches)
```

## 11. Troubleshooting Scenarios

**Fault A — Template renders but provisioning would push an incomplete config**

- *Break it:* replace `StrictUndefined` with the Jinja2 default `Undefined` in `render_template.py` and remove `ntp_server` from the variables.
- *Symptoms:* the output contains `ntp server ` with no address; the router rejects the line or, worse, a later line is accepted without the intended value.
- *Diagnose:* the linter's required-line check (`^ntp server \S+$`) fails.
- *Fix:* keep strict undefined variables and required-line checks in every template pipeline.

**Fault B — API returns HTTP 401**

- *Break it:* live mode with a wrong `CC_PASSWORD`, or reuse a token after it expires.
- *Symptoms:* `error: POST /dna/system/api/v1/auth/token -> HTTP 401`.
- *Fix:* request a new token; tokens are short-lived and must be sent in `X-Auth-Token` on every call. (Section 6.5 of the blueprint: read the status code and the error body.)

**Fault C — Path trace never completes**

- *Break it:* run live with `--polls 1 --interval 0`.
- *Symptoms:* `path trace did not complete in time` (exit 3): the flow-analysis job is asynchronous.
- *Fix:* poll until `request.status` is `COMPLETED` or `FAILED`; on `FAILED`, read `detailedStatus` (for example, a source or destination the controller does not know).

**Fault D — The fix works for PC1 but not for another branch**

- *Break it:* fix only line 20, leave the `0.0.255.0` wildcard on line 10, and test from a host at 10.0.20.10 (add a loopback 10.0.20.1/24 on R1 and `telnet 10.0.100.10 443 /source-interface Loopback20`).
- *Symptoms:* the branch host fails at the implicit/explicit deny.
- *Fix:* correct the wildcard; always re-run the path trace for a second source before closing the ticket.

## 12. Final Solution

The Day-N template renders without undefined variables or lint findings and is provisioned on
BR1-R1 (banner, NTP, DNS, syslog, SNMP location/contact, management ACL on VTY, user interface).
The Intent API client lists the issue, runs a path trace and finds `DC-PROTECT` line 20 on HQ-R2
Gi0/1 outbound; the device counters confirm it; the ACL is corrected (wildcard fixed, explicit deny
removed) and TCP 443 works. Configs: [R1](configs/final/R1.cfg) · [R2 final](configs/final/R2.cfg) ·
[R2 initial](configs/initial/R2.cfg).

## 13. Lessons Learned

- Templates are code: render and lint them before Catalyst Center pushes them to 40 sites.
- The Intent API exposes the same assurance data as the GUI: token → issues → path trace; asynchronous jobs must be polled.
- AI-driven issues come from baselines learned per site, not fixed thresholds — read the flag before deciding priority.
- A controller finding is a hypothesis until the device counters confirm it.
- Re-test with a second source before closing an ACL ticket.

## 14. Cleanup and Reset

1. R1: to repeat Task 4, remove the template lines (`no banner motd`, `no ntp server 10.0.99.50`, `no ip name-server 10.0.100.10`, `no logging host 10.0.99.50`, `no snmp-server location`, `no snmp-server contact`, `line vty 0 4` / `no access-class MGMT-STATIONS in`, `no ip access-list standard MGMT-STATIONS`, `default interface GigabitEthernet2`).
2. R2: re-apply `configs/initial/R2.cfg` to repeat the ticket.
3. AUTOMATION: delete `scripts/rendered-*.txt`, `vars-br1-lab.yaml` and the `__pycache__`/`.pytest_cache` folders; `unset CC_USER CC_PASSWORD`.
4. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-07-catalyst-center-templates-intent-api-path-trace --replace`. CML: Stop → Wipe → Delete.
