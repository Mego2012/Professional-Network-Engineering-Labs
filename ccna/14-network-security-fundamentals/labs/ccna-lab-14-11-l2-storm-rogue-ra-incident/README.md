# Lab 14-11 — Layer 2 Incident: Broadcast Storm, Err-Disable Flapping and Rogue IPv6 Routers

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-11-l2-storm-rogue-ra-incident` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 3 Advanced — multi-fault incident across storm control, BPDU protection and RA guard |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML; physical Catalyst for real storm enforcement |
| Requirements | Cisco IOSvL2 15.2 ×2 and IOSv 15.9 (CML reference images; CML-Free uses IOL-L2/IOL-XE), a hub/unmanaged switch node, 3 Ubuntu containers with `thc-ipv6` (free); 7 nodes — reduced variant in section 3 |
| Exam mapping | CCNA 200-301 v2.0 — 4.7.c, 4.7.d |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Work a Layer 2 incident in the right order: preserve evidence, contain the storm, restore service, then fix the
  configuration that let it happen.
- Find storm-control faults in **units** (percent vs pps), **thresholds** and **actions**, and design the right action for
  access ports versus uplinks, including err-disable recovery timers.
- Find RA guard faults in **device roles**, **attachment level** (VLAN vs interface), **router-policy checks** and a
  forgotten **trusted** policy, using host state and switch counters.
- Finish with a written access-port standard and prove it with a retest of every symptom.

## 2. Scenario

Monday 09:10, second floor. The helpdesk reports three things at once:

| Ticket | Report |
|---|---|
| INC-1 | "Everything on the floor freezes for about 30 seconds, comes back, freezes again." Started when the meeting room was set up. |
| INC-2 | "IPv6-only test app unreachable from my desk (PC11), IPv4 is fine." |
| INC-3 | "My laptop (PC10) has an IPv6 address in a prefix I have never seen, and the internal IPv6 app times out." |

The floor was configured last week by a contractor who "added storm control and RA guard everywhere". The initial
configs in [configs/initial](configs/initial/) are what the contractor left. Six faults are hidden in them.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router-on-a-stick, IPv6 RA source fe80::1 | Cisco IOSv 15.9 | 1 |
| SW1 | Access switch with router uplink (STP root) | Cisco IOSvL2 15.2 | 1 |
| SW2 | Access switch with desks and meeting room | Cisco IOSvL2 15.2 | 1 |
| HUB1 | Meeting-room hub, both cables plugged into SW2 | GNS3 Ethernet hub / CML unmanaged switch (must forward BPDUs) | 1 |
| PC10, PC11 | Desk hosts | Ubuntu 22.04/24.04 container | 2 |
| ROGUE | Hot-desk laptop sending RAs | Ubuntu 22.04/24.04 container with `thc-ipv6` | 1 |

**Requirements and licensing:** IOSv and IOSvL2 are Cisco reference platform images (CML; GNS3/EVE-NG need a legally
obtained copy); CML-Free substitutes IOL-XE/IOL-L2. Ubuntu, `thc-ipv6` and the GNS3 hub are free. The lab has
**7 nodes**, above the CML-Free limit: use GNS3, EVE-NG Community or CML Personal, or drop PC11 and HUB1 and create
the loop with a cable between SW2 Gi0/3 and Gi1/0 if your platform allows a node to link to itself.

> **Emulator limits.** A Layer 2 loop in an emulator is real: the virtual switches forward frames in software and
> the host CPU can reach 100 %. Keep the second HUB1 cable disconnected until Task 2 and disconnect it immediately if
> the emulator becomes unresponsive. Storm control is configured and displayed by IOSvL2 but is not enforced in
> hardware; the *Blocking* and err-disable results in section 10 are representative of a physical Catalyst.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Gi0/0.10 10.1.10.1<br/>2001:db8:1:10::1, fe80::1"] == "Gi0/0 — Gi0/0 trunk 10,99" === SW1{{"SW1<br/>Vlan99 10.1.99.2<br/>STP root"}}
    SW1 == "Gi0/1 — Gi0/1 trunk 10,99" === SW2{{"SW2<br/>Vlan99 10.1.99.3"}}
    SW1 -- "Gi0/2" --- PC11["PC11<br/>10.1.10.11"]
    SW2 -- "Gi0/2" --- PC10["PC10<br/>10.1.10.10"]
    SW2 -- "Gi0/3" --- HUB1(["HUB1<br/>meeting room"])
    SW2 -- "Gi1/0" --- HUB1
    SW2 -- "Gi1/1" --- ROGUE["ROGUE<br/>10.1.10.66<br/>RAs 2001:db8:bad:1::/64"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.1.10.1/24 | 2001:db8:1:10::1/64, fe80::1 | VLAN 10 gateway, RA every 30 s |
| R1 | Gi0/0.99 | 10.1.99.1/24 | — | Management gateway |
| SW1 | Vlan99 | 10.1.99.2/24 | — | Management |
| SW2 | Vlan99 | 10.1.99.3/24 | — | Management |
| PC10 | eth0 | 10.1.10.10/24 | SLAAC 2001:db8:1:10::/64 | Desk host on SW2 |
| PC11 | eth0 | 10.1.10.11/24 | SLAAC 2001:db8:1:10::/64 | Desk host on SW1 |
| ROGUE | eth0 | 10.1.10.66/24 | advertises 2001:db8:bad:1::/64 | Rogue router |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | STAFF | 10.1.10.0/24, 2001:db8:1:10::/64 | 10.1.10.1, fe80::1 | SW1 Gi0/2; SW2 Gi0/2–0/3, Gi1/0–1/1; trunks |
| 99 | MGMT | 10.1.99.0/24 | 10.1.99.1 | Trunks, SVIs |
| 666 | BLACKHOLE | — | — | Unused ports |
| 999 | NATIVE-UNUSED | — | — | Native VLAN of trunks |

## 7. Configuration Files

| Device | Start here (faulty) | Final solution |
|---|---|---|
| R1 | — (no fault) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Do not read the final configs before Task 7. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the incident.** Load `configs/final/R1.cfg` on R1 and the **initial** configs on SW1 and SW2. Connect
HUB1 to SW2 Gi0/3 only. Configure the hosts (`sudo ip addr add 10.1.10.1x/24 dev eth0`, default route via 10.1.10.1,
`sudo sysctl -w net.ipv6.conf.eth0.accept_ra=1`) and start `sudo atk6-fake_router6 eth0 2001:db8:bad:1::/64` on ROGUE.
Take a "before" snapshot of the symptoms of INC-2 and INC-3 on PC10 and PC11: `ip -6 addr show dev eth0 scope global`
and `ip -6 route show default`.

**Task 2 — Trigger INC-1 and preserve evidence first.** Connect the second HUB1 cable to SW2 Gi1/0. Within the first
minute, before changing anything, collect on both switches and save to a file:

```text
show logging | include STORM|ERR_DISABLE|MACFLAP|UPDOWN
show interfaces status err-disabled
show storm-control broadcast
show interfaces counters | include Port|Gi0/1|Gi0/3|Gi1/0
show spanning-tree interface GigabitEthernet0/3 detail
show mac address-table address <PC10-MAC>
```

Record: which ports report MAC flapping (`%SW_MATM-4-MACFLAP_NOTIF`), which port err-disables and how often it
recovers (timestamps), and whether storm control on SW2's desk ports ever changes state.

**Task 3 — Contain.** Disconnect the second HUB1 cable (or `shutdown` SW2 Gi1/0). Write down the time; confirm that the
floor recovers within one recovery interval. Containment comes before root-cause work — but a shutdown port is not a
fix: the next person who plugs the cable in recreates the incident.

**Task 4 — Find the storm-control and loop faults (INC-1).** Using your evidence, answer for each item and correct it:

| Question | Where to look |
|---|---|
| Why did STP not block the loop through HUB1? | `show spanning-tree interface Gi0/3 detail` (BPDUs sent/received), running config of Gi0/3 and Gi1/0 |
| Why did storm control on the desk ports never act? | `show storm-control broadcast` thresholds vs the measured rate; the unit used |
| Why did the **uplink** err-disable and take the whole floor down, repeatedly? | SW1 Gi0/1 storm-control threshold and action; `show errdisable recovery` |

Apply the access-port standard to every SW2 desk port (Gi0/2–0/3, Gi1/0–1/1): broadcast 200/100 pps, multicast
1k/500 pps, `action shutdown`, PortFast with **BPDU guard** (not BPDU filter). On SW1 Gi0/1 replace the 0.10 % shutdown
policy with an alert-only policy (`storm-control broadcast level pps 2k 1k`, `storm-control action trap`). Set
`errdisable recovery interval 300` and add `errdisable recovery cause bpduguard` on both switches.

**Task 5 — Retest INC-1.** Reconnect both HUB1 cables. Expected now: Gi1/0, Gi0/3 or both err-disable immediately for
`bpduguard` because SW2's own BPDUs return through the hub; no storm, no MAC flapping, the uplink stays up. Disconnect
the second cable again and let the port recover after 300 s, or recover it manually with `shutdown` / `no shutdown`.

**Task 6 — Find the RA guard faults (INC-2, INC-3).** Work from the hosts toward the router and check each switch port
on the RA path. For each step record the evidence:

1. PC11 (on SW1) receives no RA: on SW1 `show ipv6 snooping counters interface Gi0/0` (IOS XE:
   `show device-tracking counters interface Gi0/0`) — are R1's RAs dropped, and for which reason? Compare
   `show ipv6 prefix-list RA-PREFIXES` with R1 `show ipv6 interface Gi0/0.10`.
2. PC10 (on SW2) never receives R1's RA even after step 1 is fixed: which policy applies to SW2 Gi0/1?
   `show ipv6 nd raguard policy` on SW2.
3. PC10 accepts ROGUE's RA: which policy applies to SW2 Gi1/1, and what does `trusted-port` do?
4. Why does PC11 never accept ROGUE's RA, even with all faults present? (Look at SW1 Gi0/1.)

Fix each fault, then clean PC10 and PC11 (`sudo ip -6 route flush default; sudo ip -6 addr flush dev eth0 scope global`).

**Task 7 — Retest INC-2 and INC-3 and write the standard.** With ROGUE still sending, wait 60 s: both PCs have exactly
one default route via fe80::1 and only a 2001:db8:1:10:: address; SW2 drops ROGUE's RAs on Gi1/1. Then compare your
configs with [configs/final](configs/final/) and write a one-page access-port standard covering: storm-control
units, thresholds and actions per port type (access, uplink), err-disable recovery causes and interval, BPDU guard vs
filter, RA guard policy per port type, and who may attach a trusted policy.

## 9. Verification

| Command | What it proves |
|---|---|
| SW2 `show storm-control broadcast` | All desk ports: upper 200 pps, lower 100 pps |
| SW2 `show running-config interface Gi1/0` | `storm-control action shutdown`, `spanning-tree bpduguard enable`, no `bpdufilter` |
| SW1 `show storm-control GigabitEthernet0/1 broadcast` + `show run int Gi0/1` | Uplink: 2k/1k pps with `action trap` — alerts, never err-disables |
| `show errdisable recovery` | `bpduguard` and `storm-control` enabled, interval 300 s |
| Task 5 retest: `show interfaces status err-disabled` | Looped hub port err-disabled for `bpduguard`; uplink up |
| `show spanning-tree vlan 10` (SW2) | Gi0/1 root port forwarding; no blocked/looping desk port |
| SW1 `show ipv6 prefix-list RA-PREFIXES` | 2001:db8:1:10::/64 |
| SW1/SW2 `show ipv6 nd raguard policy` | SW1: HOSTS on VLAN 10, ROUTER-UPLINK on Gi0/0. SW2: HOSTS on VLAN 10, UPLINK-TRUSTED on Gi0/1, no LAB-TEST |
| SW2 `show ipv6 snooping counters interface Gi1/1` | ROGUE's RAs dropped |
| PC10/PC11 `ip -6 route show default` | Only fe80::1 |

## 10. Expected Output

Representative evidence from Task 2 (initial configs, physical switch behaviour):

```text
SW2# show logging | include MACFLAP|STORM
%SW_MATM-4-MACFLAP_NOTIF: Host 5254.0000.0a0a in vlan 10 is flapping between port Gi0/3 and port Gi1/0
SW1# show logging | include STORM|ERR_DISABLE
%STORM_CONTROL-3-SHUTDOWN: A packet storm was detected on Gi0/1. The interface has been disabled.
%PM-4-ERR_DISABLE: storm-control error detected on Gi0/1, putting Gi0/1 in err-disable state
%PM-4-ERR_RECOVER: Attempting to recover from storm-control err-disable state on Gi0/1
%STORM_CONTROL-3-SHUTDOWN: A packet storm was detected on Gi0/1. The interface has been disabled.
SW2# show storm-control broadcast
Interface  Filter State   Upper        Lower        Current
---------  -------------  -----------  -----------  ----------
Gi0/2      Forwarding       50.00%       50.00%        8.12%
Gi0/3      Forwarding       50.00%       50.00%       31.40%
Gi1/0      Forwarding       50.00%       50.00%       31.38%
Gi1/1      Forwarding       50.00%       50.00%        8.12%
```

The desk ports never leave *Forwarding* (threshold 50 %), while SW1's uplink trips at 0.10 % and recovers every 30 s —
the "freezes for 30 seconds" pattern of INC-1.

After the fix (Task 5):

```text
%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi1/0 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0, putting Gi1/0 in err-disable state
SW2# show interfaces status err-disabled
Port      Name               Status       Reason               Err-disabled Vlans
Gi1/0     DESK standard acc  err-disabled bpduguard
```

RA guard evidence (Task 6, initial configs):

```text
SW1# show ipv6 snooping counters interface GigabitEthernet0/0
Dropped messages on Gi0/0:
Feature  Protocol  Msg [Total dropped]
RA guard NDP       RA [12]
                   reason: Prefix not authorized [12]
