# Lab 06-01 — MPLS LDP Core over OSPF and a BGP-Free Core

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-06-01-mpls-ldp-core` |
| Track / Module | CCNP ENARSI — [06 MPLS Fundamentals](../../README.md) |
| Level | Fundamentals (lab.yaml `level`) |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M) |
| Requirements | 4 × IOSv (free option: CML-Free with IOL) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.1 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.1 MPLS operations)

## 1. Objective

- Enable LDP over an OSPF core using both `mpls ip` (PEs) and `mpls ldp autoconfig` (P routers).
- Force the LDP router ID to Loopback0 and enable LDP-IGP synchronization.
- Read the LIB, the LFIB and CEF to trace one LSP hop by hop, including PHP.
- Prove that P routers forward customer traffic without running BGP.
- Diagnose LDP failures caused by unreachable router IDs, missing `mpls ip` and MTU.

## 2. Scenario

The enterprise operates its own MPLS backbone between two data centers. The core
routers P1 and P2 are small, older platforms that must not carry the BGP table.
The data-center edge routers PE1 and PE2 exchange customer prefixes
(172.16.1.0/24 and 172.16.2.0/24) over iBGP between loopbacks. You must build the
label-switched core and prove, with labels, how packets cross it. Label ranges are
allocated per router so every label in an output immediately identifies its owner.

## 3. Required Devices

| Device | Role | Image | Label range |
|---|---|---|---|
| PE1 | LER, iBGP | IOSv 15.9(3)M | 1000–1999 |
| P1 | LSR | IOSv 15.9(3)M | 2000–2999 |
| P2 | LSR | IOSv 15.9(3)M | 3000–3999 |
| PE2 | LER, iBGP | IOSv 15.9(3)M | 4000–4999 |

## 4. Topology

```mermaid
flowchart LR
    PE1["PE1<br/>Lo0 10.0.0.1<br/>Lo100 172.16.1.0/24"] -- "Gi0/0 10.255.12.0/30 Gi0/0<br/>OSPF+LDP" --- P1["P1<br/>Lo0 10.0.0.2"]
    P1 -- "Gi0/1 10.255.23.0/30 Gi0/0<br/>OSPF+LDP" --- P2["P2<br/>Lo0 10.0.0.3"]
    P2 -- "Gi0/1 10.255.34.0/30 Gi0/0<br/>OSPF+LDP" --- PE2["PE2<br/>Lo0 10.0.0.4<br/>Lo100 172.16.2.0/24"]
    PE1 -. "iBGP AS 65000 Lo0-Lo0" .- PE2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| PE1 | Lo0 | 10.0.0.1/32 | OSPF, LDP ID, BGP source |
| PE1 | Lo100 | 172.16.1.1/24 | BGP only (not in OSPF) |
| PE1 | Gi0/0 | 10.255.12.1/30 | `mpls ip` |
| P1 | Lo0 | 10.0.0.2/32 | |
| P1 | Gi0/0 / Gi0/1 | 10.255.12.2/30, 10.255.23.1/30 | LDP via autoconfig |
| P2 | Lo0 | 10.0.0.3/32 | |
| P2 | Gi0/0 / Gi0/1 | 10.255.23.2/30, 10.255.34.1/30 | LDP via autoconfig |
| PE2 | Lo0 | 10.0.0.4/32 | OSPF, LDP ID, BGP source |
| PE2 | Lo100 | 172.16.2.1/24 | BGP only |
| PE2 | Gi0/0 | 10.255.34.2/30 | `mpls ip` |

## 6. VLAN Table

Not applicable — routed point-to-point core links.

## 7. Configuration Files

| Device | Final |
|---|---|
| PE1 | [configs/final/PE1.cfg](configs/final/PE1.cfg) |
| P1 | [configs/final/P1.cfg](configs/final/P1.cfg) |
| P2 | [configs/final/P2.cfg](configs/final/P2.cfg) |
| PE2 | [configs/final/PE2.cfg](configs/final/PE2.cfg) |

Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — IGP.** Configure addresses and OSPF area 0 (point-to-point links,
reference bandwidth 100 Gbps). Verify every router reaches every Lo0.

**Task 2 — iBGP before MPLS (observe the failure).** Configure iBGP PE1 ↔ PE2 and
advertise Lo100. Ping `172.16.2.1 source 172.16.1.1` from PE1: it **fails**
because P1 receives a plain IP packet for 172.16.2.1 and has no route. This is
the problem MPLS solves.

