# Lab 10-03 — Assurance Issues and Path Trace to Root Cause

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-10-03-assurance-issues-path-trace` |
| Track / Module | CCNP ENARSI — [10 Advanced Troubleshooting](../../README.md) |
| Level | Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M, Ubuntu) |
| Requirements | 3 × IOSv, 1 × Ubuntu (free); 4 nodes, fits CML-Free. No Catalyst Center appliance — issues and path trace are representative JSON |
| Exam mapping | ENARSI 300-410 v1.1 — 4.7 (also exercises 1.10.b, 3.2.a, 4.4); ENCOR 350-401 v1.2 — 4.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, script checked with ruff; not executed on an emulator or appliance |

**Scope:** Exam — ENARSI 300-410 v1.1 (4.7 DNA Center / Catalyst Center Assurance: connectivity and monitoring)

## 1. Objective

- Prioritise Assurance issues and use their suggested actions as the first CLI checks.
- Read a path-trace result: hop list, ingress/egress interfaces and ACL trace with the matching entry.
- Recognise that a path trace shows the *computed* path and compare it with the *expected* path.
- Reproduce each issue on the devices, find the root cause with the CLI and fix it.
- Confirm the fix twice: on the devices (immediately) and in the after-fix Assurance data (after collection).

## 2. Scenario

Monday 08:40. The Assurance dashboard for Branch-3 is red. The data in `data/issues-before.json` and
`data/flow-analysis-before.json` was exported at that time; the IOSv network in `configs/initial/` is in the same state.
Your job: work from the controller view to the root causes and close every issue.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| R1 | HQ router; DHCP server; HTTPS VIP 10.0.100.1 on Lo100 | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| R2 | WAN-A transit | IOSv 15.9(3)M | 1 |
| R3 | Branch-3 router; DHCP relay | IOSv 15.9(3)M | 1 |
| HOST | Branch user | Ubuntu 22.04/24.04 with isc-dhcp-client, curl, traceroute, python3 (free) | 1 |

Copy `data/` and `scripts/` to HOST (or run the script on your workstation).

## 4. Topology

```mermaid
flowchart LR
    HOST["HOST<br/>10.3.10.11 (DHCP)"] -- "eth0 — Gi0/1<br/>10.3.10.0/24" --- R3["R3 Branch-3<br/>Lo0 10.3.0.1<br/>helper 10.0.0.1"]
    R3 -- "Gi0/0 10.255.23.0/30 Gi0/1<br/>WAN-A" --- R2["R2<br/>Lo0 10.2.0.1"]
    R2 -- "Gi0/0 10.255.12.0/30 Gi0/0<br/>WAN-A" --- R1["R1 HQ<br/>Lo0 10.0.0.1<br/>Lo100 10.0.100.1 HTTPS"]
    R3 -- "Gi0/2 10.255.13.0/30 Gi0/2<br/>WAN-B backup, cost 100<br/>ACL WAN-B-IN on R1" --- R1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Lo0 / Lo100 | 10.0.0.1/32 / 10.0.100.1/24 | DHCP server / HTTPS application VIP |
| R1 | Gi0/0 / Gi0/2 | 10.255.12.1/30 / 10.255.13.1/30 | WAN-A / WAN-B (WAN-B-IN in) |
| R2 | Lo0 / Gi0/0 / Gi0/1 | 10.2.0.1/32 / 10.255.12.2/30 / 10.255.23.1/30 | |
| R3 | Lo0 / Gi0/0 / Gi0/2 | 10.3.0.1/32 / 10.255.23.2/30 / 10.255.13.2/30 | |
| R3 | Gi0/1 | 10.3.10.1/24 | Users, helper 10.0.0.1 |
| HOST | eth0 | DHCP 10.3.10.11–254 | Expected first lease 10.3.10.11 |

Expected path Branch-3 → HQ: R3 → R2 → R1 (cost 3 versus 100 over WAN-B).

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |

| Data / script | Purpose |
|---|---|
| [data/issues-before.json](data/issues-before.json) · [data/issues-after.json](data/issues-after.json) | Open issues at 08:40 and after the repair |
| [data/flow-analysis-before.json](data/flow-analysis-before.json) · [data/flow-analysis-after.json](data/flow-analysis-after.json) | Path trace 10.3.10.11 → 10.0.100.1 TCP 443 |
| [scripts/path_trace_view.py](scripts/path_trace_view.py) | Tables for issues and path trace; exit code 1 on ACL deny or unexpected path |

