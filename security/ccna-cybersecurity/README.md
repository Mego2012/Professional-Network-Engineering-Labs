# Cisco CCNA Cybersecurity (200-201 CCNACBR v1.2)

**Scope:** Exam — Cisco CCNA Cybersecurity, exam 200-201 CCNACBR, *Understanding Cisco Cybersecurity Operations
Fundamentals* v1.2 (formerly CyberOps Associate, 200-201 CBROPS).

CCNA Cybersecurity is the second step of the [security track](../README.md). Where
[CCST Cybersecurity](../ccst-cybersecurity/README.md) teaches the vocabulary, this certification teaches the work of
a **junior Security Operations Center (SOC) analyst**: knowing where telemetry comes from and what it cannot see,
reading packet captures, flow records, host and SIEM logs, interpreting sandbox reports, mapping events to attack
models, and running the incident-handling process.

> **Exam facts (from the registry, [ccnacbr-200-201-v1.2.yaml](../../certifications/ccnacbr-200-201-v1.2.yaml)):**
> objective wording and domain weights come from Cisco's official exam topics document for 200-201 v1.2 dated
> 02 July 2025. The Cisco exam page names the exam *200-201 CCNACBR*, gives a duration of 120 minutes and says it
> earns CCNA Cybersecurity. Cisco does not publish the question count or passing score, so none are quoted here.
> The official document numbers the sub-items of objective 3.6 as 3.7.a–3.7.c; this repository keeps those ids.
> Check the [official exam page](https://www.cisco.com/site/us/en/learn/training-certifications/exams/cbrops.html)
> before you book.

## Who this is for

- Learners who finished CCST Cybersecurity, or who already know the CIA triad, AAA, malware types and basic
  cryptography.
- Help-desk, NOC and system administrators moving into a SOC (tier 1 / tier 2 analyst) role.
- Network engineers who want to read the security data their devices produce.

Recommended before you start: [CCNA](../../ccna/README.md) addressing, TCP/UDP and ACL modules; comfort with the Linux
command line; basic Python is helpful for the scripted labs.

## Official domains → modules

| Domain | Weight | Objectives | Module |
|---|---|---|---|
| 1.0 Security Concepts | 20 % | 1.1 – 1.11 | [01 — Security Concepts](01-security-concepts/README.md) |
| 2.0 Security Monitoring | 25 % | 2.1 – 2.11 | [02 — Security Monitoring](02-security-monitoring/README.md) |
| 3.0 Host-Based Analysis | 20 % | 3.1 – 3.6 (sub-items 3.7.a–c) | [03 — Host-Based Analysis](03-host-based-analysis/README.md) |
| 4.0 Network Intrusion Analysis | 20 % | 4.1 – 4.10 | [04 — Network Intrusion Analysis](04-network-intrusion-analysis/README.md) |
| 5.0 Security Policies and Procedures | 15 % | 5.1 – 5.11 | [05 — Security Policies and Procedures](05-security-policies-and-procedures/README.md) |

### Objective → module

Each module's *Exam Mapping* table lists, per topic, the theory section and the fundamentals, intermediate and
advanced labs that practise it.

| Objective | Module |
|---|---|
| 1.1 Describe the CIA triad | 01 |
| 1.2 Compare security deployments (1.2.a–f) | 01 |
| 1.3 Describe security terms (1.3.a–i) | 01 |
| 1.4 Compare security concepts: risk, threat, vulnerability, exploit (1.4.a–d) | 01 |
| 1.5 Describe the principles of the defense-in-depth strategy | 01 |
| 1.6 Compare access control models (1.6.a–h) | 01 |
| 1.7 Describe terms as defined in CVSS (1.7.a–g) | 01 |
| 1.8 Identify the challenges of data visibility (network, host, and cloud) in detection | 01 |
| 1.9 Identify potential data loss from traffic profiles | 01 |
| 1.10 Interpret the 5-tuple approach to isolate a compromised host in a grouped set of logs | 01 |
| 1.11 Compare rule-based detection vs. behavioral and statistical detection | 01 |
| 2.1 Compare attack surface and vulnerability | 02 |
| 2.2 Identify the types of data provided by monitoring technologies (2.2.a–g) | 02 |
| 2.3 Describe the impact of technologies on data visibility (2.3.a–h) | 02 |
| 2.4 Describe the uses of data types in security monitoring (2.4.a–f) | 02 |
| 2.5 Describe network attacks (protocol-based, DoS, DDoS, man-in-the-middle) | 02 |
| 2.6 Describe web application attacks (SQL injection, command injection, XSS) | 02 |
| 2.7 Describe social engineering attacks (manual and generative AI) | 02 |
| 2.8 Describe endpoint-based attacks (buffer overflows, C2, malware, ransomware) | 02 |
| 2.9 Describe evasion and obfuscation techniques (tunneling, encryption, proxies) | 02 |
| 2.10 Describe the impact of certificates on security | 02 |
| 2.11 Identify the certificate components in a given scenario (2.11.a–e) | 02 |
| 3.1 Describe endpoint technologies for security monitoring (3.1.a–c) | 03 |
| 3.2 Identify components of an operating system (Windows and Linux) | 03 |
| 3.3 Describe the role of attribution in an investigation (3.3.a–e) | 03 |
| 3.4 Identify type of evidence used based on provided logs (3.4.a–c) | 03 |
| 3.5 Interpret OS, SIEM, SOAR, application or command-line logs to identify an event | 03 |
| 3.6 Interpret the output report of malware analysis tools (3.7.a–c) | 03 |
| 4.1 Map the provided events to source technologies (4.1.a–f) | 04 |
| 4.2 Compare impact and no impact (4.2.a–e) | 04 |
| 4.3 Compare deep packet inspection with packet filtering and stateful firewall operation | 04 |
| 4.4 Compare inline traffic interrogation and taps or traffic monitoring | 04 |
| 4.5 Compare data from taps or traffic monitoring and transactional data (NetFlow) | 04 |
| 4.6 Extract files from a TCP stream when given a PCAP file and Wireshark | 04 |
| 4.7 Identify key elements in an intrusion from a given PCAP file (4.7.a–f) | 04 |
| 4.8 Interpret the fields in protocol headers as related to intrusion analysis (4.8.a–j) | 04 |
| 4.9 Interpret common artifact elements from an event to identify an alert (4.9.a–f) | 04 |
| 4.10 Interpret basic regular expressions | 04 |
| 5.1 Describe management concepts (5.1.a–e) | 05 |
| 5.2 Describe the elements in an incident response plan (NIST SP 800-61) | 05 |
| 5.3 Apply the incident handling process (NIST SP 800-61) to an event | 05 |
| 5.4 Map elements to the steps of analysis (NIST SP 800-61) (5.4.a–d) | 05 |
| 5.5 Map the organization stakeholders against the NIST IR categories (5.5.a–d) | 05 |
| 5.6 Describe concepts as documented in NIST SP 800-86 (5.6.a–d) | 05 |
| 5.7 Identify elements used for network profiling (5.7.a–d) | 05 |
| 5.8 Identify elements used for server profiling (5.8.a–e) | 05 |
| 5.9 Identify protected data in a network (5.9.a–d) | 05 |
| 5.10 Classify intrusion events into categories (Cyber Kill Chain, Diamond Model) | 05 |
| 5.11 Describe the relationship of SOC metrics to scope analysis | 05 |

Objective wording above is shortened; the registry file holds the exact official text.

## Lab environment

All labs run in an **isolated analyst lab that you own**. One laptop or desktop with 16 GB RAM runs most labs;
32 GB is recommended for the labs that add a SIEM (Wazuh or Security Onion) next to Windows and Linux VMs. Many
domain 1 labs need only a Linux analyst VM with Python, because they analyse data that a lab script generates.

| Component | Free option | Used for |
|---|---|---|
| Hypervisor | VirtualBox, KVM/virt-manager, Hyper-V (Windows Pro), VMware Workstation (free for personal use) | All VM-based labs |
| Network emulator | GNS3 (free), Cisco CML-Free (5 nodes), Cisco Packet Tracer (free with a NetAcad account) | Labs with routers and switches |
| Analyst VM | Ubuntu Desktop 24.04 LTS or Kali Linux with Wireshark/tshark, Zeek, Python 3 (`scapy`, `yara-python` from PyPI), CyberChef (offline HTML) | Packet and log analysis, scripted labs |
| Network sensor / SIEM | Security Onion 2.4 (Zeek + Suricata + Elastic), or Wazuh 4.x all-in-one, or Zeek + Suricata on Ubuntu | Monitoring, alerting, hunting |
| Linux server | Ubuntu Server 24.04 LTS (auditd, journald, rsyslog, FreeRADIUS, nftables, AppArmor) | Targets, log sources, AAA |
| Windows | Windows 11 Enterprise / Windows Server 2022 evaluation with Sysmon | Host-based analysis |
| Cisco images | IOSv 15.9 / IOSvL2 (CML reference images); CML-Free substitutes IOL-XE / IOL-L2 | Router steps (AAA, ACLs, NetFlow, NAT logs) |
| Containers | Docker Engine or Podman | DevSecOps and container labs |

Default lab addressing (each lab states its own table):

| Segment | Subnet | Notes |
|---|---|---|
| Users | `10.0.10.0/24` | Workstations (DHCP `.100–.199`) |
| Servers | `10.0.100.0/24` | Web, file, AAA, log servers |
| SOC / sensors | `10.0.50.0/24` | SIEM, sensor management interfaces |
| Management | `10.0.99.0/24` | Device management |
| Edge public address / simulated Internet | `203.0.113.0/24`, `198.51.100.0/24`, `192.0.2.0/24` | RFC 5737 documentation space |
| IPv6 | `2001:db8::/32` | RFC 3849 documentation prefix |
| Names | `corp.example.com`, `lab.example.com`, `*.example.net` | RFC 2606 reserved names |

> **Legal and ethics (applies to every lab):** scanning, sniffing, spoofing, password attacks and traffic
> generation are performed only against VMs you built for the lab, on an isolated network. Doing the same to systems
> you do not own or have written permission to test can be a crime. Packet captures are generated **synthetically**
> by lab scripts with documentation addresses — no third-party captures are shipped. The only anti-malware test
> artefact is the **EICAR** test file; every other "suspicious" sample is an inert, lab-written program or text file.

## Modules and labs

<!-- labs-table:start -->
<!-- labs-table:end -->

## How to study

1. Read the module's Key Concepts and answer its Knowledge Check without looking.
2. For each objective, do the fundamentals lab, then the intermediate, then the advanced one; the advanced labs are
   multi-fault investigations with an answer key.
3. Keep an analyst notebook: for each lab, the question you were asked, the evidence you used, and the conclusion.
   The exam asks you to interpret data, not to recite definitions.
4. Practise with the question bank for this certification in [`questions/`](../../questions/) once each module
   is done.

Back to the [security track](../README.md) · [academy home](../../README.md)
