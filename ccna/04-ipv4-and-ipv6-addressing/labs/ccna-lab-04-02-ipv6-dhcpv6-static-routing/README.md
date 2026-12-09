# Lab 04-02 — IPv6 Addressing Plan with Stateless and Stateful DHCPv6 and Static Routes

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-04-02-ipv6-dhcpv6-static-routing` |
| Track / Module | CCNA — [04 IPv4 and IPv6 Addressing](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (5 nodes: fits CML-Free) |
| Requirements | 3 x Cisco IOSv 15.9 (CML licence or own image; CML-Free uses IOL) or free Packet Tracer; free Debian/Ubuntu hosts with a DHCPv6 client — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.8, 1.9, 1.10, 3.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Write an IPv6 addressing plan for a company: one /48 per site, one /64 per segment, /64 (or /127) per point-to-point link, /128 loopbacks.
- Choose and configure the three host-configuration methods by setting the Router Advertisement flags: SLAAC only, SLAAC + **stateless** DHCPv6 (O flag), **stateful** DHCPv6 (M flag, autoconfiguration off).
- Verify on the client what came from the RA (prefix, default gateway) and what came from DHCPv6 (address, DNS, domain).
- Configure every IPv6 static route type: recursive, fully specified (link-local next hop), host (/128) and default (::/0), and aggregate several site prefixes toward a provider.

## 2. Scenario

The company from Lab 04-01 is turning on IPv6 for real. The architect has decided:

- **HQ** users keep SLAAC (laptops, phones, Linux) but must receive the internal DNS server and
  domain name — so HQ uses SLAAC + stateless DHCPv6.
- **Branch 1** hosts must be traceable to an address assigned by the network team (audit
  requirement), so the branch uses stateful DHCPv6 only and SLAAC is disabled.
- Routing is static for now (OSPF arrives in Module 10). The provider will route one aggregate
  covering the company's eight possible site prefixes.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| HQ-R1 | HQ router, stateless DHCPv6 server | Cisco IOSv 15.9 | ISR 4331 | 1 |
| BR1-R1 | Branch router, stateful DHCPv6 server | Cisco IOSv 15.9 | ISR 4331 | 1 |
| ISP | Simulated provider | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC1, PC2 | Clients | Debian/Ubuntu container or VM with a DHCPv6 client | PC-PT | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (3 instances) — licensed Cisco image, included with CML; CML-Free substitutes IOL. Free alternative: Packet Tracer 8.x.
- Linux clients (free): Debian/Ubuntu with `isc-dhcp-client` (`dhclient`) or `dhcpcd`. Recent Ubuntu releases may not ship `dhclient` by default; install `isc-dhcp-client` or use `dhcpcd -6`. VPCS is **not** suitable here: it supports SLAAC but not DHCPv6 options. A Windows 10/11 evaluation VM is an alternative client: Windows follows the M/O flags automatically.
- 5 nodes — fits CML-Free.

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0`–`Gi0/0/2` = Gi0/0–Gi0/2. On PC-PT choose
> *IPv6 Configuration → Automatic* (it follows the RA flags) and check the DNS field.
> Older Packet Tracer releases do not support `ipv6 nd prefix ... no-autoconfig`; use 8.x.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>SLAAC + stateless DHCPv6"] -- "eth0 — 2001:db8:0:10::/64 — Gi0/0" --- HQ["HQ-R1<br/>Lo0 2001:db8::1/128"]
    HQ -- "Gi0/1 ::1 — 2001:db8:ffff:1::/64 — ::2 Gi0/1" --- BR1["BR1-R1<br/>Lo0 2001:db8::2/128"]
    BR1 -- "Gi0/0 — 2001:db8:1:10::/64 — eth0" --- PC2["PC2<br/>stateful DHCPv6"]
    HQ -- "Gi0/2 ::2 — 2001:db8:ffff:2::/64 — ::1 Gi0/0" --- ISP["ISP<br/>Lo0 2001:db8:f000::1/128"]
