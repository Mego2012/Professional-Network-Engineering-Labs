# Lab 13-02 — Edge, DMZ and Management-Plane Protection with ACLs

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-13-02-mgmt-plane-dmz-acls` |
| Track / Module | CCNA — [13 Access Control Lists](../../README.md) |
| Level | 2 Intermediate — real-world edge, DMZ and management-plane policy |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (Packet Tracer partially) |
| Requirements | IOSv 15.9 ×2, Ubuntu + Alpine Linux hosts (free); 5 nodes, fits CML-Free (IOL substitution) — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.6, 4.1, 4.8, 5.1 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Translate a written edge security policy into three extended named ACLs with a clear job each:
  `EDGE-IN` (Internet → company), `TO-DMZ` (anything → DMZ) and `DMZ-IN` (DMZ → anything).
- Build an **anti-spoofing** and **infrastructure** ACL that protects the router itself.
- Publish a DMZ server with **static NAT** and write the ACL for the correct (global or local) address,
  based on the IOS NAT order of operations.
- Contain a DMZ so a compromised server cannot open new sessions toward internal networks.
- Use a **time-based ACL** (`time-range`) for a maintenance window.
- Protect the **management plane**: VTY `access-class`, HTTP server off, NTP restricted with `ntp access-group`.
- Prove every rule with tests, hit counters and `log` messages.

## 2. Scenario

A small company hosts its public web site on a server in a DMZ. Lab 13-01 taught the ACL building
blocks; now the security officer hands over a real policy for the Internet edge router R1:

| # | Policy |
|---|---|
| E1 | Packets arriving from the Internet with private, loopback, multicast or our own source addresses are dropped and logged |
| E2 | Nobody on the Internet may SSH or Telnet to the router |
| E3 | The Internet may reach the web server (published as 203.0.113.10) on TCP 80/443 and ping it — nothing else |
| E4 | Return traffic for inside users (PAT) is allowed back in; unsolicited traffic is not |
| D1 | Inside users may browse the DMZ web server directly (10.0.150.10) |
| D2 | Administrators may SSH to the DMZ server **only on weekdays 18:00–22:00** (change window) |
| D3 | The DMZ server may answer sessions, resolve DNS, fetch updates over HTTP/HTTPS and sync time from R1 — it may **never open a session toward 10.0.0.0/8** |
| M1 | The router accepts SSH only from the management LAN, runs no HTTP server and serves NTP only to the DMZ and MGMT |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Edge router, NAT, all ACLs | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| ISP | Simulated Internet (loopbacks as Internet hosts) | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SRV-DMZ | Public web server | Ubuntu 22.04/24.04 with `nginx`, `openssh-server`, `chrony` | 1 |
| PC1 | Inside user | Alpine Linux with `curl`, `openssh-client`, `bind-tools` | 1 |
| PC-ADMIN | Network administrator | Alpine Linux with `curl`, `openssh-client` | 1 |

> **Requirements and licensing:** IOSv is a Cisco CML reference platform image (CML Personal/Enterprise; GNS3
> and EVE-NG need a legally obtained copy). With 5 nodes the lab fits **CML-Free**, where
> `tools/cml_lab.py --profile free` substitutes IOL-XE and renames interfaces. Linux hosts are free.
> **Packet Tracer** supports the NAT and extended ACLs but its `time-range` support and ACL logging are limited and
> its hosts cannot run `curl`/SSH clients the same way; use it only for Tasks 1–5.

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP (Internet)<br/>Lo0 198.51.100.1 client<br/>Lo53 198.51.100.53 DNS<br/>Lo99 10.0.10.99 spoofed"] -- "Gi0/0 .1 — 203.0.113.0/28 — Gi0/0 .2<br/>EDGE-IN in, NAT outside" --- R1["R1 edge<br/>VTY: VTY-MGMT<br/>NTP master"]
    R1 -- "Gi0/1 10.0.10.1/24<br/>NAT inside" --- PC1["PC1<br/>10.0.10.10"]
    R1 -- "Gi0/2 10.0.150.1/24<br/>DMZ-IN in, TO-DMZ out, NAT inside" --- DMZ["SRV-DMZ<br/>10.0.150.10<br/>(global 203.0.113.10)"]
    R1 -- "Gi0/3 10.0.99.1/24" --- ADM["PC-ADMIN<br/>10.0.99.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 203.0.113.2/28 | Internet uplink, PAT address |
| R1 | Gi0/1 | 10.0.10.1/24 | INSIDE users |
| R1 | Gi0/2 | 10.0.150.1/24 | DMZ |
| R1 | Gi0/3 | 10.0.99.1/24 | MGMT |
| R1 | (NAT) | 203.0.113.10 | Static NAT global address of SRV-DMZ |
| ISP | Gi0/0 | 203.0.113.1/28 | Provider side of the uplink |
| ISP | Loopback0 | 198.51.100.1/32 | Internet client and web site (`ip http server`) |
| ISP | Loopback53 | 198.51.100.53/32 | "Public DNS" (ping target, DNS rule demonstration) |
| ISP | Loopback99 | 10.0.10.99/32 | Spoofed private source for the E1 test |
| SRV-DMZ | eth0 | 10.0.150.10/24, GW 10.0.150.1 | nginx 80/443, SSH 22, NTP client of R1 |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | Inside user |
| PC-ADMIN | eth0 | 10.0.99.10/24, GW 10.0.99.1 | Administrator |

All public addresses are RFC 5737 documentation ranges.

## 6. VLAN Table

Not applicable — every segment is a routed interface on R1; there are no switches or VLANs in this lab.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

There is no `configs/initial`: start from addressing only. Machine-readable topology: [lab.yaml](lab.yaml).

Linux host settings (lab only):

```bash
# SRV-DMZ (Ubuntu)
sudo ip addr add 10.0.150.10/24 dev eth0 && sudo ip route add default via 10.0.150.1
sudo apt-get install -y nginx openssh-server chrony
echo "server 10.0.150.1 iburst" | sudo tee /etc/chrony/sources.d/r1.sources && sudo chronyc reload sources
# PC1 / PC-ADMIN (Alpine)
ip addr add 10.0.10.10/24 dev eth0 && ip route add default via 10.0.10.1     # PC-ADMIN: 10.0.99.10, GW .1
apk add curl openssh-client bind-tools
```

## 8. Implementation Steps

**Task 1 — Baseline without filters.** Configure addressing, the default route, NAT (`NAT-PAT` overload and the
static entry for 10.0.150.10 ↔ 203.0.113.10) and the ISP router. Before writing any ACL prove the plumbing:

- PC1 `curl -sI http://198.51.100.1` returns `401 Unauthorized` (the TCP session works through PAT).
- ISP `telnet 203.0.113.10 80 /source-interface Loopback0` opens (static NAT works).
- `show ip nat translations` shows the static entry and dynamic PAT entries.

