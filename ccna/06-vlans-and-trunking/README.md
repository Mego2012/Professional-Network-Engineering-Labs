# Module 06 — VLANs and Trunking

**Scope:** Exam — CCNA 200-301 v1.1 (2.1, 2.2; Layer 2 hardening from 5.x)

A VLAN turns one physical switch fabric into several independent Layer 2
networks. This module explains why VLANs exist, how access ports (data and
voice) and 802.1Q trunks work, what the native VLAN really does, how DTP and VTP
behave, and how to harden trunks against VLAN hopping. The reference lab builds
a two-switch, three-VLAN network with a hardened trunk.

## Learning Objectives

- Explain how VLANs segment broadcast domains and improve security, performance and manageability.
- Create and name normal-range VLANs and assign access ports, including a voice VLAN for IP phones.
- Configure static 802.1Q trunks with a dedicated native VLAN and an explicit allowed-VLAN list.
- Describe DTP modes and the resulting trunk/access outcome, and disable DTP.
- Describe VTP modes and the risk of the configuration revision number (supplementary).
- Verify VLAN membership and trunk state with `show vlan brief`, `show interfaces trunk` and `show interfaces switchport`.
- Troubleshoot native VLAN mismatches, missing VLANs, allowed-list errors and inactive access ports.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 2.1 Configure and verify VLANs (normal range) spanning multiple switches — access ports (data and voice), default VLAN, InterVLAN connectivity | Key Concepts; Labs 06-01, 06-02 (voice), 06-03; inter-VLAN routing in [Module 07](../07-inter-vlan-routing/README.md) |
| 2.2 Configure and verify interswitch connectivity — trunk ports, 802.1Q, native VLAN | Key Concepts — 802.1Q; Labs 06-01, 06-03 |
| v2.0 2.2 Edge-host switch port attributes — VoIP phone (2.2.c), virtualized hosts (2.2.d), network appliances (2.2.e) | Key Concepts — Edge-host port profiles; Labs 06-02, 06-06, 06-07, 06-08 |
| 2.3 CDP/LLDP (used to verify trunks) | [Module 01](../01-network-fundamentals/README.md) |
| 5.x Security — VLAN hopping mitigation (unused native VLAN, DTP off, black-hole VLAN) | Key Concepts — Trunk security |

> VTP and DTP are not listed as separate objectives in v1.1 but appear in
> troubleshooting contexts; they are covered here as supplementary material.
> Confirm the v2.0 objective list (live 2027-02-03) on Cisco's exam page.

## Key Concepts

### Why VLANs?

Without VLANs every port on every connected switch is in one broadcast domain:
ARP, DHCP and other broadcasts reach every host, any host can reach any other at
Layer 2, and moving a user means re-cabling. A VLAN is a logical broadcast
domain defined in the switch. Benefits:

- **Smaller broadcast domains** — less flooding, better performance.
- **Security** — departments are isolated at Layer 2; traffic between VLANs must pass a router or firewall where it can be filtered.
- **Flexibility** — group users by function, not by physical location.
- **One subnet per VLAN** — the universal design rule: VLAN 10 ↔ 10.0.10.0/24.

```mermaid
flowchart LR
    subgraph SW1["SW1"]
        A1["Gi0/1 VLAN 10"]
        A2["Gi0/2 VLAN 20"]
    end
    subgraph SW2["SW2"]
        B1["Gi0/1 VLAN 10"]
        B2["Gi0/2 VLAN 20"]
    end
    SW1 == "802.1Q trunk Gi0/0 — Gi0/0<br/>tags VLAN 10, 20, 99; native 999 untagged" === SW2
    PC1["PC1 SALES"] --- A1
    PC2["PC2 ENGINEERING"] --- A2
    PC3["PC3 SALES"] --- B1
    PC4["PC4 ENGINEERING"] --- B2
```

### VLAN ranges and defaults

| Range | Use | Notes |
|---|---|---|
| 0, 4095 | Reserved | Not usable |
| 1 | Default VLAN | All ports start here; cannot be deleted; carries CDP/VTP/DTP/PAgP by default; avoid for user traffic |
| 2–1001 | Normal range | Stored in `vlan.dat` (flash) in VTP server/client mode |
| 1002–1005 | Legacy FDDI/Token Ring | Cannot be deleted |
| 1006–4094 | Extended range | Require VTP transparent (VTPv1/2) or VTPv3; stored in running-config |

