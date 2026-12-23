# Module 01 — Advanced Layer 2 Switching

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: Layer 2 — 802.1Q trunking, EtherChannel, RSTP/MST and STP enhancements)

This module takes the CCNA view of VLANs, STP and EtherChannel
([CCNA 06](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md),
[CCNA 08](../../../ccna/08-stp-and-etherchannel/README.md)) to the depth a campus
engineer needs: troubleshooting DTP and trunk negotiation, LACP/PAgP state
machines, Rapid PVST+ and MST design, and the protection features (root guard,
BPDU guard, BPDU filter, loop guard, UDLD) that keep a Layer 2 domain stable.

## Learning Objectives

After this module you will be able to:

- Troubleshoot static and dynamic 802.1Q trunks (DTP modes, native VLAN, allowed-VLAN list, VTP pruning interactions).
- Configure and troubleshoot static, LACP and PAgP EtherChannels, and explain why member-port consistency matters.
- Explain the RSTP port roles, port states and the proposal/agreement handshake.
- Design and configure an MST region with multiple instances, align instance roots with FHRP active gateways, and explain the IST/CIST and region boundary behaviour.
- Apply root guard, BPDU guard, BPDU filter, loop guard and UDLD to the correct port types and predict their effect.
- Diagnose err-disabled ports and STP inconsistent states from `show` output and syslog messages.

## Exam Mapping

| ENCOR v1.2 topic (Infrastructure → Layer 2) | Covered in |
|---|---|
| Troubleshoot static and dynamic 802.1Q trunking protocols | Key Concepts → Trunking; Troubleshooting |
| Troubleshoot static and dynamic EtherChannels | Key Concepts → EtherChannel; Lab 01-01 |
| Configure and verify common Spanning Tree Protocols (RSTP, MST) | Key Concepts → RSTP, MST; Lab 01-01 |
| Configure and verify STP enhancements such as root guard and BPDU guard | Key Concepts → STP protection; Lab 01-01 |

> Objective wording follows the published ENCOR blueprint. v1.2 (live since
> 2026-03-19) removed the wireless items, so objective numbers may have shifted;
> always confirm on the official Cisco exam page. Items under **Beyond the exam**
> are supplementary engineering depth.

## Key Concepts

### 802.1Q trunking and DTP

An 802.1Q trunk inserts a 4-byte tag (TPID `0x8100`, 3-bit PCP, 1-bit DEI, 12-bit
VLAN ID) after the source MAC. Frames in the **native VLAN** are sent untagged.
Cisco's Dynamic Trunking Protocol (DTP) negotiates whether a link becomes a trunk:

| Local mode \ Remote mode | `access` | `dynamic auto` | `dynamic desirable` | `trunk` | `trunk` + `nonegotiate` |
|---|---|---|---|---|---|
| `dynamic auto` | access | **access** | trunk | trunk | access (no DTP received) |
| `dynamic desirable` | access | trunk | trunk | trunk | access |
| `trunk` | mismatch | trunk | trunk | trunk | trunk |
| `trunk` + `nonegotiate` | mismatch | access on remote | access on remote | trunk | trunk |

Key points:

- Two `dynamic auto` ports never form a trunk — a classic exam trap.
- `switchport nonegotiate` stops DTP frames; the remote side must then be hard-coded.
- On switches that support ISL (Catalyst 3560/3750, IOSvL2), `switchport trunk encapsulation dot1q` must precede `switchport mode trunk`.
- A trunk forwards a VLAN only if the VLAN is **allowed**, **exists and is active** locally, is **not pruned** (VTP) and is in **STP forwarding** for that port. `show interfaces trunk` shows these four lists in order.

### EtherChannel

EtherChannel bundles up to 8 active links into one logical `Port-channel`, so STP
sees a single port. Negotiation options:

| Protocol | Modes | Forms a bundle when | Standard |
|---|---|---|---|
| None (static) | `on` | both ends `on` | — |
| PAgP | `desirable`, `auto` | at least one end `desirable` | Cisco proprietary |
| LACP | `active`, `passive` | at least one end `active` | IEEE 802.3ad / 802.1AX |

