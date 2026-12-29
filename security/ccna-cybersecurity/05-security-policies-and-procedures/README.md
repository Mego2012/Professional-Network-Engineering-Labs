# Module 05 — Security Policies and Procedures

**Scope:** Exam — Cisco CCNA Cybersecurity 200-201 v1.2 (formerly CyberOps Associate CBROPS), domain 5.0 Security
Policies and Procedures (objectives 5.1–5.11). Part of the [CCNA Cybersecurity track](../README.md).

A SOC analyst spends less time watching packets than people expect and more time applying **process**: knowing
what the organisation owns and how it should look (management disciplines, profiles), knowing which data matters
(protected data), and handling an incident the same disciplined way every time (NIST SP 800-61 for incident
handling, NIST SP 800-86 for evidence), described in shared models (Cyber Kill Chain, Diamond Model) and measured
with metrics. This module explains each of those keywords at analyst depth. The CCST Cybersecurity module
[05 Incident Handling](../../ccst-cybersecurity/05-incident-handling/README.md) is the beginner-level companion;
here the focus is on analysis, measurement and correct use of the frameworks.

> **Lab safety and ethics.** All "attack" activity in the labs runs between lab VMs you own on an isolated
> segment, and every script that scans or guesses passwords refuses targets outside the lab subnet. All data —
> logs, flows, patient records, card numbers, case files — is synthetic: names are fictional, card numbers are
> public test numbers, SSN-format values use the never-issued 9xx range, and addresses come from RFC 1918 and
> RFC 5737. Never collect evidence from, or scan, systems you are not authorised to examine.

## Learning Objectives

After this module you can:

- Describe asset, configuration, mobile device, patch and vulnerability management and how they depend on each other (5.1).
- List the elements of an incident response policy, plan and procedure as described in NIST SP 800-61 (5.2).
- Apply the NIST incident handling process to an event, from event/incident decision to lessons learned (5.3).
- Map activities to the four NIST phases: preparation; detection and analysis; containment, eradication and recovery; post-incident activity (5.4).
- Map stakeholders — internal and external, including CMMC/DFARS reporting duties — to each phase (5.5).
- Explain NIST SP 800-86 evidence collection order, data integrity, data preservation and volatile data collection (5.6).
- Build and use network profiles (throughput, session duration, ports used, critical asset address space) (5.7).
- Build and use server profiles (listening ports, logged-in users/service accounts, processes, tasks, applications) (5.8).
- Identify PII, PSI, PHI and intellectual property in a network (5.9).
- Classify intrusion events with the Cyber Kill Chain and the Diamond Model of Intrusion Analysis (5.10).
- Relate SOC metrics (time to detect, contain, respond, control) to the scope of an incident (5.11).

## Exam Mapping

| Objective (200-201 v1.2) | Topic ids | Key Concepts | Labs |
|---|---|---|---|
| 5.1 Describe management concepts | 5.1.a asset, 5.1.b configuration, 5.1.c mobile device, 5.1.d patch, 5.1.e vulnerability | §1 | 05-01, 05-07, 05-11 |
| 5.2 Elements of an IR plan (NIST SP 800-61) | 5.2 | §2 | 05-04, 05-09, 05-10 |
| 5.3 Apply the incident handling process to an event | 5.3 | §2.4, §3 | 05-04, 05-06, 05-09, 05-10 |
| 5.4 Map elements to the NIST steps of analysis | 5.4.a–d | §3 | 05-04, 05-09, 05-10 |
| 5.5 Map stakeholders against the NIST IR categories (CMMC, NIST SP 800-61) | 5.5.a–d | §4 | 05-04, 05-09, 05-10 |
| 5.6 NIST SP 800-86 concepts | 5.6.a order, 5.6.b integrity, 5.6.c preservation, 5.6.d volatile data | §5 | 05-05, 05-09, 05-10 |
| 5.7 Network profiling elements | 5.7.a–d | §6 | 05-02, 05-08, 05-11 |
| 5.8 Server profiling elements | 5.8.a–e | §7 | 05-02, 05-08, 05-11 |
| 5.9 Identify protected data | 5.9.a PII, 5.9.b PSI, 5.9.c PHI, 5.9.d IP | §8 | 05-03, 05-08, 05-11 |
| 5.10 Kill Chain and Diamond Model | 5.10 | §9 | 05-06, 05-09, 05-10 |
| 5.11 SOC metrics and scope analysis | 5.11 | §10 | 05-06, 05-09, 05-10 |

Objective wording and ids follow the official Cisco exam topics document (v1.2, July 2025) recorded in
`certifications/ccnacbr-200-201-v1.2.yaml`. Cisco does not publish weights per sub-item; check the current exam page
before booking.

## Key Concepts

### 1. Management concepts (5.1)

The five disciplines answer five questions. A SOC depends on all of them: an alert about an IP address is useless
without asset data; "is this normal?" needs a configuration baseline; "can this be exploited here?" needs patch and
vulnerability data.

