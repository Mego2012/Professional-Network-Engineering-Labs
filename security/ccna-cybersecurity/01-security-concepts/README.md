# Module 01 — Security Concepts

**Scope:** Exam — Cisco CCNA Cybersecurity, exam 200-201 CCNACBR v1.2, domain 1.0 Security Concepts.

This module is the vocabulary and mental model of a **Security Operations Center (SOC) analyst**. CCST
Cybersecurity taught *what* a threat or a control is; here you learn how an analyst *uses* those ideas: how security
products are deployed and where their blind spots are, what the SOC words (threat intelligence, hunting, malware
analysis, run book automation, sliding windows, threat modeling, DevSecOps) mean in daily work, how risk is scored
and weighted, how access control models differ, how to read a CVSS vector, why some traffic is invisible, how a
traffic profile reveals data loss, how the **5-tuple** isolates one host in a pile of logs, and when a rule beats a
statistical model (and the other way round).

If the CIA triad, AAA, malware types or encryption are new to you, read
[CCST Cybersecurity module 01](../../ccst-cybersecurity/01-essential-security-principles/README.md) first; this
module assumes that vocabulary and goes deeper.

## Learning Objectives

After this module you can:

- Describe the **CIA triad** and classify a security event by the property it violates, including events that hit
  more than one property (1.1).
- Compare **network, endpoint and application** security systems; **agentless vs agent-based** protection;
  **legacy antivirus vs modern antimalware**; **SIEM, SOAR and log management**; **container and virtual**
  environments; and **cloud** security deployments — and state the visibility each one gives the SOC (1.2).
- Define and apply **threat intelligence, threat hunting, malware analysis, threat actor, run book automation,
  reverse engineering, sliding window anomaly detection, threat modeling and DevSecOps** (1.3).
- Distinguish **risk, threat, vulnerability and exploit**; perform a simple **risk assessment** with **risk
  scoring and weighting**, and choose a **risk reduction** option (1.4).
- Explain the principles of **defense in depth** and find the missing layer in a design (1.5).
- Compare **DAC, MAC, nondiscretionary, rule-based, time-based, role-based and attribute-based** access control,
  and the three **A**s of **AAA** (1.6).
- Read and calculate a **CVSS v3.1** vector: **attack vector, attack complexity, privileges required, user
  interaction, scope, temporal and environmental metrics** (1.7).
- Identify the **data-visibility challenges** of network, host and cloud telemetry (1.8).
- Identify **potential data loss** from traffic profiles (1.9).
- Use the **5-tuple** to isolate a compromised host in a grouped set of logs, including across NAT and DHCP (1.10).
- Compare **rule-based** detection with **behavioral and statistical** detection, and choose between them (1.11).

## Exam Mapping

Registry: [ccnacbr-200-201-v1.2](../../../certifications/ccnacbr-200-201-v1.2.yaml). Domain 1.0 is weighted 20 % in
the official exam topics document.

