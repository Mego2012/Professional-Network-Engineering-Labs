# Module 05 — Subnetting and VLSM

**Scope:** Exam — CCNA 200-301 v1.1 (1.6 Configure and verify IPv4 addressing and subnetting; 1.8 IPv6 prefixes)

Subnetting is the most practised skill on the CCNA: you must calculate quickly
and without a calculator. This module gives a repeatable method for fixed-length
subnetting, Variable Length Subnet Masking (VLSM), route summarisation, /31
point-to-point links and IPv6 prefix planning, with fully worked examples.

## Learning Objectives

- Calculate network, broadcast, first/last usable host and host count for any IPv4 address and prefix in under 30 seconds.
- Choose the smallest prefix that satisfies a host or subnet requirement.
- Design a VLSM addressing plan from a single block, largest requirement first, without overlap and with room for growth.
- Summarise contiguous subnets into one route and recognise when a summary over-claims address space.
- Use /30, /31 and /32 correctly for links and loopbacks.
- Plan IPv6 subnets from a /48 site prefix.
- Implement and verify an addressing plan on Cisco routers.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 1.6 Configure and verify IPv4 addressing and subnetting | Whole module; Lab 05-01 |
| 1.8 Configure and verify IPv6 addressing and prefix | Key Concepts — IPv6 prefix planning |
| 3.1 / 3.2 Routing table prefixes and longest prefix match (foundation) | Key Concepts — Summarisation |

## Key Concepts

### The powers of two you must know

| Host bits (h) | 2^h | Usable hosts (2^h − 2) | Prefix | Mask (last non-255 octet) | Block size |
|---|---|---|---|---|---|
| 2 | 4 | 2 | /30 | 252 | 4 |
| 3 | 8 | 6 | /29 | 248 | 8 |
| 4 | 16 | 14 | /28 | 240 | 16 |
| 5 | 32 | 30 | /27 | 224 | 32 |
| 6 | 64 | 62 | /26 | 192 | 64 |
| 7 | 128 | 126 | /25 | 128 | 128 |
| 8 | 256 | 254 | /24 | 255.255.255.0 | 1 (3rd octet) |
| 9 | 512 | 510 | /23 | 254 (3rd octet) | 2 |
| 10 | 1024 | 1022 | /22 | 252 (3rd octet) | 4 |
| 12 | 4096 | 4094 | /20 | 240 (3rd octet) | 16 |

Two rules:

- **Hosts per subnet** = 2^h − 2 (network and broadcast are reserved). Exceptions: /31 has 2 usable addresses on point-to-point links (RFC 3021), /32 identifies a single host (loopbacks).
- **Number of subnets** created by borrowing *s* bits = 2^s.

### The block-size (magic number) method

1. Find the **interesting octet** — where the mask is neither 255 nor 0.
2. **Block size** = 256 − mask value in that octet.
3. **Network** = largest multiple of the block size ≤ the address's value in that octet.
4. **Broadcast** = next network − 1. First host = network + 1; last host = broadcast − 1.

**Worked example 1 — `10.20.147.93/21`.** Mask `255.255.248.0`, interesting
octet 3, block 256 − 248 = 8. Multiples of 8: …, 144, 152. 147 → **144**.

| Item | Value |
|---|---|
| Network | 10.20.144.0/21 |
| First usable | 10.20.144.1 |
| Last usable | 10.20.151.254 |
| Broadcast | 10.20.151.255 |
| Hosts | 2^11 − 2 = 2046 |

**Worked example 2 — `192.168.5.130/27`.** Block 32 in octet 4: 128 ≤ 130 < 160 →
network 192.168.5.128, broadcast .159, hosts .129–.158 (30).

**Worked example 3 — choosing a prefix.** "A LAN needs 450 hosts." 2^8 − 2 = 254
is too small, 2^9 − 2 = 510 fits → 9 host bits → **/23**.

**Worked example 4 — "fixed-length subnets".** Split 172.16.0.0/16 into at least
100 subnets: 2^7 = 128 ≥ 100 → borrow 7 bits → /23, each with 510 hosts.
Subnets: 172.16.0.0, 172.16.2.0, 172.16.4.0 … 172.16.254.0.

### VLSM — variable-length subnet masking

