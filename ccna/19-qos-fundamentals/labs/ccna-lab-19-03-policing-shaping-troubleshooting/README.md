# Lab 19-03 — Policing vs Shaping on a Sub-Rate WAN and QoS Troubleshooting

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-19-03-policing-shaping-troubleshooting` |
| Track / Module | CCNA — [19 QoS Fundamentals](../../README.md) |
| Level | 3 Advanced — policing/shaping analysis and multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 for all five nodes (CML reference image; CML-Free uses IOL-XE — policing/HQoS on IOL not verified here). 5 nodes — fits CML-Free. Not for Packet Tracer |
| Exam mapping | CCNA 200-301 v1.1 — 4.7 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Observe a provider **policer** (CIR 2 Mb/s, Bc 25 000 bytes) dropping unshaped customer traffic, and read its conform/exceed counters.
- Compare it with a customer **shaper** (CIR 1.9 Mb/s, Bc 19 000 bits, Tc 10 ms) that moves congestion — and the drop decisions — onto the customer router.
- Use a policer as a marking tool: bulk traffic above 1 Mb/s is marked down from AF11 to AF13 and dropped first by WRED.
- Troubleshoot four QoS faults from symptoms and `show policy-map interface` counters: an untrusted EF flow, voice that is never classified, a wrong shaper rate and an undersized LLQ.
- Explain why voice loss can occur on a link where your own router shows no drops.

## 2. Scenario

The branch has moved to a new carrier. The carrier hands over a gigabit Ethernet port
but sells **2 Mb/s** and enforces it with an ingress **policer** on its PE router:
everything above the contract is dropped, regardless of DSCP. A consultant configured
the branch router R1 before leaving; since then:

| Alert | Detail |
|---|---|
| A1 | Calls from PHONE1 are choppy whenever PC1 is busy. |
| A2 | The head-office voice team says branch voice arrives marked **Default**, not EF. |
| A3 | The carrier's portal shows heavy policer drops on the branch port; R1 shows almost no drops. |
| A4 | Even with little data traffic, three simultaneous calls lose packets. |

PC1 runs an application that marks **all** its traffic EF (simulated by an output
policy on PC1). The design for R1 is the one from Lab 19-02, adapted to routed ports:
trust EF only for RTP from the phone subnet, re-mark everything from the PC port,
shape to just below the contract and queue with LLQ inside the shaper.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Branch CE: trust boundary, policer markdown, shaper + LLQ | Cisco IOSv 15.9 | 1 |
| PE | Provider edge: 2 Mb/s ingress policer per customer port | Cisco IOSv 15.9 | 1 |
| HQ | Head-office CE: servers, IP SLA responder, shaper + LLQ | Cisco IOSv 15.9 | 1 |
| PHONE1 | Three-line IP phone emulator (IP SLA udp-jitter, EF) | Cisco IOSv 15.9 | 1 |
| PC1 | PC emulator: marks everything EF, generates floods | Cisco IOSv 15.9 | 1 |

There is no switch: PHONE1 and PC1 sit on routed ports of R1, which keeps the lab at
five nodes (CML-Free). Platform notes: IOSv runs policing, shaping, LLQ and WRED in
software; emulator rates are approximate — compare counters and before/after values.
Catalyst 8000V is a full-featured alternative for R1, PE and HQ. On CML-Free the nodes
run as IOL-XE, which is expected but not verified to support every command used here.
On real Catalyst access switches the trust boundary would be the phone port itself.

## 4. Topology

```mermaid
flowchart LR
    PHONE1["PHONE1 10.1.20.10<br/>3 × G.711 probes (EF)"] -- "Gi0/0 — Gi0/2 .1<br/>10.1.20.0/24" --- R1
    PC1["PC1 10.1.10.10<br/>marks all traffic EF"] -- "Gi0/0 — Gi0/3 .1<br/>10.1.10.0/24" --- R1
    R1["R1 (CE)<br/>Gi0/2 in: IN-PHONE-PORT<br/>Gi0/3 in: IN-PC-PORT<br/>Gi0/1 out: shape 1.9 Mb/s + LLQ"] -- "Gi0/1 .1 — 10.255.1.0/30 — Gi0/0 .2" --- PE
    PE["PE (provider)<br/>Gi0/0 in: police 2 Mb/s<br/>Gi0/1 in: police 2 Mb/s"] -- "Gi0/1 .1 — 10.255.2.0/30 — Gi0/0 .2" --- HQ
    HQ["HQ (CE)<br/>Gi0/0 out: shape 1.9 Mb/s + LLQ<br/>Lo100 files · Lo101 ERP · Lo110 voice GW"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | QoS policy | Description |
|---|---|---|---|---|
| R1 | Gi0/1 | 10.255.1.1/30 | output WAN-PARENT | WAN to PE |
| R1 | Gi0/2 | 10.1.20.1/24 | input IN-PHONE-PORT | Phone subnet |
| R1 | Gi0/3 | 10.1.10.1/24 | input IN-PC-PORT | PC subnet (untrusted) |
| PE | Gi0/0 | 10.255.1.2/30 | input PE-CONTRACT-2M | Branch customer port |
| PE | Gi0/1 | 10.255.2.1/30 | input PE-CONTRACT-2M | Head-office customer port |
| HQ | Gi0/0 | 10.255.2.2/30 | output HQ-WAN-PARENT | WAN to PE |
| HQ | Loopback100 / 101 / 110 | 10.0.100.1/24 / 10.0.101.1/24 / 10.0.110.1/24 | — | Files (bulk) / ERP / voice gateway |
| PHONE1 | Gi0/0 | 10.1.20.10/24, default → 10.1.20.1 | — | IP SLA 10/11/12 → 10.0.110.1 UDP 16384/16386/16388 |
| PC1 | Gi0/0 | 10.1.10.10/24, default → 10.1.10.1 | output APP-MARKS-EVERYTHING-EF | PC emulator |

Static routing: R1 default → 10.255.1.2; HQ default → 10.255.2.1; PE 10.1.0.0/16 → R1 and 10.0.0.0/16 → HQ.

## 6. VLAN Table

Not applicable — this lab has no switch and no VLANs: PHONE1 and PC1 connect to routed
ports of R1, so each port is its own subnet and its own trust decision.

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| PE | [configs/initial/PE.cfg](configs/initial/PE.cfg) | [configs/final/PE.cfg](configs/final/PE.cfg) |
| HQ | [configs/initial/HQ.cfg](configs/initial/HQ.cfg) | [configs/final/HQ.cfg](configs/final/HQ.cfg) |
| PHONE1 | [configs/initial/PHONE1.cfg](configs/initial/PHONE1.cfg) | [configs/final/PHONE1.cfg](configs/final/PHONE1.cfg) |
| PC1 | [configs/initial/PC1.cfg](configs/initial/PC1.cfg) | [configs/final/PC1.cfg](configs/final/PC1.cfg) |

Only R1 has faults. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Load and baseline.** Load the initial configs. Without any flood, wait one
minute and record on PHONE1 `show ip sla statistics 10`, on R1
`show policy-map interface` (all interfaces) and on PE
`show policy-map interface GigabitEthernet0/0 input`.

**Task 2 — What a policer does.** Remove R1's WAN policy so nothing shapes, then flood
from PC1 toward the file server:

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)# no service-policy output WAN-PARENT
PC1# ping 10.0.100.1 size 1400 repeat 1000000 timeout 0
PE#  show policy-map interface GigabitEthernet0/0 input
```

The PE's `exceeded` counter climbs; R1's interface shows no output drops. Voice probes
(`show ip sla statistics 10`) lose packets: the policer drops EF and bulk alike because
it has no idea what is important. Stop the flood.

**Task 3 — What a shaper does.** Apply a correct test shaper on R1 and repeat the flood:

```text
policy-map TEST-SHAPE
 class class-default
  shape average 1900000 19000          ! 5 % under the contract, Bc in BITS -> Tc 10 ms
