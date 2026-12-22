# Lab 14-10 — RA Guard Host and Router Policies Across a Two-Switch IPv6 Access Layer

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-10-ra-guard-router-policy-vlan` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 2 Intermediate — VLAN-wide and per-port policies, RA inspection and trunks between switches |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 ×2 and IOSv 15.9 (CML reference images; CML-Free uses IOL-L2/IOL-XE), 3 Ubuntu containers with `thc-ipv6` (free); 6 nodes — CML-Free variant in section 3 |
| Exam mapping | CCNA 200-301 v2.0 — 4.7.d |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Attach RA guard policies at VLAN level (`vlan configuration`) and at interface level, and predict which one applies
  to each port.
- Build a `device-role router` policy that inspects legitimate RAs: advertised prefixes, link-local source, hop limit
  and router preference.
- Handle RA guard on trunks between access switches without blocking the real router.
- Prove the design with a test matrix of legitimate, rogue and malformed-by-policy RAs, using host state and switch
  counters as evidence.

## 2. Scenario

After Lab 14-09 the security team wants RA guard on every access switch of the second floor, not port by port. The
floor has two access switches: SW1 connects to the router R1 (router-on-a-stick for VLANs 10 and 20) and SW2 hangs
off SW1 over a trunk. The requirements:

| # | Requirement |
|---|---|
| R1 | Every port in VLANs 10 and 20 is a host port by default — new ports need no extra configuration |
| R2 | Only R1 may advertise, only from its link-local address fe80::1, only the prefixes 2001:db8:0:10::/64 and 2001:db8:0:20::/64 |
| R3 | An RA that claims *High* router preference or a hop limit below 64 is suspicious and must be dropped |
| R4 | SW2 must not block RAs that SW1 has already inspected |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router-on-a-stick, IPv6 RA source | Cisco IOSv 15.9 | 1 |
| SW1 | Access switch connected to R1 | Cisco IOSvL2 15.2 | 1 |
| SW2 | Access switch behind SW1 | Cisco IOSvL2 15.2 | 1 |
| PC10, PC20 | Hosts in VLAN 10 and 20 | Ubuntu 22.04/24.04 container | 2 |
| ROGUE | Rogue router in VLAN 10 | Ubuntu 22.04/24.04 container with `thc-ipv6` | 1 |

**Requirements and licensing:** IOSv and IOSvL2 are Cisco reference platform images (CML; GNS3/EVE-NG need a legally
obtained copy). CML-Free substitutes IOL-XE and IOL-L2; if your L2 image rejects `ipv6 nd raguard policy`, use a CML
Catalyst 9000v node (IOS XE), where these commands are the same. Ubuntu and `thc-ipv6` are free. Packet Tracer has no
RA guard. The lab has **6 nodes**; on CML-Free remove PC20 and verify VLAN 20 from SW1 with
`interface Vlan20` → `ipv6 address autoconfig` and `show ipv6 routers`.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Gi0/0.10 2001:db8:0:10::1<br/>Gi0/0.20 2001:db8:0:20::1<br/>link-local fe80::1"] == "Gi0/0 — Gi0/0 trunk 10,20,99<br/>policy ROUTER-UPLINK" === SW1{{"SW1<br/>VLAN 10,20: HOSTS"}}
    SW1 == "Gi0/1 — Gi0/1 trunk 10,20,99<br/>SW2 side: UPLINK-TRUSTED" === SW2{{"SW2<br/>VLAN 10,20: HOSTS"}}
    SW1 -- "Gi0/2 VLAN 20" --- PC20["PC20<br/>10.0.20.11 + SLAAC"]
    SW2 -- "Gi0/2 VLAN 10" --- PC10["PC10<br/>10.0.10.11 + SLAAC"]
    SW2 -- "Gi0/3 VLAN 10" --- ROGUE["ROGUE<br/>10.0.10.66"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | 2001:db8:0:10::1/64, fe80::1 | VLAN 10 gateway |
| R1 | Gi0/0.20 | 10.0.20.1/24 | 2001:db8:0:20::1/64, fe80::1 | VLAN 20 gateway |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — (RAs suppressed) | Management gateway |
| SW1 | Vlan99 | 10.0.99.2/24 | — | Management |
| SW2 | Vlan99 | 10.0.99.3/24 | — | Management |
| PC10 | eth0 | 10.0.10.11/24 | SLAAC 2001:db8:0:10::/64 | VLAN 10 host |
| PC20 | eth0 | 10.0.20.11/24 | SLAAC 2001:db8:0:20::/64 | VLAN 20 host |
| ROGUE | eth0 | 10.0.10.66/24 | link-local only | Rogue router test host |

## 6. VLAN Table

| VLAN | Name | IPv4 / IPv6 subnet | Gateway | Ports | RA guard |
|---|---|---|---|---|---|
| 10 | USERS-A | 10.0.10.0/24, 2001:db8:0:10::/64 | 10.0.10.1, fe80::1 | SW2 Gi0/2–0/3, trunks | VLAN policy HOSTS |
| 20 | USERS-B | 10.0.20.0/24, 2001:db8:0:20::/64 | 10.0.20.1, fe80::1 | SW1 Gi0/2, trunks | VLAN policy HOSTS |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | trunks, SVIs | — |
| 666 | BLACKHOLE | — | — | unused ports | — |
| 999 | NATIVE-UNUSED | — | — | native VLAN of trunks | — |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Base network without RA guard.** Configure VLANs, trunks, access ports and SVIs on SW1/SW2 and the
sub-interfaces on R1 (final configs without any `raguard`, `prefix-list` or `RA-SOURCES` line). On the hosts set the
IPv4 address and enable RA processing (`sudo sysctl -w net.ipv6.conf.eth0.accept_ra=1`). Verify that PC10 and PC20
each have one SLAAC address in their own prefix and `ip -6 route show default` → `via fe80::1`. Run
`sudo atk6-fake_router6 eth0 2001:db8:bad:10::/64` on ROGUE for 30 s and record that PC10 learns a second default
router; then stop it and clean PC10 (`sudo ip -6 route flush default; sudo ip -6 addr flush dev eth0 scope global`).

**Task 2 — VLAN-wide host policy on both switches.** On SW1 **and** SW2:

```text
ipv6 nd raguard policy HOSTS
 device-role host