**Task 2 — Management plane (M1).** Generate the RSA key (`crypto key generate rsa modulus 2048`) and apply:

```text
ip access-list standard VTY-MGMT
 10 permit 10.0.99.0 0.0.0.255
 20 deny any log
line vty 0 15
 access-class VTY-MGMT in
 transport input ssh
no ip http server
no ip http secure-server
ntp master 4
ntp access-group serve-only NTP-CLIENTS
```

`access-class` filters sessions **to** the router on every interface, including the Internet uplink, so it is the
last line of defence even if `EDGE-IN` were removed. `ntp access-group serve-only` lets listed clients get time from
R1 but never lets them change R1's clock. If `show ntp associations` stops showing the local reference clock after
adding the access group on your release, also permit the reference clock for peering
(`ntp access-group peer <acl>` with `permit 127.127.1.1`) — see the Cisco NTP best-practices reference below.

**Task 3 — Anti-spoofing and infrastructure ACL (E1, E2, E4).** Enter `EDGE-IN` from the final config, but **do not
apply it yet**. Read it top-down:

| Lines | Purpose |
|---|---|
| 10–60 | Bogon / spoofed sources (RFC 1918, 127/8, 224/3, our own /28) — logged |
| 70–80 | Protect the router: no SSH/Telnet to 203.0.113.2 from the Internet |
| 90–100, 180 | Published service on the **global** address 203.0.113.10 |
| 110–170 | Return traffic: TCP `established`, DNS replies (source port 53), useful ICMP |
| 190 | Explicit `deny ip any any log` — makes the implicit deny visible in counters |

Apply with `ip access-group EDGE-IN in` on Gi0/0. The ACL must reference **203.0.113.10**, not 10.0.150.10:
for outside-to-inside packets IOS checks the inbound ACL **before** NAT translates the destination.

**Task 4 — Traffic into the DMZ (D1, D2).** Create the time range and `TO-DMZ`, then apply it **outbound** on Gi0/2:

```text
time-range MAINT-WINDOW
 periodic weekdays 18:00 to 22:00
ip access-list extended TO-DMZ
 30 permit tcp 10.0.99.0 0.0.0.255 host 10.0.150.10 eq 22 time-range MAINT-WINDOW
```

