# Lab 17-05 — Controller-Based Networking: Northbound REST, Southbound SSH and the Control/Data Plane Split

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-05-controller-nbi-sbi-planes` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 1 Fundamentals — first controller: intent in, device config out; see the planes on a real router |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | CML, GNS3, EVE-NG (2 × IOSv, Ubuntu VM, VPCS) |
| Requirements | Cisco IOSv 15.9, Ubuntu VM with Python 3.10+, PyYAML, Netmiko, curl (free); 4 licensed nodes, fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 6.2, 6.3.a, 6.3.b; CCNA 200-301 v2.0 — 5.3 |
| Validation status | Static review — controller checked with `ruff` and offline `pytest` (simulated southbound); not executed against IOSv |

## 1. Objective

- Run a small **controller** that stores network **intent** and translates it into device configuration.
- Use its **northbound REST API** (HTTP verbs, JSON, bearer token, status codes) with `curl`.
- Watch the controller use a **southbound API** (SSH/CLI with Netmiko) to read state and push configuration, and identify
  the southbound session on the router.
- Compare a **traditional** per-device change with the **controller-based** change for the same goal (steps, sessions,
  consistency, visibility).
- Separate the **control plane** (OSPF building the RIB) from the **data plane** (CEF FIB and adjacency table forwarding
  packets) with `show ip route`, `show ip cef`, `show adjacency` and switching-path counters.
- Prove that a controller is **not in the data path**: stop it and traffic keeps flowing.

## 2. Scenario

A small company runs two routers: R1 at HQ (users on 10.0.10.0/24) and R2 in the data centre (servers on 10.0.20.0/24).
Today every change is typed into each router. The architecture team wants to evaluate a controller model before buying a
commercial product (Catalyst Center, SD-WAN Manager). You get a prototype controller on CTRL1 and two change requests:

| Change | What the business asks for |
|---|---|
| CHG-A | All routers synchronise to NTP server 10.0.99.123 |
| CHG-B | A new application segment **APP** 10.0.30.0/24 in the data centre, reachable from HQ users |

You implement CHG-A once the traditional way and once through the controller, then CHG-B through the controller only, and
trace how the change travels from the northbound API to the forwarding table.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ router | Cisco IOSv 15.9 | 1 |
| R2 | Data-centre router | Cisco IOSv 15.9 | 1 |
| CTRL1 | Controller + northbound client | Ubuntu 22.04/24.04 VM, Python 3.10+, `PyYAML`, `netmiko`, `pytest`, `curl` | 1 |
| PC1 | HQ user | VPCS (or Alpine Linux) | 1 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |

> **Requirements and licensing:** IOSv is a CML reference platform image; CML-Free uses IOL-XE instead (same commands;
> `tools/cml_lab.py --profile free` renames the interfaces). Python, Netmiko and curl are free. Four licensed nodes plus an
> unmanaged switch fit the CML-Free 5-node limit. The controller is a teaching prototype written for this lab; it is not a
> Cisco product and uses plain HTTP on the isolated management segment (Task 9 discusses HTTPS).

## 4. Topology

```mermaid
flowchart TB
    subgraph MGMT["Management plane 10.0.99.0/24"]
        CTRL1["CTRL1 Ubuntu 10.0.99.100<br/>controller.py :8080<br/>curl = northbound client"]
        SW["MGMT-SW"]
        CTRL1 --- SW
    end
    SW ---|"Gi0/0 10.0.99.11<br/>SSH southbound"| R1["R1 IOSv<br/>Lo0 10.0.0.1"]
    SW ---|"Gi0/0 10.0.99.12<br/>SSH southbound"| R2["R2 IOSv<br/>Lo0 10.0.0.2<br/>Lo20 10.0.20.1/24 · Lo30 APP"]
    R1 ---|"Gi0/1 10.255.12.1/30 — Gi0/1 10.255.12.2/30<br/>OSPF area 0"| R2
    R1 ---|"Gi0/2 10.0.10.1/24"| PC1["PC1 VPCS<br/>10.0.10.10"]
