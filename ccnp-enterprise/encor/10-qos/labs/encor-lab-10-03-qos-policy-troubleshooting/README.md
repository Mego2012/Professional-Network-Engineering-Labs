# Lab 10-03 — QoS Policy Troubleshooting: Five Tickets on a Branch HQoS Edge

**Scope:** Exam — ENCOR 350-401 v1.2 (1.4 Interpret wired QoS configurations)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-10-03-qos-policy-troubleshooting` |
| Track / Module | CCNP ENCOR — [10 Quality of Service](../../README.md) |
| Level | 3 Advanced (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x (CML reference platform or your own licensed image); three Linux hosts with `iperf3` (free) — 5 nodes, fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 1.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Start from a faulty QoS configuration and resolve five independent user tickets.
- Use `show policy-map interface` counters as the primary evidence, and the provider-side DSCP
  audit to confirm what really crossed the WAN.
- Interpret subtle MQC behaviour: policy direction, first-match class order, DSCP values in queuing
  classes, `shape average` units and policer sizing from call arithmetic.
- Write a one-line root cause and a verified fix for each ticket.

## 2. Scenario

A managed-service customer complains that "QoS does nothing" at a branch. The configuration was
copied from a template and edited by hand. The provider (R2) polices the access to a 20 Mbps
contract and keeps per-DSCP statistics. Five tickets are open; you own all of them.

| Ticket | User report |
|---|---|
| T1 | "The whole branch is unusable — pings take seconds." |
| T2 | "Phone calls are choppy whenever someone copies files." |
| T3 | "The provider says none of our voice arrives marked EF." |
| T4 | "The ERP application is as slow as the file copies." |
| T5 | "The third simultaneous call always breaks up, even at night." |

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| R1 | Branch edge (faulty) | Catalyst 8000V 17.x | CML-Free reference platform | 1 |
| R2 | Provider PE: policer + DSCP audit | Catalyst 8000V 17.x | CML-Free reference platform | 1 |
| PC1 | Data user | Linux + iperf3 | Free | 1 |
| PHONE1 | Voice segment traffic generator | Linux + iperf3 | Free | 1 |
| SRV1 | HQ server / iperf3 servers | Linux + iperf3 | Free | 1 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11"] -- "eth0 — Gi2 10.1.10.1/24<br/>in: PM-MARK-DATA" --- R1["R1<br/>Lo0 10.1.0.1"]
    PHONE1["PHONE1<br/>10.1.20.11"] -- "eth0 — Gi3 10.1.20.1/24<br/>in: PM-MARK-VOICE" --- R1
    R1 -- "Gi1 10.255.2.1/30 — Gi1 .2<br/>R1 out: PM-WAN-PARENT<br/>R2 in: PM-PROVIDER-20M" --- R2["R2 (provider)<br/>Lo0 10.0.0.2"]
    R2 -- "Gi2 10.0.100.1/24 — eth0" --- SRV1["SRV1<br/>10.0.100.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.1.0.1/32 | Router ID |
| R1 | Gi1 | 10.255.2.1/30 | WAN |
| R1 | Gi2 | 10.1.10.1/24 | Data segment |
| R1 | Gi3 | 10.1.20.1/24 | Voice segment |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi1 | 10.255.2.2/30 | Customer access |
| R2 | Gi2 | 10.0.100.1/24 | HQ servers |
| PC1 | eth0 | 10.1.10.11/24 | Data user |
| PHONE1 | eth0 | 10.1.20.11/24 | Voice generator |
| SRV1 | eth0 | 10.0.100.10/24 | iperf3 servers on 443, 1433, 5001, 20000 |

## 6. VLAN Table

Not applicable — the data and voice segments are separate routed interfaces on R1 to keep the
focus on MQC behaviour. On a real access switch they would be the data and voice VLANs of one port.

## 7. Configuration Files

| Device | Start here | Solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) (five faults) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) (identical) |

Hosts:

```bash
# SRV1
sudo ip addr add 10.0.100.10/24 dev eth0 && sudo ip route add default via 10.0.100.1
for p in 443 1433 5001 20000; do iperf3 -s -p "$p" -D; done
# PC1 / PHONE1
sudo ip addr add 10.1.10.11/24 dev eth0 && sudo ip route add default via 10.1.10.1   # PC1
sudo ip addr add 10.1.20.11/24 dev eth0 && sudo ip route add default via 10.1.20.1   # PHONE1
```

Traffic profiles used by every ticket:

| Name | Host | Command | Meaning |
|---|---|---|---|
| CALLS-3 | PHONE1 | `iperf3 -c 10.0.100.10 -p 20000 -u -b 288K -l 212 -t 60` | ≈ 3 G.711-sized calls (240 B IP packets, ≈ 330 kbps at L3) |
| ERP | PC1 | `iperf3 -c 10.0.100.10 -p 443 -b 4M -t 60` | Business-critical TCP |
| COPY | PC1 | `iperf3 -c 10.0.100.10 -p 5001 -P 4 -t 60` | Bulk file copy, 4 streams |

## 8. Implementation Steps

Load `configs/initial` on R1 and R2. Work the tickets **in order** — T1 hides the others.
For every ticket: reproduce, collect evidence, state the root cause, fix, re-test.

### Task 1 — Baseline the evidence tools

On R2 run `show policy-map interface GigabitEthernet1 input` and note the class names. On R1 run
`show running-config | section policy-map|class-map|service-policy` and draw, on paper, the path
of a voice packet: Gi3 input policy → routing → Gi1 output parent → child queue.

### Task 2 — Ticket T1: "pings take seconds"

1. From PC1: `ping -c 20 10.0.100.10`. Observe high RTT and loss.
2. `show policy-map interface GigabitEthernet1 output` — read `target shape rate`.
3. Interpret `shape average 20000`: the unit is **bits per second**, so this is 20 kbps.
4. Fix: `policy-map PM-WAN-PARENT` / `class class-default` / `shape average 20000000`.
5. Re-test the ping; RTT must return to normal.

### Task 3 — Ticket T3: "voice is not marked EF"

1. Start CALLS-3 on PHONE1. On R2 read `CM-AUDIT-EF` and `CM-AUDIT-DEFAULT` counters: voice arrives as DSCP 0.
2. On R1 run `show policy-map interface GigabitEthernet3`. Note the policy appears under
   **Service-policy output** — it only touches traffic *towards* the phones.
3. Fix: `interface GigabitEthernet3` / `no service-policy output PM-MARK-VOICE` / `service-policy input PM-MARK-VOICE`.
4. Re-test: R2 `CM-AUDIT-EF` now increments.

### Task 4 — Ticket T2: "calls choppy during file copies"

1. Run CALLS-3 and COPY together. On R1 `show policy-map interface GigabitEthernet1 output`:
   `CM-Q-EF` shows zero packets although EF now leaves R1; voice drops appear in `class-default`.
2. Interpret: `show class-map CM-Q-EF` matches `dscp af41` — wrong value, so EF falls to the default queue.
3. Fix: `class-map match-any CM-Q-EF` / `no match dscp af41` / `match dscp ef`.
4. Re-test with both profiles: voice in `CM-Q-EF`, no drops; COPY drops in `class-default`/AF1.

### Task 5 — Ticket T4: "ERP as slow as file copies"

1. Run ERP. On R1 `show policy-map interface GigabitEthernet2 input`: ERP is counted in `CM-BULK-IN`, `CM-CRITICAL-IN` stays at zero.
2. Interpret: `ACL-BULK` (any TCP) is evaluated **before** `ACL-CRITICAL`; the first matching class wins.
3. Fix: rebuild the policy in the right order:

```text
no policy-map PM-MARK-DATA
policy-map PM-MARK-DATA
 class CM-CRITICAL-IN
  set dscp af21
 class CM-BULK-IN
  set dscp af11
 class class-default
  set dscp default
