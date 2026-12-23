# Module 09 — Infrastructure Services and Security

**Scope:** Exam — ENARSI 300-410 v1.1 (3.1–3.4 Infrastructure Security; 4.1–4.6 Infrastructure Services)

Half of the ENARSI blueprint (about 45 %) is not routing at all: it is the services
that make a router manageable and safe — AAA, ACLs, uRPF, CoPP, IPv6 first-hop
security, device access, SNMP, syslog, DHCP for IPv4 and IPv6, IP SLA and NetFlow.
Tickets in these areas are usually one wrong keyword away from working, so this
module focuses on precise syntax and the evidence each feature produces.

## Learning Objectives

- Troubleshoot AAA with TACACS+, RADIUS and local fallback, including method lists on console and VTY.
- Troubleshoot IPv4 standard/extended/time-based ACLs, IPv6 traffic filters and uRPF (strict, loose, `allow-default`).
- Build and troubleshoot a basic CoPP policy for management and routing protocols.
- Describe IPv6 first-hop security: RA guard, DHCPv6 guard, binding table, ND inspection, source guard.
- Troubleshoot device management access (console, VTY, SSH, HTTP(S), SCP/TFTP).
- Troubleshoot SNMPv2c and SNMPv3 (views, groups, users, security levels).
- Use logging effectively: severity levels, timestamps, buffers, remote syslog, conditional debugging.
- Troubleshoot DHCPv4 server/relay/client and DHCPv6 stateless, stateful and relay.
- Use IP SLA (ICMP echo, UDP jitter) with object tracking.
- Troubleshoot NetFlow v5/v9 and Flexible NetFlow.

## Exam Mapping

| ENARSI v1.1 objective | Section |
|---|---|
| 3.1 Device security using IOS AAA (TACACS+, RADIUS, local) | AAA |
| 3.2 Router security features (IPv4 ACLs, IPv6 traffic filter, uRPF) | ACLs and uRPF |
| 3.3 Control plane policing (CoPP) | CoPP |
| 3.4 IPv6 First Hop security features | IPv6 FHS |
| 4.1 Device management (console, VTY, Telnet/SSH/HTTP(S), SCP, (T)FTP) | Device access |
| 4.2 SNMP (v2c, v3) | SNMP |
| 4.3 Logging (local, syslog, debugs, conditional debugs, timestamps) | Logging |
| 4.4 IPv4 and IPv6 DHCP | DHCP |
| 4.5 IP SLA (jitter, tracking objects, delay, connectivity) | IP SLA |
| 4.6 NetFlow (v5, v9, Flexible NetFlow) | NetFlow |
| 4.7 Cisco DNA Center assurance | Theory and labs in [10 — Advanced Troubleshooting](../10-advanced-troubleshooting/README.md) |

## Key Concepts

### AAA

`aaa new-model` activates AAA; from that moment **line passwords are ignored** and
the `default` method lists apply to every line unless a named list is attached.

| Element | Example | Note |
|---|---|---|
| Server | `tacacs server TAC1` → `address ipv4 10.0.100.10` → `key ...` | Key must match the server |
| Server group | `aaa group server tacacs+ TAC-GRP` → `server name TAC1` | Source with `ip tacacs source-interface` |
| Authentication | `aaa authentication login VTY-AUTH group TAC-GRP local` | `local` is used **only if the server does not answer**; a reject from TACACS+ is final |
| Authorization | `aaa authorization exec VTY-AUTH group TAC-GRP local if-authenticated` | Without exec authorization the user lands at privilege 1 |
| Command authorization | `aaa authorization commands 15 ...` | Lock-out risk; keep `local` fallback |
| Accounting | `aaa accounting exec default start-stop group TAC-GRP` | Audit trail |
| Console protection | `aaa authentication login CONSOLE local` + `line con 0` → `login authentication CONSOLE` | Avoid console lock-out when servers fail |

TACACS+ (TCP 49) encrypts the whole payload and separates authentication,
authorization and accounting; RADIUS (UDP 1812/1813) encrypts only the password and
combines authentication and authorization. Debug with `debug aaa authentication`,
`debug tacacs`, and `test aaa group TAC-GRP user pass legacy`.

### ACLs and uRPF