Outbound on the DMZ interface sees packets **after** NAT, so this ACL uses the local address 10.0.150.10. One
outbound ACL covers traffic from the Internet, inside users and MGMT at once. Time-based ACEs use the router's
clock: check `show clock` and set it (`clock set 19:00:00 9 Dec 2026`) to test inside and outside the window.

**Task 5 — Contain the DMZ (D3).** Apply `DMZ-IN` inbound on Gi0/2. The order matters:

1. Line 10 `permit tcp ... established` lets the server answer any session that someone else opened.
2. Lines 20–40 allow NTP and ping to R1 (the gateway) — specific exceptions *before* the internal deny.
3. Line 50 `deny ip 10.0.150.0 0.0.0.255 10.0.0.0 0.255.255.255 log` blocks every new session inward.
4. Lines 60–80 allow DNS and updates toward the Internet only (internal destinations were already denied).

> `established` only checks the ACK/RST bits. A host that forges ACK packets can still send them inward, but it
> cannot open a TCP session that way. Stateful inspection (Zone-Based Firewall or a dedicated firewall) closes this
> gap — see the firewall track. This lab deliberately stays with CCNA-level stateless ACLs.

**Task 6 — Clean up the uplink.** `no ip unreachables`, `no ip redirects` and `no ip proxy-arp` on Gi0/0 reduce
what the router reveals to scans; `no cdp run` stops CDP from advertising the platform on the uplink.

## 9. Verification

Clear counters first: `clear ip access-list counters`. Then run each test and match it to an ACL line.

| # | Test (source → command) | Expected | Proves |
|---|---|---|---|
| 1 | ISP `ping 203.0.113.10 source Loopback0` | Success | E3, EDGE-IN 180, DMZ-IN 30 |
| 2 | ISP `telnet 203.0.113.10 80 /source-interface Loopback0` | Opens | E3, EDGE-IN 90, TO-DMZ 10 |
| 3 | ISP `telnet 203.0.113.10 22 /source-interface Loopback0` | Times out | E3, EDGE-IN 190 |
| 4 | ISP `ping 203.0.113.10 source Loopback99` | Fails, log `denied ... 10.0.10.99` | E1, EDGE-IN 10 |
| 5 | ISP `ssh -l netadmin 203.0.113.2` | Fails, log on line 70 | E2 |
| 6 | PC1 `curl -sI http://198.51.100.1` | `401 Unauthorized` | E4, EDGE-IN 110 |
| 7 | PC1 `curl -sI http://10.0.150.10` | `200 OK` | D1, TO-DMZ 10 |
| 8 | PC1 `ssh 10.0.150.10` | Times out | D1, TO-DMZ 100 |
| 9 | PC-ADMIN `ssh admin@10.0.150.10` inside the window (set clock to 19:00 Wed) | Login prompt | D2, TO-DMZ 30 |
| 10 | Same test outside the window (set clock to 10:00) | Times out | D2, `(inactive)` in ACL output |
| 11 | SRV-DMZ `curl -m 5 http://10.0.10.10` and `ssh 10.0.99.10` | Both fail | D3, DMZ-IN 50 (log) |
| 12 | SRV-DMZ `chronyc sources` | `^* 10.0.150.1` | D3 + M1, DMZ-IN 20, NTP-CLIENTS |
| 13 | PC1 `ssh netadmin@10.0.10.1` | Refused | M1, VTY-MGMT 20 |
| 14 | PC-ADMIN `ssh netadmin@10.0.99.1` | Succeeds | M1, VTY-MGMT 10 |

Supporting commands on R1:

| Command | What it proves |
|---|---|
| `show ip interface Gi0/2 \| include access list` | `DMZ-IN` inbound and `TO-DMZ` outbound are both applied |
| `show access-lists TO-DMZ` | Counters per line; time-based line shows `(active)` or `(inactive)` |
| `show time-range` | Whether `MAINT-WINDOW` is active right now |
| `show ip nat translations` | Static entry and PAT entries used by tests 1–7 |
| `show logging \| include IPACCESSLOG` | Which deny line acted, with source/destination |
| `show ntp associations` / `show ntp status` | R1 is a stratum-4 master |

## 10. Expected Output

Representative output after the tests, with the clock outside the maintenance window:

