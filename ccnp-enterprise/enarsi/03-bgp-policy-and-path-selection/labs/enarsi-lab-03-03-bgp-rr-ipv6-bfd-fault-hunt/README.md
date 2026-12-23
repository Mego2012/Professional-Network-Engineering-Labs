# Lab 03-03 — BGP Route Reflector and IPv6 Address Family Fault Hunt: Next Hop, Update Source, Activation, MD5 and BFD

**Scope:** Exam — ENARSI 300-410 v1.1 (1.11.a–d BGP, 1.8 BFD).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-03-03-bgp-rr-ipv6-bfd-fault-hunt` |
| Track / Module | CCNP ENARSI — [03 BGP Policy and Path Selection](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free. Link suspend / link conditioning for the BFD test |
| Exam mapping | ENARSI 300-410 v1.1 — 1.11.a, 1.11.b, 1.11.c, 1.11.d, 1.8 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Build [lab 03-02](../enarsi-lab-03-02-ibgp-route-reflector-dual-stack-af/README.md) first: this lab uses the same topology and addressing, adds BFD on the
provider links and hides six faults. The design goals are those of 03-02 plus: "the provider sessions detect a silent link failure in about one second".

## 1. Objective

- Troubleshoot iBGP and eBGP sessions per address family using session state, capability and log evidence.
- Separate **session** faults (Idle/Active/Connect) from **advertisement** faults (Established but routes missing or unusable).
- Troubleshoot route-reflector, next-hop and AF-activation faults in IPv4 and IPv6.
- Diagnose a TCP MD5 mismatch from the TCP log, not the BGP log.
- Verify BFD for BGP (`fall-over bfd`) and measure provider-link failover with and without it.

## 2. Scenario

The network team rebuilt the provider edge over the weekend to add BFD and IPv6. Monday morning:

- IPv4 Internet works from R2 only; R1 and R3 "have the routes but cannot use them".
- R3's IPv4 provider session is down; the provider says "our side is fine".
- IPv6 from R3 is completely broken.
- The provider's NOC asks why BFD shows one session to AS 65001 when two links are configured.

## 3. Required Devices

As in [lab 03-02](../enarsi-lab-03-02-ibgp-route-reflector-dual-stack-af/README.md#3-required-devices): R1 (route reflector), R2 and R3 (clients, borders) and ISP (AS 64500), all Catalyst 8000V 17.9+ or IOL-XE.

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Route reflector | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2, R3 | RR clients, border routers with BFD to the provider | Catalyst 8000V 17.9+ (or IOL-XE) | 2 |
| ISP | Provider AS 64500 | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart TB
    ISP["ISP AS 64500<br/>198.51.100.0/24 · 2001:db8:5100::/48"]
    R2["R2 RR client (LP 200)"] -- "Gi2 — Gi1 eBGP MD5 + BFD<br/>203.0.113.0/30 · 2001:db8:ffff:a2::/64" --- ISP
    R3["R3 RR client"] -- "Gi2 — Gi2 eBGP MD5 + BFD<br/>203.0.113.4/30 · 2001:db8:ffff:a3::/64" --- ISP
    R1["R1 route reflector AS 65001<br/>192.0.2.0/24 · 2001:db8:100::/48"] -- "Gi1 — Gi1<br/>10.255.12.0/30" --- R2
    R1 -- "Gi2 — Gi1<br/>10.255.13.0/30" --- R3
```

## 5. IP Addressing Table

