# Lab 07-02 — HSRPv2 and VRRPv3 Gateway Basics: Election, Virtual MAC, Preemption and Failover

**Scope:** Exam — ENCOR 350-401 v1.2 (3.3.c configure first hop redundancy protocols such as HSRP and VRRP).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-07-02-hsrpv2-vrrpv3-gateway-basics` |
| Track / Module | CCNP ENCOR — [07 First Hop Redundancy](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2), VPCS. 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.3.c; CCNA 200-301 v1.1 — 3.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure an HSRPv2 group (VLAN 10) and a VRRPv3 group (VLAN 20) on two gateway routers.
- Predict and verify which router becomes HSRP active / VRRP master from priority and IP address.
- Identify the virtual IP and virtual MAC address in the router output and in the host's ARP cache.
- Measure failover time with a continuous ping and relate it to the hello/hold (HSRP) and advertisement/master-down (VRRP) timers.
- Show the difference in default preemption between HSRP (off) and VRRP (on).

## 2. Scenario

A branch has two routers, but every PC points at R1's real address as its default gateway. When R1 was rebooted last month the whole office lost
the network. You will give both user VLANs a virtual gateway: HSRPv2 for the data VLAN (the company standard on Cisco routers) and VRRPv3 for the
voice VLAN (the voice vendor's design guide asks for a standards-based protocol). R1 should normally forward data traffic and R2 voice traffic.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HSRP active VLAN 10, VRRP backup VLAN 20 | IOSv 15.9(3)M | 1 |
| R2 | HSRP standby VLAN 10, VRRP master VLAN 20 | IOSv 15.9(3)M | 1 |
| R3 | Core / data centre (Lo1 10.100.0.0/24) | IOSv 15.9(3)M | 1 |
| SW1 | Access switch | IOSvL2 15.2 | 1 |
| PC1 | Host | VPCS | 1 |

## 4. Topology

```mermaid
flowchart TB
    R3["R3 core<br/>Lo1 10.100.0.1/24"]
    R1["R1<br/>.2 in VLAN 10/20"] -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30" --- R3
    R2["R2<br/>.3 in VLAN 10/20"] -- "Gi0/1 — Gi0/2<br/>10.255.2.0/30" --- R3
    SW1["SW1"] -- "Gi0/0 — Gi0/0 trunk 10,20" --- R1
    SW1 -- "Gi0/1 — Gi0/0 trunk 10,20" --- R2
    PC1["PC1 10.0.10.11<br/>GW 10.0.10.1 (VIP)"] -- "Gi0/2 access VLAN 10" --- SW1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Gi0/0.10 / Gi0/0.20 | 10.0.10.2/24, 10.0.20.2/24 | HSRP priority 110 + preempt; VRRP priority 100 |
| R2 | Gi0/0.10 / Gi0/0.20 | 10.0.10.3/24, 10.0.20.3/24 | HSRP priority 100; VRRP priority 110 |
| Virtual | VLAN 10 / VLAN 20 | 10.0.10.1 (HSRP group 10), 10.0.20.1 (VRRP group 20) | Default gateways for hosts |
| R1 / R2 | Gi0/1 | 10.255.1.1/30, 10.255.2.1/30 | Uplinks |
| R3 | Gi0/1 / Gi0/2 / Lo1 | 10.255.1.2/30, 10.255.2.2/30, 10.100.0.1/24 | |
| R1 / R2 / R3 | Lo0 | 10.0.0.1, 10.0.0.2, 10.0.0.3 /32 | Router IDs |
| PC1 | eth0 | 10.0.10.11/24 GW 10.0.10.1 (Task 5: 10.0.20.11/24 GW 10.0.20.1) | |

## 6. VLAN Table

| VLAN | Name | Subnet | FHRP | Normal forwarder |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | HSRPv2 group 10 | R1 |
| 20 | VOICE | 10.0.20.0/24 | VRRPv3 group 20 | R2 |
| 999 | NATIVE-UNUSED | — | — | Trunk native VLAN only |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

## 8. Implementation Steps

**Task 1 — Base build**

