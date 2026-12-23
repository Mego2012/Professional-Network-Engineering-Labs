# Lab 10-01 — MQC Classification and DSCP Marking, Hierarchical LLQ Shaping and Policing

**Scope:** Exam — ENCOR 350-401 v1.2 (Architecture: interpret wired QoS configurations — QoS components and QoS policy)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-10-01-mqc-dscp-llq-policing-shaping` |
| Track / Module | CCNP ENCOR — [10 Quality of Service](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Image | Cisco Catalyst 8000V (IOS-XE 17.x) for R1 and ISP1; Linux hosts with `iperf3` (or VPCS for reachability only) |
| Requirements | See lab.yaml `requirements`: Cisco Catalyst 8000V 17.x (CML reference platform; GNS3/EVE-NG need a legally obtained image); Linux hosts with iperf3 (Alpine/Ubuntu, free) - VPCS works for reachability only |
| Exam mapping | ENCOR 350-401 v1.2 — Architecture: interpret wired QoS configurations (components, policy) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Classify branch traffic with ACLs and mark it with DSCP at the LAN ingress (trust boundary).
- Build a hierarchical egress policy on the WAN: a 50 Mbps parent shaper with a child LLQ/CBWFQ/WRED queuing policy.
- Configure a provider-side single-rate policer on the same 50 Mbps contract.
- Read `show policy-map interface` output and explain matches, drops and shaping activity.
- Demonstrate why shaping on the enterprise side gives better results than relying on the provider's policer.

## 2. Scenario

A branch office buys a 50 Mbps Ethernet WAN service delivered on a 1 Gbps port.
The provider (ISP1) polices the customer to 50 Mbps at ingress and drops the
excess. Users complain that calls break up whenever someone downloads large
files. The branch router R1 must mark traffic at the LAN edge, then shape to the
contracted rate on the WAN interface and give voice strict priority, video and
business-critical traffic guaranteed shares, and scavenger traffic only what is
left.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Branch CE router — marking, HQoS shaping | Catalyst 8000V 17.x | 1 |
| ISP1 | Provider PE — ingress policer, routes to HQ servers | Catalyst 8000V 17.x | 1 |
| PC1 | Branch user (data, video, scavenger tests) | Linux + iperf3 | 1 |
| PHONE1 | Simulated IP phone / voice VLAN host | Linux + iperf3 (UDP) | 1 |
| SRV1 | HQ server, iperf3 server | Linux + iperf3 | 1 |

Catalyst 8000V interface names are `GigabitEthernet1`–`GigabitEthernet3`. Make
sure the platform throughput level is above 50 Mbps (`show platform hardware
throughput level`); otherwise the platform's licence-based rate limiter, not
your policy, becomes the bottleneck.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11"] -- "Gi2 10.1.10.0/24<br/>input PM-MARK-DATA" --- R1
    PHONE1["PHONE1<br/>10.1.20.11"] -- "Gi3 10.1.20.0/24<br/>input PM-MARK-VOICE" --- R1
    R1["R1 (CE)<br/>Lo0 10.1.0.1"] -- "Gi1 — Gi1<br/>10.255.1.0/30<br/>R1 out: PM-WAN-SHAPE-50M<br/>ISP1 in: PM-POLICE-50M" --- ISP1["ISP1 (PE)<br/>Lo0 10.0.0.254"]
    ISP1 -- "Gi2 10.0.100.0/24" --- SRV1["SRV1<br/>10.0.100.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Policy |
|---|---|---|---|
| R1 | Lo0 | 10.1.0.1/32 | — |
| R1 | Gi1 | 10.255.1.1/30 | `service-policy output PM-WAN-SHAPE-50M` |
| R1 | Gi2 | 10.1.10.1/24 | `service-policy input PM-MARK-DATA` |
| R1 | Gi3 | 10.1.20.1/24 | `service-policy input PM-MARK-VOICE` |
| ISP1 | Lo0 | 10.0.0.254/32 | — |
| ISP1 | Gi1 | 10.255.1.2/30 | `service-policy input PM-POLICE-50M` |
| ISP1 | Gi2 | 10.0.100.1/24 | — |
| PC1 | eth0 | 10.1.10.11/24, gw 10.1.10.1 | — |
| PHONE1 | eth0 | 10.1.20.11/24, gw 10.1.20.1 | — |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | — |

Routing is static: R1 has a default route to 10.255.1.2; ISP1 has 10.1.0.0/16 via 10.255.1.1.

**Traffic classes**

| Class | Match (at R1 ingress) | DSCP set | WAN egress treatment |
|---|---|---|---|
| VOICE | Gi3: UDP 16384–32767 (RTP) | EF (46) | `priority percent 20` (LLQ) |
| SIGNALING | Gi3: TCP/UDP 5060–5061 (SIP) | CS3 (24) | `bandwidth remaining percent 5` |
| VIDEO | Gi2: UDP 50000–50059 (conferencing media, example range) | AF41 (34) | `bandwidth remaining percent 30` |
| CRITICAL-DATA | Gi2: TCP 443 and 1433 to 10.0.100.0/24 | AF21 (18) | `bandwidth remaining percent 25`, WRED |
| SCAVENGER | Gi2: TCP/UDP 6881–6889 (peer-to-peer) | CS1 (8) | `bandwidth remaining percent 5` |
| class-default | everything else | DF (0) | `bandwidth remaining percent 35`, fair-queue, WRED |

## 6. VLAN Table

Not applicable — each branch segment is a routed Catalyst 8000V interface. In a
real branch Gi2/Gi3 would be the data and voice VLANs on an access switch with
the phone trusted at the access port.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP1 | [configs/final/ISP1.cfg](configs/final/ISP1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing and static routing** (see final configs). Verify that
PC1 and PHONE1 can reach SRV1.

**Task 2 — Baseline without QoS on R1, with the provider policer on ISP1**

```text
policy-map PM-POLICE-50M
 class class-default
  police cir 50000000 bc 1562500
   conform-action transmit
   exceed-action drop
