# Module 02 — Advanced EIGRP Troubleshooting

**Scope:** Exam — ENARSI 300-410 v1.1 (1.9 Troubleshoot EIGRP classic and named mode; also 1.3, 1.5)

EIGRP is simple to enable and surprisingly subtle to troubleshoot: neighbors depend
on a short list of matching parameters, while path choice depends on the
feasibility condition, stub status, split horizon, summarization and filtering.
This module covers classic and named mode side by side, because ENARSI tickets mix
both. Background: [ENCOR 04 — EIGRP](../../encor/04-eigrp/README.md).

## Learning Objectives

- Convert classic-mode EIGRP to named mode and map each classic command to its named-mode location.
- Troubleshoot neighbor formation: AS number, K values, subnet, authentication, passive interfaces, ACLs.
- Configure and troubleshoot MD5 and HMAC-SHA-256 authentication with key chains and key lifetimes.
- Apply the feasibility condition to predict successors, feasible successors and unequal-cost load balancing with `variance`.
- Explain classic vs wide metrics, `metric rib-scale` and the effect of `delay` and `bandwidth`.
- Configure stub routing options and explain why stubs limit query scope and prevent SIA.
- Troubleshoot summarization, split horizon and filtering (`distribute-list`, `offset-list`, route maps).
- Operate EIGRP for IPv6 under a named-mode address family.

## Exam Mapping

