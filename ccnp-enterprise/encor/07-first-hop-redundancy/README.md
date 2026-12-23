# Module 07 — First Hop Redundancy Protocols

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: IP Services — configure first hop redundancy protocols such as HSRP and VRRP; Architecture: high-availability techniques such as redundancy, FHRP and SSO). GLBP is covered for comparison as **Beyond the exam** material.

End hosts are normally configured with a single default gateway. If that
router fails, hosts lose off-subnet connectivity even when a second router is
available. First hop redundancy protocols (FHRPs) let two or more routers share
a **virtual IP and virtual MAC** so the gateway survives a failure transparently.

## Learning Objectives

- Explain the problem FHRPs solve and the virtual IP / virtual MAC model.
- Configure and verify HSRPv1/v2: priority, preemption, timers, authentication and object tracking.
- Configure and verify VRRPv2/v3 and explain the differences from HSRP.
- Describe GLBP's AVG/AVF roles and per-host load balancing.
- Design FHRP load sharing across VLANs and align it with the STP/MST root.
- Troubleshoot dual-active, flapping and tracking problems.

## Exam Mapping

| ENCOR v1.2 topic | Depth | Covered in |
|---|---|---|
| IP Services — configure FHRPs such as HSRP and VRRP | Configure | Key Concepts; Configuration Reference; Lab 07-01 |
| Architecture — high-availability techniques (redundancy, FHRP, SSO) | Explain | Key Concepts → FHRP in high-availability design |
| GLBP | Supplementary | Beyond the exam; Lab 07-01 Task 5 |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page.

## Key Concepts

### The virtual gateway model

```mermaid
flowchart TB
    PC["Hosts<br/>default gateway 10.0.10.1"] --> SW["Access switch"]
    SW --> R1["R1 Gi0/0.10<br/>10.0.10.2<br/>HSRP Active, priority 110"]
    SW --> R2["R2 Gi0/0.10<br/>10.0.10.3<br/>HSRP Standby, priority 100"]
    R1 -. "Hellos to 224.0.0.102 (v2)" .- R2
    VIP["Virtual IP 10.0.10.1<br/>Virtual MAC 0000.0c9f.f00a"] -.-> R1
```

Hosts ARP for the virtual IP and receive the virtual MAC from the active router.
After a failover the new active router sends a gratuitous ARP so switches update
their MAC tables; hosts keep the same ARP entry.

### HSRP

| Item | HSRPv1 | HSRPv2 |
|---|---|---|
| Multicast address | 224.0.0.2 | 224.0.0.102 (IPv6: FF02::66) |
| Groups | 0–255 | 0–4095 |
| Virtual MAC | `0000.0c07.acXX` | `0000.0c9f.fXXX` (XXX = group in hex) |
| IPv6 | No | Yes |
| Millisecond timers | Yes | Yes |

- Roles: **active**, **standby**, others **listen**.
- Election: highest priority (default 100), then highest interface IP.
- **Preemption is disabled by default** — a recovered higher-priority router does not take over unless `standby X preempt` is configured. Use `preempt delay minimum` so the routing table converges first.
- Timers: hello 3 s, hold 10 s by default; sub-second with `standby X timers msec 200 msec 750` (consider BFD instead where supported).
- **Object tracking** lowers priority when an uplink or route fails: `standby X track 1 decrement 20`. Tracking is useless without preemption on the peer.
- Authentication: plain text (default "cisco" in v1) or MD5 (`standby X authentication md5 key-string ...`).

States: Initial → Learn → Listen → Speak → Standby → Active.

### VRRP

VRRP (RFC 5798 for v3, RFC 3768 for v2) is the open-standard equivalent.

| Item | HSRP | VRRP |
|---|---|---|
| Standard | Cisco | IETF |
| Roles | Active / Standby | Master / Backup (all backups equal) |
| Multicast | 224.0.0.2 / .102 | 224.0.0.18 (IP protocol 112) |
| Virtual MAC | `0000.0c07.acXX` / `0000.0c9f.fXXX` | `0000.5e00.01XX` (IPv4) |
| Preemption default | Off | **On** |
| Hello | 3 s | 1 s (advertisement interval) |
| VIP may equal an interface IP | No | Yes (owner gets priority 255) |
| Object tracking | Yes | Yes (Cisco extension) |

On IOS-XE 16+ VRRPv3 uses `fhrp version vrrp v3` and an address-family
syntax; classic IOS 15.x uses `vrrp N ip A.B.C.D` (VRRPv2).

### GLBP (Beyond the exam)

