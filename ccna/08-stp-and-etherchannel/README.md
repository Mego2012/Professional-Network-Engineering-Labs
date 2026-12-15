# Module 08 — STP and EtherChannel

**Scope:** Exam — CCNA 200-301 v1.1 (2.4 EtherChannel, 2.5 Rapid PVST+)

Redundant Layer 2 links are essential for availability but create loops that
Ethernet cannot survive on its own — frames have no TTL. Spanning Tree Protocol
(STP) blocks redundant paths; EtherChannel bundles parallel links so they act as
one logical link that STP does not block. This module explains 802.1D, Rapid
STP (802.1w) and Cisco's Rapid PVST+, how to tune the root bridge per VLAN, the
edge protection features (PortFast, BPDU Guard, BPDU Filter, Root Guard, Loop
Guard) and how to build LACP, PAgP and static EtherChannels.

## Learning Objectives

- Explain why Layer 2 loops cause broadcast storms, MAC table instability and duplicate frames.
- Describe the bridge ID, root bridge election, root port and designated port selection, and port cost.
- Compare 802.1D, RSTP and Rapid PVST+ port states, roles and convergence.
- Configure and verify root bridge placement per VLAN (`root primary/secondary`, priority).
- Configure PortFast, BPDU Guard, BPDU Filter, Root Guard and Loop Guard and explain where each belongs.
- Configure and verify Layer 2 and Layer 3 EtherChannel using LACP, and describe PAgP and static (`on`) mode.
- Troubleshoot STP and EtherChannel faults: wrong root, err-disabled edge ports, suspended member links, mode mismatches.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 2.4 Configure and verify (Layer 2/Layer 3) EtherChannel (LACP) | Key Concepts — EtherChannel; [Lab 08-02](labs/ccna-lab-08-02-lacp-etherchannel/README.md) |
| 2.5.a Root port, root bridge (primary/secondary) and other port names | Key Concepts — STP election; [Lab 08-01](labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) |
| 2.5.b Port states and roles | Key Concepts — RSTP; [Lab 08-03](labs/ccna-lab-08-03-l2-failure-analysis/README.md) (failure drills) |
| 2.5.c PortFast | Key Concepts — Edge protection |
| 2.5.d Root Guard, Loop Guard, BPDU Filter and BPDU Guard | Key Concepts — Edge protection |

> The v1.1 blueprint asks you to *interpret* Rapid PVST+ operation, and to
> configure EtherChannel (LACP). Check the v2.0 objectives (live 2027-02-03) on
> Cisco's exam page.

## Key Concepts

### Why loops are fatal at Layer 2

- **Broadcast storms**: a broadcast is flooded around the loop forever and multiplied at each switch until links and CPUs saturate.
- **MAC table instability**: the same source MAC arrives on different ports, so the table flaps (`%SW_MATRIX-4-MACFLAP_NOTIF`).
- **Duplicate frames**: hosts receive multiple copies of unicast frames.

### STP election (802.1D logic, also used by RSTP)

1. **Root bridge** = lowest **Bridge ID** (BID). BID = priority (default 32768, in steps of 4096) + **extended system ID (VLAN number)** + MAC address. VLAN 10 with default priority → 32778. Lowest MAC breaks ties — usually the oldest switch, which is why you must set the root deliberately.
2. **Root port** (one per non-root switch) = port with the lowest **root path cost**; ties broken by lowest neighbour BID, then lowest neighbour port priority, then lowest neighbour port number.
3. **Designated port** (one per segment) = port on the switch with the lowest root path cost to that segment; all ports on the root bridge are designated.
4. All other ports are **non-designated** → blocked (802.1D) / **alternate** or **backup** (RSTP).

| Link speed | Short (802.1D-1998) cost | Long (802.1t) cost |
|---|---|---|
| 10 Mb/s | 100 | 2,000,000 |
| 100 Mb/s | 19 | 200,000 |
| 1 Gb/s | 4 | 20,000 |
| 10 Gb/s | 2 | 2,000 |
| 100 Gb/s | — | 200 |

IOSvL2 and most Catalyst switches use the short method by default
(`spanning-tree pathcost method long` changes it — set it consistently everywhere).