Members must agree on speed, duplex, switchport mode, access VLAN or
native/allowed VLANs, and must not be SPAN destinations. A mismatched member is
put in the *suspended* (`s`) or *individual* (`I`) state. The `on` mode is risky:
if one side is bundled and the other is not, frames loop until STP's
**EtherChannel misconfiguration guard** err-disables the bundle.

Load balancing is per flow, chosen by a hash of configured fields
(`port-channel load-balance src-dst-ip` is a common campus choice). A hash that
uses only MAC addresses polarises traffic behind a router onto one link.

LACP details worth knowing: system priority (lower wins) decides which switch
controls the active/standby member selection; port priority picks which
ports are active when more than 8 are configured (up to 16 with 8 hot-standby);
`lacp rate fast` sends LACPDUs every second instead of every 30 seconds.

### Rapid Spanning Tree (802.1w)

| Role | Meaning |
|---|---|
| Root port | Best path to the root bridge on a non-root switch |
| Designated port | Best port on a segment towards the root; forwards |
| Alternate port | Backup for the root port (discarding) |
| Backup port | Backup for a designated port on a shared segment (discarding) |

RSTP has three states: *discarding*, *learning*, *forwarding*. Convergence on
point-to-point links uses the **proposal/agreement** handshake: a designated port
proposes, the downstream switch *syncs* (blocks its non-edge designated ports),
agrees, and the link goes to forwarding without waiting for timers. Edge ports
(`spanning-tree portfast`) go straight to forwarding and do not generate
topology changes. Topology change notifications flush MAC tables only for
non-edge ports.

Cisco runs RSTP per VLAN as **Rapid PVST+**. That scales poorly when hundreds of
VLANs exist because each VLAN has its own BPDUs and STP instance.

### Multiple Spanning Tree (802.1s)

MST maps many VLANs onto a small number of instances. Switches belong to the same
**region** only if three parameters match exactly: region **name**, **revision**
number and the **VLAN-to-instance mapping table** (the digest of it is carried
in the BPDU).

```mermaid
flowchart TB
    subgraph REGION["MST region CAMPUS, revision 1"]
        DSW1["DSW1<br/>root MSTI 0 and 1"] === |"Po1 LACP"| DSW2["DSW2<br/>root MSTI 2"]
        DSW1 --- ASW1
        DSW1 --- ASW2
        DSW2 --- ASW1
        DSW2 --- ASW2
    end
    MAP["MSTI 1: VLAN 10, 20<br/>MSTI 2: VLAN 30, 40<br/>IST (MSTI 0): all other VLANs incl. 99"] -.-> REGION
```

- **IST (MSTI 0)** is the only instance that sends BPDUs; MSTI information is
  carried as M-records inside the IST BPDU.
- At a **region boundary** the whole region looks like one virtual bridge to the
  outside (the CIST). Interoperation with PVST+ uses PVST simulation; if the
  PVST+ side would need different roots per VLAN, the boundary port goes
  *PVST simulation inconsistent*.
- Design rule: put every VLAN in an instance deliberately, keep the mapping
  identical everywhere (preconfigure it before adding VLANs), and align each
  instance root with the HSRP/VRRP active gateway for those VLANs.

### STP protection features

| Feature | Applied to | Trigger | Action |
|---|---|---|---|
| PortFast | Host-facing access ports | — | Skip listening/learning; port is an edge port |
| BPDU guard | PortFast/edge ports | Any BPDU received | err-disable the port |
| BPDU filter | Edge ports (global) or any port (interface) | — | Global: stop sending BPDUs on edge ports, revert if one is received. Interface: never send or process BPDUs — can create loops |
| Root guard | Designated ports towards switches that must never be root | Superior BPDU | Port goes *root-inconsistent* (blocking); recovers automatically when superior BPDUs stop |
| Loop guard | Root and alternate ports (non-designated) on point-to-point links | BPDUs stop arriving | Port goes *loop-inconsistent* instead of becoming designated |
| UDLD | Fibre/copper point-to-point links | Unidirectional link detected | Normal mode: log; aggressive mode: err-disable |

