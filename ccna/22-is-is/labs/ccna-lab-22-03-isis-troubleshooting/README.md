# Lab 22-03 — IS-IS Troubleshooting: Areas, System IDs, MTU, Levels, Authentication and Metric Style

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-22-03-isis-troubleshooting` |
| Track / Module | CCNA — [22 IS-IS](../../README.md) (supplementary) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (Packet Tracer does not support IS-IS) |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 5 nodes — fits CML-Free exactly |
| Exam mapping | Supplementary — beyond the CCNA 200-301 v1.1 blueprint; context for ENCOR 350-401 v1.2 1.3 (SD-Access underlay) |
| Validation status | Static review — not executed on an emulator |

**Scope:** Supplementary — beyond the current exam blueprint

## 1. Objective

- Troubleshoot a two-area IS-IS domain against a written design specification, using `show` commands and short, targeted debugs only.
- Separate faults that stop an adjacency (area, level, authentication, MTU) from faults that leave adjacencies Up but break routing (duplicate system ID, metric style).
- For each fault, follow the same method: **symptom → verification → root cause → fix → proof**.
- Read the IS-IS-specific evidence: `show isis neighbors` states, `show clns interface`, `show clns protocol`, `show isis hostname`, `show isis database` and `debug isis adj-packets`.
- Restore end-to-end reachability between the branch LAN and the server LAN.

## 2. Scenario

A regional provider's IS-IS core was "standardised" by a contractor during a weekend
change: NETs were renumbered, interface templates were pasted between routers, a new
WAN circuit was installed, and hello authentication was rolled out on the core. On
Monday the NOC raises these alerts:

| Alert | Detail |
|---|---|
| A1 | The branch (10.0.10.0/24 behind R1) cannot reach the server LAN 10.0.50.0/24 behind R5. |
| A2 | R5 reports no IS-IS neighbors since its NET was "aligned with the new area plan". |
| A3 | R1 has no default route and no neighbors. |
| A4 | The R2–R3 and R3–R4 core links are up/up, but IS-IS shows nothing useful on them. |
| A5 | After the first fixes, R2 and R3 start logging duplicate system ID messages and routes flap. |

The design specification (the source of truth):

| Item | Intended |
|---|---|
| Process | `router isis CORE` everywhere, `metric-style wide` on every router, `log-adjacency-changes` |
| NETs | `49.<area>.0100.0000.000<n>.00`, system ID derived from Lo0 10.0.0.<n> |
| Area 49.0010 | R1 (`level-1`), R2 (`level-1-2`) |
| Area 49.0020 | R4 (`level-1-2`), R5 (`level-1`) |
| Core | R3 `level-2-only`, area 49.0030 |
| Circuit types | Inter-area / core links Level-2 only; links to L1 routers Level-1 only |
| Network type | `isis network point-to-point` on every link |
| Authentication | Level-2 core links R2–R3 and R3–R4: HMAC-MD5 hello authentication, key chain `ISIS-L2` |
| MTU | 1500 bytes on every link, hello padding left at the default (on) |
| Reachability | L1 routers use the attached-bit default; R1 Lo1 ↔ R5 Lo1 must ping |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Branch router, Level-1, area 49.0010 | Cisco IOSv 15.9 | 1 |
| R2 | Border router, L1/L2, area 49.0010 | Cisco IOSv 15.9 | 1 |
| R3 | Core router, Level-2 only, area 49.0030 | Cisco IOSv 15.9 | 1 |
| R4 | Border router, L1/L2, area 49.0020 | Cisco IOSv 15.9 | 1 |
| R5 | Server LAN router, Level-1, area 49.0020 | Cisco IOSv 15.9 | 1 |

Licensing and images: IOSv is a CML reference-platform image; GNS3 and EVE-NG need a
legally obtained image. CML-Free allows exactly five nodes, so this lab fits with IOL-XE
(`python3 tools/cml_lab.py ... --profile free --configs initial`). Packet Tracer has no IS-IS support.

> **Emulator note on Fault 3 (MTU):** the classic symptom relies on the receiving
> interface dropping frames larger than its MTU. Some virtual NICs accept oversized
> frames anyway; if the adjacency comes up despite the mismatch on your platform, read
> the evidence in `show clns interface` (CLNS MTU 1397 vs 1497) and fix it all the same —
> on real hardware the link would fail.

## 4. Topology

```mermaid
flowchart LR
    subgraph A10["Area 49.0010"]
        R1["R1 — L1<br/>Lo0 10.0.0.1<br/>Lo1 10.0.10.1/24"]
        R2["R2 — L1/L2<br/>Lo0 10.0.0.2"]
    end
    subgraph A30["Area 49.0030"]
        R3["R3 — L2 only<br/>Lo0 10.0.0.3"]
    end
    subgraph A20["Area 49.0020"]
        R4["R4 — L1/L2<br/>Lo0 10.0.0.4"]
        R5["R5 — L1<br/>Lo0 10.0.0.5<br/>Lo1 10.0.50.1/24"]
    end
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>Level-1" --- R2
    R2 == "Gi0/1 .1 — 10.255.23.0/30 — Gi0/0 .2<br/>Level-2, MD5" === R3
    R3 == "Gi0/1 .1 — 10.255.34.0/30 — Gi0/0 .2<br/>Level-2, MD5" === R4
    R4 -- "Gi0/1 .1 — 10.255.45.0/30 — Gi0/0 .2<br/>Level-1" --- R5
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Intended IS-IS settings | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | NET `49.0010.0100.0000.0001.00`, passive | Router ID |
| R1 | Lo1 | 10.0.10.1/24 | passive | Branch LAN |
| R1 | Gi0/0 | 10.255.12.1/30 | P2P, Level-1 (router is L1) | To R2 Gi0/0 |
| R2 | Lo0 | 10.0.0.2/32 | NET `49.0010.0100.0000.0002.00`, passive | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | P2P, `isis circuit-type level-1` | To R1 Gi0/0 |
| R2 | Gi0/1 | 10.255.23.1/30 | P2P, `level-2-only`, MD5 `ISIS-L2` | To R3 Gi0/0 |
| R3 | Lo0 | 10.0.0.3/32 | NET `49.0030.0100.0000.0003.00`, passive | Router ID |
| R3 | Gi0/0 | 10.255.23.2/30 | P2P, MD5 `ISIS-L2` (router is L2-only) | To R2 Gi0/1 |
| R3 | Gi0/1 | 10.255.34.1/30 | P2P, MD5 `ISIS-L2` | To R4 Gi0/0 |
| R4 | Lo0 | 10.0.0.4/32 | NET `49.0020.0100.0000.0004.00`, passive | Router ID |
| R4 | Gi0/0 | 10.255.34.2/30 | P2P, `level-2-only`, MD5 `ISIS-L2`, MTU 1500 | To R3 Gi0/1 |
| R4 | Gi0/1 | 10.255.45.1/30 | P2P, `isis circuit-type level-1` | To R5 Gi0/0 |
| R5 | Lo0 | 10.0.0.5/32 | NET `49.0020.0100.0000.0005.00`, passive | Router ID |
| R5 | Lo1 | 10.0.50.1/24 | passive | Server LAN |
| R5 | Gi0/0 | 10.255.45.2/30 | P2P, Level-1 (router is L1) | To R4 Gi0/1 |

