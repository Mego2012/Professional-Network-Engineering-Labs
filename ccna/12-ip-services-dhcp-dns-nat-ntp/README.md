# Module 12 — IP Services: DHCP, DNS, NAT and NTP

**Scope:** Exam — CCNA 200-301 v1.1 (IP Services domain).

These four services make an IP network usable: DHCP hands out addresses, DNS turns
names into addresses, NAT lets private addresses reach the Internet, and NTP gives
every device the same clock so logs, certificates and authentication work. This
module covers how each protocol works and how to configure, verify and troubleshoot
it on Cisco IOS.

Prerequisites: [Module 09 — Static Routing](../09-static-routing/README.md). Related:
[Module 13 — ACLs](../13-access-control-lists/README.md) (NAT uses ACLs) and
[Module 15 — Device Management](../15-device-management/README.md) (NTP, syslog, SNMP).

## Learning Objectives

- Explain the DHCP DORA exchange, lease timers and why DHCP relay is needed across routers.
- Configure a Cisco router as a DHCP server, DHCP relay (`ip helper-address`) and DHCP client.
- Explain DNS resolution (recursive vs iterative, record types) and configure IOS as a DNS client.
- Explain inside local/inside global/outside local/outside global addresses.
- Configure static NAT, dynamic NAT with a pool and PAT (overload); verify translations.
- Explain NTP stratum, client/server and peer modes; configure NTP with authentication.
- Troubleshoot address assignment, name resolution, translation and time-synchronization faults.

## Exam Mapping

