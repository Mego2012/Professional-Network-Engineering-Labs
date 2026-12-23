# Lab 10-04 — Assurance-Driven Multi-Fault Triage with Python

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-10-04-assurance-triage-automation` |
| Track / Module | CCNP ENARSI — [10 Advanced Troubleshooting](../../README.md) |
| Level | Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M, Ubuntu) |
| Requirements | 3 × IOSv, 2 × Ubuntu (free); 5 nodes, exactly the CML-Free limit. Offline snapshots need no appliance; live mode needs a Catalyst Center and a read-only account |
| Exam mapping | ENARSI 300-410 v1.1 — 4.7 (also exercises 1.11.b, 1.11.c, 4.2, 4.4); ENCOR 350-401 v1.2 — 4.5, 6.1, 6.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, script checked with ruff and run against the offline snapshots only; live mode not executed |

**Scope:** Exam — ENARSI 300-410 v1.1 (4.7 Assurance: connectivity, monitoring, device health, network health)

## 1. Objective

- Triage several simultaneous Assurance issues into monitoring gaps, root causes and dependent symptoms.
- Use network, site, device and client health together to decide whether a red device is a real outage.
- Read and extend a Python tool that consumes Intent API JSON (offline snapshots or live, with credentials from
  environment variables or a prompt).
- Confirm each verdict on the CLI, fix it in dependency order and re-run the triage on the next snapshot.
- Find the fault Assurance could not see until the first repairs were done.

## 2. Scenario

Branch-2 users have had no network since 07:00; HQ and Branch-1 users are fine. The Assurance dashboard shows five
open issues, two of them P1. The export in `data/before/` was taken at 08:30; `configs/initial/` reproduces the same
state. After your first round of fixes the export in `data/round2/` arrives, and `data/after/` is the expected
state when you are done.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| HQ-R1 | HQ router: OSPF area 0, iBGP 65000 route reflector, DHCP server for Branch-2 | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| BR1-R1 | Branch-1 router, RR client, LAN on Lo10 | IOSv 15.9(3)M | 1 |
| BR2-R1 | Branch-2 router, RR client, DHCP relay | IOSv 15.9(3)M | 1 |
| CC | Catalyst Center stand-in: SNMP manager, syslog, NTP; runs the triage tool | Ubuntu 22.04/24.04 (free) | 1 |
| HOST | Branch-2 user | Ubuntu 22.04/24.04 (free) | 1 |

CC packages: `sudo apt install python3 snmp rsyslog chrony`. No third-party Python modules are needed.

## 4. Topology

```mermaid
flowchart LR
    CC["CC (Ubuntu)<br/>10.0.99.20<br/>NTP, syslog, SNMP, cc_triage.py"] -- "eth0 — Gi0/1<br/>10.0.99.0/24" --- HQ["HQ-R1<br/>Lo0 10.0.0.1<br/>RR, DHCP server"]
    HQ -- "Gi0/0 10.255.1.0/30 Gi0/0" --- BR1["BR1-R1<br/>Lo0 10.1.0.1<br/>Lo10 10.1.10.1/24"]
    HQ -- "Gi0/2 10.255.2.0/30 Gi0/0" --- BR2["BR2-R1<br/>Lo0 10.2.0.1<br/>Gi0/1 10.2.10.1/24 relay"]
    BR2 -- "Gi0/1 — eth0" --- HOST["HOST<br/>DHCP 10.2.10.11"]
