# Lab 12-03 — IP Services Fault Hunt: DHCP Relay, NAT ACL, DNS Option and NTP Authentication

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-12-03-ip-services-troubleshooting` |
| Track / Module | CCNA — [12 IP Services](../../README.md) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer (partial), GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), Linux DNS/web server and VPCS (free); or Packet Tracer 8.x (free, partial). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 1.10, 4.1, 4.2, 4.3, 4.6 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Restore DHCP, DNS, NAT and NTP on a network that worked once ([Lab 12-01](../ccna-lab-12-01-dhcp-dns-nat-ntp/README.md)) and has drifted.
- Trace a DHCP request hop by hop: client → relay interface → server pool → exclusions → options handed out.
- Prove whether NAT is translating with `show ip nat statistics`, `show ip nat translations` and ACL counters, and identify which of the three NAT prerequisites (inside, outside, matching ACL) is missing.
- Diagnose an NTP hierarchy that fails because of access control and authentication, and explain why a downstream device cannot sync while its server is unsynchronised.
- Verify client IP parameters from the host side (address, gateway, DNS server).

## 2. Scenario

A year after Lab 12-01 went live, the company has had three administrators and
no change control. The help desk has four open tickets:

| Ticket | Report |
|---|---|
| T1 | New laptops in the user LAN get no IP address (old ones with existing leases kept working until their lease expired). |
| T2 | Users with an address cannot browse anything on the Internet. The public web server is fine. |
| T3 | Users can reach Internet hosts by IP address but no names resolve. |
| T4 | Syslog timestamps from R1 and R2 do not match the ISP's; `show clock` on R2 shows a time prefixed with `*`. |

There are **seven** faults on R1 and R2 (the ISP and SRV1 are correct). Three
tickets hide two faults each.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Edge: DHCP server, NAT, NTP client/server | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| R2 | User gateway, DHCP relay, NTP client | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| ISP | Provider, NTP master stratum 3, web host 198.51.100.10 | Cisco IOSv 15.9 | 2911 | 1 |
| SRV1 | Web + DNS (`www.corp.example.com`) | Linux (Ubuntu Server LTS or Alpine with nginx + dnsmasq) | Server-PT (HTTP, DNS) | 1 |
| PC1 | DHCP client | VPCS / Alpine (CML) | PC-PT | 1 |

Licensing and images: IOSv is a CML reference-platform image (IOL-XE on CML-Free via
`tools/cml_lab.py --profile free`; the lab's 5 nodes fit CML-Free); GNS3/EVE-NG need a
legally obtained image. The Linux server and VPCS are free. Packet Tracer 8.x (free)
covers Faults 1–5 and 7; its `ntp access-group` support is limited, so treat Fault 6
as a paper exercise there.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>DHCP 10.0.10.11+"] -- "Gi0/1 10.0.10.1/24<br/>relay to 10.255.12.1" --- R2
    R2["R2<br/>NTP client (key 1)"] -- "Gi0/0 .2 — 10.255.12.0/30 — Gi0/2 .1<br/>(NAT inside)" --- R1
    SRV1["SRV1 10.0.100.10<br/>DNS + web<br/>static NAT 203.0.113.5"] -- "Gi0/1 10.0.100.1/24 (NAT inside)" --- R1
    R1["R1<br/>DHCP server, NAT<br/>NTP stratum 4"] -- "Gi0/0 .2 — 203.0.113.0/29 — Gi0/0 .1<br/>(NAT outside)" --- ISP["ISP<br/>NTP stratum 3<br/>Lo0 198.51.100.10"]
```

## 5. IP Addressing Table

Same addressing as [Lab 12-01](../ccna-lab-12-01-dhcp-dns-nat-ntp/README.md):

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 203.0.113.2/29 | 203.0.113.1 | NAT outside, PAT address |
| R1 | Gi0/1 | 10.0.100.1/24 | — | Server LAN, NAT inside |
| R1 | Gi0/2 | 10.255.12.1/30 | — | To R2, NAT inside; DHCP server address for the relay |
| R2 | Gi0/0 | 10.255.12.2/30 | 10.255.12.1 | To R1 |
| R2 | Gi0/1 | 10.0.10.1/24 | — | User LAN, DHCP relay |
| ISP | Gi0/0 / Lo0 | 203.0.113.1/29 / 198.51.100.10/32 | — | Provider |
| SRV1 | eth0 | 10.0.100.10/24 | 10.0.100.1 | DNS + web, static NAT 203.0.113.5 |
| PC1 | eth0 | DHCP 10.0.10.11–254 | 10.0.10.1 | DNS 10.0.100.10 |