| Discipline | Question it answers | Typical records and tools | What the SOC uses it for |
|---|---|---|---|
| **Asset management** (5.1.a) | What do we own, where is it, who owns it, how critical is it, what data does it hold? | CMDB, discovery scans (nmap, ARP/DHCP logs), agent inventories, cloud asset APIs | Enrich alerts (owner, criticality), spot unknown or retired-but-alive hosts, scope incidents |
| **Configuration management** (5.1.b) | Does each system match its approved, hardened baseline? Who changed what? | Baselines (CIS Benchmarks, internal standards), Ansible/SCCM/GPO, drift reports, change records (CAB) | Unauthorised changes are often the first sign of compromise; drift explains vulnerabilities |
| **Mobile device management** (5.1.c) | Are phones/tablets enrolled, encrypted, locked, up to date and not rooted? | MDM/UEM (Intune, Jamf, open-source alternatives), compliance policies, conditional access, selective wipe | Block non-compliant devices, wipe lost ones, know which mobiles hold protected data |
| **Patch management** (5.1.d) | Are vendor fixes deployed within the time the policy allows? | Patch tools (WSUS, SCCM, apt/dnf automation), SLAs per severity, risk exceptions with expiry | Measure exposure windows; exceptions need compensating controls |
| **Vulnerability management** (5.1.e) | Which weaknesses exist, how risky are they *here*, and are they fixed? | Scanners (Greenbone/OpenVAS, commercial), CVSS, known-exploited lists, authenticated scans, risk register | Prioritise by context (asset criticality, exposure, exploitation), validate findings, track to closure |

```mermaid
flowchart LR
    A["Asset management<br/>inventory + criticality"] --> C["Configuration management<br/>baselines + change control"]
    A --> M["MDM<br/>mobile compliance"]
    A --> V["Vulnerability management<br/>discover, validate, prioritise"]
    C --> V
    V --> P["Patch management<br/>deploy within SLA"]
    P --> V
    V -.->|"verify fixed (rescan)"| V
```

Key points analysts are expected to know:

- **Identity of an asset** must be stable (MAC address, agent ID, serial, cloud instance ID). IP addresses change (DHCP), so matching on IP creates phantom "unknown" and "missing" hosts (lab 05-07).
- **Drift** is a difference between the baseline and the running configuration. It is either an *unauthorised change* (possible incident) or an *undocumented approved change* (fix the records). Approvals and **risk exceptions must expire**.
- **MDM compliance state is only as fresh as the last check-in.** A device that has not checked in for weeks has an unknown state.
- **CVSS base score is not risk.** Risk adds context: asset criticality and data, exposure (Internet-facing?), known exploitation, compensating controls. A low-CVSS flaw on the payment server can outrank a high-CVSS flaw on a kiosk.
- **Validate findings.** Banner-based checks produce false positives when distributions **backport** fixes without changing the upstream version; authenticated (credentialed) scans read the installed package version.
- Programme KPIs: scan coverage (assets scanned with credentials / active assets), patch SLA compliance, mean age of open critical findings, number of expired exceptions.

### 2. Incident response policy, plan and procedures — NIST SP 800-61 (5.2, 5.3)

NIST Special Publication 800-61 is the *Computer Security Incident Handling Guide*. The exam objectives use the
four-phase life cycle and plan elements of **Revision 2 (2012)**. In April 2025 NIST published **Revision 3**, which
re-frames incident response around the NIST Cybersecurity Framework 2.0 functions (Govern, Identify, Protect, Detect,
Respond, Recover) instead of the four-phase cycle. Learn the Rev. 2 vocabulary for the exam and know that Rev. 3 exists.

#### 2.1 Events and incidents

| Term | Meaning | Example |
|---|---|---|
| **Event** | Any observable occurrence in a system or network | A log-on, a blocked connection, an AV detection of a test file |
| **Adverse event** | An event with a negative consequence | System crash, unauthorised use of privileges |
| **Incident** | A violation or imminent threat of violation of security policies, acceptable use policies or standard security practices | A valid account used by an attacker; data copied to an unknown host |

Deciding "event or incident?" — and writing down why — is the first analytic step of the handling process.

#### 2.2 What goes into the policy, the plan and the procedures

| Document | Purpose | Elements (SP 800-61 Rev. 2, section 2.3, paraphrased) |
|---|---|---|
| **Policy** | Management's mandate: *what* and *who has authority* | Statement of management commitment; purpose and objectives; scope; definitions of incidents and related terms; organisational structure, roles, responsibilities and authority (e.g. to disconnect a system); prioritisation or severity ratings; performance measures; reporting and contact forms |
| **Plan** | *How* the capability is built and run | Mission; strategies and goals; senior management approval; organisational approach to incident response; how the team communicates with the rest of the organisation and with other organisations; metrics for measuring capability; roadmap for maturing the capability; how the programme fits into the overall organisation |
| **Procedures** | Step-by-step *standard operating procedures* | Technical processes, checklists, forms, playbooks (e.g. phishing, ransomware, account compromise) |

Team models in the plan: **central**, **distributed** (several teams by site or business unit) or **coordinating**
(advises other teams); staffing **employees**, **partially outsourced** (e.g. MDR for nights) or **fully outsourced**.

#### 2.3 Categorising and prioritising

| Factor | Values used in SP 800-61 Rev. 2 | Use |
|---|---|---|
| Attack vector | External/removable media, attrition (brute force), web, e-mail, impersonation, improper usage, loss or theft of equipment, other | Common language, playbook selection, statistics |
| **Functional impact** | None, low, medium, high (effect on business functions) | Prioritisation |
| **Information impact** | None, privacy breach, proprietary breach, integrity loss | Prioritisation, legal/notification duties |
| **Recoverability** | Regular, supplemented, extended, not recoverable | Resource planning |

**VERIS** (Vocabulary for Event Recording and Incident Sharing) is a complementary schema that records each incident
with the "4 As": **Actor** (external, internal, partner), **Action** (malware, hacking, social, misuse, physical, error,
environmental), **Asset** and **Attribute** (confidentiality, integrity, availability). It is useful for consistent
statistics across incidents and organisations.

#### 2.4 Applying the handling process to an event (5.3)

