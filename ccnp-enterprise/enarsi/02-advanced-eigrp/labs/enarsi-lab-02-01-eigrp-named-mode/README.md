# Lab 02-01 — EIGRP Named Mode: Authentication, Stub, Filtering and Unequal-Cost Load Balancing

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-02-01-eigrp-named-mode` |
| Track / Module | CCNP ENARSI — [02 Advanced EIGRP](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M) |
| Requirements | IOSv 15.9(3)M (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.9.b, 1.9.c, 1.9.d, 1.9.e, 1.3 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (1.9 EIGRP)

## 1. Objective

- Configure EIGRP named mode with a shared `af-interface default` policy (passive by default, MD5 key chain).
- Make R4 a stub so it is never queried and never becomes a transit path.
- Use interface delay and `variance` to load-balance unequally over a feasible successor.
- Filter a prefix inbound with a prefix-list `distribute-list` under `topology base`.
- Diagnose seven neighbor and path faults injected in `configs/initial/`.

## 2. Scenario

HQ router R1 reaches the branch (R4) through two distribution routers. The R1–R3
path is a longer metro circuit, simulated by `delay 3` on R1 Gi0/1. Management
wants both paths used in proportion to their metric, the branch never to carry
transit traffic, all EIGRP packets authenticated, and the branch lab network
10.4.99.0/24 kept out of HQ's routing table. A junior engineer prepared the
configurations; nothing works. Fix it.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ router | IOSv 15.9(3)M | 1 |
| R2, R3 | Distribution routers | IOSv 15.9(3)M | 2 |
| R4 | Stub branch router | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1 HQ<br/>Lo0 10.0.0.1<br/>LAN 10.0.10.0/24"] -- "Gi0/0 10.255.12.0/30 Gi0/0" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi0/1 (delay 3) 10.255.13.0/30 Gi0/0" --- R3["R3<br/>Lo0 10.0.0.3"]
    R2 -- "Gi0/1 10.255.24.0/30 Gi0/0" --- R4["R4 stub<br/>Lo0 10.0.0.4<br/>LAN 10.4.10.0/24<br/>Lo20 10.4.20.0/24<br/>Lo99 10.4.99.0/24"]
    R3 -- "Gi0/1 10.255.34.0/30 Gi0/1" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.255.12.1/30 | To R2 |
| R1 | Gi0/1 | 10.255.13.1/30 | To R3 (delay 3 = 30 µs) |
| R1 | Gi0/2 | 10.0.10.1/24 | HQ LAN (passive) |
| R2 | Lo0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | To R1 |
| R2 | Gi0/1 | 10.255.24.1/30 | To R4 |
| R3 | Lo0 | 10.0.0.3/32 | Router ID |
| R3 | Gi0/0 | 10.255.13.2/30 | To R1 |
| R3 | Gi0/1 | 10.255.34.1/30 | To R4 |
| R4 | Lo0 | 10.0.0.4/32 | Router ID |
| R4 | Gi0/0 | 10.255.24.2/30 | To R2 |
| R4 | Gi0/1 | 10.255.34.2/30 | To R3 |
| R4 | Gi0/2 | 10.4.10.1/24 | Branch LAN (passive) |
| R4 | Lo20 | 10.4.20.1/24 | Branch voice |
| R4 | Lo99 | 10.4.99.1/24 | Lab network (filtered at R1) |

## 6. VLAN Table

Not applicable — routed point-to-point links only; no 802.1Q segmentation is used.

## 7. Configuration Files

| Device | Initial (broken) | Final |
|---|---|---|
| R1 | [initial/R1.cfg](configs/initial/R1.cfg) | [final/R1.cfg](configs/final/R1.cfg) |
| R2 | [initial/R2.cfg](configs/initial/R2.cfg) | [final/R2.cfg](configs/final/R2.cfg) |
| R3 | [initial/R3.cfg](configs/initial/R3.cfg) | [final/R3.cfg](configs/final/R3.cfg) |
| R4 | [initial/R4.cfg](configs/initial/R4.cfg) | [final/R4.cfg](configs/final/R4.cfg) |

Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Key chain (all routers).**

```text
key chain EIGRP-KEYS
 key 1
  key-string CHANGE_ME_LAB_ONLY
```

Optionally add `accept-lifetime`/`send-lifetime` with NTP to practise key rollover.

**Task 2 — Named-mode skeleton with secure defaults (all routers).**

```text
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  af-interface default
   authentication mode md5
   authentication key-chain EIGRP-KEYS
   passive-interface
  exit-af-interface
  af-interface GigabitEthernet0/0
   no passive-interface
  exit-af-interface
  af-interface GigabitEthernet0/1
   no passive-interface
  exit-af-interface
  network 10.0.0.0
  eigrp router-id 10.0.0.X
