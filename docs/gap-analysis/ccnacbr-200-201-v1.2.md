# Gap Analysis — Cisco CCNA Cybersecurity (200-201 CCNACBR v1.2)

Registry: [`certifications/ccnacbr-200-201-v1.2.yaml`](../../certifications/ccnacbr-200-201-v1.2.yaml) · Track: `security/` (**does not exist yet**)
Generated from `python3 tools/coverage.py --gaps ccnacbr-200-201-v1.2` on 2026-12-16.

**No curriculum exists yet.** The certification was registered on 2026-12-16 as part of the new security track ([security learning path](../learning-path/SECURITY-PATH.md)); no module, lab, question or book exists for it.

The registry holds the official v1.2 exam topics (dated 02 July 2025): 5 domains, 49 objectives and 161 leaf topics. Cisco renamed CyberOps Associate (200-201 CBROPS) to CCNA Cybersecurity (200-201 CCNACBR); the exam number stays 200-201. The official document lists the sub-items of objective 3.6 as 3.7.a–c (there is no objective 3.7); the registry keeps those ids as published.

## Summary

| Metric | Value |
|---|---|
| Domains | 5 |
| Objectives | 49 |
| Topics (leaf objectives) | 161 |
| Topics with theory | 0 |
| Topics with ≥ 1 lab | 0 |
| Topics complete | 0 |
| Topics missing (no theory, no lab) | 161 |
| Labs mapped | 0 |
| **Completion** | **0.0 %** |

Domains: 1.0 Security Concepts (20%); 2.0 Security Monitoring (25%); 3.0 Host-Based Analysis (20%); 4.0 Network Intrusion Analysis (20%); 5.0 Security Policies and Procedures (15%).

## Lab platform

- **Security Onion** (free) as the SOC platform: Suricata IDS alerts, Zeek transaction logs, full packet capture, Elastic/Kibana searches (2.x, 4.x).
- **Wireshark and tcpdump** with lab-generated PCAPs; only use public PCAP collections whose licence allows reuse, and record the source in each lab.
- **Splunk Free/Developer licence** or **Elastic** for SIEM searches; **Shuffle** or **TheHive/Cortex** (free) for SOAR and case handling (1.2.d, 3.5).
- **Windows 11 / Windows Server evaluation** and **Ubuntu** hosts for host-based analysis (Sysmon, Event Viewer, auditd), reusing the Windows Server track.
- **CAPE Sandbox** (self-hosted, isolated) or a public sandbox report for 3.6/3.7.x; never detonate real malware outside an isolated, offline network.
- **GNS3/CML-Free** with IOL and a FortiGate/pfSense firewall for ACL, NAT, tunnelling and NetFlow data (2.2, 2.3, 4.1.f).

## Missing topics (no theory and no labs)

