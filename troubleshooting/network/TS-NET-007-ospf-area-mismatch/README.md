# TS-NET-007 — New branch router never forms an OSPF adjacency with HQ

| Item | Value |
|---|---|
| Domain | Routing |
| Difficulty | Intermediate |
| Devices | R1 (HQ ABR/backbone), R2 (Branch 1) — IOSv |
| Related module | [CCNA 10 — OSPF](../../../ccna/10-ospf/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    L0["HQ USERS 10.0.10.0/24<br/>area 0"]
    R1["R1<br/>RID 10.0.0.1"]
    R2["R2<br/>RID 10.0.0.2"]
    L1["BR1 USERS 10.1.10.0/24<br/>area 1"]
    L0 --- R1
    R1 -- "Gi0/0 10.255.0.1/30 ⇄ Gi0/0 10.255.0.2/30<br/>must be area 0" --- R2
    R2 --- L1
```

Design: the WAN link and both loopbacks of R1 belong to **area 0**; the branch LAN
and R2's loopback belong to area 1, making R2 an ABR.

> **Ticket #6120:** "Branch 1 router was installed today. The WAN circuit is up and
> pings, but the branch is not in the routing table at HQ."

## Symptoms

| Works | Does not work |
|---|---|
| `ping 10.255.0.2` from R1 (Layer 1–3 on the link) | `show ip ospf neighbor` empty on R1 and R2 |
| OSPF is enabled on both routers' interfaces | No `O`/`O IA` routes for 10.1.10.0/24 on R1 |
| | R1 logs `%OSPF-4-ERRRCV` every 10 s |

## Diagnostic Commands

**1. Neighbor table and log.**

```text
R1# show ip ospf neighbor
R1#
R1# show logging | include OSPF
%OSPF-4-ERRRCV: Received invalid packet: mismatched area ID from backbone area must be virtual-link but not found from 10.255.0.2, GigabitEthernet0/0
```

The message reads oddly: R1 is in area 0 and receives a hello that claims a
non-zero area — IOS assumes the only legitimate way that can happen is a virtual
link, and none exists.

**2. Compare the OSPF interface parameters on both ends.**

```text
R1# show ip ospf interface GigabitEthernet0/0 | include Area|Timer|Network Type
  Internet Address 10.255.0.1/30, Area 0, Attached via Network Statement
  Process ID 1, Router ID 10.0.0.1, Network Type BROADCAST, Cost: 1
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5

R2# show ip ospf interface GigabitEthernet0/0 | include Area|Timer|Network Type
  Internet Address 10.255.0.2/30, Area 1, Attached via Network Statement
  Process ID 1, Router ID 10.0.0.2, Network Type BROADCAST, Cost: 1
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
```

Same subnet, timers and network type — only the **area** differs.

**3. Optional: adjacency debug on R2.**

```text
R2# debug ip ospf adj
OSPF-1 ADJ   Gi0/0: Rcv pkt from 10.255.0.1, area 0.0.0.1, mismatched area 0.0.0.0 in the header
R2# undebug all
```

**4. Find the statement responsible.**

```text
R2# show running-config | section router ospf
router ospf 1
 router-id 10.0.0.2
 passive-interface default
 no passive-interface GigabitEthernet0/0
 network 10.0.0.2 0.0.0.0 area 1
 network 10.1.10.0 0.0.0.255 area 1
 network 10.255.0.0 0.0.0.3 area 1
```

## Root Cause Analysis

The area ID is carried in every OSPF packet header and must match on both ends of a
link (along with subnet/mask, hello/dead timers, authentication and stub flags).
R2 attached its WAN interface to area 1, so its hellos are discarded by R1 (and vice
versa). Even if they matched, area 1 would not be connected to area 0 and R2 could
not act as an ABR.

**Root cause:** R2 `network 10.255.0.0 0.0.0.3 area 1` — the transit link must be
in area 0.

## Correction

On R2 (see [`fixed/R2.cfg`](fixed/R2.cfg); broken in [`broken/R2.cfg`](broken/R2.cfg)):

```diff
 router ospf 1
- network 10.255.0.0 0.0.0.3 area 1
+ network 10.255.0.0 0.0.0.3 area 0
```

```text
R2(config)# router ospf 1
R2(config-router)# no network 10.255.0.0 0.0.0.3 area 1
R2(config-router)# network 10.255.0.0 0.0.0.3 area 0
```

## Verification

```text
R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1          1   FULL/BDR        00:00:36    10.255.0.1      GigabitEthernet0/0

R2# show ip ospf | include area|ABR
 It is an area border router
 Number of areas in this router is 2. 2 normal 0 stub 0 nssa

R1# show ip route ospf | include O IA
O IA     10.0.0.2/32 [110/2] via 10.255.0.2, 00:00:41, GigabitEthernet0/0
O IA     10.1.10.0/24 [110/2] via 10.255.0.2, 00:00:41, GigabitEthernet0/0
```

Ping a Branch 1 host from HQ to confirm end-to-end reachability.

## Lessons Learned

- Prefer interface-level `ip ospf 1 area 0` on transit links: the area is visible
  in `show run interface`, reducing ambiguous wildcard statements.
- Keep an area plan (which interfaces are in which area) in the design document and
  check it with `show ip ospf interface brief` during acceptance tests.
- Read `%OSPF-4-ERRRCV` messages literally — they usually name the mismatched
  parameter.
- Point-to-point Ethernet links can also use `ip ospf network point-to-point`
  to skip the DR/BDR election.
