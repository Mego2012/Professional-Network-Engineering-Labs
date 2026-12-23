# Module 05 — Incident Handling

**Scope:** Exam — Cisco CCST Cybersecurity 100-160, domain 5.0 Incident Handling (objectives 5.1–5.4)

An *event* is anything observable (a log-on, a packet, a file change). An **incident** is an
event — or a set of events — that violates security policy or threatens confidentiality,
integrity or availability. This module explains how a security operations team watches events,
decides when something is an incident and must be escalated, investigates it with recognised
models (Cyber Kill Chain, MITRE ATT&CK, Diamond Model), handles digital evidence so it stays
trustworthy, meets legal reporting duties (GDPR, HIPAA, PCI DSS, FERPA, FISMA) and follows a
documented incident response life cycle (NIST SP 800-61).

> **Lab safety and ethics.** Attack activity in the labs is generated only between lab VMs you
> own (failed log-ins, an nmap scan, a benign "exfiltration" of dummy text). Logs used for
> investigations are synthetic. Evidence handling is practised on lab data — never collect
> evidence from devices you are not authorised to examine.

## Learning Objectives

After this module you can:

- Explain the role of a SIEM and of SOAR, and monitor logs and packet captures to identify suspicious events as they occur (5.1).
- Triage an alert and decide, with an escalation matrix, when and to whom to escalate (5.1).
- Map attacker activity to the Cyber Kill Chain, MITRE ATT&CK tactics/techniques and the Diamond Model, and describe TTPs (5.2).
- Identify sources of evidence (artefacts), preserve them in order of volatility, hash them and keep a chain of custody (5.2).
- Explain how GDPR, HIPAA, PCI DSS, FERPA and FISMA affect incident handling, including reporting and notification requirements (5.3).
- Describe incident response policy, plan and procedure elements and the NIST SP 800-61 life cycle: preparation; detection and analysis; containment, eradication and recovery; post-incident activity (5.4).

## Exam Mapping

| Objective (CCST Cybersecurity 100-160) | Keywords | Covered in |
|---|---|---|
| 5.1 Monitor security events and know when escalation is required | Role of SIEM and SOAR; monitoring network data (packet captures, log file entries); identifying suspicious events as they occur | Key Concepts §1–§3; Labs 05-01, 05-04, 05-06, 05-07 |
| 5.2 Explain digital forensics and attack attribution processes | Cyber Kill Chain, MITRE ATT&CK, Diamond Model; TTP; sources of evidence (artefacts); evidence handling (preservation, chain of custody) | Key Concepts §4–§5; Labs 05-03, 05-04, 05-06 |
| 5.3 Explain the impact of compliance frameworks on incident handling | GDPR, HIPAA, PCI DSS, FERPA, FISMA; reporting and notification requirements | Key Concepts §6; Labs 05-02, 05-05, 05-07 |
| 5.4 Describe the elements of cybersecurity incident response | Policy, plan and procedure elements; NIST SP 800-61 sections 2.3, 3.1–3.4 | Key Concepts §7–§8; Labs 05-02, 05-05, 05-06, 05-07 |

## Key Concepts

### 1. SIEM and SOAR

| | **SIEM** (Security Information and Event Management) | **SOAR** (Security Orchestration, Automation and Response) |
|---|---|---|
| Purpose | Collect, normalise, store and **correlate** logs and events from many sources; raise alerts; support search and reporting | **Act** on alerts: enrich, decide and respond through automated or semi-automated **playbooks**; manage cases |
| Inputs | Syslog, Windows events, firewall/IDS/EDR logs, cloud audit logs, flow data | SIEM alerts, threat intelligence, ticketing, asset inventory |
| Outputs | Alerts, dashboards, compliance reports, long-term log retention | Enriched cases, containment actions (block IP, disable account, isolate host), notifications, metrics |
| Examples | Wazuh, Elastic/ELK, Security Onion, Splunk, Microsoft Sentinel, IBM QRadar | Shuffle, TheHive/Cortex, Splunk SOAR, Sentinel playbooks, Cortex XSOAR |

