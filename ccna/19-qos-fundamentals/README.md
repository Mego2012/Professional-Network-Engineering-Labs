# Module 19 — QoS Fundamentals: Per-Hop Behavior

**Scope:** Exam — CCNA 200-301 v1.1 objective 4.7 (explain the forwarding per-hop behavior for QoS).
The CCNA asks you to *explain* QoS; the labs make every concept visible on a router so
that the explanation rests on counters you have read yourself.

A network link is either idle or sending at full line rate — there is no "half speed".
Congestion therefore happens whenever more traffic arrives for an interface than it can
send at that instant: a 1 Gb/s LAN feeding a 20 Mb/s WAN circuit, or ten ports
converging on one uplink. **Quality of Service (QoS)** does not create bandwidth; it
decides **who waits, who is dropped and who goes first** when congestion happens, and
it does so independently on every hop — hence *per-hop behavior (PHB)*.

Prerequisites: [Module 02 — OSI and TCP/IP Models](../02-osi-and-tcpip-models/README.md),
[Module 06 — VLANs and Trunking](../06-vlans-and-trunking/README.md) (802.1Q tag) and
[Module 13 — Access Control Lists](../13-access-control-lists/README.md) (ACLs are used for classification).

## Learning Objectives

After this module you will be able to:

- Explain the four characteristics QoS manages — bandwidth, delay, jitter and loss — and the requirements of voice, video and data traffic.
- Describe a trust boundary and where it should be placed.
- Describe the marking fields 802.1p CoS, IP Precedence and DSCP, and decode the DSCP values of the standard PHBs (Default, CS, AF, EF 46).
- Explain classification and marking with the Modular QoS CLI (MQC): `class-map`, `policy-map`, `service-policy`.
- Explain queuing: the hardware transmit ring, FIFO, CBWFQ and LLQ, and why LLQ has an implicit policer.
- Explain congestion avoidance: tail drop, TCP global synchronization, RED and WRED.
- Compare policing and shaping (where they act, what happens to excess traffic, token bucket CIR/Bc/Tc) and choose the right one for a sub-rate WAN.
- Read `show policy-map interface` and troubleshoot mis-marked, untrusted or mis-queued traffic.

## Exam Mapping

| Blueprint | Covered in |
|---|---|
| CCNA 200-301 v1.1 — 4.7 Explain the forwarding per-hop behavior (PHB) for QoS such as classification, marking, queuing, congestion, policing, and shaping | Whole module; Labs 19-01 (classification, marking, trust), 19-02 (CBWFQ, LLQ, WRED under a shaper), 19-03 (policing vs shaping, troubleshooting) |

> **CCNA v2.0 note:** the v2.0 exam topics published by Cisco (live from 2027-02-03)
> do not contain a QoS objective. This module remains essential practical knowledge for
> any voice- or video-carrying network and for ENCOR; confirm the final v2.0 objective
> list on the official Cisco exam page.

## Key Concepts

### What QoS manages

| Characteristic | Definition | Caused by |
|---|---|---|
| Bandwidth | Bits per second available to a flow | Link speed, contention with other flows |
| Delay (latency) | Time from sender to receiver (one way) | Serialization + propagation + **queuing** + processing |
| Jitter | Variation of delay between packets of a flow | Queues that fill and drain |
| Loss | Packets dropped | Full queues (tail drop), policers, errors |

QoS tools act mainly on **queuing delay**, **jitter** and **loss**. Serialization delay
(packet size / link rate) and propagation delay (distance) are physics.

Traffic profiles that drive QoS design (commonly used targets, one way):

| Traffic | Bandwidth | Delay | Jitter | Loss | Behaviour |
|---|---|---|---|---|---|
| Voice (RTP) | G.711 ≈ 87 kb/s, G.729 ≈ 31 kb/s per call on Ethernet (20 ms packets) | ≤ 150 ms | ≤ 30 ms | ≤ 1 % | Constant small UDP packets; no retransmission — late = lost |
| Interactive video | 0.5–20 Mb/s per stream, bursty | ≤ 150–200 ms | ≤ 30–50 ms | ≤ 0.1–1 % | Large bursty UDP frames |
| Streaming video | Variable | Seconds (buffered) | Tolerant | Low | Buffer at the receiver hides delay |
| Transactional data (ERP, SSH) | Low | User-noticeable | Tolerant | TCP recovers | Interactive, short flows |
| Bulk data (backup, updates) | Takes what it can | Tolerant | Tolerant | TCP recovers | Long TCP flows that fill any queue |

