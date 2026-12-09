# Lab 03-02 — Access-Port Standards, Storm Control and MAC Address Table Management

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-03-02-interface-tuning-storm-control` |
| Track / Module | CCNA — [03 Ethernet and Switching](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 105 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (5 nodes: fits CML-Free) |
| Requirements | 2 x Cisco IOSvL2 15.2 (CML licence or own image; CML-Free uses IOL-L2) or free Packet Tracer; free VPCS and Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.4, 1.13, 2.1 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Turn a "default" switch port into an operational standard: description, 30-second load interval, link-status logging policy, PortFast and BPDU guard, and a documented speed/duplex policy.
- Configure and verify broadcast and multicast storm control with rising/falling thresholds and a non-disruptive action.
- Manage the MAC address table deliberately: per-VLAN aging, a static entry that pins a server to its port, a drop (black-hole) entry for a banned MAC, and change notifications with history.
- Establish an interface-counter baseline and read rates and errors correctly.
- Diagnose problems that only exist because someone *managed* the MAC table: a static entry on the wrong port and a drop entry for a legitimate host.

## 2. Scenario

Lab 03-01 taught how a switch learns MAC addresses. Operations now wants every switch to
follow the same access-port standard before the next audit, and two recent incidents must not
recur:

1. A looping desk hub flooded broadcasts for ten minutes before anyone noticed — storm control
   must at least raise an alarm.
2. A decommissioned laptop with a known MAC keeps reappearing on the network — it must be
   dropped wherever it shows up.

In addition the file server (SRV1) must always be reached through its own port: the server team
asked that its MAC never be learned anywhere else.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| SW1 | Access switch (desks) | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| SW2 | Server switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2 | Desk PCs | VPCS | PC-PT | 2 |
| SRV1 | File server | Linux container (Alpine/Debian) | Server-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 (2 instances) — licensed Cisco image, included with CML; CML-Free substitutes IOL-L2. Free alternative: Packet Tracer 8.x.
- VPCS and a Linux container — free.
- 5 nodes — fits CML-Free.

> **Emulator limits — read before you start.** Storm control is a hardware (ASIC) feature on
> Catalyst switches. Virtual images may accept the commands but not enforce them, or reject them;
> Packet Tracer's 2960 support for `storm-control` also varies by release. Configure and verify the
> **configuration** in the emulator, and treat suppression results in section 10 as representative of
> a physical switch. Speed/duplex commands on IOSvL2 virtual NICs are cosmetic; use Packet Tracer
> FastEthernet ports or real hardware for duplex experiments (see Lab 03-01).

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.40.11"] -- "Gi0/1 access 40<br/>storm-control" --- SW1["SW1<br/>Vlan40 192.168.40.2"]
    PC2["PC2<br/>192.168.40.12"] -- "Gi0/2 access 40<br/>storm-control" --- SW1
    SW1 == "Gi0/0 — 802.1Q trunk, VLAN 40 — Gi0/0" === SW2["SW2<br/>Vlan40 192.168.40.3"]
    SW2 -- "Gi0/1 access 40<br/>static MAC" --- SRV1["SRV1<br/>192.168.40.10<br/>52:54:00:00:40:10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | MAC address | Description |
|---|---|---|---|---|
| SW1 | Vlan40 | 192.168.40.2/24 | (burned-in) | Management |
| SW2 | Vlan40 | 192.168.40.3/24 | (burned-in) | Management |
| SRV1 | eth0 | 192.168.40.10/24 | 52:54:00:00:40:10 (set manually) | File server |
| PC1 | eth0 | 192.168.40.11/24 | VPCS default | Desk |
| PC2 | eth0 | 192.168.40.12/24 | VPCS default | Desk |
| (banned laptop) | — | — | 00:00:0b:ad:00:01 | Must be dropped |

No default gateway is needed: everything is in one subnet.

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 40 | STAFF | 192.168.40.0/24 | SW1 Gi0/1–2, SW2 Gi0/1, trunk Gi0/0 | Per-VLAN aging 600 s |
| 666 | BLACKHOLE | — | all unused ports | Shut down |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Start from factory-default switches. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Hosts and baseline.**

```bash
# SRV1 (Linux): fixed MAC so the static entry in the configs matches
sudo ip link set dev eth0 down
sudo ip link set dev eth0 address 52:54:00:00:40:10
sudo ip link set dev eth0 up
sudo ip address add 192.168.40.10/24 dev eth0
```

VPCS: `ip 192.168.40.11/24` (PC1) and `ip 192.168.40.12/24` (PC2). Configure VLANs 40 and 666,
the trunk and the Vlan40 SVIs (see the final configs), then prove PC1 ↔ SRV1 connectivity.

**Task 2 — Access-port standard.** Apply one profile to every desk port:

```text
interface range GigabitEthernet0/1 - 2
 description DESK - standard access port
 switchport mode access
 switchport access vlan 40
 switchport nonegotiate
 load-interval 30
 no logging event link-status
 spanning-tree portfast
 spanning-tree bpduguard enable
