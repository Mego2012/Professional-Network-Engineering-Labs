# Module 04 — Security Operations

**Scope:** Exam — CompTIA Security+ SY0-801 (V8), domain 4.0 Security Operations.

Domain 4.0 is where the other four domains turn into daily work. Domain 1 gave you the vocabulary of controls,
domain 2 the threats, domain 3 the architecture; here you **operate** it: you harden hosts and networks, keep an
inventory of what you own, find and fix vulnerabilities, watch logs and flows, run the identity life cycle, automate
repetitive work safely, respond to incidents and collect evidence that stands up later. The registry lists this
domain at **27 %** of the exam, the largest share of the five domains.

This module is written for a security administrator or junior engineer. If you need a gentler start, read
[CCST Cybersecurity](../../ccst-cybersecurity/README.md) first; if you want the analyst's view of monitoring and
intrusion analysis in more depth, continue with [CCNA Cybersecurity](../../ccna-cybersecurity/README.md). This
module links to those modules where they go deeper and does not repeat them.

## Learning Objectives

After this module you can:

- **Apply** the mitigating controls of 4.1 to a scenario — segmentation, access control, hardening, sandboxing,
  deception, monitoring, MDM, application control, IDS/IPS, firewalls, content filtering and DLP, endpoint security,
  NAC, secrets scanning, application security, email authentication and OS security — and **choose** the right one
  for a given threat.
- **Explain** each stage of the hardware, software and data **asset management life cycle** and what goes wrong
  for security when a stage is skipped (4.2).
- **Run** a vulnerability management cycle: identify (scanning, IPAM, CSPM, code review), prioritise (severity and
  pentest findings), remediate, verify and report, including bug bounties and responsible disclosure (4.3).
- **Explain** monitoring concepts and tools: what to monitor, log aggregation, alerting and tuning, SIEM, agents,
  benchmarks, scanners, packet analysers, NetFlow, SNMP, syslog, SCAP, port mirroring, dashboards and NMS (4.4).
- **Apply** identity and access management: provisioning and deprovisioning, permissions, identity proofing,
  federation and SSO (SAML, LDAP, OAuth), account types, MFA factors, access control models, access reviews and
  password/passkey concepts (4.5).
- **Apply** automation and orchestration safely: use cases, guardrails and risks, AI capabilities, intended outcomes,
  CI/CD security and workflows (4.6).
- **Describe** every phase of incident response from preparation to post-incident review (4.7).
- **Use** logs, flows, captures, images and other artefacts to support an investigation while keeping integrity and
  chain of custody (4.8).

## Exam Mapping

Registry: [comptia-security-plus-sy0-801](../../../certifications/comptia-security-plus-sy0-801.yaml). CompTIA does
not letter the bullets of an objective; the letters below are this project's lettering, in document order (see the
registry note). The bulleted examples in the official objectives are not exhaustive.

Labs: F = fundamentals, I = intermediate, A = advanced; the number is the lab number in this module.