- Standard ACLs match source only; place close to the destination. Extended ACLs match protocol/source/destination/ports; place close to the source.
- Implicit `deny any` (IPv4) and implicit `permit icmp any any nd-na`, `nd-ns`, then `deny ipv6 any any` (IPv6). An IPv6 ACL with an explicit `deny ipv6 any any log` at the end **breaks neighbor discovery** unless ND is permitted first.
- Time-based ACLs: `time-range BUSINESS` → `periodic weekdays 8:00 to 18:00`; entries with `time-range` are inactive outside it (`show access-lists` shows `(inactive)`). The router clock must be right — use NTP.
- IPv6: `ipv6 access-list NAME` applied with `ipv6 traffic-filter NAME in|out`.
- **uRPF** checks the *source* address against the FIB:
  - Strict (`ip verify unicast source reachable-via rx`): best route back to the source must use the receiving interface — breaks with asymmetric routing.
  - Loose (`reachable-via any`): any route to the source must exist (blocks unallocated/bogon sources).
  - The default route is ignored unless `allow-default` is configured — at an Internet edge with only a default route, strict mode without `allow-default` drops everything.
  - Verify with `show ip interface Gi0/0 | i verify` and `show ip traffic | i RPF`.

### Control-plane policing

CoPP applies an MQC policy to the control-plane: classify traffic punted to the
CPU (routing, management, ICMP, default), then `police` each class.

```text
ip access-list extended COPP-MGMT
 permit tcp 10.0.100.0 0.0.0.255 any eq 22
 permit udp 10.0.100.0 0.0.0.255 any eq snmp
class-map match-all CM-COPP-MGMT
 match access-group name COPP-MGMT
policy-map PM-COPP
 class CM-COPP-MGMT
  police 256000 conform-action transmit exceed-action drop
control-plane
 service-policy input PM-COPP
```

Common tickets: routing protocol not classified and policed by the default class
(neighbors flap under load), or the ACL denies a source so the traffic falls
into a restrictive class. Check `show policy-map control-plane`.

### IPv6 first-hop security (describe)

| Feature | Protects against | Mechanism |
|---|---|---|
| RA guard | Rogue router advertisements | Policy with `device-role host` drops RAs on access ports; `device-role router` on uplinks |
| DHCPv6 guard | Rogue DHCPv6 servers | `device-role client` drops ADVERTISE/REPLY from that port |
| Binding table (snooping/device tracking) | Basis for other features | Learns IPv6/MAC/port bindings from ND and DHCPv6 |
| ND inspection | Spoofed NS/NA | Validates ND against the binding table |
| IPv6 source guard | Spoofed source addresses | Drops traffic whose source is not in the binding table |
| Destination guard | ND cache exhaustion | Drops resolution for unknown destinations |

On Catalyst 9000 these are configured with `device-tracking policy` plus
`ipv6 nd raguard policy` and `ipv6 dhcp guard policy`; older IOS uses `ipv6 snooping`.
Feature support in virtual switch images such as IOSvL2 is partial.

### Device access

| Item | Secure setting |
|---|---|
| SSH | `ip domain name`, `crypto key generate rsa modulus 2048`, `ip ssh version 2`, `transport input ssh` |
| VTY filtering | `access-class MGMT-ACL in` (IPv6: `ipv6 access-class`) |
| Brute force | `login block-for 120 attempts 3 within 60`, `exec-timeout 10 0` |
| HTTP(S) | `no ip http server`; if needed `ip http secure-server` + `ip http authentication aaa` |
| File transfer | `ip scp server enable` (requires AAA authorization exec); TFTP is unauthenticated |

### File transfer: TFTP, FTP and SCP ((T)FTP — 4.1.c)

Routers copy configurations and images with three protocols. In TFTP and FTP the router is a **client**; in SCP the
router is normally the **server** and the management station pulls or pushes files.

| | TFTP | FTP | SCP |
|---|---|---|---|
| Transport | UDP 69 (then ephemeral ports) | TCP 21 control + TCP data (active: server port 20 → client; passive: client → server high port) | TCP 22 (inside SSH) |
| Authentication | None | Username/password in clear text | SSH user + AAA |
| Confidentiality | None | None | Encrypted |
| Router role | Client (`copy ... tftp:`), can also be a server (`tftp-server flash:file`) | Client | Server (`ip scp server enable`) or client (`copy scp:`) |
| Typical failure | Server cannot create files, wrong source address, UDP blocked | `530 Login incorrect` (IOS logs in as `anonymous` unless `ip ftp username` is set), active-mode data blocked by a firewall | `Privilege denied` (no AAA exec authorization at level 15), modern OpenSSH using SFTP (use `scp -O`) |