interface GigabitEthernet1
 service-policy input PM-POLICE-50M
```

Bc = 50,000,000 bit/s × 0.25 s ÷ 8 = 1,562,500 bytes. Run a voice-like UDP stream
from PHONE1 (`iperf3 -c 10.0.100.10 -u -b 2M -l 200 --dscp 46`) together with a
bulk TCP transfer from PC1 (`iperf3 -c 10.0.100.10 -P 8 -t 60`). Observe voice loss
and jitter in the iperf3 UDP report: the policer drops indiscriminately.

**Task 3 — Ingress marking on R1 (trust boundary)**

```text
ip access-list extended ACL-VOICE-RTP
 permit udp 10.1.20.0 0.0.0.255 any range 16384 32767
class-map match-any CM-VOICE-IN
 match access-group name ACL-VOICE-RTP
policy-map PM-MARK-VOICE
 class CM-VOICE-IN
  set dscp ef
 class CM-SIGNALING-IN
  set dscp cs3
 class class-default
  set dscp default
interface GigabitEthernet3
 service-policy input PM-MARK-VOICE
```

The data-side policy `PM-MARK-DATA` on Gi2 follows the same pattern for VIDEO,
CRITICAL-DATA and SCAVENGER and re-marks everything else to DF, so a PC cannot
claim EF for itself.

**Task 4 — Child queuing policy**

```text
policy-map PM-WAN-QUEUING
 class CM-VOICE
  priority percent 20
 class CM-SIGNALING
  bandwidth remaining percent 5
 class CM-VIDEO
  bandwidth remaining percent 30
 class CM-CRITICAL
  bandwidth remaining percent 25
  random-detect dscp-based
 class CM-SCAVENGER
  bandwidth remaining percent 5
 class class-default
  bandwidth remaining percent 35
  fair-queue
  random-detect dscp-based
```

`priority percent 20` = 10 Mbps of the 50 Mbps shaped rate. The `bandwidth
remaining` shares divide what is left after the priority queue.

**Task 5 — Parent shaper and attachment**

```text
policy-map PM-WAN-SHAPE-50M
 class class-default
  shape average 50000000
  service-policy PM-WAN-QUEUING
