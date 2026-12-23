# Lab 07-01 — HSRPv2 with Object Tracking, VRRP and GLBP Compared

**Scope:** Exam — ENCOR 350-401 v1.2 (IP Services: configure FHRPs such as HSRP and VRRP). Task 5 (GLBP) is **supplementary**.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-07-01-hsrp-vrrp-glbp` |
| Track / Module | CCNP ENCOR — [07 First Hop Redundancy](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2), VPCS (free). 7 nodes — drop two PCs and R3 to fit CML-Free |
| Image | Cisco IOSv 15.9(3)M (R1, R2, R3); IOSvL2 15.2 (SW1); VPCS hosts |
| Exam mapping | ENCOR 350-401 v1.2 — IP Services: HSRP, VRRP; Architecture: high availability (FHRP) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure router-on-a-stick subinterfaces for three user VLANs on two gateway routers.
- Configure HSRPv2 for VLAN 10 with priority, preemption delay, authentication and interface tracking.
- Configure VRRPv2 for VLAN 20 with the *other* router as master, so the two routers share load.
- Configure GLBP for VLAN 30 and observe two virtual MACs handed out by the AVG.
- Fail an uplink and verify that each protocol moves the gateway role as designed.

## 2. Scenario

A branch has two WAN routers (R1, R2) towards the core router R3, which hosts the
data-centre subnet 10.0.100.0/24. The branch has three VLANs. The network team is
standardising its FHRP choice and wants a side-by-side comparison on the same
hardware: HSRP for staff (VLAN 10), VRRP for voice (VLAN 20 — required by a
multi-vendor policy) and GLBP for the guest VLAN (VLAN 30) to try per-host load
balancing. A gateway must stop being active when its own WAN uplink fails.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Gateway A: HSRP active (VLAN 10), GLBP AVG (VLAN 30) | IOSv 15.9 | 1 |
| R2 | Gateway B: VRRP master (VLAN 20) | IOSv 15.9 | 1 |
| R3 | Core / data-centre router | IOSv 15.9 | 1 |
| SW1 | Access switch, trunks to R1 and R2 | IOSvL2 15.2 | 1 |
| PC1–PC3 | Hosts in VLANs 10, 20, 30 | VPCS | 3 |

> GLBP relies on the router NIC accepting several unicast MACs. Some virtual NIC
> types in emulators handle this imperfectly; if GLBP forwarding misbehaves, verify
> control-plane state (`show glbp`) and treat data-plane results as indicative.

## 4. Topology

```mermaid
flowchart TB
    R3["R3 core<br/>Lo0 10.0.0.3<br/>Gi0/0 10.0.100.1/24"]
    R1["R1<br/>Lo0 10.0.0.1"] -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30" --- R3
    R2["R2<br/>Lo0 10.0.0.2"] -- "Gi0/1 — Gi0/2<br/>10.255.2.0/30" --- R3
    R1 -- "Gi0/0 — Gi0/0<br/>802.1Q trunk 10,20,30,99" --- SW1["SW1<br/>Vlan99 10.0.99.10"]
    R2 -- "Gi0/0 — Gi0/1<br/>802.1Q trunk 10,20,30,99" --- SW1
    SW1 -- "Gi0/2 VLAN 10" --- PC1["PC1 10.0.10.11<br/>gw HSRP 10.0.10.1"]
    SW1 -- "Gi0/3 VLAN 20" --- PC2["PC2 10.0.20.11<br/>gw VRRP 10.0.20.1"]
    SW1 -- "Gi1/0 VLAN 30" --- PC3["PC3 10.0.30.11<br/>gw GLBP 10.0.30.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | FHRP |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | — |
| R1 | Gi0/0.10 | 10.0.10.2/24 | HSRPv2 group 10, VIP 10.0.10.1, priority 110 |
| R1 | Gi0/0.20 | 10.0.20.2/24 | VRRP group 20, VIP 10.0.20.1, priority 100 |
| R1 | Gi0/0.30 | 10.0.30.2/24 | GLBP group 30, VIP 10.0.30.1, priority 110 (AVG) |
| R1 | Gi0/0.99 | 10.0.99.2/24 | — (management) |
| R1 | Gi0/1 | 10.255.1.1/30 | Tracked by object 1 |
| R2 | Lo0 | 10.0.0.2/32 | — |
| R2 | Gi0/0.10 | 10.0.10.3/24 | HSRPv2 group 10, priority 100 |
| R2 | Gi0/0.20 | 10.0.20.3/24 | VRRP group 20, priority 110 (master) |
| R2 | Gi0/0.30 | 10.0.30.3/24 | GLBP group 30, priority 100 |
| R2 | Gi0/0.99 | 10.0.99.3/24 | — |
| R2 | Gi0/1 | 10.255.2.1/30 | Tracked by object 1 |
| R3 | Lo0 | 10.0.0.3/32 | — |
| R3 | Gi0/0 | 10.0.100.1/24 | Data-centre LAN |
| R3 | Gi0/1 | 10.255.1.2/30 | To R1 |
| R3 | Gi0/2 | 10.255.2.2/30 | To R2 |
| SW1 | Vlan99 | 10.0.99.10/24, gw 10.0.99.2 | Management |
| PC1 / PC2 / PC3 | eth0 | 10.0.10.11 / 10.0.20.11 / 10.0.30.11 | Gateways = VIPs (.1) |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway (VIP) | FHRP | Active/master | SW1 access port |
|---|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | HSRPv2 group 10 | R1 | Gi0/2 |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | VRRPv2 group 20 | R2 | Gi0/3 |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | GLBP group 30 | R1 AVG; R1 + R2 AVFs | Gi1/0 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.2 (R1) | none | — | SVI |
| 999 | NATIVE-UNUSED | — | — | — | — | Trunk native |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Switch and routed core**

Configure SW1 VLANs and trunks (see SW1.cfg), then OSPF area 0 on R1, R2 and R3
with the user subinterfaces passive so the routers do not form adjacencies across
the user VLANs.

**Task 2 — Tracking object (R1 and R2)**

```text
track 1 interface GigabitEthernet0/1 line-protocol
```

**Task 3 — HSRPv2 for VLAN 10**

```text
! R1
interface GigabitEthernet0/0.10
 encapsulation dot1Q 10
 ip address 10.0.10.2 255.255.255.0
 standby version 2
 standby 10 ip 10.0.10.1
 standby 10 priority 110
 standby 10 preempt delay minimum 30
 standby 10 authentication text CHANGE_ME_LAB_ONLY
 standby 10 track 1 decrement 20
! R2: same, with ip address 10.0.10.3, priority 100 (default) and preempt
```

The committed configs use `authentication text` with the placeholder because the
repository's secret scanner cannot parse the inline MD5 form; in production use
`standby 10 authentication md5 key-string <secret>` (or a key chain).

`standby version 2` must match on both routers; mixing v1 and v2 results in
both routers becoming active.

**Task 4 — VRRP for VLAN 20 with R2 as master**

```text
! R2
interface GigabitEthernet0/0.20
 encapsulation dot1Q 20
 ip address 10.0.20.3 255.255.255.0
 vrrp 20 description VOICE-GW
 vrrp 20 ip 10.0.20.1
 vrrp 20 priority 110
 vrrp 20 track 1 decrement 20
! R1: vrrp 20 ip 10.0.20.1 with default priority 100
```

VRRP preempts by default, so no `preempt` command is needed.

**Task 5 — GLBP for VLAN 30 (supplementary)**

```text
! R1 (AVG)
interface GigabitEthernet0/0.30
 glbp 30 ip 10.0.30.1
 glbp 30 priority 110
 glbp 30 preempt
 glbp 30 load-balancing round-robin
 glbp 30 weighting 100 lower 70 upper 90
 glbp 30 weighting track 1 decrement 40
! R2: same without priority 110
```

When R1's uplink fails, its weight drops to 60 (< lower threshold 70), so R1 stops
forwarding as an AVF and R2's AVF takes over R1's virtual MAC.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show standby brief` | R1 | Gi0/0.10 group 10 Active, priority 110, `P` flag, standby 10.0.10.3 |
| `show standby Gi0/0.10 10` | R1 | Virtual MAC `0000.0c9f.f00a`, authentication, track 1 |
| `show vrrp brief` | R2 | Gi0/0.20 group 20 Master, priority 110 |
| `show glbp brief` | R1 | AVG Active; Fwd 1 MAC `0007.b400.1e01` active on R1, Fwd 2 `0007.b400.1e02` on R2 |
| `show track 1` | R1, R2 | Line protocol Up, tracked by HSRP/VRRP/GLBP |
| PC1 `show arp` after ping | PC1 | 10.0.10.1 → `00:00:0c:9f:f0:0a` |
| R1 `interface Gi0/1` → `shutdown` | R1 | HSRP on R1 drops to 90 → R2 Active; GLBP Fwd 1 moves to R2; VRRP unaffected (R2 already master) |
| PC1 `ping 10.0.100.10 -t` during failover | PC1 | A few lost packets, then recovery |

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
R2# show vrrp brief
Interface          Grp Pri Time  Own Pre State   Master addr     Group addr
Gi0/0.20           20  110 3570       Y  Master  10.0.20.3       10.0.20.1
```

```text
R1# show glbp brief
Interface   Grp  Fwd Pri State    Address         Active router   Standby router
Gi0/0.30    30   -   110 Active   10.0.30.1       local           10.0.30.3
Gi0/0.30    30   1   -   Active   0007.b400.1e01  local           -
Gi0/0.30    30   2   -   Listen   0007.b400.1e02  10.0.30.3       -
```

After shutting R1 Gi0/1:

```text
R1#
%TRACK-6-STATE: 1 interface Gi0/1 line-protocol Up -> Down
%HSRP-5-STATECHANGE: GigabitEthernet0/0.10 Grp 10 state Active -> Speak
%GLBP-6-FWDSTATECHANGE: GigabitEthernet0/0.30 Grp 30 Fwd 1 state Active -> Listen

R1# show standby brief
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/0.10    10   90  P Standby 10.0.10.3       local           10.0.10.1
```

## 11. Troubleshooting Scenarios

**Fault A — HSRP version mismatch (dual active)**

- *Break it:* on R2 `interface Gi0/0.10` → `no standby version 2` (reverts to v1).
- *Symptoms:* both R1 and R2 report `Active` for group 10; PCs see the VIP flapping between two virtual MACs (`0000.0c9f.f00a` and `0000.0c07.ac0a`); SW1 logs MAC flaps or not, depending on timing.
- *Diagnose:* `show standby brief` on both — both Active, no standby router listed; `show standby` shows different virtual MACs.
- *Root cause:* v1 uses 224.0.0.2 and v2 uses 224.0.0.102, so neither router hears the other.
- *Fix:* `standby version 2` on R2.

**Fault B — Tracking without preemption**

- *Break it:* on R2 `interface Gi0/0.10` → `no standby 10 preempt`; then shut R1 Gi0/1.
- *Symptoms:* R1's priority drops to 90 but R1 **stays Active**; PC1 traffic is still sent to R1, which has no route to the data centre (its only uplink is down and OSPF is passive on the user subinterfaces), so PC1 cannot reach 10.0.100.10.
- *Diagnose:* `show standby` on R2 — priority 100, "Preemption disabled"; on R1 priority 90 Active.
- *Root cause:* a lower priority only causes takeover if the peer is allowed to preempt.
- *Fix:* `standby 10 preempt` on R2.

**Fault C — Authentication mismatch**

- *Break it:* on R2 change the HSRP authentication string to a different lab value.
- *Symptoms:* both routers Active; R1 logs `%HSRP-4-BADAUTH: Bad authentication from 10.0.10.3, group 10, remote state Active`.
- *Diagnose:* `show standby Gi0/0.10 10 | include Authentication`.
- *Fix:* set the same authentication string on both routers (CHANGE_ME_LAB_ONLY placeholder in the committed configs).

**Fault D — VLAN pruned from one trunk**

- *Break it:* on SW1 `interface Gi0/1` → `switchport trunk allowed vlan 10,30,99`.
- *Symptoms:* R2 and R1 both become VRRP master for group 20; PC2 reaches the gateway only via R1.
- *Diagnose:* `show vrrp brief` on both routers; `show interfaces trunk` on SW1 — VLAN 20 missing on Gi0/1.
- *Fix:* `switchport trunk allowed vlan add 20`.

## 12. Final Solution

R1 is HSRPv2 active for VLAN 10 and GLBP AVG for VLAN 30; R2 is VRRP master for
VLAN 20, so both routers carry gateway traffic. Interface-tracking object 1 on
each router lowers HSRP/VRRP priority by 20 and GLBP weight by 40 when the WAN
uplink fails, and peers preempt. SW1 trunks carry VLANs 10, 20, 30 and 99 with
native VLAN 999. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Tracking and preemption are a pair: the router that should take over needs `preempt`.
- Choose the decrement so the tracked router really drops below its peer.
- HSRP and VRRP give one active gateway per group; split VLANs across routers for load sharing. GLBP shares load inside one VLAN but is Cisco-only and rarely used in new designs.
- Dual-active is almost always a Layer 2 or configuration-mismatch problem — check trunks before FHRP.
- Interface line-protocol tracking misses failures beyond the next hop; in production consider tracking a route or an IP SLA probe.

> **ملاحظة:** خفض الأولوية بالـ tracking لا ينقل دور الـ Active إلا إذا كان الـ preempt مفعّلاً على الراوتر الآخر.

## 14. Cleanup and Reset

1. Restore any interface shut for the failover tests (`no shutdown`) and remove the track objects created for HSRP (`no track 1`).
2. Remove the FHRP groups: `no standby <group>`, `no vrrp <group>` and `no glbp <group>` lines under each gateway interface (check with `show running-config | include standby|vrrp|glbp`).
3. Full reset: `write erase` and `reload` without saving on R1–R3 and SW1; `clear ip` on the hosts.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp --replace`. CML: Stop → Wipe → Delete the lab.
