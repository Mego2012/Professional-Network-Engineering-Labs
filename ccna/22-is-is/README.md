# Module 22 — IS-IS (Intermediate System to Intermediate System)

**Scope:** Supplementary — beyond the current exam blueprint

> IS-IS is not a CCNA 200-301 v1.1 objective. It is in this academy because it is the
> **underlay routing protocol of Cisco SD-Access** (the fabric that ENCOR 350-401 v1.2
> objective 1.3 describes, see [ENCOR 12 — SD-Access](../../ccnp-enterprise/encor/12-sd-access/README.md))
> and because most **service-provider and large data-center cores** run it instead of
> OSPF. It belongs to Phase 3 of the [routing-first learning path](../../docs/learning-path/NETWORKING-ROUTING-FIRST.md),
> right after OSPF. Confirm current blueprints on the official Cisco exam pages.

IS-IS is a link-state interior gateway protocol, like OSPF, but it was designed for the
OSI protocol suite and later extended to carry IP. That history explains everything that
looks unusual about it: routers are identified by an OSI address (the NET), packets ride
directly on Layer 2 instead of inside IP, and the area design is built around levels
rather than a backbone area. This module teaches IS-IS by comparing it with what you
already know from OSPF, then configures, verifies and troubleshoots it on Cisco IOS.

Prerequisites: [Module 04 — IPv4 and IPv6 Addressing](../04-ipv4-and-ipv6-addressing/README.md),
[Module 09 — Static Routing](../09-static-routing/README.md) and
[Module 10 — OSPF](../10-ospf/README.md) (the link-state ideas are reused here, not re-taught).

## Learning Objectives

After this module you will be able to:

- Explain why IS-IS runs over Layer 2 (CLNS) and what that means for filtering, IP addressing and the underlay role.
- Build and decode a Network Entity Title (NET): AFI, area ID, system ID and the NSEL `00`.
- Describe Level-1, Level-2 and Level-1-2 routers, and contrast IS-IS area boundaries (on links) with OSPF area boundaries (on routers).
- Explain adjacency formation with IIH packets on point-to-point and broadcast circuits, DIS election, the pseudonode and why there is no backup DIS.
- Describe how LSPs, CSNPs and PSNPs synchronise the link-state database.
- Choose between narrow and wide metrics and explain why the default interface metric of 10 does not follow bandwidth.
- Use the attached bit, the default route it creates in Level-1 areas, and route leaking from Level 2 into Level 1.
- Run integrated IS-IS for IPv4 and IPv6 in single-topology or multi-topology mode.
- Configure hello (circuit) and LSP authentication with a key chain.
- Verify and troubleshoot IS-IS with `show isis neighbors`, `show isis database`, `show isis topology`, `show clns interface` and `debug isis adj-packets`.

## Exam Mapping

| Blueprint | Relationship to this module |
|---|---|
| CCNA 200-301 v1.1 | **Supplementary — not on current exam.** Builds on 3.1, 3.2 and 3.4 (routing table, route selection, OSPF), which remain the examinable link-state content |
| CCNA 200-301 v2.0 (live 2027-02-03) | Not listed in the announced topics; confirm on the official page |
| ENCOR 350-401 v1.2 — 1.3 SD-Access | **Context only.** SD-Access uses IS-IS as the default underlay (LAN Automation). The objective asks you to explain the fabric, not to configure IS-IS |
| Industry | Service-provider cores, MPLS/segment-routing underlays, large data-center fabrics |

All three labs carry `scope: supplementary` and no `objectives` in `lab.yaml`, because
no official exam topic is practised directly.

## Key Concepts

### Link-state recap — what is the same as OSPF

Everything you learned about link-state routing in [Module 10](../10-ospf/README.md)
still applies: every router describes its own links in an advertisement, the
advertisements are flooded reliably to every router in the flooding scope, all routers
hold an identical database and each runs Dijkstra's SPF with itself as the root. What
changes is the vocabulary, the packet transport and the way the hierarchy is built.

| Concept | OSPF term | IS-IS term |
|---|---|---|
| Router | Router | Intermediate System (IS) |
| Host | Host | End System (ES) |
| Link-state advertisement | LSA (several types) | LSP (one type per level, extended with TLVs) |
| Database summary | DBD | CSNP (complete sequence number PDU) |
| Request / acknowledgement | LSR / LSAck | PSNP (partial sequence number PDU) |
| Designated router | DR + BDR | DIS (no backup) |
| Router identifier | 32-bit router ID | 6-byte system ID inside the NET |
| Backbone | Area 0 | Contiguous chain of Level-2 capable routers |
| Interface / link | Interface | Circuit |

### IS-IS transport: no IP inside

IS-IS PDUs are **not** IP packets. On Ethernet they are carried in IEEE 802.2 LLC frames
(DSAP/SSAP `0xFE`) sent to Layer 2 multicast addresses:

| Destination MAC | Name | Used for |
|---|---|---|
| `0180.c200.0014` | AllL1ISs | Level-1 hellos, LSPs and SNPs on broadcast circuits |
| `0180.c200.0015` | AllL2ISs | Level-2 hellos, LSPs and SNPs on broadcast circuits |

Consequences you will meet in practice:

- **IP ACLs cannot filter IS-IS.** An ACL that blocks "everything except IP protocol 89"
  for OSPF has no equivalent here; protect IS-IS with authentication and by enabling
  it only on the interfaces that need it.
- **The control plane is independent of the IP addressing.** Two routers can form an
  IS-IS adjacency before IP is fully addressed, which is exactly why SD-Access LAN
  Automation and many SP designs like it. (Cisco IOS still performs sanity checks on the
  IP information inside hellos, so keep the link addresses correct anyway.)
