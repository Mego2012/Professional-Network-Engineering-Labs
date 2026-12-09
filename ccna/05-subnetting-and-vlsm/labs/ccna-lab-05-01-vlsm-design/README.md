# Lab 05-01 — VLSM Addressing Plan Design and Implementation

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-05-01-vlsm-design` |
| Track / Module | CCNA — [05 Subnetting and VLSM](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes (45 design + 75 build) |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 / IOSvL2 15.2 images (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS/Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.6 (3.3 preview) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Turn a list of host requirements into a VLSM addressing plan from a single /22 block.
- Show every calculation: host bits, prefix, block size, boundaries, network, broadcast and usable range.
- Allocate point-to-point links and loopbacks without overlap and reserve growth space.
- Implement the plan on four routers and prove it with pings to the **last usable** address of every LAN.
- Explain how a discard (Null0) route protects unused space.

## 2. Scenario

A retail company received the internal block **172.16.0.0/22** from its network
architect. It must address one headquarters and three branches connected in a
hub-and-spoke WAN. Requirements (growth already included):

| Segment | Hosts required |
|---|---|
| HQ LAN | 200 |
| Branch 1 LAN | 100 |
| Branch 2 LAN | 50 |
| Branch 3 LAN | 20 |
| 3 WAN links (HQ ↔ each branch) | 2 each |
| 4 router loopbacks | 1 each |

At least half of the block must remain free for a future data center.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| HQ-R1 | Hub router (4 interfaces) | Cisco IOSv 15.9 | Router-PT with 4 × PT-ROUTER-NM-1CGE | 1 |
| BR1-R1, BR2-R1, BR3-R1 | Branch routers | Cisco IOSv 15.9 | ISR 4331 | 3 |
| PC-HQ, PC-BR1, PC-BR2, PC-BR3 | Test hosts | VPCS | PC-PT | 4 |

> **Packet Tracer mapping:** ISR 4331 has three Gigabit ports, so HQ-R1 uses a
> generic Router-PT with four Gigabit modules (`GigabitEthernet0/0`, `1/0`, `2/0`,
> `3/0`); map them to Gi0/0–Gi0/3 in the configs. On branch ISR 4331s use
> `Gi0/0/0` (LAN) and `Gi0/0/1` (WAN). In a real LAN a switch sits between router
> and hosts; a single PC per site is enough to test the boundaries.

> **Requirements and licensing** (also in `lab.yaml`):
>
> - Cisco IOSv 15.9 (CML reference platform image; CML-Free substitutes IOL) or Packet Tracer ISR 4331 (free with a Cisco Networking Academy account)
> - VPCS (free, open source, built into GNS3) or Packet Tracer PC-PT; CML uses an Alpine Linux node
> - One emulator: GNS3 2.2 (free), EVE-NG Community (free), Cisco CML 2.x (CML-Free is limited to 5 running nodes) or Packet Tracer 8.x (free)
> - Packet Tracer only: Router-PT with 4 x NM-1CGE for HQ-R1 (four Gigabit interfaces)
> - Cisco IOSv/IOSvL2 images are licensed Cisco software (included with a CML licence); Packet Tracer and VPCS are free, so the lab can be completed at no cost in Packet Tracer.

## 4. Topology

```mermaid
flowchart TB
    PCHQ["PC-HQ<br/>172.16.0.254"] -- "Gi0/0<br/>172.16.0.0/24" --- HQ["HQ-R1<br/>Lo0 172.16.1.241"]
    HQ -- "Gi0/1 .225 — Gi0/1 .226<br/>172.16.1.224/30" --- BR1["BR1-R1<br/>Lo0 172.16.1.242"]
    HQ -- "Gi0/2 .229 — Gi0/1 .230<br/>172.16.1.228/30" --- BR2["BR2-R1<br/>Lo0 172.16.1.243"]
    HQ -- "Gi0/3 .233 — Gi0/1 .234<br/>172.16.1.232/30" --- BR3["BR3-R1<br/>Lo0 172.16.1.244"]
    BR1 -- "Gi0/0<br/>172.16.1.0/25" --- P1["PC-BR1<br/>172.16.1.126"]
    BR2 -- "Gi0/0<br/>172.16.1.128/26" --- P2["PC-BR2<br/>172.16.1.190"]
    BR3 -- "Gi0/0<br/>172.16.1.192/27" --- P3["PC-BR3<br/>172.16.1.222"]