```

```mermaid
flowchart LR
    U["curl / script / ITSM"] -->|"Northbound: REST + JSON<br/>PUT /intent, POST /deployments"| C["Controller<br/>intent store · validation · plan"]
    C -->|"Southbound: SSH/CLI (Netmiko)<br/>show running-config, config commands"| D["R1, R2<br/>management plane"]
    D --> CP["Control plane<br/>OSPF → RIB"]
    CP --> DP["Data plane<br/>CEF FIB + adjacencies"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.99.11/24 | Management (not in OSPF) |
| R1 | GigabitEthernet0/1 | 10.255.12.1/30 | Link to R2, OSPF area 0 |
| R1 | GigabitEthernet0/2 | 10.0.10.1/24 | HQ LAN (passive OSPF) |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R2 | GigabitEthernet0/0 | 10.0.99.12/24 | Management (not in OSPF) |
| R2 | GigabitEthernet0/1 | 10.255.12.2/30 | Link to R1, OSPF area 0 |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Loopback20 | 10.0.20.1/24 | Simulated server LAN |
| R2 | Loopback30 | 10.0.30.1/24 | Segment APP — created by the controller |
| CTRL1 | ens3 | 10.0.99.100/24 | Controller |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | HQ user |

## 6. VLAN Table

Not applicable — routed links and one unmanaged management segment; no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [configs/initial/R2.cfg](configs/initial/R2.cfg) | Traditional baseline (OSPF, SSH) — start here |
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/R2.cfg](configs/final/R2.cfg) | After CHG-A and CHG-B through the controller |
| [scripts/controller.py](scripts/controller.py) | Controller: northbound HTTP API, SSH or simulated southbound |
| [scripts/ctrl_core.py](scripts/ctrl_core.py) | Offline logic: validation, rendering, planning, parsing |
| [scripts/inventory.yaml](scripts/inventory.yaml) | Managed devices, segment pool and reserved ranges |
| [tests/test_ctrl_core.py](tests/test_ctrl_core.py), [tests/test_api.py](tests/test_api.py) | Offline unit and API tests |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and baseline.** Load `configs/initial/R1.cfg` and `R2.cfg`, run `crypto key generate rsa modulus 2048`
on both and save. On PC1: `ip 10.0.10.10/24 10.0.10.1`. Confirm OSPF: `R1# show ip ospf neighbor` (R2 FULL) and
`PC1> ping 10.0.20.1`.

**Task 2 — Observe the control plane and the data plane on R1 (traditional router).**

```text
R1# show ip protocols | include Routing Protocol|Router ID
R1# show ip route ospf
R1# show ip route 10.0.20.0
R1# show ip cef 10.0.20.0 255.255.255.0 detail
R1# show adjacency GigabitEthernet0/1 detail
R1# show ip cef summary
```

Fill this table in your notes:

| Question | Command that answers it | Plane |
|---|---|---|
| Who told R1 about 10.0.20.0/24? | `show ip route 10.0.20.0` → *Known via "ospf 1"* | Control |
| Which next hop and interface does R1 *forward* with? | `show ip cef ... detail` | Data |
| Which Layer 2 header is written on the packet? | `show adjacency ... detail` (MAC rewrite string) | Data |

The RIB is built by a protocol process (control plane); CEF copies the best routes into the FIB and pre-computes the Layer 2
rewrite in the adjacency table so each packet is forwarded without asking the routing process.

**Task 3 — Measure which plane handles which packets.** On R1 note the counters, then send traffic *through* R1 and traffic
*to* R1:

```text
R1# clear counters GigabitEthernet0/2
R1# show interfaces GigabitEthernet0/2 stats
PC1> ping 10.0.20.1 -c 50            ! transit traffic: PC1 -> R1 -> R2
R1# show interfaces GigabitEthernet0/2 stats
PC1> ping 10.0.10.1 -c 50            ! traffic addressed to R1 itself
R1# show interfaces GigabitEthernet0/2 stats
```

Transit pings increase the **Route cache** row (CEF-switched in the data plane). Pings to R1's own address increase the
**Processor** row: packets for the router are punted to the CPU, where the control and management planes run.

**Task 4 — CHG-A the traditional way.** Configure NTP on each router by hand and count what it takes:

```text
R1# configure terminal
R1(config)# ntp server 10.0.99.123
R1(config)# end
R1# copy running-config startup-config
```

Repeat on R2. Record: number of SSH sessions, number of commands typed, and how you would prove both routers are identical.
Then remove it again on both routers (`no ntp server 10.0.99.123`, save) — the controller will do it next.

