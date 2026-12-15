# Lab 06-04 — The Default VLAN: Inventory, Behaviour and Migration off VLAN 1

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-04-default-vlan-migration` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (5 nodes: fits CML-Free) |
| Requirements | 2 x Cisco IOSvL2 15.2 (CML licence or own images; CML-Free uses IOL-L2) or free Packet Tracer; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 2.1.b, 2.2.c |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Inventory a factory-default switch: which VLANs exist, which VLAN every port, the management SVI and the native VLAN use.
- Prove the special rules of VLAN 1: it always exists, cannot be deleted or renamed, and every unconfigured port joins it.
- Show why leaving users and management in VLAN 1 is risky: any newly patched port reaches them.
- Migrate users, management and the trunk off VLAN 1 (VLAN 1 removed from the allowed list, unused native VLAN, VLAN 1 SVI shut down).
- Verify that control protocols such as CDP keep working without VLAN 1 on the trunk, while user traffic left in VLAN 1 no longer crosses it.

## 2. Scenario

Two switches were unboxed and cabled by a contractor; everything "just works" because every port is in VLAN 1.
The security baseline says: no user, server or management traffic in VLAN 1, VLAN 1 not carried on trunks,
and unused ports parked in a black-hole VLAN. You must document the factory state, perform the migration and
prove the result.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| SW1, SW2 | Access switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC1, PC2 | Users | VPCS | PC-PT | 2 |
| PC3 | Forgotten device (stays in VLAN 1) | VPCS | PC-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 x2 — licensed Cisco images included with CML; CML-Free substitutes IOL-L2. 5 nodes fit CML-Free.
- VPCS (free) or Packet Tracer PC-PT; CML uses an Alpine Linux node.
- Wireshark (free) for the optional capture in Task 5.
- Packet Tracer 8.x (free) supports every task. On a 2960 omit `switchport trunk encapsulation dot1q` (it only supports 802.1Q) and use `Gi0/1` for the trunk and `Fa0/1`–`Fa0/2` for the hosts.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.10.11/24"] -- "eth0 — Gi0/1" --- SW1["SW1<br/>MGMT Vlan99 192.168.99.11"]
    SW1 == "Gi0/0 — Gi0/0<br/>start: dynamic auto, VLAN 1<br/>end: 802.1Q, native 999, allowed 10,99" === SW2["SW2<br/>MGMT Vlan99 192.168.99.12"]
    SW2 -- "Gi0/1 — eth0" --- PC2["PC2<br/>192.168.10.12/24"]
    SW2 -- "Gi0/2 — eth0" --- PC3["PC3<br/>192.168.10.13/24<br/>forgotten, VLAN 1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Phase | Description |
|---|---|---|---|---|
| SW1 | Vlan1 | 192.168.10.21/24 | before migration | Management in the default VLAN |
| SW2 | Vlan1 | 192.168.10.22/24 | before migration | Management in the default VLAN |
| SW1 | Vlan99 | 192.168.99.11/24 (gw 192.168.99.254, future router) | after migration | Management |
| SW2 | Vlan99 | 192.168.99.12/24 (gw 192.168.99.254, future router) | after migration | Management |
| PC1 | eth0 | 192.168.10.11/24 | both | User, VLAN 1 → VLAN 10 |
| PC2 | eth0 | 192.168.10.12/24 | both | User, VLAN 1 → VLAN 10 |
| PC3 | eth0 | 192.168.10.13/24 | both | Stays in VLAN 1 until Task 6 |

The user subnet does not change: a VLAN change at Layer 2 needs no readdressing when the whole subnet moves together.

## 6. VLAN Table

| VLAN | Name | Before | After | Ports after migration |
|---|---|---|---|---|
| 1 | default | every port, SVI with IP, native on the uplink | exists but empty; SVI shut; not on the trunk | none (PC3 until Task 6) |
| 10 | USERS | — | user access VLAN | SW1 Gi0/1, SW2 Gi0/1 |
| 99 | MGMT | — | management SVI | SVI only, allowed on trunk |
| 666 | BLACKHOLE | — | parking VLAN | unused ports, shut down |
| 999 | NATIVE-UNUSED | — | trunk native VLAN | trunk native only |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Inventory the factory state**

Load the initial configs and address the PCs (VPCS: `ip 192.168.10.11/24`, `.12`, `.13`). Then on both switches:

```text
SW1# show vlan brief
SW1# show interfaces GigabitEthernet0/0 switchport
SW1# show interfaces GigabitEthernet0/1 switchport | include Access Mode VLAN
SW1# show ip interface brief | include Vlan
```

Record: the VLANs that exist (1 and the reserved 1002–1005), the access VLAN of every port, the administrative
and operational mode of the uplink (two `dynamic auto` ports form an **access** link, not a trunk) and its
native VLAN. From PC1 ping PC2 and PC3: everything works because every port is in the same broadcast domain.

**Task 2 — Try to remove or rename VLAN 1**

```text
SW1(config)# no vlan 1
SW1(config)# vlan 1
SW1(config-vlan)# name USERS
```

Both are refused. Write down the messages. VLAN 1 (like 1002–1005) is permanent on Cisco switches, so the
migration must *empty* it rather than delete it.

**Task 3 — Show the risk**

Give both switches a management address in VLAN 1 (this is what many default deployments do):

```text
SW1(config)# interface Vlan1
SW1(config-if)# ip address 192.168.10.21 255.255.255.0
SW1(config-if)# no shutdown
```

(SW2: 192.168.10.22.) From PC3 — a device nobody configured a port for — `ping 192.168.10.21` succeeds: any
port left at defaults is in the user **and** management network at the same time.

**Task 4 — Migrate off VLAN 1 (both switches)**

1. Create the VLANs:

   ```text
   SW1(config)# vtp mode transparent
   SW1(config)# vlan 10
   SW1(config-vlan)# name USERS
   SW1(config-vlan)# vlan 99
   SW1(config-vlan)# name MGMT
   SW1(config-vlan)# vlan 666
   SW1(config-vlan)# name BLACKHOLE
   SW1(config-vlan)# vlan 999
   SW1(config-vlan)# name NATIVE-UNUSED
   ```

2. Build the trunk without VLAN 1 and with an unused native VLAN (configure both ends before testing):

   ```text
   SW1(config)# interface GigabitEthernet0/0
   SW1(config-if)# switchport trunk encapsulation dot1q
   SW1(config-if)# switchport mode trunk
   SW1(config-if)# switchport trunk native vlan 999
   SW1(config-if)# switchport trunk allowed vlan 10,99
   SW1(config-if)# switchport nonegotiate
   ```

3. Move the users: `interface Gi0/1` → `switchport mode access`, `switchport access vlan 10`.
4. Move management: create `interface Vlan99` with 192.168.99.11 (SW2 .12), then `interface Vlan1` →
   `no ip address` and `shutdown`.
5. Park every unused port: `switchport access vlan 666` and `shutdown`. On SW2 leave **Gi0/2 (PC3) untouched**
   for now — it represents a port the team forgot.

**Task 5 — Verify control plane versus user plane**

```text
SW1# show interfaces trunk
SW1# show cdp neighbors
SW1# show spanning-tree vlan 1
SW2# show vlan id 1
```

- `show interfaces trunk` must not list VLAN 1 in any of its three VLAN lists.
- `show cdp neighbors` still shows the other switch: CDP (like DTP, VTP and LACP) is still exchanged on the
  trunk even though VLAN 1 is not allowed for user traffic.
- `show spanning-tree vlan 1` on SW1 reports that the VLAN has no active ports (or that spanning tree instance
  for VLAN 1 does not exist) — no VLAN 1 data crosses the trunk.
- Optional: capture on the SW1–SW2 link with the display filter `cdp`. Record whether the CDP frames carry an
  802.1Q header and with which VLAN ID; compare with a capture of a ping between PC1 and PC2 (tag 10).

**Task 6 — Find and fix the forgotten port**

From PC3, ping PC1 and SW2's old management address: both fail now. On SW2 find the cause from the switch side:

```text
SW2# show vlan id 1
SW2# show interfaces status | include connected
```

Gi0/2 is the only port still in VLAN 1. In a real network you would move it to the user VLAN after checking
what is connected; here, apply the baseline for unknown devices: `switchport access vlan 666` and `shutdown`.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show vlan brief` | SW1, SW2 | VLAN 1 still exists but no port is in it; users are in VLAN 10 |
| `show interfaces trunk` | SW1, SW2 | Gi0/0 trunking, native 999, allowed and forwarding VLANs 10,99 only |
| `show interfaces Gi0/0 switchport` | SW1 | Mode trunk, negotiation off, native 999 |
| `show cdp neighbors` | SW1, SW2 | Control protocols still work without VLAN 1 on the trunk |
| `show ip interface brief \| include Vlan` | SW1, SW2 | Vlan1 administratively down, Vlan99 up/up |
| `ping 192.168.99.12` | SW1 | Management works in VLAN 99 across the trunk |
| PC1 `ping 192.168.10.12` | PC1 | Users reach each other in VLAN 10 |
| PC3 `ping 192.168.10.11` | PC3 | Fails: a device left in VLAN 1 is isolated (then parked) |