Fixed-length subnetting wastes space: a /24 for a two-address WAN link wastes 252
addresses. VLSM gives each segment the smallest prefix that fits, carved from one
block. The method:

1. List requirements and add **growth** (commonly 20–30 %).
2. Sort from **largest to smallest**.
3. Assign each the smallest prefix that fits, starting at the beginning of the
   block and always on a **boundary** that is a multiple of its own block size.
4. Allocate point-to-point links (/30 or /31) and loopbacks (/32) last, from a
   dedicated range at the end.
5. Record the unused space for future growth.

```mermaid
flowchart LR
    B["172.16.0.0/22<br/>1024 addresses"] --> A1["172.16.0.0/24<br/>HQ 200 hosts"]
    B --> A2["172.16.1.0/25<br/>Branch1 100 hosts"]
    B --> A3["172.16.1.128/26<br/>Branch2 50 hosts"]
    B --> A4["172.16.1.192/27<br/>Branch3 20 hosts"]
    B --> A5["172.16.1.224/28<br/>3 x /30 WAN links"]
    B --> A6["172.16.1.240/28<br/>loopbacks /32"]
    B --> A7["172.16.2.0/23<br/>free for growth"]
```

That plan is implemented step by step in [Lab 05-01](labs/ccna-lab-05-01-vlsm-design/README.md).

Why largest-first? A block must start on a multiple of its size. Placing small
blocks first fragments the space: if a /30 takes 172.16.0.0, the next /24 cannot
start until 172.16.1.0, wasting 252 addresses.

### Route summarisation

A summary (aggregate) route advertises several contiguous subnets with a single
shorter prefix. To find it, write the networks in binary and keep the common
leading bits.

**Example.** 10.1.4.0/24, 10.1.5.0/24, 10.1.6.0/24, 10.1.7.0/24:

| Third octet | Binary |
|---|---|
| 4 | 0000 01**00** |
| 5 | 0000 01**01** |
| 6 | 0000 01**10** |
| 7 | 0000 01**11** |

The first 6 bits of the third octet are common → 16 + 6 = 22 → **10.1.4.0/22**.
A quick check: a /22 covers a block of 4 in the third octet starting on a
multiple of 4 — 4, 5, 6, 7. ✔

If the networks were 10.1.5.0–10.1.8.0, no single /22 covers exactly those
four; the smallest single summary (10.1.0.0/20) would also attract traffic for
10.1.0–4 and 10.1.9–15. Over-summarising can black-hole or mis-route traffic, so
good VLSM design places each site's subnets inside one aligned block.

### Point-to-point links: /30 versus /31

| Prefix | Addresses | Usable | Notes |
|---|---|---|---|
| /30 | 4 | 2 | Classic choice, works everywhere |
| /31 | 2 | 2 | RFC 3021, no network/broadcast; IOS warns "% Warning: use /31 mask on non point-to-point interface cautiously" on Ethernet but it works |
| /32 | 1 | 1 | Loopbacks, router IDs, host routes |

### IPv6 prefix planning

IPv6 removes host-count arithmetic for LANs: **every LAN is a /64**. Planning is
about the bits between the site prefix and /64.

| Level | Prefix | Count |
|---|---|---|
| Organisation (from RIR/ISP) | /32 or /40 | — |
| Site | /48 | 65,536 /64 subnets per site |
| Building / zone (optional) | /52 or /56 | 16 or 256 per site |
| LAN / VLAN | /64 | — |
| Point-to-point | /64 (or /127) | — |
| Loopback | /128 | — |

Encode meaning in the subnet ID: `2001:db8:<site>:<vlan>::/64`, for example
`2001:db8:1:10::/64` for VLAN 10 at site 1 (subnet ID is written in hex, so VLAN
10 appears as "10", not "a" — a readability convention, not decimal conversion).
Nibble boundaries (multiples of 4 bits) keep prefixes human-readable.

## Configuration Reference