```mermaid
flowchart TB
    DSW1["DSW1<br/>Root VLAN 10 (24586)<br/>Secondary VLAN 20"] -- "Po1 (Gi0/0+Gi0/1)<br/>DP — RP for VLAN 20" --- DSW2["DSW2<br/>Root VLAN 20 (24596)<br/>Secondary VLAN 10"]
    DSW1 -- "Gi0/2 DP — Gi0/0 RP (VLAN 10)" --- ASW1["ASW1"]
    DSW2 -- "Gi0/2 DP — Gi0/1 ALT (VLAN 10)" --- ASW1
```

In VLAN 10 above, ASW1's root port faces DSW1 and its uplink to DSW2 is an
alternate (discarding) port; in VLAN 20 the roles swap, so both uplinks carry
traffic — **per-VLAN load sharing** made possible by PVST+.

### 802.1D vs RSTP vs Rapid PVST+

| 802.1D state | RSTP state | Forwards data | Learns MACs | 802.1D timer |
|---|---|---|---|---|
| Disabled | Discarding | No | No | — |
| Blocking | Discarding | No | No | Max age 20 s |
| Listening | Discarding | No | No | Forward delay 15 s |
| Learning | Learning | No | Yes | Forward delay 15 s |
| Forwarding | Forwarding | Yes | Yes | — |

| RSTP role | Meaning |
|---|---|
| Root | Best path to the root bridge |
| Designated | Forwarding port for a segment |
| Alternate | Backup path to the root via another switch (discarding); becomes root port instantly if the root port fails |
| Backup | Backup to a designated port on the same segment (shared media only — rare) |
| Disabled | Administratively down |

RSTP converges in about a second instead of 30–50 s because it uses a
**proposal/agreement** handshake on point-to-point full-duplex links, alternate
ports pre-computed for instant failover, and **edge ports** (PortFast) that go
straight to forwarding. Link types: `point-to-point` (full duplex), `shared`
(half duplex), `edge`.

| Variant | Standard | Instances |
|---|---|---|
| STP | 802.1D | One for all VLANs (CST) |
| PVST+ | Cisco | One 802.1D instance per VLAN (default on older IOS) |
| RSTP | 802.1w | One |
| **Rapid PVST+** | Cisco | One RSTP instance per VLAN — `spanning-tree mode rapid-pvst` |
| MST | 802.1s | VLANs mapped to a few RSTP instances |

### Root bridge tuning

```text
spanning-tree vlan 10 root primary      ! macro: sets priority 24576 (or lower than current root)
spanning-tree vlan 20 root secondary    ! macro: sets priority 28672
spanning-tree vlan 10 priority 4096     ! explicit value, must be a multiple of 4096
```

`root primary` is a one-time macro: it writes a priority into the configuration
based on the current root. If a switch with priority 0 later appears, it still
wins. Explicit priorities (for example 4096 primary / 8192 secondary) are more
predictable. Place the root at the distribution layer, aligned with the FHRP
active gateway for that VLAN.

### Edge protection features

| Feature | Where | What it does | Command |
|---|---|---|---|
| **PortFast** | Access ports to hosts | Skips listening/learning; port forwards immediately; no TCN when it flaps | `spanning-tree portfast` or global `spanning-tree portfast default` |
| **BPDU Guard** | PortFast ports | Err-disables the port if any BPDU is received (someone plugged in a switch) | `spanning-tree bpduguard enable` or global `spanning-tree portfast bpduguard default` |
| **BPDU Filter** | Rarely; provider edges | Interface level: stops sending and ignores received BPDUs — effectively disables STP on the port (dangerous). Global (`portfast bpdufilter default`): PortFast ports stop sending BPDUs but lose PortFast if a BPDU arrives | `spanning-tree bpdufilter enable` |
| **Root Guard** | Distribution ports facing access switches | If a superior BPDU arrives, port goes *root-inconsistent* (blocked) until superior BPDUs stop — protects root placement | `spanning-tree guard root` |
| **Loop Guard** | Non-designated (root/alternate) ports on point-to-point links | If BPDUs stop arriving (unidirectional link), port goes *loop-inconsistent* instead of becoming designated/forwarding | `spanning-tree guard loop` or global `spanning-tree loopguard default` |

> Note: `spanning-tree portfast` on IOS 15.2+ applies only to access ports; use
> `spanning-tree portfast trunk` for a trunk to a server/hypervisor. Never use
> PortFast on links to other switches.

### EtherChannel

