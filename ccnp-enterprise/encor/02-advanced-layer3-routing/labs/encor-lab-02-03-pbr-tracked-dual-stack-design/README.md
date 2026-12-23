# Lab 02-03 — Tracked Dual-Stack PBR Design with Ordered Next Hops and Probe Steering

**Scope:** Exam — ENCOR 350-401 v1.2 (3.2.d policy-based routing, 4.4 IP SLA); ENARSI 300-410 v1.1 1.6 and 4.5.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-03-pbr-tracked-dual-stack-design` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V 17.x autonomous mode (CML reference image or your own licence; CML-Free uses IOL-XE), Linux host (free). 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.d, 4.4; ENARSI 300-410 v1.1 — 1.6, 4.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Design a PBR policy with an exemption (`deny` clause), an ordered list of tracked next hops and a final fallback to the RIB.
- Build IP SLA probes that test the **path** behind a next hop, and use `ip local policy` so a probe cannot "cheat" by following the RIB.
- Apply the same intent to IPv6 with `ipv6 policy route-map` and `set ipv6 next-hop`.
- Prove failover behaviour for three failure types (DIA link down, failure beyond the DIA router, both paths down).
- Repair a faulty variant of the policy (clause order, missing local policy, wrong track ID, IPv6 policy on the wrong interface).

## 2. Scenario

The branch from Lab 02-02 is now dual-stack and the business has three rules:

1. Staff Internet traffic (IPv4 and IPv6) must use the DIA link (R3) while it really reaches the Internet, then the MPLS WAN (R2), then whatever the routing table says.
2. A SaaS partner (203.0.113.0/24) whitelists only the HQ egress address, so traffic to it must never use DIA.
3. A failure **beyond** R3 (the R3–R4 upstream) must trigger failover, not only a failure of the R1–R3 cable.

The DIA provider (R3) is not part of the enterprise OSPF domain; it uses static routes.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Branch edge, PBR, IP SLA | Catalyst 8000V 17.9+ (autonomous) | 1 |
| R2 | MPLS WAN transit (OSPF) | Catalyst 8000V 17.9+ | 1 |
| R3 | DIA provider edge (static routes) | Catalyst 8000V 17.9+ | 1 |
| R4 | HQ + simulated Internet + SaaS prefix | Catalyst 8000V 17.9+ | 1 |
| PC1 | Staff host, dual-stack | Alpine or Ubuntu Linux | 1 |

Cat8000v interfaces are `GigabitEthernet1`–`4`. Each Cat8000v needs about 4 GB RAM; with IOL-XE (CML-Free) rename the interfaces as `tools/cml_lab.py` does.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11<br/>2001:db8:1:10::11"] -- "Gi1 10.1.10.0/24<br/>2001:db8:1:10::/64" --- R1["R1<br/>Lo0 10.0.0.1"]
    R1 -- "Gi2 — Gi1<br/>10.255.1.0/30<br/>2001:db8:ffff:1::/64 (MPLS, OSPF)" --- R2["R2"]
    R1 -- "Gi3 — Gi1<br/>10.255.2.0/30<br/>2001:db8:ffff:2::/64 (DIA, no OSPF)" --- R3["R3"]
    R2 -- "Gi2 — Gi1<br/>10.255.3.0/30<br/>2001:db8:ffff:3::/64" --- R4["R4<br/>Lo100 10.0.100.1/24<br/>Lo200 198.51.100.1/24, 2001:db8:198:1::1/64<br/>Lo203 203.0.113.10/32"]
    R3 -- "Gi2 — Gi2<br/>10.255.4.0/30<br/>2001:db8:ffff:4::/64 (static)" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi1 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | Staff LAN, PBR ingress |
| R1 | Gi2 | 10.255.1.1/30 | 2001:db8:ffff:1::1/64 | MPLS to R2 |
| R1 | Gi3 | 10.255.2.1/30 | 2001:db8:ffff:2::1/64 | DIA to R3 |
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | Router ID |
| R2 | Gi1 / Gi2 / Lo0 | 10.255.1.2/30, 10.255.3.1/30, 10.0.0.2/32 | 2001:db8:ffff:1::2, 2001:db8:ffff:3::1, 2001:db8::2 | |
| R3 | Gi1 / Gi2 / Lo0 | 10.255.2.2/30, 10.255.4.1/30, 10.0.0.3/32 | 2001:db8:ffff:2::2, 2001:db8:ffff:4::1 | |
| R4 | Gi1 / Gi2 / Lo0 | 10.255.3.2/30, 10.255.4.2/30, 10.0.0.4/32 | 2001:db8:ffff:3::2, 2001:db8:ffff:4::2, 2001:db8::4 | |
| R4 | Lo100 / Lo200 / Lo203 | 10.0.100.1/24, 198.51.100.1/24, 203.0.113.10/32 | 2001:db8:198:1::1/64 (Lo200) | HQ, Internet, SaaS |
| PC1 | eth0 | 10.1.10.11/24, gw 10.1.10.1 | 2001:db8:1:10::11/64, gw 2001:db8:1:10::1 | Staff |

## 6. VLAN Table

Not applicable — all segments are routed interfaces without 802.1Q tagging.

## 7. Configuration Files

| Device | Faulty variant (Task 8) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | — | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | — | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | — | [configs/final/R4.cfg](configs/final/R4.cfg) |

PC1 (Linux): `ip addr add 10.1.10.11/24 dev eth0`, `ip route add default via 10.1.10.1`, `ip -6 addr add 2001:db8:1:10::11/64 dev eth0`, `ip -6 route add default via 2001:db8:1:10::1`.

## 8. Implementation Steps

**Task 1 — Underlay**

Configure addressing, OSPFv2 and OSPFv3 on R1, R2 and R4 exactly as in the final configs. R1 Gi3 and R4 Gi2 are passive
(advertised, not transit). On R3 add only the static routes (`ip route 198.51.100.0 255.255.255.0 GigabitEthernet2 10.255.4.2`,
the branch LAN back to R1 and the IPv6 equivalents). Verify on R1: `show ip route 198.51.100.0` → OSPF via 10.255.1.2 only.

**Task 2 — Write the design before the CLI**

Fill in this decision table and keep it next to the console:

| Traffic | Clause | Action | When all set next hops fail |
|---|---|---|---|
| Staff → 203.0.113.0/24 (SaaS) | `deny 5` | Route normally (OSPF → MPLS) | n/a |
| Staff → non-10/8 (Internet) | `permit 10` | Next hop 10.255.2.2 if track 10 up, else 10.255.1.2 if track 20 up | RIB |
| Staff → 10/8 (HQ) | none matches | Route normally | n/a |
| R1 DIA probe (10.255.2.1 → 198.51.100.1) | local `permit 10` | Next hop 10.255.2.2 | RIB (probe will then fail, see Task 3) |

**Task 3 — IP SLA that tests the path, not the cable (R1)**

```text
ip sla 10
 icmp-echo 198.51.100.1 source-ip 10.255.2.1
 frequency 5
