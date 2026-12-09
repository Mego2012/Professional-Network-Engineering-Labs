# Lab 06-03 — Multi-Switch VLAN and Trunk Fault Hunt

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-03-multi-switch-vlan-fault-hunt` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (8 nodes: above CML-Free) |
| Requirements | 4 x Cisco IOSvL2 15.2 (CML licence or own image) or free Packet Tracer; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 2.1, 2.2, 2.3 (5.x hardening) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Apply a structured, bottom-up method (physical → trunk state → VLAN database → allowed/active lists → access ports) to a multi-switch Layer 2 network.
- Find and fix **five independent faults** that are pre-loaded in `configs/initial`: a native VLAN mismatch, a DTP `dynamic auto` / `dynamic auto` pair, a trunk allowed-list error, a VLAN missing on a *transit* switch and a wrong access VLAN.
- Explain why some faults produce user-visible outages while others are latent (log messages only).
- Correlate the three VLAN lists in `show interfaces trunk` across a chain of switches.
- Write a short incident report with root cause, fix and prevention for each fault.

## 2. Scenario

Over a weekend a contractor added an annex switch (ASW3) behind the floor-2 switch (ASW2)
and "tidied up" several ports. On Monday the help desk receives these tickets:

| Ticket | Report |
|---|---|
| T1 | "Annex Sales PC (PC3) cannot reach the Sales file share on floor 1 (PC1 stands in for it)." |
| T2 | "Annex Engineering PC (PC4) cannot reach Engineering on floor 1 (PC2)." |
| T3 | "Monitoring lost ASW2 and ASW3 (10.0.99.12 and .13)." |
| T4 | "DSW1 and ASW1 consoles are full of CDP messages — users on floor 1 are fine." |

You have console access to every switch and no change records. Restore service, remove
every latent fault and harden the trunks so the same mistakes cannot recur silently.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| DSW1 | Distribution switch | Cisco IOSvL2 15.2 | Catalyst 3560-24PS | 1 |
| ASW1, ASW2, ASW3 | Access switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 3 |
| PC1–PC4 | Test hosts | VPCS | PC-PT | 4 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 (4 instances, about 768 MB RAM each) — licensed Cisco image, included with CML; with CML-Free the tool substitutes IOL-L2. Free alternative: Packet Tracer 8.x.
- VPCS — free, built into GNS3.
- **8 nodes:** above the CML-Free limit of 5 running nodes. On CML-Free replace PC1–PC4 by pings between the switches' management SVIs plus two hosts, or use GNS3/EVE-NG/Packet Tracer.

> **Packet Tracer:** a 2960 does not accept `switchport trunk encapsulation dot1q`; remove that
> line. PT also implements DTP and CDP native-VLAN mismatch messages, so all five faults
> reproduce. Map `Gi0/0` (uplink) to `Gi0/1` and host ports to `Fa0/x`.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>MGMT 10.0.99.2"]
    ASW1["ASW1<br/>MGMT 10.0.99.11"]
    ASW2["ASW2 (transit)<br/>MGMT 10.0.99.12"]
    ASW3["ASW3 (annex)<br/>MGMT 10.0.99.13"]
    DSW1 == "Gi0/1 — Gi0/0<br/>trunk native 999" === ASW1
    DSW1 == "Gi0/2 — Gi0/0<br/>trunk native 999" === ASW2
    ASW2 == "Gi0/3 — Gi0/0<br/>trunk native 999" === ASW3
    ASW1 -- "Gi0/1 VLAN 10" --- PC1["PC1 10.0.10.11"]
    ASW1 -- "Gi0/2 VLAN 20" --- PC2["PC2 10.0.20.12"]
    ASW3 -- "Gi0/1 VLAN 10" --- PC3["PC3 10.0.10.13"]
    ASW3 -- "Gi0/2 VLAN 20" --- PC4["PC4 10.0.20.14"]
```

The diagram shows the **intended** design. Traffic from the annex must cross two trunks
(ASW3 → ASW2 → DSW1) and then a third (DSW1 → ASW1): every switch in that path needs the
VLAN in its database and on its allowed lists, even ASW2, which has no host in VLAN 10 or 20.

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| DSW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.254 | Management |
| ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.254 | Management |
| ASW2 | Vlan99 | 10.0.99.12/24 | 10.0.99.254 | Management |
| ASW3 | Vlan99 | 10.0.99.13/24 | 10.0.99.254 | Management |
| PC1 | eth0 | 10.0.10.11/24 | 10.0.10.254 | Sales, floor 1 |
| PC2 | eth0 | 10.0.20.12/24 | 10.0.20.254 | Engineering, floor 1 |
| PC3 | eth0 | 10.0.10.13/24 | 10.0.10.254 | Sales, annex |
| PC4 | eth0 | 10.0.20.14/24 | 10.0.20.254 | Engineering, annex |