| Blueprint (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 4.1 Configure and verify inside source NAT using static and pools | NAT, Labs 12-01, 12-02, 12-03 |
| 4.2 Configure and verify NTP operating in a client and server mode | NTP, Labs 12-01, 12-02, 12-03 |
| 4.3 Explain the role of DHCP and DNS within the network | DHCP, DNS |
| 4.6 Configure and verify DHCP client and relay | DHCP, Labs 12-01 and 12-03 |
| 4.5 Describe the use of syslog features including facilities and levels | [Module 15](../15-device-management/README.md) (primary); Lab 12-02 applies syslog with NTP-synchronised timestamps |
| 1.10 Verify IP parameters for Client OS (Windows, Mac OS, Linux) | Host verification commands |

| Blueprint (CCNA 200-301 v2.0, from 2027-02-03) | Covered in |
|---|---|
| 4.4 Diagnose issues with DNS records (A, AAAA, CNAME, MX, NS, and PTR) to support host, web application, and mail server access by name | DNS, Diagnosing DNS record problems; Labs 12-04, 12-05 (and Lab 02-03) |

SNMP (4.4), syslog (4.5), SSH (4.8) and TFTP/FTP (4.9) are in [Module 15](../15-device-management/README.md);
QoS (4.7) is introduced in [ENCOR 10 — QoS](../../ccnp-enterprise/encor/10-qos/README.md).

## Key Concepts

### DHCP (RFC 2131)

```mermaid
sequenceDiagram
    participant C as Client (0.0.0.0)
    participant R as R2 relay (giaddr 10.0.10.1)
    participant S as R1 DHCP server
    C->>R: DHCPDISCOVER (broadcast, UDP 68 to 67)
    R->>S: DHCPDISCOVER (unicast, giaddr=10.0.10.1)
    S->>R: DHCPOFFER 10.0.10.11
    R->>C: DHCPOFFER
    C->>R: DHCPREQUEST (broadcast)
    R->>S: DHCPREQUEST (unicast)
    S->>R: DHCPACK (lease, GW, DNS, domain)
    R->>C: DHCPACK
```

- **DORA:** Discover, Offer, Request, Acknowledge. Client uses UDP 68, server UDP 67.
- The client **broadcasts** because it has no address. Routers do not forward broadcasts,
  so a router on the client's segment must **relay**: `ip helper-address <server>` converts the
  broadcast into a unicast and sets **giaddr** (gateway IP address) to the receiving interface
  address. The server uses giaddr to choose the right pool.
- **Lease timers:** T1 (50 %) — renew by unicast to the server; T2 (87.5 %) — rebind by broadcast;
  expiry — release the address.
- Other messages: DHCPDECLINE (address conflict detected), DHCPRELEASE, DHCPINFORM, DHCPNAK.
- IOS **conflict detection:** before offering, the server pings the address; conflicts appear in
  `show ip dhcp conflict` and are excluded until cleared.
- `ip helper-address` also forwards other UDP broadcasts by default (TFTP 69, DNS 53, Time 37,
  NetBIOS 137/138, TACACS 49, IEN-116 42) — trim with `no ip forward-protocol udp <port>`.

### DNS

| Record | Purpose |
|---|---|
| A / AAAA | Name → IPv4 / IPv6 address |
| CNAME | Alias → canonical name |
| MX | Mail exchanger for a domain |
| PTR | Address → name (reverse lookup, `in-addr.arpa` / `ip6.arpa`) |
| NS / SOA | Delegation and zone authority |
| TXT / SRV | Arbitrary text (SPF, verification) / service location (e.g. `_ldap._tcp`) |

A client sends a **recursive** query to its configured resolver; the resolver performs
**iterative** queries (root → TLD → authoritative) and caches the answer for the record's TTL.
DNS uses UDP 53 (TCP 53 for zone transfers and large responses). IOS acts as a DNS client
(`ip name-server`, `ip domain lookup`) and can hold static host entries (`ip host`).
`no ip domain-lookup` stops a mistyped command from triggering a long DNS lookup — common in labs,
but it also disables name resolution for `ping`/`ssh` by name.

#### Diagnosing DNS record problems

Start with the response code, then follow every pointer to an address:

| Response / evidence | Meaning | Typical record cause |
|---|---|---|
| `NXDOMAIN` | Name does not exist | Typo, missing record, CNAME target missing (often a missing trailing dot: `www.corp.example.com.corp.example.com.`) |
| `NOERROR`, `ANSWER: 0` (NODATA) | Name exists, type does not | Missing AAAA (IPv6 clients fail, IPv4 works) or missing PTR |
| `SERVFAIL` | Resolver could not get an answer | Broken delegation: NS name without a reachable address, zone failed to load, lame server |
| Wrong address returned | Record value wrong | Wrong A/AAAA (dual-stack clients try the AAAA first and stall), stale cache (TTL) |
| Different answers from two authoritative servers | Secondary not updated | SOA serial not incremented, zone transfer refused |
| `dig -x` name does not resolve back | Forward-confirmed reverse DNS fails | PTR out of date; logs, SSH and mail filters affected |
| MX target has no A/AAAA or is a CNAME | Mail cannot be delivered reliably | MX must point to a host name with address records (RFC 2181 §10.3) |

```bash
dig name A / AAAA / MX / NS / SOA       # status line, flags (aa = authoritative), sections
dig @server name +norecurse             # ask one authoritative server directly; see referrals
dig -x 10.0.100.80                      # PTR lookup (also works for IPv6 addresses)
```

On IOS: `show hosts` (resolver settings and cache), `clear host *`, `ping`/`traceroute` by name.

### NAT terminology

| Term | Meaning | Example (Lab 12-01) |
|---|---|---|
| Inside local | Inside host's real (private) address | 10.0.10.11 |
| Inside global | Inside host as seen from outside | 203.0.113.2 (PAT) or 203.0.113.5 (static) |
| Outside global | Outside host's real address | 198.51.100.10 |
| Outside local | Outside host as seen from inside (usually = outside global) | 198.51.100.10 |

```mermaid
flowchart LR
    PC["PC1 10.0.10.11<br/>(inside local)"] --> R2 --> IN["R1 Gi0/2<br/>ip nat inside"]
    SRV["SRV1 10.0.100.10<br/>static to 203.0.113.5"] --> IN2["R1 Gi0/1<br/>ip nat inside"]
    IN --> NAT{{"NAT table"}}
    IN2 --> NAT
    NAT --> OUT["R1 Gi0/0 ip nat outside<br/>203.0.113.2 (inside global)"]
    OUT --> ISP["ISP — Internet host 198.51.100.10<br/>(outside global)"]
```

| NAT type | Mapping | Use |
|---|---|---|
| Static NAT | 1 inside local ↔ 1 inside global, permanent, bidirectional | Servers reachable from outside |
| Dynamic NAT | Inside locals ↔ addresses from a pool, first come first served | Rare today; pool exhaustion blocks new hosts |
| PAT (NAT overload) | Many inside locals → one (or few) inside global, distinguished by port | Every Internet edge |

Order of operations on an inside→outside packet: routing decision, then NAT (translation happens
after routing on the inside interface for inside→outside traffic). Inbound ACLs on the outside
interface see the **global** addresses; inbound ACLs on inside interfaces see **local** addresses.

### NTP (RFC 5905)

- UDP **123**. Hierarchy by **stratum**: stratum 0 = reference clock (GPS/atomic), stratum 1 =
  server attached to it, each hop adds 1; 16 = unsynchronized.
- Modes: **client** (`ntp server`), **server** (any synchronized device answers clients;
  `ntp master <stratum>` makes the router an authoritative source using its own clock),
  **symmetric active/peer** (`ntp peer`), broadcast/multicast.
- **Authentication:** MD5 (or SHA on newer IOS-XE) keys; the client must `ntp authenticate`,
  define the key, mark it **trusted**, and reference it on `ntp server ... key <n>`.
- Synchronization can take several minutes (poll intervals start at 64 s).
- IOS also has a battery-backed **calendar** on some platforms: `ntp update-calendar`.
- Time zones: `clock timezone` / `clock summer-time` affect display only; NTP runs in UTC.

## Configuration Reference

### DHCP server, relay and client

```text
! --- Server (R1) ---
ip dhcp excluded-address 10.0.10.1 10.0.10.10     ! never hand out gateway/static range
ip dhcp pool USERS
 network 10.0.10.0 255.255.255.0                  ! pool chosen by giaddr 10.0.10.1
 default-router 10.0.10.1
 dns-server 10.0.100.10
 domain-name corp.example.com
 lease 1                                          ! days [hours [minutes]]
!
! --- Relay (R2, on the client-facing interface) ---
interface GigabitEthernet0/1
 ip helper-address 10.255.12.1
!
! --- Router as DHCP client (e.g. toward a cable modem) ---
interface GigabitEthernet0/3
 ip address dhcp
```

### DNS client

```text
ip domain lookup
ip domain name corp.example.com
ip name-server 10.0.100.10
ip host isp-gw 203.0.113.1                        ! static entry, no server needed
```

### NAT

```text
interface GigabitEthernet0/0
 ip nat outside
interface range GigabitEthernet0/1 - 2
 ip nat inside
!
ip nat inside source static 10.0.100.10 203.0.113.5      ! static NAT for the web server
!
ip access-list standard NAT-INSIDE
 permit 10.0.10.0 0.0.0.255
 permit 10.0.100.0 0.0.0.255
ip nat inside source list NAT-INSIDE interface GigabitEthernet0/0 overload   ! PAT
!
! --- Alternative: dynamic NAT / PAT with a pool ---
ip nat pool PUBLIC 203.0.113.3 203.0.113.4 netmask 255.255.255.248
ip nat inside source list NAT-INSIDE pool PUBLIC              ! dynamic, 2 hosts max
ip nat inside source list NAT-INSIDE pool PUBLIC overload     ! PAT across the pool
```

Use only one `ip nat inside source list NAT-INSIDE ...` statement per ACL; the examples
above are alternatives.

### NTP with authentication

```text
! --- Server side (ISP or core router) ---
ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY
ntp trusted-key 1
ntp authenticate
ntp master 3                                      ! authoritative using local clock
!
! --- Client side ---
ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY
ntp trusted-key 1
ntp authenticate
ntp server 203.0.113.1 key 1 prefer
ntp source GigabitEthernet0/0
ntp update-calendar
clock timezone UTC 0
```

### Housekeeping commands

```text
clear ip nat translation *          ! remove dynamic translations
clear ip dhcp binding *             ! free all leases
clear ip dhcp conflict *
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip dhcp pool` | Total/leased addresses, current index, subnet |
| `show ip dhcp binding` | IP ↔ client-ID/MAC, lease expiry, type Automatic |
| `show ip dhcp server statistics` | DISCOVER/OFFER/REQUEST/ACK counters increasing |
| `show ip dhcp conflict` | Addresses found in use during ping check |
| `show ip interface Gi0/1 \| include Helper` | "Helper address is 10.255.12.1" |
| `show ip interface brief` (DHCP client) | Address and method `DHCP` |
| `show hosts` | Name server, domain, cached and static entries |
| `show ip nat translations` | Inside global/local, outside local/global; protocol and ports for PAT |
| `show ip nat statistics` | Inside/outside interfaces, hits, misses, active translations, ACL/pool used |
| `debug ip nat` | Translation events (lab only) |
| `show ntp status` | "Clock is synchronized, stratum N, reference is x.x.x.x" |
| `show ntp associations [detail]` | `*` = system peer (synced), `+`/`-` candidates, `#` selected-but-not-synced; "authenticated" |
| `show clock detail` | Time source NTP |
| Client OS: `ipconfig /all`, `ip addr` + `resolvectl status`, `ifconfig` + `scutil --dns` | Address, mask, gateway, DNS, lease from DHCP |

## Troubleshooting

```mermaid
flowchart TD
    A["Host has no Internet access"] --> B{"Host has a valid IP?"}
    B -- "No / 169.254.x.x" --> B1["DHCP: pool exists? helper-address on client VLAN?<br/>server route back to giaddr? excluded range too large?"]
    B -- Yes --> C{"Ping gateway / internal by IP?"}
    C -- No --> C1["L2/L3 path — Modules 06-10"]
    C -- Yes --> D{"Ping Internet by IP?"}
    D -- No --> D1["NAT: inside/outside roles, ACL matches source,<br/>default route, show ip nat translations"]
    D -- Yes --> E{"Resolve names?"}
    E -- No --> E1["DNS server option, reachability UDP 53, ip domain lookup"]
    E -- Yes --> F["Application / firewall issue"]
```

| Symptom | Likely cause | Fix |
|---|---|---|
| Remote-subnet clients get 169.254.x.x | Missing `ip helper-address` on the client gateway interface, or server has no route back to giaddr | Add helper; add route to client subnet on server |
| Clients get addresses from the wrong pool | Pool `network` does not match giaddr subnet | Correct the pool network |
| Gateway gets a duplicate-address warning | Gateway IP not excluded | `ip dhcp excluded-address` |
| No translations appear | `ip nat inside/outside` swapped or missing, ACL does not match | Check `show ip nat statistics` (interfaces, hits) |
| Only the first host reaches the Internet | Dynamic NAT pool without `overload` exhausted | Add `overload` |
| Server unreachable from outside | Static NAT missing or ACL on outside interface | `show ip nat translations` shows the static entry permanently |
| NTP stays unsynchronized | Key mismatch, key not trusted, UDP 123 blocked, server itself unsynced | `show ntp associations detail`, `debug ntp packets` |

## Knowledge Check

**Q1.** Name the four DHCP messages in a normal lease exchange and which ones the client broadcasts.

<details><summary>Answer</summary>

Discover, Offer, Request, Acknowledge. The client broadcasts Discover and Request (it has no address yet and the Request also informs other servers their offers were declined).

</details>

**Q2.** What does `ip helper-address` change in the forwarded DHCP packet, and why does it matter?

<details><summary>Answer</summary>

It converts the broadcast to a unicast to the server and fills in giaddr with the receiving interface IP. The server uses giaddr to select the pool for that subnet and to send the reply back to the relay.

</details>

**Q3.** In `ip nat inside source static 10.0.100.10 203.0.113.5`, which address is inside local and which is inside global?

<details><summary>Answer</summary>

10.0.100.10 is inside local; 203.0.113.5 is inside global.

</details>

**Q4.** What keyword turns dynamic NAT into PAT?

<details><summary>Answer</summary>

`overload`, which multiplexes many inside hosts onto one global address using unique source ports.

</details>

**Q5.** `show ip nat statistics` shows zero hits and the inside interface listed as outside. What happened?

<details><summary>Answer</summary>

The `ip nat inside` and `ip nat outside` interface roles are reversed (or missing). Translation only happens for traffic arriving on an inside interface and routed out an outside interface.

</details>

**Q6.** What stratum does a router advertise after `ntp master 3`, and what stratum do its clients get?

<details><summary>Answer</summary>

It advertises stratum 3; its direct clients become stratum 4.

</details>

**Q7.** Which three commands are needed on an NTP client, besides `ntp server ... key 1`, for authentication to be enforced?

<details><summary>Answer</summary>

`ntp authentication-key 1 md5 <key>`, `ntp trusted-key 1` and `ntp authenticate`.

</details>

**Q8.** What DNS record type maps an IP address back to a hostname?

<details><summary>Answer</summary>

PTR, stored in the reverse zone (`in-addr.arpa` for IPv4, `ip6.arpa` for IPv6).

</details>

**Q9.** Which UDP ports are used by DHCP, DNS and NTP?

<details><summary>Answer</summary>

DHCP 67 (server) and 68 (client); DNS 53 (TCP 53 too); NTP 123.

</details>

**Q10.** Why must the DHCP server have a route to the client subnet when a relay is used?

<details><summary>Answer</summary>

It sends the Offer/Ack as a unicast to the giaddr (relay interface on the client subnet). Without a route to that address the replies never reach the relay.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-12-01-dhcp-dns-nat-ntp](labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) | Fundamentals | DHCP server and relay, DNS, static NAT + PAT, authenticated NTP: a complete Internet-edge service stack on two routers | Intermediate |
| [ccna-lab-12-02-multi-subnet-nat-ntp-syslog](labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) | Intermediate | Per-subnet PAT (interface and pool), static PAT port forwarding on a routed public block, NTP hierarchy with access groups, syslog with time-zone timestamps | Intermediate |
| [ccna-lab-12-03-ip-services-troubleshooting](labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) | Advanced | Seven-fault hunt: DHCP relay interface and exclusions, DNS option, NAT inside/ACL, NTP access group and trusted key | Advanced |
| [ccna-lab-12-04-dns-records-bind-ios-client](labs/ccna-lab-12-04-dns-records-bind-ios-client/README.md) | Fundamentals | BIND zone with A, AAAA, CNAME, MX, NS and IPv4/IPv6 PTR records, queried with dig and an IOS client; NXDOMAIN vs NODATA vs SERVFAIL and four record faults | Beginner |
| [ccna-lab-12-05-dns-record-troubleshooting](labs/ccna-lab-12-05-dns-record-troubleshooting/README.md) | Intermediate | Primary/secondary servers and a delegated subdomain; six tickets caused by AAAA, CNAME, MX, NS address, SOA serial and PTR mistakes, with a read-only audit script | Intermediate |

