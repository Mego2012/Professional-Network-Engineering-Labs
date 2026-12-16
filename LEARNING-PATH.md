# Learning Path

A structured route from zero to enterprise-ready engineer. Each stage lists what
to study, what to build, and how to know you are ready to move on.

> **Networking order:** within the networking stages, study routers and routing before switching.
> The phase-by-phase order, with Official / Additional / Advanced labels, is in
> [Networking path: routing before switching](docs/learning-path/NETWORKING-ROUTING-FIRST.md).
> Progress against the plan is in the [implementation tracker](docs/IMPLEMENTATION-TRACKER.md).
> **Security track (new):** CCST Cybersecurity → Security+ → CCNA Cybersecurity → CCNP Security SCOR, with Fortinet and
> Sophos firewall branches — see the [security path](docs/learning-path/SECURITY-PATH.md) (blueprints registered, no content yet).

```mermaid
flowchart TB
    S0["Stage 0 — Lab setup<br/>docs/lab-platforms"] --> S1
    S1["Stage 1 — CCNA foundations<br/>CCNA 01–09"] --> S2
    S2["Stage 2 — CCNA routing, services, security<br/>CCNA 10–17"] --> S3
    S3["Stage 3 — Windows Server core<br/>Fundamentals + Active Directory"] --> S4
    S4["Stage 4 — Windows services and security<br/>Network, infrastructure, security"] --> S4B
    S4B["Stage 4b — Backup and endpoint security<br/>Veeam (6) + Kaspersky (6)"] --> S5
    S5["Stage 5 — CCNP ENCOR<br/>20 modules"] --> S6
    S6["Stage 6 — CCNP ENARSI<br/>10 modules"] --> S7
    S7["Stage 7 — Automation<br/>11 projects"] --> S8
    S8["Stage 8 — Enterprise projects<br/>10 capstones"]
    T["Troubleshooting engine<br/>39 tickets — use from Stage 2 onward"] -.-> S2 & S4 & S6 & S8
```

| Stage | Study | Build | Exit criteria |
|---|---|---|---|
| 0. Lab setup | [Lab platforms](docs/lab-platforms/README.md) | Packet Tracer or GNS3, plus a Hyper-V/VMware host | You can load [lab 06-01](ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) from `lab.yaml` |
| 1. CCNA foundations | [CCNA 01–09](ccna/README.md) | Labs 01-01 → 09-01 | Subnet any block in under 60 s; build VLANs, trunks, STP, inter-VLAN and static routing without notes |
| 2. CCNA advanced | [CCNA 10–17](ccna/README.md) | Labs 10-01 → 17-01, [network tickets](troubleshooting/README.md) TS-NET-001..009 | Pass the multi-fault [lab 16-01](ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) without the solution |
| 3. Windows core | [Windows 01–02](windows-server/README.md) | AD forest, OUs, GPOs, sites/replication | Rebuild the domain from scripts; explain FSMO placement |
| 4. Windows services | [Windows 03–05](windows-server/README.md) | DNS, DHCP failover, NPS, DFS, cluster, PKI, auditing | Solve TS-WIN-001..008 |
| 4b. Backup and endpoint security | [Veeam](veeam/README.md), [Kaspersky](kaspersky/README.md) | Backups with immutability, restores, SureBackup, replication; KSC deployment, policies, patching | Solve TS-VBR-001..006 and TS-KSC-001..005; run a verified restore |
| 5. CCNP ENCOR | [ENCOR](ccnp-enterprise/encor/README.md) | 20 labs | Design a campus with MST, FHRP, multi-area OSPF, BGP edge, QoS, VRF/IPsec |
| 6. CCNP ENARSI | [ENARSI](ccnp-enterprise/enarsi/README.md) | 10 labs incl. capstone | Fix all ten faults of the [ENARSI capstone](ccnp-enterprise/enarsi/10-advanced-troubleshooting/README.md) |
| 7. Automation | [Automation](automation/README.md) | 11 projects | Back up, audit and deploy VLANs to your lab from Git |
| 8. Projects | [Projects](projects/README.md) | 10 capstones | Deliver Project 10 with a filled-in test plan |

## Role-based shortcuts

| Goal | Recommended route |
|---|---|
| **CCNA exam** | Stages 0–2, then [Projects 01–02](projects/README.md) |
| **CCNP Enterprise** | CCNA, then Stages 5–6, then Projects 03–06 |
| **Windows Server administrator** | Stages 0, 3, 4, 4b, then Projects 07–09 |
| **Security analyst / security engineer** | Stage 0, CCNA 01–05, 13, 14, then the [security path](docs/learning-path/SECURITY-PATH.md) (blueprints only so far) |
| **Backup / endpoint security administrator** | Stages 0, 3, then [Veeam](veeam/README.md) and [Kaspersky](kaspersky/README.md) |
| **Network automation engineer** | CCNA 17, ENCOR 15–19, Stage 7, then the automation part of Project 10 |
| **Infrastructure engineer (both worlds)** | All stages in order; finish with Project 10 |

## Weekly rhythm (suggested)

1. **Read** the module (theory, diagrams, configuration reference): 30%.
2. **Lab** (build, verify, then break with section 11): 50%.
3. **Troubleshoot** one ticket without looking at the root cause: 10%.
4. **Review** the knowledge check and the Arabic summary: 10%.

See [ROADMAP.md](ROADMAP.md) for the repository's own development roadmap.
