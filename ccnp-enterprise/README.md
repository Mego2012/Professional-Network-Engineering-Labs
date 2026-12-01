# CCNP Enterprise Track

CCNP Enterprise requires **one core exam** and **one concentration exam**. This
track covers the core exam and the most popular concentration in depth, plus
supplementary engineering topics that real enterprise networks need.

| Part | Exam (status checked 2026-11-28) | Modules | Labs |
|---|---|---|---|
| [A. ENCOR — core](encor/README.md) | 350-401 ENCOR **v1.2** (live since 2026-03-19; wireless removed) | 20 | 20 |
| [B. ENARSI — concentration](enarsi/README.md) | 300-410 ENARSI **v1.1** | 10 | 10 |
| [C. Advanced enterprise projects](../projects/README.md) | Applies ENCOR + ENARSI + Windows Server | 10 projects | — |

## Exam vs supplementary content

Every CCNP module begins with a scope badge:

- `**Scope:** Exam — ENCOR 350-401 v1.2 (...)` / `ENARSI 300-410 v1.1 (...)`: required for the current blueprint.
- `**Scope:** Supplementary — ...`: valuable engineering depth that is **not** examined
  (e.g. enterprise wireless after the v1.2 change, MPLS L3VPN configuration,
  mutual redistribution in the core exam).

Inside exam modules, deeper material sits in a *Beyond the exam* sub-section.

## Prerequisites

Complete the [CCNA track](../ccna/README.md), or be comfortable with VLANs, STP,
OSPF single-area, ACLs, NAT and basic IOS operations.

## Recommended order

```mermaid
flowchart LR
    A["ENCOR 01–02<br/>L2/L3 foundations"] --> B["ENCOR 03–07<br/>OSPF, EIGRP, BGP, FHRP"]
    B --> C["ENARSI 01–05<br/>routing policy and redistribution"]
    C --> D["ENCOR 08 + ENARSI 06–08<br/>VRF, tunnels, MPLS, DMVPN"]
    D --> E["ENCOR 09–14<br/>multicast, QoS, SD-WAN, SD-Access, security"]
    E --> F["ENCOR 15–20<br/>automation and assurance"]
    F --> G["ENARSI 09–10<br/>services + capstone troubleshooting"]
    G --> H["Projects 03, 05, 06, 10"]
```

## Lab platforms

CCNP labs use IOSv 15.9, IOSvL2 15.2 and CSR1000v / Catalyst 8000v 17.x in GNS3,
EVE-NG or CML (see [lab platforms](../docs/lab-platforms/README.md)). Packet Tracer
is not sufficient for most CCNP labs. All labs are `static-review`: their
configurations are statically validated in CI but have not been run on an emulator.
