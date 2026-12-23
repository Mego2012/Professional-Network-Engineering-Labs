# Lab 01-03 — Layer 2 Campus Fault Hunt: DTP, Native VLAN, EtherChannel and MST Region Faults

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure / Layer 2: 3.1.a, 3.1.b, 3.1.c).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-01-03-layer2-campus-fault-hunt` |
| Track / Module | CCNP ENCOR — [01 Advanced Layer 2 Switching](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2), VPCS (free). 6 nodes — drop PC1 to fit CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.1.a, 3.1.b, 3.1.c (MST, root guard, BPDU guard) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Work a multi-fault Layer 2 ticket methodically: physical/bundle → trunk → VLAN → spanning tree.
- Troubleshoot dynamic (DTP) and static trunks, native VLAN mismatches and allowed-VLAN gaps.
- Troubleshoot dynamic (LACP/PAgP) and static EtherChannels, including EtherChannel guard err-disable.
- Verify an MST region (name, revision, VLAN-to-instance map) and explain why an MST boundary appears.
- Explain why an allowed-VLAN gap becomes a black hole under MST but not under PVST+.
- Distinguish root guard (root-inconsistent, self-recovering) from BPDU guard (err-disabled).

## 2. Scenario

A contractor finished the second floor of the campus overnight. The design is the team standard from Lab 01-01:
MST region `CAMPUS` revision 1 (instance 1 = VLANs 10 and 99, instance 2 = VLAN 20), DSW1 root of the CIST and
MSTI 1, DSW2 root of MSTI 2, LACP bundles, static trunks with native VLAN 999 and DTP off. In the morning the
help desk reports: PC1 has no network, PC2 (an IP phone VLAN) cannot reach its gateway, the console of ASW2 shows
err-disable messages and DSW1 logs CDP warnings. Your ticket: restore service **and** bring the configuration back
to the standard, documenting each fault.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DSW1 | Distribution, CIST/MSTI 1 root, gateway 10.0.x.1 | IOSvL2 15.2 | 1 |
| DSW2 | Distribution, MSTI 2 root, SVIs 10.0.x.2 | IOSvL2 15.2 | 1 |
| ASW1, ASW2 | Access switches | IOSvL2 15.2 | 2 |
| PC1, PC2 | Hosts | VPCS | 2 |

MST uses the long path-cost method: 20000 for a 1 Gb/s link, 10000 for a two-link bundle.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>CIST + MSTI1 root<br/>10.0.x.1"] -- "Gi0/0-0/1 — Gi0/0-0/1<br/>Po1 LACP" --- DSW2["DSW2<br/>MSTI2 root<br/>10.0.x.2"]
    DSW1 -- "Gi0/2 — Gi0/0 trunk" --- ASW1["ASW1<br/>Vlan99 10.0.99.13"]
    DSW2 -- "Gi0/2 — Gi0/1 trunk" --- ASW1
    DSW1 -- "Gi0/3 — Gi0/0 trunk" --- ASW2["ASW2<br/>Vlan99 10.0.99.14"]
    DSW2 -- "Gi0/3, Gi1/0 — Gi0/1, Gi0/2<br/>Po2 LACP" --- ASW2
    ASW1 -- "Gi1/0 VLAN 10" --- PC1["PC1 10.0.10.11"]
    ASW2 -- "Gi1/0 VLAN 20" --- PC2["PC2 10.0.20.12"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DSW1 | Vlan10 / Vlan20 / Vlan99 | 10.0.10.1, 10.0.20.1, 10.0.99.1 /24 | Gateways |
| DSW2 | Vlan10 / Vlan20 / Vlan99 | 10.0.10.2, 10.0.20.2, 10.0.99.2 /24 | Test SVIs |
| ASW1 | Vlan99 | 10.0.99.13/24, gw 10.0.99.1 | Management |
| ASW2 | Vlan99 | 10.0.99.14/24, gw 10.0.99.1 | Management |
| PC1 | eth0 | 10.0.10.11/24, gw 10.0.10.1 | VLAN 10 |
| PC2 | eth0 | 10.0.20.12/24, gw 10.0.20.1 | VLAN 20 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | MST instance | Ports |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | 1 | ASW1 Gi1/0 |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | 2 | ASW2 Gi1/0 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | 1 | SVIs |
| 666 | BLACKHOLE | — | — | 0 | Unused ports (shutdown) |
| 999 | NATIVE-UNUSED | — | — | 0 | Native VLAN on every trunk |

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/initial/DSW2.cfg](configs/initial/DSW2.cfg) | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/initial/ASW2.cfg](configs/initial/ASW2.cfg) | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

Load the **initial** configs. Do not read the diff between initial and final until you have finished — that is the answer key.

## 8. Implementation Steps

**Task 1 — Baseline and symptom list**

Load the initial configs, wait two minutes, then collect evidence before changing anything:

```text
show logging | include CDP|PM-4|SPANTREE|EC-5|LINEPROTO
show interfaces status err-disabled
show etherchannel summary
show interfaces trunk
show spanning-tree mst configuration
show spanning-tree mst
```

From PC1 `ping 10.0.10.1`, from PC2 `ping 10.0.20.1`. Write each symptom on a ticket sheet; you should end with seven root causes.

**Task 2 — Bundles first (Layer 1/2 aggregation)**

1. On DSW1 and DSW2, `show etherchannel 1 summary` and `show etherchannel 1 detail`. Compare `Protocol` on each side; `show lacp neighbor` on DSW1 and `show pagp neighbor` on DSW2 are both empty.
2. On ASW2 and DSW2, `show etherchannel 2 summary` and `show interfaces status err-disabled`. Identify which side uses `mode on` and why EtherChannel guard (`spanning-tree etherchannel guard misconfig`, on by default) disabled it.
3. Fix Po1 by making both sides LACP (`channel-protocol lacp`, `channel-group 1 mode passive` on DSW2) and Po2 by making ASW2 `channel-protocol lacp` / `channel-group 2 mode active`. Recover the err-disabled interfaces with `shutdown` / `no shutdown` on the Port-channel and its members.

**Task 3 — Trunks**

1. On DSW1 and ASW1 run `show interfaces Gi0/2 switchport` (DSW1) and `show interfaces Gi0/0 switchport` (ASW1). Both show `Administrative Mode: dynamic auto`, `Operational Mode: static access`. Fix with `switchport mode trunk` and `switchport nonegotiate` on both ends.
2. Read the CDP warning on DSW1 (`%CDP-4-NATIVE_VLAN_MISMATCH ... GigabitEthernet0/3 (999), with ASW2 GigabitEthernet0/0 (1)`). Confirm with `show interfaces trunk` on both ends and set `switchport trunk native vlan 999` on ASW2 Gi0/0.
3. With Po2 up, compare `show interfaces trunk` on DSW2 and ASW2: ASW2 allows only `10,99` on Po2. Do not fix it yet — go to Task 4 to prove why it breaks VLAN 20 completely.

**Task 4 — MST region and the allowed-VLAN black hole**

1. `show spanning-tree mst configuration digest` on all four switches. ASW1 shows revision 2 and a different digest — it is its own region, so DSW1 Gi0/2 and DSW2 Gi0/2 become **boundary** ports and ASW1 no longer follows the MSTI 1/2 roots. Fix: `spanning-tree mst configuration` → `revision 1` on ASW1.
2. On ASW2 run `show spanning-tree mst 2`. Po2 is the MSTI 2 root port (cost 10000) and Gi0/0 is alternate/blocking (cost 20000 + 10000). MST blocks **per instance**, not per VLAN, so VLAN 20 is forwarded only on Po2 — where it is not allowed. PC2 is black-holed even though a physical path via DSW1 exists.
3. Fix: `switchport trunk allowed vlan 10,20,99` on ASW2 Po2 (and its members). Rule: every trunk in the region must carry every VLAN mapped to every instance, or the map must match the allowed lists exactly.

**Task 5 — Spanning-tree protection**

1. `show interfaces status err-disabled` on DSW2 lists Gi0/2 with reason `bpduguard`. `show running-config interface Gi0/2` reveals `spanning-tree bpduguard enable` on a switch-to-switch trunk.
2. Remove it (`no spanning-tree bpduguard enable`) and recover the port (`shutdown` / `no shutdown`). Keep **root guard** on the distribution downlinks — it blocks a superior BPDU but recovers by itself.
3. Prove root guard works: on ASW1 temporarily `spanning-tree mst 1 priority 4096`. DSW1 logs `%SPANTREE-2-ROOTGUARD_BLOCK` and `show spanning-tree inconsistentports` lists Gi0/2 as Root Inconsistent. Remove the priority; the port recovers without intervention.

**Task 6 — Final acceptance test**

PC1 `ping 10.0.10.1` and `ping 10.0.20.12`, PC2 `ping 10.0.20.1`. Then shut DSW2 Po2 and prove PC2 reaches its gateway via ASW2 Gi0/0 (MSTI 2 reconverges onto the alternate port); `no shutdown` afterwards.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show etherchannel summary` | DSW1, DSW2, ASW2 | Po1 and Po2 `(SU)`, protocol LACP, members `(P)` |
| `show lacp neighbor` | DSW2 | Partner system ID and active/passive flags on both bundles |
| `show interfaces trunk` | all | Every inter-switch link trunking, native 999, allowed 10,20,99 on both ends |
| `show interfaces Gi0/2 switchport` | DSW1 | `Operational Mode: trunk`, `Negotiation of Trunking: Off` |
| `show spanning-tree mst configuration digest` | all | Identical name, revision and digest — one region, no boundary ports |
| `show spanning-tree mst 2` | ASW2 | Po2 Root FWD, Gi0/0 Altn BLK; VLAN 20 allowed on the forwarding port |
| `show spanning-tree mst 1` | ASW1 | Gi0/0 Root FWD towards DSW1, Gi0/1 Altn BLK |
| `show interfaces status err-disabled` | all | Empty |
| `show spanning-tree inconsistentports` | DSW1 | Empty (except during the root guard test) |

