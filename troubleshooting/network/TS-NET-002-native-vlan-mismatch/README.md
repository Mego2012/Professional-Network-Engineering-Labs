# TS-NET-002 — Trunk logs native VLAN mismatch and STP blocks VLANs after switch replacement

| Item | Value |
|---|---|
| Domain | Switching |
| Difficulty | Beginner |
| Devices | SW1, SW2 (IOSvL2) |
| Related lab | [CCNA Lab 06-01 — VLANs and Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    SW1["SW1<br/>Gi0/0 native 999<br/>Vlan99 10.0.99.11"]
    SW2["SW2 (RMA replacement)<br/>Gi0/0 native ???<br/>Vlan99 10.0.99.12"]
    P1["PC-SW1-01 VLAN 10"]
    P2["PC-SW2-01 VLAN 10"]
    SW1 -- "Gi0/0 ⇄ Gi0/0<br/>802.1Q trunk, allowed 10,20,99" --- SW2
    SW1 -- Gi0/1 --- P1
    SW2 -- Gi0/1 --- P2
```

> **NOC alert:** "Syslog server receives a CDP native VLAN mismatch message from
> SW1 and SW2 every minute since the SW2 hardware replacement last night. Users
> have not complained. Please investigate before the security audit next week."

## Symptoms

| Works | Does not work / abnormal |
|---|---|
| VLAN 10, 20 and 99 traffic crosses the trunk (users and SSH are fine) | Both switches log `%CDP-4-NATIVE_VLAN_MISMATCH` continuously |
| Trunk is up, `show interfaces trunk` shows `trunking` | Rapid PVST+ marks Gi0/0 *PVID inconsistent* (blocking) for VLAN 1 and VLAN 999 |
| | Untagged frames from SW1 VLAN 999 would land in VLAN 1 on SW2 (VLAN leakage / hopping risk) |

The absence of user complaints is typical: a native mismatch only affects
untagged traffic, and the standard design keeps no users in the native VLAN.

## Diagnostic Commands

**1. Read the log — it names the fault.**

```text
SW1# show logging | include NATIVE|PVID
%CDP-4-NATIVE_VLAN_MISMATCH: Native VLAN mismatch discovered on GigabitEthernet0/0 (999), with SW2 GigabitEthernet0/0 (1).
%SPANTREE-2-RECV_PVID_ERR: Received BPDU with inconsistent peer vlan id 1 on GigabitEthernet0/0 VLAN999.
%SPANTREE-2-BLOCK_PVID_PEER: Blocking GigabitEthernet0/0 on VLAN0001. Inconsistent peer vlan.
%SPANTREE-2-BLOCK_PVID_LOCAL: Blocking GigabitEthernet0/0 on VLAN0999. Inconsistent local vlan.
```

**2. Compare trunk parameters on both ends.**

```text
SW1# show interfaces trunk
Port        Mode         Encapsulation  Status        Native vlan
Gi0/0       on           802.1q         trunking      999

SW2# show interfaces trunk
Port        Mode         Encapsulation  Status        Native vlan
Gi0/0       on           802.1q         trunking      1
```

**3. Check STP inconsistency state.**

```text
SW2# show spanning-tree inconsistentports

Name                 Interface                Inconsistency
-------------------- ------------------------ ------------------
VLAN0001             GigabitEthernet0/0       Port VLAN ID Mismatch
VLAN0999             GigabitEthernet0/0       Port VLAN ID Mismatch

Number of inconsistent ports (segments) in the system : 2
```

**4. Confirm CDP view of the neighbor.**

```text
SW1# show cdp neighbors GigabitEthernet0/0 detail | include Native|Device
Device ID: SW2
Native VLAN: 1
```

## Root Cause Analysis

PVST+ sends an untagged IEEE BPDU plus per-VLAN SSTP BPDUs that carry the
sender's native VLAN in a PVID TLV. SW2 receives a BPDU stating "my native VLAN
is 999" on a port whose native VLAN is 1, so STP blocks both VLANs on that port
to prevent the two VLANs from being merged. CDP independently advertises the
native VLAN and reports the mismatch.

**Root cause:** the replacement SW2 was restored from an outdated template;
its trunk `GigabitEthernet0/0` lacks `switchport trunk native vlan 999` and
therefore uses the default native VLAN 1, while SW1 follows the
[addressing standard](../../../docs/conventions/ADDRESSING-STANDARD.md)
(native VLAN 999, carries no user traffic).

## Correction

On SW2 (see [`fixed/SW2.cfg`](fixed/SW2.cfg), broken state in
[`broken/SW2.cfg`](broken/SW2.cfg)):

```diff
 interface GigabitEthernet0/0
  description TRUNK to SW1 Gi0/0
  switchport trunk encapsulation dot1q
  switchport mode trunk
+ switchport trunk native vlan 999
  switchport trunk allowed vlan 10,20,99
  switchport nonegotiate
```

Do **not** "fix" it by changing SW1 back to VLAN 1: the standard native VLAN is
999 everywhere, and VLAN 1 must not carry traffic across trunks.

## Verification

```text
SW2# show interfaces trunk | include Gi0/0
Gi0/0       on           802.1q         trunking      999

SW2# show spanning-tree inconsistentports
Number of inconsistent ports (segments) in the system : 0

SW1# show logging | include PVID
%SPANTREE-2-UNBLOCK_CONSIST_PORT: Unblocking GigabitEthernet0/0 on VLAN0999. Port consistency restored.
%SPANTREE-2-UNBLOCK_CONSIST_PORT: Unblocking GigabitEthernet0/0 on VLAN0001. Port consistency restored.
```

Re-check user traffic: ping from PC-SW1-01 to PC-SW2-01 (VLAN 10) and SSH to
10.0.99.12.

## Lessons Learned

- Keep switch "golden" templates under version control and diff a replacement
  device against its last backup before putting it into service.
- Optionally tag the native VLAN too (`vlan dot1q tag native`) so no untagged
  data frames are ever forwarded on trunks.
- Alert on `NATIVE_VLAN_MISMATCH` and `SPANTREE-2-*` messages — they are
  never benign.
- Consistent trunk parameters (mode, native VLAN, allowed list, `nonegotiate`)
  belong to a single macro applied at both ends.
