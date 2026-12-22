# Lab 14-09 — Storm Control and IPv6 RA Guard on an Access Switch

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-09-storm-control-ra-guard-basics` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 1 Fundamentals — first storm-control and RA guard configuration from a clean switch |
| Difficulty | Intermediate |
| Estimated time | 100 minutes |
| Platforms | GNS3, EVE-NG, CML (4 nodes, fits CML-Free); physical Catalyst recommended for Tasks 4–5 |
| Requirements | Cisco IOSvL2 15.2 and IOSv 15.9 (CML reference images; CML-Free uses IOL-L2/IOL-XE), 2 Ubuntu containers with `thc-ipv6` or `radvd` (free) — details in section 3 |
| Exam mapping | CCNA 200-301 v2.0 — 4.7.c, 4.7.d |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Measure the normal broadcast and multicast rate of an access port before choosing a storm-control threshold.
- Configure storm control in packets per second with a rising and a falling threshold, and compare the `trap` and
  `shutdown` actions, including automatic err-disable recovery.
- Show the effect of a rogue IPv6 Router Advertisement on a host (a second default router and a foreign prefix).
- Configure an RA guard policy with `device-role host`, attach it to the access ports, and prove that rogue RAs are
  dropped while the legitimate router's RAs are still accepted.

## 2. Scenario

A small office runs one user VLAN (VLAN 10) with dual-stack hosts. Two incidents in the last month:

1. A visitor connected a cheap travel router to a desk port and looped it back into the wall jack. Broadcasts filled
   the VLAN and the office printer and VoIP gateway froze.
2. A developer's laptop with internet-connection sharing enabled started sending IPv6 Router Advertisements. Half of
   the office picked it as a default router and lost access to internal IPv6 services.

The network team decides that every access port must run storm control and RA guard. You will build the standard on
SW1 and prove that it works with a test host (ROGUE) that plays both culprits.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Legitimate IPv4/IPv6 gateway | Cisco IOSv 15.9 | 1 |
| SW1 | Access switch | Cisco IOSvL2 15.2 (or a physical Catalyst 2960-X / 9200) | 1 |
| PC1 | User host (victim) | Ubuntu 22.04/24.04 container or VM | 1 |
| ROGUE | Broadcast storm source and rogue IPv6 router | Ubuntu 22.04/24.04 with `thc-ipv6` (provides `atk6-fake_router6`) or `radvd` | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- IOSvL2 and IOSv are Cisco reference platform images included with CML; GNS3/EVE-NG need a legally obtained copy.
  CML-Free substitutes IOL-L2 and IOL-XE. The lab has 4 nodes, inside the CML-Free limit.
- Ubuntu containers, `thc-ipv6` and `radvd` are free (`sudo apt install thc-ipv6 radvd`).
- Packet Tracer cannot be used: it has no RA guard.

> **Emulator limits — read before you start.** Storm control is enforced by the switch ASIC. IOSvL2 accepts and shows
> the configuration but does not reliably drop traffic or err-disable the port. Do Tasks 1–3 and 6–8 in the emulator;
> run Tasks 4–5 on a physical Catalyst if you have one, otherwise treat the output in section 10 as representative.
> RA guard is implemented in software on IOSvL2 and should work in the emulator; if your image rejects
> `ipv6 nd raguard policy`, use a CML Catalyst 9000v (IOS XE) node, where the same commands are accepted.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>192.168.10.1/24<br/>2001:db8:0:10::1/64<br/>fe80::1"] -- "Gi0/0 — Gi0/0<br/>VLAN 10 uplink (no RA guard)" --- SW1{{"SW1<br/>Vlan10 192.168.10.2"}}
    SW1 -- "Gi0/1 VLAN 10<br/>storm-control trap<br/>RA guard HOSTS" --- PC1["PC1<br/>192.168.10.11 + SLAAC"]
    SW1 -- "Gi0/2 VLAN 10<br/>storm-control shutdown<br/>RA guard HOSTS" --- ROGUE["ROGUE<br/>192.168.10.66<br/>fake router 2001:db8:bad:10::/64"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 192.168.10.1/24 | 2001:db8:0:10::1/64, fe80::1 | Gateway; sends RAs every 30 s |
| SW1 | Vlan10 | 192.168.10.2/24 | — | Management |
| PC1 | eth0 | 192.168.10.11/24 | SLAAC in 2001:db8:0:10::/64 | User host |
| ROGUE | eth0 | 192.168.10.66/24 | link-local only; advertises 2001:db8:bad:10::/64 | Test host |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 192.168.10.0/24, 2001:db8:0:10::/64 | 192.168.10.1, fe80::1 | Gi0/0 (uplink), Gi0/1, Gi0/2 |
| 666 | BLACKHOLE | — | — | Gi0/3, Gi1/0–1/3 (shut down) |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Start from factory-default devices. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the base network.** Configure VLANs 10 and 666, the access ports (without storm control or RA guard
yet), Vlan10 and the unused ports on SW1 as in the final config; on R1 configure Gi0/0 with both address families and
`ipv6 unicast-routing`. On the Ubuntu hosts:

```bash
# PC1
sudo ip addr add 192.168.10.11/24 dev eth0 && sudo ip route add default via 192.168.10.1
sudo sysctl -w net.ipv6.conf.eth0.disable_ipv6=0 net.ipv6.conf.eth0.accept_ra=1
# ROGUE
sudo ip addr add 192.168.10.66/24 dev eth0
sudo apt install -y thc-ipv6 radvd tcpdump
```

Prove connectivity: PC1 `ping -c3 192.168.10.1` and, after up to 30 s, `ip -6 addr show dev eth0` shows a
2001:db8:0:10:: SLAAC address and `ip -6 route show default` shows `via fe80::1`.

**Task 2 — Measure a baseline.** Storm-control thresholds must come from data, not guesses. On SW1:

```text
clear counters GigabitEthernet0/1
show interfaces GigabitEthernet0/1 counters
```

Wait 60 seconds while PC1 is idle (only ARP, ND and RA traffic) and run the `counters` command again. Compute:
`broadcast pps = (InBcastPkts after − before) / 60` and the same for `InMcastPkts`. Record the values in a table.
Repeat while PC1 renews its address (`sudo ip link set eth0 down; sudo ip link set eth0 up`) to see a burst.
Typical idle access ports stay below 5 broadcast pps; reboot bursts stay below 50 pps.

**Task 3 — Configure storm control with an alert action.** Choose a rising threshold about four times the highest
burst you measured, with the falling threshold at half of it:

```text
interface range GigabitEthernet0/1 - 2
 storm-control broadcast level pps 200 100
 storm-control multicast level pps 1k 500
 storm-control action trap