Where the G.711 number comes from: 50 packets/s × (160 B voice + 40 B IP/UDP/RTP + 18 B
Ethernet) × 8 = 87.2 kb/s. Size the priority queue for the calls you want to protect.

### The QoS toolkit on one router

```mermaid
flowchart LR
    IN["Packet arrives<br/>(ingress interface)"] --> CL["Classification<br/>which class?<br/>(ACL, DSCP, CoS, NBAR)"]
    CL --> MK["Marking<br/>set DSCP / CoS"]
    MK --> PI["Policing (ingress)<br/>drop or re-mark excess"]
    PI --> RT["Routing / switching<br/>decision"]
    RT --> Q{"Egress interface<br/>congested?"}
    Q -- "No" --> TX["Hardware TX ring<br/>(FIFO) → wire"]
    Q -- "Yes" --> SQ["Software queues<br/>LLQ / CBWFQ"]
    SQ --> CA["Congestion avoidance<br/>WRED drops early"]
    CA --> SH["Shaping (egress)<br/>delay excess to a rate"]
    SH --> TX
```

Classification and marking happen **as close to the source as possible**; queuing,
congestion avoidance and shaping happen on the **egress** interface where congestion
occurs. Each router applies its own PHB — markings let the next hop classify cheaply.

### Trust boundary

A **trust boundary** is the point where the network starts believing the markings in
packets. Everything outside it is re-marked (usually to Default/0) or re-classified.

```mermaid
flowchart LR
    PC["PC<br/>(untrusted: any app can set EF)"] --> PH["IP phone<br/>marks voice CoS 5 / EF,<br/>re-marks PC traffic to 0"]
    PH --> ASW["Access switch port<br/>TRUST BOUNDARY<br/>(trust only if a phone is detected)"]
    ASW --> DSW["Distribution / core<br/>trust DSCP"]
    DSW --> WAN["WAN edge router<br/>queue and shape by DSCP"]
```

- Best place: the **access switch port** (or the IP phone, which a switch can extend
  trust to). Next best: the first router (as in the labs, because virtual switches
  cannot do QoS).
- Never trust a PC's own markings by default: any application can set EF and steal the
  priority queue.
- Inside the boundary, devices trust DSCP and do not re-classify deeply.

### Marking fields

```text
802.1Q tag (Layer 2, only on trunks):    | TPID 0x8100 | PCP (3 bits = CoS) | DEI | VLAN ID (12) |
IPv4 ToS byte / IPv6 Traffic Class:      | DSCP (6 bits)             | ECN (2) |
                                         | IPP (3) |   (old ToS)     |         |
```

| Field | Layer | Bits | Values | Survives routing? |
|---|---|---|---|---|
| CoS (802.1p PCP) | 2 | 3 | 0–7 | **No** — exists only in an 802.1Q tag; lost on access ports and at every router |
| IP Precedence (IPP) | 3 | 3 (top of ToS) | 0–7 | Yes |
| DSCP | 3 | 6 (top of ToS / Traffic Class) | 0–63 | Yes — end to end unless re-marked |
| ECN | 3 | 2 (bottom of ToS) | 0–3 | Yes — congestion notification, not a class |

CoS values in common use: 5 voice, 4 video, 3 call signaling, 6 network control,
1 scavenger, 0 best effort. IP Precedence names: 0 routine … 5 critical, 6 internetwork
control, 7 network control.

### DSCP and the standard per-hop behaviors

DSCP 6 bits give 64 values. The IETF defined standard PHBs (RFC 2474, 2597, 3246) and
RFC 4594 recommends which traffic should use them:

