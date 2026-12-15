# Lab 21-01 — RIPv2 Basics: Hop-Count Path Choice, Verification, Debug and Convergence

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-21-01-ripv2-basics` |
| Track / Module | CCNA — [21 RIP, RIPv2 and RIPng](../../README.md) (supplementary) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | Supplementary — RIP is not on CCNA 200-301 v1.1; practises 3.1 (routing table) and 3.2.b (AD) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Enable RIPv2 on three routers with `version 2`, `no auto-summary`, `network` and a passive LAN interface.
- Explain the default version behaviour of `router rip` from `show ip protocols`.
- Read `R` routes: code, prefix, `[120/hops]`, next hop, age and equal-cost paths.
- Show that RIP chooses the path with the fewest hops even when it is the slowest link.
- Use `show ip rip database` and `debug ip rip` to follow updates, split horizon and triggered updates.
- Compare RIP's administrative distance (120) with a static route (1) and a floating static (130).
- Measure the difference between a link-down failure (seconds) and a silent failure (minutes).

## 2. Scenario

A small manufacturer has three sites in a triangle. R1 (offices) and R3 (warehouse)
are joined by an old 10 Mb/s leased line; both also connect through R2 (production)
over gigabit links. The plant engineers asked for "the simplest routing protocol
possible", so RIPv2 is being trialled. You must configure it, prove that all sites
reach each other, and write down how RIP chooses paths and how long it takes to
recover from failures — the operations manager suspects the slow link will be
preferred and that failover will be slow.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2, R3 | RIPv2 routers | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 or 2911 | 3 |
| PC1, PC3 | Test hosts | VPCS or Alpine Linux (CML) | PC-PT | 2 |

Licensing and images: IOSv is a CML reference-platform image; GNS3/EVE-NG need a
legally obtained image. CML-Free runs the 5 nodes with IOL-XE (`--profile free`).
VPCS is free; Packet Tracer 8.x is free with a Networking Academy account.

> **Packet Tracer mapping:** ISR4331 interfaces are `Gi0/0/0`–`Gi0/0/2` (map `Gi0/N` →
> `Gi0/0/N`); a 2911 uses `Gi0/0`–`Gi0/2` like IOSv but has no Gi0/3. Packet Tracer
> supports every RIP command here; `debug ip rip` output is shorter.

## 4. Topology

```mermaid
flowchart TB
    PC1["PC1<br/>10.0.10.10"] -- "Gi0/2 10.0.10.0/24 (passive)" --- R1["R1<br/>Lo0 10.0.0.1"]
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>1 Gb/s" --- R2["R2<br/>Lo0 10.0.0.2<br/>Lo1 10.0.20.1/24"]
    R2 -- "Gi0/1 .1 — 10.255.23.0/30 — Gi0/0 .2<br/>1 Gb/s" --- R3["R3<br/>Lo0 10.0.0.3"]
    R1 -- "Gi0/1 .1 — 10.255.13.0/30 — Gi0/1 .2<br/>10 Mb/s (bandwidth 10000)" --- R3
    R3 -- "Gi0/2 10.0.30.0/24 (passive)" --- PC3["PC3<br/>10.0.30.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Identity |
| R1 | Gi0/0 | 10.255.12.1/30 | To R2 Gi0/0 |
| R1 | Gi0/1 | 10.255.13.1/30 | To R3 Gi0/1, 10 Mb/s |
| R1 | Gi0/2 | 10.0.10.1/24 | LAN PC1 (passive) |
| R2 | Loopback0 | 10.0.0.2/32 | Identity |
| R2 | Loopback1 | 10.0.20.1/24 | Simulated production LAN |
| R2 | Gi0/0 | 10.255.12.2/30 | To R1 Gi0/0 |
| R2 | Gi0/1 | 10.255.23.1/30 | To R3 Gi0/0 |
| R3 | Loopback0 | 10.0.0.3/32 | Identity |
| R3 | Gi0/0 | 10.255.23.2/30 | To R2 Gi0/1 |
| R3 | Gi0/1 | 10.255.13.2/30 | To R1 Gi0/1, 10 Mb/s |
| R3 | Gi0/2 | 10.0.30.1/24 | LAN PC3 (passive) |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | Host |
| PC3 | eth0 | 10.0.30.10/24, GW 10.0.30.1 | Host |

## 6. VLAN Table

Not applicable — no switches; all router ports are routed interfaces.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Start from blank routers and paste
only the part of each final configuration **above** `router rip`; configure RIP by hand.

## 8. Implementation Steps

**Task 1 — Addressing.** Apply the interface part of each final config. Verify with
`show ip interface brief` and ping every directly connected neighbour. Configure the
hosts (VPCS `ip 10.0.10.10/24 10.0.10.1`, `ip 10.0.30.10/24 10.0.30.1`).

**Task 2 — Start RIP without a version and look.** On R1 only:

```text
router rip
 network 10.0.0.0
```

Run `show ip protocols` and note "Default version control: send version 1, receive any
version" and "Automatic network summarization is in effect" (or "not in effect",
depending on the release). Plain `router rip` speaks classful RIPv1.

