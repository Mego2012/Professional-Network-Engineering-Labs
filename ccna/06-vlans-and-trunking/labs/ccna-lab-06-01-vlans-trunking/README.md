# Lab 06-01 — VLANs, Access Ports and 802.1Q Trunking

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-01-vlans-trunking` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 60 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 / IOSvL2 15.2 images (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS/Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 2.1, 2.2 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Create VLANs consistently on two switches and assign access ports.
- Build an 802.1Q trunk with a dedicated, unused native VLAN and an explicit allowed-VLAN list.
- Disable DTP and park unused ports in a shut-down black-hole VLAN.
- Configure a management SVI and SSH-only remote access.
- Prove that hosts in the same VLAN communicate across switches while different VLANs stay isolated.

## 2. Scenario

A small office has two floors, each with one access switch. Sales (VLAN 10) and
Engineering (VLAN 20) staff sit on both floors. Management wants the two
departments separated at Layer 2, devices manageable only over SSH from the
management VLAN (99), and the switch-to-switch link hardened against VLAN-hopping.
Inter-VLAN routing is **not** required yet (it is added in
[Module 07](../../../07-inter-vlan-routing/README.md)).

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| SW1, SW2 | Access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC1–PC4 | End hosts | VPCS or Linux container | PC-PT | 4 |

> **Packet Tracer interface mapping:** a 2960 uses `FastEthernet0/1-24` and
> `GigabitEthernet0/1-2`. Use `Gi0/1` as the trunk and `Fa0/1`, `Fa0/2` for the
> PCs, and adapt the `interface range` for unused ports (`Fa0/3 - 24, Gi0/2`).
> The IOSvL2 configs below use `Gi0/0` (trunk) and `Gi0/1`–`Gi0/2` (PCs).

> **Requirements and licensing** (also in `lab.yaml`):
>
> - Cisco IOSvL2 15.2 (CML reference platform image; CML-Free substitutes IOL-L2) or Packet Tracer Catalyst 2960
> - VPCS (free, open source, built into GNS3) or Packet Tracer PC-PT; CML uses an Alpine Linux node
> - One emulator: GNS3 2.2 (free), EVE-NG Community (free), Cisco CML 2.x (CML-Free is limited to 5 running nodes) or Packet Tracer 8.x (free)
> - Cisco IOSv/IOSvL2 images are licensed Cisco software (included with a CML licence); Packet Tracer and VPCS are free, so the lab can be completed at no cost in Packet Tracer.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>VLAN 10<br/>192.168.10.11"] -- Gi0/1 --- SW1
    PC2["PC2<br/>VLAN 20<br/>192.168.20.12"] -- Gi0/2 --- SW1
    SW1["SW1<br/>MGMT 192.168.99.11"] == "Gi0/0 — 802.1Q trunk<br/>native 999, allowed 10,20,99 — Gi0/0" === SW2["SW2<br/>MGMT 192.168.99.12"]
    SW2 -- Gi0/1 --- PC3["PC3<br/>VLAN 10<br/>192.168.10.13"]
    SW2 -- Gi0/2 --- PC4["PC4<br/>VLAN 20<br/>192.168.20.14"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| SW1 | Vlan99 | 192.168.99.11/24 | 192.168.99.254 (future router) | Management SVI |
| SW2 | Vlan99 | 192.168.99.12/24 | 192.168.99.254 (future router) | Management SVI |
| PC1 | eth0 | 192.168.10.11/24 | 192.168.10.254 | Sales, floor 1 |
| PC2 | eth0 | 192.168.20.12/24 | 192.168.20.254 | Engineering, floor 1 |
| PC3 | eth0 | 192.168.10.13/24 | 192.168.10.254 | Sales, floor 2 |
| PC4 | eth0 | 192.168.20.14/24 | 192.168.20.254 | Engineering, floor 2 |

The gateways do not exist yet; they are reserved for the router-on-a-stick in Module 07.

## 6. VLAN Table

| VLAN | Name | Subnet | Ports SW1 | Ports SW2 | Notes |
|---|---|---|---|---|---|
| 10 | SALES | 192.168.10.0/24 | Gi0/1 | Gi0/1 | Access |
| 20 | ENGINEERING | 192.168.20.0/24 | Gi0/2 | Gi0/2 | Access |
| 99 | MGMT | 192.168.99.0/24 | SVI | SVI | Allowed on trunk |
| 666 | BLACKHOLE | — | Gi0/3, Gi1/0–3 | Gi0/3, Gi1/0–3 | Unused ports, shutdown |
| 999 | NATIVE-UNUSED | — | trunk native | trunk native | Carries no user traffic |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline and VLAN database (both switches)**

```text
configure terminal
 hostname SW1
 no ip domain-lookup
 vtp mode transparent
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
```

VTP transparent mode keeps each switch's VLAN database local, which avoids an
accidental VTP revision-number overwrite when lab switches are reconnected.

**Task 2 — Access ports**

```text
interface GigabitEthernet0/1
 switchport mode access
 switchport access vlan 10
 switchport nonegotiate
 spanning-tree portfast
