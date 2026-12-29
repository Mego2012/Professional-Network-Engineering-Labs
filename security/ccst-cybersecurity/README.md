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
<!-- labs-table:end -->

## How to study

1. Read the module README (Key Concepts) and answer its Knowledge Check without looking.
2. Do the fundamentals lab of each objective, then the intermediate, then the advanced.
3. Keep a personal glossary: every bold term in the modules is an exam keyword.
4. Practise explaining each keyword out loud in one sentence with an example — the exam is conceptual.

Back to the [security track](../README.md) · [academy home](../../README.md)