**Task 5 — Start the controller and use the northbound API.** On CTRL1, from the lab directory:

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install PyYAML netmiko pytest
python3 -m pytest -q tests                                       # offline: 9 passed
export IOS_USER=netadmin; read -rs IOS_PASSWORD && export IOS_PASSWORD
export CONTROLLER_TOKEN="$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')"
python3 scripts/controller.py --bind 10.0.99.100 --port 8080 --southbound ssh
```

In a second terminal on CTRL1 (export the same `CONTROLLER_TOKEN` there, e.g. start the controller inside `tmux`):

```bash
CTRL=http://10.0.99.100:8080/api/v1
AUTH="Authorization: Bearer $CONTROLLER_TOKEN"
JSON="Content-Type: application/json"
curl -s $CTRL/health
curl -s -o /dev/null -w '%{http_code}\n' $CTRL/devices                       # 401: no token
curl -s -H "$AUTH" $CTRL/devices | python3 -m json.tool                      # 200: inventory
curl -s -H "$AUTH" $CTRL/devices/R2/interfaces | python3 -m json.tool        # live read via SSH
```

The last call is **northbound** (HTTP/JSON from you to the controller) that triggers **southbound** (SSH/CLI from the
controller to R2). While it runs, on R2: `show users` lists a vty session from 10.0.99.100.

**Task 6 — CHG-A through the controller.**

```bash
curl -s -X PUT -H "$AUTH" -H "$JSON" -d '{"servers": ["10.0.99.123"]}' $CTRL/intent/ntp
curl -s -X POST -H "$AUTH" -H "$JSON" -d '{"dry_run": true}' $CTRL/deployments | python3 -m json.tool
curl -s -X POST -H "$AUTH" -H "$JSON" -d '{"dry_run": false}' $CTRL/deployments | python3 -m json.tool
curl -s -X POST -H "$AUTH" -H "$JSON" -d '{"dry_run": false}' $CTRL/deployments | python3 -m json.tool   # no-change
```

The dry run is the **plan**: the controller read each running configuration over SSH and computed only the missing lines.
On R1 and R2 check `show running-config | include ^ntp server` and `show logging | include CONFIG_I` (configured by
netadmin on vty from 10.0.99.100). Compare with Task 4: one API call for any number of routers, identical result, and a
deployment record (`GET $CTRL/deployments/2`) that says what was pushed where.

**Task 7 — CHG-B: a new segment, from intent to forwarding table.**

```bash
curl -s -i -X PUT -H "$AUTH" -H "$JSON" \
  -d '{"device": "R2", "prefix": "10.0.30.0/24", "loopback": 30}' $CTRL/intent/segments/APP      # 201 Created
curl -s -i -X PUT -H "$AUTH" -H "$JSON" \
  -d '{"device": "R2", "prefix": "10.0.99.0/24", "loopback": 31}' $CTRL/intent/segments/BAD      # 400: reserved
curl -s -X POST -H "$AUTH" -H "$JSON" -d '{"dry_run": false}' $CTRL/deployments | python3 -m json.tool
```

Now follow the change through the planes and record the evidence:

| Plane | Where to look | Expected |
|---|---|---|
| Management | R2 `show running-config interface Loopback30`, `show logging \| include CONFIG_I` | Interface written by the controller over SSH |
| Control | R1 `show ip ospf database router 10.0.0.2`, `show ip route 10.0.30.0` | New stub network, `O 10.0.30.0/24 [110/2]` |
| Data | R1 `show ip cef 10.0.30.0 255.255.255.0`, `PC1> ping 10.0.30.1` | FIB entry via 10.255.12.2, replies |

The controller rendered `ip ospf network point-to-point` on the loopback: without it OSPF advertises any loopback as a /32
host route and the segment's /24 would never appear in R1's RIB (Fault B).

**Task 8 — The controller is not in the data path; the control plane is.**

1. Start `PC1> ping 10.0.30.1 -c 200`, then stop the controller with Ctrl+C. The pings continue: forwarding uses R1's and
   R2's own FIBs. Northbound calls now fail (`curl: (7) Failed to connect`) — you lost *management*, not *forwarding*.
2. Restart the controller. Note that the in-memory intent is empty again: `POST /deployments` with `dry_run: true` now plans
   `no ntp server ...` and `no interface Loopback30`. **Do not deploy it.** This is why real controllers persist intent in
   a database. Re-send the two PUTs from Tasks 6–7 before deploying again.
3. On R2 `interface Loopback30` → `shutdown`. On R1 `show ip route 10.0.30.0` and `show ip cef 10.0.30.0 255.255.255.0`
   both lose the entry: the data plane is *programmed by* the control plane, so a control-plane change reaches the FIB
   within seconds. `no shutdown` restores it.

**Task 9 — Compare and reflect.** Complete the table with your observations:

| Aspect | Traditional (Task 4) | Controller (Tasks 6–7) |
|---|---|---|
| Sessions / commands for 2 routers | | |
| Effort for 200 routers | | |
| Validation before change | | |
| Network-wide view | | |
| Audit record | | |
| What happens if the controller fails | | |

Name the northbound API (HTTP + JSON, bearer token) and the southbound API (SSH/CLI) of this prototype, and list two other
southbound options real controllers use (NETCONF, RESTCONF, gNMI, OpenFlow, SNMP). For production, the northbound API must
use HTTPS — e.g. terminate TLS in a reverse proxy in front of `controller.py`.

## 9. Verification

| # | Check | Proves |
|---|---|---|
| 1 | `python3 -m pytest -q tests` → `9 passed` | Validation, planning, API status codes and auth work offline |
| 2 | R1 `show ip route 10.0.20.0` vs `show ip cef 10.0.20.0 255.255.255.0 detail` | RIB (control plane) vs FIB (data plane) |
| 3 | `show interfaces Gi0/2 stats`: Route cache grows on transit pings, Processor on pings to R1 | Which plane handles which traffic |
| 4 | `curl` without token → 401; with token → 200 | Northbound API authentication |
| 5 | Dry-run deployment lists only missing lines; second real deployment is `no-change` | Controller plans and is idempotent |
| 6 | R2 `show users` / `show logging \| include CONFIG_I` from 10.0.99.100 | Southbound SSH session from the controller |
| 7 | R1 `show ip route 10.0.30.0` → `O ... [110/2] via 10.255.12.2` and `PC1> ping 10.0.30.1` | Intent reached control and data planes |
| 8 | Controller stopped → ping continues, curl fails | Controller is outside the data path |
| 9 | R2 Lo30 `shutdown` → R1 RIB and FIB entry removed | FIB is programmed from the control plane |

## 10. Expected Output

Representative output; timers, counters and MAC addresses differ.

```text
R1# show ip route 10.0.20.0
Routing entry for 10.0.20.0/24
  Known via "ospf 1", distance 110, metric 2, type intra area
  Last update from 10.255.12.2 on GigabitEthernet0/1, 00:12:41 ago
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.0.0.2, 00:12:41 ago, via GigabitEthernet0/1
      Route metric is 2, traffic share count is 1