### Access ports: data and voice

An access port belongs to one data VLAN and sends/receives **untagged** frames.
An access port can additionally carry a **voice VLAN**: the switch tells a Cisco
IP phone (via CDP, or LLDP-MED for third-party phones) which VLAN to use; the
phone tags its own voice traffic with that VLAN (and CoS 5), while the PC
connected behind the phone stays untagged in the data VLAN.

```text
interface GigabitEthernet0/1
 switchport mode access
 switchport access vlan 10
 switchport voice vlan 20
```

`show interfaces Gi0/1 switchport` then shows "Voice VLAN: 20". The port is still
an access port — it is *not* a trunk — although internally the switch handles
802.1Q-tagged voice frames.

### 802.1Q trunking

A trunk carries many VLANs on one link. 802.1Q inserts a 4-byte tag after the
source MAC address:

| Field | Bits | Meaning |
|---|---|---|
| TPID | 16 | 0x8100 — identifies a tagged frame |
| PCP | 3 | 802.1p priority (CoS 0–7) |
| DEI | 1 | Drop eligible indicator |
| VID | 12 | VLAN ID (1–4094) |

Because the tag changes the frame, the FCS is recalculated. ISL, Cisco's older
encapsulation, wrapped the whole frame and is obsolete; many newer switches
support only 802.1Q (hence `switchport trunk encapsulation dot1q` is rejected on
a 2960 and required on IOSvL2/3560/3750).

**Native VLAN.** Frames in the native VLAN cross the trunk *untagged*; untagged
frames received on a trunk are put into the native VLAN. Default is VLAN 1. Both
ends must agree, otherwise traffic silently leaks between VLANs and CDP logs
`%CDP-4-NATIVE_VLAN_MISMATCH`. Best practice: set the native VLAN to an unused
VLAN (999 in this academy) on every trunk — or use `vlan dot1q tag native` to tag
it too.

**Allowed list.** By default a trunk allows VLANs 1–4094. Restrict it to the
VLANs that should cross the link. `switchport trunk allowed vlan 10,20` *replaces*
the list; use `add`, `remove`, `except` or `none` on live trunks.

A VLAN appears in "active" on a trunk only if it exists locally, is allowed,
and STP is forwarding for it. Compare the three lists in `show interfaces trunk`.

### Dynamic Trunking Protocol (DTP)

| Local \ Remote | `access` | `dynamic auto` | `dynamic desirable` | `trunk` |
|---|---|---|---|---|
| `access` | Access | Access | Access | Mismatch (not recommended) |
| `dynamic auto` | Access | **Access** | Trunk | Trunk |
| `dynamic desirable` | Access | Trunk | Trunk | Trunk |
| `trunk` | Mismatch | Trunk | Trunk | Trunk |

- Default on many Catalyst models (2960, IOSvL2) is `dynamic auto` — two default switches therefore form an **access** link, not a trunk.
- `switchport nonegotiate` stops DTP frames; it requires `mode access` or `mode trunk`.
- An attacker running DTP against a `dynamic` port can form a trunk and see every VLAN (switch spoofing). Always hard-code the mode.

### VLAN Trunking Protocol (VTP) — supplementary

VTP propagates the VLAN database (names and IDs, not port assignments) between
switches in the same VTP domain over trunks.

| Mode | Creates/modifies VLANs | Forwards adverts | Syncs to adverts |
|---|---|---|---|
| Server (default) | Yes | Yes | Yes |
| Client | No | Yes | Yes |
| Transparent | Yes (locally only) | Yes (v2) | No |
| Off (v3) | Yes (locally only) | No | No |

Danger: a switch with a **higher configuration revision** joining the domain
overwrites everyone's VLAN database — possibly deleting production VLANs.
Reset the revision (change the domain name or set transparent and back) before
connecting any switch. Many enterprises use `vtp mode transparent` (as the
reference lab does) or VTPv3 with a primary server.

### Trunk security checklist

| Threat | Mitigation |
|---|---|
| Switch spoofing (DTP) | `switchport mode access` / `trunk` + `switchport nonegotiate` |
| Double-tagging (native VLAN) | Native VLAN = unused VLAN not assigned to any access port; or `vlan dot1q tag native` |
| Unused ports | Assign to black-hole VLAN 666 and `shutdown` |
| VLAN 1 control-plane exposure | No user ports or management SVI in VLAN 1; prune VLAN 1 from trunks where supported |
| Unwanted VLAN spread | Explicit `switchport trunk allowed vlan` lists |