| Id | Official text | Proposed module |
|---|---|---|
| 1.1 | Describe the CIA triad | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.2.a (1.2) | Network, endpoint, and application security systems | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.2.b (1.2) | Agentless and agent-based protections | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.2.c (1.2) | Legacy antivirus and antimalware | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.2.d (1.2) | SIEM, SOAR, and log management | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.2.e (1.2) | Container and virtual environments | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.2.f (1.2) | Cloud security deployments | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.a (1.3) | Threat intelligence (TI) | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.b (1.3) | Threat hunting | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.c (1.3) | Malware analysis | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.d (1.3) | Threat actor | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.e (1.3) | Run book automation (RBA) | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.f (1.3) | Reverse engineering | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.g (1.3) | Sliding window anomaly detection | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.h (1.3) | Threat modeling | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.3.i (1.3) | DevSecOps | **NEW** `security/ccna-cybersecurity/01-security-concepts-and-deployments` |
| 1.4.a (1.4) | Risk (risk scoring/risk weighting, risk reduction, risk assessment) | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.4.b (1.4) | Threat | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.4.c (1.4) | Vulnerability | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.4.d (1.4) | Exploit | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.5 | Describe the principles of the defense-in-depth strategy | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.a (1.6) | Discretionary access control | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.b (1.6) | Mandatory access control | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.c (1.6) | Nondiscretionary access control | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.d (1.6) | Authentication, authorization, accounting | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.e (1.6) | Rule-based access control | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.f (1.6) | Time-based access control | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.g (1.6) | Role-based access control | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.6.h (1.6) | Attribute-based access control | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.7.a (1.7) | Attack vector | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.7.b (1.7) | Attack complexity | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.7.c (1.7) | Privileges required | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.7.d (1.7) | User interaction | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.7.e (1.7) | Scope | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.7.f (1.7) | Temporal metrics | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.7.g (1.7) | Environmental metrics | **NEW** `security/ccna-cybersecurity/02-risk-access-control-and-cvss` |
| 1.8 | Identify the challenges of data visibility (network, host, and cloud) in detection | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 1.9 | Identify potential data loss from traffic profiles | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 1.10 | Interpret the 5-tuple approach to isolate a compromised host in a grouped set of logs | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 1.11 | Compare rule-based detection vs. behavioral and statistical detection | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.1 | Compare attack surface and vulnerability | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.2.a (2.2) | TCP dump | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.2.b (2.2) | NetFlow | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.2.c (2.2) | Next-gen firewall | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.2.d (2.2) | Traditional stateful firewall | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.2.e (2.2) | Application visibility and control | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.2.f (2.2) | Web content filtering | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.2.g (2.2) | Email content filtering | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.3.a (2.3) | Access control list | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.3.b (2.3) | NAT/PAT | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.3.c (2.3) | Tunneling | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.3.d (2.3) | TOR | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.3.e (2.3) | Encryption | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.3.f (2.3) | P2P | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.3.g (2.3) | Encapsulation | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.3.h (2.3) | Load balancing | **NEW** `security/ccna-cybersecurity/03-data-visibility-and-detection` |
| 2.4.a (2.4) | Full packet capture | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.4.b (2.4) | Session data | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.4.c (2.4) | Transaction data | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.4.d (2.4) | Statistical data | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.4.e (2.4) | Metadata | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.4.f (2.4) | Alert data | **NEW** `security/ccna-cybersecurity/04-monitoring-data-sources` |
| 2.5 | Describe network attacks, such as protocol-based, denial of service, distributed denial of service, and man-in-the-middle | **NEW** `security/ccna-cybersecurity/05-attacks-and-evasion` |
| 2.6 | Describe web application attacks, such as SQL injection, command injections, and cross-site scripting | **NEW** `security/ccna-cybersecurity/05-attacks-and-evasion` |
| 2.7 | Describe social engineering attacks (manual and generative AI) | **NEW** `security/ccna-cybersecurity/05-attacks-and-evasion` |
| 2.8 | Describe endpoint-based attacks, such as buffer overflows, command and control (C2), malware, and ransomware | **NEW** `security/ccna-cybersecurity/05-attacks-and-evasion` |
| 2.9 | Describe evasion and obfuscation techniques, such as tunneling, encryption, and proxies | **NEW** `security/ccna-cybersecurity/05-attacks-and-evasion` |
| 2.10 | Describe the impact of certificates on security (includes PKI, public/private crossing the network, asymmetric/symmetric) | **NEW** `security/ccna-cybersecurity/06-pki-and-certificates` |
| 2.11.a (2.11) | Cipher-suite | **NEW** `security/ccna-cybersecurity/06-pki-and-certificates` |
| 2.11.b (2.11) | X.509 certificates | **NEW** `security/ccna-cybersecurity/06-pki-and-certificates` |
| 2.11.c (2.11) | Key exchange | **NEW** `security/ccna-cybersecurity/06-pki-and-certificates` |
| 2.11.d (2.11) | Protocol version | **NEW** `security/ccna-cybersecurity/06-pki-and-certificates` |
| 2.11.e (2.11) | PKCS | **NEW** `security/ccna-cybersecurity/06-pki-and-certificates` |
| 3.1.a (3.1) | Host-based intrusion detection | **NEW** `security/ccna-cybersecurity/07-endpoint-and-os-analysis` |
| 3.1.b (3.1) | Antimalware and antivirus | **NEW** `security/ccna-cybersecurity/07-endpoint-and-os-analysis` |
| 3.1.c (3.1) | Host-based firewall | **NEW** `security/ccna-cybersecurity/07-endpoint-and-os-analysis` |
| 3.2 | Identify components of an operating system (such as Windows and Linux) in a given scenario | **NEW** `security/ccna-cybersecurity/07-endpoint-and-os-analysis` |
| 3.3.a (3.3) | Assets | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.3.b (3.3) | Threat actor | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.3.c (3.3) | Indicators of compromise | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.3.d (3.3) | Indicators of attack | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.3.e (3.3) | Chain of custody | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.4.a (3.4) | Best evidence | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.4.b (3.4) | Corroborative evidence | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.4.c (3.4) | Indirect evidence | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.5 | Interpret operating system, SIEM, SOAR platform, application, or command line logs to identify an event | **NEW** `security/ccna-cybersecurity/07-endpoint-and-os-analysis` |
| 3.7.a (3.6) | Hashes | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.7.b (3.6) | URLs | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 3.7.c (3.6) | Systems, events, and networking | **NEW** `security/ccna-cybersecurity/08-evidence-attribution-and-malware-analysis` |
| 4.1.a (4.1) | IDS/IPS | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.1.b (4.1) | Firewall | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.1.c (4.1) | Network application control | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.1.d (4.1) | Proxy logs | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.1.e (4.1) | Antivirus | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.1.f (4.1) | Transaction data (NetFlow) | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.2.a (4.2) | False positive | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.2.b (4.2) | False negative | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.2.c (4.2) | True positive | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.2.d (4.2) | True negative | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.2.e (4.2) | Benign | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.3 | Compare deep packet inspection with packet filtering and stateful firewall operation | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.4 | Compare inline traffic interrogation and taps or traffic monitoring | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.5 | Compare the characteristics of data obtained from taps or traffic monitoring and transactional data (NetFlow) in the analysis of network traffic | **NEW** `security/ccna-cybersecurity/09-network-intrusion-analysis` |
| 4.6 | Extract files from a TCP stream when given a PCAP file and Wireshark | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.7.a (4.7) | Source address | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.7.b (4.7) | Destination address | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.7.c (4.7) | Source port | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.7.d (4.7) | Destination port | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.7.e (4.7) | Protocols | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.7.f (4.7) | Payloads | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.a (4.8) | Ethernet frame | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.b (4.8) | IPv4 | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.c (4.8) | IPv6 | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.d (4.8) | TCP | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.e (4.8) | UDP | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.f (4.8) | ICMP | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.g (4.8) | DNS | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.h (4.8) | SMTP/POP3/IMAP | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.i (4.8) | HTTP/HTTPS/HTTP2 | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.8.j (4.8) | ARP | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.9.a (4.9) | IP address (source / destination) | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.9.b (4.9) | Client and server port identity | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.9.c (4.9) | Process (file or registry) | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.9.d (4.9) | System (API calls) | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.9.e (4.9) | Hashes | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.9.f (4.9) | URI / URL | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 4.10 | Interpret basic regular expressions | **NEW** `security/ccna-cybersecurity/10-pcap-and-protocol-analysis` |
| 5.1.a (5.1) | Asset management | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.1.b (5.1) | Configuration management | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.1.c (5.1) | Mobile device management | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.1.d (5.1) | Patch management | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.1.e (5.1) | Vulnerability management | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.2 | Describe the elements in an incident response plan as stated in NIST.SP800-61 | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.3 | Apply the incident handling process such as NIST.SP800-61 to an event | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.4.a (5.4) | Preparation | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.4.b (5.4) | Detection and analysis | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.4.c (5.4) | Containment, eradication, and recovery | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.4.d (5.4) | Post-incident analysis (lessons learned) | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.5.a (5.5) | Preparation | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.5.b (5.5) | Detection and analysis | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.5.c (5.5) | Containment, eradication, and recovery | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.5.d (5.5) | Post-incident analysis (lessons learned) | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.6.a (5.6) | Evidence collection order | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.6.b (5.6) | Data integrity | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.6.c (5.6) | Data preservation | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.6.d (5.6) | Volatile data collection | **NEW** `security/ccna-cybersecurity/11-incident-response-nist` |
| 5.7.a (5.7) | Total throughput | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.7.b (5.7) | Session duration | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.7.c (5.7) | Ports used | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.7.d (5.7) | Critical asset address space | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.8.a (5.8) | Listening ports | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.8.b (5.8) | Logged in users/service accounts | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.8.c (5.8) | Running processes | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.8.d (5.8) | Running tasks | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.8.e (5.8) | Applications | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.9.a (5.9) | PII | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.9.b (5.9) | PSI | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.9.c (5.9) | PHI | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.9.d (5.9) | Intellectual property | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.10 | Classify intrusion events into categories as defined by security models, such as Cyber Kill Chain Model and Diamond Model of Intrusion | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |
| 5.11 | Describe the relationship of SOC metrics to scope analysis (time to detect, time to contain, time to respond, time to control) | **NEW** `security/ccna-cybersecurity/12-profiling-protected-data-and-models` |