interface GigabitEthernet1
 service-policy output PM-WAN-SHAPE-50M
```

Repeat the test from Task 2: voice loss should disappear; bulk TCP is delayed in
R1's queues instead of being dropped by ISP1.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show policy-map interface GigabitEthernet3 input` | R1 | CM-VOICE-IN matches increase while PHONE1 streams |
| `show policy-map interface GigabitEthernet2 input` | R1 | Bulk TCP lands in class-default (re-marked DF); TCP 443 to SRV1 in CM-CRITICAL-IN |
| `show policy-map interface GigabitEthernet1 output` | R1 | Parent shaper "Shape active", child classes show matches; CM-VOICE has no or minimal drops; class-default shows queueing and WRED drops |
| `show policy-map interface GigabitEthernet1 input` | ISP1 | Exceeded (dropped) packets fall dramatically once R1 shapes |
| `show policy-map PM-WAN-SHAPE-50M` | R1 | Hierarchy: parent shaper → child PM-WAN-QUEUING |
| Packet capture on ISP1 Gi1 or SRV1 | — | DSCP 46 on voice packets, 18 on HTTPS to SRV1, 0 on bulk |
| iperf3 UDP report on PHONE1 | — | Loss < 1 %, low jitter under load |

## 10. Expected Output

Representative output (counters depend on the traffic you generate):

```text
R1# show policy-map interface GigabitEthernet1 output
 GigabitEthernet1

  Service-policy output: PM-WAN-SHAPE-50M

    Class-map: class-default (match-any)
      1874402 packets, 2310558731 bytes
      30 second offered rate 61238000 bps, drop rate 11054000 bps
      Match: any
      Queueing
      queue limit 208 packets
      (queue depth/total drops/no-buffer drops) 182/141220/0
      shape (average) cir 50000000, bc 200000, be 200000
      target shape rate 50000000

      Service-policy : PM-WAN-QUEUING

        queue stats for all priority classes:
          Queueing
          priority level 1
          queue limit 512 packets
          (queue depth/total drops/no-buffer drops) 0/0/0
          (pkts output/bytes output) 37455/8615065

        Class-map: CM-VOICE (match-any)
          37455 packets, 8615065 bytes
          30 second offered rate 2101000 bps, drop rate 0000 bps
          Match:  dscp ef (46)
          Priority: 20% (10000 kbps), burst bytes 250000, b/w exceed drops: 0

        Class-map: CM-CRITICAL (match-any)
          84311 packets, 109604300 bytes
          30 second offered rate 9800000 bps, drop rate 0000 bps
          Match:  dscp af21 (18)
          Queueing
          bandwidth remaining 25%
          Exp-weight-constant: 9 (1/512)
          Mean queue depth: 3 packets

        Class-map: class-default (match-any)
          1752636 packets, 2192339366 bytes
          30 second offered rate 49337000 bps, drop rate 11054000 bps
          Match: any
          Queueing
          bandwidth remaining 35%
          Fair-queue: per-flow queue limit 16 packets
          (queue depth/total drops/no-buffer drops/flowdrops) 179/141220/0/96002
```

```text
ISP1# show policy-map interface GigabitEthernet1 input
 GigabitEthernet1
  Service-policy input: PM-POLICE-50M
    Class-map: class-default (match-any)
      1733287 packets, 2101893004 bytes
      30 second offered rate 49920000 bps, drop rate 0000 bps
      Match: any
      police:
          cir 50000000 bps, bc 1562500 bytes
        conformed 1733102 packets, 2101671117 bytes; actions:
          transmit
        exceeded 185 packets, 221887 bytes; actions:
          drop
```

## 11. Troubleshooting Scenarios

**Fault A — Queuing without a parent shaper**

