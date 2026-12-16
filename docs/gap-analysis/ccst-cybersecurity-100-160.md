# Gap Analysis — Cisco CCST Cybersecurity (100-160)

Registry: [`certifications/ccst-cybersecurity-100-160.yaml`](../../certifications/ccst-cybersecurity-100-160.yaml) · Track: `security/` (**does not exist yet**)
Generated from `python3 tools/coverage.py --gaps ccst-cybersecurity-100-160` on 2026-12-16.

**No curriculum exists yet.** The certification was registered on 2026-12-16 as part of the new security track ([security learning path](../learning-path/SECURITY-PATH.md)); no module, lab, question or book exists for it.

The registry holds the 23 objectives of the official Cisco *CCST Cybersecurity Objective Domains* document. Cisco publishes no domain weights and no version number for this exam, so the summary has no weights. Each objective's text includes its official bullet list; the proposed modules group related objectives so that every objective is still taught and practised.

## Summary

| Metric | Value |
|---|---|
| Domains | 5 |
| Objectives | 23 |
| Topics (leaf objectives) | 23 |
| Topics with theory | 0 |
| Topics with ≥ 1 lab | 0 |
| Topics complete | 0 |
| Topics missing (no theory, no lab) | 23 |
| Labs mapped | 0 |
| **Completion** | **0.0 %** |

Domains: 1.0 Essential Security Principles; 2.0 Basic Network Security Concepts; 3.0 Endpoint Security Concepts; 4.0 Vulnerability Assessment and Risk Management; 5.0 Incident Handling.

## Lab platform

- **Linux VMs** (Ubuntu Server/Desktop) and a **Windows 11 / Windows Server evaluation** VM for operating-system security, permissions, Event Viewer, Windows Update and Defender (3.1–3.6). Reuse the Windows Server track domain where possible.
- **GNS3 or CML-Free** with IOL/IOSv and Alpine/Ubuntu hosts for TCP/IP, addressing, ACL, NAT, DMZ and VPN topics (2.1–2.5).
- **pfSense or OPNsense** (free) as the SoHo/edge firewall, IDS/IPS (Suricata) and VPN endpoint; any consumer Wi-Fi router or the pfSense captive portal for 2.4 (a physical AP is needed for real WPA2/WPA3 tests; otherwise configuration-only).
- **Wireshark, tcpdump, nmap, OpenVAS/Greenbone Community Edition** for captures, port scans and vulnerability scans (3.2, 4.1, 4.2); scan only lab hosts.
- **Security Onion** or **Wazuh** (free) as the SIEM for 3.5 and 5.1.

## Missing topics (no theory and no labs)

