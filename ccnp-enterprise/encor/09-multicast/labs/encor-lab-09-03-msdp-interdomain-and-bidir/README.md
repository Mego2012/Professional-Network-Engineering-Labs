# Lab 09-03 — Two PIM Domains: MSDP Source Sharing, SSM Without an RP, and PIM Bidir

**Scope:** Exam — ENCOR 350-401 v1.2 (3.3.d describe multicast protocols: PIM SM, SSM, bidir and MSDP). The exam asks you to *describe*; this lab makes each concept visible.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-09-03-msdp-interdomain-and-bidir` |
| Track / Module | CCNP ENCOR — [09 Multicast](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 105 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.3.d |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Explain why a PIM-SM receiver can only find sources registered with **its own** RP.
- Configure an MSDP peering between two RPs and read Source-Active (SA) messages in the SA cache.
- Show that SSM (232.0.0.0/8 with IGMPv3) needs neither an RP nor MSDP to cross domains.
- Configure a PIM bidir group range, verify the designated forwarder (DF) election and the absence of (S,G) state.
- Use group-range ACLs to give sparse-mode, bidir and SSM groups different treatment on the same routers.

## 2. Scenario

After a merger, company A (domain A: R1, R2) and company B (domain B: R3, R4) keep their own multicast domains and RPs. Requirements:

1. Training videos sourced in domain A on 239.2.0.0/16 must reach receivers in domain B, without merging the domains.
2. A new market-data feed from a known source uses SSM 232.2.2.2.
3. A many-to-many collaboration application (every participant is a source) uses 239.3.0.0/16 across both companies; it must not create per-source state.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Domain A first-hop router; source on Lo100 10.1.100.1 | IOSv 15.9(3)M | 1 |
| R2 | Domain A RP (10.0.0.2), bidir RP for 239.3.0.0/16, MSDP peer | IOSv 15.9(3)M | 1 |
| R3 | Domain B RP (10.0.0.3), MSDP peer | IOSv 15.9(3)M | 1 |
| R4 | Domain B last-hop router (IGMPv3 on Gi0/0); second bidir source on Lo100 10.2.100.1 | IOSv 15.9(3)M | 1 |
| RCV | Receiver host (IOSv with `no ip routing`) | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph A["Domain A — RP 10.0.0.2"]
        R1["R1<br/>Lo100 10.1.100.1 source"] -- "Gi0/1 — Gi0/1<br/>10.255.12.0/30" --- R2["R2 RP-A<br/>bidir RP"]
    end
    subgraph B["Domain B — RP 10.0.0.3"]
        R3["R3 RP-B"] -- "Gi0/2 — Gi0/1<br/>10.255.34.0/30" --- R4["R4 LHR<br/>Lo100 10.2.100.1"]
        R4 -- "Gi0/0 — Gi0/0<br/>10.2.10.0/24" --- RCV["RCV 10.2.10.10"]
    end
    R2 -- "Gi0/2 — Gi0/1<br/>10.255.23.0/30<br/>MSDP Lo0 ↔ Lo0" --- R3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 / Lo100 / Gi0/1 | 10.0.0.1/32, 10.1.100.1/24, 10.255.12.1/30 | |
| R2 | Lo0 / Gi0/1 / Gi0/2 | 10.0.0.2/32, 10.255.12.2/30, 10.255.23.1/30 | RP-A, bidir RP |
| R3 | Lo0 / Gi0/1 / Gi0/2 | 10.0.0.3/32, 10.255.23.2/30, 10.255.34.1/30 | RP-B |
| R4 | Lo0 / Lo100 / Gi0/0 / Gi0/1 | 10.0.0.4/32, 10.2.100.1/24, 10.2.10.1/24, 10.255.34.2/30 | |
| RCV | Gi0/0 | 10.2.10.10/24, gateway 10.2.10.1 | |

Group plan:

| Range | Mode | RP |
|---|---|---|
| 239.0.0.0/8 except 239.3.0.0/16 | PIM-SM | Domain A: 10.0.0.2, domain B: 10.0.0.3 (ACL-RP-SM) |
| 239.3.0.0/16 | PIM bidir | 10.0.0.2 in both domains (ACL-RP-BIDIR) |
| 232.0.0.0/8 | SSM | none (`ip pim ssm default`) |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |
| RCV | [configs/final/RCV.cfg](configs/final/RCV.cfg) |

## 8. Implementation Steps

**Task 1 — Unicast and PIM-SM in each domain**

Configure addressing and OSPF (one area for simplicity — the "domains" are PIM domains). Enable `ip multicast-routing` and `ip pim sparse-mode` on every interface
(including R1 and R4 Lo100). Create the group ACLs on all routers:

```text
ip access-list standard ACL-RP-SM
 deny   239.3.0.0 0.0.255.255
 permit 239.0.0.0 0.255.255.255
ip access-list standard ACL-RP-BIDIR
 permit 239.3.0.0 0.0.255.255