## 10. Expected Output

Representative output:

```text
DSW1# show etherchannel 1 summary        <- before the fix
Group  Port-channel  Protocol    Ports
------+-------------+-----------+------------------------------------
1      Po1(SD)         LACP      Gi0/0(I)    Gi0/1(I)
```

```text
ASW2# show interfaces status err-disabled  <- before the fix
Port      Name               Status       Reason               Err-disabled Vlans
Po2       LACP to DSW2       err-disabled channel-misconfig (STP)
```

```text
ASW1# show spanning-tree mst configuration digest   <- before the fix
Name      [CAMPUS]
Revision  2     Instances configured 3
Digest          0x3A5C1E...                  <- differs from DSW1/DSW2/ASW2
```

```text
ASW2# show spanning-tree mst 2
##### MST2    vlans mapped:   20
Bridge        address 5254.0004.0000  priority      32770 (32768 sysid 2)
Root          address 5254.0002.0000  priority      24578 (24576 sysid 2)
              port    Po2             cost          10000     rem hops 19
Interface        Role Sts Cost      Prio.Nbr Type
---------------- ---- --- --------- -------- --------------------------------
Gi0/0            Altn BLK 20000     128.1    P2p
Gi1/0            Desg FWD 20000     128.5    P2p Edge
Po2              Root FWD 10000     128.65   P2p
```