**Task 3 — Label ranges and router ID (all routers).**

```text
mpls label range 2000 2999          ! per router, see section 3
mpls ldp router-id Loopback0 force
```

**Task 4 — Enable LDP.** PEs: `mpls ip` on the core interface. P routers:
`router ospf 1` → `mpls ldp autoconfig area 0`. All: `mpls ldp sync` under OSPF.

**Task 5 — Repeat the ping.** It now succeeds: PE1 imposes the label that P1
advertised for 10.0.0.4/32 (the BGP next hop).

**Task 6 — Trace the LSP.** For FEC 10.0.0.4/32 record the local/outgoing labels
on each router and draw the push/swap/pop sequence.

## 9. Verification

| Command | Device | Proves |
|---|---|---|
| `show mpls interfaces` | all | Core interfaces `IP Yes`, `Operational Yes` |
| `show mpls ldp neighbor` | P1 | Two peers, `State: Oper`, LDP IDs 10.0.0.1:0 and 10.0.0.3:0 |
| `show mpls ldp bindings 10.0.0.4 32` | P1 | Local label 2xxx; remote bindings from PE1 (1xxx) and P2 (3xxx) — liberal retention |
| `show mpls forwarding-table 10.0.0.4` | P1 | Outgoing label = P2's binding (only the IGP next hop is used) |
| `show mpls forwarding-table 10.0.0.4` | P2 | `Pop Label` — PE2 advertised implicit null (PHP) |
| `show ip cef 172.16.2.0/24 detail` | PE1 | Recursive via 10.0.0.4, `label` = P1's binding for 10.0.0.4 |
| `show ip route 172.16.2.0` | P1 | `% Network not in table` — BGP-free core |
| `traceroute 172.16.2.1 source 172.16.1.1` | PE1 | MPLS labels shown per hop |
| `show mpls ldp igp sync` | P1 | `LDP configured; LDP-IGP Synchronization enabled`, `Sync status: sync achieved` |

## 10. Expected Output

Label values are representative (IOS allocates from the bottom of each range).

```text
P1# show mpls ldp neighbor
    Peer LDP Ident: 10.0.0.1:0; Local LDP Ident 10.0.0.2:0
        TCP connection: 10.0.0.1.646 - 10.0.0.2.27154
        State: Oper; Msgs sent/rcvd: 42/41; Downstream
        Up time: 00:18:22
        LDP discovery sources:
          GigabitEthernet0/0, Src IP addr: 10.255.12.1
        Addresses bound to peer LDP Ident:
          10.255.12.1     10.0.0.1        172.16.1.1
    Peer LDP Ident: 10.0.0.3:0; Local LDP Ident 10.0.0.2:0
        TCP connection: 10.0.0.3.646 - 10.0.0.2.40213
        State: Oper; Msgs sent/rcvd: 40/40; Downstream
```

```text
P1# show mpls ldp bindings 10.0.0.4 32
  lib entry: 10.0.0.4/32, rev 14
        local binding:  label: 2004
        remote binding: lsr: 10.0.0.1:0, label: 1004
        remote binding: lsr: 10.0.0.3:0, label: 3002
```

```text
P1# show mpls forwarding-table
Local      Outgoing   Prefix           Bytes Label   Outgoing   Next Hop
Label      Label      or Tunnel Id     Switched      interface
2000       Pop Label  10.0.0.1/32      0             Gi0/0      10.255.12.1
2001       Pop Label  10.0.0.3/32      0             Gi0/1      10.255.23.2
2002       Pop Label  10.255.34.0/30   0             Gi0/1      10.255.23.2
2004       3002       10.0.0.4/32      4120          Gi0/1      10.255.23.2
```

```text
PE1# traceroute 172.16.2.1 source 172.16.1.1
Type escape sequence to abort.
Tracing the route to 172.16.2.1
  1 10.255.12.2 [MPLS: Label 2004 Exp 0] 3 msec 2 msec 2 msec
  2 10.255.23.2 [MPLS: Label 3002 Exp 0] 2 msec 2 msec 2 msec
  3 10.255.34.2 3 msec *  3 msec
```

