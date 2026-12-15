# Module 04 — IPv4 and IPv6 Addressing

**Scope:** Exam — CCNA 200-301 v1.1 (1.6, 1.7, 1.8, 1.9, 1.10)

Every Layer 3 decision depends on addresses. This module covers the structure of
IPv4 addresses, private and special ranges, the IPv6 address format and its
address types, modified EUI-64, SLAAC and Neighbor Discovery, and how to
configure and verify dual-stack interfaces on Cisco routers and on client
operating systems. Detailed subnet arithmetic and VLSM follow in
[Module 05](../05-subnetting-and-vlsm/README.md).

## Learning Objectives

- Convert IPv4 addresses between dotted decimal and binary, and identify network, host, broadcast and usable range from an address and mask.
- Explain classful history, RFC 1918 private ranges and special-use addresses, and why NAT and private addressing exist.
- Write IPv6 addresses in full and compressed notation and identify prefix and interface ID.
- Describe IPv6 global unicast, unique local, link-local, multicast, anycast and the modified EUI-64 process.
- Configure IPv4 and IPv6 (static, EUI-64, link-local, SLAAC client) on IOS interfaces and verify them.
- Explain ICMPv6 Neighbor Discovery (RS/RA/NS/NA) and Duplicate Address Detection.
- Verify IPv4/IPv6 parameters on Windows, macOS and Linux.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 1.6 Configure and verify IPv4 addressing and subnetting | Key Concepts — IPv4; Configuration Reference; Module 05 for subnetting depth |
| 1.7 Describe the need for private IPv4 addressing | Key Concepts — Private and special addresses |
| 1.8 Configure and verify IPv6 addressing and prefix | Key Concepts — IPv6; Lab 04-01 |
| 1.9 Describe IPv6 address types (GUA, ULA, link-local, anycast, multicast, modified EUI-64) | Key Concepts — IPv6 address types |
| 1.10 Verify IP parameters for client OS (Windows, macOS, Linux) | Verification Commands |

## Key Concepts

### IPv4 address structure

An IPv4 address is 32 bits, written as four decimal octets. The **subnet mask**
(or prefix length `/n`) marks which leading bits identify the network; the rest
identify the host.

| Bit position | 128 | 64 | 32 | 16 | 8 | 4 | 2 | 1 |
|---|---|---|---|---|---|---|---|---|
| 192 = | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| 168 = | 1 | 0 | 1 | 0 | 1 | 0 | 0 | 0 |
| 10 = | 0 | 0 | 0 | 0 | 1 | 0 | 1 | 0 |

For `192.168.10.77/26` (mask `255.255.255.192`):

| Item | Value | How |
|---|---|---|
| Block size | 64 | 256 − 192 |
| Network | 192.168.10.64 | Largest multiple of 64 ≤ 77 |
| Broadcast | 192.168.10.127 | Next network − 1 |
| Usable hosts | .65 – .126 (62 hosts) | 2^6 − 2 |

**Classful history.** Before CIDR (1993) the first bits fixed the mask: Class A
`1–126` (/8), B `128–191` (/16), C `192–223` (/24), D `224–239` multicast, E
`240–255` experimental. Today routing is classless, but the class terms still
appear in exam questions and in default `network` command behaviour.

### Private and special-use IPv4 addresses

| Range | Purpose | RFC |
|---|---|---|
| 10.0.0.0/8 | Private | 1918 |
| 172.16.0.0/12 (172.16.0.0 – 172.31.255.255) | Private | 1918 |
| 192.168.0.0/16 | Private | 1918 |
| 100.64.0.0/10 | Carrier-grade NAT shared space | 6598 |
| 127.0.0.0/8 | Loopback (host itself) | 1122 |
| 169.254.0.0/16 | Link-local / APIPA | 3927 |
| 0.0.0.0/8, 0.0.0.0/0 | "This host" / default route | 1122 |
| 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24 | Documentation (TEST-NET) | 5737 |
| 224.0.0.0/4 | Multicast | 5771 |
| 255.255.255.255 | Limited broadcast | 919 |

**Why private addressing?** The IPv4 space (≈4.3 billion addresses) was exhausted
at IANA in 2011. Private ranges can be reused by every organisation; they are
not routed on the Internet, so traffic leaving the site must be translated with
NAT/PAT ([Module 12](../12-ip-services-dhcp-dns-nat-ntp/README.md)). Private
addressing also hides internal structure and lets you renumber providers without
renumbering hosts. IPv6 is the long-term fix.

