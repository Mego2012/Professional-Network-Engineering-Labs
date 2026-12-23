# Lab 02-02 — EIGRP Classic and Named Mode Side by Side: IPv4/IPv6 Address Families, Authentication, Metrics and DUAL

**Scope:** Exam — ENARSI 300-410 v1.1 (1.9.a, 1.9.b, 1.9.c, 1.9.d, 1.9.e, 1.9.f); ENCOR 350-401 v1.2 3.2.a.

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-02-02-eigrp-classic-named-dual-stack-metrics` |
| Track / Module | CCNP ENARSI — [02 Advanced EIGRP](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 110 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image, ~4 GB RAM each; CML-Free uses IOL-XE). 3 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.9.a, 1.9.b, 1.9.c, 1.9.d, 1.9.e, 1.9.f; ENCOR 350-401 v1.2 — 3.2.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

The module's **fundamentals** lab. The troubleshooting labs build on it:
[02-03](../enarsi-lab-02-03-eigrp-vrf-lite-dual-stack-fault-hunt/README.md) (intermediate, VRF-Lite) and
[02-04](../enarsi-lab-02-04-eigrp-dual-metrics-ucmp-fault-hunt/README.md) (advanced). Lab [02-01](../enarsi-lab-02-01-eigrp-named-mode/README.md) is an IPv4 fault hunt.

## 1. Objective

- Configure EIGRP for IPv4 and IPv6 in **classic mode** and in **named mode**, and recognise each style's commands and show output.
- Interoperate classic and named routers in one autonomous system with MD5 key-chain authentication for both address families.
- Read the K-values and compute a classic (32-bit) and a wide (64-bit) composite metric by hand; explain `metric rib-scale`.
- Identify successor, feasible distance, reported distance and feasible successor; prove that a feasible successor gives failover without a query.
- Use `variance` for unequal-cost load balancing and verify the traffic share.
- Configure a stub router and verify how it limits advertisements and query scope.

## 2. Scenario

An enterprise is moving from classic-mode EIGRP to named mode one router at a time. HQ router R1 will stay in classic mode until its next
maintenance window; R2 and R3 are new and already use named mode. IPv6 is being added at the same time. Before the rollout the team wants a lab
that proves the two styles interoperate, that authentication works for both address families, and that everyone can read metrics and DUAL state
from either style of output. The R1–R3 link is a slower metro circuit (`delay 100` on both ends).

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ, classic mode | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | Distribution, named mode | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | Branch, named mode | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1 HQ (classic)<br/>Lo0 10.0.0.1 · Lo1 10.1.0.0/24<br/>2001:db8:1::/64"] -- "Gi1 — Gi1<br/>10.255.12.0/30 · 2001:db8:ffff:12::/64" --- R2["R2 (named)<br/>Lo0 10.0.0.2 · Lo1 10.2.0.0/24"]
    R2 -- "Gi2 — Gi1<br/>10.255.23.0/30 · 2001:db8:ffff:23::/64" --- R3["R3 (named)<br/>Lo0 10.0.0.3 · Lo1 10.3.0.0/24<br/>2001:db8:3::/64"]
    R1 -- "Gi2 — Gi2 (delay 100 both ends)<br/>10.255.13.0/30 · 2001:db8:ffff:13::/64" --- R3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 / link-local | Notes |
|---|---|---|---|---|
| R1 | Lo0 / Lo1 | 10.0.0.1/32, 10.1.0.1/24 | 2001:db8::1/128, 2001:db8:1::1/64 | Router ID, HQ LAN |
| R1 | Gi1 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64, FE80::1 | To R2 |
| R1 | Gi2 | 10.255.13.1/30 | 2001:db8:ffff:13::1/64, FE80::1 | To R3, delay 100 |
| R2 | Lo0 / Lo1 | 10.0.0.2/32, 10.2.0.1/24 | 2001:db8::2/128, 2001:db8:2::1/64 | |
| R2 | Gi1 / Gi2 | 10.255.12.2/30, 10.255.23.1/30 | 2001:db8:ffff:12::2/64, 2001:db8:ffff:23::1/64, FE80::2 | |
| R3 | Lo0 / Lo1 | 10.0.0.3/32, 10.3.0.1/24 | 2001:db8::3/128, 2001:db8:3::1/64 | Branch LAN |
| R3 | Gi1 / Gi2 | 10.255.23.2/30, 10.255.13.2/30 | 2001:db8:ffff:23::2/64, 2001:db8:ffff:13::2/64, FE80::3 | Gi2 delay 100 |

## 6. VLAN Table

Not applicable — routed links only; LANs are loopbacks.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |

Start from blank routers with only addressing; the configs are the reference answer.

## 8. Implementation Steps

**Task 1 — Addressing.** Configure section 5 on all routers, `ipv6 unicast-routing`, static link-locals and `delay 100` on R1 Gi2 and R3 Gi2.
`show interfaces GigabitEthernet2 | include DLY` must show `DLY 1000 usec` (the `delay` command is in tens of microseconds).

**Task 2 — Classic mode on R1.**

```text
router eigrp 100
 eigrp router-id 10.0.0.1
 network 10.0.0.1 0.0.0.0
 network 10.1.0.0 0.0.0.255
 network 10.255.12.0 0.0.0.3
 network 10.255.13.0 0.0.0.3