Gateways are reserved for Module 07; this lab tests same-VLAN reachability only.

## 6. VLAN Table

| VLAN | Name | Subnet | Must exist on | Access ports | Trunks |
|---|---|---|---|---|---|
| 10 | SALES | 10.0.10.0/24 | all four switches | ASW1 Gi0/1, ASW3 Gi0/1 | all |
| 20 | ENGINEERING | 10.0.20.0/24 | all four switches | ASW1 Gi0/2, ASW3 Gi0/2 | all |
| 99 | MGMT | 10.0.99.0/24 | all four switches | SVIs | all |
| 666 | BLACKHOLE | — | all | unused ports (shut) | none |
| 999 | NATIVE-UNUSED | — | all | none | native on every trunk |

All switches run VTP transparent mode, so every VLAN must be created on every switch by hand.

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/initial/ASW2.cfg](configs/initial/ASW2.cfg) | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |
| ASW3 | [configs/initial/ASW3.cfg](configs/initial/ASW3.cfg) | [configs/final/ASW3.cfg](configs/final/ASW3.cfg) |

Build the lab with the faulty configs, for example
`python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --start --push-configs --configs initial`.
**Do not read the initial configs before you have tried to diagnose from `show` commands** —
the point of the lab is to work from symptoms, as you would on a live network.

## 8. Implementation Steps

**Task 1 — Baseline the hosts.** VPCS: PC1 `ip 10.0.10.11/24 10.0.10.254`, PC2
`ip 10.0.20.12/24 10.0.20.254`, PC3 `ip 10.0.10.13/24 10.0.10.254`, PC4
`ip 10.0.20.14/24 10.0.20.254`. Run the test matrix and record the results:

| Test | Expected (design) | Observed (initial) |
|---|---|---|
| PC1 → PC3 | success | |
| PC2 → PC4 | success | |
| DSW1 → 10.0.99.11 / .12 / .13 | success | |
| Logs on DSW1 / ASW1 | quiet | |

**Task 2 — Map the physical topology.** On every switch `show cdp neighbors` and
`show interfaces status`. Confirm the cabling matches section 4 before touching any
configuration — never troubleshoot Layer 2 on an unverified diagram.

**Task 3 — Check the trunk state on every inter-switch link.**

```text
show interfaces trunk
show interfaces GigabitEthernet0/2 switchport
show dtp interface GigabitEthernet0/2
```

A link that is missing from `show interfaces trunk` on *both* ends is not trunking. Look at
*Administrative Mode* and *Operational Mode* in `show interfaces switchport`.

**Task 4 — Compare the three VLAN lists hop by hop.** For each trunk, on both ends, compare
*allowed*, *allowed and active in management domain* and *forwarding and not pruned*. A VLAN that
is allowed but not active means the VLAN does not exist on **that** switch.

**Task 5 — Check the VLAN databases.** `show vlan brief` on all four switches; compare against
section 6.

**Task 6 — Check the access ports.** `show interfaces GigabitEthernet0/1 switchport`,
`show vlan brief`, `show mac address-table interface Gi0/2` on ASW1 and ASW3.

**Task 7 — Check for latent faults.** `show logging | include CDP|SPANTREE`,
`show spanning-tree inconsistentports`, `show cdp neighbors detail | include Native|Interface`.

**Task 8 — Fix, one change at a time, re-running the test matrix after each change.** Record
each fault in an incident table (symptom, evidence, root cause, fix, prevention).

**Task 9 — Harden.** Every inter-switch port must end as `switchport mode trunk` +
`switchport nonegotiate` + `native vlan 999` + explicit allowed list `10,20,99`, exactly as in
the final configs.

## 9. Verification