### IPv6 address format

- 128 bits written as eight 16-bit hexadecimal groups (hextets):
  `2001:0db8:0000:0010:0000:0000:0000:0001`.
- **Rule 1**: drop leading zeros in each hextet → `2001:db8:0:10:0:0:0:1`.
- **Rule 2**: replace **one** longest run of all-zero hextets with `::` → `2001:db8:0:10::1`.
  Using `::` twice is ambiguous and illegal.
- Prefix length is always written in slash notation; LAN subnets are almost always **/64**
  (64-bit prefix + 64-bit interface ID), required for SLAAC.
- A typical allocation: ISP gives a site a /48, which provides 65,536 /64 subnets.

### IPv6 address types

```mermaid
flowchart TB
    IPv6["IPv6 addresses"] --> U["Unicast"]
    IPv6 --> M["Multicast ff00::/8"]
    IPv6 --> A["Anycast (unicast address assigned to several nodes)"]
    U --> G["Global unicast 2000::/3<br/>e.g. 2001:db8:0:10::1"]
    U --> UL["Unique local fc00::/7 (fd00::/8 used)<br/>private, not Internet-routed"]
    U --> LL["Link-local fe80::/10<br/>automatic on every IPv6 interface, never routed"]
    U --> S["Special: ::1 loopback, :: unspecified"]
    M --> M1["ff02::1 all nodes, ff02::2 all routers"]
    M --> M2["ff02::5/6 OSPFv3, ff02::1:ff00:0/104 solicited-node"]
```

| Type | Prefix | Scope | Notes |
|---|---|---|---|
| Global unicast (GUA) | 2000::/3 | Internet | Structure: global routing prefix (/48) + subnet ID (16 bits) + interface ID (64 bits) |
| Unique local (ULA) | fc00::/7 (fd00::/8 with random 40-bit Global ID) | Organisation | IPv6 equivalent of private space; not routed on the Internet |
| Link-local (LLA) | fe80::/10 (used as fe80::/64) | Single link | Auto-created; used as next hop for routes and by routing protocols and NDP |
| Multicast | ff00::/8 | Varies (ff02 = link) | Replaces broadcast entirely — IPv6 has **no broadcast** |
| Solicited-node multicast | ff02::1:ffXX:XXXX | Link | Last 24 bits of a unicast address; used by NS/DAD instead of ARP broadcast |
| Anycast | Any unicast address | Varies | Same address on multiple devices; routing delivers to the nearest (`ipv6 address … anycast`) |
| Loopback / unspecified | ::1/128 / ::/128 | Host | |
| Documentation | 2001:db8::/32 | — | RFC 3849, used in all labs |

### Modified EUI-64

Turns a 48-bit MAC into a 64-bit interface ID:

1. Split the MAC in half: `5254.00` | `12.0101` (MAC `5254.0012.0101`).
2. Insert `FFFE` in the middle: `5254:00ff:fe12:0101`.
3. Flip the 7th bit (U/L bit) of the first byte: `52` = `0101 0010` → `0101 0000` = `50`.
4. Interface ID = `5054:00ff:fe12:101`; with prefix `2001:db8:ffff:1::/64` the address is `2001:db8:ffff:1:5054:ff:fe12:101`.

The same interface ID is used for the automatic link-local address
(`fe80::5054:ff:fe12:101`) on IOS. Because EUI-64 exposes the MAC and lets a host
be tracked across networks, modern operating systems use random (RFC 7217
stable-privacy or RFC 8981 temporary) interface IDs for SLAAC.

### Neighbor Discovery and SLAAC

| ICMPv6 message | Type | Purpose |
|---|---|---|
| Router Solicitation (RS) | 133 | Host asks routers (to ff02::2) to send an RA now |
| Router Advertisement (RA) | 134 | Router announces prefix(es), default gateway (its link-local), flags M/O/A |
| Neighbor Solicitation (NS) | 135 | Resolve an IPv6 address to MAC (to the solicited-node group); DAD |
| Neighbor Advertisement (NA) | 136 | Reply to NS |
| Redirect | 137 | Better first hop |

```mermaid
sequenceDiagram
    participant H as Host PC1
    participant R as R1 Gi0/0 (fe80::1)
    H->>H: Create link-local fe80::/64 + interface ID, run DAD (NS from ::)
    H->>R: RS to ff02::2
    R->>H: RA to ff02::1: prefix 2001:db8:0:10::/64, A=1, M=0, O=0, lifetime
    H->>H: Build GUA = prefix + interface ID, run DAD, default gateway = fe80::1
```