```

## 5. IP Addressing Table

### Addressing plan

| Prefix | Use | Rule |
|---|---|---|
| 2001:db8::/45 | Company aggregate (sites 0–7) | Announced to the ISP |
| 2001:db8:0::/48 | HQ site (site 0) | `2001:db8:<site>::/48` |
| 2001:db8:0:10::/64 | HQ users (VLAN 10) | `2001:db8:<site>:<vlan>::/64` |
| 2001:db8:0:100::/64 | HQ servers (VLAN 100) — DNS server ::53 planned | reserved |
| 2001:db8:1::/48 | Branch 1 site | |
| 2001:db8:1:10::/64 | Branch 1 users | |
| 2001:db8::<n>/128 | Router loopbacks | inside the HQ /48 |
| 2001:db8:ffff:<n>::/64 | Point-to-point links | outside the site aggregate |
| 2001:db8:f000::1/128 | Simulated Internet host | provider space |

### Interface addresses

| Device | Interface | IPv6 address | Link-local | Description |
|---|---|---|---|---|
| HQ-R1 | Gi0/0 | 2001:db8:0:10::1/64 | fe80::1 | HQ users |
| HQ-R1 | Gi0/1 | 2001:db8:ffff:1::1/64 | fe80::1 | To BR1-R1 |
| HQ-R1 | Gi0/2 | 2001:db8:ffff:2::2/64 | fe80::1 | To ISP |
| HQ-R1 | Lo0 | 2001:db8::1/128 | — | Router ID |
| BR1-R1 | Gi0/0 | 2001:db8:1:10::1/64 | fe80::1 | Branch users |
| BR1-R1 | Gi0/1 | 2001:db8:ffff:1::2/64 | fe80::2 | To HQ-R1 |
| BR1-R1 | Lo0 | 2001:db8::2/128 | — | Router ID |
| ISP | Gi0/0 | 2001:db8:ffff:2::1/64 | fe80::ff | To customer |
| ISP | Lo0 | 2001:db8:f000::1/128 | — | Internet test host |
| PC1 | eth0 | SLAAC in 2001:db8:0:10::/64 | EUI-64 or random | DNS/domain from DHCPv6; gateway fe80::1 from RA |
| PC2 | eth0 | DHCPv6 lease from 2001:db8:1:10::/64 | EUI-64 or random | Gateway fe80::1 from RA |

This lab is IPv6-only; IPv4 is covered in Lab 04-01 and the dual-stack troubleshooting of Lab 04-03.

### RA flags per segment

| Segment | M flag | O flag | Prefix A flag | Host result |
|---|---|---|---|---|
| HQ users | 0 | **1** | 1 | SLAAC address + DNS/domain from stateless DHCPv6 |
| Branch users | **1** | 0 (implied by M) | **0** (`no-autoconfig`) | Address + DNS from stateful DHCPv6 only |
| Default (Lab 04-01) | 0 | 0 | 1 | SLAAC only, no DNS (unless RDNSS) |

The default gateway is **never** delivered by DHCPv6: it always comes from the RA source
(the router's link-local address).

## 6. VLAN Table

Not applicable — each router interface is a single routed segment (VLAN numbers appear only
in the addressing plan to keep the `<vlan>` nibble consistent with later labs).

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Start from blank routers. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing and routing on all routers.**

```text
ipv6 unicast-routing
interface GigabitEthernet0/1
 ipv6 address FE80::1 link-local
 ipv6 address 2001:DB8:FFFF:1::1/64
 no shutdown
```

Without `ipv6 unicast-routing` a router neither forwards IPv6 nor sends Router Advertisements.

**Task 2 — HQ: SLAAC + stateless DHCPv6.**

```text
ipv6 dhcp pool HQ-STATELESS
 dns-server 2001:DB8:0:100::53
 domain-name lab.example.com
interface GigabitEthernet0/0
 ipv6 address 2001:DB8:0:10::1/64
 ipv6 nd other-config-flag
 ipv6 dhcp server HQ-STATELESS
```

The O flag tells hosts "build your own address, then ask DHCPv6 for other settings". The pool has
no `address prefix`, so the server answers Information-Request messages only.

**Task 3 — Branch: stateful DHCPv6, SLAAC off.**

```text
ipv6 dhcp pool BR1-STATEFUL
 address prefix 2001:DB8:1:10::/64
 dns-server 2001:DB8:0:100::53
 domain-name lab.example.com
interface GigabitEthernet0/0
 ipv6 address 2001:DB8:1:10::1/64
 ipv6 nd managed-config-flag
 ipv6 nd prefix 2001:DB8:1:10::/64 2592000 604800 no-autoconfig
 ipv6 dhcp server BR1-STATEFUL