Identical to [lab 03-02 section 5](../enarsi-lab-03-02-ibgp-route-reflector-dual-stack-af/README.md#5-ip-addressing-table). Key addresses:

| Device | Interface | IPv4 | IPv6 |
|---|---|---|---|
| R1 | Lo0 / Lo100 | 10.0.0.1/32, 192.0.2.1/24 | 2001:db8::1/128, 2001:db8:100::1/48 |
| R2 | Lo0 / Gi2 | 10.0.0.2/32, 203.0.113.2/30 | 2001:db8::2/128, 2001:db8:ffff:a2::2/64 |
| R3 | Lo0 / Gi2 | 10.0.0.3/32, 203.0.113.6/30 | 2001:db8::3/128, 2001:db8:ffff:a3::2/64 |
| ISP | Gi1 / Gi2 | 203.0.113.1/30, 203.0.113.5/30 | 2001:db8:ffff:a2::1/64, 2001:db8:ffff:a3::1/64 |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

When you paste R3's initial config, IOS refuses the inbound route map and outbound prefix list for the IPv6 provider neighbor (it is not activated in that AF). Read the
error — it is part of the evidence.

## 8. Implementation Steps

**Task 1 — Session inventory per AF.** On every router:

```text
show bgp ipv4 unicast summary
show bgp ipv6 unicast summary
show bfd neighbors
show logging | include BGP|TCP|BFD
```

Draw a matrix of the eight expected sessions (R1–R2, R1–R3, R2–ISP, R3–ISP, each in IPv4 and IPv6) and mark each Established / Idle / Active / not listed.

**Task 2 — Session faults first.**

1. R3–ISP IPv4 is not Established. On R3 the log shows `%TCP-6-BADAUTH No MD5 digest from 203.0.113.5(…) to 203.0.113.6(179)`: R3 signs its segments, the ISP does not.
   `show running-config | section router bgp` on the ISP — compare the neighbor lines for 203.0.113.2 and 203.0.113.6.
2. R1–R3 IPv6 is Active on R3. `show bgp ipv6 unicast neighbors 2001:db8::1 | include Local host|Foreign host` (while it tries) and `debug ip tcp transactions` show the source address
   R3 uses. R1 only accepts the session from the address it has configured (2001:db8::3). Which command chooses the source?
3. R3–ISP IPv6 is not listed in R3's IPv6 summary at all. A neighbor that exists globally but is not activated in an AF never appears in that AF's table.
   Activate it and re-apply the policy lines that IOS refused (route map in, prefix list out).

**Task 3 — Advertisement faults.**

1. On R1 `show bgp ipv4 unicast` — paths from R2 have next hop 203.0.113.1 and are not marked `>` (best). `show bgp ipv4 unicast 198.51.100.0/24` says `(inaccessible)`.
   The provider subnet is not in OSPF and the RR does not change next hops: which router must, and in which AF is the command missing?
2. With all IPv6 sessions Established, R3's IPv6 table still lacks R2's paths (and R2 lacks R3's). On R1 compare
   `show bgp ipv4 unicast neighbors 10.0.0.3 | include Reflector` with `show bgp ipv6 unicast neighbors 2001:db8::3 | include Reflector`. Route-reflector-client is per AF.
3. After each fix, refresh rather than reset: `clear bgp ipv6 unicast * soft out` on R1.

**Task 4 — Path verification.** On R3 `show bgp ipv4 unicast 198.51.100.0/24` and `show bgp ipv6 unicast 2001:db8:5100::/48`: best path via 10.0.0.2 / 2001:db8::2 with LP 200,
`Originator: 10.0.0.2, Cluster list: 10.0.0.1`; R3's own eBGP path is valid but not best. `traceroute 198.51.100.1 source Loopback0` from R3 goes R1 → R2.

**Task 5 — BFD.**

1. `show bfd neighbors` on the ISP lists only 203.0.113.6 (and the IPv6 sessions on Gi2). On R2 `show bgp ipv4 unicast neighbors 203.0.113.1 | include BFD` shows BFD is requested
   but there is no Up session. Compare `show running-config interface GigabitEthernet1` on the ISP with R2's Gi2.
2. Fix it, then `show bfd neighbors details` on R2: "Registered protocols: BGP", state Up.
3. Measure: start `ping 198.51.100.1 source Loopback0 repeat 100000 timeout 1` on R1, suspend the R2–ISP link and record (a) the BFD and `%BGP-5-NBR_RESET`/`ADJCHANGE` timestamps
   on R2 and (b) lost pings until traffic shifts to R3. Repeat after removing `neighbor 203.0.113.1 fall-over bfd` on R2: the session now waits for the hold timer (180 s by default).
   Restore the command and resume the link.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show bgp ipv4 unicast summary` / `show bgp ipv6 unicast summary` | R1 | Two iBGP peers per AF, prefixes received from both |
| `show bgp ipv6 unicast summary` | R3 | R1 (2001:db8::1) and ISP (2001:db8:ffff:a3::1) Established |
| `show bgp ipv4 unicast 0.0.0.0` | R1 | Next hop 10.0.0.2 (not 203.0.113.1), best, LP 200 |
| `show bgp ipv6 unicast neighbors 2001:db8::3 \| include Reflector` | R1 | `Route-Reflector Client` in the IPv6 AF |
| `show bgp ipv6 unicast 2001:db8:5100::/48` | R3 | Reflected best path via 2001:db8::2 plus its own eBGP path |
| `show bfd neighbors` | ISP | Sessions to R2 and R3 Up |
| `show bgp ipv4 unicast neighbors 203.0.113.1 \| include BFD` | R2 | BFD enabled and the session Up (wording varies by release) |
| `ping 2001:db8:5100::1 source Loopback0` | R3 | IPv6 Internet reachable via R2 |

## 10. Expected Output

Representative output after all fixes:

```text
R3# show bgp ipv6 unicast summary
BGP router identifier 10.0.0.3, local AS number 65001
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
2001:db8::1     4        65001      17      15        9    0    0 00:06:40        3
2001:db8:FFFF:A3::1
                4        64500      12      14        9    0    0 00:05:02        2
```

```text
R1# show bgp ipv4 unicast 0.0.0.0
BGP routing table entry for 0.0.0.0/0, version 21
Paths: (2 available, best #1, table default)
  64500, (Received from a RR-client)
    10.0.0.2 (metric 2) from 10.0.0.2 (10.0.0.2)
      Origin IGP, localpref 200, valid, internal, best
  64500, (Received from a RR-client)
    10.0.0.3 (metric 2) from 10.0.0.3 (10.0.0.3)
      Origin IGP, localpref 100, valid, internal
```

```text
R2# show bfd neighbors details | include NeighAddr|Up|Registered
NeighAddr                              LD/RD         RH/RS     State     Int
203.0.113.1                             1/2          Up        Up        Gi2
Registered protocols: BGP CEF
```

## 11. Troubleshooting Scenarios

Answer key (six faults):

| # | Device | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | ISP | R3–ISP IPv4 session not Established | `%TCP-6-BADAUTH No MD5 digest` on R3 | Password missing for neighbor 203.0.113.6 on the ISP | `neighbor 203.0.113.6 password CHANGE_ME_LAB_ONLY` on the ISP |
| 2 | R3 | R1–R3 IPv6 stuck in Active | TCP source is 2001:db8:ffff:13::2, not 2001:db8::3 | `neighbor 2001:db8::1 update-source Loopback0` missing | Add it |
| 3 | R3 | No IPv6 provider session on R3; policy lines rejected at paste | Neighbor absent from `show bgp ipv6 unicast summary` | `neighbor 2001:db8:ffff:a3::1 activate` missing in the IPv6 AF | Activate, then re-add `route-map ISP-IN6 in`, `prefix-list OUT6 out` and `fall-over bfd` |
| 4 | R2 | R1/R3 IPv4 paths via R2 inaccessible | Next hop 203.0.113.1 in R1's table | `neighbor 10.0.0.1 next-hop-self` missing (IPv4 AF) | Add it, soft-clear out |
| 5 | R1 | Clients do not learn each other's IPv6 paths | No `Route-Reflector Client` in the IPv6 neighbor output | `neighbor IBGP6 route-reflector-client` missing | Add it, soft-clear out |
| 6 | ISP | No BFD session R2–ISP; failover waits for the hold timer | `show bfd neighbors` on the ISP lacks 203.0.113.2 | `bfd interval` missing on the ISP's Gi1 | `bfd interval 300 min_rx 300 multiplier 3` |

**Extra scenario — hold timer versus BFD.**
*Break:* set `neighbor 203.0.113.1 timers 3 9` on R2 instead of using BFD. *Observe:* failover in up to 9 s, at the cost of a keepalive every 3 s per session. *Lesson:*
aggressive BGP timers load the control plane and still detect failures an order of magnitude slower than BFD.

## 12. Final Solution

The final configs restore the 03-02 design and add BFD on both provider links (interface interval on both ends, `fall-over bfd` on all four eBGP sessions).
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- Inventory sessions per AF before looking at routes; an AF that never activated a neighbor simply hides it.
- Idle/Active/Connect point to TCP or configuration (address, AS, update-source, MD5); Established-but-missing points to policy, next hop or reflection.
- TCP MD5 problems are logged by TCP (`BADAUTH`), on the side that receives the bad segment.
- Every per-neighbor BGP feature (activate, next-hop-self, route-reflector-client, policy, fall-over) is configured **per AF**.
- BFD gives BGP sub-second detection without shortening BGP timers; both ends need the interface interval.

> **ملاحظة:** حالة Active في BGP تعني أن TCP لم ينجح؛ ابحث في update-source والعنوان ورقم AS وكلمة مرور MD5، أما إذا كانت الجلسة Established والمسارات غير صالحة فابحث في Next-Hop والسياسات.

## 14. Cleanup and Reset

1. Resume suspended links and remove link conditioning; `undebug all`; remove any experimental BGP timers.
2. Remove BGP, BFD intervals, route maps, prefix lists and OSPFv3 as in lab 03-02 section 14.
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-03-bgp-rr-ipv6-bfd-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