EtherChannel (Cisco's name for IEEE 802.3ad/802.1AX link aggregation) bundles 2–8
active physical links into one logical **Port-channel** interface. STP sees one
link, so nothing is blocked; traffic is shared by a hash, and a member failure
only removes that link's share of capacity.

| Protocol | Modes | Forms a channel when |
|---|---|---|
| **LACP** (IEEE 802.3ad/802.1AX) | `active` (sends LACPDUs), `passive` (responds only) | active–active, active–passive. Passive–passive never forms. Up to 16 links: 8 active + 8 hot-standby |
| **PAgP** (Cisco) | `desirable` (initiates), `auto` (responds) | desirable–desirable, desirable–auto. Auto–auto never forms |
| **Static** | `on` | on–on only. No negotiation, no misconfiguration detection — mismatches can cause loops |

Member ports must match: speed, duplex, switchport mode (access/trunk), access
VLAN or native VLAN and allowed VLAN list, and (for L3) be routed ports. Configure
the physical ports *first* with `channel-group`, then put trunk settings on the
`Port-channel` interface (they are inherited by members).

**Load balancing.** A hash of address fields picks the member link per flow, so
one flow never exceeds one link's speed. `port-channel load-balance src-dst-ip`
gives better distribution than the default `src-mac`/`src-dst-mac` on many
platforms when traffic flows to a single gateway MAC.

**Layer 3 EtherChannel.** On multilayer switches, `no switchport` on the members
and the Port-channel makes a routed bundle with an IP address — common between
distribution and core.

## Configuration Reference

```text
! Rapid PVST+ and root placement (DSW1)
spanning-tree mode rapid-pvst
spanning-tree extend system-id
spanning-tree vlan 10,99 root primary
spanning-tree vlan 20 root secondary
!
! Access-layer edge defaults (ASW1)
spanning-tree mode rapid-pvst
spanning-tree portfast default                ! PortFast on all access ports
spanning-tree portfast bpduguard default      ! BPDU Guard on all PortFast ports
errdisable recovery cause bpduguard
errdisable recovery interval 300
!
interface GigabitEthernet1/0
 switchport mode access
 switchport access vlan 10
 spanning-tree portfast                       ! explicit per-port alternative
 spanning-tree bpduguard enable
!
! Root Guard on distribution downlinks
interface GigabitEthernet0/2
 spanning-tree guard root
!
! Loop Guard globally
spanning-tree loopguard default
!
! LACP Layer 2 EtherChannel
interface range GigabitEthernet0/0 - 1
 channel-group 1 mode active
interface Port-channel1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
!
! PAgP and static alternatives
! channel-group 2 mode desirable   (PAgP)
! channel-group 3 mode on          (static)
!
! Layer 3 EtherChannel
interface range GigabitEthernet1/0 - 1
 no switchport
 channel-group 10 mode active
interface Port-channel10
 no switchport
 ip address 10.255.10.1 255.255.255.252
!
port-channel load-balance src-dst-ip
lacp system-priority 100
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show spanning-tree summary` | Mode `rapid-pvst`, PortFast/BPDU Guard defaults, Loop Guard, per-VLAN port counts |
| `show spanning-tree vlan 10` | Root ID vs Bridge ID ("This bridge is the root"), root cost, each port's role (Root/Desg/Altn), state (FWD/BLK), cost, type (P2p, Edge) |
| `show spanning-tree root` | Root bridge, cost and root port for every VLAN |
| `show spanning-tree interface Gi0/1 detail` | BPDUs sent/received, PortFast, guard status |
| `show spanning-tree inconsistentports` | Root-inconsistent / loop-inconsistent / PVID-inconsistent ports |
| `show interfaces status err-disabled` | BPDU Guard shutdowns |
| `show etherchannel summary` | Flags: `SU` (Layer 2 in use), `RU` (Layer 3), `P` bundled, `s` suspended, `I` stand-alone, `D` down; protocol |
| `show etherchannel port-channel` | Members, protocol, age |
| `show lacp neighbor` / `show pagp neighbor` | Partner system ID, port, flags (A = active, P = passive; S/F slow/fast) |
| `show interfaces Port-channel1` | Bandwidth = sum of members (e.g. BW 2000000 Kbit) |
| `show etherchannel load-balance` | Hash method |

## Troubleshooting

```mermaid
flowchart TD
    A["Layer 2 problem with redundant links"] --> B{"Broadcast storm / MAC flapping / high CPU?"}
    B -- Yes --> B1["Loop: show spanning-tree; look for ports forwarding that should block; BPDU filter misuse; static 'on' mismatch"]
    B -- No --> C{"Traffic takes a suboptimal path?"}
    C -- Yes --> C1["show spanning-tree root: wrong root? set priority / root primary"]
    C -- No --> D{"EtherChannel not up?"}
    D -- Yes --> D1["show etherchannel summary: s (suspended) = mismatch; I = no partner (passive/passive, auto/auto)"]
    D -- No --> E{"Host port err-disabled?"}
    E -- Yes --> E1["BPDU Guard: device sending BPDUs; remove switch, shut/no shut or errdisable recovery"]
```

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| Wrong root bridge (oldest switch) | Traffic hairpins through an access switch | `show spanning-tree root` | `root primary` / priority on distribution |
| BPDU Guard err-disable | `%SPANTREE-2-BLOCK_BPDUGUARD`, port err-disabled | `show interfaces status err-disabled` | Remove the rogue switch; recover the port |
| Root Guard block | `%SPANTREE-2-ROOTGUARD_BLOCK`, port *root-inconsistent* | `show spanning-tree inconsistentports` | Lower the priority of the rogue switch or accept the topology |
| LACP passive on both ends | Channel never forms; members `I` (stand-alone) | `show etherchannel summary`, `show lacp neighbor` empty | One side `active` |
| Member mismatch (VLAN list, speed) | Member `s` (suspended); `%EC-5-CANNOT_BUNDLE2` | `show etherchannel summary`, `show interfaces trunk` | Make member settings identical (configure on Port-channel) |
| LACP vs PAgP | No channel; possibly STP blocking members individually | `show etherchannel summary` protocol column | Same protocol both ends |
| `on` vs negotiated / `on` vs nothing | Possible loop or err-disable (`%PM-4-ERR_DISABLE: channel-misconfig`) | EtherChannel guard logs | Prefer LACP; match modes |

## Knowledge Check

**Q1.** Three switches have default priority. Which becomes root bridge for VLAN 10?

<details><summary>Answer</summary>

All have priority 32778 (32768 + VLAN 10), so the switch with the lowest MAC address becomes root.

</details>

**Q2.** What priority does `spanning-tree vlan 10 root primary` set when the current root has the default priority?

<details><summary>Answer</summary>

24576 (plus the extended system ID, so the BID shows 24586). If the current root already has a priority lower than 24576, the macro sets 4096 less than that root's priority.

</details>

**Q3.** Name the RSTP port roles and the role that provides immediate failover for a root port.

<details><summary>Answer</summary>

Root, designated, alternate, backup (and disabled). The alternate port becomes the new root port immediately when the root port fails.

</details>

**Q4.** What is the difference between BPDU Guard and Root Guard?

<details><summary>Answer</summary>

BPDU Guard err-disables an (edge) port if any BPDU is received. Root Guard keeps the port up but places it in root-inconsistent (blocking) state only while superior BPDUs are received, protecting the root bridge location; it recovers automatically.

</details>

**Q5.** Which combinations of LACP modes form an EtherChannel?

<details><summary>Answer</summary>

active–active and active–passive. passive–passive does not form a channel.

</details>

**Q6.** Why is mode `on` riskier than LACP?

<details><summary>Answer</summary>

`on` performs no negotiation: if the other side is not configured as a matching static channel, the links may act as separate links or forward inconsistently, causing loops or black-holing, with no protocol to detect the error.

</details>

**Q7.** Which parameters must match on all member ports of a Layer 2 EtherChannel?

<details><summary>Answer</summary>

Speed, duplex, switchport mode (access/trunk), access VLAN, native VLAN, allowed VLAN list (and STP settings). Members must not be SPAN destinations.

</details>

**Q8.** A PortFast port receives a BPDU on a switch with `spanning-tree portfast bpduguard default`. What happens?

<details><summary>Answer</summary>

The port is err-disabled (`%SPANTREE-2-BLOCK_BPDUGUARD`) and stays down until manually re-enabled or recovered by `errdisable recovery cause bpduguard`.

</details>

**Q9.** What does the alternate port's state show in `show spanning-tree` under Rapid PVST+?

<details><summary>Answer</summary>

Role `Altn`, state `BLK` (discarding).

</details>

**Q10.** What does Loop Guard protect against?

<details><summary>Answer</summary>

A unidirectional link or software failure that stops BPDUs from arriving on a root or alternate port. Instead of transitioning to designated/forwarding (creating a loop), the port is placed in loop-inconsistent state.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-08-01-rapid-pvst-tuning](labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) | Fundamentals | Rapid PVST+, per-VLAN root primary/secondary, port roles, PortFast, BPDU Guard, Root Guard | Intermediate |
| [ccna-lab-08-02-lacp-etherchannel](labs/ccna-lab-08-02-lacp-etherchannel/README.md) | Intermediate | LACP Layer 2 trunk EtherChannel and Layer 3 EtherChannel; PAgP/static comparison and mismatch faults | Intermediate |
| [ccna-lab-08-03-l2-failure-analysis](labs/ccna-lab-08-03-l2-failure-analysis/README.md) | Advanced | Failure drills on a dual-homed design (root failure, bundle member loss, convergence timing) and four latent faults | Advanced |
| [ccna-lab-08-04-first-lacp-bundles](labs/ccna-lab-08-04-first-lacp-bundles/README.md) | Fundamentals | First LACP bundles from scratch: STP blocking without a bundle, L2 LACP trunk, L3 routed LACP port channel, mode combinations, load balancing, member failure | Beginner |