- **The frame size matters.** The LLC header uses 3 bytes, so the CLNS MTU on a 1500-byte
  Ethernet interface is **1497**. IOS pads hellos up to that size by default, which is
  how IS-IS detects MTU mismatches (see *Hello padding* below).

### OSI addressing: the NET

Every IS-IS router needs at least one **Network Entity Title (NET)** — an NSAP address
whose last byte (the NSEL) is `00`, meaning "the routing process on this node, not a
transport user". IOS takes the area ID and system ID from it.

```text
                49.0001.0100.0000.0001.00
                \_/\__/ \____________/ \/
                 |   |        |         NSEL = 00 (always 00 in a NET)
                 |   |        System ID: 6 bytes, unique in the routing domain
                 |   Area ID (rest of the area address, variable length)
                 AFI 49 = private addressing (like RFC 1918 for NSAPs)
```

| Field | Size | Rule |
|---|---|---|
| AFI | 1 byte | `49` for private use; this academy always uses `49` |
| Area ID | 0–12 bytes | Must match for Level-1 adjacencies; irrelevant for Level-2 adjacencies |
| System ID | 6 bytes (fixed on Cisco) | Unique per router within an area (L1) and within the L2 backbone. A duplicate breaks flooding |
| NSEL | 1 byte | `00` for a NET. Any other value is an NSAP of a service, not a router |

A NET is 8 to 20 bytes long and is written in dotted groups of four hex digits. A
common, readable convention — used in every lab here and in the
[SD-Access lab](../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) —
derives the system ID from Loopback0:

| Loopback0 | Pad each octet to 3 digits | Regroup in fours | System ID |
|---|---|---|---|
| 10.0.0.1 | 010 000 000 001 | 0100.0000.0001 | `0100.0000.0001` |
| 10.0.0.12 | 010 000 000 012 | 0100.0000.0012 | `0100.0000.0012` |
| 192.168.1.5 | 192 168 001 005 | 1921.6800.1005 | `1921.6800.1005` |

A router may carry up to three NETs (`max-area-addresses`, default 3) with the **same**
system ID and different area IDs. This is used to merge or split areas without an outage.

With `hostname dynamic` (enabled by default on IOS) routers advertise their hostnames in
LSPs (TLV 137), so `show` output displays `R1` instead of `0100.0000.0001`.

### Levels and areas

IS-IS has a two-level hierarchy:

| Router type | IOS `is-type` | Adjacencies | Database(s) | Knows |
|---|---|---|---|---|
| Level-1 (L1) | `level-1` | L1 only, same area ID only | Level-1 LSDB of its area | Its own area; leaves the area by the nearest attached L1/L2 router (default route) |
| Level-2 (L2) | `level-2-only` | L2 only, any area ID | Level-2 LSDB | All areas' prefixes, inter-area routing |
| Level-1-2 (L1/L2) | `level-1-2` (**IOS default**) | L1 with same-area neighbors, L2 with any neighbor | Both, with a separate SPF per level | Its area in detail plus the whole backbone; injects its L1 prefixes into L2 |

Rules that follow from the table:

- A router belongs to **one** area (apart from the migration case above). **Area
  boundaries lie on the links between routers**, not inside a router as with an
  OSPF ABR.
- The **Level-2 backbone** is not an area: it is the set of all L2 and L1/L2 routers and
  the L2 adjacencies between them. It must be **contiguous**, and it can pass through
  routers in any area.
- Two L1/L2 routers in the **same area** form both an L1 and an L2 adjacency on the
  shared circuit (two hellos, two databases). Use `isis circuit-type` to stop the level
  you do not need.
- Because the IOS default is L1/L2 everywhere, a flat network that "just works" actually
  runs two identical databases. Small single-area designs therefore usually set
  `is-type level-2-only` (as SD-Access does), which also makes later growth into
  multiple areas painless.

```mermaid
flowchart LR
    subgraph A1["Area 49.0001"]
        R1["R1<br/>L1"]
        R2["R2<br/>L1/L2"]
    end
    subgraph A2["Area 49.0002"]
        R4["R4<br/>L1/L2"]
        R5["R5<br/>L1"]
    end
    R1 -- "L1 adjacency" --- R2
    R2 == "L2 adjacency<br/>(area boundary is this link)" === R4
    R4 -- "L1 adjacency" --- R5
```

**IS-IS areas compared with OSPF areas:**

| Aspect | OSPF | IS-IS |
|---|---|---|
| Where is the area boundary? | Inside the ABR (each interface is in one area) | On the link between routers of different areas |
| Backbone | Area 0, every other area must touch it | Contiguous L2 path through any areas |
| Inter-area routes | Type 3 LSAs generated by ABRs | L1/L2 routers copy their L1 prefixes into their L2 LSP |
| Totally stubby equivalent | Configured (`area X stub no-summary`) | Default behaviour of an L1 area |
| Routes from backbone into area | Automatic (Type 3) | Only a default route via the attached bit, unless you configure leaking |

### Adjacency formation

Routers discover each other with **IS-IS Hello (IIH)** PDUs. There are three kinds: LAN
Level-1, LAN Level-2 and point-to-point (one P2P hello carries both levels).

| Item | Default on IOS |
|---|---|
| Hello interval | 10 s (`isis hello-interval`) |
| Hello multiplier | 3 (`isis hello-multiplier`), so the advertised holdtime is 30 s |
| DIS hello interval | One third of the configured interval (≈3.3 s), so a failed DIS is detected in about 10 s |

