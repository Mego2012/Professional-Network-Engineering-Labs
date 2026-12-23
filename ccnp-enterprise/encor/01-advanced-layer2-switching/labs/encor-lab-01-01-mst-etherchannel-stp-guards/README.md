# Lab 01-01 — MST, LACP EtherChannel and STP Protection Design

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: Layer 2)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-01-01-mst-etherchannel-stp-guards` |
| Track / Module | CCNP ENCOR — [01 Advanced Layer 2 Switching](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2), VPCS (free). 6 nodes — drop the PCs to fit CML-Free |
| Image | Cisco IOSvL2 15.2 (all four switches); VPCS for hosts |
| Exam mapping | ENCOR 350-401 v1.2 — Infrastructure / Layer 2: EtherChannel, RSTP/MST, root guard, BPDU guard |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build an LACP EtherChannel between two distribution switches and verify consistent member configuration.
- Configure an MST region (`CAMPUS`, revision 1) with two instances and deterministic roots for load sharing.
- Apply root guard on distribution downlinks, loop guard on access uplinks, and PortFast + BPDU guard on edge ports.
- Trigger and recover from root-inconsistent and BPDU-guard err-disabled conditions.

## 2. Scenario

A campus building has two distribution switches (DSW1, DSW2) and two access
switches (ASW1, ASW2), each dual-homed. The network team runs dozens of VLANs and
wants to replace Rapid PVST+ with MST to cut BPDU and CPU load. Requirements:

- VLANs 10 and 20 (users, voice) must forward via DSW1; VLANs 30 and 40 (guest, printers) via DSW2, so both uplinks carry traffic.
- The DSW1–DSW2 interconnect must survive a single cable failure without an STP reconvergence.
- No access switch or user device may ever become root, and a user plugging a home switch into a desk port must not affect the network.
- A unidirectional fibre failure on an uplink must not create a loop.

The default gateways (10.0.x.254) are provided later by FHRP in
[Module 07](../../../07-first-hop-redundancy/README.md); this lab is pure Layer 2.

## 3. Required Devices

| Device | Role | Image (GNS3 / EVE-NG / CML) | Qty |
|---|---|---|---|
| DSW1 | Distribution, root MSTI 0 and 1 | IOSvL2 15.2 | 1 |
| DSW2 | Distribution, root MSTI 2 | IOSvL2 15.2 | 1 |
| ASW1, ASW2 | Access switches | IOSvL2 15.2 | 2 |
| PC1, PC2 | End hosts | VPCS | 2 |

IOSvL2 provides `GigabitEthernet0/0`–`0/3` and `1/0`–`1/3` with four interface
groups; adjust if your node definition exposes more. MST and LACP are fully
supported on IOSvL2; data-plane forwarding of EtherChannel hashing is simplified
in the emulator, so verify control-plane state rather than throughput.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>MGMT 10.0.99.11<br/>root MSTI 0, 1"] == "Gi0/0 + Gi0/1 — Po1 LACP — Gi0/0 + Gi0/1" === DSW2["DSW2<br/>MGMT 10.0.99.12<br/>root MSTI 2"]
    DSW1 -- "Gi0/2 — Gi0/0" --- ASW1["ASW1<br/>MGMT 10.0.99.13"]
    DSW1 -- "Gi0/3 — Gi0/0" --- ASW2["ASW2<br/>MGMT 10.0.99.14"]
    DSW2 -- "Gi0/2 — Gi0/1" --- ASW1
    DSW2 -- "Gi0/3 — Gi0/1" --- ASW2
    ASW1 -- "Gi1/0 VLAN 10" --- PC1["PC1<br/>10.0.10.11/24"]
    ASW2 -- "Gi1/0 VLAN 30" --- PC2["PC2<br/>10.0.30.12/24"]
```

All inter-switch links are 802.1Q trunks, native VLAN 999, allowed VLANs 10,20,30,40,99.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| DSW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.254 (future) | Management |
| DSW2 | Vlan99 | 10.0.99.12/24 | 10.0.99.254 (future) | Management |
| ASW1 | Vlan99 | 10.0.99.13/24 | 10.0.99.254 (future) | Management |
| ASW2 | Vlan99 | 10.0.99.14/24 | 10.0.99.254 (future) | Management |
| PC1 | eth0 | 10.0.10.11/24 | 10.0.10.254 (future) | User, VLAN 10 |
| PC2 | eth0 | 10.0.30.12/24 | 10.0.30.254 (future) | Guest, VLAN 30 |

## 6. VLAN Table

| VLAN | Name | Subnet | MST instance | Root (primary / secondary) | Access ports |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 1 | DSW1 / DSW2 | ASW1 Gi1/0 |
| 20 | VOICE | 10.0.20.0/24 | 1 | DSW1 / DSW2 | — |
| 30 | GUEST | 10.0.30.0/24 | 2 | DSW2 / DSW1 | ASW2 Gi1/0 |
| 40 | PRINTERS | 10.0.40.0/24 | 2 | DSW2 / DSW1 | — |
| 99 | MGMT | 10.0.99.0/24 | 0 (IST) | DSW1 / DSW2 | SVIs |
| 666 | BLACKHOLE | — | 0 (IST) | — | Unused ports, shutdown |
| 999 | NATIVE-UNUSED | — | 0 (IST) | — | Trunk native VLAN |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Start from factory-default switches.