vlan configuration 10,20
 ipv6 nd raguard attach-policy HOSTS
```

Wait 60 seconds and flush both PCs as in Task 1. Record what happens: PC10 and PC20 get **no** RA at all. Explain why
before you continue — `show ipv6 nd raguard policy HOSTS` lists VLANs 10 and 20 as targets, so the trunk ports facing
R1 (SW1 Gi0/0) and SW1 (SW2 Gi0/1) are host ports too.

**Task 3 — Router policy on the router-facing port (SW1).** Translate requirements R2 and R3 into checks:

```text
ipv6 prefix-list RA-PREFIXES seq 10 permit 2001:DB8:0:10::/64
ipv6 prefix-list RA-PREFIXES seq 20 permit 2001:DB8:0:20::/64
ipv6 access-list RA-SOURCES
 permit ipv6 host FE80::1 any
ipv6 nd raguard policy ROUTER-UPLINK
 device-role router
 hop-limit minimum 64
 match ra prefix-list RA-PREFIXES
 match ipv6 access-list RA-SOURCES
 router-preference maximum medium
interface GigabitEthernet0/0
 ipv6 nd raguard attach-policy ROUTER-UPLINK
```

| Check | Requirement | RA dropped when |
|---|---|---|
| `device-role router` | R2 | — (allows RAs on this port) |
| `match ipv6 access-list RA-SOURCES` | R2 | Source is not fe80::1 |
| `match ra prefix-list RA-PREFIXES` | R2 | It advertises a prefix not in the list |
| `hop-limit minimum 64` | R3 | Advertised Cur Hop Limit is below 64 |
| `router-preference maximum medium` | R3 | Router preference is High |

The interface policy takes precedence over the VLAN policy on Gi0/0. PC20 (on SW1) should now get its RA; PC10 (on SW2)
still does not.

**Task 4 — Trusted policy on SW2's uplink.** RAs for VLAN 10 cross the SW1–SW2 trunk and arrive on SW2 Gi0/1, where the
VLAN-wide host policy drops them. Because SW1 already inspected them (requirement R4):

```text
ipv6 nd raguard policy UPLINK-TRUSTED
 device-role router
 trusted-port
interface GigabitEthernet0/1
 ipv6 nd raguard attach-policy UPLINK-TRUSTED
