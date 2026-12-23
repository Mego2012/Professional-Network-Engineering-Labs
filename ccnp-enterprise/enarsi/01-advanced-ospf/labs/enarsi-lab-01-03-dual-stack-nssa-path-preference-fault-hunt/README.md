# Lab 01-03 — Dual-Stack OSPFv3 Fault Hunt: Totally NSSA with Two ABRs, Path Preference, Summaries and BFD

**Scope:** Exam — ENARSI 300-410 v1.1 (1.10.a–d OSPF, 1.5 summarization, 1.8 BFD, 1.1 administrative distance).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-01-03-dual-stack-nssa-path-preference-fault-hunt` |
| Track / Module | CCNP ENARSI — [01 Advanced OSPF](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free. Link suspend / link conditioning for the BFD test |
| Exam mapping | ENARSI 300-410 v1.1 — 1.10.a, 1.10.b, 1.10.c, 1.10.d, 1.5, 1.8, 1.1 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Build the [fundamentals lab 01-02](../enarsi-lab-01-02-ospfv3-af-network-area-types-bfd/README.md) first: this lab assumes you can read
OSPFv3 address-family output. Lab [01-01](../enarsi-lab-01-01-ospf-troubleshooting/README.md) is the single-stack (OSPFv2) intermediate hunt.

## 1. Objective

- Troubleshoot a dual-stack OSPFv3 domain where symptoms differ per address family and per traffic direction.
- Diagnose authentication-trailer and area-type mismatches that affect one link or one AF only.
- Explain how two ABRs serve a totally NSSA: default origination, `no-summary`, type-7→type-5 translator election and the forwarding address.
- Find path-preference faults that never show up as a missing route: a more-specific prefix beating a summary, and a static route beating OSPF because of its administrative distance.
- Verify BFD end to end and measure branch failover time.

## 2. Scenario

Branch 10 (R4) is dual-homed to two ABRs. The design document says:

| # | Requirement |
|---|---|
| D1 | OSPFv3 with IPv4 and IPv6 AFs everywhere, HMAC-SHA-256 authentication trailer on every link |
| D2 | Area 10 is **totally NSSA**: R4 receives only a default route from the ABRs and can still redistribute |
| D3 | R2 is the primary ABR in both directions; the R3–R4 link (cost 300) is backup only |
| D4 | Each ABR advertises exactly one summary per AF: 10.10.0.0/16 and 2001:db8:10::/48 |
| D5 | Primary partner network 172.16.40.0/24 and 2001:db8:4000::/48 is redistributed by R4 (N2, metric 20) |
| D6 | HQ (R1) keeps a backup partner circuit that is used **only** when the OSPF route is lost (floating static, AD 250) |
| D7 | R1 originates the Internet default for both AFs (test addresses 198.51.100.1 and 2001:db8:ffff:99::1 on R1 Lo99) |
| D8 | BFD on both branch uplinks; failover to R3 in about one second |

A change last night "added IPv6 and tidied up the ABRs". Since then users report broken IPv6 at the branch, HQ cannot reach the partner, and
the WAN team sees all branch traffic on the backup link. You get `configs/initial/`.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ backbone router, ASBR | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | Primary ABR | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | Backup ABR (RID 10.0.0.3 — wins the NSSA translator election) | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R4 | Branch, NSSA ASBR | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart TB
    R1["R1 HQ (area 0, ASBR)<br/>Lo0 10.0.0.1 · Lo1 10.0.10.0/24<br/>Lo99 198.51.100.1 (not in OSPF)<br/>floating static 172.16.40.0/24 AD 250"]
    R1 -- "Gi1 — Gi1<br/>10.255.12.0/30 · 2001:db8:ffff:12::/64" --- R2["R2 primary ABR<br/>Lo0 10.0.0.2"]
    R1 -- "Gi2 — Gi1<br/>10.255.13.0/30 · 2001:db8:ffff:13::/64" --- R3["R3 backup ABR<br/>Lo0 10.0.0.3"]
    R2 -- "Gi2 — Gi1 · area 10<br/>10.255.24.0/30 · 2001:db8:ffff:24::/64 · BFD" --- R4["R4 branch (totally NSSA)<br/>Lo0 10.0.0.4 · Lo1/Lo2 10.10.1-2.0/24<br/>Lo40 172.16.40.0/24 → N2 20"]
    R3 -- "Gi2 — Gi2 · area 10 · cost 300<br/>10.255.34.0/30 · 2001:db8:ffff:34::/64 · BFD" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 / link-local | OSPFv3 |
|---|---|---|---|---|
| R1 | Lo0 / Lo1 | 10.0.0.1/32, 10.0.10.1/24 | 2001:db8::1/128, 2001:db8:0:10::1/64 | area 0 |
| R1 | Lo99 | 198.51.100.1/32 | 2001:db8:ffff:99::1/128 | not in OSPF |
| R1 | Gi1 / Gi2 | 10.255.12.1/30, 10.255.13.1/30 | 2001:db8:ffff:12::1/64, 2001:db8:ffff:13::1/64, FE80::1 | area 0, P2P |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | area 0 |
| R2 | Gi1 / Gi2 | 10.255.12.2/30, 10.255.24.1/30 | 2001:db8:ffff:12::2/64, 2001:db8:ffff:24::1/64, FE80::2 | area 0 / area 10 |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 | area 0 |
| R3 | Gi1 / Gi2 | 10.255.13.2/30, 10.255.34.1/30 | 2001:db8:ffff:13::2/64, 2001:db8:ffff:34::1/64, FE80::3 | area 0 / area 10 (cost 300) |
| R4 | Lo0 / Lo1 / Lo2 | 10.0.0.4/32, 10.10.1.1/24, 10.10.2.1/24 | 2001:db8::4/128, 2001:db8:10:1::1/64, 2001:db8:10:2::1/64 | area 10 |
| R4 | Lo40 | 172.16.40.1/24 | 2001:db8:4000::1/64 | redistributed (route-map RM-PARTNER) |
| R4 | Gi1 / Gi2 | 10.255.24.2/30, 10.255.34.2/30 | 2001:db8:ffff:24::2/64, 2001:db8:ffff:34::2/64, FE80::4 | area 10 (Gi2 cost 300) |

## 6. VLAN Table

Not applicable — routed point-to-point links only; LANs are loopbacks.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |

Do not diff initial and final before you finish: the answer key is in section 11.

## 8. Implementation Steps

**Task 1 — Baseline per address family.** Load the initial configs and wait two minutes. On every router record:

```text
show ospfv3 ipv4 neighbor
show ospfv3 ipv6 neighbor
show ip route ospfv3
show ipv6 route ospf
show bfd neighbors
```

Then run the user tests and write down which fail: from R4 `ping 198.51.100.1 source Loopback1`, `ping 2001:db8:ffff:99::1 source Loopback1`,
`traceroute 198.51.100.1 source Loopback1`; from R1 `ping 172.16.40.1 source Loopback1`, `ping 2001:db8:4000::1 source Loopback1`,
`traceroute 10.10.1.1 source Loopback1`.

**Task 2 — Adjacencies first (control plane, per AF).**

1. R2–R4 is down in both AFs. Compare `show ospfv3 interface GigabitEthernet2` on R2 with `show ospfv3 interface GigabitEthernet1` on R4: which side lists an authentication key chain? Confirm with `debug ospfv3 packet` on R2 (filter with `debug condition interface GigabitEthernet2`).
2. R3–R4 is FULL for IPv4 but missing for IPv6. Compare `show ospfv3 ipv6` with `show ospfv3 ipv4` on R4 and on R3: what is area 10's type in each AF? Remember that the stub/NSSA options must match in the hello of each instance.
3. Fix both faults and re-run Task 1. Do not continue until R4 has two FULL neighbors in each AF.

**Task 3 — Area 10 design (router and area types).**

1. On R4 `show ip route ospfv3`: totally NSSA means intra-area routes plus `O*IA 0.0.0.0/0` from **both** ABRs, nothing else. Do you see more?
2. Check the ABR configurations with `show ospfv3 ipv4` on R2 and R3 — look at the area 10 line (NSSA, "no summary"). An NSSA ABR without `no-summary` floods type-3 routes and does **not** originate a default, so R4 learns specifics from one ABR and its default only from the other.
3. Identify the type-7 → type-5 translator: `show ospfv3 ipv4` on R2 and R3 (translator state) and `show ospfv3 ipv4 database external` on R1 (advertising router of 172.16.40.0/24). Explain why the translator is R3 (highest router ID) and why traffic to the partner still uses R2 — read the **forwarding address** in the external LSA and trace it with `show ip route <forwarding-address>` on R1.

**Task 4 — Path preference and summaries (data plane).**

1. From R1 `traceroute 10.10.1.1 source Loopback1` must go via R2. If it goes via R3, run `show ip route 10.10.1.0` on R1 and `show ospfv3 ipv4 database inter-area prefix` — which ABR advertises what? Longest match wins before any OSPF cost is compared.
2. From R1 `ping 172.16.40.1 source Loopback1` must succeed. Run `show ip route 172.16.40.0` on R1: which source won and with which administrative distance? A floating static must have an AD above every dynamic source it backs up (OSPF 110).
3. IPv6: from R4 `ping 2001:db8:ffff:99::1` — R4 has `OI ::/0`, but does R2 have a default? `show ipv6 route ::/0` on R2 and R3. The ABRs' default into the totally NSSA is generated unconditionally, so a branch can have a default that leads nowhere.

**Task 5 — BFD and failover measurement.**

1. `show bfd neighbors details` on R2 and R4: both ends need `bfd interval` **and** the client (`ospfv3 bfd`) for a session.
2. Start `ping 198.51.100.1 source Loopback1 repeat 100000 timeout 1` on R4. Suspend the R2–R4 link. Record the BFD and adjacency log timestamps on R4 and the number of lost pings; repeat for IPv6.
3. Resume the link. Traffic must return to R2 (cost 100 + 100 versus 300 + 100).

**Task 6 — Final acceptance.** Re-run every test of Task 1; all must succeed, and both traceroutes must use R2.
Fill the answer table in section 11 with your own evidence before reading it.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ospfv3 ipv4 neighbor` / `show ospfv3 ipv6 neighbor` | R4 | Two FULL neighbors per AF (R2, R3) |
| `show ospfv3 interface GigabitEthernet1` | R4 | Key chain OSPF-KEYS in use, BFD enabled |
| `show ospfv3 ipv4` / `show ospfv3 ipv6` | R2, R3 | Area 10 NSSA, no summary, in both AFs; translator role on R3 |
| `show ip route ospfv3` | R4 | Intra-area routes plus `O*IA 0.0.0.0/0` via R2 (and R3 at higher cost) only |
| `show ip route 10.10.1.0` | R1 | Matches `O IA 10.10.0.0/16` via R2 — no /24 from R3 |
| `show ip route 172.16.40.0` | R1 | `O E2` (from the translated type-7), not static; ping 172.16.40.1 succeeds |
| `show ospfv3 ipv4 database external 172.16.40.0` | R1 | Advertising router 10.0.0.3 (translator), non-zero forwarding address on R4 |
| `show ipv6 route ::/0` | R2, R3 | `OE2 ::/0` from R1 — IPv6 Internet reachable from the branch |
| `show bfd neighbors` | R4 | Two IPv6 link-local sessions Up (FE80::2, FE80::3) |
| `traceroute 198.51.100.1 source Loopback1` | R4 | First hop 10.255.24.1 (R2) |