## 10. Expected Output

Representative output.

```text
SW1(config)# no vlan 1
%Default VLAN 1 may not be deleted.
SW1(config)# vlan 1
SW1(config-vlan)# name USERS
%Default VLAN 1 may not have its name changed.
```

Factory uplink (Task 1):

```text
SW1# show interfaces GigabitEthernet0/0 switchport
Name: Gi0/0
Switchport: Enabled
Administrative Mode: dynamic auto
Operational Mode: static access
Administrative Trunking Encapsulation: negotiate
Operational Trunking Encapsulation: native
Negotiation of Trunking: On
Access Mode VLAN: 1 (default)
Trunking Native Mode VLAN: 1 (default)
```

After migration:

```text
SW1# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,99

Port        Vlans allowed and active in management domain
Gi0/0       10,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/0       10,99

SW1# show cdp neighbors
Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
SW2              Gig 0/0           152             R S I  IOSvL2    Gig 0/0

SW2# show vlan id 1

VLAN Name                             Status    Ports
---- -------------------------------- --------- -------------------------------
1    default                          active    Gi0/2
```

(After Task 6 the *Ports* column for VLAN 1 is empty.)

## 11. Troubleshooting Scenarios

**Fault A — Allowed list replaced instead of edited**

- *Break it:* on SW2 `switchport trunk allowed vlan 10` (meant to "remove 99").
- *Symptoms:* `ping 192.168.99.12` from SW1 fails; users are fine.
- *Diagnose:* `show interfaces trunk` on both ends — VLAN 99 missing on SW2.
- *Root cause:* without `add`/`remove` the command replaces the whole list.
- *Fix:* `switchport trunk allowed vlan add 99`; use `switchport trunk allowed vlan remove 1` to drop VLAN 1 on a live trunk.