### Edge-host port profiles

**Scope:** Exam — CCNA 200-301 v2.0 objective 2.2 (live 2027-02-03): switch port attributes for desktops/printers/IoT,
access points, VoIP phones, **virtualized hosts** and **network appliances**. The first three are covered above and in
Module 11; this section explains the last two and compares all of them.

An *edge port* connects an end system rather than another switch. Good practice is to define one **port profile** per
device type (mode, VLANs, STP edge behaviour, protection) and apply it consistently.

#### Virtualized hosts

A hypervisor (ESXi, Hyper-V, KVM/Proxmox) runs a **virtual switch** in software. VMs attach to *port groups*, each
normally bound to one VLAN ID, and the vSwitch tags their frames before they leave a physical NIC. The physical
switch therefore sees one port carrying **many MAC addresses in several VLANs**: the host's own interfaces
(management, storage, live migration) plus every VM.

| Attribute | Recommended setting | Why |
|---|---|---|
| Mode | Static 802.1Q trunk, `switchport nonegotiate` | Several port groups/VLANs per NIC; hosts do not speak DTP |
| Allowed VLANs | Only the port groups the host uses | Limits flooding and blast radius |
| Native VLAN | Unused VLAN (for example 999); tag every real network on the host | Avoids the "management VLAN became native and stopped working" mismatch |
| Spanning tree | `spanning-tree portfast edge trunk` (older IOS: `portfast trunk`) + `bpduguard enable` | A vSwitch neither runs STP nor loops between uplinks; edge ports forward at once after a host reboot or VM move |
| Port security | Off, or a generous MAC limit | VMs and migrations add and move MACs constantly |
| Redundancy | Two NICs to two switches (host-side teaming) or an LACP bundle if the vSwitch supports it | Match the teaming mode on the host: LACP only with LACP, static only with `mode on`, "route based on originating port" with independent ports |

A VM that bridges two vNICs, or a host administrator who enables STP on a Linux bridge, makes the host send BPDUs:
BPDU guard then err-disables the port — the guard is right, the host configuration is wrong.

#### Network appliances

Appliances are dedicated systems such as firewalls/NGFWs, IPS sensors, load balancers, WAN optimisers, wireless
controllers and packet brokers. How the switch port is configured depends on **how the appliance forwards**:

| Appliance type | Typical attachment | Switch-port attributes |
|---|---|---|
| Routed firewall / load balancer (Layer 3 hop) | Inside/outside/DMZ as separate access ports, or one LACP bundle carrying the zones as tagged VLANs | Access or trunk with an explicit allowed list; LACP `mode active`; PortFast (edge) and BPDU guard; no SVI on the switch for VLANs that must stay behind the firewall |
| Transparent (bridging) firewall or inline IPS | Two ports in two VLANs that the appliance bridges | **No BPDU guard** — the appliance forwards BPDUs between the VLANs and STP must see them; no PortFast if a loop through the appliance is possible |
| Passive IDS / probe / recorder | SPAN or TAP destination | `monitor session` destination port; receives copies, sends nothing, no IP address on the sensor port |
| Appliance management port | Dedicated access port in the management VLAN | Kept out of the data-plane VLANs (out-of-band), often in a separate VRF on the appliance |
| HA pair | Data ports of both units in the same VLANs; a dedicated failover/state link | Failover link in its own VLAN or a direct cable; members of a bundle configured identically |

Ports facing appliances are high-value: document them, use descriptions, and prefer LACP over static bundles so a
mis-cabled or misconfigured appliance cannot silently black-hole half of the flows.

#### Comparison of edge profiles

| Device | Mode | VLANs | STP | Typical extras |
|---|---|---|---|---|
| Desktop / printer / IoT | Access | 1 data VLAN | PortFast + BPDU guard | Port security, 802.1X/MAB |
| IP phone (+ PC) | Access + voice VLAN | Data untagged, voice tagged | PortFast + BPDU guard | PoE, CDP/LLDP-MED, QoS trust |
| Access point | Access (FlexConnect/standalone: trunk) | AP management (+ WLAN VLANs) | PortFast (edge/edge trunk) | PoE |
| Virtualized host | Trunk | VM + host VLANs, unused native | PortFast edge trunk + BPDU guard | Allowed list, teaming/LACP |
| Network appliance | Access, trunk or LACP bundle; SPAN for passive | Per zone | Depends on routed vs bridging mode | Out-of-band management port |