Key IOS commands:

```text
ip tftp source-interface GigabitEthernet0/1        ! source address seen by the server
ip ftp source-interface GigabitEthernet0/1
ip ftp username labftp
ip ftp password CHANGE_ME_LAB_ONLY
ip ftp passive                                     ! use passive mode through firewalls
copy running-config tftp://10.0.99.10/R1-confg
copy ftp://10.0.99.10/image.bin flash:
archive
 path ftp://10.0.99.10/$h-$t                       ! $h hostname, $t timestamp
 write-memory                                      ! archive on every write memory
 time-period 1440                                  ! and once a day
```

Troubleshooting flow: (1) can the router reach the server from the configured source interface
(`ping 10.0.99.10 source Gi0/1`)? (2) does the server see the request (`tcpdump -ni eth0 port 69` or `port 21`)?
(3) what does the server log say (permissions, `--create` for tftpd-hpa, `write_enable` for vsftpd)? (4) on the
router, `debug ip tftp` / `debug ip ftp` show the protocol exchange. Prefer SCP or SFTP for anything that contains
secrets; TFTP and FTP send configurations in clear text.

### SNMP

| Version | Security | Key commands |
|---|---|---|
| v2c | Community string (cleartext) | `snmp-server community <string> RO <acl>` |
| v3 noAuthNoPriv / authNoPriv / authPriv | Username, HMAC auth, AES/DES privacy | `snmp-server view`, `snmp-server group NAME v3 priv read VIEW access ACL`, `snmp-server user USER NAME v3 auth sha ... priv aes 128 ...` |

The group's security level must be equal to or lower than what the user supports:
a `priv` group with a user created without `priv` fails with *unknown user / wrong
security level*. SNMPv3 users are **not** shown in the running configuration (`show snmp user`).
Traps: `snmp-server host 10.0.100.10 version 3 priv USER`, `snmp-server enable traps ...`.

### Logging

| Level | Keyword | Level | Keyword |
|---|---|---|---|
| 0 | emergencies | 4 | warnings |
| 1 | alerts | 5 | notifications |
| 2 | critical | 6 | informational |
| 3 | errors | 7 | debugging |

`logging trap informational` sends levels 0–6 to syslog. Without
`service timestamps log datetime msec localtime show-timezone` and NTP, log
correlation is impossible. **Conditional debugging** (`debug condition interface Gi0/1`,
`debug condition ip 10.1.10.20`) limits debug output to matching traffic — essential on production routers.

### DHCP

| Function | IOS commands | Pitfalls |
|---|---|---|
| DHCPv4 server | `ip dhcp pool`, `network`, `default-router`, `dns-server`, `ip dhcp excluded-address` | Pool network must match the `giaddr` subnet of relayed requests |
| DHCPv4 relay | `ip helper-address 10.0.100.1` on the client-facing interface | Helper also forwards other UDP services (TFTP, DNS, NetBIOS...) unless `no ip forward-protocol` |
| DHCPv4 client | `ip address dhcp` | |
| Options | `option 150 ip ...`, `option 43 hex ...` | |
| SLAAC | RA with A flag | No DNS unless RDNSS/stateless DHCPv6 |
| Stateless DHCPv6 | RA **O flag** (`ipv6 nd other-config-flag`) + pool with DNS only | Addresses still from SLAAC |
| Stateful DHCPv6 | RA **M flag** (`ipv6 nd managed-config-flag`), `address prefix` in pool, often `ipv6 nd prefix ... no-autoconfig` | Default gateway still comes from RA — DHCPv6 has no gateway option |
| DHCPv6 relay | `ipv6 dhcp relay destination <server> [interface]` | Server pool must cover the relayed link-address |

DHCPv4 uses DORA (Discover, Offer, Request, Ack); DHCPv6 uses Solicit, Advertise,
Request, Reply (or Information-request/Reply for stateless).

### IP SLA and tracking