ip sla schedule 10 life forever start-time now
ip sla 20
 icmp-echo 10.0.0.4 source-interface GigabitEthernet2
 frequency 5
ip sla schedule 20 life forever start-time now
track 10 ip sla 10 reachability
 delay down 15 up 30
track 20 ip sla 20 reachability
 delay down 15 up 30
```

Now run `show ip route 198.51.100.1`: the RIB sends the probe via **R2**. Without further work, probe 10 would test the MPLS path
and stay up while the DIA path is broken. Steer it:

```text
ip access-list extended ACL-SLA-DIA-PROBE
 permit icmp host 10.255.2.1 host 198.51.100.1
route-map PBR-LOCAL-SLA permit 10
 match ip address ACL-SLA-DIA-PROBE
 set ip next-hop 10.255.2.2
ip local policy route-map PBR-LOCAL-SLA
```

The replies return via OSPF (R4 → R2 → R1) because 10.255.2.0/30 is advertised — asymmetric, but the probe only needs a reply.
The `delay up 30` stops a flapping DIA path from pulling traffic back too early.

**Task 4 — IPv4 policy (R1)**

```text
ip access-list extended ACL-SAAS-VIA-HQ
 permit ip 10.1.10.0 0.0.0.255 203.0.113.0 0.0.0.255
ip access-list extended ACL-STAFF-INTERNET
 deny   ip any 10.0.0.0 0.255.255.255
 permit ip 10.1.10.0 0.0.0.255 any
route-map PBR-STAFF deny 5
 match ip address ACL-SAAS-VIA-HQ
route-map PBR-STAFF permit 10
 match ip address ACL-STAFF-INTERNET
 set ip next-hop verify-availability 10.255.2.2 10 track 10
 set ip next-hop verify-availability 10.255.1.2 20 track 20
interface GigabitEthernet1
 ip policy route-map PBR-STAFF
