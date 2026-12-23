# Lab 03-03 — OSPFv3 Address Families with Inter-Area Summarization, Filtering and Path Preference

**Scope:** Exam — ENCOR 350-401 v1.2 (3.2.b OSPFv2/v3 with multiple normal areas, summarization and filtering); ENARSI 300-410 v1.1 1.5, 1.10.a, 1.10.d.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-03-03-ospfv3-af-summarization-filtering` |
| Track / Module | CCNP ENCOR — [03 OSPF Advanced](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.b; ENARSI 300-410 v1.1 — 1.5, 1.10.a, 1.10.d |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Run IPv4 and IPv6 in one OSPFv3 process with address families (`router ospfv3`, `ospfv3 1 ipv4|ipv6 area`).
- Summarize inter-area prefixes on an ABR for each family with `area range`, and suppress a prefix with `not-advertise`.
- Redistribute one connected prefix on an ASBR through a route-map and identify the resulting external routes.
- Filter routes from the local RIB with `distribute-list prefix-list … in` and prove the LSDB is unchanged.
- Control path preference between two backbone links with interface cost and verify failover.

## 2. Scenario

Lab 03-02's network is being migrated from two separate processes (OSPFv2 and classic OSPFv3) to one OSPFv3 process with two address
families, which halves the configuration and lets IPv4 and IPv6 share timers and neighbour state. At the same time the architects want:
branch 1's four user subnets advertised as one summary per family, a test subnet in branch 1 never visible outside area 1, a partner
network on R4 injected without enabling OSPF on it, the R1–R2 transit link hidden from R4's routing table, and a second backbone
link that is used only when the first fails.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Area 1 internal, five loopback subnets | IOSv 15.9(3)M | 1 |
| R2 | ABR 0/1, summarization | IOSv 15.9(3)M | 1 |
| R3 | ABR 0/2 | IOSv 15.9(3)M | 1 |
| R4 | Area 2 internal, ASBR, RIB filtering | IOSv 15.9(3)M | 1 |

OSPFv3 address families are supported on IOS 15.2(1)T and later and on IOS XE; every OSPFv3 interface needs IPv6 enabled, even for the IPv4 family.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo10-13 10.1.0-3.0/24<br/>Lo99 10.1.99.0/24"] -- "Gi0/0 — Gi0/0<br/>10.255.12.0/30<br/>area 1" --- R2["R2 ABR<br/>area range 10.1.0.0/22"]
    R2 -- "Gi0/1 — Gi0/1<br/>10.255.23.0/30 cost 10<br/>area 0" --- R3["R3 ABR"]
    R2 -- "Gi0/2 — Gi0/2<br/>10.255.32.0/30 cost 50<br/>area 0" --- R3
    R3 -- "Gi0/0 — Gi0/0<br/>10.255.34.0/30<br/>area 2" --- R4["R4 ASBR<br/>Lo1 10.2.10.0/24<br/>Lo50 172.16.50.0/24 (redistributed)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Area |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | 1 |
| R1 | Lo10–Lo13 | 10.1.0.1/24 … 10.1.3.1/24 | 2001:db8:1:0::1/64 … 2001:db8:1:3::1/64 | 1 |
| R1 | Lo99 | 10.1.99.1/24 | 2001:db8:1:99::1/64 | 1 (hidden by R2) |
| R1 | Gi0/0 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | 1 |
| R2 | Lo0 / Gi0/0 | 10.0.0.2/32, 10.255.12.2/30 | 2001:db8::2/128, 2001:db8:ffff:12::2/64 | 0 / 1 |
| R2 | Gi0/1 / Gi0/2 | 10.255.23.1/30, 10.255.32.1/30 | 2001:db8:ffff:23::1/64, 2001:db8:ffff:32::1/64 | 0 |
| R3 | Lo0 / Gi0/1 / Gi0/2 | 10.0.0.3/32, 10.255.23.2/30, 10.255.32.2/30 | 2001:db8::3/128, 2001:db8:ffff:23::2/64, 2001:db8:ffff:32::2/64 | 0 |
| R3 | Gi0/0 | 10.255.34.1/30 | 2001:db8:ffff:34::1/64 | 2 |
| R4 | Lo0 / Lo1 / Gi0/0 | 10.0.0.4/32, 10.2.10.1/24, 10.255.34.2/30 | 2001:db8::4/128, 2001:db8:2:10::1/64, 2001:db8:ffff:34::2/64 | 2 |
| R4 | Lo50 | 172.16.50.1/24 | 2001:db8:50::1/64 | — (redistributed) |

## 6. VLAN Table

Not applicable — routed links only; subnets are simulated with loopbacks (`ospfv3 network point-to-point` so they are advertised with their real prefix length).

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — One process, two address families (all routers)**

```text
router ospfv3 1
 router-id 10.0.0.1
 address-family ipv4 unicast
  auto-cost reference-bandwidth 10000
 exit-address-family
 address-family ipv6 unicast
  auto-cost reference-bandwidth 10000
 exit-address-family