- *Break it:* on R1 `interface Gi1` → `no service-policy output PM-WAN-SHAPE-50M`, then `service-policy output PM-WAN-QUEUING`.
- *Symptoms:* voice loss returns; on R1 every child class shows offered rate with zero queue depth, while ISP1's policer shows large exceed drops.
- *Diagnose:* `show policy-map interface Gi1 output` — no "Shape active", queues empty; the 1 Gbps interface never congests at 50 Mbps.
- *Root cause:* queuing only acts when the interface (or a shaper) is congested.
- *Fix:* re-apply the hierarchical policy `PM-WAN-SHAPE-50M`.

**Fault B — Marking policy applied in the wrong direction**

- *Break it:* on R1 `interface Gi3` → `no service-policy input PM-MARK-VOICE`, `service-policy output PM-MARK-VOICE`.
- *Symptoms:* voice arrives at Gi1 with DSCP 0 (unless the host marked it itself) and lands in class-default; CM-VOICE counters on Gi1 stop increasing.
- *Diagnose:* `show policy-map interface Gi3 input` — no policy; output policy matches only traffic going *towards* the phone.
- *Fix:* apply the marking policy inbound on the LAN interface.

**Fault C — Untrusted host self-marking**

- *Break it:* temporarily remove the `class class-default` / `set dscp default` from PM-MARK-DATA and run `iperf3 --dscp 46` from PC1.
- *Symptoms:* PC1 bulk traffic is treated as voice, fills the priority queue, and priority-class drops appear (`b/w exceed drops`) while real voice suffers.
- *Diagnose:* CM-VOICE offered rate far above the expected 2 Mbps; capture shows DSCP 46 from 10.1.10.11.
- *Root cause:* the trust boundary was not enforced on the data segment.
- *Fix:* restore the default re-mark in PM-MARK-DATA (and only trust voice from the voice segment).

**Fault D — Bandwidth allocation rejected**

- *Break it:* in PM-WAN-QUEUING change CM-VIDEO to `bandwidth percent 90`.
- *Symptoms:* IOS-XE refuses the change with an error about mixing `bandwidth percent` and `bandwidth remaining percent` in the same policy, or about exceeding available bandwidth; the old policy remains attached.
- *Diagnose:* read the console error; `show policy-map PM-WAN-QUEUING`.
- *Fix:* keep all non-priority classes on `bandwidth remaining percent` and keep the total at or below 100 %.

## 12. Final Solution

R1 marks traffic at its LAN interfaces (EF and CS3 from the voice segment; AF41,
AF21, CS1 or DF from the data segment), then shapes the WAN egress to 50 Mbps
with a child policy that gives voice a 10 Mbps LLQ, divides the remaining
bandwidth 5/30/25/5/35 between signalling, video, critical data, scavenger and
default, and applies DSCP-based WRED to the TCP-heavy classes. ISP1 polices the
contract at 50 Mbps and now rarely drops. Configs: [R1](configs/final/R1.cfg) ·
[ISP1](configs/final/ISP1.cfg).

## 13. Lessons Learned

- Mark once, at the trust boundary; everything downstream classifies on DSCP.
- Queuing does nothing without congestion — shape to the contracted rate on sub-rate services.
- Policing drops, shaping delays; the enterprise should shape so the provider's policer has nothing to drop.
- Keep the LLQ small (≤ 33 %) and protect it from self-marked traffic.
- `show policy-map interface` is the single most important QoS verification command — learn to read offered rate, drops and queue depth per class.

> **ملاحظة:** طابور الأولوية (LLQ) يُقيَّد تلقائياً بمعدله أثناء الازدحام، لذلك إذا وصلت حركة غير صوتية بعلامة EF فإنها ستزاحم الصوت الحقيقي.

## 14. Cleanup and Reset

1. Delete the GNS3/CML project, or on R1 remove `service-policy` statements from Gi1, Gi2 and Gi3 and then the policy-maps and class-maps (`no policy-map PM-WAN-SHAPE-50M` etc.).
2. On ISP1 remove `service-policy input PM-POLICE-50M` from Gi1 and the policy-map.
3. Stop `iperf3 -s` on SRV1 and any client loops on PC1/PHONE1 (`pkill iperf3`).
4. Run `clear counters` and `clear policy-map counters` (where supported) before repeating the lab so counters start from zero.