## Proposed modules — 3 lab ideas per module

One module can cover several objectives, but the 3-lab rule is counted per topic: each lab's `objectives` must list every topic it practises, and every topic needs labs at the fundamentals, intermediate and advanced levels.

| Module | Objectives | Fundamentals | Intermediate | Advanced |
|---|---|---|---|---|
| `01-security-concepts-and-deployments` | 1.1, 1.2, 1.3 | CIA triad and security deployment inventory of the lab SOC (network, endpoint, application, agent vs agentless, SIEM/SOAR, containers, cloud) | Write threat-intelligence and threat-hunting hypotheses and run them as searches in the SIEM; a simple run book automation in SOAR | Threat-model a small web application, apply DevSecOps checks and present findings with sliding-window anomaly detection on its logs |
| `02-risk-access-control-and-cvss` | 1.4, 1.5, 1.6, 1.7 | Classify risk, threat, vulnerability and exploit for given cases; defense-in-depth layers of the lab | Implement DAC, MAC (SELinux), RBAC, rule-based and time-based access in Linux/Windows/AD and AAA on a router | Score five published CVEs with the CVSS calculator (base, temporal, environmental) and defend the ranking |
| `03-data-visibility-and-detection` | 1.8, 1.9, 1.10, 1.11, 2.3 | Show how ACLs, NAT/PAT, tunnelling, TOR, encryption, P2P, encapsulation and load balancing hide data from a sensor | Use the 5-tuple to isolate a compromised host in grouped logs; spot data loss in traffic profiles | Compare rule-based (Suricata) and behavioural/statistical detection on the same traffic and tune both |
| `04-monitoring-data-sources` | 2.1, 2.2, 2.4 | Identify the data from tcpdump, NetFlow, NGFW, stateful firewall, AVC, web and e-mail filtering | Use full packet capture, session, transaction, statistical, metadata and alert data for one investigation | Attack surface versus vulnerability review of the lab network with all data types combined |
| `05-attacks-and-evasion` | 2.5, 2.6, 2.7, 2.8, 2.9 | Generate and recognise protocol, DoS and MITM attacks in an isolated lab | Web attacks (SQL injection, command injection, XSS) against a deliberately vulnerable app (DVWA/Juice Shop) and their logs | Endpoint attacks, C2 and evasion (tunnelling, encryption, proxies): detect them with the SOC tools; social-engineering (manual and generative AI) case analysis |
| `06-pki-and-certificates` | 2.10, 2.11 | Inspect X.509 certificates, cipher suites and protocol versions with openssl and Wireshark | Build a two-tier PKI and observe the key exchange and PKCS formats | Troubleshoot certificate failures and decide what a TLS-inspecting firewall can and cannot see |
| `07-endpoint-and-os-analysis` | 3.1, 3.2, 3.5 | Host-based IDS, antimalware and host firewall functions with rules and signatures | Windows and Linux OS components (processes, services, registry, file system) in a given scenario | Interpret OS, SIEM, SOAR, application and command-line logs to reconstruct an event |
| `08-evidence-attribution-and-malware-analysis` | 3.3, 3.4, 3.6 | Classify evidence (best, corroborative, indirect) from provided logs | Attribution: assets, threat actor, IoCs, IoAs and chain of custody for one incident | Interpret a sandbox report: hashes, URLs, systems, events and networking |
| `09-network-intrusion-analysis` | 4.1, 4.2, 4.3, 4.4, 4.5 | Map events to IDS/IPS, firewall, application control, proxy, antivirus and NetFlow sources | True/false positive/negative and benign classification of a set of alerts | Compare DPI, packet filtering and stateful inspection; inline versus TAP monitoring and NetFlow versus full capture in the same incident |
| `10-pcap-and-protocol-analysis` | 4.6, 4.7, 4.8, 4.9, 4.10 | Read Ethernet, IPv4/IPv6, TCP/UDP, ICMP, ARP, DNS, SMTP/POP3/IMAP and HTTP/2 headers in Wireshark | Extract files from a TCP stream and identify the key elements of an intrusion from a PCAP | Identify an alert from artifact elements (IP, ports, process, API calls, hashes, URIs) and write regular expressions to hunt for them |
| `11-incident-response-nist` | 5.2, 5.3, 5.4, 5.5, 5.6 | Elements of an incident response plan (NIST SP 800-61) for the lab company | Apply the incident handling process and map stakeholders to each phase (including CMMC) | Forensic collection by order of volatility with integrity and preservation (NIST SP 800-86) |
| `12-profiling-protected-data-and-models` | 5.1, 5.7, 5.8, 5.9, 5.10, 5.11 | Asset, configuration, mobile device, patch and vulnerability management in the lab | Network and server profiling (throughput, sessions, ports, users, processes); identify PII, PSI, PHI and IP | Classify intrusion events with the Cyber Kill Chain and the Diamond Model and compute SOC metrics (time to detect, contain, respond, control) |

## Retired or changed objectives

- Nothing in the repository teaches this certification yet, so no retired content needs to be removed.
- Re-check the official source before each module is written; the registry `source` records the URL and retrieval date.