## 8. Implementation Steps

**Task 1 — VLANs and VTP (all switches)**

```text
vtp mode transparent
vlan 10
 name USERS
vlan 20
 name VOICE
vlan 30
 name GUEST
vlan 40
 name PRINTERS
vlan 99
 name MGMT
vlan 666
 name BLACKHOLE
vlan 999
 name NATIVE-UNUSED
```

**Task 2 — MST region first, then switch the mode (all switches)**

Configure the region *before* `spanning-tree mode mst`, so the switch joins the
correct region immediately and you avoid a transient region mismatch:

```text
spanning-tree mst configuration
 name CAMPUS
 revision 1
 instance 1 vlan 10, 20
 instance 2 vlan 30, 40
 exit
spanning-tree mode mst
```

**Task 3 — Root placement (DSW1, DSW2)**

```text
! DSW1
spanning-tree mst 0-1 priority 24576
spanning-tree mst 2 priority 28672
! DSW2
spanning-tree mst 0-1 priority 28672
spanning-tree mst 2 priority 24576
```

Static priorities are deterministic; `spanning-tree mst 1 root primary` is a macro
that computes a priority once and is not re-evaluated later.

**Task 4 — LACP Port-channel (DSW1 active, DSW2 active)**

```text
port-channel load-balance src-dst-ip
interface range GigabitEthernet0/0 - 1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,40,99
 switchport nonegotiate
 channel-protocol lacp
 channel-group 1 mode active
interface Port-channel1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,40,99
 switchport nonegotiate
 spanning-tree guard loop
```

Configure members identically; after bundling, change trunk parameters on the
`Port-channel` interface so IOS propagates them to every member.

**Task 5 — Downlinks with root guard (DSW1, DSW2 Gi0/2 and Gi0/3)**

```text
interface range GigabitEthernet0/2 - 3
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,30,40,99
 switchport nonegotiate
 spanning-tree guard root
```

**Task 6 — Access switches: uplinks, loop guard, edge ports**

```text
spanning-tree loopguard default
spanning-tree portfast edge bpduguard default
errdisable recovery cause bpduguard
errdisable recovery interval 300
interface GigabitEthernet1/0
 switchport mode access
 switchport access vlan 10          ! ASW2 uses vlan 30
 switchport nonegotiate
 spanning-tree portfast edge
```

`spanning-tree portfast edge bpduguard default` enables BPDU guard on every
PortFast edge port; the uplink trunks are not edge ports and are unaffected.

**Task 7 — Management SVIs and unused ports (all switches)** — see final configs.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show etherchannel summary` | DSW1, DSW2 | `Po1(SU)`, `Gi0/0(P)`, `Gi0/1(P)`, protocol LACP |
| `show lacp neighbor` | DSW1 | Partner is DSW2's system ID, flags `SA` |
| `show spanning-tree mst configuration` | all | Identical name, revision and mapping |
| `show spanning-tree mst 1` | ASW1 | Root = DSW1 (24577), root port Gi0/0, Gi0/1 alternate |
| `show spanning-tree mst 2` | ASW1 | Root = DSW2 (24578), root port Gi0/1, Gi0/0 alternate |
| `show spanning-tree summary` | ASW1 | Loopguard default and Portfast BPDU guard default enabled |
| `show spanning-tree interface Gi0/2 detail` | DSW1 | "Root guard is enabled on the port" |
| `ping 10.0.99.14` from DSW1 | DSW1 | Management VLAN crosses the MST topology |

## 10. Expected Output

Representative output (bridge MACs and timers will differ):

```text
DSW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        S - Layer2      U - in use
Number of channel-groups in use: 1
Number of aggregators:           1

Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi0/0(P)    Gi0/1(P)
```

```text
ASW1# show spanning-tree mst 1

##### MST1    vlans mapped:   10,20
Bridge        address 5254.0005.0003  priority      32769 (32768 sysid 1)
Root          address 5254.0001.0001  priority      24577 (24576 sysid 1)
              port    Gi0/0           cost          20000     rem hops 19

Interface        Role Sts Cost      Prio.Nbr Type
---------------- ---- --- --------- -------- --------------------------------
Gi0/0            Root FWD 20000     128.1    P2p
Gi0/1            Altn BLK 20000     128.2    P2p
Gi1/0            Desg FWD 20000     128.5    P2p Edge
```

```text
ASW1# show spanning-tree mst 2

##### MST2    vlans mapped:   30,40
Root          address 5254.0002.0002  priority      24578 (24576 sysid 2)
              port    Gi0/1           cost          20000     rem hops 19

Interface        Role Sts Cost      Prio.Nbr Type
---------------- ---- --- --------- -------- --------------------------------
Gi0/0            Altn BLK 20000     128.1    P2p
Gi0/1            Root FWD 20000     128.2    P2p
```

```text
DSW1# show spanning-tree mst configuration
Name      [CAMPUS]
Revision  1     Instances configured 3