| PHB | DSCP (dec) | Binary | ToS byte (dec) | IPP equivalent | Typical use (RFC 4594) |
|---|---|---|---|---|---|
| **EF** (Expedited Forwarding) | **46** | 101110 | 184 | 5 | Voice bearer (RTP) |
| CS6 | 48 | 110000 | 192 | 6 | Network control (OSPF, BGP) |
| CS5 | 40 | 101000 | 160 | 5 | Broadcast video |
| CS4 | 32 | 100000 | 128 | 4 | Real-time interactive |
| AF41 / AF42 / AF43 | 34 / 36 / 38 | 100010 / 100100 / 100110 | 136 / 144 / 152 | 4 | Interactive video (multimedia conferencing) |
| CS3 | 24 | 011000 | 96 | 3 | Call signaling (SIP, SCCP) |
| AF31 / AF32 / AF33 | 26 / 28 / 30 | 011010 / 011100 / 011110 | 104 / 112 / 120 | 3 | Multimedia streaming / mission-critical data |
| CS2 | 16 | 010000 | 64 | 2 | Network management (SNMP, SSH to devices) |
| AF21 / AF22 / AF23 | 18 / 20 / 22 | 010010 / 010100 / 010110 | 72 / 80 / 88 | 2 | Transactional / low-latency data (ERP, database) |
| AF11 / AF12 / AF13 | 10 / 12 / 14 | 001010 / 001100 / 001110 | 40 / 48 / 56 | 1 | Bulk / high-throughput data |
| CS1 | 8 | 001000 | 32 | 1 | Scavenger / lower effort |
| **Default (BE, CS0)** | **0** | 000000 | 0 | 0 | Best effort |

How to decode them:

- **Class Selector** `CSx` = DSCP `x × 8` — the top three bits equal IP Precedence `x`,
  which keeps DSCP backward compatible with IPP devices.
- **Assured Forwarding** `AFxy` = DSCP `8x + 2y`. `x` (1–4) is the class (its own queue);
  `y` (1–3) is the **drop precedence** inside that class — AF13 is dropped before AF12
  before AF11 when WRED acts. Example: AF31 = 8 × 3 + 2 × 1 = 26.
- **EF** = 46: low delay, low jitter, low loss — reserved for the priority queue.
- The "ToS byte" column is DSCP × 4; it is the value you type in an extended ping
  (`Type of service`) to generate marked test traffic (EF → 184).

### Classification and marking with MQC

The **Modular QoS CLI** has three building blocks:

1. `class-map` — *what* the traffic is (match conditions). `match-all` (default) needs
   every condition; `match-any` needs one.
2. `policy-map` — *what to do* with each class (set, police, priority, bandwidth,
   shape, random-detect). Every policy ends with the implicit `class class-default`.
3. `service-policy input|output` — *where* to apply it (interface, subinterface).

```text
ip access-list extended ACL-RTP
 permit udp 10.1.20.0 0.0.0.255 any range 16384 32767   ! voice VLAN, RTP port range
!
class-map match-all VOICE-IN
 match access-group name ACL-RTP
!
policy-map MARK-VOICE-VLAN
 class VOICE-IN
  set dscp ef
 class class-default
  set dscp default                                      ! everything else from this VLAN: re-marked to 0
!
interface GigabitEthernet0/0.20
 service-policy input MARK-VOICE-VLAN
```

Common match criteria: `match dscp ef af41`, `match ip precedence 5`, `match cos 5`
(only on an interface that receives 802.1Q tags), `match access-group name <acl>`,
`match protocol <app>` (NBAR — application recognition; not available on every image).

### Queuing

Every interface has a small hardware **transmit ring (TX ring)**, always FIFO. Software
queuing starts **only when the TX ring is full** — i.e. when the interface is congested.
Without congestion, every QoS queuing configuration is idle, which is why the labs
create a bottleneck with a shaper.

| Method | How it schedules | Weakness |
|---|---|---|
| FIFO | First in, first out; one queue | A burst of bulk traffic delays and drops voice |
| Priority queuing (legacy PQ) | Strict order between 4 queues | Lower queues can starve completely |
| WFQ (flow-based) | Fair share per flow, small flows favoured | No administrator control of classes |
| **CBWFQ** | One queue per class, each with a **minimum bandwidth guarantee** (`bandwidth`, `bandwidth percent`, `bandwidth remaining percent`); unused bandwidth is shared | No strict priority → voice still waits behind other queues' turns (jitter) |
| **LLQ** | CBWFQ plus **one strict-priority queue** (`priority`) served first, always | Could starve others → IOS polices the priority class to its configured rate **during congestion** |