### Intended service design

| Service | Intended configuration |
|---|---|
| DHCP | Pool USERS on R1, 10.0.10.0/24, excluded .1–.10, gateway 10.0.10.1, DNS 10.0.100.10; relay `ip helper-address 10.255.12.1` on **R2 Gi0/1** |
| NAT | Gi0/0 outside; Gi0/1 and Gi0/2 inside; ACL NAT-INSIDE permits 10.0.10.0/24 and 10.0.100.0/24; PAT on Gi0/0; static 10.0.100.10 ↔ 203.0.113.5 |
| NTP | ISP stratum 3 → R1 (key 1) → R2 (key 1); R1 `ntp access-group peer 21` (ISP) and `serve-only 22` (inside) |

## 6. VLAN Table

Not applicable — all links are routed point-to-point or single-host segments; no switches or VLANs are used.

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

SRV1 is built as in Lab 12-01 (A record `www.corp.example.com → 10.0.100.10`).
Load the initial configs (secrets are prompted for by the build tool):

```bash
python3 tools/gns3_lab.py build ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting \
        --start --push-configs --configs initial
```

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Reproduce.** On PC1 `ip dhcp`, then (once it has an address)
`ping 198.51.100.10`, `ping www.corp.example.com`, `show ip`. On R2 `show clock`,
`show ntp status`.

**Task 2 — DHCP chain (T1).** Work from the client towards the server:

```text
R2# show ip interface GigabitEthernet0/1 | include Helper
R2# show ip interface GigabitEthernet0/0 | include Helper
R1# show ip dhcp server statistics
R1# show ip dhcp pool USERS
R1# show running-config | include excluded
R1# debug ip dhcp server packet
R1# undebug all
```

Ask at each step: does the request reach the relay interface? Is it forwarded
(counters on R1 increase)? Does R1 find a pool *and* a free address?

**Task 3 — Host parameters (T3).** On PC1 `show ip` (VPCS) or `ip addr` /
`resolvectl status` (Linux), `ipconfig /all` (Windows): compare the DNS server
the client received with SRV1's real address.

**Task 4 — NAT (T2).** NAT needs three things: an inside interface where the
packet enters, an outside interface where it leaves, and a rule whose ACL matches
the inside source.

```text
R1# show ip nat statistics
R1# show ip nat translations
R1# show access-lists NAT-INSIDE
R1# show ip interface brief
R1# debug ip nat
R1# undebug all
```

`show ip nat statistics` lists the inside and outside interfaces — compare with
the design table. Use `ping 198.51.100.10 source 10.0.10.1` on R2 to generate
traffic from the user subnet.

**Task 5 — NTP (T4).** Start at the top of the hierarchy and move down:

```text
R1# show ntp associations
R1# show ntp status
R1# show running-config | include ntp
R2# show ntp associations detail | include configured|authenticated|sane|reach
R2# show running-config | include ntp
```

A device does not serve time until it is synchronised itself, so fix R1 before
judging R2.

**Task 6 — Fix and log.** One change per fault, re-test the ticket, record
evidence and root cause. Do not fix anything you cannot prove is wrong.

## 9. Verification

| Command | Device | Expected after all fixes |
|---|---|---|
| `ip dhcp` / `show ip` | PC1 | Address 10.0.10.11+, gateway 10.0.10.1, DNS 10.0.100.10 |
| `show ip dhcp binding` | R1 | PC1 lease in 10.0.10.0/24 |
| `show ip dhcp pool USERS` | R1 | Leased addresses ≥ 1; excluded addresses 10 |
| `show ip interface Gi0/1 \| include Helper` | R2 | `Helper address is 10.255.12.1`; Gi0/0 has none |
| `show ip nat statistics` | R1 | Outside: Gi0/0; Inside: Gi0/1, Gi0/2; hits increasing |
| `show ip nat translations` | R1 | `icmp 203.0.113.2:<id> 10.0.10.11:<id> ...` for PC1 |
| `ping www.corp.example.com` | PC1 | Resolves to 10.0.100.10 and replies |
| `show ntp status` | R1 / R2 | Synchronized, stratum 4 / stratum 5 |
| `show clock` | R2 | No leading `*` |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show ip nat statistics
Total active translations: 3 (1 static, 2 dynamic; 2 extended)
Peak translations: 6
Outside interfaces:
  GigabitEthernet0/0
