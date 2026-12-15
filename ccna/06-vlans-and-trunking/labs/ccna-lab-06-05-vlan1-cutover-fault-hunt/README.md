# Lab 06-05 — Finishing a Half-Done VLAN 1 Cutover: Audit, Fault Hunt and Runbook

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-05-vlan1-cutover-fault-hunt` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes: fits CML-Free), Packet Tracer |
| Requirements | 3 x Cisco IOSvL2 15.2 (CML licence or own images; CML-Free uses IOL-L2) or free Packet Tracer; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 2.1.a, 2.1.b, 2.2.a, 2.2.c |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Audit a running campus for every dependency on the default VLAN: access ports, SVIs, native VLANs, trunk allowed lists, unused ports and remote-access settings.
- Isolate four planted faults left by an unfinished VLAN 1 migration, each with evidence from both ends of a link.
- Explain how a native VLAN mismatch involving VLAN 1 makes untagged traffic change VLAN or disappear.
- Write an ordered cutover runbook with checkpoints and a rollback, then execute it without losing management access.
- Prove the end state with a verification matrix: no port, SVI or trunk depends on VLAN 1, and every service works.

## 2. Scenario

The baseline from Lab [06-04](../ccna-lab-06-04-default-vlan-migration/README.md) is being rolled out to a
three-switch building. The engineer who started the change left after the first evening. The handover note says
"VLANs created, gateways moved to DSW1, trunks done, just finish the access ports". Since then:

- the help desk cannot reach ASW1 for remote support;
- the printer on ASW2 has been offline since the change;
- DSW1's log is full of CDP messages;
- the security team's scanner still flags "management reachable in VLAN 1".

You must finish the job, and the change board wants a runbook it can reuse for the next 40 switches.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| DSW1 | Distribution, gateways (SVIs) for VLAN 10, 40, 99 | Cisco IOSvL2 15.2 | Catalyst 3560-24PS | 1 |
| ASW1 | Access switch, users | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| ASW2 | Access switch, printers | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1 | User | VPCS | PC-PT | 1 |
| PRN1 | Printer | VPCS | Printer-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 x3 — licensed Cisco images included with CML; CML-Free substitutes IOL-L2. 5 nodes fit CML-Free.
- VPCS (free) or Packet Tracer PC-PT/Printer-PT; CML uses Alpine Linux nodes.
- Packet Tracer 8.x (free) supports the lab; omit `switchport trunk encapsulation dot1q` on 2960s, and map `Gi0/0` (trunk) to `Gi0/1` and `Gi0/1` (host) to `Fa0/1`.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>Vlan10 10.0.10.1 · Vlan40 10.0.40.1 · Vlan99 10.0.99.1<br/>(old Vlan1 10.0.1.1)"]
    DSW1 == "Gi0/1 — Gi0/0<br/>802.1Q native 999<br/>target allowed 10,40,99" === ASW1["ASW1<br/>Vlan99 10.0.99.11<br/>(old Vlan1 10.0.1.11)"]
    DSW1 == "Gi0/2 — Gi0/0<br/>802.1Q native 999<br/>target allowed 10,40,99" === ASW2["ASW2<br/>Vlan99 10.0.99.12"]
    ASW1 -- "Gi0/1 — eth0 (VLAN 10)" --- PC1["PC1<br/>10.0.10.11/24"]
    ASW2 -- "Gi0/1 — eth0 (VLAN 40)" --- PRN1["PRN1<br/>10.0.40.50/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Gateway | Status in target design |
|---|---|---|---|---|
| DSW1 | Vlan10 | 10.0.10.1/24 | — | Users gateway |
| DSW1 | Vlan40 | 10.0.40.1/24 | — | Printers gateway |
| DSW1 | Vlan99 | 10.0.99.1/24 | — | Management gateway |
| DSW1 | Vlan1 | 10.0.1.1/24 | — | **Retire** (no address, shutdown) |
| ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 | Management |
| ASW1 | Vlan1 | 10.0.1.11/24 | — | **Retire** |
| ASW2 | Vlan99 | 10.0.99.12/24 | 10.0.99.1 | Management |
| PC1 | eth0 | 10.0.10.11/24 | 10.0.10.1 | User |
| PRN1 | eth0 | 10.0.40.50/24 | 10.0.40.1 | Printer (already readdressed by the previous engineer) |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports (target) | Notes |
|---|---|---|---|---|
| 1 | default | 10.0.1.0/24 (old) | none | Exists, empty, SVIs shut, not on any trunk |
| 10 | USERS | 10.0.10.0/24 | ASW1 Gi0/1 | |
| 40 | PRINTERS | 10.0.40.0/24 | ASW2 Gi0/1 | |
| 99 | MGMT | 10.0.99.0/24 | SVIs | Allowed on both trunks |
| 666 | BLACKHOLE | — | every unused port, shutdown | |
| 999 | NATIVE-UNUSED | — | native on both trunks | Not in the allowed list: carries nothing |

## 7. Configuration Files

| Device | Initial (half-done, with faults) | Final solution |
|---|---|---|
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/initial/ASW2.cfg](configs/initial/ASW2.cfg) | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

Load the **initial** configs; address PC1 (`ip 10.0.10.11/24 10.0.10.1`) and PRN1 (`ip 10.0.40.50/24 10.0.40.1`).
Do not change anything until Task 3.

**Task 1 — VLAN 1 dependency audit (read-only)**

Run the same audit on every switch and fill one row per finding in a table *device | evidence | risk | fix*:

```text
show vlan id 1
show interfaces status
show interfaces trunk
show interfaces switchport | include ^Name|Administrative Mode|Access Mode VLAN|Native Mode VLAN
show ip interface brief | include Vlan
show running-config | section line vty
show cdp neighbors
show spanning-tree inconsistentports
show logging | include NATIVE|PVID
```

Look for: access ports still in VLAN 1; ports still in `dynamic auto`; SVIs in VLAN 1 that have an address and are
not shut; trunks whose native VLAN is 1 or whose allowed list includes 1; mismatches between the two ends of a
trunk; VTY lines that accept Telnet.

**Task 2 — Isolate the four service-affecting or security faults**

Use the help-desk symptoms as the starting point and prove each cause from **both ends**:

1. *ASW1 unreachable for remote support.* From PC1 `ping 10.0.99.11`; from DSW1 `ping 10.0.99.11`. Compare
   `show interfaces trunk` on DSW1 Gi0/1 and ASW1 Gi0/0 — look at *Vlans allowed on trunk* on each side.
2. *Printer offline.* From PC1 `ping 10.0.40.50`. On ASW2: `show interfaces Gi0/1 switchport | include Access Mode`
   and `show vlan id 1`. Then compare the two ends of the DSW1–ASW2 trunk: `show interfaces trunk` (native VLAN and
   allowed list on each side) and `show spanning-tree inconsistentports` on DSW1. Work out what happens to an
   untagged frame from ASW2's VLAN 1 when it arrives on DSW1, where untagged means VLAN 999 and VLAN 999 is not in
   the allowed list.
3. *CDP messages on DSW1.* Read them (`show logging | include NATIVE`) and match them to item 2.
4. *Management reachable in VLAN 1.* List every Vlan1 SVI with an address, every port that would put a new
   device into VLAN 1 (ASW1's spare ports), and every VTY line allowing Telnet.

Write the root cause of each in one sentence before fixing anything.

**Task 3 — Write the cutover runbook**

The runbook must have numbered steps, a check after each step and a rollback line. Use this order and justify it
in one line per step:

| Step | Action | Check | Rollback |
|---|---|---|---|
| 0 | `reload in 15` on the switch you are changing remotely | `show reload` | `reload cancel` when finished |
| 1 | Make management reachable in VLAN 99 end to end (allowed lists use `add`) | `ping` each Vlan99 from DSW1 and PC1 | `switchport trunk allowed vlan remove 99` |
| 2 | Align native VLAN 999 on **both** ends of each trunk and remove VLAN 1 from allowed lists | `show interfaces trunk` both ends; no NATIVE_VLAN_MISMATCH | restore previous native/allowed |
| 3 | Move remaining access ports to their VLANs | `show vlan id 1` shows no ports | `switchport access vlan 1` |
| 4 | Park unused ports: access VLAN 666, shutdown | `show interfaces status` | `no shutdown` |
| 5 | Retire VLAN 1 SVIs: `no ip address`, `shutdown` | `show ip interface brief \| include Vlan1` | re-add address |
| 6 | SSH-only VTY | `show running-config \| section vty` | `transport input telnet ssh` |

**Task 4 — Execute the runbook**

Apply the steps. Key commands (adjust per switch):

```text
DSW1(config)# interface GigabitEthernet0/1
DSW1(config-if)# switchport trunk allowed vlan add 99

