# Lab 01-02 — OSPFv3 Address Families: Network Types, Area and Router Types, Path Preference and BFD

**Scope:** Exam — ENARSI 300-410 v1.1 (1.10.a–d OSPF, 1.5 summarization, 1.8 BFD); ENCOR 350-401 v1.2 3.2.b.

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-01-02-ospfv3-af-network-area-types-bfd` |
| Track / Module | CCNP ENARSI — [01 Advanced OSPF](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image, ~4 GB RAM each; CML-Free uses IOL-XE). 4 nodes — fits CML-Free. Link suspend (GNS3) or link conditioning (CML) for Task 9 |
| Exam mapping | ENARSI 300-410 v1.1 — 1.10.a, 1.10.b, 1.10.c, 1.10.d, 1.5, 1.8; ENCOR 350-401 v1.2 — 3.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

This is the module's **fundamentals** lab: you build the reference design from a clean start so that the
troubleshooting labs ([01-01](../enarsi-lab-01-01-ospf-troubleshooting/README.md) and
[01-03](../enarsi-lab-01-03-dual-stack-nssa-path-preference-fault-hunt/README.md)) have a known-good baseline to compare with.

## 1. Objective

- Run IPv4 and IPv6 in **one OSPFv3 process** using address families, and read the per-AF neighbor, database and route tables.
- Configure and compare the OSPF network types broadcast, point-to-point, point-to-multipoint and non-broadcast; control the DR election.
- Build backbone, NSSA and totally stubby areas, and identify every router's type (internal, backbone, ABR, ASBR) from its own output.
- Protect the backbone with the OSPFv3 authentication trailer (HMAC-SHA-256 key chain) and observe what a mismatch does.
- Summarize an area at its ABR for both address families and find the discard route.
- Prove the path-preference order (intra-area → inter-area → E1/N1 → E2/N2) with an N2-versus-E2 and an E1-versus-N2 experiment.
- Enable BFD for OSPFv3 and measure failure detection time with and without it.

## 2. Scenario

A logistics company is migrating its OSPFv2 network to dual stack. The architecture team wants one routing
process per router for both protocols (OSPFv3 address families) and a reference build in the lab before the
change board approves it. The design:

| Element | Design decision |
|---|---|
| Area 0 | R1–R2 shared segment (broadcast, R1 must be DR), HMAC-SHA-256 authentication, BFD |
| Area 1 | Branch R3, NSSA (branch hosts the **primary** partner circuit 172.16.30.0/24, 2001:db8:3000::/48) |
| Area 2 | Site R4, totally stubby, one summary per AF towards the backbone |
| Backup partner circuit | On R2, IPv4 only, must be used only if the primary disappears |
| Failure detection | Sub-second on the backbone and the branch uplink (BFD) |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | ABR 0/1, DR, NSSA translator | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | ABR 0/2, ASBR (backup partner) | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | NSSA internal router + ASBR (primary partner) | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R4 | Totally stubby internal router | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

All images must be obtained legally (CML reference platforms or your own licensed images). On IOL-XE, rename
`GigabitEthernet1`/`2` to `Ethernet0/0`/`0/1` (`tools/cml_lab.py --profile free` does this for you).

## 4. Topology

```mermaid
flowchart LR
    R3["R3 (area 1 NSSA, ASBR)<br/>Lo0 10.0.0.3 · Lo1 10.1.10.0/24<br/>static 172.16.30.0/24 → N2 20"] -- "Gi1 — Gi2<br/>10.255.13.0/30 · 2001:db8:ffff:13::/64<br/>P2P, BFD" --- R1["R1 (ABR 0/1, DR)<br/>Lo0 10.0.0.1 · Lo1 10.0.10.0/24"]
    R1 -- "Gi1 — Gi1<br/>10.255.12.0/29 · 2001:db8:ffff:12::/64<br/>area 0 broadcast, HMAC-SHA-256, BFD" --- R2["R2 (ABR 0/2, ASBR)<br/>Lo0 10.0.0.2<br/>static 172.16.30.0/24 → E2 50"]
    R2 -- "Gi2 — Gi1<br/>10.255.24.0/30 · 2001:db8:ffff:24::/64<br/>P2MP, area 2 totally stubby" --- R4["R4 (area 2 internal)<br/>Lo0 10.0.0.4<br/>Lo10–13 10.4.0–3.0/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 (global / link-local) | OSPFv3 area, network type |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | 0 |
| R1 | Lo1 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | 0, point-to-point (advertise the /24) |
| R1 | Gi1 | 10.255.12.1/29 | 2001:db8:ffff:12::1/64, FE80::1 | 0, broadcast, priority 100 |
| R1 | Gi2 | 10.255.13.1/30 | 2001:db8:ffff:13::1/64, FE80::1 | 1, point-to-point |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | 0 |
| R2 | Gi1 | 10.255.12.2/29 | 2001:db8:ffff:12::2/64, FE80::2 | 0, broadcast, priority 1 |
| R2 | Gi2 | 10.255.24.1/30 | 2001:db8:ffff:24::1/64, FE80::2 | 2, point-to-multipoint |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 | 1 |
| R3 | Lo1 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | 1, point-to-point |
| R3 | Gi1 | 10.255.13.2/30 | 2001:db8:ffff:13::2/64, FE80::3 | 1, point-to-point |
| R4 | Lo0 | 10.0.0.4/32 | 2001:db8::4/128 | 2 |
| R4 | Lo10–Lo13 | 10.4.0.1/24 – 10.4.3.1/24 | 2001:db8:4:0::1/64 – 2001:db8:4:3::1/64 | 2, point-to-point |
| R4 | Gi1 | 10.255.24.2/30 | 2001:db8:ffff:24::2/64, FE80::4 | 2, point-to-multipoint |

Static link-local addresses (`FE80::<router>`) make OSPFv3 neighbor addresses, which are always link-local, easy to read.

## 6. VLAN Table

Not applicable — every link is a routed interface; LANs are simulated with loopbacks.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

There are no initial configs: start from blank routers (hostname and addressing only) and build the design with the tasks below.

## 8. Implementation Steps

**Task 1 — Addressing.** On every router enable `ipv6 unicast-routing` and configure the addresses of section 5,
including the static link-local address (`ipv6 address FE80::1 link-local`). OSPFv3 needs IPv6 enabled on an
interface even when the interface only carries the IPv4 address family.

**Task 2 — One OSPFv3 process, two address families.** Example for R1 (repeat with each router's ID):

```text
router ospfv3 1
 address-family ipv4 unicast
  router-id 10.0.0.1
  auto-cost reference-bandwidth 100000
 exit-address-family
 address-family ipv6 unicast
  router-id 10.0.0.1
  auto-cost reference-bandwidth 100000
 exit-address-family
interface GigabitEthernet1
 ospfv3 1 ipv4 area 0
 ospfv3 1 ipv6 area 0
```

Enable both AFs on every interface listed in section 5. Verify with `show ospfv3 ipv4 neighbor` and
`show ospfv3 ipv6 neighbor`: each AF is a separate OSPFv3 instance (instance ID 64 for IPv4, 0 for IPv6) with
its own adjacencies, database and SPF — one AF can fail while the other works.

**Task 3 — Network types and the DR.**

1. Leave R1–R2 as broadcast and set `ospfv3 priority 100` on R1 Gi1. Run `clear ospfv3 process` on R2 and confirm R1 is DR, R2 BDR (`show ospfv3 interface brief`).
2. Set `ospfv3 network point-to-point` on R1 Gi2 and R3 Gi1 — no DR/BDR, no type-2 (network) LSA for that link.
3. Set `ospfv3 network point-to-multipoint` on R2 Gi2 and R4 Gi1. Compare `show ip route ospfv3` on R1 before and after: the link is now advertised with host routes for its endpoints.
4. Set `ospfv3 network point-to-point` on the LAN loopbacks so that their real prefix length is advertised instead of a host route.

**Task 4 — Non-broadcast experiment (R1–R2, then revert).**

1. On R1 Gi1 and R2 Gi1: `ospfv3 network non-broadcast`. The adjacency drops and does not come back: no multicast hellos are sent.
2. On R1 Gi1: `ospfv3 neighbor FE80::2` (a link-local unicast neighbor). On R2 Gi1: `ospfv3 neighbor FE80::1`.
3. `show ospfv3 ipv4 neighbor` shows the neighbor again; `show ospfv3 interface Gi1` shows `Network Type NON_BROADCAST`, hello 30 s, dead 120 s, and a DR election still takes place.
4. Revert: `no ospfv3 network non-broadcast` and `no ospfv3 neighbor …` on both routers.

**Task 5 — Area types and router types.**

1. Area 1 NSSA: `area 1 nssa` under **both** AFs on R1 and R3.
2. Area 2 totally stubby: `area 2 stub no-summary` (both AFs) on R2, `area 2 stub` on R4. The stub flag is in the hello — try configuring it on R2 only and watch the adjacency fail, then complete it.
3. Fill this table from `show ospfv3 ipv4` on each router (look for "area border", "autonomous system boundary" and the area list):

| Router | Areas | Type(s) you expect |
|---|---|---|
| R1 | 0, 1 (NSSA) | Backbone router, ABR; ASBR role when it translates type-7 to type-5 |
| R2 | 0, 2 (stub) | Backbone router, ABR, ASBR (redistributes the backup static) |
| R3 | 1 (NSSA) | Internal router, ASBR (redistributes into the NSSA) |
| R4 | 2 (stub) | Internal router |

**Task 6 — Authentication trailer on the backbone (R1, R2).**

```text
key chain OSPF-KEYS
 key 1
  key-string CHANGE_ME_LAB_ONLY
  cryptographic-algorithm hmac-sha-256
interface GigabitEthernet1
 ospfv3 authentication key-chain OSPF-KEYS
```

Configure it on R1 first and observe that both AF adjacencies to R2 go down after the dead interval; then configure R2.
`show ospfv3 interface GigabitEthernet1` must show the key chain in use. The trailer protects both AFs because it is applied per interface.

**Task 7 — Summarize area 2 at the ABR (R2).**

```text
router ospfv3 1
 address-family ipv4 unicast
  area 2 range 10.4.0.0 255.255.252.0
 address-family ipv6 unicast
  area 2 range 2001:db8:4::/62
```

R1 must show one `O IA 10.4.0.0/22` and one `OI 2001:db8:4::/62`; R2 shows the discard routes to Null0.

**Task 8 — Path preference experiment (IPv4 AF).**

1. R3: `ip route 172.16.30.0 255.255.255.0 Null0` and `redistribute static metric 20` (both AFs; IPv6 uses 2001:db8:3000::/48). R2: the same IPv4 static and `redistribute static metric 50` (IPv4 AF).
2. On R1 `show ip route 172.16.30.0` → `O N2` via R3, metric 20: two type-2 externals are compared by their external metric only, 20 < 50.
3. On R2 change to `redistribute static metric 50 metric-type 1`. On R1 the route becomes `O E1` via R2 with metric 50 + 100 = 150, although 150 > 20: **any type-1 external beats any type-2 external**, whatever the metric.
4. Revert R2 to metric-type 2. Note in your notebook the complete order: O (intra) → O IA → O E1/N1 → O E2/N2; cost is compared only inside a type.

**Task 9 — BFD for OSPFv3 and failure detection.**

1. On R1 Gi1/Gi2, R2 Gi1 and R3 Gi1: `bfd interval 300 min_rx 300 multiplier 3` and `ospfv3 bfd`. Verify with `show bfd neighbors` (sessions Up, both AFs registered as clients).
2. Start `ping 10.1.10.1 source Loopback1 repeat 100000 timeout 1` on R1 (and `ping 2001:db8:1:10::1 …` in a second session).
3. In GNS3 *suspend* the R1–R3 link (CML: link conditioning, 100 % loss). The interfaces stay up, so only hellos or BFD can detect the failure. Record the timestamp of `%BFD-6-BFD_SESS_DESTROYED`/`%OSPFv3-5-ADJCHG` on R1 and count lost pings.
4. Resume the link, remove `ospfv3 bfd` from R1 Gi2 and R3 Gi1 and repeat. Expect ≈ 1 s detection with BFD (300 ms × 3) versus up to 40 s (dead interval) without. Restore `ospfv3 bfd`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ospfv3 ipv4 neighbor` / `show ospfv3 ipv6 neighbor` | all | One FULL adjacency per link **per AF** |
| `show ospfv3 interface brief` | R1 | Gi1 BDR/DR roles (R1 = DR), Gi2 P2P |
| `show ospfv3 interface GigabitEthernet2` | R2 | Network type POINT_TO_MULTIPOINT |
| `show ospfv3 interface GigabitEthernet1` | R1, R2 | Authentication trailer key chain OSPF-KEYS, BFD enabled |
| `show ospfv3 ipv4` | each | Router type (ABR / ASBR) and area types (NSSA, stub no-summary) |
| `show ip route ospfv3` | R4 | Only intra-area routes and `O*IA 0.0.0.0/0` — totally stubby |
| `show ip route ospfv3` | R3 | Type-3 routes but no E1/E2 routes — NSSA blocks type-5 |
| `show ip route 10.4.0.0 255.255.252.0` / `show ipv6 route 2001:db8:4::/62` | R1 | One summary per AF from R2 |
| `show ip route ospfv3 \| include Null0` | R2 | Discard route for the summary |
| `show ip route 172.16.30.0` | R1 | `O N2` metric 20 via R3 (final design) |
| `show bfd neighbors` | R1 | Two BFD sessions Up (R2 and R3) |

## 10. Expected Output

Representative output (counters, timers and some header lines differ between releases):

```text
R1# show ospfv3 ipv4 neighbor

          OSPFv3 1 address-family ipv4 (router-id 10.0.0.1)

Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.0.0.2          1   FULL/BDR        00:00:35    7               GigabitEthernet1
10.0.0.3          0   FULL/  -        00:00:33    8               GigabitEthernet2
```

```text
R4# show ip route ospfv3
Gateway of last resort is 10.255.24.1 to network 0.0.0.0

O*IA  0.0.0.0/0 [110/101] via 10.255.24.1, 00:06:12, GigabitEthernet1
      10.0.0.0/8 is variably subnetted, 12 subnets, 3 masks
O        10.255.24.1/32 [110/100] via 10.255.24.1, 00:06:12, GigabitEthernet1
```

```text
R1# show ip route 172.16.30.0
Routing entry for 172.16.30.0/24
  Known via "ospfv3 1", distance 110, metric 20, type NSSA extern 2, forward metric 100
  Last update from 10.255.13.2 on GigabitEthernet2, 00:02:44 ago
  Routing Descriptor Blocks:
  * 10.255.13.2, from 10.0.0.3, 00:02:44 ago, via GigabitEthernet2
      Route metric is 20, traffic share count is 1
```

```text
R1# show bfd neighbors

IPv6 Sessions
NeighAddr                              LD/RD         RH/RS     State     Int
FE80::2                                 1/1          Up        Up        Gi1
FE80::3                                 2/1          Up        Up        Gi2
```

OSPFv3 uses the link-local addresses for its BFD sessions for both address families, which is why the sessions are listed under IPv6.

## 11. Troubleshooting Scenarios

**Scenario A — Stub flag on one side only.**
*Break:* remove `area 2 stub` from R4 (both AFs). *Symptom:* R2–R4 adjacency never forms in either AF.
*Diagnose:* `debug ospfv3 hello` on R2 reports a mismatched stub/transit area option bit; `show ospfv3 ipv4` shows area 2 as stub on R2 only.
*Fix:* configure the same area type on every router of the area.

**Scenario B — Authentication on one side only.**
*Break:* `no ospfv3 authentication key-chain OSPF-KEYS` on R2 Gi1. *Symptom:* both AF adjacencies R1–R2 drop after the dead interval; area 2 and the backup partner route disappear from R1.
*Diagnose:* `show ospfv3 interface Gi1` on both routers — key chain present on R1 only; `debug ospfv3 packet` shows packets dropped for authentication.
*Fix:* apply the same key chain (same key ID, string and algorithm) on both ends.

**Scenario C — Summary that is too short.**
*Break:* on R2 replace the IPv4 range with `area 2 range 10.4.0.0 255.255.254.0`. *Symptom:* R1 receives 10.4.0.0/23 plus 10.4.2.0/24 and 10.4.3.0/24.
*Diagnose:* `show ospfv3 ipv4 database inter-area prefix` on R1. *Fix:* restore the /22 range.

## 12. Final Solution

One OSPFv3 process per router with IPv4 and IPv6 address families; R1 is DR on the authenticated broadcast backbone;
area 1 is an NSSA whose ASBR R3 injects the primary partner route as N2 20; area 2 is totally stubby, summarized at R2
as 10.4.0.0/22 and 2001:db8:4::/62; R2's backup partner route is E2 50 and loses to N2 20; BFD protects the
backbone and the branch uplink. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- OSPFv3 address families are separate instances: troubleshoot them separately (`show ospfv3 ipv4 …` vs `show ospfv3 ipv6 …`).
- OSPFv3 neighbors are identified by link-local addresses; static link-locals make outputs and non-broadcast `neighbor` statements readable.
- The network type decides DR election, hello timers and how a link is described in the LSDB; non-broadcast needs unicast neighbor statements.
- Area type flags must match on every router of the area; totally stubby/NSSA are configured per AF in OSPFv3.
- Route type beats cost: E1/N1 always wins over E2/N2, even with a larger total metric.
- BFD does not replace OSPF hellos — it tells OSPF faster that the neighbor is gone. It matters most when the interface stays up.

> **ملاحظة:** في OSPFv3 تعمل كل عائلة عناوين (IPv4 وIPv6) كنسخة مستقلة لها جيرانها وقاعدة بياناتها؛ لذلك قد يعمل IPv6 بينما يفشل IPv4 على نفس الرابط.

## 14. Cleanup and Reset

1. Resume any suspended link and remove link conditioning; `undebug all`.
2. On every router: `no router ospfv3 1`, then remove the interface commands (`no ospfv3 1 ipv4 area …`, `no ospfv3 1 ipv6 area …`, `no ospfv3 bfd`, `no bfd interval`), `no key chain OSPF-KEYS` and the static routes to Null0.
3. To rebuild from scratch: `write erase` and `reload` without saving.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-02-ospfv3-af-network-area-types-bfd --replace`. CML: Stop → Wipe → Delete the lab.