ipv6 router eigrp 100
 eigrp router-id 10.0.0.1
 no shutdown
interface GigabitEthernet1
 ipv6 eigrp 100
```

Classic IPv6 has no `network` command: enable it per interface (`ipv6 eigrp 100` on Gi1, Gi2, Lo0, Lo1). Set the 32-bit router ID explicitly in the IPv6 process: it is mandatory on a
router without any IPv4 address, and pinning it keeps outputs predictable.

**Task 3 — Named mode on R2 and R3 (both address families).**

```text
router eigrp LAB
 address-family ipv4 unicast autonomous-system 100
  network 10.255.12.0 0.0.0.3
  ...
  eigrp router-id 10.0.0.2
 exit-address-family
 address-family ipv6 unicast autonomous-system 100
  eigrp router-id 10.0.0.2
 exit-address-family
```

In the named IPv6 address family **every IPv6-enabled interface is included automatically**; exclude one with `af-interface <name>` → `shutdown`.
The instance name (LAB) is local; only the AS number (100) must match the neighbor, which is why classic R1 and named R2/R3 can peer.
Verify with `show ip eigrp neighbors` and `show ipv6 eigrp neighbors` on R1 and `show eigrp address-family ipv4 neighbors` / `ipv6 neighbors` on R2.

**Task 4 — MD5 authentication, classic and named.**

1. On all routers: `key chain EIGRP-KEYS` → `key 1` → `key-string CHANGE_ME_LAB_ONLY`.
2. R1 (classic, per interface and per AF): `ip authentication mode eigrp 100 md5`, `ip authentication key-chain eigrp 100 EIGRP-KEYS`, and the `ipv6 authentication …` equivalents.
3. R2/R3 (named, per AF, once for all interfaces): `af-interface default` → `authentication mode md5` → `authentication key-chain EIGRP-KEYS`.
4. Configure R1 first and watch the neighbors drop (`debug eigrp packets terse`, then `undebug all`), then finish R2/R3. HMAC-SHA-256 is available in named mode only; a classic router can therefore only authenticate with MD5 — one reason to migrate.

**Task 5 — Metrics and K-values.**

1. `show ip protocols | include K` on R1 and `show eigrp protocols` on R2: K1 = K3 = 1, K2 = K4 = K5 = 0 (and K6 = 0 in named mode). K-values must match or neighbors do not form.
2. Compute R1's classic metric to 10.3.0.0/24 via R2: 256 × (10⁷ / 1 000 000 kbps + (10 + 10 + 5000 µs)/10) = 256 × (10 + 502) = **131 072**. Confirm with `show ip eigrp topology 10.3.0.0/24`.
3. Compute R2's wide metric to the same prefix: throughput 65 536 × 10⁷ / 1 000 000 = 655 360; latency 65 536 × (10 + 5000) µs = 328 335 360; composite 328 990 720. The RIB holds composite ÷ `metric rib-scale` (128) = **2 570 240**. Confirm with `show eigrp address-family ipv4 topology 10.3.0.0/24` and `show ip route 10.3.0.0`.
4. Explain why named mode needs wide metrics: with 32-bit classic metrics every interface faster than 10 Gb/s has the same throughput term, and delay is in 10 µs units.

**Task 6 — DUAL: successor and feasible successor (R1).**

1. `show ip eigrp topology 10.3.0.0/24` on R1. Record FD and, for each neighbor, the computed distance and the reported distance (RD).
2. Via R2: distance 131 072, RD 130 816 (R2's own metric). Via R3: distance 256 × (10 + 100 + 500) = 156 160, RD 256 × (10 + 500) = 130 560.
3. Feasibility condition: RD 130 560 < FD 131 072, so R3 is a **feasible successor**. Check `show ip eigrp topology` (FS appear without `all-links`).
4. `debug eigrp fsm`, then `shutdown` R1 Gi1. R1 promotes R3 immediately ("FS … found") and the route never goes active — no query is sent. `no shutdown`, `undebug all`.
5. Repeat for IPv6 with `show ipv6 eigrp topology 2001:db8:3::/64`.

**Task 7 — Unequal-cost load balancing.**

1. On R1: `router eigrp 100` → `variance 2`. 2 × 131 072 = 262 144 > 156 160, and R3 is a feasible successor, so both paths are installed.
2. `show ip route 10.3.0.0` shows two next hops with traffic share counts inversely proportional to the metrics (roughly 6 : 5). `show ip cef 10.3.0.0 internal` shows the load-share buckets.
3. Do the same in IPv6 classic mode (`ipv6 router eigrp 100` → `variance 2`) and compare.
4. Remove variance on both AFs (the final design uses equal-cost only). Note: a path that is **not** a feasible successor is never used, whatever the variance.

**Task 8 — Stub routing on the branch (R3).**

1. Before the change, on R1 `show ip eigrp topology 10.2.0.0/24`: two entries — successor via R2 and a second path via R3 (R3 re-advertises what it learned from R2, so the branch can act as transit).
2. On R3, in **both** address families of `router eigrp LAB`: `eigrp stub connected summary`. The adjacencies reset once.
3. On R1 `show ip eigrp neighbors detail` and `show ipv6 eigrp neighbors detail`: the R3 entries show `Stub Peer Advertising (CONNECTED SUMMARY) Routes` and `Suppressing queries`.
4. `show ip eigrp topology 10.2.0.0/24` on R1 now lists only the path via R2: a stub never advertises routes learned from another neighbor. 10.3.0.0/24 (connected on R3) is still learned from R3.
5. `shutdown` R1 Gi1 and run `debug eigrp fsm` again: R1 has no alternative for 10.2.0.0/24 and goes active, but sends **no query to R3** (stub). Explain why this limits the query scope and prevents stuck-in-active in hub-and-spoke designs, and why it costs the branch-as-transit backup path. `no shutdown`, `undebug all`.
6. Remove the stub from both AFs (`no eigrp stub`) to return to the final design, in which R3 must stay a transit backup for the HQ–R2 link.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip eigrp neighbors` / `show ipv6 eigrp neighbors` | R1 | Classic R1 peers with named R2 and R3 in both AFs |
| `show eigrp address-family ipv6 neighbors` | R2 | Named IPv6 AF neighbors on link-local addresses |
| `show ip eigrp interfaces detail GigabitEthernet1` | R1 | `Authentication mode is md5, key-chain is "EIGRP-KEYS"` |
| `show eigrp address-family ipv4 interfaces detail` | R2 | Same authentication inherited from `af-interface default` |
| `show eigrp protocols` | R2 | AS 100, K-values, `Metric rib-scale 128`, router ID |
| `show ip eigrp topology 10.3.0.0/24` | R1 | FD 131 072, successor via R2, FS via R3 |
| `show eigrp address-family ipv4 topology 10.3.0.0/24` | R2 | Wide composite metric 328 990 720 |
| `show ip route 10.3.0.0` | R1 / R2 | `[90/131072]` (classic) and `[90/2570240]` (named, scaled) |
| `show ip route 10.3.0.0` with variance 2 | R1 | Two next hops, unequal traffic share |
| `show ip eigrp neighbors detail` with R3 as stub (Task 8) | R1 | `Stub Peer Advertising (CONNECTED SUMMARY) Routes`, `Suppressing queries` |