GLBP adds load balancing within one group. The **AVG** (Active Virtual Gateway,
highest priority) answers ARP requests for the virtual IP with different virtual
MACs, each owned by an **AVF** (Active Virtual Forwarder, up to 4 per group).
Load-balancing methods: `round-robin` (default), `weighted`, `host-dependent`.
GLBP weighting with tracking can stop a router acting as AVF when its uplink
fails. Virtual MACs: `0007.b4XX.XXYY`. Multicast 224.0.0.102, UDP 3222.

### FHRP in high-availability design

- **Load sharing across VLANs:** make R1 active for odd VLANs and R2 for even VLANs (or per MST instance) so both uplinks carry traffic.
- **Alignment with STP:** the FHRP active router should also be the STP root (or MST instance root) for the same VLANs; otherwise traffic crosses the distribution interconnect unnecessarily ([Module 01](../01-advanced-layer2-switching/README.md)).
- **SSO and NSF** on dual-supervisor or StackWise Virtual systems keep forwarding during a control-plane switchover; with StackWise Virtual / VSS the pair is a single logical gateway and FHRP is not needed.
- **Routed access** designs move the gateway to the access switch and remove FHRP altogether.

### Beyond the exam

- **HSRP and BFD:** `standby bfd` (IOS-XE) gives sub-second detection without aggressive hellos.
- **HSRP for IPv6:** `standby version 2`, `standby 1 ipv6 autoconfig`; hosts learn the virtual link-local via RA.
- **Anycast gateway** in SD-Access and EVPN fabrics replaces FHRP entirely.

## Configuration Reference

HSRPv2 with tracking and authentication (IOS 15.x / IOS-XE):

```text
track 1 interface GigabitEthernet0/1 line-protocol
interface GigabitEthernet0/0.10
 encapsulation dot1Q 10
 ip address 10.0.10.2 255.255.255.0
 standby version 2
 standby 10 ip 10.0.10.1
 standby 10 priority 110
 standby 10 preempt delay minimum 30
 standby 10 authentication md5 key-string CHANGE_ME_LAB_ONLY
 standby 10 track 1 decrement 20
```

VRRPv2 (IOS 15.x):

```text
interface GigabitEthernet0/0.20
 encapsulation dot1Q 20
 ip address 10.0.20.3 255.255.255.0
 vrrp 20 ip 10.0.20.1
 vrrp 20 priority 110
 vrrp 20 track 1 decrement 20
```

VRRPv3 (IOS-XE 16+):

```text
fhrp version vrrp v3
interface GigabitEthernet2.20
 vrrp 20 address-family ipv4
  address 10.0.20.1 primary
  priority 110
  track 1 decrement 20
```

GLBP:

```text
interface GigabitEthernet0/0.30
 glbp 30 ip 10.0.30.1
 glbp 30 priority 110
 glbp 30 preempt
 glbp 30 load-balancing round-robin
 glbp 30 weighting 100 lower 70 upper 90
 glbp 30 weighting track 1 decrement 40
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show standby brief` | Group, priority, `P` (preempt), state Active/Standby, active and standby addresses, VIP |
| `show standby GigabitEthernet0/0.10 10` | Virtual MAC, hello/hold timers, tracked objects and decrement, authentication |
| `show vrrp brief` | Group, priority, owner, master address, state |
| `show glbp brief` | AVG (`Active` in Fwd `-` row) and AVF rows (`Fwd 1`, `Fwd 2`) |
| `show track` | Object state and which FHRP groups track it |
| `show ip arp 10.0.10.1` (on a host or switch SVI) | Resolves to the virtual MAC |
| `debug standby events` (lab only) | State transitions and reason |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Both routers Active (dual active) | Hellos not exchanged: VLAN/trunk problem, ACL blocking 224.0.0.102 or 224.0.0.18, group or version mismatch, authentication mismatch | `show standby`; check trunk, `debug standby packets` |
| Recovered router does not take over | Preemption not configured | `standby X preempt` |
| Tracking does not cause failover | Peer lacks preempt, or decrement too small to drop below peer priority | Recalculate priorities |
| Failover flaps | Tracked interface flapping, very aggressive timers | `preempt delay`, dampening, BFD |
| Hosts lose connectivity after failover for minutes | Switch MAC table not updated (gratuitous ARP lost) or different virtual MACs (group mismatch) | `show standby` virtual MAC on both routers |
| `%HSRP-4-DUPADDR` | Duplicate address or looped VLAN | Check IP plan, STP |
| Traffic always crosses the interconnect | FHRP active ≠ STP root | Align priorities |

## Knowledge Check

**Q1.** What is the HSRPv2 virtual MAC for group 10?

<details><summary>Answer</summary>

`0000.0c9f.f00a` — the last three hex digits are the group number (10 = 0x00A).

</details>