```mermaid
flowchart TD
    E["Event observed<br/>(alert, report, anomaly)"] --> T{"Triage:<br/>incident?"}
    T -->|"no - document reason"| C1["Close as event<br/>tune detection if noisy"]
    T -->|yes| D["Declare incident<br/>category, severity, owner<br/>open case, record times"]
    D --> A["Analyse: scope, patient zero,<br/>timeline, data involved"]
    A --> EV["Collect evidence<br/>(SP 800-86 order)"]
    EV --> CT["Contain → eradicate → recover"]
    A --> N["Notify stakeholders<br/>per plan and data class"]
    CT --> PI["Post-incident: lessons learned,<br/>metrics, evidence retention"]
    PI --> PREP["Feed back into preparation"]
```

Each step produces a **timestamped record** (who, what, when in UTC, why). Those records are what make metrics,
legal reporting and lessons learned possible.

### 3. The four phases and what belongs in each (5.4)

```mermaid
flowchart LR
    P["Preparation"] --> DA["Detection and analysis"]
    DA --> CER["Containment, eradication<br/>and recovery"]
    CER --> DA
    CER --> PIA["Post-incident activity"]
    PIA --> P
```

The loop between detection/analysis and containment is deliberate: containment often reveals more hosts to analyse.

| Phase | Elements (examples to map) |
|---|---|
| **Preparation** (5.4.a) | IR policy/plan/procedures; contact lists and on-call; out-of-band communication; jump kit (forensic laptop, write blockers, clean media, cables); logging and time synchronisation; baselines; asset inventory; training and tabletop exercises; *preventing* incidents (patching, hardening, awareness) |
| **Detection and analysis** (5.4.b) | Precursors and indicators (IDS/IPS, SIEM, AV/EDR, logs, flows, people reporting); validating alerts; correlation; profiling and baselines to spot deviation; scoping; categorising and prioritising; documentation; notification |
| **Containment, eradication and recovery** (5.4.c) | Containment strategy (isolate, block, disable account — weigh evidence loss, service impact, time); **evidence gathering and handling** (described in this phase in Rev. 2); identifying the attacking hosts; eradication (remove malware/persistence, reset credentials, patch the entry point); recovery (restore from clean backups, rebuild, monitor for re-infection) |
| **Post-incident activity** (5.4.d) | Lessons-learned meeting (what happened, how well did we do, what would we change); using collected incident data (metrics, trends); **evidence retention** decisions; updating plans, detections and controls |

### 4. Stakeholders per phase — NIST SP 800-61 and CMMC (5.5)

Incident response is a team sport. A **RACI** matrix (Responsible, Accountable, Consulted, Informed) per phase removes
ambiguity; each phase needs exactly one Accountable owner.

| Stakeholder | Preparation (5.5.a) | Detection and analysis (5.5.b) | Containment, eradication, recovery (5.5.c) | Post-incident (5.5.d) |
|---|---|---|---|---|
| Management / CISO | A — approves plan, funds capability | I — severity escalations | A — approves disruptive containment | A — accepts report and actions |
| IR lead / CSIRT | R — writes plan, exercises | A — declares incidents | R — directs containment | R — runs lessons learned |
| SOC analysts | C | R — triage, analysis | C — technical input | C — metrics, detection tuning |
| IT operations / system owners | R — logging, baselines, backups | C — context on systems | R — isolate, rebuild, restore | C |
| Legal counsel | C — retention, contracts | C — privilege, law-enforcement contact | C — notifications | C — evidence retention |
| Human resources | C | I — insider cases | C — employee actions | I |
| Public affairs / communications | C — holding statements | I | I/C — external messages | C |
| Privacy officer / data owner | C | C — is protected data involved? | C — breach assessment | C |
| Business continuity / DR | R — recovery plans | I | R — continuity during outage | C |
| External: law enforcement, regulators, ISAC/CERT, MSSP, vendors, insurer | I/C | I | I | I |

**CMMC** (Cybersecurity Maturity Model Certification) is the US Department of Defense programme that verifies that
contractors protect Federal Contract Information and Controlled Unclassified Information (CUI). Its Incident Response
practices (aligned with the NIST SP 800-171 incident-response requirements) expect an *operational incident-handling
capability* covering preparation, detection, analysis, containment, recovery and user response; incidents that are
*tracked, documented and reported* to designated officials internally and externally; and *testing* of the capability.
Contracts with DFARS clause 252.204-7012 add: report cyber incidents affecting covered defense information to the DoD
(through the DIBNet portal) **within 72 hours of discovery**, preserve images of affected systems for at least 90 days,
and share malicious code that is found. In the RACI this adds external stakeholders (the DoD reporting channel, the
contracting officer) and internal ones (the contract/programme owner) to the detection and containment phases. Confirm
current CMMC and DFARS requirements on the official DoD pages before relying on them.

### 5. NIST SP 800-86 — forensics in incident response (5.6)

SP 800-86, *Guide to Integrating Forensic Techniques into Incident Response* (2006), describes four phases:

```mermaid
flowchart LR
    C["Collection<br/>identify, acquire,<br/>preserve integrity"] --> E["Examination<br/>extract relevant data<br/>(filter, decode, parse)"]
    E --> A["Analysis<br/>draw conclusions,<br/>timeline, attribution"]
    A --> R["Reporting<br/>actions, findings,<br/>recommendations"]
```