- **SLAAC** (A flag = 1): host builds its own address from the RA prefix. No state on any server.
- **Stateless DHCPv6** (O flag = 1): SLAAC for address, DHCPv6 for DNS and other options.
- **Stateful DHCPv6** (M flag = 1): DHCPv6 assigns the address; the default gateway still comes from the RA.
- Routers send RAs only when `ipv6 unicast-routing` is enabled.
- **DAD** (Duplicate Address Detection): before using an address, the host sends an NS for it; any NA reply means the address is duplicate.

## Configuration Reference

```text
! IPv4
interface GigabitEthernet0/0
 ip address 10.0.10.1 255.255.255.0
 ip address 10.0.11.1 255.255.255.0 secondary   ! optional second subnet on one interface
 no shutdown
!
! IPv6 — enable routing so the router forwards IPv6 and sends RAs
ipv6 unicast-routing
!
interface GigabitEthernet0/0
 ipv6 address fe80::1 link-local                  ! predictable link-local = easy gateway/next hop
 ipv6 address 2001:db8:0:10::1/64                 ! static GUA
!
interface GigabitEthernet0/1
 ipv6 address 2001:db8:ffff:1::/64 eui-64         ! prefix + modified EUI-64 interface ID
!
interface GigabitEthernet0/2
 ipv6 enable                                      ! link-local only, no global address
!
interface GigabitEthernet0/3
 ipv6 address autoconfig default                  ! router as SLAAC client, installs default route from RA
!
interface Loopback0
 ipv6 address 2001:db8::1/128
!
interface GigabitEthernet0/0
 ipv6 address 2001:db8:0:10::100/64 anycast       ! anycast address
 ipv6 nd ra suppress all                          ! stop RAs on a segment (e.g. towards a server farm)
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip interface brief` | IPv4 address and up/up state |
| `show ip interface Gi0/0` | Address/mask, secondary addresses, ACLs, helper |
| `show ipv6 interface brief` | Link-local and global addresses per interface |
| `show ipv6 interface Gi0/0` | "IPv6 is enabled", link-local, global address with `[EUI]`/`[ANY]` flags, joined multicast groups (ff02::1, ff02::2, ff02::1:ff…), ND timers, "hosts use stateless autoconfig" |
| `show ipv6 route` / `show ipv6 route connected` | `C` (connected /64) and `L` (local /128) entries |
| `show ipv6 neighbors` | IPv6-to-MAC cache (REACH, STALE, DELAY, INCMP) |
| `ping ipv6 fe80::2` | When pinging a link-local address IOS prompts for the output interface |
| `show interfaces Gi0/1 \| include address` | MAC used for EUI-64 |

Client verification:

| OS | IPv4 | IPv6 |
|---|---|---|
| Windows | `ipconfig /all` | `ipconfig /all` (Link-local, Temporary, IPv6 Address), `netsh interface ipv6 show neighbors`, `Get-NetIPAddress -AddressFamily IPv6` |
| macOS | `ifconfig en0`, `netstat -rn -f inet` | `ifconfig en0 inet6`, `ndp -an`, `netstat -rn -f inet6` |
| Linux | `ip -4 address`, `ip -4 route` | `ip -6 address`, `ip -6 route`, `ip -6 neigh` |

On a SLAAC client, check that the default route points to the router's **link-local** address (`default via fe80::1 dev eth0`).

## Troubleshooting

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| `ipv6 unicast-routing` missing | Hosts get only link-local; no SLAAC address; router does not forward IPv6 | `show ipv6 interface` lacks "hosts use stateless autoconfig"; `show running-config \| include unicast-routing` | `ipv6 unicast-routing` |
| Prefix not /64 on a SLAAC LAN | Hosts do not autoconfigure | RA shows /56 or /80 prefix | Use /64 on LANs |
| Duplicate IPv6 address | `%IPV6_ND-4-DUPLICATE: Duplicate address … on Gi0/0`; address marked `[DUP]` | `show ipv6 interface brief` | Change one address, then `shutdown`/`no shutdown` to re-run DAD |
| Overlapping IPv4 subnet | `% 10.0.10.0 overlaps with GigabitEthernet0/0` | Router refuses the address | Re-plan addressing |
| Host mask differs from router | Some hosts reachable, others not | Compare `ipconfig` mask with router | Correct the mask |
| Link-local next hop without interface | `% Interface has to be specified for a link-local nexthop` | Static route syntax | `ipv6 route <prefix> Gi0/1 fe80::2` |
| RA guard / RA suppressed | Hosts lose IPv6 default gateway | `show ipv6 interface` shows "RA suppressed" | Remove `ipv6 nd ra suppress` on user LANs |

