# Lab 02-06 — Time and NAT Fault Hunt: NTP Authentication and Reachability, NAT Order of Operations, PTP Incident

**Scope:** Exam — ENCOR 350-401 v1.2 (3.3.a interpret NTP and PTP configurations, 3.3.b configure NAT/PAT).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-06-time-and-nat-fault-hunt` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) (IP services theory: Key Concepts → Time synchronization, NAT and PAT) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free). PTP incident uses representative outputs — no emulator implements PTP. 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.3.a, 3.3.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Diagnose NTP failures layer by layer: reachability of the source address, access groups, authentication, then selection.
- Separate a real time problem from a display problem (time zone) by reading `show clock detail` and `show ntp status`.
- Diagnose NAT failures with `show ip nat statistics`, `show ip nat translations`, ACL counters and `debug ip nat`, using the NAT order of operations.
- Write a root-cause analysis of a PTP incident (domain mismatch, grandmaster election) from configuration and `show ptp` outputs.

## 2. Scenario

A managed-service provider handed over the Internet edge built in Labs 02-04 and 02-05. Tickets on day one:

1. "Logs on R2 are five hours off and the SIEM cannot correlate them." — Security
2. "R1 and R2 say *Clock is unsynchronized*." — NOC
3. "Users on the 10.1.10.0/24 LAN have no Internet; the router itself can ping the Internet." — Help desk
4. "The customer portal 203.0.113.30 does not answer from outside." — Web team
5. "When two of us test at once, the second one fails." — Help desk, after ticket 3 was fixed

A sixth ticket comes from the media team: studio audio endpoints lost PTP lock after a change window (representative outputs, no lab devices).

Target design (the final configs): ISP stratum 2 → R1 (key 1, accepts time only from 203.0.113.1, serves 10/8) → R2 (key 2, sourced from Loopback0);
users PAT to the 203.0.113.17–18 pool, SRV1 static NAT to 203.0.113.30 with HTTPS and ping allowed inbound.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ISP | Upstream, authenticated NTP (`ntp master 2` lab substitute), route to 203.0.113.16/28 | IOSv 15.9(3)M | 1 |
| R1 | Edge: NAT, inbound ACL, NTP | IOSv 15.9(3)M | 1 |
| R2 | Inside router, NTP client | IOSv 15.9(3)M | 1 |
| PC1, SRV1 | User and server | VPCS | 2 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11"] -- "Gi0/0 10.1.10.0/24" --- R2["R2<br/>Lo0 10.0.0.2"]
    SRV1["SRV1<br/>10.0.100.10<br/>static NAT 203.0.113.30"] -- "Gi0/2 10.0.100.0/24" --- R2
    R2 -- "Gi0/1 — Gi0/0<br/>10.255.1.0/30 (inside)" --- R1["R1<br/>Lo0 10.0.0.1<br/>ACL-OUTSIDE-IN on Gi0/1"]
    R1 -- "Gi0/1 — Gi0/0<br/>203.0.113.0/29 (outside)" --- ISP["ISP<br/>Lo0 198.51.100.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ISP | Gi0/0 / Lo0 | 203.0.113.1/29, 198.51.100.1/24 | |
| R1 | Gi0/1 / Gi0/0 / Lo0 | 203.0.113.2/29, 10.255.1.1/30, 10.0.0.1/32 | Outside / inside / NTP server |
| R1 | POOL-USERS | 203.0.113.17–203.0.113.18 (overload) | User PAT pool |
| R1 | Static NAT | 203.0.113.30 ↔ 10.0.100.10 | SRV1 |
| R2 | Gi0/1 / Gi0/0 / Gi0/2 / Lo0 | 10.255.1.2/30, 10.1.10.1/24, 10.0.100.1/24, 10.0.0.2/32 | |
| PC1 | eth0 | 10.1.10.11/24, gw 10.1.10.1 | |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) (no faults) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| PTP incident | [Lab 02-05 PTP pack, section D](../encor-lab-02-05-ntp-auth-ptp-and-nat-services/ptp/ptp-representative-outputs.txt) | Section 11, ticket 6 |

## 8. Implementation Steps

**Task 1 — Load the start state and collect evidence**

Load the `configs/initial` files, wait five minutes (NTP needs several polls), and before changing anything capture on R1 and R2:

```text
show clock detail
show ntp status
show ntp associations detail
show ip ospf neighbor
show ip route 10.0.0.2
show ip nat statistics
show ip nat translations
show access-lists
```

**Task 2 — Ticket 2, R1 side (NTP from the ISP)**

1. Reachability: `ping 203.0.113.1` from R1 succeeds, so UDP 123 can flow; confirm the inbound ACL line `permit udp host 203.0.113.1 eq ntp …` has hits.
2. Access control: `show access-lists 10` — the only entry is 203.0.113.6. `ntp access-group peer 10` therefore refuses time from the real server. Fix the entry.
3. Authentication: `show ntp associations detail` still shows `unauthenticated` for 203.0.113.1. Compare `show running-config | include ntp`: key 1 is defined and used on the server line, but `ntp trusted-key` lists only key 2. Fix: `ntp trusted-key 1 - 2`.
4. Confirm `sys.peer` and `Clock is synchronized, stratum 3`.

**Task 3 — Ticket 2, R2 side (NTP from R1)**

`show ntp associations` on R2 shows 10.0.0.1 with reach 0. R2 sources NTP from Loopback0; `ping 10.0.0.1 source Loopback0` fails because R1 has no route to 10.0.0.2
(`show ip route 10.0.0.2` on R1 → only the default route, towards the ISP). Add `network 10.0.0.2 0.0.0.0 area 0` to R2's OSPF and re-test. Expect stratum 4.

**Task 4 — Ticket 1 (time zone)**

With R2 synchronised, compare `show clock detail` on R1 and R2: both say `Time source is NTP` but R2 shows EST. NTP carries UTC; the five-hour difference is the
display time zone used by `service timestamps … localtime`. Decide with the team standard (UTC) and set `clock timezone UTC 0 0` on R2. Explain in the ticket why
`show ntp status` was never wrong.

**Task 5 — Ticket 3 (users have no Internet)**

1. From PC1 `ping 198.51.100.1` fails. `show ip nat statistics` → hits do not increase; `show ip nat translations` has no 10.1.10.11 entry.
2. `show access-lists ACL-NAT-USERS` → `permit 10.1.10.0, wildcard bits 0.0.0.0`: only the network address matches. Fix the wildcard to 0.0.0.255.
3. Retest and read the new translation line.

**Task 6 — Ticket 4 (portal unreachable from outside)**

1. From ISP `ping 203.0.113.30` fails. `show ip nat translations` contains the static entry, so NAT is configured.
2. `show access-lists ACL-OUTSIDE-IN` → the `deny ip any any log` line has hits and `show logging` shows `%SEC-6-IPACCESSLOGP … 198.51.100.1 -> 203.0.113.30`; the server lines permit **10.0.100.10**.
3. Order of operations: on the outside interface the inbound ACL is checked **before** outside-to-inside translation, so it must permit the inside global 203.0.113.30. Fix both lines.

**Task 7 — Ticket 5 (second user fails)**

From PC1 start a continuous ping to 198.51.100.1 and at the same time on R2 `ping 198.51.100.1 source GigabitEthernet0/0 repeat 20`. The second fails.
`show ip nat statistics` → pool POOL-USERS `total addresses 1, allocated 1 (100%), misses N`. The mapping has no `overload`. Fix: remove the mapping
(`clear ip nat translation *` first), widen the pool to .17–.18 and re-add the mapping with `overload`.

**Task 8 — Ticket 6 (PTP incident, written RCA)**

Read section D of the [Lab 02-05 PTP pack](../encor-lab-02-05-ntp-auth-ptp-and-nat-services/ptp/ptp-representative-outputs.txt) together with sections A–C.
Additional fact: during the change window DIST1 Te1/1/2 (to ACC1) was shut for maintenance, so ACC1's endpoints depend on DIST2. Write an RCA that meets every criterion in section 11, ticket 6.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ntp status` | R1, R2 | Synchronized, stratum 3 and 4 |
| `show ntp associations detail` | R1 | 203.0.113.1 `authenticated, our_master, sane, valid` |
| `show clock detail` | R2 | Time source NTP, time zone UTC |
| `show access-lists 10` | R1 | Hits on `permit 203.0.113.1` |
| `show ip nat statistics` | R1 | Pool total 2, overload, misses no longer increasing |
| `show ip nat translations` | R1 | Pool PAT entries for 10.1.10.11 and 10.1.10.1 at the same time; static 203.0.113.30 |
| ISP `ping 203.0.113.30` | ISP | Inbound to the static NAT through the outside ACL |
| `show access-lists ACL-OUTSIDE-IN` | R1 | Hits on the 203.0.113.30 lines, no new hits on the final deny for this test |
| RCA document | — | Meets every criterion of ticket 6 |