| Concept | Meaning | Practice |
|---|---|---|
| **Evidence collection order** (5.6.a) | Collect the most volatile data first, because it disappears or changes soonest — and every command changes the live system | Decide by *volatility*, *value* and *effort*. SP 800-86 suggests an order for live systems such as: network connections, login sessions, memory contents, running processes, open files, network configuration, OS time. RFC 3227 orders by storage class: registers/cache → routing table, ARP cache, process table, kernel statistics, memory → temporary file systems → disk → remote logs → physical configuration → archival media. Record the system time and clock offset early so later timestamps can be interpreted. Write down any deviation and why |
| **Volatile data collection** (5.6.d) | Capturing what is lost at power-off: memory, connections, processes, logged-in users, open files, routes/ARP, clipboard, mounted volumes | Use trusted tools from external media (not the suspect's binaries); write output to external storage; script the collection; minimise commands; capture memory with tools such as AVML/LiME (Linux) or WinPmem (Windows) |
| **Data integrity** (5.6.b) | Proving evidence has not changed since collection | Cryptographic hashes (SHA-256) at acquisition and at every transfer; hardware or software write blockers for disks; image hash = source hash; hash the manifest and record it outside the evidence (custody form, ticket) |
| **Data preservation** (5.6.c) | Keeping evidence complete, unaltered and usable for as long as needed | Work on copies, keep originals read-only/write-once; mount images read-only (and without journal replay); **chain of custody** (who, when, where, why for every hand-over); secure storage; retention period defined in policy (legal holds, contract duties such as DFARS 90 days) |

```mermaid
flowchart TB
    subgraph live["Live system — most volatile first"]
        T["1 system time / clock offset"] --> M["2 memory (if tooling ready)"]
        M --> N["3 network connections, ARP, routes"]
        N --> U["4 logged-in users"]
        U --> P["5 processes, open files"]
        P --> CF["6 network configuration, modules, mounts"]
    end
    CF --> D["7 disk image (after shutdown or live)"]
    D --> L["8 remote logs (SIEM), backups"]
```

### 6. Network profiling (5.7)

A **network profile** is a quantitative description of normal traffic, built from flow data (NetFlow/IPFIX, Zeek
`conn.log`, firewall logs) over a period long enough to include daily, weekly and monthly cycles. Anomaly detection is
always relative to a profile.

| Element | What to measure | Example normal value | What a deviation may mean |
|---|---|---|---|
| **Total throughput** (5.7.a) | Bytes or bits per second per interval, per host and per direction; peaks and their causes | 16 Mbit/s at 01:00 = nightly backup | Large upload from a server that never talks to the Internet (exfiltration); traffic at unusual hours; DDoS |
| **Session duration** (5.7.b) | Distribution (median, p95, max) per service | DNS < 0.1 s, HTTP via proxy < 1 min, SMB/DB sessions tens of minutes | Hours-long TLS sessions (tunnels, interactive C2), regular short sessions at fixed intervals (beaconing) |
| **Ports used** (5.7.c) | Responder ports and protocols in use, clients per port, outbound ports allowed | 53, 88, 389, 443, 445, 3128, 5432 | New listening service, outbound IRC/Telnet/SMB, non-standard ports for standard protocols |
| **Critical asset address space** (5.7.d) | The subnets that hold critical assets, and the explicit list of allowed sources, ports and destinations for them | Only the app tier → DB:5432; backup → :22; admin subnet → :22/3389 | Any other source or destination is high-fidelity alert material |

Design rules: keep the critical address space small and explicit (a /16 marked "critical" protects nothing); express
allowed paths by *role/zone*, not single host pairs; rebuild the profile after planned changes.

### 7. Server profiling (5.8)

A **server profile** records what a healthy server *runs and exposes*, collected the same way each time so it can be
diffed.

| Element | Why it matters | Linux | Windows |
|---|---|---|---|
| **Listening ports** (5.8.a) | Every listener is attack surface; new listeners can be backdoors | `ss -tulpn`, `lsof -i -P -n` | `Get-NetTCPConnection -State Listen`, `netstat -ano` |
| **Logged-in users / service accounts** (5.8.b) | Who is on the box; service accounts should never log in interactively; new uid 0 accounts are backdoors | `who`, `w`, `last`, `getent passwd`, `ps -eo user` | `quser`, Event ID 4624 log-on types, `Get-CimInstance Win32_Service` (StartName) |
| **Running processes** (5.8.c) | Unknown or masquerading processes, processes from temp folders, wrong parent | `ps -eo pid,ppid,user,cmd`, `/proc/<pid>/exe` | `Get-Process -IncludeUserName`, Sysmon Event ID 1 |
| **Running tasks** (5.8.d) | Services, timers, cron and scheduled tasks are the classic persistence locations | `systemctl list-units --type=service`, `systemctl list-timers`, `crontab -l`, `/etc/cron.*` | `Get-ScheduledTask`, `Get-Service`, Event ID 4698 |
| **Applications** (5.8.e) | Installed software defines vulnerabilities and dual-use tools (remote access, sync tools) | `dpkg-query -W`, `rpm -qa` | Uninstall registry keys, `Get-Package` |

Tip: strip volatile values (PIDs, timestamps, ephemeral ports) and sort the output, otherwise every diff is noise
(labs 05-02 and 05-08).

### 8. Protected data in a network (5.9)

| Category | Definition | Examples | Typical regimes |
|---|---|---|---|
| **PII** — personally identifiable information (5.9.a) | Information that identifies a person directly, or indirectly when combined | Name with date of birth, national ID numbers, home address, personal e-mail, biometric data | Privacy laws (e.g. GDPR in the EU, US state breach laws) |
| **PSI** — personal security information (5.9.b) | Information that lets someone act *as* a person or reach their accounts or money | Passwords and password hashes, PINs, security questions/answers, account numbers, payment card data, private keys, session tokens | Breach laws; payment card data is governed by PCI DSS |
| **PHI** — protected health information (5.9.c) | Health information (condition, care, *payment for care*) linked to an identifiable individual | Patient name + diagnosis, medical record number, insurance ID with claim | HIPAA (US) and national health-privacy laws |
| **Intellectual property** (5.9.d) | Information the organisation owns because of its creative or commercial value | Trade secrets, unpublished patents, designs, source code, research protocols | Contracts, trade-secret law; CUI rules for some government work |

Notes:

- Context decides: a diagnosis without an identifier is not PHI; a contact phone number in a public newsletter is not sensitive; payment data linked to a patient's treatment can be PHI *and* cardholder data.
- Sources differ on what "PSI" includes; the useful test is "could this let someone authenticate as, or transact as, the person?" Card data sits under PCI DSS whichever label your organisation uses.
- Finding protected data at scale uses **data discovery/DLP**: pattern detectors plus validators (Luhn check for card numbers, structural rules for national IDs) plus context rules and labels (Public / Internal / Confidential / Restricted). Measure false positives *and* false negatives (lab 05-03).
- Data classification drives asset criticality: a "medium" file server holding a PHI export is a critical asset (lab 05-11).

### 9. Classifying intrusion events — Cyber Kill Chain and Diamond Model (5.10)

**Cyber Kill Chain** (Lockheed Martin, 2011): an intrusion must complete every phase; defenders win by breaking any
link, and earlier is cheaper.

| # | Phase | Adversary activity | Evidence an analyst sees | Example controls |
|---|---|---|---|---|
| 1 | Reconnaissance | Research the target (OSINT, scanning) | Scans, scraping of staff pages | Limit exposed information, detect scans |
| 2 | Weaponization | Build the payload (macro document, exploit + backdoor) | Usually inferred: document metadata, malware build artefacts | Threat intel on tooling |
| 3 | Delivery | Transmit the weapon (e-mail, web, USB) | Mail gateway, proxy, web logs | Attachment filtering, user awareness |
| 4 | Exploitation | Trigger the code (vulnerability or user action) | Office spawning a shell, web upload | Patching, macro blocking, EDR |
| 5 | Installation | Persistence (backdoor, webshell, service, scheduled task, SSH key) | New tasks, services, keys (server profile) | Application control, FIM |
| 6 | Command and control (C2) | Remote control channel | Beacons, long sessions (network profile) | Egress filtering, DNS/proxy controls |
| 7 | Actions on objectives | Discovery, credential access, lateral movement, collection, exfiltration, impact | Unusual access to data, large uploads | DLP, segmentation, monitoring |

The chain compresses all post-compromise behaviour into phase 7, so many SOCs pair it with MITRE ATT&CK tactics for
detail.

**Diamond Model of Intrusion Analysis** (Caltagirone, Pendergast and Betz, 2013): every intrusion *event* has four
core features connected as a diamond.

```mermaid
flowchart TB
    ADV["Adversary<br/>(operator, customer — often unknown)"] --- CAP["Capability<br/>(tools, malware, techniques)"]
    ADV --- INF["Infrastructure<br/>(IP addresses, domains, servers, e-mail accounts)"]
    CAP --- VIC["Victim<br/>(persona, organisation, host, data)"]
    INF --- VIC
```

| Feature | Questions | Example |
|---|---|---|
| Adversary | Who? Operator vs sponsor | Unknown actor |
| Capability | With what? | Macro document, PowerShell stager, webshell, rclone |
| Infrastructure | From/through where? Type 1 (adversary-owned) or type 2 (compromised intermediary) | 203.0.113.140, look-alike domain |
| Victim | Against whom/what? | User account, workstation, research share |

**Meta-features** recorded per event: timestamp, phase (where in the chain), result (success/failure), direction
(e.g. adversary-to-victim, victim-to-infrastructure), methodology (class of activity, e.g. spear-phishing), resources
(what the event needed: software, knowledge, access). Two extended axes describe the **social-political** relationship
(why this victim) and the **technology** linking capability and infrastructure. Events ordered by phase form an
**activity thread**; shared features let the analyst **pivot** — e.g. from an infrastructure IP to every other event or
victim that used it.

### 10. SOC metrics and scope analysis (5.11)

| Metric | Usual definition (write yours in the plan) | Driven by |
|---|---|---|
| **Time to detect** (TTD) | First malicious activity → detection (alert or report). Also called dwell time before detection | Visibility, detection content, profiling |
| **Time to respond** (TTR) | Detection → first response action (triage started, case opened). Some organisations use it for detection → incident resolved; state your definition | Staffing, alert quality, automation |
| **Time to contain** (TTC) | Detection → the threat can no longer spread or act on *every* affected asset | Playbooks, authority to act, EDR/network controls |
| **Time to control** | Detection → adversary removed and environment stable (eradicated, monitored with no recurrence) | Eradication quality, scope accuracy |

Averages over many incidents are reported as MTTD, MTTR, MTTC; report **medians and per-category values** too, because
one long insider case distorts a mean.

**Relationship to scope:** the longer an adversary operates undetected and uncontained, the more hosts, accounts and
data they can reach — scope tends to grow with TTD and TTC, and the cost of eradication and notification grows with
scope. Conversely, accurate scoping shortens time to control: missing one compromised host (patient zero) means
re-infection and a reset of the clock. Metrics therefore need correct timestamps (UTC, known offsets) and agreed
starting points; the definitions matter as much as the numbers (labs 05-06 and 05-10).

## Configuration Reference

Network profiling with Zeek logs:

```bash
# total bytes, longest sessions and responder ports from a Zeek conn.log
zeek-cut id.orig_h id.resp_h id.resp_p orig_bytes resp_bytes duration < conn.log \
  | awk '{b[$1]+=$4+$5} END {for (h in b) print b[h], h}' | sort -nr | head        # top talkers (bytes)
zeek-cut id.orig_h id.resp_h id.resp_p service duration < conn.log | sort -k5 -nr | head   # longest sessions
zeek-cut id.resp_p proto < conn.log | sort | uniq -c | sort -nr                     # ports used
```

Server profiling (Linux and Windows):

```bash
sudo ss -tulpn; who -a; ps -eo user,pid,ppid,lstart,cmd; systemctl list-timers --all; sudo crontab -l -u <user>
dpkg-query -W -f='${Package} ${Version}\n' | sort > apps-$(hostname).txt
```

```powershell
Get-NetTCPConnection -State Listen | Select-Object LocalAddress, LocalPort, OwningProcess
Get-CimInstance Win32_Service | Where-Object State -eq Running | Select-Object Name, StartName
Get-ScheduledTask | Where-Object TaskPath -notlike '\Microsoft\*' | Select-Object TaskPath, TaskName, State
```

Evidence integrity and preservation:

```bash
sha256sum /dev/sdb > sdb.source.sha256 && sudo dd if=/dev/sdb of=sdb.img bs=4M conv=noerror,sync status=progress
sha256sum sdb.img                                              # must equal the source hash
chmod 0444 case/* && (cd case && sha256sum * > ../case.SHA256SUMS)
sudo mount -o ro,loop,noexec,noload sdb.img /mnt/img           # read-only, no ext4 journal replay
```

Patch and configuration checks:

```bash
apt list --upgradable 2>/dev/null; dpkg -l openssh-server      # installed package version (backport check)
sudo sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|maxauthtries)'
dpkg --compare-versions 9.6p1-3ubuntu13.9 ge 9.6p1-3ubuntu13.5 && echo fixed
```

## Verification Commands

| Command | What to look for |
|---|---|
| `python3 scripts/profile_conn.py conn.log --critical <subnet>` (lab 05-02) | Hourly curve, p95 durations, port list, critical paths |
| `python3 scripts/deviation.py baseline.json conn.log` (lab 05-08) | Only explained deviations remain after triage |
| `diff profile-day1.txt profile-day2.txt` / `server_diff.py` | Every added listener, account, process, task or application has a change record |
| `python3 scripts/data_discovery.py <share>` (lab 05-03) | Labels match manual classification; `noise:` items are real false positives |
| `python3 scripts/verify_manifest.py <case>` (lab 05-05) | `all checks passed`; any `BAD`/unlisted file is explained |
| `python3 scripts/case.py --case <case>.json report` (lab 05-09) | `QA findings: none`; no `UNKNOWN` metric |
| `timedatectl` / `w32tm /query /status` | Clocks synchronised before you build timelines |

## Troubleshooting

| Symptom | Likely cause | Diagnostic / fix |
|---|---|---|
| Same host appears as "unknown" and "missing" | Assets matched by IP after a DHCP change | Match by MAC/agent ID; update CMDB |
| "100 % patched" but incidents exploit known flaws | Coverage gap (unscanned or unmanaged assets), exceptions without expiry | Report scan coverage; review exceptions |
| Critical finding on a patched server | Banner-based detection vs distribution backport | Authenticated scan; compare package versions |
| Every alert involves the "critical zone" | Critical address space defined too broadly | Shrink to specific subnets and roles |
| Baseline deviations every day | Baseline too short or too specific (exact host pairs) | Several weeks of data; express rules by zone/role |
| Timeline events in impossible order | Mixed time zones or unsynchronised clocks | Normalise to UTC; find a shared event to verify offsets |
| Evidence hash mismatch | File altered after collection, or image of a mounted/failing disk | Re-acquire from original; record cause; never present the altered copy as original |
| Volatile data missing the attacker's session | Containment done before collection | Follow SP 800-86 order; make collection a containment prerequisite |
| TTD looks short although the attack lasted days | TTD started from the first alert, not first malicious activity | Agree definitions; walk the timeline back to patient zero |
| Required stakeholder not informed | No notification checklist per data class | Add checklist to playbooks; RACI per phase |

## Knowledge Check

**Q1.** A scanner reports a critical OpenSSH flaw on an Ubuntu server whose package changelog shows the fix was
backported. Which discipline produced the error and how do you confirm?

<details><summary>Answer</summary>

Vulnerability management (validation step). The finding came from a banner/version-string check; distributions backport
fixes without changing the upstream version. Confirm with an authenticated check of the installed package version
(`dpkg -l openssh-server`) and record the false positive with evidence.

</details>

**Q2.** Name four elements NIST SP 800-61 Rev. 2 lists for an incident response *plan* (not policy).

<details><summary>Answer</summary>

Any four of: mission; strategies and goals; senior management approval; organisational approach to incident response;
how the team communicates with the rest of the organisation and other organisations; metrics for measuring the
capability; roadmap for maturing the capability; how the programme fits into the overall organisation.

</details>

**Q3.** In which NIST phase do these belong: (a) a jump kit, (b) correlating proxy logs to scope affected hosts,
(c) reimaging a host, (d) deciding how long to keep evidence?

<details><summary>Answer</summary>

(a) Preparation; (b) detection and analysis; (c) containment, eradication and recovery; (d) post-incident activity
(evidence retention).

</details>

**Q4.** A defence contractor discovers an intrusion affecting covered defense information at 09:12 UTC on Monday and
contains it at 10:40. By when must the DFARS 252.204-7012 report be made, and to whom?

<details><summary>Answer</summary>

Within 72 hours of *discovery* — by 09:12 UTC on Thursday — to the DoD through its incident-reporting portal (DIBNet).
Containment time is irrelevant to the deadline. Images of affected systems must also be preserved (at least 90 days).

</details>

**Q5.** Why does SP 800-86 guidance put network connections and memory before disk imaging, and why record the system
time first?

<details><summary>Answer</summary>

Connections, sessions, processes and memory change or vanish within seconds or at power-off; disk contents persist.
The system time (and its offset from a reference) is needed to interpret every later timestamp and takes milliseconds
to record.

</details>

**Q6.** Which two network-profile elements would reveal a reverse shell that stays open for six hours to an external
host on port 443?

<details><summary>Answer</summary>

Session duration (far beyond the p95 for TLS sessions) and, if the source is a critical server, the critical asset
address space (a new external destination). Ports used would not help because 443 is normal.

</details>

**Q7.** A server profile diff shows a new account with uid 0, a process called `kworkerd` owning a TCP listener, and
a cron job running from `/var/tmp/.cache`. Map each to a server-profiling element.

<details><summary>Answer</summary>

uid 0 account → logged-in users/service accounts (backdoor root account); `kworkerd` listener → listening ports and
running processes (kernel threads never own sockets — masquerading); cron job from a hidden temp folder → running tasks
(persistence).

</details>

**Q8.** Classify: (a) a list of patient names with diagnoses and MRNs; (b) a help-desk export with security questions
and answers; (c) an unpublished product formulation; (d) staff home addresses.

<details><summary>Answer</summary>

(a) PHI (and PII); (b) PSI; (c) intellectual property (trade secret); (d) PII.

</details>

**Q9.** In the Diamond Model, an IP address used both to scan your web server and to host the second-stage payload is
which feature, and what analytic technique does it enable?

<details><summary>Answer</summary>

Infrastructure. It enables pivoting: linking the reconnaissance event and the installation event into one activity
thread, and searching for other victims or events that used the same infrastructure.

</details>

**Q10.** Kill Chain: a beaconing connection every 60 seconds to an external host is which phase, and why do discovery
commands, lateral movement and exfiltration all fall into one phase?

<details><summary>Answer</summary>

Command and control. The Kill Chain ends with "actions on objectives", which covers everything the adversary does once
in control; ATT&CK is used to describe those post-compromise steps in more detail.

</details>

**Q11.** Six incidents have TTDs of 0.02, 0.7, 30, 85, 127 and 678 hours. Why report the median as well as the mean,
and what does a long TTD usually mean for scope?

<details><summary>Answer</summary>

The single 678-hour case drags the mean to about 153 hours while the median is about 57 hours; medians and per-category
values describe typical performance better. Longer undetected dwell time usually lets the adversary reach more hosts and
data, so scope and the cost of eradication and notification grow.

</details>

**Q12.** An MDM console shows a phone as "compliant", but it last checked in 46 days ago. What do you report?

<details><summary>Answer</summary>

Its compliance state is unknown (stale); treat it as non-compliant, block corporate access through conditional access
until it checks in, and contact the user (lost device → wipe).

</details>

## Labs

| Lab | Level | Objectives | Description |
|---|---|---|---|
| [ccnacbr-lab-05-01-management-concepts-baseline](labs/ccnacbr-lab-05-01-management-concepts-baseline/README.md) | Fundamentals | 5.1.a–e | Reconcile discovery with a CMDB, measure sshd drift, judge MDM compliance, check patch SLAs and rank findings with context |
| [ccnacbr-lab-05-02-network-and-server-profiling-baseline](labs/ccnacbr-lab-05-02-network-and-server-profiling-baseline/README.md) | Fundamentals | 5.7.a–d, 5.8.a–e | Profile a synthetic Zeek conn.log (throughput, duration, ports, critical space), save a baseline, collect diff-friendly Linux/Windows server profiles |
| [ccnacbr-lab-05-03-protected-data-identification](labs/ccnacbr-lab-05-03-protected-data-identification/README.md) | Fundamentals | 5.9.a–d | Classify a synthetic file share by hand and with a data-discovery scanner (validators, context rules), tune false positives and negatives |
| [ccnacbr-lab-05-04-ir-plan-and-stakeholder-mapping](labs/ccnacbr-lab-05-04-ir-plan-and-stakeholder-mapping/README.md) | Fundamentals | 5.2, 5.3, 5.4.a–d, 5.5.a–d | Write an IR plan against the NIST elements, sort activities into phases, build a stakeholder RACI with CMMC/DFARS duties, handle an EICAR event |
| [ccnacbr-lab-05-05-volatile-evidence-collection-and-integrity](labs/ccnacbr-lab-05-05-volatile-evidence-collection-and-integrity/README.md) | Fundamentals | 5.6.a–d | Live-response collection in order of volatility, per-artefact hashes, read-only preservation, verified disk image, tamper detection |
| [ccnacbr-lab-05-06-kill-chain-diamond-and-soc-metrics](labs/ccnacbr-lab-05-06-kill-chain-diamond-and-soc-metrics/README.md) | Fundamentals | 5.3, 5.10, 5.11 | Classify twelve events in the Kill Chain and Diamond Model, pivot on infrastructure, compute TTD/TTR/TTC/time to control and relate them to scope |
| [ccnacbr-lab-05-07-vulnerability-and-patch-cycle-with-drift](labs/ccnacbr-lab-05-07-vulnerability-and-patch-cycle-with-drift/README.md) | Intermediate | 5.1.a–e | Monthly cycle with seven injected faults: DHCP-moved asset, unscanned server, zombie host, expired change, stale MDM state, expired exception, backport false positive |
| [ccnacbr-lab-05-08-baseline-deviation-and-data-exposure-hunt](labs/ccnacbr-lab-05-08-baseline-deviation-and-data-exposure-hunt/README.md) | Intermediate | 5.7.a–d, 5.8.a–e, 5.9.a–d | Compare a day of traffic and a server profile with their baselines, triage benign deviations, scope the stolen data by class |
| [ccnacbr-lab-05-09-incident-handling-exercise-ssh-account-takeover](labs/ccnacbr-lab-05-09-incident-handling-exercise-ssh-account-takeover/README.md) | Intermediate | 5.2, 5.3, 5.4.a–d, 5.5.a–d, 5.6.a–d, 5.10, 5.11 | Live red/blue exercise handled through all four phases with a case journal enforcing evidence order, notifications, models and metrics |
| [ccnacbr-lab-05-10-multi-stage-intrusion-case-review](labs/ccnacbr-lab-05-10-multi-stage-intrusion-case-review/README.md) | Advanced | 5.2, 5.3, 5.4.a–d, 5.5.a–d, 5.6.a–d, 5.10, 5.11 | Quality review of a DMZ-to-CUI-enclave intrusion: evidence integrity, five clock conventions, twelve report errors, DFARS deadline |
| [ccnacbr-lab-05-11-enterprise-exposure-assessment](labs/ccnacbr-lab-05-11-enterprise-exposure-assessment/README.md) | Advanced | 5.1.a–e, 5.7.a–d, 5.8.a–e, 5.9.a–d | Join CMDB, data discovery, flows, server profiles, vulnerabilities and MDM against a policy; fix the critical-zone design fault; triage 22 findings |

### References

- NIST SP 800-61 Rev. 2, *Computer Security Incident Handling Guide* (2012): <https://csrc.nist.gov/pubs/sp/800/61/r2/final>; Rev. 3 (2025): <https://csrc.nist.gov/pubs/sp/800/61/r3/final>
- NIST SP 800-86, *Guide to Integrating Forensic Techniques into Incident Response* (2006): <https://csrc.nist.gov/pubs/sp/800/86/final>
- NIST SP 800-171 Rev. 2 (incident response requirements referenced by CMMC): <https://csrc.nist.gov/pubs/sp/800/171/r2/final>
- RFC 3227, *Guidelines for Evidence Collection and Archiving*: <https://www.rfc-editor.org/rfc/rfc3227>
- DoD CMMC programme: <https://dodcio.defense.gov/CMMC/>; DFARS (clause 252.204-7012): <https://www.acquisition.gov/dfars>
- Lockheed Martin Cyber Kill Chain: <https://www.lockheedmartin.com/en-us/capabilities/cyber/cyber-kill-chain.html>
- Caltagirone, Pendergast, Betz, *The Diamond Model of Intrusion Analysis* (2013)
- VERIS framework: <https://verisframework.org/>
- MITRE ATT&CK: <https://attack.mitre.org/>
- HHS — HIPAA Privacy Rule (definition of PHI): <https://www.hhs.gov/hipaa/for-professionals/privacy/index.html>
- PCI Security Standards Council document library: <https://www.pcisecuritystandards.org/document_library/>
- Zeek `conn.log` reference: <https://docs.zeek.org/en/master/logs/conn.html>
- Cisco 200-201 CCNACBR exam page: <https://www.cisco.com/site/us/en/learn/training-certifications/exams/cbrops.html>

## ملخص بالعربية

يركّز هذا القسم على **الإجراءات** التي يعمل بها محلل مركز العمليات الأمنية (SOC). أولاً **مفاهيم الإدارة**: إدارة
الأصول (معرفة كل جهاز ومالكه وأهميته والبيانات التي يحملها)، وإدارة الإعدادات (خط أساس معتمد وكشف أي انحراف عنه
ومطابقته مع طلبات التغيير)، وإدارة الأجهزة المحمولة **MDM** (التشفير وكلمة القفل وعدم كسر الحماية وحداثة آخر اتصال)،
وإدارة التحديثات ضمن مهلة **SLA** مع استثناءات لها تاريخ انتهاء، وإدارة الثغرات التي ترتّب النتائج حسب السياق لا حسب
درجة **CVSS** وحدها وتتحقق من النتائج الكاذبة. ثانياً دليل **NIST SP 800-61**: عناصر السياسة والخطة والإجراءات، والتمييز
بين **الحدث** و**الحادث**، والمراحل الأربع: التحضير، ثم الكشف والتحليل، ثم الاحتواء والاستئصال والتعافي، ثم أنشطة ما بعد
الحادث، مع مصفوفة **RACI** تحدد دور كل طرف في كل مرحلة، بما في ذلك واجبات **CMMC** وبند **DFARS 252.204-7012** الذي يفرض
الإبلاغ لوزارة الدفاع الأمريكية خلال 72 ساعة من **اكتشاف** الحادث. ثالثاً دليل **NIST SP 800-86** للأدلة الرقمية: جمع
البيانات الأكثر تطايراً أولاً (الوقت، الذاكرة، الاتصالات، المستخدمون، العمليات)، وحماية **سلامة البيانات** بقيم **SHA-256**،
و**حفظها** بنسخ للقراءة فقط وسلسلة حيازة موثقة. رابعاً **تنميط الشبكة** (الإنتاجية الكلية، مدة الجلسات، المنافذ المستخدمة،
نطاق عناوين الأصول الحرجة) و**تنميط الخوادم** (المنافذ المفتوحة، المستخدمون وحسابات الخدمة، العمليات، المهام المجدولة،
التطبيقات) لاكتشاف أي انحراف عن الوضع الطبيعي. خامساً **البيانات المحمية**: **PII** تعرّف الشخص، و**PSI** تتيح انتحال
هويته أو الوصول إلى حساباته وأمواله، و**PHI** معلومات صحية مرتبطة بشخص محدد، و**الملكية الفكرية** كالأسرار التجارية.
سادساً تصنيف التسلل بنموذج **Cyber Kill Chain** بمراحله السبع، وبنموذج **Diamond Model** بعناصره الأربعة (الخصم، القدرة،
البنية التحتية، الضحية) مع **الانتقال المحوري** بين الأحداث. وأخيراً مقاييس المركز: **زمن الكشف** و**زمن الاستجابة**
و**زمن الاحتواء** و**زمن السيطرة**، وكلما طال زمن الكشف اتسع **نطاق** الحادث وارتفعت كلفته.