interface GigabitEthernet0/1
 service-policy output TEST-SHAPE
```

The PE now reports almost only `conformed` packets; the drops appear in R1's shaper
queue instead (`show policy-map interface Gi0/1 output`). Shaping alone is still FIFO —
voice waits behind bulk — but the drop decision is now on *your* router, where a child
LLQ policy can make it intelligently. Note the units: the policer's `bc 25000` is in
**bytes**, the shaper's `19000` is in **bits**.

**Task 4 — Restore the consultant's policy.** Remove TEST-SHAPE and re-apply
`service-policy output WAN-PARENT`. From now on, troubleshoot the initial config against
the design. Work in this order: classification → marking → shaping → queuing.

**Task 5 — Collect evidence under load.** Start the PC1 flood again and, after 60 s, read:

```text
R1# show policy-map interface GigabitEthernet0/2 input
R1# show policy-map interface GigabitEthernet0/3 input
R1# show policy-map interface GigabitEthernet0/1 output
R1# show access-lists
PE# show policy-map interface GigabitEthernet0/0 input
PHONE1# show ip sla statistics 10
```

For every alert write the evidence (counter, class, rate) that explains it, then fix
one fault at a time and repeat this task.

**Task 6 — Policer as a marker.** After all fixes, raise the PC1 flood above 1 Mb/s
and look at `show policy-map interface Gi0/3 input` (conformed → AF11, exceeded → AF13)
and at the WRED table of class BULK on Gi0/1: AF13 has lower thresholds and is dropped
before AF11.

**Task 7 — Acceptance.** With the flood running: voice probes show (near) zero loss and
low jitter, the VOICE class shows no `b/w exceed drops`, PE shows (almost) no exceeded
packets, and HQ's input counters show PC1 traffic as AF11/AF13/Default, never EF.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show policy-map interface Gi0/0 input` | PE | Policer `conformed` vs `exceeded` packets and rates; target: exceeded ≈ 0 with R1 shaping |
| `show policy-map interface Gi0/2 input` | R1 | VOICE-TRUSTED counts every probe packet (3 × 1000 per 30 s cycle) |
| `show policy-map interface Gi0/3 input` | R1 | PC1 traffic hits BULK-IN (conform/exceed markdown) or class-default — never kept as EF |
| `show policy-map interface Gi0/1 output` | R1 | `target shape rate 1900000`; drops in BULK/class-default, not in VOICE |
| `show policy-map interface Gi0/1 output class VOICE` | R1 | `Priority: 512 kbps`, `b/w exceed drops: 0` |
| `show access-lists ACL-RTP` | R1 | Hit counters increasing with every probe run |
| `show ip sla statistics 10` / `11` / `12` | PHONE1 | Loss 0 and low jitter in both directions while PC1 floods |