| Objective | Topic (official wording) | Theory | Labs (F = fundamentals, I = intermediate, A = advanced) |
|---|---|---|---|
| 1.1 | Describe the CIA triad | [CIA triad](#11-the-cia-triad) | F 01-01, F 01-02, I 01-07, A 01-11, A 01-12 |
| 1.2.a | Network, endpoint, and application security systems | [Deployments](#12-security-deployments) | F 01-01, I 01-06, A 01-13 |
| 1.2.b | Agentless and agent-based protections | [Agentless vs agent-based](#agentless-and-agent-based-protections) | F 01-01, I 01-06, A 01-13 |
| 1.2.c | Legacy antivirus and antimalware | [Legacy AV vs antimalware](#legacy-antivirus-and-antimalware) | F 01-01, I 01-08, A 01-13 |
| 1.2.d | SIEM, SOAR, and log management | [SIEM, SOAR, log management](#siem-soar-and-log-management) | F 01-01, I 01-06, A 01-13 |
| 1.2.e | Container and virtual environments | [Containers and virtualization](#container-and-virtual-environments) | F 01-01, I 01-07, A 01-13 |
| 1.2.f | Cloud security deployments | [Cloud](#cloud-security-deployments) | F 01-01, I 01-07, A 01-13 |
| 1.3.a | Threat intelligence (TI) | [TI](#threat-intelligence-ti) | F 01-04, I 01-08, A 01-10 |
| 1.3.b | Threat hunting | [Hunting](#threat-hunting) | F 01-04, I 01-06, A 01-10 |
| 1.3.c | Malware analysis | [Malware analysis](#malware-analysis) | F 01-04, I 01-08, A 01-13 |
| 1.3.d | Threat actor | [Threat actor](#threat-actor) | F 01-04, I 01-08, A 01-10 |
| 1.3.e | Run book automation (RBA) | [RBA](#run-book-automation-rba) | F 01-04, I 01-06, A 01-13 |
| 1.3.f | Reverse engineering | [Reverse engineering](#reverse-engineering) | F 01-04, I 01-08, A 01-13 |
| 1.3.g | Sliding window anomaly detection | [Sliding window](#sliding-window-anomaly-detection) | F 01-04, F 01-05, I 01-06, A 01-10 |
| 1.3.h | Threat modeling | [Threat modeling](#threat-modeling) | F 01-04, I 01-07, A 01-13 |
| 1.3.i | DevSecOps | [DevSecOps](#devsecops) | F 01-04, I 01-07, A 01-13 |
| 1.4.a | Risk (risk scoring/risk weighting, risk reduction, risk assessment) | [Risk](#14-risk-threat-vulnerability-exploit) | F 01-01, F 01-03, I 01-07, A 01-11 |
| 1.4.b | Threat | [Threat](#14-risk-threat-vulnerability-exploit) | F 01-01, F 01-03, I 01-07, A 01-11 |
| 1.4.c | Vulnerability | [Vulnerability](#14-risk-threat-vulnerability-exploit) | F 01-01, F 01-03, I 01-07, A 01-11 |
| 1.4.d | Exploit | [Exploit](#14-risk-threat-vulnerability-exploit) | F 01-01, F 01-03, I 01-07, A 01-11 |
| 1.5 | Describe the principles of the defense-in-depth strategy | [Defense in depth](#15-defense-in-depth) | F 01-01, I 01-07, A 01-11 |
| 1.6.a–h | DAC, MAC, nondiscretionary, AAA, rule-based, time-based, RBAC, ABAC | [Access control models](#16-access-control-models) | F 01-02, I 01-09, A 01-12 |
| 1.7.a–g | CVSS attack vector, attack complexity, privileges required, user interaction, scope, temporal, environmental | [CVSS](#17-cvss-terms) | F 01-03, I 01-07, A 01-11 |
| 1.8 | Identify the challenges of data visibility (network, host, and cloud) in detection | [Visibility](#18-data-visibility-challenges) | F 01-05, I 01-06, A 01-10 |
| 1.9 | Identify potential data loss from traffic profiles | [Traffic profiles](#19-data-loss-from-traffic-profiles) | F 01-05, I 01-06, A 01-10 |
| 1.10 | Interpret the 5-tuple approach to isolate a compromised host in a grouped set of logs | [5-tuple](#110-the-5-tuple-approach) | F 01-05, I 01-06, A 01-10 |
| 1.11 | Compare rule-based detection vs. behavioral and statistical detection | [Detection methods](#111-rule-based-vs-behavioral-and-statistical-detection) | F 01-05, I 01-06, I 01-08, A 01-10 |

## Key Concepts

### 1.1 The CIA triad

The **CIA triad** names the three properties that security protects. Every alert a SOC analyst handles is, at heart,
a claim that one or more of them was (or may be) violated.

| Property | Question it answers | Typical attacks against it | Controls that protect it | What the analyst looks for |
|---|---|---|---|---|
| **Confidentiality** | Can only authorised subjects *read* the data? | Sniffing, credential theft, exfiltration, misconfigured cloud bucket, shoulder surfing | Encryption in transit/at rest, access control, DLP, MFA, data classification | Unusual reads, large outbound transfers, access from new identities or locations |
| **Integrity** | Is the data/system *unchanged* except by authorised, intended changes? | Tampering, MITM modification, web defacement, log wiping, unauthorised configuration change, ransomware encryption | Hashes, digital signatures, HMAC, file-integrity monitoring (FIM), change control, write-once logs | FIM alerts, hash mismatches, config diffs, cleared event logs (Windows event 1102) |
| **Availability** | Can authorised users *use* the service when needed? | DoS/DDoS, ransomware, resource exhaustion, deleting backups, misrouting | Redundancy, rate limiting, DDoS scrubbing, backups, capacity monitoring, patching | Traffic spikes, service health checks, CPU/memory saturation, backup job failures |

Points that the exam and real incidents both test:

- **One event, several properties.** Ransomware that first copies files out and then encrypts them violates
  confidentiality (theft), integrity (files changed) and availability (files unusable). Classify by *each* effect.
- **Tension between properties.** Encrypting everything helps confidentiality but a lost key destroys availability;
  aggressive account lockout protects confidentiality but lets an attacker lock users out (availability).
- **Related properties** often listed beside CIA: **authenticity** (the data or sender is genuine),
  **non-repudiation** (the sender cannot deny sending, achieved with digital signatures) and **accountability**
  (actions are traceable to a subject — the *accounting* in AAA).

### 1.2 Security deployments

A *security deployment* is where a control lives and what it can see. The SOC builds its picture by combining
several deployments, because each one is blind somewhere.

```mermaid
flowchart LR
    subgraph Sources["Telemetry sources"]
        NET["Network: NGFW, IPS, NetFlow, Zeek, proxy, DNS"]
        EP["Endpoint: EDR/antimalware agent, Sysmon, auditd, host firewall"]
        APP["Application: WAF, app logs, email gateway, IdP sign-in logs"]
        CLD["Cloud and containers: CloudTrail-style API logs, flow logs, CSPM, runtime sensors"]
    end
    NET --> LM["Log management<br/>(collect, parse, store, search)"]
    EP --> LM
    APP --> LM
    CLD --> LM
    LM --> SIEM["SIEM<br/>(normalise, correlate, alert)"]
    TI["Threat intelligence feeds"] --> SIEM
    SIEM --> SOAR["SOAR<br/>(case, enrichment, playbooks, response actions)"]
    SOAR -->|block, isolate, disable| NET
    SOAR -->|isolate host| EP
    SOAR --> ANALYST["Analyst triage and hunting"]
```

#### Network, endpoint and application security systems

| Type | Examples | Sees well | Blind to |
|---|---|---|---|
| **Network security system** | Next-generation firewall (NGFW), IPS/IDS (Snort, Suricata), NetFlow/IPFIX collector, Zeek sensor, web proxy, DNS security, NAC | Every host on the segment at once, including unmanaged/IoT devices; lateral movement and C2 patterns; agent-free | Encrypted payloads, traffic that never crosses the sensor (same-host, same-VLAN without SPAN), process identity |
| **Endpoint security system** | Antimalware/NGAV, EDR, host firewall, host IPS, FIM, Sysmon, auditd, disk encryption, application allow-listing | Process, user, command line, file and registry activity *before* encryption; offline activity; removable media | Devices without the agent (printers, IoT, BYOD, appliances), tampered or stopped agents, network-wide context |
| **Application security system** | Web application firewall (WAF), API gateway, email security gateway, identity provider (IdP) sign-in logs, database activity monitoring, RASP | Application-layer semantics: SQL injection in a parameter, a malicious attachment, impossible-travel sign-ins | Anything outside that one application; attacks that use valid credentials normally |

#### Agentless and agent-based protections

| | **Agent-based** | **Agentless** |
|---|---|---|
| How it works | Software installed on each host (EDR sensor, Wazuh/Elastic agent, Sysmon + forwarder) | Uses what already exists: SPAN/TAP and flow export, syslog/Windows Event Forwarding, remote APIs (WMI/WinRM, SSH), hypervisor or cloud APIs, authenticated network scans |
| Depth | Deep: process tree, command line, memory, kernel events; can **act** locally (kill, quarantine, isolate) | Shallower; often periodic (scan or poll) rather than continuous; usually cannot block on the host |
| Coverage | Only hosts that support and run the agent | Any device that speaks the protocol, including appliances, IoT and network gear |
| Cost / risk | Deployment, updates, CPU/RAM, compatibility; the agent itself is an attack surface | Needs credentials or network placement; credential exposure; gaps between polls |
| Typical failure | Agent missing, stopped, outdated or tampered with — **silent gap** | Sensor not in path, credential expired, protocol filtered, API rate-limited |

A mature SOC uses both: agents on servers and laptops for depth, agentless network and API telemetry for breadth and
to *detect hosts that lost their agent*.

#### Legacy antivirus and antimalware

| | **Legacy antivirus (AV)** | **Modern antimalware (NGAV / EPP + EDR)** |
|---|---|---|
| Main technique | Signature matching (file hash, byte patterns) on files at scan time or on access | Signatures **plus** heuristics, machine-learning classification, behaviour monitoring, exploit prevention, cloud reputation, sandbox detonation |
| Catches | Known samples that match a current signature | Known samples, many variants, fileless/script attacks, living-off-the-land behaviour, ransomware behaviour |
| Misses | New or repacked samples (one byte changed → new hash), fileless malware, scripts in memory, abuse of legitimate tools | Novel techniques that look benign; still needs tuning; false positives |
| Update model | Signature database downloads; protection only as fresh as the last update | Continuous cloud lookups and telemetry; detections can be pushed centrally |
| Response | Delete/quarantine the file | Quarantine, kill process tree, roll back, isolate host, and record telemetry for investigation (EDR) |
| Examples | ClamAV, older desktop AV products | Microsoft Defender Antivirus + Defender for Endpoint, Cisco Secure Endpoint, Elastic Defend, Wazuh + Sysmon rules |

"Legacy" describes the technique, not the vendor: most current products still use signatures as one fast layer.

#### SIEM, SOAR and log management

| Function | Purpose | Key ideas |
|---|---|---|
| **Log management** | Collect, transport, parse, store, retain and search logs | Syslog (UDP/TCP 514, TLS 6514), Windows Event Forwarding, Beats/agents; **retention** policy; time synchronisation (NTP); integrity of stored logs; storage cost |
| **SIEM** (Security Information and Event Management) | Turn logs into security events and alerts | **Normalisation** (common field names), **enrichment** (asset, user, geo, TI), **correlation rules** across sources and time, dashboards, alert queues, compliance reports |
| **SOAR** (Security Orchestration, Automation and Response) | Act on alerts consistently and quickly | **Orchestration** (connect tools via APIs), **automation** (playbooks/run books), **case management**, metrics (MTTD/MTTR), human approval gates |

The flow is *log management → SIEM → SOAR*. A SIEM without good log management has gaps; a SOAR without a well-tuned
SIEM automates noise. Open-source equivalents used in the labs: rsyslog/journald and Elasticsearch/OpenSearch for log
management, Wazuh or Security Onion as a SIEM, and Python or Shuffle/TheHive-style tooling for SOAR-style playbooks.

#### Container and virtual environments

| Layer | Virtual machines | Containers |
|---|---|---|
| Isolation boundary | Hypervisor; each VM has its own kernel | Shared host kernel; isolation by namespaces, cgroups, seccomp, capabilities, LSMs (AppArmor/SELinux) |
| Main risks | Hypervisor escape (rare), VM sprawl, unpatched templates, snapshots containing secrets, east-west traffic that never leaves the host | Vulnerable base images, secrets baked into images, privileged containers, mounted Docker socket, container escape via kernel bug, short lifetime destroying evidence |
| Security deployments | Hypervisor hardening, virtual firewalls / micro-segmentation, agent in each VM or hypervisor-level introspection, virtual TAP/SPAN | Image scanning in CI (SCA), signed images and admission control, runtime sensors (e.g. Falco), network policies, read-only root file systems, non-root users, central log shipping |
| Visibility challenge | Inter-VM traffic on the same virtual switch bypasses physical sensors | Containers appear and disappear in seconds; IP addresses are reused; host logs must carry container/pod identity |

#### Cloud security deployments

Cloud security is shaped by the **shared responsibility model**: the provider secures the cloud itself, the customer
secures what they put in it. The split moves with the service model.

| Responsibility | IaaS | PaaS | SaaS |
|---|---|---|---|
| Physical data centre, hypervisor | Provider | Provider | Provider |
| Guest OS patching, host firewall | **Customer** | Provider | Provider |
| Application code | **Customer** | **Customer** | Provider |
| Identities, access policies, data classification | **Customer** | **Customer** | **Customer** |
| Logging configuration and review | **Customer** | **Customer** | **Customer** (within what the SaaS exposes) |

| Cloud deployment | What it does |
|---|---|
| **CSPM** (cloud security posture management) | Continuously checks cloud configuration against policy (public buckets, open security groups, logging disabled) |
| **CWPP** (cloud workload protection platform) | Protects workloads (VMs, containers, serverless): vulnerability scanning, runtime agents |
| **CASB** (cloud access security broker) | Visibility and policy between users and SaaS: shadow IT discovery, DLP, session control |
| **Cloud-native firewalls and WAF**, security groups / NSGs | Network filtering in virtual networks; often the only network control available |
| **Cloud audit and flow logs** | API/control-plane logs (who changed what) and VPC/NSG flow logs (5-tuple metadata, no payload) |
| **SASE / SSE** | Security functions (SWG, CASB, ZTNA, FWaaS) delivered from the cloud close to users |

### 1.3 Security operations terms

#### Threat intelligence (TI)

**Threat intelligence** is evidence-based knowledge about threats — who, what, how, and indicators — that has been
collected, analysed and put in context so a defender can make a decision. Raw data (a list of IP addresses) becomes
intelligence only when it is relevant, timely, accurate and actionable.

| TI level | Audience | Example | Shelf life |
|---|---|---|---|
| **Strategic** | Executives, risk owners | "Ransomware groups are targeting regional healthcare through exposed VPN appliances" | Months–years |
| **Operational** | SOC/IR leads | "Campaign X uses invoice-themed emails on Mondays, then RDP for lateral movement" | Weeks–months |
| **Tactical** | Analysts, detection engineers | **TTPs** (tactics, techniques, procedures), e.g. MITRE ATT&CK T1059.001 PowerShell | Months |
| **Technical** | Tools (SIEM, firewall, EDR) | **IOCs**: hashes, IPs, domains, URLs, JA3/JA4 hashes | Hours–days |

Related terms: **IOC** (indicator of compromise — evidence something happened) vs **IOA** (indicator of attack —
behaviour that shows an attack in progress); **STIX 2.1** (a JSON language for threat objects: indicator, malware,
threat-actor, relationship) and **TAXII** (the HTTPS protocol to exchange STIX); **ISACs** (sector sharing
communities); **TLP** (Traffic Light Protocol: TLP:CLEAR, GREEN, AMBER, AMBER+STRICT, RED) controls how far a report
may be shared. The **Pyramid of Pain** ranks indicators by how much it costs the attacker when you block them:
hash values (trivial to change) → IP addresses → domain names → network/host artefacts → tools → TTPs (hardest to
change). Hunting and detection engineering aim for the top of the pyramid.

#### Threat hunting

**Threat hunting** is the *proactive*, analyst-led search for adversaries that have evaded existing detections. It
starts from a **hypothesis**, not from an alert.

```mermaid
flowchart LR
    H["Hypothesis<br/>(from TI, ATT&CK, a risk, or an anomaly)"] --> D["Collect data<br/>(logs, flows, EDR, PCAP)"]
    D --> I["Investigate<br/>(queries, stacking, baselines, pivots)"]
    I --> F{"Found evidence?"}
    F -->|yes| R["Open incident, scope, contain"]
    F -->|no| N["Document negative result and data gaps"]
    R --> A["Automate: new detection rule or SOAR playbook"]
    N --> A
    A --> H
```

Hunting techniques: **searching** for a specific indicator, **stacking** (count values and study the rare ones —
"which parent process launched `powershell.exe` only once in 30 days?"), **clustering** and **baselining**, and
**pivoting** from one artefact to related ones. A hunt that finds nothing is still useful when it documents the data
gaps it hit and turns the query into an automated detection. Maturity is often described with the Hunting Maturity
Model (HM0 relies only on automated alerts; HM4 automates most successful hunts).

#### Malware analysis

**Malware analysis** is the study of a suspicious sample to learn what it does, how to detect it and how to clean up.

| Type | How | Tools (lab-safe) | Output |
|---|---|---|---|
| **Static (basic)** | Examine without running: hash, file type, strings, imports, packer detection | `sha256sum`, `file`, `strings`, `pefile`/`readelf`, YARA, VirusTotal *hash lookup only* | IOCs, first classification |
| **Dynamic (behavioural)** | Run in an isolated **sandbox** and watch processes, files, registry, network | Isolated VM with snapshots, Sysmon/Procmon, `strace`, INetSim/fake DNS, Wireshark, Cuckoo/CAPE-style sandbox | Behaviour, C2 endpoints, persistence |
| **Code analysis (advanced static/dynamic)** | Disassemble/decompile; debug step by step | Ghidra, `objdump`, radare2/Cutter, x64dbg, gdb | Algorithm details, decryption routines, kill switches |
| **Memory analysis** | Analyse a RAM image for injected code and hidden processes | Volatility 3 | Fileless implants, injected modules |

Safety rules: analyse only in an isolated, snapshot-capable VM with no route to production; never upload
confidential samples to public services; handle samples with defanged names (`hxxp://`, `example[.]com`); in this
academy only **EICAR** and benign lab-written programs are used.

#### Threat actor

A **threat actor** (malicious actor) is the person or group behind a threat. Analysts profile actors by **intent**,
**capability** and **opportunity**, because that tells you what to expect next.

| Actor | Typical motivation | Capability | Example behaviour |
|---|---|---|---|
| **Nation-state / APT** | Espionage, disruption, strategic advantage | Very high; custom tooling, zero-days, patience | Long dwell time, stealthy C2, living off the land |
| **Organised cybercrime** | Money | High; ransomware-as-a-service, initial-access brokers | Phishing → credential theft → ransomware, double extortion |
| **Hacktivist** | Ideology, publicity | Low–medium | DDoS, defacement, leaks |
| **Insider** (malicious or negligent) | Revenge, money, mistakes | Legitimate access | Bulk downloads before resignation, misdirected email |
| **Script kiddie / opportunist** | Curiosity, status | Low; public tools | Mass scanning, default credentials |
| **Competitor / industrial spy** | Trade secrets | Medium–high | Targeted phishing of R&D staff |

Actors are tracked by names and clusters in TI reports and described with **TTPs**; attribution to a specific
organisation is hard and is rarely the SOC analyst's job.

#### Run book automation (RBA)

A **run book** is a documented, repeatable procedure for one operational task ("isolate a host", "reset a
compromised account"). **Run book automation (RBA)** executes those steps with software — scripts, orchestration
tools or a SOAR platform — so they run the same way every time, in seconds, with an audit trail. A **playbook** is
the higher-level decision flow for a type of incident (phishing, ransomware) that may call several run books.

| | Manual run book | Automated run book (RBA) |
|---|---|---|
| Speed | Minutes–hours | Seconds |
| Consistency | Depends on the analyst | Identical every time |
| Audit | Notes in the ticket | Every action logged automatically |
| Risk | Human error, skipped steps | Automating a wrong decision at machine speed → keep **approval gates** for destructive actions |

Good RBA design: idempotent steps, enrichment first, a human approval before disruptive actions (disable a VIP
account, isolate a server), allow-lists for critical assets, and a rollback step.

#### Reverse engineering

**Reverse engineering** works backwards from a finished artefact (binary, protocol, firmware, document) to understand
its design and behaviour without the source. In security it is used to analyse malware, recover decryption keys or
C2 protocols, write precise detections, find vulnerabilities (in authorised research) and check that a vendor
binary does what it claims. Steps: identify file format and architecture → unpack/deobfuscate → **disassemble**
(machine code to assembly) or **decompile** (to pseudo-C) → trace interesting functions (network, crypto, file
APIs) → confirm with a debugger. Legal note: reverse engineering software can be restricted by licence terms and
law; do it only on samples and software you are authorised to analyse.

#### Sliding window anomaly detection

A **sliding window** examines only the most recent events — the last *N* events or the last *T* seconds — and
moves forward as new events arrive. **Sliding window anomaly detection** compares a measurement inside the current
window with a threshold or with a **baseline** learned from earlier windows, and alerts when it deviates.

```mermaid
flowchart LR
    E1["t=0 s"] --- E2["t=10 s"] --- E3["t=20 s"] --- E4["t=30 s"] --- E5["t=40 s"] --- E6["t=50 s"]
    W1["window 1: 0–30 s<br/>count = 3"] -.-> E1
    W2["window 2: 10–40 s<br/>count = 4"] -.-> E5
    W3["window 3: 20–50 s<br/>count = 9 → anomaly"] -.-> E6
```

| Choice | Option A | Option B |
|---|---|---|
| Window type | **Sliding** (moves with every event; catches bursts that straddle boundaries) | **Tumbling/fixed** (non-overlapping buckets; cheaper; can split a burst in two) |
| Threshold | **Static** ("> 8 failed logins in 120 s") | **Dynamic** (mean + *k* standard deviations of earlier windows, or a percentile) |
| Window length | Short (fast detection, noisy) | Long (stable, slow, attacker can stay "low and slow" under it) |

Examples: brute force (failed logins per source in 2 minutes), beaconing (connections per destination per hour),
exfiltration (bytes out per host per hour compared with that host's 14-day baseline), DNS tunnelling (unique
subdomains per domain per 5 minutes).

#### Threat modeling

**Threat modeling** is a structured way to find what can go wrong in a system *before* attackers do, usually at design
time. The four questions: *What are we building? What can go wrong? What are we going to do about it? Did we do a
good job?* You draw a **data-flow diagram** with **trust boundaries**, then enumerate threats per element.

| Method | Idea |
|---|---|
| **STRIDE** | Threat categories per element: **S**poofing (authenticity), **T**ampering (integrity), **R**epudiation (non-repudiation), **I**nformation disclosure (confidentiality), **D**enial of service (availability), **E**levation of privilege (authorisation) |
| **PASTA** | Seven-stage, risk-centric process that ties threats to business impact and attack simulation |
| **Attack trees** | Goal at the root, ways to achieve it as branches; annotate cost/likelihood |
| **DREAD** (legacy scoring) | Damage, Reproducibility, Exploitability, Affected users, Discoverability — subjective, now mostly replaced by CVSS and risk matrices |
| **MITRE ATT&CK** | Knowledge base of real adversary tactics and techniques; used to check which techniques a design can detect |

#### DevSecOps

**DevSecOps** integrates security into every stage of the DevOps pipeline ("**shift left**"), as automated,
fast checks owned by the development team rather than a gate at the end.

```mermaid
flowchart LR
    P["Plan<br/>threat model"] --> C["Code<br/>IDE linting, pre-commit secret scan"]
    C --> B["Build<br/>SAST, SCA / dependency scan, SBOM"]
    B --> T["Test<br/>DAST, IaC scan, container image scan"]
    T --> R["Release<br/>image signing, policy gate"]
    R --> D["Deploy<br/>admission control, least privilege"]
    D --> O["Operate / monitor<br/>runtime detection, logs to SIEM"]
    O --> P
```

| Check | Finds | Free tool examples |
|---|---|---|
| **SAST** (static application security testing) | Insecure code patterns (injection, weak crypto) | Semgrep, Bandit (Python) |
| **SCA** (software composition analysis) | Known-vulnerable dependencies; licences; SBOM | Trivy, OSV-Scanner, Syft/Grype |
| **Secret scanning** | Keys and passwords committed to code | Gitleaks, TruffleHog |
| **IaC scanning** | Misconfigured Terraform, Kubernetes, Dockerfiles | Checkov, Trivy config, Hadolint |
| **DAST** | Vulnerabilities in the running application | OWASP ZAP |
| **Container image scanning** | Vulnerable OS packages in images | Trivy, Grype |

### 1.4 Risk, threat, vulnerability, exploit

| Term | Definition | Example |
|---|---|---|
| **Vulnerability** | A weakness in a system, process or people that could be used to cause harm | Unpatched remote-code-execution bug in a VPN appliance; no MFA |
| **Threat** | Any potential cause of an unwanted event — an actor or circumstance that could use a vulnerability | A ransomware group scanning for that appliance; a flood |
| **Exploit** | The specific code, tool or technique that takes advantage of a vulnerability | A public proof-of-concept script for the VPN bug |
| **Risk** | The likelihood that a threat uses a vulnerability, combined with the impact if it does | High: internet-facing, exploited in the wild, gateway to all servers |
| **Threat vector / attack vector** | The path the threat uses to reach the vulnerability | Internet → VPN portal on TCP 443 |
| **Asset** | Anything of value | Customer database, domain controller, reputation |

Without a vulnerability a threat cannot cause harm; without a threat a vulnerability is a latent weakness; the
**exploit** is what joins them. A **zero-day** is a vulnerability exploited before the vendor has a fix.

**Risk assessment** identifies assets, threats and vulnerabilities, estimates likelihood and impact, and produces
a prioritised risk register.

| Approach | Method | Pros / cons |
|---|---|---|
| **Qualitative** | Likelihood and impact on ordinal scales (1–5); **risk score = likelihood × impact** in a heat map | Fast, understandable; subjective |
| **Quantitative** | Money: **SLE = asset value × exposure factor**; **ALE = SLE × ARO** (annualised rate of occurrence) | Supports cost/benefit; needs data that is often missing |
| **Semi-quantitative** | Numeric scores (CVSS, threat likelihood, asset criticality) combined by a formula | Repeatable; the weights embed judgement |

**Risk scoring and weighting.** A score combines factors; **weighting** says how much each factor counts for *this*
organisation. Example used in [lab 01-11](labs/ccnacbr-lab-01-11-risk-prioritization-cvss-did/README.md):
`risk = CVSS_environmental × w_exposure × w_threat × w_asset`, where an internet-exposed asset, a vulnerability with a
public exploit or known exploitation, and a crown-jewel asset each raise the weight. Weighting is why a CVSS 9.8 on
an isolated lab printer can rank below a CVSS 7.5 on the internet-facing payment portal.

**Risk reduction (risk treatment)** — after assessment, each risk is handled one of four ways:

| Option | Meaning | Example |
|---|---|---|
| **Mitigate / reduce** | Apply controls to lower likelihood or impact | Patch, add MFA, segment the network |
| **Transfer / share** | Move financial impact to a third party | Cyber insurance, outsourcing with contractual liability |
| **Avoid** | Stop the risky activity | Decommission the legacy FTP service |
| **Accept** | Formally accept the residual risk (documented, owner signs, reviewed) | Low-impact risk where the fix costs more than the loss |

Residual risk = the risk left after controls. Inherent risk = the risk before any control.

### 1.5 Defense in depth

**Defense in depth** layers independent, different controls so that the failure or bypass of one layer does not
expose the asset. Principles:

1. **Layering** — physical, perimeter, network, host, application, data, and people/policy layers.
2. **Diversity** — layers use different mechanisms (a firewall rule and an EDR behaviour rule fail for different
   reasons).
3. **Prevent, detect, respond** at each layer — prevention will fail eventually; detection and response must exist.
4. **Least privilege and segmentation** — limit what an attacker gains from one foothold (blast radius).
5. **No single point of failure** — including people (two-person rule for critical changes) and data (offline
   backups).
6. **Assume breach** — design as if an attacker is already inside (the starting point of Zero Trust).

```mermaid
flowchart TB
    subgraph L1["Policies, procedures, awareness"]
      subgraph L2["Physical security"]
        subgraph L3["Perimeter: edge firewall, email and web gateway, DDoS protection"]
          subgraph L4["Internal network: segmentation, NAC, IPS, NetFlow"]
            subgraph L5["Host: hardening, patching, EDR, host firewall"]
              subgraph L6["Application: secure coding, WAF, authN/authZ"]
                D["Data: classification, encryption, DLP, backups"]
              end
            end
          end
        end
      end
    end
```

| Layer | Prevent | Detect | Respond |
|---|---|---|---|
| Perimeter | NGFW policy, email filtering | IPS alerts, gateway logs | Block indicators |
| Network | VLANs/ACLs, 802.1X | NetFlow/Zeek anomalies | Quarantine VLAN |
| Host | Hardening, patching, allow-listing | EDR, Sysmon, auditd | Isolate host, reimage |
| Application | Input validation, MFA | WAF, app logs | Disable account, hot-fix |
| Data | Encryption, least privilege | DLP, FIM | Restore from backup, revoke keys |

### 1.6 Access control models

Access control decides whether a **subject** (user, process) may perform an **operation** on an **object** (file,
device, record). The models differ in *who* sets the rules and *what* the decision is based on.

| Model | Who decides | Decision based on | Example | Strength / weakness |
|---|---|---|---|---|
| **DAC — discretionary** | The **owner** of the object | Owner-set permissions / ACLs | Linux `chmod 640`, `setfacl`, NTFS ACL set by the file owner | Flexible / owners can give data away; malware running as the user inherits all rights |
| **MAC — mandatory** | The **system/policy administrator**; users cannot override | **Labels**: subject clearance vs object classification (or type enforcement) | SELinux, AppArmor, military classification levels (Bell-LaPadula "no read up, no write down") | Strong containment / complex to administer |
| **Nondiscretionary** | A **central authority**, not the owner | Organisation-defined policy, usually roles or tasks | RBAC in an HR system; often used as the umbrella term that includes RBAC | Consistent / less flexible for owners |
| **RBAC — role-based** | Central admin assigns permissions to **roles**, users to roles | Job function | AD group "Helpdesk-Tier1" may reset passwords; sudoers role; RADIUS group → privilege 15 | Scales well, easy audit / role explosion |
| **Rule-based** (RuBAC) | Admin writes **rules** that apply to *all* subjects | Conditions such as source address, port, protocol | Firewall ACL, router `access-class` on VTY lines | Simple, global / not identity-aware |
| **Time-based** | Admin | **Time of day / day of week** (a special rule/attribute) | `time-range` in a Cisco ACL, `pam_time`, AD logon hours | Reduces exposure windows / time-zone and clock issues |
| **ABAC — attribute-based** | Admin writes **policies** over attributes | Attributes of subject (department, clearance), object (classification), action, and **environment** (time, location, device posture) | "Finance users on a compliant device may read invoices from the corporate network during business hours"; Cisco ISE policies, cloud IAM conditions | Fine-grained, context-aware / complex policies to test |

Two easy confusions: **RBAC** (*role*) vs **rule-based** (*rules* such as ACLs) — both abbreviate to "RBAC", so say
"role-based" or "rule-based" in full. **MAC** here is *mandatory access control*, not a MAC address.

**AAA** wraps every model:

| A | Question | Examples |
|---|---|---|
| **Authentication** | Who are you? (prove identity: something you know/have/are; MFA = two or more *different* factors) | Password + TOTP, certificate, 802.1X/EAP-TLS |
| **Authorization** | What may you do? (the access control model decides) | RADIUS returns privilege level 15; TACACS+ per-command authorisation; ABAC policy decision |
| **Accounting** | What did you do, and when? (evidence for audit and investigation) | RADIUS accounting start/stop, TACACS+ command accounting, auditd, Windows event 4624/4688 |

RADIUS (UDP 1812/1813) combines authentication and authorisation and encrypts only the password attribute; TACACS+
(TCP 49) separates all three As, encrypts the whole payload and supports per-command authorisation — the reason
it is preferred for device administration.

### 1.7 CVSS terms

The **Common Vulnerability Scoring System** (CVSS, maintained by FIRST) expresses a vulnerability's severity as a
**vector string** and a score from 0.0 to 10.0. The exam objective uses CVSS v3.x vocabulary (temporal metrics);
v3.1 is the version used here. A vector such as
`CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H` is the source of truth; the score is derived from it.

**Base metrics — exploitability**

| Metric | Values (weight) | Meaning |
|---|---|---|
| **Attack Vector (AV)** | Network N (0.85), Adjacent A (0.62), Local L (0.55), Physical P (0.20) | How remote the attacker can be. N = across routers (Internet); A = same broadcast/collision domain or logical adjacent network (Bluetooth, same VLAN); L = needs local access or a user to open a file; P = must touch the device |
| **Attack Complexity (AC)** | Low L (0.77), High H (0.44) | Conditions *beyond the attacker's control* that must exist (race condition, specific configuration, MITM position). Not "how hard to write the exploit" |
| **Privileges Required (PR)** | None N (0.85), Low L (0.62, or 0.68 if scope changed), High H (0.27, or 0.50 if scope changed) | Privileges the attacker needs **before** the attack |
| **User Interaction (UI)** | None N (0.85), Required R (0.62) | Whether a user other than the attacker must do something (click a link, open a file) |

**Base metrics — scope and impact**

| Metric | Values | Meaning |
|---|---|---|
| **Scope (S)** | Unchanged U, Changed C | Changed when the exploited component's vulnerability impacts resources in a **different security authority** (VM escape to the hypervisor, XSS running in the victim's browser, sandbox escape) |
| **Confidentiality / Integrity / Availability (C/I/A)** | High H (0.56), Low L (0.22), None N (0) | Impact on the impacted component |

**Severity ratings (v3.x):** None 0.0, Low 0.1–3.9, Medium 4.0–6.9, High 7.0–8.9, Critical 9.0–10.0.

**Temporal metrics** (change over time; multiply the base score, never raise it):

| Metric | Values (multiplier) | Meaning |
|---|---|---|
| **Exploit Code Maturity (E)** | Not defined X (1), High H (1), Functional F (0.97), Proof-of-concept P (0.94), Unproven U (0.91) | How available and reliable exploit code is |
| **Remediation Level (RL)** | X (1), Unavailable U (1), Workaround W (0.97), Temporary fix T (0.96), Official fix O (0.95) | What fix exists |
| **Report Confidence (RC)** | X (1), Confirmed C (1), Reasonable R (0.96), Unknown U (0.92) | How confident we are that the vulnerability exists as described |

**Environmental metrics** (adapt the score to *your* organisation):

| Metric | Values | Meaning |
|---|---|---|
| **Security Requirements (CR, IR, AR)** | High H (1.5), Medium M (1.0), Low L (0.5), X (1.0) | How much confidentiality, integrity and availability of this asset matter to you |
| **Modified base metrics** (MAV, MAC, MPR, MUI, MS, MC, MI, MA) | Same values as base | Override base metrics for your deployment, e.g. MAV:L because the service is reachable only from a jump host |

**Formulas (v3.1, summary).** `ISS = 1 − (1−C)(1−I)(1−A)`. If scope unchanged, `Impact = 6.42 × ISS`; if changed,
`Impact = 7.52 × (ISS − 0.029) − 3.25 × (ISS − 0.02)^15`. `Exploitability = 8.22 × AV × AC × PR × UI`. If Impact ≤ 0
the base score is 0; otherwise `Base = Roundup(min(Impact + Exploitability, 10))` (scope unchanged) or
`Roundup(min(1.08 × (Impact + Exploitability), 10))` (scope changed). `Temporal = Roundup(Base × E × RL × RC)`.
*Roundup* rounds **up** to one decimal place. Worked example from [lab 01-03](labs/ccnacbr-lab-01-03-cvss-scoring-basics/README.md):
`AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H` → ISS = 0.9148, Impact = 5.873, Exploitability = 3.887, Base = Roundup(9.760)
= **9.8 Critical**; adding `E:P/RL:O/RC:C` gives Temporal = Roundup(9.8 × 0.94 × 0.95 × 1) = Roundup(8.751) = **8.8**.

> **CVSS v4.0** (FIRST, November 2023) renames and reorganises these groups: Temporal becomes **Threat** (only
> Exploit Maturity remains), Scope is replaced by separate **vulnerable-system** and **subsequent-system** impacts,
> **Attack Requirements (AT)** is added and User Interaction gains Passive/Active values. Scanners increasingly show
> v4.0 vectors; the exam objective's terms (scope, temporal) are v3.x. Read the version prefix of every vector.

CVSS measures **severity**, not **risk**: it does not know whether the asset is exposed, valuable or already being
attacked. Combine it with threat data (for example the CISA Known Exploited Vulnerabilities catalogue or EPSS
probabilities) and asset context to prioritise.

### 1.8 Data visibility challenges

Detection depends on seeing the right data. Every telemetry source has blind spots that attackers use.

| Domain | Challenge | Effect on detection | Mitigation |
|---|---|---|---|
| **Network** | **Encryption** (TLS 1.3, QUIC, DoH, VPN/IPsec) | Payload, URL and file content invisible; signatures on content fail | Metadata analysis (SNI where still visible, JA3/JA4, certificate data, flow size/timing), TLS inspection where lawful and justified, endpoint telemetry |
| | **NAT / PAT** | Many inside hosts share one outside address; outside logs cannot name the host | Keep NAT translation logs with time; correlate by 5-tuple and port |
| | **Tunnelling and encapsulation** (GRE, VXLAN, DNS tunnelling, SSH) | Inner traffic hidden from sensors that do not decapsulate | Decapsulating sensors, DNS analytics, block unapproved tunnels |
| | **Sensor placement / east-west traffic** | Traffic inside a VLAN or between VMs on one host never crosses the sensor | SPAN/TAP at the right point, virtual TAPs, flow export from switches and hypervisors |
| | **Volume and packet loss** | Oversubscribed SPAN drops packets; full PCAP too large to keep | Flow records (NetFlow/IPFIX) for long retention, PCAP on demand, filtering |
| | **Load balancers and proxies** | Server logs show the proxy address, not the client | `X-Forwarded-For` logging, proxy logs correlated by time |
| | **Peer-to-peer / Tor / cloud CDNs** | Destinations look legitimate or are anonymous | Reputation, behaviour baselines |
| **Host** | **Agent coverage gaps** | Unmanaged, IoT, BYOD and appliance devices produce no host telemetry | Asset inventory vs agent inventory reconciliation; network telemetry |
| | **Logging not enabled / too little** | Process creation (Windows 4688 with command line, Sysmon 1), PowerShell script block logging (4104) or auditd rules missing | Logging baselines, GPO, configuration management |
| | **Log tampering and anti-forensics** | Attacker clears logs (Windows 1102), stops agents, timestomps files | Forward logs off the host quickly, alert on log clearing and agent stop |
| | **Retention and rotation** | Evidence rolled over before the investigation | Size/retention policy, central storage |
| | **Time** | Unsynchronised clocks and mixed time zones break correlation | NTP everywhere, store UTC |
| **Cloud** | **No physical tap; limited packet capture** | Only provider flow logs (5-tuple metadata, sampled or aggregated) | Enable flow logs, traffic mirroring where offered |
| | **Shared responsibility** | Provider-managed layers (hypervisor, SaaS internals) are not visible to the customer | Use provider audit logs, contractual logging requirements |
| | **Logging is off or partial by default** | Data-plane events (object reads) often need explicit enabling and cost money | Logging policy, CSPM checks |
| | **Ephemeral and auto-scaled resources** | Containers/functions exist for seconds; IPs are reused | Log resource IDs and tags, not only IPs; ship logs immediately |
| | **Multi-cloud and SaaS sprawl, API rate limits** | Different formats and delays | Normalisation in the SIEM, CASB |

### 1.9 Data loss from traffic profiles

A **traffic profile** is the normal pattern of a host, user or application: which protocols, which destinations,
how many bytes in each direction, and when. Data loss (exfiltration) stands out as a deviation from that profile.

| Indicator | Why it suggests data loss | Example from the labs |
|---|---|---|
| **Outbound volume far above baseline** | Most clients download more than they upload; a sudden large upload is unusual | Workstation baseline ≈ 20 MB/day out; one evening 1.2 GB to one external address |
| **Upload/download ratio inverted** | Bytes out ≫ bytes in on a session that normally pulls data | HTTPS session with 300 MB out, 40 kB in |
| **Unusual destination** | New country, newly registered domain, personal cloud storage, raw IP without DNS lookup | Direct connection to `198.51.100.77:443` with no preceding DNS query |
| **Unusual time** | Transfers outside working hours | 02:13–02:41 on a Sunday |
| **Unusual protocol or port** | FTP, SCP/SFTP, SMB, or ICMP from a host that never uses them | `tcp/21` from an HR workstation |
| **DNS tunnelling** | Long, high-entropy subdomains, many unique names, TXT/NULL records, high query rate to one domain | 3 000 queries to `*.t.exfil.example.net` with 50-character labels |
| **Steady small chunks** ("low and slow") | Stays under volume thresholds; visible only over longer windows | 2 MB every 10 minutes for 3 days |
| **Database or file-server access spike followed by outbound spike** | Staging then exfiltration | SMB reads of 4 GB from the file server, then upload |

Sources: NetFlow/IPFIX and Zeek `conn.log` (bytes per direction, duration), proxy logs (method, bytes, category),
DNS logs, firewall logs, cloud flow logs. Payload is often encrypted, so profiles are built from **metadata**.

### 1.10 The 5-tuple approach

The **5-tuple** identifies a single network conversation (flow): **source IP, source port, destination IP,
destination port, protocol** (Layer 4 protocol such as TCP 6, UDP 17, ICMP 1). Most security logs record it —
firewall, NetFlow, IDS, proxy, Zeek, cloud flow logs — so it is the common key that joins them.

```mermaid
sequenceDiagram
    participant IDS as IDS alert (outside sensor)
    participant FW as Firewall NAT log
    participant DHCP as DHCP log
    participant EDR as Endpoint / Sysmon
    IDS->>FW: 203.0.113.10:40312 → 198.51.100.77:443/TCP at 02:14:07Z
    FW->>DHCP: translated from 10.0.10.23:51544 (same timestamp)
    DHCP->>EDR: 10.0.10.23 leased to MAC 52:54:00:1a:2b:3c = host FIN-PC07
    EDR-->>IDS: Sysmon event 3: rclone.exe connected 10.0.10.23:51544 → 198.51.100.77:443
```

Procedure for isolating a compromised host in a grouped set of logs:

1. Take the alert's 5-tuple and timestamp; normalise time to UTC and allow a small tolerance for clock skew.
2. Filter each log source on the parts it can see (outside logs see the translated source; inside logs see the
   original).
3. **Pivot across NAT** with the translation log (inside IP:port ↔ outside IP:port).
4. **Pivot across DHCP / VPN / IdP** logs to map the inside IP at that time to a MAC, hostname and user.
5. Pivot to the endpoint (Sysmon event 3 / EDR network events) with the inside 5-tuple to find the **process**.
6. Widen: group all flows by source IP (or by destination) to see everything that host did, and check whether other
   hosts talked to the same destination.

Why it works: the 5-tuple plus time is close to unique. Why it can fail: source ports are reused, PAT maps many hosts
to one address, DHCP leases change, clocks differ, and logs that only keep 3-tuples (IPs + protocol) or sampled flows
lose precision.

### 1.11 Rule-based vs behavioral and statistical detection

| | **Rule-based (signature)** | **Behavioral (heuristic)** | **Statistical (anomaly)** |
|---|---|---|---|
| Detects | A known pattern: byte string, hash, IOC, exact sequence | Actions that resemble malicious behaviour regardless of tool (Office spawning PowerShell, LSASS memory read, mass file renames) | Deviation from a learned baseline (volume, frequency, rarity, time) |
| Example | Suricata `alert http ... content:"/admin.php?cmd="`; YARA string match; IOC match | EDR rule "process encrypts > 100 files/min"; Sigma rule on parent–child process | Host sends 15 σ more bytes than its 14-day mean; sliding-window failed-login burst; rare-domain score |
| Strengths | Precise, explainable, low false positives for known threats, cheap | Catches unknown tools that behave like known techniques | Catches novel and insider activity without prior knowledge |
| Weaknesses | Blind to new/modified threats; needs constant updates; evaded by encryption/obfuscation | Needs good telemetry (agents); tuning for admin tools | Needs a clean baseline and training time; more false positives; attacker can poison the baseline or stay below it |
| Explainability | Highest | Medium | Lowest (why is it anomalous?) |

In practice they are layered: rules for known-bad, behaviour for known techniques, statistics for unknowns — and
correlation in the SIEM to raise confidence when several fire together.

## Configuration Reference

### tshark and Zeek — 5-tuple and traffic-profile queries

```bash
# Conversation table (bytes and packets per IPv4 pair and per TCP 5-tuple)
tshark -r capture.pcap -q -z conv,ip
tshark -r capture.pcap -q -z conv,tcp

# All packets of one 5-tuple (both directions)
tshark -r capture.pcap -Y 'ip.addr==10.0.10.23 && tcp.port==51544 && ip.addr==198.51.100.77 && tcp.port==443'

# Connections that were not preceded by a DNS lookup: list destinations, then compare with DNS answers
tshark -r capture.pcap -Y 'tcp.flags.syn==1 && tcp.flags.ack==0' -T fields -e ip.dst | sort -u
tshark -r capture.pcap -Y 'dns.flags.response==1' -T fields -e dns.a | tr ',' '\n' | sort -u

# Zeek: top talkers by bytes sent (orig_bytes) from conn.log
zeek-cut id.orig_h id.resp_h id.resp_p proto orig_bytes resp_bytes < conn.log | sort -k5 -n -r | head
```

### Suricata rule (rule-based) and Wazuh frequency rule (sliding window)

```text
# local.rules — signature for a lab-only beacon URI
alert http $HOME_NET any -> $EXTERNAL_NET any (msg:"LAB beacon URI"; flow:established,to_server; \
  http.uri; content:"/sync/check-in"; startswith; classtype:trojan-activity; sid:9000001; rev:1;)
```

```xml
<!-- /var/ossec/etc/rules/local_rules.xml — 8 SSH authentication failures from one source in 120 s -->
<group name="local,sshd,">
  <rule id="100100" level="10" frequency="8" timeframe="120">
    <if_matched_sid>5716</if_matched_sid>
    <same_source_ip />
    <description>Lab: SSH brute force (8 failures in 120 s from one source)</description>
  </rule>
</group>
```

### Linux access control (DAC, MAC, RBAC, time-based)

```bash
chmod 640 /srv/finance/report.csv; chown alice:finance /srv/finance/report.csv   # DAC by owner
setfacl -m u:bob:r /srv/finance/report.csv; getfacl /srv/finance/report.csv       # DAC ACL entry
aa-status; aa-enforce /etc/apparmor.d/usr.local.bin.report-export                   # MAC (AppArmor)
echo '%helpdesk ALL=(root) /usr/bin/systemctl restart nginx' > /etc/sudoers.d/helpdesk  # RBAC via group
visudo -cf /etc/sudoers.d/helpdesk
# /etc/security/time.conf — time-based: contractor accounts carol and erin may use sshd only Mon-Fri 08:00-18:00
#   sshd;*;carol|erin;Wk0800-1800      (needs "account required pam_time.so" in /etc/pam.d/sshd)
```

### Cisco IOS — AAA, rule-based and time-based access

```text
aaa new-model
radius server RAD1
 address ipv4 10.0.100.20 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa authentication login VTY group radius local
aaa authorization exec VTY group radius local
aaa accounting exec default start-stop group radius
time-range BUSINESS-HOURS
 periodic weekdays 8:00 to 18:00
ip access-list extended MGMT-IN
 permit tcp 10.0.99.0 0.0.0.255 any eq 22 time-range BUSINESS-HOURS
 deny   ip any any log
line vty 0 4
 access-class MGMT-IN in
 login authentication VTY
 authorization exec VTY
 transport input ssh
```

### CVSS calculation from the command line

```bash
# Calculator written for lab 01-03 (standard library only)
python3 cvss31.py 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H/E:P/RL:O/RC:C'
python3 cvss31.py --csv vulns.csv          # score a register
```

## Verification Commands

| Command | What it proves |
|---|---|
| `tshark -r cap.pcap -q -z conv,tcp` | Every TCP 5-tuple with bytes in each direction — the raw material for traffic profiles (1.9, 1.10) |
| `zeek -r cap.pcap` then `zeek-cut ... < conn.log` | Zeek parsed the capture; `orig_bytes`/`resp_bytes` give direction-aware volumes |
| `sudo /var/ossec/bin/wazuh-logtest` | A pasted log line decodes and triggers the expected rule id (rule-based and frequency rules) |
| `sudo /var/ossec/bin/agent_control -l` | Which agents are active or disconnected — agent coverage (1.2.b, 1.8) |
| `getfacl <file>`, `ls -l`, `aa-status`, `sudo -l -U <user>` | DAC, MAC and RBAC are what you designed (1.6) |
| `show aaa servers`, `show accounting`, `show time-range`, `show access-lists` | AAA server state, accounting records, and whether a time-based ACE is active now |
| `python3 cvss31.py <vector>` | The vector parses and produces the expected base/temporal/environmental score (1.7) |
| `chronyc tracking` / `w32tm /query /status` | Clocks are synchronised so cross-source 5-tuple correlation works |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Alert's 5-tuple not found in the firewall log | Looking for the inside address in an outside log (or vice versa); clock skew; firewall logs only denies | Pivot through the NAT log; widen the time window by the measured skew; enable logging of allowed sessions for sensitive zones |
| Two hosts appear to own the same IP in one hour | DHCP lease changed; VPN pool reuse | Use the DHCP/VPN log entry valid **at the event time**, not the current lease |
| Exfiltration rule never fires, but data left | Static threshold too high; low-and-slow transfers under the window; encrypted channel invisible to content rules | Add per-host baselines, longer windows (24 h, 7 d), ratio and destination-rarity features |
| Sliding-window rule floods the queue | Window too short or threshold too low; scanners or monitoring tools counted | Raise threshold or window, group by source, allow-list known scanners with expiry |
| Host shows no endpoint events | Agent missing/stopped, wrong manager address, clock or certificate error | `agent_control -l`, agent service status, compare asset inventory with agent list |
| CVSS score differs from the scanner's | Different CVSS version (v3.1 vs v4.0), environmental metrics applied, or a typo in one metric | Compare vectors metric by metric, not scores |
| User has access they should not have | DAC ACL entry granted by an owner, stale group membership, overlapping sudo rules | `getfacl`, `id user`, `sudo -l -U user`; review role assignments |
| Time-based ACE never matches | Router clock wrong or not synchronised; time-range typo | `show clock`, `show ntp status`, `show time-range` (active/inactive) |

## Knowledge Check

**Q1.** An attacker copies a customer database to an external server and then deletes the original. Which CIA
properties are violated?

<details><summary>Answer</summary>

Confidentiality (data disclosed to an unauthorised party) and availability (the authorised copy is gone). If the
attacker modified records before deleting, integrity too. Classify by every effect, not just the first.

</details>

**Q2.** Why does a SOC keep NetFlow collection even after deploying EDR agents on every laptop?

<details><summary>Answer</summary>

Agent-based telemetry only covers hosts that run the agent. Network telemetry is agentless: it sees unmanaged devices
(printers, IoT, BYOD, appliances) and hosts whose agent was stopped or removed, and gives east-west context.

</details>

**Q3.** A file is detected by a modern antimalware product but not by a legacy signature AV. Name two techniques that
could explain the difference.

<details><summary>Answer</summary>

Behaviour monitoring (for example detecting mass file encryption or a suspicious parent–child process chain),
heuristics or machine-learning classification, cloud reputation and sandbox detonation. Legacy AV relies mainly on
signatures that a repacked or new sample does not match.

</details>

**Q4.** What is the difference between a run book and a playbook, and why do automated run books keep approval gates?

<details><summary>Answer</summary>

A run book is the step-by-step procedure for one task; a playbook is the decision flow for a type of incident that
calls run books. Disruptive actions (disabling a VIP account, isolating a server) are gated because automation
repeats a wrong decision at machine speed.

</details>

**Q5.** A detection compares the number of distinct DNS subdomains queried per domain in the last 5 minutes with the
previous 24 hours. What kind of detection is this and what does it look for?

<details><summary>Answer</summary>

Sliding window anomaly detection (statistical). A sharp rise in unique subdomains for one domain suggests DNS
tunnelling or exfiltration.

</details>

**Q6.** In STRIDE, which threat category maps to the loss of non-repudiation, and which control addresses it?

<details><summary>Answer</summary>

Repudiation. Controls: trustworthy accounting/audit logs that the actor cannot alter, digital signatures, time
synchronisation.

</details>

**Q7.** Classify: (a) a public script that triggers a buffer overflow; (b) the overflow bug in the VPN service; (c) a
criminal group scanning for that VPN; (d) the chance that they encrypt the file servers this quarter and what it would
cost.

<details><summary>Answer</summary>

(a) exploit, (b) vulnerability, (c) threat (threat actor), (d) risk.

</details>

**Q8.** A file owner grants a colleague read access with `setfacl`. A policy later prevents the same process from
reading the file even though the ACL allows it, and the owner cannot change that policy. Which two models are at work?

<details><summary>Answer</summary>

Discretionary access control (owner-granted ACL) and mandatory access control (an AppArmor/SELinux policy set by the
administrator that the owner cannot override). MAC is evaluated in addition to DAC; both must allow the access.

</details>

**Q9.** "Finance staff may approve payments only from a managed device on the corporate network during business
hours." Which access control model fits best and why?

<details><summary>Answer</summary>

Attribute-based access control: the decision combines subject (department), object/action (payment approval) and
environment attributes (device posture, network location, time). RBAC alone cannot express device and time
conditions.

</details>

**Q10.** Compute the base score of `CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H` and the temporal score with
`E:P/RL:O/RC:C`.

<details><summary>Answer</summary>

Base 9.8 (Critical). Temporal = Roundup(9.8 × 0.94 × 0.95 × 1.0) = Roundup(8.7514) = 8.8.

</details>

**Q11.** A cross-site scripting bug in a web application runs attacker script in the victim's browser. Which CVSS v3.1
scope value and user-interaction value are usually chosen, and why?

<details><summary>Answer</summary>

Scope Changed (the vulnerable component is the web application, the impacted component is the user's browser — a
different security authority) and User Interaction Required (the victim must visit a crafted link or page).

</details>

**Q12.** The perimeter IDS alerts on `203.0.113.10:40312 → 198.51.100.77:443`. Which two logs do you need to name the
inside host and its user, and in which order?

<details><summary>Answer</summary>

First the firewall NAT/PAT translation log for that outside 5-tuple and time (gives the inside IP and port), then the
DHCP (or VPN) lease log for that inside IP at that time (gives MAC/hostname), then the authentication/EDR logs for the
user and process.

</details>

**Q13.** Give three reasons a cloud workload can be harder to monitor than an on-premises server.

<details><summary>Answer</summary>

No physical tap and often only flow-log metadata; data-plane logging disabled by default; ephemeral resources with
reused IPs; provider-managed layers hidden by the shared responsibility model; API rate limits and format differences.

</details>

**Q14.** When would you prefer a statistical detection over a signature, and what is its main operational cost?

<details><summary>Answer</summary>

When the threat is unknown or uses legitimate tools and channels (insider exfiltration over HTTPS, new malware
families) so no signature exists. The cost is more false positives, a training period and the need for a clean,
maintained baseline.

</details>

## Labs

Lab environment and addressing for every lab: see the
[certification overview](../README.md#lab-environment). The scripts in these labs need only Python 3.10+ (some
also `scapy` or `yara-python` from PyPI) and run on any Linux analyst VM.

| Lab | Level | Objectives | Purpose |
|---|---|---|---|
| [01 CIA, Security Deployments, Risk Register and Defense in Depth on a Small Web Server](labs/ccnacbr-lab-01-01-cia-deployments-risk-baseline/README.md) | 1 Fundamentals | 1.1, 1.2.a–f, 1.4.a–d, 1.5 | Map deployed controls to CIA, agent vs agentless checks, first risk register |
| [02 Access Control Models on Linux](labs/ccnacbr-lab-01-02-access-control-models-linux/README.md) | 1 Fundamentals | 1.1, 1.6.a–h | DAC, MAC (AppArmor), RBAC (sudo), time-based (pam_time), rule-based (nftables) and an ABAC decision point on Linux |
| [03 CVSS v3.1 Scoring by Hand and by Script](labs/ccnacbr-lab-01-03-cvss-scoring-basics/README.md) | 1 Fundamentals | 1.4.a–d, 1.7.a–g | CVSS v3.1 base, temporal and environmental scoring with a verified calculator |
| [04 SOC Terms Workbench](labs/ccnacbr-lab-01-04-soc-terms-workbench/README.md) | 1 Fundamentals | 1.3.a–i | SOC vocabulary hands-on: TI matching, hunting, sliding window, run book, malware and RE basics, threat model, DevSecOps |
| [05 Five-Tuple Flows, Traffic Profiles and Detection Types on a Synthetic Office Capture](labs/ccnacbr-lab-01-05-five-tuple-traffic-profiles/README.md) | 1 Fundamentals | 1.3.g, 1.8, 1.9, 1.10, 1.11 | Flow table and traffic profiles from a synthetic office capture; 5-tuple isolation; visibility limits |
| [06 SIEM, SOAR and Log Pipeline](labs/ccnacbr-lab-01-06-siem-soar-log-pipeline/README.md) | 2 Intermediate | 1.2.a, 1.2.b, 1.2.d, 1.3.b, 1.3.e, 1.3.g, 1.8, 1.9, 1.10, 1.11 | Wazuh rules (rule-based and frequency), Zeek and conntrack logs, SOAR integration and NAT 5-tuple correlation, 5 faults |
| [07 Threat Model and DevSecOps Pipeline for a Containerised Cloud Service](labs/ccnacbr-lab-01-07-threat-model-devsecops-containers/README.md) | 2 Intermediate | 1.1, 1.2.e, 1.2.f, 1.3.h, 1.3.i, 1.4.a–d, 1.5, 1.7.a–g | STRIDE threat model, six-gate DevSecOps pipeline, container and cloud hardening, CVSS environmental scoring, 5 faults |
| [08 Safe Malware Analysis and Reverse Engineering of a Benign Beacon](labs/ccnacbr-lab-01-08-safe-malware-analysis-yara/README.md) | 2 Intermediate | 1.2.c, 1.3.a, 1.3.c, 1.3.d, 1.3.f, 1.11 | Static, RE and dynamic analysis of a benign beacon; hash signature vs YARA vs behaviour; IOCs and actor, 5 faults |
| [09 Enterprise AAA and Access Control Models](labs/ccnacbr-lab-01-09-enterprise-aaa-access-control/README.md) | 2 Intermediate | 1.6.a–h | FreeRADIUS roles, IOS CLI views, ABAC policy, rule- and time-based ACLs, accounting, 5 faults |
| [10 Hypothesis-Driven Exfiltration Hunt Across NAT, Proxy, DNS, DHCP and Logon Evidence](labs/ccnacbr-lab-01-10-exfiltration-hunt/README.md) | 3 Advanced | 1.3.a, 1.3.b, 1.3.d, 1.3.g, 1.8, 1.9, 1.10, 1.11 | Hypothesis-driven hunt across PAT, proxy, DNS, DHCP and logons; DNS-tunnel and upload detection; 5 analysis faults |
| [11 Risk Prioritisation with CVSS Temporal and Environmental Scores, Weighting, Treatment and Defense-in-Depth Gaps](labs/ccnacbr-lab-01-11-risk-prioritization-cvss-did/README.md) | 3 Advanced | 1.1, 1.4.a–d, 1.5, 1.7.a–g | Weighted risk ranking from CVSS temporal/environmental scores, treatment and ALE, DiD gaps, audit of a faulty register |
| [12 Access Control Fault Hunt on a Finance File Server](labs/ccnacbr-lab-01-12-access-control-fault-hunt/README.md) | 3 Advanced | 1.1, 1.6.a–h | Nine access-control faults across all models on a file server; rule-based audit plus manual review; fix and prove |
| [13 SOC Architecture and Automation Review](labs/ccnacbr-lab-01-13-soc-architecture-automation-review/README.md) | 3 Advanced | 1.2.a–f, 1.3.c, 1.3.e, 1.3.f, 1.3.h, 1.3.i | Deployment coverage vs detection use cases, SOAR run-book safety lint, SOAR threat model, target architecture |

### References

- Cisco 200-201 CCNACBR exam page: <https://www.cisco.com/site/us/en/learn/training-certifications/exams/cbrops.html>
- FIRST CVSS v3.1 specification: <https://www.first.org/cvss/v3.1/specification-document>
- FIRST CVSS v4.0 specification: <https://www.first.org/cvss/v4.0/specification-document>
- NIST SP 800-30 Rev. 1 — Guide for Conducting Risk Assessments: <https://csrc.nist.gov/pubs/sp/800/30/r1/final>
- NIST SP 800-162 — Guide to Attribute Based Access Control: <https://csrc.nist.gov/pubs/sp/800/162/upd2/final>
- NIST SP 800-92 — Guide to Computer Security Log Management: <https://csrc.nist.gov/pubs/sp/800/92/final>
- NIST SP 800-218 — Secure Software Development Framework: <https://csrc.nist.gov/pubs/sp/800/218/final>
- OASIS STIX 2.1: <https://docs.oasis-open.org/cti/stix/v2.1/stix-v2.1.html>
- FIRST Traffic Light Protocol 2.0: <https://www.first.org/tlp/>
- MITRE ATT&CK: <https://attack.mitre.org/>
- Zeek documentation (conn.log): <https://docs.zeek.org/en/master/logs/conn.html>
- Suricata rules documentation: <https://docs.suricata.io/en/latest/rules/index.html>
- Wazuh ruleset reference: <https://documentation.wazuh.com/current/user-manual/ruleset/index.html>
- OWASP Threat Modeling: <https://owasp.org/www-community/Threat_Modeling>

## ملخص بالعربية

تشرح هذه الوحدة المجال الأول من امتحان CCNA Cybersecurity (200-201) وهو المفاهيم الأمنية بعيون محلل مركز العمليات
الأمنية (SOC). نبدأ بمثلث **CIA**: السرية والسلامة والإتاحة، ونتعلم تصنيف الحادثة الواحدة حسب كل خاصية انتهكتها.
ثم نقارن **أنماط النشر الأمني**: أنظمة الشبكة والأجهزة الطرفية والتطبيقات، والحماية المعتمدة على **وكيل (Agent)**
مقابل الحماية **بدون وكيل (Agentless)**، ومضاد الفيروسات التقليدي المعتمد على التواقيع مقابل حلول مكافحة البرمجيات
الخبيثة الحديثة التي تراقب السلوك (EDR)، ودور **SIEM** في الربط والتنبيه و**SOAR** في الأتمتة والاستجابة وإدارة
السجلات (Log management)، وأمن الحاويات والآلات الافتراضية، والنشر السحابي ونموذج **المسؤولية المشتركة**. ونشرح
مصطلحات العمل اليومي: **استخبارات التهديدات** (IOC وTTP وSTIX/TAXII وهرم الألم)، و**صيد التهديدات** المبني على
فرضية، و**تحليل البرمجيات الخبيثة** الساكن والديناميكي، و**الجهة المهدِّدة** ودوافعها، و**أتمتة كتيبات التشغيل (RBA)**،
و**الهندسة العكسية**، و**كشف الشذوذ بالنافذة المنزلقة**، و**نمذجة التهديدات** (STRIDE)، و**DevSecOps** (SAST وSCA
وفحص الأسرار). ثم نفرّق بين **الخطر والتهديد والثغرة والاستغلال**، ونقيّم الخطر نوعياً وكمياً (SLE وALE) ونعطي
الأوزان ونختار المعالجة (تخفيف، نقل، تجنب، قبول)، ونطبق مبدأ **الدفاع المتعدد الطبقات**. ونقارن **نماذج التحكم في
الوصول**: التقديري DAC والإلزامي MAC وغير التقديري والمبني على الأدوار RBAC والمبني على القواعد والمبني على الوقت
والمبني على السمات ABAC، مع **AAA**. ونقرأ متجه **CVSS v3.1**: ناقل الهجوم، تعقيد الهجوم، الصلاحيات المطلوبة، تفاعل
المستخدم، النطاق، والمقاييس الزمنية والبيئية، ونحسب الدرجة بأنفسنا. وأخيراً نتعرف على **تحديات رؤية البيانات** في
الشبكة (التشفير وNAT والأنفاق) والمضيف (غياب الوكيل وحذف السجلات) والسحابة، وعلى اكتشاف **تسرب البيانات من ملف
حركة المرور** (حجم الرفع غير المعتاد والوجهات والأوقات الغريبة)، وعلى منهج **الخماسية (5-tuple)**: عنوان المصدر
ومنفذه وعنوان الوجهة ومنفذها والبروتوكول لعزل المضيف المخترق عبر سجلات الجدار الناري وNAT وDHCP، وعلى الفرق بين
**الكشف بالقواعد** و**الكشف السلوكي والإحصائي**. كل المعامل تعمل في بيئة معزولة ببيانات مُولَّدة اصطناعياً.
