# Lab 19-02 — LLQ, CBWFQ and WRED under a Shaper on a Branch WAN Edge

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-19-02-llq-cbwfq-wan-edge` |
| Track / Module | CCNA — [19 QoS Fundamentals](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (routers and host emulators) and IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2 — hierarchical QoS on IOL not verified here). 5 nodes — fits CML-Free. Not for Packet Tracer |
| Exam mapping | CCNA 200-301 v1.1 — 4.7 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Explain why queuing does nothing on an uncongested interface, and create a congestion point with a parent shaper.
- Build a child policy with a strict-priority queue for voice (LLQ), bandwidth guarantees for signaling, ERP and bulk data (CBWFQ), and fair queuing for everything else.
- Enable DSCP-based WRED on TCP-heavy data classes and read its drop statistics.
- Nest the child policy under the shaper (hierarchical QoS) and apply it to the WAN interface — on both ends of the link.
- Measure voice jitter and loss with IP SLA udp-jitter before and after QoS, under a deliberate traffic flood.
- Read every part of `show policy-map interface` for a two-level policy.

## 2. Scenario

The branch from Lab 19-01 now marks its traffic correctly, but users still complain:
calls break up whenever somebody copies files to the head office. The carrier delivers
the WAN on a **gigabit** Ethernet port but the contract is **2 Mb/s**; the carrier
drops anything above that. The branch router never sees congestion on its gigabit
interface, so its queues stay empty and the carrier's equipment decides what is dropped.

The WAN team's requirements:

| Class | DSCP | Treatment on the WAN |
|---|---|---|
| Voice | EF | Strict priority, up to 512 kb/s (three G.711 calls ≈ 265 kb/s plus headroom) |
| Call signaling | CS3 | 5 % guaranteed |
| ERP (critical data) | AF21–23 | 30 % guaranteed, WRED |
| Bulk (file copies, backups) | AF11–13 | 10 % guaranteed, WRED |
| Everything else | Default | Fair queuing on what is left |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Branch WAN edge (marking + shaping + queuing) | Cisco IOSv 15.9 | 1 |
| HQ | Head office: servers, IP SLA responder, mirror policy | Cisco IOSv 15.9 | 1 |
| SW1 | Access switch (Layer 2 only) | Cisco IOSvL2 15.2 | 1 |
| PHONE1 | Three-line IP phone emulator (3 × IP SLA udp-jitter, EF) | Cisco IOSv 15.9 | 1 |
| PC1 | Traffic generator (ERP and bulk floods) | Cisco IOSv 15.9 | 1 |

Platform notes: IOSv runs the full MQC feature set used here (shaping, LLQ, CBWFQ,
WRED) in software. Rates and delays in an emulator are approximate — compare
**before/after** values, not absolute ones. Catalyst 8000V is a good alternative for
R1/HQ (interface `GigabitEthernet2` instead of `Gi0/1`); its unlicensed throughput
limit does not matter at 2 Mb/s. CML-Free runs the routers as IOL-XE (not verified
for hierarchical QoS in this repository). IOSvL2 has no QoS.

## 4. Topology

```mermaid
flowchart LR
    PHONE1["PHONE1 10.1.20.10<br/>3 × G.711 probes (EF)"] -- "Gi0/0 — Gi0/1 VLAN 20" --- SW1
    PC1["PC1 10.1.10.10<br/>ERP + bulk floods"] -- "Gi0/0 — Gi0/2 VLAN 10" --- SW1
    SW1["SW1"] -- "Gi0/0 trunk — Gi0/0" --- R1
    R1["R1<br/>in: marking per VLAN<br/>Gi0/1 out: WAN-PARENT<br/>shape 2 Mb/s → WAN-CHILD (LLQ)"] -- "Gi0/1 .1 — 10.255.1.0/30<br/>1 Gb/s port, 2 Mb/s contract — Gi0/0 .2" --- HQ
    HQ["HQ<br/>Gi0/0 out: HQ-WAN-PARENT<br/>Lo100 files · Lo101 ERP<br/>Lo110 voice GW (responder)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | QoS policy | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.1.10.1/24 | input IN-DATA-VLAN | VLAN 10 DATA |
| R1 | Gi0/0.20 | 10.1.20.1/24 | input IN-VOICE-VLAN | VLAN 20 VOICE |
| R1 | Gi0/1 | 10.255.1.1/30 | output WAN-PARENT | WAN to HQ |
| HQ | Gi0/0 | 10.255.1.2/30 | output HQ-WAN-PARENT | WAN to R1 |
| HQ | Loopback100 / 101 / 110 | 10.0.100.1/24 / 10.0.101.1/24 / 10.0.110.1/24 | — | Files (bulk) / ERP / voice gateway |
| PHONE1 | Gi0/0 | 10.1.20.10/24, default → 10.1.20.1 | — | IP SLA 10/11/12 to 10.0.110.1 UDP 16384/16386/16388 |
| PC1 | Gi0/0 | 10.1.10.10/24, default → 10.1.10.1 | — | Traffic generator |

Static routing: R1 default → 10.255.1.2; HQ 10.1.0.0/16 → 10.255.1.1.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports (SW1) |
|---|---|---|---|---|
| 10 | DATA | 10.1.10.0/24 | 10.1.10.1 | Gi0/2 (PC1) |
| 20 | VOICE | 10.1.20.0/24 | 10.1.20.1 | Gi0/1 (PHONE1) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on trunk Gi0/0 |
| 666 | BLACKHOLE | — | — | Gi0/3, Gi1/0–Gi1/3 (shutdown) |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| HQ | [configs/final/HQ.cfg](configs/final/HQ.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| PHONE1 | [configs/final/PHONE1.cfg](configs/final/PHONE1.cfg) |
| PC1 | [configs/final/PC1.cfg](configs/final/PC1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Load SW1, PHONE1 and PC1 from their
final configs. On R1 and HQ start with interfaces, routes, ACLs and the ingress
marking (R1) — leave out all `WAN-*` / `HQ-WAN-*` policies.

## 8. Implementation Steps

**Task 1 — Baseline without congestion.** Wait for two IP SLA cycles (60 s) and record
`show ip sla statistics 10` on PHONE1: RTT, jitter and loss should be low.

**Task 2 — Simulate the carrier contract without QoS.** Apply a plain shaper on R1
(this models the 2 Mb/s bottleneck with FIFO behaviour):

```text
policy-map SHAPE-ONLY
 class class-default
  shape average 2000000 20000
interface GigabitEthernet0/1
 service-policy output SHAPE-ONLY
```

Start a bulk flood on the PC1 console and an ERP flood in a second session
(`telnet 10.1.10.10` from R1, log in as `netadmin`):

```text
PC1# ping 10.0.100.1 size 1400 repeat 1000000 timeout 0
PC1# ping 10.0.101.1 size 1400 repeat 1000000 timeout 0      ! second session
```

After 60 s read `show ip sla statistics 10` again: jitter rises and the probes lose
packets, because voice waits in the same queue as 1400-byte bulk packets. If your
emulator cannot generate more than 2 Mb/s, lower the shaper to 1 Mb/s for the whole lab.
Stop the floods (Ctrl+Shift+6) and remove `SHAPE-ONLY`.

**Task 3 — Egress classes.** On R1 create class-maps that match **DSCP only** (the
ingress policy already marked everything):

```text
class-map match-any VOICE
 match dscp ef
class-map match-any CALL-SIGNALING
 match dscp cs3
class-map match-any CRITICAL-DATA
 match dscp af21 af22 af23
class-map match-any BULK
 match dscp af11 af12 af13
```

**Task 4 — Child queuing policy (LLQ + CBWFQ + WRED).**

```text
policy-map WAN-CHILD
 class VOICE
  priority 512                       ! strict priority, policed to 512 kb/s during congestion
 class CALL-SIGNALING
  bandwidth percent 5
 class CRITICAL-DATA
  bandwidth percent 30
  random-detect dscp-based
 class BULK
  bandwidth percent 10
  random-detect dscp-based
 class class-default
  fair-queue
```

Total explicit reservations: 512 kb/s (25.6 %) + 45 % = 70.6 % of the 2 Mb/s parent,
inside the 75 % `max-reserved-bandwidth` limit that classic IOS enforces on many releases.

**Task 5 — Parent shaper.** The percentages of the child are relative to the parent's rate:

```text
policy-map WAN-PARENT
 class class-default
  shape average 2000000 20000        ! CIR 2 Mb/s, Bc 20 000 bits -> Tc 10 ms
  service-policy WAN-CHILD
interface GigabitEthernet0/1
 bandwidth 2000
 service-policy output WAN-PARENT
```

**Task 6 — Mirror policy at HQ.** Echo replies and IP SLA responses come back over the
same 2 Mb/s contract. Configure `HQ-WAN-CHILD` and `HQ-WAN-PARENT` from the HQ final
config: HQ classifies **by source address** (and sets DSCP at the same time) because
reply packets do not reliably carry the request's marking.

**Task 7 — Repeat the flood.** Restart both floods, wait 60 s and compare
`show ip sla statistics 10` with Task 2. Then read `show policy-map interface
GigabitEthernet0/1 output` on R1 and identify: the shaper's target rate, drops in BULK
and CRITICAL-DATA, zero `b/w exceed drops` in VOICE, and WRED random vs tail drops.

**Task 8 — Bandwidth sharing.** Stop the ERP flood only. Bulk now uses far more than
its 10 % — CBWFQ guarantees are **minimums**; unused bandwidth is shared. Restart the
ERP flood and watch the bulk class's offered vs output rate fall again.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show policy-map WAN-CHILD` | R1 | Classes, priority rate, bandwidth percentages, WRED enabled |
| `show policy-map interface Gi0/1 output` | R1 | Parent: `shape (average) cir 2000000, bc 20000`, `target shape rate 2000000`; child: per-class packets, drops, queue depth |
| `show policy-map interface Gi0/1 output class VOICE` | R1 | `Priority: 512 kbps … b/w exceed drops: 0` during the flood |
| `show policy-map interface Gi0/1 output class BULK` | R1 | WRED table for AF11: random drops before tail drops |
| `show ip sla statistics 10` (and 11, 12) | PHONE1 | Jitter and loss under flood: low with LLQ, high with SHAPE-ONLY |
| `show policy-map interface Gi0/0 output` | HQ | Return direction: VOICE-RETURN in the priority queue, BULK-RETURN dropping |
| `show interfaces Gi0/1 \| include Queueing\|drops` | R1 | `Queueing strategy: Class-based queueing`, output drops counted |

## 10. Expected Output

Representative output during a flood (all counters and rates vary):

```text
R1# show policy-map interface GigabitEthernet0/1 output
 GigabitEthernet0/1

  Service-policy output: WAN-PARENT

    Class-map: class-default (match-any)
      96410 packets, 128844120 bytes
      30 second offered rate 6210000 bps, drop rate 4180000 bps
      Match: any
      Queueing
      queue limit 64 packets
      (queue depth/total drops/no-buffer drops) 61/64012/0
      (pkts output/bytes output) 32398/43120940
      shape (average) cir 2000000, bc 20000, be 20000
      target shape rate 2000000

      Service-policy : WAN-CHILD

        queue stats for all priority classes:
          Queueing
          queue limit 64 packets
          (queue depth/total drops/no-buffer drops) 0/0/0
          (pkts output/bytes output) 6000/1200000

        Class-map: VOICE (match-any)
          6000 packets, 1200000 bytes
          30 second offered rate 79000 bps, drop rate 0000 bps
          Match: dscp ef (46)
          Priority: 512 kbps, burst bytes 12800, b/w exceed drops: 0

        Class-map: CALL-SIGNALING (match-any)
          0 packets, 0 bytes
          Match: dscp cs3 (24)
          Queueing
          bandwidth 5% (100 kbps)

        Class-map: CRITICAL-DATA (match-any)
          45120 packets, 64250880 bytes
          30 second offered rate 3020000 bps, drop rate 2180000 bps
          Match: dscp af21 (18) af22 (20) af23 (22)
          Queueing
          queue limit 64 packets
          (queue depth/total drops/no-buffer drops) 35/31840/0
          (pkts output/bytes output) 13280/18910720
          bandwidth 30% (600 kbps)
            Exp-weight-constant: 9 (1/512)
            Mean queue depth: 33 packets
            dscp     Transmitted       Random drop      Tail drop     Minimum  Maximum  Mark
                     pkts/bytes        pkts/bytes       pkts/bytes    thresh   thresh   prob
            af21   13280/18910720   24410/34759840    7430/10580320    32       40    1/10

        Class-map: BULK (match-any)
          45210 packets, 64379040 bytes
          30 second offered rate 3090000 bps, drop rate 2000000 bps
          Match: dscp af11 (10) af12 (12) af13 (14)
          Queueing
          bandwidth 10% (200 kbps)
          ...

        Class-map: class-default (match-any)
          80 packets, 7440 bytes
          Match: any
          Queueing
          Fair-queue: per-flow queue limit 16 packets
```

Voice probe, SHAPE-ONLY (Task 2) vs WAN-PARENT (Task 7):

```text
PHONE1# show ip sla statistics 10 | include Jitter Min|Loss Source|Loss Destination
        Source to Destination Jitter Min/Avg/Max: 0/38/112 milliseconds     <- Task 2, FIFO
        Loss Source to Destination: 87
        Loss Destination to Source: 64

        Source to Destination Jitter Min/Avg/Max: 0/2/9 milliseconds        <- Task 7, LLQ
        Loss Source to Destination: 0
        Loss Destination to Source: 0
```

The bulk and ERP classes share what voice leaves in roughly the ratio of their
guarantees plus the remaining bandwidth; the exact split depends on the IOS scheduler.

## 11. Troubleshooting Scenarios

**Fault A — Policy never engages**

- *Break it:* on R1 apply `service-policy output WAN-CHILD` directly to Gi0/1 instead of WAN-PARENT.
- *Symptoms:* during the flood, IP SLA loss and jitter are as bad as in Task 2 (if the carrier/HQ shaper is the bottleneck) or the flood is simply carried at gigabit speed; `show policy-map interface` shows no drops and queue depth 0 in every class.
- *Diagnose:* there is no `shape` line; `show interfaces Gi0/1` shows no output drops — the 1 Gb/s interface is never congested.
- *Fix:* queue **inside a shaper** at the contracted rate (`WAN-PARENT`).

**Fault B — Voice dropped by its own priority queue**

- *Break it:* change `priority 512` to `priority 64` in WAN-CHILD.
- *Symptoms:* under flood, the VOICE class shows `b/w exceed drops` increasing; IP SLA loss rises although voice is in the priority queue. Without the flood there is no loss.
- *Diagnose:* compare the VOICE offered rate (≈ 80 kb/s per active probe on the wire, more with all three) with 64 kb/s.
- *Root cause:* LLQ polices the priority class to its configured rate **only during congestion**.
- *Fix:* size the priority queue for the real call count (here 512 kb/s).

**Fault C — Reservations above the limit**

- *Break it:* set CRITICAL-DATA to `bandwidth percent 60`.
- *Symptoms:* when the policy is attached (or re-attached), IOS rejects it with a message that the bandwidth exceeds the available/reservable bandwidth; the interface ends up without a policy.
- *Diagnose:* the console error; `show policy-map interface Gi0/1` empty.
- *Fix:* keep `priority` + `bandwidth` within the reservable share (or use `bandwidth remaining percent` for data classes).

**Fault D — Return direction forgotten**

- *Break it:* on HQ `interface Gi0/0` → `no service-policy output HQ-WAN-PARENT`.
- *Symptoms:* `Loss Destination to Source` and destination-to-source jitter rise while source-to-destination values stay good; R1's counters look perfect.
- *Diagnose:* IP SLA separates both directions — the problem is on the far end's egress.
- *Fix:* QoS must be applied on the egress of **both** ends of a congested link.

## 12. Final Solution

R1 marks traffic on ingress (as in Lab 19-01, with bulk = AF11) and shapes its WAN
egress to 2 Mb/s with Bc 20 000 bits (Tc 10 ms). Inside the shaper, WAN-CHILD gives
EF a 512 kb/s strict-priority queue, guarantees 5 % to CS3, 30 % to AF2x and 10 % to
AF1x (both with DSCP-based WRED) and fair-queues the rest. HQ applies the same
structure in the opposite direction, classifying by source address.
Configs: [R1](configs/final/R1.cfg) · [HQ](configs/final/HQ.cfg) · [SW1](configs/final/SW1.cfg) ·
[PHONE1](configs/final/PHONE1.cfg) · [PC1](configs/final/PC1.cfg).

## 13. Lessons Learned

- Queuing needs congestion. On a sub-rate service, create the congestion point yourself with a shaper at the contracted rate.
- LLQ = CBWFQ + one strict-priority queue; the priority queue is policed during congestion, so size it for the real voice load.
- CBWFQ values are guarantees (minimums), not caps; unused bandwidth is shared.
- WRED belongs on TCP classes; it trades a few early drops for smoother aggregate throughput.
- QoS is per hop and per direction: configure both ends of every congested link.
- Emulators are good for counters and relative comparisons, not for absolute delay numbers.

> **ملاحظة:** الطابور ذو الأولوية (LLQ) يُحدّ بالسرعة المضبوطة أثناء الازدحام فقط؛ إذا كانت قيمة `priority` أقل من حجم المكالمات الفعلي فستُحذف حزم الصوت رغم أنها في طابور الأولوية.

## 14. Cleanup and Reset

1. Stop every running flood (Ctrl+Shift+6 on each PC1 session) and close the extra Telnet session.
2. Restore any fault (priority rate, bandwidth percentages, HQ policy) or reload the final configs.
3. To remove QoS: `no service-policy output WAN-PARENT` (R1 Gi0/1), `no service-policy output HQ-WAN-PARENT` (HQ Gi0/0), then the policy-maps (`no policy-map WAN-PARENT` before `WAN-CHILD`), class-maps and ACLs; on PHONE1 `no ip sla 10`, `no ip sla 11`, `no ip sla 12`.
4. Full reset: `write erase` and `reload` without saving on all five nodes (SW1 also `delete flash:vlan.dat`). GNS3: rebuild with `python3 tools/gns3_lab.py build ccna/19-qos-fundamentals/labs/ccna-lab-19-02-llq-cbwfq-wan-edge --replace`; CML: Stop → Wipe → Delete.
