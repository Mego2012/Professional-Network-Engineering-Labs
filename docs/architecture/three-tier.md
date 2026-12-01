# Three-Tier Hierarchical Architecture

The three-tier model separates a large campus into **access**, **distribution**
and **core** layers. Each layer has a single job, which keeps failure domains
small and makes growth predictable.

```mermaid
flowchart TB
    subgraph CORE["Core layer — fast L3 transport, no policy"]
        C1["CSW1"]
        C2["CSW2"]
    end
    subgraph DB1["Distribution block 1 — building A"]
        D1["DSW1<br/>HSRP active V10/V20"]
        D2["DSW2<br/>HSRP active V30/V40"]
    end
    subgraph DB2["Distribution block 2 — building B"]
        D3["DSW3"]
        D4["DSW4"]
    end
    subgraph ACC1["Access — building A"]
        A1["ASW1"]
        A2["ASW2"]
    end
    subgraph ACC2["Access — building B"]
        A3["ASW3"]
        A4["ASW4"]
    end
    C1 === C2
    C1 --- D1 & D2 & D3 & D4
    C2 --- D1 & D2 & D3 & D4
    D1 === D2
    D3 === D4
    D1 --- A1 & A2
    D2 --- A1 & A2
    D3 --- A3 & A4
    D4 --- A3 & A4
```

## Responsibilities

| Layer | Role | Typical features | Design rules |
|---|---|---|---|
| Access | Connect endpoints | VLANs, PoE, port security, 802.1X, DHCP snooping, DAI, QoS trust boundary, PortFast/BPDU Guard | Each VLAN stays inside one access switch where possible; dual uplinks |
| Distribution | Aggregate access, policy boundary | Inter-VLAN routing (SVIs), FHRP (HSRP/VRRP), route summarization, ACLs, STP root | Summarize toward the core; align STP root with HSRP active |
| Core | Interconnect distribution blocks, DC, WAN | High-speed L3 links, ECMP, fast convergence (BFD) | No end hosts, minimal policy, full redundancy |

## Layer 2 vs Layer 3 boundary

- **L2 access, L3 distribution (classic):** VLANs trunk to the distribution pair;
  STP is still needed between access and distribution; FHRP provides the gateway.
- **Routed access:** the access switch is the gateway and routes to the
  distribution layer (OSPF/EIGRP). STP is limited to the access switch; no FHRP;
  convergence is faster, but VLANs cannot span access switches.

## When to use it

Large campuses (multiple buildings or more than a few hundred access ports). For
smaller sites, collapse distribution and core — see
[collapsed-core.md](collapsed-core.md).

Implemented in: [Project 04 — Enterprise Campus](../../projects/04-enterprise-campus-network/README.md),
[Project 05 — Redundant Core](../../projects/05-redundant-core-network/README.md).
