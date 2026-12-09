# Lab 01-02 — Branch Office with Two Subnets, Local DNS and Network Documentation

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-02-branch-two-subnets-dns` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (6 nodes: above CML-Free) |
| Requirements | 2 x Cisco IOSv 15.9 + 2 x IOSvL2 15.2 (CML licence or own images) or free Packet Tracer; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.1, 1.2, 1.10, 2.3, 4.2, 4.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Build a branch with **two** routed LANs (staff and servers) behind one router, and explain why hosts in different subnets need the default gateway while hosts in the same subnet do not.
- Manage Layer 2 switches from another subnet: management address, `ip default-gateway`, SSH, name server.
- Provide local name resolution from the router's host table (`ip dns server` + `ip host`) and use names from hosts and network devices.
- Synchronise device clocks with NTP so that log timestamps can be correlated.
- Produce standard network documentation — device inventory, port/cabling map, IP plan and a diagram — using CDP, LLDP and `show` commands rather than memory.

## 2. Scenario

The accounting firm from Lab 01-01 opens **Branch 1**. Besides staff PCs, the branch hosts a
small file server, which must sit in its own subnet so that later labs can filter access to it.
There is no Windows domain or DNS server at the branch yet, but staff should reach the server as
`files.branch.example.com`. The firm's auditor requires a documentation pack for every site: an
inventory with serial numbers and software versions, a port map, an IP plan and a diagram — all
verifiable against the running network.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Branch router, DNS server | Cisco IOSv 15.9 | ISR 4331 | 1 |
| ISP | Simulated provider, NTP master | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | Staff LAN switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| SW2 | Server LAN switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1 | Staff PC | VPCS | PC-PT | 1 |
| SRV1 | File server (placeholder host) | VPCS | Server-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (2) and IOSvL2 15.2 (2) — licensed Cisco images, included with CML; CML-Free substitutes IOL/IOL-L2. Free alternative: Packet Tracer 8.x.
- VPCS — free; it supports `ip dns` and pinging by name.
- **6 nodes:** above the CML-Free limit of 5. On CML-Free, omit SW2 and connect SRV1 directly to R1 Gi0/2 (the switch-management tasks then apply to SW1 only).

> **Packet Tracer mapping:** ISR 4331 has `Gi0/0/0`–`Gi0/0/2`: use Gi0/0/0 = staff LAN, Gi0/0/1 = ISP,
> Gi0/0/2 = server LAN. On the 2960 the uplink is `Gi0/1` and hosts are on `Fa0/x`. Packet Tracer's router
> DNS server support is limited; if `ip dns server` is rejected, enable the DNS service on Server-PT and
> point the PCs to it instead.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.10.11"] -- "eth0 — Gi0/1" --- SW1["SW1<br/>mgmt 192.168.10.2"]
    SW1 -- "Gi0/0 — Gi0/0<br/>STAFF 192.168.10.0/24" --- R1["R1<br/>DNS server"]
    R1 -- "Gi0/2 — Gi0/0<br/>SERVERS 192.168.20.0/24" --- SW2["SW2<br/>mgmt 192.168.20.2"]
    SW2 -- "Gi0/1 — eth0" --- SRV1["SRV1<br/>192.168.20.10<br/>files.branch.example.com"]
    R1 -- "Gi0/1 .2 — Gi0/0 .1<br/>203.0.113.0/30<br/>CDP off, LLDP on" --- ISP["ISP<br/>Lo0 198.51.100.1<br/>NTP master"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | 192.168.10.1/24 | — | — | Staff LAN gateway |
| R1 | Gi0/2 | 192.168.20.1/24 | — | — | Server LAN gateway |
| R1 | Gi0/1 | 203.0.113.2/30 | 203.0.113.1 (default route) | — | WAN |
| ISP | Gi0/0 | 203.0.113.1/30 | — | — | Hand-off |
| ISP | Lo0 | 198.51.100.1/32 | — | — | `test.isp.example.net` |
| SW1 | Vlan1 | 192.168.10.2/24 | 192.168.10.1 | 192.168.10.1 | Switch management |
| SW2 | Vlan1 | 192.168.20.2/24 | 192.168.20.1 | 192.168.20.1 | Switch management |
| PC1 | eth0 | 192.168.10.11/24 | 192.168.10.1 | 192.168.10.1 | Staff PC |
| SRV1 | eth0 | 192.168.20.10/24 | 192.168.20.1 | 192.168.20.1 | File server |

### DNS records (R1 host table)

| Name | Address |
|---|---|
| r1.branch.example.com | 192.168.10.1 |
| sw1.branch.example.com | 192.168.10.2 |
| sw2.branch.example.com | 192.168.20.2 |
| srv1.branch.example.com, files.branch.example.com | 192.168.20.10 |
| pc1.branch.example.com | 192.168.10.11 |
| test.isp.example.net | 198.51.100.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 1 | default | 192.168.10.0/24 on SW1, 192.168.20.0/24 on SW2 | all used ports | Each switch is its own LAN; VLAN segmentation follows in Module 06 |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Start from blank devices (or from the Lab 01-01 baseline on R1/SW1). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline every device.** Hostname, `ip domain-name branch.example.com`, scrypt
secrets, local user, banner, `service timestamps log datetime msec localtime`, SSH version 2 and
`login local` on console and VTY (see the final configs; generate keys with
`crypto key generate rsa modulus 2048`). `transport preferred none` on the lines stops a mistyped
command from being treated as a host name to connect to.

**Task 2 — Two LANs on R1.**

```text
interface GigabitEthernet0/0
 description LAN STAFF 192.168.10.0/24 to SW1 Gi0/0
 ip address 192.168.10.1 255.255.255.0
 no shutdown