interface GigabitEthernet0/0
 ospfv3 network point-to-point
 ospfv3 1 ipv4 area 1
 ospfv3 1 ipv6 area 1
```

Enable every interface (and loopback) in its area for both families. Verify with `show ospfv3 neighbor`: each neighbour appears **twice**, once per
address family, because OSPFv3 runs one instance per family (instance ID 0 for IPv6, 64 for IPv4 unicast).

**Task 2 — Baseline before summarization**

On R4: `show ip route ospfv3` and `show ipv6 route ospf`. Record five branch-1 prefixes per family (10.1.0–3.0/24, 10.1.99.0/24 and the IPv6 equivalents) as `O IA`/`OI` routes.

**Task 3 — Summarize at the ABR (R2)**

```text
router ospfv3 1
 address-family ipv4 unicast
  area 1 range 10.1.0.0 255.255.252.0
 exit-address-family
 address-family ipv6 unicast
  area 1 range 2001:DB8:1::/62
 exit-address-family
```

Check that R2 installs a discard route for each summary (`show ip route 10.1.0.0 255.255.252.0` → `Null0`) — it prevents loops if a component subnet disappears.
On R4, the four /24s become one `O IA 10.1.0.0/22` and one `OI 2001:DB8:1::/62`.

**Task 4 — Hide the test subnet (R2)**

```text
 address-family ipv4 unicast
  area 1 range 10.1.99.0 255.255.255.0 not-advertise
 address-family ipv6 unicast
  area 1 range 2001:DB8:1:99::/64 not-advertise
```

`show ospfv3 ipv4 database inter-area prefix` on R3 no longer lists 10.1.99.0/24; R1 and R2 still route to it inside area 1.

**Task 5 — Inject the partner network (R4)**

```text
route-map RM-PARTNER-ONLY permit 10
 match interface Loopback50
router ospfv3 1
 address-family ipv4 unicast
  redistribute connected route-map RM-PARTNER-ONLY
 address-family ipv6 unicast
  redistribute connected route-map RM-PARTNER-ONLY
```

On R1 the partner prefix appears as `O E2 172.16.50.0/24 [110/20]` and `OE2 2001:DB8:50::/64 [110/20]`. Without the route-map every connected
interface of R4 would be redistributed — including those already in OSPF.

**Task 6 — Filter the RIB without changing the LSDB (R4)**

```text
ip prefix-list PL-HIDE-AREA1-LINK seq 5 deny 10.255.12.0/30
ip prefix-list PL-HIDE-AREA1-LINK seq 10 permit 0.0.0.0/0 le 32
ipv6 prefix-list PL6-HIDE-AREA1-LINK seq 5 deny 2001:DB8:FFFF:12::/64
ipv6 prefix-list PL6-HIDE-AREA1-LINK seq 10 permit ::/0 le 128
router ospfv3 1
 address-family ipv4 unicast
  distribute-list prefix-list PL-HIDE-AREA1-LINK in
 address-family ipv6 unicast
  distribute-list prefix-list PL6-HIDE-AREA1-LINK in