**Fault B — Native VLAN changed on one end only**

- *Break it:* on SW2 `switchport trunk native vlan 1`.
- *Symptoms:* `%CDP-4-NATIVE_VLAN_MISMATCH` messages; `show spanning-tree inconsistentports` may list the trunk.
- *Diagnose:* `show interfaces trunk` on both switches (999 versus 1).
- *Root cause:* untagged frames are placed in different VLANs on each side; with VLAN 1 as native on one end, VLAN 1 traffic leaks into VLAN 999 on the other.
- *Fix:* `switchport trunk native vlan 999` on SW2.

**Fault C — Management SVI shut before the new one works**

- *Break it:* on SW2 do step 4 in the wrong order while connected over Telnet/SSH to 192.168.10.22: shut `Vlan1` first.
- *Symptoms:* the session drops and SW2 is unreachable remotely.
- *Diagnose:* console: `show ip interface brief | include Vlan`.
- *Root cause:* the only management interface was removed before the replacement was reachable.
- *Fix:* from the console, bring up Vlan99; in production, configure and test the new SVI first and use `reload in 10` as a safety net.

## 12. Final Solution

Both switches keep VLAN 1 (it cannot be removed) but no port uses it, its SVI is shut and the trunk carries only
VLANs 10 and 99 with native VLAN 999. Users are in VLAN 10, management in VLAN 99 with SSH only, and unused
ports are shut in VLAN 666. Configs: [SW1.cfg](configs/final/SW1.cfg) · [SW2.cfg](configs/final/SW2.cfg).

## 13. Lessons Learned

- VLAN 1 is the default VLAN: it always exists, cannot be deleted or renamed, and every port starts in it.
- Defaults are dangerous mainly because they are *shared*: users, management and every unconfigured port end up in one broadcast domain.
- Removing VLAN 1 from a trunk stops user traffic in VLAN 1 but not control protocols such as CDP, DTP, VTP and LACP.
- The default native VLAN is also VLAN 1; changing it to an unused VLAN (999) on both ends is part of the same baseline.
- Migrate management last-in-first-out: bring up the new SVI, test it, then shut the old one.

> **ملاحظة:** لا يمكن حذف VLAN 1 أو تغيير اسمها، لذلك نفرّغها من المنافذ ونزيلها من قائمة الـ Trunk ونوقف واجهتها الإدارية.

### References

- Cisco — VLAN configuration guide (default VLAN and reserved VLANs): <https://www.cisco.com/c/en/us/support/switches/catalyst-2960-x-series-switches/products-installation-and-configuration-guides-list.html>
- IEEE 802.1Q (default PVID 1): <https://standards.ieee.org/ieee/802.1Q/10323/>

## 14. Cleanup and Reset

1. **Undo faults** from section 11 if you stop part-way.
2. **Reset the switches:** `write erase`, `delete flash:vlan.dat` (confirm) and `reload` (answer `no` to *Save?*),
   then paste [configs/initial](configs/initial/). Without deleting `vlan.dat`, VLANs 10, 99, 666 and 999 come
   back after the reload.
3. **Reset the hosts:** VPCS `clear ip`, or restart the nodes.
4. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
