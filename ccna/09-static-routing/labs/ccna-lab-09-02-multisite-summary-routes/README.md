# Lab 09-02 — Multi-Site Static Routing with Summary, Default and Discard Routes (IPv4/IPv6)

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-09-02-multisite-summary-routes` |
| Track / Module | CCNA — [09 Static Routing](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 1.6, 3.1, 3.2, 3.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Design a static routing plan for a hub-and-spoke company (HQ + two branches + Internet) that scales by **site**, not by subnet.
- Calculate and configure summary routes (one /16 per branch at the hub, one /14 company aggregate at the provider) and the IPv6 equivalents (/48 per site, /46 aggregate).
- Use default routes at the spokes and the hub, and explain why the combination needs **Null0 discard routes** to prevent routing loops.
- Verify with routing-table lookups (`show ip route <address>`), traceroute and longest-prefix-match reasoning.

## 2. Scenario

The company from Lab 09-01 has grown to three sites. Each site owns one block from
the addressing standard: HQ `10.0.0.0/16` / `2001:db8::/48`, Branch 1
`10.1.0.0/16` / `2001:db8:1::/48`, Branch 2 `10.2.0.0/16` / `2001:db8:2::/48`.
Branches add new LAN subnets every few months, and the network team does not want
to touch the HQ router each time. The provider will only accept one route for the
whole company. Management has not approved a routing protocol yet, so the design
must be static — but it must not loop when someone pings an address that is not in use.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| HQ-R1 | Hub router, Internet edge | Cisco IOSv 15.9 | ISR 4331 + NIM-2GE (4 ports) or Router-PT | 1 |
| BR1-R1, BR2-R1 | Branch routers | Cisco IOSv 15.9 | ISR 4331 | 2 |
| ISP | Simulated provider | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC1 | HQ host | VPCS / Alpine (CML) | PC-PT | 1 |

Licensing and images: IOSv is a CML reference-platform image (CML Personal /
Enterprise); GNS3 and EVE-NG need a legally obtained image. With
`tools/cml_lab.py --profile free` the routers become IOL-XE and the lab fits the
5-node CML-Free limit. VPCS is free; Packet Tracer 8.x is free with a Networking
Academy account. Branch LANs are simulated with loopback interfaces so no extra
hosts are needed.

> **Packet Tracer mapping:** ISR 4331 interfaces are `Gi0/0/0`–`Gi0/0/2`; HQ-R1
> needs a fourth port (NIM-2GE-CU-SFP gives `Gi0/1/0`–`Gi0/1/1`). Packet Tracer
> accepts IPv6 addresses on loopbacks and `Null0` static routes.

## 4. Topology

```mermaid
flowchart TB
    PC1["PC1<br/>10.0.10.11"] -- "Gi0/0<br/>10.0.10.0/24<br/>2001:db8:0:10::/64" --- HQ["HQ-R1<br/>Lo0 10.0.0.1<br/>2001:db8::1"]
    HQ -- "Gi0/3 .2 — Gi0/0 .1<br/>203.0.113.0/30<br/>2001:db8:ffff:9::/64" --- ISP["ISP<br/>Lo0 198.51.100.1"]
    HQ -- "Gi0/1 .1 — Gi0/0 .2<br/>10.255.1.0/30<br/>2001:db8:ffff:1::/64" --- BR1["BR1-R1<br/>Lo0 10.1.0.1<br/>Lo10 10.1.10.1/24<br/>Lo20 10.1.20.1/24"]
    HQ -- "Gi0/2 .1 — Gi0/0 .2<br/>10.255.2.0/30<br/>2001:db8:ffff:2::/64" --- BR2["BR2-R1<br/>Lo0 10.2.0.1<br/>Lo10 10.2.10.1/24<br/>Lo20 10.2.20.1/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 global | Link-local | Description |
|---|---|---|---|---|---|
| HQ-R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | — | Router ID |
| HQ-R1 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | fe80::1 | HQ LAN |
| HQ-R1 | Gi0/1 | 10.255.1.1/30 | 2001:db8:ffff:1::1/64 | fe80::1 | To BR1-R1 |
| HQ-R1 | Gi0/2 | 10.255.2.1/30 | 2001:db8:ffff:2::1/64 | fe80::1 | To BR2-R1 |
| HQ-R1 | Gi0/3 | 203.0.113.2/30 | 2001:db8:ffff:9::2/64 | auto | To ISP |
| BR1-R1 | Lo0 / Lo10 / Lo20 | 10.1.0.1/32 / 10.1.10.1/24 / 10.1.20.1/24 | 2001:db8:1::1/128 / 2001:db8:1:10::1/64 / 2001:db8:1:20::1/64 | — | Router ID, simulated LANs |
| BR1-R1 | Gi0/0 | 10.255.1.2/30 | 2001:db8:ffff:1::2/64 | fe80::2 | To HQ |
| BR2-R1 | Lo0 / Lo10 / Lo20 | 10.2.0.1/32 / 10.2.10.1/24 / 10.2.20.1/24 | 2001:db8:2::1/128 / 2001:db8:2:10::1/64 / 2001:db8:2:20::1/64 | — | Router ID, simulated LANs |
| BR2-R1 | Gi0/0 | 10.255.2.2/30 | 2001:db8:ffff:2::2/64 | fe80::2 | To HQ |
| ISP | Lo0 | 198.51.100.1/32 | 2001:db8:ffff:ffff::1/128 | — | Internet test server |
| ISP | Gi0/0 | 203.0.113.1/30 | 2001:db8:ffff:9::1/64 | auto | Provider edge |
| PC1 | eth0 | 10.0.10.11/24 gw 10.0.10.1 | SLAAC | auto | HQ host |

### Static route plan

| Router | Destination | Next hop | Why |
|---|---|---|---|
| BR1-R1 / BR2-R1 | 0.0.0.0/0, ::/0 | HQ (10.255.x.1 / Gi0/0 fe80::1) | Stub site: everything non-local goes to HQ |
| BR1-R1 / BR2-R1 | own site 10.x.0.0/16, 2001:db8:x::/48 | Null0 | Discard unused addresses of the site instead of bouncing them back to HQ |
| HQ-R1 | 10.1.0.0/16, 2001:db8:1::/48 | BR1-R1 | One summary per site — new branch subnets need no HQ change |
| HQ-R1 | 10.2.0.0/16, 2001:db8:2::/48 | BR2-R1 | Same for Branch 2 |
| HQ-R1 | 0.0.0.0/0, ::/0 | ISP | Internet |
| HQ-R1 | 10.0.0.0/14, 2001:db8::/46 | Null0 | Company aggregate: unused company addresses never leak to the ISP default |
| ISP | 10.0.0.0/14, 2001:db8::/46 | HQ-R1 | One aggregate for sites 0–3 (lab simplification: real providers do not route RFC 1918 space) |

**Summary arithmetic.** Sites 0, 1 and 2 use 10.0–10.2 in the second octet:
`00000000`, `00000001`, `00000010`. They share the first 6 bits of that octet,
so the smallest single summary is `10.0.0.0/14` (8 + 6 bits), which also covers
the future site 3 (10.3.0.0/16). For IPv6 the site field is the third hextet
(`0`, `1`, `2`); a /46 covers `2001:db8:0::` to `2001:db8:3::`.

## 6. VLAN Table

Not applicable — every segment is a routed interface; branch LANs are simulated
with loopbacks (Lo10 = VLAN 10 USERS, Lo20 = VLAN 20 VOICE in the addressing standard).

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR2-R1 | [configs/final/BR2-R1.cfg](configs/final/BR2-R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Start from factory defaults and configure addressing yourself; use the final
configs to check your work. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing.** Configure all interfaces from section 5, including
`ipv6 unicast-routing` on every router and fixed link-local addresses on the WAN links.
Verify each link with a ping to the neighbour (IPv4 and IPv6).

**Task 2 — Branch default routes.**

```text
BR1-R1(config)# ip route 0.0.0.0 0.0.0.0 10.255.1.1 name DEFAULT-TO-HQ
BR1-R1(config)# ipv6 route ::/0 GigabitEthernet0/0 fe80::1
```

A link-local next hop is only unique on its link, so IOS requires the exit
interface with it.

**Task 3 — Hub summaries and Internet default.**

```text
HQ-R1(config)# ip route 10.1.0.0 255.255.0.0 10.255.1.2 name BR1-SITE-SUMMARY
HQ-R1(config)# ip route 10.2.0.0 255.255.0.0 10.255.2.2 name BR2-SITE-SUMMARY
HQ-R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1 name INTERNET
HQ-R1(config)# ipv6 route 2001:db8:1::/48 GigabitEthernet0/1 fe80::2
HQ-R1(config)# ipv6 route 2001:db8:2::/48 GigabitEthernet0/2 fe80::2
HQ-R1(config)# ipv6 route ::/0 2001:db8:ffff:9::1
```

**Task 4 — Provider aggregate.**

```text
ISP(config)# ip route 10.0.0.0 255.252.0.0 203.0.113.2 name CUSTOMER-AGGREGATE
ISP(config)# ipv6 route 2001:db8::/46 2001:db8:ffff:9::2
```

**Task 5 — Prove the loop, then fix it with discard routes.** Before adding any
Null0 route, run `traceroute 10.1.99.5` from PC1 (an unused Branch 1 address).
The packet goes HQ-R1 → BR1-R1 (summary) → back to HQ-R1 (BR1's default) → … until
the TTL expires. Then add:

```text
BR1-R1(config)# ip route 10.1.0.0 255.255.0.0 Null0 name SITE1-DISCARD
BR1-R1(config)# ipv6 route 2001:db8:1::/48 Null0
BR2-R1(config)# ip route 10.2.0.0 255.255.0.0 Null0 name SITE2-DISCARD
BR2-R1(config)# ipv6 route 2001:db8:2::/48 Null0
HQ-R1(config)# ip route 10.0.0.0 255.252.0.0 Null0 name COMPANY-DISCARD
HQ-R1(config)# ipv6 route 2001:db8::/46 Null0
```

The connected /24s on BR1-R1 are longer matches than the /16 discard route, so
real subnets still work; only unused addresses hit Null0. On HQ-R1 the /16
summaries are longer than the /14 discard route, and the /14 is longer than the
default route — so unused company addresses are dropped at HQ instead of being
sent to the ISP (which would send them straight back).

**Task 6 — Add a subnet without touching HQ.** On BR2-R1 add `interface Loopback30`
with `10.2.30.1/24`. Ping it from PC1 — it works with no change on HQ-R1.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route static` | HQ-R1 | Two /16 summaries, the default and the /14 Null0 route |
| `show ip route 10.1.20.5` | HQ-R1 | Matched by `10.1.0.0/16` via 10.255.1.2 (longest match) |
| `show ip route 10.3.0.5` | HQ-R1 | Matched by `10.0.0.0/14` → Null0, *not* by the default route |
| `show ip route 10.1.99.5` | BR1-R1 | Matched by `10.1.0.0/16` → Null0 |
| `show ipv6 route static` | all | IPv6 equivalents; link-local next hops listed with their interface |
| `traceroute 10.2.10.1 source Loopback10` | BR1-R1 | Branch-to-branch path BR1 → HQ → BR2 (two hops) |
| `ping 198.51.100.1 source Loopback20` | BR1-R1 | Branch reaches the Internet via two default routes |
| `ping 10.2.30.1` (after Task 6) | PC1 | New branch subnet reachable without changing HQ |

## 10. Expected Output

Representative output:

```text
HQ-R1# show ip route | begin Gateway
Gateway of last resort is 203.0.113.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 203.0.113.1
      10.0.0.0/8 is variably subnetted, 10 subnets, 5 masks
S        10.0.0.0/14 is directly connected, Null0
C        10.0.0.1/32 is directly connected, Loopback0
C        10.0.10.0/24 is directly connected, GigabitEthernet0/0
L        10.0.10.1/32 is directly connected, GigabitEthernet0/0
S        10.1.0.0/16 [1/0] via 10.255.1.2
S        10.2.0.0/16 [1/0] via 10.255.2.2
C        10.255.1.0/30 is directly connected, GigabitEthernet0/1
L        10.255.1.1/32 is directly connected, GigabitEthernet0/1
C        10.255.2.0/30 is directly connected, GigabitEthernet0/2
L        10.255.2.1/32 is directly connected, GigabitEthernet0/2
      203.0.113.0/24 is variably subnetted, 2 subnets, 2 masks
C        203.0.113.0/30 is directly connected, GigabitEthernet0/3
L        203.0.113.2/32 is directly connected, GigabitEthernet0/3
```

```text
HQ-R1# show ip route 10.3.0.5
Routing entry for 10.0.0.0/14
  Known via "static", distance 1, metric 0 (connected)
  Routing Descriptor Blocks:
  * directly connected, via Null0
      Route metric is 0, traffic share count is 1
```

Loop before Task 5 (representative — the hops alternate until the TTL runs out):

```text
PC1> trace 10.1.99.5
trace to 10.1.99.5, 8 hops max, press Ctrl+C to stop
 1   10.0.10.1     1.2 ms
 2   10.255.1.2    2.4 ms
 3   10.255.1.1    3.1 ms
 4   10.255.1.2    4.0 ms
 5   10.255.1.1    4.8 ms
```

## 11. Troubleshooting Scenarios

**Fault A — Discard route removed (routing loop)**

- *Break it:* BR2-R1 `no ip route 10.2.0.0 255.255.0.0 Null0`.
- *Symptoms:* traffic to unused Branch 2 addresses bounces between HQ-R1 and BR2-R1; traceroute shows alternating hops; WAN utilisation rises during scans of the address space.
- *Diagnose:* BR2-R1 `show ip route 10.2.99.5` → matched only by the default route (`0.0.0.0/0`) pointing back to HQ.
- *Root cause:* a summary towards a router whose own default points back is a loop for every address the summary covers but the router does not have.
- *Fix:* restore the Null0 discard route.

**Fault B — Wrong summary mask on the provider**

- *Break it:* ISP `no ip route 10.0.0.0 255.252.0.0 203.0.113.2` and `ip route 10.0.0.0 255.255.0.0 203.0.113.2`.
- *Symptoms:* PC1 reaches 198.51.100.1, but `ping 198.51.100.1 source Loopback10` from BR1-R1 fails.
- *Diagnose:* ISP `show ip route 10.1.10.1` → `% Subnet not in table`; compare the mask with the summary arithmetic in section 5.
- *Root cause:* a /16 covers only site 0. Replies to the branches have no route at the provider.
- *Fix:* use the /14 aggregate.

**Fault C — Link-local next hop without an exit interface**

- *Break it:* on BR1-R1 try `no ipv6 route ::/0 GigabitEthernet0/0 fe80::1` and `ipv6 route ::/0 fe80::1`.
- *Symptoms:* IOS rejects the command (an error saying an interface must be specified for a link-local next hop); IPv6 traffic from the branch fails because no default route exists.
- *Diagnose:* `show ipv6 route static` — no `::/0`.
- *Fix:* `ipv6 route ::/0 GigabitEthernet0/0 fe80::1` (or use the neighbour's global address `2001:db8:ffff:1::1`).

**Fault D — Summary pointing at the wrong branch**

- *Break it:* HQ-R1 `no ip route 10.2.0.0 255.255.0.0 10.255.2.2`, `ip route 10.2.0.0 255.255.0.0 10.255.1.2`.
- *Symptoms:* Branch 2 unreachable from HQ; the packets reach BR1-R1, which does not drop them (10.2.x does not match its 10.1.0.0/16 discard route) but sends them back to HQ via its default route, so they loop until the TTL expires.
- *Diagnose:* `traceroute 10.2.10.1` from PC1 shows 10.255.1.2 / 10.255.1.1 alternating; `show ip route 10.2.10.1` on HQ-R1 shows the wrong next hop.
- *Fix:* correct the next hop. Note that HQ's /14 discard route did not help, because the more specific (wrong) /16 is preferred.

## 12. Final Solution

Branches use a default route to HQ plus a Null0 discard route for their own site
block; HQ uses one /16 (/48) summary per branch, a default to the ISP and a Null0
route for the company aggregate; the ISP holds one /14 (/46) aggregate back to HQ.
Configs: [HQ-R1.cfg](configs/final/HQ-R1.cfg) · [BR1-R1.cfg](configs/final/BR1-R1.cfg) ·
[BR2-R1.cfg](configs/final/BR2-R1.cfg) · [ISP.cfg](configs/final/ISP.cfg).

## 13. Lessons Learned

- Address by site so that one summary covers each site; the routing table then grows with the number of sites, not subnets.
- Summary routes and default routes together create loops for unused addresses — pair every summary you point *at* a router with a Null0 discard route *on* that router.
- Longest prefix match is what makes discard routes safe: real subnets are always more specific than the summary.
- IPv6 static routes follow the same design; a link-local next hop always needs its exit interface.
- Static summaries do not react to failures inside a site. When the design needs redundancy or frequent change, move to OSPF ([Module 10](../../../10-ospf/README.md)).

> **ملاحظة:** عند استخدام Summary route نحو راوتر يملك Default route عائداً، أضف على ذلك الراوتر مساراً إلى Null0 للـ Summary نفسه لمنع الحلقات (Routing loops).

## 14. Cleanup and Reset

1. Remove Loopback30 from BR2-R1 if you created it in Task 6 (`no interface Loopback30`).
2. To keep the routers but remove the design: `no ip route ...` / `no ipv6 route ...` for every static route listed in section 5 (`show running-config | include route` lists them).
3. Full reset: on each router `write erase` and `reload` without saving; `clear ip` and `clear ipv6` on PC1.
4. GNS3: stop the nodes and delete the project, or rebuild a clean copy with
   `python3 tools/gns3_lab.py build ccna/09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes --replace --configs none`.
   CML: Stop → Wipe → Delete the lab.