```

The numbers 10 and 20 after each next hop are the **order** of preference; the first next hop whose track is up is used.

**Task 5 — IPv6 policy (R1)**

```text
ipv6 access-list ACL6-STAFF-INTERNET
 permit ipv6 2001:DB8:1:10::/64 2001:DB8:198:1::/64
route-map PBR6-STAFF permit 10
 match ipv6 address ACL6-STAFF-INTERNET
 set ipv6 next-hop 2001:DB8:FFFF:2::2
interface GigabitEthernet1
 ipv6 policy route-map PBR6-STAFF
```

IPv6 PBR uses its own ACL and `ipv6 policy`; the IPv4 policy never touches IPv6 packets. This IPv6 next hop is not tracked —
record that as a known design gap (fix it in the Lessons Learned discussion).

**Task 6 — Prove the steady state**

From PC1: `traceroute -n -I 198.51.100.1` (hop 2 = 10.255.2.2), `traceroute -n -I 203.0.113.10` (hop 2 = 10.255.1.2, exempted),
`traceroute -n -I 10.0.100.1` (hop 2 = 10.255.1.2), `traceroute -6 -n -I 2001:db8:198:1::1` (hop 2 = 2001:db8:ffff:2::2).

**Task 7 — Failure matrix**

Run each test, record `show track brief`, the PC1 traceroute to 198.51.100.1 and the time to fail over/back. Restore after each.

| # | Failure | Expected track 10 / 20 | Expected IPv4 path for staff Internet |
|---|---|---|---|
| 1 | R3 Gi1 `shutdown` (DIA cable) | Down / Up | via R2 (second next hop) |
| 2 | R3 Gi2 `shutdown` (beyond R3) | Down / Up | via R2 — only because the probe is steered by the local policy |
| 3 | R3 Gi2 and R2 Gi2 `shutdown` | Down / Down | RIB (no route to the Internet: traffic is dropped, as designed) |
| 4 | Restore all | Up after 30 s / Up | via R3 again |

For test 2, temporarily remove `ip local policy route-map PBR-LOCAL-SLA` and repeat: track 10 stays **Up** (the probe follows the RIB via R2) and staff Internet traffic is black-holed at R3. Restore the local policy.

**Task 8 — Repair the faulty variant**

Replace R1's configuration with [configs/initial/R1.cfg](configs/initial/R1.cfg) (`write erase`, reload, paste). Using only `show` and `debug` commands, find and fix four faults so that Tasks 6 and 7 pass again. The answer key is in section 11.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip policy` | R1 | Gi1 → PBR-STAFF, local → PBR-LOCAL-SLA |
| `show ipv6 policy` | R1 | Gi1 → PBR6-STAFF |
| `show route-map PBR-STAFF` | R1 | Clause order (deny 5, permit 10), tracked next hops with `[up]/[down]`, match counters |
| `show track brief` | R1 | Track 10 and 20 state and the time of the last change |
| `show ip sla statistics 10` | R1 | Return code OK, success/failure counts |
| `show ip route 198.51.100.1` | R1 | RIB path is MPLS — PBR, not routing, sends staff traffic to DIA |
| PC1 `traceroute -n -I 198.51.100.1` / `-6 ... 2001:db8:198:1::1` | PC1 | Hop 2 is R3 in steady state |
| PC1 `traceroute -n -I 203.0.113.10` | PC1 | Hop 2 is R2 (deny exemption) |
| `debug ip policy` (with an ACL filter in production) | R1 | Which clause matched and which next hop was chosen |

## 10. Expected Output

Representative output:

```text
R1# show route-map PBR-STAFF
route-map PBR-STAFF, deny, sequence 5
  Match clauses:
    ip address (access-lists): ACL-SAAS-VIA-HQ
  Set clauses:
  Policy routing matches: 6 packets, 360 bytes
route-map PBR-STAFF, permit, sequence 10
  Match clauses:
    ip address (access-lists): ACL-STAFF-INTERNET
  Set clauses:
    ip next-hop verify-availability 10.255.2.2 10 track 10  [up]
    ip next-hop verify-availability 10.255.1.2 20 track 20  [up]
  Policy routing matches: 48 packets, 3024 bytes
```

```text
R1# show track brief
Track Type        Instance                   Parameter        State Last Change
10    ip sla      10                         reachability     Up    00:12:41
20    ip sla      20                         reachability     Up    00:12:44
```

```text
R1# show ip sla statistics 10      <- failure test 2, local policy present
IPSLAs Latest Operation Statistics
IPSLA operation id: 10
        Latest RTT: NoConnection/Busy/Timeout
Latest operation return code: Timeout
Number of successes: 152
Number of failures: 4
```