| Command | What it proves |
|---|---|
| `show interfaces trunk` (all switches) | Every inter-switch link is trunking in mode `on`, native 999, allowed/active/forwarding `10,20,99` on both ends |
| `show vlan brief` (all switches) | VLANs 10, 20, 99, 666, 999 exist everywhere; no stray VLAN 30 |
| `show interfaces Gi0/2 switchport` on ASW3 | Access VLAN 20 (ENGINEERING), negotiation off |
| `show spanning-tree inconsistentports` | No PVID-inconsistent ports |
| `show logging \| include NATIVE` | No new native VLAN mismatch messages after the fix |
| `show mac address-table vlan 10` on DSW1 | MACs of PC1 (via Gi0/1) and PC3 (via Gi0/2) |
| PC1 → PC3, PC2 → PC4 | Same-VLAN reachability across three trunks |
| DSW1 `ping 10.0.99.11`, `.12`, `.13` | Management VLAN reaches every switch |

## 10. Expected Output

Representative output after the fixes:

```text
ASW2# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      999
Gi0/3       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,20,99
Gi0/3       10,20,99

Port        Vlans allowed and active in management domain
Gi0/0       10,20,99
Gi0/3       10,20,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/0       10,20,99
Gi0/3       10,20,99
```

Representative output **before** the fixes (initial state), showing three faults at once:

```text
ASW2# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi0/3       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/3       10,99

Port        Vlans allowed and active in management domain
Gi0/3       99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/3       99

ASW2# show interfaces GigabitEthernet0/0 switchport | include Mode
Administrative Mode: dynamic auto
Operational Mode: static access
```

```text
DSW1#
%CDP-4-NATIVE_VLAN_MISMATCH: Native VLAN mismatch discovered on GigabitEthernet0/1 (999), with ASW1 GigabitEthernet0/0 (1).
```

## 11. Troubleshooting Scenarios

The initial configs contain the five faults below. Try the lab before reading this section.

**F1 — Native VLAN mismatch (DSW1 Gi0/1 ↔ ASW1 Gi0/0) — latent**

- *Symptoms:* ticket T4 only; floor-1 users are fine. `%CDP-4-NATIVE_VLAN_MISMATCH` on both
  switches; `show spanning-tree inconsistentports` may list Gi0/1 as PVID-inconsistent for
  VLANs 1/999.
- *Diagnose:* `show interfaces trunk` — native 999 on DSW1, 1 on ASW1.
- *Root cause:* ASW1's trunk has no `switchport trunk native vlan 999`. Tagged VLANs 10/20/99
  are unaffected, so nobody noticed — but untagged traffic would leak between VLAN 1 and 999,
  which is exactly what a double-tagging attack relies on.
- *Fix:* `switchport trunk native vlan 999` on ASW1 Gi0/0.

**F2 — DTP auto/auto (DSW1 Gi0/2 ↔ ASW2 Gi0/0) — outage**

- *Symptoms:* T1, T2 and T3: nothing behind ASW2 is reachable in VLANs 10, 20 or 99.
- *Diagnose:* the link is absent from `show interfaces trunk`; `show interfaces Gi0/0
  switchport` shows *Administrative Mode: dynamic auto, Operational Mode: static access*
  (access VLAN 1); `show dtp interface` shows both sides passive.
- *Root cause:* `dynamic auto` only answers DTP; two passive sides never form a trunk.
- *Fix:* `switchport mode trunk` + `switchport nonegotiate` on both ends (this also removes the
  DTP switch-spoofing exposure).

**F3 — Allowed list missing VLAN 20 (ASW2 Gi0/3 → ASW3) — outage**

- *Symptoms:* after F2 is fixed, T2 persists (PC4 ↔ PC2) while PC3 (VLAN 10) recovers only after F4.
- *Diagnose:* ASW2 `show interfaces trunk` — Gi0/3 allows `10,99`; ASW3 Gi0/0 allows `10,20,99`.
  Allowed lists are **not** negotiated, so the two ends can legally differ.
- *Root cause:* someone typed `switchport trunk allowed vlan 10,99` (replacing the list) instead of
  using `add`/`remove`.
- *Fix:* `switchport trunk allowed vlan add 20` on ASW2 Gi0/3.

**F4 — VLAN 10 missing on the transit switch ASW2 — outage**

- *Symptoms:* T1: PC3 ↔ PC1 fails even with both trunks up and VLAN 10 allowed everywhere.
- *Diagnose:* on ASW2 VLAN 10 is *allowed* but missing from *allowed and active* on Gi0/0 and
  Gi0/3; `show vlan brief` has no VLAN 10. On DSW1 `show mac address-table vlan 10` never
  learns PC3.
- *Root cause:* in VTP transparent mode each switch needs its own VLAN database. ASW2 has no
  VLAN 10 host ports, so the contractor "cleaned up" the VLAN — but ASW2 still switches VLAN 10
  between its two trunks.
