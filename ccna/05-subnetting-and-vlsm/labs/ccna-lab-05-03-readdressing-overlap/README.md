# Lab 05-03 — Re-addressing a Merged Company with Overlapping and Exhausted Subnets

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-05-03-readdressing-overlap` |
| Track / Module | CCNA — [05 Subnetting and VLSM](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes (60 design + 120 migration) |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (6 nodes: above CML-Free) |
| Requirements | 3 x Cisco IOSv 15.9 (CML licence or own image; CML-Free uses IOL) or free Packet Tracer; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.6, 1.7, 3.2, 3.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Diagnose why overlapping private address space breaks routing between two organisations (connected routes always win) and why a /24 that is full cannot simply be "extended".
- Design a VLSM plan under real constraints: a fixed block (10.40.0.0/21), 25 % growth, one summary route per site, reserved infrastructure ranges.
- Plan and execute a staged migration with **secondary addresses** so that each site is renumbered with minimal downtime.
- Use static summary routes and discard routes for the new plan and remove every legacy route at the end.
- Diagnose the typical renumbering mistakes: wrong mask on the new gateway, hosts left on the old gateway, overlapping assignments that IOS rejects.

## 2. Scenario

The company's headquarters (HQ) runs 400 users in **192.168.1.0/24** — which only holds
254. The help desk "fixed" this with static IPs outside the DHCP range until the subnet ran out.
HQ has now acquired a smaller firm (ACQ) that also uses **192.168.1.0/24** for users and
192.168.2.0/24 for servers. A temporary link connects the two routers, but nobody at HQ can reach
ACQ users. Branch 1 uses 192.168.3.0/24 for 20 users.

The network architect allocates **10.40.0.0/21** (2048 addresses) for the whole merged company and
sets these constraints:

1. 25 % growth on every segment, rounded up to the next power of two.
2. Exactly **one summary route per site** at the hub; core links are numbered from a separate
   infrastructure /24.
3. Each site reserves its last /28 for loopbacks and device management.
4. No NAT between internal sites: overlapping space must disappear, not be hidden.
5. Each site must be renumbered with users moving gradually; no "big-bang" weekend.

| Segment | Hosts today | +25 % | Prefix you choose |
|---|---|---|---|
| HQ users | 400 | 500 | ? |
| HQ servers | 40 | 50 | ? |
| ACQ users | 180 | 225 | ? |
| ACQ servers | 30 | 38 | ? |
| BR1 users | 20 | 25 | ? |
| Core links | 2 links × 2 | — | ? |
| Infrastructure per site | loopbacks | — | /28 |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| HQ-R1 | Hub router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| ACQ-R1 | Acquired company router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| BR1-R1 | Branch router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC-HQ, PC-ACQ, PC-BR1 | One representative host per site | VPCS | PC-PT | 3 |

Server LANs are simulated with loopbacks. In production a switch sits between each router and its users.

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (3 instances) — licensed Cisco image, included with CML; CML-Free substitutes IOL. Free alternative: Packet Tracer 8.x.
- VPCS — free, built into GNS3.
- **6 nodes:** above the CML-Free limit of 5. On CML-Free, drop PC-BR1 and test Branch 1 with pings sourced from its Loopback0.

> **Packet Tracer mapping:** ISR 4331 interfaces are `Gi0/0/0`–`Gi0/0/2`; map Gi0/0 → Gi0/0/0,
> Gi0/1 → Gi0/0/1, Gi0/2 → Gi0/0/2. Packet Tracer supports `secondary` addresses on router interfaces.

## 4. Topology

```mermaid
flowchart LR
    PCHQ["PC-HQ<br/>legacy 192.168.1.50/24<br/>final 10.40.1.200/23"] -- "Gi0/0" --- HQ["HQ-R1<br/>Lo0 10.40.3.241"]
    HQ -- "Gi0/1 — 10.40.7.0/30 (legacy 10.255.0.0/30) — Gi0/1" --- ACQ["ACQ-R1<br/>Lo0 10.40.5.241"]
    HQ -- "Gi0/2 — 10.40.7.4/30 (legacy 10.255.0.4/30) — Gi0/1" --- BR1["BR1-R1<br/>Lo0 10.40.6.241"]
    ACQ -- "Gi0/0" --- PCACQ["PC-ACQ<br/>legacy 192.168.1.60/24<br/>final 10.40.4.50/24"]
    BR1 -- "Gi0/0" --- PCBR1["PC-BR1<br/>legacy 192.168.3.10/24<br/>final 10.40.6.10/27"]