```

| Setting | Why |
|---|---|
| `description` | Shown in `show interfaces status`/`description`; the first thing an engineer reads |
| `load-interval 30` | Rates in `show interfaces` are averaged over 30 s instead of 5 min, so spikes are visible |
| `no logging event link-status` | Desk ports go up/down all day (laptops, sleep); keep uplink logs, silence desk noise |
| PortFast + BPDU guard | Hosts forward immediately; a switch plugged into a desk port is shut down |

On Catalyst platforms you can name the range once with
`define interface-range DESK GigabitEthernet0/1 - 2` and then use `interface range macro DESK`;
if your image rejects the macro, keep using `interface range`.

**Speed/duplex policy.** Keep `speed auto` / `duplex auto` on both ends of every link (the IEEE
default). Hard-code only when a device cannot negotiate — and then on **both** ends; a hard-coded
side disables auto-negotiation and the other side falls back to half duplex (Lab 03-01).

**Task 3 — Storm control on desk and server ports.**

```text
interface range GigabitEthernet0/1 - 2
 storm-control broadcast level 1.00 0.50
 storm-control multicast level 5.00 2.50
 storm-control action trap
```

The first value is the rising threshold (percent of link bandwidth), the second the falling
threshold. When broadcast traffic exceeds 1 % in a one-second interval the switch drops the excess
until traffic falls below 0.5 %; `action trap` additionally sends an SNMP trap and a syslog message,
while `action shutdown` would err-disable the port (Lab 03-03). Unicast storm control is rarely used
because legitimate bulk transfers are unicast.

**Task 4 — MAC table management.**

```text
mac address-table aging-time 600 vlan 40
mac address-table static 5254.0000.4010 vlan 40 interface GigabitEthernet0/1   ! SW2 only
mac address-table static 0000.0bad.0001 vlan 40 drop
mac address-table notification change
mac address-table notification change history-size 100
mac address-table notification change interval 5
```

- Per-VLAN aging lets you keep printers/servers longer without changing the global timer.
- The static entry never ages out and prevents SRV1's MAC from being learned on any other port of SW2.
- A **drop** entry discards frames whose source *or* destination is that MAC in VLAN 40.
- Change notifications record every learn/remove event; read them with
  `show mac address-table notification change`. Add `snmp-server enable traps mac-notification change`
  and per-interface `snmp trap mac-notification change added` to send them to an NMS.

**Task 5 — Counter baseline.**

```text
clear counters
show interfaces GigabitEthernet0/0 | include rate|errors|drops|broadcasts
show interfaces counters errors
show mac address-table count
```

Run a sustained ping from PC1 to SRV1 and compare the 30-second input/output rates. Record the
baseline (normally all error counters 0) in your documentation.

**Task 6 — Generate a broadcast burst (physical switch or capable emulator).** From SRV1:

```bash
sudo ping -b -i 0.01 -c 2000 192.168.40.255     # broadcast ICMP burst
```

Watch `show storm-control broadcast` on SW1 and the log for storm messages. Linux may ignore
broadcast echo requests; that is fine — the goal is the broadcast *rate* on the wire.

## 9. Verification

| Command | What it proves |
|---|---|
| `show interfaces status` | Descriptions, VLAN 40 on desk ports, unused ports disabled |
| `show running-config interface Gi0/1` | The complete desk-port standard |
| `show storm-control` (or `show storm-control broadcast`) | Thresholds 1.00 % / 0.50 %, current level, state *Forwarding* |
| `show mac address-table aging-time` | 600 s for VLAN 40 |
| `show mac address-table static` | SRV1 pinned to SW2 Gi0/1; drop entry for 0000.0bad.0001 |
| `show mac address-table notification change` | History of added/removed MACs with timestamps |
| `show mac address-table count` | Dynamic/static entry counts per VLAN |
| `show interfaces counters errors` | Error baseline |
| PC1 `ping 192.168.40.10` | Static entry correct, server reachable |

## 10. Expected Output

Representative output (platform formats differ slightly):

```text
SW1# show storm-control
Interface  Filter State   Upper        Lower        Current
---------  -------------  -----------  -----------  ----------
Gi0/1      Forwarding         1.00%        0.50%         0.00%
Gi0/2      Forwarding         1.00%        0.50%         0.00%
```

```text
SW2# show mac address-table static vlan 40
          Mac Address Table