```mermaid
flowchart LR
    C["Classifier<br/>(policy-map classes)"] --> PQ["LLQ priority queue<br/>VOICE (EF)<br/>priority 512 kb/s<br/>served first, policed"]
    C --> Q1["CBWFQ: VIDEO (AF41)<br/>bandwidth 25%"]
    C --> Q2["CBWFQ: CRITICAL (AF21/AF31)<br/>bandwidth 20% + WRED"]
    C --> Q3["CBWFQ: BULK (AF11)<br/>bandwidth 10% + WRED"]
    C --> QD["class-default<br/>fair-queue"]
    PQ --> S["Scheduler"]
    Q1 --> S
    Q2 --> S
    Q3 --> S
    QD --> S
    S --> TX["TX ring → interface"]
```

Rules of thumb: keep the priority queue at or below about **one third** of the link,
put only voice (and, if needed, interactive video) in it, give the rest guarantees with
`bandwidth`, and let `class-default` use `fair-queue`. On classic IOS the sum of
`priority` and `bandwidth` reservations may not exceed `max-reserved-bandwidth`
(75 % by default on many releases) — plan for it.

### Congestion avoidance: tail drop, RED, WRED

When a queue is full, new packets are **tail-dropped**. With many TCP flows in the same
queue, all of them lose packets at the same moment, all halve their windows at once and
then ramp up together — **TCP global synchronization**: the link oscillates between
congestion and under-use.

**RED (Random Early Detection)** starts dropping a few random packets *before* the queue
is full, so only some TCP flows slow down:

| Average queue depth | Action |
|---|---|
| Below the **minimum threshold** | No drops |
| Between minimum and **maximum threshold** | Random drops; probability grows linearly up to 1 / *mark probability denominator* |
| Above the maximum threshold | All new packets dropped (full drop, like tail drop) |

**WRED** (weighted RED) uses different thresholds per IP Precedence or DSCP
(`random-detect dscp-based`), so AF13 is dropped earlier than AF11 in the same queue.
**ECN** lets WRED mark instead of drop if both TCP endpoints support it. Do not apply
WRED to voice (UDP, no back-off) — it belongs on TCP-heavy data classes.

### Policing vs shaping

Both measure traffic against a rate. They differ in what they do with the **excess**:

```text
           Offered traffic (bursty)          Policed (excess dropped/re-marked)     Shaped (excess delayed)
rate ▲                                  rate ▲                                rate ▲
     │   ┌┐      ┌┐                          │                                     │
CIR ─┼───┼┼──────┼┼───────               CIR ┼───┬┬──────┬┬───────            CIR ─┼───┬──────┬──────┬───
     │ ┌┐││ ┌┐ ┌┐││  ┌┐                       │ ┌┐││ ┌┐ ┌┐││  ┌┐                     │ ┌─┘      │      │
     │ │││││ ││ ││││  ││                       │ │││││ ││ ││││  ││                     │ │        │      │
     └─┴┴┴┴┴─┴┴─┴┴┴┴──┴┴──▶ time              └─┴┴┴┴┴─┴┴─┴┴┴┴──┴┴──▶ time            └─┴────────┴──────┴──▶ time
                                             peaks above CIR cut off                peaks spread over time
```

| | Policing | Shaping |
|---|---|---|
| Excess traffic | Dropped (or re-marked down: `exceed-action set-dscp-transmit af13`) | Buffered and sent later |
| Effect on delay | None added | Adds delay (queuing in the shaper) |
| Direction | Ingress **or** egress | **Egress only** |
| Typical place | Provider edge enforcing a contract; capping scavenger/guest traffic; LLQ's own implicit policer | Customer edge sending into a sub-rate circuit, so the provider's policer never drops |
| TCP behaviour | Drops cause retransmissions and saw-tooth throughput | Smooth throughput, fewer drops |
| Can it queue by class? | No | Yes — a parent shaper with a child LLQ/CBWFQ policy (hierarchical QoS) |

**Sub-rate WAN:** a carrier hands over a 1 Gb/s Ethernet port but sells 20 Mb/s and
polices at 20 Mb/s on its side. Without a shaper, your router believes it has 1 Gb/s,
never congests, never uses its LLQ — and the provider's policer drops voice and bulk
alike. The fix is a **parent shaper at the contracted rate with the LLQ policy nested
inside**, so congestion (and the queuing decisions) happen on *your* router.