- *Fix:* `vlan 10` / `name SALES` on ASW2.

**F5 — Wrong access VLAN on ASW3 Gi0/2 — outage**

- *Symptoms:* T2 persists after F2 and F3: PC4 still cannot reach PC2.
- *Diagnose:* `show interfaces Gi0/2 switchport` on ASW3 — *Access Mode VLAN: 30*; `show vlan
  brief` shows a VLAN 30 named `VLAN0030`. When an access VLAN that does not exist is entered on
  a server/transparent switch, IOS creates it automatically, so the port is active — just in the
  wrong, isolated VLAN.
- *Root cause:* typo (30 instead of 20).
- *Fix:* `switchport access vlan 20` on Gi0/2 and `no vlan 30` on ASW3.

### Fault interaction

```mermaid
flowchart LR
    F2["F2 DTP auto/auto<br/>(hides everything behind ASW2)"] --> F4["F4 VLAN 10 missing on ASW2"]
    F2 --> F3["F3 VLAN 20 not allowed ASW2→ASW3"]
    F3 --> F5["F5 PC4 in VLAN 30"]
    F1["F1 native mismatch<br/>(independent, latent)"]
```

F2 masks F3, F4 and F5: the tickets do not change until F2 is fixed. Fixing one fault and
re-testing after each change is how you discover the next one.

## 12. Final Solution

Every inter-switch link is a static, non-negotiating 802.1Q trunk with native VLAN 999 and
allowed VLANs 10, 20, 99. All four switches (VTP transparent) hold VLANs 10, 20, 99, 666 and
999; ASW3 Gi0/2 is in VLAN 20 and the stray VLAN 30 is removed. Final configs:
[DSW1](configs/final/DSW1.cfg) · [ASW1](configs/final/ASW1.cfg) ·
[ASW2](configs/final/ASW2.cfg) · [ASW3](configs/final/ASW3.cfg).

| Fault | Device / port | Fix |
|---|---|---|
| F1 | ASW1 Gi0/0 | `switchport trunk native vlan 999` |
| F2 | DSW1 Gi0/2, ASW2 Gi0/0 | `switchport mode trunk`, `switchport nonegotiate` |
| F3 | ASW2 Gi0/3 | `switchport trunk allowed vlan add 20` |
| F4 | ASW2 | `vlan 10` / `name SALES` |
| F5 | ASW3 Gi0/2 | `switchport access vlan 20`; `no vlan 30` |

## 13. Lessons Learned

- Work bottom-up and hop by hop: cabling → trunk status → VLAN database → allowed/active/forwarding lists → access port. Do not jump to the last switch.
- A transit switch needs every VLAN it carries, even with no host in it. VLAN "clean-ups" based on `show vlan brief` port lists are dangerous because trunk ports are not listed there.
- Allowed lists and native VLANs are not negotiated, so the two ends of a trunk can silently disagree; always compare both ends.
- DTP defaults create outages (auto/auto) and security holes (switch spoofing). Hard-code trunks and access ports and disable negotiation.
- Some faults are latent (native mismatch): no user complains, but the network is exposed. Treat recurring log messages as defects.
- Fix one thing at a time and re-test; multiple faults mask each other.

### References

- Cisco — Catalyst 2960-X VLAN configuration guide (trunks, DTP, allowed lists): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/vlan/configuration_guide/b_1527e_vlan_2960x_cg.html>

## 14. Cleanup and Reset

1. **Save your incident report** — it is the deliverable of this lab.
2. **Reset to the faulty starting point** to repeat the exercise: on every switch `write erase`,
   `delete flash:vlan.dat` (confirm) and `reload` (answer `no` to *Save?*), then paste
   [configs/initial](configs/initial/). Deleting `vlan.dat` matters: otherwise VLAN 10 (fixed
   on ASW2) or VLAN 30 (removed on ASW3) can survive the reload and change the fault set.
3. **Or rebuild in one step** in GNS3:
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --start --push-configs --configs initial`,
   or delete the project with *Delete* in `python3 tools/gns3_launcher.py`. CML: stop, wipe and delete
   the lab (or re-import with `python3 tools/cml_lab.py import <lab-dir> --configs initial`).
   Packet Tracer: close without saving and reopen your starting file.
4. **Reset the hosts.** VPCS: `clear ip` and restart the nodes.
5. Remove SSH keys with `crypto key zeroize rsa` if the switches are reused.