Unlike OSPF, hello and holdtime values **do not have to match**: each router simply
tells its neighbor how long to wait. Parameters that **do** matter:

| Must match / be compatible | Why | Typical symptom |
|---|---|---|
| Level (circuit type and `is-type`) | An L1-only circuit cannot talk to an L2-only circuit | No neighbor at all |
| Area ID (Level-1 only) | L1 adjacencies exist only inside one area | No L1 neighbor; an L1/L2 pair falls back to L2 only |
| Unique system IDs | Same ID = same router in the protocol's eyes | Duplicate-system-ID log messages, LSPs flapping |
| MTU (with hello padding) | Padded hellos larger than the neighbor's MTU are dropped | Neighbor stuck in `INIT` on one side |
| Authentication type and key | Hellos that fail authentication are discarded | No neighbor, or `INIT` |
| Network type | A P2P hello is ignored on a LAN circuit and vice versa | No neighbor |
| Supported protocols / topologies | IOS checks that both sides run the same address families (adjacency check) | Adjacency down after enabling IPv6 on one side only (single topology) |

**Point-to-point circuits** use the three-way handshake of RFC 5303: the neighbor
moves Down → Init → Up when each side sees itself listed in the other's hello. After
the adjacency is Up, both send a CSNP and request what they are missing with PSNPs.
Every LSP on a P2P circuit is acknowledged individually with a PSNP.

**Broadcast circuits** (the Ethernet default) elect a **Designated Intermediate System
(DIS)**, separately for each level:

1. Highest interface priority wins (`isis priority 0-127`, default **64**).
2. Tie: highest SNPA (the MAC address on Ethernet) wins.
3. Priority 0 does **not** exclude a router — it is simply the lowest priority.
4. The election is **preemptive**: a better router takes over as soon as it appears.

The DIS creates a **pseudonode** — a virtual node that represents the LAN in the graph.
It originates the pseudonode LSP (ID `SystemID.CircuitID-00`, for example `R2.01-00`),
in which the LAN "connects" to every router on it, and every real router lists only the
pseudonode as its neighbor on that LAN. That keeps the graph at *n* links instead of
*n*(*n*−1)/2. The DIS also multicasts a **CSNP every 10 seconds** so that every router
can compare its database and request (PSNP) anything that is missing.

There is **no backup DIS**. All routers on a LAN are fully adjacent with each other
(unlike OSPF DROTHERs, which stop at 2-Way); if the DIS fails, a new one is elected
within a hold time and rebuilds the pseudonode LSP. Because election is preemptive,
an unstable high-priority router causes repeated pseudonode changes — set priorities
deliberately.

On an Ethernet link with only two routers, configure **`isis network point-to-point`**
on both ends. It removes the DIS election, the pseudonode LSP and the periodic CSNPs,
exactly like `ip ospf network point-to-point` does for OSPF.

```mermaid
flowchart TB
    subgraph LAN["Broadcast circuit 10.0.123.0/24, Level 2"]
        RA["RA<br/>priority 64"]
        RB["RB<br/>priority 100 → DIS"]
        RC["RC<br/>priority 64"]
    end
    PN(("Pseudonode<br/>RB.01"))
    RA --- PN
    RB --- PN
    RC --- PN
```

### LSPs, CSNPs and PSNPs

| PDU | Number (L1 / L2) | Purpose |
|---|---|---|
| LAN IIH | 15 / 16 | Hellos on broadcast circuits |
| P2P IIH | 17 | Hellos on point-to-point circuits (both levels) |
| LSP | 18 / 20 | The link-state information of one router (or pseudonode) |
| CSNP | 24 / 25 | Complete list of LSP headers (ID, sequence, lifetime, checksum) — the DIS sends it periodically; P2P neighbors send it once at adjacency |
| PSNP | 26 / 27 | Acknowledge LSPs on P2P links; request specific LSPs on LAN circuits |

An LSP is identified by **LSP ID** = system ID + pseudonode byte + fragment number, for
example `R3.00-00`. Its contents are a list of **TLVs** (type-length-value fields), which
is what makes IS-IS easy to extend: IPv6, traffic engineering and segment routing were
all added as new TLVs without changing the protocol itself.

| LSP field | Meaning |
|---|---|
| Sequence number | Increments when the originator changes the LSP; higher wins |
| Remaining lifetime | Counts **down** from 1200 s (IOS `max-lsp-lifetime`); refreshed every 900 s (`lsp-refresh-interval`). At 0 the LSP is purged |
| ATT bit | Attached: this L1/L2 router can reach other areas (L1 LSP only) |
| P bit | Partition repair (not implemented by IOS) |
| OL bit | Overload: do not use this router for transit (`set-overload-bit`), e.g. while BGP converges at boot |

| Common TLV | Content |
|---|---|
| 1 | Area addresses |
| 2 / 22 | IS neighbors (narrow / wide) |
| 128 / 130 | IPv4 internal / external reachability (narrow) |
| 135 | Extended IPv4 reachability (wide) |
| 129 | Protocols supported (NLPID: IPv4 `0xCC`, IPv6 `0x8E`) |
| 132 / 232 | IPv4 / IPv6 interface addresses |
| 236 | IPv6 reachability (single topology) |
| 222 / 229 / 235 / 237 | Multi-topology IS neighbors / topologies / IPv4 / IPv6 reachability |
| 137 | Dynamic hostname |
| 10 | Authentication |

### Metrics: narrow, wide and the default of 10

