# Security Track — From the Very Basics to CCNP Security

This track takes a learner who has never studied security to the level of a security engineer who designs,
operates and troubleshoots security controls in enterprise networks. It starts from first principles
(what a vulnerability is, why the CIA triad matters, how a password is stored) and climbs, certification by
certification, to security operations (SOC), broad security administration and finally Cisco's professional
security core exam.

> **بالعربية:** مسار الأمن السيبراني يبدأ من الصفر: المفاهيم الأساسية (الثغرة، التهديد، الخطر، مثلث CIA، التشفير
> والتحقق من الهوية)، ثم أمن الشبكات والأجهزة الطرفية وإدارة الثغرات والاستجابة للحوادث، ثم عمليات مركز
> العمليات الأمنية (SOC)، ثم Security+ ، وأخيراً CCNP Security (SCOR). كل الممارسات الهجومية في المعامل
> تُنفَّذ فقط على أجهزة المعمل التي يملكها المتعلم.

## Learning path

```mermaid
flowchart LR
    A["CCST Cybersecurity<br/>100-160<br/>(entry level)"] --> B["CCNA Cybersecurity<br/>200-201 CCNACBR<br/>(SOC analyst)"]
    B --> C["CompTIA Security+<br/>SY0-801<br/>(broad security admin)"]
    C --> D["CCNP Security core<br/>350-701 SCOR<br/>(security engineer)"]
    A -.-> F["Firewall vendors<br/>Fortinet NSE 4 / NSE 7<br/>Sophos Firewall"]
    D -.-> F
```

| Step | Certification | Registry | Who it is for | Status in this repository |
|---|---|---|---|---|
| 1 | Cisco CCST Cybersecurity (exam 100-160) | [ccst-cybersecurity-100-160](../certifications/ccst-cybersecurity-100-160.yaml) | Absolute beginners, help-desk and junior support staff | [In progress — start here](ccst-cybersecurity/README.md) |
| 2 | Cisco CCNA Cybersecurity, exam 200-201 CCNACBR v1.2 (formerly CyberOps Associate) | [ccnacbr-200-201-v1.2](../certifications/ccnacbr-200-201-v1.2.yaml) | Junior SOC analysts | [Complete](ccna-cybersecurity/README.md) |
| 3 | CompTIA Security+ SY0-801 | [comptia-security-plus-sy0-801](../certifications/comptia-security-plus-sy0-801.yaml) | Security administrators, vendor-neutral baseline | [In progress](comptia-security-plus/README.md) |
| 4 | Cisco CCNP Security core, exam 350-701 SCOR v2.0 | [scor-350-701-v2.0](../certifications/scor-350-701-v2.0.yaml) | Network security engineers | Planned |
| Vendor | Fortinet NSE 4 (FortiOS 7.6), Fortinet NSE 7 Secure Networking 7.6, Sophos Firewall support | [fortinet-nse4](../certifications/fortinet-nse4-fortios-7.6.yaml), [fortinet-nse7](../certifications/fortinet-nse7-secure-networking-7.6.yaml), [sophos](../certifications/sophos-firewall-network-support.yaml) | Firewall administrators | Planned (firewalls track) |

Exam codes and versions come from the registry files linked above, which record the official source and the date
it was retrieved. Always confirm the current version on the vendor's exam page before you book an exam.

## Why this order

1. **CCST Cybersecurity** teaches the vocabulary and the "why": threats, CIA, AAA, encryption, basic network
   security, endpoint security, vulnerability and risk management, and incident handling. Nothing later makes
   sense without it.
2. **CCNA Cybersecurity (200-201)** turns that vocabulary into SOC work: reading packet captures, logs and alerts,
   host- and network-based analysis, and incident handling.
3. **Security+** broadens the base to governance, identity, cloud and application security, vendor-neutrally.
4. **SCOR 350-701** is where you configure enterprise controls end to end: network security, cloud security,
   content security, endpoint protection, secure network access and visibility.
5. **Fortinet / Sophos** firewall certifications can be taken any time after CCST, ideally after the CCNA
   networking track.

Prerequisite networking knowledge: the [CCNA track](../ccna/README.md) modules 01–05 (addressing) and 13–14 (ACLs
and security fundamentals) are useful before CCST domain 2, and required before SCOR.

## Lab rules for this track (read before any lab)

- **Isolated lab only.** Every lab runs in a home lab that you own: VirtualBox, Hyper-V, KVM/virt-manager, VMware
  Workstation, GNS3 or CML. Use host-only/internal networks; do not bridge attack VMs to your home or office LAN.
- **Legal and ethics.** Scanning, sniffing, spoofing, password cracking or denial-of-service against systems you do
  not own or have written permission to test is illegal in most countries. Every offensive step in this track
  targets only lab VMs that you built, and every such step is paired with the defensive lesson.
- **No real malware.** Anti-malware tests use the industry-standard **EICAR test file** only.
- **No real phishing.** Social-engineering exercises use synthetic messages written for the lab and never sent to
  real people.
- **Secrets.** Lab files use the placeholder `CHANGE_ME_LAB_ONLY`; scripts read secrets with `getpass`,
  `read -rs`, `Get-Credential` or environment variables. Never reuse a real password in a lab.
- **Addressing.** RFC 1918 for internal networks, RFC 5737 (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`)
  for simulated Internet hosts, `2001:db8::/32` for IPv6, and `example.com` names. See the
  [addressing standard](../docs/conventions/ADDRESSING-STANDARD.md).
- **Honesty.** Every lab is `static-review`: written and statically checked, not executed end to end in an
  emulator. Expected output is representative.

## Certifications in this track

| Certification | Track overview | Modules |
|---|---|---|
| CCST Cybersecurity 100-160 | [ccst-cybersecurity/README.md](ccst-cybersecurity/README.md) | 01–05 (one per official domain) |
| CCNA Cybersecurity 200-201 CCNACBR v1.2 | [ccna-cybersecurity/README.md](ccna-cybersecurity/README.md) | 01–05 (one per official domain) |

Back to the [academy home](../README.md) · Related: [CCNA 14 — Network Security Fundamentals](../ccna/14-network-security-fundamentals/README.md) ·
[Kaspersky Security Center](../kaspersky/README.md)