```

The M flag tells hosts to obtain addresses from DHCPv6. Clearing the A flag on the prefix
(`no-autoconfig`) stops hosts from *also* creating a SLAAC address; the prefix is still advertised
as on-link. Lifetimes are 30 days valid / 7 days preferred (the IOS defaults, written explicitly).

**Task 4 — Static routes.**

```text
HQ-R1(config)# ipv6 route 2001:DB8:1::/48 2001:DB8:FFFF:1::2 name BR1-SITE
HQ-R1(config)# ipv6 route 2001:DB8::2/128 GigabitEthernet0/1 FE80::2 name BR1-LOOPBACK
HQ-R1(config)# ipv6 route ::/0 GigabitEthernet0/2 FE80::FF name ISP-DEFAULT
BR1-R1(config)# ipv6 route ::/0 2001:DB8:FFFF:1::1 name HQ-DEFAULT
ISP(config)# ipv6 route 2001:DB8::/45 2001:DB8:FFFF:2::2 name CUSTOMER-SITES
```

| Route | Type | Why |
|---|---|---|
| 2001:db8:1::/48 via 2001:db8:ffff:1::2 | Recursive | The router resolves the next hop through the connected /64 |
| 2001:db8::2/128 via Gi0/1 fe80::2 | Fully specified host route | A link-local next hop is only unique per link, so the interface is mandatory. Needed because the loopback lives inside the HQ /48 |
| ::/0 via Gi0/2 fe80::ff | Fully specified default | Survives renumbering of the provider link's global prefix |
| 2001:db8::/45 at the ISP | Aggregate | Covers 2001:db8:0::/48 – 2001:db8:7::/48 with one route |

**Task 5 — Clients.** On PC1 (stateless):

```bash
sudo sysctl -w net.ipv6.conf.eth0.accept_ra=1
sudo ip link set eth0 up
sudo dhclient -6 -S -v eth0        # -S = information-request only (stateless)
ip -6 address show dev eth0
ip -6 route show default
cat /etc/resolv.conf
```

On PC2 (stateful):

```bash
sudo ip link set eth0 up
sudo dhclient -6 -v eth0           # Solicit/Advertise/Request/Reply
ip -6 address show dev eth0
```

With `dhcpcd` the equivalents are `dhcpcd -6 eth0` (it follows the M/O flags automatically).

**Task 6 — Watch the exchange (optional).** Capture on the PC1 and PC2 links: RS/RA (ICMPv6
133/134), then DHCPv6 on UDP 546 (client) / 547 (server) to `ff02::1:2`. Stateless shows
Information-Request/Reply; stateful shows Solicit/Advertise/Request/Reply.

## 9. Verification

| Command | What it proves |
|---|---|
| `show ipv6 interface Gi0/0` on HQ-R1 | *Hosts use stateless autoconfig for addresses* and *Hosts use DHCP to obtain other configuration* (O flag) |
| `show ipv6 interface Gi0/0` on BR1-R1 | *Hosts use DHCP to obtain routable addresses* (M flag) |
| `show ipv6 dhcp pool` | Pools, DNS server, active clients (stateful pool shows bindings) |
| `show ipv6 dhcp binding` on BR1-R1 | PC2's DUID, IAID and leased address |
| `show ipv6 dhcp interface` | Which pool serves which interface |
| `show ipv6 route static` | All five route types present |
| PC1 `ip -6 addr` / `cat /etc/resolv.conf` | SLAAC GUA in 2001:db8:0:10::/64, DNS 2001:db8:0:100::53, search lab.example.com |
| PC2 `ip -6 addr` | Exactly one GUA (the DHCPv6 lease, /128), no SLAAC address |
| PC1 `ping 2001:db8:1:10:...` (PC2) and `ping 2001:db8:f000::1` | End-to-end IPv6 to branch and Internet |
| BR1-R1 `ping 2001:db8::1 source Loopback0` | Host route and recursive default work |

## 10. Expected Output

Representative output (addresses, DUIDs and timers will differ):

```text
BR1-R1# show ipv6 dhcp binding
Client: FE80::5054:FF:FE12:3402
  DUID: 000100012D3C4A1B52540012340200
  Username : unassigned
  VRF : default
  IA NA: IA ID 0x00030001, T1 43200, T2 69120
    Address: 2001:DB8:1:10:1C4F:7A21:93B0:5E66
            preferred lifetime 86400, valid lifetime 172800
            expires at Dec 11 2026 10:21 AM (172791 seconds)
```

```text
HQ-R1# show ipv6 interface GigabitEthernet0/0 | include Hosts|ND advert
  ND advertised reachable time is 0 (unspecified)
  ND advertised retransmit interval is 0 (unspecified)
  ND router advertisements are sent every 200 seconds
  Hosts use stateless autoconfig for addresses.
  Hosts use DHCP to obtain other configuration.
```

```text
HQ-R1# show ipv6 route static
S   ::/0 [1/0]
     via FE80::FF, GigabitEthernet0/2
S   2001:DB8::2/128 [1/0]
     via FE80::2, GigabitEthernet0/1
S   2001:DB8:1::/48 [1/0]
     via 2001:DB8:FFFF:1::2
```

```text
PC2$ ip -6 address show dev eth0
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500
    inet6 2001:db8:1:10:1c4f:7a21:93b0:5e66/128 scope global dynamic
    inet6 fe80::5054:ff:fe12:3402/64 scope link