```text
DSW2# show interfaces trunk | begin allowed on
Port        Vlans allowed on trunk
Po1         10,20,99
Po2         10,20,99
Gi0/2       10,20,99
```

## 11. Troubleshooting Scenarios

The seven faults in the initial configs are the troubleshooting scenarios. Answer key:

| # | Device / interface | Root cause | Symptom | Fix |
|---|---|---|---|---|
| 1 | DSW1 Gi0/2 ↔ ASW1 Gi0/0 | Both ends `dynamic auto` — nobody asks for a trunk | Link is an access port in VLAN 1; PC1 has no path once fault 7 also blocks DSW2 Gi0/2 | `switchport mode trunk`, `switchport nonegotiate` |
| 2 | DSW1 Gi0/3 ↔ ASW2 Gi0/0 | Native VLAN 999 vs 1 | CDP native VLAN mismatch log; untagged frames leak between VLAN 999 and VLAN 1 | Native 999 on ASW2 |
| 3 | Po1 DSW1 ↔ DSW2 | LACP `active` vs PAgP `desirable` | Members stand-alone `(I)`, Po1 down, MST blocks one link | LACP on both |
| 4 | Po2 DSW2 ↔ ASW2 | LACP `active` vs `mode on` | EtherChannel guard err-disables ASW2 Po2 (`channel-misconfig`) | LACP active on ASW2, bounce the interfaces |
| 5 | ASW2 Po2 | Allowed list `10,99` misses VLAN 20 | MSTI 2 forwards VLAN 20 only on Po2 → PC2 black-holed | Allow 10,20,99 |
| 6 | ASW1 MST config | Revision 2 instead of 1 | ASW1 forms its own region; boundary ports; MSTI roots ignored | `revision 1` |
| 7 | DSW2 Gi0/2 | BPDU guard on an inter-switch trunk | Port err-disabled (`bpduguard`) as soon as ASW1 sends a BPDU | Remove BPDU guard, bounce the port |

