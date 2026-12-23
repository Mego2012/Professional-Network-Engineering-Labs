# Lab 09-04 — Branch Edge and Access Tickets: uRPF, IPv6 First-Hop Security and DHCP Relay

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-09-04-urpf-ipv6-fhs-dhcp-troubleshooting` |
| Track / Module | CCNP ENARSI — [09 Infrastructure Services and Security](../../README.md) |
| Level | Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M, IOSvL2 15.2, Ubuntu) |
| Requirements | 3 × IOSv, 1 × IOSvL2, Ubuntu host with thc-ipv6 (free); 5 nodes, exactly the CML-Free limit |
| Exam mapping | ENARSI 300-410 v1.1 — 3.2.c, 3.4, 4.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (3.2.c uRPF, 3.4 IPv6 first-hop security, 4.4 DHCPv4/DHCPv6)

## 1. Objective

- Diagnose uRPF drops: strict mode without `allow-default` at a single-homed edge, and strict mode on an asymmetric path.
- Choose the right uRPF mode per interface (strict + `allow-default` at the edge, loose internally) and justify it.
- Troubleshoot DHCPv4 relay, server pools and options (default router, DNS, option 42 NTP, option 150 TFTP).
- Troubleshoot stateful DHCPv6 through a relay, including the RA M/O flags and the `no-autoconfig` prefix option.
- Troubleshoot DHCP snooping trust and IPv6 RA guard / DHCPv6 guard roles on an access switch.
- Prove that RA guard drops a rogue router advertisement sent from a user port.

## 2. Scenario

The branch was migrated from an old router last night. R2 now connects the branch to HQ over two links (A and B)
and to the Internet. Branch clients must receive IPv4 and IPv6 addresses from the central server R1 (10.0.0.1 /
2001:db8:ffff:12::1). The security baseline requires uRPF on every routed interface of R2 and first-hop security on
the access switch. This morning:

| Ticket | Text |
|---|---|
| 1 | Nobody at the branch (and not even R2 itself when sourcing from its loopback) can reach Internet host 198.51.100.1. |
| 2 | Branch clients get no IPv4 address. |
| 3 | Once they get one, they cannot leave their own subnet. |
| 4 | Branch clients have no global IPv6 address and no IPv6 default route. |
| 5 | Security wants proof that a user cannot inject router advertisements. |

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ISP | Provider; Lo0 198.51.100.1 = Internet host | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| R1 | HQ router; DHCPv4 + DHCPv6 server | IOSv 15.9(3)M | 1 |
| R2 | Branch router; uRPF, DHCP relay | IOSv 15.9(3)M | 1 |
| SW1 | Access switch; DHCP snooping, RA guard, DHCPv6 guard | IOSvL2 15.2 (CML-Free: IOL-L2) | 1 |
| HOST1 | Ubuntu client and rogue-RA source | Ubuntu 22.04/24.04 (free) | 1 |

HOST1 packages: `sudo apt install isc-dhcp-client thc-ipv6 tcpdump` (Ubuntu names the thc-ipv6 tools `atk6-*`).

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>Lo0 198.51.100.1"] -- "Gi0/0 203.0.113.0/30 Gi0/2<br/>uRPF strict + allow-default" --- R2
    R1["R1 HQ<br/>Lo0 10.0.0.1 / 2001:db8::1<br/>Lo100 10.0.100.0/24<br/>DHCPv4 + DHCPv6 server"] -- "Gi0/0 link A 10.255.12.0/30 Gi0/0" --- R2["R2 branch<br/>Lo0 10.1.0.1"]
    R1 -- "Gi0/1 link B 10.255.21.0/30 Gi0/1" --- R2
    R2 -- "Gi0/3 10.1.10.1/24<br/>2001:db8:1:10::1/64<br/>helper + DHCPv6 relay" --- SW1["SW1<br/>VLAN 10<br/>snooping, RA guard"]
    SW1 -- "Gi0/1" --- HOST1["HOST1<br/>DHCP client"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Notes |
|---|---|---|---|---|
| ISP | Lo0 / Gi0/0 | 198.51.100.1/32 / 203.0.113.1/30 | — | Static 10.0.0.0/8 → R2 |
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | DHCPv4 server, option 42 |
| R1 | Lo100 | 10.0.100.1/24 | 2001:db8:0:100::1/64 | Servers: DNS .53, TFTP .69 |
| R1 | Gi0/0 (link A) | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | DHCPv6 server pool BR1-V6 |
| R1 | Gi0/1 (link B) | 10.255.21.1/30 | — | |
| R2 | Lo0 | 10.1.0.1/32 | — | |
| R2 | Gi0/0 / Gi0/1 | 10.255.12.2/30 / 10.255.21.2/30 | 2001:db8:ffff:12::2/64 / — | uRPF loose |
| R2 | Gi0/2 | 203.0.113.2/30 | — | uRPF strict + allow-default |
| R2 | Gi0/3 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | Relay; M + O flags, no-autoconfig |
| SW1 | Vlan10 | 10.1.10.2/24 | — | Management |
| HOST1 | eth0 | DHCP (10.1.10.11–254) | DHCPv6 (2001:db8:1:10::/64) | |

| DHCP option | Value | Purpose |
|---|---|---|
| 3 default-router | 10.1.10.1 | Gateway |
| 6 / 15 | 10.0.100.53 / corp.example.com | DNS server / domain |
| 42 | 10.0.0.1 | NTP server |
| 150 | 10.0.100.69 | TFTP server for IP phones |
| DHCPv6 | 2001:db8:0:100::53, corp.example.com | DNS for IPv6 clients |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.1.10.0/24, 2001:db8:1:10::/64 | 10.1.10.1 (R2 Gi0/3) | SW1 Gi0/0 (uplink, trusted), Gi0/1 (HOST1) |
| 666 | BLACKHOLE | — | — | SW1 Gi0/2–3 (shutdown) |

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key.

## 8. Implementation Steps

**Task 1 — Load and baseline.** Paste `configs/initial/`. Check OSPF (`show ip ospf neighbor` on R1/R2: two
neighbors) and clear the uRPF counters so that every drop you see later is new: `clear ip traffic` on R2.

**Task 2 — Ticket 1 (edge uRPF).**

```text
R2# ping 198.51.100.1 source Loopback0
R2# show ip interface GigabitEthernet0/2 | include verify|drops
R2# show ip traffic | include RPF
R2# show ip route 198.51.100.1
```

Echo replies from 198.51.100.1 arrive on Gi0/2; the only route back to that source is the default route, which
uRPF ignores unless told otherwise, so every reply is counted as an RPF drop. Add `allow-default` (keep strict mode:
R2 is single-homed to the ISP, so strict cannot cause false drops there). Repeat the ping.

**Task 3 — Ticket 2, part 1 (uRPF on an asymmetric path).** On HOST1: `sudo dhclient -v eth0`. No offer arrives.
Work from the relay towards the server:

```text
R2# debug ip dhcp server packet        ! relay events are shown by this debug on IOS
R1# debug ip dhcp server packet
R2# show ip traffic | include RPF
R1# show ip route 10.1.10.0
R2# show ip route 10.0.0.1
R2# show ip interface GigabitEthernet0/0 | include verify|drops
```

R1 sends the OFFER towards the relay address 10.1.10.1 over link A (a forgotten static route), but R2's best path to
R1 is link B (Gi0/0 has cost 1000). Strict uRPF on Gi0/0 therefore drops R1's replies. Remove the stray static route
on R1 and restore the default OSPF cost on R2 Gi0/0; then change the internal links to loose mode
(`ip verify unicast source reachable-via any`) so that a future asymmetric path cannot cause the same outage.

**Task 4 — Ticket 2, part 2 (relay and snooping).** Repeat `dhclient`. Still nothing:

```text
R2# show running-config interface GigabitEthernet0/3 | include helper
R1# show ip dhcp server statistics
SW1# show ip dhcp snooping
SW1# show ip dhcp snooping statistics
```

Two independent faults: the helper points at 10.0.0.11, and SW1 does not trust its uplink, so even a correct OFFER
coming back through Gi0/0 is dropped by DHCP snooping (`untrusted port` drop counter). Fix the helper on R2 and add
`ip dhcp snooping trust` on SW1 Gi0/0. Repeat `dhclient -v eth0` and check `show ip dhcp snooping binding`.

**Task 5 — Ticket 3 (DHCP options).** HOST1 has an address but cannot reach 10.0.100.1:

```bash
ip route ; cat /etc/resolv.conf
sudo dhclient -v -r eth0 && sudo dhclient -v eth0
cat /var/lib/dhcp/dhclient.leases
```

```text
R1# show ip dhcp binding
R1# show running-config | section ip dhcp pool
```

The default router in the lease is 10.1.10.254. Correct option 3 on R1, renew the lease and confirm the lease file
also contains `ntp-servers 10.0.0.1` (option 42) and the option 150 value (dhclient shows unknown options as
`unknown-150`).

**Task 6 — Ticket 4 (DHCPv6 and RA flags).**

```bash
ip -6 addr show dev eth0 ; ip -6 route
sudo dhclient -6 -v eth0
```

```text
R2# show ipv6 interface GigabitEthernet0/3 | include hosts|DHCP|flag
R2# show ipv6 dhcp relay binding
R1# show ipv6 dhcp binding
R1# show ipv6 dhcp interface GigabitEthernet0/0
SW1# show ipv6 nd raguard policy RA-HOST
SW1# show ipv6 nd raguard policy RA-ROUTER
```

HOST1 has only a link-local address and no IPv6 default route. Two faults combine: (1) R2 advertises the prefix with
`no-autoconfig` (no SLAAC) but without the M flag, so the client is never told to use stateful DHCPv6
(`Hosts use stateless autoconfig for addresses`); (2) on SW1 the RA guard and DHCPv6 guard policies are swapped:
the uplink has the *host*/*client* roles, so R2's RAs and the DHCPv6 replies are dropped, while the user port has the
*router*/*server* roles. Add `ipv6 nd managed-config-flag` on R2 Gi0/3, swap the policies on SW1, then repeat
`dhclient -6`. HOST1 now has an address from 2001:db8:1:10::/64 and a default route via R2's link-local address.

**Task 7 — Ticket 5 (prove RA guard).** From HOST1 send rogue router advertisements:

```bash
sudo atk6-fake_router6 eth0 2001:db8:bad::/64
```

```text
R2# show ipv6 routers
SW1# show ipv6 nd raguard policy RA-HOST
```

With the corrected policies R2 lists only itself on Gi0/3 and no host adopts 2001:db8:bad::/64. Temporarily remove
`ipv6 nd raguard attach-policy RA-HOST` from Gi0/1, repeat the attack, and observe R2 listing HOST1's link-local
address as an on-link router. Re-attach the policy. Stop the tool with Ctrl+C.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `ping 198.51.100.1 source Loopback0` | R2 | Success; `show ip traffic \| include RPF` no longer increasing |
| `show ip interface Gi0/2 \| include verify` | R2 | `IP verify source reachable-via RX, allow default` |
| `show ip interface Gi0/0 \| include verify` | R2 | `IP verify source reachable-via ANY` |
| `show ip route 10.1.10.0` | R1 | OSPF route via both links (ECMP), no static |
| `show ip dhcp binding` | R1 | HOST1 lease from 10.1.10.0/24 |
| `show ip dhcp snooping binding` | SW1 | HOST1 MAC, IP, VLAN 10, Gi0/1 |
| `ip route` | HOST1 | `default via 10.1.10.1` |
| `show ipv6 interface Gi0/3 \| include hosts` | R2 | `Hosts use DHCP to obtain routable addresses.` |
| `show ipv6 dhcp binding` | R1 | HOST1 DUID with an IA_NA address from 2001:db8:1:10::/64 |
| `ip -6 addr` / `ip -6 route` | HOST1 | Global DHCPv6 address; `default via fe80::... dev eth0` |
| `show ipv6 nd raguard policy RA-HOST` | SW1 | Target Gi0/1 only |
| `show ipv6 routers` during the rogue-RA test | R2 | Only R2's own advertisements on Gi0/3 |

## 10. Expected Output

Representative output.

```text
R2# show ip traffic | include RPF
         0 no route, 214 unicast RPF, 0 forced drop
