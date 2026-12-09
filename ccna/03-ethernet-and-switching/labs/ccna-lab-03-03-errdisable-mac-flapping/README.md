# Lab 03-03 — Err-Disabled Ports, Violation Handling and MAC Flapping Investigation

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-03-03-errdisable-mac-flapping` |
| Track / Module | CCNA — [03 Ethernet and Switching](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (5 licensed nodes + 1 unmanaged switch: fits CML-Free) |
| Requirements | 2 x Cisco IOSvL2 15.2 (CML licence or own image; CML-Free uses IOL-L2) or free Packet Tracer; free VPCS, Linux and unmanaged-switch nodes — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.13, 2.5, 5.7 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Investigate err-disabled ports systematically: identify the *cause* of each one (`show interfaces status err-disabled`, `show errdisable detect`, logs) before recovering it.
- Handle a port-security violation correctly: tell a legitimate device change from an intrusion, clear stale sticky addresses and recover the port.
- Recognise a loop created by a user's hub cabled twice into the same switch, and explain how PortFast + BPDU guard turned a potential broadcast storm into two err-disabled ports.
- Investigate MAC flapping (`%SW_MATM-4-MACFLAP_NOTIF`), trace the MAC to its ports, and distinguish a Layer 2 loop from a duplicate MAC (cloned VM).
- Design an err-disable recovery policy per cause (automatic for some, manual for others) and justify it.

## 2. Scenario

Monday morning, three tickets arrive within an hour from the same floor:

| Ticket | Report |
|---|---|
| T1 | "Desk 101 (PC1) has a link light but no network after my PC was replaced on Friday." |
| T2 | "Desk 102 (LNX1) lost the network when a colleague tidied the cables under the desk." |
| T3 | "On the lab bench a VM (LNX2) cloned from LNX1's image works intermittently, and so does LNX1." |

Change records show only "desk hardware refresh" on Friday. You have console access to SW1
and SW2. Restore service, find the root cause of each ticket, and propose a recovery policy so
that the service desk can handle the next occurrence without escalating to you.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| SW1 | Floor access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| SW2 | Lab-bench access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| HUB1 | User's desk hub | GNS3 *Ethernet switch* / EVE-NG or CML unmanaged switch | Hub-PT | 1 |
| PC1 | Replaced desk PC | VPCS | PC-PT | 1 |
| LNX1, LNX2 | Host behind the hub, cloned VM | Linux container (Alpine/Debian) | PC-PT | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 (2) — licensed Cisco image, included with CML; CML-Free substitutes IOL-L2. Free alternative: Packet Tracer 8.x.
- VPCS, Linux containers and the unmanaged switch — free. CML's unmanaged switch does not count against the node licence, so the lab fits CML-Free (5 licensed nodes).

> **Emulator notes.** Software bridges differ in how they handle BPDUs (destination
> `01:80:c2:00:00:00`): if your unmanaged switch filters them, BPDU guard will not trigger and the
> double cable becomes a real loop — you will see MAC flapping and high CPU instead. Either outcome
> is a valid observation; write down which one your platform produced. Storm control `action
> shutdown` is configured on Gi0/2 but is unlikely to trigger on virtual hardware.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 (new PC)<br/>192.168.50.11"] -- "Gi0/1 sticky max 1" --- SW1["SW1<br/>Vlan50 192.168.50.2"]
    SW1 -- "Gi0/2 max 3 restrict" --- HUB1["HUB1<br/>desk hub"]
    SW1 -. "Gi0/3 — second cable (loop)" .- HUB1
    HUB1 -- "e2" --- LNX1["LNX1<br/>192.168.50.21<br/>MAC 52:54:00:00:50:21"]
    SW1 == "Gi0/0 — trunk VLAN 50 — Gi0/0" === SW2["SW2<br/>Vlan50 192.168.50.3"]
    SW2 -- "Gi0/1" --- LNX2["LNX2 (clone)<br/>192.168.50.22<br/>MAC = LNX1's"]
```