ASW2(config)# interface GigabitEthernet0/0
ASW2(config-if)# switchport trunk native vlan 999
ASW2(config-if)# switchport trunk allowed vlan 10,40,99

ASW2(config)# interface GigabitEthernet0/1
ASW2(config-if)# switchport access vlan 40

ASW1(config)# interface range GigabitEthernet0/2 - 3, GigabitEthernet1/0 - 3
ASW1(config-if-range)# switchport mode access
ASW1(config-if-range)# switchport access vlan 666
ASW1(config-if-range)# shutdown

DSW1(config)# interface Vlan1
DSW1(config-if)# no ip address
DSW1(config-if)# shutdown
DSW1(config)# line vty 0 4
DSW1(config-line)# transport input ssh
```

On ASW2 the allowed list is set as a whole here because the port previously allowed *all* VLANs; on links that
already have a list, use `add`/`remove`.

**Task 5 — Verification matrix**

Fill the matrix in section 9 with *pass/fail* and the line of output that proves it. The change is complete only
when every row passes.

## 9. Verification

| # | Check | Command | Pass criterion |
|---|---|---|---|
| 1 | No access port in VLAN 1 | `show vlan id 1` (all switches) | *Ports* column empty |
| 2 | VLAN 1 not on trunks | `show interfaces trunk` (all switches) | VLAN 1 absent from all lists, both ends identical |
| 3 | Native VLAN aligned | `show interfaces trunk`; `show logging \| include NATIVE` | 999 on both ends; no new mismatch messages |
| 4 | No STP inconsistency | `show spanning-tree inconsistentports` (DSW1) | *Number of inconsistent ports = 0* |
| 5 | VLAN 1 SVIs retired | `show ip interface brief \| include Vlan1` | administratively down, unassigned |
| 6 | Unused ports parked | `show interfaces status` | unused ports `disabled` in VLAN 666 |
| 7 | Management reachable | DSW1 `ping 10.0.99.11`, `ping 10.0.99.12`; PC1 `ping 10.0.99.11` | all succeed |
| 8 | Printer service | PC1 `ping 10.0.40.50` | succeeds (routed by DSW1) |
| 9 | Control protocols | `show cdp neighbors` (DSW1) | ASW1 and ASW2 listed |
| 10 | SSH only | `show running-config \| section line vty` | `transport input ssh` everywhere |

## 10. Expected Output

Representative output before the fix:

```text
DSW1# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi0/1       on               802.1q         trunking      999
Gi0/2       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/1       10,40
Gi0/2       10,40,99

