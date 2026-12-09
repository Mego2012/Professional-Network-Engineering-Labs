# Lab 09-03 — Static Routing Troubleshooting: Next-Hop Faults and Floating-Static Failover Failure

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-09-03-static-failover-troubleshooting` |
| Track / Module | CCNA — [09 Static Routing](../../README.md) |
| Level | 3 Advanced — multi-fault troubleshooting and failure handling |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML, Packet Tracer (partial) |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free). 5 nodes — fits CML-Free. Packet Tracer: routing faults only |
| Exam mapping | CCNA 200-301 v1.1 — 3.1, 3.2, 3.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Diagnose static routes whose next hop is unusable: exit-interface-only routes on Ethernet, unresolvable recursive next hops, wrong link-local next hops.
- Recognise when a "floating" static route is not floating (wrong administrative distance → equal-cost load sharing).
- Prove that floating static routes fail over **only when the primary route is withdrawn**, and that an interface staying up behind a Layer 2 carrier switch prevents it.
- Fix the failover with IP SLA reachability probes and object tracking, and verify failover and failback on both routers.
- Use `show ip route <prefix>`, `show ip cef`, `show ip arp`, `show ipv6 neighbors`, `show track` and `show ip sla statistics` as a diagnostic chain.

## 2. Scenario

Branch 1 connects to HQ over a carrier Ethernet service (simulated by SW1) and a
slower direct backup circuit. Lab 09-01's design (floating statics) was copied into
production by a junior engineer, with some "improvements". Three complaints arrived:

| Ticket | Report |
|---|---|
| T1 | Since the change window, branch users cannot reach HQ at all over IPv4. Pings to R2's directly connected WAN address work. |
| T2 | IPv6 from the branch to HQ fails; HQ engineers see their IPv6 pings leave but no replies. |
| T3 | Last week the carrier had an outage on the HQ side. The branch was down for two hours although the backup circuit was up, and HQ reported "half the replies go over the backup even when the carrier is fine". |

Find and fix all five faults, then demonstrate a clean failover and failback.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Branch router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | HQ router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | Simulated carrier Ethernet (one VLAN) | Cisco IOSvL2 15.2 | Catalyst 2960 | 1 |
| PC1, PC2 | Hosts | VPCS / Alpine (CML) | PC-PT | 2 |

Licensing and images: IOSv and IOSvL2 are CML reference-platform images; GNS3 and
EVE-NG need legally obtained images. `tools/cml_lab.py --profile free` maps them to
IOL-XE / IOL-L2 and the 5-node lab fits CML-Free. VPCS is free. Packet Tracer 8.x
(free) is enough for Faults 1–3 and 5; its IP SLA support is limited, so practise
Fault 4 on an emulator.

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0`–`Gi0/0/2` map to `Gi0/0`–`Gi0/2`. On
> the 2960 use `Fa0/1`, `Fa0/2` for the carrier ports.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11"] -- "Gi0/0<br/>10.1.10.0/24<br/>2001:db8:1:10::/64" --- R1["R1 (Branch)<br/>Lo0 10.1.0.1"]
    R1 -- "PRIMARY Gi0/1 .1<br/>10.255.1.0/30<br/>2001:db8:ffff:1::/64" --- SW1["SW1 carrier<br/>VLAN 100<br/>Gi0/0 — Gi0/1"]
    SW1 -- "Gi0/1 .2" --- R2["R2 (HQ)<br/>Lo0 10.0.0.2"]
    R1 -. "BACKUP Gi0/2 .1 — Gi0/2 .2<br/>10.255.2.0/30<br/>2001:db8:ffff:2::/64<br/>floating AD 10" .- R2
    R2 -- "Gi0/0<br/>10.0.10.0/24<br/>2001:db8:0:10::/64" --- PC2["PC2<br/>10.0.10.12"]
