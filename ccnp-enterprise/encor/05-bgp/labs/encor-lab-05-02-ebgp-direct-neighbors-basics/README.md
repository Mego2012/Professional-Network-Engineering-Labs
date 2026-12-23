# Lab 05-02 — eBGP Between Directly Connected Neighbors: Sessions, Advertisements and Reading the BGP Table

**Scope:** Exam — ENCOR 350-401 v1.2 (3.2.c configure and verify eBGP between directly connected neighbors).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-05-02-ebgp-direct-neighbors-basics` |
| Track / Module | CCNP ENCOR — [05 BGP](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.c; ENARSI 300-410 v1.1 — 1.11.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure eBGP sessions to directly connected neighbours and follow them through Idle → Connect/Active → OpenSent → OpenConfirm → Established.
- Explain what `show ip bgp summary` and `show ip bgp neighbors` report (state/PfxRcd, timers, TTL, messages).
- Advertise a prefix with `network … mask …` and explain why it needs an exact RIB match (Null0 anchor route).
- Stop the enterprise from becoming a transit AS with an outbound prefix-list.
- Read the BGP table: status codes (`*`, `>`), next hop, metric, LocPrf, weight, AS path and origin code, and identify the best path to a prefix learned twice.

## 2. Scenario

The company owns 203.0.113.0/24 (only the first half is in use today) and AS 65001. It has just signed with two providers. The providers
require that the company announces only its own /24, and the security team wants to be sure that the company never carries traffic between
the two providers. A content network (ISP3) that both providers connect to hosts the company's SaaS applications on 192.0.2.0/24.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Enterprise edge, AS 65001 | IOSv 15.9(3)M | 1 |
| ISP1 | Provider, AS 64500 (RFC 5398 documentation ASN) | IOSv 15.9(3)M | 1 |
| ISP2 | Provider, AS 64501 | IOSv 15.9(3)M | 1 |
| ISP3 | Content network, AS 64502 | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1 AS 65001<br/>203.0.113.0/24"] -- "Gi0/0 — Gi0/0<br/>198.51.100.0/30" --- ISP1["ISP1 AS 64500<br/>100.64.1.0/24"]
    R1 -- "Gi0/1 — Gi0/0<br/>198.51.100.4/30" --- ISP2["ISP2 AS 64501<br/>100.64.2.0/24"]
    ISP1 -- "Gi0/1 — Gi0/0<br/>198.51.100.8/30" --- ISP3["ISP3 AS 64502<br/>192.0.2.0/24"]
    ISP2 -- "Gi0/1 — Gi0/1<br/>198.51.100.12/30" --- ISP3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 | 198.51.100.2/30, 198.51.100.6/30 | To ISP1 / ISP2 |
| R1 | Lo0 / Lo1 | 10.0.0.1/32, 203.0.113.1/25 | Router ID / public server segment |
| ISP1 | Gi0/0 / Gi0/1 | 198.51.100.1/30, 198.51.100.9/30 | |
| ISP1 | Lo0 / Lo1 | 10.255.255.1/32, 100.64.1.1/24 | |
| ISP2 | Gi0/0 / Gi0/1 | 198.51.100.5/30, 198.51.100.13/30 | |
| ISP2 | Lo0 / Lo1 | 10.255.255.2/32, 100.64.2.1/24 | |
| ISP3 | Gi0/0 / Gi0/1 | 198.51.100.10/30, 198.51.100.14/30 | |
| ISP3 | Lo0 / Lo1 | 10.255.255.3/32, 192.0.2.1/24 | |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP1 | [configs/final/ISP1.cfg](configs/final/ISP1.cfg) |
| ISP2 | [configs/final/ISP2.cfg](configs/final/ISP2.cfg) |
| ISP3 | [configs/final/ISP3.cfg](configs/final/ISP3.cfg) |

## 8. Implementation Steps

**Task 1 — Addressing**

Configure the addressing table and test every directly connected neighbour with ping. No IGP is needed: eBGP peers are directly connected and their
next hops are on connected subnets.

**Task 2 — Bring up the provider and content sessions (ISP1, ISP2, ISP3)**

Configure the ISP routers from the final configs. Example for ISP3:

```text
router bgp 64502
 bgp router-id 10.255.255.3
 bgp log-neighbor-changes
 neighbor 198.51.100.9 remote-as 64500
 neighbor 198.51.100.13 remote-as 64501
 address-family ipv4
  network 192.0.2.0 mask 255.255.255.0
  neighbor 198.51.100.9 activate
  neighbor 198.51.100.13 activate