```text
ip sla 1
 icmp-echo 203.0.113.1 source-interface GigabitEthernet0/0
 frequency 10
ip sla schedule 1 life forever start-time now
track 1 ip sla 1 reachability
 delay down 10 up 30
ip route 0.0.0.0 0.0.0.0 203.0.113.1 track 1
```

UDP jitter (`udp-jitter <ip> <port> codec g711ulaw` or `num-packets`) needs
`ip sla responder` on the target. Verify with `show ip sla statistics`, `show track`.

### NetFlow

| Flavor | Configuration model | Export |
|---|---|---|
| Traditional v5 | `ip flow ingress` + `ip flow-export destination` | Fixed format, IPv4 only |
| v9 | Same CLI, `ip flow-export version 9` | Template based |
| Flexible NetFlow | `flow record` (match = key fields, collect = non-key) → `flow exporter` → `flow monitor` → `ip flow monitor X input` | v9 or IPFIX |

Troubleshoot with `show flow monitor NAME cache`, `show flow exporter statistics`,
and check that the exporter's source interface can reach the collector.

## Configuration Reference

```text
aaa new-model
tacacs server TAC1
 address ipv4 10.0.100.10
 key CHANGE_ME_LAB_ONLY
aaa group server tacacs+ TAC-GRP
 server name TAC1
 ip tacacs source-interface GigabitEthernet0/1
aaa authentication login CONSOLE local
aaa authentication login VTY-AUTH group TAC-GRP local
aaa authorization exec VTY-AUTH group TAC-GRP local if-authenticated
aaa accounting exec default start-stop group TAC-GRP
!
ip access-list standard MGMT-ACL
 permit 10.0.100.0 0.0.0.255
line vty 0 4
 access-class MGMT-ACL in
 login authentication VTY-AUTH
 authorization exec VTY-AUTH
 transport input ssh
!
interface GigabitEthernet0/0
 ip verify unicast source reachable-via rx allow-default
!
snmp-server view NMS-VIEW iso included
snmp-server group NMS-GRP v3 priv read NMS-VIEW access SNMP-ACL
snmp-server user nmsuser NMS-GRP v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
!
ipv6 dhcp pool BR1-V6-STATEFUL
 address prefix 2001:db8:1:10::/64
 dns-server 2001:db8:0:100::10
interface GigabitEthernet0/1
 ipv6 nd managed-config-flag
 ipv6 dhcp relay destination 2001:db8:ffff:12::1
```

## Verification Commands

| Command | Look for |
|---|---|
| `show aaa servers` / `show tacacs` | Server state UP, requests/failures, `Socket opens` |
| `test aaa group TAC-GRP admin <pw> legacy` | Authentication result |
| `show access-lists` | Hit counters, `(inactive)` time-range entries |
| `show ip interface Gi0/0` | ACLs applied, `IP verify source reachable-via RX, allow default` and drop counters |
| `show policy-map control-plane` | Conformed/exceeded counters per CoPP class |
| `show ipv6 nd raguard policy`, `show device-tracking database` | FHS policies, binding entries |
| `show ip ssh`, `show users`, `show line` | SSH version, sessions, access-class |
| `show snmp user`, `show snmp group`, `show snmp view` | v3 users, security levels |
| `show logging` | Levels per destination, buffer, syslog host and message counts |
| `show ip dhcp binding`, `show ip dhcp pool`, `show ip dhcp conflict` | Leases, utilisation, conflicts |
| `show ipv6 dhcp binding`, `show ipv6 dhcp pool`, `show ipv6 dhcp interface` | v6 leases and mode (server/relay) |
| `show ip sla statistics`, `show track` | Return codes, RTT, track state changes |
| `show flow monitor FNF-MON cache`, `show flow exporter statistics` | Flows, export packets sent |

