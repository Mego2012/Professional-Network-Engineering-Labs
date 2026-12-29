# Cisco CCST Cybersecurity (100-160)

**Scope:** Exam — Cisco Certified Support Technician (CCST) Cybersecurity, exam 100-160.

The CCST Cybersecurity certification is Cisco's entry-level security credential. It checks that a beginner
understands security principles, basic network and endpoint security, vulnerability and risk management, and
incident handling well enough to work in a help desk, junior support or junior SOC role. It is the first step of the
[security track](../README.md).

> **Exam facts (from the registry, [ccst-cybersecurity-100-160.yaml](../../certifications/ccst-cybersecurity-100-160.yaml)):**
> objective wording comes from Cisco's official *CCST Cybersecurity Objective Domains* document. The Cisco exam page
> states a 50-minute exam and the same five areas. Cisco publishes no domain weights, question count or passing
> score in the documents retrieved for this repository, so none are quoted here. Check the
> [official exam page](https://www.cisco.com/site/us/en/learn/training-certifications/exams/ccst-cybersecurity.html)
> before you book.

## Who this is for

- People with no security background (basic computer literacy is enough to start).
- Help-desk and desktop support technicians who need to recognise and escalate security problems.
- Network learners who want the security vocabulary before CCNA domain 5 or CCNA Cybersecurity (200-201).

Helpful but not required: the [CCNA track](../../ccna/README.md) modules on addressing (04, 05), ACLs (13) and
network security (14).

## Official domains → modules

| Domain | Objectives | Module |
|---|---|---|
| 1.0 Essential Security Principles | 1.1 – 1.4 | [01 — Essential Security Principles](01-essential-security-principles/README.md) |
| 2.0 Basic Network Security Concepts | 2.1 – 2.5 | [02 — Basic Network Security Concepts](02-network-security-concepts/README.md) |
| 3.0 Endpoint Security Concepts | 3.1 – 3.6 | [03 — Endpoint Security Concepts](03-endpoint-security/README.md) |
| 4.0 Vulnerability Assessment and Risk Management | 4.1 – 4.4 | [04 — Vulnerability Assessment and Risk Management](04-vulnerability-and-risk-management/README.md) |
| 5.0 Incident Handling | 5.1 – 5.4 | [05 — Incident Handling](05-incident-handling/README.md) |

### Objective → module → labs (domains 1 and 2)

| Objective | Module | Fundamentals | Intermediate | Advanced |
|---|---|---|---|---|
| 1.1 Essential security principles | 01 | Lab 01-01 | Lab 01-05 | Labs 01-08, 01-10 |
| 1.2 Common threats and vulnerabilities | 01 | Lab 01-02 | Lab 01-05 | Lab 01-08 |
| 1.3 Access management principles | 01 | Lab 01-03 | Lab 01-06 | Lab 01-09 |
| 1.4 Encryption methods and applications | 01 | Lab 01-04 | Lab 01-07 | Lab 01-10 |
| 2.1 TCP/IP protocol vulnerabilities | 02 | Lab 02-01 | Lab 02-06 | Lab 02-10 |
| 2.2 Network addresses and security | 02 | Lab 02-02 | Lab 02-07 | Lab 02-11 |
| 2.3 Network infrastructure and technologies | 02 | Lab 02-03 | Lab 02-07 | Lab 02-10 |
| 2.4 Secure wireless SoHo network | 02 | Lab 02-04 | Lab 02-08 | [Lab 02-13](02-network-security-concepts/labs/ccst-lab-02-13-wireless-security-assessment/README.md) |
| 2.5 Secure access technologies | 02 | Lab 02-05 | Labs 02-07, 02-09 | Labs 02-11, 02-12 |

## Lab environment

All labs run in an **isolated home lab** that you own. One laptop or desktop with 16 GB RAM (32 GB recommended)
runs every lab in this certification.

| Component | Free option | Used for |
|---|---|---|
| Hypervisor | VirtualBox, KVM/virt-manager, Hyper-V (Windows Pro), VMware Workstation (free for personal use) | All labs |
| Network emulator | GNS3 (free), Cisco CML-Free (5 nodes), Cisco Packet Tracer (free with a NetAcad account) | Labs with routers and switches |
| Linux server | Ubuntu Server 24.04 LTS | Targets, RADIUS, web, IDS, firewall |
| Analyst / tester VM | Kali Linux (rolling) or Ubuntu Desktop with the listed tools | Captures, scans, password audits |
| Windows | Windows 11 Enterprise / Windows Server 2022 evaluation | Windows-specific steps |
| Cisco images | IOSv 15.9 / IOSvL2 (CML reference images); CML-Free substitutes IOL-XE / IOL-L2 | Router and switch steps |
| Wireless | Any SoHo Wi-Fi router you own, or Packet Tracer `WRT300N`/`HomeRouter-PT` | Domain 2.4 labs |

Default lab addressing (each lab states its own table):

| Segment | Subnet | Notes |
|---|---|---|
| LAN / users | `10.10.10.0/24` | Lab hosts |
| Servers / DMZ | `10.10.20.0/24`, `172.16.50.0/24` | Servers, DMZ |
| Management | `10.10.99.0/24` | Device management |
| Simulated Internet | `203.0.113.0/24`, `198.51.100.0/24` | RFC 5737 documentation space |
| IPv6 | `2001:db8:10::/48` | RFC 3849 documentation prefix |

> **Legal and ethics (applies to every lab):** scanning, sniffing, spoofing, flooding and password cracking are
> performed only against VMs you built for the lab, on an isolated network. Doing the same to systems you do not own
> or have written permission to test can be a crime. The only "malware" used is the EICAR test file, and every
> phishing message is a synthetic file that is never sent.

## Modules and labs

<!-- labs-table:start -->
| Topic | 1 Fundamentals | 2 Intermediate | 3 Advanced |
|---|---|---|---|
| [Module 01 — Essential Security Principles](01-essential-security-principles/README.md) | [Security vocabulary, CIA and a first hardening baseline on an Ubuntu server](01-essential-security-principles/labs/ccst-lab-01-01-cia-risk-hardening-baseline/README.md)<br>[Recognising malware and social engineering safely: EICAR detection, phishing header analysis and threat cards](01-essential-security-principles/labs/ccst-lab-01-02-malware-social-engineering-recognition/README.md)<br>[AAA basics: a first FreeRADIUS server, a Linux password policy with lockout, and TOTP MFA for SSH](01-essential-security-principles/labs/ccst-lab-01-03-aaa-radius-password-mfa-basics/README.md)<br>[Encryption and hashing with OpenSSL: digests, AES, RSA/ECC, signatures, a self-signed certificate and TLS on the wire](01-essential-security-principles/labs/ccst-lab-01-04-openssl-encryption-hashing-basics/README.md) | [Defense-in-depth for a small web server: threat model, layered controls and attack-vector tests](01-essential-security-principles/labs/ccst-lab-01-05-defense-in-depth-web-server/README.md)<br>[Centralised AAA for network devices: IOS router logins against FreeRADIUS with role-based privilege, accounting, local fallback and an MFA jump host](01-essential-security-principles/labs/ccst-lab-01-06-radius-aaa-network-devices-mfa/README.md)<br>[Two-tier PKI (offline root, issuing CA, CRL) and encryption for data in transit, at rest and in use](01-essential-security-principles/labs/ccst-lab-01-07-two-tier-pki-data-states/README.md) | [Threat simulation drill: harmless ransomware, botnet beacon, IoT exposure and insider exfiltration - detect, recover, profile the attacker](01-essential-security-principles/labs/ccst-lab-01-08-threat-simulation-drill/README.md)<br>[AAA troubleshooting: six layered faults across RADIUS ports, clients and secrets, accounting, TOTP time and a lockout loop](01-essential-security-principles/labs/ccst-lab-01-09-aaa-troubleshooting/README.md)<br>[Cryptography audit: weak vs strong TLS and SSH algorithms, password-hash cost with hashcat, cleartext protocol detection and remediation report](01-essential-security-principles/labs/ccst-lab-01-10-crypto-audit-weak-vs-strong/README.md) |
| [Module 02 — Basic Network Security Concepts](02-network-security-concepts/README.md) | [TCP/IP protocol weaknesses in a packet capture: TCP, UDP, HTTP, ARP, ICMP, DHCP and DNS, and a SYN flood with and without SYN cookies](02-network-security-concepts/labs/ccst-lab-02-01-tcpip-vulnerabilities-capture/README.md)<br>[Addresses and security: CIDR and VLSM, private vs public ranges, PAT and static NAT, dual-stack segmentation ACLs and MAC addresses](02-network-security-concepts/labs/ccst-lab-02-02-addresses-cidr-nat-segmentation/README.md)<br>[Network security architecture: three-legged nftables firewall with a DMZ, Squid forward proxy and Suricata IDS](02-network-security-concepts/labs/ccst-lab-02-03-architecture-dmz-proxy-ids/README.md)<br>[Secure SoHo wireless: admin and firmware hardening, WPA3/WPA2-AES with PMF, WPS off, guest isolation, SSID hiding and MAC filtering tested](02-network-security-concepts/labs/ccst-lab-02-04-secure-soho-wireless/README.md)<br>[ACL, firewall and VPN basics: standard and extended ACLs, a ufw host firewall and an IKEv2 site-to-site IPsec tunnel](02-network-security-concepts/labs/ccst-lab-02-05-acl-firewall-vpn-basics/README.md) | [LAN attacks and defences: rogue DHCP, starvation, ARP poisoning and MAC flooding vs DHCP snooping, DAI, port security and IP Source Guard](02-network-security-concepts/labs/ccst-lab-02-06-lan-attack-defense-snooping-dai/README.md)<br>[Segmented campus: zone VLANs, a DMZ interface, PAT and static NAT, and a zone policy matrix enforced with IPv4 and IPv6 ACLs](02-network-security-concepts/labs/ccst-lab-02-07-segmented-campus-dmz-acl-nat/README.md)<br>[Enterprise Wi-Fi: WPA2/WPA3-Enterprise with FreeRADIUS PEAP, RADIUS-assigned VLANs and an isolated WPA3-SAE guest SSID](02-network-security-concepts/labs/ccst-lab-02-08-wireless-8021x-guest-segmentation/README.md)<br>[Remote-access VPN (WireGuard split vs full tunnel) and wired NAC with 802.1X, MAB, guest VLAN and CoA](02-network-security-concepts/labs/ccst-lab-02-09-remote-access-vpn-nac/README.md) | [Inline IPS with Suricata on NFQUEUE, an OpenCanary honeypot in the DMZ, eve.json triage and false-positive tuning](02-network-security-concepts/labs/ccst-lab-02-10-ids-ips-honeypot-detection/README.md)<br>[Secure access troubleshooting: six layered faults across routing, NAT, ACL order, wildcards, stateless return traffic, IPv6 and IKEv2](02-network-security-concepts/labs/ccst-lab-02-11-secure-access-troubleshooting/README.md)<br>[Enterprise secure-access design review: zone policy, firewall rule-base audit script, VPN and NAC decision records](02-network-security-concepts/labs/ccst-lab-02-12-enterprise-access-design-review/README.md)<br>[SoHo wireless security assessment of your own AP: audit script, WPA3-SAE hardening, guest/IoT VLANs and five faults](02-network-security-concepts/labs/ccst-lab-02-13-wireless-security-assessment/README.md) |
| [Module 03 — Endpoint Security Concepts](03-endpoint-security/README.md) | [OS Security Features, Permissions and Endpoint Assessment Tools on Windows and Ubuntu](03-endpoint-security/labs/ccst-lab-03-01-os-security-features-and-assessment-tools/README.md)<br>[Updates, System Logs and Safe Malware Scanning on Windows and Ubuntu](03-endpoint-security/labs/ccst-lab-03-02-updates-logs-and-malware-scanning/README.md) | [Endpoint Policy Compliance Audit for a Regulated Clinic (Inventory, Deployment, Patching, Encryption, Backup, BYOD)](03-endpoint-security/labs/ccst-lab-03-03-endpoint-policy-compliance-audit/README.md)<br>[Central Logging, Audit Policy and Anomaly Hunting with netstat, nslookup and tcpdump](03-endpoint-security/labs/ccst-lab-03-04-central-logging-and-anomaly-hunting/README.md) | [Privilege Escalation Paths, Hardening Verification and Controlled Patch/Driver Remediation](03-endpoint-security/labs/ccst-lab-03-05-privilege-escalation-and-patch-remediation/README.md)<br>[Compromised Endpoint Triage and Malware Remediation (Benign Simulator)](03-endpoint-security/labs/ccst-lab-03-06-compromised-endpoint-triage-and-remediation/README.md) |
| [Module 04 — Vulnerability Assessment and Risk Management](04-vulnerability-and-risk-management/README.md) | [Passive and Active Reconnaissance, Port Scanning and CVE Lookup against Lab Targets](04-vulnerability-and-risk-management/labs/ccst-lab-04-01-reconnaissance-and-port-scanning/README.md)<br>[Risk Register with Data Classification and a First Backup-and-Restore Recovery Test](04-vulnerability-and-risk-management/labs/ccst-lab-04-02-risk-register-and-backup-basics/README.md) | [Automated Vulnerability Scanning with Greenbone and nmap NSE, Threat-Intel Enrichment and Secure Reporting](04-vulnerability-and-risk-management/labs/ccst-lab-04-03-automated-vulnerability-scanning-and-reporting/README.md)<br>[CVSS Scoring, IT Security Assessment from an Evidence Pack, BIA and a Timed System Recovery](04-vulnerability-and-risk-management/labs/ccst-lab-04-04-risk-assessment-cvss-and-bcp/README.md) | [End-to-End Vulnerability Management Cycle with Automated Threat-Intel Prioritisation and Compensating Controls](04-vulnerability-and-risk-management/labs/ccst-lab-04-05-vulnerability-management-cycle-and-threat-intel/README.md)<br>[Disaster Recovery Drill - Ransomware-Style File Destruction, Pull-Based Snapshots and Measured Recovery](04-vulnerability-and-risk-management/labs/ccst-lab-04-06-disaster-recovery-drill-ransomware-scenario/README.md) |
| [Module 05 — Incident Handling](05-incident-handling/README.md) | [SIEM Monitoring with Wazuh, Alert Triage and Escalation](05-incident-handling/labs/ccst-lab-05-01-siem-monitoring-and-escalation/README.md)<br>[Incident Response Policy, Plan and Procedures with Compliance Notification Duties](05-incident-handling/labs/ccst-lab-05-02-ir-plan-and-compliance-basics/README.md)<br>[Evidence Collection in Order of Volatility, Disk Imaging, Hashing and Chain of Custody](05-incident-handling/labs/ccst-lab-05-03-evidence-hashing-and-chain-of-custody/README.md) | [Packet and Log Correlation of a Lab Attack Chain with Kill Chain, ATT&CK and Diamond Model Mapping](05-incident-handling/labs/ccst-lab-05-04-packet-and-log-correlation-attack-mapping/README.md)<br>[Regulated Data Breach Tabletop Across the NIST Life Cycle with a Live Containment Inject](05-incident-handling/labs/ccst-lab-05-05-regulated-data-breach-tabletop/README.md) | [Incident Investigation - Evidence Verification, UTC Super-Timeline, Scoping and Attack Attribution](05-incident-handling/labs/ccst-lab-05-06-incident-investigation-timeline-and-attribution/README.md)<br>[SOAR-Style Playbook Automation, Wazuh Active Response and Post-Incident Review with IR Metrics](05-incident-handling/labs/ccst-lab-05-07-soar-playbook-and-post-incident-review/README.md) |

**5 topics · 42 labs.** All labs are `static-review`: statically validated in CI, not executed on an emulator. Each topic has three levels under the [3-lab rule](../../docs/conventions/STYLE-GUIDE.md#lab-rule).
<!-- labs-table:end -->

## How to study

1. Read the module README (Key Concepts) and answer its Knowledge Check without looking.
2. Do the fundamentals lab of each objective, then the intermediate, then the advanced.
3. Keep a personal glossary: every bold term in the modules is an exam keyword.
4. Practise explaining each keyword out loud in one sentence with an example — the exam is conceptual.

Back to the [security track](../README.md) · [academy home](../../README.md)
