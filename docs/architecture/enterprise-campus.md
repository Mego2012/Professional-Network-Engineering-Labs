# Enterprise Campus Architecture

The enterprise campus is built from **modules** (building blocks) connected by
a resilient core. Each block can be designed, scaled and secured independently.

```mermaid
flowchart TB
    subgraph EDGE["Enterprise edge"]
        ISP1(("ISP A<br/>AS 64500")) --- E1["EDGE-R1"]
        ISP2(("ISP B<br/>AS 64501")) --- E2["EDGE-R2"]
        E1 --- FW1["FW1 (active)"]
        E2 --- FW2["FW2 (standby)"]
        WAN["WAN / SD-WAN<br/>branches"] --- WR["WAN-R1"]
    end
    subgraph CORE["Campus core"]
        C1["CSW1"] === C2["CSW2"]
    end
    subgraph BLDG["Building distribution + access"]
        D1["DSW1"] === D2["DSW2"]
        D1 --- A1["ASW1..n<br/>users, phones, APs"]
        D2 --- A1
    end
    subgraph DC["Data-center / server block"]
        S1["DC-SW1"] === S2["DC-SW2"]
        S1 --- SRV["AD DS, DNS, DHCP, NPS,<br/>file, PKI, monitoring"]
        S2 --- SRV
    end
    subgraph MGMT["Management block (OOB)"]
        M["Jump host, syslog, SNMP/NetFlow collector,<br/>TACACS+/RADIUS, config backup"]
    end
    FW1 --- C1
    FW2 --- C2
    WR --- C1 & C2
    C1 --- D1 & D2 & S1 & S2
    C2 --- D1 & D2 & S1 & S2
    M -.- C1
```

## Modules

| Module | Purpose | Key technologies |
|---|---|---|
| Access/distribution blocks | Endpoint connectivity per building | VLANs, 802.1X, PoE, FHRP, STP, QoS |
| Core | Transport between modules | L3 links, OSPF/EIGRP, ECMP, BFD |
| Data center / server block | Shared services | Redundant top-of-rack, server VLANs, load balancing |
| Enterprise edge | Internet, partner, remote access | BGP, NAT, firewalls, VPN |
| WAN | Branch connectivity | MPLS, DMVPN, SD-WAN, IPsec |
| Management | Operations | OOB network, AAA, syslog, SNMPv3, NetFlow, automation |
| Wireless | Mobility | WLC (centralized/FlexConnect), APs, RADIUS |

## Design principles

1. **Hierarchy** — clear roles per layer ([three-tier.md](three-tier.md)).
2. **Modularity** — add a building block without redesigning the core.
3. **Resiliency** — no single point of failure in core, distribution, edge or services.
4. **Summarization** — each block advertises an aggregate (e.g. `10.1.0.0/16`) to the core.
5. **Security in depth** — access-port security, segmentation (VLAN/VRF), firewalls at trust boundaries, AAA on every device.
6. **Manageability** — consistent naming/addressing ([ADDRESSING-STANDARD.md](../conventions/ADDRESSING-STANDARD.md)), automation, monitoring.

Implemented in: [Project 04](../../projects/04-enterprise-campus-network/README.md) and
[Project 10 — Complete Enterprise Infrastructure](../../projects/10-complete-enterprise-infrastructure/README.md).
