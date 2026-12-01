# TS-NET-003 — IP phones on the second floor cannot register; PCs work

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
    R1["R1 router-on-a-stick<br/>Gi0/0.10 10.0.10.1<br/>Gi0/0.20 10.0.20.1<br/>Gi0/0.99 10.0.99.1<br/>DHCP USERS + VOICE"]
    SW1["SW1 (1st floor)"]
    SW2["SW2 (2nd floor)"]
    D1["Desk 1F phone+PC<br/>data 10 / voice 20"]
    D2["Desk 2F phone+PC<br/>data 10 / voice 20"]
    R1 -- "Gi0/0 ⇄ SW1 Gi0/0<br/>trunk 10,20,99" --- SW1
    SW1 -- "Gi0/1 ⇄ SW2 Gi0/0<br/>trunk 10,20,99 (expected)" --- SW2
    SW1 -- Gi0/2-3 --- D1
    SW2 -- Gi0/2-3 --- D2
```

> **Ticket #5120 (Reception, 2nd floor):** "All desk phones upstairs show
> *Configuring IP* since this morning. Our PCs work. Downstairs phones are fine."

Last night's change record: *"SW1 — restrict trunk to SW2 to the VLANs in use."*

## Symptoms

| Works | Does not work |
|---|---|
| 1st-floor phones (behind SW1) register | Every phone behind SW2 stays at *Configuring IP* (no DHCP lease) |
| PCs on both floors (VLAN 10, connected through the phones) | No CDP/LLDP problems — phones learn voice VLAN 20 correctly |
| SSH to SW2 (VLAN 99) | `show ip dhcp binding` on R1 has no 10.0.20.x lease for 2nd-floor phone MACs |

The problem is specific to one VLAN **and** one location: that pattern points at a
link that carries some VLANs but not others.

## Diagnostic Commands

**1. On the access switch, check the phone port.**

```text
SW2# show interfaces GigabitEthernet0/2 switchport | include Access|Voice
Access Mode VLAN: 10 (USERS)
Voice VLAN: 20 (VOICE)

SW2# show mac address-table interface GigabitEthernet0/2
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.7966.6812    DYNAMIC     Gi0/2
  20    00e0.b0f1.2a02    DYNAMIC     Gi0/2
```

The phone's MAC is learned in VLAN 20 → the access side is correct.

**2. Check SW2's uplink.**

```text
SW2# show interfaces trunk
Port        Mode         Encapsulation  Status        Native vlan
Gi0/0       on           802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,20,99

Port        Vlans allowed and active in management domain
Gi0/0       10,20,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/0       10,20,99
```

SW2 side looks right. Always check **both** ends of a trunk.

**3. Check SW1's downlink to SW2.**

```text
SW1# show interfaces trunk
Port        Mode         Encapsulation  Status        Native vlan
Gi0/0       on           802.1q         trunking      999
Gi0/1       on           802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,20,99
Gi0/1       10,99

Port        Vlans in spanning tree forwarding state and not pruned
Gi0/0       10,20,99
Gi0/1       10,99
```

VLAN 20 is missing from the allowed list on SW1 Gi0/1.

**4. Confirm from the STP perspective.**

```text
SW1# show spanning-tree vlan 20 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi0/0               Desg FWD 4         128.1    P2p
Gi0/2               Desg FWD 4         128.3    P2p Edge
Gi0/3               Desg FWD 4         128.4    P2p Edge
```

Gi0/1 does not participate in VLAN 20 at all.

## Root Cause Analysis

Frames from the 2nd-floor phones are tagged VLAN 20 by SW2 and sent on its trunk;
SW1 discards them on ingress because VLAN 20 is not in Gi0/1's allowed list.
DHCPDISCOVERs never reach R1, so the phones never get an address.

**Root cause:** the change engineer typed
`switchport trunk allowed vlan 10,99` on SW1 Gi0/1. That command **replaces**
the allowed list; VLAN 20 was silently removed. The intended command was
`switchport trunk allowed vlan remove <unused>` or the full list `10,20,99`.

## Correction

On SW1 (see [`fixed/SW1.cfg`](fixed/SW1.cfg), broken in
[`broken/SW1.cfg`](broken/SW1.cfg)):

```diff
 interface GigabitEthernet0/1
  description TRUNK to SW2 Gi0/0
- switchport trunk allowed vlan 10,99
+ switchport trunk allowed vlan 10,20,99
```

Equivalent incremental command: `switchport trunk allowed vlan add 20`.

## Verification

```text
SW1# show interfaces GigabitEthernet0/1 trunk | begin forwarding
Port        Vlans in spanning tree forwarding state and not pruned
Gi0/1       10,20,99

R1# show ip dhcp binding | include 10.0.20.
10.0.20.21      0100.e0b0.f12a.02       Dec 02 2026 08:02 AM    Automatic  Active     GigabitEthernet0/0.20
```

Phones on SW2 obtain 10.0.20.x addresses and download their configuration from
the TFTP server (option 150, 10.0.100.30). Confirm 1st-floor phones and PCs are
still unaffected.

## Lessons Learned

- `switchport trunk allowed vlan <list>` is destructive; use `add`/`remove` for
  incremental changes and paste the complete line from the approved template.
- Peer-review trunk changes with a pre/post `show interfaces trunk` capture of
  both ends.
- A symptom limited to *one VLAN at one location* almost always means a trunk
  allowed list, VTP pruning, or a missing VLAN in the VLAN database.

> **ملاحظة:** الأمر `switchport trunk allowed vlan` بدون كلمة `add` يستبدل القائمة بالكامل.
