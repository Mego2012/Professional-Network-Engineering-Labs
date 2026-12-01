# Enterprise Projects

Ten capstone projects that integrate the CCNA, CCNP and Windows Server tracks
into complete, documented infrastructures. Each project is built like a real
engagement: requirements → architecture → physical/logical design → addressing
→ device and server configuration → implementation → failure testing →
troubleshooting → validation → as-built documentation.

| # | Project | Difficulty | Est. time | Nodes | Builds on |
|---|---|---|---|---|---|
| 01 | [Small Business Network](01-small-business-network/README.md) | Intermediate | 5 h | 10 | CCNA 06–07, 12–14 |
| 02 | [Medium Enterprise Network (collapsed core)](02-medium-enterprise-network/README.md) | Advanced | 8 h | 14 | CCNA 08, 10; ENCOR 01, 07 |
| 03 | [Multi-Branch Corporate Network (DMVPN + IPsec)](03-multi-branch-corporate-network/README.md) | Advanced | 9 h | 12 | ENCOR 04, 08; ENARSI 07 |
| 04 | [Enterprise Campus Network (three-tier)](04-enterprise-campus-network/README.md) | Expert | 12 h | 23 | ENCOR 01, 03, 07; CCNA 14 |
| 05 | [Redundant Core Network](05-redundant-core-network/README.md) | Expert | 10 h | 14 | ENCOR 03, 07, 20 |
| 06 | [BGP Multi-Homed Enterprise](06-bgp-multihomed-enterprise/README.md) | Advanced | 8 h | 9 | ENCOR 05; ENARSI 03–04 |
| 07 | [Cisco and Microsoft Integrated Infrastructure](07-cisco-microsoft-integrated-infrastructure/README.md) | Advanced | 10 h | 12 | Windows 02–03; ENCOR 14 |
| 08 | [Active Directory Enterprise Deployment (multi-site)](08-active-directory-enterprise-deployment/README.md) | Advanced | 12 h | 14 | Windows 02, 05 |
| 09 | [Windows Server High Availability](09-windows-server-high-availability/README.md) | Expert | 15 h | 17 | Windows 03–04 |
| 10 | [Complete Enterprise Infrastructure](10-complete-enterprise-infrastructure/README.md) | Expert | 40 h | 23 | Everything |

## Project structure

```text
NN-project-name/
├── README.md     12 sections: Business Requirements · Architecture · Physical Topology · Logical Topology ·
│                 Addressing Plan · Device Configurations · Server Configurations · Implementation Procedure ·
│                 Failure Scenarios · Troubleshooting · Testing and Validation · Final Documentation
├── lab.yaml      machine-readable inventory: every node, image and cable
├── configs/      complete IOS/IOS-XE configuration for every network device (<HOSTNAME>.cfg)
├── servers/      PowerShell (and Linux shell) build scripts for the servers
└── docs/         extra design notes where needed
```

## Architecture references

[Collapsed core](../docs/architecture/collapsed-core.md) (02) ·
[Three-tier](../docs/architecture/three-tier.md) (04, 05) ·
[Enterprise campus](../docs/architecture/enterprise-campus.md) (04, 10) ·
[BGP multi-homing](../docs/architecture/bgp-architecture.md) (06) ·
[Hybrid Cisco + Microsoft](../docs/architecture/hybrid-architecture.md) (07, 10) ·
[Multi-site AD](../docs/architecture/multi-site-domain.md) (08)

## Hardware guidance

Projects 04, 09 and 10 need 24–48 GB of RAM in GNS3/EVE-NG/CML with Windows VMs.
Each README states its requirements and suggests which nodes can be
trimmed (e.g. fewer access switches) on smaller hosts. See [lab platforms](../docs/lab-platforms/README.md).

## Validation status

All projects are `static-review`. Configurations pass the repository's linters and
secret scanner, and server scripts are parsed and analysed in CI. The
*Testing and Validation* tables leave the "actual result" column for you to fill
in when you build the project.
