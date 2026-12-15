# Lab 19-01 — QoS Classification and Marking at the Trust Boundary with MQC

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-19-01-classification-marking` |
| Track / Module | CCNA — [19 QoS Fundamentals](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (routers and host emulators) and IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2 — MQC on IOL not verified here). 5 nodes — fits CML-Free. Not for Packet Tracer |
| Exam mapping | CCNA 200-301 v1.1 — 4.7 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Place a QoS trust boundary on the first router of a branch and justify the choice.
- Classify traffic with MQC class-maps using ACLs and DSCP, and explain `match-all` vs `match-any`.
- Mark voice EF (46), call signaling CS3 (24), transactional data AF21 (18) and device management CS2 (16) with policy-maps.
- Re-mark untrusted traffic to Default (0), including traffic that a PC marked EF on its own.
- Verify classification and marking with `show policy-map interface` on the ingress, on the WAN egress and on the far end.
- Generate marked test traffic with IP SLA and decode DSCP/ToS values.

## 2. Scenario

A branch office gets IP phones. The head office voice team requires that every voice
packet leaving the branch carries **EF**, call signaling **CS3**, ERP traffic **AF21**
and SSH management **CS2**; everything else must arrive as **Default**. The WAN team
has found that a popular desktop application marks *all* its traffic EF, so the branch
must not believe markings from PCs.

The access switch is a basic Layer 2 model without QoS features (in the emulator:
IOSvL2), so the branch router R1 becomes the trust boundary: it classifies and marks
on the ingress subinterfaces of the voice VLAN and the data VLAN. Queuing comes in
Lab 19-02 — this lab only decides **who is who**.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Branch edge router, trust boundary | Cisco IOSv 15.9 | 1 |
| HQ | Head-office router: servers on loopbacks, IP SLA responder | Cisco IOSv 15.9 | 1 |
| SW1 | Access switch (Layer 2 only) | Cisco IOSvL2 15.2 | 1 |
| PHONE1 | IP phone emulator (IP SLA udp-jitter, G.711, EF) | Cisco IOSv 15.9 | 1 |
| PC1 | PC emulator that marks all its traffic EF | Cisco IOSv 15.9 | 1 |

Why IOSv as hosts: VPCS cannot set DSCP or generate RTP-like streams. A small IOSv
node can generate a G.711-like stream (`udp-jitter … codec g711ulaw`), TCP connection
attempts (`telnet <ip> <port>`) and marked traffic (an output `set dscp` policy).

Platform notes: MQC marking works on IOSv and on IOS XE (Catalyst 8000V — rename
`Gi0/N` to `GigabitEthernet<N+1>`; throughput is limited until licensed). CML-Free
runs the routers as IOL-XE; MQC on IOL is expected to work but is not verified in this
repository. IOSvL2 does not support QoS — on a real Catalyst access switch the trust
boundary would sit on the phone port (`trust device cisco-phone` / `auto qos voip
cisco-phone` depending on the platform). Packet Tracer is not suitable.

## 4. Topology

```mermaid
flowchart LR
    PHONE1["PHONE1<br/>10.1.20.10<br/>IP SLA EF → 10.0.110.1:16384"] -- "Gi0/0 — Gi0/1 (VLAN 20)" --- SW1
    PC1["PC1<br/>10.1.10.10<br/>marks everything EF"] -- "Gi0/0 — Gi0/2 (VLAN 10)" --- SW1
    SW1["SW1<br/>L2 only, no QoS"] -- "Gi0/0 trunk 10,20 — Gi0/0" --- R1
    R1["R1 — TRUST BOUNDARY<br/>Gi0/0.10 in: IN-DATA-VLAN<br/>Gi0/0.20 in: IN-VOICE-VLAN<br/>Gi0/1 out: WAN-OUT-COUNT"] -- "Gi0/1 .1 — 10.255.1.0/30 — Gi0/0 .2" --- HQ
    HQ["HQ<br/>Gi0/0 in: WAN-IN-COUNT<br/>Lo100 10.0.100.1 files<br/>Lo101 10.0.101.1 ERP<br/>Lo110 10.0.110.1 voice GW"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| R1 | Gi0/0.10 | 10.1.10.1/24 | VLAN 10 DATA gateway, input policy IN-DATA-VLAN |
| R1 | Gi0/0.20 | 10.1.20.1/24 | VLAN 20 VOICE gateway, input policy IN-VOICE-VLAN |
| R1 | Gi0/1 | 10.255.1.1/30 | WAN to HQ, output policy WAN-OUT-COUNT |
| HQ | Gi0/0 | 10.255.1.2/30 | WAN to R1, input policy WAN-IN-COUNT |
| HQ | Loopback100 | 10.0.100.1/24 | File and backup servers |
| HQ | Loopback101 | 10.0.101.1/24 | ERP servers |
| HQ | Loopback110 | 10.0.110.1/24 | Voice gateway (IP SLA responder) |
| PHONE1 | Gi0/0 | 10.1.20.10/24, default route → 10.1.20.1 | IP phone emulator |
| PC1 | Gi0/0 | 10.1.10.10/24, default route → 10.1.10.1 | PC emulator |

Routing is static: R1 `0.0.0.0/0 → 10.255.1.2`, HQ `10.1.0.0/16 → 10.255.1.1`.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports (SW1) | Trust |
|---|---|---|---|---|---|
| 10 | DATA | 10.1.10.0/24 | 10.1.10.1 (R1 Gi0/0.10) | Gi0/2 | Untrusted — R1 re-classifies everything |
| 20 | VOICE | 10.1.20.0/24 | 10.1.20.1 (R1 Gi0/0.20) | Gi0/1 | EF trusted only for RTP ports |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on the trunk Gi0/0 | — |
| 666 | BLACKHOLE | — | — | Gi0/3, Gi1/0–Gi1/3 (shutdown) | — |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| HQ | [configs/final/HQ.cfg](configs/final/HQ.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| PHONE1 | [configs/final/PHONE1.cfg](configs/final/PHONE1.cfg) |
| PC1 | [configs/final/PC1.cfg](configs/final/PC1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Load SW1, HQ, PHONE1 and PC1 from
their final configs; build R1 step by step (start with its interfaces and static route only).

## 8. Implementation Steps

**Task 1 — Connectivity.** Configure R1's subinterfaces, Gi0/1 and the static default
route. From PHONE1 `ping 10.0.110.1` and from PC1 `ping 10.0.101.1` must succeed.
`show ip sla statistics 10` on PHONE1 shows successful udp-jitter operations.

**Task 2 — Count before you change anything.** HQ already counts DSCP values on its
WAN input. Clear the counters, generate traffic from PC1 and look:

```text
HQ#  clear counters GigabitEthernet0/0
PC1# ping 10.0.100.1 repeat 50
PC1# telnet 10.0.101.1 443          ! refused by HQ, but the SYN is classified - Ctrl+Shift+6 x if it hangs
HQ#  show policy-map interface GigabitEthernet0/0 input
```

All PC1 packets arrive at HQ in class `DSCP-EF`: without a trust boundary, the
application's markings would put file transfers in the voice queue of every router on
the path.

**Task 3 — Classify.** On R1 create the four extended ACLs and the class-maps from the
final config. Note the voice class:

```text
class-map match-all VOICE-TRUSTED
 match dscp ef
 match access-group name ACL-RTP
```

`match-all` trusts EF **only** when the packet is also RTP from the voice subnet —
a compromised PC in VLAN 20 sending EF to port 80 does not match. A `match-any`
version would accept either condition.

**Task 4 — Mark.** Create the two policies; the class order matters (first match wins)
and `class class-default` re-marks anything else to 0:

```text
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
 class DEVICE-MGMT
  set dscp cs2
 class class-default
  set dscp default
```

**Task 5 — Apply at the trust boundary.**

```text
interface GigabitEthernet0/0.10
 service-policy input IN-DATA-VLAN
interface GigabitEthernet0/0.20
 service-policy input IN-VOICE-VLAN
```

**Task 6 — Count on the WAN egress.** Create the `DSCP-*` class-maps and the
classification-only policy `WAN-OUT-COUNT` (classes with no action just count) and
apply it `output` on Gi0/1. This is a handy permanent monitoring tool.

**Task 7 — Generate each traffic type and verify.** Clear counters on R1 and HQ, then:

| Source | Command | Expected class on R1 ingress | DSCP at HQ |
|---|---|---|---|
| PHONE1 | Nothing to type: IP SLA 10 sends 1000 G.711-sized packets every 60 s | VOICE-TRUSTED | EF (46) |
| PHONE1 | `telnet 10.0.110.1 5060` | SIGNALING | CS3 (24) |
| PC1 | `telnet 10.0.101.1 443` | ERP | AF21 (18) |
| PC1 | `telnet 10.0.100.1 22` | DEVICE-MGMT | CS2 (16) |
| PC1 | `ping 10.0.100.1 repeat 50` | class-default | Default (0) |
| PHONE1 | `ping 10.0.110.1 repeat 20` | class-default | Default (0) |

Read the counters with `show policy-map interface GigabitEthernet0/0.20 input`,
`show policy-map interface GigabitEthernet0/0.10 input`,
`show policy-map interface GigabitEthernet0/1 output` (R1) and
`show policy-map interface GigabitEthernet0/0 input` (HQ).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show policy-map IN-VOICE-VLAN` / `IN-DATA-VLAN` | R1 | Policies exist with the intended class order and set actions |
| `show policy-map interface Gi0/0.20 input` | R1 | VOICE-TRUSTED packets increase with every IP SLA run; `QoS Set dscp ef Packets marked` |
| `show policy-map interface Gi0/0.10 input` | R1 | ERP and DEVICE-MGMT match only the TCP SYNs to 443/22; pings land in class-default and are marked `default` |
| `show access-lists` | R1 | Hit counters on ACL-RTP, ACL-SIGNALING, ACL-ERP, ACL-DEVICE-MGMT |
| `show policy-map interface Gi0/1 output` | R1 | Only PHONE1's RTP is counted in DSCP-EF; PC1 traffic appears as AF21, CS2 or class-default |
| `show policy-map interface Gi0/0 input` | HQ | Same DSCP distribution arrives at the far end — markings survive the hop |
| `show ip sla statistics 10` | PHONE1 | Operations succeed; RTT and jitter values (no congestion yet) |

## 10. Expected Output

Representative output (counters depend on how much traffic you generated):

```text
R1# show policy-map interface GigabitEthernet0/0.20 input
 GigabitEthernet0/0.20

  Service-policy input: IN-VOICE-VLAN

    Class-map: VOICE-TRUSTED (match-all)
      2000 packets, 400000 bytes
      5 minute offered rate 6000 bps
      Match: dscp ef (46)
      Match: access-group name ACL-RTP
      QoS Set
        dscp ef
          Packets marked 2000

    Class-map: SIGNALING (match-all)
      3 packets, 174 bytes
      5 minute offered rate 0000 bps
      Match: access-group name ACL-SIGNALING
      QoS Set
        dscp cs3
          Packets marked 3

    Class-map: class-default (match-any)
      24 packets, 2616 bytes
      5 minute offered rate 0000 bps, drop rate 0000 bps
      Match: any
      QoS Set
        dscp default
          Packets marked 24
```

```text
HQ# show policy-map interface GigabitEthernet0/0 input
 GigabitEthernet0/0

  Service-policy input: WAN-IN-COUNT

    Class-map: DSCP-EF (match-any)
      2000 packets, 400000 bytes
      5 minute offered rate 6000 bps
      Match: dscp ef (46)

    Class-map: DSCP-CS3 (match-any)
      3 packets, 174 bytes
      Match: dscp cs3 (24)

    Class-map: DSCP-AF21 (match-any)
      3 packets, 174 bytes
      Match: dscp af21 (18)

    Class-map: DSCP-CS2 (match-any)
      3 packets, 174 bytes
      Match: dscp cs2 (16)

    Class-map: class-default (match-any)
      74 packets, 7404 bytes
      Match: any
```

```text
PHONE1# show ip sla statistics 10
IPSLAs Latest Operation Statistics

IPSLA operation id: 10
Type of operation: udp-jitter
        Latest RTT: 3 milliseconds
Latest operation start time: 10:21:00 UTC Tue Dec 15 2026
Latest operation return code: OK
RTT Values:
        Number Of RTT: 1000             RTT Min/Avg/Max: 1/3/11 milliseconds
Jitter Time:
        Number of SD Jitter Samples: 999
        Number of DS Jitter Samples: 999
        Source to Destination Jitter Min/Avg/Max: 0/1/7 milliseconds
        Destination to Source Jitter Min/Avg/Max: 0/1/6 milliseconds
Packet Loss Values:
        Loss Source to Destination: 0
        Source to Destination Loss Periods Number: 0
        Loss Destination to Source: 0
```

## 11. Troubleshooting Scenarios

**Fault A — Voice re-marked to 0 (wrong match logic)**

- *Break it:* on R1 change ACL-RTP to `permit udp 10.1.20.0 0.0.0.255 any range 20000 32767`.
- *Symptoms:* VOICE-TRUSTED stops counting; class-default on Gi0/0.20 grows by 1000 packets per IP SLA run; HQ counts the voice stream as Default.
- *Diagnose:* `show policy-map interface Gi0/0.20 input`; `show access-lists ACL-RTP` (no hits); `show ip sla configuration 10` (destination port 16384).
- *Root cause:* `match-all` needs the ACL **and** DSCP to match; the port range no longer includes 16384, so voice falls through to class-default, which re-marks it.
- *Fix:* restore `range 16384 32767`.

**Fault B — Untrusted EF reaches the WAN**

- *Break it:* on R1 `interface Gi0/0.10` → `no service-policy input IN-DATA-VLAN`.
- *Symptoms:* HQ's DSCP-EF counter grows with every PC1 ping; in Lab 19-02 this traffic would enter the priority queue.
- *Diagnose:* `show policy-map interface Gi0/0.10` returns nothing; `show running-config interface Gi0/0.10`.
- *Fix:* re-apply the input policy. Every untrusted ingress needs a policy whose class-default re-marks to 0.

**Fault C — Policy in the wrong direction**

- *Break it:* move `service-policy input IN-VOICE-VLAN` to `service-policy output IN-VOICE-VLAN` on Gi0/0.20.
- *Symptoms:* the policy shows counters only for traffic **toward** the phones; voice from PHONE1 arrives at HQ still EF (PHONE1 marked it) but signaling arrives as Default (it was never marked CS3).
- *Diagnose:* `show policy-map interface Gi0/0.20` — the heading reads `Service-policy output`.
- *Fix:* marking for traffic entering the network belongs **inbound** at the trust boundary.

**Fault D — Class order hides a class**

- *Break it:* in IN-DATA-VLAN insert a new class matching `ACL-ANY-TCP` (`permit tcp any any`) with `set dscp af11` **before** ERP.
- *Symptoms:* the ERP class counter stays at 0; HQ sees the 443 SYNs as AF11.
- *Diagnose:* `show policy-map IN-DATA-VLAN` — classes are evaluated top-down, first match wins.
- *Fix:* specific classes first, broad classes last (or remove the broad class).

## 12. Final Solution

R1 is the trust boundary. On the voice VLAN it trusts EF only for RTP from the voice
subnet (`match-all dscp ef` + ACL), marks SIP CS3 and re-marks everything else to 0.
On the data VLAN it ignores the PC's markings entirely: ERP (HTTPS to 10.0.101.0/24)
becomes AF21, SSH becomes CS2 and everything else Default. Count-only policies on R1's
WAN egress and HQ's WAN ingress confirm the DSCP distribution end to end.
Configs: [R1](configs/final/R1.cfg) · [HQ](configs/final/HQ.cfg) · [SW1](configs/final/SW1.cfg) ·
[PHONE1](configs/final/PHONE1.cfg) · [PC1](configs/final/PC1.cfg).

| Traffic | Classifier | Marking |
|---|---|---|
| Voice RTP (voice VLAN, UDP 16384–32767, already EF) | `VOICE-TRUSTED` (match-all) | EF 46 |
| SIP signaling (voice VLAN, port 5060) | `SIGNALING` | CS3 24 |
| ERP (data VLAN → 10.0.101.0/24 TCP 443) | `ERP` | AF21 18 |
| SSH (data VLAN, TCP 22) | `DEVICE-MGMT` | CS2 16 |
| Everything else | `class-default` | Default 0 |

## 13. Lessons Learned

- Classification and marking belong at the trust boundary, as close to the source as the hardware allows; everything behind it can then classify by DSCP alone.
- Never trust PC markings; trust phone markings only together with a second check (subnet, ports).
- `match-all` is an AND, `match-any` an OR; class order in a policy-map is first-match.
- Classification-only policies (classes without actions) are a cheap way to see the DSCP mix on any interface.
- Markings change nothing by themselves — they only tell the next hops how to treat the packet. Lab 19-02 adds the queuing.

> **ملاحظة:** التعليم (Marking) لا يحسّن الأداء وحده؛ هو فقط يخبر الأجهزة التالية كيف تعامل الحزمة. التحسين الحقيقي يحدث في الطوابير عند الازدحام.

## 14. Cleanup and Reset

1. Restore any fault (ACL ranges, service-policy direction, class order) or reload the final configs.
2. To remove QoS from R1: `no service-policy input …` on Gi0/0.10 and Gi0/0.20, `no service-policy output WAN-OUT-COUNT` on Gi0/1, then `no policy-map …`, `no class-map …` and the ACLs. On HQ remove `WAN-IN-COUNT`; on PHONE1 `no ip sla 10`; on PC1 remove `APP-MARKS-EVERYTHING-EF`.
3. Full reset: `write erase` and `reload` without saving on all five nodes (SW1 also `delete flash:vlan.dat`).
4. GNS3: delete the project or rebuild it with `python3 tools/gns3_lab.py build ccna/19-qos-fundamentals/labs/ccna-lab-19-01-classification-marking --replace`. CML: Stop → Wipe → Delete.
