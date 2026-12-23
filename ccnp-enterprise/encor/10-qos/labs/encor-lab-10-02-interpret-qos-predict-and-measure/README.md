# Lab 10-02 — Interpret a QoS Policy Set: Predict Every Flow, Then Measure It

**Scope:** Exam — ENCOR 350-401 v1.2 (1.4 Interpret wired QoS configurations)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-10-02-interpret-qos-predict-and-measure` |
| Track / Module | CCNP ENCOR — [10 Quality of Service](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x (CML reference platform or your own licensed image); two Linux hosts with `iperf3` (free) — 4 nodes, fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 1.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

The exam asks you to *interpret* QoS configurations: read MQC and say what will happen to a
packet. This lab trains exactly that skill and then proves your reading with counters.

- Read a policy set and state, for any flow, the class it hits, its DSCP on the wire and its
  queue at the WAN edge.
- Explain `match-all` vs `match-any`, first-match class order and the implicit `class-default`.
- Interpret a single-rate and a two-rate three-colour policer, including re-marking actions.
- Calculate the bandwidth each class receives under a hierarchical shaper with LLQ and
  `bandwidth remaining percent`.
- Verify every prediction with `show policy-map interface` on the sending router and with a
  per-DSCP counting policy on the receiving router.

## 2. Scenario

A branch has just received a QoS template from the central network team. Before it goes into
production at 40 branches, you must sign off a **prediction worksheet**: for seven representative
flows, what will the policy do? The template is correct — the risk is that the people operating it
misunderstand it. You will fill the worksheet *before* generating traffic, then measure and score
yourself.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| R1 | Branch edge — policy under study | Catalyst 8000V 17.x | CML-Free reference platform | 1 |
| R2 | HQ edge — per-DSCP audit | Catalyst 8000V 17.x | CML-Free reference platform | 1 |
| PC1 | Traffic generator (`iperf3 -c`) | Alpine/Ubuntu Linux | Free | 1 |
| SRV1 | Traffic sink (`iperf3 -s`) | Alpine/Ubuntu Linux | Free | 1 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11/24"] -- "eth0 — Gi2 10.1.10.1<br/>in: PM-LAN-IN" --- R1["R1<br/>Lo0 10.1.0.1"]
    R1 -- "Gi1 10.255.2.1/30 — Gi1 .2<br/>R1 out: PM-WAN-PARENT (20 Mbps)<br/>R2 in: PM-DSCP-AUDIT" --- R2["R2<br/>Lo0 10.0.0.2"]
    R2 -- "Gi2 10.0.100.1 — eth0" --- SRV1["SRV1<br/>10.0.100.10/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.1.0.1/32 | Router ID |
| R1 | Gi1 | 10.255.2.1/30 | WAN to R2 |
| R1 | Gi2 | 10.1.10.1/24 | Branch LAN gateway, trust boundary |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi1 | 10.255.2.2/30 | WAN to R1 |
| R2 | Gi2 | 10.0.100.1/24 | HQ server gateway |
| PC1 | eth0 | 10.1.10.11/24, gw 10.1.10.1 | Branch host |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | HQ server |

## 6. VLAN Table

Not applicable — every segment is a routed, untagged interface; the lab is about Layer 3 DSCP
handling, not VLAN design.

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

Linux hosts:

```bash
# PC1
sudo ip addr add 10.1.10.11/24 dev eth0 && sudo ip route add default via 10.1.10.1
# SRV1 - one iperf3 server per destination port used in the worksheet
sudo ip addr add 10.0.100.10/24 dev eth0 && sudo ip route add default via 10.0.100.1
for p in 20000 9000 5060 5201 8080; do iperf3 -s -p "$p" -D; done
```

## 8. Implementation Steps

### Task 1 — Build the topology and load the configurations

Load both final configs. From PC1 run `ping 10.0.100.10`. Then on R1 and R2 run
`clear counters` so every policy counter starts at zero.

### Task 2 — Read the ingress policy and write down its rules

Open `R1.cfg` and answer in your notebook (answers in section 10):

1. `CM-RTP-TRUSTED` is `match-all`. Which **two** conditions must a packet meet?
2. What happens to an EF-marked packet that is *not* in UDP 16384–32767?
3. `CM-TRANSACTIONAL` has no action. What does the policy do with a packet in it?
4. What does `class-default` do to anything not matched above, and why is that the trust boundary?
5. For `CM-BACKUP`: at 3, 7 and 14 Mbps offered, what DSCP values leave R1 and in what proportion?

### Task 3 — Calculate the WAN bandwidth plan

`PM-WAN-PARENT` shapes to 20 Mbps; the child is `PM-WAN-CHILD`. Fill this table:

| Class | Statement | Guaranteed under congestion |
|---|---|---|
| CM-Q-EF | `priority percent 10` | ? Mbps (and also its ceiling) |
| CM-Q-CS3 | `bandwidth remaining percent 5` | ? Mbps |
| CM-Q-AF2 | `bandwidth remaining percent 35` | ? Mbps |
| CM-Q-AF1 | `bandwidth remaining percent 15` | ? Mbps |
| class-default | `bandwidth remaining percent 45` | ? Mbps |

Rule: priority is taken from the shaped rate first; `remaining` percentages divide what is left.

### Task 4 — Fill the prediction worksheet

For each flow predict the ingress class on R1, the DSCP that reaches R2, the egress queue and the
expected result. Do not generate traffic yet.

| Flow | PC1 command | Ingress class | DSCP at R2 | Egress queue | Expected result |
|---|---|---|---|---|---|
| F1 | `iperf3 -c 10.0.100.10 -p 20000 -u -b 1M -S 0xB8 -t 30` | | | | |
| F2 | `iperf3 -c 10.0.100.10 -p 20000 -u -b 1M -t 30` | | | | |
| F3 | `iperf3 -c 10.0.100.10 -p 20000 -u -b 4M -S 0xB8 -t 30` | | | | |
| F4 | `iperf3 -c 10.0.100.10 -p 9000 -u -b 1M -S 0xB8 -t 30` | | | | |
| F5 | `iperf3 -c 10.0.100.10 -p 5060 -t 30` | | | | |
| F6 | `iperf3 -c 10.0.100.10 -p 8080 -S 0x48 -t 30` | | | | |
| F7 | `iperf3 -c 10.0.100.10 -p 5201 -b 14M -t 30` | | | | |

`-S` sets the IPv4 ToS byte: `0xB8` = DSCP 46 (EF), `0x48` = DSCP 18 (AF21). Note that
iperf3 opens a TCP control connection to the same port; that connection is tiny and lands in
`class-default`, which is why `class-default` counters never stay at zero.

### Task 5 — Measure each flow in isolation

Run the flows one at a time. Before each flow run `clear counters` on R1 and R2; after it, run:

```text
R1# show policy-map interface GigabitEthernet2 input
R2# show policy-map interface GigabitEthernet1 input
```

Record the class that counted packets on R1 and the audit class that counted them on R2. For F3,
compare the iperf3 receiver loss with the `exceeded` counter of the policer. For F7, read the
`conformed`, `exceeded` and `violated` byte counters and the AF11/AF12/AF13 audit classes on R2.

### Task 6 — Measure under congestion

Run three flows at the same time from three PC1 shells: F1 (EF 1 Mbps), F6 at `-b 10M` and F7 at
`-b 14M` (offered ≈ 25 Mbps on a 20 Mbps shaper). On R1:

```text
R1# show policy-map interface GigabitEthernet1 output
```

Confirm that `CM-Q-EF` has no drops, that the shaper is active (queue depth > 0, drops in the
non-priority classes), and that the AF2/AF1 split follows your Task 3 numbers.

### Task 7 — Score the worksheet

Compare predictions with measurements. Any wrong cell must be explained in one sentence citing the
configuration line that caused it.

## 9. Verification

| Command | Proves |
|---|---|
| `show policy-map interface GigabitEthernet2 input` (R1) | Which ingress class each flow hit; policer conform/exceed/violate counters |
| `show policy-map interface GigabitEthernet1 input` (R2) | The DSCP value the packets actually carried on the WAN |
| `show policy-map interface GigabitEthernet1 output` (R1) | Shaper state, LLQ and per-class queue drops under congestion |
| `show class-map CM-RTP-TRUSTED` | `match-all` logic of the trust class |
| `show policy-map PM-WAN-CHILD` | The configured percentages used in Task 3 |
| iperf3 receiver summary on SRV1 | End-to-end loss, compared with policer drops |

## 10. Expected Output

**Task 2 answers.** (1) DSCP EF **and** UDP 16384–32767 from 10.1.10.0/24. (2) It fails
`CM-RTP-TRUSTED`, matches nothing else and is re-marked to DSCP 0 by `class-default`. (3) It is
transmitted with its original marking (AF21/AF22) — an action-less class means "trust and count".
(4) It is re-marked to 0; the router, not the host, decides priority. (5) 3 Mbps → all AF11;
7 Mbps → ~5 AF11 / ~2 AF12; 14 Mbps → ~5 AF11 / ~5 AF12 / ~4 AF13 (token-bucket approximations).

**Task 3 answers.** EF 2 Mbps (guaranteed and policed to that during congestion); remaining 18 Mbps:
CS3 0.9, AF2 6.3, AF1 2.7, default 8.1 Mbps.

**Worksheet key.**

| Flow | Ingress class | DSCP at R2 | Egress queue | Result |
|---|---|---|---|---|
| F1 | CM-RTP-TRUSTED (conform) | EF | CM-Q-EF | No loss |
| F2 | class-default (EF missing, match-all fails) | 0 | class-default | No loss (no congestion) |
| F3 | CM-RTP-TRUSTED, ~2 Mbps exceed | EF | CM-Q-EF | ~50 % loss at the ingress policer |
| F4 | class-default (port outside RTP range) | 0 | class-default | EF spoof neutralised |
| F5 | CM-SIP | CS3 | CM-Q-CS3 | No loss |
| F6 | CM-TRANSACTIONAL | AF21 | CM-Q-AF2 | Marking preserved |
| F7 | CM-BACKUP, three colours | AF11/AF12/AF13 | CM-Q-AF1 | No loss alone; WRED drops AF13 first under congestion |

Representative R1 output after F3 (values vary):

```text
R1# show policy-map interface GigabitEthernet2 input
 GigabitEthernet2
  Service-policy input: PM-LAN-IN
    Class-map: CM-RTP-TRUSTED (match-all)
      10342 packets, 15472632 bytes
      30 second offered rate 3980000 bps, drop rate 1990000 bps
      Match: dscp ef (46)
      Match: access-group name ACL-RTP
      police:
          cir 2000000 bps, bc 62500 bytes
        conformed 5170 packets, 7734320 bytes; actions:
          transmit
        exceeded 5172 packets, 7738312 bytes; actions:
          drop
        conformed 1990000 bps, exceeded 1990000 bps
    Class-map: class-default (match-any)
      14 packets, 1180 bytes
      30 second offered rate 0000 bps, drop rate 0000 bps
      Match: any
      QoS Set
        dscp default
