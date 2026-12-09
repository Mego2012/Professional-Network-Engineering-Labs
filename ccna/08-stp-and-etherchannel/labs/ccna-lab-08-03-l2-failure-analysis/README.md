# Lab 08-03 — Redundant Layer 2 Design: Failure Drills and Latent-Fault Analysis

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-08-03-l2-failure-analysis` |
| Track / Module | CCNA — [08 STP and EtherChannel](../../README.md) |
| Level | 3 Advanced — failure handling and multi-fault analysis |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2), VPCS (free); or Packet Tracer 8.x (free, timing not realistic). 6 nodes — exceeds CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.4, 2.5.a, 2.5.b, 2.5.c, 2.5.d |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Predict the Rapid PVST+ topology of a dual-homed access design with an LACP distribution bundle, then confirm it.
- Run controlled **failure drills** — EtherChannel member loss, root-bridge failure, edge-port flap, silent node failure — and measure the outage with continuous pings.
- Explain each measured outage with the protocol mechanism behind it (LACP bundle, RSTP alternate port, proposal/agreement, BPDU aging, legacy 802.1D timers).
- Find and fix four **latent faults** that are invisible in normal operation and only show up during a failure.
- Write a short failure-analysis report that a change board could act on.

## 2. Scenario

A hospital wing runs on two distribution switches (DSW1, DSW2) joined by a
two-link LACP bundle, and two access switches each dual-homed to both. Everything
pings, `show` commands look green and the design was signed off. During last
month's maintenance window, however, a single switch reboot caused a 40-second
outage for some nurses' stations while others did not notice anything.

Before the next window you must run failure drills in the lab copy of the wing,
measure what really happens, explain every difference from the design intent,
and correct the configuration. The design intent is:

| Event | Design intent |
|---|---|
| One Po1 member fails | No STP change, no measurable loss, half the bandwidth |
| DSW1 (root) fails | DSW2 becomes root for every VLAN; ≤ 2 s loss |
| A user port flaps | PC forwards immediately; no network-wide MAC flush |
| A switch hangs without dropping links | Detected by RSTP in ~6 s |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| DSW1 | Distribution, root primary | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| DSW2 | Distribution, root secondary | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| ASW1, ASW2 | Access, dual-homed | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC1, PC2 | Test hosts (VLAN 10) | VPCS / Alpine (CML) | PC-PT | 2 |

Licensing and images: IOSvL2 is a CML reference-platform image; supply your own
legally obtained image for GNS3/EVE-NG. `tools/cml_lab.py --profile free` maps it to
IOL-L2, but the lab has **6 nodes** (CML-Free allows 5): drop PC2 and use DSW2's
Vlan10 address as the ping target, or use CML Personal, GNS3 or EVE-NG. Packet
Tracer runs the configurations, but its simulated timers make the outage
measurements meaningless — use it for the logic only.

> **Packet Tracer mapping:** 3650 ports `Gi1/0/1-4` for Gi0/0–0/3; on the 2960 use
> `Gi0/1`/`Gi0/2` as uplinks and `Fa0/1` for the PC; omit
> `switchport trunk encapsulation dot1q`.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>priority 24576 (root)<br/>Vlan10 10.0.10.2"] == "Po1 LACP<br/>Gi0/0-1 — Gi0/0-1<br/>trunk 10,20,99" === DSW2["DSW2<br/>priority 28672 (secondary)<br/>Vlan10 10.0.10.3"]
    DSW1 -- "Gi0/2 (Root Guard) — Gi0/0" --- ASW1["ASW1<br/>Vlan99 10.0.99.11"]
    DSW1 -- "Gi0/3 (Root Guard) — Gi0/0" --- ASW2["ASW2<br/>Vlan99 10.0.99.12"]
    DSW2 -- "Gi0/2 (Root Guard) — Gi0/1" --- ASW1
    DSW2 -- "Gi0/3 (Root Guard) — Gi0/1" --- ASW2
    ASW1 -- "Gi1/0 edge, VLAN 10" --- PC1["PC1 10.0.10.11"]
    ASW2 -- "Gi1/0 edge, VLAN 10" --- PC2["PC2 10.0.10.12"]
```

Intended roles, every VLAN (short path cost: 1 Gb/s = 4; a 2×1 Gb/s bundle = 3):

| Switch | Gi0/0 | Gi0/1 | Gi0/2 | Gi0/3 | Po1 |
|---|---|---|---|---|---|
| DSW1 (root) | Po1 member | Po1 member | Desg FWD | Desg FWD | Desg FWD |
| DSW2 | Po1 member | Po1 member | Desg FWD | Desg FWD | Root FWD (cost 3) |
| ASW1 / ASW2 | Root FWD (cost 4) | Altn BLK (3+4 = 7) | — | — | — |

