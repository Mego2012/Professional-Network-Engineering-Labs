# Module 18 — First Hop Redundancy Protocols (FHRP)

**Scope:** Exam — CCNA 200-301 v1.1 objective 3.5 (describe FHRP purpose, functions and concepts).
Configuration depth in the labs goes slightly beyond "describe" on purpose: you understand
HSRP and VRRP far better after you have broken them.

Every host on a subnet is configured with exactly one default gateway. If that router
fails, the host keeps sending frames to a MAC address that no longer answers — even
when a second, perfectly healthy router sits on the same VLAN. A **first hop redundancy
protocol** lets two or more routers share one *virtual* gateway IP and MAC address so
that the gateway survives the loss of a router, without touching a single host.

Prerequisites: [Module 07 — Inter-VLAN Routing](../07-inter-vlan-routing/README.md),
[Module 08 — STP and EtherChannel](../08-stp-and-etherchannel/README.md) and
[Module 10 — OSPF](../10-ospf/README.md) (the labs use OSPF upstream).

## Learning Objectives

After this module you will be able to:

- Explain why a redundant default gateway cannot be achieved with two plain router interfaces and DHCP alone.
- Describe the virtual IP address, the virtual MAC address and the role of gratuitous ARP during a failover.
- Describe HSRPv1 and HSRPv2: states, roles (active/standby/listen), priority, preemption, hello/hold timers, group ranges, multicast addresses and virtual MAC formats.
- Explain how object tracking lowers an FHRP priority when an uplink or a route disappears — and why preemption on the peer is required for tracking to have any effect.
- Describe VRRPv3 (RFC 5798): master/backup roles, the address owner, default preemption and the advertisement interval.
- Describe GLBP: the AVG and AVF roles and how one virtual IP is load-balanced across several virtual MACs.
- Compare HSRP, VRRP and GLBP in a table, and explain how per-VLAN load sharing is achieved with HSRP or VRRP.
- Describe how first-hop redundancy works for IPv6 (router advertisements, HSRPv2 for IPv6, VRRPv3).
- Read `show standby brief`, `show vrrp brief`, `show glbp brief` and `show track`, and troubleshoot the classic faults: dual active, version or group mismatch, missing preemption and ineffective tracking.

## Exam Mapping

| Blueprint | Covered in |
|---|---|
| CCNA 200-301 v1.1 — 3.5 Describe the purpose, functions, and concepts of first hop redundancy protocols | Whole module; Labs 18-01 (HSRP fundamentals), 18-02 (load sharing, preemption, tracking), 18-03 (VRRPv3 and troubleshooting) |
| CCNA 200-301 v2.0 — 3.4 Interpret the operational status of First Hop Redundancy Protocols (HSRP and VRRP) | Verification Commands, Troubleshooting, Labs 18-01 to 18-03 (every lab is built around reading `show standby` / `show vrrp`) |

> **CCNA v2.0 note:** v2.0 (live from 2027-02-03) narrows FHRP to HSRP and VRRP and
> changes the verb from *describe* to *interpret the operational status*. GLBP stays
> in this module as v1.1 background. Confirm the final wording on the official Cisco
> exam page before you book.

## Key Concepts

### The problem: one gateway, one point of failure

```mermaid
flowchart LR
    PC["PC1 10.0.10.10<br/>default gateway 10.0.10.2"] --- SW1["SW1"]
    SW1 --- R1["R1 Gi0/0 10.0.10.2<br/>(failed)"]
    SW1 --- R2["R2 Gi0/0 10.0.10.3<br/>(healthy, unused)"]
    R1 -.- CORE["CORE / WAN"]
    R2 --- CORE
```

PC1 knows only 10.0.10.2. When R1 dies, PC1's ARP entry for 10.0.10.2 still points to
R1's MAC (or ARP fails). R2 is up, but PC1 has no reason to use it. Possible
workarounds and why they fall short:

| Workaround | Why it is not enough |
|---|---|
| Configure a second gateway on hosts | Windows/Linux use the second gateway only in limited dead-gateway-detection cases; most devices (printers, phones, IoT) accept one gateway |
| Change DHCP option 3 | Only new leases see the change; existing hosts keep the dead gateway until renewal |
| Proxy ARP on routers | Relies on hosts ARPing for every destination; slow, unsupported on many hosts and a security risk |
| IPv6 router advertisements alone | Works, but failure detection via Neighbor Unreachability Detection takes tens of seconds (see the IPv6 section) |

### The FHRP idea: a virtual router

Two or more physical routers form a **group**. The group owns a **virtual IP address
(VIP)** and a **virtual MAC address**. Hosts use the VIP as their default gateway.
At any moment one router answers ARP for the VIP with the virtual MAC and forwards
the frames sent to it; the others watch its hello messages.

```mermaid
sequenceDiagram
    participant PC as PC1 (GW 10.0.10.1)
    participant SW as SW1 (MAC table)
    participant R1 as R1 Active (prio 110)
    participant R2 as R2 Standby (prio 100)
    R1->>R2: Hello every 3 s (I am active for 10.0.10.1)
    PC->>R1: ARP who-has 10.0.10.1?
    R1->>PC: 10.0.10.1 is-at 0000.0c9f.f00a (virtual MAC)
    Note over R1: R1 fails
    Note over R2: Hold timer (10 s) expires without hellos
    R2->>SW: Gratuitous ARP: 10.0.10.1 is-at 0000.0c9f.f00a
    Note over SW: MAC table moves the virtual MAC to R2's port
    PC->>R2: Frames to 0000.0c9f.f00a now reach R2
```

Key points:

- The **virtual MAC does not change** during a failover, so hosts do not need to re-ARP.
  The new active router sends a **gratuitous ARP** so that switches move the virtual MAC
  to its port.
- The physical interfaces keep their own real IP addresses (.2 and .3 here); the VIP
  (.1) is an extra address owned by the group, not by an interface.
- Return traffic is a separate matter: the upstream routing protocol (OSPF in the labs)
  decides which router brings traffic **back** into the VLAN. FHRP protects only the
  hosts' outbound first hop.

### HSRP (Hot Standby Router Protocol)

HSRP is Cisco proprietary (version 1 is documented in informational RFC 2281). One
router is **active** (forwards for the VIP), one is **standby** (ready to take over),
and any additional routers stay in **listen**.

| Property | HSRPv1 | HSRPv2 |
|---|---|---|
| Group numbers | 0–255 | 0–4095 |
| Multicast destination | 224.0.0.2 (all routers), UDP 1985 | 224.0.0.102, UDP 1985 |
| Virtual MAC (IPv4) | `0000.0c07.acXX` (XX = group in hex) | `0000.0c9f.fXXX` (XXX = group in hex) |
| IPv6 support | No | Yes (virtual MAC `0005.73a0.0XXX`, FF02::66) |
| Millisecond timers | Yes | Yes |
| Default | Yes (`standby version 1`) | Must be enabled: `standby version 2` |

The two versions do **not** interoperate: a v1 router and a v2 router in the "same"
group never hear each other, so both become active.

Defaults: hello **3 s**, hold **10 s**, priority **100**, preemption **disabled**.

**Election:** the highest priority (0–255) becomes active; on a tie, the highest real
IP address on the interface wins. Without preemption the election is "first come,
first served": a router with a higher priority that boots later **does not** take
over. `standby <grp> preempt` lets it take over as soon as it has the higher priority;
`preempt delay minimum <s>` waits after the interface comes up so that the routing
protocol has converged before the router attracts traffic.

**States:**

```mermaid
stateDiagram-v2
    [*] --> Initial
    Initial --> Learn: interface up, VIP not yet known
    Initial --> Listen: VIP configured / learned
    Learn --> Listen: VIP learned from active router's hello
    Listen --> Speak: no standby or active heard, or higher priority
    Speak --> Standby: lost the election for active, won standby
    Speak --> Active: won the election
    Standby --> Active: active router's hold timer expired (or preempted)
    Active --> Speak: preempted by higher priority (with preempt) or interface/track event
```