### Token bucket: CIR, Bc, Be and Tc

Both tools are built on a **token bucket**:

- **CIR** (committed information rate, bit/s) — the average rate allowed.
- **Bc** (committed burst) — how much can be sent in one interval; the bucket size.
- **Tc** (time interval) = **Bc / CIR**. Every Tc the bucket is refilled with Bc worth of tokens.
- **Be** (excess burst) — extra tokens that can accumulate when the bucket was not used.

A packet that finds enough tokens *conforms*; otherwise it *exceeds* (and with a
two-bucket policer, *violates*). A shaper holds exceeding packets until tokens arrive;
a policer acts on them immediately.

Example: CIR 2 Mb/s, Bc 20 000 bits → Tc = 20 000 / 2 000 000 = **10 ms**. A shaper may
send 20 000 bits at line rate, then must wait for the next 10 ms interval. A Tc of about
10 ms keeps the added jitter acceptable for voice; default Tc values vary by platform
and release, so set Bc explicitly on voice-carrying links.

Units differ between commands on IOS: `shape average <bps> <Bc in bits>` but
`police cir <bps> bc <bytes>` — a classic source of off-by-eight mistakes.

Policer colours: a **single-rate two-colour** policer (CIR, Bc) has conform and exceed
actions; **single-rate three-colour** (RFC 2697, adds Be) and **two-rate three-colour**
(RFC 2698, CIR and PIR) add a violate action.

### Platform support for the labs

| Feature | IOSv 15.9 | IOL-XE (CML-Free) | Catalyst 8000V (IOS XE) | IOSvL2 | Catalyst switch hardware | Packet Tracer |
|---|---|---|---|---|---|---|
| MQC classification and marking | Yes | Expected (not verified here) | Yes | **No** | Yes | Partial |
| Policing (`police cir`) | Yes | Expected | Yes | No | Yes | Partial |
| Shaping and hierarchical policies | Yes | Expected | Yes | No | Limited (platform-specific) | No |
| CBWFQ / LLQ / WRED | Yes | Expected | Yes | No | Platform-specific egress queues | Partial |
| Switch trust / CoS mapping / `auto qos` | n/a | n/a | n/a | **No** | Yes | Not modelled |
| Realistic timing and rates | Approximate (software forwarding on a VM) | Approximate | Approximate; throughput limited until licensed | — | Yes | No |

The labs therefore apply the trust boundary on the **first router** (IOSv/IOL) and
explain the switch equivalent in text. Counters in `show policy-map interface` are
reliable on all router images; delay and jitter numbers measured in an emulator are
only indicative. Commands for Catalyst switch trust (`mls qos trust dscp` on older
platforms, `trust device cisco-phone` and `auto qos voip cisco-phone` on newer ones)
need real hardware.

### Common mistakes

| Mistake | Consequence |
|---|---|
| Queuing policy on an uncongested gigabit interface feeding a sub-rate circuit | Policy never engages; the provider's policer drops instead |
| Trusting DSCP from user PCs | Any application marked EF steals the priority queue |
| Priority queue sized below the real voice load | LLQ's implicit policer drops voice during congestion |
| Putting video or data in the priority queue | Jitter for voice, starvation risk |
| `bandwidth` reservations above `max-reserved-bandwidth` | Policy rejected when attached |
| Confusing bits and bytes (`shape` Bc in bits, `police` bc in bytes) | Bursts 8× too large or too small |
| Matching `cos` on an interface without 802.1Q tags | Class never matches |
| Applying `service-policy` in the wrong direction | Queuing and shaping are only valid outbound; IOS rejects them inbound |
| WRED on voice | Random drops of UDP that never backs off |

## Configuration Reference

### Classification and marking at the trust boundary

```text
ip access-list extended ACL-SIGNALING
 permit tcp 10.1.20.0 0.0.0.255 any eq 5060              ! SIP
 permit udp 10.1.20.0 0.0.0.255 any eq 5060
ip access-list extended ACL-ERP
 permit tcp 10.1.10.0 0.0.0.255 10.0.101.0 0.0.0.255 eq 443
!
class-map match-all VOICE-TRUSTED
 match dscp ef                                           ! phone marked it ...
 match access-group name ACL-RTP                         ! ... and it really is RTP from the voice VLAN
class-map match-all SIGNALING
 match access-group name ACL-SIGNALING
class-map match-all ERP
 match access-group name ACL-ERP
!
policy-map IN-VOICE-VLAN
 class VOICE-TRUSTED
  set dscp ef
 class SIGNALING
  set dscp cs3
 class class-default
  set dscp default
policy-map IN-DATA-VLAN
 class ERP
  set dscp af21
 class class-default
  set dscp default                                      ! untrusted: wipe whatever the PC set
```