Labs: [06-06](labs/ccna-lab-06-06-edge-host-port-profiles/README.md) builds the phone, hypervisor and appliance
profiles, [06-07](labs/ccna-lab-06-07-appliance-lacp-uplinks/README.md) attaches a firewall with LACP, out-of-band
management and an IDS on SPAN, and [06-08](labs/ccna-lab-06-08-edge-host-fault-hunt/README.md) troubleshoots all three.

## Configuration Reference

```text
! VLAN database
vlan 10
 name SALES
vlan 20
 name ENGINEERING
vlan 99
 name MGMT
vlan 666
 name BLACKHOLE
vlan 999
 name NATIVE-UNUSED
!
! Access port with voice VLAN
interface GigabitEthernet0/1
 switchport mode access
 switchport access vlan 10
 switchport voice vlan 20
 switchport nonegotiate
 spanning-tree portfast
!
! Static, hardened 802.1Q trunk
interface GigabitEthernet0/0
 switchport trunk encapsulation dot1q       ! IOSvL2/3560/3750 only
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
!
! Editing a live allowed list
interface GigabitEthernet0/0
 switchport trunk allowed vlan add 30
 switchport trunk allowed vlan remove 20
!
! Unused ports
interface range GigabitEthernet0/3, GigabitEthernet1/0 - 3
 switchport mode access
 switchport access vlan 666
 shutdown
!
! VTP
vtp mode transparent
! vtp domain LAB / vtp version 3 / vtp password CHANGE_ME_LAB_ONLY (if VTP is used)
!
! Management SVI outside VLAN 1
interface Vlan99
 ip address 192.168.99.11 255.255.255.0
ip default-gateway 192.168.99.254
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show vlan brief` | VLAN IDs, names, `active` status, access ports per VLAN (trunk ports are **not** listed) |
| `show vlan id 10` | Ports and status for one VLAN |
| `show interfaces trunk` | Mode (`on`, `desirable`, `auto`), encapsulation, status `trunking`, native VLAN, allowed / active / forwarding VLAN lists |
| `show interfaces Gi0/1 switchport` | Administrative vs operational mode, access VLAN (and "Inactive"), voice VLAN, negotiation of trunking, native VLAN |
| `show dtp interface Gi0/0` | DTP state |
| `show vtp status` | Mode, domain, configuration revision, number of VLANs |
| `show cdp neighbors detail` | Native VLAN advertised by the neighbour (mismatch detection) |
| `show mac address-table vlan 10` | Hosts learned per VLAN, including across the trunk |
| `show spanning-tree vlan 10` | Trunk port forwarding for the VLAN |

## Troubleshooting

```mermaid
flowchart TD
    A["Two hosts in the same VLAN on different switches cannot ping"] --> B{"show vlan brief: ports in right VLAN, VLAN exists on both?"}
    B -- No --> B1["Assign port / create VLAN (inactive port = missing VLAN)"]
    B -- Yes --> C{"show interfaces trunk: trunking on both ends?"}
    C -- No --> C1["DTP mismatch (auto/auto) or mode access; set mode trunk"]
    C -- Yes --> D{"VLAN in allowed AND active AND forwarding lists?"}
    D -- "Not allowed" --> D1["switchport trunk allowed vlan add N"]
    D -- "Not forwarding" --> D2["STP blocking / PVID inconsistent: check native VLAN"]
    D -- Yes --> E["Check host IP/mask, port security, MAC table"]
```

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| Native VLAN mismatch | `%CDP-4-NATIVE_VLAN_MISMATCH`, STP `*PVID_Inc`, leaks between VLANs | `show interfaces trunk` both ends | Same native VLAN both sides |
| VLAN not allowed | One VLAN fails across the trunk, others work | Allowed list | `allowed vlan add` |
| VLAN missing on one switch | Access port "Inactive", VLAN missing from active list on trunk | `show vlan brief`, `show interfaces switchport` | Create the VLAN |
| Both ends `dynamic auto` | Link is access, not trunk; only VLAN 1 passes | `show interfaces switchport` → "Operational Mode: static access" | `switchport mode trunk` on at least one end (preferably both) |
| Encapsulation not set (IOSvL2/3560) | `Command rejected: An interface whose trunk encapsulation is "Auto" can not be configured to "trunk" mode` | — | `switchport trunk encapsulation dot1q` first |
| VTP revision overwrite | VLANs disappear network-wide after adding a switch | `show vtp status` revision number | Restore VLANs; use transparent/VTPv3; reset revision before connecting |