```

| Keyword | Meaning |
|---|---|
| `level pps 200 100` | Drop broadcasts above 200 packets in a 1-second interval; forward again below 100 pps |
| `multicast level pps 1k 500` | Higher limit: IPv6 neighbour discovery and RAs are multicast |
| `action trap` | Keep the port up, send syslog/SNMP trap — the safe choice while thresholds are new |

Do not add storm control to Gi0/0 with `shutdown`: an uplink that err-disables takes the whole office down.
Verify with `show storm-control broadcast` and `show storm-control multicast`.

**Task 4 — Generate a broadcast storm (physical switch, or observe the configuration only).** From ROGUE:

```bash
sudo ping -b -f -c 20000 192.168.10.255      # broadcast ICMP flood, thousands of pps
```

While it runs, on SW1: `show storm-control GigabitEthernet0/2 broadcast` (filter state *Blocking*, current level above
200 pps) and `show logging | include STORM`. On PC1 run `sudo tcpdump -ni eth0 -c 200 broadcast` and compare the
packet rate with and without storm control.

**Task 5 — Change the action to shutdown and recover automatically.**

```text
interface GigabitEthernet0/2
 storm-control action shutdown
exit
errdisable recovery cause storm-control
errdisable recovery interval 60
```

Repeat the flood. Gi0/2 goes err-disabled (`show interfaces status err-disabled`, reason `storm-control`) and comes
back after 60 s (`show errdisable recovery`). Keep `trap` on PC1's port to compare the two behaviours in the log.

**Task 6 — Observe a rogue Router Advertisement.** Before RA guard exists, start a fake router on ROGUE:

```bash
sudo atk6-fake_router6 eth0 2001:db8:bad:10::/64
# alternative without thc-ipv6: radvd with an "interface eth0 { AdvSendAdvert on; prefix 2001:db8:bad:10::/64 {}; };"
```

On PC1:

```bash
ip -6 route show default          # now two default routes: fe80::1 and ROGUE's link-local
ip -6 addr show dev eth0          # a second SLAAC address in 2001:db8:bad:10::/64
sudo tcpdump -ni eth0 -c 5 'icmp6 and ip6[40] == 134'    # RAs from both routers
```

Stop the fake router (Ctrl-C) and remove the polluted state on PC1:
`sudo ip -6 route flush default; sudo ip -6 addr flush dev eth0 scope global`, then wait for R1's next RA.

**Task 7 — Configure and attach RA guard.**

```text
ipv6 nd raguard policy HOSTS
 device-role host