```

Compare `show ip route 10.255.12.0` (gone) with `show ospfv3 ipv4 database inter-area prefix` (the LSA is still there). A distribute-list in OSPF
only stops routes entering the local RIB; it does not stop LSAs being flooded. To stop a prefix leaving an area, filter at the ABR (`area range … not-advertise`, Task 4).

**Task 7 — Path preference between the backbone links**

Set `ospfv3 cost 50` on R2 and R3 Gi0/2. On R1 `traceroute 10.2.10.1` uses 10.255.23.2; `show ip route 10.2.10.0` shows cost 31 (10+10+10+1).
Shut R2 Gi0/1: the path moves to Gi0/2 and the cost becomes 71. Restore Gi0/1. Explain why changing the cost on only R2 Gi0/2 would make the
return path asymmetric (cost is applied outbound on each router).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ospfv3 neighbor` | R2 | Each neighbour listed once for IPv4 AF and once for IPv6 AF, FULL |
| `show ospfv3 interface brief` | R2 | Interfaces, areas, costs (10 and 50) and states per AF |
| `show ip route ospfv3` | R4 | `O IA 10.1.0.0/22`, no 10.1.0.0/24–10.1.3.0/24, no 10.1.99.0/24, no 10.255.12.0/30 |
| `show ipv6 route ospf` | R4 | `OI 2001:DB8:1::/62`, no /64 components, no 2001:DB8:1:99::/64 |
| `show ip route 10.1.0.0 255.255.252.0` | R2 | Discard route to Null0 |
| `show ospfv3 ipv4 database inter-area prefix` | R4 | The 10.255.12.0/30 LSA is still present (filter acts on the RIB only) |
| `show ip route ospfv3 \| include E2` | R1 | `O E2 172.16.50.0/24 [110/20]` |
| `traceroute 10.2.10.1 source Loopback10` | R1 | Path through 10.255.23.2 while Gi0/1 is up |

## 10. Expected Output

Representative output:

```text
R2# show ospfv3 neighbor
          OSPFv3 1 address-family ipv4 (router-id 10.0.0.2)
Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.0.0.1          0   FULL/  -        00:00:36    3               GigabitEthernet0/0
10.0.0.3          0   FULL/  -        00:00:33    4               GigabitEthernet0/1
10.0.0.3          0   FULL/  -        00:00:38    5               GigabitEthernet0/2
          OSPFv3 1 address-family ipv6 (router-id 10.0.0.2)
Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.0.0.1          0   FULL/  -        00:00:34    3               GigabitEthernet0/0
10.0.0.3          0   FULL/  -        00:00:31    4               GigabitEthernet0/1
10.0.0.3          0   FULL/  -        00:00:39    5               GigabitEthernet0/2
```

```text
R4# show ip route ospfv3
      10.0.0.0/8 is variably subnetted, 9 subnets, 4 masks
O IA     10.0.0.1/32 [110/31] via 10.255.34.1, 00:03:10, GigabitEthernet0/0
O IA     10.0.0.2/32 [110/21] via 10.255.34.1, 00:03:10, GigabitEthernet0/0
O IA     10.0.0.3/32 [110/11] via 10.255.34.1, 00:03:10, GigabitEthernet0/0
O IA     10.1.0.0/22 [110/31] via 10.255.34.1, 00:01:02, GigabitEthernet0/0
O IA     10.255.23.0/30 [110/20] via 10.255.34.1, 00:03:10, GigabitEthernet0/0
O IA     10.255.32.0/30 [110/60] via 10.255.34.1, 00:03:10, GigabitEthernet0/0
```

