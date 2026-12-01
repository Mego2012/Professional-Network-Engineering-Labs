# Project 01 — Small Business Network

| Item | Value |
|---|---|
| Project ID | `01-small-business-network` |
| Track | [Enterprise projects](../README.md) |
| Difficulty | Intermediate |
| Estimated time | 5 hours (build 3 h, testing and failure drills 2 h) |
| Platforms | GNS3, EVE-NG, CML (Packet Tracer possible with a 2911 + 2960, see section 8) |
| Images | Cisco IOSv 15.9(3)M (ISP1, HQ-R1), Cisco IOSvL2 15.2 (HQ-SW1, HQ-SW2), Windows Server 2022 (DC01, optional), VPCS hosts |
| Host RAM | About 3 GB without DC01 (2 x 512 MB IOSv, 2 x 768 MB IOSvL2, VPCS); add 4 GB for DC01 |
| Validation status | Static review — not executed on an emulator |

This capstone builds the complete network of a 25-person office: one edge router
doing NAT, DHCP and inter-VLAN routing, two switches, a Wi-Fi access point with a
corporate and an isolated guest SSID, IP phones, and an optional Windows domain
controller that also serves files. Every configuration is complete and can be
pasted into a fresh device.

Prerequisites: [CCNA 06 VLANs](../../ccna/06-vlans-and-trunking/README.md),
[07 Inter-VLAN routing](../../ccna/07-inter-vlan-routing/README.md),
[12 IP services](../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md),
[13 ACLs](../../ccna/13-access-control-lists/README.md) and
[14 Security fundamentals](../../ccna/14-network-security-fundamentals/README.md).

## 1. Business Requirements

"Contoso-style" accounting firm, one floor, 25 staff, 10 desk phones, visitors in a
meeting room. Requirements gathered from the owner:

| ID | Requirement | How the design meets it |
|---|---|---|
| BR-01 | Staff PCs, phones and guests must not share a broadcast domain | VLAN 10 USERS, 20 VOICE, 30 GUEST, 99 MGMT, 100 SERVERS |
| BR-02 | Guests get Internet only, never internal resources | `GUEST-IN` ACL on Gi0/1.30, public DNS resolver for guests |
| BR-03 | One public IPv4 address from the ISP | PAT (`overload`) on HQ-R1 Gi0/0 |
| BR-04 | Plug-and-play addressing for PCs, phones and visitors | DHCP pools on HQ-R1, `.1–.49` excluded for static devices |
| BR-05 | Wi-Fi for staff and guests from one AP | AP trunk, SSID CORP → VLAN 10, SSID GUEST → VLAN 30 |
| BR-06 | Central logins and a shared folder (optional phase) | DC01: AD DS `corp.example.com`, DNS, `\\DC01\Shared` |
| BR-07 | Only IT may manage network devices, encrypted | SSH v2 only, local `netadmin`, `VTY-ACCESS` ACL, scrypt hashes |
| BR-08 | Correct time in logs | ISP1 → HQ-R1 → switches/DC01 NTP hierarchy |
| BR-09 | Cheap and simple — no redundancy budget | Single router and single uplinks; risks documented in section 9 |
| BR-10 | Rogue devices on desk ports must be limited | Port security (max 3 MACs, sticky), BPDU guard, unused ports in VLAN 666 |

Out of scope: redundant Internet, wireless controller, 802.1X (see
[Project 04](../04-enterprise-campus-network/README.md) and
[Project 05](../05-redundant-core-network/README.md) for those patterns).

## 2. Architecture

The design is a **collapsed, single-router small-office architecture**:

- **Layer 3:** HQ-R1 is the only router. It terminates five 802.1Q subinterfaces
  (router-on-a-stick), so every inter-VLAN packet and every Internet packet
  crosses Gi0/1. With 25 users and a 100 Mb/s ISP circuit a single 1 Gb/s trunk is
  more than enough.
- **Layer 2:** HQ-SW1 is the "core" switch and Rapid PVST+ root for all VLANs
  (priority 4096); HQ-SW2 hangs off it. There is no Layer 2 loop, so STP is a
  safety net against cabling mistakes, backed by BPDU guard on edge ports.