IS-IS does **not** derive the metric from bandwidth. Every interface has metric **10**
by default, whether it is FastEthernet or 100 Gigabit. You set costs explicitly with
`isis metric` (and `isis ipv6 metric` for the IPv6 topology).

| Style | IOS command | Interface metric | Total path metric | TLVs |
|---|---|---|---|---|
| Narrow (IOS default) | `metric-style narrow` | 6 bits, 1–63 | 10 bits, max 1023 | 2, 128, 130 |
| Wide | `metric-style wide` | 24 bits, 1–16 777 214 | 32 bits | 22, 135 |
| Transition | `metric-style transition` | Sends and accepts both | — | Both sets |

Use **wide metrics** in every new design. Narrow metrics are too small for modern
bandwidths, and TE, segment routing and multi-topology all depend on wide TLVs. All
routers in a level must agree: a narrow-only router and a wide-only router form an
adjacency (hellos carry no metric) but **ignore each other's reachability TLVs**, so
routes silently disappear. Migrate with `transition` on every router, then `wide`.

Routes appear in the IPv4 routing table with **administrative distance 115**:

```text
i L1     10.0.0.2/32 [115/20] via 10.255.12.2, 00:03:11, GigabitEthernet0/0
i L2     10.0.50.0/24 [115/40] via 10.255.24.2, 00:03:05, GigabitEthernet0/1
i ia     10.0.50.0/24 [115/40] via 10.255.12.2, 00:01:12, GigabitEthernet0/0
i*L1  0.0.0.0/0 [115/10] via 10.255.12.2, 00:03:11, GigabitEthernet0/0
```

| Code | Meaning |
|---|---|
| `i L1` | Level-1 route learned inside the area |
| `i L2` | Level-2 route |
| `i ia` | Inter-area route leaked from Level 2 into Level 1 |
| `i su` | Summary route |
| `i*L1` | Candidate default route, here created from the attached bit |

Preference when the same prefix is known in several ways: L1 intra-area routes are
preferred over L2 routes, and L2 routes are preferred over leaked (`ia`) L1 routes. The
metric is only compared between routes of the same kind.

### The attached bit and the Level-1 default route

An L1/L2 router sets the **ATT bit** in its Level-1 LSP when it has at least one Level-2
adjacency into another area (or, on IOS, other L2 reachability). Level-1 routers in the
area install a **default route** towards the **nearest** router that sets the ATT bit.
That is the IS-IS equivalent of a totally stubby OSPF area, and it is the default
behaviour — nothing has to be configured.

The trade-off is **suboptimal routing**: an L1 router with two exits picks the exit
closest to *itself*, not the exit closest to the *destination*. In the diagram below,
R1 reaches R2 and R3 at the same cost, so it load-shares on its default route even
though the path through R3 to area 49.0002 costs 100 more.

```mermaid
flowchart LR
    subgraph A1["Area 49.0001"]
        R1["R1 (L1)"]
        R2["R2 (L1/L2) ATT=1"]
        R3["R3 (L1/L2) ATT=1"]
    end
    R4["R4 (L1/L2)<br/>area 49.0002"]
    R1 -- "10" --- R2
    R1 -- "10" --- R3
    R2 -- "10" --- R4
    R3 -- "100" --- R4
```

Related IOS knobs (awareness):

| Command (under `router isis`) | Effect |
|---|---|
| `set-attached-bit route-map <map>` | Set ATT only while a condition (for example an upstream prefix) is met |
| `ignore-attached-bit` | On an L1 router: do not install the ATT default route |
| `default-information originate` | Advertise 0.0.0.0/0 into **Level 2** (an L2 default, not the ATT default) |

### Route leaking (Level 2 into Level 1)

Leaking copies selected Level-2 prefixes into the Level-1 LSP of an L1/L2 router so
that L1 routers can choose the best exit per destination. Leaked prefixes carry the
**up/down bit** set to "down", which tells every L1/L2 router never to advertise them
back into Level 2 — that bit is what prevents a routing loop between levels.

```text
ip prefix-list LEAK-SERVERS seq 5 permit 10.0.50.0/24
!
route-map L2-INTO-L1 permit 10
 match ip address prefix-list LEAK-SERVERS
!
router isis CORE
 redistribute isis ip level-2 into level-1 route-map L2-INTO-L1
```

Leak only what improves forwarding (data-center or Internet-edge prefixes) and keep the
rest summarised behind the default route, or you lose the scalability benefit of areas.
Summaries at the area boundary use `summary-address <prefix> <mask> level-2` on the
L1/L2 router.

### Integrated IS-IS for IPv4 and IPv6

*Integrated* (or dual) IS-IS (RFC 1195) carries IPv4 prefixes in an OSI routing protocol.
RFC 5308 added IPv6 with two TLVs (232 for interface addresses, 236 for reachability).
There are two ways to run both address families:

| Mode | How | SPF | Requirement | Risk |
|---|---|---|---|---|
| **Single topology** (IOS default) | `ipv6 router isis` on the interfaces, nothing else | One SPF for both IPv4 and IPv6 | Every IS-IS interface must run **both** AFs | An IPv4-only link becomes a black hole for IPv6 (or IOS refuses the adjacency) |
| **Multi-topology** (RFC 5120) | `address-family ipv6` → `multi-topology` | Separate SPF and metrics for IPv6 (MT ID 2) | **Wide metrics** on every router | None of the above; the IPv6 topology can differ from IPv4 |

```text
router isis CORE
 metric-style wide
 address-family ipv6
  multi-topology
 exit-address-family
!
interface GigabitEthernet0/0
 ipv6 router isis CORE
 isis ipv6 metric 100          ! IPv6-only metric; needs multi-topology
```

