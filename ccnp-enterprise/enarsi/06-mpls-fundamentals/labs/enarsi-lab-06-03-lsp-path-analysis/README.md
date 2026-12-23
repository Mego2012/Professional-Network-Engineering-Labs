# Lab 06-03 — End-to-End LSP Analysis in a Multi-Area MPLS Core

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-06-03-lsp-path-analysis` |
| Track / Module | CCNP ENARSI — [06 MPLS Fundamentals](../../README.md) |
| Level | Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M) |
| Requirements | 5 × IOSv (free option: CML-Free with IOL — exactly the 5-node limit) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.1 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.1 MPLS operations). The design topics here (FEC exact match, PHP,
TTL propagation, explicit null, session protection) explain *why* LSPs break; they are the advanced layer of 2.1.

## 1. Objective

- Trace an LSP label by label (push, swap, pop) through five routers in both directions and draw it.
- Prove that LDP binds labels to the exact IGP prefix: an ABR summary that hides a PE loopback ends the LSP at the ABR.
- Explain penultimate-hop popping (PHP) and show how a BGP next hop on a link subnet makes the wrong router pop.
- Find a failure that only appears on failover: an alternate path without LDP and without LDP-IGP sync.
- Use LSP ping/traceroute return codes (`L`, `B`, `!`, `.`) to locate the router that drops labelled traffic.
- Configure and measure `no mpls ip propagate-ttl forwarded`, `mpls ldp explicit-null` and `mpls ldp session protection`.

## 2. Scenario

The carrier from lab 06-02 merged with a smaller provider. The merged core uses two OSPF areas: PE1 (former
partner network) sits in area 1 behind ABR P1; the backbone ring P1–P2–P3 and PE2 are in area 0. Customer
prefixes 172.16.1.0/24 (Site 1, PE1) and 172.16.2.0/24 (Site 2, PE2) are carried in iBGP only.

The migration team reports: "OSPF is perfect — every router reaches every loopback — but no customer traffic
crosses the core in either direction." Management also wants three design changes once traffic flows:
hide the core from customer traceroutes, keep the MPLS EXP (QoS) marking until the last hop into PE2, and avoid
relearning labels when the P1–P2 link flaps.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| PE1 | Site 1 PE, OSPF area 1 | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| P1 | ABR area 0/1 | IOSv 15.9(3)M | 1 |
| P2, P3 | Core ring LSRs | IOSv 15.9(3)M | 2 |
| PE2 | Site 2 PE | IOSv 15.9(3)M | 1 |

Five nodes is exactly the CML-Free limit. Label ranges identify the allocating router: PE1 1000–1999,
P1 2000–2999, P2 3000–3999, PE2 4000–4999, P3 5000–5999.

## 4. Topology

```mermaid
flowchart LR
    subgraph A1["OSPF area 1"]
      PE1["PE1<br/>Lo0 10.1.0.1<br/>Lo100 172.16.1.1/24"]
    end
    subgraph A0["OSPF area 0"]
      P1["P1 (ABR)<br/>Lo0 10.0.0.1"]
      P2["P2<br/>Lo0 10.0.0.2"]
      P3["P3<br/>Lo0 10.0.0.3"]
      PE2["PE2<br/>Lo0 10.0.0.4<br/>Lo100 172.16.2.1/24"]
    end
    PE1 -- "Gi0/0 10.1.255.0/30 Gi0/0" --- P1
    P1 -- "Gi0/1 10.255.12.0/30 Gi0/0<br/>cost 100" --- P2
    P1 -- "Gi0/2 10.255.13.0/30 Gi0/0<br/>cost 200" --- P3
    P3 -- "Gi0/1 10.255.32.0/30 Gi0/2<br/>cost 200" --- P2
    P2 -- "Gi0/1 10.255.22.0/30 Gi0/0" --- PE2
    PE1 <-. "iBGP AS 65000 Lo0-Lo0" .-> PE2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | OSPF area | Notes |
|---|---|---|---|---|
| PE1 | Lo0 / Lo100 | 10.1.0.1/32 / 172.16.1.1/24 | 1 / — | BGP next hop / BGP-only prefix |
| PE1 | Gi0/0 | 10.1.255.1/30 | 1 | To P1 |
| P1 | Lo0 | 10.0.0.1/32 | 0 | ABR |
| P1 | Gi0/0 / Gi0/1 / Gi0/2 | 10.1.255.2/30 / 10.255.12.1/30 / 10.255.13.1/30 | 1 / 0 / 0 | Gi0/2 cost 200 |
| P2 | Lo0 | 10.0.0.2/32 | 0 | |
| P2 | Gi0/0 / Gi0/1 / Gi0/2 | 10.255.12.2/30 / 10.255.22.1/30 / 10.255.32.2/30 | 0 | Gi0/2 cost 200 |
| P3 | Lo0 | 10.0.0.3/32 | 0 | |
| P3 | Gi0/0 / Gi0/1 | 10.255.13.2/30 / 10.255.32.1/30 | 0 | both cost 200 |
| PE2 | Lo0 / Lo100 | 10.0.0.4/32 / 172.16.2.1/24 | 0 / — | BGP next hop / BGP-only prefix |
| PE2 | Gi0/0 | 10.255.22.2/30 | 0 | To P2 |