**Task 3 — RIPv2 on all routers.**

```text
router rip
 version 2
 no auto-summary
 network 10.0.0.0
```

Add `passive-interface GigabitEthernet0/2` on R1 and R3 (the host LANs). The
`network` command is classful: `network 10.0.0.0` enables RIP on every 10.x interface,
including the loopbacks.

**Task 4 — Read the routing table.** On R1: `show ip route rip`. Identify for each route
the code, prefix/mask, `[AD/metric]`, next hop, age and exit interface. Find the
prefix with two equal-cost next hops.

**Task 5 — Hop count beats bandwidth.** On R1 run `show ip route 10.0.30.0` and
`traceroute 10.0.30.10`. Traffic uses the 10 Mb/s link because it is **one** hop; the
gigabit path through R2 is two. Note that `bandwidth 10000` on Gi0/1 has no effect on
RIP. (OSPF would choose the other path — see Module 10.)

**Task 6 — Watch updates.** On R2:

```text
R2# debug ip rip
```

Wait 30 seconds. Identify an update sent to 224.0.0.9, the routes inside it and their
metrics, and confirm split horizon: R2's update toward R1 does **not** contain R1's own
LAN 10.0.10.0/24. Stop with `undebug all`. Then compare `show ip rip database` with
`show ip route rip`.

**Task 7 — Administrative distance.** On R1 add a static route that forces traffic for
PC3's LAN through R2:

```text
R1(config)# ip route 10.0.30.0 255.255.255.0 10.255.12.2
R1# show ip route 10.0.30.0
```

The static (AD 1) replaces the RIP route (AD 120). Replace it with a floating static:

```text
R1(config)# no ip route 10.0.30.0 255.255.255.0 10.255.12.2
R1(config)# ip route 10.0.30.0 255.255.255.0 10.255.12.2 130
```

RIP is back in the table; the static only appears if RIP loses the route.
Remove the floating static at the end of the task.

**Task 8 — Link-down convergence.** Start a continuous ping from PC1 to PC3
(`ping 10.0.30.10 -t` in VPCS), then on R1 `interface GigabitEthernet0/1`,
`shutdown`. Count the lost replies (typically 0–2): the connected route vanishes, a
triggered update goes out, and R1 uses the path through R2. `no shutdown` afterwards.

**Task 9 — Silent-failure convergence.** Simulate a neighbour that stops talking
without any interface going down. On R3:

```text
R3(config)# router rip
R3(config-router)# passive-interface GigabitEthernet0/1
```

On R1 watch `show ip route 10.0.30.0` every 30 seconds and `show ip protocols`
(last update time of 10.255.13.2). The route stays via 10.255.13.2 while its age grows;
after 180 s it is marked "possibly down"; around 240 s it is flushed and the path via
R2 (`[120/2]`) is installed. Traffic to PC3 is black-holed for most of that time.
Remove the passive interface on R3 at the end.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip protocols` | R1 | Send/receive version 2, timers 30/180/180/240, "Automatic network summarization is not in effect", network 10.0.0.0, passive Gi0/2, sources 10.255.12.2 and 10.255.13.2 |
| `show ip route rip` | R1 | Six `R` routes (10.0.0.2/32, 10.0.0.3/32, 10.0.20.0/24, 10.0.30.0/24, 10.255.23.0/30 twice) with `[120/1]` |
| `show ip route 10.0.30.0` | R1 | "Known via rip, distance 120, metric 1", next hop 10.255.13.2 |
| `show ip rip database` | R2 | All prefixes, including directly connected ones, with the advertising neighbour |
| `debug ip rip` | R2 | v2 updates to 224.0.0.9 every ~30 s; split horizon visible |
| `traceroute 10.0.30.10` | R1 | One hop via 10.255.13.2 (slow link) |
| PC1 `ping 10.0.30.10` | PC1 | End-to-end reachability |

## 10. Expected Output

Representative output (timers, ages and next-due values will differ):

```text
R1# show ip protocols
*** IP Routing is NSF aware ***