Previous: [07 — Inter-VLAN Routing](../07-inter-vlan-routing/README.md) · Next: [09 — Static Routing](../09-static-routing/README.md)

### References

- IEEE 802.1Q-2018 (includes RSTP/MSTP) and IEEE 802.1AX (link aggregation): <https://standards.ieee.org/>
- Cisco — Understanding Rapid Spanning Tree Protocol (802.1w): <https://www.cisco.com/c/en/us/support/docs/lan-switching/spanning-tree-protocol/24062-146.html>
- Cisco — Spanning Tree PortFast BPDU Guard Enhancement: <https://www.cisco.com/c/en/us/support/docs/lan-switching/spanning-tree-protocol/10586-65.html>
- Cisco — Configuring EtherChannels (Catalyst 9300): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9300/software/release/17-9/configuration_guide/lyr2/b_179_lyr2_9300_cg/configuring_etherchannels.html>

## ملخص بالعربية

الحلقات (Loops) في الطبقة الثانية خطيرة لأن إطار Ethernet لا يحتوي على TTL، فتسبب Broadcast storm
واضطراب جدول MAC. بروتوكول STP يمنع الحلقات بانتخاب Root bridge (أقل Bridge ID = Priority + رقم الـ VLAN
+ عنوان MAC)، ثم اختيار Root port على كل Switch (أقل تكلفة نحو الجذر)، وDesignated port لكل وصلة،
وإيقاف بقية المنافذ. الـ RSTP (802.1w) يتقارب خلال ثانية تقريباً بفضل آلية Proposal/Agreement ومنافذ
Alternate جاهزة ومنافذ Edge. أدوار المنافذ: Root وDesignated وAlternate وBackup، والحالات: Discarding
وLearning وForwarding. نسخة Cisco المسماة Rapid PVST+ تشغّل نسخة RSTP مستقلة لكل VLAN، مما يسمح
بتوزيع الحمل بجعل Switch مختلف هو الجذر لكل VLAN عبر `spanning-tree vlan 10 root primary`.

ميزات الحماية: PortFast يجعل منفذ المستخدم يعمل فوراً، وBPDU Guard يعطل المنفذ إذا وصله BPDU،
وRoot Guard يمنع Switch غريب من أن يصبح الجذر، وLoop Guard يحمي من الروابط أحادية الاتجاه، وBPDU
Filter يوقف إرسال BPDU ويجب استخدامه بحذر.

الـ EtherChannel يجمع عدة روابط فيزيائية في رابط منطقي واحد (Port-channel) فلا يوقفها STP. بروتوكول
LACP القياسي يستخدم الوضعين Active وPassive (لا يتكون القناة إذا كان الطرفان Passive)، وPAgP الخاص
بـ Cisco يستخدم Desirable وAuto، والوضع On ثابت بلا تفاوض. يجب أن تتطابق إعدادات المنافذ الأعضاء
(السرعة، الـ Duplex، الـ VLANs). للتحقق: `show spanning-tree vlan 10` و`show etherchannel summary`.
