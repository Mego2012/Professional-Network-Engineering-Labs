# Lab 08-09 — LISP Multi-Fault Troubleshooting and Site-Onboarding Design

**Scope:** Exam — ENCOR 350-401 v1.2 (2.3.a LISP)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-09-lisp-multi-fault-troubleshooting` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML, GNS3, EVE-NG |
| Requirements | 5 × Catalyst 8000V 17.9+ (CML-Free reference image or own licensed copy, ~20 GB host RAM); Wireshark (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.3.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Troubleshoot a LISP fabric from user-reported symptoms to root cause, one control-plane or data-plane function at a time.
- Use a repeatable method: underlay → registration (MS) → resolution (MR/map-cache) → encapsulation (statistics/captures) → proxy functions.
- Distinguish faults that look alike (negative map-reply vs no reply vs unreachable locator).
- Design the onboarding of a third site and verify the design against written acceptance criteria.

## 2. Scenario

The LISP fabric built in [Lab 08-08](../encor-lab-08-08-lisp-ipv6-eid-multihoming-pxtr/README.md)
was handed to a new operations team, who "tidied up" the configurations. Since then
the help desk has opened five tickets. You are the escalation engineer: find and fix
every fault, document the evidence, and then prepare the design for store 3, which
opens next month.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| MSMR | Underlay core + map-server/map-resolver | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| XTR1, XTR2 | Site xTRs (XTR2 multihomed) | Catalyst 8000V 17.9+ | CML-Free reference image | 2 |
| PXTR | Proxy ITR/ETR | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| NONLISP | Legacy site | Catalyst 8000V 17.9+ (IOSv also fine) | CML-Free reference image | 1 |

## 4. Topology

Same as Lab 08-08:

```mermaid
flowchart LR
    X1["XTR1<br/>RLOC 10.0.0.11<br/>EID 10.100.1.0/24, 2001:db8:100:1::/64"] -- "Gi1 — Gi1<br/>10.255.1.0/30" --- MS["MSMR 10.0.0.1"]
    MS -- "Gi2 — Gi1<br/>10.255.2.0/30" --- X2["XTR2<br/>RLOCs 10.0.0.12 / 10.0.0.22<br/>EID 10.100.2.0/24, 2001:db8:100:2::/64"]
    MS -- "Gi3 — Gi3<br/>10.255.3.0/30" --- X2
    MS -- "Gi4 — Gi1<br/>10.255.4.0/30" --- PX["PXTR 10.0.0.4"]
    PX -- "Gi2 — Gi1<br/>172.20.0.0/30" --- NL["NONLISP<br/>172.20.50.0/24"]
