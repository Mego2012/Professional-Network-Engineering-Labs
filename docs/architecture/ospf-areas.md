# OSPF Multi-Area Design

OSPF scales by splitting the network into **areas**. Every non-backbone area must
attach to **area 0** through an Area Border Router (ABR). Routers that inject
external routes are Autonomous System Boundary Routers (ASBRs).

```mermaid
flowchart LR
    subgraph A0["Area 0 — backbone"]
        CORE1["CORE1<br/>RID 10.0.0.1"] --- CORE2["CORE2<br/>RID 10.0.0.2"]
    end
    subgraph A1["Area 1 — HQ campus (normal)"]
        ABR1["DSW1 (ABR)<br/>summarizes 10.0.0.0/16"] --- L1["LANs 10.0.x.0/24"]
    end
    subgraph A10["Area 10 — Branch 1 (totally stubby)"]
        ABR2["HQ-WAN (ABR)"] --- BR1["BR1-R1<br/>LANs 10.1.x.0/24"]
    end
    subgraph A20["Area 20 — Branch 2 (NSSA)"]
        BR2["BR2-R1 (ASBR in NSSA)<br/>redistributes local static"]
    end
    EDGE["EDGE-R1 (ASBR)<br/>default-information originate"]
    CORE1 --- ABR1
    CORE2 --- ABR1
    CORE1 --- ABR2
    ABR2 --- BR2
    CORE2 --- EDGE
    EDGE --- INET(("Internet"))
```

## LSA types and where they flow

| LSA | Name | Originated by | Flooding scope | Allowed in stub? | Totally stubby? | NSSA? |
|---|---|---|---|---|---|---|
| 1 | Router | Every router | Area | Yes | Yes | Yes |
| 2 | Network | DR | Area | Yes | Yes | Yes |
| 3 | Summary | ABR | Inter-area | Yes | Only default | Yes (no-summary removes) |
| 4 | ASBR summary | ABR | Inter-area | No | No | No |
| 5 | External | ASBR | Whole domain (except stub areas) | No | No | No |
| 7 | NSSA external | ASBR in NSSA | NSSA only; ABR translates to type 5 | No | No | Yes |

## Design rules

- Keep area 0 contiguous; use virtual links only as a temporary repair.
- Summarize at ABRs (`area 1 range 10.0.0.0 255.255.0.0`) and ASBRs (`summary-address`).
- Make branches stub/totally stubby when they only need a default route.
- Use loopback addresses as router IDs and set `router-id` explicitly.
- Use `passive-interface default` and enable adjacencies only on transit links.
- Match MTU, timers, area ID, authentication and network type — the usual adjacency failures.

Taught in: [CCNA 10 — OSPF](../../ccna/10-ospf/README.md) ·
[ENCOR 03 — OSPF Advanced](../../ccnp-enterprise/encor/03-ospf-advanced/README.md) ·
[ENARSI 01 — Advanced OSPF](../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md).
