# Gap Analysis — CompTIA Security+ (SY0-801, V8)

Registry: [`certifications/comptia-security-plus-sy0-801.yaml`](../../certifications/comptia-security-plus-sy0-801.yaml) · Track: `security/` (**does not exist yet**)
Generated from `python3 tools/coverage.py --gaps comptia-security-plus-sy0-801` on 2026-12-22.

**No curriculum exists yet.** The certification was registered on 2026-12-22 as step 2 of the security track ([security learning path](../learning-path/SECURITY-PATH.md)); no module, lab, question or book exists for it.

The registry holds the official *CompTIA Security+ SY0-801 V8 Certification Exam Objectives* (document version 2.0): 5 domains, 27 objectives and 201 leaf topics. CompTIA does not letter the bullets under an objective: each first-level bullet is one topic, lettered by this project in document order, and its sub-bullets are part of the topic text. CompTIA states that the bulleted examples are not exhaustive. The exam (launched 2026-11-17) has a maximum of 90 multiple-choice and performance-based questions, lasts 90 minutes and needs 750 on a scale of 100–900. SY0-701 (V7) stays available in English until 2027-06-11 and is not registered.

## Summary

| Metric | Value |
|---|---|
| Domains | 5 |
| Objectives | 27 |
| Topics (leaf objectives) | 201 |
| Topics with theory | 0 |
| Topics with ≥ 1 lab | 0 |
| Topics complete | 0 |
| Topics missing (no theory, no lab) | 201 |
| Labs mapped | 0 |
| **Completion** | **0.0 %** |

Domains: 1.0 General Security Concepts (16%); 2.0 Threats, Vulnerabilities, and Attacks (24%); 3.0 Security Architecture (19%); 4.0 Security Operations (27%); 5.0 Security Program Management and Oversight (14%).

## Lab platform

CompTIA's objectives document includes a sample hardware and software list (Windows, Linux and Kali Linux, packet capture, vulnerability scanner, SIEM, MDM, VPN, DHCP/DNS, network emulators, firewall, IDS/IPS, access to cloud environments). The free lab build for this certification:

- **GNS3 or CML-Free** with IOL/IOSv routers and switches, and **pfSense/OPNsense** as firewall, VPN, IDS/IPS (Suricata) and captive portal (3.2, 4.1).
- **Windows Server and Windows 11 evaluation** VMs for Active Directory, Group Policy, gMSA, certificate services and NPS/802.1X, reusing the Windows Server track (1.3, 3.2, 4.1, 4.5).
- **Ubuntu Server** with OpenSSL, SELinux/AppArmor, FreeRADIUS, OpenLDAP and Keycloak (SAML/OAuth SSO, MFA) (1.3, 4.5).
- **Kali Linux, nmap, Greenbone/OpenVAS, Wireshark** and deliberately vulnerable training applications (OWASP Juice Shop, DVWA) on an isolated network only (2.4, 2.5, 4.3).
- **Wazuh or Security Onion** as SIEM/XDR, **Shuffle** or **TheHive** for SOAR and case management (4.4, 4.6–4.8).
- **Cloud free tier** (optional, cost stated in each lab) for cloud posture and serverless topics (3.1, 4.3); every cloud lab has an on-premises alternative where possible.
- Topics shared with [CCST Cybersecurity](ccst-cybersecurity-100-160.md) (CIA, AAA, threats, PKI, incident response) reuse its modules as prerequisites; the Security+ modules go deeper and add governance, AI and automation.

## Missing topics (no theory and no labs)

