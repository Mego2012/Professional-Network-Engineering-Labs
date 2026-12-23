# Lab 04-03 — EIGRP Hub-and-Branch Fault Hunt: Authentication, AS, Summarization, Stub and Leak-Map

**Scope:** Exam — ENCOR 350-401 v1.2 (3.2.a EIGRP path operations compared with OSPF); ENARSI 300-410 v1.1 1.5, 1.9.b, 1.9.d.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-04-03-eigrp-stub-summary-auth-fault-hunt` |
| Track / Module | CCNP ENCOR — [04 EIGRP](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.a; ENARSI 300-410 v1.1 — 1.5, 1.9.b, 1.9.d |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Troubleshoot EIGRP neighbour failures caused by authentication and autonomous-system mismatches.
- Troubleshoot a summary configured on the wrong interface and a stub configured as receive-only.
- Measure EIGRP query scope (with `show ip eigrp traffic` and `debug eigrp packets query`) before and after stub and summarization, and compare it with how OSPF areas bound LSA flooding.
- Explain why stub branches do not provide transit over a backdoor link, and use a stub leak-map to allow exactly the prefixes needed.

## 2. Scenario

A retailer's WAN uses a hub (R2) with branches A (R3) and B (R4). The branches are also joined by a cheap backdoor link. The standard says:
named-mode EIGRP AS 100, HMAC-SHA-256 authentication on every link, the hub advertises one summary (10.20.0.0/16) to the core, branches are
stubs so that a failure elsewhere never sends queries to them, and — new requirement — if branch B's WAN link fails, branch B must still reach
the data centre via branch A. After a weekend change nothing works as described.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Core, data centre Lo100 | IOSv 15.9(3)M | 1 |
| R2 | Hub, summary towards R1 | IOSv 15.9(3)M | 1 |
| R3 | Branch A stub, leak-map | IOSv 15.9(3)M | 1 |
| R4 | Branch B stub | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart TB
    R1["R1 core<br/>Lo100 10.0.100.0/24"] -- "Gi0/0 — Gi0/0<br/>10.255.12.0/30<br/>summary 10.20.0.0/16 →" --- R2["R2 hub"]
    R2 -- "Gi0/1 — Gi0/0<br/>10.255.23.0/30" --- R3["R3 branch A (stub)<br/>Lo1 10.20.3.0/24"]
    R2 -- "Gi0/2 — Gi0/0<br/>10.255.24.0/30" --- R4["R4 branch B (stub)<br/>Lo1 10.20.4.0/24"]
    R3 -- "Gi0/1 — Gi0/1<br/>10.255.34.0/30 backdoor" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 / Lo100 / Gi0/0 | 10.0.0.1/32, 10.0.100.1/24, 10.255.12.1/30 | Core |
| R2 | Lo0 / Gi0/0 / Gi0/1 / Gi0/2 | 10.0.0.2/32, 10.255.12.2/30, 10.255.23.1/30, 10.255.24.1/30 | Hub |
| R3 | Lo0 / Lo1 / Gi0/0 / Gi0/1 | 10.0.0.3/32, 10.20.3.1/24, 10.255.23.2/30, 10.255.34.1/30 | Branch A |
| R4 | Lo0 / Lo1 / Gi0/0 / Gi0/1 | 10.0.0.4/32, 10.20.4.1/24, 10.255.24.2/30, 10.255.34.2/30 | Branch B |

## 6. VLAN Table

Not applicable — routed links only; branch LANs are simulated with Loopback1.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) (no faults) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — Load the start state and list symptoms**

Load the initial configs. On every router run `show ip eigrp neighbors`, `show ip route eigrp`, `show eigrp protocols` and `show ip protocols`.
Expected symptoms: R2 has only R1 as a neighbour; R4 has no neighbours; R1 sees branch A's /24 instead of a summary; branch A's LAN is not reachable from R1.

**Task 2 — Neighbour faults**

1. R2–R4: `show eigrp protocols` on both — `EIGRP-IPv4 VR(ENTERPRISE) Address-Family Protocol for AS(100)` vs `AS(101)`. Different AS numbers never form neighbours (hellos are simply ignored).
   Fix on R4: `no router eigrp ENTERPRISE` and re-enter it with `autonomous-system 100` (the AS cannot be changed in place).
2. R2–R3: `debug eigrp packets hello` on R2 shows hellos from 10.255.23.2 being ignored, e.g. `(missing authentication)` / `authentication off or key-chain missing`.
   `show eigrp address-family ipv4 interfaces detail Gi0/1` on R2 shows `Authentication mode is HMAC-SHA-256` while R3 shows none.
   Fix on R3: under the address family `af-interface default` → `authentication mode hmac-sha-256 CHANGE_ME_LAB_ONLY`.

**Task 3 — Route advertisement faults**

1. With all neighbours up, R1 still has no route to 10.20.3.0/24. `show eigrp protocols` on R3 shows `Stub, receive-only`: R3 advertises nothing.
2. R1 shows `D 10.20.4.0/24` and the summary is missing, while R3 receives only `D 10.20.0.0/16` from R2 instead of R4's /24 — `show running-config | section router eigrp`
   on R2 shows `summary-address` under `af-interface GigabitEthernet0/1` (towards R3) instead of Gi0/0 (towards the core).
3. Fix: move the summary to `af-interface GigabitEthernet0/0`; on R3 replace `eigrp stub receive-only` with `eigrp stub connected summary`.
   Verify R1 now has one `D 10.20.0.0/16` and R2 has the discard route `D 10.20.0.0/16 is a summary, … Null0`.

**Task 4 — Measure query scope (EIGRP vs OSPF)**

1. On R1, R3 and R4 `clear eigrp address-family ipv4 100 traffic`. On R2 `debug eigrp packets query reply`.
2. On R1 `interface Loopback100` → `shutdown`. On each router `show eigrp address-family ipv4 traffic` — record Queries sent/received. With stubs, R2 does **not** query R3 and R4: the query stops at the hub.
3. Temporarily remove the stub from R3 and R4 (`no eigrp stub`), clear the counters and repeat. Now R2 queries both branches and waits for their replies (and they query each other across the backdoor). Restore the stubs and `no shutdown` Lo100.
4. Repeat with a branch prefix: shut R3 Lo1. Because R1 only knows the summary, R1 receives **no** query — the summary bounds the query domain.
5. Write the comparison: in EIGRP, stubs and summaries bound **queries**; in OSPF, areas bound **LSA flooding and SPF**, and stub/NSSA area types bound external LSAs. Neither protocol needs this tuning for correctness; both need it for scale and stability.

**Task 5 — Make the backdoor useful with a leak-map (R3)**

1. On R2 `interface Gi0/2` → `shutdown`. R4 loses every route except R3's connected prefixes; R1 loses 10.20.4.0/24 — stub R3 does not re-advertise what it learned from R4 or R2.
2. On R3:

```text
ip prefix-list PL-BACKDOOR-LEAK seq 5 permit 10.20.4.0/24
ip prefix-list PL-BACKDOOR-LEAK seq 10 permit 10.0.100.0/24
route-map RM-BACKDOOR-LEAK permit 10
 match ip address prefix-list PL-BACKDOOR-LEAK
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  eigrp stub connected summary leak-map RM-BACKDOOR-LEAK
```

3. R3 now advertises 10.20.4.0/24 to R2 and 10.0.100.0/24 to R4 (split horizon stops each prefix going back where it came from). From R4 `ping 10.0.100.1 source Loopback1` succeeds through R3. `no shutdown` R2 Gi0/2.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip eigrp neighbors` | R2 | Three neighbours (R1, R3, R4) |
| `show eigrp protocols` | R3, R4 | AS 100, `Stub, connected, summary` (+ leak-map on R3) |
| `show eigrp address-family ipv4 interfaces detail` | R2 | Authentication HMAC-SHA-256 on every interface |
| `show ip route eigrp` | R1 | `D 10.20.0.0/16` only, no /24 branch routes |
| `show ip route 10.20.0.0 255.255.0.0` | R2 | Summary discard route to Null0 |
| `show eigrp address-family ipv4 traffic` | all | Query counters for Task 4 |
| `show ip eigrp neighbors detail` | R2 | `Stub Peer Advertising (CONNECTED SUMMARY ) Routes` for R3 and R4 |
| R4 `ping 10.0.100.1 source Loopback1` (R2 Gi0/2 down) | R4 | Backdoor transit allowed by the leak-map |