- **Services:** DHCP on the router keeps the network working even if DC01 is
  down (a deliberate choice for a firm with no on-site IT). DC01 provides AD
  logins, internal DNS and the file share. Guests use the ISP resolver so they never
  need to reach DC01.
- **Security zones:** inside (USERS, VOICE, MGMT, SERVERS) — guest (GUEST, Internet
  only) — outside (ISP). The guest boundary is an inbound ACL on the guest
  subinterface; inside-to-inside traffic is permitted (a small firm accepts this).

```mermaid
flowchart TB
    INET(("Internet<br/>ISP1"))
    subgraph EDGE["Edge / services"]
      R1["HQ-R1<br/>NAT · DHCP · inter-VLAN · NTP"]
    end
    subgraph LAN["Switched LAN"]
      SW1["HQ-SW1 (STP root)"]
      SW2["HQ-SW2"]
      AP["AP1<br/>CORP / GUEST"]
    end
    subgraph SRV["Servers"]
      DC["DC01<br/>AD DS · DNS · Files"]
    end
    INET --- R1 --- SW1
    SW1 --- SW2
    SW1 --- AP
    SW1 --- DC
```

Design decisions and alternatives considered:

| Decision | Chosen | Alternative | Reason |
|---|---|---|---|
| Inter-VLAN routing | Router subinterfaces | Layer 3 switch SVIs | One device to manage; traffic volume is low; NAT and ACLs in one place |
| DHCP server | HQ-R1 | Windows DHCP on DC01 | Network keeps working if the optional server is not built or is down |
| Guest DNS | ISP resolver 198.51.100.53 | DC01 | Guests never need to touch internal hosts |
| AP management | Native VLAN 99 on the AP port | Tagged VLAN 99 | Most standalone/cloud-managed APs boot with untagged management |
| STP | Rapid PVST+ | MST | Few VLANs; per-VLAN visibility is easier for a generalist |

## 3. Physical Topology

```mermaid
flowchart TB
    ISP1["ISP1<br/>IOSv<br/>Lo0 198.51.100.1 · Lo1 198.51.100.53"]
    R1["HQ-R1<br/>IOSv · Lo0 10.0.0.1"]
    SW1["HQ-SW1<br/>IOSvL2 · Vlan99 10.0.99.11"]
    SW2["HQ-SW2<br/>IOSvL2 · Vlan99 10.0.99.12"]
    AP1["AP1<br/>10.0.99.21"]
    DC01["DC01<br/>10.0.100.10"]
    PC1["PC1<br/>VLAN 10 (DHCP)"]
    PC2["PC2<br/>VLAN 10 (DHCP)"]
    PH1["PHONE1<br/>VLAN 20 (DHCP)"]
    G1["GUEST1<br/>VLAN 30 (DHCP)"]

    ISP1 -- "Gi0/0 — 203.0.113.0/30 — Gi0/0" --- R1
    R1 -- "Gi0/1 — trunk 10,20,30,99,100 — Gi0/0" --- SW1
    SW1 -- "Gi0/1 — trunk 10,20,30,99 — Gi0/0" --- SW2
    SW1 -- "Gi0/2 — trunk 10,30 + native 99 — eth0" --- AP1
    SW1 -- "Gi0/3 — VLAN 100" --- DC01
    SW1 -- "Gi1/0 — VLAN 10 / voice 20" --- PC1
    SW2 -- "Gi0/1 — VLAN 10 / voice 20" --- PC2
    SW2 -- "Gi0/2 — VLAN 20" --- PH1
    SW2 -- "Gi0/3 — VLAN 30" --- G1
```

Cabling table (identical to `links:` in [lab.yaml](lab.yaml)):

| # | Side A | Side B | Type / purpose |
|---|---|---|---|
| 1 | ISP1 Gi0/0 | HQ-R1 Gi0/0 | Routed WAN 203.0.113.0/30 |
| 2 | HQ-R1 Gi0/1 | HQ-SW1 Gi0/0 | 802.1Q trunk |
| 3 | HQ-SW1 Gi0/1 | HQ-SW2 Gi0/0 | 802.1Q trunk |
| 4 | HQ-SW1 Gi0/2 | AP1 eth0 | 802.1Q trunk, native 99 |
| 5 | HQ-SW1 Gi0/3 | DC01 Ethernet | Access VLAN 100 |
| 6 | HQ-SW1 Gi1/0 | PC1 eth0 | Access VLAN 10, voice VLAN 20 |
| 7 | HQ-SW2 Gi0/1 | PC2 eth0 | Access VLAN 10, voice VLAN 20 |
| 8 | HQ-SW2 Gi0/2 | PHONE1 eth0 | Access VLAN 20 (emulated phone, untagged) |
| 9 | HQ-SW2 Gi0/3 | GUEST1 eth0 | Access VLAN 30 |