Root guard and loop guard cannot both be active on the same port. The usual
pattern is: root guard on distribution **downlinks**, loop guard on access
**uplinks** (or globally), BPDU guard on access **edge** ports.

```mermaid
flowchart LR
    DSW["Distribution switch"] -- "downlink: root guard" --> ASW["Access switch"]
    ASW -- "uplink: loop guard" --> DSW
    ASW -- "edge port: PortFast + BPDU guard" --> PC["Host"]
```

### Beyond the exam

- **MST and vPC/StackWise Virtual:** in modern campuses, multichassis
  EtherChannel removes most STP blocking; STP remains as a safety net.
- **Bridge Assurance** (`spanning-tree portfast network`) on Nexus makes BPDUs
  bidirectional keepalives; IOS-XE Catalyst supports it on some platforms.
- **Errdisable recovery timers** should be long enough (≥ 300 s) that a looping
  host does not flap the port continuously.
- **MST pathcost method long** is recommended above 10 Gbps so costs do not collapse to 1 or 2.

## Configuration Reference

Hardened trunk (IOSvL2 / Catalyst 3560-style):

```text
interface GigabitEthernet0/2
 description Downlink to ASW1 Gi0/0
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,40,99
 switchport nonegotiate
 spanning-tree guard root
```

LACP EtherChannel (configure members, the Port-channel is created automatically):

```text
port-channel load-balance src-dst-ip
interface range GigabitEthernet0/0 - 1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,40,99
 channel-protocol lacp
 channel-group 1 mode active
interface Port-channel1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,40,99
```

MST region and roots:

```text
spanning-tree mode mst
spanning-tree mst configuration
 name CAMPUS
 revision 1
 instance 1 vlan 10, 20
 instance 2 vlan 30, 40
spanning-tree mst 0-1 priority 24576      ! DSW1: root for IST and MSTI 1
spanning-tree mst 2 priority 28672        ! DSW1: secondary for MSTI 2
```

Protection features:

```text
spanning-tree loopguard default                 ! global: all non-edge p2p ports
spanning-tree portfast edge bpduguard default   ! global: BPDU guard on all edge ports
interface GigabitEthernet1/0
 switchport mode access
 switchport access vlan 10
 spanning-tree portfast edge                    ! IOS 15.2+ keyword; older IOS: spanning-tree portfast
 spanning-tree bpduguard enable
errdisable recovery cause bpduguard
errdisable recovery interval 300
udld enable                                     ! fibre ports; 'udld port aggressive' per interface
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show interfaces trunk` | Mode `on`/`desirable`, status `trunking`, native VLAN, and the four VLAN lists |
| `show interfaces Gi0/2 switchport` | Administrative vs operational mode, negotiation of trunking |
| `show dtp interface Gi0/2` | DTP state and TOS/TAS/TNS values |
| `show etherchannel summary` | `Po1(SU)` and members flagged `(P)`; `s` suspended, `I` individual, `D` down |
| `show lacp neighbor` / `show lacp internal` | Partner system ID, port state flags (`SA` = slow, active), keys |
| `show etherchannel load-balance` | Hash fields in use |
| `show spanning-tree mst configuration` | Name, revision, instance mapping — must be identical across the region |
| `show spanning-tree mst 1` | Regional root, root port, port roles/states per instance |
| `show spanning-tree summary` | Mode, which global features (loop guard, BPDU guard) are enabled |
| `show spanning-tree inconsistentports` | Root-inconsistent, loop-inconsistent, PVID or type inconsistent ports |
| `show interfaces status err-disabled` | Ports shut by BPDU guard, channel-misconfig, UDLD |
| `show errdisable recovery` | Which causes auto-recover and the timer |

## Troubleshooting