```

Passive-by-default means a new interface never forms an unintended adjacency;
loopbacks and LANs are still advertised.

**Task 3 — Stub branch (R4).** `eigrp stub connected summary` under the address family.

**Task 4 — Feasible successor and variance (R1).**

```text
interface GigabitEthernet0/1
 delay 3
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  topology base
   variance 2
```

Worked metric for 10.4.10.0/24 (wide metric, GigE throughput term 655360, each 10 µs of delay = 655360):

| Path | Delays (µs) | Composite | RIB (÷128) | RD from neighbor |
|---|---|---|---|---|
| via R2 | 10 + 10 + 10 | 655360 + 1966080 = 2621440 | 20480 | 1966080 |
| via R3 | 30 + 10 + 10 | 655360 + 3276800 = 3932160 | 30720 | 1966080 |

RD via R3 (1966080) < FD (2621440) → feasible successor. 3932160 ≤ 2 × 2621440 → installed by `variance 2`.

**Task 5 — Inbound filter (R1).**

```text
ip prefix-list BLOCK-LAB seq 5 deny 10.4.99.0/24
ip prefix-list BLOCK-LAB seq 10 permit 0.0.0.0/0 le 32
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  topology base
   distribute-list prefix BLOCK-LAB in
```

## 9. Verification

| Command | Device | Proves |
|---|---|---|
| `show ip eigrp neighbors` | all | R1: 2, R2: 2, R3: 2, R4: 2 neighbors |
| `show ip eigrp interfaces detail Gi0/0` | any | `Authentication mode is md5, key-chain is "EIGRP-KEYS"` |
| `show ip eigrp neighbors detail` | R2 | R4 shown as `Stub Peer Advertising (CONNECTED SUMMARY) Routes` |
| `show ip eigrp topology 10.4.10.0/24` | R1 | Two paths, one successor and one FS |
| `show ip route 10.4.10.0` | R1 | Two next hops with unequal traffic share |
| `show ip route 10.4.99.0` | R1 | `% Subnet not in table` |
| `show ip eigrp topology 10.4.99.0/24` | R2 | Present — the filter is local to R1 |
| `show ip protocols \| section eigrp` | R1 | Variance 2, distribute-list, K values 1 0 1 0 0 0 |

## 10. Expected Output

```text
R1# show ip eigrp topology 10.4.10.0/24
EIGRP-IPv4 VR(ENT) Topology Entry for AS(100)/ID(10.0.0.1) for 10.4.10.0/24
  State is Passive, Query origin flag is 1, 1 Successor(s), FD is 2621440, RIB is 20480
  Descriptor Blocks:
  10.255.12.2 (GigabitEthernet0/0), from 10.255.12.2, Send flag is 0x0
      Composite metric is (2621440/1966080), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 30000000 picoseconds
        Reliability is 255/255
        Load is 1/255
        Minimum MTU is 1500
        Hop count is 2
        Originating router is 10.0.0.4
  10.255.13.2 (GigabitEthernet0/1), from 10.255.13.2, Send flag is 0x0
      Composite metric is (3932160/1966080), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 50000000 picoseconds
        Hop count is 2
        Originating router is 10.0.0.4
```

```text
R1# show ip route 10.4.10.0
Routing entry for 10.4.10.0/24
  Known via "eigrp 100", distance 90, metric 20480, type internal
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.255.12.2, via GigabitEthernet0/0
      Route metric is 20480, traffic share count is 3
  10.255.13.2, from 10.255.13.2, via GigabitEthernet0/1
      Route metric is 30720, traffic share count is 2
```

```text
R2# show ip eigrp neighbors detail GigabitEthernet0/1
H   Address         Interface   Hold Uptime   SRTT   RTO  Q  Seq
                                (sec)         (ms)       Cnt Num
1   10.255.24.2     Gi0/1         13 00:05:12    4   100  0  9
   Version 23.0/2.0, Retrans: 0, Retries: 0, Prefixes: 4
   Topology-ids from peer - 0
   Stub Peer Advertising (CONNECTED SUMMARY ) Routes
   Suppressing queries