| Id | Official text | Proposed module |
|---|---|---|
| 1.1 | Define essential security principles: Vulnerabilities, threats, exploits, and risks; attack vectors; hardening; defense-in-depth; confidentiality, integrity, and availability (CIA); types of attackers; reasons for attacks; code of ethics | **NEW** `security/ccst-cybersecurity/01-security-principles-and-threats` |
| 1.2 | Explain common threats and vulnerabilities: Malware, ransomware, denial of service, botnets, social engineering attacks (tailgating, spear phishing, phishing, vishing, smishing, etc.), physical attacks, man in the middle, IoT vulnerabilities, insider threats, Advanced Persistent Threat (APT) | **NEW** `security/ccst-cybersecurity/01-security-principles-and-threats` |
| 1.3 | Explain access management principles: Authentication, authorization, and accounting (AAA); RADIUS; multifactor authentication (MFA); password policies | **NEW** `security/ccst-cybersecurity/02-access-management-and-cryptography` |
| 1.4 | Explain encryption methods and applications: Types of encryption, hashing, certificates, public key infrastructure (PKI); strong vs. weak encryption algorithms; states of data and appropriate encryption (data in transit, data at rest, data in use); protocols that use encryption | **NEW** `security/ccst-cybersecurity/02-access-management-and-cryptography` |
| 2.1 | Describe TCP/IP protocol vulnerabilities: TCP, UDP, HTTP, ARP, ICMP, DHCP, DNS | **NEW** `security/ccst-cybersecurity/03-tcpip-vulnerabilities-and-addressing` |
| 2.2 | Explain how network addresses impact network security: IPv4 and IPv6 addresses, MAC addresses, network segmentation, CIDR notation, NAT, public vs. private networks | **NEW** `security/ccst-cybersecurity/03-tcpip-vulnerabilities-and-addressing` |
| 2.3 | Describe network infrastructure and technologies: Network security architecture, DMZ, virtualization, cloud, honeypot, proxy server, IDS, IPS | **NEW** `security/ccst-cybersecurity/04-network-security-infrastructure` |
| 2.4 | Set up a secure wireless SoHo network: MAC address filtering, encryption standards and protocols, SSID | **NEW** `security/ccst-cybersecurity/05-secure-wireless-soho` |
| 2.5 | Implement secure access technologies: ACL, firewall, VPN, NAC | **NEW** `security/ccst-cybersecurity/04-network-security-infrastructure` |
| 3.1 | Describe operating system security concepts: Windows, macOS, and Linux; security features, including Windows Defender and host-based firewalls; CLI and PowerShell; file and directory permissions; privilege escalation | **NEW** `security/ccst-cybersecurity/06-endpoint-os-security-and-tools` |
| 3.2 | Demonstrate familiarity with appropriate endpoint tools that gather security assessment information: netstat, nslookup, tcpdump | **NEW** `security/ccst-cybersecurity/06-endpoint-os-security-and-tools` |
| 3.3 | Verify that endpoint systems meet security policies and standards: Hardware inventory (asset management), software inventory, program deployment, data backups, regulatory compliance (PCI DSS, HIPAA, GDPR), BYOD (device management, data encryption, app distribution, configuration management) | **NEW** `security/ccst-cybersecurity/07-endpoint-compliance-updates-and-malware` |
| 3.4 | Implement software and hardware updates: Windows Update, application updates, device drivers, firmware, patching | **NEW** `security/ccst-cybersecurity/07-endpoint-compliance-updates-and-malware` |
| 3.5 | Interpret system logs: Event Viewer, audit logs, system and application logs, syslog, identification of anomalies | **NEW** `security/ccst-cybersecurity/08-system-logs-and-event-monitoring` |
| 3.6 | Demonstrate familiarity with malware removal: Scanning systems, reviewing scan logs, malware remediation | **NEW** `security/ccst-cybersecurity/07-endpoint-compliance-updates-and-malware` |
| 4.1 | Explain vulnerability management: Vulnerability identification, management, and mitigation; active and passive reconnaissance; testing (port scanning, automation) | **NEW** `security/ccst-cybersecurity/09-vulnerability-and-risk-management` |
| 4.2 | Use threat intelligence techniques to identify potential network vulnerabilities: Uses and limitations of vulnerability databases; industry-standard tools used to assess vulnerabilities and make recommendations, policies, and reports; Common Vulnerabilities and Exposures (CVEs), cybersecurity reports, cybersecurity news, subscription services, and collective intelligence; ad hoc and automated threat intelligence; the importance of updating documentation and other forms of communication proactively before, during, and after cybersecurity incidents; how to secure, share and update documentation | **NEW** `security/ccst-cybersecurity/09-vulnerability-and-risk-management` |
| 4.3 | Explain risk management: Vulnerability vs. risk, ranking risks, approaches to risk management, risk mitigation strategies, levels of risk (low, medium, high, extremely high), risks associated with specific types of data and data classifications, security assessments of IT systems (information security, change management, computer operations, information assurance) | **NEW** `security/ccst-cybersecurity/09-vulnerability-and-risk-management` |
| 4.4 | Explain the importance of disaster recovery and business continuity planning: Natural and human-caused disasters, features of disaster recovery plans (DRP) and business continuity plans (BCP), backup, disaster recovery controls (detective, preventive, and corrective) | **NEW** `security/ccst-cybersecurity/10-business-continuity-and-disaster-recovery` |
| 5.1 | Monitor security events and know when escalation is required: Role of SIEM and SOAR, monitoring network data to identify security incidents (packet captures, various log file entries, etc.), identifying suspicious events as they occur | **NEW** `security/ccst-cybersecurity/08-system-logs-and-event-monitoring` |
| 5.2 | Explain digital forensics and attack attribution processes: Cyber Kill Chain, MITRE ATT&CK Matrix, and Diamond Model; Tactics, Techniques, and Procedures (TTP); sources of evidence (artifacts); evidence handling (preserving digital evidence, chain of custody) | **NEW** `security/ccst-cybersecurity/11-incident-response-forensics-and-compliance` |
| 5.3 | Explain the impact of compliance frameworks on incident handling: Compliance frameworks (GDPR, HIPAA, PCI-DSS, FERPA, FISMA), reporting and notification requirements | **NEW** `security/ccst-cybersecurity/11-incident-response-forensics-and-compliance` |
| 5.4 | Describe the elements of cybersecurity incident response: Policy, plan, and procedure elements; incident response lifecycle stages (NIST Special Publication 800-61 sections 2.3, 3.1-3.4) | **NEW** `security/ccst-cybersecurity/11-incident-response-forensics-and-compliance` |

## Proposed modules — 3 lab ideas per module