Routing Protocol is "rip"
  Outgoing update filter list for all interfaces is not set
  Incoming update filter list for all interfaces is not set
  Sending updates every 30 seconds, next due in 14 seconds
  Invalid after 180 seconds, hold down 180, flushed after 240
  Redistributing: rip
  Default version control: send version 2, receive version 2
    Interface             Send  Recv  Triggered RIP  Key-chain
    GigabitEthernet0/0    2     2          No        none
    GigabitEthernet0/1    2     2          No        none
    Loopback0             2     2          No        none
  Automatic network summarization is not in effect
  Maximum path: 4
  Routing for Networks:
    10.0.0.0
  Passive Interface(s):
    GigabitEthernet0/2
  Routing Information Sources:
    Gateway         Distance      Last Update
    10.255.12.2          120      00:00:09
    10.255.13.2          120      00:00:21
  Distance: (default is 120)
```

```text
R1# show ip route rip
      10.0.0.0/8 is variably subnetted, 12 subnets, 3 masks
R        10.0.0.2/32 [120/1] via 10.255.12.2, 00:00:09, GigabitEthernet0/0
R        10.0.0.3/32 [120/1] via 10.255.13.2, 00:00:21, GigabitEthernet0/1
R        10.0.20.0/24 [120/1] via 10.255.12.2, 00:00:09, GigabitEthernet0/0
R        10.0.30.0/24 [120/1] via 10.255.13.2, 00:00:21, GigabitEthernet0/1
R        10.255.23.0/30 [120/1] via 10.255.13.2, 00:00:21, GigabitEthernet0/1
                        [120/1] via 10.255.12.2, 00:00:09, GigabitEthernet0/0
```

```text
R2# show ip rip database
10.0.0.0/8    auto-summary
10.0.0.1/32
    [1] via 10.255.12.1, 00:00:17, GigabitEthernet0/0
10.0.0.2/32    directly connected, Loopback0
10.0.0.3/32
    [1] via 10.255.23.2, 00:00:04, GigabitEthernet0/1
10.0.10.0/24
    [1] via 10.255.12.1, 00:00:17, GigabitEthernet0/0
10.0.20.0/24    directly connected, Loopback1
10.0.30.0/24
    [1] via 10.255.23.2, 00:00:04, GigabitEthernet0/1
10.255.12.0/30    directly connected, GigabitEthernet0/0
10.255.13.0/30
    [1] via 10.255.12.1, 00:00:17, GigabitEthernet0/0
    [1] via 10.255.23.2, 00:00:04, GigabitEthernet0/1
10.255.23.0/30    directly connected, GigabitEthernet0/1
```

```text
R2# debug ip rip
RIP protocol debugging is on
RIP: sending v2 update to 224.0.0.9 via GigabitEthernet0/0 (10.255.12.2)
RIP: build update entries
        10.0.0.2/32 via 0.0.0.0, metric 1, tag 0
        10.0.0.3/32 via 0.0.0.0, metric 2, tag 0
        10.0.20.0/24 via 0.0.0.0, metric 1, tag 0
        10.0.30.0/24 via 0.0.0.0, metric 2, tag 0
        10.255.23.0/30 via 0.0.0.0, metric 1, tag 0
RIP: received v2 update from 10.255.23.2 on GigabitEthernet0/1
        10.0.0.3/32 via 0.0.0.0 in 1 hops
        10.0.30.0/24 via 0.0.0.0 in 1 hops
        10.255.13.0/30 via 0.0.0.0 in 1 hops
```

(10.0.0.1/32, 10.0.10.0/24 and 10.255.13.0/30 learned from R1 are missing from the update
toward R1 — split horizon.)

During the silent failure (Task 9), about 3 minutes after R3 went passive on Gi0/1:

```text
R1# show ip route 10.0.30.0
Routing entry for 10.0.30.0/24
  Known via "rip", distance 120, metric 4294967295 (inaccessible)
  Redistributing via rip
  Last update from 10.255.13.2 on GigabitEthernet0/1, 00:03:05 ago
  Hold down timer is running
  Routing Descriptor Blocks:
  * 10.255.13.2, from 10.255.13.2, 00:03:05 ago, via GigabitEthernet0/1
      Route metric is 4294967295, traffic share count is 1
