# TS-NET-011 — BGP sessions to the ISP and to the internal peer never reach Established

| Item | Value |
|---|---|
| Domain | BGP |
| Difficulty | Advanced |
| Devices | ISP1 (AS 64500), R1 and R2 (AS 65001) — IOSv |
| Related module | [ENCOR 05 — BGP](../../../ccnp-enterprise/encor/05-bgp/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    ISP1["ISP1 AS 64500<br/>Lo0 192.0.2.1<br/>Internet prefix 192.0.2.128/25"]
    R1["R1 AS 65001<br/>Lo0 10.0.0.1"]
    R2["R2 AS 65001<br/>Lo0 10.0.0.2"]
    ISP1 -- "eBGP<br/>Gi0/0 203.0.113.1 ⇄ Gi0/1 203.0.113.2" --- R1
    R1 -- "Gi0/0 10.255.0.1 ⇄ Gi0/0 10.255.0.2<br/>OSPF area 0 + iBGP Lo0 ⇄ Lo0" --- R2
```

Design: ISP1 sends a default route and 192.0.2.128/25 to R1; R1 passes them to R2
over an iBGP session between loopbacks (loopback reachability via OSPF), with
`next-hop-self`.

> **Ticket #6302:** "New Internet edge R1 and internal router R2 went live tonight.
> No Internet from anywhere. The ISP's NOC says *our* router keeps closing the
> session with 'peer in wrong AS'."

## Symptoms

| Works | Does not work |
|---|---|
| `ping 203.0.113.1` from R1 | `show ip bgp summary` on R1: both neighbors `Idle`/`Active` |
| OSPF R1–R2 FULL; R1 and R2 ping each other's loopbacks | No default route on R1/R2; `show ip bgp` is empty |
| | R1 logs BGP NOTIFICATION messages for 203.0.113.1 |

## Diagnostic Commands

**1. Summary on R1.**

```text
R1# show ip bgp summary
BGP router identifier 10.0.0.1, local AS number 65001
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
10.0.0.2        4        65001       0       0        1    0    0 never    Active
203.0.113.1     4        64501       3       4        1    0    0 never    Idle
```

- `Active`: R1 keeps trying to establish TCP/179 and never succeeds.
- `Idle` with messages exchanged: TCP worked, but the OPEN exchange failed and a
  NOTIFICATION closed the session.

**2. eBGP peer — read the NOTIFICATION.**

```text
R1# show logging | include NOTIFICATION
%BGP-3-NOTIFICATION: sent to neighbor 203.0.113.1 passive 2/2 (peer in wrong AS) 2 bytes FBF4
```

- `sent` → R1 is the side that objects.
- `2/2` → OPEN Message Error / Bad Peer AS.
- Data `FBF4` is the AS number the peer announced in its OPEN: 0xFBF4 = **64500**.

```text
R1# show running-config | include neighbor 203.0.113.1 remote-as
 neighbor 203.0.113.1 remote-as 64501
```

R1 expects 64501, ISP1 really is 64500.

**3. iBGP peer — who is connecting from where?**

```text
R1# show ip bgp neighbors 10.0.0.2 | include BGP state|Local host
  BGP state = Active

R2# debug ip bgp
BGP: 10.255.0.1 passive open to 10.255.0.2
BGP: 10.255.0.1 passive, Connection from unconfigured neighbor 10.255.0.1 rejected
R2# undebug all
```

R1's SYN toward 10.0.0.2 leaves Gi0/0 and is sourced from the interface address
**10.255.0.1**. R2 only has a neighbor 10.0.0.1, so it rejects it. R1 does the same
to R2's connection attempts, which arrive sourced from 10.255.0.2.

**4. Confirm configuration on both iBGP routers.**

```text
R1# show running-config | include neighbor 10.0.0.2
 neighbor 10.0.0.2 remote-as 65001
 neighbor 10.0.0.2 description IBGP-R2
 neighbor 10.0.0.2 activate
 neighbor 10.0.0.2 next-hop-self
R2# show running-config | include neighbor 10.0.0.1
 neighbor 10.0.0.1 remote-as 65001
 neighbor 10.0.0.1 description IBGP-R1
 neighbor 10.0.0.1 activate
```

No `update-source Loopback0` on either side.

## Root Cause Analysis

| Session | Fault | Evidence |
|---|---|---|
| R1 ↔ ISP1 (eBGP) | `neighbor 203.0.113.1 remote-as 64501`; ISP1 is AS 64500 | NOTIFICATION sent 2/2 *peer in wrong AS*, data `FBF4` = 64500 |
| R1 ↔ R2 (iBGP) | `update-source Loopback0` missing on R1 and R2 | Debug: connection from unconfigured neighbor 10.255.0.x rejected |

**Root cause:** a mistyped ISP AS number on R1, and a loopback-peered iBGP session
built without `update-source`, so each router sources TCP from its physical
interface address, which the other side does not recognise as a neighbor.

Other causes of `Active`/`Idle` worth ruling out on other tickets: no route to the
peer address, TCP/179 filtered by an ACL, eBGP between loopbacks without
`ebgp-multihop 2` (or `disable-connected-check`), and MD5 password mismatch
(`%TCP-6-BADAUTH`).

## Correction

R1 ([`fixed/R1.cfg`](fixed/R1.cfg)) and R2 ([`fixed/R2.cfg`](fixed/R2.cfg));
broken versions in [`broken/`](broken/):

```diff
 ! R1
 router bgp 65001
- neighbor 203.0.113.1 remote-as 64501
+ neighbor 203.0.113.1 remote-as 64500
  neighbor 10.0.0.2 remote-as 65001
+ neighbor 10.0.0.2 update-source Loopback0
 ! R2
 router bgp 65001
  neighbor 10.0.0.1 remote-as 65001
+ neighbor 10.0.0.1 update-source Loopback0
```

`clear ip bgp 10.0.0.2` speeds up the re-connection.

## Verification

```text
R1# show ip bgp summary | begin Neighbor
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
10.0.0.2        4        65001       6       8        5    0    0 00:01:10        0
203.0.113.1     4        64500       8       6        5    0    0 00:01:32        2

R2# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *>i 0.0.0.0          10.0.0.1                 0    100      0 64500 i
 *>i 192.0.2.128/25   10.0.0.1                 0    100      0 64500 i

R2# ping 192.0.2.129 source Loopback0
!!!!!
```

## Lessons Learned

- Copy peer AS numbers from the provider's turn-up document into a peering
  template; never retype them.
- Loopback-based iBGP needs `update-source` on **both** ends; use a peer-group or
  `template peer-session` so it cannot be forgotten.
- Read NOTIFICATION codes: 2/2 bad peer AS, 2/3 bad BGP identifier, 6/x cease; the
  data bytes often contain the exact value you need.
- In `show ip bgp summary`, a number in State/PfxRcd means Established; any word
  (Idle, Connect, Active, OpenSent, OpenConfirm) means it is not.