| Id | Official text | Proposed module |
|---|---|---|
| 1.1.a (1.1) | Defense in depth: Confidentiality, integrity, and availability (CIA); Authentication, authorization, accounting (AAA); Non-repudiation; Zero Trust principles; Least privilege | **NEW** `security/comptia-security-plus/01-security-concepts-and-change-management` |
| 1.1.b (1.1) | Control categories: Technical/logical; Managerial/administrative; Physical/environmental; Operational | **NEW** `security/comptia-security-plus/01-security-concepts-and-change-management` |
| 1.1.c (1.1) | Control types: Preventive; Deterring; Corrective; Detective; Compensating; Directive | **NEW** `security/comptia-security-plus/01-security-concepts-and-change-management` |
| 1.2.a (1.2) | Business processes impacting security operations: Change advisory board (CAB) [Approval process]; Ownership; Stakeholders; Impact analysis; Test results; Backout planning; Fail forward; Maintenance window; Standard operating procedures (SOPs) | **NEW** `security/comptia-security-plus/01-security-concepts-and-change-management` |
| 1.2.b (1.2) | Technical implications: Allow lists/deny lists; Restricted activities; Downtime; Service restart; Application restart; Legacy applications; Dependencies | **NEW** `security/comptia-security-plus/01-security-concepts-and-change-management` |
| 1.2.c (1.2) | Documentation: Updating diagrams; Updating policies/procedures | **NEW** `security/comptia-security-plus/01-security-concepts-and-change-management` |
| 1.2.d (1.2) | Version control | **NEW** `security/comptia-security-plus/01-security-concepts-and-change-management` |
| 1.3.a (1.3) | Public key infrastructure (PKI): Public key; Private key; Key escrow | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 1.3.b (1.3) | Certificates: Certificate authorities; Certificate revocation lists (CRLs); Online Certificate Status Protocol (OCSP); Self-signed; Third-party; Root of trust; Certificate signing request (CSR) generation; Wildcard | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 1.3.c (1.3) | Encryption: Protocols; Symmetric; Asymmetric; Level [Full disk, Partition, File, Volume, Database, Record]; Transport/communication; Key exchange; Algorithms; Key length | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 1.3.d (1.3) | Digital signatures | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 1.3.e (1.3) | Salting | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 1.3.f (1.3) | Tools | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 1.3.g (1.3) | Obfuscation | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 1.3.h (1.3) | Hashing algorithms | **NEW** `security/comptia-security-plus/02-cryptography-and-pki` |
| 2.1.a (2.1) | Threats: Threat feeds; Likelihood; Impact; Intelligence sources; Life cycle | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.1.b (2.1) | Vulnerabilities: Scoring [Common Vulnerability Scoring System (CVSS)]; Prioritization; Vulnerability types; Common Vulnerabilities and Exposures (CVE) | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.2.a (2.2) | Threat actors: Crime syndicate/organized crime; Terrorist; Unskilled attacker; Hacktivist; Insider; Accidental/unintentional; Competitor; State-sponsored | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.2.b (2.2) | Motivations: Financial; Influence; Intellectual property; Notoriety; Espionage; Fear/chaos; Extortion; General curiosity; Revenge; Ideological; Political; Ethical | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.2.c (2.2) | Attributes of actors: Internal/external; Resources/funding; Level of sophistication/capability | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.a (2.3) | Advanced persistent threat (APT) | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.b (2.3) | Message-based: Email; Short Message Service (SMS); Rich Communication Services (RCS); Instant messaging; Collaboration tools | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.c (2.3) | Image-based: Quick response (QR) codes; Embedded content; Completely Automated Public Turing test to tell Computers and Humans Apart(CAPTCHA) | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.d (2.3) | Attachment-based: Embedded macros; Rich Text Format (RTF) documents; Portable Document Formats (PDFs) | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.e (2.3) | Browser-based: Extensions; JavaScript; Password managers; Cookies; Session tokens | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.f (2.3) | Network-based: Infrastructure devices; Virtualized devices; Session keys | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.g (2.3) | Remote access: Remote desktop; Virtual Network Computing (VNC); Virtual private network (VPN) | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.h (2.3) | Endpoint-based: Mobile devices; Workstations; Servers; Tablets; Trusted devices; Built-in tools; Living-off-the-land tools | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.i (2.3) | Supply chain-based: Third-party providers; Managed service providers; Logistic providers; Software as a service (SaaS) providers | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.j (2.3) | External media-based: Malicious Universal Serial Bus (USB) | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.k (2.3) | Human-based: Impersonation; Contractor; Visitor; Biometric; Watering hole | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.l (2.3) | Internet of Things (IoT)-based: Cameras; Sensors; Printers | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.m (2.3) | Operational technology (OT)-based | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.n (2.3) | Physical-based: Lock and key; Access vestibule; Access passes | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.3.o (2.3) | Signal-based: Bluetooth; Radio frequency (RF); Near-field communications (NFC) | **NEW** `security/comptia-security-plus/03-threats-actors-and-vectors` |
| 2.4.a (2.4) | Unsupported products | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.b (2.4) | Unpatched systems | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.c (2.4) | Obsolete systems | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.d (2.4) | Unmanaged systems | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.e (2.4) | Ports and services | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.f (2.4) | Applications: Race conditions [Time-of-check (TOC), Time-of-use (TOU)]; Malicious update | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.g (2.4) | Code: Hardcoded secrets; Unsafe exception handling | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.h (2.4) | Operating system (OS)-based | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.i (2.4) | Virtualization | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.j (2.4) | Zero-day | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.k (2.4) | Cryptographic vulnerabilities | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.l (2.4) | Unmanaged/stale credentials | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.m (2.4) | Rogue devices | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.n (2.4) | Shadow IT | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.o (2.4) | Wireless and low-powered communications | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.p (2.4) | Large language models (LLMs) | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.q (2.4) | Identity providers | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.r (2.4) | Mobile devices | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.s (2.4) | Misconfiguration | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.t (2.4) | Public repositories | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.4.u (2.4) | Public object storage | **NEW** `security/comptia-security-plus/04-vulnerabilities-and-attack-surfaces` |
| 2.5.a (2.5) | Malware attacks: Ransomware; Trojan; Worm; Spyware; Adware; Virus; Rootkit; Keylogger; Logic bomb; Fileless malware | **NEW** `security/comptia-security-plus/05-indicators-of-malicious-activity` |
| 2.5.b (2.5) | Physical attacks: Tailgating; Shoulder surfing; Skimming; Forced entry | **NEW** `security/comptia-security-plus/05-indicators-of-malicious-activity` |
| 2.5.c (2.5) | Network attacks: Distributed denial of service (DDoS); Protocol downgrade; Rogue; Sniffing; Spoofing; On-path; Domain Name System (DNS) attacks; Cache poisoning | **NEW** `security/comptia-security-plus/05-indicators-of-malicious-activity` |
| 2.5.d (2.5) | Social engineering attacks: Smishing; Vishing; Phishing; Whaling; Spear phishing; Quishing; Impersonation; Deepfake | **NEW** `security/comptia-security-plus/05-indicators-of-malicious-activity` |
| 2.5.e (2.5) | Indicators of compromise: Hash; Internet Protocol (IP) address; Domain; Malicious processes; File system artifacts; Timestamp; Log manipulation; Excessive resource consumption; Plaintext strings; Account lockout; Impossible travel; Concurrent sessions | **NEW** `security/comptia-security-plus/05-indicators-of-malicious-activity` |
| 2.5.f (2.5) | Application attacks: Injection; Buffer overflow; Replay; Privilege escalation; Forgery; Directory traversal | **NEW** `security/comptia-security-plus/05-indicators-of-malicious-activity` |
| 2.5.g (2.5) | Credential attacks: Password spraying; Brute force; User enumeration; Replay; Multifactor authentication (MFA) bypass | **NEW** `security/comptia-security-plus/05-indicators-of-malicious-activity` |
| 2.6.a (2.6) | Model manipulation | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.b (2.6) | Poisoning | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.c (2.6) | Prompt injection | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.d (2.6) | Data loss | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.e (2.6) | Bias | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.f (2.6) | Explainability | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.g (2.6) | Hallucinations | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.h (2.6) | Jailbreaking | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.i (2.6) | Evasion | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.j (2.6) | Privacy | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.k (2.6) | Ethical considerations | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.l (2.6) | Session hijacking | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 2.6.m (2.6) | Code execution | **NEW** `security/comptia-security-plus/06-ai-threats-and-vulnerabilities` |
| 3.1.a (3.1) | Architecture and infrastructure concepts: Cloud [Serverless, Multicloud, Deployment models [Hybrid, Private, Public, Community], Infrastructure as Code (IaC)]; OT; On-premises infrastructure; Air-gapped network; Microservices; Logical segmentation; Physical segmentation | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.1.b (3.1) | Technical considerations: Availability; Resilience; Proprietary vs. open source; Usability; Responsibility; Compute; Power requirements; Ease of recovery | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.1.c (3.1) | Business considerations: Data sovereignty; Data classification; Cost; Ownership; Environmental requirements; Scalability; Risk | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.2.a (3.2) | Infrastructure considerations: Device placement; Security zones; Attack surface; Diversity | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.2.b (3.2) | Zero Trust architecture: User authentication; Device management [Health, Inventory]; Application access control | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.2.c (3.2) | Secure communication/access: Virtual private network (VPN); Remote access; Tunneling; User management; User access [Least privilege]; End-to-end encrypted messaging; Out-of-band management; File transfer; Security Service Edge (SSE) | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.2.d (3.2) | Identity management: Group Managed Service Accounts (gMSAs); Least privilege access accounts; Privilege creep | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.2.e (3.2) | Failure modes | **NEW** `security/comptia-security-plus/07-secure-architecture-models` |
| 3.3.a (3.3) | Data types: Structured; Unstructured | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.3.b (3.3) | Data states: Data at rest; Data in use; Data in transit | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.3.c (3.3) | Data classifications: Sensitive; Secret; Critical; Confidential; Public; Top secret; Restricted | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.3.d (3.3) | Methods used to secure data: Masking; Hashing; Filtering; Tokenization; Encryption; Data transpose; Deidentification; Obfuscation | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.3.e (3.3) | Data protection roles: Data owner; Data custodian; Data steward; Data operator; Data controller; Data subprocessor | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.3.f (3.3) | Data handling: Endpoints; Marking and labeling; Geofencing; Data location; Data placement | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.3.g (3.3) | Data management life cycle: Creation; Management; Distribution; Retention; Disposal | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.3.h (3.3) | Data compliance: Standards; Health data; Personal information; Financial; Child/minor data; Intellectual property; Legal data | **NEW** `security/comptia-security-plus/08-data-protection` |
| 3.4.a (3.4) | Site considerations: Hot; Cold; Warm; Environmental | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.b (3.4) | Platform diversity: Vendor platform; Hardware; Virtualization | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.c (3.4) | Redundancy strategies and solutions: Load balancing; Clustering; Autoscaling; High availability; Multicloud systems; Power [Uninterruptible power supply (UPS), Redundant power supply (RPS), Power generator, Surge protector] | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.d (3.4) | Storage | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.e (3.4) | Backups: Retention; Immutability; Scope; Restoration testing | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.f (3.4) | Testing: Failover; Simulation; Parallel processing | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.g (3.4) | Disaster recovery | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.h (3.4) | Business continuity | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.i (3.4) | Capacity planning | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 3.4.j (3.4) | Recovery metrics: Recovery time objective (RTO); Recovery point objective (RPO); Mean time to repair (MTTR); Mean time between failures (MTBF) | **NEW** `security/comptia-security-plus/09-resilience-and-recovery` |
| 4.1.a (4.1) | Segmentation | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.b (4.1) | Access controls | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.c (4.1) | Hardening | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.d (4.1) | Sandboxing | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.e (4.1) | Deception and disruption technology: Honeypot; Honeynet; Honeyfile; Honeytoken; Canary account | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.f (4.1) | Monitoring/alerting | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.g (4.1) | Mobile device management (MDM) | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.h (4.1) | Application control: Allow lists; Block lists | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.i (4.1) | Intrusion detection/prevention systems: Network-based intrusion detection system (NIDS)/Network-based intrusion prevention system (NIPS); Host-based intrusion detection system (HIDS)/Host-based Intrusion prevention system (HIPS); Wireless intrusion prevention system (WIPS) | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.j (4.1) | Firewalls: Rate-limiting requests; Web application firewall (WAF); Rule-based; Unified threat management (UTM); Layer 4/Layer 7 | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.k (4.1) | Content filter: Data loss prevention (DLP); Agent-based; Centralized proxy | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.l (4.1) | Endpoint security: Endpoint detection and response (EDR); Extended detection and response (XDR); Antivirus | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.m (4.1) | Network access control: Captive portals; 802.1X; Endpoint posture/compliance | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.n (4.1) | Repositories: Secrets scanning | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.o (4.1) | Application security: Input validation; Secure cookies; Static code analysis; Code signing | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.p (4.1) | Email security: Domain-based Message Authentication, Reporting, and Conformance (DMARC); Sender Policy Framework (SPF); DomainKeys Identified Mail (DKIM); Brand Indicators for Message Identification (BIMI) | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.1.q (4.1) | Operating systems security: Group Policy; Security-enhanced Linux (SELinux) | **NEW** `security/comptia-security-plus/10-mitigating-controls` |
| 4.2.a (4.2) | Asset management life cycle | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.2.b (4.2) | Planning/scoping | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.2.c (4.2) | Acquisition/procurement process | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.2.d (4.2) | Assignment/accounting | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.2.e (4.2) | Monitoring/asset tracking | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.2.f (4.2) | Disposal/decommissioning | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.3.a (4.3) | Identification methods: Scanning; Internet Protocol Address Management (IPAM); Cloud security posture management (CSPM); Source code review | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.3.b (4.3) | Prioritization: Severity assessment; Penetration test report review | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.3.c (4.3) | Remediation | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.3.d (4.3) | Verification | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.3.e (4.3) | Reporting: Internal; External [Bounty program, Responsible disclosure policies] | **NEW** `security/comptia-security-plus/11-asset-and-vulnerability-management` |
| 4.4.a (4.4) | Monitoring computing resources: Systems; Application; Infrastructure | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.4.b (4.4) | Activities: Log aggregation; Alerting; Scanning; Archiving; Reporting; Alert tuning | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.4.c (4.4) | Tools: Benchmarks; Agents/agentless; Security information and event management (SIEM); Antivirus; DLP; Vulnerability scanners; Orchestration; Packet analyzer | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.4.d (4.4) | Protocols: NetFlow; Simple Network Management Protocol (SNMP); syslog; Security Content Automation Protocol (SCAP) | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.4.e (4.4) | Automated alerts | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.4.f (4.4) | Port mirroring | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.4.g (4.4) | Dashboards | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.4.h (4.4) | Network management systems | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.5.a (4.5) | Provisioning/deprovisioning user accounts | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.b (4.5) | Permissions assignments and implications | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.c (4.5) | Identity proofing | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.d (4.5) | Federation | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.e (4.5) | Single sign-on (SSO): Security Assertions Markup Language (SAML); Lightweight Directory Access Protocol (LDAP); Open authorization (OAuth) | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.f (4.5) | Account types: User; Privileged [Global, Local]; Service; Third-party; Emergency access | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.g (4.5) | MFA: Hard token; Soft token; Biometrics; One-time password (OTP); Backup code | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.h (4.5) | Access control models: Rule-based; Role-based; Time-based; Mandatory; Discretionary; Just-in-time | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.i (4.5) | Access management: Authentication; Policies [Logical/technical, Administrative/business] | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.j (4.5) | Access review | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.5.k (4.5) | Password concepts: Passkey; Password managers; Passwordless; Password best practices [Length, Complexity, Reuse, Expiration, Age, Compromised credential monitoring, Account auditing, Policy report] | **NEW** `security/comptia-security-plus/13-identity-and-access-management` |
| 4.6.a (4.6) | Use cases of automation and scripting: User provisioning; Resource provisioning; Desired state management; Anomaly detection; Ticket management | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.6.b (4.6) | Considerations: Guardrails; Automation logic; Process engineering; Complexity; Financial; Process risks; Deployment | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.6.c (4.6) | AI: Capabilities [Agentic, Chatbot, Predictive analysis, AI-augmented baselines] | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.6.d (4.6) | Intended outcomes: Efficiency/time saving; Enforcing baselines; Continuous improvements; Productivity improvements; Reduced downtime; Increased proactivity | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.6.e (4.6) | SecOps: Continuous integration and continuous deployment (CI/CD) | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.6.f (4.6) | Workflows: Automation; Integrations | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.a (4.7) | Preparation: Training; Testing; Tabletop exercises; Playbooks; Simulation; Roles | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.b (4.7) | Identification: Detection; Internal advisory; External advisory; Threat hunting | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.c (4.7) | Investigation: Digital forensics; Chain of custody; E-discovery; Preservation | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.d (4.7) | Containment: Quarantine/isolation | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.e (4.7) | Negotiation | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.f (4.7) | Eradication/recovery | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.g (4.7) | Notification/external reporting: Stakeholders; Customers; Law enforcement; Mandatory | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.7.h (4.7) | Post-incident: Lessons learned; Root cause analysis; Post-incident reporting (PIR) | **NEW** `security/comptia-security-plus/14-automation-and-incident-response` |
| 4.8.a (4.8) | Log and trace data types: Access and accounting [Logical, Physical]; Device; Server; Application; Authentication; Communication; Audit; Endpoint; Network; Metadata | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.8.b (4.8) | Data sources: Vulnerability scans; Automated reports; NetFlow/Internet Protocol Flow Information Export (IPFIX); Surveillance footage; Security tools; Dashboards; Packet captures | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.8.c (4.8) | File/log integrity | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.8.d (4.8) | System image: Memory dump; Bit-level copy; Snapshot | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.8.e (4.8) | Stakeholders: Human Resources (HR); Accounts; Legal | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 4.8.f (4.8) | Log-parsing techniques | **NEW** `security/comptia-security-plus/12-alerting-monitoring-and-investigation` |
| 5.1.a (5.1) | Guidelines: Benchmarks; Advisories; Implementation guides; Reference architecture | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.1.b (5.1) | Standards: Baselines; Passwords; Physical security; Request for comments (RFC); Encryption | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.1.c (5.1) | Procedures: Standard operating procedure (SOP); Runbooks | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.1.d (5.1) | Plans: Business continuity; Disaster recovery | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.1.e (5.1) | Policies: Bring your own device (BYOD); Acceptable use policy (AUP); Clean desk; Information security; Incident response; Data classification and retention; Access control; Data disposal; Vulnerability disclosure; Privacy | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.2.a (5.2) | Risk identification: Asset identification; Stakeholder ownership | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.2.b (5.2) | Risk assessment: Scoring; Categorization | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.2.c (5.2) | Risk analysis: Impact; Likelihood/probability; Owner; Current mitigations; Qualitative vs. quantitative | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.2.d (5.2) | Risk register: Communication; Reviews | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.2.e (5.2) | Risk treatment: Transferring; Accepting; Avoiding; Mitigating | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.2.f (5.2) | Business-level considerations: Business impact analysis; Risk appetite; Residual risk; Stakeholder involvement; Management oversight; Regulatory; Legal; Single loss expectancy (SLE); Annualized loss expectancy (ALE); Annualized rate of occurrence (ARO) | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.3.a (5.3) | Vendor selection: Request for proposal (RFP); Request for information (RFI); Request for quote (RFQ); Expression of interest (EOI); Due diligence; Conflict of interest | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.3.b (5.3) | Agreement types: Service-level agreement (SLA); Service-level objective (SLO); Memorandum of understanding (MOU); Memorandum of agreement (MOA); Non-disclosure agreement (NDA); Master services agreement (MSA); Statement of work (SOW) | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.3.c (5.3) | Vendor monitoring: Right to audit; Service-level monitoring; Vendor registry; Vendor assessment; Compliance attestation; Penetration testing | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.3.d (5.3) | Limitations/constraints: Staffing limitations; Resource availability; Environment; Legal and regulatory factors; Geography/jurisdiction; Financial/return on investment (ROI); Vendor lock-in; Assurance mechanisms | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.3.e (5.3) | Rules of engagement | **NEW** `security/comptia-security-plus/15-governance-risk-and-third-party` |
| 5.4.a (5.4) | Compliance training: Data handling; Anti-money laundering/counter-terrorism financing (AML/CTF); Anti-bribery | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.4.b (5.4) | Compliance monitoring: Attestations; Acknowledgements | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.4.c (5.4) | Consequences of non-compliance: Reputational damage; Financial; Legal; Contractual; Sanctions; Loss of license | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.4.d (5.4) | Privacy: Right to be forgotten; Opt-in or opt-out; Data correction; Processing restrictions; Processing prevention; Controller vs. processor; Ownership | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.4.e (5.4) | Legal compliance: Legal hold; Legal orders; Data retention requirements | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.5.a (5.5) | Data gathering: Sampling; Questionnaires/surveys; Interviews; Assertion; Reference sources [MITRE ATT&CK, Cyber Kill Chain, Diamond Model of Intrusion Analysis] | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.5.b (5.5) | Scoping: Audit charter; Frequency | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.5.c (5.5) | Engagement types: Gap analysis; Internal [Compliance, Audit committee, Self-assessments]; External [Examinations, Assessments, Regulatory, Independent third-party audits]; Benchmarking | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.5.d (5.5) | Penetration testing: Known environment; Unknown environment; Partially known environment; Physical; Offensive; Defensive; Integrated; Reconnaissance [Passive, Active] | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.5.e (5.5) | Frameworks and standards: Industry-based standards; International standards; Region-specific standards | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.5.f (5.5) | Functional testing | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.5.g (5.5) | Behavioral testing | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.6.a (5.6) | Types of training: Initial/onboarding; Ongoing; Targeted; Corrective | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.6.b (5.6) | Delivery mechanisms: Learning management system (LMS); Self-service portals; One-to-one; One-to-many | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.6.c (5.6) | Reporting and monitoring of effectiveness: Metrics; Managerial reports; Personnel behavior risk scoring | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |
| 5.6.d (5.6) | Common training topics: Social engineering; Emerging security topics; Password and credential management; Remote work/teleworking/hybrid; BYOD; Business email compromise (BEC); Removable media and cables; Situational awareness; Operational security | **NEW** `security/comptia-security-plus/16-compliance-audit-and-awareness` |

