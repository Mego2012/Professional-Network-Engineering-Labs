# Lab 07-03 — Dual-Stack FHRP Fault Hunt: HSRPv2 IPv6, VRRPv3, MD5 Authentication and IP SLA Tracking

**Scope:** Exam — ENCOR 350-401 v1.2 (3.3.c configure first hop redundancy protocols such as HSRP and VRRP).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-07-03-fhrp-ipsla-dual-stack-fault-hunt` |
| Track / Module | CCNP ENCOR — [07 First Hop Redundancy](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2), Ubuntu 22.04/24.04 host. 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.3.c |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Troubleshoot a dual-stack FHRP deployment with five faults: authentication, VRRP group, tracking decrement, IP SLA probe path and IPv6 preemption.
- Configure and verify HSRPv2 for IPv6 (`standby ipv6 autoconfig`) and VRRPv3 for IPv4 and IPv6 in the same group number.
- Secure HSRP with MD5 key-chain authentication.
- Prove experimentally why interface tracking misses a far-end failure and how a pinned IP SLA probe catches it.
- Use preemption delay so a recovering router does not take the active role before its routing has converged.

## 2. Scenario

A hospital campus moved its clinical VLANs to dual stack. The design document requires: R1 forwards VLAN 10 (IPv4 and IPv6) and R2 forwards VLAN 20;
the role moves to the other router whenever the forwarding router cannot reach the core (R3 Loopback0 is the health target); FHRP packets are authenticated;
and after a recovery the original router takes back its role only after 60 s. The implementation partner delivered the configs in `configs/initial`, then left.
Several failover tests failed and, on VLAN 20, IP phones occasionally lose their gateway even with no failure.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HSRP active VLAN 10 (v4/v6), VRRP backup VLAN 20 | IOSv 15.9(3)M | 1 |
| R2 | HSRP standby VLAN 10, VRRP master VLAN 20 (v4/v6) | IOSv 15.9(3)M | 1 |
| R3 | Core / data centre; Lo0 10.0.0.3 is the IP SLA target | IOSv 15.9(3)M | 1 |
| SW1 | Access switch | IOSvL2 15.2 | 1 |
| PC1 | Dual-stack host in VLAN 10 | Ubuntu 22.04/24.04 | 1 |

## 4. Topology

```mermaid
flowchart TB
    R3["R3 core<br/>Lo0 10.0.0.3 (SLA target)<br/>Lo1 10.100.0.1 / 2001:db8:100::1"]
    R1["R1<br/>IP SLA 10 → 10.0.0.3 via Gi0/1"] -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30<br/>2001:db8:ff:1::/64" --- R3
    R2["R2<br/>IP SLA 10 → 10.0.0.3 via Gi0/1"] -- "Gi0/1 — Gi0/2<br/>10.255.2.0/30<br/>2001:db8:ff:2::/64" --- R3
    SW1["SW1"] -- "trunk 10,20" --- R1
    SW1 -- "trunk 10,20" --- R2
    PC1["PC1 Ubuntu<br/>10.0.10.11 + SLAAC"] -- "VLAN 10" --- SW1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 |
|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.2/24 | 2001:db8:10::2/64 |
| R1 | Gi0/0.20 | 10.0.20.2/24 | 2001:db8:20::2/64 |
| R1 | Gi0/1 | 10.255.1.1/30 | 2001:db8:ff:1::1/64 |
| R2 | Gi0/0.10 | 10.0.10.3/24 | 2001:db8:10::3/64 |
| R2 | Gi0/0.20 | 10.0.20.3/24 | 2001:db8:20::3/64 |
| R2 | Gi0/1 | 10.255.2.1/30 | 2001:db8:ff:2::1/64 |
| R3 | Gi0/1 / Gi0/2 | 10.255.1.2/30, 10.255.2.2/30 | 2001:db8:ff:1::2/64, 2001:db8:ff:2::2/64 |
| R3 | Lo0 / Lo1 | 10.0.0.3/32, 10.100.0.1/24 | 2001:db8:ffff::3/128, 2001:db8:100::1/64 |
| Virtual | VLAN 10 | 10.0.10.1 (HSRP group 10) | link-local from HSRP group 11 (fe80::5:73ff:fea0:b) |
| Virtual | VLAN 20 | 10.0.20.1 (VRRPv3 group 20) | fe80::20 primary, 2001:db8:20::1 |
| PC1 | eth0 | 10.0.10.11/24 GW 10.0.10.1 | SLAAC, default route learned from the HSRP RA |

