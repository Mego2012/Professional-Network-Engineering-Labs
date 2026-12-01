# TS-NET-006 — Branch 1 unreachable from HQ; after first fix only part of HQ can reach it

| Item | Value |
|---|---|
| Domain | Routing |
| Difficulty | Intermediate |
| Devices | R1 (HQ), R2 (WAN hub), R3 (Branch 1) — IOSv |
| Related module | [CCNA 09 — Static Routing](../../../ccna/09-static-routing/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    LAN0["HQ USERS<br/>10.0.10.0/24"]
    R1["R1<br/>Lo0 10.0.0.1"]
    R2["R2 (hub)<br/>Lo0 10.0.0.2"]
    R3["R3 Branch 1<br/>Lo0 10.1.0.1"]
    LAN1["BR1 USERS<br/>10.1.10.0/24"]
    LAN0 --- |"Gi0/0 .1"| R1
    R1 -- "Gi0/1 10.255.0.1/30 ⇄ Gi0/0 10.255.0.2" --- R2
    R2 -- "Gi0/1 10.255.0.5/30 ⇄ Gi0/1 10.255.0.6" --- R3
    R3 --- |"Gi0/0 .1"| LAN1
```

Routing design: R1 and R3 use a default route to R2; R2 holds one static route per
site LAN.

> **Ticket #6003:** "Since the WAN hub R2 was re-addressed yesterday, nobody at HQ
> can open the Branch 1 file server 10.1.10.50."

## Symptoms

| Works | Does not work |
|---|---|
| R1 ↔ R2 and R2 ↔ R3 pings on the /30 links | HQ → Branch 1 LAN (any host) |
| HQ users reach HQ servers and the Internet | After the first fix: HQ hosts .128–.254 still fail; .1–.127 work |

The second symptom is a classic sign of a mask error: the failure splits the
subnet exactly at a power-of-two boundary.

## Diagnostic Commands

Follow the packet hop by hop and check the **return path** too.

**1. Trace from an HQ host (10.0.10.40).**

```text
C:\> tracert -d 10.1.10.50
  1    <1 ms    <1 ms    <1 ms  10.0.10.1
  2     1 ms     1 ms     1 ms  10.255.0.2
  3  10.255.0.2  reports: Destination net unreachable.
```

R2 sends ICMP *net unreachable* → it has no usable route to 10.1.10.0/24.

**2. Inspect R2's table and configuration.**

```text
R2# show ip route 10.1.10.0
% Subnet not in table

R2# show running-config | include ip route
ip route 10.0.10.0 255.255.255.128 10.255.0.1 name HQ-USERS
ip route 10.1.10.0 255.255.255.0 10.255.0.10 name BR1-USERS

R2# show ip route 10.255.0.10
% Subnet not in table
R2# show ip cef 10.255.0.10
0.0.0.0/0
  no route
```

A static route is installed only if its next hop is recursively resolvable.
10.255.0.10 is not in any connected subnet (the R3 link is 10.255.0.4/30) → the
route is silently not installed.

**3. After correcting the next hop, test from both halves of the HQ subnet.**

```text
R1# ping 10.1.10.50 source 10.0.10.1
!!!!!
C:\(10.0.10.40)> ping 10.1.10.50     -> Reply from 10.1.10.50
C:\(10.0.10.200)> ping 10.1.10.50    -> Request timed out.

R3# traceroute 10.0.10.200 source GigabitEthernet0/0 numeric
  1 10.255.0.5 1 msec 1 msec 1 msec
  2 10.255.0.5 !N  *  !N
```

Forward path is fine; the **reply** dies at R2.

**4. Look at the return route.**

```text
R2# show ip route 10.0.10.200
% Subnet not in table
R2# show ip route 10.0.10.40
Routing entry for 10.0.10.0/25
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.255.0.1
```

## Root Cause Analysis

| Route on R2 | Problem | Effect |
|---|---|---|
| `10.1.10.0/24 via 10.255.0.10` | Next hop typo (should be 10.255.0.6) | Route not installed; all traffic to Branch 1 dropped at R2 |
| `10.0.10.0 255.255.255.128 via 10.255.0.1` | Mask typo (should be /24) | Only 10.0.10.0–127 covered; replies to .128–.255 dropped at R2 |

**Root cause:** two typing errors during R2's re-addressing: an unresolvable
next hop for the Branch 1 route and a /25 instead of /24 mask on the HQ return route.
R2 has no default route, so anything not matched is dropped with ICMP unreachable.

## Correction

On R2 (see [`fixed/R2.cfg`](fixed/R2.cfg); broken in [`broken/R2.cfg`](broken/R2.cfg)):

```diff
-ip route 10.0.10.0 255.255.255.128 10.255.0.1 name HQ-USERS
-ip route 10.1.10.0 255.255.255.0 10.255.0.10 name BR1-USERS
+ip route 10.0.10.0 255.255.255.0 10.255.0.1 name HQ-USERS
+ip route 10.1.10.0 255.255.255.0 10.255.0.6 name BR1-USERS
```

Remember to `no` the wrong lines — a new route with a different mask or next hop
is added alongside the old one, not instead of it.

## Verification

```text
R2# show ip route static | begin Gateway
      10.0.0.0/8 is variably subnetted, 6 subnets, 3 masks
S        10.0.10.0/24 [1/0] via 10.255.0.1
S        10.1.10.0/24 [1/0] via 10.255.0.6

R3# ping 10.0.10.200 source GigabitEthernet0/0
!!!!!
R1# traceroute 10.1.10.50 source GigabitEthernet0/0 numeric
  1 10.255.0.2 1 msec
  2 10.255.0.6 2 msec
  3 10.1.10.50 2 msec
```

## Lessons Learned

- Static routes fail **silently**: always run `show ip route <prefix>` after adding
  one, and test from hosts at both ends of the subnet range.
- Prefer the next-hop *and* exit interface form only on multi-access links; on
  point-to-point links consider `ip route ... GigabitEthernet0/1 10.255.0.6`, which
  also documents intent.
- Use named static routes (`name`) and keep an IPAM source of truth so masks are
  copied, not typed.
- At more than a handful of sites, a dynamic protocol (OSPF/EIGRP) removes this
  class of error.