```

## 5. IP Addressing Table

### Worked design solution

**Step 1 — Size each segment** (smallest *h* with 2^h − 2 ≥ hosts):

| Segment | Hosts | h | Usable 2^h − 2 | Prefix | Mask | Block size |
|---|---|---|---|---|---|---|
| HQ LAN | 200 | 8 | 254 | /24 | 255.255.255.0 | 256 |
| BR1 LAN | 100 | 7 | 126 | /25 | 255.255.255.128 | 128 |
| BR2 LAN | 50 | 6 | 62 | /26 | 255.255.255.192 | 64 |
| BR3 LAN | 20 | 5 | 30 | /27 | 255.255.255.224 | 32 |
| WAN × 3 | 2 | 2 | 2 | /30 | 255.255.255.252 | 4 |
| Loopback × 4 | 1 | 0 | 1 | /32 | 255.255.255.255 | 1 |

Total needed: 256 + 128 + 64 + 32 + 12 + 4 = 496 addresses — less than half of
the 1024 in the /22, so the growth requirement can be met.

**Step 2 — Allocate largest first, each on a multiple of its block size:**

1. HQ /24 starts at the beginning: **172.16.0.0/24** (0.0 – 0.255). Next free: 172.16.1.0.
2. BR1 /25: 1.0 is a multiple of 128 → **172.16.1.0/25** (1.0 – 1.127). Next free: 1.128.
3. BR2 /26: 128 is a multiple of 64 → **172.16.1.128/26** (1.128 – 1.191). Next free: 1.192.
4. BR3 /27: 192 is a multiple of 32 → **172.16.1.192/27** (1.192 – 1.223). Next free: 1.224.
5. WAN /30s: 224, 228, 232 are multiples of 4 → **172.16.1.224/30, .228/30, .232/30**; 1.236/30 kept spare.
6. Loopbacks: reserve the aligned **172.16.1.240/28** and use .241–.244 as /32s.
7. Free: **172.16.2.0/23** (512 addresses, 50 % of the block) for the future data center.

**Step 3 — Resulting plan:**

| Segment | Network | Mask | First usable | Last usable | Broadcast | Gateway |
|---|---|---|---|---|---|---|
| HQ LAN | 172.16.0.0/24 | 255.255.255.0 | 172.16.0.1 | 172.16.0.254 | 172.16.0.255 | 172.16.0.1 |
| BR1 LAN | 172.16.1.0/25 | 255.255.255.128 | 172.16.1.1 | 172.16.1.126 | 172.16.1.127 | 172.16.1.1 |
| BR2 LAN | 172.16.1.128/26 | 255.255.255.192 | 172.16.1.129 | 172.16.1.190 | 172.16.1.191 | 172.16.1.129 |
| BR3 LAN | 172.16.1.192/27 | 255.255.255.224 | 172.16.1.193 | 172.16.1.222 | 172.16.1.223 | 172.16.1.193 |
| WAN HQ–BR1 | 172.16.1.224/30 | 255.255.255.252 | .225 (HQ) | .226 (BR1) | .227 | — |
| WAN HQ–BR2 | 172.16.1.228/30 | 255.255.255.252 | .229 (HQ) | .230 (BR2) | .231 | — |
| WAN HQ–BR3 | 172.16.1.232/30 | 255.255.255.252 | .233 (HQ) | .234 (BR3) | .235 | — |
| Spare link | 172.16.1.236/30 | 255.255.255.252 | — | — | — | — |
| Loopbacks | 172.16.1.240/28 | /32 each | .241 | .244 used (.245–.254 spare) | — | — |
| Growth | 172.16.2.0/23 | 255.255.254.0 | — | — | — | — |

### Interface assignments

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| HQ-R1 | Gi0/0 | 172.16.0.1/24 | HQ LAN |
| HQ-R1 | Gi0/1 | 172.16.1.225/30 | To BR1-R1 |
| HQ-R1 | Gi0/2 | 172.16.1.229/30 | To BR2-R1 |
| HQ-R1 | Gi0/3 | 172.16.1.233/30 | To BR3-R1 |
| HQ-R1 | Lo0 | 172.16.1.241/32 | Loopback |
| BR1-R1 | Gi0/0 / Gi0/1 / Lo0 | 172.16.1.1/25 / 172.16.1.226/30 / 172.16.1.242/32 | |
| BR2-R1 | Gi0/0 / Gi0/1 / Lo0 | 172.16.1.129/26 / 172.16.1.230/30 / 172.16.1.243/32 | |
| BR3-R1 | Gi0/0 / Gi0/1 / Lo0 | 172.16.1.193/27 / 172.16.1.234/30 / 172.16.1.244/32 | |
| PC-HQ | eth0 | 172.16.0.254/24, gw 172.16.0.1 | Last usable |
| PC-BR1 | eth0 | 172.16.1.126/25, gw 172.16.1.1 | Last usable |
| PC-BR2 | eth0 | 172.16.1.190/26, gw 172.16.1.129 | Last usable |
| PC-BR3 | eth0 | 172.16.1.222/27, gw 172.16.1.193 | Last usable |

## 6. VLAN Table

Not applicable — every LAN is a single routed segment on a router interface;
the lab focuses on Layer 3 address design. (In production, each LAN would be a
VLAN on an access switch.)

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR2-R1 | [configs/final/BR2-R1.cfg](configs/final/BR2-R1.cfg) |
| BR3-R1 | [configs/final/BR3-R1.cfg](configs/final/BR3-R1.cfg) |

Start from factory-default routers. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Design on paper first.** Without looking at Section 5, produce your own
plan from the requirements in Section 2, then compare. Pay attention to boundaries.

**Task 2 — Configure HQ-R1 interfaces.**

```text
interface GigabitEthernet0/0
 ip address 172.16.0.1 255.255.255.0
 no shutdown