## Proposed modules — 3 lab ideas per module

One module can cover several objectives, but the 3-lab rule is counted per topic: each lab's `objectives` must list every topic it practises, and every topic needs labs at the fundamentals, intermediate and advanced levels. Objectives with many topics (2.3, 2.5, 4.1) need more than three labs in total.

| Module | Objectives | Fundamentals | Intermediate | Advanced |
|---|---|---|---|---|
| `01-security-concepts-and-change-management` | 1.1, 1.2 | Classify the controls of a small lab company by category (technical, managerial, physical, operational) and type (preventive, detective, corrective, ...); map each to CIA, AAA and Zero Trust principles | Run a change through a written CAB process: impact analysis, test results, maintenance window, backout plan; apply it to a firewall allow list and restart the affected service | A failed change: diagnose downtime caused by a missed dependency and a legacy application, roll back or fail forward, then update diagrams, SOPs and version control |
| `02-cryptography-and-pki` | 1.3 | Hash and sign files (SHA-256, digital signatures), show salting on password hashes, compare symmetric and asymmetric encryption with OpenSSL | Build a two-tier PKI (root of trust, issuing CA), generate a CSR, issue server and wildcard certificates, publish a CRL and an OCSP responder | Encrypt at several levels (full disk, volume, file, database record), revoke a compromised certificate and verify that clients reject it; review key escrow and key length choices |
| `03-threats-actors-and-vectors` | 2.1, 2.2, 2.3 | Build a threat profile for the lab company: threat actors, motivations and attributes; list the message, image, attachment and browser-based vectors that reach it | Use threat feeds and CVE/CVSS data to score and prioritise the vulnerabilities of the lab hosts; map each to its likely vector (remote access, supply chain, removable media, IoT/OT) | Analyse a multi-vector scenario (QR-code phishing, malicious USB, living-off-the-land tools, watering hole) and recommend controls per vector |
| `04-vulnerabilities-and-attack-surfaces` | 2.4 | Inventory the attack surface of the lab: unsupported, unpatched and unmanaged systems, open ports and services, rogue devices, shadow IT | Find misconfigurations, hardcoded secrets and public storage/repository exposure with scanners in the lab; demonstrate a race condition (TOC/TOU) in sample code | Reduce the attack surface of a deliberately weak environment (stale credentials, weak cryptography, exposed identity provider, wireless) and prove the result with a rescan |
| `05-indicators-of-malicious-activity` | 2.5 | Identify malware, physical, network, social engineering and credential attacks from short evidence samples (logs, e-mails, screenshots) | Generate safe lab attacks (password spraying, brute force, ARP/DNS spoofing, directory traversal against a training web app) and find their indicators of compromise in logs | Hunt through a day of mixed SIEM data for impossible travel, concurrent sessions, log manipulation and MFA bypass; write the findings report |
| `06-ai-threats-and-vulnerabilities` | 2.6 | Describe AI threats (poisoning, prompt injection, hallucination, jailbreaking, bias, privacy) against a sample AI-assisted business process | Test a local, self-hosted LLM application in the lab for prompt injection, data loss and unsafe code execution; record each result | Design guardrails and monitoring for the AI application (input/output filtering, least privilege for tools, logging) and verify them against the earlier tests |
| `07-secure-architecture-models` | 3.1, 3.2 | Compare on-premises, cloud (IaaS/PaaS/serverless, hybrid/multicloud), OT and air-gapped designs by availability, resilience, responsibility and data sovereignty | Build security zones with device placement, VPN and out-of-band management; add Zero Trust access (user authentication, device health) to one application | Redesign a flat network into segmented zones with least-privilege service accounts (gMSA) and fail-safe/fail-open decisions; verify with test traffic |
| `08-data-protection` | 3.3 | Classify lab data (public, confidential, restricted, ...) and assign data protection roles (owner, custodian, controller, processor) | Apply masking, tokenisation, hashing and encryption to sample records; label data and enforce handling rules on endpoints | Run the data life cycle for a regulated data set (health, personal, financial): retention, geofencing, secure disposal; verify compliance with a checklist |
| `09-resilience-and-recovery` | 3.4 | Back up and restore a server; calculate RTO, RPO, MTTR and MTBF for the lab services | Build high availability (load balancing, clustering) and immutable backups; test failover | Disaster simulation: lose a site, recover from backups at a warm site, measure against RTO/RPO and update the DR, BC and capacity plans |
| `10-mitigating-controls` | 4.1 | Harden a Windows and a Linux host (Group Policy, SELinux), enable application allow/block lists and host antivirus/EDR | Deploy a firewall with Layer 4/7 rules and a WAF, an IDS/IPS, 802.1X NAC with posture checks and a content filter/DLP policy | E-mail security and deception: configure SPF, DKIM and DMARC for a lab domain, add honeytokens and a canary account, then detect a simulated intruder with them |
| `11-asset-and-vulnerability-management` | 4.2, 4.3 | Asset life cycle: plan, acquire, assign, track and decommission lab assets; build the inventory | Vulnerability management cycle: scan (network, cloud posture, source code review), assess severity, remediate, verify | Review a penetration test report, prioritise findings, run a responsible-disclosure/bug-bounty style intake and produce internal and external reports |
| `12-alerting-monitoring-and-investigation` | 4.4, 4.8 | Collect syslog, SNMP and NetFlow into a SIEM; build dashboards and automated alerts | Tune alerts, use port mirroring and a packet analyzer; check configurations against SCAP benchmarks | Investigate an incident with log and trace data, packet captures, a memory dump and a bit-level disk image; preserve file/log integrity and brief HR and legal stakeholders |
| `13-identity-and-access-management` | 4.5 | Provision and deprovision accounts, assign permissions; compare access control models (RBAC, rule-based, MAC, DAC, time-based) | Federated SSO with SAML/OAuth to a lab application backed by LDAP; MFA with OTP and hardware/soft tokens; passkeys and password policy | Privileged access: just-in-time and emergency access accounts, access review and compromised credential monitoring; fix privilege creep found in an audit |
| `14-automation-and-incident-response` | 4.6, 4.7 | Script user and resource provisioning and desired state checks; write an incident response playbook | Automate ticketing and alert enrichment in a SOAR workflow with guardrails; run a tabletop exercise | Full incident: detect, investigate (forensics, chain of custody), contain, eradicate, recover, notify stakeholders and write the post-incident report with root cause |
| `15-governance-risk-and-third-party` | 5.1, 5.2, 5.3 | Write the core policies (AUP, BYOD, information security, incident response) and standards for the lab company | Build a risk register: identify, assess and analyse risks (qualitative and quantitative SLE/ALE/ARO), choose treatments and record risk appetite | Third-party risk: select a vendor (RFI/RFP, due diligence), define SLA/MSA/SOW/NDA terms, monitor with right to audit and assessments |
| `16-compliance-audit-and-awareness` | 5.4, 5.5, 5.6 | Map privacy and legal compliance requirements (right to be forgotten, legal hold, retention) to the lab company | Plan an internal audit (charter, scoping, sampling, gap analysis against an international standard) and a scoped penetration test (rules of engagement, known/unknown environment) | Run a security awareness programme: phishing simulation, targeted and corrective training, metrics and behaviour risk scoring report |

## Retired or changed objectives

- Nothing in the repository teaches this certification yet, so no retired content needs to be removed.
- SY0-701 (V7) is not registered; build only for SY0-801.
- Re-check the official source before each module is written; the registry `source` records the URL and retrieval date.
