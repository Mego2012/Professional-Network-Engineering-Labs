# Lab 12-01 — DHCP Server and Relay, DNS, Static NAT + PAT, Authenticated NTP

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-12-01-dhcp-dns-nat-ntp` |
| Track / Module | CCNA — [12 IP Services](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), Linux server and VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 4.1, 4.2, 4.3, 4.6 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure R1 as a DHCP server for a subnet that is **not** directly connected to it.
- Configure R2 as a DHCP relay with `ip helper-address`.
- Configure IOS DNS client settings and hand out DNS options through DHCP.
- Publish an internal web server with **static NAT** and give users Internet access with **PAT**.
- Build an NTP hierarchy ISP → R1 → R2 with MD5 authentication.
- Verify each service and diagnose typical failures.

## 2. Scenario

A small company has one Internet circuit with a /29 from its provider
(203.0.113.0/29). Staff PCs sit behind an internal router (R2); the web/DNS
server sits on R1. Requirements:

1. PCs must get addresses automatically; the company runs DHCP centrally on R1.
2. The web server must be reachable from the Internet at 203.0.113.5.
3. All internal hosts must browse the Internet using R1's own public address.
4. All routers must have authenticated, synchronized time so syslog and certificates are trustworthy.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Edge router | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| R2 | Internal router | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| ISP | Provider + NTP master | Cisco IOSv 15.9 | 2911 | 1 |
| SRV1 | Web + DNS server | Linux container (nginx + dnsmasq) | Server-PT (HTTP + DNS services) | 1 |
| PC1 | DHCP client | VPCS (`ip dhcp`) | PC-PT (IP Configuration → DHCP) | 1 |

> **Packet Tracer notes:** PT supports `ntp authenticate` and `ntp server ... key`, but
> `ntp master` is not available on all PT router models — use the PT Server's NTP service as
> the stratum source if needed. `ntp update-calendar` is accepted on ISR models only.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>DHCP 10.0.10.11+"] -- "Gi0/1 10.0.10.1/24<br/>helper 10.255.12.1" --- R2
    R2["R2<br/>NTP client"] -- "Gi0/0 .2 — 10.255.12.0/30 — Gi0/2 .1<br/>(NAT inside)" --- R1
    SRV1["SRV1 10.0.100.10<br/>static NAT 203.0.113.5"] -- "Gi0/1 10.0.100.1/24 (NAT inside)" --- R1
    R1["R1<br/>DHCP server, NAT, NTP"] -- "Gi0/0 .2 — 203.0.113.0/29 — Gi0/0 .1<br/>(NAT outside)" --- ISP["ISP<br/>NTP master stratum 3<br/>Lo0 198.51.100.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 203.0.113.2/29 | 203.0.113.1 (default route) | NAT outside, PAT address |
| R1 | Gi0/1 | 10.0.100.1/24 | — | Server LAN, NAT inside |
| R1 | Gi0/2 | 10.255.12.1/30 | — | To R2, NAT inside |
| R2 | Gi0/0 | 10.255.12.2/30 | 10.255.12.1 (default route) | To R1 |
| R2 | Gi0/1 | 10.0.10.1/24 | — | User LAN, DHCP relay |
| ISP | Gi0/0 | 203.0.113.1/29 | — | Provider edge |
| ISP | Lo0 | 198.51.100.10/32 | — | "Internet" web host |
| SRV1 | eth0 | 10.0.100.10/24 (static) | 10.0.100.1 | Inside global 203.0.113.5 |
| PC1 | eth0 | DHCP (10.0.10.11–254) | 10.0.10.1 | DNS 10.0.100.10 |

Public /29 usage: .1 ISP, .2 R1 (PAT), .3–.4 free (pool demo), .5 SRV1 static NAT, .6 free.

## 6. VLAN Table

Not applicable — all links are routed; no switches or VLANs are used.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing and routing.** Apply interface addresses. R1: default route to
203.0.113.1 and `ip route 10.0.10.0 255.255.255.0 10.255.12.2`; R2: default route to
10.255.12.1. The ISP intentionally has **no** route to 10.0.0.0/8.

**Task 2 — DHCP server on R1.**

```text
ip dhcp excluded-address 10.0.10.1 10.0.10.10
ip dhcp pool USERS
 network 10.0.10.0 255.255.255.0
 default-router 10.0.10.1
 dns-server 10.0.100.10
 domain-name corp.example.com
 lease 1