```

Representative R2 audit after F7:

```text
R2# show policy-map interface GigabitEthernet1 input
    Class-map: CM-AUDIT-AF11 (match-any)
      21480 packets, 32519520 bytes
      30 second offered rate 4980000 bps
    Class-map: CM-AUDIT-AF12 (match-any)
      21391 packets, 32385974 bytes
      30 second offered rate 4960000 bps
    Class-map: CM-AUDIT-AF13 (match-any)
      17072 packets, 25847008 bytes
      30 second offered rate 3990000 bps
```

Representative R1 egress during Task 6:

```text
R1# show policy-map interface GigabitEthernet1 output
  Service-policy output: PM-WAN-PARENT
    Class-map: class-default (match-any)
      shape (average) cir 20000000, bc 80000, be 80000
      target shape rate 20000000
      Service-policy : PM-WAN-CHILD
        Class-map: CM-Q-EF (match-any)
          Priority: 10% (2000 kbps), burst bytes 50000, b/w exceed drops: 0
        Class-map: CM-Q-AF2 (match-any)
          (total drops) 312
          bandwidth remaining 35%
        Class-map: CM-Q-AF1 (match-any)
          (total drops) 1874
          bandwidth remaining 15%
```

## 11. Troubleshooting Scenarios

**Scenario A — "Our softphones lost priority after a client update."**
Break: on PC1 send F2 (no ToS) instead of F1, imitating a softphone that stopped marking EF.
Symptom: voice counted in R1 `class-default`, DSCP 0 at R2. Diagnose with `show policy-map
interface Gi2 input` — the `match-all` class needs both conditions. Root cause: trust depends on
host marking. Fix (design decision): change the class to `match-any` on the ACL only, or keep
`match-all` and fix the client — explain which you prefer and why.

**Scenario B — "Backup traffic is suddenly all AF13."**
Break: `policy-map PM-LAN-IN` / `class CM-BACKUP` / `police cir 500000 pir 1000000` (a typo in
the CIR). Symptom: R2 audit shows almost everything in AF13; under congestion backup collapses
because WRED drops AF13 earliest. Diagnose with the `violated` counter. Fix: restore 5/10 Mbps.

**Scenario C — "Priority traffic is being dropped though the link is idle."**
Break: change `police cir 2000000` to `police cir 200000` in `CM-RTP-TRUSTED`. Symptom: F1 loses
~80 % with no congestion on Gi1. Diagnose: ingress policer `exceeded` counters, not the egress
queue. Fix: restore the CIR — ingress policing is independent of egress congestion.

## 12. Final Solution

R1 classifies at the trust boundary (Gi2 input) with four explicit classes and re-marks everything
else to DSCP 0; it shapes the WAN to the 20 Mbps contract and queues by DSCP with a 10 % LLQ and
5/35/15/45 bandwidth-remaining split. R2 counts per DSCP to prove what crossed the WAN. See
[R1.cfg](configs/final/R1.cfg) and [R2.cfg](configs/final/R2.cfg).

## 13. Lessons Learned

- Read policies top-down: the **first** class that matches wins, and `class-default` catches the rest.
- `match-all` is an AND; use it for "trust only if" rules, never by accident.
- A class with no actions still matters: it exempts traffic from `class-default` re-marking.
- `priority percent` is both a guarantee and, during congestion, a ceiling.
- `bandwidth remaining percent` divides what LLQ leaves, not the shaped rate.
- Always verify an interpretation on the **receiving** side too — counters on the sender only show intent.

> **ملاحظة:** الفئة `class-default` تُطبَّق دائماً حتى لو لم تُكتب صراحةً؛ لذلك فإن ترتيب الفئات وكون الفئة `match-all` أو `match-any` يحددان مصير كل حزمة.

## 14. Cleanup and Reset

1. Stop the iperf3 servers on SRV1 (`pkill iperf3`) and any running clients on PC1.
2. On R1: `interface GigabitEthernet1` / `no service-policy output PM-WAN-PARENT`, `interface GigabitEthernet2` / `no service-policy input PM-LAN-IN`; then remove the policy-maps, class-maps and ACLs if R1 will be reused.
3. On R2: `interface GigabitEthernet1` / `no service-policy input PM-DSCP-AUDIT`.
4. Revert any Scenario A–C changes by reloading `configs/final`, or delete the CML/GNS3 project.