In multi-topology mode the IPv6 routes use link-local next hops (like OSPFv3) and appear
in `show ipv6 route isis` as `I1`, `I2` or `IA`.

### Authentication

IS-IS can authenticate two different things, and they are configured separately:

| What | Where configured | Protects |
|---|---|---|
| **Hellos** (circuit / IIH) | Interface: `isis authentication mode md5` + `isis authentication key-chain <name>` | Adjacency formation on that link |
| **LSPs and SNPs** (area L1 / domain L2) | `router isis`: `authentication mode md5 level-2` + `authentication key-chain <name> level-2` | Every LSP and SNP flooded in that level |

```text
key chain ISIS-CORE
 key 1
  key-string CHANGE_ME_LAB_ONLY
!
interface GigabitEthernet0/1
 isis authentication mode md5
 isis authentication key-chain ISIS-CORE
!
router isis CORE
 authentication mode md5 level-2
 authentication key-chain ISIS-CORE level-2
```

Notes:

- HMAC-MD5 for IS-IS is specified in RFC 5304; RFC 5310 adds SHA-based algorithms. On
  IOS XE the key chain can also use `cryptographic-algorithm` for SHA where supported.
- If you configure a key chain but forget `mode md5`, IOS sends the key in **clear
  text** — and a neighbor that expects MD5 rejects it.
- Interface authentication and LSP authentication are independent: you can have Up
  neighbors and still lose routes because LSPs fail authentication on arrival.
- Older `isis password` / `area-password` / `domain-password` commands use clear text.
  Avoid them outside of a lab.

### Hello padding and MTU

By default IOS pads hello PDUs to the full CLNS MTU of the interface (1497 bytes on
Ethernet). If one neighbor has a smaller MTU, it cannot receive the other's padded
hellos, so the adjacency never reaches Up and the MTU problem is found immediately
instead of later, when large LSPs fail to cross the link. `no isis hello padding`
(interface) or `no hello padding` (router) disables it on stable links to save
bandwidth, but do not use it to *hide* an MTU mismatch.

### IS-IS versus OSPF

| Topic | OSPFv2 / OSPFv3 | IS-IS |
|---|---|---|
| Standard | IETF (RFC 2328 / RFC 5340) | ISO/IEC 10589, IP extensions RFC 1195, IPv6 RFC 5308 |
| Transport | IP protocol 89 | Directly over Layer 2 (CLNS) |
| Router identity | 32-bit router ID | 6-byte system ID in the NET |
| Hierarchy | Area 0 backbone; ABR boundary inside the router | L1 / L2; boundary on the link; contiguous L2 backbone |
| Default area behaviour | Non-stub (all inter-area routes) | L1 areas get only a default route (ATT bit) |
| Advertisement types | 11 LSA types | One LSP per router per level, extended with TLVs |
| LAN handling | DR + BDR, non-preemptive, DROTHERs stop at 2-Way | DIS only, preemptive, all routers fully adjacent |
| Hello/dead must match | Yes | No |
| Default metric | Reference bandwidth / interface bandwidth | 10 on every interface |
| Administrative distance (IOS) | 110 | 115 |
| IPv6 | Separate protocol version (OSPFv3) | Same protocol, extra TLVs; optional multi-topology |
| Extensibility | New LSA types / opaque LSAs | New TLVs |
| Typical use | Enterprise campus and WAN | SP cores, data-center fabrics, SD-Access underlay |

### Common mistakes

| Mistake | Result |
|---|---|
| Forgetting `ip router isis <tag>` on an interface (the NET alone enables nothing) | Prefix not advertised, no adjacency on that interface |
| Leaving the IOS default `is-type level-1-2` everywhere in a single-area design | Two identical databases and twice the hellos; works, but wasteful and confusing |
| NET copied between routers without changing the system ID | Duplicate system ID: LSPs flap and routes disappear |
| Wrong area ID on an L1 router | No L1 adjacency; the router is isolated |
| Mixing narrow and wide metrics | Adjacencies Up, routes missing |
| Enabling IPv6 on only some interfaces in single-topology mode | IPv6 black holes or adjacencies refused |
| `isis authentication key-chain` without `mode md5` | Clear-text authentication that does not match MD5 neighbors |
| Expecting IS-IS metrics to follow bandwidth | All links cost 10; traffic does not prefer faster links |
| Forgetting `passive-interface Loopback0` | Works, but sends useless hellos; passive is the clean way to advertise a loopback |
| Expecting inter-area prefixes in an L1 area | Only a default route arrives unless you configure leaking |

## Configuration Reference

### Single-area Level-2 IS-IS (IPv4)

```text
router isis CORE                               ! tag is locally significant
 net 49.0001.0100.0000.0001.00                 ! area 49.0001, system ID from Lo0 10.0.0.1
 is-type level-2-only                          ! one database, backbone-ready
 metric-style wide                             ! 24-bit interface metrics
 log-adjacency-changes                         ! syslog on neighbor up/down
 passive-interface Loopback0                   ! advertise, but no hellos
!
interface GigabitEthernet0/0
 ip router isis CORE                           ! enable IS-IS for IPv4 on this circuit
 isis network point-to-point                   ! two-router Ethernet link: no DIS
 isis metric 20                                ! default would be 10
!
interface GigabitEthernet0/2
 ip router isis CORE
 isis priority 100                             ! influence the DIS (broadcast circuits)
```