## Troubleshooting

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| SSH login rejected for all users | `debug aaa authentication`, `debug tacacs` | `TPLUS: Received authen response status FAIL` / `TAC+: ... no address for get_server` | Key mismatch → server rejects (FAIL is final, no local fallback) | Match key; local is only used on ERROR/timeout |
| Logged in but privilege 1 | `show privilege` | `Current privilege level is 1` | Missing `aaa authorization exec` | Configure exec authorization |
| Users lose console access when TACACS+ is down | — | Console prompts, rejects local | Console uses `default` list without `local` | Dedicated console list with `local` |
| SSH from NMS refused | `show access-lists MGMT-ACL` | No matches; `%SEC_LOGIN-...` absent | VTY access-class excludes source | Fix ACL |
| All Internet traffic dropped after uRPF | `show ip interface Gi0/0 \| i drops` | `xxxx verification drops` | Strict without `allow-default` on an edge with only a default route | Add `allow-default` or use loose mode |
| IPv6 hosts lose gateway after ACL | `show ipv6 access-list` | `deny ipv6 any any log` matches ND | ND not permitted before explicit deny | Permit `icmp any any nd-na/nd-ns/router-advertisement` |
| SNMPv3 polls time out | `debug snmp packets`, `show snmp user` | `Authentication failure` / user absent | Auth/priv mismatch or user missing (not in running config!) | Recreate user, match NMS parameters |
| No syslog messages on server | `show logging` | `Trap logging: level warnings` | Trap level too low or wrong source interface | `logging trap informational`, `logging source-interface` |
| Relayed clients get no address | `debug ip dhcp server packet` | `DHCPD: Reload workspace interface Gi0/2 ... No pool for giaddr 10.1.10.1` | No pool matching relay subnet | Create pool for 10.1.10.0/24 |
| DHCPv6 stateful clients get no address | `show ipv6 dhcp interface` | Relay present, server shows `Solicit` from link-address with no pool | Pool prefix or M flag missing | Fix pool / `managed-config-flag` |
| Tracked route never fails over | `show ip sla statistics` | `Latest operation return code: Timeout`, but route still installed | Track not referenced by route or wrong SLA ID | `track 1 ip sla 1 reachability` + route `track 1` |
| UDP jitter returns `No connection` | `show ip sla statistics 2` | `Return code: No connection` | No `ip sla responder` on target | Enable responder |
| Collector receives nothing | `show flow exporter statistics` | `Client send statistics: ... 0 records` or `Packet send failures` | Monitor not applied to interface or exporter unreachable | `ip flow monitor ... input`, fix route/source |

## Knowledge Check

**Q1.** With `aaa authentication login default group TAC-GRP local`, when is the local database used?

<details><summary>Answer</summary>

Only when no TACACS+ server responds (ERROR). A FAIL (reject) from the server ends authentication.

</details>

**Q2.** Why does strict uRPF need `allow-default` at an Internet edge with a single default route?

<details><summary>Answer</summary>

uRPF ignores the default route when checking sources unless `allow-default` is configured, so no Internet source would pass.

</details>

**Q3.** Which RA flag tells a host to use stateful DHCPv6 for addresses?

<details><summary>Answer</summary>

The M (managed) flag; the O flag requests only other configuration (stateless).

</details>

**Q4.** Does DHCPv6 provide a default gateway?

<details><summary>Answer</summary>

No. The gateway always comes from router advertisements.

</details>

**Q5.** An SNMPv3 group is configured with `priv`, the user with `auth` only. What happens?

<details><summary>Answer</summary>

Requests fail; the user's security level is lower than the group requires.

</details>

**Q6.** Which syslog levels are sent with `logging trap warnings`?

<details><summary>Answer</summary>

0 to 4 (emergencies through warnings).

</details>

**Q7.** What is required on the target of an IP SLA UDP-jitter operation?

<details><summary>Answer</summary>

`ip sla responder` (on a Cisco device).

</details>

**Q8.** What does RA guard with `device-role host` do?

<details><summary>Answer</summary>

Drops router advertisements and redirects received on the port, so a host cannot act as a rogue router.

</details>

**Q9.** In Flexible NetFlow, what is the difference between `match` and `collect` in a flow record?

<details><summary>Answer</summary>

`match` fields are key fields that define a flow; `collect` fields are non-key data gathered per flow (counters, timestamps).

</details>

**Q10.** Why use conditional debugging?

<details><summary>Answer</summary>