## 6. VLAN Table

| VLAN | Name | FHRP | Normal forwarder |
|---|---|---|---|
| 10 | USERS | HSRPv2 group 10 (IPv4), group 11 (IPv6), MD5 key chain KC-HSRP | R1 (priority 110) |
| 20 | VOICE | VRRPv3 group 20, address families IPv4 and IPv6 | R2 (priority 110) |
| 999 | NATIVE-UNUSED | — | — |

## 7. Configuration Files

| Device | Start state | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) (faulty) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) (faulty) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) (no faults) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) (no faults) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

PC1 (Ubuntu) set-up:

```bash
sudo ip addr add 10.0.10.11/24 dev eth0
sudo ip route add default via 10.0.10.1
sudo sysctl -w net.ipv6.conf.eth0.accept_ra=1
```

## 8. Implementation Steps

**Task 1 — Load the start state and baseline**

Load the initial configs and configure PC1. Record on R1 and R2: `show standby brief`, `show vrrp brief`, `show track`, `show ip sla statistics`. On PC1:
`ip -6 route show default` and `ping -c 3 10.100.0.1`, `ping -c 3 2001:db8:100::1`. Write down every point where the state differs from Section 6.

**Task 2 — Fault: HSRP group 10 has two active routers**

`show standby brief` shows Active on both routers for group 10. On R1 `debug standby errors` reports hellos from 10.0.10.3 failing authentication (bad authentication / auth mismatch).
Compare `show standby GigabitEthernet0/0.10 10 | include Authentication` on both routers. Fix on R2:

```text
interface GigabitEthernet0/0.10
 standby 10 authentication md5 key-chain KC-HSRP
```

Group 11 (IPv6) on R2 already authenticates — this is why IPv6 worked while IPv4 flapped. Explain why a missing authentication on one router produces two active routers rather than none.

**Task 3 — Fault: VRRP on VLAN 20 has two masters for IPv4**

`show vrrp brief` on both routers: R1 is master of group 20 IPv4 and R2 is master of group **21** IPv4 with the same address 10.0.20.1, while IPv6 group 20 is correct. Two
virtual MACs (0000.5e00.0114 and 0000.5e00.0115) answer ARP for the same gateway — phones flip between them. Fix on R2: remove `vrrp 21 address-family ipv4` and
configure `vrrp 20 address-family ipv4` with `address 10.0.20.1 primary`, `priority 110`, `preempt delay minimum 60`, `track 10 decrement 20`.

**Task 4 — Fault: tracking does not move the role (R1)**

1. Simulate a core failure that R1 **can** see: on R1 `interface Gi0/1` → `shutdown`. `show track 10` goes Down after the 10 s `delay down`, but `show standby brief` on R1 shows priority
   105 — still higher than R2's 100. The decrement (5) is too small. Fix: `standby 10 track 10 decrement 20` (110 − 20 = 90 < 100). Restore Gi0/1.
2. Rule to write down: *decrement > (active priority − standby priority)*, and the standby must have preemption enabled to take over (R2 has `preempt`).

**Task 5 — Fault: IP SLA does not notice a far-end failure (R1)**

1. Configure a temporary interface track on R1 to compare: `track 20 interface GigabitEthernet0/1 line-protocol`.
2. Simulate a far-end failure: on **R3** `interface Gi0/1` → `shutdown`. On an emulator (like on a real carrier hand-off) R1's Gi0/1 stays up/up: `show track 20` stays Up.
3. `show track 10` also stays Up in the start state. `show ip sla statistics 10` shows successful probes — `traceroute 10.0.0.3 source GigabitEthernet0/1` on R1 shows why: after OSPF
   drops the R3 adjacency, the probe is routed via VLAN 10 to R2 and on to R3. The probe measures "can R1 reach the core somehow", not "is R1's uplink working".