```

## 5. IP Addressing Table

### Design solution (try it yourself first)

| Block | Purpose | Prefix | Range | Usable |
|---|---|---|---|---|
| 10.40.0.0/22 | **HQ site summary** | /22 | 10.40.0.0 – 10.40.3.255 | — |
| 10.40.0.0/23 | HQ users | /23 | 10.40.0.1 – 10.40.1.254 | 510 |
| 10.40.2.0/26 | HQ servers | /26 | 10.40.2.1 – 10.40.2.62 | 62 |
| 10.40.2.64 – 10.40.3.239 | HQ growth | — | free | — |
| 10.40.3.240/28 | HQ infrastructure | /28 | Lo0 10.40.3.241 | 14 |
| 10.40.4.0/23 | **ACQ site summary** | /23 | 10.40.4.0 – 10.40.5.255 | — |
| 10.40.4.0/24 | ACQ users | /24 | 10.40.4.1 – 10.40.4.254 | 254 |
| 10.40.5.0/26 | ACQ servers | /26 | 10.40.5.1 – 10.40.5.62 | 62 |
| 10.40.5.240/28 | ACQ infrastructure | /28 | Lo0 10.40.5.241 | 14 |
| 10.40.6.0/24 | **BR1 site summary** | /24 | 10.40.6.0 – 10.40.6.255 | — |
| 10.40.6.0/27 | BR1 users | /27 | 10.40.6.1 – 10.40.6.30 | 30 |
| 10.40.6.240/28 | BR1 infrastructure | /28 | Lo0 10.40.6.241 | 14 |
| 10.40.7.0/24 | Core infrastructure | — | P2P links /30 | — |
| 10.40.7.0/30 | HQ ↔ ACQ | /30 | .1 HQ, .2 ACQ | 2 |
| 10.40.7.4/30 | HQ ↔ BR1 | /30 | .5 HQ, .6 BR1 | 2 |

Why these sizes: 500 hosts need 9 host bits (/23 = 510); 225 → /24; 50 and 38 → /26 (62);
25 → /27 (30). Allocating largest first inside each site block keeps every block aligned.
HQ gets a /22 because a /23 for users plus servers and infrastructure does not fit a /23.
`/31` core links (RFC 3021) would also work on IOS; `/30` is used here for compatibility with
every emulator.

### Interface addresses (final)

| Device | Interface | Legacy (initial) | Final | Description |
|---|---|---|---|---|
| HQ-R1 | Gi0/0 | 192.168.1.1/24 | 10.40.0.1/23 | HQ users |
| HQ-R1 | Lo1 | 192.168.10.1/24 | 10.40.2.1/26 | HQ servers (simulated) |
| HQ-R1 | Lo0 | — | 10.40.3.241/32 | Router ID / management |
| HQ-R1 | Gi0/1 | 10.255.0.1/30 | 10.40.7.1/30 | To ACQ-R1 |
| HQ-R1 | Gi0/2 | 10.255.0.5/30 | 10.40.7.5/30 | To BR1-R1 |
| ACQ-R1 | Gi0/0 | 192.168.1.1/24 | 10.40.4.1/24 | ACQ users |
| ACQ-R1 | Lo1 | 192.168.2.1/24 | 10.40.5.1/26 | ACQ servers (simulated) |
| ACQ-R1 | Lo0 | — | 10.40.5.241/32 | Router ID / management |
| ACQ-R1 | Gi0/1 | 10.255.0.2/30 | 10.40.7.2/30 | To HQ-R1 |
| BR1-R1 | Gi0/0 | 192.168.3.1/24 | 10.40.6.1/27 | BR1 users |
| BR1-R1 | Lo0 | — | 10.40.6.241/32 | Router ID / management |
| BR1-R1 | Gi0/1 | 10.255.0.6/30 | 10.40.7.6/30 | To HQ-R1 |
| PC-HQ | eth0 | 192.168.1.50/24 gw .1 | 10.40.1.200/23 gw 10.40.0.1 | Tests the upper half of the /23 |
| PC-ACQ | eth0 | 192.168.1.60/24 gw .1 | 10.40.4.50/24 gw 10.40.4.1 | |
| PC-BR1 | eth0 | 192.168.3.10/24 gw .1 | 10.40.6.10/27 gw 10.40.6.1 | |

## 6. VLAN Table

Not applicable — each site LAN is a single routed segment; VLAN design is covered in Module 06.

## 7. Configuration Files

| Device | Initial (legacy, overlapping) | Final solution |
|---|---|---|
| HQ-R1 | [configs/initial/HQ-R1.cfg](configs/initial/HQ-R1.cfg) | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| ACQ-R1 | [configs/initial/ACQ-R1.cfg](configs/initial/ACQ-R1.cfg) | [configs/final/ACQ-R1.cfg](configs/final/ACQ-R1.cfg) |
| BR1-R1 | [configs/initial/BR1-R1.cfg](configs/initial/BR1-R1.cfg) | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |

Build with the initial configs (`--configs initial`). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline and prove the problems.** Configure the hosts with the legacy addresses
(VPCS: `ip 192.168.1.50/24 192.168.1.1` on PC-HQ, `ip 192.168.1.60/24 192.168.1.1` on PC-ACQ,
`ip 192.168.3.10/24 192.168.3.1` on PC-BR1). Then:

```text
HQ-R1# show ip route 192.168.1.0
HQ-R1# show running-config | include ip route
PC-HQ> ping 192.168.1.60
PC-HQ> ping 192.168.3.10
```

HQ-R1 has a static route for 192.168.1.0/24 toward ACQ, but the routing table only shows
*directly connected, GigabitEthernet0/0*: administrative distance 0 beats 1, and even if it did not,
PC-HQ would ARP for 192.168.1.60 on its own LAN instead of sending to the gateway. Overlap cannot be
fixed with routes. BR1 works because 192.168.3.0/24 is unique.

**Task 2 — Design.** Complete the table in section 2 and the plan in section 5 before reading the
solution. Check every block boundary: a /23 must start on an even third octet, a /22 on a multiple of 4.

**Task 3 — Phase 1: core links (dual-addressed).**

```text
HQ-R1(config)# interface GigabitEthernet0/1
HQ-R1(config-if)#  ip address 10.40.7.1 255.255.255.252 secondary
HQ-R1(config)# interface GigabitEthernet0/2
HQ-R1(config-if)#  ip address 10.40.7.5 255.255.255.252 secondary
ACQ-R1(config)# interface GigabitEthernet0/1
ACQ-R1(config-if)#  ip address 10.40.7.2 255.255.255.252 secondary
BR1-R1(config)# interface GigabitEthernet0/1
BR1-R1(config-if)#  ip address 10.40.7.6 255.255.255.252 secondary
HQ-R1# ping 10.40.7.2
HQ-R1# ping 10.40.7.6
```

**Task 4 — Phase 2: renumber ACQ first** (it is the site that is unreachable today).

```text
ACQ-R1(config)# interface GigabitEthernet0/0
ACQ-R1(config-if)#  ip address 10.40.4.1 255.255.255.0 secondary
ACQ-R1(config)# interface Loopback1
ACQ-R1(config-if)#  ip address 10.40.5.1 255.255.255.192
ACQ-R1(config)# interface Loopback0
ACQ-R1(config-if)#  ip address 10.40.5.241 255.255.255.255
ACQ-R1(config)# ip route 0.0.0.0 0.0.0.0 10.40.7.1 name HQ-DEFAULT
HQ-R1(config)# ip route 10.40.4.0 255.255.254.0 10.40.7.2 name ACQ-SITE
PC-ACQ> ip 10.40.4.50/24 10.40.4.1
PC-HQ> ping 10.40.4.50
```

The last ping still **fails**, and it is worth understanding why. The request reaches PC-ACQ,
but the reply is addressed to 192.168.1.50. ACQ-R1 still owns 192.168.1.0/24 as a connected network
(its legacy primary address), so it ARPs for 192.168.1.50 on its *own* LAN instead of routing the reply
to HQ. Test from HQ-R1 instead — `ping 10.40.4.50 source GigabitEthernet0/1` uses 10.255.0.1 as the
source, which ACQ-R1 can reach — and continue with Phase 3.

**Task 5 — Phase 3: HQ users to the /23.**

```text
HQ-R1(config)# interface GigabitEthernet0/0
HQ-R1(config-if)#  ip address 10.40.0.1 255.255.254.0 secondary
HQ-R1(config)# interface Loopback1
HQ-R1(config-if)#  ip address 10.40.2.1 255.255.255.192
HQ-R1(config)# interface Loopback0
HQ-R1(config-if)#  ip address 10.40.3.241 255.255.255.255
PC-HQ> ip 10.40.1.200/23 10.40.0.1
PC-HQ> ping 10.40.4.50
```

Now both ends use unique addresses and the ping succeeds. In production you would move users
gradually by changing the DHCP scope (Module 12); both subnets work on the same LAN meanwhile.

**Task 6 — Phase 4: Branch 1.**

```text
BR1-R1(config)# interface GigabitEthernet0/0
BR1-R1(config-if)#  ip address 10.40.6.1 255.255.255.224 secondary
BR1-R1(config)# interface Loopback0
BR1-R1(config-if)#  ip address 10.40.6.241 255.255.255.255
BR1-R1(config)# ip route 0.0.0.0 0.0.0.0 10.40.7.5 name HQ-DEFAULT
HQ-R1(config)# ip route 10.40.6.0 255.255.255.0 10.40.7.6 name BR1-SITE
PC-BR1> ip 10.40.6.10/27 10.40.6.1
```

**Task 7 — Phase 5: cut-over (make the new addresses primary, remove legacy).** On each interface
remove the new secondary, then enter it as primary (this replaces the legacy primary):

```text
HQ-R1(config)# interface GigabitEthernet0/0
HQ-R1(config-if)#  no ip address 10.40.0.1 255.255.254.0 secondary
HQ-R1(config-if)#  ip address 10.40.0.1 255.255.254.0
```

Repeat for every dual-addressed interface, then remove the legacy static routes
(`no ip route 192.168.1.0 255.255.255.0 10.255.0.2`, …, `no ip route 0.0.0.0 0.0.0.0 10.255.0.1`).

**Task 8 — Phase 6: discard routes.** Add the Null0 routes from the final configs: the company /21
at the hub and each site summary at its own router.

## 9. Verification

| Command | What it proves |
|---|---|
| `show ip interface brief` (all routers) | Only 10.40.x.x addresses remain |
| `show running-config \| include secondary\|192.168\|10.255` | No secondary or legacy addresses or routes left |
| `show ip route static` on HQ-R1 | One route per site (10.40.4.0/23, 10.40.6.0/24) and the /21 Null0 |
| `show ip route connected` on HQ-R1 | 10.40.0.0/23, 10.40.2.0/26, 10.40.7.0/30, 10.40.7.4/30 |
| PC-HQ `ping 10.40.4.50`, `ping 10.40.6.10`, `ping 10.40.5.1` | Full any-to-any reachability; ACQ servers reachable through the /23 summary |
| HQ-R1 `ping 10.40.1.254` / PC-HQ `show ip` | Upper half of the /23 is on-link for the gateway |
| `traceroute 10.40.5.200` from HQ-R1 | Unused ACQ space ends at ACQ-R1 (Null0) — no loop |

## 10. Expected Output

Representative output:

```text
HQ-R1# show ip route static
Gateway of last resort is not set

      10.0.0.0/8 is variably subnetted, 12 subnets, 6 masks