On IOS, `passive-interface` under `router isis` both suppresses hellos **and** enables
IS-IS advertisement of that interface's IPv4 prefix, so the loopback does not also need
`ip router isis` (some releases even remove the interface command when you make it
passive). For dual-stack loopbacks, Lab 22-02 uses `ip router isis` and
`ipv6 router isis` on the loopback instead, which is equally valid: a loopback never
forms an adjacency anyway.

### Multi-area Level-1 / Level-2

```text
! L1-only router inside area 49.0001
router isis CORE
 net 49.0001.0100.0000.0001.00
 is-type level-1
 metric-style wide
!
! L1/L2 border router in area 49.0001
router isis CORE
 net 49.0001.0100.0000.0002.00
 is-type level-1-2                             ! IOS default, shown for clarity
 metric-style wide
 redistribute isis ip level-2 into level-1 route-map L2-INTO-L1
!
interface GigabitEthernet0/0
 description Towards L1 router R1
 ip router isis CORE
 isis circuit-type level-1                     ! only L1 hellos on this circuit
!
interface GigabitEthernet0/1
 description Towards another area
 ip router isis CORE
 isis circuit-type level-2-only                ! only L2 hellos on this circuit
```

### IPv6 multi-topology

```text
ipv6 unicast-routing
!
router isis CORE
 metric-style wide                             ! mandatory for multi-topology
 address-family ipv6
  multi-topology
 exit-address-family
!
interface GigabitEthernet0/0
 ipv6 address 2001:DB8:FFFF:12::1/64
 ipv6 router isis CORE
 isis ipv6 metric 10
```

### Authentication, timers and operational commands

```text
key chain ISIS-CORE
 key 1
  key-string CHANGE_ME_LAB_ONLY
!
interface GigabitEthernet0/0
 isis authentication mode md5
 isis authentication key-chain ISIS-CORE
 isis hello-interval 5                         ! does not have to match the neighbor
 isis hello-multiplier 3
!
router isis CORE
 authentication mode md5 level-2               ! LSP/SNP authentication
 authentication key-chain ISIS-CORE level-2
 set-overload-bit on-startup 180               ! no transit for 3 minutes after boot
!
clear isis *                                   ! exec: reset all adjacencies (disruptive)
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show isis neighbors` (`show clns neighbors`) | System ID (hostname), level (`L1`, `L2`, `L1L2`), interface, IP address, state `UP`/`INIT`, holdtime, circuit ID (the DIS pseudonode on LANs) |
| `show clns interface GigabitEthernet0/0` | Circuit type, CLNS MTU (1497 on Ethernet), metric per level, priority, circuit ID / DIS, number of active adjacencies per level, next hello |
| `show clns protocol` | Tag, `IS-IS Router` type, system ID, area addresses, interfaces, metric style, redistribution and leaking |
| `show isis database` | One LSP per router per level (`R2.00-00`), pseudonode LSPs (`R2.01-00`), sequence numbers, holdtime counting down from 1200, `ATT/P/OL` flags. Same list on every router of the level |
| `show isis database detail R3.00-00` | TLVs: area address, hostname, IS neighbors with metrics (`Metric: 10 IS-Extended R4.00`), IP prefixes, IPv6 prefixes |
| `show isis topology` | SPF result: each reachable system, total metric, next hop and interface. Missing system = broken graph |
| `show isis hostname` | Dynamic hostname to system-ID mapping (spot duplicates) |
| `show ip route isis` | `i L1`, `i L2`, `i ia`, `i*L1` routes, `[115/metric]` |
| `show ipv6 route isis` | `I1`, `I2`, `IA` routes with link-local next hops |
| `show isis ipv6 topology` | IPv6 SPF result in multi-topology mode |
| `debug isis adj-packets` | Hello sent/received, and the reason a hello is rejected (area mismatch, level, authentication) |
| `debug isis update-packets` / `debug isis spf-events` | LSP flooding and SPF runs (use briefly, lab only) |

## Troubleshooting

```mermaid
flowchart TD
    A["Prefix missing"] --> B{"show isis neighbors:<br/>neighbor UP?"}
    B -- "Not listed" --> C{"Interface up/up and<br/>ip router isis configured?"}
    C -- No --> C1["Enable the interface, add ip router isis TAG"]
    C -- Yes --> D{"Same level?<br/>is-type vs circuit-type"}
    D -- No --> D1["Fix is-type / isis circuit-type"]
    D -- Yes --> E{"Level 1: same area ID?"}
    E -- No --> E1["Fix the NET area ID"]
    E -- Yes --> F["Network type, authentication:<br/>debug isis adj-packets"]
    B -- "INIT" --> G["One-way hellos: MTU with hello padding,<br/>authentication on one side"]
    B -- "UP" --> H{"Prefix in show isis database detail<br/>of the originator?"}
    H -- No --> H1["Originator: passive-interface / ip router isis missing"]
    H -- Yes --> I{"Same metric-style everywhere?<br/>System in show isis topology?"}
    I -- No --> I1["Align metric-style wide; check duplicate system ID"]
    I -- Yes --> J["L1 router? Inter-area prefix needs<br/>ATT default or route leaking. Check AD/longest match"]
```

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No neighbor at all | Level mismatch, area mismatch on L1, network-type mismatch, interface not in IS-IS | `show clns interface`, `show clns protocol`, `debug isis adj-packets` |
| Neighbor stuck in `INIT` | Hellos lost in one direction: MTU mismatch (padding) or one-sided authentication | `show interfaces` MTU, `show clns interface` MTU, compare `isis authentication` on both ends |
| `L1L2` expected, only `L2` formed | Area IDs differ, so only Level 2 is possible | Compare the NETs |
| Log `%CLNS-4-DUPSYSTEM` / sequence numbers climbing fast | Duplicate system ID | `show isis hostname`, `show clns protocol`; give each router a unique NET |
| Neighbors UP, routes missing | Metric-style mismatch, LSP authentication failure, overload bit set | `show isis database detail`, `show clns protocol` ("Generate narrow/wide metrics") |
| L1 router has no default route | No L1/L2 router sets ATT (no L2 adjacency to another area) or `ignore-attached-bit` | `show isis database` ATT column, `show ip route 0.0.0.0` |
| Suboptimal exit from an L1 area | ATT default goes to the nearest L1/L2 router | Leak the important prefixes with `redistribute isis ip level-2 into level-1` |
| IPv6 missing on some paths | Single topology with an IPv4-only link | Run IPv6 everywhere or enable multi-topology |