```

The DHCPv6 address appears as a /128: the on-link /64 comes from the RA prefix information.

## 11. Troubleshooting Scenarios

**Fault A — Clients have an address but no DNS (O flag missing)**

- *Break it:* on HQ-R1 Gi0/0 `no ipv6 nd other-config-flag`.
- *Symptoms:* PC1 still has a SLAAC address and pings by address work, but names do not resolve;
  `dhclient -6 -S` is never triggered by OS network managers that follow the flags.
- *Diagnose:* `show ipv6 interface Gi0/0` lacks *Hosts use DHCP to obtain other configuration*; a
  capture of the RA shows O = 0.
- *Fix:* `ipv6 nd other-config-flag`.

**Fault B — Branch hosts get two global addresses (A flag left on)**

- *Break it:* on BR1-R1 Gi0/0 `no ipv6 nd prefix 2001:DB8:1:10::/64`.
- *Symptoms:* PC2 has a DHCPv6 address **and** a SLAAC address; the audit team cannot map traffic to
  leases because the host prefers its SLAAC or temporary address for outgoing connections.
- *Diagnose:* `ip -6 addr` shows two GUAs; the RA prefix option has A = 1.
- *Fix:* restore `ipv6 nd prefix 2001:DB8:1:10::/64 2592000 604800 no-autoconfig`.

**Fault C — Link-local next hop without an interface**

- *Break it:* on HQ-R1 try `ipv6 route 2001:DB8::2/128 FE80::2`.
- *Symptoms:* IOS rejects the command (the exact wording varies by release, for example
  `% Interface has to be specified for a link-local nexthop`); the loopback stays unreachable.
- *Root cause:* every interface has its own fe80::/10 space, so a link-local address alone is ambiguous.
- *Fix:* `ipv6 route 2001:DB8::2/128 GigabitEthernet0/1 FE80::2`.

**Fault D — Branch unreachable from the Internet**

- *Break it:* on ISP replace the aggregate with `ipv6 route 2001:DB8::/48 2001:DB8:FFFF:2::2`.
- *Symptoms:* HQ hosts reach 2001:db8:f000::1, branch hosts do not (one-way: requests arrive, replies
  are dropped at the ISP).
- *Diagnose:* `show ipv6 route 2001:DB8:1:10::1` on ISP — no match. A /48 covers only site 0.
- *Fix:* restore the /45 aggregate (2001:db8:0000:: – 2001:db8:0007:ffff…).

## 12. Final Solution

HQ-R1 serves SLAAC + stateless DHCPv6 (O flag, pool without addresses) on the HQ LAN; BR1-R1
serves stateful DHCPv6 (M flag, prefix with `no-autoconfig`, pool with `address prefix`). Static
routing uses a recursive site route, a fully specified host route for the branch loopback, a
fully specified default route to the ISP, a recursive default at the branch and a /45 aggregate
at the ISP. Configs: [HQ-R1](configs/final/HQ-R1.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) ·
[ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- RA flags decide the host behaviour: A (prefix) = SLAAC, O = stateless DHCPv6 for options, M = stateful DHCPv6 for addresses. Hosts are free to ignore them, so verify on each OS family.
- DHCPv6 never provides the default gateway — if RAs are missing, DHCPv6 alone leaves hosts with no route off the link.
- A /48 per site and a /64 per segment make the plan readable and summarizable on nibble boundaries; aggregate site prefixes toward the provider.
- Fully specified routes with link-local next hops survive renumbering; recursive routes are simpler to read. Both are valid; link-local next hops always need the exit interface.
- Put loopbacks and point-to-point prefixes in deliberately chosen blocks, or host routes become necessary (as for 2001:db8::2/128 here).

### References

- RFC 4861 — Neighbor Discovery for IPv6 (RA flags): <https://www.rfc-editor.org/rfc/rfc4861>
- RFC 8415 — Dynamic Host Configuration Protocol for IPv6: <https://www.rfc-editor.org/rfc/rfc8415>
- Cisco — IPv6 Addressing and Basic Connectivity / DHCPv6 configuration guides (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipv6_basic/configuration/15-mt/ip6b-15-mt-book.html>

## 14. Cleanup and Reset

1. **Release leases on the clients:** `sudo dhclient -6 -r eth0` on PC2 (PC1 holds no lease, only the stateless options),
   then `sudo ip -6 address flush dev eth0 scope global`. On BR1-R1 `clear ipv6 dhcp binding *` removes
   the server-side bindings.
2. **Reset the routers.** This lab starts from blank routers: on HQ-R1, BR1-R1 and ISP run `write erase`
   and `reload` (answer `no` to *Save?*).
3. **Emulator project.** GNS3: delete the project (GUI or *Delete* in `python3 tools/gns3_launcher.py`)
   or rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`.
   Linux containers keep no state after deletion; for VMs revert to the clean snapshot. CML: stop, wipe
   and delete the lab. Packet Tracer: close without saving.