## 10. Expected Output

Representative output after all fixes:

```text
R4# show ip route ospfv3
Gateway of last resort is 10.255.24.1 to network 0.0.0.0

O*IA  0.0.0.0/0 [110/101] via 10.255.24.1, 00:03:10, GigabitEthernet1
```

```text
R1# show ip route 172.16.40.0
Routing entry for 172.16.40.0/24
  Known via "ospfv3 1", distance 110, metric 20, type extern 2, forward metric 212
  Last update from 10.255.12.2 on GigabitEthernet1, 00:02:31 ago
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.0.0.3, 00:02:31 ago, via GigabitEthernet1
      Route metric is 20, traffic share count is 1
```

"from 10.0.0.3" is the translator that originated the type-5 LSA; the next hop is R2 because the forwarding address (an address of R4) is reached through R2.

```text
R1# show ip route 10.10.1.0
Routing entry for 10.10.0.0/16
  Known via "ospfv3 1", distance 110, metric 212, type inter area
  * 10.255.12.2, from 10.0.0.2, via GigabitEthernet1
```

```text
R4# show bfd neighbors

IPv6 Sessions
NeighAddr                              LD/RD         RH/RS     State     Int
FE80::2                                 1/2          Up        Up        Gi1
FE80::3                                 2/2          Up        Up        Gi2
```