Windows-based DHCP/DNS servers: [Windows Server — DNS](../../windows-server/03-network-services/01-dns-server/README.md),
[DHCP and IPAM](../../windows-server/03-network-services/02-dhcp-and-ipam/README.md).

### References

- RFC 2131 — Dynamic Host Configuration Protocol: <https://www.rfc-editor.org/rfc/rfc2131>
- RFC 1034 / 1035 — Domain Names: <https://www.rfc-editor.org/rfc/rfc1035>
- RFC 3022 — Traditional NAT: <https://www.rfc-editor.org/rfc/rfc3022>
- RFC 5905 — NTPv4: <https://www.rfc-editor.org/rfc/rfc5905>
- Cisco IP Addressing: NAT Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipaddr_nat/configuration/xe-16/nat-xe-16-book.html>
- Cisco IP Addressing: DHCP Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipaddr_dhcp/configuration/xe-16/dhcp-xe-16-book.html>

## ملخص بالعربية

- **DHCP:** يوزع العناوين تلقائياً عبر أربع رسائل (Discover وOffer وRequest وAck). العميل يرسل بثاً (Broadcast)
  والراوتر لا يمرر البث، لذلك نضع `ip helper-address` على واجهة البوابة في شبكة العملاء ليحوّل الطلب إلى Unicast
  نحو الخادم ويضع عنوان الواجهة في حقل giaddr لاختيار الـ Pool الصحيح. يجب استثناء عنوان البوابة بـ `ip dhcp excluded-address`.