```

R1 has no interface in 10.0.10.0/24; the pool is selected by the relay's giaddr.

**Task 3 — DHCP relay on R2.**

```text
interface GigabitEthernet0/1
 ip helper-address 10.255.12.1
```

On PC1 run `ip dhcp` (VPCS) and check the lease. On R1 check `show ip dhcp binding`.

**Task 4 — DNS client.** On R1 and R2: `ip domain lookup`, `ip domain name corp.example.com`,
`ip name-server 10.0.100.10`. On R1 add `ip host isp-gw 203.0.113.1` and test `ping isp-gw`.
On SRV1 create A records (e.g. `www.corp.example.com → 10.0.100.10`).

**Task 5 — NAT on R1.**

```text
interface GigabitEthernet0/0
 ip nat outside
interface range GigabitEthernet0/1 - 2
 ip nat inside
ip nat inside source static 10.0.100.10 203.0.113.5
ip access-list standard NAT-INSIDE
 permit 10.0.10.0 0.0.0.255
 permit 10.0.100.0 0.0.0.255
ip nat inside source list NAT-INSIDE interface GigabitEthernet0/0 overload
```

Because 203.0.113.5 lies inside R1's outside subnet, R1 answers ARP for it automatically
(an "alias" is created for static NAT entries), so the ISP needs no extra route.

Optional pool experiment: replace the PAT statement with
`ip nat pool PUBLIC 203.0.113.3 203.0.113.4 netmask 255.255.255.248` and
`ip nat inside source list NAT-INSIDE pool PUBLIC`; open sessions from three hosts and watch the
third fail (`show ip nat statistics` → misses). Restore PAT afterwards.

**Task 6 — NTP.** ISP: key 1, `ntp trusted-key 1`, `ntp authenticate`, `ntp master 3`.
R1: same key, `ntp server 203.0.113.1 key 1 prefer`, `ntp source Gi0/0`.
R2: same key, `ntp server 10.255.12.1 key 1`. Wait up to 5 minutes for synchronization.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip interface Gi0/1` | R2 | "Helper address is 10.255.12.1" |
| `show ip dhcp binding` | R1 | PC1's MAC bound to 10.0.10.11 |
| `show ip dhcp server statistics` | R1 | DISCOVER/REQUEST received, OFFER/ACK sent |
| PC1 `show ip` / `ipconfig /all` | PC1 | Address, GW 10.0.10.1, DNS 10.0.100.10, domain |
| `show hosts` | R1 | Name server 10.0.100.10, static entry isp-gw |
| PC1 `ping 198.51.100.10` then `show ip nat translations` | R1 | PAT entry 203.0.113.2:<port> ↔ 10.0.10.11:<port> |
| ISP `ping 203.0.113.5` / browse to it | ISP | Static NAT works from outside |
| `show ip nat statistics` | R1 | Outside Gi0/0, inside Gi0/1–Gi0/2, hits increasing |
| `show ntp associations` | R1, R2 | `*~` peer marked as synchronized system peer |
| `show ntp status` | R2 | Synchronized, stratum 5, reference 10.255.12.1 |
| `show ntp associations detail` | R2 | "authenticated" |

## 10. Expected Output

Representative output:

```text
R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address      Client-ID/              Lease expiration        Type       State      Interface
                Hardware address/
                User name
10.0.10.11      0100.5079.6668.00       Nov 29 2026 11:02 AM    Automatic  Active     GigabitEthernet0/2
```

```text
R1# show ip nat translations
Pro  Inside global         Inside local          Outside local         Outside global
icmp 203.0.113.2:1024      10.0.10.11:1024       198.51.100.10:1024    198.51.100.10:1024
tcp  203.0.113.5:80        10.0.100.10:80        203.0.113.1:51522     203.0.113.1:51522
---  203.0.113.5           10.0.100.10           ---                   ---
```

```text
R1# show ip nat statistics
Total active translations: 3 (1 static, 2 dynamic; 2 extended)
Outside interfaces:
  GigabitEthernet0/0
Inside interfaces:
  GigabitEthernet0/1, GigabitEthernet0/2
Hits: 42  Misses: 0
Dynamic mappings:
-- Inside Source
[Id: 1] access-list NAT-INSIDE interface GigabitEthernet0/0 refcount 1
```

