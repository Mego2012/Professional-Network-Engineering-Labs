# Lab 06-02 — LDP Troubleshooting Tickets in a Diamond MPLS Core

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-06-02-ldp-troubleshooting` |
| Track / Module | CCNP ENARSI — [06 MPLS Fundamentals](../../README.md) |
| Level | Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M) |
| Requirements | 4 × IOSv (free option: CML-Free with IOL) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.1 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.1 MPLS operations: LSR, LDP, label switching, LSP)

## 1. Objective

- Start from a faulty MPLS core (`configs/initial`) and close four user tickets with evidence, not guesses.
- Read LDP discovery, session, LIB (bindings) and LFIB (forwarding table) output and tell which one is wrong.
- Explain why a BGP-free core black-holes traffic only in one direction when the ingress LSR sends unlabeled packets.
- Use LSP ping and LSP traceroute (`ping mpls ipv4`, `traceroute mpls ipv4`) to locate the broken LSR.
- Verify LDP-IGP synchronization and explain how it moves traffic away from a link without an LDP session.
- Recognise an LDP label allocation filter, an ACL that drops LDP hellos, an LDP router ID bound to a physical
  interface, and an MPLS MTU problem.

## 2. Scenario

A regional carrier runs a small BGP-free MPLS core between two provider edge routers. PE1 serves Site 1
(172.16.1.0/24) and PE2 serves Site 2 (172.16.2.0/24); only the PEs run BGP. P1 is the primary path, P2 a
higher-cost backup. After a night of changes by three engineers, the NOC opened four tickets:

| Ticket | Reported by | Text |
|---|---|---|
| 1 | Site 1 | "We cannot reach anything at Site 2. Site 2 says they can reach us." |
| 2 | Change board | "During last week's P1 maintenance window, Site 2 → Site 1 traffic stopped although P2 was up." |
| 3 | Site 1 | "Once ticket 1 is fixed: file copies to Site 2 hang, pings work." |
| 4 | NOC | "Every time the PE1–P2 link flaps, PE2 logs an LDP session reset with P2." |

Your job: find every root cause, fix it with the smallest change, and prove the fix.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| PE1, PE2 | Provider edge (LER), iBGP AS 65000 | IOSv 15.9(3)M (CML-Free: IOL) | 2 |
| P1 | Primary-path LSR with a label allocation filter | IOSv 15.9(3)M | 1 |
| P2 | Backup-path LSR | IOSv 15.9(3)M | 1 |

Four nodes fit the CML-Free limit. No licences beyond the emulator images are needed. Per-router label
ranges (PE1 1000–1999, P1 2000–2999, P2 3000–3999, PE2 4000–4999) make every label in an output identify the
router that allocated it.

## 4. Topology

```mermaid
flowchart LR
    PE1["PE1<br/>Lo0 10.0.0.1<br/>Lo100 172.16.1.1/24"]
    P1["P1<br/>Lo0 10.0.0.2"]
    P2["P2<br/>Lo0 10.0.0.3"]
    PE2["PE2<br/>Lo0 10.0.0.4<br/>Lo100 172.16.2.1/24"]
    PE1 -- "Gi0/0 10.255.12.0/30 Gi0/0<br/>cost 100" --- P1
    P1 -- "Gi0/1 10.255.24.0/30 Gi0/0<br/>cost 100" --- PE2
    PE1 -- "Gi0/1 10.255.13.0/30 Gi0/0<br/>cost 500" --- P2
    P2 -- "Gi0/1 10.255.34.0/30 Gi0/1<br/>cost 500, INFRA-IN on PE2" --- PE2
    PE1 <-. "iBGP AS 65000 between Lo0" .-> PE2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| PE1 | Lo0 / Lo100 | 10.0.0.1/32 / 172.16.1.1/24 | LDP ID + BGP source / Site 1 prefix (BGP only) |