ASW2# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      1

Port        Vlans allowed on trunk
Gi0/0       1-4094
```

```text
%CDP-4-NATIVE_VLAN_MISMATCH: Native VLAN mismatch discovered on GigabitEthernet0/2 (999), with ASW2 GigabitEthernet0/0 (1).
%SPANTREE-2-RECV_PVID_ERR: Received BPDU with inconsistent peer vlan id 1 on GigabitEthernet0/2 VLAN999.
%SPANTREE-2-BLOCK_PVID_LOCAL: Blocking GigabitEthernet0/2 on VLAN0999. Inconsistent local vlan.
```

After the fix:

```text
DSW1# show spanning-tree inconsistentports

Name                 Interface                Inconsistency
-------------------- ------------------------ ------------------

Number of inconsistent ports (segments) in the system : 0

ASW2# show vlan id 1

VLAN Name                             Status    Ports
---- -------------------------------- --------- -------------------------------
1    default                          active

DSW1# show ip interface brief | include Vlan
Vlan1                  unassigned      YES manual administratively down down
Vlan10                 10.0.10.1       YES manual up                    up
Vlan40                 10.0.40.1       YES manual up                    up
Vlan99                 10.0.99.1       YES manual up                    up

PC1> ping 10.0.40.50
84 bytes from 10.0.40.50 icmp_seq=1 ttl=63 time=4.120 ms
```

## 11. Troubleshooting Scenarios

All four faults are planted in [configs/initial](configs/initial/). To re-break one after the fix, reverse the
command in its *Fix* column (for example `switchport trunk allowed vlan 10,40` on DSW1 Gi0/1 for fault 1).

| Fault | Where | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| 1 Allowed list replaced | DSW1 Gi0/1 | ASW1 management unreachable; users on ASW1 fine | `show interfaces trunk` both ends: 99 missing on DSW1 | VLAN 1 was removed by retyping the list without 99 | `switchport trunk allowed vlan add 99` |
| 2 Native VLAN 1 left on one end | ASW2 Gi0/0 | CDP native mismatch, PVID-inconsistent blocking, VLAN 1 still carried | `show interfaces trunk` both ends, `show spanning-tree inconsistentports` | ASW2 trunk was never converted (native 1, all VLANs) | native 999 and allowed 10,40,99 on ASW2 |
| 3 Printer port still in VLAN 1 | ASW2 Gi0/1 | printer readdressed for VLAN 40 but unreachable | `show interfaces Gi0/1 switchport`, `show vlan id 1` | port not moved; its untagged frames go out the trunk untagged and DSW1 maps them to VLAN 999, which is not allowed | `switchport access vlan 40` |
| 4 VLAN 1 exposure | ASW1 spare ports, Vlan1 SVIs on DSW1/ASW1, VTY | scanner finding; any device patched into ASW1 lands in VLAN 1 next to a management address that accepts Telnet | Task 1 audit commands | migration stopped before clean-up | park ports in 666, shut Vlan1 SVIs, SSH only |

**Re-break for practice — the dangerous order**

- *Break it:* from an SSH session to ASW1 via 10.0.99.11, shut `Vlan99` "to test", or remove VLAN 99 from DSW1 Gi0/1 before adding the replacement.
- *Symptoms:* the session freezes; the switch is unreachable until someone uses the console.
- *Diagnose and fix:* `reload in 15` from step 0 restores the saved configuration automatically if you do not cancel it; otherwise use the console.

## 12. Final Solution

All three switches keep VLAN 1 only as an empty, permanent VLAN: no access port uses it, every VLAN 1 SVI is
unaddressed and shut down, both trunks use native VLAN 999 and allow only 10, 40 and 99 on both ends, unused
ports are shut in VLAN 666 and remote access is SSH only. Users reach the printer through DSW1, and all
switches are managed through VLAN 99. Configs: [DSW1](configs/final/DSW1.cfg) · [ASW1](configs/final/ASW1.cfg) ·
[ASW2](configs/final/ASW2.cfg).

## 13. Lessons Learned

- "Off VLAN 1" is a checklist, not one command: access ports, SVIs, native VLAN, allowed lists, unused ports and remote access each depend on the default VLAN.
- A native VLAN mismatch does not just log a warning: untagged frames silently change VLAN, or are dropped when the receiving native VLAN is not allowed.
- Always change both ends of a trunk in the same window and compare them with `show interfaces trunk`.
- Use `allowed vlan add/remove` on live trunks; retyping the list is how management VLANs disappear.
- Protect remote changes with `reload in` and move management before anything else.

> **ملاحظة:** الترحيل من VLAN 1 قائمة فحص كاملة: المنافذ، واجهات SVI، الـ Native VLAN، قوائم الـ Trunk، المنافذ غير المستخدمة، والوصول عن بُعد.

### References

- Cisco — Catalyst switch VLAN and trunk configuration (default VLAN, native VLAN): <https://www.cisco.com/c/en/us/support/switches/catalyst-2960-x-series-switches/products-installation-and-configuration-guides-list.html>

## 14. Cleanup and Reset

1. **Cancel pending reloads** on every switch: `reload cancel`.
2. **Reset the switches** to repeat the hunt: `write erase`, `delete flash:vlan.dat`, `reload` (answer `no` to
   *Save?*), then paste [configs/initial](configs/initial/).
3. **Reset the hosts:** VPCS `clear ip`, or restart the nodes.
4. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
