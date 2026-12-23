# Lab 12-03 — From Traditional Campus to SD-Access: Inventory, VN/Pool/SGT Mapping and Coexistence Plan

**Scope:** Exam — ENCOR 350-401 v1.2 (1.3.b Traditional campus interoperating with SD-Access)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-12-03-traditional-campus-to-fabric-mapping` |
| Track / Module | CCNP ENCOR — [12 SD-Access](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level`) |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 (IOSvL2 + VPCS); any workstation with Python 3 |
| Requirements | IOSvL2 15.2 (CML reference platform or your own licensed image), VPCS, Python 3.9+ with PyYAML (all free) — 5 nodes, fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 1.3.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`; the checker was run against the template and the solution map; the campus was not executed on an emulator |

## 1. Objective

- Inventory a running traditional campus from the CLI: VLANs, SVIs (gateways), trunks, STP root and the security ACLs.
- Translate each traditional construct into its SD-Access counterpart:
  VLAN/SVI → IP pool with the same anycast gateway; ACL between VLANs → VN (macro) or SGT
  contract (micro); management VLAN → underlay; uplink → border hand-off.
- Decide which segments stay outside the fabric and how the two worlds talk during migration
  (Layer 3 border hand-off per VN, Layer 2 hand-off for a VLAN that migrates later).
- Produce a migration map and prove it meets eight design criteria with an automated checker.

## 2. Scenario

A hospital annex runs a small collapsed-core campus: one distribution switch with all gateways and
ACLs, one access switch with users, IP phones, printers and security cameras. The annex will be
the first SD-Access fabric site, and will run side by side with the traditional main building for
a year. Before anything is ordered, the architect needs a **migration map** that every later team
(Catalyst Center provisioning, ISE policy, border/fusion configuration) can work from.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| DSW1 | Collapsed core/distribution: SVIs, ACLs, STP root | IOSvL2 15.2 | CML-Free (or IOL-L2) | 1 |
| ASW1 | Access switch | IOSvL2 15.2 | CML-Free (or IOL-L2) | 1 |
| PC1, CAM1, PRN1 | User, camera, printer | VPCS | Free | 3 |
| Workstation | Python 3 + PyYAML for the checker | Any OS | Free | 1 (not in topology) |

## 4. Topology

As-is traditional campus:

```mermaid
flowchart TB
    DSW1["DSW1 (collapsed core)<br/>SVIs 10,20,40,99,110,120<br/>STP root, ACLs"] -- "Gi0/0 — Gi0/0<br/>trunk 10,20,40,99,110, native 999" --- ASW1["ASW1<br/>Vlan99 10.0.99.11"]
    ASW1 -- "Gi0/1 (10 + voice 20)" --- PC1["PC1 10.0.10.11"]
    ASW1 -- "Gi0/2 (110)" --- CAM1["CAM1 10.0.110.21"]
    ASW1 -- "Gi0/3 (40)" --- PRN1["PRN1 10.0.40.31"]
    DSW1 -- "Gi0/1 (120)" --- NVR["NVR 10.0.120.10<br/>(not built)"]
```

To-be fabric site (the design you produce):

```mermaid
flowchart LR
    subgraph Fabric["SD-Access fabric site"]
      E["Edge nodes<br/>anycast GW 10.0.10.1, .20.1, .40.1 (CORP)<br/>10.0.110.1 (IOT)"] --- CPB["Border + control plane"]
    end
    CPB -- "VLAN 3001 VRF CORP 10.255.30.0/30<br/>VLAN 3002 VRF IOT 10.255.30.4/30" --- FUS["Fusion router<br/>(inter-VN, shared services, NVR)"]
    CPB -. "L2 hand-off VLAN 40 (until wave 2)" .- LEG["Traditional campus<br/>(main building)"]
    FUS --- LEG