S        10.40.0.0/21 is directly connected, Null0
S        10.40.4.0/23 [1/0] via 10.40.7.2
S        10.40.6.0/24 [1/0] via 10.40.7.6
```

```text
HQ-R1# show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     10.40.0.1       YES manual up                    up
GigabitEthernet0/1     10.40.7.1       YES manual up                    up
GigabitEthernet0/2     10.40.7.5       YES manual up                    up
GigabitEthernet0/3     unassigned      YES unset  administratively down down
Loopback0              10.40.3.241     YES manual up                    up
Loopback1              10.40.2.1       YES manual up                    up
```

```text
PC-HQ> ping 10.40.4.50
84 bytes from 10.40.4.50 icmp_seq=1 ttl=62 time=3.105 ms
84 bytes from 10.40.4.50 icmp_seq=2 ttl=62 time=2.877 ms
```

## 11. Troubleshooting Scenarios

**Fault A — New gateway configured with the old mask**

- *Break it:* on HQ-R1 Gi0/0 enter `ip address 10.40.0.1 255.255.255.0` instead of 255.255.254.0.
- *Symptoms:* hosts in 10.40.0.x work; PC-HQ (10.40.1.200/23) can ping nothing beyond its LAN —
  or gets no replies even from the gateway.
- *Diagnose:* `show ip interface Gi0/0 | include Internet` shows /24; `show ip route 10.40.1.200` on
  HQ-R1 matches the /21 Null0 route, not a connected route — replies are discarded.
- *Root cause:* host and router disagree on the subnet; the router does not consider 10.40.1.0/24
  on-link.
- *Fix:* `ip address 10.40.0.1 255.255.254.0`. Rule: after renumbering, test from an address in the
  *upper* half of every enlarged subnet.

**Fault B — Hosts still pointing to the legacy gateway after cut-over**

- *Break it:* on PC-ACQ `ip 10.40.4.50/24 192.168.1.1` (old gateway) after Task 7.
- *Symptoms:* PC-ACQ reaches other hosts in 10.40.4.0/24 but nothing remote.
- *Diagnose:* VPCS `show ip` — the gateway is outside the host's subnet; `arp` shows no entry for it.
- *Root cause:* static host settings were not updated (in production: DHCP option 3 not changed or
  long leases).
- *Fix:* `ip 10.40.4.50/24 10.40.4.1`. Shorten DHCP lease times before a renumbering project.

**Fault C — Overlapping assignment rejected by IOS**

- *Break it:* on BR1-R1 enter the users subnet as a /24 (`ip address 10.40.6.1 255.255.255.0` on Gi0/0)
  and then configure `interface Loopback0` / `ip address 10.40.6.241 255.255.255.255`.
- *Symptoms:* IOS refuses the loopback address with a message such as
  `% 10.40.6.241 overlaps with GigabitEthernet0/0`; the loopback stays unassigned and monitoring
  cannot reach the router ID.
- *Diagnose:* `show ip interface brief`; compare the plan: users are a /27, infrastructure is the last /28.
- *Root cause:* the implementation does not match the design; an oversized subnet swallowed a
  reserved range.
- *Fix:* correct the users mask to 255.255.255.224, then configure the loopback.

## 12. Final Solution

All three sites use the new plan inside 10.40.0.0/21: HQ 10.40.0.0/22 (users /23, servers /26,
infrastructure /28), ACQ 10.40.4.0/23 (users /24, servers /26, infrastructure /28) and BR1
10.40.6.0/24 (users /27, infrastructure /28), with /30 core links from 10.40.7.0/24. The hub
holds one static route per site plus a /21 discard route; each site has a default route to the hub
and a discard route for its own summary. No legacy address, secondary address or legacy route
remains. Configs: [HQ-R1](configs/final/HQ-R1.cfg) · [ACQ-R1](configs/final/ACQ-R1.cfg) ·
[BR1-R1](configs/final/BR1-R1.cfg).

## 13. Lessons Learned

- Overlapping private space is a business problem as much as a technical one: mergers, VPNs to partners and cloud peering all fail on it. Avoid 192.168.0.0/24 and 192.168.1.0/24 for corporate networks; pick less common blocks from 10.0.0.0/8 and register them in an IPAM.
- Connected routes (AD 0) always beat static routes for the same prefix, so overlap cannot be routed around — only renumbered or hidden with NAT (a temporary workaround that complicates every later change).
- Size subnets for growth and allocate largest-first within a site block so every site stays one summary.
- Secondary addresses let old and new subnets coexist on one interface during migration; remove them afterwards so they do not become permanent technical debt.
- Test from the upper half of every enlarged subnet; a wrong mask on the gateway only hurts the hosts that are outside the old range.

### References

- RFC 1918 — Address Allocation for Private Internets: <https://www.rfc-editor.org/rfc/rfc1918>
- RFC 3021 — Using 31-Bit Prefixes on IPv4 Point-to-Point Links: <https://www.rfc-editor.org/rfc/rfc3021>
- Cisco — IP Addressing: IPv4 Addressing Configuration Guide (secondary addresses): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipaddr_ipv4/configuration/15-mt/ipv4-15-mt-book.html>

## 14. Cleanup and Reset

1. **Keep your design table and migration log** — they are the main deliverable.
2. **Return to the legacy starting point:** on HQ-R1, ACQ-R1 and BR1-R1 run `write erase` and `reload`
   (answer `no` to *Save?*), then paste [configs/initial](configs/initial/). Reset the hosts to their
   legacy addresses (VPCS `clear ip`, then the commands in Task 1).
3. **Or rebuild in one step** in GNS3:
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --start --push-configs --configs initial`,
   or *Delete* the project in `python3 tools/gns3_launcher.py`. CML: stop, wipe and delete the lab.
   Packet Tracer: close without saving.