```mermaid
flowchart TD
    A["Host has no global IPv6 address"] --> B{"Link-local present? (ip -6 addr / ipconfig)"}
    B -- No --> B1["IPv6 disabled on host NIC"]
    B -- Yes --> C{"Router sending RAs? (show ipv6 interface)"}
    C -- No --> C1["ipv6 unicast-routing, interface up, RA not suppressed"]
    C -- Yes --> D{"Prefix /64 and A-flag set?"}
    D -- No --> D1["Fix prefix length / ND prefix flags"]
    D -- Yes --> E["Check DAD failure (DUP) and host privacy settings"]
```

## Knowledge Check

**Q1.** What are the network, broadcast and usable host range for 172.16.45.200/20?

<details><summary>Answer</summary>

Mask 255.255.240.0, block size 16 in the third octet: network 172.16.32.0, broadcast 172.16.47.255, usable 172.16.32.1 – 172.16.47.254 (4094 hosts).

</details>

**Q2.** Which three ranges does RFC 1918 define, and why can't they be used on the Internet?

<details><summary>Answer</summary>

10.0.0.0/8, 172.16.0.0/12 and 192.168.0.0/16. They are reused by many organisations, so they are not unique and Internet routers do not route them; NAT translates them to public addresses.

</details>

**Q3.** Compress `2001:0db8:0000:0000:0abc:0000:0000:0001`.

<details><summary>Answer</summary>

`2001:db8::abc:0:0:1` — leading zeros removed, and only the first of the two equal-length zero runs is replaced with `::` (`2001:db8:0:0:abc::1` is also valid; RFC 5952 recommends compressing the first longest run, giving `2001:db8::abc:0:0:1`).

</details>

**Q4.** What EUI-64 interface ID does IOS build from MAC `0c1a.2b3c.4d5e`?

<details><summary>Answer</summary>

Insert FFFE: `0c1a:2bff:fe3c:4d5e`; flip the U/L bit of `0c` (0000 1100 → 0000 1110 = `0e`): `0e1a:2bff:fe3c:4d5e`.

</details>

**Q5.** Which IPv6 address type is automatically created on every IPv6-enabled interface and never routed?

<details><summary>Answer</summary>

The link-local address in fe80::/10.

</details>

**Q6.** What replaces ARP in IPv6, and which multicast group is the request sent to?

<details><summary>Answer</summary>

ICMPv6 Neighbor Discovery: a Neighbor Solicitation (type 135) sent to the solicited-node multicast address ff02::1:ffXX:XXXX built from the last 24 bits of the target address, answered by a Neighbor Advertisement (type 136).

</details>

**Q7.** A router has IPv6 addresses configured but hosts receive no SLAAC prefix. What global command is most likely missing?

<details><summary>Answer</summary>

`ipv6 unicast-routing`. Without it IOS acts as an IPv6 host: it does not forward IPv6 packets or send Router Advertisements.

</details>

**Q8.** What is the difference between a unique local address and a global unicast address?

<details><summary>Answer</summary>

ULAs (fc00::/7, in practice fd00::/8) are for internal use only and not routed on the Internet, like RFC 1918 space. GUAs (2000::/3) are globally unique and Internet routable.

</details>

**Q9.** Where does a SLAAC host obtain its default gateway address?

<details><summary>Answer</summary>

From the source address of the Router Advertisement, which is the router's link-local address — not from DHCPv6.

</details>

**Q10.** Which IPv6 multicast addresses mean "all nodes" and "all routers" on the local link?

<details><summary>Answer</summary>