SW2# show ipv6 nd raguard policy LAB-TEST
RA guard policy LAB-TEST configuration:
  trusted-port
  device-role host
Policy LAB-TEST is applied on the following targets:
Target               Type  Policy               Feature        Target range
Gi1/1                PORT  LAB-TEST             RA guard       vlan all
pc10:~$ ip -6 route show default
default via fe80::5054:ff:fe00:4266 dev eth0 proto ra metric 1024 expires 1790sec pref medium
```

## 11. Troubleshooting Scenarios

The six faults in the initial configs, in the order most learners find them:

| # | Device | Fault | Symptom | Diagnose with | Fix |
|---|---|---|---|---|---|
| F1 | SW2 | `spanning-tree bpdufilter enable` on Gi0/3 and Gi1/0 (meeting-room hub) | Loop through HUB1, MAC flapping, broadcast storm (INC-1) | `show spanning-tree interface Gi0/3 detail` (BPDU sent 0, received 0), MACFLAP logs | Replace with `spanning-tree bpduguard enable` |
| F2 | SW1 | Uplink Gi0/1 `storm-control broadcast level 0.10` + `action shutdown` + recovery 30 s | Whole floor drops and recovers every 30 s (INC-1) | STORM_CONTROL/ERR_DISABLE logs on SW1, `show errdisable recovery` | Alert-only on uplinks (`level pps 2k 1k`, `action trap`); recovery 300 s |
| F3 | SW2 | Desk ports `storm-control broadcast level 50.00` (percent, effectively never) with `trap` | Storm control never reacts at the source port | `show storm-control broadcast` vs measured rate | Desk standard: `level pps 200 100`, multicast `pps 1k 500`, `action shutdown` |
| F4 | SW2 | HOSTS (device-role host) attached at interface level to trunk Gi0/1 | PC10 never receives R1's RAs (INC-3 part) | `show ipv6 nd raguard policy HOSTS` lists Gi0/1 | Attach `UPLINK-TRUSTED` (device-role router + trusted-port) on Gi0/1 |
| F5 | SW1 | `RA-PREFIXES` permits 2001:db8:1:1::/64 instead of 2001:db8:1:10::/64 | No host on the floor gets R1's RA (INC-2) | Drop reason *prefix not authorized* on SW1 Gi0/0; compare with R1's prefix | Correct the prefix list |
| F6 | SW2 | Leftover `LAB-TEST` policy with `trusted-port` on hot-desk port Gi1/1 | PC10 adopts ROGUE as its only router (INC-3) | `show ipv6 nd raguard policy LAB-TEST`; `show run int Gi1/1` | Remove the attachment and the policy; the VLAN HOSTS policy then applies |

Two interactions make this hard:

- **F2 hides F1 and F3.** While the uplink err-disables, the storm cannot reach SW1 and the floor "recovers" by itself,
  which looks like an intermittent fault upstream. Evidence from SW2 (MAC flapping on Gi0/3/Gi1/0) points to the real source.
- **F4 and F5 stack, F6 fills the gap.** With F5 present nobody gets R1's RA; with F4 present PC10 still gets nothing
  after F5 is fixed; and F6 means PC10's *only* router is ROGUE. PC11 never adopts ROGUE because SW1's VLAN HOSTS
  policy covers its Gi0/1 trunk — evidence that per-switch inspection works.

## 12. Final Solution

Desk ports on both switches: storm control 200/100 pps broadcast and 1k/500 pps multicast with `action shutdown`,
PortFast and BPDU guard; err-disable recovery for `storm-control` and `bpduguard` after 300 s. Uplink SW1 Gi0/1:
storm control 2k/1k pps with `action trap` only. RA guard: VLAN 10 host policy on both switches, `ROUTER-UPLINK` on
SW1 Gi0/0 with the correct prefix 2001:db8:1:10::/64 and source fe80::1, `UPLINK-TRUSTED` on SW2 Gi0/1, no trusted
policy on any access port. Configs: [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg) · [SW2](configs/final/SW2.cfg).

## 13. Lessons Learned

- Storm control at the **source** port should contain; storm control on an **uplink** should only alert. A shutdown
  action on an uplink converts a local problem into a site outage, and a short recovery timer turns it into flapping.
- Check the unit: `level 50.00` is 50 % of the port bandwidth, not 50 packets per second.
- BPDU filter on an access port disables loop protection; BPDU guard is the access-port choice.
- In an incident, preserve evidence before you change anything — the logs that show which port flapped first are
  gone after a reload.
- RA guard faults appear as "IPv6 broken, IPv4 fine". Walk the RA path port by port and read the drop reasons.
- Any `trusted-port` policy on an access port is a hole; inventory trusted policies as part of every audit.

### References

- Cisco — Catalyst 2960-X Security Configuration Guide, Port-Based Traffic Control: <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/security/configuration_guide/b_1527e_security_2960x_cg.html>
- Cisco — IPv6 First-Hop Security Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipv6_fhsec/configuration/xe-16/ip6f-xe-16-book.html>
- RFC 6105 — IPv6 Router Advertisement Guard: <https://www.rfc-editor.org/rfc/rfc6105>
- RFC 7113 — Implementation Advice for IPv6 RA Guard: <https://www.rfc-editor.org/rfc/rfc7113>

## 14. Cleanup and Reset

1. **Stop the loop and the rogue:** disconnect the second HUB1 cable; stop `atk6-fake_router6` on ROGUE.
2. **Repeat the lab:** on SW1 and SW2 `write erase`, `delete flash:vlan.dat`, `reload`, then paste `configs/initial/*.cfg`.
3. **Reset completely:** `write erase`, `delete flash:vlan.dat`, `reload` on SW1/SW2; `write erase`, `reload` on R1.
4. **Hosts:** `sudo ip addr flush dev eth0; sudo ip -6 route flush default`, or restart the containers.
5. **Emulator project:** delete the GNS3/EVE-NG project or wipe and delete the CML lab; check that the emulator host
   CPU is back to normal after the loop test.