All JSON is representative data written for this lab, not a capture. Metadata: [lab.yaml](lab.yaml). Section 11 is
the answer key.

## 8. Implementation Steps

**Task 1 — Read the controller view first.**

```bash
python3 path_trace_view.py issues ../data/issues-before.json --status active
python3 path_trace_view.py trace ../data/flow-analysis-before.json --expected R3 R2 R1
```

Write down: the issue order by priority, the hop where the path diverges from R3 → R2 → R1, and the ACL entry that
denies TCP 443. Decide which issue is informational only (P4 configuration change) and how you would use it
(`show archive log config all` — what changed last?).

**Task 2 — Load the faulty network.** Paste `configs/initial/` on R1–R3 and generate SSH keys. Start HOST with
`sudo dhclient -v eth0`.

**Task 3 — Onboarding issue (P2, DHCP).** Run the suggested actions on R3, then confirm on R1:

```text
R3# show running-config interface GigabitEthernet0/1 | include helper
R3# ping 10.0.0.10 source GigabitEthernet0/1
R1# show ip dhcp server statistics
R1# debug ip dhcp server packet
```

R1 receives nothing; the helper points to 10.0.0.10, which does not exist (the server is R1 Lo0 10.0.0.1). Fix the
helper and repeat `dhclient`; HOST should get 10.3.10.11. `undebug all`.

**Task 4 — Connectivity issue (P2, OSPF).**

```text
R3# show ip ospf neighbor
R2# show ip ospf neighbor
R3# show ip ospf interface GigabitEthernet0/0 | include MTU|State
R3# show interfaces GigabitEthernet0/0 | include MTU
R3# show ip interface GigabitEthernet0/0 | include MTU
R3# debug ip ospf adj
```

R3 is stuck in EXSTART/EXCHANGE with R2 and the debug reports an MTU mismatch in received DBD packets (`Nbr 10.2.0.1
has larger interface MTU`). Confirm `ip mtu 1400` on R3 Gi0/0 is the only difference, then **do not fix it yet**.

**Task 5 — Application issue (P1) — reproduce the path trace.** From HOST:

```bash
traceroute -n 10.0.100.1
curl -k -m 5 -o /dev/null -w '%{http_code}\n' https://10.0.100.1/
```

```text
R3# show ip route 10.0.100.1
R3# show ip cef exact-route 10.3.10.11 10.0.100.1
R1# show access-lists WAN-B-IN
R1# show ip interface GigabitEthernet0/2 | include access list
```

The traceroute shows R3 → R1 over WAN-B (matching the path trace), curl times out, and the `deny tcp 10.3.0.0 ...
eq 443` line counts hits. The remark says the entry was meant for the guest range 10.30.0.0/16: a typo that stayed
invisible while WAN-A was up. Correct the ACL entry to 10.30.0.0 0.0.255.255 (resequence or delete and re-add the
line) and re-test curl (expect HTTP 401 or 200 — the HTTPS server answered). This proves the latent fault.

**Task 6 — Fix the underlay.** Remove `ip mtu 1400` from R3 Gi0/0 (or match it on R2 — decide which is correct
and justify it). Verify `FULL` adjacency, `traceroute` now via R2, and curl still works.

**Task 7 — Prove the backup path.** `shutdown` R2 Gi0/1, repeat curl (works over WAN-B with the corrected ACL),
`no shutdown`.

**Task 8 — Compare with the after-fix data.**

```bash
python3 path_trace_view.py issues ../data/issues-after.json
python3 path_trace_view.py trace ../data/flow-analysis-after.json --expected R3 R2 R1 ; echo "exit $?"
```

Explain why a real appliance would show the after-fix state only after its next collection/path-trace refresh,
while the CLI confirmed the fix immediately.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `show ip ospf neighbor` | R3 | 10.2.0.1 FULL on Gi0/0, 10.0.0.1 FULL on Gi0/2 |
| `traceroute -n 10.0.100.1` | HOST | 10.3.10.1 → 10.255.23.1 → 10.255.12.1 |
| `curl -k https://10.0.100.1/` | HOST | HTTP response code (401/200), no timeout |
| `show access-lists WAN-B-IN` | R1 | First entry 10.30.0.0 0.0.255.255 |
| `show ip dhcp binding` | R1 | 10.3.10.11 leased to HOST |
| `path_trace_view.py trace ...-after.json --expected R3 R2 R1` | HOST | Exit 0, no DENY |
| `path_trace_view.py issues ...-after.json` | HOST | Three issues resolved, P4 informational remains |