ff02::1 (all nodes) and ff02::2 (all routers).

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-04-01-dual-stack-addressing](labs/ccna-lab-04-01-dual-stack-addressing/README.md) | 1 Fundamentals | Dual-stack IPv4/IPv6: static GUA, EUI-64, manual link-local, SLAAC clients, NDP verification | Beginner |
| [ccna-lab-04-02-ipv6-dhcpv6-static-routing](labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) | 2 Intermediate | IPv6 /48-per-site plan, SLAAC + stateless DHCPv6 vs stateful DHCPv6 via RA flags, recursive/fully specified/host/default IPv6 static routes | Intermediate |
| [ccna-lab-04-03-dual-stack-troubleshooting](labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) | 3 Advanced | Six-fault dual-stack hunt: IPv6 routing off, non-/64 prefix, suppressed RAs, wrong next hop, missing IPv4 default, wrong host gateway | Advanced |
| [ccna-lab-04-04-private-ipv4-and-ipv6-anycast](labs/ccna-lab-04-04-private-ipv4-and-ipv6-anycast/README.md) | 1 Fundamentals | Classify and use the three RFC 1918 blocks, prove private space stops at the ISP, add PAT; one IPv6 anycast address on two routers with failover | Beginner |
| [ccna-lab-04-05-eui64-derivation-anycast-ospfv3](labs/ccna-lab-04-05-eui64-derivation-anycast-ospfv3/README.md) | 2 Intermediate | Derive modified EUI-64 IDs by hand (U/L bit inversion), reverse lookups, Linux EUI-64 vs stable-privacy vs temporary addresses, anycast via OSPFv3 with nearest-instance and failover tests | Intermediate |
| [ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults](labs/ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults/README.md) | 3 Advanced | Predict and verify solicited-node/MLD/PIM groups and 33:33 MACs, MLD querier, multicast scope vs shared MAC; fix anycast DAD, cloned-MAC EUI-64 and U/L-bit ACL faults | Advanced |

Previous: [03 — Ethernet and Switching](../03-ethernet-and-switching/README.md) · Next: [05 — Subnetting and VLSM](../05-subnetting-and-vlsm/README.md)

### References

- RFC 1918 — Address Allocation for Private Internets: <https://www.rfc-editor.org/rfc/rfc1918>
- RFC 4291 — IPv6 Addressing Architecture: <https://www.rfc-editor.org/rfc/rfc4291>
- RFC 4861 — Neighbor Discovery for IPv6; RFC 4862 — SLAAC: <https://www.rfc-editor.org/rfc/rfc4861>, <https://www.rfc-editor.org/rfc/rfc4862>
- RFC 5952 — IPv6 Text Representation; RFC 4193 — Unique Local Addresses: <https://www.rfc-editor.org/rfc/rfc5952>
- Cisco — IPv6 Addressing and Basic Connectivity Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipv6_basic/configuration/xe-16/ip6b-xe-16-book.html>

## ملخص بالعربية

عنوان IPv4 مكون من 32 بت مقسمة إلى جزء الشبكة وجزء المضيف حسب الـ Subnet mask. من العنوان
والقناع نحسب عنوان الشبكة والـ Broadcast ونطاق العناوين القابلة للاستخدام. نطاقات RFC 1918
الخاصة (10.0.0.0/8 و172.16.0.0/12 و192.168.0.0/16) تُستخدم داخل المؤسسات ولا تُوجّه على الإنترنت،
لذلك نحتاج إلى NAT. وجود العناوين الخاصة جاء بسبب نفاد عناوين IPv4.

عنوان IPv6 طوله 128 بت ويُكتب بثماني مجموعات ست عشرية، ويمكن اختصاره بحذف الأصفار البادئة
واستبدال سلسلة واحدة فقط من الأصفار بـ `::`. أنواع العناوين: Global unicast (2000::/3) للإنترنت،
وUnique local (fd00::/8) للاستخدام الداخلي، وLink-local (fe80::/10) الذي يُنشأ تلقائياً على كل
واجهة ولا يُوجّه، وMulticast (ff00::/8) الذي يحل محل الـ Broadcast غير الموجود في IPv6، وAnycast.
طريقة EUI-64 تبني معرّف الواجهة من عنوان MAC بإدخال FFFE في المنتصف وقلب البت السابع.

بروتوكول NDP يستبدل ARP عبر رسائل NS/NA، ويتيح SLAAC للمضيف بناء عنوانه من البادئة الموجودة في
رسالة RA، ويحصل على الـ Default gateway من عنوان Link-local الخاص بالراوتر. لا ترسل الراوترات
رسائل RA إلا بعد تفعيل `ipv6 unicast-routing`. للتحقق استخدم `show ipv6 interface brief`
و`show ipv6 neighbors` على الراوتر، و`ipconfig /all` أو `ip -6 address` على الأجهزة.
