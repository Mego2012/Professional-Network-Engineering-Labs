# Lab 01-02 — 802.1Q Trunk Negotiation, Static/PAgP/LACP EtherChannels and Rapid PVST+ Basics

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure / Layer 2: 3.1.a, 3.1.b, 3.1.c).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-01-02-trunks-etherchannel-rstp-basics` |
| Track / Module | CCNP ENCOR — [01 Advanced Layer 2 Switching](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2), VPCS (free). 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.1.a, 3.1.b, 3.1.c (RSTP) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Predict and verify the DTP outcome of every pair of switchport modes (`access`, `trunk`, `dynamic auto`, `dynamic desirable`) and then disable DTP with `switchport nonegotiate`.
- Configure an 802.1Q trunk with an unused native VLAN and an explicit allowed-VLAN list, and read `show interfaces trunk` column by column.
- Build the same two-link bundle three ways — static (`mode on`), PAgP and LACP — and identify each in `show etherchannel summary`.
- Run Rapid PVST+, place the root per VLAN with priorities, and identify root, designated and alternate ports on the access switch.

## 2. Scenario

A new floor of the campus is being cabled before the production MST design (Lab 01-01) is rolled out.
The network team wants every engineer to prove, on a small pod, exactly how trunks and bundles form
when nothing is hard-coded, and why the team standard hard-codes them: static 802.1Q trunks, native
VLAN 999, DTP off, LACP between distribution switches, and per-VLAN root placement so that VLAN 10
uses DSW1 and VLAN 20 uses DSW2.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DSW1 | Distribution, RSTP root VLAN 10/99, test gateway | IOSvL2 15.2 | 1 |
| DSW2 | Distribution, RSTP root VLAN 20 | IOSvL2 15.2 | 1 |
| ASW1 | Access switch | IOSvL2 15.2 | 1 |
| PC1, PC2 | Hosts in VLAN 10 and VLAN 20 | VPCS | 2 |

IOSvL2 interfaces are `GigabitEthernet0/0`–`0/3` and `1/0`–`1/3`; the image reports them as 1 Gb/s, so the short STP path cost is 4 per link and 3 for a two-link Port-channel. Packet Tracer can run the DTP and EtherChannel tasks on 2960/3650 models, but its RSTP outputs differ in detail.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>Vlan10 10.0.10.1<br/>Vlan99 10.0.99.1"] -- "Gi0/0-0/1 — Gi0/0-0/1<br/>Po1 LACP, trunk native 999" --- DSW2["DSW2<br/>Vlan10 10.0.10.2<br/>Vlan99 10.0.99.2"]
    DSW1 -- "Gi0/2-0/3 — Gi0/0-0/1<br/>Po2 PAgP, trunk native 999" --- ASW1["ASW1<br/>Vlan99 10.0.99.13"]
    DSW2 -- "Gi0/2 — Gi0/2<br/>single trunk (DTP exercise)" --- ASW1
    ASW1 -- "Gi1/0 VLAN 10<br/>10.0.10.0/24" --- PC1["PC1<br/>10.0.10.11"]
    ASW1 -- "Gi1/1 VLAN 20<br/>10.0.20.0/24" --- PC2["PC2<br/>10.0.20.12"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DSW1 | Vlan10 | 10.0.10.1/24 | USERS gateway |
| DSW1 | Vlan20 | 10.0.20.1/24 | VOICE gateway |
| DSW1 | Vlan99 | 10.0.99.1/24 | Management |
| DSW2 | Vlan10 | 10.0.10.2/24 | Test SVI |
| DSW2 | Vlan20 | 10.0.20.2/24 | Test SVI |
| DSW2 | Vlan99 | 10.0.99.2/24 | Management |
| ASW1 | Vlan99 | 10.0.99.13/24, default gateway 10.0.99.1 | Management |
| PC1 | eth0 | 10.0.10.11/24, gw 10.0.10.1 | VLAN 10 |
| PC2 | eth0 | 10.0.20.12/24, gw 10.0.20.1 | VLAN 20 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (DSW1) | ASW1 Gi1/0 |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 (DSW1) | ASW1 Gi1/1 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 (DSW1) | SVIs only |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on every trunk, carries no user traffic |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |

Start from switches with only a hostname. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — VLANs, VTP transparent and SVIs (all switches)**

```text
vtp mode transparent
vlan 10
 name USERS
