# Module 10 — Quality of Service (QoS)

**Scope:** Exam — ENCOR 350-401 v1.2 (Architecture: interpret wired QoS configurations — QoS components and QoS policy). Wireless QoS was removed from the v1.2 blueprint together with the other wireless items.

QoS decides which packets win when there is not enough bandwidth. This module
explains the QoS models, the marking fields at Layer 2 and Layer 3, the
DiffServ per-hop behaviours, and the toolset — classification, marking,
policing, shaping, queuing and congestion avoidance — configured with the
Modular QoS CLI (MQC). The exam asks you to *interpret* configurations, so the
emphasis is on reading a policy and predicting what it does.

## Learning Objectives

- Compare best effort, IntServ and DiffServ QoS models.
- Identify the QoS marking fields: 802.1p PCP/CoS, IP Precedence, DSCP, and explain trust boundaries.
- Map common traffic classes to DSCP values (EF, AF classes, CS values) following RFC 4594 guidance.
- Explain classification and marking with MQC (`class-map`, `policy-map`, `service-policy`).
- Contrast policing (drop/remark, token bucket, no buffering) with shaping (buffering, smooths bursts).
- Explain CBWFQ, LLQ and WRED and interpret a hierarchical shaping + queuing policy.
- Verify QoS behaviour with `show policy-map interface`.

## Exam Mapping

| ENCOR v1.2 topic (Architecture) | Depth | Covered in |
|---|---|---|
| Interpret wired QoS configurations — QoS components (classification, marking, policing, shaping, queuing, congestion avoidance) | Interpret | Key Concepts; Configuration Reference |
| Interpret wired QoS configurations — QoS policy (MQC) | Interpret | Configuration Reference; Lab 10-01 |
| Hierarchical QoS design, NBAR2, AutoQoS | Supplementary | Beyond the exam |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page.

## Key Concepts

### Why QoS

Congestion happens wherever a fast interface feeds a slower one (LAN → WAN) or
several interfaces feed one (aggregation). The problems are **bandwidth**,
**delay**, **jitter** (delay variation) and **loss**. Voice needs about
≤ 150 ms one-way delay, ≤ 30 ms jitter and ≤ 1 % loss; video has similar delay
needs but bursts; bulk data tolerates delay but wants throughput.

### QoS models

| Model | How it works | Scales? |
|---|---|---|
| Best effort | No differentiation | Yes, but no guarantees |
| IntServ | Per-flow reservations signalled with RSVP | Poorly (per-flow state on every hop) |
| DiffServ | Packets marked into classes; each hop applies a per-hop behaviour (PHB) | Yes — the enterprise standard |

### Marking fields

```mermaid
flowchart LR
    subgraph L2["802.1Q tag"]
        PCP["PCP / CoS<br/>3 bits (0-7)"]
    end
    subgraph L3["IPv4 ToS / IPv6 Traffic Class byte"]
        DSCP["DSCP<br/>6 bits (0-63)"]
        ECN["ECN<br/>2 bits"]
    end
    PCP -- "cos-to-dscp map at trust boundary" --> DSCP
```

- IP Precedence = the top 3 bits of the ToS byte (CS0–CS7 values in DSCP are backward compatible).
- DSCP is 6 bits; ECN uses the remaining 2 bits for congestion notification.
- CoS exists only on 802.1Q trunks (and is lost at the first router hop); DSCP travels end to end.

### DiffServ PHBs and common markings

| Traffic class (RFC 4594) | DSCP | Decimal | PHB / treatment |
|---|---|---|---|
| Voice | EF | 46 | Expedited forwarding — LLQ, policed |
| Interactive video | AF41 | 34 | Assured forwarding class 4 |
| Streaming video | AF31 / CS4 | 26 / 32 | Class 3 or 4 |
| Call signalling | CS3 | 24 | Small guaranteed bandwidth |
| Network control (routing) | CS6 | 48 | Usually protected automatically |
| Transactional data | AF21 | 18 | Guaranteed bandwidth, WRED |
| Bulk data | AF11 | 10 | Lower guarantee, WRED |
| Scavenger | CS1 | 8 | Less than best effort |
| Best effort | DF / CS0 | 0 | Class-default |