```text
R2# show ntp associations

  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.255.12.1     203.0.113.1      4     37     64   377  1.204   0.311  1.937
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured

R2# show ntp status
Clock is synchronized, stratum 5, reference is 10.255.12.1
```

## 11. Troubleshooting Scenarios

**Fault A — Missing relay**

- *Break it:* on R2 `interface Gi0/1` → `no ip helper-address 10.255.12.1`; renew on PC1.
- *Symptoms:* PC1 shows "DHCP request timed out" / 169.254.x.x; `show ip dhcp server statistics`
  on R1 shows no new DISCOVER.
- *Diagnose:* `show ip interface Gi0/1 | include Helper` on R2; `debug ip dhcp server packet` on R1.
- *Root cause:* the broadcast Discover never leaves the user LAN.
- *Fix:* reapply `ip helper-address 10.255.12.1`.

**Fault B — NAT interface roles swapped**

- *Break it:* on R1 `interface Gi0/2` → `ip nat outside`.
- *Symptoms:* PC1 cannot reach 198.51.100.10; SRV1 still can (Gi0/1 is still inside).
- *Diagnose:* `show ip nat statistics` lists Gi0/2 under outside interfaces; `show ip nat translations`
  has no entries for 10.0.10.x; the ISP's `debug ip icmp` shows nothing arriving.
- *Root cause:* traffic from R2 enters an outside interface and exits an outside interface — no translation.
- *Fix:* `ip nat inside` on Gi0/2.

**Fault C — ACL does not match the user subnet**

- *Break it:* change the first line of NAT-INSIDE to `permit 10.0.1.0 0.0.0.255`.
- *Symptoms:* same as Fault B, but `show ip nat statistics` interfaces are correct and misses do not grow.
- *Diagnose:* `show access-lists NAT-INSIDE` — no matches on the users line.
- *Fix:* correct the wildcard/subnet to 10.0.10.0 0.0.0.255.

**Fault D — NTP key mismatch**

- *Break it:* on R2 `ntp server 10.255.12.1 key 2` (key 2 not defined/trusted).
- *Symptoms:* `show ntp status` on R2 → "Clock is unsynchronized"; associations show no `*`.
- *Diagnose:* `show ntp associations detail` → "unauthenticated" or "authentication failed";
  `debug ntp packets`.
- *Fix:* use key 1 (defined and trusted on both routers).

## 12. Final Solution

R1 serves DHCP pool USERS for the remote LAN through R2's relay, resolves names via SRV1,
translates SRV1 statically to 203.0.113.5 and all inside hosts dynamically with PAT on Gi0/0,
and synchronizes time from the ISP with key 1. R2 relays DHCP and synchronizes from R1, giving
the NTP chain ISP (stratum 3) → R1 (4) → R2 (5). Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- `ip helper-address` goes on the interface that **receives** the client broadcast, not on the server side.
- The DHCP server needs a route back to the relay's giaddr.
- Always exclude gateway and static addresses before creating a pool.
- NAT is defined by interface roles plus a match (ACL or static); check both before anything else.
- `overload` is almost always what you want at an Internet edge.
- NTP authentication requires the key, the trusted-key and `ntp authenticate`; a device serves time only after it is synchronized itself.

> **ملاحظة:** الأمر `ip helper-address` يوضع على واجهة البوابة التي تستقبل بث العميل، وليس على واجهة الخادم.

## 14. Cleanup and Reset

1. Release dynamic state on R1: `clear ip nat translation *` and `clear ip dhcp binding *`; on PC1 `clear ip`.
2. To reuse the routers, remove the services: `no ip nat inside source static 10.0.100.10 203.0.113.5`, `no ip nat inside source list NAT-INSIDE interface GigabitEthernet0/0 overload`, `no ip dhcp pool USERS`, the `ntp` lines (`no ntp server 203.0.113.1`, `no ntp authenticate`, `no ntp authentication-key 1`) and `no ip helper-address 10.255.12.1` on R2 Gi0/1.
3. Full reset: `write erase` and `reload` without saving on R1, R2 and ISP; revert SRV1 to its snapshot (or remove the DNS records and nginx site you added).
4. GNS3: delete the project or rebuild it clean with `python3 tools/gns3_lab.py build ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp --replace`. CML: Stop → Wipe → Delete the lab.