```

OSPF area 0 carries loopbacks and links; branch LANs are only in iBGP (AS 65000, HQ-R1 reflects between branches).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| HQ-R1 | Lo0 | 10.0.0.1/32 | BGP/telemetry source, DHCP server |
| HQ-R1 | Gi0/0 / Gi0/2 | 10.255.1.1/30 / 10.255.2.1/30 | To BR1 / BR2 |
| HQ-R1 | Gi0/1 | 10.0.99.1/24 | Management segment (passive) |
| BR1-R1 | Lo0 / Lo10 / Gi0/0 | 10.1.0.1/32 / 10.1.10.1/24 / 10.255.1.2/30 | |
| BR2-R1 | Lo0 / Gi0/0 | 10.2.0.1/32 / 10.255.2.2/30 | |
| BR2-R1 | Gi0/1 | 10.2.10.1/24 | Users, helper 10.0.0.1 |
| CC | eth0 | 10.0.99.20/24, gateway 10.0.99.1 | |
| HOST | eth0 | DHCP 10.2.10.11–254 | |

| Assurance object | ID in the snapshots |
|---|---|
| Sites | site-hq (Global/Lab/HQ), site-b1 (Global/Lab/Branch-1), site-b2 (Global/Lab/Branch-2) |
| Devices | dev-hq (HQ-R1), dev-b1 (BR1-R1), dev-b2 (BR2-R1) |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| HQ-R1 | [configs/initial/HQ-R1.cfg](configs/initial/HQ-R1.cfg) | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/initial/BR1-R1.cfg](configs/initial/BR1-R1.cfg) | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR2-R1 | [configs/initial/BR2-R1.cfg](configs/initial/BR2-R1.cfg) | [configs/final/BR2-R1.cfg](configs/final/BR2-R1.cfg) |

| Data / script | Purpose |
|---|---|
| [data/before/](data/before/device-health.json) | 08:30 snapshot: device-health, site-health, issues |
| [data/round2/](data/round2/issues.json) | Snapshot after the first round of fixes |
| [data/after/](data/after/issues.json) | Expected final snapshot |
| [scripts/cc_triage.py](scripts/cc_triage.py) | `triage` (offline) and `collect` (live Intent API) |

All JSON is representative data written for this lab, not a capture. Metadata: [lab.yaml](lab.yaml). Section 11 is
the answer key.

## 8. Implementation Steps

**Task 1 — Triage by hand first.** Read the three files in `data/before/`. Without the script, answer:

1. Which red device belongs to a site whose users are all healthy? What does that suggest?
2. Which two issues describe the same BGP session from its two ends? How do you know (IP addresses)?
3. Why might the P1 DHCP issue be a *consequence* rather than a root cause, even though it has the highest priority?
4. Which issue is independent of all others?

**Task 2 — Read the tool.** Open `scripts/cc_triage.py` and find the four rules in `triage()`. Note how credentials
are handled in `collect()` (environment variables or prompt, HTTPS only, CA file instead of disabling
verification). Then run:

```bash
cd scripts
python3 cc_triage.py triage ../data/before
python3 cc_triage.py triage ../data/before --json | python3 -m json.tool | head -30
```

Compare with your Task 1 answers.

**Task 3 — Load the network and reproduce.** Paste `configs/initial/`, generate SSH keys, create the SNMPv3 user on
each router (command in the config header; use your own lab-only values). Configure CC as NTP server
(`allow 10.0.0.0/8`, `local stratum 8` in chrony) and syslog receiver. On HOST run `sudo dhclient -v eth0`.

**Task 4 — Monitoring gap (BR1-R1).** From CC:

```bash
snmpget -v3 -l authPriv -u ccsnmp -a SHA -A CHANGE_ME_LAB_ONLY -x AES -X CHANGE_ME_LAB_ONLY 10.1.0.1 SNMPv2-MIB::sysUpTime.0
```

```text
BR1-R1# show snmp group
BR1-R1# show access-lists ACL-CC-SNMP
BR1-R1# show logging | include SEC-6-IPACCESS
HQ-R1# show ip bgp summary
```

SNMP times out while BGP and the users at Branch-1 are fine; ACL-CC-SNMP permits 10.0.99.21 (an old appliance
address). Fix the ACL and repeat the snmpget.

**Task 5 — Root cause 1: the BGP session HQ-R1 ↔ BR2-R1.**

```text
BR2-R1# show ip bgp summary
BR2-R1# show running-config | section router bgp
HQ-R1# show logging | include BGP
HQ-R1# show ip bgp neighbors 10.2.0.1 | include state|Last reset|Notification
HQ-R1# show ip route 10.2.10.0
```

BR2-R1 has `neighbor 10.0.0.1 remote-as 65001` — it treats HQ as an eBGP peer (and, without multihop, does not even
try to reach a non-connected loopback), while HQ-R1 logs a wrong-AS notification. Correct the remote AS. Without
the session HQ-R1 has no route to 10.2.10.0/24, so DHCP OFFERs to the relay address 10.2.10.1 could not be routed:
now repeat `dhclient` on HOST without touching DHCP — the dependent P1 issue disappears.

**Task 6 — Independent issue: NTP on BR2-R1.**

```text
BR2-R1# show ntp associations
BR2-R1# show ntp status | include Clock
BR2-R1# show running-config | include ntp
```

The server is 10.0.99.21. Correct it to 10.0.99.20 and wait for `*` in `show ntp associations` (can take a few
minutes). Explain why unsynchronised clocks make Assurance event correlation unreliable.

**Task 7 — Round 2.** Run the tool on the next snapshot:

```bash
python3 cc_triage.py triage ../data/round2
```

A new issue appears: branch-to-branch traffic fails. Confirm and find the cause:

```text
HOST$ traceroute -n 10.1.10.1
BR2-R1# show ip route 10.1.10.0
HQ-R1# show ip bgp 10.1.10.0
HQ-R1# show ip bgp neighbors 10.2.0.1 advertised-routes
```

HQ-R1 has the route from BR1-R1 but does not advertise it to BR2-R1: iBGP split horizon, because the
`route-reflector-client` statement is missing from the peer group. Add it (`neighbor BRANCHES route-reflector-client`
under `address-family ipv4`), then `clear ip bgp * soft out` on HQ-R1. Explain why this fault was invisible in the
08:30 snapshot.

**Task 8 — Extend the tool.** Add a fifth rule: a device whose `overallHealth` is below 8 while all its issues are
resolved is "recovering — verify on the CLI and wait for the next collection". Run it on all three snapshots and on
a copy of `data/round2/` where you set BR2-R1's `overallHealth` to 5. Keep `ruff check scripts/` clean.

**Task 9 (optional) — Live mode.** If you have a Catalyst Center (lab or the Cisco DevNet sandbox), export your
credentials for this shell only and run `collect`, then `triage` on the result. Live field names may differ by
release; adapt `triage()` rather than the data.

```bash
export CC_HOST=cc.lab.example.com CC_USER=assurance-ro
python3 cc_triage.py collect --out ./live --ca-file ./cc-ca.pem    # prompts for the password
python3 cc_triage.py triage ./live
```

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `snmpget -v3 ... 10.1.0.1 sysUpTime.0` | CC | Value returned (monitoring gap closed) |
| `show ip bgp summary` | HQ-R1 | 10.1.0.1 and 10.2.0.1 Established with prefixes received |
| `show ip dhcp binding` | HQ-R1 | HOST lease 10.2.10.11 |
| `show ntp associations` | BR2-R1 | `*~10.0.99.20` |
| `show ip route 10.1.10.0` | BR2-R1 | iBGP route via 10.1.0.1 (reflected, originator 10.1.0.1) |
| `traceroute -n 10.1.10.1` | HOST | 10.2.10.1 → 10.255.2.1 → 10.255.1.2 |
| `python3 cc_triage.py triage ../data/after` | CC | 0 active issues, no gaps |
| `ruff check scripts/` | CC | No findings after Task 8 |

## 10. Expected Output

```text
$ python3 cc_triage.py triage ../data/before
Snapshot ../data/before: 5 active issue(s)
  site Global/Lab/HQ          client health  100 %  network health   40
  site Global/Lab/Branch-1    client health  100 %  network health None
  site Global/Lab/Branch-2    client health    0 %  network health   30

