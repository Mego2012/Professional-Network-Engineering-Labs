# Lab 03-01 — MAC Learning, Interface Counters and Port Security

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-03-01-mac-learning-port-security` |
| Track / Module | CCNA — [03 Ethernet and Switching](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 / IOSvL2 15.2 images (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS/Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.4, 1.13, 5.7 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Watch a switch learn, flood, forward and age MAC addresses and explain each entry in the MAC table.
- Change the MAC aging time and read interface error counters.
- Understand the effect of speed/duplex settings and reproduce a duplex mismatch (Packet Tracer or hardware).
- Secure access ports with port security using sticky, configured and dynamic secure addresses, and all three violation modes.
- Recover err-disabled ports manually and automatically.

## 2. Scenario

An office suffered an incident: a visitor plugged a laptop into a wall port and
reached internal servers. The security team mandates that each staff port accept
only the device assigned to it, that the printer port accept only the printer,
and that an engineer's port tolerate exactly one additional virtual machine. The
helpdesk wants ports to recover on their own two minutes after a violation so
that a returned laptop does not need an engineer. You also want to understand
the MAC table well enough to explain these controls.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| SW1 | Access switch with port security | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| SW2 | Second access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2, PC3, ROGUE | Hosts | VPCS | PC-PT | 4 |
| PRN1 | Printer | VPCS | Printer-PT | 1 |

> **Packet Tracer mapping:** on 2960s use `Gi0/1` for the inter-switch link and
> `Fa0/1`, `Fa0/2`, `Fa0/3` for PC1, PC2, PRN1 (SW2: `Fa0/1` PC3, `Fa0/2` ROGUE).
> Packet Tracer is the recommended platform for the duplex-mismatch exercise
> because its FastEthernet ports model auto-negotiation; IOSvL2 virtual NICs do
> not emulate a real PHY.

> **Requirements and licensing** (also in `lab.yaml`):
>
> - Cisco IOSvL2 15.2 (CML reference platform image; CML-Free substitutes IOL-L2) or Packet Tracer Catalyst 2960
> - VPCS (free, open source, built into GNS3) or Packet Tracer PC-PT; CML uses an Alpine Linux node
> - One emulator: GNS3 2.2 (free), EVE-NG Community (free), Cisco CML 2.x (CML-Free is limited to 5 running nodes) or Packet Tracer 8.x (free)
> - Cisco IOSv/IOSvL2 images are licensed Cisco software (included with a CML licence); Packet Tracer and VPCS are free, so the lab can be completed at no cost in Packet Tracer.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.30.11"] -- "Gi0/1<br/>sticky, max 1" --- SW1
    PC2["PC2<br/>192.168.30.12"] -- "Gi0/2<br/>max 2, restrict" --- SW1
    PRN1["PRN1<br/>192.168.30.13"] -- "Gi0/3<br/>configured MAC" --- SW1
    SW1["SW1<br/>Vlan1 192.168.30.2"] -- "Gi0/0 — Gi0/0<br/>192.168.30.0/24" --- SW2["SW2<br/>Vlan1 192.168.30.3"]
    SW2 -- Gi0/1 --- PC3["PC3<br/>192.168.30.21"]
    SW2 -- Gi0/2 --- ROGUE["ROGUE<br/>192.168.30.99"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| SW1 | Vlan1 | 192.168.30.2/24 | — | Management |
| SW2 | Vlan1 | 192.168.30.3/24 | — | Management |
| PC1 | eth0 | 192.168.30.11/24 | — | Staff PC |
| PC2 | eth0 | 192.168.30.12/24 | — | Engineer PC |
| PRN1 | eth0 | 192.168.30.13/24 | — | Printer |
| PC3 | eth0 | 192.168.30.21/24 | — | Host on SW2 |
| ROGUE | eth0 | 192.168.30.99/24 | — | Test intruder |

No router is needed: all hosts share one subnet.

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 1 | default | 192.168.30.0/24 | SW1 Gi0/0–0/3, SW2 Gi0/0–0/2 | Single VLAN by design — this lab isolates Layer 2 learning and port security; VLAN design is Module 06 |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline.** Load the initial configs, set the hosts' addresses (VPCS:
`ip 192.168.30.11/24`), configure `interface Vlan1` addresses on both switches,
and record each host MAC with `show` (VPCS) or `ip link`.

**Task 2 — Observe learning and flooding.**

```text
SW1# clear mac address-table dynamic
SW1# show mac address-table dynamic          ! empty (or only the SW2 Vlan1 MAC)
PC1> ping 192.168.30.21                       ! ARP broadcast is flooded by SW1 and SW2
SW1# show mac address-table dynamic          ! PC1 on Gi0/1, PC3 on Gi0/0
SW2# show mac address-table dynamic          ! PC1 on Gi0/0, PC3 on Gi0/1
```

Note that SW1 learns **every** host behind SW2 on its single uplink Gi0/0 — one
port, many MACs. Ping PRN1 from PC2 and confirm SW2 never learns PRN1's MAC
(the frames are filtered at SW1, so they never cross the uplink).

**Task 3 — Aging.**

```text
SW1(config)# mac address-table aging-time 600
SW1# show mac address-table aging-time
```

Stay idle and re-check the table later: dynamic entries disappear once not
refreshed within the aging time.

**Task 4 — Counters and duplex (Packet Tracer or hardware).**

```text
SW1# clear counters GigabitEthernet0/0
SW1# show interfaces GigabitEthernet0/0 | include duplex|CRC|collision|runts
```

In Packet Tracer, on the 2960 inter-switch FastEthernet link set SW1 `speed 100`
and `duplex full`, leave SW2 on auto, generate traffic (`ping -t` / extended
ping repeat 1000 size 1500) and observe late collisions on SW2 and CRC/runts on
SW1. Restore with `speed auto` / `duplex auto` on SW1.

**Task 5 — Port security for PC1 (sticky, max 1, shutdown).**

```text
interface GigabitEthernet0/1
 switchport mode access
 switchport nonegotiate
 switchport port-security
 switchport port-security mac-address sticky
