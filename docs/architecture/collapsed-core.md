# Collapsed-Core (Two-Tier) Architecture

A collapsed core merges the **distribution** and **core** layers into a single
pair of multilayer switches. It is the standard design for a single building or a
medium site where a separate core would add cost without benefit.

```mermaid
flowchart TB
    INET(("Internet / WAN")) --- EDGE["EDGE-R1<br/>NAT, OSPF default"]
    EDGE -- "10.255.0.0/30" --- CSW1
    EDGE -- "10.255.0.4/30" --- CSW2
    subgraph COLLAPSED["Collapsed core / distribution"]
        CSW1["CSW1<br/>STP root V10,V99<br/>HSRP active V10,V99"]
        CSW2["CSW2<br/>STP root V20,V30<br/>HSRP active V20,V30"]
        CSW1 == "Po1 — LACP trunk" === CSW2
    end
    CSW1 --- ASW1 & ASW2 & ASW3
    CSW2 --- ASW1 & ASW2 & ASW3
    CSW1 --- SRV["Server block<br/>DC01, SRV-FS01"]
    CSW2 --- SRV
    ASW1["ASW1<br/>Floor 1"]
    ASW2["ASW2<br/>Floor 2"]
    ASW3["ASW3<br/>Floor 3"]
```

## Design checklist

| Area | Recommendation |
|---|---|
| Inter-switch link | LACP EtherChannel (2+ members), trunk with explicit allowed list, unused native VLAN |
| STP | Rapid PVST+ or MST; root primary/secondary split per VLAN group; root guard on access-facing ports |
| Gateway | HSRPv2 with preemption and interface/object tracking toward the uplink |
| Alignment | STP root and HSRP active for a VLAN on the **same** switch to avoid sub-optimal paths |
| Routing | OSPF area 0 between core switches and edge; passive on SVIs except where peering is needed |
| Services | DHCP via `ip helper-address` to Windows DHCP; NTP, syslog, SNMPv3 to management servers |

## Trade-offs vs three-tier

| | Collapsed core | Three-tier |
|---|---|---|
| Cost / devices | Lower | Higher |
| Scale | One building / few hundred ports | Multi-building campus |
| Failure domain | The pair is critical for everything | Isolated per distribution block |
| Operational complexity | Lower | Higher |

Implemented in: [Project 02 — Medium Enterprise](../../projects/02-medium-enterprise-network/README.md).
See also [three-tier.md](three-tier.md).