| PE1 | Gi0/0 | 10.255.12.1/30 | To P1, cost 100 |
| PE1 | Gi0/1 | 10.255.13.1/30 | To P2, cost 500 |
| P1 | Lo0 | 10.0.0.2/32 | LDP ID |
| P1 | Gi0/0 / Gi0/1 | 10.255.12.2/30 / 10.255.24.1/30 | Primary path |
| P2 | Lo0 | 10.0.0.3/32 | LDP ID |
| P2 | Gi0/0 / Gi0/1 | 10.255.13.2/30 / 10.255.34.1/30 | Backup path, cost 500 |
| PE2 | Lo0 / Lo100 | 10.0.0.4/32 / 172.16.2.1/24 | LDP ID + BGP source / Site 2 prefix (BGP only) |
| PE2 | Gi0/0 / Gi0/1 | 10.255.24.2/30 / 10.255.34.2/30 | Gi0/1 has ACL INFRA-IN inbound |

OSPF uses `auto-cost reference-bandwidth 100000`, so a 1 Gb/s link costs 100; the backup links are set to 500.

## 6. VLAN Table

Not applicable — every link is a routed point-to-point interface; there is no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial (faulty) | Final (repaired) |
|---|---|---|
| PE1 | [configs/initial/PE1.cfg](configs/initial/PE1.cfg) | [configs/final/PE1.cfg](configs/final/PE1.cfg) |
| P1 | [configs/initial/P1.cfg](configs/initial/P1.cfg) | [configs/final/P1.cfg](configs/final/P1.cfg) |
| P2 | [configs/initial/P2.cfg](configs/initial/P2.cfg) | [configs/final/P2.cfg](configs/final/P2.cfg) |
| PE2 | [configs/initial/PE2.cfg](configs/initial/PE2.cfg) | [configs/final/PE2.cfg](configs/final/PE2.cfg) |

Metadata: [lab.yaml](lab.yaml). Do not open the final configs or `diff` the two folders until you have written
down your own root cause for every ticket — section 11 is the answer key.

## 8. Implementation Steps

**Task 1 — Load the faulty network and baseline it.** Paste `configs/initial/*.cfg` on the four routers and wait
two minutes. Record a baseline on every router; you will compare against it after each fix:

```text
show ip ospf neighbor
show mpls interfaces
show mpls ldp neighbor
show ip bgp summary          ! PE1 and PE2 only
```

**Task 2 — Reproduce Ticket 1 from both sites.**

```text
PE1# ping 172.16.2.1 source 172.16.1.1
PE2# ping 172.16.1.1 source 172.16.2.1
```

Only the PE1 → PE2 direction fails. Write down why a one-way failure points at label imposition on the path
from PE1, not at BGP (both PEs have the route) or OSPF (both loopbacks are reachable).

**Task 3 — Follow the LSP hop by hop for FEC 10.0.0.4/32 (BGP next hop of 172.16.2.0/24).**

```text
PE1# show ip cef 172.16.2.0/24 detail
PE1# show mpls forwarding-table 10.0.0.4 32
PE1# show mpls ldp bindings 10.0.0.4 32
PE1# show mpls interfaces
PE1# show mpls ldp discovery detail
PE1# traceroute mpls ipv4 10.0.0.4/32
```

Decide whether PE1 has (a) no LDP on the outgoing interface, (b) an LDP session but no remote binding from P1,
or (c) both. Fix what you find on PE1, then repeat the commands. If PE1 still imposes no label, move to P1 and run
`show mpls ldp bindings 10.0.0.4 32` and `show running-config | section mpls ldp label`. A local binding missing on
P1 while the route exists means P1 is filtering label allocation — correct the prefix list so every /32 loopback
in 10.0.0.0/24 gets a label. Re-run the ping in both directions.

**Task 4 — Check LDP-IGP synchronization (part of Ticket 1).** Compare the routers:

```text
show mpls ldp igp sync
show ip ospf mpls ldp interface
show ip ospf database router 10.0.0.1
```

PE1 must also run `mpls ldp sync` under `router ospf 1`: with synchronization, a link whose LDP session is down is
advertised with the maximum metric, so the IGP itself steers traffic onto a labelled path until LDP recovers.

**Task 5 — Reproduce Ticket 2 (maintenance on P1).** Shut P1 Gi0/1, wait for OSPF to converge, and ping
172.16.1.1 from 172.16.2.1 on PE2. Then examine the backup path:

```text
P2# show mpls ldp discovery
PE2# show mpls ldp discovery detail
PE2# show ip access-lists INFRA-IN
PE2# show mpls forwarding-table 10.0.0.1 32
```