```

Why SW1 matters: on a direct cable, shutting one end takes the other end's
interface down, the connected route disappears, the static route that depends on
it is withdrawn and the floating route takes over. Through a carrier switch, the
far end can fail while the local interface stays up/up — nothing is withdrawn.

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 global | Link-local | Description |
|---|---|---|---|---|---|
| R1 | Lo0 | 10.1.0.1/32 | 2001:db8:1::1/128 | — | Router ID |
| R1 | Gi0/0 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | fe80::1 | Branch LAN |
| R1 | Gi0/1 | 10.255.1.1/30 | 2001:db8:ffff:1::1/64 | fe80::1 | Primary (via SW1) |
| R1 | Gi0/2 | 10.255.2.1/30 | 2001:db8:ffff:2::1/64 | fe80::1 | Backup |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | — | Router ID |
| R2 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | fe80::2 | HQ LAN |
| R2 | Gi0/1 | 10.255.1.2/30 | 2001:db8:ffff:1::2/64 | fe80::2 | Primary (via SW1), `no ip proxy-arp` |
| R2 | Gi0/2 | 10.255.2.2/30 | 2001:db8:ffff:2::2/64 | fe80::2 | Backup, `no ip proxy-arp` |
| PC1 | eth0 | 10.1.10.11/24 gw 10.1.10.1 | SLAAC | auto | Branch host |
| PC2 | eth0 | 10.0.10.12/24 gw 10.0.10.1 | SLAAC | auto | HQ host |

### Intended static route plan

| Router | Prefix | Primary (AD 1) | Backup (AD 10) |
|---|---|---|---|
| R1 | 10.0.0.0/16 | next hop 10.255.1.2, tracked by IP SLA 1 | 10.255.2.2 |
| R1 | 2001:db8::/48 | Gi0/1 fe80::2 | 2001:db8:ffff:2::2 (recursive) |
| R2 | 10.1.0.0/16 | next hop 10.255.1.1, tracked by IP SLA 1 | 10.255.2.1 |
| R2 | 2001:db8:1::/48 | Gi0/1 fe80::1 | 2001:db8:ffff:2::1 (recursive) |

## 6. VLAN Table

| VLAN | Name | Device | Ports | Purpose |
|---|---|---|---|---|
| 100 | CARRIER-EVC | SW1 | Gi0/0, Gi0/1 | Simulated point-to-point carrier service |
| 666 | BLACKHOLE | SW1 | unused (shut) | Unused ports |

The routers have no VLANs; SW1 is only there to separate "link state" from "path state".

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Load the **initial** configs (SW1 has no fault). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline the symptoms.** From PC1: `ping 10.0.10.12`, `ping 10.255.1.2`,
`ping 2001:db8:0:10::1` (use the PC's SLAAC address with `ip auto`). Record what works.

**Task 2 — Read the routing tables, prefix by prefix.**

```text
R1# show ip route static
R1# show ip route 10.0.10.12
R1# show ip cef 10.0.10.12
R1# show ipv6 route static
R2# show ip route 10.1.10.11
R2# show ipv6 route 2001:db8:1:10::
```

For each static route answer: is it installed? Which next hop and interface? What
AD? Is there more than one path?

**Task 3 — Follow the next hop down to Layer 2.**

```text
R1# show ip arp GigabitEthernet0/1
R2# show ipv6 neighbors GigabitEthernet0/1
R1# show ipv6 route 2001:db8:ffff:2::20
```

An exit-interface-only route on Ethernet makes the router ARP for the *final
destination*; it works only if the neighbour answers by proxy ARP. A recursive
next hop must itself be resolvable through a route.

**Task 4 — Fix Faults 1, 2, 3 and 5** (section 11) and confirm PC1 ↔ PC2 over
IPv4 and IPv6 in normal operation. `traceroute` must show the primary path
(10.255.1.x) in **both** directions.

**Task 5 — Failure drill without tracking.** Start `ping 10.0.10.12 -t` on PC1.
Simulate a carrier failure on the HQ side: SW1 `interface Gi0/1` → `shutdown`.
Observe: R2 Gi0/1 goes down and R2 fails over; R1 Gi0/1 stays **up/up**, its primary
route stays installed, and the pings fail. Restore with `no shutdown`.

**Task 6 — Add IP SLA and object tracking (Fault 4).** On R1:

```text
ip sla 1
 icmp-echo 10.255.1.2 source-interface GigabitEthernet0/1
 frequency 5
ip sla schedule 1 life forever start-time now
track 1 ip sla 1 reachability
no ip route 10.0.0.0 255.255.0.0 10.255.1.2
ip route 10.0.0.0 255.255.0.0 10.255.1.2 track 1 name HQ-PRIMARY
```

Do the same on R2 towards 10.255.1.1 for `10.1.0.0/16`. Optional: under `track 1`,
`delay down 10 up 30` damps flapping (check the syntax in the IOS IP SLA guide for
your release).

**Task 7 — Repeat the drill.** Repeat Task 5. Expect `%TRACK-6-STATE: 1 ip sla 1
reachability Up -> Down` on R1 after a few probe intervals, the AD 10 route to
appear, and pings to resume. Restore SW1 and confirm failback to the primary.

**Task 8 — IPv6 note.** The IPv6 primary routes in this lab are *not* tracked and
still fail over only on interface state. Whether IPv6 static routes accept object
tracking depends on the IOS release — check the IPv6 static routing configuration
guide for your image before relying on it; a dynamic routing protocol (OSPFv3,
Module 10) is the usual answer.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route static` | R1, R2 | One primary per prefix with `[1/0] via` the carrier next hop; the AD 10 route is absent while the primary is valid |
| `show ip route 10.1.0.0` | R2 | Exactly one routing descriptor block (no ECMP with the backup) |
| `show ip arp GigabitEthernet0/1` | R1 | Only 10.255.1.2 resolved — no entries for remote hosts |
| `show ipv6 route static` | R1, R2 | Backup routes point to a resolvable global next hop (2001:db8:ffff:2::x) |
| `show ipv6 neighbors` | R2 | fe80::1 on Gi0/1 is `REACH`/`STALE` (the primary next hop exists) |
| `show ip sla statistics 1` | R1, R2 | `Latest operation return code: OK`, successes increasing |
| `show track 1` | R1, R2 | `Reachability is Up`; tracked by Static IP Routing |
| `traceroute 10.0.10.12` (PC1) and `traceroute 10.1.10.11` (PC2) | PCs | Symmetric primary path; after the drill, symmetric backup path |