interface GigabitEthernet0/1
 ip address 172.16.1.225 255.255.255.252
 no shutdown
interface GigabitEthernet0/2
 ip address 172.16.1.229 255.255.255.252
 no shutdown
interface GigabitEthernet0/3
 ip address 172.16.1.233 255.255.255.252
 no shutdown
interface Loopback0
 ip address 172.16.1.241 255.255.255.255
```

**Task 3 — Configure the branches** (BR2-R1 example):

```text
interface GigabitEthernet0/0
 ip address 172.16.1.129 255.255.255.192
 no shutdown
interface GigabitEthernet0/1
 ip address 172.16.1.230 255.255.255.252
 no shutdown
interface Loopback0
 ip address 172.16.1.243 255.255.255.255
ip route 0.0.0.0 0.0.0.0 172.16.1.229
```

**Task 4 — Routing at the hub.** Each branch LAN has a different prefix length,
so HQ-R1 needs one static route per LAN and per loopback:

```text
ip route 172.16.1.0 255.255.255.128 172.16.1.226
ip route 172.16.1.128 255.255.255.192 172.16.1.230
ip route 172.16.1.192 255.255.255.224 172.16.1.234
ip route 172.16.1.242 255.255.255.255 172.16.1.226
ip route 172.16.1.243 255.255.255.255 172.16.1.230
ip route 172.16.1.244 255.255.255.255 172.16.1.234
ip route 172.16.0.0 255.255.252.0 Null0
```

The Null0 route covers the whole /22. Because longest prefix match prefers every
more-specific route, it only catches traffic for **unassigned** space (for
example 172.16.2.50) and drops it at the hub instead of bouncing it between
routers once an Internet default route exists.

**Task 5 — Hosts.** VPCS example: `ip 172.16.1.190/26 172.16.1.129`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip interface brief` | All | Addresses match the plan; interfaces up/up |
| `show ip route connected` | HQ-R1 | `C 172.16.0.0/24`, `C 172.16.1.224/30`, `.228/30`, `.232/30` — different prefix lengths under one major network ("variably subnetted") |
| `show ip route static` | HQ-R1 | /25, /26, /27, /32 and the /22 Null0 route |
| `show ip route 172.16.1.150` | HQ-R1 | Longest match is 172.16.1.128/26 via 172.16.1.230 |
| `show ip route 172.16.2.50` | HQ-R1 | Matches only 172.16.0.0/22 → Null0 |
| PC-BR1 `ping 172.16.1.222`, `ping 172.16.0.254`, `ping 172.16.1.190` | Hosts | Last-usable addresses everywhere are reachable — masks and boundaries are correct |
| `ping 172.16.1.244 source 172.16.1.241` | HQ-R1 | Loopback host routes work |

## 10. Expected Output

Representative output:

```text
HQ-R1# show ip route | begin Gateway
Gateway of last resort is not set

      172.16.0.0/16 is variably subnetted, 16 subnets, 7 masks
S        172.16.0.0/22 is directly connected, Null0
C        172.16.0.0/24 is directly connected, GigabitEthernet0/0
L        172.16.0.1/32 is directly connected, GigabitEthernet0/0
S        172.16.1.0/25 [1/0] via 172.16.1.226
S        172.16.1.128/26 [1/0] via 172.16.1.230
S        172.16.1.192/27 [1/0] via 172.16.1.234
C        172.16.1.224/30 is directly connected, GigabitEthernet0/1
L        172.16.1.225/32 is directly connected, GigabitEthernet0/1
C        172.16.1.228/30 is directly connected, GigabitEthernet0/2
L        172.16.1.229/32 is directly connected, GigabitEthernet0/2
C        172.16.1.232/30 is directly connected, GigabitEthernet0/3
L        172.16.1.233/32 is directly connected, GigabitEthernet0/3
C        172.16.1.241/32 is directly connected, Loopback0
S        172.16.1.242/32 [1/0] via 172.16.1.226
S        172.16.1.243/32 [1/0] via 172.16.1.230
S        172.16.1.244/32 [1/0] via 172.16.1.234
```