### LLQ + CBWFQ + WRED nested under a shaper (WAN edge)

```text
class-map match-any VOICE
 match dscp ef
class-map match-any CRITICAL-DATA
 match dscp af21 af31
class-map match-any BULK
 match dscp af11 af12 af13
class-map match-any SCAVENGER
 match dscp cs1
!
policy-map WAN-CHILD
 class VOICE
  priority 512                                          ! kb/s, strict priority, policed under congestion
 class CRITICAL-DATA
  bandwidth percent 30                                  ! minimum guarantee
  random-detect dscp-based
 class BULK
  bandwidth percent 10
  random-detect dscp-based
 class SCAVENGER
  bandwidth percent 1
 class class-default
  fair-queue
!
policy-map WAN-PARENT
 class class-default
  shape average 2000000 20000                           ! 2 Mb/s, Bc 20 000 bits -> Tc 10 ms
  service-policy WAN-CHILD                              ! child policy queues inside the shaper
!
interface GigabitEthernet0/1
 service-policy output WAN-PARENT
```

### Policing

```text
policy-map POLICE-GUEST
 class class-default
  police cir 1000000 bc 31250 conform-action transmit exceed-action drop   ! 1 Mb/s, bc in BYTES
!
policy-map POLICE-AND-REMARK
 class class-default
  police cir 2000000 bc 62500 conform-action transmit exceed-action set-dscp-transmit cs1
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show class-map` / `show policy-map <name>` | The configuration as the router understood it (match-all/any, actions, rates) |
| `show policy-map interface Gi0/1 [input\|output]` | Per class: `packets/bytes` matched, offered and drop rates, `Match:` counters, `QoS Set` counters, queue depth / total drops / no-buffer drops, priority `b/w exceed drops`, shaper `target rate`, `Bc`, `Tc`, police `conformed/exceeded` counts |
| `show policy-map interface Gi0/1 output class VOICE` | One class only — handy during a test |
| `show interfaces Gi0/1` | `Queueing strategy`, output drops, `Total output drops` |
| `show access-lists` | Hit counters of the ACLs used for classification |
| `show ip sla statistics` | Round-trip time, jitter, packet loss and MOS-like values of `udp-jitter` probes |
| `ping` (extended) with `Type of service` | Generates marked test traffic (ToS byte = DSCP × 4) |

## Troubleshooting

```mermaid
flowchart TD
    A["Voice quality complaint / app slow"] --> B{"show policy-map interface<br/>(ingress): is the traffic<br/>matched in the right class?"}
    B -- "Lands in class-default" --> B1["Classification fault: ACL, match-all vs match-any,<br/>wrong subnet/ports, service-policy missing or on wrong interface"]
    B -- "Matched but wrong DSCP" --> B2["Marking fault: set action, re-marked upstream,<br/>untrusted source marking EF"]
    B -- "Correct" --> C{"Egress: is the interface<br/>actually congested?"}
    C -- "No drops anywhere, still loss" --> C1["Congestion is elsewhere: sub-rate circuit policed<br/>by provider → add parent shaper at contract rate"]
    C -- "Drops in priority class" --> C2["Priority rate too small for the calls,<br/>or non-voice traffic in the priority class"]
    C -- "Drops in data classes" --> C3["Expected under congestion; check bandwidth % and WRED thresholds"]
```