## 10. Expected Output

Representative output after all fixes, normal operation:

```text
R1# show track 1
Track 1
  IP SLA 1 reachability
  Reachability is Up
    1 change, last change 00:12:40
  Latest operation return code: OK
  Latest RTT (millisecs) 2
  Tracked by:
    Static IP Routing 0
```

```text
R1# show ip route static | begin 10.0
S        10.0.0.0/16 [1/0] via 10.255.1.2
```

During the drill (SW1 Gi0/1 shut):

```text
%TRACK-6-STATE: 1 ip sla 1 reachability Up -> Down
R1# show ip route static | begin 10.0
S        10.0.0.0/16 [10/0] via 10.255.2.2
```

Fault 2 before the fix (two equal-cost paths on R2):

```text
R2# show ip route 10.1.0.0
Routing entry for 10.1.0.0/16
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
    10.255.2.1
      Route metric is 0, traffic share count is 1
  * 10.255.1.1
      Route metric is 0, traffic share count is 1
```

## 11. Troubleshooting Scenarios

All five faults are present in `configs/initial/`.

**Fault 1 — Exit-interface-only static route on Ethernet without proxy ARP (T1)**

- *Symptoms:* PC1 cannot reach anything at HQ over IPv4; R1 can ping 10.255.1.2. `show ip route 10.0.10.12` on R1 shows `10.0.0.0/16 is directly connected, GigabitEthernet0/1`.
- *Diagnose:* `show ip arp GigabitEthernet0/1` lists `Incomplete` entries for 10.0.10.12 and other HQ hosts; R2 `show ip interface Gi0/1 | include Proxy` → `Proxy ARP is disabled`.
- *Root cause:* `ip route 10.0.0.0 255.255.0.0 GigabitEthernet0/1` treats every HQ address as on-link, so R1 ARPs for each destination. R2 (correctly hardened) does not answer by proxy ARP. Even when proxy ARP is on, this wastes ARP cache entries and is fragile.
- *Fix:* `no ip route 10.0.0.0 255.255.0.0 GigabitEthernet0/1`, then `ip route 10.0.0.0 255.255.0.0 10.255.1.2` (tracked in Task 6). On point-to-point Ethernet always give a next-hop address.

**Fault 2 — "Floating" route with the default AD (T3, second half)**

- *Symptoms:* HQ → branch traffic is shared between the carrier and the slow backup; traceroutes from PC2 alternate between 10.255.1.1 and 10.255.2.1 for different destinations.
- *Diagnose:* R2 `show ip route 10.1.0.0` shows two descriptor blocks with `distance 1`; `show running-config | include 10.1.0.0` shows the backup route without a distance.
- *Root cause:* a floating route must have a **higher** AD than the primary; with equal AD both routes are installed and CEF load-shares per destination.
- *Fix:* `no ip route 10.1.0.0 255.255.0.0 10.255.2.1`, `ip route 10.1.0.0 255.255.0.0 10.255.2.1 10 name BRANCH-BACKUP`.

**Fault 3 — Mistyped recursive IPv6 next hop on the backup**

- *Symptoms:* invisible in normal operation. In a drill with an R1-side failure (SW1 Gi0/0 shut, so R1 Gi0/1 goes down), the IPv6 backup route is installed but IPv6 traffic to HQ still fails.
- *Diagnose:* during the failure `show ipv6 route 2001:db8::/48` on R1 shows `[10/0] via 2001:DB8:FFFF:2::20`; the next hop resolves through the connected 2001:db8:ffff:2::/64, so the route looks valid, but `show ipv6 neighbors GigabitEthernet0/2` shows `2001:DB8:FFFF:2::20` stuck in `INCMP` because no device owns that address.
- *Root cause:* typo in the recursive next hop. A static route checks only that its next hop is routable, not that a neighbour answers — the backup was never tested.
- *Fix:* `no ipv6 route 2001:db8::/48 2001:db8:ffff:2::20 10`, `ipv6 route 2001:db8::/48 2001:db8:ffff:2::2 10`.