**AF**xy: x = class (1–4, higher is not necessarily better — they are
independent queues), y = drop precedence (1 low … 3 high). AFxy decimal = 8x + 2y.
Within one AF queue, WRED drops AFx3 before AFx2 before AFx1.

### Trust boundary

The **trust boundary** is the point where the network starts believing the
markings it receives. Typical design: trust a Cisco IP phone (detected via CDP,
`trust device cisco-phone`) on the access port, re-mark everything from PCs, and
trust DSCP on uplinks between network devices. Marking as close to the source
as possible keeps policies simple downstream.

### The QoS toolset

| Tool | Purpose | Direction |
|---|---|---|
| Classification | Identify traffic: ACL, DSCP, CoS, NBAR2 (`match protocol`), input interface | In (or out) |
| Marking | Write DSCP/CoS so later hops can classify cheaply | Usually in |
| Policing | Enforce a rate by dropping or re-marking excess — no buffering, no delay added | In or out |
| Shaping | Delay excess traffic in a buffer to conform to a rate — smooths bursts, adds delay | Out only |
| Queuing (CBWFQ, LLQ) | Decide the order and share in which queued packets are sent under congestion | Out only |
| Congestion avoidance (WRED) | Drop packets randomly before the queue is full, more aggressively for higher drop precedence | Out |

**Token bucket terms:** CIR (committed information rate), Bc (committed burst,
bytes), Be (excess burst), Tc = Bc / CIR (time interval). A single-rate
three-colour policer has conform / exceed / violate actions; a two-rate
policer adds a PIR.

**Policing vs shaping:**

| | Policing | Shaping |
|---|---|---|
| Excess traffic | Dropped or re-marked | Buffered and sent later |
| Delay / jitter | None added | Added |
| TCP effect | Retransmissions, saw-tooth | Smoother throughput |
| Typical location | Provider ingress, scavenger limits, LLQ protection | Enterprise WAN egress towards a sub-rate circuit |

**Queuing:** CBWFQ gives each class a minimum bandwidth guarantee during
congestion (`bandwidth`, `bandwidth percent`, `bandwidth remaining percent`). LLQ
adds a strict-priority queue (`priority`) serviced first; it is implicitly
policed to its configured rate during congestion so it cannot starve other
classes. Recommended: ≤ 33 % of the link for all priority traffic.

**Hierarchical QoS (HQoS):** when the physical interface (1 Gbps) is faster than
the contracted WAN rate (50 Mbps), queues never fill on the interface and
queuing never kicks in. The fix is a **parent shaper** at the contracted rate
with a **child queuing policy**: the shaper creates the congestion point at the
right rate, and the child decides who waits.

```mermaid
flowchart TD
    PARENT["Parent policy WAN-SHAPE-50M<br/>class-default: shape average 50 Mbps"] --> CHILD["Child policy WAN-QUEUING"]
    CHILD --> V["VOICE (EF): priority percent 20"]
    CHILD --> VID["VIDEO (AF41): bandwidth remaining percent 30"]
    CHILD --> CRIT["CRITICAL-DATA (AF21): bandwidth remaining percent 30, WRED"]
    CHILD --> SCAV["SCAVENGER (CS1): bandwidth remaining percent 5"]
    CHILD --> DEF["class-default: bandwidth remaining percent 35, fair-queue, WRED"]
```

### Beyond the exam

- **NBAR2** (`match protocol attribute business-relevance`) classifies by application signatures.
- **AutoQoS** generates Cisco-validated policies (`auto qos voip trust`).
- **Catalyst 9000 egress queuing** uses `priority level 1/2` and queue-buffers ratio; syntax differs from routers.
- **SD-WAN application-aware routing** combines QoS with path selection ([Module 11](../11-sd-wan-architecture/README.md)).

## Configuration Reference

Classification and marking at the ingress LAN interface (IOS-XE):

```text
ip access-list extended ACL-VOICE-RTP
 permit udp 10.1.20.0 0.0.0.255 any range 16384 32767
ip access-list extended ACL-CRITICAL
 permit tcp any any eq 1433
 permit tcp any any eq 443
class-map match-any CM-VOICE-IN
 match access-group name ACL-VOICE-RTP
class-map match-any CM-CRITICAL-IN
 match access-group name ACL-CRITICAL
policy-map PM-MARK-IN
 class CM-VOICE-IN
  set dscp ef
 class CM-CRITICAL-IN
  set dscp af21
 class class-default
  set dscp default
interface GigabitEthernet2
 service-policy input PM-MARK-IN
```

