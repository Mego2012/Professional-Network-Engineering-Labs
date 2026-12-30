# Module 05 — Security Program Management and Oversight

**Scope:** Exam — CompTIA Security+ SY0-801 (V8), domain 5.0 Security Program Management and Oversight.

Domains 1–4 are about controls you can configure. Domain 5 is about the **programme** that decides which controls
exist, who owns them, how much risk is acceptable, which suppliers you trust, how you prove compliance and how
people learn to behave securely. Here a weak artefact (an unread policy, a stale risk register, a contract without
a right-to-audit clause, a training dashboard that counts the wrong thing) can make perfect firewall rules
irrelevant. The registry lists this domain at **14 %** of the exam.

The labs treat governance, risk and compliance (GRC) as engineering: every lab gives you real artefacts (policy
library, risk register, BIA, vendor registry, evidence packs, campaign exports) with faults in them, and a small
Python helper script that turns "review the document" into a measurable check. For the basics of risk and
policies at entry level see [CCST Cybersecurity — vulnerability and risk management](../../ccst-cybersecurity/04-vulnerability-and-risk-management/README.md);
for the analyst's view of security policies and procedures see
[CCNA Cybersecurity — security policies and procedures](../../ccna-cybersecurity/05-security-policies-and-procedures/README.md).
This module links to them rather than repeating them.

## Learning Objectives

After this module you can:

- **Explain** the governance hierarchy — policies, standards, procedures, guidelines and plans — with the examples
  named in 5.1 (benchmarks, baselines, password and encryption standards, SOPs, runbooks, BCP/DRP, the required
  policy set), and **maintain** a document library with owners, approval and review dates.
- **Run** the risk management process: identify assets and owners, score and categorise risks, analyse them
  qualitatively and quantitatively (SLE, ARO, ALE), keep and communicate a risk register, choose a treatment, and
  connect it to the BIA, risk appetite, residual risk and management oversight (5.2).
- **Manage** third-party risk from selection (EOI, RFI, RFP, RFQ, due diligence, conflict of interest) through
  agreements (MSA, SOW, SLA, SLO, NDA, MOU, MOA) to monitoring (right to audit, SLA measurement, vendor registry,
  assessments, attestations, penetration tests), within real constraints and under rules of engagement (5.3).
- **Summarise** effective compliance: compliance training, attestations and acknowledgements, consequences of
  non-compliance, privacy rights and roles, legal holds, legal orders and retention (5.4).
- **Plan** audits and assessments: data gathering (sampling, questionnaires, interviews, assertions, ATT&CK, Cyber
  Kill Chain, Diamond Model), scoping, engagement types, penetration-test types, frameworks, functional and
  behavioural testing (5.5).
- **Apply** security awareness in a scenario: training types, delivery mechanisms, effectiveness metrics,
  managerial reports, behaviour risk scoring and common topics including BEC and emerging threats (5.6).

## Exam Mapping

Registry: [comptia-security-plus-sy0-801](../../../certifications/comptia-security-plus-sy0-801.yaml). CompTIA does
not letter the bullets of an objective; the letters below are this project's lettering, in document order (see the
registry note). The examples in the official objectives are not exhaustive.

Labs: F = fundamentals, I = intermediate, A = advanced; the number is the lab number in this module.