```

Ping from PC1, then `show running-config interface Gi0/1`: a line
`switchport port-security mac-address sticky 0050.7966.6801` appears. Save with
`copy running-config startup-config` so it survives a reload.

**Task 6 — PC2 (max 2, restrict, inactivity aging).**

```text
interface GigabitEthernet0/2
 switchport port-security
 switchport port-security maximum 2
 switchport port-security violation restrict
 switchport port-security aging time 30
 switchport port-security aging type inactivity
```

**Task 7 — PRN1 (configured secure MAC).** Replace the sample MAC with PRN1's
real address:

```text
interface GigabitEthernet0/3
 switchport port-security
 switchport port-security mac-address 0050.7966.6803
```

**Task 8 — Automatic recovery.**

```text
errdisable recovery cause psecure-violation
errdisable recovery interval 120
```

## 9. Verification

| Command | What it proves |
|---|---|
| `show mac address-table dynamic` | Learning per port; several MACs on the uplink Gi0/0 |
| `show mac address-table aging-time` | 600 seconds |
| `show interfaces Gi0/0` | Duplex/speed and zero CRC/collisions on a healthy link |
| `show port-security` | Gi0/1, Gi0/2, Gi0/3 secured; maximums 1, 2, 1; actions Shutdown, Restrict, Shutdown |
| `show port-security interface Gi0/1` | `Port Status: Secure-up`, sticky MAC count 1 |
| `show port-security address` | Address types SecureSticky (Gi0/1), SecureDynamic (Gi0/2), SecureConfigured (Gi0/3) |
| `show errdisable recovery` | `psecure-violation` enabled, interval 120 s |

## 10. Expected Output

Representative output:

```text
SW1# show mac address-table dynamic
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
   1    0050.7966.6801    DYNAMIC     Gi0/1
   1    0050.7966.6804    DYNAMIC     Gi0/0
   1    5254.0003.8a00    DYNAMIC     Gi0/0
Total Mac Addresses for this criterion: 3
```

```text
SW1# show port-security
Secure Port  MaxSecureAddr  CurrentAddr  SecurityViolation  Security Action
                (Count)       (Count)          (Count)
---------------------------------------------------------------------------
      Gi0/1              1            1                  0         Shutdown
      Gi0/2              2            1                  0         Restrict
      Gi0/3              1            1                  0         Shutdown
