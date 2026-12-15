# Lab 18-01 — HSRP Active/Standby Gateway: Virtual MAC, Preemption, Version 2 and Failover

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-18-01-hsrp-active-standby` |
| Track / Module | CCNA — [18 First Hop Redundancy Protocols](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 3.5; CCNA 200-301 v2.0 — 3.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Explain, by observing it, why a single default gateway is a single point of failure.
- Configure an HSRP group with a virtual IP address that two routers share.
- Identify the active and standby routers, the virtual MAC address and the role of priority.
- Measure a failover with a continuous ping, first with default timers and then with tuned timers.
- Show that HSRP does not preempt by default, then enable preemption.
- Migrate the group from HSRPv1 to HSRPv2 and explain why the virtual MAC changes.

## 2. Scenario

A small office has one user VLAN (VLAN 10, 10.0.10.0/24) and, until now, one router.
After a 2-hour outage caused by a failed power supply, the company bought a second
router. Both routers connect to the same access switch and to the head-office core
router. Management wants the office to survive the loss of either router **without
reconfiguring a single PC**, and expects the primary router to take its role back
automatically after a repair. The DHCP scope already hands out 10.0.10.1 as gateway —
that address must become the virtual gateway.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2 | HSRP gateways | Cisco IOSv 15.9 | 2911 (or ISR4331, see note) | 2 |
| CORE | Upstream router with server LAN | Cisco IOSv 15.9 | 2911 | 1 |
| SW1 | Access switch VLAN 10 | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1 | Test host | VPCS or Alpine Linux | PC-PT | 1 |

Licensing and images: IOSv and IOSvL2 are CML reference-platform images; GNS3/EVE-NG
need legally obtained images. With five nodes the lab fits **CML-Free**
(`python3 tools/cml_lab.py export … --profile free` rewrites the routers to IOL-XE and
the switch to IOL-L2, renaming `GigabitEthernet0/N` to `EthernetX/Y`). VPCS is free;
Packet Tracer 8.x is free with a Networking Academy account.

> **Packet Tracer mapping:** a 2911 uses `Gi0/0`–`Gi0/2` exactly like IOSv. On an ISR4331
> use `Gi0/0/0`–`Gi0/0/2`. Packet Tracer supports `standby version 2`, `priority`,
> `preempt` and `timers`; its `show standby` output is shorter than IOSv's.

## 4. Topology

```mermaid
flowchart TB
    CORE["CORE — RID 10.0.0.3<br/>Lo100 10.0.100.1/24 (servers)"]
    CORE -- "Gi0/0 .2 — 10.255.13.0/30 — Gi0/1 .1" --- R1
    CORE -- "Gi0/1 .2 — 10.255.23.0/30 — Gi0/1 .1" --- R2
    R1["R1 — RID 10.0.0.1<br/>Gi0/0 10.0.10.2<br/>HSRP prio 110 (Active)"] -- "Gi0/0 — Gi0/0" --- SW1
    R2["R2 — RID 10.0.0.2<br/>Gi0/0 10.0.10.3<br/>HSRP prio 100 (Standby)"] -- "Gi0/0 — Gi0/1" --- SW1
    SW1["SW1 — VLAN 10<br/>10.0.10.0/24<br/>VIP 10.0.10.1"] -- "Gi0/2" --- PC1["PC1 10.0.10.10<br/>GW 10.0.10.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.0.10.2/24 | VLAN 10 (SW1 Gi0/0), HSRP group 10 |
| R1 | Gi0/1 | 10.255.13.1/30 | Uplink to CORE Gi0/0 |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.0.10.3/24 | VLAN 10 (SW1 Gi0/1), HSRP group 10 |
| R2 | Gi0/1 | 10.255.23.1/30 | Uplink to CORE Gi0/1 |
| HSRP group 10 | Virtual IP | **10.0.10.1** | Default gateway of VLAN 10 |
| CORE | Loopback0 | 10.0.0.3/32 | Router ID |
| CORE | Loopback100 | 10.0.100.1/24 | Simulated server LAN (ping target) |
| CORE | Gi0/0 | 10.255.13.2/30 | To R1 |
| CORE | Gi0/1 | 10.255.23.2/30 | To R2 |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | Test host |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports (SW1) |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (HSRP VIP) | Gi0/0 (R1), Gi0/1 (R2), Gi0/2 (PC1) |
| 666 | BLACKHOLE | — | — | Gi0/3, Gi1/0–Gi1/3 (shutdown) |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| CORE | [configs/final/CORE.cfg](configs/final/CORE.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Start every router from a blank
configuration; load SW1 and CORE from their final configs because they are not the
subject of this lab.

## 8. Implementation Steps

**Task 1 — Base addressing and OSPF.** Configure Loopback0, Gi0/0 and Gi0/1 on R1 and
R2 from section 5, and the `router ospf 1` block from the final configs (LAN passive,
uplink point-to-point). Verify that CORE has two equal-cost routes to 10.0.10.0/24:

```text
CORE# show ip route 10.0.10.0
  Routing entry for 10.0.10.0/24
  Known via "ospf 1", distance 110, metric 11, type intra area
  * 10.255.23.1, from 10.0.0.2, via GigabitEthernet0/1
    10.255.13.1, from 10.0.0.1, via GigabitEthernet0/0
```

**Task 2 — Show the problem.** Configure PC1 with gateway 10.0.10.2 (R1's real
address): VPCS `ip 10.0.10.10/24 10.0.10.2`. Start `ping 10.0.100.1 -t`, then shut
R1 Gi0/0. The ping never recovers although R2 is healthy. Restore R1 Gi0/0 and set the
real design gateway: `ip 10.0.10.10/24 10.0.10.1`.

**Task 3 — HSRPv1 with default settings.** On both routers:

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)#  standby 10 ip 10.0.10.1
R1(config-if)#  standby 10 priority 110
R2(config)# interface GigabitEthernet0/0
R2(config-if)#  standby 10 ip 10.0.10.1
```

`show standby brief` on R1 should show `Active`, on R2 `Standby`. If R2 was configured
first it may become active — HSRP does not preempt by default (see Task 6).

**Task 4 — Find the virtual MAC.** `show standby` on R1 lists
`Active virtual MAC address is 0000.0c07.ac0a` (HSRPv1, group 10 = 0x0a). On PC1
run `ping 10.0.10.1` then `arp` (VPCS; on Linux `ip neigh`): the gateway resolves to the
virtual MAC. On SW1, `show mac address-table address 0000.0c07.ac0a` shows it on Gi0/0.

**Task 5 — Failover with default timers.** On PC1 run `ping 10.0.100.1 -t`. Shut
R1 Gi0/0 and count the lost replies (expect roughly 8–10, the 10 s hold time). Watch
R2's console for `%HSRP-5-STATECHANGE: … Standby -> Active` and check on SW1 that the
virtual MAC has moved to Gi0/1.

**Task 6 — Recovery without and with preemption.** `no shutdown` R1 Gi0/0. R1 becomes
**Standby**, not Active, even with priority 110. Enable preemption on both routers
(on R2 it protects against the reverse case):

```text
R1(config-if)# standby 10 preempt
R2(config-if)# standby 10 preempt
```

R1 takes over within a hello interval. In production, add `delay minimum 30` so the
router has its routing table before it attracts traffic (used in Lab 18-02).

**Task 7 — Migrate to HSRPv2.** HSRPv2 supports more groups, IPv6 and a different
multicast address (224.0.0.102). The versions do not talk to each other, so change both
routers back to back:

```text
R2(config-if)# standby version 2
R1(config-if)# standby version 2
```

During the seconds between the two commands both routers are active — plan the change
in a maintenance window. Afterwards the virtual MAC is `0000.0c9f.f00a`; the new active
router announces it by gratuitous ARP, so PC1 updates its ARP entry without intervention.

**Task 8 — Faster failover.** On both routers `standby 10 timers 1 3` and
`standby 10 name GW-VLAN10`. Repeat Task 5: the loss drops to about 2–3 pings.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show standby brief` | R1, R2 | R1 `110 P Active`, R2 `100 P Standby`, VIP 10.0.10.1 on both |
| `show standby GigabitEthernet0/0 10` | R1 | Version 2, virtual MAC `0000.0c9f.f00a`, hello 1 / hold 3, preemption enabled, standby router 10.0.10.3 |
| `arp` (VPCS) / `ip neigh` (Linux) | PC1 | 10.0.10.1 maps to the virtual MAC, not to R1's real MAC |
| `show mac address-table address 0000.0c9f.f00a` | SW1 | Virtual MAC learned on the port toward the active router |
| `ping 10.0.100.1 -t` while shutting R1 Gi0/0 | PC1 | Gateway survives the loss of the active router |
| `show ip route 10.0.10.0` | CORE | Return path: ECMP via R1 and R2 while both are up, single path via R2 after R1's LAN fails |
| `show ip ospf neighbor` | CORE | R1 and R2 `FULL/  -` on the point-to-point uplinks |

## 10. Expected Output

Representative output (timers, MACs of real interfaces and counters will differ):

```text
R1# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/0       10   110 P Active  local           10.0.10.3       10.0.10.1
```

```text
R1# show standby GigabitEthernet0/0 10
GigabitEthernet0/0 - Group 10 (version 2)
  State is Active
    5 state changes, last state change 00:02:41
  Virtual IP address is 10.0.10.1
  Active virtual MAC address is 0000.0c9f.f00a (MAC In Use)
    Local virtual MAC address is 0000.0c9f.f00a (v2 default)
  Hello time 1 sec, hold time 3 sec
    Next hello sent in 0.512 secs
  Preemption enabled
  Active router is local
  Standby router is 10.0.10.3, priority 100 (expires in 2.624 sec)
  Priority 110 (configured 110)
  Group name is "GW-VLAN10" (cfgd)
```

Failover seen from PC1 (VPCS, hello 1 s / hold 3 s):

```text
PC1> ping 10.0.100.1 -t
84 bytes from 10.0.100.1 icmp_seq=14 ttl=254 time=2.311 ms
84 bytes from 10.0.100.1 icmp_seq=15 ttl=254 time=1.904 ms
10.0.100.1 icmp_seq=16 timeout
10.0.100.1 icmp_seq=17 timeout
84 bytes from 10.0.100.1 icmp_seq=18 ttl=254 time=3.812 ms
```

```text
R2#
%HSRP-5-STATECHANGE: GigabitEthernet0/0 Grp 10 state Standby -> Active
```

```text
SW1# show mac address-table address 0000.0c9f.f00a
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0000.0c9f.f00a    DYNAMIC     Gi0/1
```

## 11. Troubleshooting Scenarios

**Fault A — Primary never comes back**

- *Break it:* on R1 `no standby 10 preempt`; shut and re-enable R1 Gi0/0.
- *Symptoms:* R1 shows `110   Standby`, R2 stays `Active` indefinitely.
- *Diagnose:* `show standby brief` — the `P` flag is missing on R1; `show standby` says `Preemption disabled`.
- *Root cause:* HSRP elects by priority only when no active router exists; taking the role back needs preemption on the higher-priority router.
- *Fix:* `standby 10 preempt` on R1.

**Fault B — Both routers active (version mismatch)**

- *Break it:* on R2 `standby version 1`.
- *Symptoms:* both routers report `Active` and `Standby router is unknown`; SW1 logs MAC flapping or the VIP appears with two different MACs (`0000.0c9f.f00a` and `0000.0c07.ac0a`); PC1's ARP entry for 10.0.10.1 changes.
- *Diagnose:* `show standby` on both: `Group 10 (version 2)` vs `Group 10 (version 1)`. v1 hellos go to 224.0.0.2, v2 hellos to 224.0.0.102 — neither router hears the other.
- *Fix:* `standby version 2` on R2.

**Fault C — Mismatched timers**

- *Break it:* on R2 `standby 10 timers 5 15`.
- *Symptoms:* the group still works, but `show standby` on R2 shows `Hello time 1 sec, hold time 3 sec` *learned* from the active router while its configured values differ; after a failover to R2, the other members learn R2's slower timers.
- *Diagnose:* `show running-config interface Gi0/0` on both routers; `show standby` ("configured" vs "learned").
- *Root cause:* non-active routers use the active router's timers; the inconsistency only shows after a role change.
- *Fix:* configure identical timers on all members (`standby 10 timers 1 3`).

**Fault D — Gateway configured as a real address**

- *Break it:* on PC1 `ip 10.0.10.10/24 10.0.10.2`.
- *Symptoms:* everything works until R1 fails; then PC1 loses connectivity although HSRP failed over correctly.
- *Diagnose:* `show ip` on VPCS — gateway is not the VIP.
- *Fix:* hosts (and the DHCP option 3) must use the VIP 10.0.10.1.

## 12. Final Solution

R1 and R2 run HSRPv2 group 10 on Gi0/0 with VIP 10.0.10.1 (virtual MAC
`0000.0c9f.f00a`). R1 has priority 110 and both routers preempt, so R1 is active
whenever it is up. Hello 1 s / hold 3 s gives a failover of about 3 s. OSPF advertises
10.0.10.0/24 from both routers to CORE, which provides the return path.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[CORE](configs/final/CORE.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- The hosts' gateway must be the **VIP**; HSRP cannot protect a host configured with a real router address.
- The virtual MAC is what makes failover transparent; gratuitous ARP moves it on the switches.
- HSRP preemption is **off by default** — configure it on the intended primary, or it stays standby after any reload.
- HSRPv1 and v2 do not interoperate; changing the version changes the virtual MAC and briefly causes dual active.
- Failover time is the hold time plus upstream routing convergence; tune both together.

> **ملاحظة:** الـ Preempt في HSRP معطّل افتراضياً؛ بدون تفعيله لن يستعيد الراوتر صاحب الأولوية الأعلى دور Active بعد إعادة تشغيله.

## 14. Cleanup and Reset

1. Undo any fault (`standby version 2`, `standby 10 preempt`, `no standby 10 timers`) or reload the final configs.
2. To remove HSRP from a router you want to reuse: `interface Gi0/0` → `no standby 10` and `no standby version 2`; remove OSPF with `no router ospf 1`.
3. Full reset: `write erase` and `reload` without saving on R1, R2, CORE and SW1 (SW1 also `delete flash:vlan.dat`); `clear ip` on PC1.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccna/18-first-hop-redundancy/labs/ccna-lab-18-01-hsrp-active-standby --replace`. CML: Stop → Wipe → Delete the lab.