| State | Meaning |
|---|---|
| Initial | HSRP configured, interface just came up |
| Learn | The VIP is not configured locally and has not been learned yet |
| Listen | VIP known; the router is neither active nor standby — it only listens |
| Speak | The router sends hellos and takes part in the election |
| Standby | Next in line; monitors the active router's hellos |
| Active | Owns the VIP and virtual MAC and forwards traffic |

**Timers:** the standby takes over when it has not heard the active router for the
**hold time**. With defaults, a failover takes up to 10 s. `standby 10 timers 1 3`
(seconds) or `standby 10 timers msec 250 msec 750` speed this up; keep hold ≥ 3 × hello
and configure the same timers on all members (the active router's timers are learned
by the others, but configuring them consistently avoids surprises).

**Authentication:** HSRPv1 sends the string `cisco` in clear text by default. Prefer MD5:
`standby 10 authentication md5 key-string <key>` — identical on every member, or the
routers ignore each other (dual active).

### Object tracking

Priority is only useful if it reflects the router's *ability to forward*. If R1 is
active on the LAN but has lost its uplink, it still answers ARP for the VIP and
black-holes traffic (or sends it the long way round). **Object tracking** solves this:

```text
track 1 interface GigabitEthernet0/1 line-protocol          ! up/down of a local interface
track 2 ip route 10.0.100.0 255.255.255.0 reachability       ! is this route in the routing table?
!
interface GigabitEthernet0/0
 standby 10 track 1 decrement 20
 standby 10 track 2 decrement 20
```

When a tracked object goes **down**, the FHRP priority is lowered by the decrement
(default 10 for HSRP). Two rules make or break tracking:

1. The decrement must push the priority **below** the peer's priority:
   110 − 20 = 90 < 100 works; 110 − 10 = 100 is a tie (decided by IP address) and
   110 − 5 = 105 does nothing.
2. The **peer must have preemption enabled**. Tracking lowers R1's priority; it is R2's
   `preempt` that makes R2 take over. Without it, R2 waits until R1 disappears completely.

| Track type | Reacts to | Blind spot |
|---|---|---|
| `interface … line-protocol` | The local interface going down | Upstream failures behind a still-up link (a switch in between, a provider fault, or a virtual lab where shutting the far end leaves the near end up/up) |
| `ip route … reachability` | A prefix leaving the routing table (e.g. OSPF neighbor lost) | Depends on routing-protocol convergence (OSPF dead interval 40 s by default) |
| IP SLA (`track 3 ip sla 1 reachability`) | End-to-end probes failing | Beyond CCNA; mentioned for awareness |

### VRRP (Virtual Router Redundancy Protocol)

VRRP is the open standard (VRRPv2 RFC 3768 for IPv4; **VRRPv3 RFC 5798** for IPv4 and
IPv6). The concepts mirror HSRP with different names and defaults:

| Concept | VRRP term / value |
|---|---|
| Roles | **Master** (forwards) and **Backup** (all others); states Initialize / Backup / Master |
| Group | Virtual router ID (VRID) 1–255 |
| Transport | IP protocol **112**, multicast **224.0.0.18** (IPv6 FF02::12) |
| Virtual MAC | `0000.5e00.01XX` for IPv4, `0000.5e00.02XX` for IPv6 (XX = VRID in hex) |
| Priority | 1–254, default 100; **255 = address owner** (the router whose real interface address *is* the VIP) |
| Preemption | **Enabled by default** (opposite of HSRP) |
| Advertisement interval | 1 s default (VRRPv3 encodes it in centiseconds; IOS configures it in ms) |
| Failure detection | Master_Down_Interval = 3 × advertisement interval + skew time (skew is smaller for higher priorities, so the best backup wins) |
| Authentication | Removed in VRRPv3 (RFC 5798) |

On IOS, VRRPv3 uses its own configuration mode after `fhrp version vrrp v3`:

```text
fhrp version vrrp v3
interface GigabitEthernet0/0.10
 vrrp 10 address-family ipv4
  priority 120
  track 1 decrement 30
  address 10.0.10.1 primary
```

VRRP allows the VIP to equal one router's real address; that router becomes the
**address owner** with priority 255 and always wins. This saves an IP address but makes
the owner impossible to "lower" with tracking — most designs use a separate VIP.