-------------------------------------------

Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  40    0000.0bad.0001    STATIC      Drop
  40    5254.0000.4010    STATIC      Gi0/1
Total Mac Addresses for this criterion: 2
```

```text
SW1# show mac address-table notification change
MAC Notification Feature is Enabled on the switch
Interval between Notification Traps : 5 secs
Number of MAC Addresses Added : 4
Number of MAC Addresses Removed : 1
Number of Notifications sent to NMS : 0
Maximum Number of entries configured in History Table : 100
Current History Table Length : 3
MAC Notification Traps are Disabled
History Table contents
----------------------
History Index 1, Entry Timestamp 418231, Despatch Timestamp 418231
MAC Changed Message :
Operation: Added  Vlan: 40    MAC Addr: 0050.7966.6801 Module: 0    Port: 1
```

During a broadcast storm on a physical switch with `action trap`, a message similar to
`%STORM_CONTROL-3-FILTERED: A packet storm was detected on Gi0/1. A packet filter action has been applied on the interface.`
is logged and *Filter State* changes to *Blocking*.

## 11. Troubleshooting Scenarios

**Fault A — Static MAC on the wrong port**

- *Break it:* on SW2 `no mac address-table static 5254.0000.4010 vlan 40 interface GigabitEthernet0/1`,
  then `mac address-table static 5254.0000.4010 vlan 40 interface GigabitEthernet0/2`.
- *Symptoms:* PC1's ARP for 192.168.40.10 is answered (broadcasts still reach SRV1), but every unicast
  frame to SRV1 is sent out the unused, shut-down Gi0/2 — pings fail after ARP succeeds.
- *Diagnose:* `show mac address-table address 5254.0000.4010` — STATIC on Gi0/2; SRV1's frames arriving
  on Gi0/1 are not learned because a static entry exists.
- *Root cause:* static entries override learning; a wrong port silently black-holes the host.
- *Fix:* move the static entry back to Gi0/1. Document every static entry with the server team.

**Fault B — Drop entry for a legitimate MAC**

- *Break it:* on SW1 `mac address-table static <PC2-MAC> vlan 40 drop` (take PC2's MAC from `show`
  in VPCS).
- *Symptoms:* PC2 is completely isolated, link up, no errors; `show interfaces Gi0/2` input counters still
  increase.
- *Diagnose:* `show mac address-table address <PC2-MAC>` shows *Drop*; `show mac address-table static`.
- *Fix:* `no mac address-table static <PC2-MAC> vlan 40 drop`.

**Fault C — Aging time too short**

- *Break it:* `mac address-table aging-time 10 vlan 40` on both switches.
- *Symptoms:* during quiet periods, unicast traffic to PC2 is flooded to PC1 and across the uplink
  (unknown unicast flooding); visible in a capture on PC1's link and as higher output rates on
  every port.
- *Diagnose:* `show mac address-table aging-time`; `show mac address-table notification change` shows
  constant add/remove cycles.
- *Root cause:* entries expire faster than hosts talk. (A related real-world cause is an aging time
  shorter than the ARP timeout of the router — 4 hours on IOS — which causes asymmetric flooding.)
- *Fix:* `no mac address-table aging-time 10 vlan 40` and re-apply 600.

**Fault D — Storm control threshold too low (physical switch)**

- *Break it:* `storm-control broadcast level 0.01` with `storm-control action shutdown` on a desk port.
- *Symptoms:* the port err-disables during normal ARP/DHCP bursts after a reboot of the PC.
- *Diagnose:* `show interfaces status err-disabled` (cause *storm-control*), `show storm-control`.
- *Fix:* set a realistic threshold (start with 1–5 % on access ports after measuring the baseline)
  and prefer `action trap` until the baseline is known.

## 12. Final Solution

Desk ports on SW1 share one standard (description, load-interval 30, no link-status logging,
PortFast, BPDU guard, broadcast 1 %/0.5 % and multicast 5 %/2.5 % storm control with `trap`). SW2
pins SRV1's MAC to Gi0/1, both switches drop the banned MAC, use 600-second aging in VLAN 40 and
keep a 100-entry MAC change history. Configs: [SW1](configs/final/SW1.cfg) · [SW2](configs/final/SW2.cfg).

## 13. Lessons Learned

- Operational standards (descriptions, load interval, logging policy) cost nothing and make every later troubleshooting session faster.
- Storm control limits damage but does not fix the cause; with `trap` it is also an early-warning system. Measure a baseline before choosing thresholds.
- Static and drop MAC entries are powerful and invisible to users: they override learning, never age out, and must be documented.
- MAC change notifications give you a timeline of who appeared where — invaluable for the investigations in Lab 03-03.
- Keep auto-negotiation on both ends unless a device forces otherwise.

### References

- Cisco — Catalyst 2960-X Configuring Port-Based Traffic Control (storm control): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/security/configuration_guide/b_1527e_security_2960x_cg.html>
- Cisco — Catalyst 2960-X Layer 2 configuration guide (MAC address table): <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/layer2/configuration_guide/b_1527e_layer2_2960x_cg.html>

## 14. Cleanup and Reset

1. **Remove the lab objects** if you keep the switches: `no mac address-table static 5254.0000.4010 vlan 40 interface GigabitEthernet0/1`,
   `no mac address-table static 0000.0bad.0001 vlan 40 drop`, `no mac address-table notification change`,
   `no mac address-table aging-time 600 vlan 40`, and on the desk ports `no storm-control broadcast level`,
   `no storm-control multicast level`, `no storm-control action trap`. Recover any port err-disabled in
   Fault D with `shutdown` / `no shutdown`.
2. **Or reset completely:** `write erase`, `delete flash:vlan.dat`, `reload` (answer `no` to *Save?*) on SW1 and SW2.
3. **Reset the hosts.** VPCS: `clear ip` and restart; SRV1: restart the container (the manual MAC and
   address are not persistent) or `sudo ip address flush dev eth0`.
4. **Emulator project.** GNS3: delete the project (GUI or *Delete* in `python3 tools/gns3_launcher.py`) or
   rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop,
   wipe and delete the lab. Packet Tracer: close without saving.