R1# show ip cef 10.0.20.0 255.255.255.0 detail
10.0.20.0/24, epoch 2
  nexthop 10.255.12.2 GigabitEthernet0/1

R1# show interfaces GigabitEthernet0/2 stats
GigabitEthernet0/2
          Switching path    Pkts In   Chars In   Pkts Out  Chars Out
               Processor         52       5412          3        258
             Route cache         50       4900         50       4900
       Distributed cache          0          0          0          0
                   Total        102      10312         53       5158
```

```text
$ curl -s -X POST -H "$AUTH" -H "$JSON" -d '{"dry_run": true}' $CTRL/deployments
{
  "id": 1,
  "dry_run": true,
  "started": "2026-12-15T09:12:03+00:00",
  "devices": {
    "R1": {"commands": ["ntp server 10.0.99.123"], "status": "planned"},
    "R2": {"commands": ["ntp server 10.0.99.123"], "status": "planned"}
  }
}

$ curl -s -i -X PUT ... $CTRL/intent/segments/BAD
HTTP/1.0 400 Bad Request
{"errors": ["'prefix' 10.0.99.0/24 overlaps reserved range 10.0.99.0/24"]}
```

```text
controller listening on http://10.0.99.100:8080/api/v1 (southbound: ssh)
[southbound:ssh] R2: interface Loopback30 |  description SEGMENT APP - managed by controller |  ip address 10.0.30.1 255.255.255.0 |  ip ospf network point-to-point |  ip ospf 1 area 0

R2# show logging | include CONFIG_I
*Dec 15 09:14:22.311: %SYS-5-CONFIG_I: Configured from console by netadmin on vty0 (10.0.99.100)

R1# show ip route 10.0.30.0
Routing entry for 10.0.30.0/24
  Known via "ospf 1", distance 110, metric 2, type intra area