**Q2.** Is preemption enabled by default in HSRP? In VRRP?

<details><summary>Answer</summary>

HSRP: no. VRRP: yes.

</details>

**Q3.** R1 has HSRP priority 110 and tracks its uplink with decrement 5; R2 has priority 100 with preempt. R1's uplink fails. Does R2 become active?

<details><summary>Answer</summary>

No. R1 drops to 105, still higher than 100. The decrement must lower R1 below R2 (e.g. decrement 20 → 90).

</details>

**Q4.** Which multicast address and protocol does VRRP use?

<details><summary>Answer</summary>

224.0.0.18, IP protocol 112.

</details>

**Q5.** What does the GLBP AVG do?

<details><summary>Answer</summary>

It answers ARP requests for the virtual IP and hands out different virtual MACs belonging to the AVFs, distributing hosts across gateways.

</details>

**Q6.** Why should the HSRP active router be the STP root for the same VLAN?

<details><summary>Answer</summary>

Otherwise frames from access switches travel to the root bridge first and then across the distribution interconnect to the active gateway, adding a hop and loading the interconnect.

</details>

**Q7.** Can a VRRP virtual IP be the same as a real interface address?

<details><summary>Answer</summary>

Yes. The router owning that address becomes the IP address owner with priority 255 and is always master while it is up. HSRP does not allow this.

</details>

**Q8.** Both routers show HSRP Active for the same group. Name two causes.

<details><summary>Answer</summary>

Hellos are not reaching each other (VLAN not allowed on a trunk, ACL, broken link) or a configuration mismatch (group number, version, authentication).

</details>

**Q9.** Why use `preempt delay minimum`?

<details><summary>Answer</summary>

To give a recovering router time to bring up its routing protocols and uplinks before it takes back the active role; otherwise it would black-hole traffic briefly.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-07-02-hsrpv2-vrrpv3-gateway-basics](labs/encor-lab-07-02-hsrpv2-vrrpv3-gateway-basics/README.md) | Fundamentals | Exam | HSRPv2 and VRRPv3 election, virtual MAC, preemption defaults, measured failover |
| [encor-lab-07-01-hsrp-vrrp-glbp](labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md) | Intermediate | Exam (GLBP part supplementary) | HSRPv2 with authentication and object tracking, VRRPv2 load sharing, GLBP comparison |
| [encor-lab-07-03-fhrp-ipsla-dual-stack-fault-hunt](labs/encor-lab-07-03-fhrp-ipsla-dual-stack-fault-hunt/README.md) | Advanced | Exam | Five-fault hunt: HSRPv2 IPv6, VRRPv3 dual stack, MD5 key chain, tracking decrement, pinned IP SLA probe, preemption delay |

## References

- RFC 5798, *Virtual Router Redundancy Protocol (VRRP) Version 3* — <https://www.rfc-editor.org/rfc/rfc5798>
- RFC 2281, *Cisco Hot Standby Router Protocol (HSRP)* — <https://www.rfc-editor.org/rfc/rfc2281>
- Cisco, *First Hop Redundancy Protocols Configuration Guide* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipapp_fhrp/configuration/xe-16/fhp-xe-16-book.html>

## ملخص بالعربية

بروتوكولات FHRP تحل مشكلة اعتماد الأجهزة على بوابة افتراضية واحدة؛ إذ يشترك راوتران أو
أكثر في عنوان IP افتراضي وعنوان MAC افتراضي، فيستمر عمل البوابة عند تعطل أحدهما.

بروتوكول HSRP خاص بسيسكو: الراوتر active يمرّر الحركة والراوتر standby ينتظر. يتم
الاختيار حسب الأولوية (الافتراضية 100) ثم أعلى عنوان IP. الـ preemption غير مفعّل افتراضياً
في HSRP. ميزة object tracking تخفض الأولوية عند تعطل الرابط الصاعد، ولا تفيد إلا إذا كان
الـ preempt مفعلاً على الراوتر الآخر. الإصدار الثاني HSRPv2 يستخدم العنوان 224.0.0.102
ويدعم 4096 مجموعة و IPv6.

بروتوكول VRRP قياسي (master/backup)، يستخدم 224.0.0.18، والـ preemption فيه مفعّل
افتراضياً، ويمكن أن يكون العنوان الافتراضي هو عنوان واجهة حقيقية. أما GLBP فيوزع الحمل
داخل المجموعة نفسها: الـ AVG يرد على طلبات ARP بعناوين MAC مختلفة يملكها الـ AVFs.

في التصميم يُفضَّل توزيع الـ VLANs بين الراوترين ومطابقة الراوتر النشط مع جذر STP لنفس
الـ VLAN.