## 10. Expected Output

Representative output (some header lines differ between releases):

```text
R1# show ip eigrp topology 10.3.0.0/24
EIGRP-IPv4 Topology Entry for AS(100)/ID(10.0.0.1) for 10.3.0.0/24
  State is Passive, Query origin flag is 1, 1 Successor(s), FD is 131072
  Descriptor Blocks:
  10.255.12.2 (GigabitEthernet1), from 10.255.12.2, Send flag is 0x0
      Composite metric is (131072/130816), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 5020 microseconds
  10.255.13.2 (GigabitEthernet2), from 10.255.13.2, Send flag is 0x0
      Composite metric is (156160/130560), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 6000 microseconds
```

```text
R2# show ip route 10.3.0.0
Routing entry for 10.3.0.0/24
  Known via "eigrp 100", distance 90, metric 2570240, type internal
  * 10.255.23.2, from 10.255.23.2, via GigabitEthernet2
      Route metric is 2570240, traffic share count is 1
      Total delay is 5010 microseconds, minimum bandwidth is 1000000 Kbit
```

```text
R1# show ip route 10.3.0.0          (Task 7, variance 2)
  * 10.255.12.2, from 10.255.12.2, via GigabitEthernet1
      Route metric is 131072, traffic share count is 240
    10.255.13.2, from 10.255.13.2, via GigabitEthernet2
      Route metric is 156160, traffic share count is 201
```