interface GigabitEthernet0/2
 switchport mode access
 switchport access vlan 20
 switchport nonegotiate
 spanning-tree portfast
```

`switchport mode access` hard-codes the port role; `nonegotiate` stops DTP frames.

**Task 3 — Trunk**

```text
interface GigabitEthernet0/0
 switchport trunk encapsulation dot1q   ! required on IOSvL2/3560; rejected on 2960 (dot1q only)
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
```

The native VLAN **must match** on both ends, otherwise CDP reports a mismatch and
untagged traffic leaks between VLANs.

**Task 4 — Unused ports**

```text
interface range GigabitEthernet0/3, GigabitEthernet1/0 - 3
 switchport mode access
 switchport access vlan 666
 shutdown
```

**Task 5 — Management and SSH**

```text
ip domain-name lab.example.com
crypto key generate rsa modulus 2048
ip ssh version 2
username netadmin privilege 15 algorithm-type scrypt secret <your-lab-secret>
interface Vlan99
 ip address 192.168.99.11 255.255.255.0
 no shutdown
ip default-gateway 192.168.99.254
line vty 0 4
 login local
 transport input ssh
```

The committed configs show the placeholder `CHANGE_ME_LAB_ONLY`; replace it with
your own lab secret. RSA keys are generated by a command and are not stored in
the text config, so run `crypto key generate rsa` manually.

**Task 6 — Hosts**: configure PC addresses from the table (VPCS: `ip 192.168.10.11/24 192.168.10.254`).

## 9. Verification

| Command | What it proves |
|---|---|
| `show vlan brief` | VLANs exist with correct names; access ports are in the right VLAN; trunk ports are *not* listed |
| `show interfaces trunk` | Gi0/0 is trunking, encapsulation 802.1q, native VLAN 999, allowed and active VLANs 10,20,99 |
| `show interfaces Gi0/1 switchport` | Administrative/operational mode access, negotiation off |
| `show cdp neighbors` | Physical cabling matches the diagram |
| `show ip interface brief \| include Vlan` | Vlan99 is up/up |
| `ping 192.168.99.12` (from SW1) | Management VLAN crosses the trunk |
| PC1 `ping 192.168.10.13` | Same VLAN across switches — **success** |
| PC1 `ping 192.168.20.12` | Different VLAN without a router — **fails** (expected) |

## 10. Expected Output

Representative output (timers, MAC addresses and port lists will differ):

```text
SW1# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,20,99

Port        Vlans allowed and active in management domain
Gi0/0       10,20,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/0       10,20,99
```

```text
SW1# show vlan brief

VLAN Name                             Status    Ports
---- -------------------------------- --------- -------------------------------
1    default                          active
10   SALES                            active    Gi0/1
20   ENGINEERING                      active    Gi0/2
99   MGMT                             active
666  BLACKHOLE                        active    Gi0/3, Gi1/0, Gi1/1, Gi1/2, Gi1/3
999  NATIVE-UNUSED                    active
```

```text
PC1> ping 192.168.10.13
84 bytes from 192.168.10.13 icmp_seq=1 ttl=64 time=1.912 ms
84 bytes from 192.168.10.13 icmp_seq=2 ttl=64 time=1.344 ms