```text
! VLSM-designed interfaces (from Lab 05-01)
interface GigabitEthernet0/0
 description HQ LAN 200 hosts
 ip address 172.16.0.1 255.255.255.0
!
interface GigabitEthernet0/1
 description WAN to BR1 172.16.1.224/30
 ip address 172.16.1.225 255.255.255.252
!
interface Loopback0
 ip address 172.16.1.241 255.255.255.255
!
! /31 on a point-to-point Ethernet link
interface GigabitEthernet0/3
 ip address 10.255.0.0 255.255.255.254
!
! Summary static route: one entry covers all branch LANs inside 172.16.1.0/24
ip route 172.16.1.0 255.255.255.0 Null0 250   ! discard route for the aggregate (optional)
!
! IPv6 /64 per LAN, /127 for a link
interface GigabitEthernet0/0
 ipv6 address 2001:db8:0:10::1/64
interface GigabitEthernet0/3
 ipv6 address 2001:db8:ffff:9::/127
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip interface brief` | Correct address on each interface |
| `show ip interface Gi0/0 \| include Internet address` | Address **and prefix length** (masks are where typos hide) |
| `show ip route connected` | One `C` route per subnet with the intended prefix, plus `L` /32 local routes |
| `show ip route 172.16.1.130` | Longest-match lookup: which entry (and prefix) a given address uses |
| `show running-config \| include ip address` | Quick audit of every address and mask on the device |
| `show ipv6 route connected` | /64 per LAN |
| `ping` from each gateway to a host at the **first and last** usable address | Proves mask and boundaries are right |

## Troubleshooting

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| Overlapping subnets | `% 172.16.1.128 overlaps with GigabitEthernet0/1` when configuring | IOS refuses overlapping connected networks on one router | Re-check boundaries; allocate largest first |
| Overlap on different routers | Intermittent reachability, routes flapping between sites | `show ip route` shows the same prefix from two directions | Fix the plan; overlaps across routers are not detected by IOS |
| Address is network/broadcast | `% Bad mask /26 for address 172.16.1.128` (IOS rejects the network address) | Address not usable | Use the first usable address |
| Host mask too short | Host cannot reach some remote hosts it thinks are local | Compare host mask with router | Correct mask |
| Host mask too long | Host cannot reach part of its own LAN; may treat gateway as remote | Same | Correct mask |
| Summary covers unassigned space | Traffic to unused addresses loops or is black-holed | `show ip route` for an unused address | Add a Null0 discard route or tighten the summary |

```mermaid
flowchart TD
    A["Need to address a new segment"] --> B["Hosts required + growth"]
    B --> C["Smallest h with 2^h - 2 >= hosts"]
    C --> D["Prefix = 32 - h"]
    D --> E["Next free boundary that is a multiple of the block size"]
    E --> F{"Overlaps an existing allocation?"}
    F -- Yes --> E
    F -- No --> G["Record in IPAM / addressing table and configure"]
```

## Knowledge Check

**Q1.** What are the network and broadcast addresses for 10.10.77.200/19?

<details><summary>Answer</summary>

Mask 255.255.224.0, block 32 in octet 3; 77 falls in 64–95. Network 10.10.64.0, broadcast 10.10.95.255.

</details>

**Q2.** Which prefix gives at least 60 usable hosts with the least waste?

<details><summary>Answer</summary>

/26 — 2^6 − 2 = 62 usable hosts.

</details>

**Q3.** How many /27 subnets fit into a /24, and how many usable hosts does each have?

<details><summary>Answer</summary>

2^(27−24) = 8 subnets, each with 30 usable hosts.

</details>

**Q4.** Is 172.16.1.192/26 a valid network address? Explain.

<details><summary>Answer</summary>

Yes. A /26 has block size 64 in the last octet and 192 is a multiple of 64, so 172.16.1.192/26 (hosts .193–.254, broadcast .255) is a valid network.

</details>

**Q5.** Summarise 192.168.16.0/24 through 192.168.23.0/24 with a single route.

<details><summary>Answer</summary>

Eight /24s starting at 16 (a multiple of 8): 192.168.16.0/21.

</details>

**Q6.** Why do you allocate the largest subnets first in VLSM?

<details><summary>Answer</summary>

Each block must start on a multiple of its own size. Allocating large blocks first keeps them aligned and packs small blocks into the remaining gaps, avoiding fragmentation and wasted space.

</details>

**Q7.** How many usable addresses does a /31 provide and where is it appropriate?

<details><summary>Answer</summary>