Inside interfaces:
  GigabitEthernet0/1, GigabitEthernet0/2
Hits: 214  Misses: 0
Dynamic mappings:
-- Inside Source
[Id: 1] access-list NAT-INSIDE interface GigabitEthernet0/0 refcount 2
```

```text
R1# show ip dhcp pool USERS

Pool USERS :
 Utilization mark (high/low)    : 100 / 0
 Subnet size (first/next)       : 0 / 0
 Total addresses                : 254
 Leased addresses               : 1
 Excluded addresses             : 10
 Pending event                  : none
```

```text
R2# show ntp status
Clock is synchronized, stratum 5, reference is 10.255.12.1
```

## 11. Troubleshooting Scenarios

All seven faults are present in `configs/initial/`.

**Fault 1 — Relay configured on the wrong interface (T1)**

- *Symptoms:* PC1 gets no address; `show ip dhcp server statistics` on R1 shows no new DISCOVER messages.
- *Diagnose:* R2 `show ip interface Gi0/1 | include Helper` → `Helper address is not set`; Gi0/0 (towards R1) has `Helper address is 10.255.12.1`. The interface description still claims "DHCP relay to R1".
- *Root cause:* `ip helper-address` must be on the interface that **receives the client broadcast** (the user LAN gateway).
- *Fix:* R2 `interface Gi0/0` → `no ip helper-address 10.255.12.1`; `interface Gi0/1` → `ip helper-address 10.255.12.1`.

**Fault 2 — Exclusion swallows the whole pool (T1, second half)**

- *Symptoms:* after Fault 1, R1's DISCOVER counter increases but no OFFER is sent; PC1 still has no address. Existing clients renewed fine until their leases expired.
- *Diagnose:* `show ip dhcp pool USERS` → `Excluded addresses: 254`, `Leased addresses: 0`; `show running-config | include excluded` → `10.0.10.1 10.0.10.254`; the debug shows the request arriving from relay 10.0.10.1 with no address allocated.
- *Root cause:* someone "reserved" addresses with a range that covers the entire subnet.
- *Fix:* `no ip dhcp excluded-address 10.0.10.1 10.0.10.254`, `ip dhcp excluded-address 10.0.10.1 10.0.10.10`.

**Fault 3 — Wrong DNS server option (T3)**

- *Symptoms:* PC1 pings 198.51.100.10 and 10.0.100.10 but `ping www.corp.example.com` fails to resolve.
- *Diagnose:* PC1 `show ip` → `DNS: 10.0.100.100`; R1 `show running-config | section pool USERS` → `dns-server 10.0.100.100`. Nothing answers on that address.
- *Root cause:* typo in the DHCP option.
- *Fix:* `ip dhcp pool USERS` → `no dns-server 10.0.100.100`, `dns-server 10.0.100.10`; renew on the client (`ip dhcp -r` in VPCS). Clients keep the old option until they renew.

**Fault 4 — Missing `ip nat inside` on the link to R2 (T2)**

- *Symptoms:* users cannot reach the Internet; SRV1 (static NAT, enters on Gi0/1) works.
- *Diagnose:* `show ip nat statistics` → inside interfaces: Gi0/1 only. `show ip nat translations` has no entries for 10.0.10.x. The ISP has no route to 10.0.0.0/8, so untranslated packets are dropped there.
- *Root cause:* packets from the user LAN enter R1 on Gi0/2, which is not marked inside, so NAT never evaluates them.
- *Fix:* `interface Gi0/2` → `ip nat inside`.

**Fault 5 — NAT ACL matches the wrong subnet (T2, second half)**

- *Symptoms:* after Fault 4, still no translations for 10.0.10.x; `debug ip nat` shows nothing for PC1's traffic.
- *Diagnose:* `show access-lists NAT-INSIDE` → `permit 10.0.1.0, wildcard bits 0.0.0.255` with no matches; the server line has matches.
- *Root cause:* typo in the ACL (10.0.1.0 instead of 10.0.10.0).
- *Fix:* `ip access-list standard NAT-INSIDE` → `no permit 10.0.1.0 0.0.0.255`, `permit 10.0.10.0 0.0.0.255`; `clear ip nat translation *` if needed.

**Fault 6 — NTP access group blocks the upstream server (T4)**

- *Symptoms:* R1 `show ntp status` → `Clock is unsynchronized`; `show ntp associations` shows 203.0.113.1 without `*` and `reach 0`. R2 cannot sync either.
- *Diagnose:* `show running-config | include ntp access-group` → only `serve-only 22`. With any NTP access group configured, sources not permitted by a `peer` (or `query-only`/`serve` level that allows sync) group are refused, so R1 ignores the ISP's replies.
- *Root cause:* "hardening" added `serve-only` without a `peer` entry for the upstream server.
- *Fix:* `ntp access-group peer 21` (ACL 21 permits 203.0.113.1). Allow a few poll intervals.

**Fault 7 — Wrong trusted key on R2 (T4, second half)**

- *Symptoms:* R1 is now synchronised (stratum 4) but R2 stays unsynchronised; `show ntp associations detail` on R2 does not show the association as authenticated.
- *Diagnose:* R2 `show running-config | include ntp` → `ntp server 10.255.12.1 key 1` but `ntp trusted-key 2`; key 2 does not even exist.
- *Root cause:* with `ntp authenticate`, a server is used only if its key is listed as trusted.
- *Fix:* `no ntp trusted-key 2`, `ntp trusted-key 1`.

## 12. Final Solution

R1: pool USERS excludes only .1–.10 and hands out DNS 10.0.100.10; Gi0/1 and Gi0/2
are NAT inside, Gi0/0 outside; NAT-INSIDE permits 10.0.10.0/24 and 10.0.100.0/24;
NTP client of the ISP with `peer` and `serve-only` access groups. R2: helper on
Gi0/1 only; NTP client of R1 with trusted key 1. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [ISP](configs/final/ISP.cfg).

| # | Device | Wrong | Right |
|---|---|---|---|
| 1 | R2 | helper on Gi0/0 | helper on Gi0/1 |
| 2 | R1 | `excluded-address 10.0.10.1 10.0.10.254` | `... 10.0.10.10` |
| 3 | R1 pool USERS | `dns-server 10.0.100.100` | `dns-server 10.0.100.10` |
| 4 | R1 Gi0/2 | no NAT role | `ip nat inside` |
| 5 | R1 NAT-INSIDE | `permit 10.0.1.0 0.0.0.255` | `permit 10.0.10.0 0.0.0.255` |
| 6 | R1 | only `ntp access-group serve-only 22` | plus `ntp access-group peer 21` |
| 7 | R2 | `ntp trusted-key 2` | `ntp trusted-key 1` |

## 13. Lessons Learned

- Follow the packet, not the ticket: DHCP has at least four hand-offs (client, relay interface, server pool, options) and each one can fail independently.
- Counters are evidence: DHCP server statistics, NAT hits/misses and ACL match counts tell you which stage a packet reached.
- NAT needs inside, outside and a matching rule — check all three every time.
- Leases and options are cached on clients: a fix on the server is invisible until the client renews.
- NTP failures cascade down the hierarchy; fix the top first. Access groups and trusted keys silently drop time instead of logging an obvious error.
- Interface descriptions describe intent, not state.

> **ملاحظة:** الـ NAT يحتاج إلى ثلاثة شروط معاً: واجهة inside يدخل منها الحزمة، وواجهة outside يخرج منها، وقاعدة ACL تطابق عنوان المصدر؛ غياب أي شرط يمنع الترجمة.

## 14. Cleanup and Reset

1. Stop all debugging: `undebug all` on R1 and R2.
2. Release client state: `clear ip dhcp binding *` and `clear ip nat translation *` on R1; `clear ip` on PC1.
3. To repeat the exercise, rebuild with the faulty configs:
   `python3 tools/gns3_lab.py build ccna/12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting --replace --start --push-configs --configs initial`
   (or re-import a CML export made with `--configs initial`).
4. Full reset: `write erase` and `reload` without saving on R1, R2 and ISP; revert SRV1 to its snapshot if you changed it.
5. When finished, delete the GNS3 project or Stop → Wipe → Delete the CML lab.