```

**Task 3 — Watch the session states (R1)**

On R1 run `debug ip bgp` (lab only) and configure:

```text
router bgp 65001
 bgp router-id 10.0.0.1
 bgp log-neighbor-changes
 neighbor 198.51.100.1 remote-as 64500
 neighbor 198.51.100.5 remote-as 64501
```

Run `show ip bgp summary` repeatedly. Before the ISP side is configured the `State/PfxRcd` column shows `Idle` or `Active` (TCP 179 not answered);
once both sides agree on AS numbers it moves through `OpenSent`/`OpenConfirm` to a number — the count of prefixes received, which means **Established**.
Then `undebug all`. Look at `show ip bgp neighbors 198.51.100.1 | include BGP state|hold time|keepalive|TTL|Connections` and record: hold time 180,
keepalive 60, external link, TTL 1 (eBGP default for directly connected peers).

**Task 4 — Advertise the company prefix (R1)**

```text
router bgp 65001
 address-family ipv4
  network 203.0.113.0 mask 255.255.255.0
```

`show ip bgp` on R1 shows nothing for 203.0.113.0/24: the RIB has only 203.0.113.0/25 (Lo1). The `network` command needs an **exact** match in the routing table.
Add the anchor route and check again:

```text
ip route 203.0.113.0 255.255.255.0 Null0 name BGP-ANCHOR
```

The prefix now appears with next hop `0.0.0.0`, weight 32768 and origin `i`. The Null0 route never attracts traffic for 203.0.113.0/25 because the connected /25 is a longer match.

**Task 5 — Do not become a transit AS (R1)**

First look at what R1 sends: `show ip bgp neighbors 198.51.100.1 advertised-routes` — R1 re-advertises ISP2's and ISP3's prefixes to ISP1, so ISP1 could route
traffic for ISP2 through the company. Fix:

```text
ip prefix-list PL-OWN-PREFIX seq 5 permit 203.0.113.0/24
router bgp 65001
 address-family ipv4
  neighbor 198.51.100.1 prefix-list PL-OWN-PREFIX out
  neighbor 198.51.100.5 prefix-list PL-OWN-PREFIX out
```

Apply the change with `clear ip bgp * soft out` and re-check the advertised routes: only 203.0.113.0/24.

**Task 6 — Read the BGP table and find the best path**

On R1 `show ip bgp` and `show ip bgp 192.0.2.0`. Fill in for each of the two paths: next hop, AS path, origin, best (`>`) or not, and the reason in the
"best" line of the detailed output. Both AS paths have length 2, origin IGP and no MED from the same AS, so IOS falls back to the **oldest eBGP path**, and if
the sessions came up at the same moment, the **lowest router ID** (ISP1, 10.255.255.1). Then on ISP3 `show ip bgp 203.0.113.0` and explain its choice the same way.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip bgp summary` | R1 | Two neighbours, `State/PfxRcd` numeric (Established) |
| `show ip bgp neighbors 198.51.100.1` | R1 | BGP state Established, external link, hold 180/keepalive 60, TTL 1 |
| `show ip route 203.0.113.0 255.255.255.0` | R1 | Static Null0 anchor present |
| `show ip bgp neighbors 198.51.100.1 advertised-routes` | R1 | Only 203.0.113.0/24 (no transit) |
| `show ip bgp 192.0.2.0` | R1 | Two paths, one marked `best`, with AS paths 64500 64502 and 64501 64502 |
| `show ip bgp` | ISP3 | 203.0.113.0/24 learned from both providers, path `64500 65001` / `64501 65001` |
| `ping 192.0.2.1 source Loopback1` | R1 | End-to-end reachability from the advertised range |

## 10. Expected Output

Representative output:

```text
R1# show ip bgp summary
BGP router identifier 10.0.0.1, local AS number 65001
BGP table version is 6, main routing table version 6
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
198.51.100.1    4        64500      14      12        6    0    0 00:08:41        4
198.51.100.5    4        64501      13      12        6    0    0 00:08:39        4
```

```text
R1# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *   100.64.1.0/24    198.51.100.5                           0 64501 64502 64500 i
 *>                   198.51.100.1             0             0 64500 i
 *>  100.64.2.0/24    198.51.100.5             0             0 64501 i
 *                    198.51.100.1                           0 64500 64502 64501 i
 *   192.0.2.0        198.51.100.5                           0 64501 64502 i
 *>                   198.51.100.1                           0 64500 64502 i
 *>  203.0.113.0      0.0.0.0                  0         32768 i
```