```

## 5. IP Addressing Table

Identical to [Lab 08-08 section 5](../encor-lab-08-08-lisp-ipv6-eid-multihoming-pxtr/README.md#5-ip-addressing-table).
Key values: MS/MR 10.0.0.1; RLOCs 10.0.0.11, 10.0.0.12, 10.0.0.22, 10.0.0.4; EIDs
10.100.1.0/24, 10.100.2.0/24, 2001:db8:100:1::/64, 2001:db8:100:2::/64 in instance-id 100;
non-LISP site 172.20.50.0/24.

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Start here (faulty) | Final solution |
|---|---|---|
| MSMR | [configs/initial/MSMR.cfg](configs/initial/MSMR.cfg) | [configs/final/MSMR.cfg](configs/final/MSMR.cfg) |
| XTR1 | [configs/initial/XTR1.cfg](configs/initial/XTR1.cfg) | [configs/final/XTR1.cfg](configs/final/XTR1.cfg) |
| XTR2 | [configs/initial/XTR2.cfg](configs/initial/XTR2.cfg) | [configs/final/XTR2.cfg](configs/final/XTR2.cfg) |
| PXTR | [configs/initial/PXTR.cfg](configs/initial/PXTR.cfg) | [configs/final/PXTR.cfg](configs/final/PXTR.cfg) |
| NONLISP | [configs/initial/NONLISP.cfg](configs/initial/NONLISP.cfg) | [configs/final/NONLISP.cfg](configs/final/NONLISP.cfg) |

Do not diff the initial and final files before you finish — that defeats the exercise.
Build with `python3 tools/gns3_lab.py build <lab-dir> --configs initial` or load the initial configs manually.

## 8. Implementation Steps

**Task 1 — Load the faulty fabric and baseline.** Load `configs/initial/*.cfg`. Run this
checklist on every router and save the output (it is your "before" evidence):

```text
show ip ospf neighbor
show ip route ospf
show lisp session
show lisp instance-id 100 ipv4 database
show lisp instance-id 100 ipv6 database
show lisp instance-id 100 ipv4 map-cache
show lisp instance-id 100 ipv4 statistics
show lisp site                       ! MSMR only
```

**Task 2 — Work the tickets.** For each ticket record: symptom reproduced (command + output),
hypothesis, decisive evidence, root cause, fix (exact commands), verification.

| Ticket | Reported symptom | Reproduce with |
|---|---|---|
| T1 | "Store 1 cannot reach store 2 at all, IPv4 or IPv6." | `ping 10.100.2.1 source Loopback1` on XTR1 |
| T2 | "Store 1 cannot reach the head-office systems (172.20.50.0/24); store 2 can." | `ping 172.20.50.1 source Loopback1` on XTR1 and XTR2 |
| T3 | "Head office reaches store 1 but not store 2." | `ping 10.100.2.1 source Loopback1` on NONLISP |
| T4 | "After T1 was fixed, some sessions to store 2 work and others hang." | Several pings/telnets from XTR1 Lo1 to 10.100.2.1; `show lisp instance-id 100 ipv4 map-cache 10.100.2.0/24` |
| T5 | "IPv6 to store 2 never works, even when IPv4 does." | `ping 2001:DB8:100:2::1 source Loopback1` on XTR1 |

Suggested method — work bottom-up and follow the packet:

1. Underlay: is every RLOC (`10.0.0.x`) in every router's RIB? (`show ip route 10.0.0.22`)
2. Registration: does `show lisp site` list every EID prefix as *Up = yes* in the right instance? (`show lisp site detail`)
3. Resolution: does `lig instance-id 100 <EID>` from the ITR return the expected locators?
4. Encapsulation: do `show lisp instance-id 100 ipv4 statistics` counters increase? Capture UDP 4341 on the path.
5. Proxies: does the ITR have a PETR (`show lisp service ipv4 | include PETR|Proxy`)? Does the PITR send map-requests for all EIDs (`show lisp instance-id 100 ipv4 map-cache` on PXTR)?

Some tickets hide another fault: T4 only appears after T1 is fixed.

**Task 3 — Regression test.** When all tickets are closed, run the full matrix and paste the results:

| Source → destination | IPv4 | IPv6 |
|---|---|---|
| XTR1 Lo1 → XTR2 Lo1 | | |
| XTR2 Lo1 → XTR1 Lo1 | | |
| XTR1 Lo1 → NONLISP Lo1 | | n/a |
| XTR2 Lo1 → NONLISP Lo1 | | n/a |
| NONLISP Lo1 → XTR1 Lo1 / XTR2 Lo1 | | n/a |

Repeat the XTR1 → XTR2 test 10 times with different source ports
(`telnet 10.100.2.1 22 /source-interface Loopback1` and pings with different sizes) to prove T4 is gone.

**Task 4 — Design store 3 (deliverable).** Store 3 will have one router, XTR3, one uplink to
MSMR and both IPv4 and IPv6 users. Produce:

1. An addressing and LISP plan: RLOC loopback, underlay /30, IPv4 and IPv6 EID prefixes, site name and key placeholder on the MS, locator set, PETR use.
2. The complete `router lisp` section for XTR3 and the additions on MSMR — paste them into a text file and check them with `python3 tools/lint_configs.py <file>` after adding `hostname XTR3` and `end`.
3. A verification checklist of at least six commands with the expected result.

**Acceptance criteria:** the EID prefixes do not overlap existing EIDs and fall inside the PITR map-cache
(10.100.0.0/16); the RLOC is in the OSPF underlay but the EIDs are not; the MS has `eid-record`
entries in instance-id 100 for both families; XTR3 has `use-petr 10.0.0.4`; the checklist includes
`show lisp site` and a PxTR test from NONLISP. If you have a sixth node slot (CML Personal, GNS3, EVE-NG),
build XTR3 and run your checklist.

## 9. Verification

| Command | Device | What it proves (after the fixes) |
|---|---|---|
| `show lisp site` | MSMR | 4 EID records in IID 100, all *Up = yes* |
| `show ip route 10.0.0.22` | XTR1 | Second RLOC of site 2 reachable via OSPF |
| `show lisp instance-id 100 ipv4 map-cache 10.100.2.0/24` | XTR1 | Two locators up, 1/50 each |
| `show lisp service ipv4 \| include PETR\|Proxy` | XTR1 | PETR 10.0.0.4 configured |
| `show lisp instance-id 100 ipv4 map-cache` | PXTR | Entries for 10.100.1.0/24 **and** 10.100.2.0/24 |
| `show ipv6 route` | XTR2 | IPv6 routing enabled; Lo1 connected prefix present |
| Regression matrix (Task 3) | all | Every cell succeeds |

## 10. Expected Output

Representative output from the faulty state (useful anchors, not the full answer):

```text
MSMR# show lisp site
Site Name      Last      Up     Who Last             Inst     EID Prefix
               Register         Registered           ID
SITE1          00:00:40  yes#   10.0.0.11:4342       100      10.100.1.0/24
                         yes#   10.0.0.11:4342       100      2001:DB8:100:1::/64
SITE2          never     no     --                   101      10.100.2.0/24
               never     no     --                   101      2001:DB8:100:2::/64
```

```text
XTR1# lig instance-id 100 10.100.2.1
Mapping information for EID 10.100.2.1 from 10.0.0.1 with RTT 2 msecs
10.100.0.0/16, uptime: 00:00:00, expires: 00:15:00, via map-reply, self, forward-native
  Negative cache entry, action: forward-native
```

After all fixes:

```text
PXTR# show lisp instance-id 100 ipv4 map-cache
LISP IPv4 Mapping Cache for LISP 0 EID-table default (IID 100), 3 entries

10.100.0.0/16, uptime: 01:02:11, expires: never, via static-send-map-request
  Negative cache entry, action: send-map-request
10.100.1.0/24, uptime: 00:02:01, expires: 23:57:58, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.11  00:02:01  up       1/100       -
10.100.2.0/24, uptime: 00:01:30, expires: 23:58:29, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.12  00:01:30  up       1/50        -
  10.0.0.22  00:01:30  up       1/50        -
```

## 11. Troubleshooting Scenarios

Answer key — check your work only after Task 3.

| Ticket | Root cause (device) | Decisive evidence | Fix |
|---|---|---|---|
| T1 | MSMR site SITE2 `eid-record`s use instance-id 101; XTR2 registers in 100, so the MS rejects them | `show lisp site` SITE2 *Up = no*, IID 101; negative map-reply on XTR1 | Replace the records with `eid-record instance-id 100 10.100.2.0/24` and `... 2001:DB8:100:2::/64` |
| T2 | XTR1 has no `use-petr` | `show lisp service ipv4` on XTR1 lacks the PETR; map-cache entry for 172.20.50.1 shows `forward-native`/drop instead of *Encapsulating to proxy ETR* | `router lisp` → `service ipv4` → `use-petr 10.0.0.4` |
| T3 | PXTR `map-cache 10.100.1.0/24 map-request` is too narrow, so packets for 10.100.2.0/24 are not sent to the mapping system | PXTR map-cache has only 10.100.1.0/24; NONLISP traceroute stops at 172.20.0.1 | `no map-cache 10.100.1.0/24 map-request`, `map-cache 10.100.0.0/16 map-request` |
| T4 | XTR2 Loopback2 (RLOC 10.0.0.22) is not in OSPF; flows hashed to that locator are black-holed | `show ip route 10.0.0.22` on MSMR/XTR1: not in table; two locators in XTR1's map-cache | `interface Loopback2` → `ip ospf 1 area 0` on XTR2 |
| T5 | XTR2 lacks `ipv6 unicast-routing` | `show ipv6 route` on XTR2 empty / IPv6 routing disabled; IPv6 EID database inactive | `ipv6 unicast-routing`; then `clear lisp instance-id 100 map-cache` on XTR1 |

## 12. Final Solution

After the five fixes the configs match [configs/final](configs/final/MSMR.cfg) (same as Lab 08-08):
MSMR registers both sites in instance-id 100 for both families; XTR1 and XTR2 use PETR 10.0.0.4;
PXTR requests mappings for 10.100.0.0/16; XTR2 advertises both RLOCs into OSPF and routes IPv6.
The ticket report (Task 2), regression matrix (Task 3) and store-3 design (Task 4) are the deliverables.

## 13. Lessons Learned

- Troubleshoot LISP in layers: underlay RLOC reachability, registration, resolution, encapsulation, proxies.
- `show lisp site` on the MS is the single most useful command: it shows what was accepted, from whom and in which instance.
- A negative map-reply means "not a registered EID" — check the MS before blaming the ITR.
- A locator that is registered but unreachable in the underlay produces intermittent, per-flow failures — the hardest kind to report.

> **ملاحظة:** ابدأ دائماً من الطبقة السفلى: هل عناوين RLOC قابلة للوصول؟ ثم التسجيل في الـ Map-Server، ثم الـ Map-Cache، ثم التغليف.

## 14. Cleanup and Reset

- To repeat the exercise, reload `configs/initial/*.cfg` (or `configure replace` with those files) on all five routers.
- To end the lab: `no router lisp` and `no router ospf 1` on each router, or wipe the nodes; delete the CML/GNS3/EVE-NG project to free about 20 GB of RAM.
- Remove any XTR3 node you added for Task 4.
