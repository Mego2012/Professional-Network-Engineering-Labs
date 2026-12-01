# TS-NET-010 — EIGRP neighbors missing on both sides of the core router after a tuning change

| Item | Value |
|---|---|
| Domain | Routing |
| Difficulty | Advanced |
| Devices | R1 (HQ), R2 (core), R3 (Branch 1) — IOSv |
| Related module | [ENCOR 04 — EIGRP](../../../ccnp-enterprise/encor/04-eigrp/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    L0["10.0.10.0/24"] --- R1["R1<br/>EIGRP AS 100"]
    R1 -- "Gi0/0 10.255.0.1 ⇄ Gi0/0 10.255.0.2" --- R2["R2<br/>EIGRP AS 100"]
    R2 -- "Gi0/1 10.255.0.5 ⇄ Gi0/0 10.255.0.6" --- R3["R3<br/>EIGRP AS ???"]
    R3 --- L1["10.1.10.0/24"]
```

> **Change CHG-933:** "R2 — include load in EIGRP metric to prefer the less busy
> path" and "R3 — rebuild after hardware swap". **Ticket #6201:** "HQ and Branch 1
> cannot communicate; HQ also lost the core router's loopback."

## Symptoms

| Works | Does not work |
|---|---|
| All directly connected pings (R1–R2, R2–R3) | `show ip eigrp neighbors` on R2 is empty |
| | R1 logs neighbor up/down messages for 10.255.0.2 every few seconds |
| | R3 logs **nothing** and has no neighbors |

Two different failure signatures on two links is a hint that there are two
different faults.

## Diagnostic Commands

**1. Neighbor tables.**

```text
R1# show ip eigrp neighbors
EIGRP-IPv4 Neighbors for AS(100)
R1#
R2# show ip eigrp neighbors
EIGRP-IPv4 Neighbors for AS(100)
R3# show ip eigrp neighbors
EIGRP-IPv4 Neighbors for AS(1000)
```

R3's output already shows a different AS number.

**2. Logs on R1 and R2.**

```text
R1# show logging | include DUAL
%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.0.2 (GigabitEthernet0/0) is down: K-value mismatch

R2# show logging | include DUAL
%DUAL-5-NBRCHANGE: EIGRP-IPv4 100: Neighbor 10.255.0.1 (GigabitEthernet0/0) is down: K-value mismatch
```

**3. Compare metric weights.**

```text
R1# show ip protocols | include K1|metric weight
  EIGRP metric weight K1=1, K2=0, K3=1, K4=0, K5=0

R2# show ip protocols | include K1|metric weight
  EIGRP metric weight K1=1, K2=0, K3=1, K4=1, K5=0
```

R2 has K4=1 (the change intended to "include load" but set K4, which is a
reliability-related constant; load is K2). Either way, K-values must be identical on
all neighbors.

**4. The silent link: R2–R3.**

```text
R2# show ip eigrp interfaces
EIGRP-IPv4 Interfaces for AS(100)
                        Xmit Queue   PeerQ        Mean   Pacing Time   Multicast    Pending
Interface        Peers  Un/Reliable  Un/Reliable  SRTT   Un/Reliable   Flow Timer   Routes
Gi0/0              0        0/0       0/0           0       0/0            0           0
Gi0/1              0        0/0       0/0           0       0/0            0           0

R3# show running-config | section router eigrp
router eigrp 1000
 eigrp router-id 10.0.0.3
 network 10.0.0.3 0.0.0.0
 network 10.1.10.0 0.0.0.255
 network 10.255.0.4 0.0.0.3
 passive-interface default
 no passive-interface GigabitEthernet0/0
```

Hellos are sent on both sides, but EIGRP processes hellos only for its own AS — a
mismatched AS produces **no log message**. A capture would show hellos from R3 with
AS 1000 arriving at R2 and being ignored.

## Root Cause Analysis

EIGRP neighbors must share: AS number, K-values, subnet, and authentication (if
configured). Hello and hold timers may differ.

| Link | Mismatch | Detection |
|---|---|---|
| R1–R2 | R2 `metric weights 0 1 0 1 1 0` (K4=1) vs default `0 1 0 1 0 0` | Logged: `K-value mismatch` |
| R2–R3 | R3 `router eigrp 1000` vs AS 100 | Not logged — hellos silently ignored |

**Root cause:** two independent configuration errors from CHG-933: non-default
K-values on R2 and the wrong autonomous-system number on R3.

## Correction

R2 ([`fixed/R2.cfg`](fixed/R2.cfg)):

```diff
 router eigrp 100
  eigrp router-id 10.0.0.2
- metric weights 0 1 0 1 1 0
```

R3 ([`fixed/R3.cfg`](fixed/R3.cfg)) — the AS number cannot be edited; remove and
recreate the process:

```diff
-router eigrp 1000
+router eigrp 100
  eigrp router-id 10.0.0.3
  network 10.0.0.3 0.0.0.0
  network 10.1.10.0 0.0.0.255
  network 10.255.0.4 0.0.0.3
  passive-interface default
  no passive-interface GigabitEthernet0/0
```

To prefer one path, tune **delay** on an interface (`delay` in tens of
microseconds) instead of changing K-values network-wide.

## Verification

```text
R2# show ip eigrp neighbors
EIGRP-IPv4 Neighbors for AS(100)
H   Address                 Interface              Hold Uptime   SRTT   RTO  Q  Seq
                                                   (sec)         (ms)       Cnt Num
1   10.255.0.6              Gi0/1                    13 00:00:21    6   100  0  4
0   10.255.0.1              Gi0/0                    12 00:01:02    5   100  0  7

R1# show ip route eigrp | include 10.1.10
D        10.1.10.0/24 [90/3072] via 10.255.0.2, 00:00:20, GigabitEthernet0/0

R1# ping 10.1.10.1 source GigabitEthernet0/1
!!!!!
```

## Lessons Learned

- Treat K-values as a network-wide constant; never change them on a single router.
- An EIGRP neighbor problem with *no* log entry → check AS number (and that hellos
  are actually sent: passive interfaces, ACLs).
- Use named-mode EIGRP (`router eigrp CORP` / `address-family ipv4 autonomous-system
  100`) — the AS is explicit per address family and easier to audit.
- Compare `show ip protocols` across neighbors as a first step.