## 10. Expected Output

Representative output after all fixes, with PC1 flooding:

```text
PE# show policy-map interface GigabitEthernet0/0 input
 GigabitEthernet0/0

  Service-policy input: PE-CONTRACT-2M

    Class-map: class-default (match-any)
      52310 packets, 69204810 bytes
      30 second offered rate 1874000 bps, drop rate 0000 bps
      Match: any
      police:
          cir 2000000 bps, bc 25000 bytes
        conformed 52288 packets, 69175120 bytes; actions:
          transmit
        exceeded 22 packets, 29690 bytes; actions:
          drop
        conformed 1874000 bps, exceeded 0000 bps
```

```text
R1# show policy-map interface GigabitEthernet0/3 input
 GigabitEthernet0/3

  Service-policy input: IN-PC-PORT

    Class-map: ERP-IN (match-all)
      0 packets, 0 bytes
      Match: access-group name ACL-ERP
      QoS Set
        dscp af21
          Packets marked 0

    Class-map: BULK-IN (match-all)
      61840 packets, 88054240 bytes
      30 second offered rate 6020000 bps, drop rate 0000 bps
      Match: access-group name ACL-BULK
      police:
          cir 1000000 bps, bc 31250 bytes
        conformed 10520 packets, 14980480 bytes; actions:
          set-dscp-transmit af11
        exceeded 51320 packets, 73073760 bytes; actions:
          set-dscp-transmit af13
        conformed 1001000 bps, exceeded 5019000 bps
```

```text
R1# show policy-map interface GigabitEthernet0/1 output class VOICE
 GigabitEthernet0/1

  Service-policy output: WAN-PARENT

    Class-map: class-default (match-any)
      ...
      Service-policy : WAN-CHILD

        Class-map: VOICE (match-any)
          9000 packets, 1800000 bytes
          30 second offered rate 242000 bps, drop rate 0000 bps
          Match: dscp ef (46)
          Priority: 512 kbps, burst bytes 12800, b/w exceed drops: 0
```