```

   Re-apply it if IOS XE removed it from Gi2 (`show running-config interface GigabitEthernet2`).
4. Re-test: ERP in `CM-CRITICAL-IN`, AF21 at R2, `CM-Q-AF2` during congestion.

### Task 6 — Ticket T5: "the third call breaks up"

1. Run CALLS-3 alone, without congestion. `show policy-map interface GigabitEthernet3 input`:
   the `CM-VOICE-IN` policer shows `exceeded` drops.
2. Calculate: one G.711 call (20 ms packetisation) = 50 pps × (160 B voice + 12 B RTP + 8 B UDP + 20 B IP)
   = 50 × 200 B × 8 = 80 kbps at Layer 3, about 87 kbps once the 18 B Ethernet header the policer also
   counts is added. Three calls need ≈ 260 kbps; the CALLS-3 profile offers ≈ 330 kbps with its 240 B
   packets. `police cir 128000` admits barely one call.
3. Size for 4 calls with headroom: `police cir 400000 bc 12500` (bc = 250 ms at CIR).
4. Re-test: zero `exceeded` packets with CALLS-3.

### Task 7 — Regression test

Run CALLS-3, ERP and COPY simultaneously for 60 s. Record: voice loss (target 0 %), ERP throughput
(≥ 40 % of the bandwidth left after LLQ), R2 policer drops (should be ~0 because R1 now shapes to
the contract).

## 9. Verification

| Command | Proves |
|---|---|
| `show policy-map interface GigabitEthernet1 output` (R1) | Shape rate is 20 Mbps, EF in LLQ, drops only in non-priority classes |
| `show policy-map interface GigabitEthernet2 input` (R1) | ERP hits `CM-CRITICAL-IN`, bulk hits `CM-BULK-IN` |
| `show policy-map interface GigabitEthernet3 input` (R1) | Voice policy is inbound; no voice policer `exceeded` drops |
| `show policy-map interface GigabitEthernet1 input` (R2) | DSCP mix on the WAN; provider `exceeded` ≈ 0 |
| `show class-map CM-Q-EF` | Matches `dscp ef` |
| iperf3 UDP report on PHONE1 | Voice loss 0 % |

## 10. Expected Output

Before the T1 fix (representative):

```text
R1# show policy-map interface GigabitEthernet1 output
  Service-policy output: PM-WAN-PARENT
    Class-map: class-default (match-any)
      shape (average) cir 20000, bc 80, be 80
      target shape rate 20000
      queue limit 64 packets
      (queue depth/total drops/no-buffer drops) 64/18234/0