- **DNS:** يحوّل الأسماء إلى عناوين. أهم السجلات A وAAAA وCNAME وMX وPTR. الراوتر يعمل كعميل DNS عبر `ip name-server`.
- **تشخيص سجلات DNS:** ابدأ برمز الاستجابة: NXDOMAIN يعني أن الاسم غير موجود، وNODATA يعني أن الاسم موجود دون هذا النوع (مثل غياب AAAA)، وSERVFAIL غالباً تفويض NS معطل. تتبّع كل مؤشر حتى العنوان: CNAME إلى هدفه، وMX إلى مضيف له سجل A، وNS إلى خادم يجيب بشكل موثوق، وتأكد أن PTR يطابق السجل الأمامي وأن الرقم التسلسلي (Serial) زاد بعد كل تعديل.
- **NAT:** يترجم العناوين الخاصة إلى عامة. Static NAT لخادم يجب الوصول إليه من الخارج، وDynamic NAT من Pool،
  وPAT (أي `overload`) لعدد كبير من الأجهزة خلف عنوان واحد باستخدام أرقام المنافذ. يجب تحديد `ip nat inside` و`ip nat outside` بشكل صحيح.
- **المصطلحات:** Inside Local هو العنوان الحقيقي الداخلي، وInside Global هو العنوان الذي يراه العالم الخارجي.
- **NTP:** يوحّد الوقت على UDP 123، والـ Stratum يمثل البعد عن المصدر المرجعي. `ntp master` يجعل الراوتر مصدراً للوقت،
  و`ntp server` يجعله عميلاً. المصادقة تتطلب `ntp authentication-key` و`ntp trusted-key` و`ntp authenticate`.
- **التحقق:** `show ip dhcp binding` و`show ip nat translations` و`show ntp associations` و`show ntp status`.
