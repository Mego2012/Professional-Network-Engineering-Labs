# CompTIA Security+ (SY0-801, V8)

**Scope:** Exam — CompTIA Security+ SY0-801 (V8), the vendor-neutral baseline for security administrators.

Security+ is the third step of the [security track](../README.md). [CCST Cybersecurity](../ccst-cybersecurity/README.md)
teaches the vocabulary and [CCNA Cybersecurity](../ccna-cybersecurity/README.md) the work of a SOC analyst;
Security+ broadens the base to everything a security administrator touches: controls and cryptography, threats
and attack surfaces, security architecture and resilience, day-to-day security operations, and governance, risk
and compliance. The labs are vendor-neutral and run on free software (Linux, Windows Server evaluation, open-source
security tools).

> **Exam facts (from the registry, [comptia-security-plus-sy0-801.yaml](../../certifications/comptia-security-plus-sy0-801.yaml)):**
> objective wording and domain weights come from CompTIA's official *Security+ SY0-801 V8 Exam Objectives*
> document (version 2.0). The registry records the CompTIA exam page's launch date (17 November 2026), a maximum of
> 90 questions, 90 minutes and a passing score of 750 on a 100–900 scale. CompTIA does not letter the bullets of an
> objective; the letters a, b, c… used in this repository are the project's own. Check the
> [official exam page](https://www.comptia.org/en-us/certifications/security/v8/) before you book.

## Who this is for

- Learners who finished CCST Cybersecurity or CCNA Cybersecurity, or who already know the CIA triad, AAA, basic
  networking and the Linux and Windows command lines.
- System and network administrators who take on security duties.
- Anyone who needs a broad, vendor-neutral security foundation before specialising (CCNP Security, cloud, firewalls).

Recommended before you start: the [CCNA](../../ccna/README.md) addressing and ACL modules, and basic Python (many labs
use small scripts that you read and run).

## Official domains → modules

| Domain | Weight | Objectives | Module |
|---|---|---|---|
| 1.0 General Security Concepts | 16 % | 1.1 – 1.3 | [01 — General Security Concepts](01-general-security-concepts/README.md) |
| 2.0 Threats, Vulnerabilities, and Attacks | 24 % | 2.1 – 2.6 | [02 — Threats, Vulnerabilities, and Attacks](02-threats-vulnerabilities-and-mitigations/README.md) |
| 3.0 Security Architecture | 19 % | 3.1 – 3.4 | [03 — Security Architecture](03-security-architecture/README.md) |
| 4.0 Security Operations | 27 % | 4.1 – 4.8 | [04 — Security Operations](04-security-operations/README.md) |
| 5.0 Security Program Management and Oversight | 14 % | 5.1 – 5.6 | [05 — Security Program Management and Oversight](05-security-program-management-and-oversight/README.md) |

### Objective → module

Each module's *Exam Mapping* table lists, per topic, the theory section and the fundamentals, intermediate and
advanced labs that practise it.

| Objective | Module |
|---|---|
| 1.1 Explain security concepts and controls | 01 |
| 1.2 Given a scenario, demonstrate the impact of change management processes on security | 01 |
| 1.3 Explain the importance of using appropriate cryptographic solutions | 01 |
| 2.1 Explain characteristics of threats and vulnerabilities | 02 |
| 2.2 Describe common threat actors and motivations | 02 |
| 2.3 Describe threat vectors and sources | 02 |
| 2.4 Explain types of vulnerabilities and attack surfaces | 02 |
| 2.5 Given a scenario, analyze indicators of malicious activity | 02 |
| 2.6 Summarize threats and vulnerabilities associated with artificial intelligence (AI) usage | 02 |
| 3.1 Compare and contrast security implications of different architecture models | 03 |
| 3.2 Given a scenario, manage the security architecture to best protect the infrastructure | 03 |
| 3.3 Summarize concepts and strategies used to protect data | 03 |
| 3.4 Explain the importance of resilience and recovery in security architecture | 03 |
| 4.1 Given a scenario, apply mitigating controls, techniques, and solutions to secure the environment | 04 |
| 4.2 Explain the security implications of proper hardware, software, and data asset management | 04 |
| 4.3 Given a scenario, perform tasks associated with vulnerability management | 04 |
| 4.4 Explain security alerting and monitoring concepts and tools | 04 |
| 4.5 Given a scenario, apply concepts related to identity and access management | 04 |
| 4.6 Given a scenario, apply automation and orchestration solutions to secure operations | 04 |
| 4.7 Summarize concepts associated with incident response activities | 04 |
| 4.8 Given a scenario, use data, artifacts and sources to support a security investigation | 04 |
| 5.1 Explain the importance of governance, risk, and compliance artifacts | 05 |
| 5.2 Explain the impact of risk management processes on the security of the organization | 05 |
| 5.3 Explain the assessment and management processes associated with third-party risk | 05 |
| 5.4 Summarize elements of effective security compliance | 05 |
| 5.5 Explain concepts associated with audit and assessment activities | 05 |
| 5.6 Given a scenario, apply security awareness concepts to improve organizational security | 05 |

## Lab environment

All labs run in an **isolated lab that you own**. A laptop or desktop with 16 GB RAM runs almost every lab; many
labs need only one Linux VM with Python because they analyse data or configurations that a lab script generates,
or build small networks with Linux network namespaces. Windows labs use evaluation editions; a few operations labs
add a SIEM and need 32 GB.

| Component | Free option | Used for |
|---|---|---|
| Hypervisor | VirtualBox, Hyper-V (Windows Pro), VMware Workstation (free for personal use), KVM | All VM-based labs |
| Linux lab VM | Ubuntu Server/Desktop 24.04 LTS with Python 3 (PyYAML, cryptography), OpenSSL 3, OpenSSH, nftables, iproute2, HAProxy, age, GnuPG | Cryptography, PKI, segmentation, Zero Trust, data protection, resilience labs |
| Windows | Windows Server 2022/2025 and Windows 11 Enterprise evaluation (180/90 days) with RSAT | Active Directory, gMSA, BitLocker, Group Policy labs |
| Security tooling | Wazuh or Security Onion, Suricata, Zeek, YARA, Bandit, Sysmon | Monitoring, detection, investigation labs |
| Network emulation (optional) | GNS3 or CML-Free (namespace labs can also be imported as Linux nodes) | Labs with explicit topologies |

Default lab addressing (each lab states its own table):

| Segment | Subnet | Notes |
|---|---|---|
| Users | `10.0.10.0/24` | Workstations |
| DMZ / gateways | `10.0.50.0/24` | Reverse proxies, PEPs, DMZ servers |
| Servers / data | `10.0.100.0/24` | Domain controllers, file, database and application servers |
| Management | `10.0.99.0/24` | Bastion, device management, monitoring |
| VPN | `10.0.200.0/24` | Remote-access clients |
| Simulated Internet | `203.0.113.0/24`, `198.51.100.0/24`, `192.0.2.0/24` | RFC 5737 documentation space |
| IPv6 | `2001:db8::/32` | RFC 3849 documentation prefix |
| Names | `corp.example.com`, `example.com`, `example.org`, `example.net` | RFC 2606 reserved names |

> **Legal and ethics (applies to every lab):** attack techniques (spoofing, bypass attempts, password cracking,
> scanning) are performed only against systems the lab builds on your own machine, on an isolated network. Doing the
> same to systems you do not own or have written permission to test can be a crime. All personal, health and
> payment data in the labs is synthetic, secrets are placeholders (`CHANGE_ME_LAB_ONLY`) or generated at run time
> from environment variables, and the only anti-malware test artefact is the EICAR test file.

## Modules and labs

<!-- labs-table:start -->
| Topic | 1 Fundamentals | 2 Intermediate | 3 Advanced |
|---|---|---|---|
| [Module 01 — General Security Concepts](01-general-security-concepts/README.md) | [Security Controls Catalogue - Categories, Types, CIA, AAA and Least Privilege](01-general-security-concepts/labs/secplus-lab-01-01-security-controls-catalog/README.md)<br>[PKI and Certificates with OpenSSL - Key Pairs, CSR, Self-Signed vs CA-Signed, Wildcard and Key Escrow](01-general-security-concepts/labs/secplus-lab-01-02-pki-certificates-openssl/README.md)<br>[Cryptographic Primitives - Hashing Algorithms, Salting, Symmetric vs Asymmetric, Digital Signatures and Obfuscation](01-general-security-concepts/labs/secplus-lab-01-03-hashing-salting-signatures/README.md)<br>[Change Management Basics - Change Request, CAB, Backout Plan and Version Control for an Allow List](01-general-security-concepts/labs/secplus-lab-01-04-change-management-basics/README.md) | [AAA, Zero Trust and Non-Repudiation - Short-Lived SSH Certificates, Device Posture and a Tamper-Evident Log](01-general-security-concepts/labs/secplus-lab-01-05-aaa-zero-trust-ssh-ca/README.md)<br>[Two-Tier PKI Operations - Offline Root, Issuing CA, CRL, OCSP and Key Escrow for Encryption Keys](01-general-security-concepts/labs/secplus-lab-01-06-two-tier-pki-crl-ocsp/README.md)<br>[Encryption at Every Level - Full Disk, Volume, File, Database, Record and Transport, Key Exchange and Key Length](01-general-security-concepts/labs/secplus-lab-01-07-encryption-levels-key-exchange/README.md)<br>[Change-Controlled Firewall Rollout - Dependencies, Allow/Deny Lists, Restarts, Legacy Apps and Automatic Backout](01-general-security-concepts/labs/secplus-lab-01-08-change-controlled-firewall-rollout/README.md)<br>[Obfuscation in Practice - Masking, Tokenization, Pseudonymization, Steganography and a Signed Data Release](01-general-security-concepts/labs/secplus-lab-01-09-obfuscation-tokenization-signed-release/README.md) | [PKI Fault Hunt - Ten Certificate Bundles, an Expired CRL and a Fake Sub-CA](01-general-security-concepts/labs/secplus-lab-01-10-pki-fault-hunt/README.md)<br>[Crypto Implementation Review - Finding and Fixing Eight Cryptographic Mistakes in an Invoice Portal](01-general-security-concepts/labs/secplus-lab-01-11-crypto-implementation-review/README.md)<br>[Failed Change Post-Incident Review - TLS Hardening Outage, Fail Forward Gone Wrong and the Corrective Change](01-general-security-concepts/labs/secplus-lab-01-12-failed-change-post-incident-review/README.md)<br>[Defense-in-Depth and Zero Trust Gap Assessment - Control Categories, Types, Compensating Controls and AAA](01-general-security-concepts/labs/secplus-lab-01-13-defense-in-depth-gap-assessment/README.md) |
| [Module 02 — Threats, Vulnerabilities, and Attacks](02-threats-vulnerabilities-and-mitigations/README.md) | [Threat intelligence and vulnerability scoring basics: feed triage, actor profiles and CVSS v3.1](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-01-threat-intel-cvss-basics/README.md)<br>[Threat vectors you can see: message, image, attachment, browser and human-based lures (safe artefact pack)](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-02-message-attachment-browser-vectors/README.md)<br>[Threat vectors in the estate: network, remote access, endpoint, supply chain, USB, IoT, OT, physical and signal-based](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-03-infrastructure-endpoint-physical-signal-vectors/README.md)<br>[Vulnerability and attack-surface survey: all 21 vulnerability types, a TOC/TOU race, weak crypto and leaky code](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-04-vulnerability-attack-surface-survey/README.md)<br>[Indicators of malicious activity: malware, physical, network, social engineering, application and credential attacks in logs](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-05-indicators-of-malicious-activity/README.md)<br>[AI threat playground: prompt injection, jailbreaking, poisoning, evasion, model manipulation, bias and more on toy models](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-06-ai-threats-basics/README.md) | [Risk-based vulnerability prioritisation pipeline: CVSS, exploited catalogue, threat intel and inventory, with a broken config](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-07-vulnerability-prioritization-pipeline/README.md)<br>[Social engineering and physical intrusion triage: phish mailbox analysis, badge/CCTV correlation and actor attribution](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-08-social-engineering-physical-intrusion-triage/README.md)<br>[Network, remote access, IoT/OT, wireless and endpoint attack detection with Suricata, tshark and endpoint events, plus a broken rule set](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-09-network-endpoint-attack-detection/README.md)<br>[Application, code, identity-provider and supply-chain vulnerabilities: attack and fix a vulnerable orders service](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-10-application-code-supply-chain-vulnerabilities/README.md)<br>[LLM application threat assessment: harden an AI gateway policy against 14 test cases and fix a contractor's configuration](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-11-llm-application-threat-assessment/README.md) | [APT intrusion reconstruction capstone: nine evidence sources, a broken detection handover and actor attribution](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-12-apt-intrusion-reconstruction/README.md)<br>[Enterprise exposure-management program: multi-site inventory, EASM, cloud and supplier posture, exceptions and remediation waves](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-13-enterprise-exposure-management-program/README.md)<br>[Secure application and AI purple team: 18 attacks on an AI help desk, prevention vs detection, false positives and AI governance](02-threats-vulnerabilities-and-mitigations/labs/secplus-lab-02-14-secure-app-ai-purple-team/README.md) |
| [Module 03 — Security Architecture](03-security-architecture/README.md) | [Architecture Models - Decision Matrix for Cloud, Serverless, Hybrid, On-Premises, OT and Air-Gapped Designs](03-security-architecture/labs/secplus-lab-03-01-architecture-models-decision-matrix/README.md)<br>[Security Zones, Device Placement, Attack Surface, Failure Modes and Secure Remote Access](03-security-architecture/labs/secplus-lab-03-02-zones-placement-secure-access/README.md)<br>[Identity Management Basics - Group Managed Service Accounts, Least-Privilege Admin Accounts and Privilege Creep](03-security-architecture/labs/secplus-lab-03-03-gmsa-least-privilege-accounts/README.md)<br>[Data Protection Basics - Discover, Classify, Label, Protect and Dispose](03-security-architecture/labs/secplus-lab-03-04-data-classification-lifecycle/README.md)<br>[Backups, Storage and Recovery Metrics - Full, Incremental, Differential, Immutable, Restore-Tested](03-security-architecture/labs/secplus-lab-03-05-backups-recovery-metrics/README.md)<br>[Redundancy, Sites and Capacity - Load-Balancer Failover, Power Bridging, Site Selection and Growth](03-security-architecture/labs/secplus-lab-03-06-redundancy-sites-capacity/README.md) | [Infrastructure as Code for Microservices - Policy Guardrails, Rendered Micro-Segmentation and Drift](03-security-architecture/labs/secplus-lab-03-07-iac-microservices-segmentation/README.md)<br>[Zero Trust Access Gateway - User, Device and Application Policy, Failure Modes and SSE Mapping](03-security-architecture/labs/secplus-lab-03-08-zero-trust-gateway-sse/README.md)<br>[Identity Management Review - Privilege Creep, Hidden Admin Paths and gMSA Troubleshooting](03-security-architecture/labs/secplus-lab-03-09-privilege-creep-gmsa-troubleshooting/README.md)<br>[Data Protection Pipeline - De-identification, Transposition, DLP Filtering and Geofencing](03-security-architecture/labs/secplus-lab-03-10-data-protection-pipeline/README.md)<br>[High-Availability Failover Drill - Replication Modes, Measured RTO/RPO, Capacity and Site Separation](03-security-architecture/labs/secplus-lab-03-11-ha-failover-measured-rto-rpo/README.md) | [Architecture Review Fault Hunt - Models, Zones, Secure Access, Identity and Failure Modes](03-security-architecture/labs/secplus-lab-03-12-architecture-review-fault-hunt/README.md)<br>[Zero Trust Enforcement Bypass Hunt - PEP Bypass, Identity Header Spoofing and Fail-Open Posture](03-security-architecture/labs/secplus-lab-03-13-zero-trust-enforcement-bypass-hunt/README.md)<br>[Data Exposure Incident Review - Scoping, Failed Data Controls and Corrective Design](03-security-architecture/labs/secplus-lab-03-14-data-exposure-incident-review/README.md)<br>[Disaster Recovery Exercise - Multi-Fault Plan Review, Backup Verification and Injects](03-security-architecture/labs/secplus-lab-03-15-disaster-recovery-exercise/README.md) |
| [Module 04 — Security Operations](04-security-operations/README.md) | [Host Hardening Baselines with Benchmarks, SELinux, Group Policy and Application Control](04-security-operations/labs/secplus-lab-04-01-host-hardening-baselines/README.md)<br>[Segmentation, Stateful Firewall, NIDS and a First Honeypot](04-security-operations/labs/secplus-lab-04-02-segmentation-firewall-ids-deception/README.md)<br>[Application Security, Secrets Scanning, Email Authentication and Content Filtering](04-security-operations/labs/secplus-lab-04-03-appsec-secrets-email-content/README.md)<br>[Identity Basics: Accounts, SSO, MFA, Access Models and 802.1X](04-security-operations/labs/secplus-lab-04-04-identity-sso-mfa-nac/README.md)<br>[Asset Inventory, Vulnerability Scanning and Monitoring Dashboards](04-security-operations/labs/secplus-lab-04-05-assets-vulnerabilities-monitoring/README.md)<br>[Automated Triage of a First Incident](04-security-operations/labs/secplus-lab-04-06-automated-triage-first-incident/README.md) | [NAC Posture, MDM Compliance and Access Control Models](04-security-operations/labs/secplus-lab-04-07-nac-posture-mdm-access-models/README.md)<br>[WAF, Forward Proxy, DLP and Email Gateway](04-security-operations/labs/secplus-lab-04-08-waf-proxy-dlp-email-gateway/README.md)<br>[SIEM, IDS and EDR Pipeline with Alert Tuning](04-security-operations/labs/secplus-lab-04-09-siem-ids-edr-alert-tuning/README.md)<br>[Vulnerability Management Cycle — Scope, Scan, Prioritise, Remediate, Validate, Report](04-security-operations/labs/secplus-lab-04-10-vulnerability-management-cycle/README.md)<br>[Identity Lifecycle, Federation and Provisioning Automation](04-security-operations/labs/secplus-lab-04-11-identity-lifecycle-federation-automation/README.md)<br>[Ransomware Incident Response and Forensic Evidence Handling](04-security-operations/labs/secplus-lab-04-12-ransomware-response-forensics/README.md) | [Zero-Trust Segmentation Redesign with a Testable Flow Matrix (8 Faults)](04-security-operations/labs/secplus-lab-04-13-zero-trust-segmentation-redesign/README.md)<br>[Detection Engineering, XDR Correlation and Deception as Code (8 Faults)](04-security-operations/labs/secplus-lab-04-14-detection-engineering-xdr-deception/README.md)<br>[Secure Build Pipeline, SBOM and Software Asset Control (8 Faults)](04-security-operations/labs/secplus-lab-04-15-secure-pipeline-software-assets/README.md)<br>[Identity Compromise and Business Email Compromise Response](04-security-operations/labs/secplus-lab-04-16-identity-compromise-bec-response/README.md)<br>[Capstone — Major Incident Forensic Investigation and Report](04-security-operations/labs/secplus-lab-04-17-major-incident-forensic-investigation/README.md) |
| [Module 05 — Security Program Management and Oversight](05-security-program-management-and-oversight/README.md) | [Build and Lint a Governance Document Library (Policies, Standards, Procedures, Guidelines, Plans)](05-security-program-management-and-oversight/labs/secplus-lab-05-01-governance-document-library/README.md)<br>[Risk Register, Qualitative and Quantitative Risk Analysis and a First Business Impact Analysis](05-security-program-management-and-oversight/labs/secplus-lab-05-02-risk-register-and-analysis/README.md)<br>[Third-Party Selection — RFI/RFP Scoring, Due Diligence, Conflict of Interest, Agreements and Rules of Engagement](05-security-program-management-and-oversight/labs/secplus-lab-05-03-vendor-selection-and-agreements/README.md)<br>[Compliance Training, Attestations and Acknowledgements, Privacy Rights and Legal Holds](05-security-program-management-and-oversight/labs/secplus-lab-05-04-compliance-training-and-privacy/README.md)<br>[Audit Planning, Sampling, Gap Analysis and a Scoped Reconnaissance with Functional and Behavioural Tests](05-security-program-management-and-oversight/labs/secplus-lab-05-05-audit-planning-and-assessment-scoping/README.md)<br>[Design a Security Awareness Programme and Measure It (Training Types, Delivery, Metrics, Risk Scoring)](05-security-program-management-and-oversight/labs/secplus-lab-05-06-security-awareness-program-design/README.md) | [From Standards to Baselines — Compliance as Code, Drift Remediation, Exceptions and Functional Tests](05-security-program-management-and-oversight/labs/secplus-lab-05-07-standards-to-baselines-compliance-as-code/README.md)<br>[Risk Operations — Quarterly Review with KRIs and Management Reporting, plus a Measured DR Drill against BIA Targets](05-security-program-management-and-oversight/labs/secplus-lab-05-08-risk-operations-and-continuity-drill/README.md)<br>[Third-Party Monitoring — Independent SLA Measurement, Service Credits, Vendor Registry and Assessments](05-security-program-management-and-oversight/labs/secplus-lab-05-09-third-party-monitoring-and-sla/README.md)<br>[Privacy Operations — Data Subject Requests, Consent, Restriction, Retention Purges and Legal Holds on a Live Database](05-security-program-management-and-oversight/labs/secplus-lab-05-10-privacy-requests-and-legal-hold/README.md)<br>[Internal Audit of Identity and Access Controls — Evidence Collection, Full-Population Testing, Benchmarking and Threat Mapping](05-security-program-management-and-oversight/labs/secplus-lab-05-11-internal-audit-iam-controls/README.md)<br>[Run an Ethical Phishing Simulation in an Isolated Lab and Turn Results into Targeted and Corrective Training](05-security-program-management-and-oversight/labs/secplus-lab-05-12-phishing-simulation-and-targeted-training/README.md) | [Regulatory Examination Readiness — Multi-Fault Evidence Pack Review of Governance and Compliance Artefacts](05-security-program-management-and-oversight/labs/secplus-lab-05-13-regulatory-examination-readiness/README.md)<br>[Vendor Breach — Contract Review, Quantitative Risk Reassessment with Monte Carlo and Treatment Decisions](05-security-program-management-and-oversight/labs/secplus-lab-05-14-vendor-breach-risk-reassessment/README.md)<br>[Integrated Purple-Team Assessment — Rules of Engagement, Benign ATT&CK Simulations and Detection Coverage](05-security-program-management-and-oversight/labs/secplus-lab-05-15-integrated-purple-team-assessment/README.md)<br>[Awareness Programme Effectiveness Review — Misleading Metrics, Broken Reporting and a BEC Tabletop](05-security-program-management-and-oversight/labs/secplus-lab-05-16-awareness-effectiveness-review/README.md) |

**5 topics · 75 labs.** All labs are `static-review`: statically validated in CI, not executed on an emulator. Each topic has three levels under the [3-lab rule](../../docs/conventions/STYLE-GUIDE.md#lab-rule).
<!-- labs-table:end -->

## How to study

1. Read a module's Key Concepts and answer its Knowledge Check without looking.
2. For each topic, do the fundamentals lab, then the intermediate one (troubleshooting with injected faults and an
   answer key), then the advanced one (multi-fault investigation, review or exercise with measurable success
   criteria).
3. Run every script yourself and compare with the lab's expected output; where a lab marks output as representative,
   note what differs in your environment.
4. Practise with the question bank in [`questions/comptia-security-plus-sy0-801/`](../../questions/comptia-security-plus-sy0-801/)
   once a module is done.

Back to the [security track](../README.md) · [academy home](../../README.md)