The dotted cable exists in the incident state and is removed in the final state.

## 5. IP Addressing Table

| Device | Interface | IPv4 address | MAC address | Description |
|---|---|---|---|---|
| SW1 | Vlan50 | 192.168.50.2/24 | burned-in | Management |
| SW2 | Vlan50 | 192.168.50.3/24 | burned-in | Management |
| PC1 | eth0 | 192.168.50.11/24 | VPCS default (new PC) | Desk 101 |
| LNX1 | eth0 | 192.168.50.21/24 | 52:54:00:00:50:21 | Desk 102, behind HUB1 |
| LNX2 | eth0 | 192.168.50.22/24 | 52:54:00:00:50:21 in the incident (clone), 52:54:00:00:50:22 after the fix | Lab-bench VM |
| (old PC, removed) | — | — | 00:50:79:66:68:99 | Still stored as sticky MAC on SW1 Gi0/1 |

### Incident host settings

```bash
# LNX1 and LNX2 (both get the SAME MAC to reproduce the cloned VM)
sudo ip link set dev eth0 down
sudo ip link set dev eth0 address 52:54:00:00:50:21
sudo ip link set dev eth0 up
sudo ip address add 192.168.50.21/24 dev eth0     # LNX1
sudo ip address add 192.168.50.22/24 dev eth0     # LNX2
```

VPCS PC1: `ip 192.168.50.11/24`.

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 50 | OFFICE | 192.168.50.0/24 | SW1 Gi0/1–2 (Gi0/3 in the incident), SW2 Gi0/1, trunk Gi0/0 | |
| 666 | BLACKHOLE | — | unused ports, SW1 Gi0/3 after the fix | Shut down |

## 7. Configuration Files

| Device | Initial (incident state) | Final solution |
|---|---|---|
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Build with `--configs initial` and set the incident host settings above. Do not read the
configs first — start from the tickets.

## 8. Implementation Steps

**Task 1 — Inventory every err-disabled port before touching anything.**

```text
SW1# show interfaces status err-disabled
SW1# show errdisable detect
SW1# show errdisable recovery
SW1# show logging | include ERR|PSECURE|BPDU|STORM|MACFLAP
```

Write a table: port, cause, first log timestamp. Recovering a port without knowing its cause
removes the evidence and usually lets the fault come back.

**Task 2 — T1: port-security violation on Gi0/1.**

```text
SW1# show port-security interface GigabitEthernet0/1
SW1# show port-security address
SW1# show running-config interface GigabitEthernet0/1
```

The secure (sticky) address is 0050.7966.6899 — the *old* PC. The new PC's MAC caused a
violation in `shutdown` mode. Confirm with the change record that the device swap is legitimate,
then:

```text
SW1(config)# interface GigabitEthernet0/1
SW1(config-if)#  no switchport port-security mac-address sticky 0050.7966.6899
SW1(config-if)#  shutdown
SW1(config-if)#  no shutdown
SW1# clear port-security sticky interface GigabitEthernet0/1     ! alternative to the no-command
```

The new PC is learned as the sticky address; save the configuration so it survives a reload.
If the MAC had been unknown, the correct action is to leave the port down and escalate.

**Task 3 — T2: BPDU guard on Gi0/2 and Gi0/3.**

```text
SW1# show interfaces status err-disabled
SW1# show cdp neighbors
SW1# show mac address-table interface GigabitEthernet0/2
```

Both ports show cause *bpduguard*. Each port sent its BPDUs into the hub and received the other
port's BPDUs back: the switch saw itself through a desk port. Physically remove the second
cable (in GNS3/EVE-NG/CML delete the SW1 Gi0/3 – HUB1 link), park Gi0/3 in VLAN 666 and shut it,
then recover Gi0/2 (`shutdown` / `no shutdown`). Without PortFast + BPDU guard the ports would
have gone through listening/learning and STP would have blocked one of them — and with STP
disabled, a hub cabled twice is a broadcast storm.

**Task 4 — T3: MAC flapping.**