vlan 20
 name VOICE
vlan 99
 name MGMT
vlan 999
 name NATIVE-UNUSED
```

Add the SVIs from the addressing table and `ip routing` on DSW1 and DSW2. Configure the PC ports on ASW1 as access ports (`switchport mode access`, `switchport access vlan 10|20`, `spanning-tree portfast edge`).

**Task 2 — Watch DTP decide (DSW2 Gi0/2 ↔ ASW1 Gi0/2)**

Fill in the table by applying each mode pair, waiting 30 seconds, and running `show interfaces Gi0/2 switchport | include Administrative Mode|Operational Mode` and `show dtp interface Gi0/2` on both ends. Set `switchport trunk encapsulation dot1q` first on both sides.

| DSW2 Gi0/2 | ASW1 Gi0/2 | Predict | Observed operational mode |
|---|---|---|---|
| `switchport mode dynamic auto` | `switchport mode dynamic auto` | access | |
| `switchport mode dynamic desirable` | `switchport mode dynamic auto` | trunk | |
| `switchport mode trunk` | `switchport mode dynamic auto` | trunk | |
| `switchport mode trunk` + `switchport nonegotiate` | `switchport mode dynamic desirable` | access on ASW1 (no DTP frames arrive) | |
| `switchport mode access` | `switchport mode dynamic desirable` | access | |

Finish with the standard on both ends:

```text
interface GigabitEthernet0/2
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
```

**Task 3 — Static EtherChannel first (DSW1 Gi0/2-0/3 ↔ ASW1 Gi0/0-0/1)**

```text
interface range GigabitEthernet0/2 - 3
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
 channel-group 2 mode on
```

Use `interface range GigabitEthernet0/0 - 1` on ASW1. `show etherchannel 2 summary` shows `Po2(SU)` with protocol `-`: nothing was negotiated. Note that `mode on` would bundle even if the far end were miscabled — the reason the team prefers a protocol.

**Task 4 — Convert Po2 to PAgP**

On both switches: `no interface Port-channel2`, then on the member range `channel-protocol pagp` and `channel-group 2 mode desirable` (DSW1) / `channel-group 2 mode auto` (ASW1). Configure trunk settings on `interface Port-channel2` too — the logical interface owns the Layer 2 configuration. `show etherchannel 2 summary` now lists protocol `PAgP`; `show pagp neighbor` names the partner and its ports.

**Task 5 — LACP between the distribution switches (Po1)**

```text
! DSW1
interface range GigabitEthernet0/0 - 1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
 channel-protocol lacp
 channel-group 1 mode active
