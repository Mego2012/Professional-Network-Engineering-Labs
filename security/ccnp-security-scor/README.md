# Cisco CCNP Security Core (350-701 SCOR v2.0)

**Scope:** Exam — Cisco 350-701 SCOR v2.0, *Implementing and Operating Cisco Security Core Technologies*.

SCOR is the fourth step of the [security track](../README.md) and the point where you stop describing security
controls and start **building, operating and troubleshooting** them on Cisco platforms: VPNs on IOS XE and Cisco
Secure Firewall (FTD), infrastructure hardening and AAA, secure management planes, cloud and workload security,
Secure Service Edge, endpoint protection, and network access control with ISE. It is the core exam of CCNP Security
and the qualifying exam for CCIE Security.

> **Exam facts (from the registry, [scor-350-701-v2.0.yaml](../../certifications/scor-350-701-v2.0.yaml)):** the
> objective wording and domain weights come from Cisco's official *350-701 SCOR v2.0* exam topics document (Cisco
> Public, dated 2026-01-21, retrieved 2026-12-16). Cisco's exam page states a duration of 120 minutes. Passing SCOR
> earns *Cisco Certified Specialist – Security Core*, counts as the core exam of CCNP Security and qualifies you for
> the CCIE Security lab. Cisco does not publish the question count or the passing score, so none are quoted here.
> Confirm the current version on Cisco's exam page before you book.

## Who this is for

- Network engineers who hold CCNA (or have equivalent skills) and now own firewalls, VPNs, AAA and NAC.
- Security administrators who finished [Security+](../comptia-security-plus/README.md) or
  [CCNA Cybersecurity](../ccna-cybersecurity/README.md) and need vendor-level implementation depth.
- Engineers preparing for the CCIE Security lab, for which SCOR is the qualifying exam.

**Before you start:** CCNA routing/switching and ACLs, comfort with the Linux shell, basic Python (reading a
`requests` script), and IPsec basics from [ENARSI 07 — VPN Technologies](../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md)
and [ENCOR 14 — Network Security](../../ccnp-enterprise/encor/14-network-security/README.md).

## Official domains → modules

| Domain | Weight | Objectives | Module |
|---|---|---|---|
| 1.0 Security Concepts | 20 % | 1.1 – 1.10 | [01 — Security Concepts](01-security-concepts/README.md) |
| 2.0 Network Security | 25 % | 2.1 – 2.10 | [02 — Network Security](02-network-security/README.md) |
| 3.0 Cloud Security | 15 % | 3.1 – 3.7 | [03 — Cloud Security](03-cloud-security/README.md) |
| 4.0 Secure Service Edge | 10 % | 4.1 – 4.5 | [04 — Secure Service Edge](04-secure-service-edge/README.md) |
| 5.0 Endpoint Protection and Detection | 15 % | 5.1 – 5.7 | [05 — Endpoint Protection and Detection](05-endpoint-protection-and-detection/README.md) |
| 6.0 Network Access, Visibility, and Enforcement | 15 % | 6.1 – 6.8 | [06 — Network Access, Visibility and Enforcement](06-network-access-visibility-enforcement/README.md) |

### Objective → module

Objective wording is shortened; the registry file holds the exact official text. Each module's *Exam Mapping* table
lists, per objective, the theory section and the fundamentals, intermediate and advanced labs that practise it.