Reading the trace: PE1 **pushes** 2004 (P1's label for 10.0.0.4/32), P1 **swaps**
to 3002, P2 **pops** (PHP) and PE2 performs a plain IP lookup.

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Command → evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | P2: `interface Loopback0` → `no ip ospf 1 area 0` | P1–P2 and P2–PE2 LDP sessions down; discovery still works | `show mpls ldp discovery detail` (P1) → `10.0.0.3:0 ... Transport IP addr: 10.0.0.3` with no matching neighbor; `show ip route 10.0.0.3` → not in table | LDP transport address unreachable | Advertise Lo0 again |
| B | P1: `router ospf 1` → `no mpls ldp autoconfig area 0` then `mpls ip` only on Gi0/0 | PE1 → 172.16.2.1 fails; IGP fine | P1 `show mpls forwarding-table 10.0.0.4` → `No Label` out Gi0/1; P1 forwards unlabeled packets to P2, which has no route for 172.16.2.1 | LDP missing on P1–P2 link breaks the LSP; BGP-free core black-holes | Enable LDP on Gi0/1; LDP-IGP sync makes OSPF avoid such a link when an alternate exists |
| C | PE2: `interface Loopback0` → `ip ospf network point-to-point` and change mask to /24 | PE1 still pings 10.0.0.4, but FEC mismatch: bindings exist for 10.0.0.0/24 | PE1 `show ip cef 172.16.2.0 detail` → recursive via 10.0.0.0/24; BGP next hop 10.0.0.4 matched by /24 label; LSP may terminate at wrong router in larger cores | Loopback FEC not a /32 | Keep loopbacks /32 (default loopback network type) |
| D | P1: replace the router-ID command with `mpls ldp router-id GigabitEthernet0/0 force`, then shut Gi0/0 | The P1–P2 session also drops although the P1–P2 link is up | `show mpls ldp neighbor` (P2) → no peer 10.255.12.2:0; `show mpls ldp discovery detail` shows the transport address 10.255.12.2 no longer exists | LDP ID and transport address tied to one physical interface | `mpls ldp router-id Loopback0 force` |
| E | Lower PE1 Gi0/0 to `mtu 1500` while the hosts send 1500-byte DF packets from a LAN behind PE1 | Large transfers stall, small pings work | `ping 172.16.2.1 source 172.16.1.1 size 1500 df-bit` → `M.M.M` | 4-byte label exceeds MTU on the path | Raise L2 MTU / `mpls mtu`, or adjust TCP MSS at the edge |
| F | Configure `mpls ldp neighbor 10.0.0.2 password CHANGE_ME_LAB_ONLY` on PE1 only | PE1–P1 session drops | `%TCP-6-BADAUTH: No MD5 digest from 10.0.0.1(646)` on P1 | Authentication on one side only | Configure on both, or remove |

**Ticket B reasoning.** IOS removes the label when the downstream neighbor has no
binding ("No Label"/"Untagged"). For IGP destinations that still works; for BGP
destinations it fails because the next router has no IP route. Always test LSPs
with BGP-only prefixes, not loopbacks.

## 12. Final Solution

OSPF area 0 provides loopback reachability; LDP runs on all core links (explicit
`mpls ip` on PEs, `mpls ldp autoconfig` on P routers) with Loopback0 as router ID,
LDP-IGP sync and readable per-router label ranges; PE1 and PE2 exchange customer
prefixes over iBGP while P1 and P2 forward purely on labels. Configs:
[PE1](configs/final/PE1.cfg) · [P1](configs/final/P1.cfg) · [P2](configs/final/P2.cfg) ·
[PE2](configs/final/PE2.cfg).

## 13. Lessons Learned

- LDP sessions need a reachable transport address — advertise the loopbacks.
- The LFIB uses only the IGP next hop's binding; the LIB keeps them all.
- PHP means the penultimate router shows `Pop Label`; the egress does an IP lookup.
- A BGP-free core works only if every link of the LSP runs LDP — test with BGP-only prefixes.
- Use LDP-IGP sync to avoid black holes during convergence.
- Keep PE loopbacks as /32 FECs and never summarize them.

> **ملاحظة:** نجاح ping بين عناوين Loopback لا يثبت سلامة LSP؛ اختبر دائماً ببادئات موجودة في BGP فقط.

## 14. Cleanup and Reset

Delete the lab in CML (Stop → Wipe → Delete) or close and delete the GNS3/EVE-NG project, so no LDP
sessions or label bindings carry over. To repeat the lab on the same nodes, erase the startup configuration on
every router (`write erase`, then `reload` without saving) and paste only the Task 1 addressing again. If you
introduced the troubleshooting faults, re-paste the files in `configs/final/` and check `show mpls ldp neighbor`
shows two `Oper` peers on P1 before you start again.