### GLBP (Gateway Load Balancing Protocol)

HSRP and VRRP have one forwarding router per group; the other router idles unless you
build several groups. Cisco-proprietary **GLBP** load-balances within **one** group and
one VIP:

- The **AVG (Active Virtual Gateway)** — elected by priority (default 100, preemption off
  by default) — answers every ARP request for the VIP.
- Up to **four AVFs (Active Virtual Forwarders)** each own one virtual MAC
  `0007.b400.XXYY` (XX = group, YY = forwarder number). The AVG is usually also an AVF.
- The AVG hands out different virtual MACs to different hosts according to the
  **load-balancing method**: `round-robin` (default), `weighted` (by AVF weight) or
  `host-dependent` (a host always gets the same MAC).
- If an AVF fails, another AVF takes over its virtual MAC, so hosts that were given it
  keep working. AVF **weighting** with thresholds plays the role of tracking; AVF
  preemption is on by default (delay 30 s).
- Hellos go to 224.0.0.102 on UDP 3222; default hello 3 s, hold 10 s; groups 0–1023.

```mermaid
flowchart TB
    subgraph GLBP["GLBP group 1 — VIP 10.0.30.1"]
        R1["R1 — AVG + AVF1<br/>vMAC 0007.b400.0101"]
        R2["R2 — AVF2<br/>vMAC 0007.b400.0102"]
    end
    PCA["PC-A: ARP 10.0.30.1"] -- "reply: ...0101" --> R1
    PCB["PC-B: ARP 10.0.30.1"] -- "reply: ...0102" --> R2
```

### Comparison

| Feature | HSRP | VRRP (v3) | GLBP |
|---|---|---|---|
| Standard | Cisco proprietary | Open (RFC 5798) | Cisco proprietary |
| Forwarding role | 1 active, 1 standby, others listen | 1 master, others backup | 1 AVG + up to 4 AVFs, all forwarding |
| Load sharing in one subnet | Only with several groups (different hosts → different VIPs) | Only with several groups | Yes, one VIP, several virtual MACs |
| Typical per-VLAN design | Active R1 for odd VLANs, R2 for even VLANs | Same | Not needed |
| Hello / failure timers | 3 s / 10 s | 1 s / ≈3.6 s | 3 s / 10 s |
| Default priority | 100 | 100 (255 = owner) | 100 (AVG) |
| Preemption default | **Off** | **On** | Off for AVG, on for AVF |
| Multicast / transport | v1 224.0.0.2, v2 224.0.0.102, UDP 1985 | 224.0.0.18, IP 112 | 224.0.0.102, UDP 3222 |
| Virtual MAC (IPv4) | v1 `0000.0c07.acXX`, v2 `0000.0c9f.fXXX` | `0000.5e00.01XX` | `0007.b400.XXYY` |
| IPv6 | HSRPv2 | VRRPv3 | Yes (GLBP for IPv6) |
| Authentication | Plain text / MD5 | None in v3 | Plain text / MD5 |

### Per-VLAN load sharing and alignment with STP

Two distribution routers (or multilayer switches) usually carry several VLANs. Making
R1 active for VLAN 10 and R2 active for VLAN 20 uses both uplinks and both CPUs:

| VLAN | R1 priority | R2 priority | Active | Both have |
|---|---|---|---|---|
| 10 | 110 | 100 | R1 | `preempt`, tracking of their own uplink |
| 20 | 100 | 110 | R2 | `preempt`, tracking of their own uplink |

When the FHRP routers are Layer 3 switches, make the **STP root bridge** for a VLAN the
same switch as the **active gateway** for that VLAN; otherwise traffic crosses the
inter-switch link to reach the gateway and then comes back.

### IPv6 first-hop redundancy

IPv6 hosts learn gateways from **router advertisements (RAs)** and use a router's
*link-local* address as next hop. With two routers sending RAs, hosts already know two
gateways, but they detect a dead one only through Neighbor Unreachability Detection,
which can take 30–40 s or more. FHRPs make this faster and deterministic:

- **HSRPv2 for IPv6** (`standby 10 ipv6 autoconfig`) creates a virtual link-local
  address and virtual MAC `0005.73a0.0XXX`; only the active router sends RAs that
  advertise the virtual link-local as the gateway.
- **VRRPv3** (`vrrp 10 address-family ipv6`, `address FE80::1 primary`) does the same
  with MAC `0000.5e00.02XX`.
- RA tuning (`ipv6 nd router-preference high` on the primary) is a lighter alternative.

### Common mistakes

| Mistake | Consequence |
|---|---|
| Forgetting `preempt` on the router that should be primary | After it reloads it stays standby/backup forever |
| Tracking with a decrement that does not cross the peer's priority | Uplink fails, router stays active and black-holes or detours traffic |
| Tracking configured but the peer has no preemption | Same as above — the peer never takes over |
| Mixing HSRP versions, group numbers or authentication | Routers ignore each other → **dual active**, VIP/MAC flaps on the switch |
| Different VIPs on the members | Inconsistent gateway; after failover hosts lose the gateway |
| Using HSRPv1 group numbers above 255 or v1 timers for many groups | Configuration rejected or scaling limits |
| VLAN not allowed on the trunk to one router | That router never hears hellos → dual active (each one thinks it is alone) |
| STP root on one switch, active gateway on the other | Suboptimal Layer 2 path for every frame |
| Assuming FHRP balances return traffic | Return path is chosen by the routing protocol, not by the FHRP |

## Configuration Reference

### HSRPv2 with preemption, timers, tracking and authentication

```text
track 1 interface GigabitEthernet0/1 line-protocol          ! local uplink
track 2 ip route 10.0.100.0 255.255.255.0 reachability       ! upstream prefix via OSPF
!
interface GigabitEthernet0/0.10
 encapsulation dot1Q 10
 ip address 10.0.10.2 255.255.255.0                          ! real address (R2 uses .3)
 standby version 2                                           ! per interface; must match peers
 standby 10 ip 10.0.10.1                                     ! the VIP = hosts' default gateway
 standby 10 priority 110                                     ! default 100; higher wins
 standby 10 preempt delay minimum 30                         ! take over, but wait 30 s after boot
 standby 10 timers 1 3                                       ! hello 1 s, hold 3 s (optional)
 standby 10 authentication md5 key-string CHANGE_ME_LAB_ONLY
 standby 10 track 1 decrement 20
 standby 10 track 2 decrement 20
 standby 10 name GW-VLAN10                                   ! optional label, shown in show standby
```

Older IOS releases also accept `standby 10 track GigabitEthernet0/1 20` (interface
tracking without a separate `track` object); the object form above is preferred.

### HSRP for IPv6 (HSRPv2 only)

```text
interface GigabitEthernet0/0.10
 ipv6 address 2001:db8:0:10::2/64
 standby version 2
 standby 110 ipv6 autoconfig                                 ! virtual link-local address
 standby 110 priority 110
 standby 110 preempt
```

### VRRPv3 for IPv4 (and IPv6)

```text
fhrp version vrrp v3                                         ! enables the VRRPv3 CLI (global)
track 1 ip route 10.0.100.0 255.255.255.0 reachability
!
interface GigabitEthernet0/0.10
 vrrp 10 address-family ipv4
  address 10.0.10.1 primary                                  ! VIP
  priority 120                                               ! default 100
  track 1 decrement 30
  preempt delay minimum 30                                   ! preempt is ON by default
  timers advertise 1000                                      ! milliseconds (default 1000)
 exit-vrrp
 vrrp 110 address-family ipv6
  address FE80::1 primary                                    ! virtual link-local
  priority 120
 exit-vrrp
```

Without `fhrp version vrrp v3`, classic IOS uses the VRRPv2 syntax
(`vrrp 10 ip 10.0.10.1`, `vrrp 10 priority 120`, `vrrp 10 track 1 decrement 30`).
The two CLIs are mutually exclusive on one router; IOS-XE releases vary in which ones
they still accept — check your release notes.

### GLBP (awareness)