Configure SW1 (VLANs, trunks, PC1 access port), the router subinterfaces and uplinks without any FHRP, and OSPF as in the final configs.
On PC1: `ip 10.0.10.11/24 10.0.10.2` (gateway = R1's real address) and `ping 10.100.0.1`. Then shut R1 Gi0/0.10 and ping again — it fails although R2 is
fine. That is the problem an FHRP solves. `no shutdown` the subinterface.

**Task 2 — HSRPv2 on VLAN 10**

R1:

```text
interface GigabitEthernet0/0.10
 standby version 2
 standby 10 ip 10.0.10.1
 standby 10 priority 110
 standby 10 preempt
 standby 10 name HSRP-USERS
```

R2:

```text
interface GigabitEthernet0/0.10
 standby version 2
 standby 10 ip 10.0.10.1
 standby 10 name HSRP-USERS
```

Before you verify, write your prediction: which router is active and why? (Highest priority; if equal, highest interface IP.) Then `show standby brief` on both.

**Task 3 — Virtual MAC and host view**

1. `show standby GigabitEthernet0/0.10 10` on R1: note `Virtual mac address is 0000.0c9f.f00a` — HSRPv2 uses 0000.0c9f.fXXX where XXX is the group in hex (10 = 0x00a).
   HSRPv1 would use 0000.0c07.acXX. HSRPv2 hellos go to 224.0.0.102, v1 to 224.0.0.2.
2. On PC1: `ip 10.0.10.11/24 10.0.10.1`, `ping 10.100.0.1`, then `arp` — the gateway entry shows the **virtual** MAC, not R1's burned-in MAC.
3. On SW1 `show mac address-table address 0000.0c9f.f00a` — learned on Gi0/0 (towards R1, the active router).

**Task 4 — HSRP failover and preemption**

1. On PC1 `ping 10.100.0.1 -t`. On R1 `interface Gi0/0.10` → `shutdown`. Count the lost replies (expect about 10 s with the default 3 s hello / 10 s hold).
   R2 logs `%HSRP-5-STATECHANGE: GigabitEthernet0/0.10 Grp 10 state Standby -> Active`. SW1 now learns the virtual MAC on Gi0/1 (R2 sends gratuitous ARP).
2. `no shutdown` on R1 Gi0/0.10: R1 takes over again because of `preempt`.
3. Remove `standby 10 preempt` on R1, repeat steps 1–2: R1 stays standby after recovery. Restore `standby 10 preempt`.

**Task 5 — VRRPv3 on VLAN 20**

Both routers (`fhrp version vrrp v3` enables the VRRPv3 command set and replaces the old `vrrp <group> ip` syntax on that router):

```text
fhrp version vrrp v3
interface GigabitEthernet0/0.20
 vrrp 20 address-family ipv4
  address 10.0.20.1 primary
  description VRRP-VOICE
 exit-vrrp
```

On R2 also `priority 110` inside `vrrp 20 address-family ipv4`. `show vrrp brief` — R2 is master. Note in `show vrrp`: the virtual MAC 0000.5e00.0114 (IETF prefix
0000.5e00.01 + group 0x14), advertisement interval 1 s (VRRPv3 counts in milliseconds: 1000 msec), and `Preemption enabled` although you did not configure it.

Move PC1 to VLAN 20 (`interface Gi0/2` → `switchport access vlan 20` on SW1; PC1 `ip 10.0.20.11/24 10.0.20.1`). Repeat the continuous ping and shut R2 Gi0/0.20:
expect about 3–4 s of loss (master-down interval = 3 × advertisement + skew time). Restore and move PC1 back to VLAN 10.

**Task 6 — Compare**

Fill in the table with your measurements and the outputs above:

| Item | HSRPv2 | VRRPv3 |
|---|---|---|
| Standard | Cisco proprietary | RFC 5798 |
| Roles | Active / Standby / Listen | Master / Backup |
| Multicast address | 224.0.0.102 (UDP 1985) | 224.0.0.18 (IP protocol 112) |
| Virtual MAC (this lab) | 0000.0c9f.f00a | 0000.5e00.0114 |
| Default timers | Hello 3 s, hold 10 s | Advertisement 1 s, master-down ≈ 3.6 s |
| Preemption default | Off | On |
| Can VIP = real interface IP? | No | Yes (address owner, priority 255) |
| Measured loss in your test | … | … |

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show standby brief` | R1, R2 | Group 10: R1 Active (P flag, priority 110), R2 Standby, VIP 10.0.10.1 |
| `show standby GigabitEthernet0/0.10 10` | R1 | Version 2, virtual MAC 0000.0c9f.f00a, timers, preemption |
| `show vrrp brief` | R1, R2 | Group 20: R2 Master (priority 110), R1 Backup |
| `show vrrp` | R2 | VRRPv3, virtual MAC 0000.5e00.0114, advertisement 1000 msec, preemption enabled |
| `arp` (VPCS) | PC1 | Gateway resolved to the virtual MAC |
| `show mac address-table address 0000.0c9f.f00a` | SW1 | Port of the current active router |
| `ping 10.100.0.1 -t` (VPCS) during failover | PC1 | Measured interruption |

## 10. Expected Output

Representative output:

```text
R1# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/0.10    10   110 P Active  local           10.0.10.3       10.0.10.1
```

```text
R1# show standby GigabitEthernet0/0.10 10
GigabitEthernet0/0.10 - Group 10 (version 2)
  State is Active
    2 state changes, last state change 00:03:12
  Virtual IP address is 10.0.10.1
  Active virtual MAC address is 0000.0c9f.f00a (MAC In Use)
    Local virtual MAC address is 0000.0c9f.f00a (v2 default)
  Hello time 3 sec, hold time 10 sec
    Next hello sent in 1.248 secs
  Preemption enabled
  Active router is local
  Standby router is 10.0.10.3, priority 100 (expires in 9.184 sec)
  Priority 110 (configured 110)
  Group name is "HSRP-USERS" (cfgd)
```

```text
R2# show vrrp brief
  Interface          Grp  A-F Pri  Time Own Pre State   Master addr/Group addr
  Gi0/0.20            20 IPv4 110     0  N   Y  MASTER  10.0.20.3(local) 10.0.20.1
```

```text
PC1> arp
00:00:0c:9f:f0:0a  10.0.10.1 expires in 115 seconds
```

## 11. Troubleshooting Scenarios

**Fault A — Version mismatch**

- *Break it:* on R2 `no standby version 2` (back to version 1).
- *Symptoms:* both routers show `Active` for group 10; the host's gateway MAC flaps; `%IP-4-DUPADDR` or HSRP duplicate address messages may appear.
- *Diagnose:* `show standby` on R2 shows `version 1` and the v1 virtual MAC 0000.0c07.ac0a; v1 and v2 hellos use different multicast groups, so neither router hears the other.
- *Fix:* `standby version 2` on R2.

**Fault B — VIP typo**

- *Break it:* on R2 `standby 10 ip 10.0.10.254`.
- *Symptoms:* R2 logs a configuration mismatch (`Grp 10 address 10.0.10.254 is in conflict` style message) and learns the VIP from R1 while R1 is active.
- *Diagnose:* `show standby` on R2 shows the configured VIP differs from the active router's.
- *Fix:* the same VIP on both routers (or configure the VIP only on one router — the other learns it from hellos).

**Fault C — VRRP group mismatch**

- *Break it:* on R1 change the VRRP group to 21 with the same address.
- *Symptoms:* `show vrrp brief` shows both routers as MASTER in different groups; two virtual MACs answer ARP for 10.0.20.1.
- *Fix:* the same group number on both routers.

## 12. Final Solution

VLAN 10 uses HSRPv2 group 10 (VIP 10.0.10.1, R1 active with priority 110 and preemption); VLAN 20 uses VRRPv3 group 20 (VIP 10.0.20.1, R2 master with priority 110,
preemption on by default). Hosts use the VIP as their gateway and keep working when either router's LAN interface fails.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- An FHRP gives hosts a gateway address and MAC that move between routers; the host never notices which router forwards.
- Election: highest priority, then highest IP. HSRP needs `preempt` for a higher-priority router to take back the role; VRRP preempts by default.
- HSRP version and VRRP group numbers must match on all routers of the group, or each router becomes active/master on its own.
- Default HSRP timers give roughly 10 s of loss; VRRPv3's 1 s advertisements give about 3–4 s. Both can be tuned, but faster timers cost CPU and stability.
- Interface failures on the LAN side are detected by the protocol itself; uplink failures need tracking (Lab 07-01, Lab 07-03).

> **ملاحظة:** الـ HSRP لا يستعيد الدور تلقائياً بعد عودة الراوتر صاحب الأولوية الأعلى إلا إذا فُعّل `preempt`، بينما الـ VRRP يفعّله افتراضياً.

## 14. Cleanup and Reset

1. Return PC1 to VLAN 10 and restore anything changed in Section 11 (HSRP version 2, VIP 10.0.10.1, VRRP group 20).
2. Remove the FHRP configuration: `no standby 10` and `no vrrp 20 address-family ipv4` on the subinterfaces; `no fhrp version vrrp v3` restores the VRRPv2 command set.
3. Full reset: `write erase` and `reload` without saving on R1–R3 and SW1 (on SW1 also `delete flash:vlan.dat` if VTP is not transparent); `clear` on PC1.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-02-hsrpv2-vrrpv3-gateway-basics --replace`. CML: Stop → Wipe → Delete the lab.
