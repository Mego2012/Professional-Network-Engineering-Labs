# Lab 09-01 — IPv4 and IPv6 Static, Default, Host and Floating Static Routes

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-09-01-static-floating-routes` |
| Track / Module | CCNA — [09 Static Routing](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 3.1, 3.2, 3.3 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure IPv4 and IPv6 static network routes, default routes and host routes using recursive, fully specified and link-local next hops.
- Build a primary/backup WAN design with floating static routes (AD 10) in both directions.
- Read every field of the routing table and predict which route forwards a given destination (longest prefix match, then AD).
- Trigger and verify failover and failback, and observe the limitation of static routes when the far end fails.

## 2. Scenario

Branch 1 (site 1) connects to HQ (site 0) over a primary fibre circuit and a
cheaper backup circuit. HQ provides Internet access through its provider. The
company does not yet run a routing protocol, so you must implement the design
with static routes: all traffic uses the primary link; if it fails, traffic must
move to the backup automatically and return when the primary is restored —
for IPv4 and IPv6.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Branch router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | HQ router (4 interfaces) | Cisco IOSv 15.9 | ISR 4331 + NIM-2GE or Router-PT | 1 |
| ISP | Simulated provider | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC1, PC2 | Hosts | VPCS | PC-PT | 2 |

> **Packet Tracer mapping:** ISR 4331 interfaces are `Gi0/0/0`–`Gi0/0/2`. R2 needs
> four ports: add an NIM-2GE-CU-SFP module (`Gi0/1/0`, `Gi0/1/1`) or use a
> Router-PT. Packet Tracer links go down on both ends when one side is shut, which
> differs from most emulators (see Fault B).

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11<br/>SLAAC"] -- "Gi0/0<br/>10.1.10.0/24<br/>2001:db8:1:10::/64" --- R1["R1 (Branch)<br/>Lo0 10.1.0.1<br/>2001:db8::1"]
    R1 -- "PRIMARY Gi0/1 .1 — Gi0/1 .2<br/>10.255.1.0/30<br/>2001:db8:ffff:1::/64" --- R2["R2 (HQ)<br/>Lo0 10.0.0.2<br/>2001:db8::2"]
    R1 -. "BACKUP Gi0/2 .1 — Gi0/2 .2<br/>10.255.2.0/30<br/>2001:db8:ffff:2::/64<br/>floating AD 10" .- R2
    R2 -- "Gi0/0<br/>10.0.10.0/24<br/>2001:db8:0:10::/64" --- PC2["PC2<br/>10.0.10.12<br/>SLAAC"]
    R2 -- "Gi0/3 .2 — Gi0/0 .1<br/>203.0.113.0/30<br/>2001:db8:ffff:9::/64" --- ISP["ISP<br/>Lo0 198.51.100.1<br/>2001:db8:ffff:ffff::1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 global | Link-local | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | fe80::1 | Branch LAN |
| R1 | Gi0/1 | 10.255.1.1/30 | 2001:db8:ffff:1::1/64 | fe80::1 | Primary WAN |
| R1 | Gi0/2 | 10.255.2.1/30 | 2001:db8:ffff:2::1/64 | fe80::1 | Backup WAN |
| R1 | Lo0 | 10.1.0.1/32 | 2001:db8::1/128 | — | Loopback |
| R2 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | fe80::1 | HQ LAN |
| R2 | Gi0/1 | 10.255.1.2/30 | 2001:db8:ffff:1::2/64 | fe80::2 | Primary WAN |
| R2 | Gi0/2 | 10.255.2.2/30 | 2001:db8:ffff:2::2/64 | fe80::2 | Backup WAN |
| R2 | Gi0/3 | 203.0.113.2/30 | 2001:db8:ffff:9::2/64 | auto | Internet |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | — | Loopback |
| ISP | Gi0/0 | 203.0.113.1/30 | 2001:db8:ffff:9::1/64 | auto | Provider edge |
| ISP | Lo0 | 198.51.100.1/32 | 2001:db8:ffff:ffff::1/128 | — | Internet test server |
| PC1 | eth0 | 10.1.10.11/24 gw 10.1.10.1 | SLAAC | auto | Branch host |
| PC2 | eth0 | 10.0.10.12/24 gw 10.0.10.1 | SLAAC | auto | HQ host |

### Static route plan

| Router | Destination | Type | Primary next hop (AD 1) | Backup next hop (AD 10) |
|---|---|---|---|---|
| R1 | 0.0.0.0/0 | Default | 10.255.1.2 | 10.255.2.2 |
| R1 | 10.0.0.0/16 | Network (HQ site) | 10.255.1.2 | 10.255.2.2 |
| R1 | 10.0.0.2/32 | Host, fully specified | Gi0/1 10.255.1.2 | — (falls back to /16 or default) |
| R1 | ::/0, 2001:db8::/48 | Default, network | Gi0/1 fe80::2 | Gi0/2 fe80::2 |
| R1 | 2001:db8::2/128 | Host | Gi0/1 fe80::2 | — |
| R2 | 0.0.0.0/0, ::/0 | Default | 203.0.113.1, 2001:db8:ffff:9::1 | — |
| R2 | 10.1.0.0/16 | Network (branch site) | 10.255.1.1 | 10.255.2.1 |
| R2 | 2001:db8:1::/48, 2001:db8::1/128 | Network, host | Gi0/1 fe80::1 | Gi0/2 fe80::1 |
| ISP | 10.0.0.0/8, 2001:db8::/47 | Customer aggregates | 203.0.113.2, 2001:db8:ffff:9::2 | — |

## 6. VLAN Table

Not applicable — this is a routed lab; every segment is a routed router
interface with hosts connected directly.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Start from routers with only interfaces addressed (Task 1). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing.** Configure all interfaces from Section 5, plus
`ipv6 unicast-routing` on every router. Verify each directly connected ping
(`ping 10.255.2.2`, `ping ipv6 fe80::2` → output interface `Gi0/2`).

**Task 2 — R2 default route to the provider and ISP return routes.**

```text
R2(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1
R2(config)# ipv6 route ::/0 2001:db8:ffff:9::1
ISP(config)# ip route 10.0.0.0 255.0.0.0 203.0.113.2
ISP(config)# ipv6 route 2001:db8::/47 2001:db8:ffff:9::2
```

`2001:db8::/47` covers both site prefixes 2001:db8:0::/48 and 2001:db8:1::/48.

**Task 3 — Primary routes on R1 and R2.**

```text
R1(config)# ip route 0.0.0.0 0.0.0.0 10.255.1.2
R1(config)# ip route 10.0.0.0 255.255.0.0 10.255.1.2
R1(config)# ip route 10.0.0.2 255.255.255.255 GigabitEthernet0/1 10.255.1.2
R1(config)# ipv6 route ::/0 GigabitEthernet0/1 fe80::2
R1(config)# ipv6 route 2001:db8::/48 GigabitEthernet0/1 fe80::2
R1(config)# ipv6 route 2001:db8::2/128 GigabitEthernet0/1 fe80::2
R2(config)# ip route 10.1.0.0 255.255.0.0 10.255.1.1
R2(config)# ipv6 route 2001:db8:1::/48 GigabitEthernet0/1 fe80::1
R2(config)# ipv6 route 2001:db8::1/128 GigabitEthernet0/1 fe80::1
```

Strictly, R1's 10.0.0.0/16 is redundant with its default route — it is kept so
that HQ traffic still has an explicit path if the default is later pointed
elsewhere (for example a local Internet breakout).

**Task 4 — Floating routes (AD 10) on the backup link.**

```text
R1(config)# ip route 0.0.0.0 0.0.0.0 10.255.2.2 10
R1(config)# ip route 10.0.0.0 255.255.0.0 10.255.2.2 10
R1(config)# ipv6 route ::/0 GigabitEthernet0/2 fe80::2 10
R1(config)# ipv6 route 2001:db8::/48 GigabitEthernet0/2 fe80::2 10
R2(config)# ip route 10.1.0.0 255.255.0.0 10.255.2.1 10
R2(config)# ipv6 route 2001:db8:1::/48 GigabitEthernet0/2 fe80::1 10
R2(config)# ipv6 route 2001:db8::1/128 GigabitEthernet0/2 fe80::1 10
```

Floating routes must be configured on **both** routers — the return path must fail over too.

**Task 5 — Hosts.** `ip 10.1.10.11/24 10.1.10.1` and `ip auto` on PC1; same pattern on PC2.

**Task 6 — Failover test.** Run a continuous ping from PC1 to 198.51.100.1, then
on **both** R1 and R2 `interface Gi0/1` → `shutdown` (in most emulators shutting
one side does not bring the far side down — see Fault B). Observe the routing
tables and the traceroute, then `no shutdown` both sides for failback.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route static` | R1 | Only AD-1 routes via 10.255.1.2 / Gi0/1 are installed; AD-10 routes are absent |
| `show running-config \| include ip route` | R1 | Floating routes are configured even though not installed |
| `show ip route 10.0.0.2` | R1 | Host route /32 chosen over 10.0.0.0/16 and 0.0.0.0/0 (longest match) |
| `show ip route 10.0.10.12` | R1 | Matches 10.0.0.0/16 via 10.255.1.2 |
| `show ip route 198.51.100.1` | R1 | Only the default matches: "Gateway of last resort is 10.255.1.2" |
| `show ipv6 route static` | R1 | `S ::/0 [1/0] via FE80::2, GigabitEthernet0/1` etc. |
| PC1 `trace 198.51.100.1` | PC1 | Hops 10.1.10.1 → 10.255.1.2 → 203.0.113.1 |
| After failover: `show ip route static` | R1, R2 | `[10/0]` routes via the backup link are installed |
| After failover: PC1 `trace 198.51.100.1` | PC1 | Second hop is now 10.255.2.2 |
| `ping 10.0.0.2 source Loopback0` / `ping 2001:db8::2 source Loopback0` | R1 | Loopback-to-loopback reachability in both stacks |

## 10. Expected Output

Representative output — normal operation:

```text
R1# show ip route static | begin Gateway
Gateway of last resort is 10.255.1.2 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 10.255.1.2
      10.0.0.0/8 is variably subnetted, 9 subnets, 4 masks
S        10.0.0.0/16 [1/0] via 10.255.1.2
S        10.0.0.2/32 [1/0] via 10.255.1.2, GigabitEthernet0/1
```

After shutting Gi0/1 on both routers:

```text
R1# show ip route static | begin Gateway
Gateway of last resort is 10.255.2.2 to network 0.0.0.0

S*    0.0.0.0/0 [10/0] via 10.255.2.2
      10.0.0.0/8 is variably subnetted, 6 subnets, 4 masks
S        10.0.0.0/16 [10/0] via 10.255.2.2
```

```text
R1# show ipv6 route static
IPv6 Routing Table - default - 9 entries
S   ::/0 [10/0]
     via FE80::2, GigabitEthernet0/2
S   2001:DB8::/48 [10/0]
     via FE80::2, GigabitEthernet0/2
```

```text
PC1> trace 198.51.100.1
trace to 198.51.100.1, 8 hops max, press Ctrl+C to stop
 1   10.1.10.1     0.977 ms  0.801 ms  0.790 ms
 2   10.255.2.2    1.802 ms  1.633 ms  1.610 ms
 3   *198.51.100.1  2.744 ms (ICMP type:3, code:3, Destination port unreachable)
```

The host route 10.0.0.2/32 disappeared with Gi0/1 (it is fully specified), so
traffic to R2's loopback now matches the floating 10.0.0.0/16.

## 11. Troubleshooting Scenarios

**Fault A — Floating route with the wrong AD**

- *Break it:* on R1 `no ip route 0.0.0.0 0.0.0.0 10.255.2.2 10` then `ip route 0.0.0.0 0.0.0.0 10.255.2.2` (AD 1).
- *Symptoms:* two equal default routes appear; traffic is load-shared across primary and backup (per-destination CEF), so some Internet flows use the expensive backup link.
- *Diagnose:* `show ip route 0.0.0.0` lists two next hops with `[1/0]`.
- *Root cause:* a static route without an explicit AD has AD 1 — it is not floating.
- *Fix:* re-add the backup route with AD 10.

**Fault B — Far-end failure that static routes cannot detect**

- *Break it:* shut **only** R2 Gi0/1 (emulators: R1 Gi0/1 stays up/up).
- *Symptoms:* PC1 → Internet fails. R1 still has its primary routes (Gi0/1 is up and 10.255.1.2 is still "resolvable" through the connected /30), so it keeps sending into a dead link; R2 has failed over correctly. Traceroute from PC1 stops after hop 1.
- *Diagnose:* R1 `show ip interface brief` (Gi0/1 up/up) vs `ping 10.255.1.2` (fails); `show ip route static` still `[1/0]`.
- *Root cause:* a static route is withdrawn only when its own interface goes down or its next hop becomes unresolvable.
- *Fix (lab):* shut both ends. *Fix (production):* IP SLA tracking (`ip route 0.0.0.0 0.0.0.0 10.255.1.2 track 1`) or a routing protocol such as OSPF (Module 10). Packet Tracer behaves like physical cabling here (both ends go down).

**Fault C — Missing return floating route**

- *Break it:* on R2 `no ip route 10.1.0.0 255.255.0.0 10.255.2.1 10`, then fail the primary on both ends.
- *Symptoms:* R1 sends traffic over the backup, but replies have no route back on R2 (the primary route was withdrawn and no backup exists); PC1 pings time out. The ISP side sees requests, R2 drops replies.
- *Diagnose:* R2 `show ip route 10.1.10.11` → "% Subnet not in table".
- *Fix:* restore the floating route on R2 — failover must be designed in both directions.

**Fault D — IPv6 link-local next hop without interface**

- *Break it:* try `ipv6 route ::/0 fe80::2 10` on R1.
- *Symptoms:* `% Interface has to be specified for a link-local nexthop`.
- *Fix:* `ipv6 route ::/0 GigabitEthernet0/2 fe80::2 10`.

## 12. Final Solution

R1 uses AD-1 default, HQ-site and HQ-loopback routes over the primary link and
AD-10 floating default and HQ-site routes over the backup; R2 mirrors this for
the branch site and has a default route to the ISP; the ISP returns traffic to
the 10.0.0.0/8 and 2001:db8::/47 aggregates. IPv6 routes use link-local next
hops with explicit interfaces. Failover requires the primary interface to go
down on both routers. Configs: [R1.cfg](configs/final/R1.cfg) · [R2.cfg](configs/final/R2.cfg) · [ISP.cfg](configs/final/ISP.cfg).

## 13. Lessons Learned

- Longest prefix match decides forwarding; AD only arbitrates identical prefixes — that is why the /32 host route wins over the /16 and the default.
- A floating static route needs an AD higher than the primary and must exist on both ends of the path.
- Static routes do not detect far-end failures; use IP SLA tracking or a routing protocol in production.
- Fully specified routes are removed as soon as their interface goes down, and they are mandatory with IPv6 link-local next hops.
- Name your static routes (`name …`) — the running config becomes self-documenting.

> **ملاحظة:** المسار العائم (Floating static) لا يدخل جدول التوجيه إلا عند حذف المسار الأساسي، والمسار الثابت لا يُحذف إلا إذا سقطت واجهته.

## 14. Cleanup and Reset

1. Bring back any interface you shut for the failover tests (`no shutdown` on R1/R2 Gi0/1).
2. To keep the routers but remove the lab's routing: list the routes with `show running-config | include ^ip route|^ipv6 route` and negate each line with `no`.
3. Full reset: `write erase` and `reload` without saving on R1, R2 and ISP; `clear ip` / `clear ipv6` on the VPCS hosts.
4. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/09-static-routing/labs/ccna-lab-09-01-static-floating-routes --replace --configs none`. CML: Stop → Wipe → Delete the lab.