The alternate port sits on the access switch because DSW2's root path cost (3)
is lower than the access switch's (4) on that segment.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DSW1 | Vlan10 / Vlan99 | 10.0.10.2/24 / 10.0.99.2/24 | Test target / management |
| DSW2 | Vlan10 / Vlan99 | 10.0.10.3/24 / 10.0.99.3/24 | Test target / management |
| ASW1 | Vlan99 | 10.0.99.11/24 | Management |
| ASW2 | Vlan99 | 10.0.99.12/24 | Management |
| PC1 | eth0 | 10.0.10.11/24 | Test host on ASW1 |
| PC2 | eth0 | 10.0.10.12/24 | Test host on ASW2 |

Layer 2 lab: no routing; `ip default-gateway 10.0.99.1` is reserved for a future gateway.

## 6. VLAN Table

| VLAN | Name | Subnet | Root primary / secondary | Access ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | DSW1 / DSW2 | ASW1 Gi1/0, ASW2 Gi1/0 |
| 20 | ENGINEERING | 10.0.20.0/24 | DSW1 / DSW2 | — (carried for future use) |
| 99 | MGMT | 10.0.99.0/24 | DSW1 / DSW2 | SVIs |
| 666 | BLACKHOLE | — | — | Unused ports (shut) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on all trunks |

## 7. Configuration Files

| Device | Initial (latent faults) | Final solution |
|---|---|---|
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/initial/DSW2.cfg](configs/initial/DSW2.cfg) | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/initial/ASW2.cfg](configs/initial/ASW2.cfg) | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

Start from the **initial** configs. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

Keep a results table with one row per drill: *prediction*, *measured loss (pings
lost)*, *explanation*. VPCS sends one ping per second with `ping <ip> -t`, so lost
replies ≈ seconds of outage. Stop it with Ctrl+C.

**Task 1 — Baseline.** Load the initial configs, wait two minutes, then record:

```text
show spanning-tree vlan 10            ! on all four switches
show spanning-tree root               ! on DSW2
show etherchannel summary             ! on DSW1 and DSW2
show spanning-tree summary            ! mode and PortFast defaults on ASW1/ASW2
show spanning-tree vlan 10 detail | include occurr|from   ! topology-change counters
```

Compare with the intended roles in section 4 and note *every* difference, even if
pings work. (Hint: the baseline already reveals two of the four faults.)