```

Do **not** do the same on SW1 Gi0/1: nothing legitimate advertises from SW2's direction, so the VLAN host policy there
adds a second line of defence. Verify PC10 now has a single default route via fe80::1.

**Task 5 — Run the test matrix.** For each test, start it, wait 60 s, record PC10/PC20 state and SW counters
(`show ipv6 snooping counters interface <port>`; IOS XE: `show device-tracking counters interface <port>`), then undo.

| # | Test | How | Expected result |
|---|---|---|---|
| T1 | Legitimate RA, both VLANs | Normal operation | PC10 and PC20 have one default route via fe80::1 |
| T2 | Rogue RA on a host port | ROGUE: `sudo atk6-fake_router6 eth0 2001:db8:bad:10::/64` | Dropped on SW2 Gi0/3; PC10 unchanged |
| T3 | Real router, wrong prefix | R1 Gi0/0.20: `ipv6 address 2001:DB8:BAD:20::1/64` | VLAN 20 RAs (now with two prefixes) dropped on SW1 Gi0/0; PC20 gets nothing new and the route ages out |
| T4 | Real router, High preference | R1 Gi0/0.10: `ipv6 nd router-preference High` | VLAN 10 RAs dropped on SW1 Gi0/0 |
| T5 | Real router, low hop limit | R1: `ipv6 hop-limit 32` (global) | RAs in both VLANs dropped (advertised hop limit 32 < 64) |
| T6 | Router with another link-local | R1 Gi0/0.10: `ipv6 address FE80::10 link-local` | VLAN 10 RAs dropped (source not in RA-SOURCES) |

Undo each change on R1 before the next test (`no ...`) and confirm T1 again. Keep the table with your results.

**Task 6 — Document the policy map.** Write a short table for the change record: for every port on SW1 and SW2, the
policy that applies (interface or VLAN), the device role, and why. Compare it with `show ipv6 nd raguard policy` on
both switches.

## 9. Verification

| Command | What it proves |
|---|---|
| `show ipv6 nd raguard policy` (SW1) | HOSTS on VLAN 10 and 20; ROUTER-UPLINK on Gi0/0 with its checks |
| `show ipv6 nd raguard policy` (SW2) | HOSTS on VLAN 10 and 20; UPLINK-TRUSTED on Gi0/1 |
| `show ipv6 prefix-list RA-PREFIXES` / `show ipv6 access-list RA-SOURCES` | The exact prefixes and source the router policy allows |
| `show ipv6 snooping counters interface Gi0/0` (SW1) during T3–T6 | RAs received and dropped on the router port |
| `show ipv6 snooping counters interface Gi0/3` (SW2) during T2 | Rogue RAs dropped |
| R1 `show ipv6 interface Gi0/0.10` | RA interval, hop limit, router preference actually advertised |
| PC10/PC20 `ip -6 route show default` | One default route via fe80::1 with medium preference |
| PC10 `ping -c3 <PC20 SLAAC address>` (read it with `ip -6 addr` on PC20) | Inter-VLAN IPv6 routing works with RA guard in place |

## 10. Expected Output

Representative output.

```text
SW1# show ipv6 nd raguard policy ROUTER-UPLINK
RA guard policy ROUTER-UPLINK configuration:
  device-role router
  hop-limit minimum 64
  router-preference maximum medium
  match ra prefix-list RA-PREFIXES
  match ipv6 access-list RA-SOURCES
Policy ROUTER-UPLINK is applied on the following targets:
Target               Type  Policy               Feature        Target range
Gi0/0                PORT  ROUTER-UPLINK        RA guard       vlan all

SW1# show ipv6 nd raguard policy HOSTS
RA guard policy HOSTS configuration:
  device-role host
Policy HOSTS is applied on the following targets:
Target               Type  Policy               Feature        Target range
vlan 10              VLAN  HOSTS                RA guard       vlan all
vlan 20              VLAN  HOSTS                RA guard       vlan all
```

```text
SW1# show ipv6 snooping counters interface GigabitEthernet0/0
Received messages on Gi0/0:
Protocol        Protocol message
NDP             RA[24] NS[6] NA[6]
Dropped messages on Gi0/0:
Feature  Protocol  Msg [Total dropped]
RA guard NDP       RA [4]
                   reason: Packet not authorized on port [0]
                           Prefix not authorized [2]
                           Router preference too high [2]