```text
PC1$ traceroute -n -I 198.51.100.1     <- failure test 2
 1  10.1.10.1  1.1 ms
 2  10.255.1.2  2.0 ms
 3  10.255.3.2  2.9 ms
```

## 11. Troubleshooting Scenarios

Faults in [configs/initial/R1.cfg](configs/initial/R1.cfg) (Task 8 answer key):

**Fault 1 — Exemption clause after the catch-all**

- *Symptom:* staff traffic to 203.0.113.10 goes via R3 (hop 2 = 10.255.2.2) and would be rejected by the partner.
- *Diagnose:* `show route-map PBR-STAFF` lists `permit 10` before `deny 15`; ACL-STAFF-INTERNET also matches 203.0.113.0/24, so clause 10 wins.
- *Fix:* `no route-map PBR-STAFF deny 15`, recreate it as `deny 5`. Clauses are evaluated in sequence order; exemptions go first.

**Fault 2 — Local policy missing**

- *Symptom:* failure test 2 (R3 Gi2 down) leaves track 10 Up; staff Internet traffic is black-holed at R3.
- *Diagnose:* `show ip policy` has no `local` line; `traceroute 198.51.100.1 source 10.255.2.1` from R1 goes via R2.
- *Fix:* `ip local policy route-map PBR-LOCAL-SLA`.

**Fault 3 — Next hop bound to a non-existent track**

- *Symptom:* staff Internet always uses R2 even when everything is healthy.
- *Diagnose:* `show route-map PBR-STAFF` shows `10.255.2.2 10 track 11 [down]`; `show track 11` → `Track 11 does not exist`.
- *Fix:* replace the set line with `set ip next-hop verify-availability 10.255.2.2 10 track 10`.

**Fault 4 — IPv6 policy on the egress interface**

- *Symptom:* IPv6 Internet traffic uses R2; IPv4 is correct.
- *Diagnose:* `show ipv6 policy` lists GigabitEthernet3. Like IPv4 PBR, IPv6 PBR acts on packets received on the interface.
- *Fix:* remove it from Gi3 and apply `ipv6 policy route-map PBR6-STAFF` on Gi1.

## 12. Final Solution

R1 applies PBR-STAFF on Gi1: SaaS traffic is exempted with `deny 5`; Internet-bound staff traffic uses R3 while IP SLA 10 (steered
out the DIA link by PBR-LOCAL-SLA) succeeds, then R2 while IP SLA 20 succeeds, then the RIB. PBR6-STAFF sends IPv6 Internet traffic to R3.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- PBR clause order matters exactly like ACL line order; put exemptions (`deny` clauses) first.
- `verify-availability` with sequence numbers gives an ordered failover list without touching the routing protocol.
- A probe is only as good as its path: probe a target **beyond** the next hop and pin the probe to that path with `ip local policy`.
- A reference to a non-existent track object counts as down — an easy way to silently disable a next hop.
- IPv6 needs its own ACL, route-map and `ipv6 policy`; to track an IPv6 next hop, use an IPv6 IP SLA (`icmp-echo` to an IPv6 target) and `set ipv6 next-hop verify-availability` where the release supports it, or remove the policy with EEM.
- PBR changes the forward path only; R4 returns traffic via MPLS, so stateful devices on the DIA path would see half of each flow. Real DIA designs add NAT on the DIA interface (see Lab 02-04).

> **ملاحظة:** مِسبار الـ IP SLA يتبع جدول التوجيه مثل أي حزمة يولّدها الراوتر؛ إذا لم توجّهه عبر الرابط الذي تريد قياسه بـ `ip local policy` فقد يقيس مساراً آخر ويبقى "Up" بينما الرابط الفعلي معطّل.

## 14. Cleanup and Reset

1. On R1 remove the policy objects in this order: `no ip policy route-map PBR-STAFF` and `no ipv6 policy route-map PBR6-STAFF` (Gi1), `no ip local policy route-map PBR-LOCAL-SLA`, the three route-maps, the ACLs, `no track 10`, `no track 20`, `no ip sla 10`, `no ip sla 20`.
2. `no shutdown` every interface shut during the failure matrix (R3 Gi1/Gi2, R2 Gi2).
3. Full reset: `write erase` and `reload` without saving on R1–R4; flush PC1 with `ip addr flush dev eth0`.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-03-pbr-tracked-dual-stack-design --replace`. CML: Stop → Wipe → Delete the lab.