## 10. Expected Output

```text
$ python3 path_trace_view.py trace ../data/flow-analysis-before.json --expected R3 R2 R1
Path trace 10.3.10.11 -> 10.0.100.1 TCP/443 status COMPLETED  (computed 2026-12-14T08:41:07Z)
 # Hop      Ingress              Ingress ACL                                   Egress               Egress ACL
 2 R3       GigabitEthernet0/1   NO_ACL                                        GigabitEthernet0/2   NO_ACL
 3 R1       GigabitEthernet0/2   DENY WAN-B-IN (deny tcp 10.3.0.0 0.0.255.255 any eq 443) Loopback100   NO_ACL
! ACL DENY at R1 GigabitEthernet0/2: check 'show access-lists' hit counters and 'show ip interface' on that device
! Path R3 > R1 differs from expected R3 > R2 > R1: check routing on the first diverging hop (show ip route, show ip ospf neighbor)
```

(Abbreviated: HOST and APP-VIP end-point rows omitted.)

```text
R3# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1          0   FULL/  -        00:00:36    10.255.13.1     GigabitEthernet0/2
10.2.0.1          0   EXSTART/  -     00:00:33    10.255.23.1     GigabitEthernet0/0
```

```text
R1# show access-lists WAN-B-IN
Extended IP access list WAN-B-IN
    10 deny tcp 10.3.0.0 0.0.255.255 any eq 443 (12 matches)
    20 deny tcp any any eq telnet
    30 permit ip any any (286 matches)
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial`.

| # | Device | Fault | Assurance view | CLI evidence | Fix |
|---|---|---|---|---|---|
| 1 | R3 | `ip helper-address 10.0.0.10` | P2 onboarding issue, clients without IP | R1 DHCP statistics show no DISCOVER | `ip helper-address 10.0.0.1` |
| 2 | R3 | `ip mtu 1400` on Gi0/0 (R2 uses 1500) | P2 OSPF adjacency issue; path trace takes WAN-B | EXSTART/EXCHANGE, MTU mismatch in `debug ip ospf adj` | Remove `ip mtu 1400` (or `ip ospf mtu-ignore` only as a documented exception) |
| 3 | R1 | WAN-B-IN denies 10.3.0.0/16 instead of 10.30.0.0/16 for TCP 443 | P1 application issue; path trace ACL DENY at R1 Gi0/2 | ACL hit counter, curl timeout | Correct the entry |

**Why the order matters.** Fixing the OSPF MTU first would have hidden fault 3 again (traffic back on WAN-A) and
left a latent outage for the next WAN-A failure. Use the path trace to find *all* faults on the current path before
restoring the preferred one.

## 12. Final Solution

R3 relays DHCP to 10.0.0.1, forms FULL adjacencies on both WAN links with consistent MTU, and prefers WAN-A; R1's
WAN-B-IN filter blocks HTTPS only from the guest range 10.30.0.0/16, so the backup path also carries branch traffic.
The after-fix path trace is R3 → R2 → R1 without ACL denies and the three issues are resolved.
Final configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- Start from the highest-priority issue but read all of them: they often share one underlying cause.
- A path trace is a computed view; confirm with `traceroute` and `show ip cef exact-route`.
- An unexpected path is a finding in itself — it points to a routing fault elsewhere.
- Backup paths hide latent faults; test them deliberately after a repair.
- Verify on the device immediately; expect the controller to catch up after its collection interval.

> **ملاحظة:** تتبّع المسار في Assurance هو مسار محسوب من بيانات التحكم، لذا أكّده دائماً بأوامر `traceroute` و`show ip cef exact-route` على الأجهزة.

## 14. Cleanup and Reset

On HOST release the lease (`sudo dhclient -r eth0`). On the routers `undebug all`, make sure R2 Gi0/1 is
`no shutdown`, then `write erase` + `reload` and paste `configs/initial/` to repeat, or stop, wipe and delete the CML
lab (GNS3/EVE-NG: delete the project). The JSON files are read-only fixtures.