! DSW2: same, with channel-group 1 mode passive
```

`show lacp neighbor` shows the partner system ID and the `SA` (slow, active) / `SP` (slow, passive) flags.

**Task 6 — Rapid PVST+ and per-VLAN root placement**

```text
! all switches
spanning-tree mode rapid-pvst
! DSW1
spanning-tree vlan 10,99 priority 24576
spanning-tree vlan 20 priority 28672
! DSW2
spanning-tree vlan 10,99 priority 28672
spanning-tree vlan 20 priority 24576
```

Before verifying, predict ASW1's root port for each VLAN with short path costs (Gi link 4, two-link Po 3):
VLAN 10 — Po2 (cost 3) direct to DSW1 beats Gi0/2 (4 + 3 via DSW2); VLAN 20 — Gi0/2 (cost 4) direct to DSW2 beats Po2 (3 + 3 via DSW1).

**Task 7 — End-to-end test**

From PC1 `ping 10.0.10.1` and `ping 10.0.20.12`; from PC2 `ping 10.0.20.1`. All succeed through DSW1 routing between the SVIs.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show interfaces trunk` | all | Each trunk: mode `on`, encapsulation 802.1q, native 999, allowed 10,20,99, and the VLANs in STP forwarding state |
| `show dtp interface Gi0/2` | ASW1 | During Task 2: DTP TOS/TAS/TNS states; after Task 2 no DTP packets are sent (nonegotiate) |
| `show interfaces Gi0/2 switchport` | ASW1 | `Negotiation of Trunking: Off`, operational mode trunk |
| `show etherchannel summary` | DSW1 | Po1 `(SU)` LACP with `Gi0/0(P) Gi0/1(P)`; Po2 `(SU)` PAgP with `Gi0/2(P) Gi0/3(P)` |
| `show lacp neighbor` / `show pagp neighbor` | DSW1 | The bundle has a negotiating partner (mode on would show none) |
| `show spanning-tree root` | ASW1 | VLAN 10 root DSW1 via Po2, VLAN 20 root DSW2 via Gi0/2 |
| `show spanning-tree vlan 20` | ASW1 | Gi0/2 Root FWD, Po2 Altn BLK — per-VLAN load sharing |
| `show spanning-tree vlan 10 bridge` | DSW1 | `This bridge is the root`, priority 24586 (24576 + VLAN ID) |

## 10. Expected Output

Representative output (timers, MACs and port numbers vary):

```text
ASW1# show interfaces trunk
Port        Mode             Encapsulation  Status        Native vlan
Gi0/2       on               802.1q         trunking      999
Po2         on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/2       10,20,99
Po2         10,20,99

Port        Vlans allowed and active in management domain
Gi0/2       10,20,99
Po2         10,20,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/2       20
Po2         10,99
```

```text
DSW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        S - Layer2      U - in use
Number of channel-groups in use: 2
Group  Port-channel  Protocol    Ports
------+-------------+-----------+------------------------------------
1      Po1(SU)         LACP      Gi0/0(P)    Gi0/1(P)
2      Po2(SU)         PAgP      Gi0/2(P)    Gi0/3(P)
```

```text
ASW1# show spanning-tree vlan 20
VLAN0020
  Spanning tree enabled protocol rstp
  Root ID    Priority    24596
             Address     5254.0002.0000
             Cost        4
             Port        3 (GigabitEthernet0/2)
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- ----------------
Gi0/2               Root FWD 4         128.3    P2p
Gi1/1               Desg FWD 4         128.6    P2p Edge
Po2                 Altn BLK 3         128.65   P2p
```

```text
ASW1# show dtp interface GigabitEthernet0/2 | include TOS|TAS|TNS
  TOS/TAS/TNS:                              ACCESS/AUTO/ACCESS     <- Task 2 row 1 (auto + auto)
```

## 11. Troubleshooting Scenarios

**Fault A — Two "auto" ends never trunk**

- *Break it:* on DSW2 and ASW1 Gi0/2 set `switchport mode dynamic auto` and remove `switchport nonegotiate`.
- *Symptoms:* silent at first — VLAN 20 traffic from ASW1 fails over to Po2 (via DSW1 and Po1), so pings still work, but `show interfaces trunk` no longer lists Gi0/2 and the per-VLAN load sharing is gone.
- *Diagnose:* `show interfaces Gi0/2 switchport` → Administrative Mode `dynamic auto`, Operational Mode `static access`; `show dtp interface Gi0/2` shows both sides waiting.
- *Root cause:* `dynamic auto` only answers DTP; neither side asks.
- *Fix:* `switchport mode trunk` and `switchport nonegotiate` on both ends.

**Fault B — `mode on` facing PAgP**