## 6. VLAN Table

Not applicable — all links are routed point-to-point interfaces; there are no switches or VLANs.

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |
| R5 | [configs/initial/R5.cfg](configs/initial/R5.cfg) | [configs/final/R5.cfg](configs/final/R5.cfg) |

R1 has no fault; its initial and final configs are identical. Do not diff the initial
and final files before you have finished — work from the evidence. Machine-readable
topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Load the faulty state and collect a baseline.** Build the lab with the
initial configs, wait two minutes, then save on every router:

```text
show isis neighbors
show clns interface brief
show clns protocol
show isis database
show ip route isis
```

**Task 2 — Compare each router with the specification.** From `show clns protocol` note
the router type (`IS-IS Router` level), area address(es), system ID and the "Generate /
Accept ... metrics" lines. From `show clns interface <if>` note the circuit type, MTU and
number of adjacencies per level. Mark every difference from section 2.

**Task 3 — Adjacency faults first, one link at a time.** A router without neighbors
cannot learn anything, so fix "no neighbor" and "INIT" problems before anything else.
Work outwards from the alerts: R4–R5 (A2), R1–R2 (A3), R2–R3 and R3–R4 (A4). When the
cause is not visible in `show` output, run a short debug on **one** router and stop it
immediately:

```text
R4# debug isis adj-packets GigabitEthernet0/1
R4# undebug all
```