```text
R1# show access-lists TO-DMZ
Extended IP access list TO-DMZ
    10 permit tcp any host 10.0.150.10 eq www (14 matches)
    20 permit tcp any host 10.0.150.10 eq 443
    30 permit tcp 10.0.99.0 0.0.0.255 host 10.0.150.10 eq 22 time-range MAINT-WINDOW (inactive) (6 matches)
    40 permit icmp 10.0.99.0 0.0.0.255 10.0.150.0 0.0.0.255 echo
    50 permit icmp any host 10.0.150.10 echo (5 matches)
    60 permit tcp any 10.0.150.0 0.0.0.255 established (3 matches)
    70 permit udp any eq domain 10.0.150.0 0.0.0.255
    80 permit icmp any 10.0.150.0 0.0.0.255 echo-reply
    90 permit icmp any 10.0.150.0 0.0.0.255 unreachable
    100 deny ip any any log (8 matches)

R1# show time-range
time-range entry: MAINT-WINDOW (inactive)
   periodic weekdays 18:00 to 22:00
   used in: IP ACL entry
```

```text
R1# show access-lists EDGE-IN | include matches
    10 deny ip 10.0.0.0 0.255.255.255 any log (5 matches)
    70 deny tcp any host 203.0.113.2 eq 22 log (2 matches)
    90 permit tcp any host 203.0.113.10 eq www (6 matches)
    110 permit tcp any host 203.0.113.2 established (9 matches)
    150 permit icmp any host 203.0.113.2 echo-reply (5 matches)
    180 permit icmp any host 203.0.113.10 echo (5 matches)
    190 deny ip any any log (3 matches)

R1# show logging | include IPACCESSLOG
%SEC-6-IPACCESSLOGDP: list EDGE-IN denied icmp 10.0.10.99 -> 203.0.113.10 (8/0), 1 packet
%SEC-6-IPACCESSLOGP: list EDGE-IN denied tcp 198.51.100.1(41312) -> 203.0.113.2(22), 1 packet
%SEC-6-IPACCESSLOGP: list DMZ-IN denied tcp 10.0.150.10(50122) -> 10.0.10.10(80), 1 packet
%SEC-6-IPACCESSLOGP: list TO-DMZ denied tcp 10.0.10.10(39874) -> 10.0.150.10(22), 1 packet
```

```text
R1# show ip nat translations
Pro Inside global      Inside local       Outside local      Outside global
tcp 203.0.113.10:80    10.0.150.10:80     198.51.100.1:23561 198.51.100.1:23561
--- 203.0.113.10       10.0.150.10        ---                ---
tcp 203.0.113.2:1024   10.0.10.10:48512   198.51.100.1:80    198.51.100.1:80
```

## 11. Troubleshooting Scenarios

**Fault A — ACL written for the wrong side of NAT**

- *Break it:* in `EDGE-IN` replace line 90 with `90 permit tcp any host 10.0.150.10 eq www`.
- *Symptoms:* the web site is unreachable from the Internet (test 2 times out); inside users still reach it.
- *Diagnose:* `show access-lists EDGE-IN` — line 90 stays at 0, line 190 increments;
  the log shows `denied tcp 198.51.100.1(...) -> 203.0.113.10(80)`.
- *Root cause:* inbound ACLs on the NAT outside interface are evaluated before the global → local translation;
  the packet still carries 203.0.113.10 when `EDGE-IN` sees it.
- *Fix:* match the global address: `90 permit tcp any host 203.0.113.10 eq www`.

**Fault B — DMZ containment line in the wrong place**

- *Break it:* `ip access-list extended DMZ-IN`, `no 20`, then `55 permit udp host 10.0.150.10 host 10.0.150.1 eq ntp`.
- *Symptoms:* `chronyc sources` on SRV-DMZ shows `?` for 10.0.150.1; everything else works.
- *Diagnose:* `show access-lists DMZ-IN` — line 50 (deny to 10.0.0.0/8) increments with each NTP poll, line 55 stays 0;
  the log shows `denied udp 10.0.150.10(123) -> 10.0.150.1(123)`.
- *Root cause:* 10.0.150.1 is inside 10.0.0.0/8; the broad deny matches first.
- *Fix:* move the exception above the deny (`no 55`, `20 permit udp host 10.0.150.10 host 10.0.150.1 eq ntp`).

**Fault C — Time-based rule never active**

- *Break it:* set the clock to a weekday evening but in the wrong time zone, e.g. `clock timezone CET 1 0` while the
  window was agreed in UTC, or leave the clock at its default after a reload (IOSv boots with an unset clock).
- *Symptoms:* administrators cannot SSH to the DMZ during the announced change window.
- *Diagnose:* `show time-range` → `(inactive)`; `show clock` shows a time outside 18:00–22:00 or a `*`
  (clock not authoritative).
- *Root cause:* `time-range` uses the local router clock; without NTP or a correct time zone the window drifts.
- *Fix:* set the correct time zone and synchronize the clock (NTP from a trusted source in production).