```text
R1# show ip bgp 192.0.2.0
BGP routing table entry for 192.0.2.0/24, version 4
Paths: (2 available, best #2, table default)
  Advertised to update-groups:
     1
  Refresh Epoch 1
  64501 64502
    198.51.100.5 from 198.51.100.5 (10.255.255.2)
      Origin IGP, localpref 100, valid, external
  Refresh Epoch 1
  64500 64502
    198.51.100.1 from 198.51.100.1 (10.255.255.1)
      Origin IGP, localpref 100, valid, external, best
```

## 11. Troubleshooting Scenarios

**Fault A — Wrong remote AS**

- *Break it:* on R1 `neighbor 198.51.100.5 remote-as 64510`.
- *Symptoms:* the ISP2 session cycles Idle/Active; logs show `%BGP-3-NOTIFICATION: sent to neighbor 198.51.100.5 passive 2/2 (peer in wrong AS)`.
- *Diagnose:* `show ip bgp neighbors 198.51.100.5 | include Last reset` and the notification code 2/2 (OPEN message error, bad peer AS).
- *Fix:* `neighbor 198.51.100.5 remote-as 64501`.

**Fault B — Network statement mask mismatch**

- *Break it:* remove the Null0 anchor route.
- *Symptoms:* ISP3 loses 203.0.113.0/24; R1's own `show ip bgp` no longer lists it.
- *Diagnose:* `show ip route 203.0.113.0 255.255.255.0` → not in table; only the /25 exists.
- *Fix:* restore `ip route 203.0.113.0 255.255.255.0 Null0` (or advertise the exact /25 if that is the intent).

**Fault C — TCP 179 filtered**

- *Break it:* on ISP1 `ip access-list extended ACL-EDGE` with `deny tcp any any eq bgp` and `permit ip any any`, applied inbound on Gi0/0.
- *Symptoms:* R1–ISP1 stays Active; ping works.
- *Diagnose:* `show ip bgp neighbors 198.51.100.1 | include Connections` (attempts but no establishment); `show access-lists ACL-EDGE` hits.
- *Fix:* permit TCP 179 from the peer (both source and destination port 179, because either side can open the session).

**Fault D — Transit leak**

- *Break it:* remove the outbound prefix-lists and `clear ip bgp * soft out`.
- *Symptoms:* ISP1 learns 100.64.2.0/24 with AS path `65001 64501`; ISP1 may prefer it if its own path is worse.
- *Fix:* restore `prefix-list PL-OWN-PREFIX out` on both neighbours.

## 12. Final Solution

R1 (AS 65001) peers with ISP1 and ISP2 over directly connected links, announces 203.0.113.0/24 (anchored by a Null0 static route) and filters everything else
outbound. ISP3 learns the enterprise prefix through both providers; R1 learns 192.0.2.0/24 through both and selects one by the tie-breakers.
Configs: [R1](configs/final/R1.cfg) · [ISP1](configs/final/ISP1.cfg) · [ISP2](configs/final/ISP2.cfg) · [ISP3](configs/final/ISP3.cfg).

## 13. Lessons Learned

- eBGP neighbours must be configured on both sides with the right AS; a numeric `State/PfxRcd` means Established.
- Directly connected eBGP uses TTL 1 by default; non-adjacent peers need `ebgp-multihop` or `ttl-security`.
- `network` in BGP advertises a prefix only if the exact prefix/mask is in the RIB — a Null0 static route is the usual anchor for aggregates.
- Every multihomed enterprise must filter outbound to avoid becoming a transit AS.
- When the attributes tie, IOS prefers the oldest eBGP path, then the lowest router ID — so "best" can change after a session reset.

> **ملاحظة:** أمر `network` في BGP لا يفعّل البروتوكول على الواجهات كما في OSPF، بل يعلن البادئة فقط إذا وُجدت بنفس القناع تماماً في جدول التوجيه.

## 14. Cleanup and Reset

1. Remove troubleshooting changes (ACL-EDGE on ISP1, wrong remote AS) and restore the prefix-lists; `clear ip bgp * soft`.
2. Remove BGP: `no router bgp 65001` on R1 and `no router bgp 64500|64501|64502` on the ISPs; on R1 also `no ip route 203.0.113.0 255.255.255.0 Null0` and `no ip prefix-list PL-OWN-PREFIX`.
3. Full reset: `write erase` and `reload` without saving on all four routers.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-02-ebgp-direct-neighbors-basics --replace`. CML: Stop → Wipe → Delete the lab.
