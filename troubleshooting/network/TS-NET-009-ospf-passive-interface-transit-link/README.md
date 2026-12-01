# TS-NET-009 — Branch LAN missing from the routing table after OSPF hardening change

| Item | Value |
|---|---|
| Domain | Routing |
| Difficulty | Intermediate |
| Devices | R1 (HQ), R2 (core), R3 (Branch 1) — IOSv |
| Related module | [CCNA 10 — OSPF](../../../ccna/10-ospf/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    L0["HQ USERS 10.0.10.0/24"] --- R1["R1<br/>10.0.0.1"]
    R1 -- "Gi0/0 10.255.0.1 ⇄ Gi0/0 10.255.0.2<br/>10.255.0.0/30" --- R2["R2<br/>10.0.0.2"]
    R2 --- S["CORE SERVICES 10.0.100.0/24<br/>Gi0/2"]
    R2 -- "Gi0/1 10.255.0.5 ⇄ Gi0/0 10.255.0.6<br/>10.255.0.4/30" --- R3["R3<br/>10.0.0.3"]
    R3 --- L1["BR1 USERS 10.1.10.0/24"]
```

All interfaces are in OSPF area 0.

> **Change CHG-902:** "Security hardening — stop sending OSPF hellos toward LAN
> segments on R2 (`passive-interface default`)." **Ticket #6150 (an hour later):**
> "Branch 1 cannot reach the core services subnet or HQ."

## Symptoms

| Works | Does not work |
|---|---|
| HQ ↔ core services (R1–R2 adjacency FULL) | HQ/core → 10.1.10.0/24 and R3's loopback |
| R2 can ping R3 on 10.255.0.6 | R3 has no OSPF routes at all |
| `10.255.0.4/30` still appears in R1's table as an OSPF route | R2 shows no neighbor on Gi0/1 |

The last "works" item is misleading: the transit subnet is still advertised (as a
stub link in R2's router LSA) even though no adjacency forms over it.

## Diagnostic Commands

**1. Neighbor table on R2.**

```text
R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1          1   FULL/DR         00:00:35    10.255.0.1      GigabitEthernet0/0
```

Only R1. R3 is missing.

**2. Which interfaces are passive?**

```text
R2# show ip protocols | section ospf
Routing Protocol is "ospf 1"
  Router ID 10.0.0.2
  Routing for Networks:
    10.0.0.2 0.0.0.0 area 0
    10.0.100.0 0.0.0.255 area 0
    10.255.0.0 0.0.0.3 area 0
    10.255.0.4 0.0.0.3 area 0
  Passive Interface(s):
    GigabitEthernet0/1
    GigabitEthernet0/2
    Loopback0
```

**3. Interface view.**

```text
R2# show ip ospf interface GigabitEthernet0/1
GigabitEthernet0/1 is up, line protocol is up
  Internet Address 10.255.0.5/30, Area 0, Attached via Network Statement
  Process ID 1, Router ID 10.0.0.2, Network Type BROADCAST, Cost: 1
  Transmit Delay is 1 sec, State DR, Priority 1
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
    No Hellos (Passive interface)
  Neighbor Count is 0, Adjacent neighbor count is 0
```

**4. R3's perspective.**

```text
R3# show ip ospf interface GigabitEthernet0/0 | include Neighbor|Hello
    Hello due in 00:00:04
  Neighbor Count is 0, Adjacent neighbor count is 0
R3# show ip route ospf
R3#
```

R3 sends hellos but R2 never answers.

## Root Cause Analysis

`passive-interface default` makes every interface passive: the subnet is still
advertised, but no hellos are sent or processed, so no adjacency can form. Each
transit interface must be re-enabled with `no passive-interface`. The change only
excluded Gi0/0 (toward R1).

**Root cause:** R2 lacks `no passive-interface GigabitEthernet0/1`, making the
R2–R3 transit link passive. R3's LSAs never reach the rest of the area.

## Correction

On R2 (see [`fixed/R2.cfg`](fixed/R2.cfg); broken in [`broken/R2.cfg`](broken/R2.cfg)):

```diff
 router ospf 1
  passive-interface default
  no passive-interface GigabitEthernet0/0
+ no passive-interface GigabitEthernet0/1
```

## Verification

```text
R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1          1   FULL/DR         00:00:33    10.255.0.1      GigabitEthernet0/0
10.0.0.3          1   FULL/BDR        00:00:38    10.255.0.6      GigabitEthernet0/1

R1# show ip route ospf | include 10.1.10|10.0.0.3
O        10.0.0.3/32 [110/3] via 10.255.0.2, 00:00:20, GigabitEthernet0/0
O        10.1.10.0/24 [110/3] via 10.255.0.2, 00:00:20, GigabitEthernet0/0

R3# ping 10.0.100.1 source GigabitEthernet0/1
!!!!!
```

Also confirm the intent of the change still holds: `show ip protocols` lists
Gi0/2 (server LAN) and Loopback0 as passive.

## Lessons Learned

- When enabling `passive-interface default`, list every transit interface in the
  change plan and verify neighbor counts before and after (`show ip ospf neighbor
  | count FULL`).
- A subnet visible in the routing table does not prove an adjacency exists over it.
- Pair the hardening with OSPF authentication on transit links (key values in
  configs are always `CHANGE_ME_LAB_ONLY` in this academy).