## 11. Troubleshooting Scenarios

Answer key for the start state (seven faults):

| # | Device | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | R4 | R2–R4 down in both AFs; all branch traffic on the backup link | `show ospfv3 interface` shows the key chain on R2 Gi2 only; packets dropped in `debug ospfv3 packet` | Authentication trailer missing on R4 Gi1 | `interface Gi1` → `ospfv3 authentication key-chain OSPF-KEYS` |
| 2 | R4 | IPv6 neighbors missing on both links, IPv4 fine; IPv6 partner prefix absent | `show ospfv3 ipv6` on R4: area 10 is a stub area; R3 has NSSA | IPv6 AF has `area 10 stub` (a stub area also forbids R4's redistribution) | IPv6 AF: `no area 10 stub`, `area 10 nssa` |
| 3 | R2 | R4 receives type-3 specifics from R2, but its default only from R3; Internet traffic leaves via R3 | `show ip route ospfv3` on R4; `show ospfv3 ipv4` on R2 lacks "no summary" | IPv4 AF on R2 has `area 10 nssa` without `no-summary` | IPv4 AF: `area 10 nssa no-summary` |
| 4 | R3 | R1 sends branch traffic to R3 although R2 is cheaper | R1 has `O IA 10.10.1.0/24` and `10.10.2.0/24` via R3 and `10.10.0.0/16` via R2 | `area 10 range 10.10.0.0 255.255.255.0` (wrong mask) — R3 leaks the /24s and longest match wins | `no area 10 range 10.10.0.0 255.255.255.0`, `area 10 range 10.10.0.0 255.255.0.0` |
| 5 | R1 | HQ cannot reach 172.16.40.1; the rest of the domain also sees R1's E2 100 for the partner | `show ip route 172.16.40.0` on R1: `S` with distance 1 to Null0 | Floating static configured without AD 250, so it beats OSPF (110) and is redistributed | `no ip route 172.16.40.0 255.255.255.0 Null0`, `ip route 172.16.40.0 255.255.255.0 Null0 250` |
| 6 | R1 | IPv6 Internet unreachable everywhere; IPv4 fine | `show ipv6 route ::/0` on R2/R3: no route; R4 still has `OI ::/0` | IPv6 AF on R1 lacks `default-information originate always` | Add it under the IPv6 AF |
| 7 | R4 | R2–R4 BFD session never comes up; failover takes the full dead interval | `show bfd neighbors` on R2 is empty for Gi2; `show ospfv3 interface Gi1` on R4 shows no BFD | `ospfv3 bfd` missing on R4 Gi1 (the interval is configured, the client is not) | `interface Gi1` → `ospfv3 bfd` |

**Why faults 3 and 4 are "path" faults, not "reachability" faults.** Every prefix is reachable during the whole lab, so a ping-only check
passes. Only traceroute, the routing-table source (`from 10.0.0.x`) and the comparison with the design reveal them. ENARSI tickets are often written this way.

**Extra scenario — translator failure.**
*Break:* shut R3 Gi1. *Observe:* R2 takes over translation (`show ospfv3 ipv4 database external` on R1 shows advertising router 10.0.0.2 after
the translator stability interval). *Lesson:* translator election follows router ID among reachable NSSA ABRs; forwarding still follows the forwarding address.

## 12. Final Solution

OSPFv3 with both AFs and the HMAC-SHA-256 trailer on every link; area 10 totally NSSA on both ABRs in both AFs; one summary per AF per ABR;
R4 redistributes only Lo40 through RM-PARTNER; R1 originates the default for both AFs and keeps its backup partner statics at AD 250;
BFD clients and intervals on both ends of both branch links.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- Check every OSPFv3 symptom **per address family**; an AF-level area command can break one AF and leave the other healthy.
- Totally NSSA needs `no-summary` on **every** ABR of the area; one forgotten ABR silently changes the path.
- An ABR's summary competes with other ABRs' more-specifics by longest match — cost never gets a vote.
- A floating static is only floating if its AD is higher than the protocol it backs up; otherwise it wins and is redistributed.
- The NSSA translator originates the type-5 LSA, but packets follow the forwarding address.
- BFD needs both the interface interval and the routing-protocol client on **both** ends.

> **ملاحظة:** المسار الثابت العائم (floating static) يجب أن تكون مسافته الإدارية أكبر من مسافة البروتوكول الذي يحميه (OSPF = 110)، وإلا فإنه يفوز ويُعاد توزيعه في الشبكة كلها.

## 14. Cleanup and Reset

1. Resume suspended links, remove link conditioning, `undebug all` and `no debug condition all`.
2. Remove the lab: `no router ospfv3 1`, `no route-map RM-PARTNER`, `no key chain OSPF-KEYS`, the floating statics on R1 and the interface OSPFv3/BFD commands.
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-03-dual-stack-nssa-path-preference-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
