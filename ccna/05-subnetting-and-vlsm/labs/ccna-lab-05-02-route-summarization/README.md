# Lab 05-02 — Route Summarization and Supernetting on a Multi-Router WAN

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-05-02-route-summarization` |
| Track / Module | CCNA — [05 Subnetting and VLSM](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes (30 calculation + 90 build) |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (4 nodes: fits CML-Free) |
| Requirements | 4 x Cisco IOSv 15.9 (CML licence or own image; CML-Free uses IOL) or free Packet Tracer — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.6, 3.1, 3.2, 3.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Calculate the smallest summary (aggregate) that covers a set of contiguous subnets, and recognise when a summary also covers addresses you do not own.
- Replace per-LAN static routes with summary routes and measure the routing-table reduction.
- Use longest-prefix match deliberately: keep a summary and add a more-specific exception for a subnet that moved.
- Prove that an over-reaching summary plus a default route creates a forwarding loop, and stop it with a Null0 discard route.
- Advertise the whole company to a provider as one supernet and explain why providers insist on it.

## 2. Scenario

The company owns **172.20.0.0/20** (172.20.0.0 – 172.20.15.255). The previous design gave
every LAN its own static route at the hub, and the routing tables have become hard to audit.
The allocation is already hierarchical:

| Site | LANs | Planned summary |
|---|---|---|
| HQ | 172.20.0.0/24 – 172.20.3.0/24 | 172.20.0.0/22 |
| (reserved) | 172.20.4.0/24 – 172.20.7.0/24 | — future data center |
| Branch 1 | 172.20.8.0/24 – 172.20.11.0/24 | 172.20.8.0/22 |
| Branch 2 | 172.20.12.0/24 – 172.20.14.0/24 (172.20.15.0/24 unused) | 172.20.12.0/22 |
| WAN links | 172.20.255.0/30, 172.20.255.4/30 | not advertised to the ISP |

During the lab the operations team also moves **172.20.13.0/24** from Branch 2 to Branch 1
(a department relocated) without renumbering it. The ISP will accept exactly **one** route
for the company.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| HQ-R1 | Hub and Internet edge (3 interfaces) | Cisco IOSv 15.9 | ISR 4331 or Router-PT | 1 |
| BR1-R1, BR2-R1 | Branch routers | Cisco IOSv 15.9 | ISR 4331 | 2 |
| ISP | Simulated provider | Cisco IOSv 15.9 | ISR 4331 | 1 |

Branch LANs are simulated with **loopback interfaces** so that many subnets fit on a few
routers; test traffic is generated with extended pings and traceroutes sourced from those
loopbacks.

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (4 instances, about 512 MB RAM each) — licensed Cisco image, included with CML; CML-Free substitutes IOL automatically. Free alternative: Packet Tracer 8.x.
- 4 nodes — fits CML-Free.

> **Packet Tracer mapping:** ISR 4331 ports are `Gi0/0/0`–`Gi0/0/2`; map HQ-R1 Gi0/0, Gi0/1,
> Gi0/2 to `Gi0/0/0`–`Gi0/0/2` and branch Gi0/1 to `Gi0/0/1`. Packet Tracer accepts the `name`
> keyword on `ip route` in recent releases; drop it if it is rejected.

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>Lo0 192.0.2.1/32"] -- "Gi0/0 .1 — 203.0.113.0/30 — .2 Gi0/0" --- HQ["HQ-R1<br/>Lo1-4 172.20.0-3.0/24"]
    HQ -- "Gi0/1 .1 — 172.20.255.0/30 — .2 Gi0/1" --- BR1["BR1-R1<br/>Lo1-4 172.20.8-11.0/24<br/>Lo5 172.20.13.0/24 (moved)"]
    HQ -- "Gi0/2 .5 — 172.20.255.4/30 — .6 Gi0/1" --- BR2["BR2-R1<br/>Lo1 172.20.12.0/24<br/>Lo2 172.20.14.0/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| HQ-R1 | Gi0/0 | 203.0.113.2/30 | To ISP |
| HQ-R1 | Gi0/1 | 172.20.255.1/30 | To BR1-R1 |
| HQ-R1 | Gi0/2 | 172.20.255.5/30 | To BR2-R1 |
| HQ-R1 | Lo1 – Lo4 | 172.20.0.1/24, 172.20.1.1/24, 172.20.2.1/24, 172.20.3.1/24 | HQ LANs A–D |
| BR1-R1 | Gi0/1 | 172.20.255.2/30 | To HQ-R1 |
| BR1-R1 | Lo1 – Lo4 | 172.20.8.1/24, 172.20.9.1/24, 172.20.10.1/24, 172.20.11.1/24 | Branch 1 LANs |
| BR1-R1 | Lo5 | 172.20.13.1/24 | Moved department (Task 6) |
| BR2-R1 | Gi0/1 | 172.20.255.6/30 | To HQ-R1 |
| BR2-R1 | Lo1, Lo2 | 172.20.12.1/24, 172.20.14.1/24 | Branch 2 LANs |
| ISP | Gi0/0 | 203.0.113.1/30 | To customer |
| ISP | Lo0 | 192.0.2.1/32 | Simulated Internet host |

Before Task 6, 172.20.13.0/24 is configured on BR2-R1 (as `Loopback3`, 172.20.13.1/24).

### Summary calculation worksheet

| Subnets | Binary of the 3rd octet | Common bits | Summary | Exact? |
|---|---|---|---|---|
| 172.20.0–3.0/24 | 000000**00** … 000000**11** | 6 + 16 = /22 | 172.20.0.0/22 | Yes |
| 172.20.8–11.0/24 | 000010**00** … 000010**11** | /22 | 172.20.8.0/22 | Yes |
| 172.20.12–14.0/24 | 000011**00** … 000011**10** | /22 | 172.20.12.0/22 | No — also covers 172.20.15.0/24 |
| 172.20.8–14.0/24 (one route for both branches?) | 00001**000** … 00001**110** | /21 | 172.20.8.0/21 | No — and the branches are behind different next hops, so one route is impossible |
| Whole company | 0000**0000** … 0000**1111** | /20 | 172.20.0.0/20 | Covers reserved 172.20.4–7.0 too |

Method: write the varying octet in binary, keep the bits that are identical in every subnet,
zero the rest. The number of identical leading bits is the prefix length.

## 6. VLAN Table

Not applicable — this lab is purely routed; LANs are simulated by loopbacks.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR2-R1 | [configs/final/BR2-R1.cfg](configs/final/BR2-R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

The final configs show the state **after** Task 7. Start from blank routers. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing.** Configure interfaces and loopbacks from section 5 (172.20.13.1/24 on
BR2-R1 `Loopback3` for now). Branches get a default route to the hub:

```text
BR1-R1(config)# ip route 0.0.0.0 0.0.0.0 172.20.255.1
BR2-R1(config)# ip route 0.0.0.0 0.0.0.0 172.20.255.5
```

**Task 2 — Old design: one route per LAN at the hub.**

```text
HQ-R1(config)# ip route 172.20.8.0 255.255.255.0 172.20.255.2
HQ-R1(config)# ip route 172.20.9.0 255.255.255.0 172.20.255.2
HQ-R1(config)# ip route 172.20.10.0 255.255.255.0 172.20.255.2
HQ-R1(config)# ip route 172.20.11.0 255.255.255.0 172.20.255.2
HQ-R1(config)# ip route 172.20.12.0 255.255.255.0 172.20.255.6
HQ-R1(config)# ip route 172.20.13.0 255.255.255.0 172.20.255.6
HQ-R1(config)# ip route 172.20.14.0 255.255.255.0 172.20.255.6
HQ-R1# show ip route summary
```

Record the number of static routes (7).

**Task 3 — Replace them with summaries.** Fill in the worksheet in section 5 first, then:

```text
HQ-R1(config)# no ip route 172.20.8.0 255.255.255.0 172.20.255.2
...   (remove all seven)
HQ-R1(config)# ip route 172.20.8.0 255.255.252.0 172.20.255.2 name BR1-SUMMARY
HQ-R1(config)# ip route 172.20.12.0 255.255.252.0 172.20.255.6 name BR2-SUMMARY
```

Verify with pings sourced from HQ loopbacks: `ping 172.20.14.1 source Loopback1`.

**Task 4 — Find the loop.** 172.20.15.0/24 is inside BR2-SUMMARY but does not exist anywhere.

```text
HQ-R1# traceroute 172.20.15.1 source Loopback1 numeric ttl 1 8
```

The trace alternates 172.20.255.6 / 172.20.255.5 until the TTL runs out: HQ sends the packet
to BR2 (summary), BR2 has no specific route and sends it back (default route). Every unused
address in a summary is a loop waiting for traffic — a scan or a typo is enough.

**Task 5 — Discard routes.** A Null0 route for its own summary on each branch:

```text
BR1-R1(config)# ip route 172.20.8.0 255.255.252.0 Null0 name BR1-SUMMARY-DISCARD
BR2-R1(config)# ip route 172.20.12.0 255.255.252.0 Null0 name BR2-SUMMARY-DISCARD
```

The connected /24s are more specific, so real LANs still work; only unused addresses hit Null0.
Repeat the traceroute: it now ends at BR2 with `!H` / `U` (unreachable) instead of looping.

**Task 6 — Move 172.20.13.0/24 to Branch 1 with a longest-match exception.**

```text
BR2-R1(config)# no interface Loopback3
BR1-R1(config)# interface Loopback5
BR1-R1(config-if)#  ip address 172.20.13.1 255.255.255.0
HQ-R1(config)# ip route 172.20.13.0 255.255.255.0 172.20.255.2 name MOVED-TO-BR1
HQ-R1# show ip route 172.20.13.1
```

HQ now holds 172.20.12.0/22 → BR2 **and** 172.20.13.0/24 → BR1; the /24 wins for 172.20.13.x.
Check BR1 → BR2 reachability too: traffic from BR1 to 172.20.12.1 leaves by default route to HQ,
which forwards on the /22. Note that BR2's discard route now silently drops traffic for
172.20.13.0/24 that reaches BR2 — the right behaviour, since the subnet is gone.

**Task 7 — One supernet toward the ISP.**

```text
ISP(config)# ip route 172.20.0.0 255.255.240.0 203.0.113.2 name CUSTOMER-AGGREGATE
HQ-R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1 name ISP-DEFAULT
HQ-R1(config)# ip route 172.20.0.0 255.255.240.0 Null0 name AGGREGATE-DISCARD
```

The /20 also covers the reserved 172.20.4.0/22. Without HQ's discard route, Internet traffic to
172.20.5.1 would bounce between ISP and HQ (HQ's default points back to the ISP).

## 9. Verification

| Command | What it proves |
|---|---|
| `show ip route static` on HQ-R1 | Exactly: two /22 summaries, one /24 exception, one default, one /20 Null0 |
| `show ip route summary` on HQ-R1 | Fewer static routes than in Task 2 |
| `show ip route 172.20.13.1` on HQ-R1 | Longest match chooses 172.20.13.0/24 via 172.20.255.2 |
| `show ip route 172.20.14.1` on HQ-R1 | Matches 172.20.12.0/22 via 172.20.255.6 |
| `ping 172.20.13.1 source Loopback1` on HQ-R1 | Moved subnet reachable at BR1 |
| `traceroute 172.20.15.1 source Loopback1 numeric` | Ends at BR2 with unreachable — no loop |
| `ping 192.0.2.1 source Loopback1` on BR1-R1 | Branch → Internet through HQ; ISP returns via the /20 |
| `show ip route 172.20.0.0 255.255.240.0 longer-prefixes` on HQ-R1 | Everything the company aggregate contains |

## 10. Expected Output

Representative output:

```text
HQ-R1# show ip route static
Codes: L - local, C - connected, S - static, ...
Gateway of last resort is 203.0.113.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 203.0.113.1
      172.20.0.0/16 is variably subnetted, 16 subnets, 5 masks