Instance  Vlans mapped
--------  ---------------------------------------------------------------------
0         1-9,11-19,21-29,31-39,41-4094
1         10,20
2         30,40
```

## 11. Troubleshooting Scenarios

**Fault A — MST region mismatch**

- *Break it:* on ASW2 `spanning-tree mst configuration` → `revision 2`.
- *Symptoms:* ASW2 forms its own region; on DSW1/DSW2 the downlinks to ASW2 show
  type `P2p Bound(RSTP)` / boundary, and MSTI 2 traffic for ASW2 follows the IST
  topology (via DSW1) instead of DSW2.
- *Diagnose:* `show spanning-tree mst configuration digest` on ASW2 and DSW1 — the
  digests differ; `show spanning-tree mst 2` on ASW2 lists only the edge port.
- *Root cause:* revision number is part of the region identity.
- *Fix:* `revision 1` on ASW2. Use a change procedure that updates all switches in the region together.

**Fault B — Rogue root blocked by root guard**

- *Break it:* on ASW1 `spanning-tree mst 0-2 priority 0`.
- *Symptoms:* DSW1 and DSW2 log
  `%SPANTREE-2-ROOTGUARD_BLOCK: Root guard blocking port GigabitEthernet0/2 on MST0.`
  ASW1 loses connectivity to the rest of the campus (both uplinks blocked); the rest of the network keeps its roots.
- *Diagnose:* `show spanning-tree inconsistentports` on DSW1 lists Gi0/2 as *Root Inconsistent*.
- *Root cause:* ASW1 advertises a superior BPDU on a root-guarded port.
- *Fix:* `no spanning-tree mst 0-2 priority 0` on ASW1; the ports recover automatically without manual intervention.

**Fault C — LACP member suspended**

- *Break it:* on DSW2 `interface Gi0/1` → `switchport trunk allowed vlan 10,20,99`.
- *Symptoms:* `show etherchannel summary` shows `Gi0/1(s)`; the bundle runs on one link;
  syslog `%EC-5-CANNOT_BUNDLE2: Gi0/1 is not compatible with Po1 and will be suspended`.
- *Diagnose:* `show interfaces Gi0/1 trunk` vs `show interfaces Po1 trunk`.
- *Fix:* `switchport trunk allowed vlan 10,20,30,40,99` on Gi0/1 (or configure on `Port-channel1`).

**Fault D — BPDU guard err-disable**

- *Break it:* connect a second IOSvL2 to ASW1 Gi1/0 (or run `spanning-tree bpdufilter disable` tests with a switch in place of PC1).
- *Symptoms:* `%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi1/0 with BPDU Guard enabled. Disabling port.` then `%PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0`.
- *Diagnose:* `show interfaces status err-disabled`, `show errdisable recovery`.
- *Fix:* remove the switch; the port recovers after 300 s, or `shutdown` / `no shutdown` immediately.

## 12. Final Solution

DSW1 is root for the IST and MSTI 1 (VLANs 10, 20, 99) and DSW2 is root for
MSTI 2 (VLANs 30, 40), so each access switch forwards on a different uplink per
instance. DSW1–DSW2 use an LACP Port-channel with loop guard; distribution
downlinks run root guard; access switches use global loop guard and global BPDU
guard on PortFast edge ports with 300-second errdisable recovery.
Configs: [DSW1](configs/final/DSW1.cfg) · [DSW2](configs/final/DSW2.cfg) ·
[ASW1](configs/final/ASW1.cfg) · [ASW2](configs/final/ASW2.cfg).

## 13. Lessons Learned

- Define the MST region (name, revision, mapping) on every switch before enabling MST and before adding VLANs; a mapping mismatch silently splits the region.
- Set root priorities explicitly per instance; the `root primary` macro is a one-time calculation.
- Use LACP `active` rather than `on`; LACP detects mis-cabling and one-sided bundles.
- Root guard on downlinks plus loop guard on uplinks is the standard pairing; they cannot coexist on the same port.
- Align MST instance roots with the FHRP active router for the same VLANs to avoid traffic crossing the interconnect twice.

> **ملاحظة:** الـ root guard يضع المنفذ في حالة root-inconsistent ويعود تلقائياً عند توقف الـ BPDU الأفضل، بينما الـ BPDU guard يعطّل المنفذ (err-disabled) ويحتاج إلى استعادة يدوية أو مؤقت.

## 14. Cleanup and Reset

1. Return the switches to the default mode with `spanning-tree mode rapid-pvst` and clear the region with `no spanning-tree mst configuration`.
2. Remove the EtherChannel: `no interface Port-channel1` on DSW1 and DSW2, then `default interface range GigabitEthernet0/0 - 1`.
3. Re-enable any port left err-disabled by the BPDU guard test: `shutdown` / `no shutdown` on the access port.
4. Full reset: `write erase` and `reload` without saving on all four switches; `clear ip` on the VPCS hosts.
5. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards --replace`. CML: Stop → Wipe → Delete the lab.