## Knowledge Check

**Q1.** Why does each VLAN normally map to exactly one IP subnet?

<details><summary>Answer</summary>

A VLAN is one broadcast domain, and hosts use ARP (broadcast) to reach hosts in their own subnet. Mapping one subnet to one VLAN keeps Layer 2 and Layer 3 boundaries aligned so that inter-subnet traffic is always routed.

</details>

**Q2.** What happens to an untagged frame that arrives on an 802.1Q trunk port?

<details><summary>Answer</summary>

It is placed into the trunk's native VLAN (VLAN 1 by default).

</details>

**Q3.** Two switches are connected with both ports in the default `dynamic auto` mode. What kind of link results?

<details><summary>Answer</summary>

An access link — neither side actively initiates trunking. At least one side must be `trunk` or `dynamic desirable`.

</details>

**Q4.** What is the difference between `switchport trunk allowed vlan 30` and `switchport trunk allowed vlan add 30`?

<details><summary>Answer</summary>

The first replaces the whole allowed list with only VLAN 30 (removing every other VLAN); the second adds VLAN 30 to the existing list.

</details>

**Q5.** How does an IP phone learn its voice VLAN, and is the switch port a trunk?

<details><summary>Answer</summary>

The switch advertises the voice VLAN with CDP (or LLDP-MED). The phone tags voice frames with that VLAN while the PC behind it stays untagged in the access (data) VLAN. The port remains an access port with a voice VLAN, not a trunk.

</details>

**Q6.** An access port shows "Access Mode VLAN: 30 (Inactive)". What is the cause?

<details><summary>Answer</summary>

VLAN 30 does not exist in the switch's VLAN database (it was never created or was deleted). Create it with `vlan 30`.

</details>

**Q7.** Name three controls that mitigate VLAN hopping.

<details><summary>Answer</summary>

Hard-code access/trunk mode and disable DTP (`switchport nonegotiate`); use an unused VLAN as native VLAN (or tag the native VLAN); place unused ports in a shut-down black-hole VLAN and keep user ports out of VLAN 1.

</details>

**Q8.** In which VTP mode can a switch create VLANs that are not advertised to or overwritten by other switches?

<details><summary>Answer</summary>

Transparent mode (or `off` in VTPv3). It keeps a local VLAN database and (in VTPv2) forwards VTP advertisements without applying them.

</details>

**Q9.** Which `show interfaces trunk` list tells you which VLANs actually carry traffic on a trunk?

<details><summary>Answer</summary>

