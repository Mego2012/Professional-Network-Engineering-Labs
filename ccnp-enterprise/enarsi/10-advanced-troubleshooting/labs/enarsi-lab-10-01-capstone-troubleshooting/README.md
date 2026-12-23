# Lab 10-01 — ENARSI Capstone: Ten Multi-Protocol Troubleshooting Tickets

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-10-01-capstone-troubleshooting` |
| Track / Module | CCNP ENARSI — [10 Advanced Troubleshooting](../../README.md) |
| Level | Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M with crypto support) |
| Requirements | 5 × IOSv with crypto (free option: CML-Free with IOL) |
| Exam mapping | ENARSI 300-410 v1.1 — 1.1, 1.3, 1.4, 1.9, 1.10, 1.11, 2.3, 3.2 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (integrated troubleshooting)

## 1. Objective

- Restore a broken enterprise network using only show/debug evidence, one ticket at a time.
- Practise isolating faults across OSPF, EIGRP, BGP, redistribution, DMVPN/IPsec and ACLs.
- Recognise dependency chains (underlay → IPsec → NHRP → EIGRP → redistribution → OSPF).
- Document every ticket with symptom, isolating command, evidence, root cause, fix and verification.

## 2. Scenario

You are the on-call engineer on Monday morning. Over the weekend a contractor
"cleaned up" the configurations of five routers. The service desk has logged ten
tickets. HQ users have no Internet access, the public web server in the DMZ is
unreachable from outside, branches cannot reach HQ servers, branch-to-branch
voice is poor, and the NOC cannot SSH to the edge router. Load
`configs/initial/` and close every ticket. The intended design is:

- OSPF area 0 between HQ-R1 and HQ-R2; HQ-R1 injects the BGP default route into OSPF.
- HQ-R1 peers with ISP (AS 64500), accepts only a default route, advertises only the DMZ 203.0.113.128/25, and NATs inside users.
- HQ-R2 is a DMVPN phase 3 hub (IPsec, tunnel key 100) running EIGRP 100 with stub spokes and a 10.0.0.0/8 summary; it mutually redistributes EIGRP and OSPF with tags 90/110.
- Only the NOC subnet 10.0.100.0/24 may SSH to HQ-R1.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HQ-R1 | Internet edge, OSPF, BGP, NAT | IOSv 15.9(3)M | 1 |
| HQ-R2 | DMVPN hub, OSPF ⇄ EIGRP | IOSv 15.9(3)M | 1 |
| ISP | AS 64500 and underlay for DMVPN | IOSv 15.9(3)M | 1 |
| BR1-R1, BR2-R1 | DMVPN spokes | IOSv 15.9(3)M | 2 |
| Test hosts (optional) | VPCS on HQ LAN, server LAN, branch LANs | VPCS | 4 |

## 4. Topology

```mermaid
flowchart TB
    ISP["ISP AS 64500<br/>Lo1 198.51.100.0/24"]
    HQR1["HQ-R1<br/>Lo0 10.0.0.1<br/>LAN 10.0.10.0/24<br/>DMZ 203.0.113.128/25"] -- "Gi0/0 203.0.113.0/30 Gi0/0<br/>eBGP, EDGE-IN" --- ISP
    HQR2["HQ-R2 hub<br/>Lo0 10.0.0.2<br/>Servers 10.0.100.0/24<br/>Tu0 172.16.0.1"] -- "Gi0/0 203.0.113.4/30 Gi0/1<br/>DMVPN-IN" --- ISP
    HQR1 -- "Gi0/1 10.255.12.0/30 Gi0/1<br/>OSPF area 0" --- HQR2
    BR1["BR1-R1<br/>Tu0 172.16.0.11<br/>LAN 10.1.10.0/24"] -- "Gi0/0 192.0.2.0/30 Gi0/2" --- ISP
    BR2["BR2-R1<br/>Tu0 172.16.0.12<br/>LAN 10.2.10.0/24"] -- "Gi0/0 192.0.2.4/30 Gi0/3" --- ISP
    HQR2 -. "DMVPN + IPsec, EIGRP 100" .- BR1
    HQR2 -. "DMVPN + IPsec, EIGRP 100" .- BR2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HQ-R1 | Lo0 | 10.0.0.1/32 | Router ID |