```mermaid
flowchart LR
    S1["Endpoints<br/>(Windows events, Sysmon, auditd)"] --> SIEM
    S2["Network<br/>(firewall, IDS, NetFlow, pcap)"] --> SIEM
    S3["Servers and cloud<br/>(syslog, audit logs)"] --> SIEM
    SIEM["SIEM<br/>normalise, correlate, alert"] --> A{"Alert"}
    A --> SOAR["SOAR playbook<br/>enrich, decide, act"]
    SOAR --> T1["Tier 1 analyst<br/>triage"]
    T1 -- "true positive, above threshold" --> T2["Tier 2 / IR team"]
    SOAR -. "auto-contain low-risk cases" .-> X["Block IP / disable account / isolate"]
```

### 2. Monitoring network data and logs

| Data source | Shows | Example of a suspicious pattern |
|---|---|---|
| **Packet capture** (pcap — tcpdump, Wireshark, Zeek, Security Onion) | Full content and timing of traffic | DNS queries to random-looking names, clear-text credentials, large outbound POSTs, beacons at fixed intervals |
| **Flow data** (NetFlow/IPFIX) | Who talked to whom, how much, when (no content) | One internal host contacting hundreds of hosts on 445 (worm/scan) |
| **Firewall logs** | Allowed/denied connections | Many denies from one source across many ports (scan), outbound to rare countries/ports |
| **IDS/IPS alerts** (Suricata, Snort) | Signature or anomaly matches | ET SCAN / exploit signatures |
| **Authentication logs** (4625, `Failed password`) | Log-in attempts | Brute force, password spraying (one password, many users), impossible travel |
| **Web server logs** (`access.log`) | HTTP requests | `../` traversal, `' OR 1=1`, scanners' user agents, 404 storms |
| **Endpoint logs** (Sysmon, EDR) | Processes, persistence, network per process | Office spawning PowerShell, new services, encoded commands |

