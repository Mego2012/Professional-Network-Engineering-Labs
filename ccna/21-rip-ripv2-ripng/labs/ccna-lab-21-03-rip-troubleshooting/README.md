# Lab 21-03 — RIP Troubleshooting: Auto-Summary, Version and Key Mismatches, Split Horizon and Hop Count

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-21-03-rip-troubleshooting` |
| Track / Module | CCNA — [21 RIP, RIPv2 and RIPng](../../README.md) (supplementary) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), unmanaged emulator switch (free). 5 nodes — fits CML-Free |
| Exam mapping | Supplementary — RIP is not on CCNA 200-301 v1.1; practises 3.1.f (metric) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Troubleshoot a RIPv2 network from a design specification using `show ip protocols`, `show ip rip database`, `show ip route` and `debug ip rip`.
- Recognise the symptom of auto-summary on a discontiguous network (an equal-cost classful summary) and fix it.
- Distinguish a version mismatch, an authentication mismatch and a passive/unicast design by their debug messages.
- Explain why split horizon breaks spoke-to-spoke reachability on a hub-and-spoke network and disable it only where needed.
- Find routes made unreachable by the 15-hop limit and the `offset-list` that caused it.
- Explain why one fault can hide another and work in a sensible order.

## 2. Scenario

A retail chain connects two shops (R2, R3) to head office (R1) over a provider
hub-and-spoke Ethernet service on which **the shops cannot reach each other at
Layer 2 — only the hub**. A warehouse router (R4) hangs off a separate link from R1.
The previous engineer documented the design but left before finishing; a contractor
then "tidied up" the configs. The help desk reports:

| Ticket | Report |
|---|---|
| T1 | From head office, pings to shop 3's LAN (172.16.3.1) work from some HQ source addresses and fail from others. |
| T2 | Shop 2's router has no routes to anything except its own networks. |
| T3 | Shop 3 can reach head office but not shop 2. |
| T4 | The warehouse (R4) is completely isolated. |
| T5 | (Appears after T4 is fixed) The warehouse reaches head office but no shop. |

The design specification:

| Item | Intended |
|---|---|
| Protocol | RIPv2 everywhere, `no auto-summary` on every router |
| Spokes | `passive-interface default` and `neighbor 10.0.123.1` (unicast updates to the hub only — this is how the lab emulates a provider service where spokes cannot hear each other) |
| Hub R1 | Re-advertises spoke routes to the other spokes; transit interfaces Gi0/0 and Gi0/1 not passive |
| R1–R4 link | MD5 authentication, key chain `RIP-KEYS`, key ID 1, key string `CHANGE_ME_LAB_ONLY` |
| Metrics | Plain hop count; no offset-lists |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Hub, HQ LAN | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| R2, R3 | Shop spokes | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 2 |
| R4 | Warehouse | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SW1 | Shared hub-and-spoke segment | GNS3 built-in Ethernet switch / EVE-NG or CML unmanaged switch | 1 |

Licensing and images: IOSv is a CML reference-platform image; GNS3/EVE-NG need a
legally obtained image. The unmanaged switch is free and, in CML, carries no node
licence. LANs are loopbacks, so no host images are needed.

> **Why unicast spokes?** A real hub-and-spoke WAN (Frame Relay, DMVPN, a provider
> E-Tree service) stops spokes hearing each other's multicast updates. Emulators do not
> offer that easily, so the spokes here are passive on Gi0/0 and send unicast updates
> to the hub with `neighbor 10.0.123.1`. Each spoke therefore hears only the hub —
> exactly the condition in which split horizon on the hub matters. Data traffic between
> spokes still flows through the hub because the hub advertises itself as the next hop.

## 4. Topology

```mermaid
flowchart TB
    R2["R2 shop 2<br/>Lo1 172.16.2.0/24<br/>Gi0/0 .2"] -- "port2" --- SW1["SW1 unmanaged<br/>10.0.123.0/24<br/>(spokes send unicast to hub only)"]
    R3["R3 shop 3<br/>Lo1 172.16.3.0/24<br/>Gi0/0 .3"] -- "port3" --- SW1
    SW1 -- "port1" --- R1["R1 hub<br/>Lo1 10.0.10.0/24<br/>Gi0/0 .1"]
    R1 -- "Gi0/1 .1 — 10.255.14.0/30 — Gi0/0 .2<br/>MD5 key chain RIP-KEYS" --- R4["R4 warehouse<br/>Lo1 10.0.40.0/24"]