!
interface range GigabitEthernet0/1 - 2
 ipv6 nd raguard attach-policy HOSTS
```

A `device-role host` policy drops every RA (and ICMPv6 redirect) that arrives on the port. Gi0/0 has **no** policy, so
R1's RAs are still forwarded. Verify with `show ipv6 nd raguard policy HOSTS` — the policy must list Gi0/1 and Gi0/2 as
targets.

**Task 8 — Prove RA guard works.** Start `atk6-fake_router6` on ROGUE again for 60 seconds. On PC1 the capture shows
only RAs from fe80::1 and `ip -6 route show default` lists only fe80::1. On SW1 check the drop counters with
`show ipv6 snooping counters interface GigabitEthernet0/2` (IOS XE: `show device-tracking counters interface
GigabitEthernet0/2`). Save the outputs of Tasks 2, 6 and 8 as evidence for the change record.

## 9. Verification

| Command | What it proves |
|---|---|
| `show storm-control broadcast` | Gi0/1 and Gi0/2 have upper 200 pps, lower 100 pps, filter state *Forwarding* when idle |
| `show storm-control multicast` | Multicast thresholds 1k/500 pps on both access ports |
| `show running-config interface Gi0/2` | `storm-control action shutdown` and the RA guard attachment |
| `show errdisable recovery` | `storm-control` recovery enabled, interval 60 s |
| `show interfaces status err-disabled` (during Task 5) | Gi0/2 err-disabled with reason `storm-control` |
| `show ipv6 nd raguard policy HOSTS` | Device role host; targets Gi0/1 and Gi0/2 (not Gi0/0) |
| PC1 `ip -6 route show default` after Task 8 | Exactly one default route, via fe80::1 |
| PC1 `ip -6 addr show dev eth0 scope global` | Only a 2001:db8:0:10:: address, no 2001:db8:bad:10:: address |
| `show ipv6 snooping counters interface Gi0/2` | RA counted as received and dropped on the rogue port |
| PC1 `ping -c3 2001:db8:0:10::1` | Legitimate IPv6 gateway still reachable |

## 10. Expected Output

Representative output; formats differ slightly between IOSvL2, 2960-X and IOS XE.

```text
SW1# show storm-control broadcast
Interface  Filter State   Upper        Lower        Current
---------  -------------  -----------  -----------  ----------
Gi0/1      Forwarding       200 pps      100 pps        0 pps
Gi0/2      Forwarding       200 pps      100 pps        2 pps
```

During the Task 4 flood on a physical switch:

```text
SW1# show storm-control GigabitEthernet0/2 broadcast
Interface  Filter State   Upper        Lower        Current
---------  -------------  -----------  -----------  ----------
Gi0/2      Blocking         200 pps      100 pps     7.43k pps
%STORM_CONTROL-3-FILTERED: A packet storm was detected on Gi0/2. A packet filter action has been applied on the interface.
```

After Task 5:

```text
%PM-4-ERR_DISABLE: storm-control error detected on Gi0/2, putting Gi0/2 in err-disable state
SW1# show interfaces status err-disabled
Port      Name               Status       Reason               Err-disabled Vlans
Gi0/2     USER ROGUE test p  err-disabled storm-control
```

RA guard:

```text
SW1# show ipv6 nd raguard policy HOSTS
RA guard policy HOSTS configuration:
  device-role host
Policy HOSTS is applied on the following targets:
Target               Type  Policy               Feature        Target range
Gi0/1                PORT  HOSTS                RA guard       vlan all
Gi0/2                PORT  HOSTS                RA guard       vlan all
```

```text
pc1:~$ ip -6 route show default            # Task 6, before RA guard
default proto ra metric 1024 expires 1795sec pref medium
        nexthop via fe80::1 dev eth0 weight 1
        nexthop via fe80::5054:ff:fe12:3466 dev eth0 weight 1