## 6. VLAN Table

Not applicable — routed point-to-point core links only.

## 7. Configuration Files

| Device | Initial (faulty, design changes not yet applied) | Final |
|---|---|---|
| PE1 | [configs/initial/PE1.cfg](configs/initial/PE1.cfg) | [configs/final/PE1.cfg](configs/final/PE1.cfg) |
| P1 | [configs/initial/P1.cfg](configs/initial/P1.cfg) | [configs/final/P1.cfg](configs/final/P1.cfg) |
| P2 | [configs/initial/P2.cfg](configs/initial/P2.cfg) | [configs/final/P2.cfg](configs/final/P2.cfg) |
| P3 | [configs/initial/P3.cfg](configs/initial/P3.cfg) | [configs/final/P3.cfg](configs/final/P3.cfg) |
| PE2 | [configs/initial/PE2.cfg](configs/initial/PE2.cfg) | [configs/final/PE2.cfg](configs/final/PE2.cfg) |

Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key.

## 8. Implementation Steps

**Task 1 — Baseline.** Paste `configs/initial/`. Confirm that the IGP really is healthy, so that you can exclude it:
`show ip ospf neighbor`, `show ip route ospf`, `show mpls ldp neighbor`, `show ip bgp summary` (PEs). Then:

```text
PE1# ping 172.16.2.1 source 172.16.1.1        ! fails
PE2# ping 172.16.1.1 source 172.16.2.1        ! fails
```

**Task 2 — Draw the PE2 → PE1 LSP.** On every router along the path, for the BGP next hop of 172.16.1.0/24:

```text
PE2# show ip bgp 172.16.1.0
PE2# show ip route 10.1.0.1
PE2# show ip cef 172.16.1.0/24 detail
P2#  show mpls forwarding-table 10.1.0.0 16
P1#  show mpls forwarding-table 10.1.0.0 16
P1#  show ip route 10.1.0.0 255.255.0.0
PE2# traceroute mpls ipv4 10.1.0.1/32
```

Write down which FEC PE2 uses (the prefix the next hop resolves to), which router is the egress of that FEC,
and what that router does with the packet. Decide how to keep the PE loopback a /32 FEC across the area
boundary — remove the summary, or keep summarizing only link subnets — and apply your fix on P1.

**Task 3 — Draw the PE1 → PE2 LSP.**

```text
PE1# show ip bgp 172.16.2.0
PE1# show ip cef 172.16.2.0/24 detail
P1#  show mpls forwarding-table | include 10.255.22.0
P2#  show mpls ldp bindings 10.255.22.0 30
PE2# show running-config | section router bgp|route-map
```

Find the router that pops the label and the router that must then do an IP lookup for 172.16.2.1. Explain why a
next hop on a link subnet makes the *wrong* router (P1) the penultimate hop, and fix the BGP next hop on PE2 so
that it is the /32 Loopback0 (the `update-source` already does that once the route-map is removed). Run
`clear ip bgp 10.1.0.1 soft out` on PE2 and repeat both pings.

**Task 4 — Failover test.** With traffic working, start a continuous ping on PE1
(`ping 172.16.2.1 source 172.16.1.1 repeat 100000 timeout 1`) and shut P1 Gi0/1. Traffic must recover over P3.
If it does not:

```text
P1# show mpls forwarding-table 10.0.0.4 32
P3# show mpls interfaces
P3# show mpls forwarding-table 10.0.0.4 32
P2# show mpls ldp igp sync
P3# show mpls ldp igp sync
PE1# traceroute mpls ipv4 10.0.0.4/32
```

Read the LSP traceroute codes: a `B` (unlabeled output interface) at a transit router is the black hole.
Fix P3 so that both alternate links carry LDP and both ends run LDP-IGP sync. Re-enable P1 Gi0/1.

**Task 5 — Design change A: hide the core from customer traceroutes.** On PE1 and PE2:

```text
no mpls ip propagate-ttl forwarded
```

Compare `traceroute 172.16.2.1 source 172.16.1.1` (forwarded traffic, simulated customer) with
`traceroute 10.0.0.4` from PE1 (locally generated, still shows the core). Record the hop count before and after.