```

```text
R1# show ip route rip | include 10.0.30
R        10.0.30.0/24 is possibly down,
          routing via 10.255.13.2, GigabitEthernet0/1
```

## 11. Troubleshooting Scenarios

**Fault A — RIP version 1 left on one router**

- *Break it:* on R3 `router rip`, `version 1`.
- *Symptoms:* R3 now sends only v1 and accepts only v1, while R1 and R2 send and accept only v2. After the invalid and flush timers (3–4 minutes) R1 and R2 lose R3's LAN and loopback, and R3 loses every RIP route — the failure is silent and both directions break.
- *Diagnose:* `show ip protocols` on R3 (send 1, receive 1); `debug ip rip` on R2 shows `RIP: ignored v1 packet from 10.255.23.2 (illegal version)`.
- *Fix:* `version 2` on R3.

**Fault B — Transit interface made passive**

- *Break it:* on R2 `passive-interface GigabitEthernet0/0`.
- *Symptoms:* R1 loses R2's routes after the timers expire (and reaches them through R3 instead), but R2 still learns R1's routes — a one-way problem.
- *Diagnose:* `show ip protocols` on R2 lists Gi0/0 under "Passive Interface(s)"; `debug ip rip` on R2 shows updates received but none sent on Gi0/0.
- *Fix:* `no passive-interface GigabitEthernet0/0`.

**Fault C — Network statement missing**

- *Break it:* on R3 `no network 10.0.0.0`.
- *Symptoms:* R3 neither sends nor processes RIP updates; its LAN disappears from R1 and R2 after the flush timer.
- *Diagnose:* `show ip protocols` on R3 — "Routing for Networks:" is empty.
- *Fix:* `network 10.0.0.0`.

**Fault D — Static route silently overrides RIP**

- *Break it:* on R1 add the AD-1 static route from Task 7 (`ip route 10.0.30.0 255.255.255.0 10.255.12.2`), then on R2 `shutdown` Gi0/1 (the R2–R3 link).
- *Symptoms:* PC1 cannot reach PC3, although R1 and R3 are directly connected and RIP is healthy.
- *Diagnose:* `show ip route 10.0.30.0` on R1 — "Known via static, distance 1"; the next hop 10.255.12.2 is still reachable, so the static stays installed. `traceroute 10.0.30.10` stops at R2, which has no route to 10.0.30.0/24 any more.
- *Root cause:* the static route (AD 1) hides RIP's route (AD 120) and does not track the path beyond its next hop.
- *Fix:* remove the static or make it floating (`... 10.255.12.2 130`); `no shutdown` on R2 Gi0/1.

## 12. Final Solution

R1, R2 and R3 run RIPv2 with `no auto-summary` and `network 10.0.0.0`; the host LANs
on R1 and R3 are passive. Every router learns every prefix with hop-count metrics;
R1 reaches 10.0.30.0/24 over the one-hop 10 Mb/s link and load-shares to
10.255.23.0/30. No static routes remain.
Complete configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg).

## 13. Lessons Learned

- `router rip` alone speaks RIPv1; always add `version 2` and `no auto-summary`.
- RIP counts hops only — it ignores bandwidth, so slow links win if they are shorter.
- The route age in `show ip route` resets every 30 s while updates arrive; a growing age is the first sign of a silent failure.
- Link failures converge in seconds; silent failures take minutes because of invalid, hold-down and flush timers.
- AD decides between protocols: a static route (1) always beats RIP (120) unless you make it floating.

> **ملاحظة:** بروتوكول RIP يختار المسار الأقل عدداً من القفزات حتى لو كان أبطأ، لأنه لا ينظر إلى سرعة الوصلة.

## 14. Cleanup and Reset

1. Remove leftovers: `no ip route 10.0.30.0 255.255.255.0 10.255.12.2 130` on R1, `no passive-interface GigabitEthernet0/1` on R3, `undebug all` on every router.
2. To reuse the routers without RIP: `no router rip` on R1, R2 and R3.
3. Full reset: `write erase` and `reload` without saving; `clear ip` on the VPCS hosts.
4. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-01-ripv2-basics --replace`. CML: Stop → Wipe → Delete the lab.