LDP link hellos are UDP 646 to 224.0.0.2; the session itself is TCP 646. Find which one INFRA-IN does not permit,
add it above the final `deny`, and confirm `show mpls ldp neighbor` on PE2 lists 10.0.0.3:0. Re-enable P1 Gi0/1.

**Task 6 — Reproduce Ticket 3.** With Tickets 1 and 2 fixed:

```text
PE1# ping 172.16.2.1 source 172.16.1.1 size 1500 df-bit
PE1# ping 172.16.2.1 source 172.16.1.1 size 1396 df-bit
PE1# show mpls interfaces GigabitEthernet0/0 detail
```

The labelled packet is 4 bytes larger than the IP packet. Find the interface whose MPLS MTU is smaller than the IP
MTU and remove the override (`no mpls mtu`). Note: in production you would raise the Layer 2 MTU of every core link
to at least 1508 bytes instead; the IOSv virtual NIC keeps 1500.

**Task 7 — Reproduce Ticket 4.** On PE1 shut Gi0/1 for 30 seconds, then bring it back, while watching PE2:

```text
PE2# show mpls ldp neighbor
PE2# show mpls ldp discovery detail
P2# show mpls ldp parameters
```

Identify which address P2 uses as its LDP ID and transport address and why it disappears with the PE1–P2 link.
Make the Loopback0 the LDP router ID (`mpls ldp router-id Loopback0 force`) and repeat the flap: the P2–PE2
session must stay up.

**Task 8 — Prove the repaired core.** Run the full verification in section 9 and an LSP ping to every PE loopback:

```text
PE1# ping mpls ipv4 10.0.0.4/32
PE2# ping mpls ipv4 10.0.0.1/32
```

On some IOS XE releases LSP ping and traceroute need `mpls oam` in global configuration first; IOSv 15.9 accepts
them without it.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `ping 172.16.2.1 source 172.16.1.1` | PE1 | `!!!!!` — Ticket 1 closed (BGP-only prefix across a labelled LSP) |
| `show mpls interfaces` | PE1 | Gi0/0 and Gi0/1 both `IP Yes (ldp)`, `Operational Yes` |
| `show mpls ldp bindings 10.0.0.4 32` | P1 | `local binding: label: 20xx` present (allocation filter fixed) |
| `show mpls forwarding-table 10.0.0.4 32` | PE1 | Outgoing label 20xx via Gi0/0 (not `No Label`) |
| `show mpls ldp igp sync` | PE1, P1, P2, PE2 | Every core interface `LDP-IGP Synchronization enabled`, `Sync status: sync achieved; peer reachable` |
| `show mpls ldp neighbor` | PE2 | Peers `10.0.0.2:0` and `10.0.0.3:0`, both `State: Oper` |
| `shutdown` P1 Gi0/1, then `ping 172.16.1.1 source 172.16.2.1` | PE2 | Succeeds over P2 — Ticket 2 closed |
| `ping 172.16.2.1 source 172.16.1.1 size 1500 df-bit` | PE1 | Succeeds — Ticket 3 closed |
| `show mpls ldp neighbor 10.0.0.3 detail` | PE2 | Peer LDP ID 10.0.0.3:0, transport 10.0.0.3; survives a PE1 Gi0/1 flap — Ticket 4 closed |
| `traceroute mpls ipv4 10.0.0.4/32` | PE1 | Each hop answers with `L` (labelled) and the egress with `!` |

## 10. Expected Output

Representative output after all fixes; label values and timers will differ.

```text
P1# show mpls ldp bindings 10.0.0.4 32
  lib entry: 10.0.0.4/32, rev 18
        local binding:  label: 2003
        remote binding: lsr: 10.0.0.1:0, label: 1004
        remote binding: lsr: 10.0.0.4:0, label: imp-null
```

```text
PE1# show mpls forwarding-table 10.0.0.4 32
Local      Outgoing   Prefix           Bytes Label   Outgoing   Next Hop
Label      Label      or Tunnel Id     Switched      interface
1004       2003       10.0.0.4/32      0             Gi0/0      10.255.12.2
```