```

172.16.2.0/24 and 172.16.3.0/24 belong to the classful network 172.16.0.0/16, which is
**discontiguous**: its two parts are separated by network 10.0.0.0.

## 5. IP Addressing Table

| Device | Interface | IPv4 | RIP role | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | passive | Identity |
| R1 | Lo1 | 10.0.10.1/24 | passive | Simulated HQ LAN |
| R1 | Gi0/0 | 10.0.123.1/24 | active, split horizon off | Hub-and-spoke segment (SW1 port1) |
| R1 | Gi0/1 | 10.255.14.1/30 | active, MD5 | To R4 |
| R2 | Lo0 / Lo1 | 10.0.0.2/32 / 172.16.2.1/24 | passive | Identity / shop LAN |
| R2 | Gi0/0 | 10.0.123.2/24 | passive + `neighbor 10.0.123.1` | SW1 port2 |
| R3 | Lo0 / Lo1 | 10.0.0.3/32 / 172.16.3.1/24 | passive | Identity / shop LAN |
| R3 | Gi0/0 | 10.0.123.3/24 | passive + `neighbor 10.0.123.1` | SW1 port3 |
| R4 | Lo0 / Lo1 | 10.0.0.4/32 / 10.0.40.1/24 | passive | Identity / warehouse LAN |
| R4 | Gi0/0 | 10.255.14.2/30 | active, MD5 | To R1 |

## 6. VLAN Table

Not applicable — SW1 is an unmanaged switch with a single flat segment (10.0.123.0/24).

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |

SW1 needs no configuration. Machine-readable topology: [lab.yaml](lab.yaml). Do not
diff initial against final until you have finished.

## 8. Implementation Steps

**Task 1 — Build and baseline.** Load the initial configs and wait **four minutes**
(one flush interval) so that stale routes from the boot sequence have aged out. On
every router save:

```text
show ip protocols
show ip route rip
show ip rip database
```

**Task 2 — Draw what each router knows.** For each router, list which of these
prefixes it has and with which metric: 10.0.10.0/24, 172.16.2.0/24, 172.16.3.0/24,
10.0.40.0/24. Compare with the specification: every router should know every prefix,
spokes with metric 1–2, R4 with metric 2.

**Task 3 — Start at the hub (ticket T1).** On R1 run `show ip route 172.16.0.0`,
`ping 172.16.3.1 source Loopback0` and `ping 172.16.3.1 source Loopback1`. Explain the result, find the two routers responsible with
`show ip protocols` and `show ip rip database`, and correct them.

**Task 4 — Shop 2 learns nothing (ticket T2).** On R2 run `debug ip rip` for one
minute. Read the message attached to updates from 10.0.123.1, then compare the
"Interface / Send / Recv" columns of `show ip protocols` on R2 with the hub.

**Task 5 — Shops cannot reach each other (ticket T3).** Once R2 receives updates, check
whether R2 has 172.16.3.0/24 and R3 has 172.16.2.0/24. On R1, `debug ip rip` and look
at what R1 sends out of Gi0/0. Decide where split horizon must be disabled — and
where it must **not** be.

**Task 6 — Warehouse isolated (ticket T4).** On R4 and R1, `debug ip rip` and
`show key chain`. Compare key IDs, not just key strings.

**Task 7 — Warehouse reaches HQ only (ticket T5).** After Task 6 fix, compare the
metrics in `show ip route rip` on R4 with the hop count you expect. Use `debug ip rip`
on R4 to see the metrics that arrive, then `show running-config | section router rip`.

**Task 8 — Prove it.** Run the full verification in section 9 from every router.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route rip` | R1 | 172.16.2.0/24 via 10.0.123.2 and 172.16.3.0/24 via 10.0.123.3 (separate /24s, metric 1); 10.0.40.0/24 via 10.255.14.2 |
| `show ip protocols` | R2, R3 | Send 2 / Recv 2 on Gi0/0, "Automatic network summarization is not in effect", passive Gi0/0, neighbor 10.0.123.1 listed under sources |
| `show ip route rip` | R2 | 172.16.3.0/24 [120/2] via 10.0.123.1, 10.0.40.0/24 [120/2] via 10.0.123.1 |
| `show ip interface GigabitEthernet0/0 \| include split` | R1 | "Split horizon is disabled" — on the hub's Gi0/0 only |
| `show key chain` | R1, R4 | Key 1 on both |
| `show ip route rip` | R4 | 172.16.2.0/24 and 172.16.3.0/24 [120/2], 10.0.10.0/24 [120/1] |
| `ping 172.16.3.1 source 172.16.2.1` | R2 | Spoke-to-spoke through the hub |
| `ping 172.16.2.1 source 10.0.40.1` | R4 | Warehouse to shop |