Before the fixes (initial config, flood running), the same commands show the faults:
VOICE offered rate in the megabits (PC1's EF flood), `b/w exceed drops` in the
thousands, class-default on Gi0/2 counting all probe packets, `target shape rate
20000000` and a PE `exceeded` rate of several Mb/s.

## 11. Troubleshooting Scenarios

The four faults below are all present in `configs/initial/R1.cfg`.

**Fault 1 — Untrusted EF flow enters the priority queue (A1)**

- *Symptoms:* under PC1 load, the VOICE class on Gi0/1 shows an offered rate far above three calls and many `b/w exceed drops`; voice probes lose packets. `show policy-map interface Gi0/3` returns nothing.
- *Diagnose:* `show running-config interface Gi0/3` — no input policy. HQ or PE counters (or a quick `class-map match-any` count) show PC1 traffic arriving as EF.
- *Root cause:* the PC port has no trust-boundary policy, so PC1's self-marked EF traffic is believed and lands in LLQ. The priority queue's implicit policer then drops voice and PC traffic together.
- *Fix:* `interface Gi0/3` → `service-policy input IN-PC-PORT`.

**Fault 2 — Voice never classified, re-marked to Default (A2)**

- *Symptoms:* on Gi0/2 input, VOICE-TRUSTED counts 0 and class-default counts every probe packet (`QoS Set dscp default`); downstream voice is Default and competes in fair-queue.
- *Diagnose:* `show access-lists ACL-RTP` — 0 matches; the entry reads `permit udp 10.1.21.0 0.0.0.255 any range 16384 32767`. PHONE1 is 10.1.20.10.
- *Root cause:* wrong source subnet in the ACL used by a `match-all` class; with the AND logic, EF alone is not enough, so the voice falls to class-default and is re-marked.
- *Fix:* replace the ACE with `permit udp 10.1.20.0 0.0.0.255 any range 16384 32767` (in the named ACL: `no <seq>` then the new line, or rebuild the ACL).

**Fault 3 — Shaper rate typo, the provider polices instead (A3)**

- *Symptoms:* R1's queues stay almost empty and show few drops, while PE's `exceeded` counter grows quickly under load; voice loss continues even after Faults 1 and 2 are fixed.
- *Diagnose:* `show policy-map interface Gi0/1 output | include shape|target` → `shape (average) cir 20000000` and `target shape rate 20000000` — 20 Mb/s instead of 1.9 Mb/s.
- *Root cause:* one extra zero. The shaper never engages below 20 Mb/s, so congestion happens on the PE's policer, which drops without regard to class.
- *Fix:* under `policy-map WAN-PARENT` / `class class-default`: `shape average 1900000 19000`. Shape slightly below the contract so that rounding and Layer 2 overhead do not push the shaped stream over the provider's policer.

**Fault 4 — Priority queue too small for three calls (A4)**

- *Symptoms:* after Faults 1–3 are fixed, a single probe runs clean, but when all three probes overlap under load the VOICE class shows `b/w exceed drops` and the probes report loss.
- *Diagnose:* `show policy-map interface Gi0/1 output class VOICE` → `Priority: 64 kbps`. One G.711 call needs about 80–90 kb/s at Layer 2; three need about 265 kb/s.
- *Root cause:* LLQ polices the priority class to its configured rate during congestion.
- *Fix:* `policy-map WAN-CHILD` / `class VOICE` → `priority 512`.

## 12. Final Solution

| Fault | Location on R1 | Wrong | Right |
|---|---|---|---|
| 1 | Gi0/3 | no input policy (PC EF trusted) | `service-policy input IN-PC-PORT` |
| 2 | ACL-RTP | source 10.1.21.0/24 | source 10.1.20.0/24 |
| 3 | WAN-PARENT | `shape average 20000000 19000` | `shape average 1900000 19000` |
| 4 | WAN-CHILD class VOICE | `priority 64` | `priority 512` |

R1 trusts EF only for RTP from the phone subnet, re-marks the PC port (ERP AF21; bulk
policed at 1 Mb/s with AF11 → AF13 markdown; everything else Default), shapes the WAN
to 1.9 Mb/s with Tc 10 ms and queues with LLQ/CBWFQ/WRED inside the shaper. HQ does
the same toward the branch; the PE's 2 Mb/s policer then hardly ever drops.
Configs: [R1](configs/final/R1.cfg) · [PE](configs/final/PE.cfg) · [HQ](configs/final/HQ.cfg) ·
[PHONE1](configs/final/PHONE1.cfg) · [PC1](configs/final/PC1.cfg).

## 13. Lessons Learned

- A policer drops (or re-marks) instantly and cannot prioritise; a shaper delays and lets a child policy decide what to drop. On a sub-rate service, shape on your side of the provider's policer.
- "No drops on my router" plus "loss on the path" means the congestion point is elsewhere — find it before tuning queues.
- Untrusted markings are a QoS attack surface: one PC marked EF can break every call through the priority queue.
- `match-all` classes fail silently when one condition is wrong; ACL hit counters are the fastest check.
- Policers make good markers (`exceed-action set-dscp-transmit af13`), which WRED can then drop first.
- Watch units: `shape` Bc in bits, `police` bc in bytes; Tc = Bc / CIR.

> **ملاحظة:** الـ Policer يحذف الزائد فوراً ولا يميّز بين الصوت والبيانات، أما الـ Shaper فيؤخر الزائد ويسمح لسياسة LLQ داخله باختيار ما يُحذف؛ لذلك نضع Shaper عندنا بسرعة أقل قليلاً من سرعة العقد.

## 14. Cleanup and Reset

1. Stop the floods on PC1 (Ctrl+Shift+6) and remove `TEST-SHAPE` if it is still configured (`no policy-map TEST-SHAPE` after removing it from Gi0/1).
2. To repeat the lab, push the faulty state again: `python3 tools/gns3_lab.py build ccna/19-qos-fundamentals/labs/ccna-lab-19-03-policing-shaping-troubleshooting --replace --start --push-configs --configs initial` (GNS3), or re-import a CML export created with `--configs initial`.
3. To remove QoS from a node: detach every `service-policy`, then delete parent policy-maps before child policy-maps, then class-maps and ACLs; on PHONE1 `no ip sla 10`, `11`, `12`.
4. Full reset: `write erase` and `reload` without saving on all five nodes; delete the GNS3 project or Stop → Wipe → Delete the CML lab.