Two, with no network or broadcast address (RFC 3021). It is appropriate on point-to-point links between two routers, saving half of the space a /30 uses.

</details>

**Q8.** A host is configured 172.16.1.165/27 with default gateway 172.16.1.129. Why can't it reach other subnets?

<details><summary>Answer</summary>

With /27 (block 32) the host is in 172.16.1.160/27 (.161–.190), but the gateway 172.16.1.129 belongs to 172.16.1.128/27. A default gateway must be in the host's own subnet; the host cannot ARP for it. Either the host mask should be /26 (if the LAN is 172.16.1.128/26) or the gateway must be an address in .160/27.

</details>

**Q9.** How many /64 subnets are available in a /48 IPv6 site prefix?

<details><summary>Answer</summary>

2^(64−48) = 65,536.

</details>

**Q10.** Which address is the last usable host in 10.0.8.0/22?

<details><summary>Answer</summary>

The /22 spans 10.0.8.0–10.0.11.255, so the last usable host is 10.0.11.254.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-05-01-vlsm-design](labs/ccna-lab-05-01-vlsm-design/README.md) | 1 Fundamentals | Design a VLSM plan from host requirements (full worked solution) and implement it on a hub-and-spoke WAN | Intermediate |
| [ccna-lab-05-02-route-summarization](labs/ccna-lab-05-02-route-summarization/README.md) | 2 Intermediate | Summarize branch LANs into /22 routes, handle a moved /24 by longest match, stop summary loops with Null0 and announce one /20 supernet to the ISP | Intermediate |
| [ccna-lab-05-03-readdressing-overlap](labs/ccna-lab-05-03-readdressing-overlap/README.md) | 3 Advanced | Re-address a merged company with overlapping and exhausted subnets inside 10.40.0.0/21 using a staged, secondary-address migration | Advanced |

Previous: [04 — IPv4 and IPv6 Addressing](../04-ipv4-and-ipv6-addressing/README.md) · Next: [06 — VLANs and Trunking](../06-vlans-and-trunking/README.md)

### References

- RFC 4632 — Classless Inter-domain Routing (CIDR): <https://www.rfc-editor.org/rfc/rfc4632>
- RFC 3021 — Using 31-Bit Prefixes on IPv4 Point-to-Point Links: <https://www.rfc-editor.org/rfc/rfc3021>
- RFC 6164 — Using 127-Bit IPv6 Prefixes on Inter-Router Links: <https://www.rfc-editor.org/rfc/rfc6164>
- Cisco — IP Addressing and Subnetting for New Users: <https://www.cisco.com/c/en/us/support/docs/ip/routing-information-protocol-rip/13788-3.html>

## ملخص بالعربية

الـ Subnetting هو تقسيم شبكة كبيرة إلى شبكات فرعية أصغر. عدد المضيفين في الشبكة الفرعية يساوي
2^h − 2 حيث h عدد بتات المضيف، وعدد الشبكات الفرعية الناتجة عن استعارة s بت يساوي 2^s. الطريقة
السريعة هي حساب حجم الكتلة (Block size = 256 − قيمة القناع في الخانة المهمة)، ثم إيجاد أكبر مضاعف
لحجم الكتلة أصغر من أو يساوي قيمة العنوان، فيكون هو عنوان الشبكة، والـ Broadcast هو الشبكة التالية
ناقص واحد.

تقنية VLSM تعطي كل شبكة أصغر بادئة تكفيها من نفس الكتلة: نرتب المتطلبات من الأكبر إلى الأصغر،
ونبدأ كل شبكة على حد يساوي مضاعف حجمها، ثم نخصص روابط WAN بـ /30 أو /31 والـ Loopbacks بـ /32
في النهاية، ونترك مساحة للنمو. الـ Summarization يجمع عدة شبكات متتالية في مسار واحد بأخذ البتات
المشتركة، ويجب الحذر من تلخيص يغطي عناوين غير مخصصة.

في IPv6 كل شبكة LAN هي /64 دائماً، والتخطيط يكون في البتات بين بادئة الموقع /48 والـ /64، أي 65,536
شبكة لكل موقع. تحقق من خطتك بالأوامر `show ip interface brief` و`show ip route connected`،
واختبر الاتصال بأول وآخر عنوان قابل للاستخدام في كل شبكة.
