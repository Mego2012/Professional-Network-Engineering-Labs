# Lab 02-09 — Hybrid Campus-to-Cloud Edge: Redundant IPsec/BGP, BFD, Graceful Restart and SSO/NSF Placement

**Scope:** Exam — ENCOR 350-401 v1.2 (1.1.a High-level enterprise network design — cloud and hybrid; 1.1.b High-availability techniques; 2.2.b IPsec tunnelling)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-09-hybrid-cloud-edge-ha-design` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) (design theory: *Enterprise design: tiered, fabric and cloud*) |
| Level | 3 Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v + IOSv) |
| Requirements | Catalyst 8000V 17.9+ and IOSv 15.9 (CML reference platforms or your own licensed images) — 5 nodes, fits CML-Free. SSO needs dual-supervisor or StackWise Virtual hardware and is interpreted from representative output |
| Exam mapping | ENCOR 350-401 v1.2 — 1.1.a, 1.1.b, 2.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

> **Honest scope statement.** CLOUD-GW is a Cat8000v standing in for a cloud provider's virtual
> network VPN gateway (two public endpoints, BGP over IPsec — the pattern all major IaaS providers
> offer). It is not a provider service. SSO cannot be emulated: Part C interprets representative
> output from a Catalyst 9500 StackWise Virtual pair.

## 1. Objective

- Design and build a redundant enterprise-to-cloud edge: two edge routers, two IPsec tunnels to two
  gateway endpoints, eBGP over the tunnels, iBGP between the edges and OSPF into the campus core.
- Make the primary path deterministic in **both** directions (local preference inbound, AS-path
  prepending outbound) and verify it.
- Apply and verify HA techniques at each layer: redundancy, BFD fast detection, BGP graceful
  restart and OSPF NSF; explain SSO and where it belongs in the design.
- Measure failover, identify remaining single points of failure, and write a hybrid design decision
  record (tiered campus + fabric + cloud) against fixed criteria.

## 2. Scenario

The company from Labs 02-07 and 02-08 is moving its application tier to an IaaS provider. The
campus (three-tier, with an SD-Access fabric planned for the new building) must reach the cloud
virtual network 172.16.0.0/16 with no single point of failure that the company controls, sub-second
detection of tunnel loss, and no routing churn in the campus when an edge router's control plane
restarts. You build the edge, prove each HA mechanism and present the design to the architecture board.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| CORE | Campus core (OSPF, NSF helper) | IOSv 15.9 | CML-Free reference platform | 1 |
| CE1, CE2 | Cloud edge routers (AS 65001) | Cat8000v 17.9+ | CML-Free reference platform | 2 |
| INET | Simulated Internet | IOSv 15.9 | CML-Free reference platform | 1 |
| CLOUD-GW | Cloud VNet gateway stand-in (AS 65150) | Cat8000v 17.9+ | CML-Free reference platform | 1 |

## 4. Topology

```mermaid
flowchart LR
    CORE["CORE<br/>Lo10 10.0.10.1/24 (campus)"] -- "Gi0/0 .1 — 10.255.61.0/30 — .2 Gi2<br/>OSPF" --- CE1["CE1 (primary)"]
    CORE -- "Gi0/1 .5 — 10.255.61.4/30 — .6 Gi2<br/>OSPF" --- CE2["CE2 (secondary)"]
    CE1 -- "Gi3 .9 — 10.255.61.8/30 — .10 Gi3<br/>iBGP" --- CE2
    CE1 -- "Gi1 203.0.113.1/30 — .2 Gi0/0" --- INET["INET"]
    CE2 -- "Gi1 203.0.113.5/30 — .6 Gi0/1" --- INET
    INET -- "Gi0/2 .2 — 198.51.100.0/30 — .1 Gi1" --- GW["CLOUD-GW AS 65150<br/>Lo1 198.51.100.10, Lo2 198.51.100.11<br/>Lo100 172.16.10.1/24, Lo101 172.16.20.1/24"]
    CE1 == "Tunnel10 10.255.60.0/30<br/>eBGP + BFD" === GW
    CE2 == "Tunnel20 10.255.60.4/30<br/>eBGP + BFD (prepend)" === GW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| CORE | Lo0 / Lo10 | 10.255.255.1/32, 10.0.10.1/24 | Router ID, campus users stand-in |