**Extra scenario — misordered fix**

- *Break it:* after finishing, change ASW2 Po2 back to `switchport trunk allowed vlan 10,99` but this time add `spanning-tree mode rapid-pvst` on a copy of the lab.
- *Symptoms:* under Rapid PVST+, VLAN 20 simply uses Gi0/0, because PVST+ runs one tree per VLAN and Po2 is not part of VLAN 20's tree.
- *Lesson:* the same allowed-list gap is harmless under PVST+ and fatal under MST — always audit allowed lists against the instance map.

## 12. Final Solution

One MST region (`CAMPUS`, revision 1, MSTI 1 = VLANs 10/99, MSTI 2 = VLAN 20) with DSW1 as CIST/MSTI 1 root and DSW2 as MSTI 2 root;
LACP on Po1 and Po2; every trunk static, DTP off, native 999, allowed 10,20,99; root guard on distribution downlinks, BPDU guard only
on edge ports (via `spanning-tree portfast edge bpduguard default` on the access switches).
Configs: [DSW1](configs/final/DSW1.cfg) · [DSW2](configs/final/DSW2.cfg) · [ASW1](configs/final/ASW1.cfg) · [ASW2](configs/final/ASW2.cfg).

## 13. Lessons Learned

- Fix bundles before trunks and trunks before spanning tree: a down Port-channel hides every fault above it.
- `show interfaces trunk` must be read on **both** ends — allowed lists and native VLANs are local settings.
- MST blocks per instance; an allowed-VLAN gap on the instance's forwarding port black-holes the VLAN even when another path exists.
- An MST region is name + revision + VLAN map; `show spanning-tree mst configuration digest` compares all three at once.
- Root guard puts a port in root-inconsistent state and recovers automatically; BPDU guard err-disables and needs recovery — keep it on edge ports.

> **ملاحظة:** في MST يكون الحجب لكل instance وليس لكل VLAN، لذلك فإن نسيان VLAN في قائمة allowed على المنفذ الموجِّه يقطعها تماماً حتى لو وُجد مسار آخر.

## 14. Cleanup and Reset

1. To repeat the hunt, paste the `configs/initial` files again after `write erase` and `reload` without saving.
2. Remove any test change left from Task 5 (`no spanning-tree mst 1 priority` on ASW1) and from Task 6 (`no shutdown` on DSW2 Po2).
3. Full reset: `write erase` and `reload` on DSW1, DSW2, ASW1 and ASW2; `clear ip` on PC1 and PC2.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/01-advanced-layer2-switching/labs/encor-lab-01-03-layer2-campus-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