| HQ-R1 | Gi0/0 | 203.0.113.2/30 | To ISP, NAT outside, ACL EDGE-IN |
| HQ-R1 | Gi0/1 | 10.255.12.1/30 | To HQ-R2 |
| HQ-R1 | Gi0/2 | 10.0.10.1/24 | HQ users |
| HQ-R1 | Gi0/3 | 203.0.113.129/25 | DMZ |
| HQ-R2 | Lo0 | 10.0.0.2/32 | Router ID |
| HQ-R2 | Gi0/0 | 203.0.113.6/30 | DMVPN underlay, ACL DMVPN-IN |
| HQ-R2 | Gi0/1 | 10.255.12.2/30 | To HQ-R1 |
| HQ-R2 | Gi0/2 | 10.0.100.1/24 | Servers and NOC |
| HQ-R2 | Tunnel0 | 172.16.0.1/24 | DMVPN hub |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 / Gi0/3 | 203.0.113.1, 203.0.113.5, 192.0.2.1, 192.0.2.5 | Provider side |
| ISP | Lo1 | 198.51.100.1/24 | "Internet" |
| BR1-R1 | Gi0/0 / Gi0/1 / Tunnel0 / Lo0 | 192.0.2.2/30, 10.1.10.1/24, 172.16.0.11/24, 10.1.0.1/32 | Branch 1 |
| BR2-R1 | Gi0/0 / Gi0/1 / Tunnel0 / Lo0 | 192.0.2.6/30, 10.2.10.1/24, 172.16.0.12/24, 10.2.0.1/32 | Branch 2 |

## 6. VLAN Table

Not applicable — all LANs are single routed interfaces; the WAN overlay is DMVPN.

## 7. Configuration Files