```text
interface GigabitEthernet0/0.30
 glbp 30 ip 10.0.30.1
 glbp 30 priority 110                                        ! AVG election
 glbp 30 preempt                                             ! AVG preemption (off by default)
 glbp 30 load-balancing round-robin                          ! default; or weighted / host-dependent
 glbp 30 weighting 100 lower 70 upper 90                     ! AVF stops forwarding below 70
 glbp 30 weighting track 1 decrement 40
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show standby brief` | One line per group: interface, group, priority, `P` (preempt configured), state (`Active`, `Standby`, `Listen`, `Init`), active and standby addresses, VIP |
| `show standby GigabitEthernet0/0.10 10` | Version, state history, VIP, active virtual MAC, hello/hold timers, preemption, active/standby router, current vs configured priority, tracked objects |
| `show vrrp brief` | Interface, VRID, address family, priority, `Own` (address owner), `Pre` (preempt), state (`MASTER`/`BACKUP`), master address and VIP |
| `show vrrp` | Detailed: virtual MAC `0000.5e00.01XX`, advertisement interval, preemption, priority, track objects and their state, master router |
| `show glbp brief` | AVG (forwarder `-`) and AVF rows, which router is Active for each forwarder, virtual MACs |
| `show track` / `show track brief` | Object type, current state (Up/Down), number of changes, which FHRP groups use it |
| `show ip arp` / `show arp` on hosts | Gateway VIP resolves to the virtual MAC, never to a real interface MAC |
| `show mac address-table address 0000.0c9f.f00a` | On the switch: the virtual MAC is learned on the port toward the active router |
| `debug standby events` / `debug vrrp state` | State transitions and the reason (lab use only) |

Typical syslog messages during a failover:

```text
%HSRP-5-STATECHANGE: GigabitEthernet0/0 Grp 10 state Standby -> Active
%VRRP-6-STATE: GigabitEthernet0/0.10 IPv4 group 10 state BACKUP -> MASTER
%TRACK-6-STATE: 2 ip route 10.0.100.0/24 reachability Up -> Down
```

## Troubleshooting

```mermaid
flowchart TD
    A["Gateway problem on a VLAN"] --> B{"show standby brief / show vrrp brief<br/>on BOTH routers"}
    B -- "Both Active / both Master" --> C{"Do they hear each other?"}
    C --> C1["Check: same version (v1/v2), same group/VRID,<br/>same authentication, VLAN allowed on both trunks,<br/>ACL blocking 224.0.0.102 / 224.0.0.18"]
    B -- "One Active, VIP differs" --> D["VIP mismatch: fix the address on the wrong router"]
    B -- "Roles correct, failover too slow" --> E["Timers: hold / advertisement interval;<br/>routing-protocol convergence upstream"]
    B -- "Wrong router active after recovery" --> F["Preemption missing on the intended primary"]
    B -- "Uplink down but router still active" --> G{"show track: object Down?"}
    G -- "No" --> G1["Wrong object type: line-protocol tracking<br/>does not see upstream failures — track a route"]
    G -- "Yes" --> G2["Decrement too small, or peer lacks preempt"]
```

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Both routers `Active` (HSRP) or `MASTER` (VRRP) | Version, group number or authentication mismatch; VLAN missing from a trunk; ACL | `show standby` on both, compare version/group/MAC; `show interfaces trunk` on the switch |
| Duplicate-address log messages for the VIP, or MAC flapping on the switch | Dual active: both routers answer for the VIP | Same as above; `show mac address-table address <vMAC>` |
| Hosts lose the gateway only after a failover | VIP configured differently on the standby/backup | `show standby` / `show vrrp` → "Virtual IP address is …" on both |
| Primary router reboots and never becomes active again | `preempt` missing (HSRP) or `no preempt` configured (VRRP) | Add `standby X preempt` / remove `no preempt` |
| Uplink fails, router stays active | Track decrement too small, peer without preemption, or wrong track object | `show track`, `show standby` (priority "configured 110" vs current), compare with peer |
| Failover takes ~10 s | Default HSRP hold time | `standby X timers 1 3` or msec timers |
| Failover is fast but traffic still drops for 40 s | Upstream (OSPF) convergence, not FHRP | `show ip ospf neighbor`, OSPF timers |
| Group shows `Init` / `Learn` | Interface down, VIP not configured and not learned, or subnet mismatch | `show ip interface brief`, VIP on at least one router |