> In the emulator an IP phone cannot tag voice frames, so PHONE1 sits on an access
> port in VLAN 20. On real hardware the phone plugs into a desk port and the PC
> into the phone; `switchport voice vlan 20` (already on Gi1/0 and Gi0/1) does the
> rest via CDP/LLDP.

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph OUT["Outside"]
      ISPNET["203.0.113.0/30<br/>ISP1 .1"]
      PUB["198.51.100.1 web<br/>198.51.100.53 DNS"]
    end
    R1{{"HQ-R1<br/>PAT to 203.0.113.2"}}
    V10["VLAN 10 USERS<br/>10.0.10.0/24 gw .1"]
    V20["VLAN 20 VOICE<br/>10.0.20.0/24 gw .1"]
    V30["VLAN 30 GUEST<br/>10.0.30.0/24 gw .1<br/>ACL GUEST-IN"]
    V99["VLAN 99 MGMT<br/>10.0.99.0/24 gw .1"]
    V100["VLAN 100 SERVERS<br/>10.0.100.0/24 gw .1"]
    ISPNET --- R1
    PUB -.- ISPNET
    R1 --- V10
    R1 --- V20
    R1 -. "Internet only" .- V30
    R1 --- V99
    R1 --- V100
```

Traffic flows:

| Flow | Path | Policy applied |
|---|---|---|
| PC1 → DC01 file share | VLAN 10 → Gi0/1.10 → Gi0/1.100 → VLAN 100 | none (inside) |
| PC1 → www.example.net | VLAN 10 → HQ-R1 PAT → ISP1 | NAT-INSIDE |
| GUEST1 → www.example.net | VLAN 30 → `GUEST-IN` permit → PAT | GUEST-IN, NAT-INSIDE |
| GUEST1 → DC01 | VLAN 30 → `GUEST-IN` **deny 10.0.0.0/8** | dropped and logged |
| Admin → HQ-SW2 SSH | VLAN 10/99 → HQ-SW2 Vlan99 | VTY-ACCESS |

## 5. Addressing Plan

Follows [ADDRESSING-STANDARD.md](../../docs/conventions/ADDRESSING-STANDARD.md):
site 0 = HQ, `10.0.<vlan>.0/24`.

### 5.1 VLANs and subnets

| VLAN | Name | Subnet | Gateway | DHCP range | DNS handed out | Ports |
|---|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | .50–.254 | 10.0.100.10 | SW1 Gi1/0, SW2 Gi0/1, SSID CORP |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | .50–.254 | 10.0.100.10 | voice VLAN on desk ports, SW2 Gi0/2 |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | .50–.254 (4 h lease) | 198.51.100.53 | SW2 Gi0/3, SSID GUEST |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | static | — | SVIs, AP native VLAN |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | static | — | SW1 Gi0/3 |
| 666 | BLACKHOLE | — | — | — | — | all unused ports, shut |
| 999 | NATIVE-UNUSED | — | — | — | — | native VLAN on switch-to-switch and router trunks |

### 5.2 Device addresses

| Device | Interface | IPv4 | Purpose |
|---|---|---|---|
| ISP1 | Gi0/0 | 203.0.113.1/30 | ISP side of hand-off |
| ISP1 | Lo0 | 198.51.100.1/32 | "Internet" web host, NTP master |
| ISP1 | Lo1 | 198.51.100.53/32 | Public DNS resolver |
| HQ-R1 | Gi0/0 | 203.0.113.2/30 | WAN, NAT outside, PAT address |
| HQ-R1 | Gi0/1.10 / .20 / .30 / .99 / .100 | 10.0.10.1, 10.0.20.1, 10.0.30.1, 10.0.99.1, 10.0.100.1 (/24) | VLAN gateways |
| HQ-R1 | Lo0 | 10.0.0.1/32 | Router ID / management |
| HQ-SW1 | Vlan99 | 10.0.99.11/24 | Management (gw 10.0.99.1) |
| HQ-SW2 | Vlan99 | 10.0.99.12/24 | Management (gw 10.0.99.1) |
| AP1 | untagged (VLAN 99) | 10.0.99.21/24 | AP management (static, gw 10.0.99.1) |
| DC01 | Ethernet | 10.0.100.10/24 | AD DS, DNS, files (gw 10.0.100.1) |
| PC1, PC2 | eth0 | DHCP 10.0.10.50+ | Staff |
| PHONE1 | eth0 | DHCP 10.0.20.50+ | IP phone |
| GUEST1 | eth0 | DHCP 10.0.30.50+ | Visitor |

### 5.3 Point-to-point and loopbacks

| Link / loopback | Subnet | A side | B side |
|---|---|---|---|
| ISP hand-off | 203.0.113.0/30 | ISP1 .1 | HQ-R1 .2 |
| HQ-R1 Lo0 | 10.0.0.1/32 | — | — |

## 6. Device Configurations

All configurations are complete, written in `show running-config` style, and
use `CHANGE_ME_LAB_ONLY` for every secret.

| Device | Config | Key features |
|---|---|---|
| ISP1 | [configs/ISP1.cfg](configs/ISP1.cfg) | Hand-off, `ip dns server` with host records, `ntp master 3` |
| HQ-R1 | [configs/HQ-R1.cfg](configs/HQ-R1.cfg) | Subinterfaces, 3 DHCP pools, PAT, GUEST-IN, VTY ACL, NTP |
| HQ-SW1 | [configs/HQ-SW1.cfg](configs/HQ-SW1.cfg) | STP root, trunks, AP trunk, port security, VLAN 666 |
| HQ-SW2 | [configs/HQ-SW2.cfg](configs/HQ-SW2.cfg) | Access ports, voice VLAN, port security |

### 6.1 Edge router highlights (HQ-R1)

```text
interface GigabitEthernet0/1.30
 encapsulation dot1Q 30
 ip address 10.0.30.1 255.255.255.0
 ip access-group GUEST-IN in          ! guest boundary
 ip nat inside