Hierarchical shaping with LLQ/CBWFQ/WRED at the WAN egress:

```text
class-map match-any CM-VOICE
 match dscp ef
class-map match-any CM-VIDEO
 match dscp af41
class-map match-any CM-CRITICAL
 match dscp af21
class-map match-any CM-SCAVENGER
 match dscp cs1
policy-map PM-WAN-QUEUING
 class CM-VOICE
  priority percent 20
 class CM-VIDEO
  bandwidth remaining percent 30
 class CM-CRITICAL
  bandwidth remaining percent 30
  random-detect dscp-based
 class CM-SCAVENGER
  bandwidth remaining percent 5
 class class-default
  bandwidth remaining percent 35
  fair-queue
  random-detect dscp-based
policy-map PM-WAN-SHAPE-50M
 class class-default
  shape average 50000000
  service-policy PM-WAN-QUEUING
interface GigabitEthernet1
 service-policy output PM-WAN-SHAPE-50M
```

Single-rate three-colour policer (provider ingress):

```text
policy-map PM-POLICE-50M
 class class-default
  police cir 50000000 bc 1562500 be 1562500
   conform-action transmit
   exceed-action set-dscp-transmit cs1
   violate-action drop
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show policy-map interface GigabitEthernet1 output` | Per-class offered rate, drops, queue depth, `(pkts matched/bytes matched)`, shaping active, priority drops |
| `show policy-map interface GigabitEthernet2 input` | Match counters per class (marking working) |
| `show policy-map PM-WAN-QUEUING` | Configured policy structure |
| `show class-map` | Match criteria |
| `show platform hardware qfp active feature qos interface Gi1` (IOS-XE) | Data-plane programming of the policy |
| `show ip nbar protocol-discovery` | Applications seen (if NBAR is used) |

Reading tip: in `show policy-map interface`, the *offered rate* is what arrived,
*drop rate* what was discarded. A priority class with drops means it exceeded
its policed rate under congestion.

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Queuing counters never move on a WAN link | Interface faster than the contracted rate; no congestion seen | Add a parent shaper at the contracted rate |
| All traffic lands in class-default downstream | Markings not set, or overwritten at an untrusted boundary | `show policy-map interface ... input` at the marking point; check trust settings |
| Voice choppy despite LLQ | Priority class too small (policed) or voice not marked EF | Priority class drops; check DSCP with packet capture |
| `service-policy` rejected | Queuing on input, or `bandwidth` + `priority percent` exceeding 100 %, or shaping on input | Read the error; queuing/shaping are output only |
| TCP throughput saw-tooth through provider | Provider polices and drops bursts | Shape to the contracted rate on the enterprise edge |
| Bulk traffic starves | Scavenger or class-default given too little | Adjust `bandwidth remaining percent` |

## Knowledge Check

**Q1.** What DSCP value and PHB are standard for voice bearer traffic?

<details><summary>Answer</summary>

EF (decimal 46), expedited forwarding — placed in an LLQ priority queue.

</details>

**Q2.** What is the decimal value of AF31, and what does the "1" mean?

<details><summary>Answer</summary>

26 (8×3 + 2×1). The second digit is drop precedence: 1 is the lowest drop probability within AF class 3.

</details>

**Q3.** Name two differences between policing and shaping.

<details><summary>Answer</summary>

Policing drops or re-marks excess traffic immediately and adds no delay; shaping buffers excess and sends it later, adding delay. Shaping is outbound only; policing works in either direction.

</details>

**Q4.** Why is a parent shaper needed on a 1 Gbps interface connected to a 50 Mbps WAN service?

<details><summary>Answer</summary>

Without it the interface never congests, so the queuing policy never activates; the provider then drops traffic indiscriminately. The shaper creates congestion at 50 Mbps so the child policy can prioritise.

</details>

**Q5.** What protects other classes from being starved by the LLQ?

<details><summary>Answer</summary>

The priority queue is implicitly policed to its configured rate during congestion.

</details>

**Q6.** Where should the trust boundary normally be?

<details><summary>Answer</summary>