```text
SW2# show logging | include MACFLAP
SW2# show mac address-table address 5254.0000.5021
SW1# show mac address-table address 5254.0000.5021
SW1# show port-security address
```

SW2 learns the same MAC alternately on Gi0/0 (from LNX1 via SW1) and Gi0/1 (LNX2) and logs
`%SW_MATM-4-MACFLAP_NOTIF`. Decide loop or duplicate:

| Evidence | Loop | Duplicate MAC |
|---|---|---|
| Number of flapping MACs | Many (every host behind the loop) | One (or a few) |
| Broadcast rate / CPU | Very high | Normal |
| `show spanning-tree` changes / BPDU guard events | Often | None |
| Same MAC on two *edge* ports on different switches | No | Yes |

Here one MAC flaps and it appears on two edge ports: a cloned VM. Fix it on the host
(`ip link set dev eth0 address 52:54:00:00:50:22` on LNX2; on a hypervisor, regenerate the VM's
MAC), then clear the tables with `clear mac address-table dynamic address 5254.0000.5021`.
Note that on SW1 the MAC is a port-security *secure* address on Gi0/2; secure entries are not moved
by learning, so SW1 may show no flap at all — the evidence is on SW2.

**Task 5 — Recovery policy.** Configure on both switches:

```text
errdisable recovery cause psecure-violation
errdisable recovery cause storm-control
errdisable recovery interval 300
mac address-table notification mac-move
```

| Cause | Auto-recover? | Reason |
|---|---|---|
| psecure-violation | Yes, 300 s | An unknown device is shut again on its first frame; recovery is safe and the log keeps the evidence |
| storm-control | Yes, 300 s | Storms are often transient (a burst); if the source persists, the port goes down again |
| bpduguard | **No** | A BPDU on an edge port means a switch or loop on a desk — a human must remove it |
| link-flap, others | Case by case | Faulty cable or NIC — needs hardware attention |

`show errdisable recovery` shows the timer remaining for each port being recovered.

## 9. Verification

| Command | What it proves |
|---|---|
| `show interfaces status err-disabled` | No err-disabled ports remain |
| `show port-security interface Gi0/1` | Secure-up, 1 sticky address = PC1's new MAC, violation count reset after the recovery |
| `show port-security` | Summary of secure ports and violation counters |
| `show errdisable recovery` | psecure-violation and storm-control *Enabled*, bpduguard *Disabled*, interval 300 |
| `show interfaces Gi0/3 status` | Disabled, VLAN 666 |
| `show mac address-table address 5254.0000.5021` (SW2) | One stable entry on Gi0/0 |
| `show logging \| include MACFLAP` | No new flap messages after the MAC change |
| PC1, LNX1, LNX2 pinging each other and 192.168.50.2/.3 | Full service restored |

## 10. Expected Output

Representative incident-state output:

```text
SW1# show interfaces status err-disabled

Port      Name               Status       Reason               Err-disabled Vlans
Gi0/1     DESK-101 PC1 - por err-disabled psecure-violation
Gi0/2     DESK-102 desk hub  err-disabled bpduguard
Gi0/3     DESK-103           err-disabled bpduguard
```

```text
SW1# show logging | include PSECURE|BPDUGUARD
%PM-4-ERR_DISABLE: psecure-violation error detected on Gi0/1, putting Gi0/1 in err-disable state
%PORT_SECURITY-2-PSECURE_VIOLATION: Security violation occurred, caused by MAC address 0050.7966.6801 on port GigabitEthernet0/1.
%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi0/3 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi0/3, putting Gi0/3 in err-disable state
```

```text
SW2# show logging | include MACFLAP
%SW_MATM-4-MACFLAP_NOTIF: Host 5254.0000.5021 in vlan 50 is flapping between port Gi0/0 and port Gi0/1
```

```text
SW1# show errdisable recovery
ErrDisable Reason            Timer Status
-----------------            --------------
bpduguard                    Disabled
psecure-violation            Enabled
storm-control                Enabled
...
Timer interval: 300 seconds

Interfaces that will be enabled at the next timeout:
```