**Task 2 — Drill A: EtherChannel member loss.** Start `ping 10.0.10.3 -t` on PC1
(DSW2's SVI, reached across Po1). On DSW1: `interface Gi0/0` → `shutdown`.
Record the loss, then `no shutdown`. Check `show etherchannel summary` and
`show spanning-tree vlan 10` on DSW2 during the failure.

**Task 3 — Drill B: Root-bridge failure.** Start `ping 10.0.10.12 -t` on PC1. On
DSW1 shut all uplinks at once so every neighbour sees a link-down event:

```text
DSW1(config)# interface range GigabitEthernet0/0 - 3
DSW1(config-if-range)# shutdown
```

Record the loss and run `show spanning-tree root` on DSW2 and ASW2. Which switch
is root now? Restore with `no shutdown`.

**Task 4 — Drill C: Edge-port flap.** On ASW1 `interface Gi1/0` → `shutdown`,
`no shutdown`, while PC2 pings PC1. Time how long PC1 stays unreachable after the
link comes up, and compare the topology-change counters on DSW1 before and after.

**Task 5 — Drill D: Silent failure.** Stop the DSW1 *node* in the emulator instead
of shutting its ports. Depending on the emulator, the neighbours' interfaces may
stay up/up, so failure is detected only by missing BPDUs: RSTP ages out a
neighbour's information after three missed hellos (3 × 2 s = 6 s); legacy 802.1D
waits for Max Age (20 s) and then listening + learning (2 × 15 s). Measure and
compare with Drill B. Start DSW1 again afterwards.

**Task 6 — Analyse and fix.** For each drill whose result differs from the design
intent, find the configuration that explains it (section 11), apply the smallest
fix, and repeat the drill. Fix in this order: bundle, root placement, STP mode,
edge ports.

**Task 7 — Report.** Write a half-page failure analysis: what failed, impact
(measured), root cause, fix, and how to prevent it (configuration standard,
`show` checks before sign-off).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show etherchannel summary` | DSW1, DSW2 | `Po1(SU)` with both members `(P)`; no `(s)` suspended or `(I)` stand-alone members |
| `show etherchannel 1 detail` / `show lacp neighbor` | DSW1, DSW2 | Both members bundled with LACP partner DSW1/DSW2 |
| `show spanning-tree root` | any | Root bridge ID priority 24586 (VLAN 10) = DSW1; after Drill B, 28682 = DSW2 |
| `show spanning-tree vlan 10` | ASW1, ASW2 | Protocol `rstp`; Gi0/0 Root FWD, Gi0/1 Altn BLK; Gi1/0 `P2p Edge` |
| `show spanning-tree summary` | ASW1, ASW2 | `Switch is in rapid-pvst mode`; PortFast/BPDU Guard defaults enabled |
| `show spanning-tree interface Gi1/0 portfast` | ASW1 | PortFast enabled on the PC port |
| `show spanning-tree inconsistentports` | DSW1, DSW2 | Empty in normal operation; lists ports blocked by Root Guard if an access switch claims root |
| `show spanning-tree vlan 10 detail \| include occurr` | DSW1 | Topology-change count does not increase when a PC port flaps |
| PC1 `ping 10.0.10.12 -t` during drills | PC1 | ≤ 2 lost replies for Drills A–C after the fixes |

## 10. Expected Output

Representative output after the fixes:

```text
DSW2# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        S - Layer2      U - in use
...
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi0/0(P)    Gi0/1(P)
```

```text
ASW2# show spanning-tree vlan 10

VLAN0010
  Spanning tree enabled protocol rstp
  Root ID    Priority    24586
             Address     5254.0001.0101
             Cost        4
             Port        1 (GigabitEthernet0/0)
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

  Bridge ID  Priority    32778  (priority 32768 sys-id-ext 10)
             Address     5254.0004.0101
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi0/0               Root FWD 4         128.1    P2p
Gi0/1               Altn BLK 4         128.2    P2p
Gi1/0               Desg FWD 4         128.5    P2p Edge
```

Representative measurements (your numbers will vary by emulator and host load):

| Drill | Initial configuration | After the fixes |
|---|---|---|
| A — Po1 member loss (PC1 → DSW2 SVI) | Po1 goes down; a few replies lost while DSW2 re-elects its root port | 0–1 lost |
| B — DSW1 ports shut (PC1 → PC2) | ~30 lost; ASW2 becomes root | 1–2 lost; DSW2 becomes root |
| C — PC1 port flap | ~30 s before PC1 answers; TC counter increments | PC1 answers as soon as the link is up |
| D — DSW1 node stopped | Up to ~50 s for ASW2 (legacy timers) | ~6 s (three missed hellos) |

## 11. Troubleshooting Scenarios

All four faults are present in `configs/initial/` and stay hidden until a drill
exposes them.

**Fault 1 — EtherChannel member suspended (exposed by Drill A)**

- *Symptoms:* Po1 is `(SU)` so the baseline "looks fine", but DSW2 shows `Gi0/1(s)`; a log such as `%EC-5-CANNOT_BUNDLE2: Gi0/1 is not compatible with Po1 and will be suspended (vlan mask is different)`. In Drill A, shutting the *active* member takes Po1 down completely instead of halving its bandwidth, and DSW2 must find a new root port through an access switch.
- *Diagnose:* `show etherchannel summary`; `show interfaces Gi0/1 switchport` vs `show interfaces Po1 switchport` on DSW2 (allowed VLAN lists differ); `show etherchannel 1 detail`.
- *Root cause:* a member-only `switchport trunk allowed vlan 10,99` under DSW2 Gi0/1. Every member must match the port-channel in speed, duplex, mode, native and allowed VLANs.
- *Fix:* DSW2 `interface Gi0/1` → `switchport trunk allowed vlan 10,20,99` (better: configure trunk settings on `interface Port-channel1` only, and let them propagate). If the port remains suspended, `shutdown` / `no shutdown` it.

**Fault 2 — No secondary root; an access switch wins the election (exposed by Drill B)**

- *Symptoms:* when DSW1 disappears, `show spanning-tree root` names **ASW2** (priority 28682 for VLAN 10) instead of DSW2. Traffic between the distribution switch and ASW1 transits an access switch. In the baseline you may also see the alternate port of the DSW2–ASW2 segment on DSW2 Gi0/3 rather than on ASW2 Gi0/1, because ASW2's bridge ID beats DSW2's when root path costs tie.
- *Diagnose:* `show spanning-tree vlan 10 bridge` on DSW2 (priority 32778 — default) and ASW2 (28682); `show running-config | include priority` on both. `show spanning-tree inconsistentports` stays empty because DSW2 has no Root Guard on Gi0/3.
- *Root cause:* DSW2 was never given `root secondary`, and ASW2 carries a stray `spanning-tree vlan 10,20,99 priority 28672` from staging; DSW2 Gi0/3 also lacks Root Guard.
- *Fix:* DSW2 `spanning-tree vlan 10,20,99 root secondary` (writes priority 28672) and `interface Gi0/3` → `spanning-tree guard root`; ASW2 `no spanning-tree vlan 10,20,99 priority 28672`. Repeat Drill B.

**Fault 3 — Legacy PVST+ on one access switch (exposed by Drills B and D)**

- *Symptoms:* PC2 (on ASW2) loses about 30 s of pings in Drill B and up to ~50 s in Drill D, while PC1 on ASW1 recovers in a second or two. This is the "some stations were down 40 s" report.
- *Diagnose:* ASW2 `show spanning-tree summary` → `Switch is in pvst mode`; `show spanning-tree vlan 10` shows `protocol ieee`; DSW ports facing ASW2 show `P2p Peer(STP)`. During the failure ASW2's Gi0/1 goes `LIS` → `LRN` → `FWD`.
- *Root cause:* 802.1D has no alternate-port fast transition and no proposal/agreement, so a blocked port waits Forward Delay twice (15 s + 15 s) — and first Max Age (20 s) when the failure is indirect. RSTP neighbours fall back to 802.1D on ports facing a legacy switch.
- *Fix:* ASW2 `spanning-tree mode rapid-pvst`. Repeat Drills B and D.

**Fault 4 — PortFast missing on the access switch (exposed by Drill C)**

- *Symptoms:* after ASW1 Gi1/0 comes up, PC1 is unreachable for about 30 s; the topology-change counter on DSW1 increments on every PC reboot, flushing MAC tables across VLAN 10.
- *Diagnose:* ASW1 `show spanning-tree interface Gi1/0 portfast` → disabled; `show spanning-tree vlan 10` shows Gi1/0 without `Edge`; `show spanning-tree summary` → `Portfast Default is disabled`, `Portfast Bpduguard Default is disabled`.
- *Root cause:* a non-edge designated port facing a host cannot use the RSTP proposal/agreement handshake (the PC sends no BPDUs), so it falls back to timer-based discarding → learning → forwarding, and its transition to forwarding generates a topology change.
- *Fix:* ASW1 `spanning-tree portfast default`, `spanning-tree portfast bpduguard default` and `spanning-tree portfast` on Gi1/0. Repeat Drill C.

## 12. Final Solution

DSW1 is root primary and DSW2 root secondary for VLANs 10, 20 and 99, both
running Rapid PVST+ with Root Guard on every downlink. Po1 bundles two
consistently configured LACP members. Both access switches run Rapid PVST+, keep
the default priority, and make every access port an edge port protected by BPDU
Guard. Configs: [DSW1.cfg](configs/final/DSW1.cfg) · [DSW2.cfg](configs/final/DSW2.cfg) ·
[ASW1.cfg](configs/final/ASW1.cfg) · [ASW2.cfg](configs/final/ASW2.cfg).

| Fault | Device | Change |
|---|---|---|
| 1 | DSW2 Gi0/1 | Member allowed VLANs aligned with Po1 (10,20,99) |
| 2 | DSW2, ASW2 | DSW2 priority 28672 + Root Guard on Gi0/3; stray ASW2 priority removed |
| 3 | ASW2 | `spanning-tree mode rapid-pvst` |
| 4 | ASW1 | PortFast + BPDU Guard defaults and PortFast on Gi1/0 |

## 13. Lessons Learned

- Redundancy that has never been failed is unproven. A green baseline says nothing about what happens on the backup path.
- A bundle that is `(SU)` can still be degraded; always read the member flags, not just the port-channel.
- Always set **both** a primary and a secondary root. Without a secondary, the next root is decided by default priorities and MAC addresses — often an access switch.
- One legacy-mode switch drags its ports back to 802.1D timing; the slowest switch sets the outage for its users.
- Link-down failures converge fastest; silent failures rely on BPDU aging. Design detection (UDLD, BFD at Layer 3) for the failures you cannot see.
- Measure with continuous pings and record numbers; a change board acts on measured impact, not on "it should be fine".

> **ملاحظة:** التكرار (Redundancy) الذي لم يُختبر بالفشل الفعلي غير مضمون. اختبر سقوط الـ Root وسقوط عضو من الـ EtherChannel وقِس مدة الانقطاع قبل اعتماد التصميم.

## 14. Cleanup and Reset

1. Make sure every interface you shut during the drills is back up (`show interfaces status | include disabled` on each switch) and DSW1 is running again.
2. Stop all continuous pings on the PCs (Ctrl+C) and clear them with `clear ip`.
3. To repeat the lab from the faulty state, rebuild with
   `python3 tools/gns3_lab.py build ccna/08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis --replace --start --push-configs --configs initial`
   or re-import a CML export made with `--configs initial`.
4. Manual reset: on each switch `write erase`, `delete flash:vlan.dat`, then `reload` without saving.
5. When finished, stop the nodes and delete the GNS3 project (or Stop → Wipe → Delete the CML lab).