4. Fix by pinning the probe to the uplink and preventing a detour:

```text
ip route 10.0.0.3 255.255.255.255 GigabitEthernet0/1 10.255.1.2 name SLA-PROBE-PIN
ip route 10.0.0.3 255.255.255.255 Null0 250 name SLA-PROBE-NO-DETOUR
```

5. Repeat step 2: probes now time out, track 10 goes Down after 10 s, R1's HSRP priority drops to 90 and R2 becomes active for groups 10 and 11. Remove track 20.
   `no shutdown` R3 Gi0/1 and watch R1 take back the role only after `delay up 30` (track) **and** the 60 s preemption delay.

**Task 6 — Fault: IPv6 gateway does not return to R1**

After Task 5, `show standby brief` shows R1 active for group 10 but still standby for group 11. `show standby GigabitEthernet0/0.10 11` on R1 shows `Preemption disabled`.
Fix: `standby 11 preempt delay minimum 60`. On PC1 `ip -6 neigh show` and `ip -6 route show default` show the default router `fe80::5:73ff:fea0:b` — the HSRP group 11
virtual link-local address, whose MAC 0005.73a0.000b follows the active router. The host never needs to change its configuration.

**Task 7 — Measure the final behaviour**

With all faults fixed, on PC1 run `ping 10.100.0.1` and `ping 2001:db8:100::1` in two terminals and repeat the R3 Gi0/1 shutdown. Record the loss for IPv4 and IPv6:
expect roughly probe frequency (5 s) × consecutive failures + `delay down` (10 s). Then lower `delay down` to 5 and `frequency` to 2 and measure again. Discuss the trade-off between
fast detection and flapping on a lossy link.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show standby brief` | R1, R2 | Groups 10 and 11: R1 Active (P), R2 Standby; after the core failure, R2 Active |
| `show standby GigabitEthernet0/0.10 10` | R1 | MD5 key chain, tracking `track object 10 state Up decrement 20`, preemption delay 60 |
| `show vrrp brief` | R1, R2 | Group 20 IPv4 and IPv6: R2 MASTER, R1 BACKUP, one group number only |
| `show vrrp` | R2 | IPv6 address family: `fe80::20` primary, 2001:db8:20::1, tracking object 10 |
| `show track 10` | R1, R2 | IP SLA reachability, delays down 10 up 30 |
| `show ip sla statistics 10` | R1 | Probe results (timeouts during the far-end failure) |
| `show ip route 10.0.0.3` | R1 | Static /32 via Gi0/1 (or Null0 when the uplink is down) — never via VLAN 10 |
| `ip -6 route show default` | PC1 | Default router fe80::5:73ff:fea0:b |
| `ip neigh show 10.0.10.1` | PC1 | Gateway MAC 00:00:0c:9f:f0:0a (HSRPv2 group 10) |

## 10. Expected Output

Representative output:

```text
R1# show standby brief
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/0.10    10   110 P Active  local           10.0.10.3       10.0.10.1
Gi0/0.10    11   110 P Active  local           FE80::5200:FF:FE02:1
                                                               FE80::5:73FF:FEA0:B
```

```text
R1# show track 10
Track 10
  IP SLA 10 reachability
  Reachability is Down
    3 changes, last change 00:00:12
  Delay up 30 secs, down 10 secs
  Latest operation return code: Timeout
  Tracked by:
    HSRP GigabitEthernet0/0.10 10
    HSRP GigabitEthernet0/0.10 11
    VRRPv3 GigabitEthernet0/0.20 IPv4 group 20
    VRRPv3 GigabitEthernet0/0.20 IPv6 group 20