As close to the source as possible — typically the access port, trusting an IP phone's markings but not a PC's.

</details>

**Q7.** In a single-rate three-colour policer, what happens to traffic that exceeds Bc but is within Bc + Be?

<details><summary>Answer</summary>

It takes the exceed action (for example re-mark to a lower class and transmit); traffic beyond Be takes the violate action (usually drop).

</details>

**Q8.** What does WRED do differently with AF21 and AF23 packets?

<details><summary>Answer</summary>

It begins dropping AF23 (high drop precedence) earlier and more aggressively than AF21 as the queue fills.

</details>

**Q9.** Why is CoS alone insufficient for end-to-end QoS?

<details><summary>Answer</summary>

CoS lives in the 802.1Q tag and is lost when a router removes the Layer 2 header; DSCP in the IP header survives across routed hops.

</details>

## Labs

| Lab | Scope | Topics |
|---|---|---|
| [encor-lab-10-01-mqc-dscp-llq-policing-shaping](labs/encor-lab-10-01-mqc-dscp-llq-policing-shaping/README.md) | Exam | MQC classification and DSCP marking, hierarchical shaping with LLQ/CBWFQ/WRED, provider policing |
| [encor-lab-10-02-interpret-qos-predict-and-measure](labs/encor-lab-10-02-interpret-qos-predict-and-measure/README.md) | Exam | Interpreting a policy set: match-all trust, two-rate three-colour policer, HQoS bandwidth arithmetic, prediction worksheet verified with counters |
| [encor-lab-10-03-qos-policy-troubleshooting](labs/encor-lab-10-03-qos-policy-troubleshooting/README.md) | Exam | Five QoS tickets: policy direction, class order, queue DSCP mismatch, shaper units, voice policer sizing |

## References

- RFC 2474, *Definition of the Differentiated Services Field (DS Field)* — <https://www.rfc-editor.org/rfc/rfc2474>
- RFC 3246, *An Expedited Forwarding PHB* — <https://www.rfc-editor.org/rfc/rfc3246>
- RFC 2597, *Assured Forwarding PHB Group* — <https://www.rfc-editor.org/rfc/rfc2597>
- RFC 4594, *Configuration Guidelines for DiffServ Service Classes* — <https://www.rfc-editor.org/rfc/rfc4594>
- Cisco, *QoS: Modular QoS CLI Configuration Guide (IOS XE)* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/qos_mqc/configuration/xe-16/qos-mqc-xe-16-book.html>

## ملخص بالعربية

جودة الخدمة QoS تحدد أي الحزم تمر أولاً عند الازدحام. النموذج المعتمد في المؤسسات هو
DiffServ حيث تُعلَّم الحزم بقيم DSCP (ستة بتات في ترويسة IP) ويطبق كل جهاز سلوكاً محدداً
لكل فئة. قيمة EF (46) للصوت، و AF41 للفيديو التفاعلي، و AF21 للبيانات المهمة، و CS1 للحركة
الأقل أهمية. قيمة CoS في ترويسة 802.1Q تضيع عند أول راوتر، أما DSCP فتبقى من طرف إلى طرف.

حدود الثقة (trust boundary) يجب أن تكون أقرب ما يمكن إلى المصدر، مثل منفذ الوصول الذي يثق
بهاتف IP ولا يثق بالحاسوب.

أدوات QoS: التصنيف (classification) والتعليم (marking) عند الدخول، والـ policing الذي يسقط
أو يعيد تعليم الحركة الزائدة دون تأخير، والـ shaping الذي يخزن الحركة الزائدة ويرسلها لاحقاً
ويعمل باتجاه الخروج فقط. الـ CBWFQ يضمن حداً أدنى من النطاق لكل فئة، والـ LLQ يضيف طابوراً
ذا أولوية مطلقة للصوت مع تقييد تلقائي لمعدله، والـ WRED يسقط الحزم عشوائياً قبل امتلاء
الطابور.

عندما تكون الواجهة أسرع من سرعة خط الـ WAN المتعاقد عليها نستخدم سياسة هرمية: shaper أب
بسرعة الخط وسياسة طوابير ابن. يطلب الامتحان قراءة وتفسير هذه الإعدادات عبر MQC
(`class-map` و `policy-map` و `service-policy`).