```

## 5. IP Addressing Table

| VLAN | Name | Subnet | Gateway (DSW1 SVI) | Host |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | PC1 10.0.10.11 |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | IP phone on PC1's port |
| 40 | PRINTERS | 10.0.40.0/24 | 10.0.40.1 | PRN1 10.0.40.31 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | ASW1 10.0.99.11 |
| 110 | CAMERAS | 10.0.110.0/24 | 10.0.110.1 | CAM1 10.0.110.21 |
| 120 | SERVERS | 10.0.120.0/24 | 10.0.120.1 | NVR 10.0.120.10 (not built) |

## 6. VLAN Table

| VLAN | Name | Trunked to ASW1 | Access ports | ACL on SVI (in) |
|---|---|---|---|---|
| 10 | USERS | yes | Gi0/1 | ACL-USERS-IN |
| 20 | VOICE | yes | Gi0/1 (voice) | — |
| 40 | PRINTERS | yes | Gi0/3 | ACL-PRINTERS-IN |
| 99 | MGMT | yes | — | — |
| 110 | CAMERAS | yes | Gi0/2 | ACL-CAMERAS-IN |
| 120 | SERVERS | no (DSW1 Gi0/1 only) | DSW1 Gi0/1 | — |
| 999 | NATIVE-UNUSED | native | — | — |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/DSW1.cfg](configs/final/DSW1.cfg) | As-is distribution switch (input to the checker) |
| [configs/final/ASW1.cfg](configs/final/ASW1.cfg) | As-is access switch |
| [scripts/migration-map-template.yaml](scripts/migration-map-template.yaml) | Your starting point |
| [scripts/migration-map.yaml](scripts/migration-map.yaml) | Solution |
| [scripts/check_migration_map.py](scripts/check_migration_map.py) | Design checker (criteria C1–C8) |

VPCS: `ip 10.0.10.11/24 10.0.10.1` (PC1), `ip 10.0.110.21/24 10.0.110.1` (CAM1), `ip 10.0.40.31/24 10.0.40.1` (PRN1).

## 8. Implementation Steps

### Task 1 — Build and baseline the traditional campus

Load both configs and the VPCS addresses. Verify the as-is behaviour you will have to preserve:

```text
PC1> ping 10.0.40.31          ! user -> printer: works
PC1> ping 10.0.110.21         ! user -> camera: blocked by ACL-USERS-IN
CAM1> ping 10.0.10.11         ! camera -> user: blocked by ACL-CAMERAS-IN
DSW1# show access-lists       ! match counters prove which ACE did it
```

### Task 2 — Inventory the traditional constructs

Run and record:

```text
DSW1# show vlan brief
DSW1# show ip interface brief | include Vlan
DSW1# show interfaces trunk
DSW1# show spanning-tree root
DSW1# show ip access-lists
DSW1# show running-config | include access-group|^interface Vlan
ASW1# show interfaces status
```

Fill an inventory table: VLAN, subnet, gateway, which ACL filters it and *what intent* the ACL
expresses in one sentence (e.g. "printers only answer users").

### Task 3 — Translate each construct

Use the module's Key Concepts and decide, for each row of your inventory:

| Traditional construct | SD-Access construct | Your decision |
|---|---|---|
| VLAN + SVI gateway on DSW1 | IP pool in a VN, anycast gateway on every edge, same gateway IP | |
| L2 trunks and STP between closets | Routed underlay (IS-IS), no STP between fabric nodes | |
| ACL blocking a whole class of devices (users ↔ cameras) | Separate **VN** (VRF) — macro-segmentation | |
| ACL between device types in the same business domain | **SGT** + SGACL contract — micro-segmentation | |
| ACL to a server outside the access layer (cameras → NVR) | Policy at the fusion router / firewall (the NVR is outside the fabric) | |
| Management VLAN | Underlay / global routing table, not a VN | |
| Uplink to the rest of the network | Border node hand-off per VN (VRF-lite, BGP) to a fusion router | |
| A VLAN that cannot move yet | Layer 2 hand-off on the border, one gateway only | |

### Task 4 — Write the migration map

Copy `scripts/migration-map-template.yaml` to `my-map.yaml` and complete it: two VNs, pools with
VLAN, prefix, gateway and default SGT name, the underlay and outside-fabric lists, SGT values,
SGACL contracts derived from the ACL intents, one /30 border hand-off per VN in 10.255.30.0/24 with
VLANs 3001+, and a Layer 2 hand-off for the printers (they migrate in wave 2; the gateway stays on
the legacy DSW1 until then).

### Task 5 — Check the map against the design criteria

```bash
cd scripts
python3 -m pip install --user pyyaml
python3 check_migration_map.py ../configs/final/DSW1.cfg my-map.yaml
```

The checker reads the **live** campus config, so a typo in a subnet or gateway is caught. Iterate
until `RESULT: PASS`. For every finding you fixed, note which interoperability rule it represents.

### Task 6 — Justify two decisions in writing

In five lines each: (a) why users → cameras became a VN boundary and not an SGACL; (b) why the
printers' gateway must exist in exactly one place while VLAN 40 is bridged between the fabric and
the traditional campus.

## 9. Verification

| Check | Pass criterion |
|---|---|
| Task 1 pings and `show access-lists` counters | Behaviour matches the comments; counters increment on the expected ACEs |
| Task 2 inventory | Six SVIs, three ACLs with one-sentence intents, STP root DSW1 for VLANs 10/20/40/99/110 |
| `check_migration_map.py ... migration-map-template.yaml` | FAIL (shows what is missing) |
| `check_migration_map.py ... my-map.yaml` | `RESULT: PASS - criteria C1-C8 met` |
| Task 6 | Both justifications reference macro- vs micro-segmentation and the single-gateway rule |

## 10. Expected Output

Representative inventory evidence:

```text
DSW1# show ip interface brief | include Vlan
Vlan10                 10.0.10.1       YES NVRAM  up                    up
Vlan20                 10.0.20.1       YES NVRAM  up                    up
Vlan40                 10.0.40.1       YES NVRAM  up                    up
Vlan99                 10.0.99.1       YES NVRAM  up                    up
Vlan110                10.0.110.1      YES NVRAM  up                    up
Vlan120                10.0.120.1      YES NVRAM  up                    up