```

Domain A (R1, R2): `ip pim rp-address 10.0.0.2 ACL-RP-SM`. Domain B (R3, R4): `ip pim rp-address 10.0.0.3 ACL-RP-SM`. Verify with `show ip pim rp mapping` and `show ip pim neighbor`.

**Task 2 — Prove the problem**

1. RCV joins 239.2.2.2 (`ip igmp join-group 239.2.2.2` on Gi0/0, IGMPv3 host, R4 Gi0/0 `ip igmp version 3`).
2. On R1 `ping 239.2.2.2 source Loopback100 repeat 5` — no replies.
3. `show ip mroute 239.2.2.2` on R2: an (S,G) entry for 10.1.100.1 exists (R1 registered), but no outgoing interface. On R3: only (*,G) from R4's join, no source.
   Each RP knows half of the story: RP-A knows the source, RP-B knows the receiver.

**Task 3 — MSDP between the RPs**

R2:

```text
ip msdp peer 10.0.0.3 connect-source Loopback0
ip msdp description 10.0.0.3 RP-B domain B
ip msdp originator-id Loopback0
```

R3: the mirror image with peer 10.0.0.2. Then:

1. `show ip msdp peer` — state Up (MSDP runs over TCP 639; the side with the higher address opens the connection).
2. Ping the group from R1 again. `show ip msdp sa-cache` on R3: `(10.1.100.1, 239.2.2.2), RP 10.0.0.2` — the SA message announces an active source learned by RP-A.
3. R3 now joins towards the source: `show ip mroute 239.2.2.2` on R3 shows `(10.1.100.1, 239.2.2.2)` with flag `M` (learned through MSDP) and RPF neighbour 10.255.23.1. RCV replies.
4. Note what MSDP does **not** do: it never carries the multicast data or the receivers' joins — only source announcements between RPs. Data follows the (S,G) tree built by PIM.

**Task 4 — SSM needs no RP and no MSDP**

1. `ip pim ssm default` on all routers (232.0.0.0/8). RCV: `ip igmp join-group 232.2.2.2 source 10.1.100.1` (IGMPv3 INCLUDE report).
2. On R1 `ping 232.2.2.2 source Loopback100 repeat 5` — replies from 10.2.10.10.
3. `show ip mroute 232.2.2.2` on R4 and R3: only `(10.1.100.1, 232.2.2.2)` with flag `s`, no (*,G), no RP. `show ip msdp sa-cache` on R3 has **no** entry for 232.2.2.2.
4. Temporarily shut the MSDP peering (`ip msdp shutdown 10.0.0.2` on R3) and ping 232.2.2.2 and 239.2.2.2 again: SSM keeps working, the ASM group stops after the SA cache entry expires. `no ip msdp shutdown 10.0.0.2`.

**Task 5 — PIM bidir for many-to-many**

1. On all routers: `ip pim bidir-enable` and `ip pim rp-address 10.0.0.2 ACL-RP-BIDIR bidir` (the same bidir RP in both domains — bidir and MSDP do not mix, so the range is enterprise-wide).
2. `show ip pim rp mapping` lists 239.3.0.0/16 with `Bidir`. `show ip pim interface df` on R3 and R4: one DF per link for RP 10.0.0.2 — the router with the best path to the RP; the DF is the only router that forwards traffic upstream to the RP on that link.
3. RCV joins 239.3.3.3. Ping it from R1 (`source Loopback100`) and from R4 (`source Loopback100`): both reach RCV.
4. `show ip mroute 239.3.3.3` on every router: only `(*, 239.3.3.3)` with flag `B` and the bidir RP; **no** (S,G) entries and no registers — state does not grow with the number of sources.
5. Compare with 239.2.2.2: one (S,G) per source and an SPT switchover.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip pim rp mapping` | all | SM RP per domain for 239/8, bidir RP 10.0.0.2 for 239.3/16, SSM range |
| `show ip msdp peer` / `show ip msdp summary` | R2, R3 | MSDP peering Up, SA count |
| `show ip msdp sa-cache` | R3 | (10.1.100.1, 239.2.2.2) learned from RP 10.0.0.2 |
| `show ip mroute 239.2.2.2` | R3, R4 | (S,G) with `M` flag on R3, traffic forwarded to RCV |
| `show ip mroute 232.2.2.2` | R4 | (S,G) with `s` flag, no RP |
| `show ip pim interface df` | R3, R4 | DF per interface for bidir RP 10.0.0.2 |
| `show ip mroute 239.3.3.3` | all | Only (*,G) with `B` flag |
| `ping 239.2.2.2 / 232.2.2.2 / 239.3.3.3 source Loopback100` | R1 (and R4 for bidir) | Replies from 10.2.10.10 |

## 10. Expected Output

Representative output:

```text
R3# show ip msdp peer 10.0.0.2
MSDP Peer 10.0.0.2 (?), AS ?
  Connection status:
    State: Up, Resets: 0, Connection source: Loopback0 (10.0.0.3)
    Uptime(Downtime): 00:06:44, Messages sent/received: 8/9
    Output messages discarded: 0
    Connection and counters cleared 00:06:44 ago
  SA Filtering:
    Input (S,G) filter: none, route-map: none
    Output (S,G) filter: none, route-map: none
  Peer ttl threshold: 0
  SAs learned from this peer: 1
```

```text
R3# show ip msdp sa-cache
MSDP Source-Active Cache - 1 entries
(10.1.100.1, 239.2.2.2), RP 10.0.0.2, AS ?,00:01:12/00:05:47, Peer 10.0.0.2
```

```text
R4# show ip mroute 232.2.2.2
(10.1.100.1, 232.2.2.2), 00:02:03/00:02:56, flags: sTI
  Incoming interface: GigabitEthernet0/1, RPF nbr 10.255.34.1
  Outgoing interface list:
    GigabitEthernet0/0, Forward/Sparse, 00:02:03/00:02:56
```

```text
R4# show ip mroute 239.3.3.3
(*, 239.3.3.3), 00:03:30/00:02:59, RP 10.0.0.2, flags: BC
  Bidir-Upstream: GigabitEthernet0/1, RPF nbr 10.255.34.1
  Outgoing interface list:
    GigabitEthernet0/0, Forward/Sparse, 00:03:30/00:02:59
    GigabitEthernet0/1, Bidir-Upstream/Sparse, 00:03:30/stopped
```

## 11. Troubleshooting Scenarios

**Fault A — MSDP peer stuck in Listen/Connect**

- *Break it:* on R3 remove `connect-source Loopback0` from the peer.
- *Symptoms:* R3 sources the TCP session from 10.255.23.2, which R2 does not recognise as its configured peer 10.0.0.3; `show ip msdp peer` stays down.
- *Fix:* both sides must use the addresses the other side configured (loopback with `connect-source`).

**Fault B — SA arrives but is not accepted (peer-RPF)**

- *Discussion:* with more than one MSDP peer, an SA is accepted only from the peer on the best path to the originating RP (peer-RPF check), usually derived from BGP. With exactly one peer (this lab) the check is skipped. A mesh group (`ip msdp mesh-group`) also relaxes it.

**Fault C — Bidir range not configured everywhere**

- *Break it:* on R4 remove `ip pim rp-address 10.0.0.2 ACL-RP-BIDIR bidir`.
- *Symptoms:* R4 has no RP for 239.3.3.3 at all (ACL-RP-SM denies 239.3.0.0/16), so `show ip mroute 239.3.3.3` shows a (*,G) with a Null incoming interface and nothing is joined upstream; RCV stops receiving the bidir group.
- *Fix:* group-to-RP mapping, including the bidir flag, must be identical on every router.

**Fault D — SSM join without a source**

- *Break it:* on RCV `ip igmp join-group 232.2.2.2` (no source) or IGMPv2 on R4 Gi0/0.
- *Symptoms:* no (S,G) state; IGMPv2 cannot express a source. R4 logs or ignores the report depending on version.
- *Fix:* IGMPv3 with an INCLUDE source list (or SSM mapping on R4 for v2-only hosts).

## 12. Final Solution

Each domain runs PIM-SM with its own RP for 239/8 (minus 239.3/16); RP-A and RP-B share active sources via MSDP over their loopbacks. 232/8 is SSM, so receivers
with IGMPv3 join sources directly. 239.3.0.0/16 is PIM bidir with RP 10.0.0.2 in both domains.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg) · [RCV](configs/final/RCV.cfg).

## 13. Lessons Learned

- In PIM-SM the RP is where sources and receivers meet; separate domains need MSDP so their RPs learn each other's sources.
- MSDP carries only Source-Active announcements between RPs over TCP 639; PIM builds the actual trees.
- SSM removes the RP — and therefore MSDP — from the picture, at the price of receivers knowing the source (IGMPv3).
- Bidir keeps only (*,G) state and forwards via a DF per link towards the RP; it suits many-to-many applications but cannot be shared between domains with MSDP.
- Group-range ACLs let SM, SSM and bidir coexist on the same routers; the mapping must be consistent everywhere.

> **ملاحظة:** الـ MSDP لا ينقل بيانات البث ولا طلبات المستقبلين، بل يعلن فقط عن المصادر النشطة بين نقاط الـ RP، ثم يبني PIM الشجرة الفعلية نحو المصدر.

## 14. Cleanup and Reset

1. `no ip msdp shutdown` if left shut; restore any line removed in Section 11.
2. Remove MSDP (`no ip msdp peer …`, `no ip msdp originator-id`), RP mappings, `no ip pim bidir-enable`, `no ip pim ssm default`, the group ACLs and `no ip multicast-routing`; on RCV remove the `ip igmp join-group` lines.
3. Full reset: `write erase` and `reload` without saving on all nodes.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/09-multicast/labs/encor-lab-09-03-msdp-interdomain-and-bidir --replace`. CML: Stop → Wipe → Delete the lab.