**Task 4 — "Neighbors Up, routing broken".** When every adjacency is Up, check the
database and SPF result: `show isis hostname`, `show isis database level-2` (repeat it
and watch the sequence numbers), `show isis topology`, and compare the metric style on
every router.

**Task 5 — Fix in a controlled way.** Change one thing, verify, then move on. Some fixes
reset adjacencies (changing a NET, the level or the metric style); IOS requires
`no net <old>` before a NET with a different system ID can be added.

**Task 6 — Acceptance.** `ping 10.0.50.1 source 10.0.10.1` on R1 succeeds;
`traceroute 10.0.50.1 source 10.0.10.1` shows R2, R3, R4, R5; every router matches the
specification and `show isis database level-2` is stable (sequence numbers no longer
increase every few seconds).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show isis neighbors` | R2 | R1 `L1 UP`, R3 `L2 UP` |
| `show isis neighbors` | R4 | R3 `L2 UP`, R5 `L1 UP` |
| `show clns interface Gi0/0` | R4 | MTU 1497, Level-2 circuit, 1 active level-2 adjacency |
| `show clns protocol` | R3 | `Generate wide metrics: level-1-2`, `Accept wide metrics: level-1-2`, area 49.0030 |
| `show isis hostname` | R2 | Five distinct system IDs, one per hostname |
| `show isis database level-2` | R2, R3 | R2, R3, R4 LSPs with stable sequence numbers; ATT not shown in L2 |
| `show isis database level-1` | R1, R5 | Border router LSP with ATT = 1 |
| `show ip route isis` | R1, R5 | `i*L1 0.0.0.0/0` towards the border router |
| `show ip route isis` | R3 | Both LANs as `i L2 [115/30]` |
| `ping 10.0.50.1 source 10.0.10.1` | R1 | End-to-end acceptance test |

## 10. Expected Output

Representative output after all fixes:

```text
R4# show isis neighbors

Tag CORE:
System Id       Type Interface     IP Address      State Holdtime Circuit Id
R3              L2   Gi0/0         10.255.34.1     UP    27       00
R5              L1   Gi0/1         10.255.45.2     UP    25       00
```

```text
R3# show clns protocol

IS-IS Router: CORE
  System Id: 0100.0000.0003.00  IS-Type: level-2
  Manual area address(es):
        49.0030
  Routing for area address(es):
        49.0030
  Interfaces supported by IS-IS:
        Loopback0 - IP - Passive
        GigabitEthernet0/1 - IP
        GigabitEthernet0/0 - IP
  Redistribute:
    static (on by default)
  Distance for L2 CLNS routes: 110
  RRR level: none
  Generate narrow metrics: none
  Accept narrow metrics:   none
  Generate wide metrics:   level-1-2
  Accept wide metrics:     level-1-2
```

```text
R3# show ip route isis | begin Gateway
Gateway of last resort is not set

      10.0.0.0/8 is variably subnetted, 13 subnets, 3 masks