Before the fix the same command showed `No Label` as the outgoing label, which means PE1 forwards the packet
unlabeled: P1 then does an IP lookup for 172.16.2.1, finds no route (it runs no BGP) and drops it.

```text
PE1# show mpls ldp igp sync
    GigabitEthernet0/0:
        LDP configured; LDP-IGP Synchronization enabled.
        Sync status: sync achieved; peer reachable.
        Sync delay time: 0 seconds (0 seconds left)
        IGP holddown time: infinite.
        Peer LDP Ident: 10.0.0.2:0
        IGP enabled: OSPF 1
```

```text
PE1# traceroute mpls ipv4 10.0.0.4/32
Tracing MPLS Label Switched Path to 10.0.0.4/32, timeout is 2 seconds

Codes: '!' - success, 'Q' - request not sent, '.' - timeout,
  'L' - labeled output interface, 'B' - unlabeled output interface,
  'D' - DS Map mismatch, 'F' - no FEC mapping, 'f' - FEC mismatch,
  'M' - malformed request, 'm' - unsupported tlvs, 'N' - no label entry,
  'P' - no rx intf label prot, 'p' - premature termination of LSP,
  'R' - transit router, 'I' - unknown upstream index,
  'l' - Label switched with FEC change, 'd' - see DDMAP for return code,
  'X' - unknown return code, 'x' - return code 0

Type escape sequence to abort.
  0 10.255.12.1 MRU 1500 [Labels: 2003 Exp: 0]
L 1 10.255.12.2 MRU 1500 [Labels: implicit-null Exp: 0] 2 ms
! 2 10.255.24.2 2 ms
```

```text
PE2# show mpls ldp discovery detail
 Local LDP Identifier:
    10.0.0.4:0
    Discovery Sources:
    Interfaces:
        GigabitEthernet0/0 (ldp): xmit/recv
            Hello interval: 5000 ms; Transport IP addr: 10.0.0.4
            LDP Id: 10.0.0.2:0
              Src IP addr: 10.255.24.1; Transport IP addr: 10.0.0.2
        GigabitEthernet0/1 (ldp): xmit/recv
            Hello interval: 5000 ms; Transport IP addr: 10.0.0.4
            LDP Id: 10.0.0.3:0
              Src IP addr: 10.255.34.1; Transport IP addr: 10.0.0.3
```

With the Ticket 2 fault, Gi0/1 showed `xmit` only (hellos sent, none received) and INFRA-IN's
`deny ip any any log` counter increased every 5 seconds with `%SEC-6-IPACCESSLOGP` messages for UDP 646.

## 11. Troubleshooting Scenarios

Answer key — compare with your own notes before reading.

| Ticket | Fault in `configs/initial` | Evidence | Root cause | Fix |
|---|---|---|---|---|
| 1a | PE1 Gi0/0: `mpls ip` missing | `show mpls interfaces` lists only Gi0/1; `show mpls forwarding-table 10.0.0.4 32` → `No Label` | Ingress LER has no LDP session on the best-path interface, so it sends customer packets unlabeled into the BGP-free core; P1 drops them. The reverse direction works because P1 (which does run sync) advertises its link to PE1 with the maximum metric, so PE2 returns traffic over the labelled P2 path | `interface Gi0/0` → `mpls ip` |
| 1b | PE1: `mpls ldp sync` missing under OSPF | `show mpls ldp igp sync` on PE1 shows sync not enabled; `show ip ospf database router 10.0.0.1` shows cost 100 on the link with no LDP session | Without sync, OSPF keeps preferring a link that cannot carry labels | `router ospf 1` → `mpls ldp sync` |
| 1c | P1: `ip prefix-list PL-LDP-ALLOC seq 10 permit 10.0.0.0/30 le 32` | P1 `show mpls ldp bindings 10.0.0.4 32` → no local binding; PE1 has no remote binding from 10.0.0.2:0 for that FEC | The label allocation filter allows only 10.0.0.0–10.0.0.3, so PE2's loopback (10.0.0.4) never gets a label from P1 | `ip prefix-list PL-LDP-ALLOC seq 10 permit 10.0.0.0/24 ge 32` |
| 2 | PE2 INFRA-IN: `permit udp any any eq 646` missing | PE2 `show mpls ldp discovery` → Gi0/1 `xmit` only; ACL log for UDP 646; when P1 is down PE2 shows `No Label` for 10.0.0.1/32 | Link hellos dropped, so no LDP adjacency on the backup path; on failover PE2 sends unlabeled packets to P2, which has no BGP route | Add the UDP 646 line before the final deny |
| 3 | PE1 Gi0/0: `mpls mtu 1400` | `ping ... size 1500 df-bit` → `M.M.M`; `show mpls interfaces Gi0/0 detail` → `MTU = 1400` | Labelled packets larger than the MPLS MTU need fragmentation; with DF set they are dropped and PMTUD stalls TCP | `no mpls mtu` (and raise L2 MTU in production) |
| 4 | P2: `mpls ldp router-id GigabitEthernet0/0 force` | PE2 `show mpls ldp neighbor` → peer `10.255.13.2:0`; session resets with `%LDP-5-NBRCHG ... DOWN (Interface not operational)` when PE1–P2 flaps | LDP ID and transport address belong to a physical interface; losing it tears down every session of P2 | `mpls ldp router-id Loopback0 force` |