```

(Before Ticket 1 is fixed the `unicast RPF` counter increases by five for every `ping 198.51.100.1`.)

```text
R2# show ip interface GigabitEthernet0/2 | include verify|drops
  IP verify source reachable-via RX, allow default
   0 verification drops
   0 suppressed verification drops
```

```text
SW1# show ip dhcp snooping statistics
 Packets Forwarded                                     = 14
 Packets Dropped                                       = 6
 Packets Dropped From untrusted ports                  = 6
```

```text
R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address          Client-ID/              Lease expiration        Type
                    Hardware address/
                    User name
10.1.10.11          0152.5400.1a2b.3c       Dec 23 2026 06:12 PM    Automatic
```

```text
R2# show ipv6 interface GigabitEthernet0/3 | include hosts|DHCP
  ND advertised default router preference is Medium
  Hosts use DHCP to obtain routable addresses.
  Hosts use DHCP to obtain other configuration.
  DHCP relay destination 2001:DB8:FFFF:12::1
```

```text
R1# show ipv6 dhcp binding
Client: FE80::5054:FF:FE1A:2B3C
  DUID: 000100012E4F1A2B52540001A2B3
  Username : unassigned
  VRF : default
  IA NA: IA ID 0x1A2B3C4D, T1 43200, T2 69120
    Address: 2001:DB8:1:10:5D2E:91AB:3C4F:1E02
            preferred lifetime 86400, valid lifetime 172800
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial`.

| # | Device | Fault | Symptom / evidence | Fix |
|---|---|---|---|---|
| 1 | R2 | Gi0/2 `ip verify unicast source reachable-via rx` without `allow-default` | Internet replies dropped; `unicast RPF` counter | Add `allow-default` |
| 2 | R1 + R2 | Stray static `ip route 10.1.10.0 255.255.255.0 10.255.12.2` on R1, `ip ospf cost 1000` on R2 Gi0/0, strict uRPF on R2 Gi0/0 and Gi0/1 | DHCP OFFERs and all HQ→branch traffic dropped on link A | Remove static and cost; loose uRPF on internal links |
| 3 | R2 | `ip helper-address 10.0.0.11` | R1 never sees DISCOVERs (`show ip dhcp server statistics`) | `ip helper-address 10.0.0.1` |
| 4 | SW1 | Uplink Gi0/0 not `ip dhcp snooping trust` | Snooping drops server messages from an untrusted port | `ip dhcp snooping trust` on Gi0/0 |
| 5 | R1 | Pool `default-router 10.1.10.254` | Client has address but no working gateway | `default-router 10.1.10.1` |
| 6 | R2 | `ipv6 nd managed-config-flag` missing with `no-autoconfig` prefix | Client has link-local only; R2: hosts use stateless autoconfig | Add the M flag |
| 7 | SW1 | RA guard and DHCPv6 guard roles swapped between Gi0/0 and Gi0/1 | Legitimate RAs/DHCPv6 replies dropped; rogue RAs from Gi0/1 accepted | Router/server roles on the uplink, host/client roles on the user port |

**Extra drill.** Configure `ip verify unicast source reachable-via rx` (strict, no allow-default) on R2 Gi0/3 and
renew the DHCP lease on HOST1. DISCOVER messages have source 0.0.0.0 — does uRPF drop them? (IOS exempts
0.0.0.0 → 255.255.255.255 DHCP packets from the uRPF check; observe the counters to confirm.)

## 12. Final Solution

R2 runs strict uRPF with `allow-default` on the single-homed Internet edge and loose uRPF on both HQ links; R1 has no
static route to the branch so OSPF load-shares over both links. R2 relays DHCPv4 to 10.0.0.1 and DHCPv6 to
2001:db8:ffff:12::1, advertising the branch prefix with M and O flags and `no-autoconfig`. R1's pool hands out the
correct gateway, DNS, NTP (option 42) and TFTP (option 150) values and a stateful DHCPv6 address. SW1 trusts only its
uplink for DHCP snooping and attaches router/server roles to the uplink and host/client roles to the user port.
Final configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Strict uRPF needs symmetric routing and ignores the default route unless `allow-default` is set.
- Use strict mode at single-homed edges and loose mode where paths can be asymmetric.
- A stray static route can create asymmetry that only uRPF exposes.
- DHCP through a relay crosses four checkpoints: snooping trust, helper address, routing back to the giaddr, pool options.
- For stateful DHCPv6 the router's RA must set the M flag; `no-autoconfig` alone leaves hosts without an address.
- RA guard and DHCPv6 guard roles are per port: router/server on uplinks, host/client on user ports.

> **ملاحظة:** وضع uRPF الصارم (strict) يفترض أن مسار العودة يمر عبر الواجهة نفسها؛ أي مسار غير متماثل سيؤدي إلى إسقاط الحزم.

## 14. Cleanup and Reset

On HOST1 release the leases (`sudo dhclient -r eth0`, `sudo dhclient -6 -r eth0`) and make sure no `atk6-*` process
is still running (`pgrep -a atk6`). On R1 clear bindings (`clear ip dhcp binding *`, `clear ipv6 dhcp binding *`),
on SW1 `clear ip dhcp snooping binding *`, and `undebug all` everywhere. To repeat, `write erase` + `reload` (SW1:
also `delete vlan.dat`) and paste `configs/initial/`; otherwise stop, wipe and delete the CML lab (GNS3/EVE-NG:
delete the project).