```mermaid
flowchart TD
    A["VLAN traffic fails across switches"] --> B{"show interfaces trunk:<br/>port trunking?"}
    B -- No --> C["Check DTP modes, encapsulation,<br/>nonegotiate on one side only"]
    B -- Yes --> D{"VLAN in allowed AND active AND<br/>forwarding lists?"}
    D -- "Not allowed" --> E["switchport trunk allowed vlan add"]
    D -- "Not active" --> F["Create VLAN / check VTP mode"]
    D -- "Not forwarding" --> G["show spanning-tree vlan / mst:<br/>blocked or inconsistent?"]
    G --> H["show spanning-tree inconsistentports<br/>show interfaces status err-disabled"]
```

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Link up, no trunk | Both ends `dynamic auto`, or one end `nonegotiate` with the other dynamic | Hard-code `switchport mode trunk` on both ends |
| `%CDP-4-NATIVE_VLAN_MISMATCH` | Native VLAN differs | Match `switchport trunk native vlan` |
| Port-channel `(SD)`, members `(s)` | Member configs differ (allowed list, mode, speed) | Compare `show run int` of members; `default interface` and reapply |
| Bundle err-disabled, `%SPANTREE-2-CHNL_MISCFG` | One end `on`, other not bundled | Use LACP `active` on both ends |
| Unexpected root bridge, traffic hairpins | Rogue switch with low priority; no root guard | `show spanning-tree root`; enable root guard on downlinks |
| MST switch acts as separate region | Name/revision/mapping mismatch | `show spanning-tree mst configuration digest` on both |
| Host port err-disabled | BPDU guard tripped (user plugged in a switch) | Remove device, `shutdown`/`no shutdown`, or wait for recovery |
| Port `*LOOP_Inc` | Loop guard: BPDUs stopped (unidirectional link, filter on peer) | Check optics/cabling, UDLD, BPDU filter on neighbour |

## Knowledge Check

**Q1.** Two switch ports are both configured `switchport mode dynamic auto`. What is the operational mode?

<details><summary>Answer</summary>

Access. Neither side initiates DTP negotiation, so no trunk forms. At least one side must be `dynamic desirable` or `trunk`.

</details>

**Q2.** Which three parameters must match for two switches to be in the same MST region?

<details><summary>Answer</summary>

Region name, revision number and the VLAN-to-instance mapping (compared via the configuration digest in the BPDU).

</details>

**Q3.** Which MST instance sends BPDUs?

<details><summary>Answer</summary>

Only the IST (MSTI 0). Other instances are carried as M-records inside the IST BPDU.

</details>

**Q4.** You configure LACP `passive` on both ends of a link. Does the bundle form?

<details><summary>Answer</summary>

No. Passive ports only respond to LACPDUs; at least one end must be `active`.

</details>

**Q5.** Where should root guard be applied, and what happens when it triggers?

<details><summary>Answer</summary>

On designated ports facing switches that must never become root (typically distribution downlinks to access switches). A superior BPDU puts the port in *root-inconsistent* (blocking) state; it recovers automatically once superior BPDUs stop.

</details>

**Q6.** What is the difference between BPDU guard and BPDU filter configured on an interface?

<details><summary>Answer</summary>

BPDU guard err-disables the port when a BPDU arrives. Interface-level BPDU filter stops sending and ignores received BPDUs, effectively disabling STP on the port — it can create a loop.

</details>

**Q7.** Why does loop guard not work on designated ports?

<details><summary>Answer</summary>

Designated ports send BPDUs rather than receive them. Loop guard protects root and alternate ports, which expect to keep receiving BPDUs; if they stop, it blocks the port (loop-inconsistent) instead of letting it become designated.

</details>

**Q8.** `show interfaces trunk` lists VLAN 30 as allowed but not in "allowed and active in management domain". What is wrong?

<details><summary>Answer</summary>

VLAN 30 does not exist (or is suspended) in the local VLAN database. Create it with `vlan 30` or check VTP.

</details>

**Q9.** Which RSTP mechanism allows a point-to-point link to move to forwarding without timers?

<details><summary>Answer</summary>