| Topic | Official bullet | Theory | Labs |
|---|---|---|---|
| 4.1.a | Segmentation | [Segmentation](#segmentation) | F 02, I 07, I 12, A 13 |
| 4.1.b | Access controls | [Access controls](#access-controls) | F 01, I 07, A 13 |
| 4.1.c | Hardening | [Hardening](#hardening) | F 01, I 10, A 15 |
| 4.1.d | Sandboxing | [Sandboxing](#sandboxing) | F 01, I 12, A 17 |
| 4.1.e | Deception and disruption technology | [Deception](#deception-and-disruption-technology) | F 02, I 09, A 14 |
| 4.1.f | Monitoring/alerting | [Monitoring/alerting](#monitoringalerting) | F 02, I 09, A 14 |
| 4.1.g | Mobile device management (MDM) | [MDM](#mobile-device-management-mdm) | F 05, I 07, A 13 |
| 4.1.h | Application control | [Application control](#application-control) | F 01, I 08, A 15 |
| 4.1.i | Intrusion detection/prevention systems | [IDS/IPS](#intrusion-detectionprevention-systems) | F 02, I 09, A 13, A 14 |
| 4.1.j | Firewalls | [Firewalls](#firewalls) | F 02, I 08, A 13 |
| 4.1.k | Content filter | [Content filter and DLP](#content-filter) | F 03, I 08, A 16 |
| 4.1.l | Endpoint security | [Endpoint security](#endpoint-security) | F 01, I 09, A 14 |
| 4.1.m | Network access control | [NAC](#network-access-control) | F 04, I 07, A 13 |
| 4.1.n | Repositories: Secrets scanning | [Secrets scanning](#repositories-secrets-scanning) | F 03, I 10, A 15 |
| 4.1.o | Application security | [Application security](#application-security) | F 03, I 08, A 15 |
| 4.1.p | Email security | [Email security](#email-security) | F 03, I 08, A 16 |
| 4.1.q | Operating systems security | [OS security](#operating-systems-security) | F 01, I 10, A 15 |
| 4.2.a | Asset management life cycle | [Life cycle](#42-asset-management) | F 05, I 10, A 15 |
| 4.2.b | Planning/scoping | [Planning](#planningscoping) | F 05, I 10, A 15 |
| 4.2.c | Acquisition/procurement process | [Acquisition](#acquisitionprocurement-process) | F 05, I 10, A 15 |
| 4.2.d | Assignment/accounting | [Assignment](#assignmentaccounting) | F 05, I 07, A 15 |
| 4.2.e | Monitoring/asset tracking | [Tracking](#monitoringasset-tracking) | F 05, I 07, A 15 |
| 4.2.f | Disposal/decommissioning | [Disposal](#disposaldecommissioning) | F 05, I 10, A 15, A 17 |
| 4.3.a | Identification methods | [Identification](#identification-methods) | F 05, I 10, A 15 |
| 4.3.b | Prioritization | [Prioritization](#prioritization) | F 05, I 10, A 15 |
| 4.3.c | Remediation | [Remediation](#remediation) | F 05, I 10, A 15 |
| 4.3.d | Verification | [Verification](#verification) | F 05, I 10, A 15 |
| 4.3.e | Reporting | [Reporting](#reporting) | F 05, I 10, A 15 |
| 4.4.a | Monitoring computing resources | [Resources](#monitoring-computing-resources) | F 05, I 09, A 14 |
| 4.4.b | Activities | [Activities](#monitoring-activities) | F 05, I 09, A 14 |
| 4.4.c | Tools | [Tools](#monitoring-tools) | F 01, I 09, A 14 |
| 4.4.d | Protocols | [Protocols](#monitoring-protocols) | F 01, I 09, A 14 |
| 4.4.e | Automated alerts | [Automated alerts](#automated-alerts) | F 02, I 09, A 14 |
| 4.4.f | Port mirroring | [Port mirroring](#port-mirroring) | F 02, I 09, A 13, A 14 |
| 4.4.g | Dashboards | [Dashboards](#dashboards) | F 05, I 09, A 14 |
| 4.4.h | Network management systems | [NMS](#network-management-systems) | F 05, I 09, A 13, A 14 |
| 4.5.a | Provisioning/deprovisioning user accounts | [Provisioning](#provisioningdeprovisioning-user-accounts) | F 04, I 11, A 16 |
| 4.5.b | Permissions assignments and implications | [Permissions](#permissions-assignments-and-implications) | F 04, I 07, A 16 |
| 4.5.c | Identity proofing | [Identity proofing](#identity-proofing) | F 04, I 11, A 16 |
| 4.5.d | Federation | [Federation](#federation) | F 04, I 11, A 16 |
| 4.5.e | Single sign-on (SSO) | [SSO](#single-sign-on-sso) | F 04, I 11, A 16 |
| 4.5.f | Account types | [Account types](#account-types) | F 04, I 07, A 13, A 16 |
| 4.5.g | MFA | [MFA](#multifactor-authentication-mfa) | F 04, I 11, A 16 |
| 4.5.h | Access control models | [Access control models](#access-control-models) | F 04, I 07, A 13, A 16 |
| 4.5.i | Access management | [Access management](#access-management) | F 04, I 07, A 16 |
| 4.5.j | Access review | [Access review](#access-review) | F 04, I 11, A 16 |
| 4.5.k | Password concepts | [Passwords](#password-concepts) | F 04, I 11, A 16 |
| 4.6.a | Use cases of automation and scripting | [Use cases](#use-cases-of-automation-and-scripting) | F 06, I 11, A 14 |
| 4.6.b | Considerations | [Considerations](#automation-considerations) | F 06, I 10, A 15 |
| 4.6.c | AI | [AI](#ai-capabilities) | F 06, I 11, A 14 |
| 4.6.d | Intended outcomes | [Outcomes](#intended-outcomes) | F 06, I 11, A 17 |
| 4.6.e | SecOps: CI/CD | [CI/CD](#secops-cicd) | F 03, I 10, A 15 |
| 4.6.f | Workflows | [Workflows](#workflows) | F 06, I 11, A 15 |
| 4.7.a | Preparation | [Preparation](#preparation) | F 06, I 12, A 17 |
| 4.7.b | Identification | [Identification](#identification) | F 06, I 12, A 16, A 17 |
| 4.7.c | Investigation | [Investigation](#investigation) | F 06, I 12, A 17 |
| 4.7.d | Containment | [Containment](#containment) | F 06, I 12, A 16, A 17 |
| 4.7.e | Negotiation | [Negotiation](#negotiation) | F 06, I 12, A 17 |
| 4.7.f | Eradication/recovery | [Eradication/recovery](#eradicationrecovery) | F 06, I 12, A 16, A 17 |
| 4.7.g | Notification/external reporting | [Notification](#notificationexternal-reporting) | F 06, I 12, A 16, A 17 |
| 4.7.h | Post-incident | [Post-incident](#post-incident) | F 06, I 12, A 17 |
| 4.8.a | Log and trace data types | [Log types](#log-and-trace-data-types) | F 06, I 09, A 14, A 17 |
| 4.8.b | Data sources | [Data sources](#data-sources) | F 06, I 09, A 14, A 17 |
| 4.8.c | File/log integrity | [Integrity](#filelog-integrity) | F 06, I 12, A 17 |
| 4.8.d | System image | [System image](#system-image) | F 06, I 12, A 17 |
| 4.8.e | Stakeholders | [Stakeholders](#investigation-stakeholders) | F 06, I 12, A 17 |
| 4.8.f | Log-parsing techniques | [Log parsing](#log-parsing-techniques) | F 06, I 09, A 14, A 17 |

## Key Concepts

### Module lab environment

All labs use one addressing plan so you can reuse VMs between labs. Only private (RFC 1918) and documentation
(RFC 5737) addresses and `corp.example.com` names are used.

| Segment | VLAN | Subnet | Typical hosts |
|---|---|---|---|
| USERS | 10 | 10.0.10.0/24 | `CL01` Windows 11 client 10.0.10.50, `LNX01` Ubuntu desktop 10.0.10.60 |
| GUEST / quarantine | 30 | 10.0.30.0/24 | Captive-portal and remediation clients |
| MGMT | 99 | 10.0.99.0/24 | Switch and firewall management, NMS |
| SERVERS | 110 | 10.0.110.0/24 | `DC01` 10.0.110.10, `IDP01` (Keycloak) 10.0.110.30, `SRV-APP01` 10.0.110.40 |
| DMZ | 150 | 10.0.150.0/24 | `WEB01` 10.0.150.20, `MAIL01` 10.0.150.25 |
| SECOPS | 160 | 10.0.160.0/24 | `SIEM01` (Wazuh) 10.0.160.10, `IDS01` (Suricata/Zeek) 10.0.160.20, `PROXY01` 10.0.160.30, `SCAN01` (Greenbone) 10.0.160.40 |
| Simulated Internet | — | 203.0.113.0/24, 198.51.100.0/24 | `FW01` outside 203.0.113.1, external test host 198.51.100.66 |

`FW01` is an Ubuntu 24.04 router with nftables (or pfSense CE / OPNsense if you prefer a GUI firewall). Everything
runs on a laptop-class hypervisor (VirtualBox, Hyper-V, VMware Workstation or Proxmox); network-heavy labs can also
run in GNS3. Cloud pieces are always optional.

```mermaid
flowchart TB
    INET["Simulated Internet<br/>203.0.113.0/24 · 198.51.100.0/24"] --- FW["FW01 nftables / pfSense CE<br/>outside 203.0.113.1"]
    FW --- USERS["VLAN 10 USERS 10.0.10.0/24<br/>CL01 · LNX01"]
    FW --- SRV["VLAN 110 SERVERS 10.0.110.0/24<br/>DC01 · IDP01 · SRV-APP01"]
    FW --- DMZ["VLAN 150 DMZ 10.0.150.0/24<br/>WEB01 · MAIL01"]
    FW --- SEC["VLAN 160 SECOPS 10.0.160.0/24<br/>SIEM01 · IDS01 · PROXY01 · SCAN01"]
    FW --- MGMT["VLAN 99 MGMT 10.0.99.0/24"]
    FW --- Q["VLAN 30 GUEST/QUARANTINE 10.0.30.0/24"]
    SRV -. "SPAN copy" .-> SEC
```

> **Legal and ethics note.** Scanning, brute-force simulation, honeypot interaction and malware tests in these labs
> run only against VMs you own on an isolated lab network. Malware tests use the harmless **EICAR** test string only.
> Running the same tools against systems you do not own or are not authorised in writing to test can be a crime.

---

### 4.1 Mitigating controls, techniques and solutions

Objective 4.1 is scenario-based: you are given a situation and must pick the control that fixes it with the least
side effect. The table is the quick map; the sub-sections explain each bullet.

| Problem in the scenario | First-choice control | 4.1 bullet |
|---|---|---|
| Compromise of one host spreads laterally | Segmentation, host firewall, least privilege | a, b, j |
| Default services and accounts on a new server | Hardening to a benchmark | c |
| Unknown attachment or binary must be opened | Sandboxing | d |
| Need early warning of an intruder already inside | Honeytoken, honeyfile, canary account | e |
| Nobody noticed the attack for weeks | Monitoring/alerting into a SIEM | f |
| Lost phone with corporate mail | MDM remote wipe, enforced passcode | g |
| Users run unapproved tools | Application allow list | h |
| Known exploit traffic against a server | NIPS or HIPS signature in prevent mode | i |
| Web form abused with SQL injection | WAF plus input validation | j, o |
| Card numbers leaving by web upload or mail | DLP at proxy/endpoint/mail | k |
| Ransomware behaviour on laptops | EDR (XDR across sources), antivirus | l |
| Unknown device plugged into a wall port | 802.1X NAC with posture check | m |
| API key pushed to Git | Secrets scanning (pre-commit and server side) | n |
| Spoofed mail from your own domain | SPF, DKIM, DMARC `p=reject` | p |
| Local admin rights and inconsistent settings | Group Policy, SELinux enforcing | q |

#### Segmentation

Segmentation divides a network into zones so that a compromise in one zone cannot reach everything else. Physical
segmentation uses separate switches or links; logical segmentation uses VLANs, VRFs, subnets, security groups or
host-based policy. **Micro-segmentation** applies policy per workload (for example per VM or per Kubernetes pod).

| Technique | Layer | Enforced by | Strength | Typical weakness |
|---|---|---|---|---|
| VLAN + inter-VLAN ACL/firewall | 2/3 | Switch, router, firewall | Cheap, well understood | Overly broad "any-any" rules between VLANs |
| Separate VRF / routing domain | 3 | Router | No route = no reach | Route leaking added later for convenience |
| Screened subnet (DMZ) | 3/4 | Firewall between Internet, DMZ, inside | Public services isolated | DMZ hosts allowed to initiate inbound to inside |
| Host firewall / micro-segmentation | 3/4 | nftables, Windows Defender Firewall, cloud security groups | Follows the workload | Hard to manage without automation |
| Air gap / physical | 1 | No connection | Strongest | Removable media and maintenance laptops bridge it |

Design rule: start from **deny by default** between zones and open only the flows you can name (source, destination,
port, purpose). Management interfaces get their own zone (out-of-band or VLAN 99) reachable only from jump hosts.

#### Access controls

Access controls decide **who or what may do which action on which object**. As a mitigating control in 4.1 the
emphasis is on applying them: file system permissions (NTFS ACLs, POSIX modes and ACLs), share permissions, network
ACLs, firewall rules, database grants, cloud IAM policies and `sudo` rules — always with **least privilege** and
**deny by default**. The models (DAC, MAC, RBAC, rule-based, time-based, JIT) are explained in
[4.5 Access control models](#access-control-models).

| Object | Linux control | Windows control |
|---|---|---|
| File/folder | `chmod`, `chown`, `setfacl` | NTFS ACL (`icacls`, `Get-Acl`/`Set-Acl`) |
| Administrative action | `sudo` rules in `/etc/sudoers.d/` | Group membership, User Rights Assignment (GPO) |
| Network service | nftables, TCP wrappers in the service | Windows Defender Firewall rules |
| Mandatory policy | SELinux / AppArmor | Mandatory Integrity Control, WDAC |

#### Hardening

Hardening reduces the **attack surface** of a system: remove what is not needed, configure what remains securely,
and keep it patched. It is driven by a **benchmark** (CIS Benchmarks, DISA STIGs, vendor security baselines) and
checked by tools (OpenSCAP, Lynis, Microsoft Security Compliance Toolkit, Wazuh SCA).

| Area | Typical hardening actions |
|---|---|
| Services and ports | Disable unused services; bind admin services to the management interface; close unused ports |
| Accounts | Remove/disable defaults, rename or protect built-in admin, enforce password/lockout policy, no shared accounts |
| Patching | OS and application updates on a schedule; firmware/BIOS updates |
| Configuration | SSH key-only and no root login, TLS 1.2+ only, SMBv1 off, LLMNR/NetBIOS off, secure boot on |
| Logging | Audit policy on, logs forwarded off the host, time synchronised |
| Encryption | Full-disk encryption (BitLocker, LUKS), encrypted management protocols |
| Firmware/hardware | UEFI password, Secure Boot, TPM, disable unused ports (USB, serial) |
| Network devices | Disable unused interfaces and services (HTTP, CDP/LLDP on edge), SSHv2, AAA, NTP, logging |

Hardening is a **baseline** that is applied, measured and kept: configuration drift is detected by re-scanning or by
desired-state tools (see [4.6](#use-cases-of-automation-and-scripting)).

#### Sandboxing

A sandbox runs code in an isolated environment where it cannot harm the host or the network, and where its
behaviour can be observed. Forms you will meet:

| Sandbox | Isolation | Use |
|---|---|---|
| Detonation sandbox (Cuckoo/CAPE-style, mail-gateway sandbox) | Disposable VM with fake network | Run suspicious attachments and URLs, record behaviour |
| Browser / application sandbox | OS process isolation (seccomp, AppContainer) | Contain exploitation of the browser or document reader |
| OS features | Windows Sandbox, `systemd` hardening (`ProtectSystem=`, `PrivateTmp=`), Firejail, Bubblewrap | Run untrusted tools with reduced rights |
| Containers / VMs | Namespaces, cgroups, hypervisor | Test patches and code without touching production |

Limits: malware can detect sandboxes (VM artefacts, short run time, no user activity) and stay quiet, so a "clean"
sandbox result is not proof of safety.

#### Deception and disruption technology

Deception places fake assets that **no legitimate user should ever touch**, so any interaction is a high-confidence
alert with almost no false positives. Disruption slows or misleads an attacker (tarpits, fake credentials, DNS
sinkholes).

| Item | What it is | Alert when |
|---|---|---|
| Honeypot | One fake system or service (for example an SSH or SMB service that only logs) | Anyone connects or logs in |
| Honeynet | A network of honeypots that looks like a real segment | Traffic reaches any of its addresses |
| Honeyfile | An attractive fake file (`passwords.xlsx`, `payroll-2027.csv`) watched by file auditing | The file is opened or copied |
| Honeytoken | Fake data planted in a real system: a fake API key, a fake database row, a fake credential in memory or a URL "canary token" | The token is used anywhere |
| Canary account | A user account that exists only to be found (often with an attractive name such as `svc-backup-admin`) | Any logon attempt or Kerberos ticket request for it |

Rules: deception assets must be **isolated** (a honeypot must not become a pivot), **monitored** (no alert = no
value), **believable** and **documented** in the asset register so responders do not chase them as real incidents.
Check with legal counsel before deploying deception that captures third-party data.

#### Monitoring/alerting

Monitoring collects telemetry continuously; alerting turns the important subset into notifications that a person or
playbook acts on. As a mitigating control it means: every critical system sends logs to a central place, there are
detection rules for the threats in your risk register, alerts go to an owned queue with a severity and a response
time, and silence (a source that stops logging) is itself an alert. The concepts and tools are in
[4.4](#44-security-alerting-and-monitoring).

#### Mobile device management (MDM)

MDM enrols phones, tablets and laptops into central management so the organisation can enforce policy and act
remotely. Related terms: **MAM** (mobile application management — manage only corporate apps and data),
**UEM** (unified endpoint management — one console for mobile and desktop).

| MDM capability | Security purpose |
|---|---|
| Enrolment and inventory | Know every device that touches corporate data (links to [4.2](#42-asset-management)) |
| Passcode, encryption and screen-lock policy | Protect data at rest on a lost device |
| OS version / jailbreak / root detection (compliance) | Block unhealthy devices via conditional access |
| App allow/deny lists, managed app store | Application control on mobile |
| Containerisation (work profile) | Separate corporate from personal data on BYOD |
| Remote lock and **remote wipe** (full or selective) | Respond to loss or theft |
| Geolocation / geofencing | Locate devices, restrict features by location (privacy policy required) |
| Certificate and Wi-Fi/VPN profile push | Device certificates for 802.1X and VPN |

Deployment models drive what MDM may do: **corporate-owned** (full control), **COPE** (corporate-owned, personally
enabled), **BYOD** (usually only a work profile and selective wipe) and **CYOD** (choose from an approved list).
Open-source options for the labs: Headwind MDM (Android), Fleet/osquery (desktops); commercial examples include
Microsoft Intune and Jamf.

#### Application control

Application control decides which programs may run.

| Approach | Rule | Pros | Cons |
|---|---|---|---|
| **Allow list** (default deny) | Only listed apps run (by publisher certificate, hash or path) | Blocks unknown malware, strongest | Maintenance effort; must handle updates |
| **Block list** (default allow) | Everything runs except listed apps | Easy to start | Unknown malware and renamed tools run |

Rule types, from strongest to weakest: **publisher/signature** (survives updates), **hash** (exact file; breaks on
update), **path** (weak if users can write to the path). Tools: Windows App Control for Business (WDAC) and
AppLocker, `fapolicyd` on RHEL-family Linux, SELinux/AppArmor confinement, MDM app policies. Always start in
**audit mode**, review the log of what would have been blocked, then enforce.

#### Intrusion detection/prevention systems

An **IDS** watches and alerts; an **IPS** sits inline and can drop. Placement decides what is seen.

| Type | Placement | Sees | Typical tool |
|---|---|---|---|
| NIDS | Passive, on a SPAN/mirror port or TAP | Copies of network traffic | Suricata, Zeek, Snort in IDS mode |
| NIPS | Inline between zones (bump in the wire or firewall feature) | All traffic through it; can drop | Suricata in IPS mode (NFQUEUE / AF_PACKET inline), UTM IPS |
| HIDS | Agent on the host | Logs, file integrity, processes, registry | Wazuh agent, OSSEC, auditd rules |
| HIPS | Agent on the host with blocking | Same, plus can stop a process or block a connection | EDR prevention policies, Wazuh active response |
| WIPS | Wireless sensors / APs | 802.11 frames: rogue APs, evil twins, deauthentication floods | Controller-based WIDS/WIPS, Kismet (detection) |

Detection methods: **signature** (known patterns, e.g. a Suricata rule), **anomaly/behaviour** (deviation from a
baseline), **reputation** (known-bad IPs/domains). Outcomes to know:

| | Alert raised | No alert |
|---|---|---|
| **Attack happened** | True positive | **False negative** (most dangerous) |
| **No attack** | False positive (noise, fatigue) | True negative |

A NIPS that fails closed stops business when it crashes; one that fails open lets traffic through unchecked —
choose per segment (see failure modes in domain 3).

#### Firewalls

| Feature | Meaning |
|---|---|
| **Rule-based** | Ordered rules (first match wins in most products) matching source, destination, port, protocol, interface, state; implicit deny at the end |
| **Layer 4** | Decides on IPs, ports and TCP/UDP state (stateful packet filter) |
| **Layer 7** | Understands the application (HTTP host and method, DNS query, TLS SNI, application ID) — next-generation firewall (NGFW) |
| **Web application firewall (WAF)** | Reverse proxy or module in front of web apps; inspects HTTP requests for SQL injection, XSS, path traversal (e.g. ModSecurity with the OWASP Core Rule Set, cloud WAFs) |
| **Unified threat management (UTM)** | One appliance combining firewall, IPS, antivirus, content filter, VPN, sometimes DLP — simple for small sites, single point of failure and performance bottleneck |
| **Rate-limiting requests** | Cap connections or requests per source per time unit (nftables `limit`/`meter`, web server or WAF rate limits) to slow brute force, scraping and small DoS |

Good rule-base hygiene: specific rules before general ones, every rule has an owner and a ticket, log denies and
sensitive allows, review unused and shadowed rules, and keep a tested backup of the ruleset.

#### Content filter

Content filtering controls what users may fetch and send, usually for web and mail.

| Bullet | Meaning |
|---|---|
| **Centralized proxy** | Forward proxy (e.g. Squid) or secure web gateway that all web traffic must pass; enforces URL categories, reputation, file types, can decrypt TLS where policy and law allow |
| **Agent-based** | Filter on the endpoint (browser extension, endpoint agent, SASE client) — works off-network and for roaming laptops |
| **Data loss prevention (DLP)** | Detect and stop sensitive data leaving: patterns (card numbers with Luhn check, national IDs), keywords, document fingerprints, classification labels. Deployed at the endpoint (USB, print, clipboard), network/proxy (uploads), mail gateway and cloud (CASB/SaaS APIs) |

DLP actions: log, alert, encrypt, quarantine, block, or ask the user to justify. Tune with exact-data matching and
validation (Luhn) to avoid false positives on random 16-digit numbers. TLS decryption is needed for network DLP to see
HTTPS content.

#### Endpoint security

| Bullet | What it does | Detects |
|---|---|---|
| **Antivirus** | Signature and heuristic scanning of files on access and on schedule | Known malware, EICAR test file |
| **EDR** (endpoint detection and response) | Records process, file, registry and network telemetry on the host; behavioural detection; response actions (isolate host, kill process, collect files) | Fileless attacks, living-off-the-land, ransomware behaviour |
| **XDR** (extended detection and response) | Correlates EDR with identity, email, network and cloud telemetry in one platform | Multi-stage attacks across sources |

Antivirus alone misses malware with no signature yet; EDR needs agents everywhere and analysts to act on alerts;
XDR depends on integrations. Open-source building blocks for the labs: ClamAV (AV), Wazuh agent with Sysmon or
auditd (EDR-like telemetry and active response), Velociraptor (endpoint hunting and collection).

#### Network access control

NAC decides whether a device may join the network and which segment it lands in.

```mermaid
sequenceDiagram
    participant S as Supplicant (CL01)
    participant A as Authenticator (switch / AP)
    participant R as RADIUS (FreeRADIUS / NPS)
    S->>A: EAPOL-Start
    A->>S: EAP-Request/Identity
    S->>A: EAP-Response/Identity (host/cl01.corp.example.com)
    A->>R: RADIUS Access-Request (EAP inside)
    R-->>S: EAP-TLS handshake (via A)
    R->>A: Access-Accept + VLAN 10 attributes (or Access-Reject)
    A->>S: EAP-Success, port authorised
```

| Bullet | Meaning |
|---|---|
| **802.1X** | Port-based authentication with EAP between supplicant, authenticator and RADIUS server; EAP-TLS (certificates) is strongest, PEAP-MSCHAPv2 uses passwords |
| **Captive portals** | Web page that intercepts guest traffic until the user accepts terms or logs in; for guests and BYOD onboarding |
| **Endpoint posture/compliance** | Check AV running, patch level, disk encryption, firewall on before or after admission; non-compliant devices go to a remediation VLAN |

Agents: **persistent** (installed), **dissolvable** (downloaded for one check) or **agentless** (scan or directory
query). MAC Authentication Bypass (MAB) is a fallback for printers and IoT that cannot run 802.1X — MAC addresses are
easy to spoof, so give MAB devices a restricted VLAN.

#### Repositories: Secrets scanning

Secrets (API keys, passwords, private keys, tokens) end up in source code, configuration and CI logs. Secrets
scanning finds them by **patterns** (known key formats), **entropy** (random-looking strings) and **verification**
(tests whether a found key is live).

| Where | When | Example tools |
|---|---|---|
| Developer workstation | Pre-commit hook | gitleaks, detect-secrets, trufflehog |
| Repository server | On push (push protection) and on schedule over full history | Platform secret scanning, gitleaks in CI |
| CI/CD pipeline | Every build, fails the build | gitleaks, trufflehog |
| Container images, artefacts | Before publishing | trufflehog, image scanners |

When a secret is found: **revoke/rotate first** (it is compromised the moment it was pushed), then remove it from
history if needed, then find why it happened (no vault, no pre-commit hook). Deleting the commit alone is not
remediation — clones and forks keep it.

#### Application security

| Bullet | Meaning | Example |
|---|---|---|
| **Input validation** | Check every input on the server against what is expected (type, length, range, allow-list pattern) before use; combine with output encoding and parameterised queries | Reject a `quantity` that is not 1–99; bind SQL parameters instead of string concatenation |
| **Secure cookies** | Session cookies with `Secure` (HTTPS only), `HttpOnly` (no JavaScript access), `SameSite=Lax/Strict` (CSRF defence), narrow `Path`/`Domain`, short lifetime | `Set-Cookie: sid=...; Secure; HttpOnly; SameSite=Strict; Path=/` |
| **Static code analysis (SAST)** | Analyse source without running it to find injection, unsafe functions, hard-coded secrets; run in IDE and CI | Bandit (Python), Semgrep, SonarQube Community |
| **Code signing** | Sign code/packages/scripts with a private key so users and systems can verify publisher and integrity | Authenticode, `gpg --detach-sign`, Sigstore cosign; PowerShell `AllSigned` execution policy |

Related but distinct: DAST (testing the running app, e.g. OWASP ZAP), SCA (finding vulnerable dependencies),
fuzzing. Code signing proves *who* and *unchanged*, not *safe* — signed malware exists when signing keys are stolen.

#### Email security

```mermaid
flowchart LR
    S["Sending server<br/>mail.example.com 203.0.113.25"] -->|"SMTP"| R["Receiving MTA"]
    R --> SPF{"SPF: is 203.0.113.25<br/>allowed by example.com TXT?"}
    R --> DKIM{"DKIM: does the signature verify<br/>with selector._domainkey key?"}
    SPF --> DM{"DMARC: does SPF or DKIM pass<br/>AND align with From: domain?"}
    DKIM --> DM
    DM -->|"pass"| IN["Deliver (BIMI logo may show)"]
    DM -->|"fail"| P["Apply p=none / quarantine / reject<br/>send aggregate report (rua)"]
```

| Bullet | DNS record | What it proves |
|---|---|---|
| **SPF** | TXT at the domain: `v=spf1 ip4:203.0.113.25 mx -all` | The sending IP is authorised to send for the envelope sender (MAIL FROM) domain |
| **DKIM** | TXT at `<selector>._domainkey.<domain>` holding a public key | The message (selected headers and body) was signed by the domain and not altered |
| **DMARC** | TXT at `_dmarc.<domain>`: `v=DMARC1; p=reject; rua=mailto:...` | Policy for mail whose SPF/DKIM result does not **align** with the visible `From:` domain, plus reporting |
| **BIMI** | TXT at `default._bimi.<domain>` pointing to an SVG logo (and usually a mark certificate) | Displays the brand logo in supporting mail clients — only for domains with DMARC enforcement (`quarantine` or `reject`) |

Roll-out order: publish SPF and DKIM, then DMARC `p=none` with reports, fix legitimate senders, move to
`quarantine` then `reject`, and only then BIMI. SPF has a limit of 10 DNS lookups; `~all` (softfail) is weaker than
`-all`. These controls stop **spoofing your exact domain**, not look-alike domains — those need user training and
gateway filtering.

#### Operating systems security

| Bullet | What it is | Key points |
|---|---|---|
| **Group Policy** | Active Directory mechanism that pushes settings to Windows computers and users via GPOs linked to sites, domains and OUs | Processing order LSDOU (local, site, domain, OU — last wins unless *Enforced*); security filtering; `gpupdate /force`, `gpresult /r`; Security Baselines can be imported as GPOs |
| **SELinux** | Mandatory access control in the Linux kernel; every process and file has a label (context) and policy says which domains may access which types | Modes `enforcing`, `permissive`, `disabled`; `getenforce`, `ls -Z`, `ps -Z`, `ausearch -m avc`, `semanage`, `restorecon`, booleans with `setsebool -P` |

Never "fix" an SELinux denial by disabling SELinux: find the AVC denial, then relabel (`restorecon`), set the right
boolean or port type, or write a minimal local policy module. The same thinking applies to GPO: fix the scope or the
setting, do not grant local admin rights.

---

### 4.2 Asset management

You cannot protect, patch or monitor what you do not know you have. Asset management keeps an accurate record of
**hardware, software (including licences and SaaS subscriptions) and data assets** from the moment they are
requested until they are destroyed.

```mermaid
flowchart LR
    P["Planning / scoping"] --> A["Acquisition / procurement"]
    A --> AS["Assignment / accounting<br/>(owner, custodian, location)"]
    AS --> M["Monitoring / asset tracking<br/>(inventory, health, licence use)"]
    M --> D["Disposal / decommissioning<br/>(sanitise, certificate, update records)"]
    M -->|"refresh / reassign"| AS
    D -->|"lessons, next budget"| P
```

#### Asset management life cycle

The life cycle above repeats for each asset. Security relevance at a glance:

| Stage | If skipped | Security control in the stage |
|---|---|---|
| Planning/scoping | Unneeded or unsupported products bought; shadow IT | Requirements include security criteria, support life, data classification |
| Acquisition/procurement | Counterfeit hardware, unvetted vendor, unsigned software | Approved vendor list, due diligence, verify integrity on receipt |
| Assignment/accounting | No owner; nobody patches; no one to call in an incident | Owner and custodian recorded; asset tag; CMDB entry; classification |
| Monitoring/asset tracking | Rogue and forgotten devices; unlicensed software; missing patches | Discovery scans, agents, MDM, reconciliation, licence metering |
| Disposal/decommissioning | Data recovered from sold disks; orphaned DNS/firewall rules and accounts | Sanitisation (NIST SP 800-88), certificate of destruction, remove from DNS/AD/monitoring |

#### Planning/scoping

Decide what is needed and what is in scope before buying: business requirement, number of units, data the asset will
hold (classification decides controls), security requirements (encryption, logging, SSO support, vendor support
period), integration with existing tools, and total cost of ownership including end-of-life. Scoping also defines
which assets the inventory and vulnerability programme must cover (on-premises, cloud accounts, SaaS, OT, mobile).

#### Acquisition/procurement process

Buy through an approved process: requests approved by the owner and security, purchases from approved/authorised
vendors (reduces counterfeit and tampered hardware), vendor security assessment for software and SaaS, contract terms
(support life, vulnerability disclosure, right to audit — see domain 5), and on receipt: verify serial numbers, tamper
seals, firmware and software hashes or signatures, then record the asset **before** it is deployed. A **software bill
of materials (SBOM)** from the vendor helps track components.

#### Assignment/accounting

Every asset gets an **owner** (accountable, usually a business role), a **custodian/user** (operates it), a unique
**asset tag** or ID, location, classification and the services it supports, recorded in an inventory or
**configuration management database (CMDB)**. Accounting means the records add up: hardware counts match purchases,
licences in use do not exceed licences owned, and each record has a current owner. Accountability drives patching,
access reviews and incident contacts.

#### Monitoring/asset tracking

Keep the inventory true over time:

| Method | Finds |
|---|---|
| Network discovery (Nmap, scanner discovery, ARP/DHCP/IPAM data, NAC logs) | Devices on the network, including rogue ones |
| Agents (EDR, osquery/Fleet, Wazuh, SCCM/Intune) | Installed software, patch level, hardware details |
| MDM | Mobile devices, OS versions, compliance |
| Cloud APIs / CSPM | Cloud resources, regions, owners (tags) |
| Asset tags, barcodes, RFID | Physical location and movement of hardware |
| Licence/SaaS management, CASB | Software and SaaS use, shadow IT |

**Reconciliation** compares sources: a device seen by discovery but missing in the CMDB is unmanaged or rogue; a CMDB
record never seen on the network may be lost, stolen or decommissioned without paperwork.

#### Disposal/decommissioning

| Method | How | Use when |
|---|---|---|
| **Clear** | Overwrite user-addressable storage (OS tools, factory reset) | Reuse inside the organisation, low sensitivity |
| **Purge** | Cryptographic erase, ATA/NVMe sanitize commands, degaussing (magnetic media only) | Media leaves your control |
| **Destroy** | Shred, disintegrate, incinerate, pulverise | Highest sensitivity, failed media that cannot be purged |

Rules: SSDs and flash need sanitize/crypto-erase or destruction (overwriting does not reach remapped cells);
degaussing does nothing to SSDs. Get a **certificate of destruction** from third parties, respect **data retention
and legal hold** (do not destroy evidence), and remove the asset from inventory, DNS, directory, monitoring, backup
jobs, licences and firewall rules so nothing points at an address that someone else may later use.

---

### 4.3 Vulnerability management

```mermaid
flowchart LR
    I["Identify<br/>scan · IPAM · CSPM · code review"] --> P["Prioritise<br/>severity · exploitability · asset value · pentest findings"]
    P --> R["Remediate<br/>patch · configure · compensate · accept"]
    R --> V["Verify<br/>rescan · retest · audit"]
    V --> RP["Report<br/>internal · external"]
    RP --> I
```

#### Identification methods

| Method | What it finds | Notes |
|---|---|---|
| **Scanning** | Missing patches, weak configuration, exposed services, known CVEs | **Credentialed** scans log in and see far more than **non-credentialed** ones; **agent-based** scanning covers laptops off-network; **active** scans can disrupt fragile systems (OT) — use **passive** discovery there. Tools: Greenbone/OpenVAS, Nmap NSE, Trivy for containers |
| **IPAM** (IP address management) | Which subnets and addresses exist and who uses them | Gives the scanner the full scope; addresses in use but not in IPAM point to unmanaged devices |
| **CSPM** (cloud security posture management) | Cloud misconfigurations: public storage buckets, open security groups, missing encryption, unused keys | Reads cloud APIs continuously against benchmarks (e.g. CIS); open-source example Prowler |
| **Source code review** | Vulnerabilities in your own code | Manual peer review plus SAST/SCA tools; finds issues scanners of running systems cannot see |

Other sources feeding identification: threat feeds and vendor advisories, penetration tests, bug bounty reports, SCA
and SBOMs, and the vulnerability types and CVE/CVSS concepts from domain 2.

#### Prioritization

| Bullet | Meaning |
|---|---|
| **Severity assessment** | Start from CVSS base score, then adjust: is it exploited in the wild (e.g. listed in a known-exploited catalogue), exploit probability (EPSS), is the asset Internet-facing, what data it holds, are compensating controls in place |
| **Penetration test report review** | Pentest findings show what is actually exploitable in your environment and how findings chain (a "medium" plus a "medium" may give domain admin); confirm each finding, map it to an owner and fix chains at their weakest link |

Simple risk-based ranking: *priority = severity × exposure × asset criticality*, with known-exploited items jumping
the queue. Remediation deadlines (SLAs) are set by priority, for example critical 7 days, high 30 days — the numbers
are an organisational choice, not a standard.

#### Remediation

| Option | When |
|---|---|
| Patch / update | A fix exists — the normal path, through change management |
| Configuration change | The vulnerability is a setting (weak cipher, default credential, open share) |
| Compensating control | No patch or cannot patch now: segment, WAF/IPS virtual patch, disable feature, extra monitoring |
| Exception / risk acceptance | Business accepts the risk for a limited time; documented, approved by the risk owner, reviewed |
| Retire / replace | Unsupported or obsolete systems |
| Insurance (risk transfer) | Reduces financial impact only — the vulnerability remains |

Test patches in a non-production environment first, schedule maintenance windows, and have a back-out plan (domain 1
change management).

#### Verification

Prove the fix worked: **rescan** the asset (same scanner, same credentials), **retest** the pentest finding,
check version numbers or configuration, and confirm nothing else broke. Close the ticket only on evidence. A finding
that "disappears" because the scan failed to log in is not fixed — check scan authentication results.

#### Reporting

| Bullet | Audience and content |
|---|---|
| **Internal** | Executives: risk trend, overdue criticals, SLA compliance; owners: their open findings with fix steps; auditors: evidence of the process |
| **External — bounty program** | Pays independent researchers for valid findings within a defined scope and rules (often via a platform); needs triage capacity and safe-harbour wording |
| **External — responsible disclosure policies** | A published policy (and often `/.well-known/security.txt`, RFC 9116) telling researchers how to report, what is in scope, the response timeline and that good-faith research will not be prosecuted; also covers **your** duty to report vulnerabilities you find in vendor products to the vendor |

Metrics worth reporting: mean time to remediate by severity, percentage of assets scanned (coverage), number of
overdue criticals, recurrence rate.

---
### 4.4 Security alerting and monitoring

```mermaid
flowchart LR
    subgraph Sources
      H["Hosts<br/>agents / syslog"]
      N["Network<br/>NetFlow · SNMP · SPAN → IDS"]
      A["Applications<br/>app & auth logs"]
      C["Cloud / SaaS<br/>API audit logs"]
    end
    Sources --> AGG["Log aggregation<br/>parse · normalise · enrich · time-sync"]
    AGG --> SIEM["SIEM<br/>correlation rules · alerting"]
    SIEM --> Q["Alert queue / SOAR<br/>triage · tickets · playbooks"]
    SIEM --> DB["Dashboards & reports"]
    AGG --> ARC["Archive<br/>retention · integrity"]
    Q -->|"false positives"| T["Alert tuning"] --> SIEM
```

#### Monitoring computing resources

| Bullet | What to watch | Examples of security-relevant signals |
|---|---|---|
| **Systems** | Servers, workstations, VMs, containers: CPU/memory/disk, services, logons, processes, file integrity | New local admin, service created, disk filling (ransomware or log flood), unexpected reboot |
| **Application** | Web, database, mail, custom apps: application logs, errors, response times | Spike of HTTP 500 or 401, SQL errors (injection attempts), admin actions, data export volume |
| **Infrastructure** | Network devices, firewalls, hypervisors, storage, cloud control plane, power | Configuration change, interface down, ACL hits, hypervisor admin logon, cloud API calls from new regions |

#### Monitoring activities

| Bullet | Meaning |
|---|---|
| **Log aggregation** | Collect logs from many sources into one place, parse them into fields, normalise (common field names and time zone, ideally UTC) and enrich (asset owner, geo-IP, user department) |
| **Alerting** | Rules or analytics raise an alert with severity, context and an owner when conditions match |
| **Scanning** | Scheduled vulnerability, configuration and discovery scans feeding the same platform |
| **Archiving** | Move older data to cheaper storage while keeping it searchable or restorable for the retention period, with integrity protection (hashes, WORM storage) |
| **Reporting** | Periodic summaries for management, compliance and operations (top alerts, MTTD/MTTR, coverage) |
| **Alert tuning** | Reduce false positives without creating false negatives: add context conditions, adjust thresholds, suppress known-good sources **with expiry and owner**, and test the tuned rule against the original attack data |

Alert fatigue is a security risk: an analyst who sees 500 identical low-value alerts a day will miss the one that
matters. Measure precision (true positives ÷ all alerts) per rule.

#### Monitoring tools

| Bullet | Role in monitoring |
|---|---|
| **Benchmarks** | Reference secure configurations (CIS Benchmarks, DISA STIGs) that compliance scans compare systems against |
| **Agents/agentless** | **Agent**: software on the host sends rich data, works off-network, needs deployment and updates. **Agentless**: polls via SSH/WinRM/WMI/SNMP/APIs or receives syslog — nothing to install, needs credentials and network reach, less depth |
| **SIEM** | Central collection, correlation across sources, alerting, search, dashboards and retention (Wazuh/OpenSearch, Elastic, Splunk, Microsoft Sentinel) |
| **Antivirus** | Malware detections become events forwarded to the SIEM |
| **DLP** | Policy violations (sensitive data uploads, USB copies) become events |
| **Vulnerability scanners** | Findings feed risk dashboards and correlation (an exploit attempt against a host known to be vulnerable is higher priority) |
| **Orchestration** | SOAR / workflow engines that run playbooks on alerts (enrich, ticket, contain) — see [4.6](#46-automation-and-orchestration) |
| **Packet analyzer** | Wireshark/tshark/tcpdump to capture and decode traffic for deep inspection of a suspicious flow |

#### Monitoring protocols

| Bullet | Port / transport | What it gives | Security notes |
|---|---|---|---|
| **NetFlow** (and IPFIX, sFlow) | UDP to a collector (commonly 2055, 4739 for IPFIX, 6343 for sFlow) | Flow records: 5-tuple, bytes, packets, start/end time, TCP flags — no payload | Great for spotting scans, beaconing, exfiltration volume; sampled flow can miss short events |
| **SNMP** | UDP 161 (polls), UDP 162 (traps/informs) | Device health counters, interface status, traps for events | Use **SNMPv3** with authPriv (authentication and encryption); v1/v2c send the community string in clear text |
| **syslog** | UDP/TCP 514, TLS 6514 (RFC 5425) | Text event messages with facility and severity 0 (emergency) to 7 (debug) | UDP can lose and be spoofed; prefer TCP+TLS to a central relay; keep clocks in sync (NTP) |
| **SCAP** (Security Content Automation Protocol) | Not a wire protocol — a NIST suite of standards | Machine-readable checklists and results: XCCDF (benchmarks), OVAL (checks), CVE, CPE (platform names), CCE (configuration IDs), CVSS | Lets tools such as OpenSCAP evaluate a host against a benchmark and output comparable results |

#### Automated alerts

Automated alerts are generated and routed without a person watching a screen: SIEM correlation rules, threshold
alerts (5 failed logons in 2 minutes), anomaly alerts, health alerts (a log source silent for 30 minutes), and
notifications by e-mail, chat or paging, or directly into a ticket or SOAR playbook. Each automated alert should have
a severity, a runbook link and an owner; high-volume, low-value alerts are summarised in reports instead of paging.

#### Port mirroring

Port mirroring (SPAN on Cisco, "port mirror" elsewhere; RSPAN/ERSPAN to send the copy across the network) copies
traffic from source ports or VLANs to a destination port where an IDS or packet analyser listens. Compared with a
network **TAP** (hardware that splits the signal):

| | SPAN / port mirror | Network TAP |
|---|---|---|
| Cost | Free on managed switches | Extra hardware |
| Under load | Switch may drop mirrored copies | Sees every frame (full-duplex TAPs need two monitor ports or aggregation) |
| Errors / malformed frames | Usually not copied | Copied |
| Configuration risk | Misconfigured destination can loop or flood | Passive, no config |

In virtual labs, the hypervisor's promiscuous-mode setting or an Open vSwitch mirror does the same job.

#### Dashboards

A dashboard shows the current state at a glance: alert counts by severity, top talkers, failed logons, log-source
health, open vulnerabilities by age, SLA status. Good dashboards are built for one audience (SOC shift, IT operations,
executives), show trends rather than raw counts, and link to the underlying search so the viewer can drill down.

#### Network management systems

An NMS (for example LibreNMS, Zabbix, Nagios/Icinga, vendor controllers) discovers and monitors network devices: it
polls SNMP, receives traps and syslog, maps topology, graphs interface utilisation and errors, backs up
configurations and alerts on outages. For security the NMS detects unexpected configuration changes, new devices,
interface flaps and traffic spikes — and it holds privileged credentials to every device, so it must itself be
hardened and placed in the management zone.

---

### 4.5 Identity and access management

```mermaid
flowchart LR
    J["Joiner<br/>identity proofing → account provisioned<br/>role-based access"] --> M["Mover<br/>role change → add new, REMOVE old rights"]
    M --> L["Leaver<br/>disable at once → revoke sessions/tokens<br/>→ delete after retention"]
    J --> R["Periodic access review"]
    M --> R
    R -->|"revoke excess"| M
```

#### Provisioning/deprovisioning user accounts

Provisioning creates accounts and grants the access a role needs, ideally automatically from the HR system (source
of truth) through the directory or identity provider to applications (SCIM is the common provisioning API).
Deprovisioning removes access when a person leaves or changes role.

| Event | Correct action | Common failure |
|---|---|---|
| Joiner | Account created from HR record after identity proofing; role-based groups; temporary password or passwordless enrolment; MFA required at first sign-in | Copying "the same access as Bob" (privilege inherited from someone else) |
| Mover | Add new role's groups **and remove the old ones** | **Privilege creep** — rights accumulate |
| Leaver | Disable immediately (same day or same hour for hostile terminations), revoke sessions and refresh tokens, rotate shared secrets the person knew, transfer data ownership, delete after the retention period | Orphaned accounts still active months later; cloud tokens still valid after the directory account is disabled |

#### Permissions assignments and implications

Permissions are best assigned to **groups or roles**, not to individual users, so that adding a person to a role
gives exactly the needed access and removing them removes it. Implications to reason about:

| Situation | Implication |
|---|---|
| Nested groups | A user can inherit rights through a chain nobody remembers — check *effective* permissions |
| Deny vs allow (NTFS) | Explicit deny overrides allow; inherited permissions can be overridden by explicit ones |
| Share + NTFS permissions | The most restrictive of the two applies over the network |
| Overly broad groups ("Everyone", "Authenticated Users", "Domain Users") | Any compromised account can read the data |
| Privileged group membership | Membership in a high-privilege group is equivalent to holding those privileges everywhere the group is trusted |
| Separation of duties | One person should not be able to both create and approve a payment, or both write and deploy code without review |

#### Identity proofing

Identity proofing verifies that a person is who they claim to be **before** an account or credential is issued
(and when credentials are reset). Methods range from checking an HR record and a manager's confirmation, to
inspecting government ID in person or remotely with liveness checks, to knowledge or possession checks against
trusted records. NIST SP 800-63A defines identity assurance levels (IAL1–IAL3). Help-desk password and MFA resets are
proofing events too — attackers impersonate users to the help desk, so resets need strong verification (call back on
a number from HR records, manager approval, video verification).

#### Federation

Federation lets users authenticated by one organisation's **identity provider (IdP)** access resources of another
organisation or a SaaS **service provider (SP)/relying party (RP)** without a separate account there. It rests on a
**trust relationship** (exchanged metadata and signing certificates). Benefits: one place to enforce MFA and disable
accounts; SPs never see the password. Risks: the IdP becomes a high-value target, and a compromised IdP signing key
lets an attacker forge assertions for every federated application.

#### Single sign-on (SSO)

SSO means one authentication gives access to many applications for the session.

| Bullet | What it is | Token / data | Typical use |
|---|---|---|---|
| **SAML** 2.0 | XML-based federation standard | Signed XML **assertion** passed through the browser from IdP to SP | Enterprise web SSO to SaaS |
| **LDAP** | Directory access protocol (TCP 389; LDAPS 636 or StartTLS) used to look up and authenticate (bind) users | Directory entries (DN, attributes, group membership) | Central directory behind apps, VPN, Wi-Fi; not SSO by itself, but the shared identity store that SSO is built on |
| **OAuth** 2.0 | **Authorisation** framework: an app gets a scoped **access token** to call an API on the user's behalf | Access token, refresh token | "Allow this app to read your calendar", API access |
| (OpenID Connect) | Identity layer on OAuth 2.0 that adds authentication | Signed JWT **ID token** | Modern web/mobile SSO |

```mermaid
sequenceDiagram
    participant U as Browser
    participant SP as App (SP)
    participant IdP as IdP (Keycloak)
    U->>SP: GET /dashboard
    SP->>U: Redirect with AuthnRequest
    U->>IdP: AuthnRequest
    IdP->>U: Login page + MFA
    U->>IdP: Credentials + OTP
    IdP->>U: Signed SAML assertion (POST form)
    U->>SP: Assertion
    SP->>SP: Verify signature, audience, time, NotOnOrAfter
    SP->>U: Session cookie
```

Key exam distinction: **SAML and OIDC authenticate users; OAuth authorises access to resources.** LDAP should always
be used over TLS, and applications should bind with a dedicated low-privilege service account.

#### Account types

| Bullet | Description | Controls |
|---|---|---|
| **User** | Standard account for one person | MFA, least privilege, no admin rights for daily work |
| **Privileged — global** | Rights across the whole environment (domain/enterprise admin, cloud global admin) | Very few, separate admin account, PAM vault, phishing-resistant MFA, privileged access workstations, JIT |
| **Privileged — local** | Admin on one system (local Administrator, root) | Unique random password per host (Windows LAPS), disable where not needed |
| **Service** | Used by an application or service, not a person | No interactive logon, managed passwords (gMSA), least privilege, owner recorded, monitored |
| **Third-party** | Vendors, contractors, partners | Sponsor, expiry date, restricted scope, separate identity or guest accounts, extra monitoring |
| **Emergency access** ("break-glass") | Used only when normal admin paths fail (IdP outage, MFA outage) | Long random credential sealed and stored securely (split knowledge), excluded from conditional-access policies that could lock it out, every use alerts and is reviewed, tested periodically |

Shared and generic accounts break accountability (non-repudiation); avoid them or wrap them in a PAM vault that
records who checked them out.

#### Multifactor authentication (MFA)

MFA combines factors of **different** categories: something you know (password, PIN), something you have (token,
phone, smart card), something you are (biometric) — plus context such as location. Two passwords are not MFA.

| Bullet | What it is | Strengths | Weaknesses |
|---|---|---|---|
| **Hard token** | Dedicated hardware: OTP key fob, smart card, FIDO2 security key | FIDO2 keys are phishing-resistant (origin-bound) | Cost, loss, logistics |
| **Soft token** | Authenticator app on a phone generating OTPs or approving pushes | Cheap, convenient | Phone compromise; push fatigue attacks; OTP can be phished in real time |
| **Biometrics** | Fingerprint, face, iris, voice | Cannot be forgotten | Cannot be changed if leaked; false acceptance/rejection rates (FAR/FRR, crossover error rate); privacy rules |
| **OTP** | One-time password: **HOTP** (counter-based, RFC 4226) or **TOTP** (time-based, RFC 6238, typically 30 s); also SMS/e-mail codes | Simple, standard | SMS can be intercepted or SIM-swapped; all OTPs can be relayed by a phishing proxy |
| **Backup code** | Pre-generated single-use codes for when the main factor is lost | Avoids lock-out | Must be stored safely; each code works once; regenerate after use |

Phishing-resistant MFA (FIDO2/WebAuthn passkeys, smart-card PKI) should protect privileged and high-risk accounts.

#### Access control models

| Bullet | Who decides | How | Example |
|---|---|---|---|
| **Rule-based** | Administrator-defined rules applied to everyone | Conditions (IP, port, time, attribute) evaluated in order | Firewall ACL; "deny logons from outside the country" |
| **Role-based** (RBAC) | Administrator maps permissions to roles; users get roles | Job function | `HelpDesk` role can reset passwords |
| **Time-based** | Rule restricts *when* | Time windows, expiry | Contractor can log in Mon–Fri 08:00–18:00; access expires on contract end |
| **Mandatory** (MAC) | System policy based on labels/clearances; users cannot change it | Subject clearance vs object classification | SELinux types and MLS, military "Secret" labels |
| **Discretionary** (DAC) | The resource **owner** decides | ACLs set by owner | File owner shares a folder with a colleague |
| **Just-in-time** (JIT) | Access granted on request for a limited time, then removed automatically | Approval workflow + timer | Admin requests domain-admin rights for 2 h to apply a change (PAM / privileged identity management) |

Attribute-based access control (ABAC) generalises rule-based and role-based control with attributes of the user,
resource and environment; you will see it in conditional-access and Zero Trust policy engines.

#### Access management

| Bullet | Meaning |
|---|---|
| **Authentication** | Verifying identity (passwords, MFA, certificates, Kerberos, SAML/OIDC) — must happen before authorisation |
| **Policies — logical/technical** | Enforced by systems: conditional access (block legacy protocols, require compliant device and MFA), lockout thresholds, session timeouts, GPO, firewall and IAM policies |
| **Policies — administrative/business** | Written rules people follow: access request and approval procedure, acceptable use, separation of duties, who may approve privileged access, review frequency |

Technical policies implement administrative ones; an administrative policy with no technical enforcement relies on
people doing the right thing, so it needs auditing.

#### Access review

An access review (recertification/attestation) asks the **owner or manager** to confirm periodically that each person
still needs each right. Reviews catch privilege creep, orphaned and dormant accounts, stale third-party access and
toxic combinations (separation-of-duties violations). Frequency is risk-based (privileged accounts quarterly, others
semi-annually or annually is common). A good review shows reviewers *meaningful* data (last use, how it was granted),
records each decision, and **actually removes** what was not approved. Rubber-stamping ("approve all") is the classic
failure.

#### Password concepts

| Bullet | Meaning |
|---|---|
| **Passkey** | A FIDO2/WebAuthn credential: a key pair per site, private key kept in an authenticator (device, platform or synced password manager), unlocked by biometric or PIN; phishing-resistant because the key is bound to the site origin and nothing reusable is sent |
| **Password managers** | Generate and store long unique passwords; reduce reuse; the vault becomes a high-value target protected by a strong master secret and MFA |
| **Passwordless** | Authentication without a password: passkeys, Windows Hello for Business, smart cards, magic links (weaker) |
| **Length** | The most important property; long passphrases resist guessing better than short complex strings. NIST SP 800-63B requires at least 8 characters and recommends allowing at least 64 (15 minimum when the password is the only factor in the current revision) |
| **Complexity** | Character-class rules; modern guidance favours length and block-lists of common/breached passwords over composition rules |
| **Reuse** | Same password on several sites lets one breach unlock all (credential stuffing); enforce password history and educate |
| **Expiration** | Forced periodic change; current NIST guidance says do **not** force periodic changes, but force a change on evidence of compromise |
| **Age** | Minimum age stops users from cycling back to an old password immediately; maximum age is the expiration setting |
| **Compromised credential monitoring** | Check new and existing passwords against breach corpora (k-anonymity range queries) and monitor for leaked corporate credentials |
| **Account auditing** | Review accounts for dormant users, never-expiring passwords, passwords not required, shared accounts |
| **Policy report** | Report of compliance with the password policy (e.g. accounts with password-never-expires, weak or reused hashes found in an authorised audit) for management and auditors |

Always store passwords as **salted, slow hashes** (Argon2id, scrypt, bcrypt, PBKDF2) — see domain 1.

---
### 4.6 Automation and orchestration

**Automation** makes one task run without a person (a script that disables an account). **Orchestration** chains
automated tasks across systems into a workflow with decisions (SIEM alert → enrich → ticket → approval → disable
account → notify). Both enforce consistency, but they also execute mistakes at machine speed.

#### Use cases of automation and scripting

| Bullet | Example | Typical tools |
|---|---|---|
| **User provisioning** | HR export creates accounts, groups and mailboxes; leavers disabled at end of day | PowerShell, Python with SCIM/LDAP APIs, IdP connectors |
| **Resource provisioning** | Create VMs, networks, firewall rules or cloud resources from code with the secure baseline built in | Terraform/OpenTofu, Ansible, cloud templates |
| **Desired state management** | Declare how a system should be configured and let the tool detect and correct drift | Ansible (check/diff mode), PowerShell DSC, Puppet, Kubernetes controllers |
| **Anomaly detection** | Scripts or analytics that flag deviations from a baseline (new admin, unusual logon hour, volume spike) | Python, SIEM analytics, ML-based UEBA |
| **Ticket management** | Alerts automatically create, enrich, deduplicate, assign and close tickets | SOAR, ticketing APIs (TheHive, GLPI, ServiceNow-style REST) |

#### Automation considerations

| Bullet | What to think about |
|---|---|
| **Guardrails** | Limits that keep automation safe: dry-run/check mode, scope limits (never act on more than N objects), allow-lists of protected accounts and hosts, human approval for destructive steps, rate limits, kill switch |
| **Automation logic** | Correct conditions, error handling and idempotence (running twice gives the same result); handle partial failure and timeouts; log every decision |
| **Process engineering** | Automate a good, documented process — automating a broken process makes it fail faster; map the manual steps first |
| **Complexity** | Each integration adds failure points and maintenance; prefer simple, readable playbooks; document owners |
| **Financial** | Licences, development and maintenance cost versus time saved; cloud automation can also create runaway costs |
| **Process risks** | Single point of failure (the automation server and its credentials), technical debt, loss of human skills, cascading failures, automation credentials with broad rights |
| **Deployment** | Version control, code review, testing in a lab, staged roll-out, rollback plan, change management for the automation itself |

#### AI capabilities

| Capability | Security operations use | Main risks and controls |
|---|---|---|
| **Agentic** | An AI agent plans and executes multi-step tasks with tools (query SIEM, open tickets, run containment) | Over-reach and prompt injection from untrusted data; give least privilege, human approval for impactful actions, full audit log |
| **Chatbot** | Natural-language assistant for analysts (explain an alert, draft a query or report) or for users (help desk) | Hallucinated answers and leaked data; verify outputs, do not paste secrets or regulated data into unapproved tools |
| **Predictive analysis** | Forecast likely incidents, vulnerable assets or capacity problems from historical data | Biased or stale training data; treat predictions as input to human decisions |
| **AI-augmented baselines** | Learn normal behaviour per user, host or service and flag deviations (UEBA) | Learning period can learn the attacker as "normal"; drift; explainability of alerts |

AI threats themselves (prompt injection, poisoning, jailbreaking) are domain 2.6; here the question is how AI is used
safely inside operations.

#### Intended outcomes

| Bullet | How automation delivers it | Measured by |
|---|---|---|
| **Efficiency/time saving** | Machines do repetitive steps (enrichment, ticket creation) | Analyst minutes per alert |
| **Enforcing baselines** | Every new system gets the same hardened configuration; drift is corrected | Compliance score, drift count |
| **Continuous improvements** | Playbooks are versioned and improved after each incident | Playbook revisions, repeat findings |
| **Productivity improvements** | People spend time on analysis instead of copy-paste | Alerts handled per shift |
| **Reduced downtime** | Faster, consistent recovery and patching | MTTR, change failure rate |
| **Increased proactivity** | Freed time goes to threat hunting, hardening and testing | Hunts per month, findings before attackers |

#### SecOps: CI/CD

**Continuous integration** builds and tests every code change automatically; **continuous delivery/deployment**
pushes tested changes towards production automatically. Security belongs **in** the pipeline ("shift left"):

```mermaid
flowchart LR
    C["Commit<br/>pre-commit: secrets scan, lint"] --> B["Build<br/>SAST · SCA/SBOM · unit tests"]
    B --> T["Test<br/>DAST · IaC scan · container scan"]
    T --> S["Sign artefact<br/>code signing / provenance"]
    S --> D["Deploy<br/>approval gate for prod · verify signature"]
    D --> M["Monitor<br/>runtime logs → SIEM"]
```

Pipeline security itself matters: protect the CI system and its secrets (use short-lived OIDC tokens or a vault, not
long-lived keys in variables), require reviewed merges to protected branches, pin dependencies and actions by hash,
and make security gates fail the build on high-severity findings instead of only reporting.

#### Workflows

| Bullet | Meaning |
|---|---|
| **Automation** | The ordered steps a workflow runs, with branches and decision points (if the hash is known-bad, isolate; else enrich and queue) |
| **Integrations** | Connections between tools through APIs, webhooks, message queues and connectors (SIEM ↔ ticketing ↔ EDR ↔ directory ↔ chat). Each integration needs a least-privilege service identity, secret storage, error handling and logging |

---

### 4.7 Incident response activities

```mermaid
flowchart LR
    P["Preparation"] --> I["Identification<br/>(detection & analysis)"]
    I --> INV["Investigation"]
    INV --> C["Containment"]
    C --> E["Eradication"]
    E --> R["Recovery"]
    R --> PI["Post-incident<br/>lessons learned · RCA · PIR"]
    PI --> P
    C -. "ransomware / extortion" .-> N["Negotiation<br/>(legal, executives, specialists)"]
    I -.-> NT["Notification / external reporting<br/>(at legally required times)"]
    C -.-> NT
```

This order matches NIST SP 800-61 and ISO/IEC 27035 in spirit; real incidents loop (new evidence during eradication
sends you back to investigation).

#### Preparation

| Bullet | Meaning |
|---|---|
| **Training** | Responders know tools and procedures; all staff know how to report a suspected incident |
| **Testing** | Verify detection, backups, contact lists and tools actually work (restore a backup, page the on-call) |
| **Tabletop exercises** | Discussion-based walk-through of a scenario with decision makers — cheap, finds gaps in roles and communication |
| **Playbooks** | Step-by-step response guides per incident type (phishing, ransomware, lost laptop, account compromise) with decision points and contacts |
| **Simulation** | Hands-on exercise in a realistic environment (red/blue/purple team, cyber range) that exercises people and technology |
| **Roles** | Incident commander/manager, technical lead, communications, legal, HR, executive sponsor, scribe; a RACI so everyone knows who decides |

Preparation also includes the IR policy and plan, jump bags/forensic kits, out-of-band communication channels,
asset inventory and logging good enough to investigate.

#### Identification

| Bullet | Meaning |
|---|---|
| **Detection** | Alerts from SIEM, EDR, IDS, users and help desk, third parties; triage decides if it is an incident, its severity and category |
| **Internal advisory** | Information produced inside the organisation (an internal threat-intel note, a warning from another team) that something is being targeted or has happened |
| **External advisory** | Vendor security advisories, national CERT/CSIRT alerts, ISAC sharing, law-enforcement notifications that you may be affected |
| **Threat hunting** | Proactive, hypothesis-driven search for threats that evaded detection ("an attacker with valid VPN credentials would log in from new ASNs at night — look for that") |

Classify early: functional impact, information impact (confidentiality/integrity/availability of what data),
recoverability — this drives escalation and notification.

#### Investigation

| Bullet | Meaning |
|---|---|
| **Digital forensics** | Scientific collection and analysis of digital evidence in a way that can be repeated and defended; follow the **order of volatility** (CPU registers/cache → memory → network state → running processes → disk → remote logs → backups/archives) |
| **Chain of custody** | Documented record of who collected, handled, transferred and stored each evidence item, when and why, so its integrity can be proven |
| **E-discovery** | Identifying, preserving, collecting and producing electronically stored information for legal proceedings |
| **Preservation** | Protect evidence from change: legal hold, write-blockers, forensic images with hashes, snapshots, exporting logs before rotation, stopping auto-deletion |

#### Containment

**Quarantine/isolation** limits damage while preserving evidence: isolate a host with EDR network containment or a
quarantine VLAN, disable compromised accounts and revoke sessions, block IOCs at firewall/proxy/DNS, segment affected
systems. Short-term containment (stop the spread now) differs from long-term containment (temporary fixes so the
business can run while eradication is prepared). Do not simply power off a machine before capturing memory when
memory evidence matters, and be aware that alerting the attacker may cause them to destroy data.

#### Negotiation

In extortion and ransomware incidents an organisation may need to communicate with the attacker. Negotiation is a
**business and legal decision**, not a technical one: involve executives, legal counsel, insurers and specialised
negotiators; check sanctions and legal restrictions on payments; verify the attacker's claims (proof of data,
proof of decryption); buy time for recovery; and remember payment does not guarantee decryption or deletion and may
fund further attacks. Many authorities advise against paying. Negotiation can also refer to coordination with third
parties (cloud providers, vendors) during an incident.

#### Eradication/recovery

**Eradication** removes the cause: delete malware and persistence, close the exploited vulnerability, reset all
compromised credentials (including service accounts and Kerberos `krbtgt` twice in an AD compromise), rebuild from
known-good images when integrity is doubtful. **Recovery** returns systems to production safely: restore from clean,
tested backups, verify integrity, monitor closely for re-infection, bring services back in priority order (business
impact analysis), and confirm with owners before closing.

#### Notification/external reporting

| Bullet | Who and why |
|---|---|
| **Stakeholders** | Executives, board, owners of affected systems, internal teams — on a defined schedule and through the communication plan |
| **Customers** | When their data or service is affected; clear facts, what they should do; often required by law or contract |
| **Law enforcement** | For crimes (extortion, fraud, data theft); may help with intelligence, but evidence handling must then meet legal standards |
| **Mandatory** | Legally or contractually required notifications with deadlines: data-protection regulators, sector regulators, card brands, cyber-insurance, government incident-reporting laws. Deadlines vary by law and jurisdiction — the IR plan must list them, approved by legal counsel |

#### Post-incident

| Bullet | Meaning |
|---|---|
| **Lessons learned** | Blameless review soon after the incident: what happened, what worked, what did not, what to change |
| **Root cause analysis** | Find the underlying cause, not just the trigger (techniques: 5 whys, fishbone/Ishikawa, timeline analysis) — "phishing e-mail" is a trigger; "no MFA on VPN and no alert on new-country logon" are root causes |
| **Post-incident reporting (PIR)** | Formal report: executive summary, timeline, impact, root cause, actions taken, recommendations with owners and dates, metrics (time to detect, contain, recover) |

---

### 4.8 Data, artefacts and sources for investigations

#### Log and trace data types

| Bullet | Examples | Investigation value |
|---|---|---|
| **Access and accounting — logical** | VPN, RADIUS/TACACS+ accounting, file-share access, database audit | Who accessed what, from where, for how long |
| **Access and accounting — physical** | Badge readers, visitor logs, door alarms | Was the person physically present? (impossible travel between badge and VPN) |
| **Device** | Switch, router, firewall, AP logs | Configuration changes, port up/down, MAC moves, ACL hits |
| **Server** | Windows Security/System logs, Linux `journald`, `/var/log/auth.log` | Logons, service installs, privilege use |
| **Application** | Web server access/error logs, ERP audit trails | Attacks on the app, data access by user |
| **Authentication** | Domain controller events 4624/4625/4768/4771, IdP sign-in logs, `sshd` | Brute force, spraying, impossible travel, MFA fatigue |
| **Communication** | Mail gateway logs, chat/collaboration audit, VoIP CDRs | Phishing delivery, data sent out, internal spread |
| **Audit** | Directory change audit, cloud control-plane logs, `auditd` | Who changed permissions, policies or logs themselves |
| **Endpoint** | EDR/Sysmon process creation, PowerShell script-block logs, AV detections | Process trees, command lines, persistence |
| **Network** | Firewall, proxy, DNS, NetFlow, IDS alerts | Connections, destinations, volumes, exploit attempts |
| **Metadata** | File timestamps (MACB), e-mail headers, document author fields, EXIF, flow records | Context and timeline without the content itself |

#### Data sources

| Bullet | What it adds |
|---|---|
| **Vulnerability scans** | Which hosts were vulnerable to the exploit seen — explains the entry point and finds other exposed hosts |
| **Automated reports** | Scheduled outputs from SIEM, EDR, DLP or scanners that show trends and baseline the "before" |
| **NetFlow/IPFIX** | Who talked to whom, when and how much — even when content is encrypted; great for lateral movement and exfiltration volume |
| **Surveillance footage** | Physical evidence (who was at the console, tailgating); has its own retention and privacy rules |
| **Security tools** | EDR, IDS/IPS, WAF, DLP, firewall and proxy consoles with their alerts and telemetry |
| **Dashboards** | Fast situational awareness; always drill into the underlying data for evidence |
| **Packet captures** | Full content of a conversation (if not encrypted): payloads, commands, files transferred; large, so captured selectively or with rolling buffers |

#### File/log integrity

Evidence must be shown to be unchanged. Techniques: cryptographic **hashes** (SHA-256) taken at collection and
re-verified before analysis and in court; **write-once** (WORM) or immutable storage; sending logs off the host in
real time so an intruder cannot erase them; signed or hash-chained logs (each record includes the hash of the
previous one); **file integrity monitoring** (Wazuh syscheck, AIDE, Tripwire) to detect changes to system files;
time synchronisation so timestamps from different sources line up. Signs of log tampering: gaps in sequence numbers
or time, cleared-log events (Windows event 1102), sudden drops in volume.

#### System image

| Bullet | What it captures | Notes |
|---|---|---|
| **Memory dump** | Contents of RAM: running processes, network connections, decrypted keys, injected code, command history | Most volatile — capture first on a live system (e.g. AVML or LiME on Linux, WinPmem or DumpIt on Windows); analyse with Volatility |
| **Bit-level copy** | Every sector of a disk including unallocated space and slack — a forensic image (`dd`, `dc3dd`, FTK Imager, `ewfacquire`) | Use a write-blocker; hash source and image; work only on copies |
| **Snapshot** | Point-in-time state of a VM or cloud volume (disk, sometimes memory) | Fast and non-disruptive for virtual systems; may not include memory or unallocated space of the guest; protect snapshots from the attacker who may control the hypervisor or cloud account |

#### Investigation stakeholders

| Bullet | Why they are involved |
|---|---|
| **HR** | Insider cases, employee discipline, interviews, privacy of employee data — HR leads people actions, security supplies facts |
| **Accounts** | Finance/accounting for fraud and business e-mail compromise (stop or recall payments), cost tracking of the incident, insurance claims. (Some readers interpret "Accounts" as account administrators who disable or review user accounts — both roles appear in investigations) |
| **Legal** | Privilege, legal hold, regulatory and contractual notification duties, law-enforcement liaison, admissibility of evidence |

#### Log-parsing techniques

| Technique | Example |
|---|---|
| Filtering by field and time | `journalctl -u ssh --since "2026-12-29 08:00" --until "09:00"` |
| Pattern matching | `grep -E 'Failed password for (invalid user )?\w+ from' /var/log/auth.log` |
| Field extraction | `awk '{print $1, $9}' access.log` (client IP and HTTP status), `cut`, `jq '.src_ip'` for JSON |
| Aggregation and counting | `sort | uniq -c | sort -rn | head` — top talkers, top failing users |
| Regular expressions with named groups | Python `re` or SIEM parsers (Grok, Wazuh decoders) to turn text into fields |
| Normalisation | Convert all timestamps to UTC and ISO 8601; map vendor field names to one schema (ECS, OCSF) |
| Correlation and timeline | Join on user, host, IP and time window across sources; build a super-timeline (Plaso) |
| Structured query | SIEM query languages (KQL, SPL, Lucene/OpenSearch DSL), `tshark -Y` display filters for packets |

Always keep the original logs untouched and parse copies; document every query you used so the analysis can be
repeated.

---
## Configuration Reference

### nftables — segmentation, stateful rules, rate limiting and logging (FW01)

```text
table inet fw {
  chain forward {
    type filter hook forward priority 0; policy drop;          # deny by default between zones
    ct state established,related accept
    ct state invalid drop
    iifname "vlan10" oifname "vlan110" tcp dport { 443, 445 } accept comment "USERS -> SERVERS: HTTPS, SMB"
    iifname "vlan10" oifname "vlan150" tcp dport { 80, 443 } accept
    iifname "wan" oifname "vlan150" ip daddr 10.0.150.20 tcp dport 443 \
        limit rate over 50/second burst 100 packets drop comment "rate-limit WEB01"
    iifname "wan" oifname "vlan150" ip daddr 10.0.150.20 tcp dport 443 accept
    log prefix "FW-DROP " level info counter                    # log what the policy drops
  }
}
```

Check syntax without applying: `sudo nft -c -f /etc/nftables.conf`. List counters: `sudo nft list ruleset -a`.

### Suricata — a local NIDS rule and IPS mode

```text
# /etc/suricata/rules/local.rules
alert http any any -> $HOME_NET any (msg:"LAB SQLi attempt in URI"; flow:to_server,established; \
  http.uri; content:"union"; nocase; content:"select"; nocase; distance:0; classtype:web-application-attack; \
  sid:9004001; rev:1;)
alert tcp any any -> $HOME_NET 22 (msg:"LAB SSH connection burst"; flow:to_server; flags:S; \
  threshold:type both, track by_src, count 10, seconds 60; sid:9004002; rev:1;)
```

Test configuration: `sudo suricata -T -c /etc/suricata/suricata.yaml`. Offline test against a capture:
`suricata -r sample.pcap -S local.rules -l ./out`. Inline IPS: `nft add rule inet fw forward queue num 0` with
`suricata -q 0`, and change `alert` to `drop` for rules you want to enforce.

### SELinux and Group Policy

```bash
getenforce                                   # Enforcing / Permissive / Disabled
sudo ausearch -m avc -ts recent              # recent denials
sudo semanage port -a -t http_port_t -p tcp 8081   # allow httpd to bind a new port the right way
sudo restorecon -Rv /srv/www                 # fix file labels after copying content
sudo setsebool -P httpd_can_network_connect_db on
```

```powershell
New-GPO -Name "SEC-Workstation-Baseline" | New-GPLink -Target "OU=Workstations,DC=corp,DC=example,DC=com"
Set-GPRegistryValue -Name "SEC-Workstation-Baseline" -Key "HKLM\Software\Policies\Microsoft\Windows NT\DNSClient" `
  -ValueName EnableMulticast -Type DWord -Value 0       # disable LLMNR
gpupdate /force ; gpresult /r /scope computer
```

### Email authentication DNS records (zone `example.com`)

```text
example.com.                 IN TXT "v=spf1 ip4:203.0.113.25 mx -all"
sel2026._domainkey.example.com. IN TXT "v=DKIM1; k=rsa; p=<base64 public key>"
_dmarc.example.com.          IN TXT "v=DMARC1; p=reject; rua=mailto:dmarc-reports@example.com; adkim=s; aspf=s; pct=100"
default._bimi.example.com.   IN TXT "v=BIMI1; l=https://www.example.com/brand/logo.svg; a=https://www.example.com/brand/vmc.pem"
```

### Secure cookie and input validation (Python/Flask style)

```python
app.config.update(SESSION_COOKIE_SECURE=True, SESSION_COOKIE_HTTPONLY=True, SESSION_COOKIE_SAMESITE="Strict")
qty = request.form.get("qty", "")
if not qty.isdigit() or not 1 <= int(qty) <= 99:      # allow-list validation on the server
    abort(400)
cur.execute("SELECT name FROM items WHERE id = ?", (item_id,))   # parameterised query
```

### Monitoring protocols

```text
# rsyslog client: forward everything over TCP+TLS to SIEM01
*.* action(type="omfwd" target="10.0.160.10" port="6514" protocol="tcp"
          StreamDriver="gtls" StreamDriverMode="1" StreamDriverAuthMode="x509/name"
          StreamDriverPermittedPeers="siem01.corp.example.com")
```

```text
! Cisco IOS: SNMPv3 authPriv, NetFlow v9 export and a SPAN session
snmp-server group SECOPS v3 priv read SECOPS-VIEW access 99
snmp-server user nms01 SECOPS v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
flow exporter FE-SIEM
 destination 10.0.160.10
 transport udp 2055
monitor session 1 source vlan 110 both
monitor session 1 destination interface GigabitEthernet1/0/24
```

OpenSCAP benchmark scan (SCAP): `oscap xccdf eval --profile xccdf_org.ssgproject.content_profile_cis_level1_server
--report report.html /usr/share/xml/scap/ssg/content/ssg-ubuntu2404-ds.xml`.

### Identity

```bash
# Keycloak admin CLI: create a user, add to a group, require TOTP at next login
kcadm.sh config credentials --server http://10.0.110.30:8080 --realm master --user admin   # prompts for password
kcadm.sh create users -r corp -s username=jdoe -s enabled=true -s 'requiredActions=["CONFIGURE_TOTP"]'
kcadm.sh update users/<id>/groups/<group-id> -r corp -s realm=corp -s userId=<id> -s groupId=<group-id> -n
```

```powershell
# Leaver: disable, remove groups, stamp description (AD module)
$u = Get-ADUser jdoe -Properties MemberOf
Disable-ADAccount $u
$u.MemberOf | ForEach-Object { Remove-ADGroupMember -Identity $_ -Members $u -Confirm:$false }
Set-ADUser $u -Description "Disabled $(Get-Date -Format s) ticket CHG-1234"
```

### Evidence handling

```bash
sudo dc3dd if=/dev/sdb of=/evidence/case42-sdb.dd hash=sha256 log=/evidence/case42-sdb.log
sha256sum /evidence/case42-sdb.dd > /evidence/case42-sdb.dd.sha256 && sha256sum -c /evidence/case42-sdb.dd.sha256
sudo avml /evidence/case42-mem.lime          # Linux memory acquisition
```

## Verification Commands

| Command | What it proves |
|---|---|
| `sudo nft -c -f ruleset.nft` / `sudo nft list ruleset -a` | Ruleset is syntactically valid; counters show which rules match (segmentation, rate limits) |
| `sudo suricata -T -c /etc/suricata/suricata.yaml` and `suricata -r cap.pcap -S local.rules -l out` | IDS configuration and rules load; rules fire on test traffic (`out/fast.log`) |
| `clamscan eicar.com` | Antivirus detects the EICAR test file |
| `getenforce`, `ls -Z`, `ausearch -m avc` | SELinux enforcing, labels correct, no unexpected denials |
| `gpresult /r`, `Get-GPResultantSetOfPolicy` | Which GPOs apply to a computer/user and in what order |
| `oscap xccdf eval ...` / Wazuh SCA results | Compliance score against a benchmark (SCAP) |
| `dig +short TXT _dmarc.example.com` (or `Resolve-DnsName -Type TXT`) | SPF/DKIM/DMARC/BIMI records published as intended |
| `curl -sI https://web01.corp.example.com/login` | `Set-Cookie` carries `Secure; HttpOnly; SameSite` |
| `gitleaks detect --source . -v` | No secrets in the repository history |
| `snmpwalk -v3 -l authPriv -u nms01 -a SHA -A ... -x AES -X ... 10.0.99.2 sysDescr` | SNMPv3 with authentication and privacy works (prompt for secrets) |
| `tshark -i eth1 -c 20` on the IDS host | Port mirror delivers copies of the monitored VLAN |
| `kcadm.sh get users -r corp -q username=jdoe` | Account exists, enabled state and required actions |
| `Get-ADUser -Filter 'Enabled -eq $true' -Properties LastLogonDate` | Dormant accounts for an access review |
| `sha256sum -c evidence.sha256` | Evidence unchanged since collection |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Users in VLAN 10 reach the database port in VLAN 110 | A broad "any" rule above the specific ones, or an `accept` policy on the forward chain | `nft list ruleset -a`, check rule order and chain policy; move specific denies up |
| IDS sees no traffic | SPAN destination wrong, monitored VLAN not in the session, NIC not promiscuous, offloading hides packets | `show monitor session 1`, `tcpdump -i eth1`, `ip link set eth1 promisc on`, `ethtool -K eth1 gro off lro off` |
| Suricata rule loads but never fires | Wrong `HOME_NET`, rule direction, missing `flow`, HTTPS content (encrypted) | `suricata -T`, test with an HTTP capture, check `HOME_NET` in `suricata.yaml` |
| SIEM flooded with one alert | Threshold too low, scanner or monitoring host not excluded | Tune with context and an expiring exception; measure rule precision |
| A log source went quiet and nobody noticed | No "no data" health alert | Add a source-silence alert per critical source |
| GPO setting not applied | Wrong OU link, security filtering, WMI filter, a later GPO overrides, client not refreshed | `gpresult /h report.html`, check LSDOU order and *Enforced*; `gpupdate /force` |
| Web app fails after enabling SELinux | Files with the wrong label or the app uses a non-standard port | `ausearch -m avc`, `restorecon`, `semanage port`, the right boolean — never `setenforce 0` as the fix |
| Legitimate mail rejected after DMARC `p=reject` | A third-party sender not in SPF and not DKIM-signing with an aligned domain | Read DMARC aggregate reports; add the sender to SPF or have it sign with your domain; use `p=none` first |
| 802.1X clients stuck in guest/quarantine VLAN | Certificate expired or untrusted, RADIUS shared secret mismatch, posture agent not running | RADIUS log (`freeradius -X`), switch `show authentication sessions`, client certificate validity |
| Vulnerability "fixed" because it vanished from the scan | Credentialed scan failed to log in | Scan report authentication status; rescan with working credentials |
| Former employee still reads SaaS data | Directory account disabled but SaaS tokens/sessions not revoked; local SaaS account | Revoke sessions/refresh tokens, deprovision via SCIM, review local accounts |
| Evidence hash mismatch | Image taken without write-blocker, file opened in a tool that modifies it, wrong file compared | Re-acquire if possible; document; always work on verified copies |

## Knowledge Check

**Q1.** A web server in the DMZ is attacked with SQL injection through a login form. The application team needs two
weeks to fix the code. Which two controls reduce the risk now, and which one fixes the root cause later?

<details><summary>Answer</summary>

A **WAF** rule (virtual patch) in front of the application and, where possible, an IPS signature reduce the risk
now. The root-cause fix is **input validation with parameterised queries** in the code, found and kept out by static
code analysis in the pipeline.

</details>

**Q2.** Your SOC wants an alert that has almost no false positives and fires when an intruder enumerates Active
Directory looking for privileged accounts. What do you deploy?

<details><summary>Answer</summary>

A **canary account** (and/or honeytoken credentials): an attractive, unused account such as `svc-backup-admin` that
no legitimate process uses. Any authentication attempt or Kerberos ticket request for it is a high-confidence alert.
It must be documented so responders know it is a decoy.

</details>

**Q3.** A laptop shows up in the DHCP and NAC logs but has no record in the CMDB. Which asset management stage failed,
and what are the security consequences?

<details><summary>Answer</summary>

**Assignment/accounting** (and possibly acquisition — it may have bypassed procurement). With no owner and no
record, nobody patches it, it may lack EDR and encryption, and nobody can be contacted in an incident. Monitoring/
asset tracking (reconciliation between discovery and the CMDB) is what detected it.

</details>

**Q4.** A scanner reports a CVSS 9.8 vulnerability on an isolated lab server and a CVSS 7.5 vulnerability that is
listed as known exploited on the Internet-facing VPN gateway. Which do you fix first and why?

<details><summary>Answer</summary>

The **VPN gateway**. Prioritisation combines severity with exploitability and exposure: a vulnerability that is
actively exploited on an Internet-facing system is far more likely to be used against you than a higher base score
on an isolated host.

</details>

**Q5.** What is the difference between SNMPv2c and SNMPv3 from a security point of view, and which port receives traps?

<details><summary>Answer</summary>

SNMPv2c authenticates with a community string sent in clear text and has no encryption. SNMPv3 adds user-based
authentication (e.g. SHA) and privacy/encryption (e.g. AES) with the `authPriv` level. Traps go to UDP **162**;
polling uses UDP 161.

</details>

**Q6.** An employee moves from Finance to Marketing and keeps their Finance group memberships. What is this called,
and which two processes should catch it?

<details><summary>Answer</summary>

**Privilege creep.** The **mover** step of provisioning/deprovisioning should remove the old access, and a periodic
**access review** by the data owners should detect any rights that remain.

</details>

**Q7.** Which statement is correct: "OAuth 2.0 authenticates users to applications" or "OAuth 2.0 lets an application
obtain limited access to a resource on behalf of a user"?

<details><summary>Answer</summary>

The second. OAuth 2.0 is an **authorisation** framework issuing access tokens. Authentication is added by OpenID
Connect (ID token) or provided by SAML.

</details>

**Q8.** A SOAR playbook disabled 400 accounts after a parsing error matched every user. Which automation
considerations failed?

<details><summary>Answer</summary>

**Guardrails** (no limit on how many objects one run may change, no protected-account list, no human approval for a
mass action), **automation logic** (no validation of parsed input or error handling) and **deployment** (the change
was not tested in a lab or staged). Process risks of automation must be designed for.

</details>

**Q9.** During a ransomware incident, the CEO asks whether to pay. Which IR activity is this, and who must be involved?

<details><summary>Answer</summary>

**Negotiation**. It is a business and legal decision involving executives, legal counsel, the cyber-insurer and
specialist negotiators, with a sanctions check. Technical teams supply facts (can we restore from backups, what data
was taken), and recovery continues in parallel.

</details>

**Q10.** You must collect evidence from a running server suspected of hosting fileless malware. What do you collect
first and how do you prove later that the evidence was not altered?

<details><summary>Answer</summary>

Follow the order of volatility: capture a **memory dump** first, then network state and running processes, then a
**bit-level copy** or snapshot of the disk. Hash every item (SHA-256) at collection, record a **chain of custody**,
store the originals read-only and analyse verified copies.

</details>

**Q11.** An attacker cleared the Security log on a domain controller. Which evidence still shows this, and which
control would have prevented the loss of the earlier events?

<details><summary>Answer</summary>

Event ID **1102** (audit log cleared) is written after clearing, and the logs already forwarded to the SIEM still
hold the earlier events. Real-time log forwarding to a central, integrity-protected store prevents the loss.

</details>

**Q12.** Why is `-all` at the end of an SPF record not enough to stop a phishing e-mail with the visible sender
`ceo@example.com` sent from a server that uses `bounce@attacker.example.net` as envelope sender?

<details><summary>Answer</summary>

SPF checks the **envelope sender** (MAIL FROM) domain, which here is the attacker's own domain, so SPF can pass.
**DMARC** requires that SPF or DKIM pass **and align** with the visible `From:` domain; with `p=reject` on
`example.com` that message is rejected.

</details>

## Labs

Lab environment and addressing: see [Module lab environment](#module-lab-environment) and the
[certification overview](../README.md). Scripts need Python 3.10+ and run on any Linux VM; where a script was
actually run while writing the lab, the lab says so and quotes the real output.

| Lab | Level | Objectives | Purpose |
|---|---|---|---|
| [01 Host Hardening Baselines with Benchmarks, SELinux, Group Policy and Application Control](labs/secplus-lab-04-01-host-hardening-baselines/README.md) | 1 Fundamentals | 4.1.b, 4.1.c, 4.1.d, 4.1.h, 4.1.l, 4.1.q, 4.4.c, 4.4.d | Harden an Ubuntu and a Windows host to a benchmark, enforce SELinux/GPO, allow-list apps, sandbox a tool, EICAR test |
| [02 Segmentation, Stateful Firewall, NIDS and a First Honeypot](labs/secplus-lab-04-02-segmentation-firewall-ids-deception/README.md) | 1 Fundamentals | 4.1.a, 4.1.e, 4.1.f, 4.1.i, 4.1.j, 4.4.e, 4.4.f | Zone firewall with nftables, rate limiting, mirrored traffic to Suricata, honeypot and honeyfile alerts |
| [03 Application Security, Secrets Scanning, Email Authentication and Content Filtering](labs/secplus-lab-04-03-appsec-secrets-email-content/README.md) | 1 Fundamentals | 4.1.k, 4.1.n, 4.1.o, 4.1.p, 4.6.e | Fix input validation and cookies, SAST and secrets scan in a CI job, sign a release, build SPF/DKIM/DMARC/BIMI, proxy and DLP basics |
| [04 Identity Basics: Accounts, SSO, MFA, Access Models and 802.1X](labs/secplus-lab-04-04-identity-sso-mfa-nac/README.md) | 1 Fundamentals | 4.1.m, 4.5.a–k | Keycloak realm with LDAP, SAML/OIDC SSO, TOTP and backup codes, account types, password policy and a first 802.1X login |
| [05 Asset Inventory, Vulnerability Scanning and Monitoring Dashboards](labs/secplus-lab-04-05-assets-vulnerabilities-monitoring/README.md) | 1 Fundamentals | 4.1.g, 4.2.a–f, 4.3.a–e, 4.4.a, 4.4.b, 4.4.g, 4.4.h | Build an inventory from discovery and MDM, reconcile it, scan, prioritise and verify findings, dashboard and NMS basics |
| [06 Automated Triage of a First Incident](labs/secplus-lab-04-06-automated-triage-first-incident/README.md) | 1 Fundamentals | 4.6.a, 4.6.b, 4.6.c, 4.6.d, 4.6.f, 4.7.a–h, 4.8.a–f | A small automation detects a brute-force-then-login, opens a ticket; you run the IR phases and preserve evidence |
| [07 NAC Posture, MDM Compliance and Access Control Models](labs/secplus-lab-04-07-nac-posture-mdm-access-models/README.md) | 2 Intermediate | 4.1.b, 4.1.g, 4.1.m, 4.2.d, 4.2.e, 4.5.b, 4.5.f, 4.5.h, 4.5.i | FreeRADIUS 802.1X with dynamic VLANs, posture to quarantine, MDM compliance, RBAC/time-based/JIT, 5 faults |
| [08 WAF, Forward Proxy, DLP and Email Gateway](labs/secplus-lab-04-08-waf-proxy-dlp-email-gateway/README.md) | 2 Intermediate | 4.1.h, 4.1.j, 4.1.k, 4.1.o, 4.1.p | ModSecurity CRS in front of a vulnerable app, Squid categories and DLP, Postfix with SPF/DKIM/DMARC checks, 5 faults |
| [09 SIEM, IDS and EDR Pipeline with Alert Tuning](labs/secplus-lab-04-09-siem-ids-edr-alert-tuning/README.md) | 2 Intermediate | 4.1.e, 4.1.f, 4.1.i, 4.1.l, 4.4.a–h, 4.8.a, 4.8.b, 4.8.f | Wazuh with syslog, NetFlow, Suricata EVE and agents; honeytoken alert; tune noisy rules; 5 faults |
| [10 Vulnerability Management Cycle with CI/CD Gates](labs/secplus-lab-04-10-vulnerability-management-cycle/README.md) | 2 Intermediate | 4.1.c, 4.1.n, 4.1.q, 4.2.a, 4.2.b, 4.2.c, 4.2.f, 4.3.a–e, 4.6.b, 4.6.e | Scope from IPAM, credentialed scans plus ZAP/Bandit, risk-based ranking (CVSS, EPSS, KEV, exposure), staged Ansible patching, exceptions, rescan, SLA/MTTR report, 5 faults |
| [11 Identity Life Cycle, Federation and Automation](labs/secplus-lab-04-11-identity-lifecycle-federation-automation/README.md) | 2 Intermediate | 4.5.a, 4.5.c, 4.5.d, 4.5.e, 4.5.g, 4.5.j, 4.5.k, 4.6.a, 4.6.c, 4.6.d, 4.6.f | HR-driven joiner/mover/leaver reconciliation with guardrails and SoD checks, AD leaver runbook, Keycloak SAML federation and assertion checks, proofing, password manager, 5 faults |
| [12 Ransomware Response and Forensics on a File Server](labs/secplus-lab-04-12-ransomware-response-forensics/README.md) | 2 Intermediate | 4.1.a, 4.1.d, 4.7.a–h, 4.8.c, 4.8.d, 4.8.e | Simulated (harmless) encryption incident: entropy scan, timeline, isolate without losing memory, hash and chain of custody, verified restore, hunt, root cause, 5 faults |
| [13 Zero Trust Segmentation Redesign with Multi-Fault Troubleshooting](labs/secplus-lab-04-13-zero-trust-segmentation-redesign/README.md) | 3 Advanced | 4.1.a, 4.1.b, 4.1.g, 4.1.i, 4.1.j, 4.1.m, 4.4.f, 4.4.h, 4.5.f, 4.5.h | Default-deny zones from an executable flow matrix tested on a namespace bench, jump-host admin, OT isolation, IDS mirror, NAC/MDM signals; 8 injected faults (two masked, one IPv6) |
| [14 Detection Engineering, XDR Correlation and Deception](labs/secplus-lab-04-14-detection-engineering-xdr-deception/README.md) | 3 Advanced | 4.1.e, 4.1.f, 4.1.i, 4.1.l, 4.4.a–h, 4.6.a, 4.6.c, 4.8.a, 4.8.b, 4.8.f | Suricata and YARA detections with positive/negative tests in CI, honeypot and DNS canary, XDR-style correlation, guarded response playbook; 8 injected faults |
| [15 Secure Pipeline and Software Asset Life Cycle](labs/secplus-lab-04-15-secure-pipeline-software-assets/README.md) | 3 Advanced | 4.1.c, 4.1.h, 4.1.n, 4.1.o, 4.1.q, 4.2.a–f, 4.3.a–e, 4.6.b, 4.6.e, 4.6.f | Release gate (secrets, SAST, SCA, licences, container baseline), CycloneDX SBOM, reproducible Ed25519-signed builds, allow-listed deployment, where-used query, end of support; 8 faults |
| [16 Identity Compromise and Business Email Compromise Response](labs/secplus-lab-04-16-identity-compromise-bec-response/README.md) | 3 Advanced | 4.1.k, 4.1.p, 4.5.a–k, 4.7.b, 4.7.d, 4.7.f, 4.7.g | Investigate MFA fatigue, token replay and legacy auth leading to BEC; mailbox persistence and lookalike domain; contain, close 15 tenant control gaps, hunt, tabletop |
| [17 Major Incident: Full-Cycle Forensic Investigation](labs/secplus-lab-04-17-major-incident-forensic-investigation/README.md) | 3 Advanced | 4.1.d, 4.2.f, 4.6.d, 4.7.a–h, 4.8.a–f | Read-only ext4 image analysis, super timeline from file metadata, web, auth, firewall, IDS and volatile data; orchestrated hunt, legal hold, report, disposal |

### References

- CompTIA Security+ V8 certification page: <https://www.comptia.org/en-us/certifications/security/v8/>
- NIST SP 800-61 Rev. 3 — Incident Response Recommendations: <https://csrc.nist.gov/pubs/sp/800/61/r3/final>
- NIST SP 800-86 — Integrating Forensic Techniques into Incident Response: <https://csrc.nist.gov/pubs/sp/800/86/final>
- NIST SP 800-88 Rev. 1 — Guidelines for Media Sanitization: <https://csrc.nist.gov/pubs/sp/800/88/r1/final>
- NIST SP 800-63B — Authentication and Lifecycle Management: <https://pages.nist.gov/800-63-4/sp800-63b.html>
- NIST SP 800-40 Rev. 4 — Enterprise Patch Management Planning: <https://csrc.nist.gov/pubs/sp/800/40/r4/final>
- NIST SP 800-92 — Guide to Computer Security Log Management: <https://csrc.nist.gov/pubs/sp/800/92/final>
- NIST SCAP: <https://csrc.nist.gov/projects/security-content-automation-protocol>
- RFC 7208 (SPF), RFC 6376 (DKIM), RFC 7489 (DMARC), RFC 6238 (TOTP), RFC 4226 (HOTP), RFC 9116 (security.txt),
  RFC 5424/5425 (syslog, syslog over TLS), RFC 7011 (IPFIX): <https://www.rfc-editor.org/>
- CIS Benchmarks: <https://www.cisecurity.org/cis-benchmarks>
- OWASP Cheat Sheet Series (input validation, session management): <https://cheatsheetseries.owasp.org/>
- Suricata documentation: <https://docs.suricata.io/>
- Wazuh documentation: <https://documentation.wazuh.com/>
- Keycloak documentation: <https://www.keycloak.org/documentation>
- FreeRADIUS documentation: <https://www.freeradius.org/documentation/>
- SELinux Project: <https://github.com/SELinuxProject>
- Group Policy overview (Microsoft Learn): <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-overview>

## ملخص بالعربية

تغطي هذه الوحدة المجال الرابع من امتحان CompTIA Security+ ‏(SY0-801) وهو **عمليات الأمن**، وهو أكبر المجالات وزناً
في السجل (27٪). نبدأ بـ**الضوابط التخفيفية**: تقسيم الشبكة إلى مناطق (Segmentation) بسياسة "المنع افتراضياً"،
والتحكم في الوصول بأقل صلاحية، وتقوية الأنظمة (Hardening) وفق معايير CIS، وتشغيل الملفات المشبوهة في بيئة معزولة
(Sandbox)، وتقنيات الخداع مثل **Honeypot وHoneynet وHoneyfile وHoneytoken** وحساب الكناري التي تعطي تنبيهات شبه
خالية من الإنذارات الكاذبة، وإدارة الأجهزة المحمولة **MDM**، والتحكم في التطبيقات بقوائم السماح والمنع، وأنظمة كشف
ومنع التسلل **NIDS/NIPS وHIDS/HIPS وWIPS**، والجدران النارية بأنواعها (قواعد، طبقة 4 وطبقة 7، WAF، UTM، تحديد
معدل الطلبات)، وتصفية المحتوى ومنع تسرب البيانات **DLP** عبر وكيل مركزي أو وكيل على الجهاز، وحماية الأجهزة الطرفية
(مضاد الفيروسات وEDR وXDR)، والتحكم في الوصول إلى الشبكة **NAC** عبر 802.1X وبوابة الضيوف وفحص امتثال الجهاز،
وفحص الأسرار في المستودعات، وأمن التطبيقات (التحقق من المدخلات، ملفات تعريف الارتباط الآمنة، التحليل الساكن للكود،
توقيع الكود)، وأمن البريد (**SPF وDKIM وDMARC وBIMI**)، وأمن أنظمة التشغيل (Group Policy وSELinux). ثم ندرس **دورة
حياة الأصول** من التخطيط والشراء والتعيين والتتبع حتى الإتلاف الآمن، و**إدارة الثغرات**: الاكتشاف بالفحص وIPAM
وCSPM ومراجعة الكود، ثم ترتيب الأولويات حسب الخطورة وقابلية الاستغلال ونتائج اختبار الاختراق، ثم المعالجة والتحقق
وإعداد التقارير الداخلية والخارجية (برامج المكافآت وسياسات الإفصاح المسؤول). وفي **المراقبة** نشرح تجميع السجلات
والتنبيه والأرشفة وضبط التنبيهات، وأدوات SIEM والوكلاء والمعايير وماسحات الثغرات وحلل الحزم، وبروتوكولات
NetFlow وSNMP وsyslog وSCAP، ونسخ المنافذ (Port mirroring) ولوحات المعلومات وأنظمة إدارة الشبكة. وفي **إدارة الهوية
والوصول** نغطي إنشاء الحسابات وإلغاءها (المنضم والمنتقل والمغادر)، والتحقق من الهوية، والاتحاد والدخول الموحد
(SAML وLDAP وOAuth)، وأنواع الحسابات بما فيها حسابات الطوارئ، والمصادقة متعددة العوامل، ونماذج التحكم في الوصول
(القواعد، الأدوار، الوقت، الإلزامي، التقديري، الوصول في الوقت المناسب JIT)، ومراجعة الصلاحيات ومفاهيم كلمات المرور
ومفاتيح المرور (Passkeys). ثم **الأتمتة والتنسيق**: حالات الاستخدام وضوابط الأمان (Guardrails) والمخاطر وقدرات الذكاء
الاصطناعي وCI/CD الآمن. وأخيراً **الاستجابة للحوادث** بمراحلها من التحضير حتى الدروس المستفادة وتحليل السبب الجذري،
و**الأدلة الرقمية**: أنواع السجلات ومصادر البيانات وسلامة الملفات والسجلات بالبصمات (Hash) وسلسلة الحيازة، وصور
الذاكرة والنسخ على مستوى البت واللقطات، وأصحاب المصلحة (الموارد البشرية والمالية والقانونية) وتقنيات تحليل السجلات.
جميع المعامل تعمل في بيئة معزولة يملكها المتعلم وببيانات اصطناعية فقط.