## 10. Expected Output

Representative output in the faulty state:

```text
R1# show ip route 172.16.0.0
Routing entry for 172.16.0.0/16
  Known via "rip", distance 120, metric 1
  Redistributing via rip
  Last update from 10.0.123.3 on GigabitEthernet0/0, 00:00:11 ago
  Routing Descriptor Blocks:
    10.0.123.2, from 10.0.123.2, 00:00:21 ago, via GigabitEthernet0/0
      Route metric is 1, traffic share count is 1
  * 10.0.123.3, from 10.0.123.3, 00:00:11 ago, via GigabitEthernet0/0
      Route metric is 1, traffic share count is 1
```

```text
R1# ping 172.16.3.1 source Loopback0
Sending 5, 100-byte ICMP Echos to 172.16.3.1, timeout is 2 seconds:
Packet sent with a source address of 10.0.0.1
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/3 ms
R1# ping 172.16.3.1 source Loopback1
Packet sent with a source address of 10.0.10.1
.....
Success rate is 0 percent (0/5)
```

(CEF load-shares per source/destination pair by default, so one pair always takes the
same path: some pairs reach R3 and succeed, others are sent to R2, which drops them.
Which source succeeds depends on the hash.)

```text
R2# debug ip rip
RIP: ignored v2 packet from 10.0.123.1 (illegal version)
RIP: sending v2 update to 10.0.123.1 via GigabitEthernet0/0 (10.0.123.2)
```

```text
R2# show ip protocols | include Interface|GigabitEthernet0/0
    Interface             Send  Recv  Triggered RIP  Key-chain
    GigabitEthernet0/0    2     1          No        none
```

```text
R1# debug ip rip
RIP: sending v2 update to 224.0.0.9 via GigabitEthernet0/0 (10.0.123.1)
RIP: build update entries
        10.0.0.1/32 via 0.0.0.0, metric 1, tag 0
        10.0.10.0/24 via 0.0.0.0, metric 1, tag 0
        10.255.14.0/30 via 0.0.0.0, metric 1, tag 0
```

(No 172.16.x routes and no 10.0.0.2/10.0.0.3 out of Gi0/0 — split horizon removes
everything R1 learned on that interface.)

```text
R4# debug ip rip
RIP: ignored v2 packet from 10.255.14.1 (invalid authentication)
```

After the key ID is fixed, R4 receives the routes, but the offset-list adds 14:

```text
R4# debug ip rip
RIP: received v2 update from 10.255.14.1 on GigabitEthernet0/0
        10.0.0.1/32 via 0.0.0.0 in 15 hops
        10.0.10.0/24 via 0.0.0.0 in 15 hops
        10.0.123.0/24 via 0.0.0.0 in 15 hops
        172.16.2.0/24 via 0.0.0.0 in 16 hops  (inaccessible)
        172.16.3.0/24 via 0.0.0.0 in 16 hops  (inaccessible)
```

Final state:

```text
R2# show ip route rip
      10.0.0.0/8 is variably subnetted, 9 subnets, 3 masks
R        10.0.0.1/32 [120/1] via 10.0.123.1, 00:00:18, GigabitEthernet0/0
R        10.0.0.3/32 [120/2] via 10.0.123.1, 00:00:18, GigabitEthernet0/0
R        10.0.0.4/32 [120/2] via 10.0.123.1, 00:00:18, GigabitEthernet0/0
R        10.0.10.0/24 [120/1] via 10.0.123.1, 00:00:18, GigabitEthernet0/0
R        10.0.40.0/24 [120/2] via 10.0.123.1, 00:00:18, GigabitEthernet0/0
R        10.255.14.0/30 [120/1] via 10.0.123.1, 00:00:18, GigabitEthernet0/0
      172.16.0.0/16 is variably subnetted, 3 subnets, 2 masks
R        172.16.3.0/24 [120/2] via 10.0.123.1, 00:00:18, GigabitEthernet0/0
```

## 11. Troubleshooting Scenarios

The five faults, in a sensible order of investigation:

**Fault 1 — Auto-summary with a discontiguous network (R2 and R3)**