## 11. Troubleshooting Scenarios

**Scenario A — AS mismatch between styles.**
*Break:* on R3 recreate the IPv6 AF as `address-family ipv6 unicast autonomous-system 101`. *Symptom:* IPv6 neighbors R1–R3 and R2–R3 disappear; IPv4 stays up.
*Diagnose:* `show eigrp protocols` on R3 lists AS 101 for the IPv6 AF. *Fix:* the AS cannot be changed in place — remove the AF and recreate it with AS 100.

**Scenario B — Authentication on one AF only.**
*Break:* on R1 remove `ipv6 authentication mode eigrp 100 md5` from Gi1. *Symptom:* IPv6 neighbor R1–R2 flaps or never forms; IPv4 is fine.
*Diagnose:* `debug eigrp packets` shows IPv6 packets ignored for missing/invalid authentication; `show ipv6 eigrp interfaces detail Gi1` lacks the auth line. *Fix:* restore the command.

**Scenario C — "Variance does nothing".**
*Break:* set `delay 1000` (10 ms) on R3 Gi1 so that R3's RD to the HQ LAN grows. *Symptom:* on R3 `variance 2` (named: under `topology base`) does not add the second path to 10.1.0.0/24.
*Diagnose:* `show eigrp address-family ipv4 topology 10.1.0.0/24` on R3 — the alternative path's RD is not lower than FD. *Fix:* the feasibility condition, not the variance, is the limit; remove the delay.

## 12. Final Solution

R1 runs classic EIGRP AS 100 for IPv4 (network statements) and IPv6 (per-interface `ipv6 eigrp 100`); R2 and R3 run named mode `LAB` with IPv4
and IPv6 AFs in AS 100; MD5 key chain EIGRP-KEYS authenticates every adjacency in both AFs; the R1–R3 metro link carries `delay 100`, which makes R3 a
feasible successor (not a successor) for 10.3.0.0/24 on R1. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- Classic and named mode interoperate: AS number, K-values, authentication and subnet must match — the instance name does not.
- Named IPv6 AFs include every IPv6 interface automatically; classic IPv6 needs `ipv6 eigrp <as>` per interface.
- Classic metric = 256 × (throughput + delay/10 µs); wide metric uses 65 536 scaling and picoseconds, and the RIB shows it divided by `rib-scale`.
- A feasible successor needs RD < FD; it gives loop-free, query-free failover and is the only kind of path `variance` can add.
- Steer EIGRP with `delay`: bandwidth also affects QoS and other protocols' cost calculations.

> **ملاحظة:** الوضع المسمى (named mode) والوضع التقليدي (classic) يتوافقان طالما تطابق رقم AS وقيم K والمصادقة؛ اسم العملية في named mode محلي فقط.

## 14. Cleanup and Reset

1. `undebug all`; remove any experimental `variance`, `eigrp stub`, `delay` or AS changes (Task 7, Task 8, section 11).
2. Remove EIGRP: on R1 `no router eigrp 100`, `no ipv6 router eigrp 100` and the interface `ip/ipv6 authentication` and `ipv6 eigrp 100` lines; on R2/R3 `no router eigrp LAB`; everywhere `no key chain EIGRP-KEYS`.
3. To rebuild: `write erase` and `reload` without saving.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-02-eigrp-classic-named-dual-stack-metrics --replace`. CML: Stop → Wipe → Delete the lab.