## 10. Expected Output

Representative output:

```text
R1# show ntp associations detail | include 203.0.113.1      <- before Task 2
203.0.113.1 configured, ipv4, insane, invalid, unsynced, stratum 16
```

```text
R2# show clock detail                                          <- before Task 4
10:42:17.913 EST Tue Dec 22 2026
Time source is NTP
```

```text
R1# show ip nat statistics | include pool|total|misses          <- before Task 7
 pool POOL-USERS: id 1, netmask 255.255.255.240
        start 203.0.113.17 end 203.0.113.17
        type generic, total addresses 1, allocated 1 (100%), misses 9
```

```text
R1# show access-lists ACL-OUTSIDE-IN                           <- after all fixes
Extended IP access list ACL-OUTSIDE-IN
    10 permit udp host 203.0.113.1 eq ntp host 203.0.113.2 eq ntp (31 matches)
    20 permit tcp any any established
    30 permit icmp any any echo-reply (42 matches)
    40 permit icmp any any unreachable
    50 permit icmp any any time-exceeded
    60 permit icmp any host 203.0.113.30 echo (5 matches)
    70 permit tcp any host 203.0.113.30 eq 443
    80 deny ip any any log (11 matches)
```

## 11. Troubleshooting Scenarios

Answer key for the seven device faults and the PTP RCA:

| Ticket | Device | Root cause | Evidence | Fix |
|---|---|---|---|---|
| 2 | R1 | NTP access group ACL 10 permits 203.0.113.6, not the server | `show access-lists 10` no hits | `access-list 10 permit 203.0.113.1` |
| 2 | R1 | Key 1 not trusted | `unauthenticated` in association detail | `ntp trusted-key 1 - 2` |
| 2 | R2 | NTP source Loopback0 not advertised; R1 cannot reply | reach 0; R1 `show ip route 10.0.0.2` → default only | OSPF `network 10.0.0.2 0.0.0.0 area 0` |
| 1 | R2 | Display time zone EST, standard is UTC | `show clock detail` vs `show ntp status` | `clock timezone UTC 0 0` |
| 3 | R1 | NAT ACL wildcard 0.0.0.0 | ACL no hits, no translations | wildcard 0.0.0.255 |
| 4 | R1 | Inbound ACL permits inside local 10.0.100.10 | deny-log hits for 203.0.113.30 | permit inside global 203.0.113.30 |
| 5 | R1 | One-address pool without overload | pool 100% allocated, misses increasing | pool .17–.18 with `overload` |

**Ticket 6 — PTP RCA acceptance criteria**

| # | The RCA must state | Evidence in section D |
|---|---|---|
| 1 | DIST2 was moved to PTP domain 1 during the change | `ptp domain 1` in the running config |
| 2 | Clocks only exchange PTP within one domain, so DIST2 ignores the domain 0 announces from DIST1 and GM-B | Te1/1/1 and Te1/1/3 in LISTENING |
| 3 | With no better clock in domain 1, DIST2 elected itself grandmaster | GM identity …A1:20:02 is DIST2's own clock identity, not GM-A |
| 4 | ACC1's endpoints are in domain 0 and now receive time only via DIST2 (DIST1 Te1/1/2 shut), whose messages are in domain 1 — so they unlock | DIST2 Te1/1/2 MASTER in domain 1 |
| 5 | Fix: `ptp domain 0` on DIST2, re-enable DIST1 Te1/1/2, and add a change check comparing `show ptp clock` domain on every switch | — |

**Extra scenario — `clear ip nat translation *` during the hunt**

- *Break it:* while PC1 has a long `ping -t`-style stream running, run `clear ip nat translation *` on R1.
- *Symptoms:* a short burst of lost replies, then recovery with a new port; the static 203.0.113.30 entry survives.
- *Lesson:* only dynamic entries are cleared; in production clear specific entries (`clear ip nat translation inside …`) to avoid dropping every session.

## 12. Final Solution

R1 trusts key 1 and accepts time only from 203.0.113.1, serves 10.0.0.0/8 with key 2; R2 sources NTP from an advertised Loopback0 and displays UTC.
Users are translated by PAT to the 203.0.113.17–18 pool; SRV1 is published as 203.0.113.30 and the outside ACL permits that inside global address.
PTP: DIST2 returns to domain 0.
Configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- Troubleshoot NTP bottom-up: can the **source address** reach the server and back, does an access group allow it, does authentication pass, and only then why a peer is or is not selected.
- `ntp authenticate` with an untrusted key fails silently except for `unauthenticated` / `insane` in `show ntp associations detail`.
- Time zone and summer time are display settings; NTP always works in UTC.
- On the outside interface, inbound ACLs see inside global addresses (before translation); on the inside interface, inbound ACLs see inside local addresses.
- Pool exhaustion shows up as misses in `show ip nat statistics`, not as an error message to the user.
- PTP domains are hard boundaries: a single switch in the wrong domain silently becomes its own grandmaster.

> **ملاحظة:** الـ ACL الداخل على واجهة outside يُفحص قبل الترجمة، لذلك يجب أن يسمح بالعنوان العام inside global وليس بالعنوان الداخلي للخادم.

## 14. Cleanup and Reset

1. To repeat the hunt: `write erase`, reload without saving and paste the `configs/initial` files again.
2. To remove the lab services from R1: `no ip access-group ACL-OUTSIDE-IN in` on Gi0/1, remove the NAT mappings, pool and ACLs, `clear ip nat translation *`, then remove the NTP commands and access lists 10 and 20; on R2 remove the NTP commands.
3. Full reset: `write erase` and `reload` without saving on ISP, R1 and R2; `clear ip` on PC1 and SRV1.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-06-time-and-nat-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