- *Symptoms:* T1 — R1 has `172.16.0.0/16` via both spokes; depending on the CEF hash, traffic for one shop is sent to the other shop and dropped.
- *Diagnose:* `show ip protocols` on R2/R3 → "Automatic network summarization is in effect"; `show ip rip database` on R1 shows only the /16.
- *Root cause:* `auto-summary` summarises 172.16.x.0/24 to the classful /16 when advertising out of a 10.x interface.
- *Fix:* `no auto-summary` under `router rip` on R2 and R3. Wait for the /16 to age out of R1 (up to 240 s) or `clear ip route *` on R1 in the lab.

**Fault 2 — Receive-version mismatch (R2)**

- *Symptoms:* T2 — R2 has no RIP routes, but R1 learns R2's routes (one-way).
- *Diagnose:* `debug ip rip` → `ignored v2 packet ... (illegal version)`; `show ip protocols` → Recv 1 on Gi0/0.
- *Root cause:* interface command `ip rip receive version 1` overrides `version 2` for receiving.
- *Fix:* `no ip rip receive version 1` on R2 Gi0/0.

**Fault 3 — Split horizon on the hub (R1)**

- *Symptoms:* T3 — each shop learns HQ routes but not the other shop.
- *Diagnose:* `debug ip rip` on R1: no spoke routes in updates out of Gi0/0; `show ip interface GigabitEthernet0/0` → "Split horizon is enabled".
- *Root cause:* the hub learned both spoke routes on Gi0/0 and split horizon forbids advertising them back out of Gi0/0; the spokes cannot hear each other directly.
- *Fix:* `no ip split-horizon` on R1 Gi0/0 **only**. Leave it enabled on the point-to-point link to R4 and on the spokes.

**Fault 4 — MD5 key ID mismatch (R4)**

- *Symptoms:* T4 — R1 and R4 exchange nothing.
- *Diagnose:* `debug ip rip` → `invalid authentication` on both; `show key chain` → R1 key 1, R4 key 2 (same string).
- *Fix:* on R4 `key chain RIP-KEYS`, `no key 2`, `key 1`, `key-string CHANGE_ME_LAB_ONLY`.

**Fault 5 — Hop count pushed past 15 (R4)**

- *Symptoms:* T5 — after Fault 4 is fixed, R4 learns HQ routes with metric 15 but no shop routes.
- *Diagnose:* `debug ip rip` on R4 shows metrics of 15 and 16 (`inaccessible`); `show ip protocols` → "Incoming routes in GigabitEthernet0/0 will have 14 added to metric if on list 0".
- *Root cause:* `offset-list 0 in 14 GigabitEthernet0/0` adds 14 hops to every route; anything two hops away becomes 16 = unreachable.
- *Fix:* `no offset-list 0 in 14 GigabitEthernet0/0`. If a backup link must be de-preferred, add a small offset (1–2) and only for the prefixes that need it.

## 12. Final Solution

All routers run RIPv2 with `no auto-summary`. Spokes send unicast updates to the hub
and receive version 2; the hub has split horizon disabled on its hub-and-spoke
interface only, so each shop learns the other shop through the hub. R1 and R4
authenticate with MD5 key 1, and no offset-list distorts hop counts. Every router
reaches every LAN with metrics of 1–2.
Complete configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- An equal-cost classful summary from two directions is the fingerprint of auto-summary on a discontiguous network.
- `debug ip rip` names the reason an update is dropped: *illegal version* versus *invalid authentication*.
- Interface-level `ip rip send/receive version` overrides the process `version` — check `show ip protocols`, not just the `router rip` block.
- Split horizon is right almost everywhere; disable it only on a hub's multipoint interface.
- With MD5, key **IDs** must match as well as key strings.
- An `offset-list` can silently push routes past RIP's 15-hop limit.
- One fault can hide another (Fault 5 was invisible until Fault 4 was fixed); re-baseline after every fix.

> **ملاحظة:** الرسالة `illegal version` تعني عدم تطابق إصدار RIP، أما `invalid authentication` فتعني اختلاف المصادقة (رقم المفتاح أو النص أو النوع).

## 14. Cleanup and Reset

1. `undebug all` on every router.
2. To repeat the lab: reload the initial configs (`configure replace` from a saved copy or a clean `write erase` + paste) and wait four minutes before starting.
3. To reuse the routers: `no router rip`, `no key chain RIP-KEYS`, and on R1 Gi0/0 `ip split-horizon`.
4. Full reset: `write erase` and `reload` without saving on R1–R4; SW1 has no configuration.
5. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-03-rip-troubleshooting --replace`. CML: Stop → Wipe → Delete the lab.
