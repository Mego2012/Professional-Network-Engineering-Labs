# Lab 18-03 — VRRPv3 Gateways and FHRP Troubleshooting: Group, VIP, Version, Tracking and Preemption

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-18-03-vrrpv3-fhrp-troubleshooting` |
| Track / Module | CCNA — [18 First Hop Redundancy Protocols](../../README.md) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 with the VRRPv3 CLI and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free). 6 nodes — one more than CML-Free. No Packet Tracer (no VRRP) |
| Exam mapping | CCNA 200-301 v1.1 — 3.5; CCNA 200-301 v2.0 — 3.4, 2.4 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Configure and read VRRPv3 (`fhrp version vrrp v3`, `vrrp <id> address-family ipv4`) and compare it with HSRP on the same routers.
- Troubleshoot first-hop redundancy from a written design and five user/monitoring alerts, using only `show` output, logs and failover drills.
- Recognise the **dual-master / dual-active** pattern and trace it to its cause: group number, protocol version or VIP mismatch.
- Find out why tracking "does nothing": a decrement that cannot cross the peer's priority, and a peer with preemption disabled.
- Prove the repaired design with a documented failover drill for every VLAN.

## 2. Scenario

A branch is half-way through replacing HSRP with the open-standard VRRPv3 so that a
second router vendor can be introduced later. VLANs 10 and 20 have been migrated;
the management VLAN 99 still runs HSRPv2 until the next change window. A contractor
did the migration and left. The operations team has collected these alerts:

| Alert | Detail |
|---|---|
| A1 | PC10 users report short, random outages; the ARP entry for 10.0.10.1 on PC10 changes MAC address. |
| A2 | Monitoring flags R1 as VRRP **master** in VLAN 20, although R2 is the designed master. |
| A3 | The NMS reports **two** HSRP active routers for VLAN 99, and SW1's ARP entry for its gateway 10.0.99.1 keeps changing MAC address. |
| A4 | Failover drill: R1's uplink was shut — VLAN 10 stayed on R1 and lost the servers. |
| A5 | Failover drill: R2's uplink was shut — VLAN 20 stayed on R2 and lost the servers. |

Design specification (source of truth):

| Item | Intended |
|---|---|
| VLAN 10 | VRRPv3 group **10**, VIP **10.0.10.1**, R1 master (priority 120), R2 backup (100) |
| VLAN 20 | VRRPv3 group **20**, VIP **10.0.20.1**, R2 master (priority 120), R1 backup (100) |
| VLAN 99 | HSRP **version 2** group 99, VIP 10.0.99.1, R1 active (110), R2 standby (100) |
| Preemption | Enabled on every router in every group, minimum delay 30 s |
| Tracking | Track 1 = route 10.0.100.0/24 (servers) learned over the router's own uplink; VRRP decrement 30, HSRP decrement 20 — any loss must move the VLAN |
| Return path | OSPF cost 10 on the subinterface where the router is master/active, 100 where it is backup/standby |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1, R2 | Router-on-a-stick gateways, VRRPv3 + HSRPv2 | Cisco IOSv 15.9 | 2 |
| CORE | Head-office router, server LAN 10.0.100.0/24 | Cisco IOSv 15.9 | 1 |
| SW1 | Access switch, management SVI in VLAN 99 | Cisco IOSvL2 15.2 | 1 |
| PC10, PC20 | Test hosts | VPCS or Alpine Linux | 2 |

Licensing and images: IOSv/IOSvL2 are CML reference-platform images; GNS3/EVE-NG need
legally obtained images. The VRRPv3 CLI (`fhrp version vrrp v3`) is available on
IOSv 15.x and on IOS XE (IOL-XE in CML-Free, Catalyst 8000V); if your image rejects
it, use the classic VRRPv2 syntax shown in the module README — the faults and the
troubleshooting method are identical. CML-Free allows 5 nodes: drop PC20 (the VLAN 20
faults are visible in `show vrrp`). Packet Tracer has no VRRP.

## 4. Topology

```mermaid
flowchart TB
    CORE["CORE — RID 10.0.0.3<br/>Lo100 10.0.100.1/24 (servers)"]
    CORE -- "Gi0/0 .2 — 10.255.13.0/30 — Gi0/1 .1" --- R1
    CORE -- "Gi0/1 .2 — 10.255.23.0/30 — Gi0/1 .1" --- R2
    R1["R1 — RID 10.0.0.1<br/>VRRP 10 master (120)<br/>VRRP 20 backup (100)<br/>HSRP 99 active (110)"] -- "Gi0/0 trunk 10,20,99 — Gi0/0" --- SW1
    R2["R2 — RID 10.0.0.2<br/>VRRP 10 backup (100)<br/>VRRP 20 master (120)<br/>HSRP 99 standby (100)"] -- "Gi0/0 trunk 10,20,99 — Gi0/1" --- SW1
    SW1["SW1<br/>SVI Vlan99 10.0.99.11<br/>GW 10.0.99.1"] -- "Gi0/2 VLAN 10" --- PC10["PC10 10.0.10.10<br/>GW 10.0.10.1"]
    SW1 -- "Gi0/3 VLAN 20" --- PC20["PC20 10.0.20.10<br/>GW 10.0.20.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | FHRP (design) | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | — | Router ID |
| R1 | Gi0/0.10 | 10.0.10.2/24 | VRRP 10, prio 120, VIP .1 | VLAN 10, OSPF cost 10 |
| R1 | Gi0/0.20 | 10.0.20.2/24 | VRRP 20, prio 100, VIP .1 | VLAN 20, OSPF cost 100 |
| R1 | Gi0/0.99 | 10.0.99.2/24 | HSRPv2 99, prio 110, VIP .1 | VLAN 99, OSPF cost 10 |
| R1 | Gi0/1 | 10.255.13.1/30 | — | Uplink to CORE Gi0/0 |
| R2 | Lo0 | 10.0.0.2/32 | — | Router ID |
| R2 | Gi0/0.10 | 10.0.10.3/24 | VRRP 10, prio 100, VIP .1 | VLAN 10, OSPF cost 100 |
| R2 | Gi0/0.20 | 10.0.20.3/24 | VRRP 20, prio 120, VIP .1 | VLAN 20, OSPF cost 10 |
| R2 | Gi0/0.99 | 10.0.99.3/24 | HSRPv2 99, prio 100, VIP .1 | VLAN 99, OSPF cost 100 |
| R2 | Gi0/1 | 10.255.23.1/30 | — | Uplink to CORE Gi0/1 |
| CORE | Lo0 / Lo100 | 10.0.0.3/32 / 10.0.100.1/24 | — | Router ID / tracked server prefix |
| CORE | Gi0/0 / Gi0/1 | 10.255.13.2/30 / 10.255.23.2/30 | — | To R1 / to R2 |
| SW1 | Vlan99 | 10.0.99.11/24, default gateway 10.0.99.1 | — | Management (test host for VLAN 99) |
| PC10 / PC20 | eth0 | 10.0.10.10/24 gw .1 / 10.0.20.10/24 gw .1 | — | Hosts |

Virtual MACs to expect: VRRP group 10 `0000.5e00.010a`, VRRP group 20 `0000.5e00.0114`,
HSRPv2 group 99 `0000.0c9f.f063` (HSRPv1 would be `0000.0c07.ac63`).

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports (SW1) |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (VRRP 10) | Gi0/2; trunks Gi0/0, Gi0/1 |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 (VRRP 20) | Gi0/3; trunks Gi0/0, Gi0/1 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 (HSRPv2 99) | SVI Vlan99; trunks Gi0/0, Gi0/1 |
| 999 | NATIVE-UNUSED | — | — | Native VLAN of both trunks |
| 666 | BLACKHOLE | — | — | Gi1/0–Gi1/3 (shutdown) |

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| CORE | [configs/initial/CORE.cfg](configs/initial/CORE.cfg) | [configs/final/CORE.cfg](configs/final/CORE.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

CORE and SW1 have no faults. Machine-readable topology: [lab.yaml](lab.yaml). Do not
open the final configs or section 11 before you have a written hypothesis for every alert.

## 8. Implementation Steps

**Task 1 — Build and baseline.** Load the initial configs, set the PCs
(`ip 10.0.10.10/24 10.0.10.1`, `ip 10.0.20.10/24 10.0.20.1`) and wait one minute.
Collect from **both** gateways:

```text
show vrrp brief
show vrrp
show standby brief
show track
show ip route ospf
```

**Task 2 — Build the comparison table.** For every VLAN write one row per router:
group number, protocol and version, VIP, configured and current priority, preemption,
state, virtual MAC. Mark every cell that differs from the design specification.
Mismatches between the two routers of the **same** VLAN are the first suspects.

**Task 3 — Dual master / dual active first.** Two masters (or two actives) in one VLAN
means the routers do not hear each other. Work through the checklist: same protocol,
same **version**, same **group number**, same VIP, VLAN allowed on both trunks
(`show interfaces trunk` on SW1). Use the hosts as witnesses:

```text
PC10> arp
SW1# show mac address-table vlan 10
SW1# show ip arp 10.0.99.1
```

**Task 4 — Correct VRRPv3 configuration.** Renumbering a VRRPv3 group means removing
and re-creating it under the interface:

```text
R2(config)# interface GigabitEthernet0/0.10
R2(config-if)# no vrrp 11 address-family ipv4
R2(config-if)# vrrp 10 address-family ipv4
R2(config-if-vrrp)# address 10.0.10.1 primary
R2(config-if-vrrp)# track 1 decrement 30
R2(config-if-vrrp)# preempt delay minimum 30
R2(config-if-vrrp)# exit-vrrp
```

**Task 5 — Failover drills (tracking).** For each VLAN, shut the **master's uplink**
(`interface Gi0/1` → `shutdown`) and watch, on both routers:

```text
show track 1
show vrrp brief
show vrrp | include Priority|Track|State|Preempt
```

The VLAN must move to the other router within ~40 s (OSPF dead interval, then the
VRRP master-down interval), and move back 30 s after `no shutdown`. If it does not,
compare: *master's current priority* vs *backup's priority* vs *backup's preemption*.

**Task 6 — VLAN 99 (HSRP).** Run the same drill for VLAN 99 and test management access
from a PC: `ping 10.0.99.11` from PC10 must succeed continuously.

**Task 7 — Acceptance.** Fill the comparison table again: no differences from the
design specification; every drill passes; PC10 and PC20 can ping 10.0.100.1.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show vrrp brief` | R1 | Gi0/0.10 grp 10 prio 120 `MASTER`; Gi0/0.20 grp 20 prio 100 `BACKUP`, master 10.0.20.3; VIPs .1 |
| `show vrrp brief` | R2 | The mirror image; no group 11 anywhere |
| `show vrrp` | R1, R2 | Virtual MACs `0000.5e00.010a` / `0000.5e00.0114`, `Preemption enabled`, `Track object 1 state Up decrement 30` |
| `show standby brief` | R1, R2 | Group 99 active R1 / standby R2 on both; `show standby` shows `(version 2)` on both |
| `show track 1` | R1, R2 | `IP route 10.0.100.0 255.255.255.0 reachability`, Up, tracked by VRRP 10, VRRP 20 and HSRP 99 |
| `arp` (VPCS) | PC10 | 10.0.10.1 → `00:00:5e:00:01:0a`, stable |
| `show mac address-table address 0000.0c9f.f063` | SW1 | VLAN 99 virtual MAC learned only on Gi0/0 (R1) |
| Drill: shut R1 Gi0/1 | R1, R2 | R1 group 10 priority 120 → 90; R2 becomes master for VLAN 10 |
| Drill: shut R2 Gi0/1 | R1, R2 | R2 group 20 priority 120 → 90; R1 becomes master for VLAN 20 |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show vrrp brief
  Interface          Grp  A-F Pri  Time Own Pre State   Master addr/Group addr
  Gi0/0.10            10 IPv4 120     0  N   Y  MASTER  10.0.10.2(local) 10.0.10.1
  Gi0/0.20            20 IPv4 100  3609  N   Y  BACKUP  10.0.20.3 10.0.20.1
```

```text
R1# show vrrp interface GigabitEthernet0/0.10
GigabitEthernet0/0.10 - Group 10 - Address-Family IPv4
  State is MASTER
  State duration 4 mins 11.420 secs
  Virtual IP address is 10.0.10.1
  Virtual MAC address is 0000.5E00.010A
  Advertisement interval is 1000 msec
  Preemption enabled, delay min 30 secs
  Priority is 120
    Track object 1 state UP decrement 30
  Master Router is 10.0.10.2 (local), priority is 120
  Master Advertisement interval is 1000 msec (learned)
  Master Down interval is unknown
```

During the R1 uplink drill:

```text
R1#
%TRACK-6-STATE: 1 ip route 10.0.100.0/24 reachability Up -> Down
%VRRP-6-STATE: GigabitEthernet0/0.10 IPv4 group 10 state MASTER -> BACKUP
R2#
%VRRP-6-STATE: GigabitEthernet0/0.10 IPv4 group 10 state BACKUP -> MASTER
```

```text
R2# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/0.99    99   100 P Standby 10.0.99.2       local           10.0.99.1
```

## 11. Troubleshooting Scenarios

The five faults below are all present in `configs/initial/`. Suggested order: dual
master/active faults first (they affect users right now), then latent faults found by drills.

**Fault 1 — VRRP group number mismatch in VLAN 10 (A1)**

- *Symptoms:* `show vrrp brief` shows R1 `MASTER` for group 10 **and** R2 `MASTER` for group 11, both with VIP 10.0.10.1. PC10's ARP entry for 10.0.10.1 alternates between `0000.5e00.010a` and `0000.5e00.010b`; the routers may log duplicate-address messages for 10.0.10.1.
- *Diagnose:* compare the `Grp` column on both routers; the different virtual MACs (last byte = group number) confirm two separate virtual routers on one VLAN.
- *Root cause:* R2 Gi0/0.10 is configured with `vrrp 11` instead of `vrrp 10`. Routers ignore advertisements for VRIDs they do not have, so each one is alone in its group.
- *Fix:* on R2 remove `vrrp 11 address-family ipv4` and create group 10 (Task 4).

**Fault 2 — VIP mismatch in VLAN 20 (A2)**

- *Symptoms:* `show vrrp` on R1 lists `Virtual IP address is 10.0.20.254` for group 20 while R2 lists 10.0.20.1. RFC 5798 tells a router to log advertisements whose address list differs from its own; depending on the release, R1 either treats R2's advertisements as invalid and also becomes **MASTER** (for the wrong address — alert A2), or stays BACKUP with the wrong VIP. Either way, a failover to R1 cannot serve hosts that use 10.0.20.1.
- *Diagnose:* `show vrrp | include Group|Virtual IP|State` on both routers; `show logging | include VRRP`.
- *Root cause:* `address 10.0.20.254 primary` on R1 Gi0/0.20.
- *Fix:* under `vrrp 20 address-family ipv4` on R1: `no address 10.0.20.254 primary`, `address 10.0.20.1 primary`.

**Fault 3 — HSRP version mismatch in VLAN 99 (A3)**

- *Symptoms:* `show standby brief` shows `Active` with `Standby unknown` on **both** routers. SW1's ARP entry for its gateway 10.0.99.1 alternates between `0000.0c9f.f063` (R1) and `0000.0c07.ac63` (R2). Day-to-day management traffic still works because both "active" routers forward — the damage is latent: there is no standby, so in the VLAN 99 drill R1 lowers its priority but stays active (it hears no peer to hand over to), and SW1 keeps sending to a router that has lost the servers.
- *Diagnose:* `show standby Gi0/0.99 99 | include version|MAC` → R1 `(version 2)`, R2 `(version 1)`. v1 uses 224.0.0.2 and v2 uses 224.0.0.102; the routers never hear each other.
- *Root cause:* `standby version 2` missing on R2 Gi0/0.99.
- *Fix:* R2 Gi0/0.99 → `standby version 2` (brief group restart). Later, migrate VLAN 99 to VRRPv3 like the other VLANs.

**Fault 4 — Tracking decrement too small in VLAN 10 (A4)**

- *Symptoms:* after Fault 1 is fixed, the drill on R1's uplink still fails. `show track 1` on R1 shows the object Down, `show vrrp` shows R1 priority **110** and state MASTER; R2 (100) stays BACKUP.
- *Diagnose:* `show vrrp interface Gi0/0.10 | include Priority|Track` → `Track object 1 state DOWN decrement 10`. 120 − 10 = 110 > 100.
- *Root cause:* `track 1 decrement 10` instead of 30 on R1 group 10.
- *Fix:* `track 1 decrement 30` (priority 90 when the route is lost). Rule: decrement > (own priority − peer priority).

**Fault 5 — Backup without preemption in VLAN 20 (A5)**

- *Symptoms:* after Fault 2 is fixed, the drill on R2's uplink fails: R2's priority correctly drops to 90 (`show vrrp` on R2), R1 has 100, yet R1 stays BACKUP.
- *Diagnose:* `show vrrp brief` on R1 → `Pre` column `N` for group 20; `show vrrp` → `Preemption disabled`.
- *Root cause:* `no preempt` on R1 group 20. VRRP preempts by default, so someone disabled it explicitly. A backup without preemption accepts a lower-priority master forever; tracking on the master cannot help.
- *Fix:* under `vrrp 20 address-family ipv4` on R1: `preempt delay minimum 30`.

## 12. Final Solution

| Fault | Device | Wrong | Right |
|---|---|---|---|
| 1 | R2 Gi0/0.10 | `vrrp 11 address-family ipv4` | `vrrp 10 address-family ipv4` |
| 2 | R1 Gi0/0.20 | `address 10.0.20.254 primary` | `address 10.0.20.1 primary` |
| 3 | R2 Gi0/0.99 | HSRP version 1 (default) | `standby version 2` |
| 4 | R1 Gi0/0.10 | `track 1 decrement 10` | `track 1 decrement 30` |
| 5 | R1 Gi0/0.20 | `no preempt` | `preempt delay minimum 30` |

Each VLAN has exactly one master/active router, both routers agree on group, version
and VIP, and the loss of a router's uplink moves its VLANs to the peer. Configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [CORE](configs/final/CORE.cfg) ·
[SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- "Two masters / two actives" always means the routers do not hear each other: compare protocol, version, group number, authentication and the trunk before anything else.
- The last byte(s) of the virtual MAC encode the group number and the protocol version — reading the MAC in an ARP table often identifies the fault immediately.
- VIP mismatches can stay hidden until a failover; always compare the VIP on every member.
- Tracking needs three things: an object that really fails, a decrement that crosses the peer's priority, and preemption on the peer. Test it with a drill — never assume.
- VRRP preempts by default; HSRP does not. During migrations, check defaults explicitly in `show` output.

> **ملاحظة:** وجود راوترين Master أو Active في نفس الـ VLAN يعني أنهما لا يسمعان بعضهما: قارن رقم المجموعة والإصدار والـ VIP والمصادقة وقائمة الـ VLAN المسموحة على الـ Trunk.

## 14. Cleanup and Reset

1. Stop any debug: `undebug all` on both routers; `no shutdown` any uplink left down after a drill.
2. To repeat the lab, push the faulty state again: `python3 tools/gns3_lab.py build ccna/18-first-hop-redundancy/labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting --replace --start --push-configs --configs initial` (GNS3), or re-import a CML export created with `--configs initial`.
3. To reuse R1/R2: remove the groups (`no vrrp 10 address-family ipv4`, `no vrrp 20 address-family ipv4`, `no standby 99`), then `no fhrp version vrrp v3`, `no track 1`, the subinterfaces and `no router ospf 1`.
4. Full reset: `write erase` and `reload` without saving on all routers and SW1 (SW1 also `delete flash:vlan.dat`); `clear ip` on the PCs. Delete the GNS3 project or Stop → Wipe → Delete the CML lab.