```

```text
pc10:~$ ip -6 route show default
default via fe80::1 dev eth0 proto ra metric 1024 expires 1789sec hoplimit 64 pref medium
```

The exact counter layout differs between IOS releases; what matters is that drops appear on the expected port with
the expected reason.

## 11. Troubleshooting Scenarios

**Fault A — Prefix list typo blocks the real router**

- *Break it:* SW1 `no ipv6 prefix-list RA-PREFIXES seq 10` then `ipv6 prefix-list RA-PREFIXES seq 10 permit 2001:DB8:0:1::/64`.
- *Symptoms:* VLAN 20 works; VLAN 10 hosts lose their IPv6 default route when its lifetime expires (or immediately
  after a flush); no rogue anywhere.
- *Diagnose:* SW1 counters on Gi0/0 show RAs dropped with *prefix not authorized*; compare `show ipv6 prefix-list
  RA-PREFIXES` with R1 `show ipv6 interface Gi0/0.10 | include subnet`.
- *Root cause:* the router policy allows only prefixes in the list; 2001:db8:0:1::/64 is not 2001:db8:0:10::/64.
- *Fix:* correct the entry. Always derive the list from the router's actual prefixes.

**Fault B — Trusted policy on the wrong switch port**

- *Break it:* SW2 `interface GigabitEthernet0/3` → `ipv6 nd raguard attach-policy UPLINK-TRUSTED`.
- *Symptoms:* test T2 now succeeds for the attacker: PC10 learns a second default router.
- *Diagnose:* `show ipv6 nd raguard policy UPLINK-TRUSTED` lists Gi0/3 as a target; `show running-config interface Gi0/3`.
- *Root cause:* an interface policy overrides the VLAN-wide host policy — a trusted policy on an access port re-opens it.
- *Fix:* `no ipv6 nd raguard attach-policy UPLINK-TRUSTED` on Gi0/3, then clean PC10.

**Fault C — VLAN missing from the VLAN configuration**

- *Break it:* SW2 `no vlan configuration 10,20`, then `vlan configuration 20` → `ipv6 nd raguard attach-policy HOSTS`.
- *Symptoms:* rogue RAs in VLAN 10 are no longer dropped on SW2; VLAN 20 is still protected.
- *Diagnose:* `show ipv6 nd raguard policy HOSTS` lists only vlan 20.
- *Fix:* restore `vlan configuration 10,20` with the attachment. Add new user VLANs to the list as part of the VLAN
  creation checklist.

## 12. Final Solution

Both switches attach `HOSTS` (device-role host) to VLANs 10 and 20, so every new port is protected by default. SW1's
router port carries `ROUTER-UPLINK`, which allows only RAs from fe80::1 with the two approved prefixes, hop limit ≥ 64
and router preference ≤ medium. SW2's uplink carries `UPLINK-TRUSTED`, because SW1 already inspected those RAs.
Configs: [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg) · [SW2](configs/final/SW2.cfg).

## 13. Lessons Learned

- A VLAN-wide host policy is the safest default, but it also covers trunks and router ports — every router-facing or
  upstream port needs an explicit interface policy.
- A router policy is a filter on content: source, prefixes, hop limit and preference catch a misconfigured legitimate
  router as well as a spoofed one.
- Inspect once, at the edge closest to the router; trust that inspection on the path downstream and keep host
  policies everywhere else.
- Prove the design with a written test matrix — counters and host state are evidence, configuration is not.

### References

- Cisco — IPv6 First-Hop Security Configuration Guide, IPv6 RA Guard: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipv6_fhsec/configuration/xe-16/ip6f-xe-16-book.html>
- RFC 6105 — IPv6 Router Advertisement Guard: <https://www.rfc-editor.org/rfc/rfc6105>
- RFC 4191 — Default Router Preferences and More-Specific Routes: <https://www.rfc-editor.org/rfc/rfc4191>

## 14. Cleanup and Reset

1. **Undo test changes on R1** if any remain (`no ipv6 nd router-preference High`, `no ipv6 hop-limit 32`, remove extra
   addresses) and stop `atk6-fake_router6` on ROGUE.
2. **Remove RA guard** on SW1/SW2: `no vlan configuration 10,20`, `no ipv6 nd raguard policy HOSTS`,
   `no ipv6 nd raguard policy ROUTER-UPLINK` / `UPLINK-TRUSTED`, `no ipv6 prefix-list RA-PREFIXES`,
   `no ipv6 access-list RA-SOURCES`.
3. **Or reset completely:** `write erase`, `delete flash:vlan.dat`, `reload` on both switches; `write erase`, `reload` on R1.
4. **Hosts:** `sudo ip addr flush dev eth0; sudo ip -6 route flush default`, or restart the containers.
5. **Emulator project:** delete the GNS3/EVE-NG project or wipe and delete the CML lab.