```text
PC-BR1> ping 172.16.1.222
84 bytes from 172.16.1.222 icmp_seq=1 ttl=61 time=3.412 ms
84 bytes from 172.16.1.222 icmp_seq=2 ttl=61 time=2.987 ms
```

(TTL 61 = 64 − 3 routers: BR1-R1, HQ-R1, BR3-R1.)

## 11. Troubleshooting Scenarios

**Fault A — Overlapping allocation (small-first mistake)**

- *Break it:* on BR3-R1 configure Gi0/0 as `172.16.1.161 255.255.255.224` (subnet 172.16.1.160/27, as if /27 had been placed right after BR1 before BR2 was sized), which overlaps BR2's 172.16.1.128/26.
- *Symptoms:* IOS accepts it (the overlap is on another router). Pings from HQ to 172.16.1.170 reach BR2 rather than BR3; PC-BR3 re-addressed into .160/27 cannot be reached reliably.
- *Diagnose:* `show ip route 172.16.1.170` on HQ-R1 → 172.16.1.128/26 via BR2; compare with BR3's `show ip interface brief`. Write both ranges out: .128–.191 contains .160–.191.
- *Root cause:* a block was placed without checking it against existing allocations.
- *Fix:* restore BR3's LAN to 172.16.1.192/27 as designed.

**Fault B — Wrong mask on the hub's static route**

- *Break it:* on HQ-R1 replace the BR2 route with `ip route 172.16.1.128 255.255.255.128 172.16.1.230` (/25 instead of /26).
- *Symptoms:* BR2 still works (the /26 is inside the /25), BR3 still works (its /27 is more specific). Hidden fault: traffic to 172.16.1.192/27 would follow the /25 to BR2 if BR3's route were removed, and unused space is no longer dropped at the hub.
- *Diagnose:* `show ip route static`; `show ip route 172.16.1.200` after `shutdown` on Gi0/3.
- *Root cause:* static route mask does not match the designed prefix.
- *Fix:* restore `255.255.255.192`.

**Fault C — Host mask longer than designed**

- *Break it:* PC-BR1 `ip 172.16.1.126/26 172.16.1.1`.
- *Symptoms:* PC-BR1 cannot reach anything off-LAN; its gateway 172.16.1.1 is in 172.16.1.0/26 while the PC is now in 172.16.1.64/26.
- *Diagnose:* `show ip` on the PC; compare with BR1-R1 `show ip interface Gi0/0` (/25).
- *Fix:* restore /25.

## 12. Final Solution

The /22 is split into /24, /25, /26 and /27 LANs, three /30 links and four /32
loopbacks, using 496 of 1024 addresses and leaving the aligned 172.16.2.0/23
for growth. Branches use a default route to the hub; the hub has per-prefix
static routes plus a /22 discard route. Configs:
[HQ-R1.cfg](configs/final/HQ-R1.cfg) · [BR1-R1.cfg](configs/final/BR1-R1.cfg) ·
[BR2-R1.cfg](configs/final/BR2-R1.cfg) · [BR3-R1.cfg](configs/final/BR3-R1.cfg).

## 13. Lessons Learned

- Largest-first allocation on block-size boundaries prevents overlap and fragmentation.
- IOS detects overlaps only between interfaces of the **same** router; plans must be checked on paper or in an IPAM tool.
- Test the **last** usable address of each subnet — it is the first to fail when a mask is wrong.
- Keep links and loopbacks in their own aligned ranges so they can be summarised or filtered easily.
- A Null0 discard route for the aggregate is a cheap insurance policy against routing loops for unused space.

> **ملاحظة:** في VLSM ابدأ دائماً بالشبكة الأكبر، وتأكد أن عنوان بداية كل شبكة هو مضاعف لحجم كتلتها.

## 14. Cleanup and Reset

1. **Keep your design worksheet** (the VLSM allocation table) — it is reused in Labs 05-02 and 05-03.
2. **Reset the routers.** This lab has no `configs/initial`; the starting point is a blank router. On
   HQ-R1, BR1-R1, BR2-R1 and BR3-R1 run `write erase` and `reload` (answer `no` to *Save?*). If you only
   want to redo the design, remove the static routes (`no ip route ...`) and interface addresses
   (`no ip address`) instead.
3. **Reset the hosts.** VPCS: `clear ip` and restart the node.
4. **Emulator project.** GNS3: delete the project (GUI or `python3 tools/gns3_launcher.py`) or rebuild it
   with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and
   delete the lab. Packet Tracer: close without saving.
