# TS-NET-012 — Public server block not reachable from the Internet although BGP is Established

| Item | Value |
|---|---|
| Domain | BGP |
| Difficulty | Intermediate |
| Devices | R1 (AS 65001), ISP1 (AS 64500) — IOSv |
| Related module | [ENCOR 05 — BGP](../../../ccnp-enterprise/encor/05-bgp/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    DMZ["DMZ servers<br/>198.51.100.0/26<br/>(GW 198.51.100.1)"]
    R1["R1 AS 65001<br/>advertises 198.51.100.0/24"]
    ISP1["ISP1 AS 64500<br/>accepts only 198.51.100.0/24<br/>from this customer"]
    DMZ --- |Gi0/0| R1
    R1 -- "eBGP Gi0/1 203.0.113.2 ⇄ Gi0/0 203.0.113.1" --- ISP1
```

The company owns the provider-independent block **198.51.100.0/24**; today only the
first /26 is used for the DMZ. ISP1 filters customer announcements with prefix-list
`CUST-65001-IN` (exactly the /24).

> **Ticket #6330:** "The new public web server 198.51.100.10 is not reachable from
> the Internet. BGP to the ISP is up, so the network team says it is a firewall
> issue."

## Symptoms

| Works | Does not work |
|---|---|
| eBGP session R1–ISP1 Established; R1 receives a default route | ISP1 has no route to 198.51.100.0/24 |
| DMZ servers reach the Internet? No — replies cannot return either | External clients cannot reach 198.51.100.10 |
| R1 pings DMZ servers | `show ip bgp neighbors 203.0.113.1 advertised-routes` is empty |

## Diagnostic Commands

**1. Session state and prefix counts.**

```text
R1# show ip bgp summary | begin Neighbor
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
203.0.113.1     4        64500      45      41        3    0    0 00:35:12        1

ISP1# show ip bgp summary | begin Neighbor
203.0.113.2     4        65001      41      45        5    0    0 00:35:10        0
```

ISP1 receives **0** prefixes from R1.

**2. What does R1 advertise?**

```text
R1# show ip bgp neighbors 203.0.113.1 advertised-routes
Total number of prefixes 0
```

**3. Is the prefix in R1's BGP table at all?**

```text
R1# show ip bgp 198.51.100.0/24
% Network not in table

R1# show running-config | section address-family ipv4
 address-family ipv4
  network 198.51.100.0 mask 255.255.255.0
  neighbor 203.0.113.1 activate
  neighbor 203.0.113.1 route-map RM-ISP1-OUT out
```

The `network` statement exists, yet the prefix is not in the BGP table.

**4. Check the RIB for an exact match.**

```text
R1# show ip route 198.51.100.0 255.255.255.0 longer-prefixes
      198.51.100.0/24 is variably subnetted, 2 subnets, 2 masks
C        198.51.100.0/26 is directly connected, GigabitEthernet0/0
L        198.51.100.1/32 is directly connected, GigabitEthernet0/0

R1# show ip route 198.51.100.0 255.255.255.0
% Subnet not in table
```

Only the /26 exists. There is no /24 entry.

## Root Cause Analysis

The BGP `network` command does not create routes; it **originates a prefix only
if an exact match (prefix and mask) exists in the routing table**. R1 has
198.51.100.0/26 (connected) but no 198.51.100.0/24, so nothing is originated.
Advertising the /26 would not help either: ISP1 accepts only the /24, and many
providers filter anything longer than /24.

**Root cause:** the anchor route `ip route 198.51.100.0 255.255.255.0 Null0` that
the design specifies for the aggregate was never configured on R1.

## Correction

On R1 (see [`fixed/R1.cfg`](fixed/R1.cfg); broken in [`broken/R1.cfg`](broken/R1.cfg)):

```diff
+ip route 198.51.100.0 255.255.255.0 Null0 254 name BGP-ANCHOR-AGGREGATE
```

The Null0 route is a discard route: more specific routes (/26 connected) still win
for real traffic; packets to unused parts of the /24 are dropped locally instead of
looping toward the default route. Distance 254 makes it a floating route that never
displaces a real /24 learned elsewhere.

An alternative is `aggregate-address 198.51.100.0 255.255.255.0 summary-only`,
which requires at least one component in the BGP table (e.g. `network
198.51.100.0 mask 255.255.255.192`).

## Verification

```text
R1# show ip bgp 198.51.100.0/24
BGP routing table entry for 198.51.100.0/24, version 4
Paths: (1 available, best #1, table default)
  Advertised to update-groups:
     1
  Local
    0.0.0.0 from 0.0.0.0 (10.0.0.1)
      Origin IGP, metric 0, localpref 100, weight 32768, valid, sourced, local, best

R1# show ip bgp neighbors 203.0.113.1 advertised-routes | include 198
 *>   198.51.100.0/24  0.0.0.0                  0         32768 i

ISP1# show ip route 198.51.100.0
Routing entry for 198.51.100.0/24
  Known via "bgp 64500", distance 20, metric 0
  * 203.0.113.2, from 203.0.113.2

ISP1# ping 198.51.100.10 source Loopback0
!!!!!
```

## Lessons Learned

- "BGP is up" ≠ "prefixes are exchanged": always check PfxRcd and
  `advertised-routes`.
- Every BGP `network` statement needs an exact RIB match; pair aggregates with a
  Null0 anchor route in the standard edge template.
- Coordinate the exact prefix list with the provider and keep an outbound
  prefix-list so you never leak internal routes.
- Monitor your own prefix from the outside (looking glass / RPKI validators) after
  every change.