- *Break it:* on ASW1 `no interface Port-channel2`, then `channel-group 2 mode on` on Gi0/0-0/1 while DSW1 stays `desirable`.
- *Symptoms:* DSW1 shows `Gi0/2(I) Gi0/3(I)` (stand-alone) and STP treats the two links separately; ASW1 may log `%PM-4-ERR_DISABLE: channel-misconfig` when EtherChannel guard detects the mismatch.
- *Diagnose:* `show etherchannel summary` on both sides, `show pagp neighbor` (empty on DSW1), `show interfaces status err-disabled`.
- *Root cause:* `on` sends no PAgP; `desirable` will not bundle without a PAgP partner.
- *Fix:* use matching protocols (`auto`/`desirable` or both `on`), then `shutdown`/`no shutdown` any err-disabled ports.

**Fault C — Allowed-VLAN list typo**

- *Break it:* on ASW1 `interface Port-channel2` → `switchport trunk allowed vlan 20,99`.
- *Symptoms:* PC1 cannot reach 10.0.10.1; VLAN 20 still works.
- *Diagnose:* `show interfaces trunk` on both sides — "Vlans allowed on trunk" differs; `show spanning-tree vlan 10` on ASW1 now shows Gi0/2 as root port, and DSW2 must carry VLAN 10 across Po1.
- *Fix:* `switchport trunk allowed vlan 10,20,99` (or `add 10`). Never use `switchport trunk allowed vlan 10` without `add` on a production trunk.

**Fault D — Root moves to an access switch**

- *Break it:* on ASW1 `spanning-tree vlan 10 priority 4096`.
- *Symptoms:* ASW1 becomes root for VLAN 10; DSW1–DSW2 Po1 blocks for VLAN 10 on one side, traffic takes a sub-optimal path.
- *Diagnose:* `show spanning-tree root` on any switch shows the ASW1 MAC as root for VLAN 10.
- *Fix:* `no spanning-tree vlan 10 priority 4096`. Lab 01-01 adds root guard to prevent this permanently.

## 12. Final Solution

All inter-switch links are static 802.1Q trunks with native VLAN 999, allowed VLANs 10, 20, 99 and DTP disabled.
DSW1–DSW2 is LACP Po1 (active/passive), DSW1–ASW1 is PAgP Po2 (desirable/auto), DSW2–ASW1 is a single trunk.
Rapid PVST+ roots: DSW1 for VLANs 10 and 99, DSW2 for VLAN 20, giving ASW1 a different forwarding uplink per VLAN.
Configs: [DSW1](configs/final/DSW1.cfg) · [DSW2](configs/final/DSW2.cfg) · [ASW1](configs/final/ASW1.cfg).

## 13. Lessons Learned

- DTP forms a trunk only if at least one side actively asks (`desirable` or `trunk` without `nonegotiate`); `auto`+`auto` stays access.
- `switchport nonegotiate` stops DTP frames, which also removes a VLAN-hopping vector — but the far side must then be configured statically.
- Configure trunk parameters on the Port-channel; members inherit them, and mismatched members are suspended.
- `mode on` is the only EtherChannel mode that never checks the partner — use LACP unless the far device cannot negotiate.
- Rapid PVST+ costs: a two-link bundle (cost 3) beats one link (cost 4), and per-VLAN priorities let different VLANs use different uplinks.

> **ملاحظة:** وضع `dynamic auto` على الطرفين لا ينتج trunk أبداً، لأن كلا الطرفين ينتظر الآخر أن يطلب التفاوض.

## 14. Cleanup and Reset

1. Remove the bundles: `no interface Port-channel1` and `no interface Port-channel2`, then `default interface range GigabitEthernet0/0 - 3` on the switches that used them.
2. Return STP priorities to default: `no spanning-tree vlan 10,20,99 priority` on DSW1 and DSW2.
3. Full reset: `write erase` and `reload` without saving on DSW1, DSW2 and ASW1; `clear ip` on PC1 and PC2.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-02-trunks-etherchannel-rstp-basics --replace`. CML: Stop → Wipe → Delete the lab.