## 10. Expected Output

Representative output:

```text
R2# show ip eigrp neighbors detail
EIGRP-IPv4 VR(ENTERPRISE) Address-Family Neighbors for AS(100)
H   Address                 Interface              Hold Uptime   SRTT   RTO  Q  Seq
                                                   (sec)         (ms)       Cnt Num
2   10.255.24.2             Gi0/2                    12 00:04:51    4   100  0  9
   Version 23.0/2.0, Retrans: 0, Retries: 0, Prefixes: 3
   Topology-ids from peer - 0
   Stub Peer Advertising (CONNECTED SUMMARY ) Routes
   Suppressing queries
1   10.255.23.2             Gi0/1                    13 00:05:10    5   100  0  12
   Stub Peer Advertising (CONNECTED SUMMARY LEAK-MAP ) Routes
   Suppressing queries
0   10.255.12.1             Gi0/0                    11 00:22:40    3   100  0  31
```

```text
R1# show ip route eigrp
      10.0.0.0/8 is variably subnetted, 9 subnets, 4 masks
D        10.0.0.2/32 [90/10880] via 10.255.12.2, 00:03:02, GigabitEthernet0/0
D        10.20.0.0/16 [90/10880] via 10.255.12.2, 00:03:02, GigabitEthernet0/0
D        10.255.23.0/30 [90/15360] via 10.255.12.2, 00:21:12, GigabitEthernet0/0
D        10.255.24.0/30 [90/15360] via 10.255.12.2, 00:21:12, GigabitEthernet0/0
D        10.255.34.0/30 [90/20480] via 10.255.12.2, 00:03:02, GigabitEthernet0/0
```