| CORE | Gi0/0 / Gi0/1 | 10.255.61.1/30, 10.255.61.5/30 | To CE1 / CE2 |
| CE1 | Lo0 / Gi1 / Gi2 / Gi3 | 10.255.255.11/32, 203.0.113.1/30, 10.255.61.2/30, 10.255.61.9/30 | |
| CE1 | Tunnel10 | 10.255.60.1/30 | To CLOUD-GW endpoint 198.51.100.10 |
| CE2 | Lo0 / Gi1 / Gi2 / Gi3 | 10.255.255.12/32, 203.0.113.5/30, 10.255.61.6/30, 10.255.61.10/30 | |
| CE2 | Tunnel20 | 10.255.60.5/30 | To CLOUD-GW endpoint 198.51.100.11 |
| INET | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.2/30, 203.0.113.6/30, 198.51.100.2/30 | Provider |
| CLOUD-GW | Gi1 / Lo1 / Lo2 | 198.51.100.1/30, 198.51.100.10/32, 198.51.100.11/32 | Public side |
| CLOUD-GW | Tunnel10 / Tunnel20 | 10.255.60.2/30, 10.255.60.6/30 | Tunnel inside addresses |
| CLOUD-GW | Lo100 / Lo101 | 172.16.10.1/24, 172.16.20.1/24 | Cloud VNet subnets |

## 6. VLAN Table

Not applicable — all links are routed; the design question in this lab is the edge and the cloud
connection, not campus segmentation.

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| CORE | [configs/final/CORE.cfg](configs/final/CORE.cfg) |
| CE1 | [configs/final/CE1.cfg](configs/final/CE1.cfg) |
| CE2 | [configs/final/CE2.cfg](configs/final/CE2.cfg) |
| INET | [configs/final/INET.cfg](configs/final/INET.cfg) |
| CLOUD-GW | [configs/final/CLOUD-GW.cfg](configs/final/CLOUD-GW.cfg) |

## 8. Implementation Steps

### Part A — Build the redundant edge

**Task 1 — Underlay and tunnels.** Address all interfaces, add the default routes towards INET and
INET's route to the gateway endpoints. Configure IKEv2/IPsec (proposal, policy, keyring, profile,
transform set, IPsec profile) and one VTI per CE: CE1→198.51.100.10, CE2→198.51.100.11. Two
endpoints on the provider side mean a gateway-instance failure does not take both tunnels down.
Set `ip mtu 1400` and `ip tcp adjust-mss 1360` on the tunnels.

**Task 2 — eBGP with BFD and graceful restart.** On CE1/CE2 and CLOUD-GW enable
`bgp graceful-restart`, BFD on the tunnels and `neighbor ... fall-over bfd`. Advertise the campus
prefix (CEs) and the cloud subnets (CLOUD-GW) with `network` statements.

**Task 3 — Deterministic primary path.** Inbound (cloud → campus routing on the CEs): CE1 sets
local preference 200 on cloud prefixes; CE2 leaves 100; CE1 and CE2 are iBGP peers with
`next-hop-self`. Outbound (what the cloud prefers for the campus): CE2 prepends `65001 65001`.
Filter both directions with prefix lists — never advertise anything but the campus prefix.

**Task 4 — Campus integration with NSF.** Run OSPF area 0 between CORE and the CEs, `nsf ietf` on
the CEs (NSF-capable) and `nsf ietf helper` on CORE (helper mode — default on, shown explicitly),
and `redistribute bgp 65001 subnets` on the CEs. Only the CE using an **eBGP** path redistributes
(iBGP routes are not redistributed into an IGP by default), so CORE learns one exit at a time.

### Part B — Prove the HA mechanisms

**Task 5 — Verify the steady state** with section 9 (both directions via CE1).

**Task 6 — Measure tunnel failover with BFD.** On CORE start
`ping 172.16.10.1 source Loopback10 repeat 5000 timeout 1`. On INET shut `GigabitEthernet0/0`
(CE1's Internet access — CE1's own Gi1 stays up). Count lost replies; check that CORE now routes via
CE2 and CLOUD-GW via Tunnel20. Restore and note how long the return to CE1 takes.