!
ip nat inside source list NAT-INSIDE interface GigabitEthernet0/0 overload
ip route 0.0.0.0 0.0.0.0 203.0.113.1 name DEFAULT-TO-ISP1
```

The `GUEST-IN` ACL order matters: DHCP (`udp any eq bootpc any eq bootps`, source
0.0.0.0 at DISCOVER time) and the resolver must be permitted **before**
`deny ip any 10.0.0.0 0.255.255.255`, otherwise guests never get an address or a
name. The final `permit ip 10.0.30.0 0.0.0.255 any` is the Internet. The explicit
`deny ip any any log` catches spoofed sources.

### 6.2 Switch highlights

- Trunks: `switchport nonegotiate`, explicit allowed list, native VLAN 999 which
  carries nothing. HQ-R1 has no subinterface for 999, so any untagged frame is dropped.
- Desk ports: `switchport voice vlan 20`, port security maximum 3 (PC, phone data
  MAC, phone voice MAC), `violation restrict` (logs and drops rather than
  err-disabling a whole desk), sticky learning.
- Edge ports: PortFast + BPDU guard. The AP trunk uses `spanning-tree portfast trunk`.

### 6.3 Management plane

SSH v2 only, `login local`, scrypt-hashed local user, `login block-for` on the
router, `VTY-ACCESS` ACL on every device (MGMT VLAN and the IT staff in USERS),
MOTD banner, buffered logging with millisecond timestamps.

### 6.4 NTP hierarchy

ISP1 (`ntp master 3`) → HQ-R1 (`ntp server 203.0.113.1`, stratum 4) → HQ-SW1/SW2
(`ntp server 10.0.99.1`) and DC01 (`w32tm` peer 10.0.100.1). Domain clients follow DC01
through the normal AD time hierarchy.

### 6.5 Access point settings (AP1)

AP1 is not emulated (no free AP image exists for GNS3/EVE-NG/CML), so there is no
`.cfg` file. Configure any 802.1Q-capable standalone or cloud-managed AP with:

| Setting | Value |
|---|---|
| Management IP | 10.0.99.21/24, gateway 10.0.99.1, DNS 10.0.100.10, NTP 10.0.99.1 (untagged) |
| SSID `CORP` | WPA3-Personal (or WPA2/WPA3 transition), VLAN tag 10, passphrase CHANGE_ME_LAB_ONLY |
| SSID `GUEST` | WPA2-Personal rotated monthly, VLAN tag 30, **client isolation on** |
| Bands | 5 GHz preferred (band steering), 2.4 GHz channels 1/6/11 only |
| Admin | HTTPS/SSH only, local admin with a unique password stored in the password manager |

In the emulator, test the SSIDs by attaching a VPCS host to a spare HQ-SW1 port in
VLAN 10 or 30, which reproduces what the AP bridges.

## 7. Server Configurations

| Server | OS | Role | Build |
|---|---|---|---|
| DC01 (optional phase) | Windows Server 2022 | AD DS forest `corp.example.com` (NetBIOS `CORP`), DNS, File Server | [servers/Install-DC01.ps1](servers/Install-DC01.ps1) |

DC01 details:

- Static IP 10.0.100.10/24, gateway 10.0.100.1, DNS 127.0.0.1 after promotion.
- DNS forwarder → 198.51.100.53 (ISP1), so staff resolve Internet names through DC01.
- Reverse zones for 10.0.10/20/99/100.x; A + PTR records for hq-r1, hq-sw1, hq-sw2, ap1.
- OU tree `Company\{Users,Computers,Groups,Servers}`; AGDLP groups
  `GG-Staff`/`GG-Managers` → `DL-Shared-Read`/`DL-Shared-Modify`.
- Share `\\DC01\Shared` with access-based enumeration; NTFS inheritance removed,
  Modify for managers, Read for staff.
- PDC emulator time source: HQ-R1 (10.0.100.1).
- **No DHCP role** — HQ-R1 already serves DHCP (do not run both, they would hand out
  conflicting leases).

Run it as Administrator: `.\Install-DC01.ps1 -Phase Promote` (reboots), then
`.\Install-DC01.ps1 -Phase PostConfig`. Use `-WhatIf` first. The DSRM password is
requested with `Read-Host -AsSecureString`. Background:
[ADDS deployment](../../windows-server/02-active-directory/01-adds-deployment/README.md),
[File storage](../../windows-server/04-infrastructure-services/01-file-storage-and-permissions/README.md).

There is no syslog server in this project: the owner accepted 64 KB of buffered
logs on each device. Project 02 adds a central syslog/SNMP server.

## 8. Implementation Procedure

1. **Build the canvas.** Add ISP1 and HQ-R1 (IOSv), HQ-SW1 and HQ-SW2 (IOSvL2),
   VPCS for PC1, PC2, PHONE1, GUEST1, and optionally a Windows Server 2022 VM. Cable
   exactly as in section 3. For Packet Tracer use a 2911 router and 2960-24TT
   switches and adapt interface names (Fa0/x) — the logic is unchanged.
2. **ISP1:** paste [ISP1.cfg](configs/ISP1.cfg). Check `show ip interface brief` — Gi0/0 and both loopbacks up.
3. **HQ-SW1 then HQ-SW2:** paste the configs. Verify `show vlan brief`,
   `show interfaces trunk`, `show spanning-tree root` (HQ-SW1 is root for 10,20,30,99,100).
4. **HQ-R1:** paste [HQ-R1.cfg](configs/HQ-R1.cfg). If `crypto key generate rsa`
   prompts, answer yes. Verify `show ip interface brief` (5 subinterfaces up/up).
5. **Default route and NAT:** from HQ-R1 `ping 198.51.100.1 source 10.0.10.1`;
   then `show ip nat translations`.
6. **DHCP:** on each VPCS run `ip dhcp`; on HQ-R1 `show ip dhcp binding`.
7. **Guest isolation:** from GUEST1 ping 198.51.100.1 (success) and 10.0.100.10 (fail);
   `show access-lists GUEST-IN` counters must increase on the deny line.
8. **Management:** SSH from PC1 to 10.0.99.11 as `netadmin`; from GUEST1 SSH must fail.
9. **NTP:** wait 2–5 minutes, `show ntp associations` on HQ-R1 and switches (`*` sys.peer).
10. **DC01 (optional):** run the PowerShell script in two phases, then
    `nslookup www.example.net 10.0.100.10` from PC1 (set PC1 DNS to DC01 via DHCP — already the case).
11. **AP:** apply section 6.5 settings on real hardware or simulate with VPCS.
12. **Save:** `copy running-config startup-config` on every device; export configs and
    fill in the test plan in section 11.

## 9. Failure Scenarios

| # | Failure injected | Expected behaviour | How to verify |
|---|---|---|---|
| F1 | ISP link down (`shutdown` ISP1 Gi0/0) | Internet lost for everyone; internal routing, DHCP, file share unaffected (single ISP, accepted risk BR-09) | `show ip route 0.0.0.0` — static stays until HQ-R1 Gi0/0 goes down; PC1 → DC01 still works |
| F2 | HQ-R1 reboot | All inter-VLAN and Internet traffic stops; same-VLAN traffic continues; existing DHCP leases keep working | PC1 → PC2 ping works, PC1 → DC01 fails; after reload `show ip dhcp conflict` empty |
| F3 | Trunk HQ-SW1 Gi0/1 ↔ HQ-SW2 unplugged | HQ-SW2 users isolated; HQ-SW1 users unaffected; STP no change (no loop existed) | `show interfaces trunk` on SW1, `show cdp neighbors` |
| F4 | Accidental loop: patch cable between HQ-SW2 Gi1/0 and Gi1/1 after enabling them | BPDU guard err-disables the port as soon as a BPDU arrives — no broadcast storm | `show interfaces status err-disabled`, log `%SPANTREE-2-BLOCK_BPDUGUARD` |
| F5 | Unmanaged hub with 4 PCs on PC2 port | Port security drops frames from the 4th MAC and logs (`restrict`) | `show port-security interface Gi0/1`, `SecurityViolation count` increments |
| F6 | DC01 down | DHCP still works (router); staff lose AD logon (cached credentials still work) and internal DNS; Internet names fail for staff until DC01 returns | `nslookup` from PC1 times out; temporary fix: secondary DNS 198.51.100.53 in USERS pool |
| F7 | Rogue DHCP server plugged into GUEST1 port | Guests may receive a bad gateway (no DHCP snooping in this small design) | `show ip dhcp binding` missing clients; mitigation in Project 04 (DHCP snooping) |

## 10. Troubleshooting

| Symptom | Likely cause | Commands | Fix |
|---|---|---|---|
| VPCS gets no DHCP address | Subinterface down, VLAN missing on trunk allowed list, pool exhausted | `show ip interface brief`, `show interfaces trunk`, `show ip dhcp pool`, `debug ip dhcp server packet` | Add VLAN to `switchport trunk allowed vlan add`, fix encapsulation tag |
| Guests get no address | `GUEST-IN` lacks the bootps permit | `show access-lists GUEST-IN` (deny counter rises) | Keep `permit udp any eq bootpc any eq bootps` at the top |
| Internet fails, internal OK | NAT inside/outside reversed, NAT ACL missing subnet, no default route | `show ip nat statistics`, `show ip nat translations`, `debug ip nat` | Correct `ip nat inside` on subinterfaces, `outside` on Gi0/0 |
| Pings to switches fail from PC1 | Switch default gateway missing or Vlan99 shut | `show ip interface brief`, `show run \| i default-gateway` | `ip default-gateway 10.0.99.1` |
| SSH refused | No RSA key, wrong VTY ACL, transport not ssh | `show ip ssh`, `show access-lists VTY-ACCESS` | `crypto key generate rsa modulus 2048` |
| Native VLAN mismatch log | One trunk side uses 999, the other 1 | `show interfaces trunk`, CDP log `%CDP-4-NATIVE_VLAN_MISMATCH` | Set native 999 both sides |
| Desk port down after moving a phone | Port security sticky MAC from old device | `show port-security address` | `clear port-security sticky interface Gi0/1` |

Diagnostic flow: physical (`show interfaces status`) → L2 (`show vlan`, `show
interfaces trunk`, `show mac address-table`) → L3 (`show ip interface brief`,
`show ip route`, `ping`/`traceroute` with source) → services (`show ip dhcp
binding`, `show ip nat translations`, `show access-lists`).

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T01 | `show vlan brief` on HQ-SW1 and HQ-SW2 | VLANs 10,20,30,99,(100 on SW1),666,999 present with names | To be recorded by learner |
| T02 | `show interfaces trunk` on both switches | Gi0/0, Gi0/1 (SW1) trunking, native 999, allowed list as designed | To be recorded by learner |
| T03 | `show spanning-tree root` on HQ-SW2 | Root bridge priority 4106 (4096+VLAN 10) = HQ-SW1 for VLAN 10 | To be recorded by learner |
| T04 | `ip dhcp` on PC1, PHONE1, GUEST1 | Addresses from .50 in 10.0.10/20/30.x with correct gateway and DNS | To be recorded by learner |
| T05 | PC1 ping 10.0.100.10 | Success (inter-VLAN routing) | To be recorded by learner |
| T06 | PC1 ping 198.51.100.1; `show ip nat translations` | Success; PAT entry with inside global 203.0.113.2 | To be recorded by learner |
| T07 | GUEST1 ping 198.51.100.1 | Success | To be recorded by learner |
| T08 | GUEST1 ping 10.0.100.10 and 10.0.99.11 | Fail; GUEST-IN deny counter increments | To be recorded by learner |
| T09 | SSH from PC1 to 10.0.99.12 | Login prompt, `netadmin` works | To be recorded by learner |
| T10 | SSH from GUEST1 to 10.0.30.1 | Refused/timeout | To be recorded by learner |
| T11 | `show ntp status` on HQ-SW2 | Synchronised, stratum 5, reference 10.0.99.1 | To be recorded by learner |
| T12 | Connect a 4th MAC to HQ-SW2 Gi0/1 | Violation counter increments, port stays up (restrict) | To be recorded by learner |
| T13 | Run failure scenarios F1–F5 | Behaviour matches section 9 | To be recorded by learner |
| T14 | (DC01) `Resolve-DnsName www.example.net` on DC01 | Returns 198.51.100.1 via forwarder | To be recorded by learner |
| T15 | (DC01) Map `\\DC01\Shared` as a GG-Staff member | Read-only access, write denied | To be recorded by learner |

## 12. Final Documentation

### As-built summary

| Item | Value |
|---|---|
| Sites | 1 (HQ, site 0) |
| Network devices | 1 router (HQ-R1), 2 switches (HQ-SW1, HQ-SW2), 1 AP (AP1) |
| VLANs | 10, 20, 30, 99, 100 (+666 black hole, 999 native) |
| Routing | Static default to ISP1 |
| Internet | PAT to 203.0.113.2 |
| Services | DHCP (HQ-R1), DNS/AD/files (DC01), NTP (ISP1 → HQ-R1) |
| Security | Guest ACL, VTY ACL, SSH v2, port security, BPDU guard |

### Change log

| Version | Date | Change | Author |
|---|---|---|---|
| 1.0 | Build day | Initial build from this project | Learner |
| 1.1 | Build day + 1 | Optional: add 198.51.100.53 as secondary DNS in USERS pool (F6 mitigation) | Learner |

### Operational runbook

- **Daily:** check `show logging` on HQ-R1 for `%SEC-6-IPACCESSLOGP` guest denies
  (repeated hits from one MAC may be a scanning laptop).
- **Weekly:** `show ip dhcp pool` utilisation (guest pool below 80 %), `show
  port-security` violations, configuration backup (`copy running-config tftp:` or
  `archive` to a USB stick).
- **Adding a user port:** move port from VLAN 666 to VLAN 10, add `voice vlan 20`,
  port security, PortFast, BPDU guard, `no shutdown`.
- **Replacing a phone:** `clear port-security sticky interface <if>`.
- **Monthly:** rotate the guest Wi-Fi passphrase; review the `VTY-ACCESS` list.
- **Escalation:** ISP outage → open a ticket with the provider, quoting
  203.0.113.2 and the output of `ping 203.0.113.1`.