**Task 6 — Design change B: explicit null for QoS.** On PE2 configure `mpls ldp explicit-null`. On P2 check
`show mpls forwarding-table 10.0.0.4 32` before and after. With explicit null, P2 swaps to label 0 instead of
popping, so the EXP bits survive until PE2. Explain why this costs PE2 one extra lookup.

**Task 7 — Design change C: LDP session protection.** On all five routers configure `mpls ldp session protection`.
Verify `show mpls ldp neighbor detail` on P1 shows protection for peer 10.0.0.2 in state `Ready`. Shut P1 Gi0/1:
the LDP session to P2 stays up through targeted hellos over P3 (state `Protecting`), and the bindings learned from
P2 are kept. Bring Gi0/1 back and compare the time until `show mpls forwarding-table 10.0.0.4 32` is labelled again
with the result of Task 4.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `ping 172.16.1.1 source 172.16.2.1` | PE2 | Succeeds — FEC 10.1.0.1/32 is visible in area 0 (Task 2) |
| `show ip route 10.1.0.1` | PE2 | `O IA 10.1.0.1/32`, not a /16 summary |
| `show ip bgp 172.16.2.0` | PE1 | Next hop `10.0.0.4` (Loopback0), not 10.255.22.2 |
| `show mpls forwarding-table 10.0.0.4 32` | P1 | Outgoing label 3xxx (P2's label), not `Pop Label` |
| `traceroute mpls ipv4 10.0.0.4/32` with P1 Gi0/1 shut | PE1 | `L` at P1, P3 and P2, `!` at PE2 — alternate LSP is complete |
| `show mpls ldp igp sync` | P2, P3 | Gi0/2 (P2) and Gi0/1 (P3): `sync achieved` |
| `traceroute 172.16.2.1 source 172.16.1.1` | PE1 | One hop to PE2 only (TTL not propagated for forwarded traffic) |
| `traceroute 10.0.0.4` | PE1 | Every core hop listed (local traffic still propagates TTL) |
| `show mpls forwarding-table 10.0.0.4 32` | P2 | Outgoing label `explicit-n` |
| `show mpls ldp neighbor 10.0.0.2 detail` | P1 | `LDP Session Protection enabled, state: Ready` (during failover: `Protecting`) |

## 10. Expected Output

Representative output; labels and timers will differ.

Fault 1 (summary on P1) — PE2 resolves the next hop to the summary, and the LSP for that FEC ends at P1:

```text
PE2# show ip route 10.1.0.1
Routing entry for 10.1.0.0/16
  Known via "ospf 1", distance 110, metric 300, type inter area
  Last update from 10.255.22.1 on GigabitEthernet0/0, 00:04:12 ago

P1# show mpls forwarding-table 10.1.0.0 16
Local      Outgoing   Prefix           Bytes Label   Outgoing   Next Hop
Label      Label      or Tunnel Id     Switched      interface
2007       No Label   10.1.0.0/16      2310          Null0      directly connected
```

P1 removes the label and does an IP lookup for 172.16.1.1 — a BGP-only prefix it does not know — and drops it.

Fault 2 (next hop on a link subnet) — P2 is directly connected to 10.255.22.0/30 and advertises implicit null:

```text
PE1# show ip bgp 172.16.2.0
BGP routing table entry for 172.16.2.0/24, version 9
  Local
    10.255.22.2 (metric 400) from 10.0.0.4 (10.0.0.4)
      Origin IGP, metric 0, localpref 100, valid, internal, best

P1# show mpls forwarding-table | include 10.255.22.0
2004       Pop Label  10.255.22.0/30   1720          Gi0/1      10.255.12.2
```

After the fixes and design changes:

```text
P2# show mpls forwarding-table 10.0.0.4 32
Local      Outgoing   Prefix           Bytes Label   Outgoing   Next Hop
Label      Label      or Tunnel Id     Switched      interface
3004       explicit-n 10.0.0.4/32      5120          Gi0/1      10.255.22.2

PE1# traceroute 172.16.2.1 source 172.16.1.1
Type escape sequence to abort.
Tracing the route to 172.16.2.1
  1 10.255.22.2 4 msec 3 msec 3 msec

P1# show mpls ldp neighbor 10.0.0.2 detail | include Protection|state
        LDP Session Protection enabled, state: Ready
```

Fault 3 during the failover test, before the fix:

```text
PE1# traceroute mpls ipv4 10.0.0.4/32
  0 10.1.255.1 MRU 1500 [Labels: 2003 Exp: 0]
L 1 10.1.255.2 MRU 1500 [Labels: 5003 Exp: 0] 3 ms
B 2 10.255.13.2 MRU 1504 [No Label] 3 ms
. 3 *
```

## 11. Troubleshooting Scenarios

Answer key for the three faults in `configs/initial` plus two optional drills.

| # | Fault | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | P1: `area 1 range 10.1.0.0 255.255.0.0` | PE2 → Site 1 black-holed; all loopbacks still ping | PE2 `show ip route 10.1.0.1` → /16 summary; P1 LFIB for 10.1.0.0/16 → `No Label` to Null0; LSP traceroute from PE2 ends at P1 | LDP needs an exact-match IGP route for the FEC; the summary makes P1 the egress of the LSP and P1 has no BGP route | Remove the range (or summarize only link subnets, never PE loopbacks) |
| 2 | PE2: `route-map RM-NH-OUT` with `set ip next-hop 10.255.22.2` toward PE1 | PE1 → Site 2 black-holed | PE1 next hop 10.255.22.2; P1 `Pop Label` for 10.255.22.0/30 | P2 is the egress for its connected /30 and advertises implicit null, so P1 pops and P2 receives an IP packet for 172.16.2.1 it cannot route | Remove the route-map; let `update-source Loopback0` set the /32 next hop |
| 3 | P3: no `mpls ip` on Gi0/1 and no `mpls ldp sync` | Traffic fails only when P1–P2 is down | LSP traceroute `B` at P3; P3 `show mpls interfaces` lacks Gi0/1; P2 Gi0/2 sync not achieved | Alternate path is not label-switched; sync on one end only (P2) does not stop P1 from choosing it | `mpls ip` on P3 Gi0/1 and `mpls ldp sync` under OSPF on P3 |
| D1 | (drill) PE2: `mpls ldp explicit-null` together with a QoS policy on P2 that matches `mpls experimental topmost 5` | — | `show policy-map interface` on P2 counts packets only with explicit null | With PHP the EXP bits are removed at P2 before PE2 can see them | Use explicit null where egress QoS needs EXP |
| D2 | (drill) Remove `mpls ldp session protection` from P1 only | P1–P2 session drops with the link although P2 still offers protection | P1 `show mpls ldp neighbor 10.0.0.2 detail` → no protection line; `%LDP-5-NBRCHG` DOWN when Gi0/1 shuts | Session protection must be enabled on both peers so that both accept the targeted hello adjacency | Configure `mpls ldp session protection` on P1 again |

**Method.** Each fault was invisible in `show ip route` and `show ip ospf neighbor`. What exposed them was the
same three-step question asked at every hop: *which FEC does this packet match, which label did the downstream
router advertise for it, and who will do the IP lookup?*

## 12. Final Solution

P1 no longer summarizes area 1, so 10.1.0.1/32 is an exact-match FEC everywhere; PE2 advertises its customer prefix
with Loopback0 as next hop; P3 runs LDP on both alternate links and every router runs LDP-IGP sync. As design
changes, the PEs stop propagating IP TTL into the label for forwarded traffic, PE2 requests explicit null, and every
router protects its LDP sessions with targeted hellos. Final configs: [PE1](configs/final/PE1.cfg) ·
[P1](configs/final/P1.cfg) · [P2](configs/final/P2.cfg) · [P3](configs/final/P3.cfg) · [PE2](configs/final/PE2.cfg).

## 13. Lessons Learned

- LDP on IOS binds labels to exact IGP prefixes: never summarize PE loopbacks across area or level boundaries.
- The BGP next hop must be a PE /32 loopback; a link subnet moves PHP to the wrong router.
- Failover paths need the same MPLS configuration and LDP-IGP sync on both ends — test them deliberately.
- LSP traceroute's `B` code marks the router that sends traffic unlabeled.
- `no mpls ip propagate-ttl forwarded` hides the core from customers but keeps your own troubleshooting traceroutes.
- Explicit null preserves EXP to the egress at the cost of an extra label lookup there.
- Session protection keeps bindings through a link flap, shortening re-convergence of the LFIB.

> **ملاحظة:** في MPLS، صحة جدول التوجيه (IGP) لا تعني صحة LSP. اسأل في كل قفزة: ما الـ FEC؟ ما الـ Label؟ ومن سيقوم بالبحث في جدول IP؟

## 14. Cleanup and Reset

Bring every interface you shut back up (`no shutdown` on P1 Gi0/1). To repeat the lab, `write erase` + `reload`
each router and paste `configs/initial/` again; to keep a working core, paste `configs/final/`. Stop any continuous
ping with Ctrl+Shift+6. Finally stop, wipe and delete the CML lab (or delete the GNS3/EVE-NG project).