**Task 7 — Measure without BFD.** Remove `fall-over bfd` on CE1 and CLOUD-GW for the Tunnel10
neighbour and repeat Task 6. Detection now depends on IPsec DPD (10 s × 3) or the BGP hold timer
(180 s default). Record the outage, then restore BFD.

**Task 8 — Verify graceful restart and NSF.** Check the GR capability is *advertised and received*
on every BGP session and that OSPF shows NSF on the CEs and helper support on CORE. Explain what
these protect against and why they would not help in Task 6.

### Part C — SSO and design

**Task 9 — Interpret SSO output.** The campus core will be a Catalyst 9500 StackWise Virtual
pair. Read this representative output and answer the questions:

```text
C9500-CORE# show redundancy states
       my state = 13 -ACTIVE
     peer state = 8  -STANDBY HOT
           Mode = Duplex
        Unit ID = 1
Redundancy Mode (Operational) = sso
Redundancy Mode (Configured)  = sso
Redundancy State              = sso
     Manual Swact = enabled
 Communications = Up

C9500-CORE# show ip ospf | include NSF|Non-Stop
 Non-Stop Forwarding enabled
 IETF NSF helper support enabled
```

1. What does `STANDBY HOT` mean for the routing and forwarding state of switch 2?
2. If switch 1 fails, which mechanism keeps packets forwarding and which keeps the neighbours (CE1/CE2) from flushing routes?
3. Why must CE1/CE2 be NSF-aware (helpers) even though they are not themselves redundant chassis?
4. Why is SSO with NSF *not* combined with 300 ms BFD on the same OSPF adjacency without care?

**Task 10 — Find the remaining single points of failure.** List every component whose failure
still breaks cloud reachability in this lab (hint: look at INET) and propose a fix for each.

**Task 11 — Decision record.** Write one page, "Hybrid enterprise design", with the headings
*Campus tiers*, *Fabric*, *Cloud edge*, *High availability*, *Residual risks*. It must satisfy every
criterion in section 9.

## 9. Verification

| Check | Pass criterion |
|---|---|
| `show crypto ikev2 sa` (CLOUD-GW) | Two SAs `READY`, local 198.51.100.10 and 198.51.100.11 |
| `show bfd neighbors` (CE1, CE2) | Session to the tunnel peer `Up` |
| `show ip bgp 172.16.10.0` (CE2) | Best path via iBGP from CE1 (LP 200); eBGP path via Tunnel20 present (LP 100) |
| `show ip bgp 10.0.10.0` (CLOUD-GW) | Best via 10.255.60.1 (path `65001`); alternate via 10.255.60.5 (`65001 65001 65001`) |
| `show ip route 172.16.10.0` (CORE) | `O E2` via 10.255.61.2 (CE1) only |
| Task 6 / Task 7 | Outage with BFD ≈ 1–3 s; without BFD tens of seconds or more |
| `show ip bgp neighbors <peer> \| include Graceful` | `Graceful Restart Capability: advertised and received` |
| `show ip ospf \| include NSF` (CE1) / (CORE) | NSF enabled / NSF helper support enabled |
| Task 9–10 answers | Match section 10 |
| Decision record | Five headings; states two-tier vs three-tier choice with a reason; names where the fabric sits; two tunnels to two endpoints; BFD, GR/NSF and SSO each placed at a named device; at least two residual risks with mitigations |

## 10. Expected Output

Representative output (values vary):

