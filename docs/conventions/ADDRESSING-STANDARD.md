# Addressing and Naming Standard

Consistent addressing makes labs easier to read and lets projects reuse building
blocks. All addresses are documentation or private ranges; nothing here is
routable on the Internet.

## IPv4

| Purpose | Range | Notes |
|---|---|---|
| Lab LANs / user VLANs | `10.<site>.<vlan>.0/24` | site 0 = HQ, 1..9 = branches |
| Server / data-center VLANs | `10.<site>.100–199.0/24` | |
| Management VLAN | `10.<site>.99.0/24` | VLAN 99 |
| Point-to-point links (internal) | `10.255.<n>.0/30` or `/31` | |
| Loopbacks / router IDs | `10.0.0.<n>/32` (HQ), `10.<site>.0.<n>/32` | `n` = device number |
| Small single-topic CCNA labs | `192.168.<x>.0/24` | allowed for simplicity |
| Simulated Internet / ISP | `203.0.113.0/24`, `198.51.100.0/24`, `192.0.2.0/24` | RFC 5737 |
| Carrier-grade / transit | `100.64.0.0/10` | RFC 6598, for SP-style labs |

## IPv6

| Purpose | Prefix |
|---|---|
| Site aggregate | `2001:db8:<site>::/48` |
| VLAN | `2001:db8:<site>:<vlan>::/64` |
| Point-to-point | `2001:db8:ffff:<n>::/64` (or `/127`) |
| Loopbacks | `2001:db8::<n>/128` |

## BGP

Private ASNs only: enterprise `65001`–`65099`, ISPs `64500`–`64510` (RFC 5398
documentation ASNs) or `65100`–`65199`.

## Device naming

| Prefix | Role |
|---|---|
| `R` | Router (`R1`, `HQ-R1`) |
| `ISP` | Simulated provider router |
| `CSW` / `CORE` | Core switch |
| `DSW` | Distribution / multilayer switch |
| `ASW` | Access switch |
| `SW` | Generic switch in small labs |
| `FW` | Firewall |
| `WLC` / `AP` | Wireless controller / access point |
| `DC` | Domain controller (`DC01`) |
| `SRV` | Member server (`SRV-FS01`) |
| `PC` / `CL` | End host / Windows client |

Multi-site projects prefix the site: `HQ-DSW1`, `BR1-R1`.

## Standard VLANs (projects)

| VLAN | Name | Use |
|---|---|---|
| 10 | USERS | Staff workstations |
| 20 | VOICE | IP phones |
| 30 | GUEST | Guest Wi-Fi / Internet only |
| 40 | PRINTERS | Printers / IoT |
| 99 | MGMT | Device management |
| 100–199 | SERVERS | Server segments |
| 666 | BLACKHOLE | Unused ports (shutdown) |
| 999 | NATIVE-UNUSED | Native VLAN on trunks (carries no user traffic) |

## Windows domain naming

- Forest root: `corp.example.com` (`example.com` is reserved by RFC 2606).
- NetBIOS: `CORP`.
- Child domains / additional trees: `emea.corp.example.com`, `lab.example.net`.