```

## 11. Troubleshooting Scenarios

**Fault A — Every northbound call returns 401**

- *Break it:* start the controller in one shell and call it from another shell where `CONTROLLER_TOKEN` is different or unset.
- *Symptoms:* `{"error": "missing or invalid bearer token"}`; `/health` still answers 200.
- *Diagnose:* `curl -v` shows the `Authorization` header sent (or missing); compare `echo ${#CONTROLLER_TOKEN}` in both shells.
- *Fix:* export the same token in both shells. Lesson: 401 = authentication failed; the request never reached the intent logic.

**Fault B — Segment deployed but HQ cannot reach it**

- *Break it:* in `ctrl_core.render()` remove the `ip ospf network point-to-point` line, delete the segment, re-create and
  redeploy it (or on R2 `interface Loopback30` → `no ip ospf network point-to-point`).
- *Symptoms:* deployment `pushed`, but R1 `show ip route 10.0.30.0` → `10.0.30.1/32`, so `PC1> ping 10.0.30.5` fails while
  `ping 10.0.30.1` works.
- *Root cause:* OSPF advertises loopbacks as /32 host routes by default (network type LOOPBACK); the controller's template was
  incomplete, and it applied the same mistake everywhere — automation scales errors as well as fixes.
- *Fix:* restore the template line, redeploy (the plan contains only the missing line).

**Fault C — Southbound failure on one device**

- *Break it:* on R1 `line vty 0 4` → `transport input telnet`, then deploy.
- *Symptoms:* deployment result `R1: failed` with an SSH/TCP error, R2 still `pushed` or `no-change`.
- *Diagnose:* the northbound call succeeded (201) — the error is in the southbound part; `ssh netadmin@10.0.99.11` fails.
- *Fix:* `transport input ssh` on R1 and redeploy. Real controllers mark such devices *unreachable/unmanaged* in inventory.

**Fault D — Data plane loses the route although the controller did nothing**

- *Break it:* on R2 `interface GigabitEthernet0/1` → `ip ospf hello-interval 5` (R1 keeps 10 s).
- *Symptoms:* R1 OSPF neighbor goes down after the dead timer; `show ip route ospf` and `show ip cef 10.0.30.0 255.255.255.0`
  lose the entries; PC1 pings fail.
- *Root cause:* a control-plane fault (timer mismatch) removes RIB entries, and CEF removes the matching FIB entries.
- *Fix:* `no ip ospf hello-interval 5`. The controller in this lab does not manage OSPF timers, so its deployments stay
  `no-change` — controller compliance only covers what the intent describes.

## 12. Final Solution

- R1 and R2 carry `ntp server 10.0.99.123`; R2 has Loopback30 10.0.30.1/24 advertised as a /24 into OSPF — see
  [R1](configs/final/R1.cfg) and [R2](configs/final/R2.cfg).
- A repeated deployment reports `no-change` on both routers; PC1 reaches 10.0.20.1 and 10.0.30.1.
- Completed comparison table (Task 9) and plane evidence table (Task 7).

## 13. Lessons Learned

- A controller centralises **intent and policy**, validates it once and pushes consistent configuration; the routers still
  run their own control plane (OSPF) and data plane (CEF) here — this is controller-based *management*, the most common form.
- **Northbound** = what applications and people use (REST/JSON). **Southbound** = how the controller talks to devices
  (SSH/CLI here; NETCONF/RESTCONF/gNMI/OpenFlow elsewhere).
- RIB and FIB are different tables owned by different planes; `show ip route` answers "what does the control plane know",
  `show ip cef` answers "how will this packet be forwarded".
- Traffic *to* the router is processed by the CPU; traffic *through* it is switched by CEF. Protecting the CPU (control plane)
  is a separate topic — see Lab 17-07.
- A controller failure stops changes, not forwarding — unless the controller forgot its intent and you deploy anyway.

### References

- Cisco IOS IP Switching (CEF) Configuration Guide: <https://www.cisco.com/c/en/us/support/docs/ip/express-forwarding-cef/>
- RFC 7426 — SDN Layers and Architecture Terminology: <https://www.rfc-editor.org/rfc/rfc7426>
- RFC 9110 — HTTP Semantics (methods and status codes): <https://www.rfc-editor.org/rfc/rfc9110>
- Netmiko: <https://github.com/ktbyers/netmiko>

## 14. Cleanup and Reset

1. **Intent:** `curl -X DELETE -H "$AUTH" $CTRL/intent/segments/APP`, then deploy (`dry_run: false`) — the plan contains
   `no interface Loopback30`. The NTP intent cannot be emptied through the API (it requires at least one server), so remove
   it on the routers by hand (`no ntp server 10.0.99.123`, save) or reload the initial configs.
2. **Controller:** stop it with Ctrl+C; `unset CONTROLLER_TOKEN IOS_USER IOS_PASSWORD`; `deactivate; rm -rf .venv`.
3. **Routers:** `write erase`, `reload`, paste `configs/initial/R<n>.cfg`, regenerate RSA keys — or delete and rebuild the
   CML lab / GNS3 project.
4. **PC1:** `clear ip` in VPCS (or delete the node).