```text
CE2# show ip bgp 172.16.10.0
BGP routing table entry for 172.16.10.0/24, version 9
Paths: (2 available, best #1, table default)
  65150
    10.255.61.9 from 10.255.61.9 (10.255.255.11)
      Origin IGP, metric 0, localpref 200, valid, internal, best
  65150
    10.255.60.6 from 10.255.60.6 (198.51.100.10)
      Origin IGP, metric 0, localpref 100, valid, external

CLOUD-GW# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *>  10.0.10.0/24     10.255.60.1            101             0 65001 i
 *                    10.255.60.5            101             0 65001 65001 65001 i
 *>  172.16.10.0/24   0.0.0.0                  0         32768 i
 *>  172.16.20.0/24   0.0.0.0                  0         32768 i

CE1# show ip bgp neighbors 10.255.60.2 | include Graceful
  Graceful Restart Capability: advertised and received

CORE# show ip route 172.16.10.0
Routing entry for 172.16.10.0/24
  Known via "ospf 1", distance 110, metric 1, type extern 2, forward metric 100
  * 10.255.61.2, from 10.255.255.11, via GigabitEthernet0/0
```

Task 9 key: (1) switch 2 has synchronized configuration and L2/L3 state and a programmed
forwarding table, ready to take over without rebooting; (2) SSO keeps the hardware forwarding on the
existing FIB; NSF/graceful restart makes CE1/CE2 keep their routes towards the core while its
routing protocols restart; (3) NSF only works if neighbours act as helpers and do not reset the
adjacency; (4) the neighbour may declare the adjacency down (BFD) before graceful restart
completes — either use BFD settings that tolerate switchover time or rely on NSF on that link.

Task 10 key: INET (one provider for both tunnels) — add a second ISP or a private circuit for CE2;
CORE as a single router — in production the core is a redundant pair or StackWise Virtual; a
single CLOUD-GW region — consider a second region for disaster recovery.

## 11. Troubleshooting Scenarios

**Scenario A — asymmetric path.** Remove the AS-path prepend on CE2. Symptom: campus → cloud uses
CE1 but CLOUD-GW may return via CE2 (equal AS-path length, tie broken by router ID / age). Stateful
firewalls on the edge drop the asymmetric flow. Diagnose: `show ip bgp 10.0.10.0` on CLOUD-GW. Fix:
restore the prepend.

**Scenario B — both CEs redistribute.** Configure `bgp redistribute-internal` on CE2. Symptom: CORE
receives the cloud prefix from both CEs; CE2's copy points back to CE1 via iBGP and may create a
suboptimal path or loop during failover. Fix: redistribute only eBGP-learned paths.

**Scenario C — MTU black hole.** Remove `ip tcp adjust-mss 1360` and `ip mtu 1400` on both
tunnels. Symptom: pings work, large transfers stall. Diagnose: `ping 172.16.10.1 source Loopback10
size 1450 df-bit` from CORE. Fix: restore MTU/MSS on the tunnels.

## 12. Final Solution

Two CEs, two IPsec VTIs to two gateway endpoints, eBGP with BFD and graceful restart, iBGP with
next-hop-self, local preference and AS-path prepending for a deterministic primary, eBGP→OSPF
redistribution on the active edge and OSPF NSF towards the core. Configs:
[CORE](configs/final/CORE.cfg), [CE1](configs/final/CE1.cfg), [CE2](configs/final/CE2.cfg),
[INET](configs/final/INET.cfg), [CLOUD-GW](configs/final/CLOUD-GW.cfg).

## 13. Lessons Learned

- Cloud connectivity is a design problem: two edges, two tunnels, two provider endpoints, and ideally two transports.
- Make primary/backup explicit in both directions, or you get asymmetric routing.
- BFD shortens *detection*; graceful restart/NSF and SSO keep forwarding through *control-plane* restarts — different failures, different tools.
- SSO belongs in redundant chassis/StackWise Virtual cores; their neighbours must be NSF-aware.

> **ملاحظة:** الـ BFD يسرّع اكتشاف انقطاع المسار، بينما SSO و NSF يحافظان على تمرير الحركة أثناء إعادة تشغيل الـ control plane؛ لكل منهما نوع عطل مختلف.

## 14. Cleanup and Reset

1. `no shutdown` INET Gi0/0 and restore `fall-over bfd`, prepend, MTU/MSS if you changed them, or reload `configs/final`.
2. To reuse the routers: remove `router bgp`, `router ospf 1`, the tunnels and the crypto configuration (IPsec profile, transform set, IKEv2 profile, keyring, policy, proposal).
3. Delete the CML/GNS3/EVE-NG project when finished.