## Knowledge Check

**Q1.** Why does a host keep working after an HSRP failover without clearing its ARP cache?

<details><summary>Answer</summary>

Because the gateway's MAC address is the group's **virtual** MAC, which moves with the role. The new active router sends a gratuitous ARP so switches relearn the virtual MAC on its port; the host's ARP entry (VIP → virtual MAC) stays correct.

</details>

**Q2.** What is the virtual MAC address of HSRPv2 group 10, and of VRRP group 10?

<details><summary>Answer</summary>

HSRPv2: `0000.0c9f.f00a` (group 10 = 0x00A). VRRP (IPv4): `0000.5e00.010a`. HSRPv1 group 10 would be `0000.0c07.ac0a`.

</details>

**Q3.** R1 (priority 110) and R2 (priority 100) run HSRP with default settings. R1 reloads; R2 becomes active. Which router is active after R1 has finished booting, and why?

<details><summary>Answer</summary>

R2. HSRP preemption is disabled by default, so R1 does not take back the active role despite its higher priority. Configure `standby <grp> preempt` on R1.

</details>

**Q4.** R1 is active with priority 110 and tracks its uplink with `decrement 10`. R2 has priority 100 and `preempt`. R1's uplink fails. What happens?

<details><summary>Answer</summary>

R1's priority falls to 100, which ties with R2. A tie is broken by the highest interface IP address, so the outcome depends on addressing — failover is not guaranteed. The decrement must drop R1 clearly below 100 (for example decrement 20 → 90).

</details>

**Q5.** Name two differences in default behaviour between HSRP and VRRP.

<details><summary>Answer</summary>

Preemption: off in HSRP, on in VRRP. Timers: HSRP hello 3 s / hold 10 s; VRRP advertisements every 1 s with a master-down interval of about 3 s. (Also: HSRP is Cisco proprietary, VRRP is RFC 5798; different multicast addresses and virtual MAC ranges.)

</details>

**Q6.** What is the VRRP address owner, and what is its priority?

<details><summary>Answer</summary>

The router whose real interface address equals the virtual IP address. It always has priority 255 and is master whenever it is up.

</details>

**Q7.** How does GLBP load-balance hosts that all use the same default gateway IP?

<details><summary>Answer</summary>

The AVG answers ARP requests for the VIP with the virtual MACs of different AVFs (round-robin by default), so different hosts send their traffic to different routers while all of them use the same gateway IP.

</details>

**Q8.** Two routers both show `Active` for HSRP group 10 on the same VLAN. List three possible causes.

<details><summary>Answer</summary>

HSRP version mismatch (v1 vs v2), different group numbers, mismatched authentication, the VLAN not allowed on one router's trunk, or an ACL blocking the hellos — any condition that stops the routers hearing each other.

</details>

**Q9.** In a lab, R1 tracks `interface GigabitEthernet0/1 line-protocol`. You shut the *far end* of that link on the core router and R1 stays active. Why, and what would work better?

<details><summary>Answer</summary>

Shutting the far end does not necessarily bring R1's interface down (any switch or virtual link in between keeps the local line protocol up), so the tracked object stays Up. Tracking a route learned through the uplink (`track 2 ip route … reachability`) detects the loss once the routing protocol withdraws the route.

</details>

**Q10.** How do you share the load between two HSRP routers on two VLANs?

<details><summary>Answer</summary>

Use a separate group per VLAN and invert the priorities: R1 higher (and preempt) for VLAN 10, R2 higher (and preempt) for VLAN 20. Each router is active for one VLAN and standby for the other.

</details>

**Q11.** Why can IPv6 hosts survive a router failure without any FHRP, and why is an FHRP still used?

<details><summary>Answer</summary>