| Objective | Module |
|---|---|
| 1.1 Attack threats against on-premises, hybrid and cloud environments (incl. PQC and AI) | 01 |
| 1.2 Vulnerabilities and exploits; CVE and CVSS prioritisation | 01 |
| 1.3 Vulnerabilities in AI/LLM models | 01 |
| 1.4 Controls against phishing and social engineering | 01 |
| 1.5 Cryptography components (hashing, PKI, TLS, QUIC, MASQUE, IPsec, NAT-T, PQC) | 01 |
| 1.6 Site-to-site and remote-access VPN deployment types (VTI, IPsec, SSL VPN, DMVPN, FlexVPN, GETVPN) | 01 |
| 1.7 Security intelligence authoring, sharing and consumption | 01 |
| 1.8 Zero trust architecture | 01 |
| 1.9 Defense in depth (Cisco SAFE) | 01 |
| 1.10 Interpret Python scripts that call security appliance APIs | 01 |
| 2.1 Network security solutions that provide intrusion prevention and firewall | 02 |
| 2.2 Security monitoring and telemetry technologies | 02 |
| 2.3 Configure network infrastructure security (segmentation, L2 security, DHCP snooping, DAI, storm control) | 02 |
| 2.4 Select management options (single vs multi-device, in-band vs out-of-band, Security Cloud Control) | 02 |
| 2.5 CIS benchmarks for hardening FTD and IOS XE | 02 |
| 2.6 Troubleshoot AAA (TACACS+ and RADIUS) | 02 |
| 2.7 Configure secure network management (SNMPv3, NETCONF, RESTCONF, APIs, secure syslog, authenticated NTP) | 02 |
| 2.8 Implement access control, AVC, URL filtering, malware protection and IPS on FTD | 02 |
| 2.9 Configure site-to-site and remote-access VPN on FTD and Secure Client | 02 |
| 2.10 Troubleshoot VPN tunnel establishment on FTD | 02 |
| 3.1 Cloud shared responsibility models | 03 |
| 3.2 Cloud security capabilities, deployment models, frameworks and policy management | 03 |
| 3.3 Cloud security solutions (public/private/hybrid/community; SaaS/PaaS/IaaS; CASB) | 03 |
| 3.4 Network, application and data security in the cloud (Multicloud Defense, Secure Workload) | 03 |
| 3.5 Configure Splunk to ingest cloud logging and monitoring data | 03 |
| 3.6 Application and workload security, including eBPF | 03 |
| 3.7 DevSecOps (IaC security, CI/CD, container orchestration, secure SDLC) | 03 |
| 4.1 – 4.5 SSE/SASE, Secure Access SIA and SPA, DLP and AI guardrails, Investigate | 04 |
| 5.1 – 5.7 EPP/EDR, MDM, posture, Secure Client, Secure Endpoint, Email Threat Defense | 05 |
| 6.1 – 6.8 Identity and NAC, 802.1X/MAB with ISE, CoA, exfiltration, XDR/SIEM/SOAR, Duo, Splunk | 06 |

## Lab environment

Every lab is built so that it can be done **for free**, while still teaching the Cisco configuration the exam
expects. Each lab therefore has two paths:

1. **Cisco path.** IOS XE / IOS configuration you can run on legally obtained images in GNS3 or Cisco Modeling Labs
   (CML), plus the Cisco Secure Firewall / ISE / cloud-console steps written as GUI paths and CLI that you can run on
   an evaluation licence or a Cisco-hosted lab. Cisco syntax that could not be executed while writing is labelled
   *static review*.
2. **Open-source path.** A fully runnable equivalent on Ubuntu: strongSwan (IPsec/IKEv2), nftables and Suricata
   (firewall/IPS), FreeRADIUS and tac_plus-ng (AAA), Keycloak (OIDC/SAML), nfdump/softflowd/Zeek (telemetry),
   rsyslog with TLS, chrony with NTS/symmetric keys, Splunk Free or a local HEC mock, Trivy/Checkov-style IaC
   checks, bpftrace (eBPF). The open-source path proves the same concept and lets you troubleshoot the same faults.

| Component | How to get it legally | Used in |
|---|---|---|
| GNS3 / CML | GNS3 is free; CML-Free is limited to five nodes; CML Personal is a paid subscription that includes reference images | All router/switch labs |
| IOSv 15.9, IOSvL2, Catalyst 8000V (or CSR1000v) | CML reference images, or images obtained through a Cisco service contract. **Never use images from unofficial sources.** CML-Free can substitute IOL-XE / IOL-L2 | VPN, AAA, CoPP, uRPF, L2 security, SNMPv3, NETCONF/RESTCONF |
| Cisco Secure Firewall Threat Defense Virtual (FTDv) and Management Center Virtual (FMCv) | Downloaded with a Cisco account that has software-download rights; both run in **evaluation mode** for a limited period without a Smart Licensing token, or use a Cisco-hosted lab (dCloud) | Domain 2 firewall, IPS and VPN labs (optional parts) |
| Cisco ISE | 90-day evaluation licence built into a fresh ISE install (needs download rights), or dCloud | AAA and NAC parts (optional) |
| Splunk Enterprise | Free trial that can convert to the Splunk Free licence (single instance, daily ingest limit) | Domain 3 Splunk labs; a local HEC mock is provided for offline work |
| Cisco cloud services (Security Cloud Control, Multicloud Defense, Secure Workload, Secure Access, Secure Endpoint, Duo, XDR) | Vendor trials or Cisco-hosted demo labs where offered; check availability with your Cisco account team | Optional GUI walkthroughs only — every lab has a free path |
| Ubuntu Server 24.04 LTS | Free | Every open-source path |
| Python 3.10+ with `requests`, `pytest` | Free | API labs; the clients are tested against local mock servers that ship with the labs |