**Identifying suspicious events as they occur** means real-time alerting rules (threshold:
"5 failures in 2 minutes"; sequence: "failures then success from the same IP"; rarity: "first
time this host contacts this domain") plus a human who looks at the alert **promptly**.

### 3. Triage and escalation

Alert outcomes: **true positive** (real malicious activity), **false positive** (alert, nothing
bad), **benign true positive** (real but authorised, e.g. the pen test), **false negative**
(missed — found later).

| Severity | Examples | Escalate to | Time |
|---|---|---|---|
| Low | Single failed log-in burst stopped by lockout; blocked scan from the Internet | Handle in Tier 1, document | Next business day |
| Medium | Malware detected and quarantined on one host; successful log-in after failures from internal IP | Tier 2 | Within 4 hours |
| High | Confirmed compromise of a user account; malware not removed; scanning from an internal host | IR lead + IT manager | Within 1 hour |
| Critical | Ransomware spreading, data exfiltration of regulated data, domain admin compromise | IR lead, management, legal/privacy officer (notification clocks may start) | Immediately, 24 × 7 |

Escalate when: the activity is confirmed or likely malicious *and* exceeds your authority or
playbook; regulated data may be involved; several hosts/accounts are affected; containment
needs business approval; or you are unsure — escalating a doubt is cheaper than hiding an
incident.

### 4. Attack models and TTPs

**Lockheed Martin Cyber Kill Chain** (7 phases, from the attacker's view):

| # | Phase | Example | Defender opportunity |
|---|---|---|---|
| 1 | Reconnaissance | Scan of the web server, LinkedIn research | Detect scans, limit public info |
| 2 | Weaponization | Build a malicious document | (Not visible to defender) |
| 3 | Delivery | Phishing e-mail, exposed RDP | E-mail filtering, MFA |
| 4 | Exploitation | Macro runs, vulnerable service exploited | Patching, application control |
| 5 | Installation | Scheduled task, web shell | EDR, Sysmon persistence alerts |
| 6 | Command and Control (C2) | Beacon over HTTPS | DNS/proxy monitoring, egress filtering |
| 7 | Actions on Objectives | Data theft, encryption | DLP, backups, segmentation |

**MITRE ATT&CK** is a knowledge base of real adversary behaviour: **tactics** (the *why* —
14 Enterprise tactics such as Reconnaissance, Initial Access, Execution, Persistence, Privilege
Escalation, Defense Evasion, Credential Access, Discovery, Lateral Movement, Collection, Command
and Control, Exfiltration, Impact) and **techniques/sub-techniques** (the *how*, with IDs):

| Technique | ID |
|---|---|
| Active Scanning | T1595 |
| Exploit Public-Facing Application | T1190 |
| Phishing | T1566 |
| Valid Accounts | T1078 |
| Brute Force (Password Guessing) | T1110 (T1110.001) |
| Command and Scripting Interpreter: PowerShell | T1059.001 |
| Scheduled Task/Job: Scheduled Task | T1053.005 |
| Create Account: Local Account | T1136.001 |
| Indicator Removal: Clear Windows Event Logs | T1070.001 |
| Application Layer Protocol: Web Protocols | T1071.001 |
| Exfiltration Over C2 Channel | T1041 |
| Data Encrypted for Impact | T1486 |

**TTPs** — *Tactics, Techniques and Procedures*: the behaviour pattern of an attacker. Procedures
are the concrete implementation (the exact command line). TTPs are harder for attackers to
change than IP addresses or file hashes (the "Pyramid of Pain"), so detections built on TTPs
last longer.

**Diamond Model of Intrusion Analysis**: every event links four features —

```mermaid
flowchart TB
    ADV["Adversary<br/>(who: operator, group, persona)"] --- CAP["Capability<br/>(tools, malware, exploits)"]
    ADV --- INF["Infrastructure<br/>(IPs, domains, C2 servers, e-mail accounts)"]
    CAP --- VIC["Victim<br/>(organisation, person, asset, data)"]
    INF --- VIC
```

Analysts pivot: from a known C2 domain (infrastructure) find other victims; from a malware
family (capability) find other infrastructure. **Attribution** — naming the actor — is hard,
slow and often unnecessary for defence; focus first on behaviour and scope.

### 5. Digital forensics: evidence sources and handling

**Sources of evidence (artefacts):**

| Source | Examples | Volatility |
|---|---|---|
| CPU registers, cache, **memory (RAM)** | Running processes, network connections, decrypted keys, injected code | Highest — lost at power-off |
| Network state | ARP cache, routing table, open connections | High |
| Running processes, logged-on users, temp files | `netstat`, process list | High |
| **Disk** | Files, deleted files, registry hives, browser history, prefetch, `$MFT`, Linux `~/.bash_history` | Medium |
| **Logs** (local and central) | Event logs, syslog, SIEM, firewall, proxy, cloud audit | Medium (rotation!) |
| Remote/backup media, archives | Backups, snapshots, tapes | Low |

**Order of volatility** (RFC 3227): collect the most volatile first.

**Preserving digital evidence**:

- Document everything: who, what, when (UTC), where, how, with which tool and version.
- Work on **copies**: forensic image (bit-for-bit, e.g. `dd`/`dc3dd`/FTK Imager) with a **write blocker** for physical disks; mount read-only.
- **Hash** the original and the copy (SHA-256; MD5/SHA-1 still often recorded for legacy tools) — identical hashes prove the copy is exact and unchanged.
- Store evidence in access-controlled, tamper-evident storage; keep originals sealed.
- Keep clocks synchronised (NTP) and record time zones.

**Chain of custody**: a continuous written record of every person who collected, handled,
transferred, stored or analysed an item, with date/time, purpose and the item's hash/seal
number. A gap in the chain can make evidence inadmissible in court or in a disciplinary hearing.

### 6. Compliance frameworks and notification

| Framework | Who / what | Incident impact and notification (summary — always check current text and legal advice) |
|---|---|---|
| **GDPR** (EU) | Personal data of people in the EU | Controller notifies the supervisory authority **without undue delay and, where feasible, within 72 hours** of becoming aware of a personal-data breach (Art. 33) unless unlikely to result in risk; informs data subjects without undue delay when the risk to them is **high** (Art. 34); processors notify the controller without undue delay; document all breaches |
| **HIPAA** (US) — Breach Notification Rule | Covered entities and business associates; unsecured PHI | Notify affected individuals **without unreasonable delay and no later than 60 calendar days** after discovery; HHS within 60 days if **500 or more** individuals (smaller breaches: annual log to HHS within 60 days after the calendar year ends); prominent media in a state/jurisdiction when more than 500 residents are affected; business associates notify the covered entity |
| **PCI DSS** (card brands) | Merchants and service providers with cardholder data | Requirement 12.10: an incident response plan that includes notifying the **payment brands and acquirer**; timelines are set by card-brand rules and contracts (often "immediately"/within 24–72 h); forensic investigation by a PCI Forensic Investigator (PFI) may be required |
| **FERPA** (US) | Education records at schools/universities receiving US Dept. of Education funds | Protects confidentiality of student records; FERPA itself sets **no fixed breach-notification deadline**, but unauthorised disclosure is a violation the Department can enforce, the institution must record disclosures, and **state breach laws** usually require notification |
| **FISMA** (US) | Federal agencies and contractors operating federal systems | Agencies run NIST-based IR programmes and report incidents to **CISA** (US-CERT) — current federal guidelines require reporting within **1 hour** of identification at the agency's SOC level; major incidents are also reported to Congress (OMB guidance) |

Common elements: know which data you hold (classification), involve legal/privacy early, record
the **discovery time** (clocks start there), preserve evidence, and use pre-approved notification
templates.

### 7. Policy, plan and procedure (NIST SP 800-61 Rev. 2, section 2.3)

| Document | Answers | Typical elements |
|---|---|---|
| **Policy** | *Why* and *who* — management's commitment | Statement of management commitment; purpose and objectives; scope; definitions of incidents and related terms; organisational structure, roles, responsibilities and authority (e.g. to disconnect equipment); prioritisation/severity ratings; performance measures; reporting and contact forms |
| **Plan** | *How the capability works* — the roadmap | Mission; strategies and goals; senior management approval; organisational approach to IR; how the IR team communicates with the rest of the organisation and outside parties; metrics for capability and effectiveness; roadmap for maturing the capability; how the programme fits the organisation |
| **Procedures** | *Step by step* — what to do | Standard operating procedures (SOPs) per incident type and phase, checklists, forms, technical steps (e.g. "isolate a workstation", "collect memory", "reset a compromised account") |

Rev. 2 also discusses sharing information with outside parties (law enforcement, media, ISPs,
CERTs, vendors, affected parties) and choosing a team model (central, distributed, coordinating;
employees, partially or fully outsourced).

### 8. NIST incident response life cycle (SP 800-61 Rev. 2, sections 3.1–3.4)

```mermaid
flowchart LR
    P["3.1 Preparation"] --> D["3.2 Detection and Analysis"]
    D --> C["3.3 Containment, Eradication and Recovery"]
    C --> D
    C --> PI["3.4 Post-Incident Activity"]
    PI --> P
```

| Phase | Key activities |
|---|---|
| **3.1 Preparation** | IR policy/plan/procedures, team and contacts, jump kit and tools, secure communications, logging and baselines, training and exercises, **preventing** incidents (risk assessments, hardening, awareness) |
| **3.2 Detection and Analysis** | Attack vectors; signs: **precursors** (something may happen) and **indicators** (it has happened or is happening); sources (SIEM, IDS, AV, logs, people); analysis (profile normal behaviour, correlate, synchronise clocks, keep a knowledge base); documentation; **prioritisation** by functional impact, information impact and recoverability; notification |
| **3.3 Containment, Eradication and Recovery** | Containment strategy chosen by damage, need to preserve evidence, availability, resources, effectiveness, duration; evidence gathering and handling (chain of custody); identifying the attacking hosts; **eradication** (delete malware, disable breached accounts, fix vulnerabilities); **recovery** (restore from clean backups, rebuild, patch, tighten controls, monitor) |
| **3.4 Post-Incident Activity** | **Lessons learned** meeting (what happened, how well did we do, what would we change), using collected incident data (metrics), evidence retention |

**Note on versions:** NIST published SP 800-61 **Revision 3** in April 2025, which replaces
Rev. 2 and maps incident response onto the NIST Cybersecurity Framework 2.0 functions (Govern,
Identify, Protect, Detect, Respond, Recover). The CCST objective explicitly cites the Rev. 2
section numbers above, so learn that life cycle for the exam and know that Rev. 3 exists.

## Configuration Reference

```bash
# Wazuh all-in-one (lab SIEM) — check the current version in the Wazuh quickstart before running
curl -sO https://packages.wazuh.com/4.x/wazuh-install.sh && sudo bash ./wazuh-install.sh -a
# Capture and quick analysis
sudo tcpdump -i ens3 -nn -w incident.pcap 'host 10.0.110.30'
tshark -r incident.pcap -q -z conv,tcp
tshark -r incident.pcap -Y 'http.request' -T fields -e frame.time -e ip.src -e http.request.method -e http.request.uri
# Evidence hashing and imaging
sha256sum evidence/* | tee evidence-sha256.txt
sudo dc3dd if=/dev/sdb of=disk.img hash=sha256 log=disk.img.log
sudo mount -o ro,loop,noexec disk.img /mnt/evidence
```

```powershell
Get-FileHash -Algorithm SHA256 .\Security.evtx
wevtutil epl Security C:\Evidence\Security.evtx
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625; StartTime=(Get-Date).AddHours(-1)}
```

## Verification Commands

| Command | What to look for |
|---|---|
| Wazuh dashboard → Security events | Alerts with rule ID, level, agent, timestamp; drill into the raw log |
| `sudo /var/ossec/bin/agent_control -l` (Wazuh manager) | Agents *Active* |
| `tshark -r file.pcap -q -z io,stat,60` | Traffic spikes per minute |
| `sha256sum -c evidence-sha256.txt` | All `OK` = evidence unchanged |
| Chain-of-custody log | Every transfer has who, when, purpose, hash |
| Timeline (lab 05-06) | Events in UTC, ordered, each with a source reference |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| SIEM shows no events from a host | Agent not connected, firewall blocks 1514/1515 (Wazuh), wrong manager IP | Check agent status/logs, open ports, re-register |
| Alert flood, analysts ignore alerts | Untuned rules, no thresholds | Tune, suppress known benign, add context; measure false-positive rate |
| Events appear in the wrong order | Clocks not synchronised, mixed time zones | NTP everywhere; normalise to UTC in timelines |
| Hash of evidence changed | File modified (opened read-write, mounted rw) or wrong file | Always work on copies, mount read-only; document and investigate |
| Notification deadline missed | Discovery time not recorded, legal not involved | Record discovery time in the ticket; include legal/privacy in the escalation matrix |

## Knowledge Check

**Q1.** What is the main difference between a SIEM and a SOAR platform?

<details><summary>Answer</summary>

A SIEM collects, correlates and alerts on events (and stores logs); SOAR orchestrates and automates the response to alerts through playbooks and case management.

</details>

**Q2.** An analyst sees 40 failed SSH logins from 10.0.110.66 followed by a successful login for `backup`. Which ATT&CK techniques fit and should it be escalated?

<details><summary>Answer</summary>

Brute Force (T1110) followed by Valid Accounts (T1078). Yes — a likely successful compromise is at least *high*; escalate to Tier 2/IR, disable the account and investigate what the session did.

</details>

**Q3.** Put in order of volatility: disk image, RAM, archived backups, network connections.

<details><summary>Answer</summary>

RAM → network connections → disk image → archived backups.

</details>

**Q4.** Why is a hash recorded in the chain-of-custody form?

<details><summary>Answer</summary>

It proves that the evidence examined later is bit-for-bit the same as what was collected; any change produces a different hash.

</details>

**Q5.** Name the four features of the Diamond Model.

<details><summary>Answer</summary>

Adversary, capability, infrastructure, victim.

</details>

**Q6.** Which Cyber Kill Chain phase does a scheduled task created by malware belong to?

<details><summary>Answer</summary>

Installation (persistence).

</details>

**Q7.** Under GDPR, within what time should the supervisory authority normally be notified of a personal-data breach?

<details><summary>Answer</summary>

Without undue delay and, where feasible, not later than 72 hours after becoming aware of it (unless the breach is unlikely to result in a risk to people's rights and freedoms).

</details>

**Q8.** Which NIST SP 800-61 Rev. 2 phase includes the lessons-learned meeting?

<details><summary>Answer</summary>

Post-Incident Activity (section 3.4).

</details>

**Q9.** What is the difference between a precursor and an indicator?

<details><summary>Answer</summary>

A precursor suggests an incident may occur in future (e.g. a vulnerability scan, a threat announcement); an indicator suggests an incident has occurred or is occurring (e.g. AV alert, unusual outbound traffic).

</details>

**Q10.** Which document — policy, plan or procedure — defines who has the authority to disconnect a server during an incident?

<details><summary>Answer</summary>

The policy (roles, responsibilities and levels of authority).

</details>

## Labs

| Lab | Level | Objectives | Description |
|---|---|---|---|
| [ccst-lab-05-01-siem-monitoring-and-escalation](labs/ccst-lab-05-01-siem-monitoring-and-escalation/README.md) | Fundamentals | 5.1 | Wazuh all-in-one with Windows and Linux agents, generate failed log-ins, a new admin account and a file-integrity change, watch alerts arrive, confirm with tcpdump, triage with a form and escalate with a matrix |
| [ccst-lab-05-02-ir-plan-and-compliance-basics](labs/ccst-lab-05-02-ir-plan-and-compliance-basics/README.md) | Fundamentals | 5.3, 5.4 | Write an IR policy, plan and procedure set from templates checked against NIST 800-61 §2.3, map four data types to GDPR/HIPAA/PCI DSS/FERPA/FISMA duties, run a short four-phase tabletop and compute notification deadlines |
| [ccst-lab-05-03-evidence-hashing-and-chain-of-custody](labs/ccst-lab-05-03-evidence-hashing-and-chain-of-custody/README.md) | Fundamentals | 5.2 | Collect volatile data and logs in order of volatility, image a virtual disk with dc3dd, hash everything, keep a hash-chained custody log, prove tamper detection and identify artefacts |
| [ccst-lab-05-04-packet-and-log-correlation-attack-mapping](labs/ccst-lab-05-04-packet-and-log-correlation-attack-mapping/README.md) | Intermediate | 5.1, 5.2 | Generate a lab attack chain (scan, SSH brute force, log-in, tool download, dummy exfiltration), detect it in pcap with tshark and in logs/SIEM, map it to the Kill Chain, ATT&CK and the Diamond Model, preserve the evidence |
| [ccst-lab-05-05-regulated-data-breach-tabletop](labs/ccst-lab-05-05-regulated-data-breach-tabletop/README.md) | Intermediate | 5.3, 5.4 | Facilitated tabletop for a university clinic breach touching FERPA, HIPAA, PCI DSS, GDPR and a FISMA-covered grant system, with a live containment inject on a lab VM, notification timeline script and communications |
| [ccst-lab-05-06-incident-investigation-timeline-and-attribution](labs/ccst-lab-05-06-incident-investigation-timeline-and-attribution/README.md) | Advanced | 5.1, 5.2, 5.4 | Investigate a synthetic multi-source incident: verify evidence hashes, normalise mixed time zones into one UTC timeline, find patient zero and scope, map TTPs, build a Diamond Model, and write a NIST-phased incident report |
| [ccst-lab-05-07-soar-playbook-and-post-incident-review](labs/ccst-lab-05-07-soar-playbook-and-post-incident-review/README.md) | Advanced | 5.1, 5.3, 5.4 | Build a Python SOAR-style playbook (enrich, score, escalate, contain in dry-run, flag notification duties), wire Wazuh active response for SSH brute force, compute MTTD/MTTR and run a lessons-learned review |

### References

- NIST SP 800-61 Rev. 2, *Computer Security Incident Handling Guide* (2012) and Rev. 3 (2025): <https://csrc.nist.gov/pubs/sp/800/61/r2/final>, <https://csrc.nist.gov/pubs/sp/800/61/r3/final>
- RFC 3227, *Guidelines for Evidence Collection and Archiving*: <https://www.rfc-editor.org/rfc/rfc3227>
- MITRE ATT&CK: <https://attack.mitre.org/>
- Lockheed Martin Cyber Kill Chain: <https://www.lockheedmartin.com/en-us/capabilities/cyber/cyber-kill-chain.html>
- Caltagirone, Pendergast, Betz, *The Diamond Model of Intrusion Analysis* (2013)
- GDPR Articles 33–34: <https://eur-lex.europa.eu/eli/reg/2016/679/oj>
- HHS Breach Notification Rule: <https://www.hhs.gov/hipaa/for-professionals/breach-notification/>
- PCI DSS v4.0.1 (Requirement 12.10): <https://www.pcisecuritystandards.org/document_library/>
- US Dept. of Education Student Privacy (FERPA): <https://studentprivacy.ed.gov/>
- CISA Federal Incident Notification Guidelines: <https://www.cisa.gov/federal-incident-notification-guidelines>
- Wazuh documentation: <https://documentation.wazuh.com/>

## ملخص بالعربية

**الحدث** هو أي شيء يمكن ملاحظته، و**الحادث الأمني** هو حدث يخالف سياسة الأمن أو يهدد السرية أو السلامة أو التوفر.
نظام **SIEM** يجمع السجلات من الأجهزة والشبكة ويربط بينها ويطلق التنبيهات، ونظام **SOAR** ينفذ **Playbooks** آلية
لإثراء التنبيه واتخاذ إجراء مثل حظر عنوان أو تعطيل حساب. نراقب **التقاط الحزم** وسجلات الدخول والجدار الناري والويب
لاكتشاف الأحداث المشبوهة فور حدوثها، ونستخدم **مصفوفة التصعيد** لمعرفة متى نرفع الحادث إلى المستوى الأعلى أو الإدارة أو
الفريق القانوني.

لتحليل الهجمات نستخدم **Cyber Kill Chain** بمراحلها السبع، وإطار **MITRE ATT&CK** بتكتيكاته وتقنياته، و**Diamond Model**
بعناصره الأربعة: المهاجم والقدرة والبنية التحتية والضحية، ونصف سلوك المهاجم بمصطلح **TTPs**. مصادر الأدلة تشمل الذاكرة
والاتصالات والقرص والسجلات، ونجمعها حسب **ترتيب التطاير** من الأكثر تطايراً إلى الأقل، ونحسب **Hash** لكل دليل، ونسجل
**سلسلة الحيازة Chain of Custody** لكل من تعامل مع الدليل ومتى.

أطر الامتثال تفرض واجبات إبلاغ: **GDPR** يطلب إبلاغ السلطة الرقابية خلال 72 ساعة حيثما أمكن، و**HIPAA** يطلب إبلاغ الأفراد
خلال 60 يوماً كحد أقصى، و**PCI DSS** يطلب خطة استجابة تشمل إبلاغ شركات البطاقات والبنك المستحوذ، و**FERPA** يحمي سجلات
الطلاب، و**FISMA** يلزم الجهات الفيدرالية الأمريكية بالإبلاغ إلى CISA. أخيراً تحدد وثيقة **NIST SP 800-61** عناصر
السياسة والخطة والإجراءات (القسم 2.3) ودورة الاستجابة: **التحضير**، ثم **الاكتشاف والتحليل**، ثم **الاحتواء والاستئصال
والتعافي**، ثم **أنشطة ما بعد الحادث** مثل اجتماع الدروس المستفادة.