pc1:~$ ip -6 route show default            # Task 8, with RA guard
default via fe80::1 dev eth0 proto ra metric 1024 expires 1797sec hoplimit 64 pref medium
```

## 11. Troubleshooting Scenarios

**Fault A — RA guard on the router uplink**

- *Break it:* `interface GigabitEthernet0/0` → `ipv6 nd raguard attach-policy HOSTS`.
- *Symptoms:* new IPv6 hosts get no SLAAC address and no default route; existing hosts lose the route when its
  lifetime (1800 s on IOS) expires. IPv4 is unaffected.
- *Diagnose:* `show ipv6 nd raguard policy HOSTS` lists Gi0/0 as a target; PC1 `tcpdump` sees no RAs from fe80::1;
  R1 `show ipv6 interface Gi0/0` shows RAs are being sent.
- *Root cause:* a host policy drops **every** RA on the port it is attached to, including the real router's.
- *Fix:* `no ipv6 nd raguard attach-policy HOSTS` on Gi0/0 (or attach a `device-role router` policy there — Lab 14-10).

**Fault B — Threshold below the normal burst**

- *Break it:* on Gi0/1 `storm-control broadcast level pps 5 2` and `storm-control action shutdown`.
- *Symptoms:* PC1's port err-disables when PC1 reboots or renews DHCP/ARP entries, although there is no storm.
- *Diagnose:* `show interfaces status err-disabled` (reason `storm-control`), `show logging | include STORM|ERR_DISABLE`,
  compare with the baseline table from Task 2.
- *Root cause:* the rising threshold is below legitimate peak traffic.
- *Fix:* restore 200/100 pps and `action trap`; only use `shutdown` once the baseline has been confirmed.

**Fault C — Rogue state survives the fix**

- *Break it:* run Task 6 again, then attach RA guard (Task 7) without cleaning PC1.
- *Symptoms:* PC1 still has the 2001:db8:bad:10:: address and the rogue default route for up to 30 minutes, although
  SW1 is now dropping the rogue RAs.
- *Diagnose:* `ip -6 route show default` shows the rogue next hop with a decreasing `expires` timer.
- *Root cause:* hosts keep what an RA taught them until the router lifetime and prefix lifetimes expire; RA guard
  prevents new pollution but does not clean existing state.
- *Fix:* flush the host (`ip -6 route flush default`, `ip -6 addr flush dev eth0 scope global`) or bounce its link.

## 12. Final Solution

SW1 polices broadcasts (200/100 pps) and multicasts (1k/500 pps) on both access ports; PC1's port alerts (`trap`) and
the test port err-disables (`shutdown`) with automatic recovery after 60 s. A `device-role host` RA guard policy on the
access ports drops rogue RAs, while the uplink to R1 stays unprotected so the real RAs pass. Configs:
[R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Choose storm-control thresholds from a measured baseline; packets per second are easier to reason about than
  percentages on access ports.
- `action trap` is the safe first step; `shutdown` on an access port is a containment decision, never on an uplink.
- Storm control limits a storm's damage, BPDU guard and STP remove its cause — run both.
- IPv6 hosts trust any RA; DHCP snooping does not help. RA guard with `device-role host` belongs on every access port.
- RA guard protects against new rogue RAs only; polluted hosts must be cleaned or wait for lifetimes to expire.

### References

- Cisco — Catalyst 2960-X Security Configuration Guide, Port-Based Traffic Control: <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/security/configuration_guide/b_1527e_security_2960x_cg.html>
- Cisco — IPv6 First-Hop Security Configuration Guide (RA guard): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipv6_fhsec/configuration/xe-16/ip6f-xe-16-book.html>
- RFC 6105 — IPv6 Router Advertisement Guard: <https://www.rfc-editor.org/rfc/rfc6105>

## 14. Cleanup and Reset

1. **Stop the test tools** on ROGUE (Ctrl-C on `ping`, `atk6-fake_router6` or `sudo systemctl stop radvd`).
2. **Remove the lab objects** if you keep SW1: `no ipv6 nd raguard policy HOSTS` (removes the attachments too),
   `no errdisable recovery cause storm-control`, and on Gi0/1–2 `no storm-control broadcast level`,
   `no storm-control multicast level`, `no storm-control action shutdown` / `no storm-control action trap`. Bring an
   err-disabled port back with `shutdown` / `no shutdown`.
3. **Or reset completely:** `write erase`, `delete flash:vlan.dat`, `reload` on SW1; `write erase`, `reload` on R1.
4. **Hosts:** `sudo ip addr flush dev eth0` and `sudo ip -6 route flush default`, or restart the containers.
5. **Emulator project:** delete the GNS3/EVE-NG project or wipe and delete the CML lab, or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`.