```

```text
R2# show vrrp brief
  Interface          Grp  A-F Pri  Time Own Pre State   Master addr/Group addr
  Gi0/0.20            20 IPv4 110     0  N   Y  MASTER  10.0.20.3(local) 10.0.20.1
  Gi0/0.20            20 IPv6 110     0  N   Y  MASTER  FE80::5200:FF:FE03:1(local) FE80::20
```

```text
pc1:~$ ip -6 route show default
default via fe80::5:73ff:fea0:b dev eth0 proto ra metric 1024 expires 1795sec hoplimit 64 pref medium
```

## 11. Troubleshooting Scenarios

Answer key for the start state:

| # | Device | Root cause | Symptom | Fix |
|---|---|---|---|---|
| 1 | R2 | No MD5 authentication on HSRP group 10 | Two active routers for IPv4 on VLAN 10 | `standby 10 authentication md5 key-chain KC-HSRP` |
| 2 | R2 | VRRP IPv4 configured as group 21 | Two masters, two virtual MACs for 10.0.20.1 | Use group 20 for both address families |
| 3 | R1 | `standby 10 track 10 decrement 5` | Priority 105 after failure, no failover | Decrement 20 |
| 4 | R1 | IP SLA probe not pinned to the uplink | Far-end failure not detected | Pinned /32 static route plus Null0 floating route |
| 5 | R1 | No preemption on HSRP group 11 | IPv6 gateway stays on R2 after recovery | `standby 11 preempt delay minimum 60` |

**Extra scenario — VRRP address owner**

- *Break it:* on R2 change the VRRP IPv4 address to 10.0.20.3 (R2's real address).
- *Symptoms:* `show vrrp` shows R2 as owner with priority 255; tracking cannot lower an owner's priority, so the voice VLAN never fails over on an uplink failure.
- *Fix:* use a dedicated virtual address (10.0.20.1) when tracking must be able to move the role.

## 12. Final Solution

VLAN 10: HSRPv2 groups 10 (IPv4) and 11 (IPv6 autoconfig link-local), MD5 key chain KC-HSRP, R1 priority 110 with tracking decrement 20 and 60 s preemption delay.
VLAN 20: VRRPv3 group 20 for IPv4 and IPv6 (fe80::20 primary + 2001:db8:20::1), R2 priority 110. Each router tracks IP SLA 10 towards R3 Lo0, pinned to its own
uplink by a /32 static route with a Null0 floating backup.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Authentication, version and group mismatches all fail the same way: each router stops hearing the other and becomes active/master.
- The tracking decrement must bring the active router **below** the standby's priority, and the standby must be allowed to preempt.
- Interface tracking only sees local line protocol. IP SLA sees the path — but only if the probe cannot take a detour; pin it with a /32 static route and a Null0 floating route.
- IPv6 FHRP: HSRPv2 group with `ipv6 autoconfig` advertises a virtual link-local router in RAs; VRRPv3 needs a link-local primary address.
- Preemption delay lets routing converge before traffic returns; IPv4 and IPv6 groups each need their own preemption and tracking settings.

> **ملاحظة:** تتبع الواجهة (interface tracking) لا يرى إلا حالة الرابط المحلي؛ أما IP SLA فيختبر المسار فعلياً، بشرط تثبيت مسار المسبار (probe) على الرابط المراد مراقبته حتى لا يلتف عبر الراوتر الآخر.

## 14. Cleanup and Reset

1. `no shutdown` every interface shut during the tasks (R1 Gi0/1, R3 Gi0/1); remove the temporary `track 20`; `undebug all`.
2. Remove FHRP and probes: `no standby 10`, `no standby 11`, `no vrrp 20 address-family ipv4`, `no vrrp 20 address-family ipv6`, `no track 10`, `no ip sla 10`, the two static /32 routes and `no key chain KC-HSRP`.
3. To repeat the hunt: `write erase`, reload without saving and paste the `configs/initial` files; on PC1 `sudo ip addr flush dev eth0`.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/07-first-hop-redundancy/labs/encor-lab-07-03-fhrp-ipsla-dual-stack-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