```text
R1# show ipv6 route ospf
OE2 2001:DB8:50::/64 [110/20]
     via FE80::5054:FF:FE02:0, GigabitEthernet0/0
OI  2001:DB8:2:10::/64 [110/31]
     via FE80::5054:FF:FE02:0, GigabitEthernet0/0
```

## 11. Troubleshooting Scenarios

**Fault A — Range configured on the wrong area**

- *Break it:* on R2 replace `area 1 range 10.1.0.0 255.255.252.0` with `area 0 range 10.1.0.0 255.255.252.0`.
- *Symptoms:* R4 sees the four /24s again; no summary.
- *Diagnose:* `area range` summarizes prefixes **from** the named area into the others; the components live in area 1. `show ospfv3 ipv4` on R2 lists the range under area 0.
- *Fix:* configure the range under area 1.

**Fault B — IPv6 not enabled on an interface**

- *Break it:* on R3 Gi0/0 `no ipv6 address 2001:DB8:FFFF:34::1/64`.
- *Symptoms:* both the IPv4 and the IPv6 adjacencies to R4 drop — OSPFv3 sends hellos from the IPv6 link-local address, even for the IPv4 family.
- *Diagnose:* `show ospfv3 interface Gi0/0` reports the interface not running; `show ipv6 interface brief` shows no IPv6.
- *Fix:* restore the IPv6 address (or at least `ipv6 enable`).

**Fault C — Distribute-list used to "stop" an LSA**

- *Break it:* on R3 add `distribute-list prefix-list PL-HIDE-AREA1-LINK in` under the IPv4 AF and expect R4 to lose 10.255.12.0/30.
- *Symptoms:* R3 loses the route, R4 still has it.
- *Diagnose:* `show ospfv3 ipv4 database inter-area prefix` on R4 still lists it — distribute-list in does not change flooding.
- *Fix:* remove it from R3; filter at the ABR with `area 1 range 10.255.12.0 255.255.255.252 not-advertise` if the prefix really must stay inside area 1.

**Fault D — Redistribution without a route-map**

- *Break it:* on R4 `redistribute connected` without the route-map in the IPv4 AF.
- *Symptoms:* `O E2` routes for 10.2.10.0/24 appear on routers that also hold the `O IA` route; external duplicates of internal prefixes confuse operators.
- *Fix:* restore `route-map RM-PARTNER-ONLY`.

## 12. Final Solution

A single OSPFv3 process carries both families across areas 0, 1 and 2. R2 summarizes 10.1.0.0/22 and 2001:db8:1::/62 and suppresses the test subnet;
R4 redistributes only Loopback50 and keeps the R1–R2 link out of its RIB; backbone link A (cost 10) is preferred over link B (cost 50).
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- OSPFv3 address families give one process and one set of interface commands for both IPv4 and IPv6, but the LSDBs stay separate per family.
- `area range` on the ABR is the tool for inter-area summarization and for keeping a prefix inside its area; it also creates a Null0 discard route.
- A distribute-list in OSPF filters the local routing table only; every other router still receives the LSA.
- Use a route-map on every redistribution, even of connected routes.
- Interface cost is an outbound decision on each router — change it on both ends to keep paths symmetric.

> **ملاحظة:** الأمر `distribute-list ... in` في OSPF لا يمنع انتشار الـ LSA، بل يمنع فقط دخول المسار إلى جدول التوجيه على الراوتر نفسه؛ للفلترة الحقيقية بين المناطق نستخدم `area range ... not-advertise` على الـ ABR.

## 14. Cleanup and Reset

1. Reverse the troubleshooting breaks and `no shutdown` R2 Gi0/1 if it is still down from Task 7.
2. Remove OSPFv3: `no router ospfv3 1` on all routers, then check `show running-config | include ospfv3` for interface lines; remove the prefix-lists and route-map on R4.
3. Full reset: `write erase` and `reload` without saving on R1–R4.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-03-ospfv3-af-summarization-filtering --replace`. CML: Stop → Wipe → Delete the lab.