| Symptom | Likely cause | Check / fix |
|---|---|---|
| All voice in `class-default` | Classifier never matches (ACL subnet/ports, `match-all` with a condition that is false) | `show policy-map interface … input`, `show access-lists` hit counters |
| PC bulk traffic in the priority queue | PC's own EF marking trusted (no re-marking policy on the data VLAN) | Apply an input policy that sets `dscp default` on untrusted ports |
| `show policy-map interface` counters stay at 0 | Policy attached to another interface/direction, or traffic routed another way | `show running-config interface`, `show ip route` |
| No queue drops on our router, but loss on the WAN | Our interface is not congested (1 Gb/s), the provider polices | Parent shaper at CIR with child LLQ |
| Shaper configured but provider still drops | Shaper rate above CIR (typo, extra zero) or Bc too large | `show policy-map interface` → `target rate`, compare with the contract |
| Voice loss during congestion, `b/w exceed drops` in priority class | Priority rate below the real voice load | Increase `priority` (e.g. calls × 88 kb/s) |
| Policy rejected when attached | Reservations exceed `max-reserved-bandwidth`, queuing used inbound | Error message, reduce percentages, apply outbound |

## Knowledge Check

**Q1.** What is the decimal DSCP value of EF, and what ToS byte do you enter in an extended ping to generate EF traffic?

<details><summary>Answer</summary>

DSCP 46 (binary 101110). The ToS byte is DSCP × 4 = 184.

</details>

**Q2.** Calculate the DSCP value of AF32 and say whether AF32 or AF31 is dropped first under WRED.

<details><summary>Answer</summary>

AF32 = 8 × 3 + 2 × 2 = 28. AF32 has the higher drop precedence, so it is dropped before AF31 (26) when both share the AF3 queue.

</details>

**Q3.** Why does a CoS marking not survive a router hop, while DSCP does?

<details><summary>Answer</summary>

CoS is carried in the 802.1Q tag of the Ethernet frame. The router removes the Layer 2 header and builds a new one on the outgoing interface, so the tag (and CoS) is gone. DSCP is in the IP header and is forwarded unchanged unless a policy re-marks it.

</details>

**Q4.** Where should the trust boundary be placed, and why not on the PC?

<details><summary>Answer</summary>

As close to the source as possible — ideally the access switch port, extended to the IP phone. PCs are not trusted because any application can mark its traffic EF and take over the priority queue.

</details>

**Q5.** An LLQ policy is applied to a GigabitEthernet interface that connects to a 10 Mb/s carrier service. Voice quality is poor, yet `show policy-map interface` shows no drops. Why?

<details><summary>Answer</summary>

The gigabit interface never congests, so the software queues are never used; the carrier's 10 Mb/s policer drops traffic indiscriminately. Nest the LLQ policy under a parent `shape average 10000000` so congestion — and the priority decision — happens on the customer router.

</details>

**Q6.** What is the difference between CBWFQ and LLQ?

<details><summary>Answer</summary>

CBWFQ gives each class a minimum bandwidth guarantee but has no strict-priority queue. LLQ adds one strict-priority queue (`priority`) that is always served first — giving voice low delay and jitter — and is policed to its configured rate during congestion so it cannot starve other classes.

</details>

**Q7.** Compare policing and shaping in terms of what happens to excess traffic and where each can be applied.

<details><summary>Answer</summary>

Policing drops or re-marks excess traffic immediately and can be applied inbound or outbound; it adds no delay. Shaping buffers excess traffic and sends it later at the configured rate; it is outbound only and adds delay but avoids drops.

</details>

**Q8.** A shaper has CIR 4 Mb/s and Bc 40 000 bits. What is Tc?

<details><summary>Answer</summary>

Tc = Bc / CIR = 40 000 / 4 000 000 = 0.01 s = 10 ms.

</details>

**Q9.** What problem does WRED solve, and why is it not applied to the voice class?

<details><summary>Answer</summary>

It avoids TCP global synchronization caused by tail drop, by dropping random packets early so that only some TCP flows slow down. Voice is UDP and does not slow down when packets are dropped, so early drops only harm call quality.

</details>

**Q10.** A class-map is `match-all` with `match dscp ef` and `match access-group name ACL-RTP`. A phone sends RTP marked EF from a subnet not in the ACL. Which class does the traffic fall into?

<details><summary>Answer</summary>

`class-default`, because `match-all` requires both conditions to be true. If that policy then sets `dscp default` in `class-default`, the voice is re-marked to 0 and loses its priority further along the path.

</details>

**Q11.** What do the 802.1p CoS values 5 and 3 normally represent?

<details><summary>Answer</summary>

