# TS-NET-001 — Second-floor printer offline after being re-patched

| Item | Value |
|---|---|
| Domain | Switching |
| Difficulty | Beginner |
| Devices | R1 (IOSv), SW1, SW2 (IOSvL2) |
| Related lab | [CCNA Lab 06-01 — VLANs and Trunking](../../../ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    R1["R1<br/>Gi0/0.10 10.0.10.1<br/>Gi0/0.40 10.0.40.1<br/>Gi0/0.99 10.0.99.1<br/>DHCP server"]
    SW1["SW1<br/>Vlan99 10.0.99.11"]
    SW2["SW2<br/>Vlan99 10.0.99.12"]
    PC["PC-2F-01<br/>VLAN 10"]
    PRN["PRN-2F printer<br/>MAC 0050.7966.6840<br/>reserved 10.0.40.50"]
    R1 -- "Gi0/0 ⇄ Gi0/0<br/>802.1Q trunk 10,40,99" --- SW1
    SW1 -- "Gi0/1 ⇄ Gi0/0<br/>802.1Q trunk 10,40,99" --- SW2
    SW2 -- Gi0/2 --- PC
    SW2 -- Gi0/3 --- PRN
```

> **Ticket #4471 (Facilities):** "We moved the second-floor printer to the other
> side of the room on Friday and the cabler patched it into a free port on SW2.
> Since then nobody can print to `\\print01\PRN-2F`. The printer display shows an
> IP address, so the network must be fine?"

## Symptoms

| Works | Does not work |
|---|---|
| PCs on both floors (VLAN 10) browse and print to other printers | Print queue `PRN-2F` → `10.0.40.50` reports *Offline* |
| SW2 and its trunk are up, management by SSH works | `ping 10.0.40.50` from anywhere fails |
| The printer front panel shows link and an IPv4 address | The printer's address is **10.0.10.23**, not its reservation |

The address on the printer panel is the decisive clue: it received a lease, but from
the wrong pool. A lease from the USERS scope means its DHCPDISCOVER arrived on
R1 subinterface Gi0/0.10 — i.e. the frame entered the network in VLAN 10.

## Diagnostic Commands

Follow the frame from the printer port toward the gateway.

**1. Locate the printer MAC (SW2).**

```text
SW2# show mac address-table address 0050.7966.6840
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.7966.6840    DYNAMIC     Gi0/3
```

The MAC is learned on Gi0/3 — but in **VLAN 10**, not VLAN 40.

**2. Check the port's VLAN membership.**

```text
SW2# show interfaces GigabitEthernet0/3 switchport | include Mode|Access
Administrative Mode: static access
Operational Mode: static access
Access Mode VLAN: 10 (USERS)
Voice VLAN: none

SW2# show vlan brief
VLAN Name                             Status    Ports
---- -------------------------------- --------- -------------------------------
10   USERS                            active    Gi0/2, Gi0/3
40   PRINTERS                         active
99   MGMT                             active
```

VLAN 40 exists and is active but has **no ports** on SW2.

**3. Confirm the trunks are not the problem.**

```text
SW2# show interfaces trunk
Port        Mode         Encapsulation  Status        Native vlan
Gi0/0       on           802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,40,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/0       10,40,99
```

**4. Confirm which pool served the printer (R1).**

```text
R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address      Client-ID/              Lease expiration        Type       State      Interface
                Hardware address/
                User name
10.0.10.23      0100.5079.6668.40       Dec 02 2026 09:14 AM    Automatic  Active     GigabitEthernet0/0.10
```

The manual binding pool `PRN-2F` (10.0.40.50) is never used because the request
arrived on the VLAN 10 subinterface, whose subnet does not contain 10.0.40.50.

## Root Cause Analysis

1. The printer has link and a lease → Layer 1 and DHCP work.
2. The lease is from 10.0.10.0/24 and the binding shows `Gi0/0.10` → its frames are
   tagged VLAN 10 on the trunk.
3. The MAC is learned in VLAN 10 on SW2 Gi0/3 and `show interfaces switchport`
   shows `Access Mode VLAN: 10`.

**Root cause:** SW2 `GigabitEthernet0/3` was configured with
`switchport access vlan 10` (copied from the PC port template) instead of
`switchport access vlan 40`. The print server points to the reservation
10.0.40.50, which the printer can never receive while it sits in VLAN 10.

## Correction

Minimal change on SW2 (see [`fixed/SW2.cfg`](fixed/SW2.cfg); broken state in
[`broken/SW2.cfg`](broken/SW2.cfg)):

```diff
 interface GigabitEthernet0/3
  description PRN-2F printer
  switchport mode access
- switchport access vlan 10
+ switchport access vlan 40
```

Then power-cycle the printer (or bounce the port) so it requests a new lease:

```text
SW2(config)# interface GigabitEthernet0/3
SW2(config-if)# shutdown
SW2(config-if)# no shutdown
R1# clear ip dhcp binding 10.0.10.23
```

## Verification

```text
SW2# show mac address-table address 0050.7966.6840
  40    0050.7966.6840    DYNAMIC     Gi0/3

R1# show ip dhcp binding 10.0.40.50
10.0.40.50      0100.5079.6668.40       Infinite                Manual     Active     GigabitEthernet0/0.40

R1# ping 10.0.40.50 source GigabitEthernet0/0.10
!!!!!
```

Print a test page from a VLAN 10 PC and confirm `PC-2F-01` on Gi0/2 still has its
10.0.10.x address (nothing else changed).

## Lessons Learned

- Treat the address a device receives as a diagnostic: a lease from the wrong scope
  points straight at a VLAN assignment error.
- Use interface descriptions **and** a role-based port template (`PRINTER`, `USER`,
  `AP`) so a move only requires applying the right macro; consider `interface
  range`-based macros or Smart Port templates.
- Long-term, use 802.1X/MAB with dynamic VLAN assignment (see
  [TS-INT-001](../../integrated/TS-INT-001-dot1x-radius-nas-client-mismatch/README.md)) so
  the port follows the device rather than the patch cable.
- Record moves/adds/changes in the change log, including the switch port.

> **ملاحظة:** وجود عنوان IP على الطابعة لا يعني أن الشبكة سليمة؛ مصدر العنوان (أي Pool) يكشف الـ VLAN الفعلي للمنفذ.