> **Licensing note.** This repository ships no Cisco software, licence files or images. Where a lab uses a Cisco
> product beyond IOS/IOS XE, that part is **optional** and labelled; the open-source path covers the same skills.
> Evaluation periods, trial availability and dCloud content change — check them with Cisco before you plan a lab.

Default addressing for this certification (each lab repeats its own table):

| Segment | Subnet | Notes |
|---|---|---|
| HQ users | `10.0.10.0/24` | VLAN 10 |
| HQ servers / DMZ | `10.0.100.0/24`, `172.16.100.0/24` | Inside servers, DMZ |
| HQ management | `10.0.99.0/24` | VLAN 99, out-of-band management |
| Branches | `10.1.0.0/16`, `10.2.0.0/16` | Branch LANs behind VPN |
| VPN overlay / pools | `10.255.0.0/16`, `10.250.0.0/24` | DMVPN/FlexVPN tunnels, RA VPN pool |
| Simulated Internet | `203.0.113.0/24`, `198.51.100.0/24`, `192.0.2.0/24` | RFC 5737 |
| IPv6 | `2001:db8::/32` | RFC 3849 |
| Names | `corp.example.com`, `example.net` | RFC 2606 |

> **Legal and ethics (applies to every lab):** attack steps (ARP/DHCP spoofing, VLAN hopping, brute force, scans,
> prompt-injection tests) run only against VMs you built for the lab, on an isolated network. Doing the same to
> systems you do not own or have written permission to test can be a crime. The only malware test artefact is the
> **EICAR** test file. Phishing exercises use synthetic messages that are never sent to real people.

## Modules and labs

<!-- labs-table:start -->
| Topic | 1 Fundamentals | 2 Intermediate | 3 Advanced |
|---|---|---|---|

**0 topics · 0 labs.** All labs are `static-review`: statically validated in CI, not executed on an emulator. Each topic has three levels under the [3-lab rule](../../docs/conventions/STYLE-GUIDE.md#lab-rule).
<!-- labs-table:end -->

## How to study

1. Read a module's *Key Concepts* section with a lab open: every Cisco command block is followed by its
   verification command and the field you must read in its output.
2. Do the labs in level order. Fundamentals labs build the feature from a clean start; intermediate labs add
   integration and **injected faults with an answer key**; advanced labs are enterprise designs or multi-fault
   troubleshooting with measurable success criteria.
3. For every API objective, read the Python client first, predict what it prints, then run it against the mock
   server and compare. The exam asks you to *interpret* scripts.
4. Use the question bank for this certification in [`questions/`](../../questions/) once a module is done.

## Related content

- [CCNA Cybersecurity](../ccna-cybersecurity/README.md) — SOC analysis skills behind domains 2.2 and 6.6.
- [CompTIA Security+](../comptia-security-plus/README.md) — vendor-neutral identity, cloud and application security.
- [ENCOR 14 — Network Security](../../ccnp-enterprise/encor/14-network-security/README.md) and
  [ENARSI 07 — VPN Technologies](../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md) — routing-side VPN and
  infrastructure security.

> **بالعربية:** شهادة SCOR 350-701 هي الامتحان الأساسي لـ CCNP Security والمؤهِّل لمعمل CCIE Security. ينتقل فيها
> المتعلم من وصف الضوابط الأمنية إلى بنائها وتشغيلها واستكشاف أعطالها على منصات Cisco: شبكات VPN على IOS XE وعلى
> Cisco Secure Firewall (FTD)، وتقوية البنية التحتية و AAA، وتأمين مستوى الإدارة، وأمن السحابة وأحمال العمل، و
> Secure Service Edge، وحماية الأجهزة الطرفية، والتحكم في الوصول إلى الشبكة باستخدام ISE. كل معمل له مساران: مسار
> Cisco (أوامر حقيقية تعمل على صور مرخّصة أو تراخيص تقييم) ومسار مفتوح المصدر مجاني بالكامل يعلّم المفهوم نفسه
> ويُظهر الأعطال نفسها.

Back to the [security track](../README.md) · [academy home](../../README.md)