Hosts learn several default routers from router advertisements and Neighbor Unreachability Detection eventually removes a dead one, but this takes tens of seconds. HSRPv2 or VRRPv3 for IPv6 give a single virtual link-local gateway and a failover of a few seconds.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-18-01-hsrp-active-standby](labs/ccna-lab-18-01-hsrp-active-standby/README.md) | Fundamentals | HSRP active/standby on one VLAN, v1 → v2 migration, virtual MAC, preemption, timer tuning and a measured failover | Beginner |
| [ccna-lab-18-02-hsrp-load-sharing-tracking](labs/ccna-lab-18-02-hsrp-load-sharing-tracking/README.md) | Intermediate | Per-VLAN HSRP load sharing on router-on-a-stick, preempt delay, MD5 authentication, interface vs route tracking | Intermediate |
| [ccna-lab-18-03-vrrpv3-fhrp-troubleshooting](labs/ccna-lab-18-03-vrrpv3-fhrp-troubleshooting/README.md) | Advanced | VRRPv3 design plus a five-fault hunt: group, VIP and HSRP version mismatch, ineffective tracking and missing preemption | Advanced |

Related: deeper FHRP design (GLBP, IP SLA tracking, HSRP/VRRP scaling) in
[ENCOR 07 — First Hop Redundancy](../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md).

### References

- RFC 5798 — Virtual Router Redundancy Protocol (VRRP) Version 3: <https://www.rfc-editor.org/rfc/rfc5798>
- RFC 2281 — Cisco Hot Standby Router Protocol (HSRP): <https://www.rfc-editor.org/rfc/rfc2281>
- Cisco First Hop Redundancy Protocols Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipapp_fhrp/configuration/xe-16/fhp-xe-16-book.html>
- Cisco CCNA 200-301 exam topics: <https://learningnetwork.cisco.com/s/ccna-exam-topics>

## ملخص بالعربية

بروتوكولات FHRP تحل مشكلة البوابة الافتراضية (Default Gateway) الوحيدة: كل جهاز في الشبكة يعرف بوابة واحدة فقط،
وإذا تعطل الراوتر تنقطع الشبكة رغم وجود راوتر آخر سليم. الحل أن تشترك مجموعة من الراوترات في عنوان IP افتراضي (VIP)
وعنوان MAC افتراضي، ويستخدم المستخدمون الـ VIP كبوابة.

- **HSRP:** بروتوكول خاص بـ Cisco. راوتر Active يمرر الحركة وراوتر Standby جاهز للاستلام. الأولوية الافتراضية 100،
  و Hello كل 3 ثوانٍ و Hold عشر ثوانٍ، والـ Preempt **معطّل افتراضياً**. الإصدار 1 يستخدم MAC بالشكل `0000.0c07.acXX`
  والإصدار 2 يستخدم `0000.0c9f.fXXX` ويدعم IPv6، والإصداران لا يتوافقان.
- **Object Tracking:** يخفّض أولوية الراوتر عند سقوط الوصلة أو اختفاء مسار من جدول التوجيه. يجب أن يكون مقدار
  التخفيض كافياً لتصبح الأولوية أقل من الجار، ويجب تفعيل `preempt` على الجار وإلا لن يحدث التحويل.
- **VRRP:** معيار مفتوح (VRRPv3 في RFC 5798)، أدواره Master و Backup، والـ Preempt **مفعّل افتراضياً**،
  ويستخدم العنوان 224.0.0.18 وبروتوكول IP رقم 112 و MAC بالشكل `0000.5e00.01XX`.
- **GLBP:** خاص بـ Cisco ويوزّع الحمل داخل مجموعة واحدة: الـ AVG يرد على طلبات ARP بعناوين MAC مختلفة لعدة AVF.
- **توزيع الحمل حسب VLAN:** نجعل R1 هو Active لـ VLAN 10 و R2 هو Active لـ VLAN 20 مع Preempt على الاثنين،
  ونطابق جذر STP مع البوابة النشطة.
- **أعطال شائعة:** اختلاف الإصدار أو رقم المجموعة أو المصادقة يؤدي إلى وجود راوترين Active معاً (Dual Active)،
  واختلاف الـ VIP يظهر بعد التحويل فقط، وغياب الـ Preempt يمنع الراوتر الأساسي من استعادة دوره.
- **أوامر التحقق:** `show standby brief` و`show vrrp brief` و`show track` و`show ip arp`.