CoS 5 = voice bearer traffic; CoS 3 = call signaling.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-19-01-classification-marking](labs/ccna-lab-19-01-classification-marking/README.md) | Fundamentals | Trust boundary on the branch router: classify with ACLs and DSCP, mark with MQC, re-mark untrusted traffic, verify with `show policy-map interface` on both ends | Intermediate |
| [ccna-lab-19-02-llq-cbwfq-wan-edge](labs/ccna-lab-19-02-llq-cbwfq-wan-edge/README.md) | Intermediate | WAN-edge LLQ + CBWFQ + WRED nested under a shaper; generate congestion and measure voice jitter with IP SLA | Intermediate |
| [ccna-lab-19-03-policing-shaping-troubleshooting](labs/ccna-lab-19-03-policing-shaping-troubleshooting/README.md) | Advanced | Provider policer vs customer shaper on a sub-rate WAN, then four faults: untrusted EF flow, mis-classified voice, shaper rate typo and an undersized priority queue | Advanced |

Related: QoS design at the next level in
[ENCOR 10 — QoS](../../ccnp-enterprise/encor/10-qos/README.md).

### References

- RFC 2474 — Definition of the Differentiated Services Field: <https://www.rfc-editor.org/rfc/rfc2474>
- RFC 2597 — Assured Forwarding PHB Group: <https://www.rfc-editor.org/rfc/rfc2597>
- RFC 3246 — An Expedited Forwarding PHB: <https://www.rfc-editor.org/rfc/rfc3246>
- RFC 4594 — Configuration Guidelines for DiffServ Service Classes: <https://www.rfc-editor.org/rfc/rfc4594>
- RFC 2697 / RFC 2698 — Single-rate and two-rate three-color markers: <https://www.rfc-editor.org/rfc/rfc2697>, <https://www.rfc-editor.org/rfc/rfc2698>
- Cisco QoS: Modular QoS CLI Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/qos_mqc/configuration/xe-16/qos-mqc-xe-16-book.html>
- Cisco CCNA 200-301 exam topics: <https://learningnetwork.cisco.com/s/ccna-exam-topics>

## ملخص بالعربية

جودة الخدمة (QoS) لا تزيد عرض النطاق، بل تقرر عند حدوث الازدحام من ينتظر ومن يُحذف ومن يمر أولاً، وكل جهاز
يطبق سلوكه الخاص (Per-Hop Behavior).

- **المتطلبات:** الصوت يحتاج تأخيراً أقل من 150 ms وتذبذباً (Jitter) أقل من 30 ms وفقداً أقل من 1%، والبيانات
  الضخمة تتحمل التأخير لأن TCP يعيد الإرسال.
- **حدود الثقة (Trust Boundary):** نضعها أقرب ما يمكن للمصدر، عادة منفذ السويتش أو الهاتف، ولا نثق بعلامات أجهزة المستخدمين.
- **حقول التعليم:** CoS (ثلاث بتات داخل وسم 802.1Q ولا تعبر الراوتر)، و IP Precedence (ثلاث بتات)، و DSCP (ست بتات
  تبقى من طرف لطرف). القيم الأهم: EF = 46 للصوت، و AFxy = 8x + 2y، و CS3 = 24 للإشارات، و Default = 0.
- **التصنيف والتعليم بـ MQC:** `class-map` لتحديد الحركة، و`policy-map` لتحديد الإجراء، و`service-policy` لتطبيقه على الواجهة.
- **الطوابير:** CBWFQ يضمن حداً أدنى من النطاق لكل صنف، و LLQ يضيف طابور أولوية صارمة للصوت مع Policer ضمني أثناء الازدحام.
- **تجنب الازدحام:** Tail drop يسبب تزامن TCP، و WRED يحذف مبكراً وبشكل عشوائي حسب قيمة DSCP.
- **Policing مقابل Shaping:** الـ Policing يحذف أو يعيد تعليم الزائد فوراً ويمكن تطبيقه في الاتجاهين، والـ Shaping
  يخزّن الزائد ويرسله لاحقاً في الاتجاه الخارج فقط. على خط WAN أقل من سرعة المنفذ نستخدم Shaper أب بسرعة العقد
  وبداخله سياسة LLQ. والعلاقة الأساسية Tc = Bc / CIR.
- **المنصات:** IOSv و Cat8000v يدعمان MQC، أما IOSvL2 فلا يدعم QoS، وثقة السويتش و`auto qos` تحتاج أجهزة حقيقية.