## Knowledge Check

**Q1.** Decode the NET `49.0002.0100.0000.0004.00`.

<details><summary>Answer</summary>

AFI `49` (private), area ID `0002` (area address 49.0002), system ID `0100.0000.0004`
(derived from loopback 10.0.0.4), NSEL `00` (the routing entity itself, required for a NET).

</details>

**Q2.** Why can an IPv4 extended ACL not block IS-IS hellos on an interface?

<details><summary>Answer</summary>

IS-IS PDUs are not IP packets. They travel directly in Layer 2 frames (LLC, CLNS), so an
IP ACL never sees them. Use authentication and enable IS-IS only on intended interfaces.

</details>

**Q3.** Two L1/L2 routers with NETs in areas 49.0001 and 49.0002 share a link. Which adjacency forms?

<details><summary>Answer</summary>

Only a Level-2 adjacency. Level-1 adjacencies require the same area ID; Level-2
adjacencies do not care about the area.

</details>

**Q4.** Where is the area boundary in IS-IS, and how is that different from OSPF?

<details><summary>Answer</summary>

On the link between two routers in different areas. In OSPF the boundary is inside the
ABR, because each of its interfaces belongs to an area.

</details>

**Q5.** Three routers share an Ethernet segment with default priorities. Which becomes DIS, and what happens when a router with priority 100 joins later?

<details><summary>Answer</summary>

With equal priority (64) the highest MAC address (SNPA) wins. The election is preemptive,
so the priority-100 router becomes DIS as soon as it joins, and a new pseudonode LSP is
generated. There is no backup DIS.

</details>

**Q6.** A router has neighbors in state UP but no IS-IS routes, and `show clns protocol` says "Generate narrow metrics: level-1-2". All other routers use wide metrics. Explain.

<details><summary>Answer</summary>

Hellos do not carry metrics, so adjacencies form. Wide-only routers ignore the narrow TLVs
(2, 128) and the narrow-only router ignores the wide TLVs (22, 135), so neither side can
compute routes through the other. Configure `metric-style wide` everywhere (or
`transition` during a migration).

</details>

**Q7.** What is the IS-IS metric of a 10 Gb/s interface by default on IOS?

<details><summary>Answer</summary>

10 — the same as any other interface. IS-IS does not derive metrics from bandwidth; set
them with `isis metric`.

</details>

**Q8.** A Level-1 router has a default route `i*L1 0.0.0.0/0`. Where does it come from?

<details><summary>Answer</summary>

From the attached (ATT) bit set in the Level-1 LSP of an L1/L2 router that has Level-2
connectivity to another area. The L1 router installs a default route towards the nearest
such router.

</details>

**Q9.** What prevents a prefix leaked from Level 2 into Level 1 from being re-advertised into Level 2 by another L1/L2 router?

<details><summary>Answer</summary>

The up/down bit. Leaked prefixes are marked "down", and L1/L2 routers never propagate
down-marked prefixes back into Level 2.

</details>

**Q10.** You enable IPv6 on half of the IS-IS links in single-topology mode. What can go wrong, and what is the fix?

<details><summary>Answer</summary>

Single topology runs one SPF for both families, so IPv6 traffic may be sent over a link
that does not run IPv6 and is dropped (or IOS refuses adjacencies whose protocol sets do
not match). Enable IPv6 on all links or use `address-family ipv6` → `multi-topology`
(which requires wide metrics).

</details>

**Q11.** An adjacency is stuck in INIT on one side after an MTU change on the neighbor. Why does IS-IS detect this immediately while OSPF detects it only at ExStart?

<details><summary>Answer</summary>

IOS pads IS-IS hellos to the full interface MTU. The router with the smaller MTU cannot
receive the larger padded hellos, so the three-way handshake never completes. OSPF
hellos are small, so OSPF discovers the mismatch only when large DBD packets are exchanged.

</details>

**Q12.** You configured `isis authentication key-chain ISIS-CORE` on both ends, but the neighbor configured MD5 and you did not. What happens?

<details><summary>Answer</summary>

Without `isis authentication mode md5` IOS uses clear-text authentication with the key
string. The MD5 side rejects the clear-text hellos, so the adjacency fails. Configure the
same mode on both ends.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-22-01-single-area-isis](labs/ccna-lab-22-01-single-area-isis/README.md) | Fundamentals | Four-router Level-2-only IS-IS for IPv4: NETs, `ip router isis`, passive loopbacks, P2P circuits, a DIS and pseudonode, database and route verification | Intermediate |
| [ccna-lab-22-02-multi-area-isis-ipv6](labs/ccna-lab-22-02-multi-area-isis-ipv6/README.md) | Intermediate | Two areas with L1/L2 border routers, circuit types, wide metrics, the attached-bit default route, L2→L1 route leaking and IPv6 multi-topology | Advanced |
| [ccna-lab-22-03-isis-troubleshooting](labs/ccna-lab-22-03-isis-troubleshooting/README.md) | Advanced | Six-fault hunt: L1 area mismatch, duplicate system ID, MTU with hello padding, level mismatch, authentication mode mismatch, metric-style mismatch | Advanced |