It restricts debug output to a specific interface, address or user, protecting the CPU and making output readable.

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-09-01-infrastructure-services](labs/enarsi-lab-09-01-infrastructure-services/README.md) | Fundamentals | DHCPv4/v6 server and relay, RA/DHCPv6 guard, uRPF, AAA/TACACS+, SNMPv3, syslog, IP SLA tracking, Flexible NetFlow, CoPP, device access |
| [enarsi-lab-09-02-device-management-access](labs/enarsi-lab-09-02-device-management-access/README.md) | Fundamentals | Console/VTY lines, SSH v2, HTTPS, SCP, TFTP/FTP and config archive, IPv4/IPv6 VTY access classes, IPv6 traffic filter that keeps ND working |
| [enarsi-lab-09-03-management-plane-troubleshooting](labs/enarsi-lab-09-03-management-plane-troubleshooting/README.md) | Intermediate | Seven tickets: VTY access class, console timeout/logging, SCP privilege, TFTP archive, SNMPv2c/v3, syslog severity and timestamps, conditional debugs, NetFlow v5 and FNF v9 export |
| [enarsi-lab-09-04-urpf-ipv6-fhs-dhcp-troubleshooting](labs/enarsi-lab-09-04-urpf-ipv6-fhs-dhcp-troubleshooting/README.md) | Intermediate | uRPF strict/loose/allow-default, asymmetric routing, DHCPv4 relay and options, stateful DHCPv6 relay and M flag, DHCP snooping, RA guard and DHCPv6 guard roles, rogue-RA test |
| [enarsi-lab-09-05-edge-services-multifault](labs/enarsi-lab-09-05-edge-services-multifault/README.md) | Advanced | Eleven interacting faults at a dual-stack edge: CoPP classification and sizing, IPv4/IPv6 uRPF, IPv6 edge filter, VTY IPv6 access class, HTTPS, SCP, FTP archive, DHCP pool, RA guard |

Previous: [08 — VRF and MP-BGP](../08-vrf-and-mp-bgp/README.md) · Next: [10 — Advanced Troubleshooting](../10-advanced-troubleshooting/README.md)

### References

- RFC 8415 — DHCPv6: https://www.rfc-editor.org/rfc/rfc8415
- RFC 6105 — IPv6 Router Advertisement Guard: https://www.rfc-editor.org/rfc/rfc6105
- RFC 3704 — Ingress Filtering for Multihomed Networks (uRPF): https://www.rfc-editor.org/rfc/rfc3704
- RFC 8907 — TACACS+ Protocol: https://www.rfc-editor.org/rfc/rfc8907
- RFC 3414 — User-based Security Model for SNMPv3: https://www.rfc-editor.org/rfc/rfc3414
- RFC 7011 — IPFIX: https://www.rfc-editor.org/rfc/rfc7011
- Cisco, *Security Configuration Guide: AAA* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_usr_aaa/configuration/15-mt/sec-usr-aaa-15-mt-book.html
- Cisco, *IP SLAs Configuration Guide* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipsla/configuration/15-mt/sla-15-mt-book.html

## ملخص بالعربية

يغطي هذا الجزء نحو نصف امتحان ENARSI. في AAA يُستخدم TACACS+ للمصادقة والتفويض والمحاسبة، ويُلجأ إلى قاعدة البيانات المحلية فقط إذا لم يرد الخادم، أما الرفض من الخادم فنهائي. يجب تخصيص قائمة مصادقة محلية للكونسول لتجنب الإغلاق. قوائم ACL تنتهي برفض ضمني، وفي IPv6 يجب السماح برسائل Neighbor Discovery قبل أي رفض صريح. يتحقق uRPF من عنوان المصدر: الوضع الصارم يشترط أن يكون المسار العائد عبر الواجهة نفسها، ويتجاهل المسار الافتراضي ما لم يُضف `allow-default`.

حماية الخطوة الأولى في IPv6 تشمل RA Guard لمنع إعلانات الموجهات المزيفة وDHCPv6 Guard لمنع خوادم DHCPv6 غير المصرح بها. في SNMPv3 يجب أن يتوافق مستوى الأمان بين المجموعة والمستخدم، والمستخدمون لا يظهرون في running-config. في DHCPv6 يحدد العلم M الوضع Stateful والعلم O الوضع Stateless، والبوابة الافتراضية تأتي دائماً من رسائل RA. يقيس IP SLA الاتصال والتأخير والاهتزاز ويُربط بكائن Track لتغيير المسارات تلقائياً، ويجمع NetFlow إحصاءات التدفقات ويصدّرها إلى جامع مركزي.