"Vlans in spanning tree forwarding state and not pruned" — a VLAN must be allowed, exist locally (active) and be in STP forwarding state.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-06-01-vlans-trunking](labs/ccna-lab-06-01-vlans-trunking/README.md) | 1 Fundamentals | VLANs, access ports, hardened 802.1Q trunk, native VLAN 999, black-hole VLAN, SSH on management VLAN | Beginner |
| [ccna-lab-06-02-vtp-voice-management-vlan](labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) | 2 Intermediate | VTP server/client/transparent and the revision-overwrite risk, data + voice VLAN desk ports, SSH-only management VLAN with VTY ACL | Intermediate |
| [ccna-lab-06-03-multi-switch-vlan-fault-hunt](labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) | 3 Advanced | Four-switch fault hunt: native mismatch, DTP auto/auto, allowed list, VLAN missing on a transit switch, wrong access VLAN | Advanced |
| [ccna-lab-06-04-default-vlan-migration](labs/ccna-lab-06-04-default-vlan-migration/README.md) | 1 Fundamentals | Inventory the default VLAN, prove VLAN 1 cannot be deleted or renamed, migrate users, management and the trunk off VLAN 1, verify CDP still works | Beginner |
| [ccna-lab-06-05-vlan1-cutover-fault-hunt](labs/ccna-lab-06-05-vlan1-cutover-fault-hunt/README.md) | 3 Advanced | Audit every VLAN 1 dependency in a half-migrated campus, fix four planted faults (allowed list, native VLAN 1, printer port, VLAN 1 exposure), write and run a cutover runbook | Advanced |
| [ccna-lab-06-06-edge-host-port-profiles](labs/ccna-lab-06-06-edge-host-port-profiles/README.md) | 1 Fundamentals | Edge-host port profiles: IP phone (data + voice VLAN), virtualization host (edge trunk to a vSwitch with a VM) and routed firewall appliance; MAC/VLAN evidence per port | Beginner |
| [ccna-lab-06-07-appliance-lacp-uplinks](labs/ccna-lab-06-07-appliance-lacp-uplinks/README.md) | 2 Intermediate | Firewall appliance on an LACP bundle carrying inside/DMZ VLANs, out-of-band management port in its own VRF, IDS sensor on SPAN, member-failure measurement | Intermediate |
| [ccna-lab-06-08-edge-host-fault-hunt](labs/ccna-lab-06-08-edge-host-fault-hunt/README.md) | 3 Advanced | Six edge-port faults: voice VLAN dot1p and pruned, BPDU guard tripped by a vSwitch, missing VM VLAN, native-VLAN mismatch on a hypervisor trunk, static bundle vs LACP appliance | Advanced |

Lab 06-01 is continued in [Module 07](../07-inter-vlan-routing/README.md), where a router-on-a-stick adds inter-VLAN routing to the same VLANs.

Previous: [05 — Subnetting and VLSM](../05-subnetting-and-vlsm/README.md) · Next: [07 — Inter-VLAN Routing](../07-inter-vlan-routing/README.md)

### References

- IEEE 802.1Q — Bridges and Bridged Networks: <https://standards.ieee.org/ieee/802.1Q/>
- Cisco — Catalyst 2960-X VLAN Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/vlan/configuration_guide/b_1527e_vlan_2960x_cg.html>
- Cisco — Configuring Voice VLAN: <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9300/software/release/17-9/configuration_guide/vlan/b_179_vlan_9300_cg/configuring_voice_vlan.html>
- Cisco — VLAN Security White Paper: <https://www.cisco.com/c/en/us/products/collateral/switches/catalyst-6500-series-switches/white_paper_c11_603839.html>

## ملخص بالعربية

الـ VLAN هي مجال بث (Broadcast domain) منطقي داخل الـ Switch، وتتيح تقسيم الشبكة حسب القسم أو
الوظيفة بدلاً من الموقع الفعلي، مما يقلل الـ Broadcast ويحسن الأمان لأن الاتصال بين VLANs المختلفة
يجب أن يمر عبر جهاز توجيه. القاعدة: كل VLAN تقابلها شبكة فرعية (Subnet) واحدة. الـ VLAN 1 هي
الافتراضية ولا يُنصح باستخدامها لحركة المستخدمين.

المنفذ من نوع Access ينتمي إلى VLAN بيانات واحدة، ويمكن إضافة Voice VLAN للهاتف IP الذي يتعلمها
عبر CDP أو LLDP-MED. أما الـ Trunk فيحمل عدة VLANs باستخدام معيار 802.1Q الذي يضيف وسماً (Tag)
بطول 4 بايت يحتوي رقم الـ VLAN. إطارات الـ Native VLAN تمر بدون وسم، ويجب أن تتطابق على الطرفين
وإلا يحدث تسرب بين VLANs. أفضل ممارسة: استخدام VLAN غير مستخدمة (999) كـ Native وتحديد قائمة
Allowed VLANs صراحة، مع الانتباه إلى أن الأمر بدون `add` يستبدل القائمة كاملة.

بروتوكول DTP يتفاوض على تكوين الـ Trunk، ووضعان `dynamic auto` على الطرفين ينتجان رابط Access،
لذلك نحدد الوضع يدوياً ونوقف DTP بالأمر `switchport nonegotiate`. بروتوكول VTP ينشر قاعدة بيانات
VLANs، لكن رقم المراجعة (Revision) الأعلى قد يمسح VLANs في الشبكة كلها، لذلك نستخدم وضع Transparent.
للتحقق: `show vlan brief` و`show interfaces trunk` و`show interfaces switchport`.