Related: the IS-IS underlay of [ENCOR 12 — SD-Access](../../ccnp-enterprise/encor/12-sd-access/README.md)
and its lab [LISP fabric over an IS-IS routed underlay](../../ccnp-enterprise/encor/12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md);
the OSPF equivalent of these skills in [Module 10](../10-ospf/README.md) and
[ENCOR 03 — OSPF Advanced](../../ccnp-enterprise/encor/03-ospf-advanced/README.md).

> **Platform note:** Packet Tracer does not support IS-IS. Use GNS3, EVE-NG or CML with
> IOSv (or IOL-XE on CML-Free).

### References

- ISO/IEC 10589 — Intermediate System to Intermediate System intra-domain routeing information exchange protocol (the base IS-IS standard)
- RFC 1195 — Use of OSI IS-IS for Routing in TCP/IP and Dual Environments: <https://www.rfc-editor.org/rfc/rfc1195>
- RFC 5308 — Routing IPv6 with IS-IS: <https://www.rfc-editor.org/rfc/rfc5308>
- RFC 5120 — M-ISIS: Multi Topology (MT) Routing in IS-IS: <https://www.rfc-editor.org/rfc/rfc5120>
- RFC 5302 — Domain-Wide Prefix Distribution with Two-Level IS-IS (route leaking, up/down bit): <https://www.rfc-editor.org/rfc/rfc5302>
- RFC 5303 — Three-Way Handshake for IS-IS Point-to-Point Adjacencies: <https://www.rfc-editor.org/rfc/rfc5303>
- RFC 5304 — IS-IS Cryptographic Authentication: <https://www.rfc-editor.org/rfc/rfc5304>
- RFC 5305 — IS-IS Extensions for Traffic Engineering (wide metrics): <https://www.rfc-editor.org/rfc/rfc5305>
- Cisco IOS IP Routing: IS-IS Configuration Guide (search cisco.com for "IP Routing: ISIS Configuration Guide")

## ملخص بالعربية

بروتوكول IS-IS هو بروتوكول توجيه داخلي من نوع Link-State مثل OSPF، لكنه صُمم أصلاً لحزمة
بروتوكولات OSI ثم أُضيف إليه دعم IPv4 (RFC 1195) وIPv6 (RFC 5308). هذه الوحدة إضافية وليست
ضمن منهج CCNA الحالي، لكنها مهمة لأن IS-IS هو بروتوكول الـ underlay في Cisco SD-Access
(سياق ENCOR 1.3) والأكثر انتشاراً في شبكات مزودي الخدمة.

- **النقل:** رسائل IS-IS لا تُحمل داخل IP بل مباشرة فوق Layer 2، لذلك لا يمكن فلترتها بـ ACL، وMTU الخاص بـ CLNS على Ethernet هو 1497.
- **العنوان NET:** مثل `49.0001.0100.0000.0001.00`؛ الجزء `49` خاص، ثم Area ID، ثم System ID من 6 بايت (نشتقه من Loopback0)، ثم NSEL ويجب أن يكون `00`. يجب أن يكون System ID فريداً.
- **المستويات:** راوتر Level-1 يعرف منطقته فقط، وLevel-2 يكوّن الـ backbone المتصل، وLevel-1-2 (الافتراضي في IOS) يربط بينهما. حدود المنطقة تقع على الوصلة وليس داخل الراوتر كما في OSPF.
- **الجوار:** رسائل IIH؛ لا يشترط تطابق مؤقتات Hello. على شبكات Broadcast يُنتخب DIS (أعلى priority ثم أعلى MAC)، والانتخاب استباقي ولا يوجد DIS احتياطي، ويُنشئ الـ DIS عقدة وهمية Pseudonode. على وصلة بين راوترين نستخدم `isis network point-to-point`.
- **قاعدة البيانات:** رسائل LSP تحمل المعلومات بصيغة TLV، وCSNP قائمة كاملة، وPSNP للتأكيد والطلب.
- **المقاييس:** القيمة الافتراضية 10 لكل واجهة مهما كانت سرعتها. نستخدم `metric-style wide` في كل الراوترات، وعدم التطابق بين narrow وwide يُبقي الجوار UP لكن تختفي المسارات.
- **الـ Attached bit:** راوتر L1/L2 المتصل بمنطقة أخرى يضبط ATT، فيثبّت راوتر L1 مساراً افتراضياً نحو أقرب راوتر منها. ولتجنب المسار غير الأمثل نستخدم Route leaking بالأمر `redistribute isis ip level-2 into level-1 route-map`.
- **IPv6:** الوضع Single topology يحتاج تشغيل IPv6 على كل الوصلات، أما Multi-topology (RFC 5120) فيفصل حساب SPF لـ IPv6 ويتطلب wide metrics.
- **المصادقة:** مصادقة Hello على الواجهة ومصادقة LSP تحت `router isis` باستخدام key chain و`mode md5`؛ نسيان `mode md5` يجعل المصادقة نصاً واضحاً.
- **أوامر التحقق:** `show isis neighbors` و`show isis database` و`show isis topology` و`show clns interface` و`debug isis adj-packets`.