```

After all fixes, regression test (representative):

```text
R1# show policy-map interface GigabitEthernet1 output
      target shape rate 20000000
      Service-policy : PM-WAN-CHILD
        Class-map: CM-Q-EF (match-any)
          30 second offered rate 286000 bps, drop rate 0000 bps
          Match: dscp ef (46)
          Priority: 10% (2000 kbps), burst bytes 50000, b/w exceed drops: 0
        Class-map: CM-Q-AF2 (match-any)
          30 second offered rate 4012000 bps, drop rate 0000 bps
          bandwidth remaining 40%
        Class-map: CM-Q-AF1 (match-any)
          30 second offered rate 19876000 bps, drop rate 4210000 bps
          (total drops) 6123
          bandwidth remaining 15%

R2# show policy-map interface GigabitEthernet1 input
  Service-policy input: PM-PROVIDER-20M
    Class-map: class-default (match-any)
      police:
          cir 20000000 bps, bc 625000 bytes
        conformed 412233 packets; actions: transmit
        exceeded 0 packets; actions: drop
      Service-policy : PM-DSCP-AUDIT
        Class-map: CM-AUDIT-EF (match-any)
          30 second offered rate 286000 bps
        Class-map: CM-AUDIT-AF21 (match-any)
          30 second offered rate 4010000 bps
```

Root-cause summary you should end with:

| Ticket | Root cause (configuration line) | Fix |
|---|---|---|
| T1 | `shape average 20000` = 20 kbps | `shape average 20000000` |
| T2 | `CM-Q-EF` → `match dscp af41` | `match dscp ef` |
| T3 | `service-policy output PM-MARK-VOICE` on Gi3 | apply `input` |
| T4 | `CM-BULK-IN` listed before `CM-CRITICAL-IN` | reorder classes |
| T5 | `police cir 128000` < 3 calls | `police cir 400000 bc 12500` |

## 11. Troubleshooting Scenarios

The five tickets above are the main troubleshooting content. Two extra faults for a second pass:

**Scenario A — Provider drops return.** Change the parent to `shape average 25000000`. Symptom: R2
`exceeded` drops appear in every DSCP class, including EF, while R1 shows no drops. Root cause:
shaping above the contract moves congestion to the provider policer, which is class-blind. Fix: shape
to (or slightly below) the contract.

**Scenario B — Child policy attached without the parent.** On Gi1 replace `PM-WAN-PARENT` with
`service-policy output PM-WAN-CHILD`. Symptom: no queuing at all (the 1 Gbps port never congests),
provider drops voice. Diagnose: no `shape` line in `show policy-map interface`. Fix: re-attach the parent.

## 12. Final Solution

[configs/final/R1.cfg](configs/final/R1.cfg) contains the repaired policy set: inbound marking on
both LAN interfaces with correct class order and a voice policer sized for four calls, and an HQoS
parent shaping to the 20 Mbps contract with an EF LLQ. R2 is unchanged
([configs/final/R2.cfg](configs/final/R2.cfg)).

## 13. Lessons Learned

- Check **direction** first: `show policy-map interface` prints `input` or `output` for each policy.
- First match wins — broad classes go last.
- Queuing classes must match the DSCP the marking policy *writes*, not what you think the application sends.
- `shape average` and `police cir` take bits per second; `bandwidth`/`priority` take kbps. Read units carefully.
- Size voice policers from call arithmetic, not from habit.
- Shape below the provider's policer so drops happen where you choose them.

> **ملاحظة:** الأمر `shape average 20000` يعني 20 كيلوبت في الثانية وليس 20 ميغابت؛ وحدات الـ shaping والـ policing هي bit per second.

## 14. Cleanup and Reset

1. Stop iperf3 servers and clients (`pkill iperf3`) on all hosts.
2. To repeat the lab, reload `configs/initial/R1.cfg` on R1 (`configure replace` from a saved copy, or erase and paste).
3. To reuse the routers, remove `service-policy` statements from R1 Gi1/Gi2/Gi3 and R2 Gi1, then the policy-maps and class-maps.
4. Delete the CML/GNS3 project when finished.