One module can cover several objectives, but the 3-lab rule is counted per topic: each lab's `objectives` must list every topic it practises, and every topic needs labs at the fundamentals, intermediate and advanced levels.

| Module | Objectives | Fundamentals | Intermediate | Advanced |
|---|---|---|---|---|
| `01-security-principles-and-threats` | 1.1, 1.2 | Map one small business network: list assets, threats, vulnerabilities and attack vectors; classify each risk with the CIA triad | Harden a default Linux server and a Windows client against the listed threats; verify with a before/after checklist | Analyse a mixed scenario (phishing, ransomware, insider, APT) from logs and e-mails; name the attacker type, motivation and the control that failed |
| `02-access-management-and-cryptography` | 1.3, 1.4 | Local AAA and password policy on IOS and Linux; hashing files with SHA-256 and verifying integrity | RADIUS authentication for device logins (FreeRADIUS or NPS) with MFA (TOTP) for SSH; build a small PKI and issue a web-server certificate | Find weak algorithms and protocols (Telnet, SSLv3/TLS 1.0, MD5) with nmap/ssl scans and fix them; verify data-at-rest encryption with BitLocker/LUKS |
| `03-tcpip-vulnerabilities-and-addressing` | 2.1, 2.2 | Capture TCP, UDP, HTTP, DNS, DHCP, ICMP and ARP in Wireshark and identify each header field that an attacker can abuse | ARP spoofing and rogue DHCP in an isolated lab, then mitigate with DHCP snooping and DAI; segment with VLANs, private addressing and NAT | IPv6 and CIDR planning exercise: find exposed hosts after a NAT/segmentation mistake and correct the design |
| `04-network-security-infrastructure` | 2.3, 2.5 | Build a three-zone design (inside, DMZ, outside) with a stateful firewall and ACLs | Add a proxy server, IDS/IPS (Suricata) and a site-to-site/remote-access VPN; place a honeypot in the DMZ | Troubleshoot five faults across ACLs, firewall rules, NAC and VPN; justify each fix against the security architecture |
| `05-secure-wireless-soho` | 2.4 | Configure a SoHo router: change admin credentials, SSID, WPA2/WPA3-Personal, disable WPS | Guest SSID isolated from the LAN, MAC filtering and its limits demonstrated | Audit a misconfigured SoHo network (open SSID, WEP/TKIP, default credentials, UPnP) and produce a remediation report |
| `06-endpoint-os-security-and-tools` | 3.1, 3.2 | File and directory permissions on Windows (NTFS) and Linux (chmod/chown); host firewall rules | Defender, PowerShell and Linux CLI security tasks; use netstat, nslookup and tcpdump to profile a host | Detect and fix a privilege-escalation path (weak service permissions, sudo misconfiguration) on Windows and Linux |
| `07-endpoint-compliance-updates-and-malware` | 3.3, 3.4, 3.6 | Hardware and software inventory with built-in tools; scheduled backups | Patch and driver/firmware update workflow with Windows Update and apt; BYOD/MDM policy checklist against PCI DSS/HIPAA/GDPR examples | Malware remediation with the EICAR test file and safe samples only: scan, review scan logs, quarantine, verify clean state |
| `08-system-logs-and-event-monitoring` | 3.5, 5.1 | Read Event Viewer and syslog; forward logs to a SIEM | Build SIEM searches and alerts for failed logons, new admin users and port scans | Triage a day of mixed logs and packet captures, decide which events are incidents and write the escalation note |
| `09-vulnerability-and-risk-management` | 4.1, 4.2, 4.3 | Passive and active reconnaissance of a lab subnet; nmap port scan | Authenticated vulnerability scan with OpenVAS/Greenbone; look up CVEs and rank findings | Risk register: rank risks (low to extremely high), choose mitigation strategies and present the report |
| `10-business-continuity-and-disaster-recovery` | 4.4 | Back up and restore a server and its configuration | Write a DRP/BCP for the lab company with RPO/RTO and detective/preventive/corrective controls | Disaster simulation: restore services after a simulated site loss and measure against the plan |
| `11-incident-response-forensics-and-compliance` | 5.2, 5.3, 5.4 | Incident response policy, plan and procedure for the lab company (NIST SP 800-61) | Map an attack to the Cyber Kill Chain, MITRE ATT&CK and the Diamond Model; collect evidence with chain of custody | Full tabletop-plus-hands-on incident: contain, eradicate, recover, notify under GDPR/HIPAA/PCI-DSS rules and write lessons learned |

## Retired or changed objectives

- Nothing in the repository teaches this certification yet, so no retired content needs to be removed.
- Re-check the official source before each module is written; the registry `source` records the URL and retrieval date.