**Why the one-way failure matters (Ticket 1).** A ping proves both directions at once. PE1 → PE2 requests die at
P1 because they arrive unlabeled and P1 has no BGP route. The replies take a different path: P1 runs LDP-IGP sync,
sees LDP configured on Gi0/0 but no session, and advertises the P1→PE1 link with the maximum metric (65535). PE2
therefore prefers PE2 → P2 → PE1 (cost 1000), which is fully labelled. PE1 does not run sync, so it keeps using the
cost-100 link — the asymmetry in Task 4 is the clue. Loopback-to-loopback pings would have hidden the problem
completely, because P1 knows every loopback from OSPF.

**Extra break-fix drills (optional, on the repaired network).**

1. On PE2 configure `mpls ldp neighbor 10.0.0.2 password CHANGE_ME_LAB_ONLY` without configuring P1. Identify the
   `%TCP-6-BADAUTH` message and decide which router reports it.
2. Remove Lo0 from OSPF on P2 (`no ip ospf 1 area 0`). Discovery stays up but the session does not: why?

## 12. Final Solution

PE1 runs LDP on both core interfaces and LDP-IGP synchronization; P1 allocates labels for every /32 loopback in
10.0.0.0/24 (`ge 32`); PE2's infrastructure ACL permits LDP hellos (UDP 646) and sessions (TCP 646) together with
OSPF, BGP, ICMP and site traffic; P2 uses Loopback0 as LDP router ID; no interface overrides the MPLS MTU.
Final configs: [PE1](configs/final/PE1.cfg) · [P1](configs/final/P1.cfg) · [P2](configs/final/P2.cfg) ·
[PE2](configs/final/PE2.cfg).

## 13. Lessons Learned

- Test LSPs with BGP-only prefixes and in both directions; loopback pings succeed over an unlabeled core.
- `No Label` at the ingress LER is a black hole in a BGP-free core; `Pop Label` at the penultimate hop is normal.
- The LIB (`show mpls ldp bindings`) explains the LFIB: no local binding → label allocation filter; no remote
  binding → no session with, or no advertisement from, the downstream LSR.
- Infrastructure ACLs must permit both LDP hellos (UDP 646 multicast) and the session (TCP 646).
- LDP-IGP synchronization only protects you when it runs on both ends of the link.
- Pin the LDP router ID to a loopback with `force`; the router ID is also the default transport address.
- Each label adds 4 bytes: size the core MTU for the deepest label stack you will carry.

> **ملاحظة:** فشل الاتصال في اتجاه واحد فقط داخل نواة MPLS خالية من BGP يعني غالباً أن الموجّه الداخل (Ingress) يرسل الحزم بدون Label.

## 14. Cleanup and Reset

To repeat the tickets, `write erase` and `reload` each router and paste `configs/initial/` again, so none of your
fixes survive. Remember to `no shutdown` P1 Gi0/1 and PE1 Gi0/1 if you stopped in the middle of Task 5 or Task 7.
To return to the working network instead, paste `configs/final/` and verify with `show mpls ldp neighbor`. When you
are done, stop, wipe and delete the CML lab (or delete the GNS3/EVE-NG project).