```text
R2# show eigrp address-family ipv4 traffic        <- Task 4 step 2 (stubs in place)
EIGRP-IPv4 VR(ENTERPRISE) Address-Family Traffic Statistics for AS(100)
  Hellos sent/received: 412/1205
  Updates sent/received: 14/11
  Queries sent/received: 0/1
  Replies sent/received: 1/0
```

## 11. Troubleshooting Scenarios

Answer key for the start state:

| # | Device | Root cause | Evidence | Fix |
|---|---|---|---|---|
| 1 | R4 | AS 101 instead of 100 | `show eigrp protocols`; no neighbours | Recreate the address family with AS 100 |
| 2 | R3 | Authentication missing on R3 only | `debug eigrp packets hello` on R2; interface detail | `authentication mode hmac-sha-256 …` under `af-interface default` |
| 3 | R3 | `eigrp stub receive-only` — advertises nothing | `show eigrp protocols`; R1 lacks 10.20.3.0/24 | `eigrp stub connected summary` |
| 4 | R2 | Summary on the branch-facing interface | R1 sees /24s; R3 sees only the /16 | Move `summary-address` to `af-interface Gi0/0` |

**Extra scenario — summary hides a failure**

- *Break it:* shut R4 Lo1.
- *Symptoms:* R1 still has `D 10.20.0.0/16` and forwards traffic for 10.20.4.0/24 to R2, which drops it to Null0 (the discard route).
- *Lesson:* a summary is stable precisely because it hides component failures; the hub must drop, not loop, traffic to missing components — that is what the Null0 route is for.

## 12. Final Solution

Named-mode EIGRP AS 100 with HMAC-SHA-256 on all interfaces; R2 summarizes 10.20.0.0/16 towards the core; R3 and R4 are `connected summary` stubs,
and R3's leak-map lets the backdoor carry branch B's LAN and the data-centre prefix when branch B's WAN link fails.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- EIGRP neighbours require the same AS and matching authentication; both failures are silent except in debugs and interface details.
- A summary is configured on the interface **out of which** it is advertised.
- `receive-only` stubs advertise nothing — use it only on spokes that need no inbound traffic.
- Stubs and summaries bound the query domain; this is EIGRP's equivalent of OSPF's area hierarchy, achieved without a backbone area.
- Stub routers do not provide transit; a leak-map allows specific exceptions without giving up query suppression.

> **ملاحظة:** الـ summary-address في EIGRP يُضبط على الواجهة التي يخرج منها الإعلان نحو الجار، وليس على الواجهة التي تأتي منها المسارات التفصيلية.

## 14. Cleanup and Reset

1. `no shutdown` everything shut during Tasks 4–5 (R1 Lo100, R3 Lo1, R4 Lo1, R2 Gi0/2); `undebug all`.
2. Remove EIGRP: `no router eigrp ENTERPRISE` on all routers; on R3 also `no route-map RM-BACKDOOR-LEAK` and `no ip prefix-list PL-BACKDOOR-LEAK`.
3. To repeat the hunt: `write erase`, reload without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-03-eigrp-stub-summary-auth-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