```

## 11. Troubleshooting Scenarios

Load `configs/initial/`. Seven faults are present; work them in this order.

| # | Symptom | Command | Representative evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | R1–R3 never form; nothing logged | `show ip protocols \| i AS` (R1, R3) | R1 `Protocol for AS(100)`, R3 `Protocol for AS(200)` | R3 address family uses AS 200 | R3: remove the AF and recreate it with `autonomous-system 100` (the AS cannot be changed in place) |
| 2 | Still no R1–R3 neighbor | `debug eigrp packets hello` (R1) | `Ignored packet from 10.255.13.6, not on common subnet for GigabitEthernet0/1` | R3 Gi0/0 is 10.255.13.6/30 (subnet .4/30) | R3: `ip address 10.255.13.2 255.255.255.252` |
| 3 | R2 flaps with R1 and R4 | `show log` (R1) | `%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.12.2 (GigabitEthernet0/0) is down: K-value mismatch` | R2 `metric weights 0 1 0 1 1 0 0` (K4 = 1) | R2: `no metric weights` |
| 4 | R2–R4 no neighbor | `show ip eigrp interfaces` (R2) | Gi0/1 missing from the list | Passive via `af-interface default`, no override | R2: `af-interface GigabitEthernet0/1` → `no passive-interface` |
| 5 | R3–R4 no neighbor; auth errors | `debug eigrp packets` (R3) | `EIGRP: Gi0/1: ignored packet from 10.255.34.2, opcode = 5 (authentication off or key-chain missing)` / `pkt key id = 2, authentication mismatch` | R4 Gi0/1 uses key chain EIGRP-ALT with **key ID 2** | R4: under `af-interface Gi0/1`, `no authentication key-chain EIGRP-ALT` (inherit default), `no key chain EIGRP-ALT` |
| 6 | Neighbors to R4 up, but no branch prefixes anywhere | `show ip eigrp neighbors detail` (R2) | `Stub Peer Advertising (NONE) Routes` | `eigrp stub receive-only` | R4: `eigrp stub connected summary` |
| 7 | Branch reachable but only via R2; variance configured | `show ip eigrp topology 10.4.10.0/24` (R1) | Via R3 `(21626880/1966080)` while FD is 2621440 | `delay 30` on R1 Gi0/1 — path is an FS but 21626880 > 2 × FD | R1: `interface Gi0/1`, `delay 3` |

### Notes on the harder tickets

**Ticket 1** is silent by design: hellos for a different AS are simply not
processed. Always compare `show ip protocols` on both ends before debugging.

**Ticket 5** illustrates key-ID semantics. Both chains contain the same string, but
EIGRP MD5 hashes the key ID together with the packet; a receiver without key 2
cannot validate it. `show key chain` on both routers immediately shows the
differing IDs. Also check `show clock` when lifetimes are used.

**Ticket 6** shows why stub settings must be verified from the *neighbor's*
perspective: R4 itself looks healthy; only `neighbors detail` on R2/R3 reveals
what it advertises.

**Ticket 7** separates the two conditions for unequal-cost load balancing: the
alternate *is* a feasible successor (RD 1966080 < FD 2621440) — feasibility depends
only on the neighbor's RD — but its metric exceeds `variance × FD`.

**Extra break-it exercise.** On R2 set `delay 300` on Gi0/1. Now R1's FD via R2
rises; recalculate whether R3 remains feasible and which path becomes the successor.

## 12. Final Solution

All four routers run `router eigrp ENT`, AS 100, passive by default with MD5 key
chain EIGRP-KEYS (key 1) on every interface; R4 is a `connected summary` stub; R1
installs two unequal paths to the branch (share 3:2) with `variance 2` and filters
10.4.99.0/24 inbound. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- AS mismatches are silent; K-value mismatches are logged; subnet and auth mismatches need debugs.
- `af-interface default` + `passive-interface` is a safe template — remember explicit `no passive-interface` overrides.
- Key ID matters as much as key string for EIGRP authentication.
- Verify stub behaviour from the neighbor (`show ip eigrp neighbors detail`).
- Variance installs only feasible successors and only within `variance × FD`.
- Steer EIGRP with `delay`, not `bandwidth`.
- A `distribute-list in` affects only the local router's topology/RIB; downstream routers are unaffected.

> **ملاحظة:** الأمر `variance` لا يستخدم إلا المسارات التي تحقق شرط الجدوى (RD أصغر من FD)، مهما كانت قيمته كبيرة.

## 14. Cleanup and Reset

1. `undebug all` on every router.
2. Remove the routing policy: `no router eigrp ENT` and `no key chain EIGRP-KEYS` on R1–R4; on R1 also `no ip prefix-list BLOCK-LAB` and `interface GigabitEthernet0/1` → `no delay`.
3. To repeat the fault hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes (R1–R4) and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode --replace`. CML: Stop → Wipe → Delete the lab.