PC1> ping 192.168.20.12
host (192.168.10.254) not reachable
```

## 11. Troubleshooting Scenarios

**Fault A — Native VLAN mismatch**

- *Break it:* on SW2 `interface Gi0/0` → `switchport trunk native vlan 1`.
- *Symptoms:* the console logs
  `%CDP-4-NATIVE_VLAN_MISMATCH: Native VLAN mismatch discovered on GigabitEthernet0/0 (1), with SW1 GigabitEthernet0/0 (999)`;
  STP may place the port in a *blocking (PVID inconsistent)* state.
- *Diagnose:* `show interfaces trunk` on both ends; `show spanning-tree inconsistentports`.
- *Root cause:* untagged frames are mapped to different VLANs on each side.
- *Fix:* set `switchport trunk native vlan 999` on SW2.

**Fault B — VLAN missing from the allowed list**

- *Break it:* on SW1 `switchport trunk allowed vlan 10,99`.
- *Symptoms:* PC2 ↔ PC4 (VLAN 20) fails; PC1 ↔ PC3 still works.
- *Diagnose:* `show interfaces trunk` — VLAN 20 is missing from "allowed" on SW1.
- *Fix:* `switchport trunk allowed vlan add 20` (always use `add`; omitting it replaces the list).

**Fault C — Access port in the wrong VLAN**

- *Break it:* on SW2 `interface Gi0/1` → `switchport access vlan 20`.
- *Symptoms:* PC3 cannot reach PC1 but *can* ping PC4 if addressed in VLAN 20's subnet.
- *Diagnose:* `show vlan brief`, `show interfaces Gi0/1 switchport`, `show mac address-table interface Gi0/1`.
- *Fix:* `switchport access vlan 10`.

**Fault D — VLAN not created**

- *Break it:* on SW2 `no vlan 10`.
- *Symptoms:* `show interfaces Gi0/1 switchport` reports *Access Mode VLAN: 10 (Inactive)*; PC3 is isolated.
- *Fix:* recreate `vlan 10` — the port becomes active again automatically.

## 12. Final Solution

Both switches run identical VLAN databases (10, 20, 99, 666, 999), hard-coded
access ports with PortFast, a static, non-negotiating 802.1Q trunk with native
VLAN 999 and allowed VLANs 10, 20, 99, black-holed unused ports and SSH-only
management on VLAN 99. Complete configs:
[SW1.cfg](configs/final/SW1.cfg) · [SW2.cfg](configs/final/SW2.cfg).

## 13. Lessons Learned

- Never leave trunk negotiation to DTP in production; set the mode explicitly and disable negotiation.
- A dedicated, unused native VLAN plus an explicit allowed list are the two
  simplest controls against VLAN hopping and accidental VLAN leakage.
- `switchport trunk allowed vlan <list>` *replaces* the list — use `add`/`remove` on live trunks.
- An access port assigned to a non-existent VLAN is silently inactive: always check `show interfaces switchport`.
- Hosts in different VLANs need a Layer 3 device — that is the topic of Module 07.

> **ملاحظة:** الـ VLAN تفصل الشبكة منطقياً على الطبقة الثانية؛ الأجهزة في VLANs مختلفة لا تتواصل إلا عبر جهاز توجيه (Router أو Multilayer Switch).

## 14. Cleanup and Reset

1. **Undo deliberate faults** from section 11 if you stop half-way (native VLAN, allowed list, access VLAN,
   deleted VLAN) — or simply reset as below.
2. **Reset to the starting point.** On SW1 and SW2 run `write erase`, then `delete flash:vlan.dat`
   (confirm) and `reload` (answer `no` to *Save?*). In VTP transparent mode the VLANs are also stored in
   the running-config, but `vlan.dat` keeps a copy that would otherwise reappear after the reload.
   Paste [configs/initial](configs/initial/) for the next attempt. Remove the SSH key pair with
   `crypto key zeroize rsa` if you want a fully clean device.
3. **Reset the hosts.** VPCS: `clear ip` and restart the node.
4. **Emulator project.** GNS3: delete the project (GUI or *Delete* in `python3 tools/gns3_launcher.py`) or
   rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.

> Module 07 reuses this topology. If you continue there immediately, keep the final configuration instead
> of resetting.