| ENARSI v1.1 objective | Section |
|---|---|
| 1.9.a Address families (IPv4, IPv6) | Named mode |
| 1.9.b Neighbor relationship and authentication | Neighbor requirements, Authentication |
| 1.9.c Loop-free path selection (RD, FD, FC, successor, feasible successor, stuck in active) | DUAL |
| 1.9.d Stubs | Stub routing |
| 1.9.e Load balancing (equal and unequal cost) | Load balancing |
| 1.9.f Metrics | Metrics |
| 1.3 / 1.5 Loop prevention, summarization | Split horizon, Summarization, Filtering |
| 1.7 VRF-Lite (EIGRP in a VRF) | Named mode structure; lab 02-03 |
| 1.8 BFD for EIGRP | Lab 02-03 (`af-interface … bfd`); BFD theory in [01 — Advanced OSPF](../01-advanced-ospf/README.md#bidirectional-forwarding-detection-bfd) |

## Key Concepts

### Neighbor requirements

| Must match | Does not need to match |
|---|---|
| AS number (classic) / `autonomous-system` (named) | Hello and hold timers (but hold must exceed peer's hello) |
| K values (`metric weights`) | Router ID (but duplicates break external routes) |
| Primary subnet of the interface | Interface MTU |
| Authentication mode and key (key ID and string) | |
| Interface not passive; 224.0.0.10 / protocol 88 not filtered | |

EIGRP forms neighbors only from the **primary** address; a secondary-address
mismatch logs `neighbor not on common subnet`. K-value mismatches log
`%DUAL-5-NBRCHANGE: ... K-value mismatch`.

### DUAL terminology

| Term | Meaning |
|---|---|
| Reported distance (RD / AD) | Neighbor's own metric to the destination |
| Feasible distance (FD) | Best metric this router has computed (lowest since last active transition) |
| Successor | Neighbor providing the FD path |
| Feasibility condition (FC) | RD of an alternate < current FD |
| Feasible successor (FS) | Alternate meeting FC — guaranteed loop-free, used instantly |
| Active / Query | Route with no FS goes active; queries sent to all neighbors |
| SIA | No reply within 3 minutes (SIA-query at 90 s on modern IOS); neighbor reset |

```mermaid
flowchart LR
    R1 -- "metric A" --> R2 --> R4["R4 LAN"]
    R1 -- "metric B (higher)" --> R3 --> R4
    note1["FS if RD(R3) < FD(via R2)<br/>used by variance if B <= variance x FD"]
```

### Metrics

Classic composite metric with default K1=K3=1 (K2=K4=K5=0):

`metric = 256 × (10^7 / min-bandwidth-kbps + sum-of-delays-in-tens-of-µs)`

Named mode uses **wide metrics** (64-bit) so that links faster than 1 Gbps are
distinguishable: throughput = 65536 × 10^7 / bandwidth, latency = 65536 × delay
(picoseconds) / 10^6. The value placed in the RIB is divided by `metric rib-scale`
(default 128). Changing **delay** is the safe way to steer EIGRP — changing
`bandwidth` also affects QoS and other protocols.

| Interface | Default delay | Classic metric of one hop + LAN |
|---|---|---|
| GigabitEthernet | 10 µs | 2816 per link (bandwidth term 2560 + delay 256) |
| FastEthernet | 100 µs | 28160 |
| Serial T1 | 20000 µs | 2169856 |

### Load balancing

- Equal-cost: up to `maximum-paths` (default 4, max 32 on IOS 15).
- Unequal-cost: `variance N` installs every **feasible successor** whose metric ≤ N × FD. A path that does not meet the FC is never used, whatever the variance.
- `traffic-share balanced` (default) shares inversely to metric; `traffic-share min across-interfaces` installs all but uses only the best.

### Named mode structure

```text
router eigrp ENT                         ! name is local only
 address-family ipv4 unicast autonomous-system 100
  af-interface default                   ! per-interface settings
   passive-interface
   authentication mode hmac-sha-256 ...
  af-interface GigabitEthernet0/0
   no passive-interface
   summary-address 10.0.0.0 255.0.0.0
  topology base                          ! routing-table related
   variance 2
   distribute-list prefix X in
   redistribute static metric ...
  network 10.0.0.0
  eigrp router-id 10.0.0.1
  eigrp stub connected summary
```

| Classic command | Named-mode location |
|---|---|
| `ip hello-interval eigrp 100 5` (interface) | `af-interface` → `hello-interval 5` |
| `ip authentication mode eigrp 100 md5` | `af-interface` → `authentication mode md5` |
| `ip summary-address eigrp 100 ...` | `af-interface` → `summary-address` |
| `no ip split-horizon eigrp 100` | `af-interface` → `no split-horizon` |
| `variance`, `distance`, `redistribute`, `distribute-list`, `maximum-paths` | `topology base` |
| `eigrp stub`, `network`, `metric weights` | address-family level |

`eigrp upgrade-cli ENT` converts a running classic configuration to named mode
without resetting neighbors.

### Authentication

Classic mode supports MD5; named mode supports MD5 and HMAC-SHA-256. MD5 uses
a key chain; the **lowest valid key ID** is sent and the receiver must have the
same key ID and string. Key lifetimes (`send-lifetime`, `accept-lifetime`) need
synchronized clocks (NTP), otherwise keys expire unexpectedly — a classic ENARSI
ticket. HMAC-SHA-256 may use a direct password or a key chain.

### Stub routing

`eigrp stub [connected] [summary] [static] [redistributed] [leak-map] [receive-only]`
— default is `connected summary`. Neighbors do not **query** a stub, which bounds
the query domain and prevents SIA in hub-and-spoke networks. A stub also stops
advertising routes learned from other neighbors (it is not a transit router),
which breaks designs where a "stub" is actually a transit path between two hubs.
`receive-only` advertises nothing at all.

### Split horizon, summarization and filtering

- Split horizon: no advertisement of a route out of the interface it was learned on. Breaks spoke-to-spoke learning on DMVPN or multipoint interfaces unless disabled or replaced by a hub summary.
- Summarization is per interface; the summarizing router installs a Null0 discard route with AD 5. Auto-summary is off by default since IOS 15.0.
- `distribute-list [acl|prefix|route-map] in|out [interface]` filters updates; `offset-list` adds to the delay metric for matched routes; `leak-map` lets specific routes pass a summary or a stub.

### EIGRP for IPv6

Named mode: `address-family ipv6 unicast autonomous-system 100`. All IPv6-enabled
interfaces join automatically (no `network` command); use `af-interface ... shutdown`
to exclude one. A 32-bit router ID is mandatory if the router has no IPv4 address.

## Configuration Reference

```text
key chain EIGRP-KEYS
 key 1
  key-string CHANGE_ME_LAB_ONLY
  accept-lifetime 00:00:00 Jan 1 2026 infinite
  send-lifetime 00:00:00 Jan 1 2026 infinite
!
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  af-interface default
   passive-interface
   authentication mode md5
   authentication key-chain EIGRP-KEYS
  exit-af-interface
  af-interface GigabitEthernet0/0
   no passive-interface
  exit-af-interface
  topology base
   variance 2
   distribute-list prefix BLOCK-LAB in
  exit-af-topology
  network 10.0.0.0
  eigrp router-id 10.0.0.1
 exit-address-family
!
interface GigabitEthernet0/1
 delay 3                                ! tens of microseconds; steer path cost
!
! Spoke / remote site
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  eigrp stub connected summary
```

## Verification Commands

| Command | Look for |
|---|---|
| `show ip eigrp neighbors [detail]` | Neighbor, uptime, SRTT/RTO, Q count (non-zero = stuck queries), "Stub Peer Advertising (CONNECTED SUMMARY)" |
| `show ip eigrp interfaces [detail]` | Interfaces participating, peers per interface, authentication mode and key chain |
| `show ip eigrp topology [all-links]` | Successors and FS, FD and RD per path; `all-links` shows non-feasible paths |
| `show ip eigrp topology 10.4.10.0/24` | Full composite and vector metrics per path |
| `show ip protocols` | AS, K values, variance, maximum-paths, distance, stub status, filters |
| `show ip route eigrp` | D vs D EX, metric, multiple next hops for load balancing |
| `show ip route 10.4.10.0` | `traffic share count` per path |
| `show eigrp address-family ipv4 events` | DUAL event log |
| `show key chain` | Key validity ("valid now") |
| `debug eigrp packets hello` / `debug eigrp fsm` | Hello rejections and DUAL transitions |

## Troubleshooting

```mermaid
flowchart TD
    A[EIGRP route missing] --> B{Neighbor up?}
    B -- No --> C[AS, K values, subnet, auth, passive, ACL on 224.0.0.10]
    B -- Yes --> D{In topology table?}
    D -- No --> E[Neighbor filtering out, stub not advertising, split horizon, summary hiding it]
    D -- Yes --> F{In RIB?}
    F -- No --> G[Better AD from another protocol, distribute-list in, max-paths]
    F -- Yes --> H[Check metric, variance, FS status]
```

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| No neighbor, nothing logged | `show ip protocols` on both | `EIGRP-IPv4 VR(ENT) Address-Family Protocol for AS(100)` vs `AS(200)` | AS mismatch (hellos silently ignored) | Same AS on both |
| Neighbor flaps, log message | `show log` | `%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.12.2 (Gi0/0) is down: K-value mismatch` | `metric weights` differ | Match K values |
| No neighbor | `debug eigrp packets` | `Ignored packet from 10.255.13.6, not on common subnet for GigabitEthernet0/1` | Primary subnet mismatch | Correct addressing |
| No neighbor | `debug eigrp packets` | `pkt key id = 1, authentication mismatch` / `missing authentication` | Key chain absent on one side, key-string or key ID differs | Same key ID and string; check lifetimes |
| Keys suddenly fail at a set time | `show key chain` | `send lifetime (00:00:00 UTC Jan 1 2026) - (00:00:00 UTC Jun 1 2026)` with no "valid now" | Lifetime expired, clocks unsynchronized | Overlapping lifetimes, NTP |
| Neighbor missing on one interface | `show ip eigrp interfaces` | Interface absent | `passive-interface` (named: under af-interface default) | `no passive-interface` on that af-interface |
| Stub router neighbor up but its LANs missing | `show ip eigrp neighbors detail` | `Stub Peer Advertising (NONE) Routes` / `Suppressing queries` | `eigrp stub receive-only` | `eigrp stub connected summary` |
| Second path not used | `show ip eigrp topology all-links` | Alternate path listed but not FS (RD ≥ FD) | FC not met — variance ignores it | Adjust delay so RD < FD, then variance |
| Spokes don't learn each other | `show ip eigrp topology` on spoke | Only hub routes | Split horizon on hub multipoint interface | `no split-horizon` or hub summary |
| SIA, neighbor resets | `show log` | `%DUAL-3-SIA: Route 10.4.20.0/24 stuck-in-active state` | Query scope too large / lossy link | Stub routers, summarization, fix link |

## Knowledge Check

**Q1.** Which parameters must match for EIGRP neighbors to form?

<details><summary>Answer</summary>

AS number, K values, primary subnet, and authentication. Timers need not match.

</details>

**Q2.** Path A has FD 2621440; neighbor B reports RD 1966080 and a total metric 3932160. Is B a feasible successor, and will `variance 2` load-balance over it?

<details><summary>Answer</summary>

Yes. RD 1966080 < FD 2621440 satisfies the FC, and 3932160 ≤ 2 × 2621440, so it is installed with unequal traffic share.

</details>

**Q3.** Why does `variance 10` not install a path whose RD exceeds the FD?

<details><summary>Answer</summary>

Variance only considers feasible successors. A path failing the FC might loop, so it is never installed.

</details>

**Q4.** What does `eigrp stub connected summary` advertise, and what does it change for queries?

<details><summary>Answer</summary>

It advertises connected and summary routes only; neighbors no longer send queries to it, limiting query scope.

</details>

**Q5.** Where is `variance` configured in named mode?

<details><summary>Answer</summary>

Under `topology base` inside the address family.

</details>

**Q6.** Which key does EIGRP send when several keys in the chain are valid?

<details><summary>Answer</summary>

The lowest-numbered valid key ID. The receiver must have a matching key ID and string.

</details>

**Q7.** Why do named mode wide metrics exist?

<details><summary>Answer</summary>

Classic metrics cannot distinguish links faster than 1 Gbps (bandwidth term floors at 10^7/10^7 = 1). Wide metrics use 64-bit values and picosecond delays.

</details>

**Q8.** Two EIGRP routers in the same AS share a router ID. What breaks?

<details><summary>Answer</summary>

External (D EX) routes originated by one are rejected by the other, because EIGRP ignores externals carrying its own router ID.

</details>

**Q9.** Which AD values does EIGRP use?

<details><summary>Answer</summary>

Internal 90, external 170, summary (discard route) 5.

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-02-02-eigrp-classic-named-dual-stack-metrics](labs/enarsi-lab-02-02-eigrp-classic-named-dual-stack-metrics/README.md) | Fundamentals | Classic and named mode side by side, IPv4/IPv6 AFs, MD5 interop, classic vs wide metric arithmetic, successor/FS, variance |
| [enarsi-lab-02-01-eigrp-named-mode](labs/enarsi-lab-02-01-eigrp-named-mode/README.md) | Intermediate | Named mode, key-chain authentication, stub, filtering, variance, seven injected neighbor and path faults |
| [enarsi-lab-02-03-eigrp-vrf-lite-dual-stack-fault-hunt](labs/enarsi-lab-02-03-eigrp-vrf-lite-dual-stack-fault-hunt/README.md) | Intermediate | VRF-Lite with two overlapping tenants: per-VRF IPv4/IPv6 AFs, AS and authentication faults, BFD in a VRF |
| [enarsi-lab-02-04-eigrp-dual-metrics-ucmp-fault-hunt](labs/enarsi-lab-02-04-eigrp-dual-metrics-ucmp-fault-hunt/README.md) | Advanced | Dual-stack fault hunt: K-values, bandwidth vs delay, per-AF variance/maximum-paths, leaking summary, stub type, query scope and SIA |

Previous: [01 — Advanced OSPF](../01-advanced-ospf/README.md) · Next: [03 — BGP Policy and Path Selection](../03-bgp-policy-and-path-selection/README.md)

### References

- RFC 7868 — Cisco's Enhanced Interior Gateway Routing Protocol (EIGRP): https://www.rfc-editor.org/rfc/rfc7868
- Cisco, *IP Routing: EIGRP Configuration Guide, Cisco IOS 15M&T* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_eigrp/configuration/15-mt/ire-15-mt-book.html
- Cisco, *EIGRP Wide Metrics* (configuration guide chapter) — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_eigrp/configuration/15-mt/ire-15-mt-book/ire-wid-met.html

## ملخص بالعربية

يحتاج تكوين جوار EIGRP إلى تطابق رقم AS وقيم K والشبكة الفرعية الأساسية والمصادقة، أما المؤقتات فلا يشترط تطابقها. اختلاف رقم AS لا يظهر برسالة خطأ، بينما اختلاف قيم K يظهر في السجل. خوارزمية DUAL تختار الـ Successor صاحب أقل مسافة FD، وتعتبر المسار البديل Feasible Successor إذا كانت المسافة المُبلَّغ عنها RD أقل من FD الحالية (شرط الجدوى). الأمر `variance` يوزع الحمل على مسارات غير متساوية لكنه لا يستخدم إلا المسارات التي تحقق شرط الجدوى.

الوضع المسمى (Named Mode) يجمع كل الإعدادات تحت `router eigrp NAME` ويستخدم مقاييس واسعة (Wide Metrics) تميز الروابط الأسرع من 1 جيجابت، ويدعم مصادقة HMAC-SHA-256 إضافة إلى MD5. عند استخدام key chain يُرسل أصغر مفتاح صالح، ويجب الانتباه إلى أعمار المفاتيح ومزامنة الوقت عبر NTP.

راوتر Stub لا تُرسل إليه استعلامات (Queries) مما يحد من مشكلة SIA، والخيار `receive-only` يمنعه من الإعلان عن أي شبكة. قاعدة Split Horizon تمنع تعلم الفروع لشبكات بعضها في DMVPN ما لم تُعطّل أو يُستخدم التلخيص على الـ Hub. أدوات التصفية تشمل `distribute-list` و`offset-list` وخرائط المسارات.