The proposal/agreement handshake, combined with sync (blocking downstream non-edge designated ports) on the receiving switch.

</details>

**Q10.** What happens to an EtherChannel member whose allowed-VLAN list differs from the other members?

<details><summary>Answer</summary>

It is suspended (`s` flag in `show etherchannel summary`) and does not carry traffic until the configuration matches.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-01-02-trunks-etherchannel-rstp-basics](labs/encor-lab-01-02-trunks-etherchannel-rstp-basics/README.md) | Fundamentals | Exam | DTP mode matrix, static 802.1Q trunks, static/PAgP/LACP EtherChannels, Rapid PVST+ per-VLAN roots |
| [encor-lab-01-01-mst-etherchannel-stp-guards](labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md) | Intermediate | Exam | MST region with two instances, LACP Port-channel, root guard, loop guard, BPDU guard |
| [encor-lab-01-03-layer2-campus-fault-hunt](labs/encor-lab-01-03-layer2-campus-fault-hunt/README.md) | Advanced | Exam | Seven-fault hunt: DTP auto/auto, native VLAN, LACP vs PAgP, EtherChannel guard, MST allowed-VLAN black hole, region mismatch, BPDU guard |

Related: [Module 07 — First Hop Redundancy](../07-first-hop-redundancy/README.md) (align MST roots with FHRP active gateways).

## References

- IEEE 802.1Q-2022 (includes RSTP and MSTP) — <https://standards.ieee.org/ieee/802.1Q/10323/>
- Cisco, *Understanding Multiple Spanning Tree Protocol (802.1s)* — <https://www.cisco.com/c/en/us/support/docs/lan-switching/spanning-tree-protocol/24248-147.html>
- Cisco, *Spanning Tree Protocol Enhancements using Loop Guard and BPDU Skew Detection* — <https://www.cisco.com/c/en/us/support/docs/lan-switching/spanning-tree-protocol/10596-84.html>
- Cisco, *Understanding EtherChannel Load Balancing and Redundancy* — <https://www.cisco.com/c/en/us/support/docs/lan-switching/etherchannel/12023-4.html>

## ملخص بالعربية

يتعمق هذا الموديول في تقنيات الطبقة الثانية المطلوبة في امتحان ENCOR 350-401 v1.2.
يبدأ بالـ Trunking وفق 802.1Q وبروتوكول DTP: لا يتكوّن Trunk إذا كان الطرفان على
`dynamic auto`، ويجب أن تتطابق الـ native VLAN، ولا تمر الـ VLAN إلا إذا كانت مسموحة
وموجودة وغير محذوفة بالـ pruning وفي حالة forwarding.

في EtherChannel نجمع حتى 8 روابط في `Port-channel` واحد؛ بروتوكول LACP قياسي
(active/passive) و PAgP خاص بسيسكو (desirable/auto)، ويجب أن تتطابق إعدادات كل المنافذ
الأعضاء وإلا يتم تعليقها (suspended).

بروتوكول RSTP يستخدم أدوار root و designated و alternate و backup، ويتقارب بسرعة عبر
آلية proposal/agreement. أما MST فيجمع عدداً كبيراً من الـ VLANs في عدد قليل من
الـ instances، وتنتمي المبدّلات إلى نفس الـ region فقط إذا تطابق الاسم ورقم المراجعة وجدول
ربط الـ VLANs بالـ instances. الـ IST (instance 0) هو الوحيد الذي يرسل BPDUs.

ميزات الحماية: BPDU guard على منافذ المستخدمين (PortFast) يعطّل المنفذ عند استقبال BPDU،
و root guard على منافذ التوزيع النازلة يمنع مبدّلاً غير مرغوب من أن يصبح الجذر،
و loop guard على المنافذ الصاعدة يمنع الحلقات عند توقف وصول الـ BPDUs بسبب رابط أحادي الاتجاه.
الأمر `show spanning-tree inconsistentports` و `show interfaces status err-disabled`
هما أهم أدوات التشخيص.