**Fault D — Management lock-out risk**

- *Break it:* change `VTY-MGMT` line 10 to `permit 10.0.100.0 0.0.0.255` while connected over SSH.
- *Symptoms:* your current session stays up, but new SSH sessions from PC-ADMIN are refused; `%SEC-6-IPACCESSLOGS`
  messages show 10.0.99.10 denied.
- *Root cause:* `access-class` is checked when a session is opened; existing sessions are not cut, which hides the
  mistake until you log out.
- *Fix:* correct the line from the console. Prevention: before editing a VTY ACL, run `reload in 10` and cancel it with
  `reload cancel` after a new session has been tested (or use `configure replace` from Module 15).

## 12. Final Solution

R1 enforces three transit ACLs and three management-plane controls:

| Object | Applied | Job |
|---|---|---|
| `EDGE-IN` | Gi0/0 in | Anti-spoofing, router protection, published service on the global address, return traffic |
| `TO-DMZ` | Gi0/2 out | What may enter the DMZ (local addresses), including the time-based SSH rule |
| `DMZ-IN` | Gi0/2 in | DMZ containment: replies, DNS, updates and NTP only; no new sessions to 10.0.0.0/8 |
| `VTY-MGMT` | `line vty 0 15` | SSH only from MGMT |
| `NTP-CLIENTS` | `ntp access-group serve-only` | NTP service only to DMZ and MGMT |
| `NAT-PAT` | `ip nat inside source list` | Selects hosts for PAT (an ACL used for classification, not filtering) |

Configs: [R1](configs/final/R1.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- Give every ACL one job and name it after the direction of the traffic it handles; mixed-purpose ACLs are hard to audit.
- On a NAT router, inbound ACLs on the outside interface see **global** addresses; outbound ACLs on inside interfaces
  see **local** addresses. Draw the packet before writing the line.
- Anti-spoofing belongs at the very top of the edge ACL; an explicit `deny ip any any log` at the end turns the
  implicit deny into a visible counter.
- Exceptions (NTP to the gateway) must come before broad denies (10.0.0.0/8) that also cover them.
- `established` and stateless ACLs are a CCNA-level tool; production edges use stateful firewalls.
- Time-based ACLs are only as correct as the router's clock — synchronise time before relying on them.
- The management plane needs its own ACLs (`access-class`, `ntp access-group`); transit ACLs alone do not protect the router.

### References

- Cisco — NAT Order of Operation: <https://www.cisco.com/c/en/us/support/docs/ip/network-address-translation-nat/6209-5.html>
- Cisco — Protecting Your Core: Infrastructure Protection Access Control Lists: <https://www.cisco.com/c/en/us/support/docs/ip/access-lists/43920-iacl.html>
- Cisco Guide to Harden Cisco IOS Devices (NTP, management plane): <https://www.cisco.com/c/en/us/support/docs/ip/access-lists/13608-21.html>
- RFC 5737 — IPv4 Address Blocks Reserved for Documentation: <https://www.rfc-editor.org/rfc/rfc5737>

## 14. Cleanup and Reset

1. **Remove the policy objects from R1** (interfaces first, then the lists):

   ```text
   interface GigabitEthernet0/0
    no ip access-group EDGE-IN in
   interface GigabitEthernet0/2
    no ip access-group DMZ-IN in
    no ip access-group TO-DMZ out
   line vty 0 15
    no access-class VTY-MGMT in
   exit
   no ntp access-group serve-only NTP-CLIENTS
   no ip access-list extended EDGE-IN
   no ip access-list extended TO-DMZ
   no ip access-list extended DMZ-IN
   no ip access-list standard VTY-MGMT
   no ip access-list standard NTP-CLIENTS
   no time-range MAINT-WINDOW
   ```

   Clear NAT state with `clear ip nat translation *` if you also remove the NAT statements.
2. **Restore the clock** you changed for the time-range tests (`clock set` to the real time, or re-enable NTP).
3. **Full reset:** `write erase` and `reload` on R1 and ISP.
4. **Hosts:** on SRV-DMZ remove `/etc/chrony/sources.d/r1.sources` and run `sudo chronyc reload sources`; on the Alpine
   hosts remove the address with `ip addr flush dev eth0`. Delete stale SSH host keys with `ssh-keygen -R <address>`.
5. **Emulator project:** delete the project in GNS3 (or the **Delete** button in `python3 tools/gns3_launcher.py`);
   in CML stop, wipe and delete the lab. To repeat the lab from a clean state, rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs none`.