interface GigabitEthernet0/2
 description LAN SERVERS 192.168.20.0/24 to SW2 Gi0/0
 ip address 192.168.20.1 255.255.255.0
 no shutdown
ip route 0.0.0.0 0.0.0.0 203.0.113.1 name ISP-DEFAULT
```

Both LANs are *directly connected* to R1, so no routing protocol is needed between them.

**Task 3 — Switch management across subnets.**

```text
SW2(config)# interface Vlan1
SW2(config-if)#  ip address 192.168.20.2 255.255.255.0
SW2(config-if)#  no shutdown
SW2(config)# ip default-gateway 192.168.20.1
SW2(config)# ip name-server 192.168.20.1
```

A Layer 2 switch is a *host* on its management subnet: without `ip default-gateway` it answers
only devices on 192.168.20.0/24, so PC1 could not SSH to it.

**Task 4 — Local DNS on R1.**

```text
R1(config)# ip domain-lookup
R1(config)# ip dns server
R1(config)# ip host files.branch.example.com 192.168.20.10
R1(config)# ip host srv1.branch.example.com 192.168.20.10
...   (all records in section 5)
R1# show hosts
```

R1 answers queries for names in its host table; it has no upstream forwarder in this lab (add
`ip name-server <provider DNS>` in production). Hosts:

```text
PC1> ip 192.168.10.11/24 192.168.10.1
PC1> ip dns 192.168.10.1
PC1> ip domain branch.example.com
PC1> ping files.branch.example.com
SRV1> ip 192.168.20.10/24 192.168.20.1
SRV1> ip dns 192.168.20.1
```

**Task 5 — NTP.** `ntp master 3` on ISP; `ntp server 203.0.113.1` on R1; `ntp server 192.168.10.1`
(SW1) and `ntp server 192.168.20.1` (SW2). R1 serves time to the switches once it is synchronised.
Wait a few minutes, then check `show ntp status`.

**Task 6 — Provider return routes.** In this lab the ISP routes the branch LANs back to R1
(`ip route 192.168.10.0 255.255.255.0 203.0.113.2`, same for .20). In production private
addresses are translated with NAT instead (Module 12).

**Task 7 — Documentation pack.** Collect from the devices, not from memory:

| Document | Commands | Fields |
|---|---|---|
| Inventory | `show version`, `show inventory` | Hostname, model/PID, serial number, IOS image and version, uptime |
| Port / cabling map | `show cdp neighbors`, `show lldp neighbors`, `show interfaces status`, `show interfaces description` | Local port, neighbour, neighbour port, description, status |
| IP plan | `show ip interface brief`, `show running-config \| include ip default-gateway\|ip route` | Subnet, gateway, host addresses, routes |
| Name records | `show hosts` | Name, address |
| Diagram | Mermaid / draw.io | Must match the port map exactly |

CDP is disabled toward the ISP (`no cdp enable` on R1 Gi0/1); use LLDP there
(`show lldp neighbors detail` shows the ISP's system name and port).

## 9. Verification

| Command | What it proves |
|---|---|
| `show ip interface brief` on R1 | Gi0/0, Gi0/1 and Gi0/2 up/up with the planned addresses |
| `show ip route` on R1 | Two connected LANs, the WAN /30 and the default route |
| PC1 `ping 192.168.20.10` | Inter-subnet routing through the default gateway |
| PC1 `ping files.branch.example.com` | Name resolution by R1 |
| PC1 `ping test.isp.example.net` | DNS + default route + ISP return route |
| `ssh -l netadmin 192.168.20.2` from R1, or SSH from PC1 if your host supports it | SW2 managed across subnets |
| `show hosts` on R1 | DNS records present |
| `show ntp status` / `show ntp associations` | R1 synchronised to 203.0.113.1, switches to R1 |
| `show cdp neighbors` / `show lldp neighbors` | Port map; ISP visible only via LLDP |

## 10. Expected Output

Representative output:

```text
PC1> ping files.branch.example.com
files.branch.example.com resolved to 192.168.20.10

84 bytes from 192.168.20.10 icmp_seq=1 ttl=63 time=2.214 ms
84 bytes from 192.168.20.10 icmp_seq=2 ttl=63 time=1.987 ms
```

```text
R1# show hosts
Default domain is branch.example.com
Name/address lookup uses domain service
Name servers are 255.255.255.255

Codes: UN - unknown, EX - expired, OK - OK, ?? - revalidate
       temp - temporary, perm - permanent
       NA - Not Applicable None - Not defined