DSW1# show ip access-lists ACL-USERS-IN
Extended IP access list ACL-USERS-IN
    10 deny ip 10.0.10.0 0.0.0.255 10.0.110.0 0.0.0.255 (5 matches)
    20 permit ip any any (37 matches)
```

Checker on the solution:

```text
campus SVIs found: Vlan10=10.0.10.0/24, Vlan20=10.0.20.0/24, Vlan40=10.0.40.0/24, Vlan99=10.0.99.0/24, Vlan110=10.0.110.0/24, Vlan120=10.0.120.0/24
RESULT: PASS - criteria C1-C8 met
```

Typical first-attempt findings:

```text
RESULT: FAIL (3 finding(s))
  - C1 VLAN 99 (10.0.99.0/24) is not placed anywhere
  - C6 contract Employees->Cameras crosses VNs CORP/IOT: enforce at the fusion router or firewall instead
  - C7 VN IOT: hand-off VLAN 3001 invalid, reused or clashing with a campus VLAN
```

Solution summary: VN **CORP** = USERS (SGT Employees 17), VOICE (Voice 18), PRINTERS (Printers 40);
VN **IOT** = CAMERAS (Cameras 30); MGMT in the underlay; SERVERS outside the fabric; contracts
Printers→Employees permit, Printers→Voice deny, Printers→Printers deny; hand-offs CORP VLAN 3001
10.255.30.0/30, IOT VLAN 3002 10.255.30.4/30; VLAN 40 bridged with the gateway on the legacy side.

## 11. Troubleshooting Scenarios

**Scenario A — gateway moved by mistake.** In `my-map.yaml` set the USERS gateway to 10.0.10.254.
Symptom: C2 failure. Real-world impact: every host with a static or DHCP-learned gateway of
10.0.10.1 loses off-subnet access when moved to the fabric. Fix: the anycast gateway reuses the
existing gateway IP.

**Scenario B — two gateways for a bridged VLAN.** Put VLAN 40 in CORP **and** keep the legacy SVI
active while the L2 hand-off bridges both sides (set `gateway: both`). Symptom: C8 failure. Real-world
impact: duplicate gateway IP/MAC, ARP flapping, asymmetric routing. Fix: one gateway — legacy until
the wave-2 cut-over, then shut the legacy SVI and enable the fabric pool.

**Scenario C — ACL intent lost in translation.** Remove all contracts. The checker passes (contracts
are optional), but Task 1's "printers answer users only" is no longer enforced in the fabric. Lesson:
the checker validates structure; you validate intent — compare each ACL from Task 2 with the map.

## 12. Final Solution

The as-is campus is in [configs/final](configs/final/DSW1.cfg); the reference migration map is
[scripts/migration-map.yaml](scripts/migration-map.yaml). It keeps every subnet and gateway, moves
the camera ACL boundary to a VN, turns the printer ACL into SGT contracts, keeps management in the
underlay and servers outside the fabric, and defines Layer 3 and Layer 2 hand-offs for coexistence.

## 13. Lessons Learned

- Every VLAN/SVI becomes a pool with the *same* gateway IP — the anycast gateway makes migration transparent to hosts.
- Coarse "never talk" boundaries become VNs; fine-grained rules inside a business domain become SGT contracts.
- Traffic between VNs, and to anything outside the fabric, is policed at the fusion router or firewall.
- The border hands off one VRF per VN to the traditional network; a Layer 2 hand-off bridges a VLAN that has not migrated yet, with exactly one gateway.
- STP and trunks between closets disappear: the underlay is routed.

> **ملاحظة:** عند الانتقال إلى SD-Access لا تتغير عناوين الأجهزة ولا بوابتها؛ كل VLAN تصبح IP pool ببوابة anycast بنفس العنوان على كل edge.

## 14. Cleanup and Reset

1. Delete `my-map.yaml` (or keep it as your design record) and uninstall PyYAML if installed only for this lab.
2. Clear ACL counters on DSW1 (`clear ip access-list counters`) before repeating Task 1.
3. Delete the CML/GNS3 project, or erase DSW1/ASW1 (`write erase`, `delete vlan.dat`, reload).