Monitoring gaps (fix collection, not the network):
  - BR1-R1 (lab-2002): monitoring gap - users at this site are healthy; check collection (SNMP/SSH/ACL)

Root-cause candidates (work top-down):
  1. P2 BR2-R1 [Connectivity] BGP neighbor 10.0.0.1 is down on BR2-R1 (state Idle) (lab-2003)
       same adjacency seen from HQ-R1: BGP neighbor 10.2.0.1 is down on HQ-R1 (notification: peer in wrong AS) (lab-2004)
       likely consequence: P1 Wired clients failed to obtain an IP address via DHCP relay on BR2-R1 GigabitEthernet0/1 (lab-2001) - re-check after the fix
       confirm: show ip bgp summary | show ip ospf neighbor | show ip route <prefix> | show logging | include BGP|OSPF
  2. P3 BR2-R1 [Device] Device clock on BR2-R1 is not synchronized to an NTP server (lab-2005)
       confirm: show ntp associations | show processes cpu sorted | show memory statistics
```

```text
HQ-R1# show logging | include BGP
*Dec 14 08:12:41.312 UTC: %BGP-3-NOTIFICATION: sent to neighbor 10.2.0.1 active 2/2 (peer in wrong AS) 2 bytes FDE9
```

(Representative; the exact message text and which side reports it depend on which router opened the TCP session.)

```text
HQ-R1# show ip bgp summary | begin Neighbor
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
10.1.0.1        4        65000      41      44        5    0    0 00:31:02        1
10.2.0.1        4        65000      12      14        5    0    0 00:05:47        1
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial`.

| # | Device | Fault | Assurance view | Class | Fix |
|---|---|---|---|---|---|
| 1 | BR1-R1 | ACL-CC-SNMP permits 10.0.99.21 | P1 device unreachable, site clients 100 % | Monitoring gap | Permit 10.0.99.20 |
| 2 | BR2-R1 | `neighbor 10.0.0.1 remote-as 65001` | P2 BGP down on BR2-R1 and on HQ-R1 | Root cause (one adjacency, two issues) | `remote-as 65000` |
| 2a | — | (no config fault) | P1 DHCP onboarding failures at Branch-2 | Dependent on 2: no route back to giaddr 10.2.10.1 | Clears after fix 2 |
| 3 | BR2-R1 | `ntp server 10.0.99.21` | P3 clock not synchronised | Independent | `ntp server 10.0.99.20` |
| 4 | HQ-R1 | `neighbor BRANCHES route-reflector-client` missing | Not visible at 08:30; appears in round 2 as path-trace failure | Hidden by fault 2 | Add RR client, soft-reset out |

**Why priority is not the order of work.** The highest-priority issue (P1 DHCP) is a symptom; fixing DHCP first would
waste time. The other P1 (BR1-R1 unreachable) is real but affects only monitoring. The P2 BGP issue is the root
cause that restores users.

## 12. Final Solution

All three routers are collected by the appliance (SNMPv3 to 10.0.99.20), synchronised to 10.0.99.20, and run iBGP
AS 65000 with HQ-R1 reflecting branch LANs between BR1-R1 and BR2-R1. Branch-2 users obtain addresses through the
relay and reach both HQ and Branch-1. The final snapshot shows no active issues.
Final configs: [HQ-R1](configs/final/HQ-R1.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) ·
[BR2-R1](configs/final/BR2-R1.cfg).

## 13. Lessons Learned

- Correlate before you fix: issue priority describes impact, not causality.
- Combine device health with site client health to separate monitoring gaps from outages.
- One adjacency fault produces issues on both ends; fix it once.
- Some faults hide behind others; re-run the triage after every round.
- Automation should encode the reasoning (rules), keep credentials out of files and verify TLS.

> **ملاحظة:** الأولوية في Assurance تصف حجم الأثر لا السبب الجذري؛ ابدأ بالعطل الذي تعتمد عليه الأعراض الأخرى.

## 14. Cleanup and Reset

On CC remove any `./live` snapshot directory and unset the variables (`unset CC_HOST CC_USER CC_PASSWORD`); never
keep a live export from a production appliance in the repository. On HOST `sudo dhclient -r eth0`. On the routers
remove the SNMPv3 user, then `write erase` + `reload` and paste `configs/initial/` to repeat, or stop, wipe and delete
the CML lab (GNS3/EVE-NG: delete the project). Revert your Task 8 changes with a copy of the original script if you
want to repeat the lab.