| Device | Initial (10 faults) | Final |
|---|---|---|
| HQ-R1 | [initial/HQ-R1.cfg](configs/initial/HQ-R1.cfg) | [final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| HQ-R2 | [initial/HQ-R2.cfg](configs/initial/HQ-R2.cfg) | [final/HQ-R2.cfg](configs/final/HQ-R2.cfg) |
| ISP | [initial/ISP.cfg](configs/initial/ISP.cfg) | [final/ISP.cfg](configs/final/ISP.cfg) |
| BR1-R1 | [initial/BR1-R1.cfg](configs/initial/BR1-R1.cfg) | [final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR2-R1 | [initial/BR2-R1.cfg](configs/initial/BR2-R1.cfg) | [final/BR2-R1.cfg](configs/final/BR2-R1.cfg) |

ISP is fault-free (treat it as a device you cannot configure, but you may run show commands on it). Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

1. **Build** the topology, paste `configs/initial/`, wait three minutes for protocols to settle.
2. **Baseline**: on every router collect `show ip interface brief`, `show ip route summary`, `show ip protocols`, `show logging`. Save them — they are your "before" evidence.
3. **Triage**: list which tickets depend on which (section 11 dependency diagram) and work from the bottom of the dependency chain upward: IGP core, then Internet edge, then underlay/overlay, then redistribution, then management.
4. **Per ticket**: reproduce with a sourced ping/traceroute, isolate with the commands in the ticket table, change *one* thing, verify, record.
5. **Final regression**: run the full verification list in section 9 and compare with the baseline.
6. **Do not** diff `initial/` with `final/` until you have closed every ticket — use it only to check your work.

## 9. Verification

| # | Test | Expected after all fixes |
|---|---|---|
| V1 | `show ip ospf neighbor` (HQ-R1) | HQ-R2 FULL on Gi0/1 |
| V2 | `show ip route 0.0.0.0` (HQ-R2) | `O*E2` via 10.255.12.1 |
| V3 | `show ip bgp summary` (HQ-R1) | ISP Established, 1 prefix received |
| V4 | `show ip bgp neighbors 203.0.113.1 advertised-routes` (HQ-R1) | 203.0.113.128/25 |
| V5 | `show dmvpn` (HQ-R2) | BR1 and BR2 UP |
| V6 | `show crypto ipsec sa \| i encaps\|decaps` (HQ-R2) | Both counters increasing |
| V7 | `show ip eigrp neighbors` (HQ-R2) | Two neighbors on Tunnel0 |
| V8 | `show ip route 10.1.10.0` (HQ-R1) | `O E2` Tag 90 via 10.255.12.2 |
| V9 | `traceroute 10.2.10.1 source 10.1.10.1` twice (BR1-R1) | Second trace direct via 172.16.0.12 |
| V10 | `ping 198.51.100.1 source 10.0.10.1` (HQ-R1) | Success (NAT translation present) |
| V11 | SSH from 10.0.100.x to 10.0.0.1 | Login prompt |

## 10. Expected Output

```text
HQ-R1# show ip route 10.1.10.0
Routing entry for 10.1.10.0/24
  Known via "ospf 1", distance 110, metric 20
  Tag 90, type extern 2, forward metric 1
  Last update from 10.255.12.2 on GigabitEthernet0/1, 00:03:12 ago
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.0.0.2, 00:03:12 ago, via GigabitEthernet0/1
      Route metric is 20, traffic share count is 1
```

```text
HQ-R1# show ip bgp summary
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
203.0.113.1     4        64500      15      14        4    0    0 00:09:51        1
```

```text
HQ-R2# show dmvpn | begin #
 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 192.0.2.2           172.16.0.11    UP 00:06:40     D
     1 192.0.2.6           172.16.0.12    UP 00:05:58     D
```

```text
BR1-R1# show ip route eigrp | begin Gateway
      10.0.0.0/8 is variably subnetted, 5 subnets, 3 masks
D        10.0.0.0/8 [90/27008000] via 172.16.0.1, 00:05:01, Tunnel0
```

## 11. Troubleshooting Scenarios

### Dependency map

```mermaid
flowchart BT
    T1[T1 OSPF adjacency HQ-R1/HQ-R2] --> T2[T2 default route in OSPF]
    T3[T3 BGP session] --> T2
    T3 --> T4[T4 DMZ advertisement]
    T5[T5 ESP blocked] --> T6[T6 BR1 tunnel key]
    T5 --> T8[T8 BR2 EIGRP AS]
    T6 --> T7[T7 phase 3 shortcuts]
    T8 --> T7
    T1 --> T9[T9 branches missing in OSPF]
    T8 --> T9
    T10[T10 SSH to HQ-R1]
```

### Ticket summary

| Ticket | User report | Isolating command | Key evidence (initial config) | Root cause | Fix |
|---|---|---|---|---|---|
| T1 | "Servers cannot reach HQ users" | `show ip ospf neighbor` (HQ-R1) | `10.0.0.2  0  EXSTART/ -  00:00:37  10.255.12.2  Gi0/1`; `debug ip ospf adj` → `Nbr 10.0.0.2 has smaller interface MTU` | HQ-R2 Gi0/1 `ip mtu 1450` | HQ-R2: `interface Gi0/1`, `no ip mtu` |
| T2 | "HQ users and servers: no Internet" (after T1, T3) | `show ip route 0.0.0.0` (HQ-R2) | `% Network not in table`; HQ-R1 has `B* 0.0.0.0/0` | HQ-R1 lacks `default-information originate` | HQ-R1: `router ospf 1`, `default-information originate` |
| T3 | "Internet down for HQ" | `show ip bgp summary`, `show log` (HQ-R1) | `%BGP-3-NOTIFICATION: received from neighbor 203.0.113.1 active 2/2 (peer in wrong AS) 2 bytes FBF4` | Neighbor configured as AS 64501; ISP is 64500 | `no neighbor 203.0.113.1 remote-as 64501`, re-add with 64500 and its address-family settings |
| T4 | "Public web server unreachable from Internet" | `show ip bgp neighbors 203.0.113.1 advertised-routes` (HQ-R1) | Empty; `show ip bgp 203.0.113.0/24` → `% Network not in table` | `network 203.0.113.128 mask 255.255.255.0` does not match the connected /25 (and is not a valid network/mask pair) | `no network 203.0.113.128 mask 255.255.255.0`, `network 203.0.113.128 mask 255.255.255.128` |
| T5 | "All branches down" | `show crypto isakmp sa`, `show crypto ipsec sa` (HQ-R2) | ISAKMP `QM_IDLE`, but `#pkts decaps: 0`; `show access-lists DMVPN-IN` → `deny ip any any log (N matches)`; log `%SEC-6-IPACCESSLOGP: list DMVPN-IN denied 50 192.0.2.2 -> 203.0.113.6` | ESP (IP 50) not permitted inbound | Add `permit esp any host 203.0.113.6` before the deny |
| T6 | "Branch 1 still down" (after T5) | `show ip nhrp nhs detail` (BR1-R1), `show dmvpn` (HQ-R2) | BR1 NHS requests sent, no replies; hub lists only BR2; IPsec SA to BR1 up | BR1 `tunnel key 101` | BR1-R1: `tunnel key 100` |
| T7 | "Branch-to-branch calls choppy" | `traceroute 10.2.10.1 source 10.1.10.1` (BR1-R1, twice) | Always via 172.16.0.1; `show ip nhrp traffic` on hub → `0 Traffic Indication` | Hub lacks `ip nhrp redirect` | HQ-R2: `interface Tunnel0`, `ip nhrp redirect` |
| T8 | "Branch 2 has tunnel but no routes" | `show ip eigrp neighbors` (HQ-R2), `show ip protocols` (BR2-R1) | Hub sees only BR1; BR2 runs `EIGRP-IPv4 Protocol for AS(101)` | EIGRP AS mismatch | BR2-R1: `no router eigrp 101`, recreate `router eigrp 100` with same statements |
| T9 | "HQ users cannot reach any branch; branches reach servers" | `show ip route 10.1.10.0` (HQ-R1), `show ip ospf database external` | No E2 for branch /24s; HQ-R2 log `%OSPF-4-... Only classful networks will be redistributed` | `redistribute eigrp 100` without `subnets` | HQ-R2: `redistribute eigrp 100 subnets route-map EIGRP-TO-OSPF` |
| T10 | "NOC cannot SSH to HQ-R1" | `show access-lists VTY-MGMT` (HQ-R1) | `permit 10.0.10.0, wildcard bits 0.0.0.255`, `deny any log (5 matches)`; log `%SEC-6-IPACCESSLOGNP: list VTY-MGMT denied 10.0.100.20` | VTY ACL permits the user LAN instead of the NOC subnet | Replace with `permit 10.0.100.0 0.0.0.255` |

### Walk-through of each ticket

**T1 — OSPF MTU mismatch.** HQ-R2 sends DBD packets advertising MTU 1450, HQ-R1
1500. HQ-R2 rejects HQ-R1's larger DBDs, so the neighbor oscillates between EXSTART
and EXCHANGE and no LSAs are exchanged. Everything that depends on OSPF —
default route, redistribution into OSPF, server reachability — fails. Fix the MTU,
not `ip ospf mtu-ignore`.

**T2 — Default route not originated.** Once T1 and T3 are fixed, HQ-R1 has a BGP
default (`B* 0.0.0.0/0 [20/0] via 203.0.113.1`) but OSPF never advertises it
because `default-information originate` is missing. HQ users on HQ-R1's own LAN
can browse after T3, which misleads many students — test from the server LAN as well.

**T3 — Wrong remote AS.** The NOTIFICATION code 2/2 is "Bad Peer AS"; the 2-byte
data `FBF4` is 64500 in hexadecimal — the AS the peer actually announced. Always
decode the NOTIFICATION before touching anything else.

**T4 — Network statement mask.** `network` must match a RIB entry exactly. The /25 is
connected; a /24 does not exist, so nothing is originated. (Optional: a /24 with a
Null0 static would be wrong here anyway because ISP's prefix filter accepts only the /25.)

**T5 — ESP filtered.** UDP 500 is permitted, so IKE completes and `show crypto isakmp sa`
looks healthy — the trap. Encrypted GRE travels in ESP (protocol 50), which falls
into the final `deny ip any any log`. The ACL hit counters and the log are the
evidence. Note that NAT-T (UDP 4500) would hide this fault if a NAT device were
in the path.

**T6 — Tunnel key mismatch.** After T5, BR2 comes up but BR1 does not. IPsec SAs
form (keys do not affect IKE), yet NHRP registrations from BR1 are discarded by the
hub's GRE decapsulation because the key differs. Compare `show interfaces tunnel0 | i key`.

**T7 — Missing NHRP redirect.** Everything is reachable, so this ticket is easy to
close incorrectly. Phase 3 needs the hub to send redirects; spokes already have
`ip nhrp shortcut`. After the fix, the second traceroute is one hop and
`show ip route nhrp` on BR1-R1 lists `H 10.2.10.0/24`.

**T8 — EIGRP AS mismatch.** BR2's tunnel is up (`show dmvpn`), so the fault is above
NHRP. No log message appears because hellos for another AS are silently ignored;
`show ip protocols` on both ends is the fastest proof.

**T9 — `subnets` missing.** Branch prefixes are /24 subnets of 10.0.0.0/8; without
`subnets` IOS 15 redistributes only classful networks, and the hub's own 10.0.0.0/8
summary is denied by the route map, so nothing reaches OSPF. Branches can still
reach HQ because the hub advertises them the 10.0.0.0/8 summary — an asymmetric
symptom that points to redistribution in one direction only.

**T10 — VTY ACL.** The access-class is applied correctly but lists the wrong
subnet. `deny any log` gives you both a counter and a syslog line with the
rejected source — always end management ACLs with an explicit logged deny.

## 12. Final Solution

After the ten fixes: OSPF HQ-R1 ⇄ HQ-R2 is FULL with HQ-R1 originating the BGP
default; eBGP to AS 64500 is Established, receiving only the default and
advertising 203.0.113.128/25; DMVPN phase 3 with IPsec carries EIGRP 100 to both
stub spokes with a 10.0.0.0/8 summary and on-demand shortcuts; HQ-R2 redistributes
EIGRP ⇄ OSPF with `subnets`, seed metric and tags 90/110; the underlay ACL permits
IKE, NAT-T and ESP; and SSH to HQ-R1 is restricted to 10.0.100.0/24. Final configs:
[HQ-R1](configs/final/HQ-R1.cfg) · [HQ-R2](configs/final/HQ-R2.cfg) · [ISP](configs/final/ISP.cfg) ·
[BR1-R1](configs/final/BR1-R1.cfg) · [BR2-R1](configs/final/BR2-R1.cfg).

## 13. Lessons Learned

- Map dependencies first: one underlay fault (T5) can produce half the ticket queue.
- Healthy-looking indicators can lie: ISAKMP `QM_IDLE` with zero decaps, DMVPN `UP` with no EIGRP neighbor.
- Read error codes precisely (BGP NOTIFICATION 2/2 and its data field).
- Test from more than one source subnet; T2 and T9 are invisible from some vantage points.
- Silent mismatches (EIGRP AS, tunnel key) require side-by-side comparison of both ends.
- End every security ACL with a logged deny — counters and logs turn guesses into evidence.
- Close a ticket only after re-running the user's original test and a regression check.

> **ملاحظة:** ابدأ دائماً بالأعطال في أسفل سلسلة الاعتماد (الشبكة الأساسية وIGP)؛ إصلاحها يزيل كثيراً من الأعراض في الطبقات الأعلى.

## 14. Cleanup and Reset

To repeat the capstone, re-paste `configs/initial/` on all five routers (each file is a complete
configuration, so start from `write erase` + `reload` to make sure no fix from the previous attempt survives).
Clear dynamic state as well: `clear crypto session`, `clear ip nhrp`, `clear ip bgp *`, `clear ip ospf process`.
Keep your ticket notes (symptom, evidence, root cause, fix) — they are the deliverable of this lab. When finished,
stop, wipe and delete the CML lab or delete the GNS3/EVE-NG project.