## 11. Troubleshooting Scenarios

The three tickets above are the main scenarios. Two follow-up faults test the policy:

**Fault A — Recovering without fixing the cause**

- *Break it:* in the incident state, configure `errdisable recovery cause bpduguard` with
  `errdisable recovery interval 30` and leave the second hub cable connected.
- *Symptoms:* Gi0/2 and Gi0/3 cycle every 30 seconds between err-disabled and up; LNX1 has
  intermittent connectivity; the log fills with BLOCK_BPDUGUARD messages.
- *Diagnose:* `show errdisable recovery` (ports listed under *will be enabled at the next timeout*),
  `show logging`.
- *Root cause:* automatic recovery for a cause that requires physical action.
- *Fix:* `no errdisable recovery cause bpduguard`, remove the cable, recover the port manually.

**Fault B — Port security maximum too low for the hub**

- *Break it:* on SW1 Gi0/2 `switchport port-security maximum 1` and connect a second Linux host to HUB1.
- *Symptoms:* in `restrict` mode the port stays up, but the second host gets no traffic through; the
  violation counter increases and `%PORT_SECURITY-2-PSECURE_VIOLATION` is logged (rate-limited).
- *Diagnose:* `show port-security interface Gi0/2` — *Security Violation Count* increasing, *Port Status:
  Secure-up*.
- *Root cause:* `restrict` drops unknown MACs without shutting the port — quieter than `shutdown`, so
  it is easy to miss.
- *Fix:* raise the maximum to the number of devices the desk is allowed (or remove the hub, the better
  answer).

## 12. Final Solution

SW1 Gi0/1 holds the new PC's sticky MAC; Gi0/3 is in VLAN 666 and shut, the second hub cable is
removed and Gi0/2 is recovered; LNX2 has a unique MAC. Both switches auto-recover port-security and
storm-control err-disables after 300 seconds, never BPDU guard, and log MAC moves. Configs:
[SW1](configs/final/SW1.cfg) · [SW2](configs/final/SW2.cfg) (the sticky MAC line is added
automatically when PC1 is learned).

## 13. Lessons Learned

- *Err-disabled* is a symptom with a dozen causes; always read the reason and the log before recovering.
- Sticky MACs are configuration: a hardware refresh must include clearing them, or every replaced PC becomes a ticket.
- PortFast + BPDU guard converts a desk loop into a contained, clearly logged event; do not auto-recover it.
- MAC flapping of one MAC between two edge ports means a duplicate MAC (cloned VMs, misbehaving NIC teaming); flapping of many MACs means a loop.
- A recovery policy per cause lets the service desk handle routine events while keeping engineers in the loop for dangerous ones.

### References

- Cisco — Errdisable port state recovery on Cisco IOS platforms: <https://www.cisco.com/c/en/us/support/docs/lan-switching/spanning-tree-protocol/69980-errdisable-recovery.html>
- Cisco — Catalyst 2960-X Security configuration guide (port security): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/security/configuration_guide/b_1527e_security_2960x_cg.html>

## 14. Cleanup and Reset

1. **Restore host MACs.** Restart the Linux containers (manual MAC changes are not persistent) or set
   distinct MACs again; VPCS: `clear ip`.
2. **Clear switch state:** `clear port-security sticky`, `clear mac address-table dynamic`, `clear logging`,
   and recover any port still err-disabled with `shutdown` / `no shutdown`.
3. **Return to the incident state** to repeat the lab: on SW1 and SW2 `write erase`, `delete flash:vlan.dat`,
   `reload` (answer `no` to *Save?*), paste [configs/initial](configs/initial/), re-create the SW1 Gi0/3 – HUB1
   link if you deleted it, and apply the incident host settings.
4. **Or rebuild in one step** in GNS3:
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --start --push-configs --configs initial`,
   or *Delete* the project in `python3 tools/gns3_launcher.py`. CML: stop, wipe and delete the lab.
   Packet Tracer: close without saving.