---------------------------------------------------------------------------
```

```text
SW1# show port-security interface GigabitEthernet0/1
Port Security              : Enabled
Port Status                : Secure-up
Violation Mode             : Shutdown
Aging Time                 : 0 mins
Aging Type                 : Absolute
SecureStatic Address Aging : Disabled
Maximum MAC Addresses      : 1
Total MAC Addresses        : 1
Configured MAC Addresses   : 0
Sticky MAC Addresses       : 1
Last Source Address:Vlan   : 0050.7966.6801:1
Security Violation Count   : 0
```

## 11. Troubleshooting Scenarios

**Fault A — Unauthorised device on a sticky port (violation shutdown)**

- *Break it:* disconnect PC1 and connect ROGUE to SW1 Gi0/1; ping from ROGUE.
- *Symptoms:* `%PORT_SECURITY-2-PSECURE_VIOLATION: Security violation occurred, caused by MAC address 0050.7966.6805 on port GigabitEthernet0/1.` and `%PM-4-ERR_DISABLE: psecure-violation error detected on Gi0/1, putting Gi0/1 in err-disable state`.
- *Diagnose:* `show interfaces status err-disabled`; `show port-security interface Gi0/1` → `Secure-shutdown`, violation count 1.
- *Root cause:* a second MAC appeared on a port limited to one sticky address.
- *Fix:* reconnect PC1; wait for automatic recovery (120 s) or `shutdown` / `no shutdown`. If PC1 was legitimately replaced: `clear port-security sticky interface Gi0/1`.

**Fault B — Restrict mode silently starving a third device**

- *Break it:* on PC2's segment add two more hosts (in an emulator, put a small unmanaged switch or extra VPCS behind Gi0/2).
- *Symptoms:* the third device has no connectivity, but the port stays up; console shows `PSECURE_VIOLATION` messages and the counter rises.
- *Diagnose:* `show port-security interface Gi0/2` → `Total MAC Addresses: 2`, `Security Violation Count` increasing.
- *Root cause:* `maximum 2` reached; `restrict` drops frames from additional MACs.
- *Fix:* remove the extra device or raise the maximum after approval.

**Fault C — Port security rejected on a dynamic port**

- *Break it:* on SW2 `interface Gi0/1` → `switchport mode dynamic auto`, then `switchport port-security`.
- *Symptoms:* `Command rejected: GigabitEthernet0/1 is a dynamic port.`
- *Fix:* `switchport mode access` first, then enable port security.

**Fault D — Duplex mismatch (Packet Tracer / hardware)**

- *Break it:* Task 4 configuration (one side hard-coded full, other auto).
- *Symptoms:* slow pings with loss under load; late collisions on the auto side (negotiated half), CRC/runts on the hard-coded side; CDP logs `%CDP-4-DUPLEX_MISMATCH`.
- *Fix:* both ends `speed auto` / `duplex auto` (or both hard-coded identically).

## 12. Final Solution

SW1 ages MAC entries after 600 s; Gi0/1 accepts one sticky MAC (shutdown on
violation), Gi0/2 up to two dynamic MACs with restrict and 30-minute inactivity
aging, Gi0/3 only the configured printer MAC. Violations err-disable the port
and recover automatically after 120 s. Inter-switch ports are static access
ports with DTP disabled, unused ports are shut. Configs:
[SW1.cfg](configs/final/SW1.cfg) · [SW2.cfg](configs/final/SW2.cfg).

## 13. Lessons Learned

- A switch learns from **source** MACs and forwards by **destination** MAC; one uplink can carry hundreds of learned MACs — never enable port security max 1 on an uplink.
- Sticky addresses live in the running-config: save the config or they are lost at reload.
- `restrict` is a good compromise for helpdesk-friendly ports; `protect` gives no visibility.
- Automatic errdisable recovery reduces tickets but also lets an attacker retry every interval — log and monitor violations.
- Duplex mismatches come from mixing hard-coded and auto ends; match both sides.

> **ملاحظة:** عناوين Sticky تُحفظ في running-config فقط، ويجب تنفيذ `copy running-config startup-config` لكي تبقى بعد إعادة التشغيل.

## 14. Cleanup and Reset

1. **Recover err-disabled ports** left over from the violation tests: `show interfaces status err-disabled`,
   then `shutdown` / `no shutdown` on each listed port.
2. **Remove learned and static state.** `clear port-security sticky` (or `clear port-security all`),
   `clear mac address-table dynamic`, remove any `mac address-table static` entries you added, and
   `clear counters`. If you changed the aging time, restore it with `no mac address-table aging-time`.
3. **Return the ROGUE host to its documented port** (SW2 Gi0/2) if you moved it for Fault A.
4. **Reset to the starting point.** On SW1 and SW2 run `write erase` and `reload` (answer `no` to *Save?*),
   then paste [configs/initial](configs/initial/). Sticky MACs saved with `write memory` are erased with
   the startup-config.
5. **Emulator project.** GNS3: delete or rebuild the project
   (`python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`,
   or *Delete* in `python3 tools/gns3_launcher.py`). CML: stop, wipe and delete the lab. Packet Tracer:
   close without saving.
