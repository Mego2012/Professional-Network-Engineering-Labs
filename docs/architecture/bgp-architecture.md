# BGP Architecture for a Multi-Homed Enterprise

BGP connects autonomous systems. An enterprise uses it to be **multi-homed** —
connected to two providers so that Internet access survives a provider failure,
with control over which path traffic takes in each direction.

```mermaid
flowchart TB
    subgraph ISPA["ISP A — AS 64500"]
        IA["ISPA-R1<br/>198.51.100.1"]
    end
    subgraph ISPB["ISP B — AS 64501"]
        IB["ISPB-R1<br/>192.0.2.1"]
    end
    subgraph ENT["Enterprise — AS 65001<br/>advertises 203.0.113.0/24"]
        E1["EDGE-R1<br/>Lo0 10.0.0.11"]
        E2["EDGE-R2<br/>Lo0 10.0.0.12"]
        CORE["Core / OSPF area 0"]
        E1 == "iBGP (loopbacks, next-hop-self)" === E2
        E1 --- CORE
        E2 --- CORE
    end
    IA == "eBGP 198.51.100.0/30" === E1
    IB == "eBGP 192.0.2.0/30" === E2
```

## Traffic engineering cheat-sheet

| Goal | Direction | Tool | Where applied |
|---|---|---|---|
| Prefer ISP A for all outbound traffic | Outbound | `local-preference 200` (higher wins) | Inbound route-map on EDGE-R1 from ISP A |
| Prefer a path on one router only | Outbound | `weight` (Cisco-local) | Neighbor or route-map on that router |
| Make ISP B less attractive for inbound | Inbound | AS-path prepend | Outbound route-map toward ISP B |
| Suggest an entry point to the *same* ISP | Inbound | MED (lower wins) | Outbound route-map toward that ISP |
| Ask the ISP to set preference | Inbound | Communities (provider-defined) | Outbound route-map + `send-community` |
| Never become a transit AS | Both | Prefix-list / AS-path filter `^$` outbound | Outbound to each ISP |

## BGP best-path selection (Cisco order, simplified)

1. Highest **weight**
2. Highest **local preference**
3. Locally originated (network/aggregate/redistribute)
4. Shortest **AS path**
5. Lowest **origin** (IGP < EGP < incomplete)
6. Lowest **MED** (same neighbour AS by default)
7. eBGP over iBGP
8. Lowest IGP metric to the next hop
9. Oldest eBGP path, then lowest router ID, then lowest neighbour address

## Operational guardrails

- Filter inbound (bogons, own prefix, too-specific prefixes) and outbound (only your aggregate).
- Use `maximum-prefix` on every eBGP session.
- Protect sessions with TCP-MD5/TCP-AO (lab placeholder `CHANGE_ME_LAB_ONLY`) and GTSM (`ttl-security hops 1`).
- Advertise the aggregate only when it is in the RIB (`network` + `ip route ... Null0`).

Taught in: [ENCOR 05 — BGP](../../ccnp-enterprise/encor/05-bgp/README.md) ·
[ENARSI 03 — BGP Policy and Path Selection](../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md) ·
[Project 06 — BGP Multi-Homed Enterprise](../../projects/06-bgp-multihomed-enterprise/README.md).
