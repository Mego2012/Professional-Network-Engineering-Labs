# Professional Networking & Systems Engineering Academy

[![Validate academy](https://github.com/Mego2012/Professional-Network-Engineering-Labs/actions/workflows/validate.yml/badge.svg)](https://github.com/Mego2012/Professional-Network-Engineering-Labs/actions/workflows/validate.yml)
![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)

A practical engineering academy covering **Cisco CCNA**, **Cisco CCNP Enterprise**,
**Microsoft Windows Server administration** (MCSA legacy scope + modern AZ-802),
**Veeam Backup & Replication** and **Kaspersky Security Center**,
with real configurations, version-controlled lab topologies, troubleshooting
tickets, enterprise capstone projects and network automation.

> **أكاديمية هندسية عملية** تغطي شهادات Cisco CCNA و CCNP Enterprise وإدارة Windows Server،
> مع إعدادات حقيقية للأجهزة، ومختبرات عملية، وسيناريوهات لاستكشاف الأعطال وإصلاحها، ومشاريع مؤسسية متكاملة.
> المحتوى التقني باللغة الإنجليزية، وكل وحدة تنتهي بملخص باللغة العربية.

## At a glance

| Track | Modules | Labs | Blueprint (checked 2026-11-28) |
|---|---|---|---|
| [CCNA](ccna/README.md) | 17 | 20 | 200-301 v1.1 (v2.0 live from 2027-02-03) |
| [CCNP ENCOR](ccnp-enterprise/encor/README.md) | 20 | 20 | 350-401 v1.2 |
| [CCNP ENARSI](ccnp-enterprise/enarsi/README.md) | 10 | 10 | 300-410 v1.1 |
| [Windows Server](windows-server/README.md) | 22 | 22 | MCSA 70-740/741/742 (retired 2021) → AZ-802 |
| [Veeam Backup & Replication](veeam/README.md) | 6 | 6 | VBR v13; VMCE (retired 2026-03-31) → VMCE+ |
| [Kaspersky Security Center](kaspersky/README.md) | 6 | 6 | KSC 15.1 (Windows) / 16.x (Linux) |
| [Enterprise projects](projects/README.md) | — | 10 capstones | Integrates all tracks |
| [Troubleshooting engine](troubleshooting/README.md) | — | 39 tickets | Broken and fixed states |
| [Automation](automation/README.md) | — | 11 projects | Python, Netmiko, NAPALM, Paramiko, Ansible, RESTCONF, GitHub Actions |

**Totals:** 81 modules · 84 labs · 10 projects · 39 tickets · 391 device configurations ·
183 PowerShell scripts/modules · 11 automation projects with offline test suites.

## Start here

1. Read the [Learning Path](LEARNING-PATH.md) and pick a route.
2. Set up a [lab platform](docs/lab-platforms/README.md). In **GNS3**, every lab and project builds with one
   command: `python3 tools/gns3_lab.py build <lab-dir> --push-configs`, or from a browser dashboard that
   shows which labs run on the devices you have installed: `python3 tools/gns3_launcher.py --server http://<gns3-vm>:80`
   ([GNS3 guide](docs/lab-platforms/gns3.md)).
   In **Cisco Modeling Labs** (including the free edition), `python3 tools/cml_lab.py import <lab-dir> --start`
   loads a lab with all configs pre-applied ([CML guide](docs/lab-platforms/cml.md)).
3. Open the first lab: [VLANs and 802.1Q trunking](ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) is the reference lab format.
4. Browse everything: [Lab Index](LAB-INDEX.md) · [Troubleshooting Index](TROUBLESHOOTING-INDEX.md) · [Glossary](GLOSSARY.md) · [References](REFERENCES.md).

## Repository structure

```text
.
├── ccna/                         17 modules (01-network-fundamentals … 17-automation-and-programmability)
│   └── NN-module/README.md       theory · diagrams · CLI · verification · troubleshooting · quiz · Arabic summary
│       └── labs/<lab-id>/        README (13 sections) · lab.yaml · configs/{initial,final}/*.cfg
├── ccnp-enterprise/
│   ├── encor/                    20 modules (L2/L3, OSPF, EIGRP, BGP, FHRP, VRF/IPsec, multicast, QoS,
│   │                             SD-WAN, SD-Access, wireless, security, automation, NETCONF/YANG, assurance)
│   └── enarsi/                   10 modules (advanced OSPF/EIGRP, BGP policy, route maps, redistribution,
│                                 MPLS, DMVPN, VRF/MP-BGP, services/security, capstone troubleshooting)
├── windows-server/
│   ├── 01-fundamentals/          installation, Server Core, PowerShell remoting/JEA
│   ├── 02-active-directory/      AD DS, OUs/groups/gMSA, Group Policy, FSMO/replication, trusts/DNS
│   ├── 03-network-services/      DNS, DHCP/IPAM, NPS/RADIUS/remote access, Windows Firewall
│   ├── 04-infrastructure-services/ file/NTFS/FSRM, DFS, iSCSI, Hyper-V, clustering, backup/WSUS
│   ├── 05-security-and-troubleshooting/ hardening/LAPS, Kerberos, PKI, auditing, DR
│   └── scripts/                  reusable PowerShell library + Pester tests
├── veeam/                        6 modules: VBR architecture, repositories/immutability, jobs, restore, DR, security
├── kaspersky/                    6 modules: KSC deployment, agents, policies, KES protection, patching, monitoring
├── projects/                     10 enterprise capstones (configs/, servers/, lab.yaml)
├── troubleshooting/              network/, windows/, integrated/, veeam/, kaspersky/ tickets (broken/ + fixed/)
├── automation/                   11 Python/Ansible projects with offline tests
├── docs/
│   ├── architecture/             9 Mermaid reference architectures
│   ├── lab-platforms/            platform build guides
│   └── conventions/              style guide, templates, addressing standard, JSON schemas
├── tools/                        validators, GNS3 dashboard + lab builders (GNS3, CML), index generator, tests
└── .github/workflows/            CI: structure, links, secrets, configs, YAML/JSON, Python, PowerShell, Ansible, shell
```

## Architecture references

| Diagram | Diagram |
|---|---|
| [OSI and TCP/IP models](docs/architecture/osi-model.md) | [OSPF multi-area design](docs/architecture/ospf-areas.md) |
| [Enterprise campus](docs/architecture/enterprise-campus.md) | [BGP multi-homed enterprise](docs/architecture/bgp-architecture.md) |
| [Three-tier hierarchy](docs/architecture/three-tier.md) | [Active Directory forest](docs/architecture/ad-forest.md) |
| [Collapsed core](docs/architecture/collapsed-core.md) | [Multi-site domain](docs/architecture/multi-site-domain.md) |
| [Hybrid network + server](docs/architecture/hybrid-architecture.md) | |

```mermaid
flowchart LR
    CCNA["CCNA<br/>17 modules"] --> CCNP["CCNP Enterprise<br/>ENCOR + ENARSI"]
    CCNA --> WIN["Windows Server<br/>22 modules"]
    CCNP --> PROJ["10 enterprise projects"]
    WIN --> PROJ
    AUTO["Automation<br/>11 projects"] --> PROJ
    TS["Troubleshooting engine<br/>39 tickets"] -.-> CCNA & CCNP & WIN & PROJ
    WIN --> OPS["Veeam + Kaspersky<br/>backup and endpoint security"]
    OPS --> PROJ
```

## Clone and validate

```bash
git clone https://github.com/Mego2012/Professional-Network-Engineering-Labs.git
cd Professional-Network-Engineering-Labs
python3 -m venv .venv && source .venv/bin/activate
pip install -r tools/requirements.txt
tools/validate_all.sh
```

To build a lab in **GNS3** automatically:

```bash
pip install pyyaml
python3 tools/gns3_lab.py build ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking \
        --server http://<gns3-vm-ip>:80 --push-configs
```

On other platforms: open its `lab.yaml` (nodes, images, cabling), build the topology
([guides](docs/lab-platforms/README.md)), paste
`configs/initial/*` (or `configs/final/*`), then follow sections 8–11 of the lab
README. Windows labs: run `scripts/*.ps1` with `-WhatIf` first on snapshot VMs.

## Quality and honesty

- **Validation status.** Every lab, project and ticket is marked `static-review`.
  Configurations and scripts are checked automatically (see below) but have **not
  been executed on an emulator or real hardware**. Expected outputs are representative.
  Emulator-tested results are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md#reporting-emulator-test-results).
- **Automated checks (CI):** structure and required sections, internal links and
  anchors, secret scanning, Cisco config lint (hostname/file match, masks,
  wildcards, per-VRF duplicate IPs), YAML/JSON validity, Python ruff + pytest
  (offline, mocked), PowerShell parser + PSScriptAnalyzer + Pester, Ansible
  `--syntax-check`, `bash -n` + ShellCheck, index freshness, and an offline GNS3 build
  plan for every lab (`tools/gns3_lab.py plan --all`).
- **No secrets.** Configs use the placeholder `CHANGE_ME_LAB_ONLY`, scripts prompt
  for credentials, and addresses come from documentation/private ranges ([Security policy](SECURITY.md)).
- **No proprietary project files.** `.pkt`/`.gns3`/`.unl` files depend on licensed
  images; each lab ships `lab.yaml` + configs + build steps instead.
- **Original content.** No copyrighted course material or exam dumps.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md), the [Style Guide](docs/conventions/STYLE-GUIDE.md)
and the [Roadmap](ROADMAP.md).

## License

[MIT](LICENSE). Cisco, CCNA, CCNP and IOS are trademarks of Cisco Systems, Inc.;
Microsoft, Windows Server and Active Directory are trademarks of Microsoft
Corporation. This project is independent and not affiliated with or endorsed by either company.