Host                      Port  Flags      Age Type   Address(es)
files.branch.example.com  None  (perm, OK)  0   IP    192.168.20.10
srv1.branch.example.com   None  (perm, OK)  0   IP    192.168.20.10
...
```

```text
SW2# show ntp associations

  address         ref clock       st   when   poll reach  delay  offset   disp
*~192.168.20.1    203.0.113.1      4     37     64   377  1.204  -0.310  1.077
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured
```

```text
R1# show lldp neighbors
Device ID           Local Intf     Hold-time  Capability      Port ID
ISP                 Gi0/1          120        R               Gi0/0
SW1                 Gi0/0          120        B               Gi0/0
SW2                 Gi0/2          120        B               Gi0/0
```

## 11. Troubleshooting Scenarios

**Fault A — PC can reach its own LAN but not the server LAN**

- *Break it:* on PC1 `ip 192.168.10.11/24 192.168.10.254`.
- *Symptoms:* PC1 pings SW1 (192.168.10.2) and R1 (192.168.10.1) but not 192.168.20.10.
- *Diagnose:* VPCS `show ip` — gateway .254; `arp` on PC1 has no entry for the gateway.
- *Root cause:* hosts send off-subnet traffic to the default gateway; .254 does not exist.
- *Fix:* `ip 192.168.10.11/24 192.168.10.1`.

**Fault B — Switch reachable only from its own subnet**

- *Break it:* on SW2 `no ip default-gateway`.
- *Symptoms:* SRV1 (same subnet) still pings SW2, but pings and SSH from PC1 or from R1's Gi0/0 address get no reply.
- *Diagnose:* `show running-config | include default-gateway` on SW2; from R1 `ping 192.168.20.2 source Gi0/0`
  fails while `ping 192.168.20.2` (sourced from Gi0/2) works.
- *Root cause:* the switch has no route for replies to other subnets.
- *Fix:* `ip default-gateway 192.168.20.1`.

**Fault C — Names do not resolve**

- *Break it:* on R1 `no ip dns server` (or `no ip host files.branch.example.com`).
- *Symptoms:* `ping files.branch.example.com` on PC1 reports that the host cannot be resolved; ping by
  address works.
- *Diagnose:* `show running-config | include ip dns|ip host`; a capture on the PC1 link shows DNS queries
  to 192.168.10.1 (UDP 53) and either no answer or an ICMP port-unreachable.
- *Fix:* restore `ip dns server` and the record.

**Fault D — Internet test server unreachable, branch internal traffic fine**

- *Break it:* on ISP `no ip route 192.168.20.0 255.255.255.0 203.0.113.2`.
- *Symptoms:* PC1 reaches 198.51.100.1, SRV1 does not.
- *Diagnose:* `traceroute 198.51.100.1` from SRV1 (VPCS `trace`) — the request leaves the branch; the ISP
  has no return route (`show ip route 192.168.20.10` on ISP).
- *Fix:* restore the route — or, in production, NAT (Module 12).

## 12. Final Solution

R1 routes between the staff (192.168.10.0/24) and server (192.168.20.0/24) LANs, has a default route
to the ISP, answers DNS for the branch names from its host table and is an NTP client of the ISP.
SW1 and SW2 are managed over SSH from any subnet thanks to their default gateways and use R1 for
DNS and NTP. The documentation pack matches CDP/LLDP output. Configs: [R1](configs/final/R1.cfg) ·
[ISP](configs/final/ISP.cfg) · [SW1](configs/final/SW1.cfg) · [SW2](configs/final/SW2.cfg).

## 13. Lessons Learned

- A host only needs its gateway for traffic leaving its subnet; a wrong gateway produces the classic "local works, remote fails" symptom.
- A Layer 2 switch is a host for management purposes and needs its own default gateway.
- A router host table with `ip dns server` is a simple stop-gap for small sites; a real DNS server (Module 12, Windows Server track) replaces it as the site grows.
- Synchronised clocks are a prerequisite for useful logs; configure NTP before you need to correlate events.
- Documentation built from CDP/LLDP and `show` output is verifiable; documentation written from memory is a guess.

### References

- Cisco — IP Addressing: DNS Configuration Guide (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipaddr_dns/configuration/15-mt/dns-15-mt-book.html>
- Cisco — Basic System Management: NTP configuration (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/bsm/configuration/15-mt/bsm-15-mt-book.html>

## 14. Cleanup and Reset

1. **Keep your documentation pack** — Lab 01-03 asks you to compare a network against its documentation.
2. **Reset the devices.** This lab starts from blank devices: on R1, ISP, SW1 and SW2 run `write erase` and
   `reload` (answer `no` to *Save?*); remove SSH keys with `crypto key zeroize rsa` if the devices are reused.
3. **Reset the hosts.** VPCS: `clear ip` and restart the nodes (VPCS keeps settings, including the DNS
   server, only if you ran `save`).
4. **Emulator project.** GNS3: delete the project (GUI or *Delete* in `python3 tools/gns3_launcher.py`) or rebuild
   with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete
   the lab. Packet Tracer: close without saving.