| Topic | Official bullet | Theory | Labs |
|---|---|---|---|
| 5.1.a | Guidelines | [Guidelines](#guidelines) | F 01, I 07, A 13 |
| 5.1.b | Standards | [Standards](#standards) | F 01, I 07, A 13 |
| 5.1.c | Procedures | [Procedures](#procedures) | F 01, I 07, A 13 |
| 5.1.d | Plans | [Plans](#plans) | F 01, F 02, I 08, A 13 |
| 5.1.e | Policies | [Policies](#policies) | F 01, I 07, A 13 |
| 5.2.a | Risk identification | [Risk identification](#risk-identification) | F 02, I 08, A 14 |
| 5.2.b | Risk assessment | [Risk assessment](#risk-assessment) | F 02, I 08, A 14 |
| 5.2.c | Risk analysis | [Risk analysis](#risk-analysis) | F 02, I 08, A 14 |
| 5.2.d | Risk register | [Risk register](#risk-register) | F 02, I 08, A 14 |
| 5.2.e | Risk treatment | [Risk treatment](#risk-treatment) | F 02, I 08, A 14 |
| 5.2.f | Business-level considerations | [Business-level considerations](#business-level-considerations) | F 02, I 08, A 14 |
| 5.3.a | Vendor selection | [Vendor selection](#vendor-selection) | F 03, I 09, A 14 |
| 5.3.b | Agreement types | [Agreement types](#agreement-types) | F 03, I 09, A 14 |
| 5.3.c | Vendor monitoring | [Vendor monitoring](#vendor-monitoring) | F 03, I 09, A 14 |
| 5.3.d | Limitations/constraints | [Limitations/constraints](#limitationsconstraints) | F 03, I 09, A 14 |
| 5.3.e | Rules of engagement | [Rules of engagement](#rules-of-engagement) | F 03, F 05, I 09, A 14, A 15 |
| 5.4.a | Compliance training | [Compliance training](#compliance-training) | F 04, I 10, A 13 |
| 5.4.b | Compliance monitoring | [Compliance monitoring](#compliance-monitoring) | F 04, I 10, A 13 |
| 5.4.c | Consequences of non-compliance | [Consequences](#consequences-of-non-compliance) | F 04, I 10, A 13 |
| 5.4.d | Privacy | [Privacy](#privacy) | F 04, I 10, A 13 |
| 5.4.e | Legal compliance | [Legal compliance](#legal-compliance) | F 04, I 10, A 13 |
| 5.5.a | Data gathering | [Data gathering](#data-gathering) | F 05, I 07, I 11, A 15 |
| 5.5.b | Scoping | [Scoping](#scoping) | F 05, I 11, A 15 |
| 5.5.c | Engagement types | [Engagement types](#engagement-types) | F 05, I 11, A 13, A 15 |
| 5.5.d | Penetration testing | [Penetration testing](#penetration-testing) | F 05, I 11, A 15 |
| 5.5.e | Frameworks and standards | [Frameworks and standards](#frameworks-and-standards) | F 05, I 11, A 13, A 15 |
| 5.5.f | Functional testing | [Functional and behavioural testing](#functional-and-behavioural-testing) | F 05, I 07, I 11, A 15 |
| 5.5.g | Behavioral testing | [Functional and behavioural testing](#functional-and-behavioural-testing) | F 05, I 12, A 15 |
| 5.6.a | Types of training | [Types of training](#types-of-training) | F 06, I 12, A 16 |
| 5.6.b | Delivery mechanisms | [Delivery mechanisms](#delivery-mechanisms) | F 06, I 12, A 16 |
| 5.6.c | Reporting and monitoring of effectiveness | [Reporting and monitoring](#reporting-and-monitoring-of-effectiveness) | F 06, I 12, A 16 |
| 5.6.d | Common training topics | [Common training topics](#common-training-topics) | F 06, I 12, A 16 |

## Key Concepts

### Module lab environment

All labs use the fictional company **Example Logistics Ltd** and synthetic data only. Most GRC labs need one
analyst workstation with Python 3.10+; the assessment labs add lab-owned targets on an isolated range.

| Segment | Prefix | Hosts | Used in |
|---|---|---|---|
| GRC-NET | 10.0.105.0/24 | ANALYST01 .10, SIM01 .70, CLIENT01 .71 | All labs; phishing simulation (12) |
| TARGET-NET | 10.0.150.0/24 | DC01 .10, TARGET01 .20, WEB01 .30, LNX01 .31, ANALYST01 .50, ATTACKER01 .66 | Audit scoping (05), IAM audit (11), purple team (15) |

```mermaid
flowchart TB
    GOV["Governance<br/>policies, standards, procedures, plans (5.1)"] --> RISK["Risk management<br/>register, BIA, appetite, treatment (5.2)"]
    RISK --> TPRM["Third-party risk<br/>selection, contracts, monitoring (5.3)"]
    RISK --> COMP["Compliance<br/>training, attestations, privacy, legal (5.4)"]
    COMP --> AUD["Audit and assessment<br/>scoping, evidence, testing (5.5)"]
    TPRM --> AUD
    AUD -- "findings" --> GOV
    AWR["Awareness<br/>training, simulations, metrics (5.6)"] --> RISK
    AUD -- "behavioural results" --> AWR
```

Every helper script in the labs uses only the Python standard library, reads CSV/JSON you can open in a
spreadsheet, prints its findings, and returns a non-zero exit code when it finds problems — so it can run in a
pipeline as a control check.

### 5.1 Governance, risk and compliance artefacts

Governance artefacts differ in **authority** (who approves), **force** (mandatory or advisory) and **level of
detail**. A good library links them: each standard cites its policy, each procedure the standard it implements.

```mermaid
flowchart TB
    P["Policy<br/>WHY / WHAT — mandatory, high level<br/>approved by executive management"] --> S["Standard<br/>WHAT exactly — mandatory, measurable<br/>approved by CISO / committee"]
    S --> PR["Procedure (SOP, runbook)<br/>HOW, step by step — mandatory<br/>approved by the process owner"]
    S -. "advice" .- G["Guideline<br/>recommended practice — advisory"]
    P --> PL["Plan (BCP, DRP)<br/>WHAT we do when X happens<br/>tested and approved"]
```

| Artefact | Mandatory? | Changes how often | Example in the labs |
|---|---|---|---|
| Policy | Yes | Reviewed yearly, changed rarely | POL-001 Information Security Policy (lab 01) |
| Standard | Yes | When technology changes | STD-003 Linux server baseline (lab 07) |
| Procedure | Yes | When the process changes | PRC-001 joiner/mover/leaver SOP |
| Guideline | No | Any time | GDL-001 secure remote working tips |
| Plan | Yes, when triggered | After each test or incident | PLN-001 business continuity plan |

#### Guidelines

Guidelines are **advisory**: they help people meet a policy or standard but allow judgement.

| Guideline source | What it is | How you use it |
|---|---|---|
| Benchmarks | Consensus configuration recommendations for a product (for example CIS Benchmarks, vendor security baselines) | Starting point for your own standard; you adopt, tailor and record deviations |
| Advisories | Notices from vendors, CERTs or government agencies about a vulnerability or campaign | Trigger for a risk review or emergency change |
| Implementation guides | Vendor or community instructions for deploying a product securely | Basis for a procedure or runbook |
| Reference architecture | A proven design pattern (for example a zero-trust or cloud landing zone reference) | Template for designs; deviations are documented |

Key point: a benchmark becomes mandatory only when **your standard** adopts it (lab 07 converts parts of a
benchmark into STD-003 and checks it as code).

#### Standards

Standards make a policy **measurable**: "servers must be hardened" becomes "SSH root login disabled, TLS 1.2+".

| Standard type | Typical content |
|---|---|
| Baselines | The minimum secure configuration per platform; drift from it is a finding unless an exception is approved |
| Passwords | Length, MFA requirement, blocklists of compromised passwords, rotation only on suspected compromise, storage with salted slow hashes |
| Physical security | Badge zones, visitor logging, CCTV retention, clean-desk checks, secure areas |
| Request for comments (RFC) | IETF documents that define protocols (for example TLS 1.3 in RFC 8446); an internal standard cites them to say *which* protocol versions are allowed |
| Encryption | Approved algorithms and key lengths, key management, data at rest and in transit, forbidden legacy protocols |

#### Procedures

| Type | Purpose | Example |
|---|---|---|
| Standard operating procedure (SOP) | Repeatable routine work done the same way every time | Monthly access review, user onboarding |
| Runbook | Step-by-step response to a specific event or alert, often partly automated | "Baseline drift detected on a Linux server" (lab 07 solution), "SSL certificate expiring" |

A **playbook** (domain 4) usually describes the overall response strategy for an incident type; a runbook is the
concrete command-level checklist.

#### Plans

| Plan | Question it answers | Driven by |
|---|---|---|
| Business continuity plan (BCP) | How does the business keep delivering critical services during a disruption (manual workarounds, alternate sites, people)? | BIA: maximum tolerable downtime (MTD), priorities |
| Disaster recovery plan (DRP) | How does IT restore systems and data after a disaster, in what order, to which recovery point? | BIA: recovery time objective (RTO), recovery point objective (RPO) |

Plans must be **tested** (tabletop, walkthrough, simulation, parallel, failover) and the results fed back. Lab 08
measures a DR drill against the BIA's RTO/RPO; lab 13 shows what happens when a failed test has no remediation.

#### Policies

| Policy | Core content |
|---|---|
| Information security | Management commitment, scope, roles, the framework all other documents hang from |
| Acceptable use (AUP) | What users may and may not do with company systems, monitoring notice, consequences |
| Bring your own device (BYOD) | Eligibility, MDM/MAM enrolment, separation of company data, remote wipe scope, privacy of personal data |
| Clean desk | Lock screens, no sensitive papers left out, locked storage, printer collection |
| Incident response | Definitions, reporting duty, IR team authority, escalation and notification |
| Data classification and retention | Classification levels and handling rules; how long each record type is kept and why |
| Access control | Least privilege, need to know, approval, reviews, privileged access |
| Data disposal | Sanitisation methods by media type (clear, purge, destroy), certificates of destruction |
| Vulnerability disclosure | How outsiders report vulnerabilities, safe-harbour terms, response times |
| Privacy | What personal data is processed, legal bases, data subject rights, roles |

Every policy needs an **owner, approver, version, effective date and next review date**. Lab 01's
`doc_register.py` lints exactly these fields and the hierarchy links.

### 5.2 Risk management

```mermaid
flowchart LR
    I["Identify<br/>assets, threats, owners"] --> A["Assess<br/>score, categorise"] --> AN["Analyse<br/>impact x likelihood<br/>qualitative / quantitative"] --> T["Treat<br/>mitigate, transfer,<br/>accept, avoid"] --> M["Monitor and report<br/>register, KRIs, reviews"]
    M --> I
```

#### Risk identification

- **Asset identification:** you cannot protect what you do not know. Start from the asset inventory (domain 4),
  data-flow inventory and business processes. Assets include data, systems, people, suppliers and reputation.
- **Stakeholder ownership:** every risk has a **risk owner** — a business manager accountable for the decision
  and the budget, not the security team. Security advises; the owner decides.

#### Risk assessment

- **Scoring:** a common approach is a 5 × 5 matrix, likelihood (1–5) × impact (1–5). The labs use the bands
  1–4 Low, 5–9 Medium, 10–15 High, 16–25 Critical. Scales must be defined in words so that two assessors give the
  same score.
- **Categorisation:** group risks by category (strategic, operational, financial, compliance, third-party,
  technology) so they can be compared with the appetite for that category and reported to the right committee.

| Likelihood \ Impact | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| 5 | 5 M | 10 H | 15 H | 20 C | 25 C |
| 4 | 4 L | 8 M | 12 H | 16 C | 20 C |
| 3 | 3 L | 6 M | 9 M | 12 H | 15 H |
| 2 | 2 L | 4 L | 6 M | 8 M | 10 H |
| 1 | 1 L | 2 L | 3 L | 4 L | 5 M |

#### Risk analysis

| Element | Meaning |
|---|---|
| Impact | Consequence if the risk occurs: financial, operational, legal, reputational, safety |
| Likelihood/probability | How likely within a period; qualitative (rare … almost certain) or a probability/frequency |
| Owner | The accountable person (see above) |
| Current mitigations | Controls already in place; the score *with* them is the current/residual score |
| Qualitative vs quantitative | Qualitative uses ordinal scales (fast, subjective); quantitative uses money and frequencies (comparable, needs data) |

Quantitative formulas:

| Term | Formula | Example (lab 02) |
|---|---|---|
| Asset value (AV) | — | Order database USD 500,000 |
| Exposure factor (EF) | fraction of AV lost per event | 0.4 |
| Single loss expectancy (SLE) | AV × EF | 200,000 |
| Annualised rate of occurrence (ARO) | events per year | 1 (once a year) |
| Annualised loss expectancy (ALE) | SLE × ARO | 200,000 |
| Control value | ALE before − ALE after − annual control cost | positive = worth it |

Single-point ALE hides the range of outcomes. Lab 14 uses a seeded **Monte Carlo** simulation (frequency per year
and a loss range) and compares options at the 90th percentile against the appetite.

#### Risk register

The register is the single list of risks with ID, description, category, owner, inherent score, controls, residual
score, treatment, action owner and due date, status and last review date.

- **Communication:** the register is the language between security and management. Summaries go to the risk
  committee and board (top risks, trends, risks above appetite); detail stays with owners.
- **Reviews:** periodic (for example quarterly) and event-driven (incident, new regulation, major change, vendor
  breach). A review checks scores, actions overdue, KRIs and whether accepted risks are still acceptable (lab 08).

**Key risk indicators (KRIs)** are measurable signals with thresholds (for example "critical patches older than 30
days > 5 %") that tell you a risk is growing before it materialises.

#### Risk treatment

| Treatment | What it means | Example |
|---|---|---|
| Mitigating | Reduce likelihood or impact with controls | MFA, backups, segmentation |
| Transferring | Shift part of the financial impact to someone else | Cyber insurance, contractual indemnity, outsourcing |
| Accepting | Consciously retain the risk within appetite, approved by the owner and documented with a review date | Low-value legacy kiosk, isolated |
| Avoiding | Stop the activity that creates the risk | Exit a vendor, do not launch a feature, stop storing a data type |

Transfer never moves **accountability** or reputational harm, and insurance comes with limits, sublimits and
conditions (lab 14). An **exception** is a time-limited acceptance of a deviation from a standard with
compensating controls (lab 07).

#### Business-level considerations

| Term | Meaning |
|---|---|
| Business impact analysis (BIA) | Identifies critical processes, their dependencies and the impact of their loss over time; sets MTD, RTO, RPO and recovery priorities |
| Risk appetite | The amount and type of risk the organisation is willing to pursue or retain, set by the board; often expressed per category (expansionary, neutral, conservative) |
| Risk tolerance | The acceptable deviation around the appetite (used for KRI thresholds) |
| Residual risk | Risk remaining after controls; compare it with the appetite |
| Inherent risk | Risk before controls |
| Stakeholder involvement | Business, legal, IT, HR, finance and suppliers contribute to identification and decisions |
| Management oversight | Committees and the board review top risks, approve appetite and acceptances, and fund treatment |
| Regulatory / legal | Laws and regulations can impose controls regardless of appetite, and define impact (fines, licences) |
| SLE, ARO, ALE | See the quantitative table above |

```mermaid
flowchart LR
    BIA["BIA<br/>process: dispatch<br/>MTD 24 h"] --> RTO["RTO 8 h<br/>(must be < MTD)"]
    BIA --> RPO["RPO 1 h<br/>(max data loss)"]
    RTO --> DRP["DRP restore order"]
    RPO --> BK["Backup / replication frequency"]
```

### 5.3 Third-party risk management

```mermaid
flowchart LR
    N["Need"] --> SEL["Select<br/>EOI → RFI → RFP / RFQ<br/>due diligence, COI"] --> CON["Contract<br/>MSA, SOW, SLA, NDA, DPA"] --> ON["Onboard<br/>registry, tiering, access"] --> MON["Monitor<br/>SLA, attestations,<br/>assessments, audits"] --> EXIT["Renew / exit"]
    MON --> SEL
```

#### Vendor selection

| Term | Purpose |
|---|---|
| Expression of interest (EOI) | Ask the market who is interested and capable; builds a long list |
| Request for information (RFI) | Gather information about capabilities, security posture and approach; shortens the list |
| Request for proposal (RFP) | Ask for a detailed solution and price against your requirements and evaluation criteria |
| Request for quote (RFQ) | Ask for price only, when the requirement is fully defined (commodity) |
| Due diligence | Verify claims before signing: financial health, security attestations, references, data location, subprocessors, breach history, sanctions screening |
| Conflict of interest | A personal or financial interest of an evaluator that could bias the decision; declare, record and recuse (lab 03 shows how a COI changes the winner) |

Due diligence uses **knock-out criteria** (for example "no SOC 2 Type II report or ISO/IEC 27001 certificate") before
weighted scoring, so a cheap but unsafe vendor cannot win on points.

#### Agreement types

| Agreement | What it is |
|---|---|
| Master services agreement (MSA) | The umbrella contract: legal terms, liability, confidentiality, security, audit, termination, governing law |
| Statement of work (SOW) | A specific project or service under the MSA: scope, deliverables, timeline, price, acceptance |
| Service-level agreement (SLA) | Measurable commitments (availability, response time) with remedies such as service credits |
| Service-level objective (SLO) | An internal or target value for a metric, often stricter than the SLA; the error budget is 100 % − SLO |
| Non-disclosure agreement (NDA) | Protects confidential information exchanged, often signed before an RFP |
| Memorandum of understanding (MOU) | Statement of intent and cooperation, usually not legally binding on specifics |
| Memorandum of agreement (MOA) | More formal than an MOU: defined responsibilities, often binding between organisations (for example partner agencies) |

A **data processing agreement (DPA)** is also needed when a vendor processes personal data for you (lab 13).

#### Vendor monitoring

| Mechanism | What it gives you |
|---|---|
| Right to audit | Contractual right to audit the vendor (or its auditor's report), often with notice periods and extra rights after an incident |
| Service-level monitoring | Your own measurement of the SLA rather than trusting the vendor's report (lab 09 finds 99.79 % vs a reported 99.93 %) |
| Vendor registry | Inventory of vendors with owner, tier (criticality), data shared, contract dates, attestation expiry |
| Vendor assessment | Questionnaires, evidence review and on-site visits, depth by tier |
| Compliance attestation | Independent reports and certificates: SOC 2 Type II (controls operated over a period), ISO/IEC 27001 certificate, PCI DSS AOC; check scope, period, exceptions and **complementary user entity controls** |
| Penetration testing | The vendor's own test results, or your test of the vendor's service under agreed rules of engagement |

#### Limitations/constraints

| Constraint | Effect on third-party decisions |
|---|---|
| Staffing limitations | Not enough people to assess every vendor deeply → tiering and shared assessments |
| Resource availability | Budget, time windows (for example payroll can only move at quarter end) |
| Environment | Technical environment and integration limits (legacy systems, cloud vs on-premises) |
| Legal and regulatory factors | Required clauses, data protection, sector rules |
| Geography/jurisdiction | Where data is stored and processed, which laws apply, cross-border transfer rules |
| Financial / ROI | Cost of controls and switching vs risk reduced |
| Vendor lock-in | Proprietary formats, short exit windows, high switching costs |
| Assurance mechanisms | What evidence you can actually get (report, audit, monitoring) and how much you trust it |

#### Rules of engagement

Rules of engagement (RoE) define **how a test or assessment may be performed**: authorisation and sponsor,
scope (in and out), timing window, named testers, permitted and forbidden techniques, data handling, communication
and emergency contacts, stop conditions, evidence retention and reporting. They apply to penetration tests of
your own systems, of a vendor's service (with the vendor's written consent) and to audits. Lab 15's
`purple_matrix.py` checks a test log against a machine-readable RoE and finds four violations.

### 5.4 Security compliance

#### Compliance training

| Training | Purpose |
|---|---|
| Data handling | How to classify, store, share and dispose of data according to its label |
| Anti-money laundering / counter-terrorism financing (AML/CTF) | Recognising and reporting suspicious transactions; mandatory in regulated sectors |
| Anti-bribery | Gifts and hospitality rules, facilitation payments, third-party intermediaries, registers |

Compliance training differs from awareness training: it is usually **mandated by law or regulation**, records are
evidence, and missing it is a finding (lab 13: 90 % AML completion against a 95 % requirement).

#### Compliance monitoring

| Mechanism | Meaning | Example |
|---|---|---|
| Acknowledgement | A person confirms they received and read a document | Employee signs the AUP at onboarding and after each major revision |
| Attestation | A person formally declares that something is true, typically periodically and with accountability | Manager attests each quarter that the privileged access review was completed |

Monitoring also uses automated compliance checks (lab 07), dashboards and internal audit.

#### Consequences of non-compliance

| Consequence | Example |
|---|---|
| Reputational damage | Published enforcement notice, loss of customer trust |
| Financial | Fines, compensation, remediation cost, higher insurance premiums |
| Legal | Lawsuits, criminal liability for individuals, evidence spoliation findings |
| Contractual | Breach of customer contracts, termination, service credits |
| Sanctions | Regulator-imposed restrictions, monitoring orders, trade sanctions screening failures |
| Loss of license | Withdrawal of an operating licence or authorisation (for example a customs broker licence) |

#### Privacy

| Term | Meaning |
|---|---|
| Right to be forgotten | The data subject can request erasure when there is no longer a valid reason to keep the data; limited by legal obligations and legal holds |
| Opt-in / opt-out | Opt-in requires active consent before processing (for example marketing); opt-out allows processing until the person objects |
| Data correction | Right to have inaccurate data rectified |
| Processing restrictions | Data is kept but its use is limited (for example during a dispute about accuracy) |
| Processing prevention | The person objects and processing for that purpose must stop (for example direct marketing) |
| Controller vs processor | The controller decides why and how personal data is processed and is accountable; the processor processes on the controller's documented instructions |
| Ownership | The data owner (a business role) is accountable for classification and access decisions; the data subject retains rights over their personal data |

Deadlines and exact rights depend on the jurisdiction; the labs use GDPR-like rules as an example and say so.

#### Legal compliance

| Term | Meaning |
|---|---|
| Legal hold | Instruction to preserve all relevant records (including e-mail and backups) for litigation or investigation; overrides the retention schedule and deletion requests |
| Legal orders | Subpoenas, court orders, warrants or regulator demands that require disclosure or preservation; route through Legal |
| Data retention requirements | Minimum (must keep) and maximum (must not keep longer) periods per record type, from law, contracts and business need |

Lab 10 shows a purge job that ignores holds; lab 13 shows the same fault becoming the most serious examination
finding.

### 5.5 Audits and assessments

#### Data gathering

| Method | Use |
|---|---|
| Sampling | Test a subset of a population when full testing is impractical: random, systematic (every n-th), stratified; record the seed or method so the sample can be reproduced (lab 05). Full-population analytics replace sampling when data is available (lab 11) |
| Questionnaires/surveys | Efficient for many respondents or vendors; answers are claims that need evidence |
| Interviews | Understand how a process really works; confirm with evidence |
| Assertion | Management's claim that a control is designed and operating; the auditor tests the assertion |
| Reference sources | Frameworks that structure threat-informed testing: **MITRE ATT&CK** (tactics and techniques of real adversaries), **Cyber Kill Chain** (seven phases from reconnaissance to actions on objectives), **Diamond Model** (adversary, capability, infrastructure, victim) |

```mermaid
flowchart LR
    ADV["Adversary"] --- CAP["Capability"]
    ADV --- INF["Infrastructure"]
    CAP --- VIC["Victim"]
    INF --- VIC
```

#### Scoping

- **Audit charter:** the document approved by the audit committee or board that gives internal audit its
  authority, independence, access to records and reporting line.
- **Frequency:** how often each area is audited, based on risk (high-risk areas yearly or continuously, others on a
  multi-year cycle), regulation and changes.
- Scope statements also list systems, locations, period under review, criteria and exclusions.

#### Engagement types

| Type | Who and why |
|---|---|
| Gap analysis | Compare the current state with a target framework or regulation to find missing controls (lab 05 maps to NIST CSF 2.0 functions and ISO/IEC 27001:2022 themes) |
| Internal — compliance | Compliance function checks adherence to laws and policies |
| Internal — audit committee | Board committee that oversees internal and external audit and receives findings |
| Internal — self-assessments | Control owners assess their own controls (cheap, less independent) |
| External — examinations | Formal reviews by a regulator or examiner with legal powers |
| External — assessments | Independent evaluation against a standard or for a customer |
| External — regulatory | Required by a regulator (lab 13 prepares for one) |
| External — independent third-party audits | Auditors with no stake in the outcome (for example SOC 2, ISO/IEC 27001 certification) |
| Benchmarking | Compare results with previous years or peers (lab 11 compares exception counts with the previous audit) |

#### Penetration testing

| Term | Meaning |
|---|---|
| Known environment | Testers receive full information (architecture, credentials, source); efficient and deep (formerly "white box") |
| Unknown environment | Testers receive no inside information, like an outside attacker (formerly "black box") |
| Partially known environment | Some information, for example network ranges and a standard user account (formerly "grey box") |
| Physical | Testing physical controls: tailgating, badges, locks, clean desk, USB drops (lab 15 plan) |
| Offensive | Red team: emulates attackers to find and exploit weaknesses |
| Defensive | Blue team: detects and responds |
| Integrated | Purple team: red and blue work together to improve detection continuously (lab 15) |
| Reconnaissance — passive | Gathering information without touching the target (public DNS, certificate transparency, job adverts, OSINT) |
| Reconnaissance — active | Interacting with the target (scans, banner grabbing); visible in its logs and must be authorised |

#### Frameworks and standards

| Category | Examples |
|---|---|
| Industry-based standards | PCI DSS (payment cards), sector rules such as AML obligations for financial and customs brokers, healthcare rules |
| International standards | ISO/IEC 27001 (ISMS) and 27002 (controls), ISO 22301 (business continuity), ISO 31000 (risk) |
| Region-specific standards | Laws and frameworks bound to a jurisdiction: data protection laws (for example the EU GDPR), national cybersecurity frameworks such as NIST CSF in the USA |

#### Functional and behavioural testing

| Testing | What it checks | Example |
|---|---|---|
| Functional testing | Does the control work as designed? Configuration and technical operation | Baseline check of SSH settings (lab 07), IAM leaver test (lab 11), detection rule fires (lab 15) |
| Behavioural testing | Do people (and processes) behave as required? | Phishing simulation (lab 12), tailgating test, analyst triage behaviour in a purple-team exercise |

### 5.6 Security awareness

#### Types of training

| Type | When |
|---|---|
| Initial/onboarding | Before or immediately after access is granted; includes AUP acknowledgement |
| Ongoing | Regular refreshers and micro-learning throughout the year |
| Targeted | For high-risk roles or exposures (finance approvers and BEC, developers and secure coding, executives) |
| Corrective | After a failed simulation, policy violation or incident; short, specific, without blame |

#### Delivery mechanisms

| Mechanism | Strength | Limitation |
|---|---|---|
| Learning management system (LMS) | Assigns, tracks and reports completions at scale | Completion ≠ learning; packages can be misconfigured (lab 16) |
| Self-service portals | On-demand resources, report button guidance, policy library | Depends on people looking |
| One-to-one | Coaching for repeat clickers or high-risk individuals | Expensive |
| One-to-many | Briefings, town halls, team sessions, webinars | Less personal; good for culture and new threats |

#### Reporting and monitoring of effectiveness

- **Metrics:** completion and quiz scores (activity), simulation click/submit/report rates and time to first report
  (behaviour), real phishing reported first by a user and incidents caused by human error (outcome). Use the right
  denominator (delivered, not sent).
- **Managerial reports:** department aggregates and trends for managers, without naming individuals in broad
  reports.
- **Personnel behaviour risk scoring:** a score per person or group combining simulation results, training status,
  privilege level and incidents, used to target training — handled under privacy rules and agreed with HR.

#### Common training topics

| Topic | Key messages |
|---|---|
| Social engineering | Phishing, vishing, smishing, pretexting, impersonation, tailgating; verify through a separate channel |
| Emerging security topics | New lures such as QR-code phishing, deepfake voice/video, AI-generated messages |
| Password and credential management | Password managers, passphrases, MFA, never reuse, never share, report suspected exposure |
| Remote work / teleworking / hybrid | Home network, VPN, screen privacy, public Wi-Fi, device theft |
| BYOD | Enrolment, separation of work data, reporting loss |
| Business email compromise (BEC) | Payment and bank-detail changes verified by call-back on a known number and dual approval |
| Removable media and cables | Do not plug in unknown USB devices or charging cables; use approved encrypted media |
| Situational awareness | Shoulder surfing, visitors without badges, unusual requests |
| Operational security | Do not reveal internal details on social media or in public; need to know |
| Anomalous behaviour recognition | Recognise risky, unexpected or unintentional behaviour and report it |

## Configuration Reference

### Policy front matter (lab 01 `doc_register.py`)

```yaml
---
id: POL-010
type: policy            # policy | standard | procedure | runbook | guideline | plan
title: Bring Your Own Device Policy
owner: CISO
approver: Executive Committee
version: 1.0
status: approved        # draft | approved | retired
effective: 2026-12-29
next_review: 2027-12-29
classification: internal
covers: byod
# parent: POL-003       # required for every non-policy document: the id(s) it implements
---
```

### Risk register row and appetite (labs 02, 08)

```csv
risk_id,asset_id,threat,vulnerability,category,owner,likelihood,impact,current_mitigations,treatment,residual_likelihood,residual_impact,accepted_by,next_review,status
R01,A05,SQL injection leads to customer data breach,Legacy search form without parameterised queries,technical,Head of Digital,4,5,WAF in detection-only mode,mitigate,2,4,,2027-03-31,open
```

```csv
category,max_residual_score,statement
technical,9,Technology risk tolerated up to Medium after controls
```

### Quantitative analysis

```text
SLE = AV x EF            ALE = SLE x ARO
Control net value = ALE_before - ALE_after - annual_control_cost
Monte Carlo (lab 14): annual cost = sum of per-event losses (Poisson frequency, triangular loss) - insurance + annual cost
Decision rule: choose options whose P90 annual cost <= appetite, then the lowest mean
```

### Machine-readable rules of engagement (lab 15)

```json
{
  "window_start": "2027-02-10T09:00:00Z",
  "window_end": "2027-02-10T17:00:00Z",
  "allowed_targets": ["WEB01", "LNX01", "DC01"],
  "operators": ["red.analyst", "purple.lead"],
  "forbidden_techniques": ["T1486", "T1490", "T1498"],
  "stop_condition": "any impact on a host not listed, or any request from the SOC lead"
}
```

### Retention rule honouring legal holds (lab 10)

```json
{
  "delivery_photos": {"days": 90, "date_column": "taken"},
  "orders": {"days": 2557, "date_column": "placed"},
  "invoices": {"days": 2557, "date_column": "issued"}
}
```

Holds are honoured by default; the faulty file in the lab adds `"honour_legal_hold": false` to `invoices`, which
lets the purge delete held records. 2557 days is about seven years.

### Evidence manifest (lab 13)

```bash
python3 scripts/exam_readiness.py data/evidence --write-manifest   # seal
sha256sum data/evidence/*.csv                                      # independent cross-check
```

## Verification Commands

| Purpose | Command (from the lab directory) |
|---|---|
| Lint the policy library | `python3 scripts/doc_register.py data/library --today 2026-12-29 --tree` |
| Validate the risk register and compute ALE | `python3 scripts/risk_tool.py register data/risk-register.csv --assets data/assets.csv --appetite data/risk-appetite.csv` and `python3 scripts/risk_tool.py ale data/quant.csv` |
| Score vendors with knock-outs and COI | `python3 scripts/vendor_eval.py data` |
| Compliance gaps | `python3 scripts/compliance_tracker.py data` |
| Reproducible audit sample | `python3 scripts/audit_tool.py sample data/changes-2026.csv --method random --frequency weekly` |
| Baseline as code | `python3 scripts/baseline_check.py data/baseline-std003.json --root data/sample-host` |
| Quarterly risk review | `python3 scripts/risk_review.py data` |
| Independent SLA measurement | `python3 scripts/tprm_tool.py sla --month 2026-11 --ours data/outages-ours-2026-11.csv --vendor data/vendor-report-2026-11.csv` |
| Privacy request handling | `python3 scripts/privacy_ops.py --as-of 2026-12-29 erase C030` |
| IAM full-population audit | `python3 scripts/iam_audit.py data --as-of 2026-12-29 --previous data/previous-year.csv` |
| Phishing campaign analysis | `python3 scripts/campaign_analysis.py data/events-2026-11.csv --staff data/staff.csv --previous data/events-2026-09.csv` |
| Examination readiness | `python3 scripts/exam_readiness.py data/evidence --exam-date 2027-01-25` |
| Monte Carlo treatment comparison | `python3 scripts/risk_montecarlo.py data/treatment-options.json --seed 42` |
| Purple-team coverage and RoE | `python3 scripts/purple_matrix.py --plan data/test-log.csv --detections data/detections.csv --roe data/roe.json` |
| Awareness metrics recomputed | `python3 scripts/awareness_review.py data` |

Exact options per script are in each lab and in `--help`.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Policy library "approved" but auditors find it stale | No review calendar; review dates not tracked | Front matter with `next_review`; monthly lint in CI |
| Two assessors give the same risk different scores | Scales not defined in words | Define each likelihood and impact level with examples |
| Every risk is "High" | No appetite per category; inherent and residual mixed | Separate inherent and residual; compare residual with appetite |
| ALE looks precise but decisions keep failing | Single-point estimates, ignored ranges | Use ranges/Monte Carlo and a percentile-based appetite |
| Risk "transferred" yet the loss lands on you | Insurance limits, sublimits, conditions not read | Model the real cover; combine with mitigation |
| Cheapest vendor wins and fails due diligence later | Scoring before knock-outs | Apply knock-out criteria first |
| Vendor SLA report always green | Trusting the vendor's measurement | Measure independently; define exclusions in the contract |
| Deletion request "completed" but data must be restored for litigation | Purge ignored legal holds | Hold check in every deletion and retention job |
| Training completion 100 % but behaviour unchanged | Auto-completion, activity metrics | Completion on quiz pass; behaviour and outcome metrics |
| Audit sample cannot be reproduced | No seed or method recorded | Record method, seed and population hash |
| Pen-test finding on a host outside scope | RoE not checked before tests | Pre-test RoE check, named operators, stop authority |

## Knowledge Check

**Q1.** A team wants to "make the CIS Benchmark mandatory". What artefact do they actually need, and where does
the benchmark fit?

<details><summary>Answer</summary>

They need a **standard** (for example a server baseline standard) approved under the information security policy
that adopts selected benchmark recommendations, records deviations and is checked for compliance. The benchmark
itself is a **guideline** until a standard adopts it.

</details>

**Q2.** An order database is worth USD 500,000. A ransomware event would destroy 40 % of its value and is
expected once every two years. What are the SLE and ALE? Is a control costing USD 60,000 a year that halves the
ARO worth it?

<details><summary>Answer</summary>

SLE = 500,000 × 0.4 = **200,000**; ARO = 0.5; ALE = **100,000**. With the control, ARO = 0.25 → ALE 50,000.
Net value = 100,000 − 50,000 − 60,000 = **−10,000**: on these numbers alone it is not worth it, unless it also
reduces other risks or the impact estimate is too low.

</details>

**Q3.** The register shows a vendor risk as "transferred to insurance — closed". What is wrong?

<details><summary>Answer</summary>

Transfer moves only part of the **financial** impact, within limits, sublimits and conditions; accountability,
reputational and legal impact remain. The risk stays open with an owner, residual score and review date, and is
usually combined with mitigation.

</details>

**Q4.** You are choosing a payroll provider. Put EOI, RFI, RFP and due diligence in order and say where a
conflict of interest is handled.

<details><summary>Answer</summary>

EOI (who is interested) → RFI (capabilities, security posture) → RFP (detailed proposal and price against
criteria) → due diligence on the preferred bidder(s) before contract. Conflicts of interest are **declared before
evaluation** and the evaluator **recuses** from scoring that vendor; the declaration is recorded.

</details>

**Q5.** Which agreement sets a 99.9 % availability commitment with service credits, and which one defines the
specific deliverables of a six-month migration project under an existing umbrella contract?

<details><summary>Answer</summary>

The **SLA** sets the measurable commitment and remedies. The **SOW** defines the project's scope and deliverables
under the **MSA**.

</details>

**Q6.** A customer asks you to delete all their personal data, but the Legal team placed a legal hold on records
about a dispute involving that customer. What do you do?

<details><summary>Answer</summary>

Erase what is not covered by the hold or other legal obligations, **preserve** held records (restrict their
processing), and tell the person which data was kept and why. The legal hold overrides both the retention
schedule and the erasure request.

</details>

**Q7.** What is the difference between an acknowledgement and an attestation? Give one example of each.

<details><summary>Answer</summary>

An **acknowledgement** confirms receipt and understanding of a document (an employee acknowledges the AUP). An
**attestation** is a formal declaration that something is true, usually periodic and with accountability (a manager
attests that the quarterly privileged access review was completed).

</details>

**Q8.** A tester receives the network ranges and one standard domain account, but no diagrams or source code.
What kind of test is this, and is a version scan of a web server passive or active reconnaissance?

<details><summary>Answer</summary>

A **partially known environment** test. A version scan sends packets to the target, so it is **active**
reconnaissance and must be within the rules of engagement.

</details>

**Q9.** In a purple-team exercise an alert fires on the domain controller that matches no test in the operator's
log. How should the team treat it?

<details><summary>Answer</summary>

As **possible real activity**: analyse it (for example with the Diamond Model — adversary, capability,
infrastructure, victim) and escalate to incident response. Never assume "it was the red team" without evidence.

</details>

**Q10.** The awareness dashboard reports a click rate of 16 % using "e-mails sent" as the denominator, but the mail
gateway quarantined a quarter of the simulation. What is the honest metric, and which metric should headline the
board report?

<details><summary>Answer</summary>

Clicks ÷ **delivered** messages (here about 22 %). The headline should be an **outcome** metric such as the share
of real phishing first reported by a user and the time to first report, with simulation and completion metrics as
supporting data.

</details>

**Q11.** Which training type and delivery mechanism fit a finance approver who submitted data in two consecutive
simulations?

<details><summary>Answer</summary>

**Corrective** training (and **targeted** BEC content for the role), delivered **one-to-one** because the behaviour
is repeated; first-time clickers usually get a short LMS module instead.

</details>

## Labs

Lab environment and addressing: see [Module lab environment](#module-lab-environment) and the
[certification overview](../README.md). Scripts need Python 3.10+; where a script was actually run while writing
the lab, the lab says so and quotes the real output. All data is synthetic.

| Lab | Level | Objectives | Purpose |
|---|---|---|---|
| [01 Build and Lint a Governance Document Library](labs/secplus-lab-05-01-governance-document-library/README.md) | 1 Fundamentals | 5.1.a–e | Build a policy/standard/procedure/guideline/plan library with front matter, lint it, fix faults and fill required-policy gaps |
| [02 Risk Register, Qualitative and Quantitative Analysis and a First BIA](labs/secplus-lab-05-02-risk-register-and-analysis/README.md) | 1 Fundamentals | 5.2.a–f, 5.1.d | Identify assets and owners, score on a 5 × 5 matrix, compute SLE/ALE, compare with appetite, build a BIA |
| [03 Vendor Selection and Agreements](labs/secplus-lab-05-03-vendor-selection-and-agreements/README.md) | 1 Fundamentals | 5.3.a–e | RFI/RFP scoring with knock-outs and conflict-of-interest recusal, TCO/ROI, clause mapping, registry entry, RoE |
| [04 Compliance Training and Privacy](labs/secplus-lab-05-04-compliance-training-and-privacy/README.md) | 1 Fundamentals | 5.4.a–e | Track compliance training, acknowledgements and attestations; answer privacy scenarios; retention and legal holds |
| [05 Audit Planning and Assessment Scoping](labs/secplus-lab-05-05-audit-planning-and-assessment-scoping/README.md) | 1 Fundamentals | 5.5.a–g, 5.3.e | Audit charter, seeded sampling, gap analysis, scoped active recon on a lab target, functional and behavioural test plans |
| [06 Security Awareness Programme Design](labs/secplus-lab-05-06-security-awareness-program-design/README.md) | 1 Fundamentals | 5.6.a–d | Design training types and delivery, compute metrics and behaviour risk scores, write the programme plan |
| [07 Standards to Baselines — Compliance as Code](labs/secplus-lab-05-07-standards-to-baselines-compliance-as-code/README.md) | 2 Intermediate | 5.1.a–c, 5.1.e, 5.5.a, 5.5.f | Turn a standard into machine checks, find drift, remediate with Ansible, manage exceptions, write a runbook |
| [08 Risk Operations and Continuity Drill](labs/secplus-lab-05-08-risk-operations-and-continuity-drill/README.md) | 2 Intermediate | 5.2.a–f, 5.1.d | Quarterly register review with KRIs and events, management memo, DR drill measured against RTO/RPO |
| [09 Third-Party Monitoring and SLA](labs/secplus-lab-05-09-third-party-monitoring-and-sla/README.md) | 2 Intermediate | 5.3.a–e | Measure a vendor SLA independently, compute credits, audit the vendor registry, score a questionnaire |
| [10 Privacy Requests and Legal Hold](labs/secplus-lab-05-10-privacy-requests-and-legal-hold/README.md) | 2 Intermediate | 5.4.a–e | Handle access, correction, erasure, restriction and objection on a live database; retention purge vs legal hold |
| [11 Internal Audit of IAM Controls](labs/secplus-lab-05-11-internal-audit-iam-controls/README.md) | 2 Intermediate | 5.5.a–f | Read-only evidence export, full-population tests of leavers and privileged access, benchmarking, ATT&CK mapping |
| [12 Phishing Simulation and Targeted Training](labs/secplus-lab-05-12-phishing-simulation-and-targeted-training/README.md) | 2 Intermediate | 5.6.a–d, 5.5.g | Ethical GoPhish + MailHog simulation in an isolated lab, campaign analysis, corrective and targeted assignments |
| [13 Regulatory Examination Readiness](labs/secplus-lab-05-13-regulatory-examination-readiness/README.md) | 3 Advanced | 5.1.a–e, 5.4.a–e, 5.5.c, 5.5.e | Check a sealed evidence pack against a regulator's request list; 12 faults including evidence tampering |
| [14 Vendor Breach Risk Reassessment](labs/secplus-lab-05-14-vendor-breach-risk-reassessment/README.md) | 3 Advanced | 5.2.a–f, 5.3.a–e | Timeline vs contract, CUECs, insurance sublimits, Monte Carlo treatment comparison, for-cause audit RoE, re-tender |
| [15 Integrated Purple-Team Assessment](labs/secplus-lab-05-15-integrated-purple-team-assessment/README.md) | 3 Advanced | 5.5.a–g, 5.3.e | RoE enforcement, benign ATT&CK simulations, detection coverage and latency, physical test plan, Diamond Model |
| [16 Awareness Effectiveness Review](labs/secplus-lab-05-16-awareness-effectiveness-review/README.md) | 3 Advanced | 5.6.a–d | Recompute misleading awareness metrics, find a misrouted report button, run and score a BEC tabletop |

### References

- CompTIA Security+ V8 certification page: <https://www.comptia.org/en-us/certifications/security/v8/>
- NIST Cybersecurity Framework 2.0: <https://www.nist.gov/cyberframework>
- NIST SP 800-30 Rev. 1 — Guide for Conducting Risk Assessments: <https://csrc.nist.gov/pubs/sp/800/30/r1/final>
- NIST SP 800-34 Rev. 1 — Contingency Planning Guide for Federal Information Systems: <https://csrc.nist.gov/pubs/sp/800/34/r1/upd1/final>
- NIST SP 800-161 Rev. 1 — Cybersecurity Supply Chain Risk Management Practices: <https://csrc.nist.gov/pubs/sp/800/161/r1/final>
- NIST SP 800-50 Rev. 1 — Building a Cybersecurity and Privacy Learning Program: <https://csrc.nist.gov/pubs/sp/800/50/r1/final>
- ISO/IEC 27001 overview: <https://www.iso.org/standard/27001>
- MITRE ATT&CK: <https://attack.mitre.org/>
- Lockheed Martin Cyber Kill Chain: <https://www.lockheedmartin.com/en-us/capabilities/cyber/cyber-kill-chain.html>
- The Diamond Model of Intrusion Analysis (Caltagirone, Pendergast, Betz, 2013): <https://www.activeresponse.org/the-diamond-model/>
- GoPhish documentation: <https://docs.getgophish.com/>
- CIS Benchmarks: <https://www.cisecurity.org/cis-benchmarks>

## ملخص بالعربية

تغطي هذه الوحدة المجال الخامس من امتحان CompTIA Security+ ‏(SY0-801) وهو **إدارة برنامج الأمن والإشراف عليه**،
ووزنه في السجل 14٪. نبدأ بـ**وثائق الحوكمة**: السياسات (أمن المعلومات، الاستخدام المقبول، الأجهزة الشخصية BYOD،
المكتب النظيف، الاستجابة للحوادث، تصنيف البيانات والاحتفاظ بها، التحكم في الوصول، إتلاف البيانات، الإفصاح عن
الثغرات، الخصوصية)، والمعايير الإلزامية القابلة للقياس (خطوط الأساس، كلمات المرور، الأمن المادي، وثائق RFC،
التشفير)، والإجراءات (SOP وRunbook)، والإرشادات الاستشارية (المعايير المرجعية، التنبيهات، أدلة التنفيذ، المعماريات
المرجعية)، والخطط (استمرارية الأعمال والتعافي من الكوارث). ثم **إدارة المخاطر**: تحديد الأصول ومالكي المخاطر،
والتقييم بمصفوفة الاحتمال والأثر والتصنيف، والتحليل النوعي والكمي (SLE وARO وALE)، وسجل المخاطر ومراجعاته
والتواصل مع الإدارة، وخيارات المعالجة (التخفيف، النقل، القبول، التجنب)، وتحليل أثر الأعمال BIA وقيم MTD وRTO وRPO،
وشهية المخاطر والمخاطر المتبقية والإشراف الإداري. وفي **مخاطر الأطراف الثالثة** نشرح اختيار المورّد (EOI وRFI وRFP
وRFQ والعناية الواجبة وتضارب المصالح)، وأنواع الاتفاقيات (MSA وSOW وSLA وSLO وNDA وMOU وMOA)، والمراقبة (حق
التدقيق، قياس مستوى الخدمة بأنفسنا، سجل الموردين، التقييمات، شهادات الامتثال مثل SOC 2 وISO/IEC 27001، اختبار
الاختراق)، والقيود (الكوادر، الموارد، القانون، الموقع الجغرافي، العائد على الاستثمار، الارتباط بالمورّد)، و**قواعد
الاشتباك** لأي اختبار. وفي **الامتثال** نغطي تدريب الامتثال (التعامل مع البيانات، مكافحة غسل الأموال وتمويل
الإرهاب، مكافحة الرشوة)، والإقرارات والتصديقات، وعواقب عدم الامتثال (السمعة، الغرامات، القضايا، العقود، العقوبات،
فقدان الترخيص)، وحقوق الخصوصية (الحق في النسيان، الموافقة المسبقة أو الانسحاب، التصحيح، تقييد المعالجة ومنعها،
المتحكم مقابل المعالج، الملكية)، والتجميد القانوني والأوامر القانونية ومتطلبات الاحتفاظ. وفي **التدقيق والتقييم**
نشرح جمع الأدلة (العينات، الاستبيانات، المقابلات، تأكيدات الإدارة، MITRE ATT&CK وسلسلة القتل السيبراني ونموذج
الماس)، وميثاق التدقيق وتكراره، وأنواع المهام الداخلية والخارجية وتحليل الفجوات والمقارنة المرجعية، وأنواع اختبار
الاختراق (بيئة معروفة أو مجهولة أو معروفة جزئياً، مادي، هجومي ودفاعي ومتكامل، استطلاع سلبي ونشط)، والأطر
الصناعية والدولية والإقليمية، والاختبار الوظيفي والسلوكي. وأخيراً **التوعية الأمنية**: أنواع التدريب (التهيئة،
المستمر، الموجّه، التصحيحي)، ووسائل التقديم (نظام إدارة التعلم، البوابات الذاتية، فردي، جماعي)، وقياس الفعالية
بالمقاييس والتقارير الإدارية وتقييم مخاطر السلوك، والموضوعات الشائعة مثل الهندسة الاجتماعية واحتيال البريد
الإلكتروني للأعمال BEC والوسائط القابلة للإزالة والعمل عن بعد. جميع المعامل الستة عشر تستخدم بيانات اصطناعية
وأنظمة معملية مملوكة للمتعلم فقط، مع سكربتات Python تحوّل مراجعة الوثائق إلى فحوص قابلة للقياس.