**Fault 4 — Floating statics never fail over behind a Layer 2 carrier (T3, first half)**

- *Symptoms:* during a far-end failure (Task 5) R1's primary route stays installed, pings fail, the backup link carries nothing.
- *Diagnose:* `show ip interface brief` on R1 → Gi0/1 up/up; `show ip route static` → AD 1 route still present; `show ip route 10.0.0.0` → `distance 1`. Nothing withdrew the primary route.
- *Root cause:* a static route stays in the table while its exit interface is up and its next hop resolves through a connected route. Neither changes when the failure is on the other side of a switch.
- *Fix:* IP SLA ICMP probe + `track 1 ip sla 1 reachability` + `track 1` on the primary route, on **both** routers (otherwise the return path stays on the dead primary).

**Fault 5 — Wrong link-local next hop on the HQ router (T2)**

- *Symptoms:* PC2 → PC1 IPv6 pings get no reply; PC1 → R2 Gi0/1 global address works.
- *Diagnose:* R2 `show ipv6 route 2001:db8:1::/48` → `via FE80::2, GigabitEthernet0/1`; `show ipv6 interface Gi0/1` shows that fe80::2 is **R2's own** link-local address; R1's is fe80::1 (`show ipv6 interface brief` on R1).
- *Root cause:* the next hop must be the *neighbour's* link-local address. Copying the line from R1's configuration left R2 pointing at itself.
- *Fix:* `no ipv6 route 2001:db8:1::/48 GigabitEthernet0/1 fe80::2`, `ipv6 route 2001:db8:1::/48 GigabitEthernet0/1 fe80::1`.

## 12. Final Solution

Both routers use a next-hop (never exit-interface-only) primary route tracked by an
IP SLA ICMP probe across the carrier, and a floating backup with AD 10 over the
direct link. IPv6 uses the neighbour's link-local address on the primary and a
correct, resolvable global next hop on the backup. Configs:
[R1.cfg](configs/final/R1.cfg) · [R2.cfg](configs/final/R2.cfg) · [SW1.cfg](configs/final/SW1.cfg).

| Fault | Device | Wrong | Right |
|---|---|---|---|
| 1 | R1 | `ip route 10.0.0.0 255.255.0.0 GigabitEthernet0/1` | `... 10.255.1.2 track 1` |
| 2 | R2 | backup `10.255.2.1` with AD 1 | `10.255.2.1 10` |
| 3 | R1 | IPv6 backup via `2001:db8:ffff:2::20` | `2001:db8:ffff:2::2` |
| 4 | R1, R2 | untracked primaries | IP SLA 1 + track 1 on the primaries |
| 5 | R2 | IPv6 primary via `fe80::2` (itself) | `fe80::1` |

## 13. Lessons Learned

- A static route is withdrawn only when its interface goes down or its next hop stops resolving. It knows nothing about the path beyond the next switch.
- Test the backup path deliberately; latent faults on it (Fault 3) are only discovered during an outage.
- "Floating" means a higher AD than the primary. Equal AD means load sharing.
- Never point an Ethernet static route only at an interface; give the next-hop address.
- Track on both ends — failover that only works in one direction is still an outage.
- IP SLA tracking is a pragmatic fix for a two-site network; beyond that, a routing protocol with hellos (OSPF) detects path failures natively.

> **ملاحظة:** المسار الثابت لا يُحذف من جدول التوجيه إلا إذا سقطت الواجهة أو تعذر الوصول إلى الـ Next hop، لذلك نستخدم IP SLA مع Object tracking عند وجود Switch بين الراوترين.

## 14. Cleanup and Reset

1. Make sure SW1 Gi0/0 and Gi0/1 are `no shutdown` again.
2. Remove the probes if the routers are reused: `no track 1`, `no ip sla schedule 1` (removing `ip sla 1` also stops it: `no ip sla 1`).
3. To repeat the exercise, push the faulty state again:
   `python3 tools/gns3_lab.py build ccna/09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting --replace --start --push-configs --configs initial`
   (GNS3), or re-import a CML export made with `--configs initial`.
4. Manual reset: `write erase` and `reload` on R1, R2 and SW1 (SW1 also `delete flash:vlan.dat`); `clear ip` / `clear ipv6` on the PCs.
5. When finished, delete the GNS3 project or Stop → Wipe → Delete the CML lab.