i L2     10.0.0.1/32 [115/30] via 10.255.23.1, 00:03:40, GigabitEthernet0/0
i L2     10.0.0.2/32 [115/20] via 10.255.23.1, 00:03:40, GigabitEthernet0/0
i L2     10.0.0.4/32 [115/20] via 10.255.34.2, 00:03:40, GigabitEthernet0/1
i L2     10.0.0.5/32 [115/30] via 10.255.34.2, 00:03:40, GigabitEthernet0/1
i L2     10.0.10.0/24 [115/30] via 10.255.23.1, 00:03:40, GigabitEthernet0/0
i L2     10.0.50.0/24 [115/30] via 10.255.34.2, 00:03:40, GigabitEthernet0/1
i L2     10.255.12.0/30 [115/20] via 10.255.23.1, 00:03:40, GigabitEthernet0/0
i L2     10.255.45.0/30 [115/20] via 10.255.34.2, 00:03:40, GigabitEthernet0/1
```

```text
R1# show ip route isis | begin Gateway
Gateway of last resort is 10.255.12.2 to network 0.0.0.0

i*L1  0.0.0.0/0 [115/10] via 10.255.12.2, 00:02:58, GigabitEthernet0/0
      ... (connected routes trimmed)
i L1     10.0.0.2/32 [115/20] via 10.255.12.2, 00:02:58, GigabitEthernet0/0
```

R1 is a Level-1 router: apart from Level-1 prefixes of area 49.0010 it knows only the
attached-bit default. Depending on the IOS release, R2 may also place the prefix of its
Level-2-only link (10.255.23.0/30) in its Level-1 LSP.

## 11. Troubleshooting Scenarios

All six faults are present in `configs/initial/`. A useful order is Fault 1 → 4 → 5 →
3 → 2 → 6: adjacency faults at the edges, then the core links, then the faults that only
become visible once the Level-2 backbone is connected.

**Fault 1 — Area mismatch on a Level-1 router (A2)**

- *Symptom:* R5 has no IS-IS neighbors; R4 shows nothing on Gi0/1. Interfaces are up/up
  and R4 can ping 10.255.45.2.
- *Verification:* `show clns protocol` on R5 → `Manual area address(es): 49.0021`; on R4
  → `49.0020`. `debug isis adj-packets GigabitEthernet0/1` on R4 reports an area mismatch
  for the Level-1 IIH (`ISIS-Adj: Area mismatch, level 1 IIH on GigabitEthernet0/1`).
- *Root cause:* R5's NET is `49.0021.0100.0000.0005.00`. Level-1 adjacencies need a
  common area address, and R5 is Level-1 only, so it cannot fall back to Level 2.
- *Fix:* on R5 `router isis CORE` → `net 49.0020.0100.0000.0005.00` then
  `no net 49.0021.0100.0000.0005.00` (same system ID, so both may coexist briefly).
- *Proof:* R4 `show isis neighbors` lists R5 `L1 UP`.

**Fault 4 — Level mismatch on the R1–R2 link (A3)**

- *Symptom:* R1 has no neighbors and no default route; R2 shows nothing on Gi0/0.
- *Verification:* `show clns interface Gi0/0` on R2 → `Circuit Type: level-2`; `show clns
  protocol` on R1 → `IS-Type: level-1`. `debug isis adj-packets` on R2 shows hellos from
  R1 arriving but being ignored because the two circuits have no level in common (the
  exact wording varies between releases).
- *Root cause:* R2 Gi0/0 was pasted from a core template with `isis circuit-type
  level-2-only`; R1 is a Level-1 router and only speaks Level 1.
- *Fix:* R2 `interface Gi0/0` → `isis circuit-type level-1`.
- *Proof:* R2 sees R1 as `L1 UP`; R1 has `i*L1 0.0.0.0/0` via 10.255.12.2 once R2 has a
  working Level-2 adjacency (until Fault 5 is fixed R2 has no L2 neighbor, so ATT = 0 and
  the default route is still missing — that is expected).

**Fault 5 — Authentication mode mismatch on R2–R3 (A4)**

- *Symptom:* no adjacency on R2 Gi0/1 / R3 Gi0/0 (or `INIT` on one side); the link is
  up/up and pings work.
- *Verification:* `show running-config interface Gi0/0` on R3 shows `isis
  authentication key-chain ISIS-L2` but no `isis authentication mode md5`; R2 has both.
  `debug isis adj-packets` reports authentication failures on the received IIHs. `show
  key chain ISIS-L2` on both routers shows the same key ID and string.
- *Root cause:* without `mode md5`, IOS uses clear-text authentication with the key
  string. R2 expects HMAC-MD5 and rejects the clear-text hellos (and R3 rejects R2's MD5
  hellos). The key itself is correct, which makes this fault easy to overlook — and the
  clear-text mode also exposes the key on the wire.
- *Fix:* R3 `interface Gi0/0` → `isis authentication mode md5`.
- *Proof:* R2 and R3 see each other as `L2 UP`; R2's Level-1 LSP now has ATT = 1 and R1
  installs its default route.

**Fault 3 — MTU mismatch exposed by hello padding (A4)**

- *Symptom:* R3 shows R4 on Gi0/1 in state `INIT`; R4 shows no neighbor on Gi0/0.
- *Verification:* `show clns interface Gi0/0` on R4 → `MTU 1397`; on R3 Gi0/1 → `MTU 1497`.
  `show interfaces Gi0/0 | include MTU` on R4 → `MTU 1400 bytes`. R3's padded 1497-byte
  hellos are too large for R4's interface; R4's smaller hellos reach R3, so the
  three-way handshake stops at INIT on R3's side.
- *Root cause:* `mtu 1400` on R4 Gi0/0, left over from the new WAN circuit's
  installation notes. Hello padding exposed it immediately; without padding the
  adjacency would come up and large LSPs would be lost later, which is much harder to diagnose.
- *Fix:* R4 `interface Gi0/0` → `no mtu` (back to 1500). Do **not** "fix" it with
  `no isis hello padding`: that only hides the mismatch.
- *Proof:* R3 and R4 see each other as `L2 UP`.

**Fault 2 — Duplicate system ID (A5)**

- *Symptom:* as soon as R3–R4 comes up, R2 and R3 log messages such as
  `%CLNS-4-DUPSYSTEM: ISIS: possible duplicate system ID 0100.0000.0002 detected`.
  Routes to 10.0.50.0/24 and 10.0.10.0/24 appear and disappear; SPF runs constantly.
- *Verification:* `show isis database level-2` repeated a few seconds apart: the LSP
  `R2.00-00` (or `R4.00-00`, depending on which hostname was learned last) has a sequence
  number that keeps jumping. `show isis hostname` maps `0100.0000.0002` alternately to R2
  and R4. On R4, `show clns protocol` → `System Id: 0100.0000.0002.00`, although its
  Loopback0 is 10.0.0.4 (its own interface description even says `0100.0000.0004`).
- *Root cause:* R4's NET was copied from R2 and only the area was changed:
  `49.0020.0100.0000.0002.00`. R2 and R4 are both Level-2 routers, so they share the
  Level-2 database; each sees "its own" LSP arriving with a newer sequence number and
  re-originates it, and the two versions keep overwriting each other.
- *Fix:* R4 `router isis CORE` → `no net 49.0020.0100.0000.0002.00`, then
  `net 49.0020.0100.0000.0004.00` (IOS refuses a second NET with a different system ID,
  so remove the old one first; this resets all of R4's adjacencies).
- *Proof:* `show isis hostname` lists five distinct system IDs; sequence numbers are
  stable; the log messages stop.

**Fault 6 — Metric-style mismatch (A1 remains)**

- *Symptom:* all adjacencies are Up and the database is stable, yet R1 still cannot reach
  10.0.50.1. R2 has no route to 10.0.0.3/32 or to anything in area 49.0020; R3 has no
  IS-IS routes at all.
- *Verification:* `show clns protocol` on R3 → `Generate narrow metrics: level-1-2`,
  `Accept narrow metrics: level-1-2`, while R2 and R4 generate and accept wide metrics.
  `show isis database detail R3.00-00 level-2` on R2 lists narrow `IS` and `IP`
  entries, which R2 ignores; `show isis topology` on R2 cannot reach R3 or R4.
- *Root cause:* `metric-style wide` is missing on R3, so it uses the IOS default (narrow).
  Hellos carry no metrics, so adjacencies form, but the wide-only routers discard R3's
  narrow TLVs and R3 discards their wide TLVs — R3 becomes an unusable transit node in
  the only path between the areas.
- *Fix:* R3 `router isis CORE` → `metric-style wide`. (In a live network you would move
  every router to `metric-style transition` first and then to `wide`.)
- *Proof:* `show ip route isis` on R3 matches section 10, and the acceptance ping from
  R1 succeeds.

## 12. Final Solution

Area 49.0010 contains R1 (L1) and R2 (L1/L2), area 49.0020 contains R4 (L1/L2) and R5
(L1), and R3 is a Level-2-only core router in area 49.0030. Every router uses wide
metrics and a unique NET derived from Loopback0; every link is point-to-point; the
Level-2 core links use HMAC-MD5 hello authentication with key chain `ISIS-L2`; all
interfaces use a 1500-byte MTU. Configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) ·
[R4](configs/final/R4.cfg) · [R5](configs/final/R5.cfg).

| Fault | Device | Wrong | Right |
|---|---|---|---|
| 1 | R5 | `net 49.0021.0100.0000.0005.00` | `net 49.0020.0100.0000.0005.00` |
| 2 | R4 | `net 49.0020.0100.0000.0002.00` (duplicate of R2) | `net 49.0020.0100.0000.0004.00` |
| 3 | R4 Gi0/0 | `mtu 1400` | default MTU 1500 |
| 4 | R2 Gi0/0 | `isis circuit-type level-2-only` | `isis circuit-type level-1` |
| 5 | R3 Gi0/0 | key chain without mode (clear text) | `isis authentication mode md5` |
| 6 | R3 | narrow metrics (default) | `metric-style wide` |

## 13. Lessons Learned

- Classify first: "no neighbor / INIT" faults (area, level, authentication, MTU, network type) versus "neighbors Up, routes missing" faults (duplicate system ID, metric style, LSP authentication, overload bit).
- `show clns protocol` and `show clns interface` answer most adjacency questions in one screen each: router level, area, system ID, metric style, circuit type and MTU.
- Hello timers never cause IS-IS adjacency failures; levels, areas (for L1) and authentication do.
- Hello padding is a feature: it turns a hidden MTU problem into an immediate, visible one.
- A key chain without `mode md5` is clear-text authentication — it fails against MD5 and leaks the key.
- Never copy a NET between routers: a duplicate system ID in the same level makes LSPs fight and routes flap.
- Metric style must be the same on every router in a level; adjacencies do not tell you that it is wrong.

> **ملاحظة:** إذا كانت كل علاقات الجوار UP لكن المسارات مفقودة، فافحص `metric-style` وتكرار System ID قبل أي شيء آخر؛ هذان الخطآن لا يمنعان تكوين الجوار.

## 14. Cleanup and Reset

1. Stop any debug still running: `undebug all` on every router.
2. To repeat the lab, push the faulty state again:
   `python3 tools/gns3_lab.py build ccna/22-is-is/labs/ccna-lab-22-03-isis-troubleshooting --replace --start --push-configs --configs initial`
   (GNS3), or re-import a CML export created with `--configs initial`.
3. To remove IS-IS from a router you want to reuse: `no router isis CORE`, `no key chain ISIS-L2`, then remove leftover interface lines (`no isis circuit-type`, `no isis authentication mode md5`, `no isis authentication key-chain ISIS-L2`, `no isis network point-to-point`, `no mtu`); check with `show running-config | include isis|mtu`.
4. Full reset: `write erase` and `reload` without saving on R1–R5.
5. When finished, delete the GNS3 project or Stop → Wipe → Delete the CML lab.