S        172.20.0.0/20 is directly connected, Null0
S        172.20.8.0/22 [1/0] via 172.20.255.2
S        172.20.12.0/22 [1/0] via 172.20.255.6
S        172.20.13.0/24 [1/0] via 172.20.255.2
```

```text
HQ-R1# show ip route 172.20.13.1
Routing entry for 172.20.13.0/24
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 172.20.255.2
      Route metric is 0, traffic share count is 1
```

```text
HQ-R1# traceroute 172.20.15.1 source Loopback1 numeric
Type escape sequence to abort.
Tracing the route to 172.20.15.1
VRF info: (vrf in name/id, vrf out name/id)
  1 172.20.255.6 2 msec 1 msec 1 msec
  2 172.20.255.6 !H  !H  !H
```

(Before Task 5 the same trace shows `172.20.255.6`, `172.20.255.5`, `172.20.255.6`, … until the TTL limit.)

## 11. Troubleshooting Scenarios

**Fault A — Summary with the wrong mask**

- *Break it:* on HQ-R1 replace BR1-SUMMARY by `ip route 172.20.8.0 255.255.255.0 172.20.255.2`
  (a /24 typed instead of a /22).
- *Symptoms:* 172.20.8.1 answers, 172.20.9.1–172.20.11.1 do not; traffic to them goes to the ISP
  (default route) and is dropped there or returns to HQ.
- *Diagnose:* `show ip route 172.20.9.1` on HQ-R1 — matches only `0.0.0.0/0`;
  `traceroute 172.20.9.1` leaves via 203.0.113.1.
- *Root cause:* the mask decides how many addresses the route covers; 255.255.252.0 is /22.
- *Fix:* `no ip route 172.20.8.0 255.255.255.0 172.20.255.2` and re-enter it with 255.255.252.0.

**Fault B — Summary loop after removing a discard route**

- *Break it:* on BR2-R1 `no ip route 172.20.12.0 255.255.252.0 Null0`.
- *Symptoms:* pings to unused 172.20.15.x time out slowly; `show interfaces Gi0/1` packet counters
  on HQ and BR2 climb during the test; a scan of the /22 multiplies WAN load.
- *Diagnose:* `traceroute 172.20.15.1` — alternating hops between HQ and BR2.
- *Root cause:* HQ points the whole /22 at BR2, and BR2's default route points back at HQ.
- *Fix:* restore the Null0 discard route.

**Fault C — Exception route points to the old site**

- *Break it:* on HQ-R1 `no ip route 172.20.13.0 255.255.255.0 172.20.255.2`.
- *Symptoms:* the moved department (172.20.13.0/24 at BR1) is unreachable from HQ; BR1 users can
  still reach HQ (asymmetric symptom).
- *Diagnose:* `show ip route 172.20.13.1` on HQ-R1 — now matches 172.20.12.0/22 via BR2, where
  the packet hits BR2's Null0 route.
- *Fix:* re-add the /24 exception toward BR1 — or renumber the department into 172.20.8.0/22.
  Exceptions are legitimate but must be documented; each one erodes the benefit of summarization.

## 12. Final Solution

HQ-R1 carries two /22 branch summaries, a /24 longest-match exception for the moved subnet,
a default route to the ISP and a /20 Null0 aggregate. Each branch has a default route to the hub
and a Null0 route for its own /22. The ISP holds one route for the company: 172.20.0.0/20.
Configs: [HQ-R1](configs/final/HQ-R1.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) ·
[BR2-R1](configs/final/BR2-R1.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- Summaries only work if the addressing plan is hierarchical: contiguous, power-of-two-aligned blocks per site. Design the plan for summarization, not the other way round.
- A summary almost always covers some addresses you do not use. Pair every summary with a Null0 discard route on the router that owns it, or default routes will create loops.
- Longest-prefix match lets you keep a summary and still handle exceptions; use them sparingly and document them.
- Providers accept aggregates (supernets) to keep the global table small; announce the aggregate and hold a discard route for it at the edge.
- The same ideas apply to dynamic routing protocols (OSPF area ranges, EIGRP and BGP aggregates), which add Null0 discard routes automatically.

### References

- RFC 4632 — Classless Inter-domain Routing (CIDR): <https://www.rfc-editor.org/rfc/rfc4632>
- Cisco — IP Routing: Static routing configuration guide (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_pi/configuration/15-mt/iri-15-mt-book.html>

## 14. Cleanup and Reset

1. **Keep the worksheet** — Lab 05-03 reuses the method.
2. **Reset the routers.** This lab starts from blank routers: on HQ-R1, BR1-R1, BR2-R1 and ISP run
   `write erase` and `reload` (answer `no` to *Save?*). To repeat only the summarization part,
   remove the static routes with `no ip route ...` (check `show running-config | include ip route`)
   and restore Loopback3 (172.20.13.1/24) on BR2-R1 while deleting Loopback5 on BR1-R1.
3. **Emulator project.** GNS3: delete the project (GUI or *Delete* in `python3 tools/gns3_launcher.py`)
   or rebuild it with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
