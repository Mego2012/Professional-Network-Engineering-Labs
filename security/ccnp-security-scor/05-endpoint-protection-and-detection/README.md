# Module 05 — Endpoint Protection and Detection

**Scope:** Exam — Cisco 350-701 SCOR v2.0, domain 5.0 Endpoint Protection and Detection (15 % of the exam).

Part of the [CCNP Security SCOR track](../README.md). Networks are only as safe as the devices plugged into them, and
e-mail is still the most common way attackers reach those devices. This module covers the endpoint and mailbox side
of Cisco's architecture: **EPP vs EDR**, **asset inventory and MDM**, **posture assessment**, **Cisco Secure Client**
and **Secure Malware Analytics**, **Cisco Secure Endpoint** configuration and event interpretation, and **Cisco Secure
Email Threat Defense** for Microsoft 365. Every Cisco step is paired with a free build (Wazuh, ClamAV, auditd,
osquery, OpenSCAP, Postfix + rspamd, Python clients tested against local mocks) so all labs run without licences.

> Cisco console labels, event names and API paths in this module were written from Cisco's public documentation and
> can change between releases; they are marked "check the user guide for your release" where that matters. Nothing
> here is an official exam fact beyond the objective wording in the registry.

Related: host-based analysis in [CyberOps 03 — Host-Based Analysis](../../ccna-cybersecurity/03-host-based-analysis/README.md);
endpoint hardening in [Security+ 04 — Security Operations](../../comptia-security-plus/04-security-operations/README.md);
network enforcement of posture in [Module 06](../06-network-access-visibility-enforcement/README.md); SSE and ZTNA posture
in [Module 04](../04-secure-service-edge/README.md).

## Learning Objectives

After this module you can:

- **Describe** EPP and EDR: prevention engines vs detection, telemetry, retrospection, hunting, response; and where
  XDR extends them (5.1).
- **Describe** asset inventory and MDM: enrolment, ownership models, compliance policies, and how ISE consumes MDM
  attributes (5.2).
- **Describe** posture assessment: conditions, requirements, remediation, posture status, CoA, reassessment, and agent
  vs agentless options (5.3).
- **Describe** Cisco Secure Client modules and Cisco Secure Malware Analytics (sandbox, threat score, behavioural
  indicators) and how they fit with Secure Endpoint (5.4).
- **Configure** Cisco Secure Endpoint: groups, policies and modes, engines, exclusions, outbreak control lists,
  isolation, connector deployment, API (5.5).
- **Interpret** Secure Endpoint events: detection, quarantine, execution, retrospective detection, quarantine failure,
  trajectory, prevalence (5.6).
- **Configure** Cisco Secure Email Threat Defense: Microsoft 365 integration, journaling, visibility vs remediation,
  verdicts and techniques, automated and manual remediation (5.7).

## Exam Mapping

| Exam topic | Where in this module | Labs |
|---|---|---|
| 5.1 Describe EPP and EDR solutions | [5.1](#51-epp-and-edr) | 05-01, 05-07, 05-09 |
| 5.2 Describe endpoint device management and asset inventory systems such as MDM | [5.2](#52-asset-inventory-and-mdm) | 05-02, 05-06, 05-10 |
| 5.3 Describe endpoint posture assessment solutions | [5.3](#53-posture-assessment) | 05-02, 05-06, 05-10 |
| 5.4 Describe endpoint protection and detection with Cisco Secure Client and Cisco Secure Malware Analytics | [5.4](#54-cisco-secure-client-and-secure-malware-analytics) | 05-01, 05-07, 05-09 |
| 5.5 Configure endpoint antimalware protection using Cisco Secure Endpoint | [5.5](#55-configuring-cisco-secure-endpoint) | 05-03, 05-05, 05-09 |
| 5.6 Interpret Cisco Secure Endpoint malware detection events | [5.6](#56-interpreting-secure-endpoint-events) | 05-03, 05-05, 05-09, 05-11 |
| 5.7 Configure email security features with Cisco Security Email Threat Defense | [5.7](#57-cisco-secure-email-threat-defense) | 05-04, 05-08, 05-11 |

## Key Concepts

### 5.1 EPP and EDR

An **Endpoint Protection Platform (EPP)** tries to **prevent** compromise: signature and hash reputation, machine
learning on file features, behavioural blocking, exploit prevention, device control, host firewall. An **Endpoint
Detection and Response (EDR)** product assumes prevention will sometimes fail: it **records** what happens on the
endpoint (process, file, network, registry, script, user events), sends it to an analytics back end, **detects** on
behaviour and new intelligence, and lets the analyst **investigate and respond** (isolate, kill, quarantine, collect).

| Aspect | EPP | EDR |
|---|---|---|
| Goal | stop known and likely-bad before execution | see, detect and respond to what got through |
| Data | file attributes, signatures, reputation | continuous telemetry: process tree, network, file, script |
| Time | point in time (at file creation / execution) | continuous + **retrospective** |
| Outputs | block / quarantine / allow | alerts, trajectory, hunting queries, response actions |
| Typical failure | unknown/zero-day file, living off the land | noise, untriaged alerts, missing telemetry |

Modern products (including Cisco Secure Endpoint) combine both in one connector. **XDR** extends the detection and
response loop across endpoint, network, e-mail, cloud and identity telemetry (module 06, 6.6).

```mermaid
flowchart LR
    A["file arrives"] --> B{"EPP engines<br/>reputation / ML / signatures"}
    B -- malicious --> Q["quarantine / block"]
    B -- unknown / clean --> X["executes"]
    X --> T["EDR telemetry<br/>process, network, file"]
    T --> D{"behaviour detection<br/>+ cloud re-score"}
    D -- later convicted --> R["retrospective alert<br/>+ quarantine where still present"]
    D --> H["hunting, trajectory,<br/>isolation, response"]
```

**Retrospective security** is the key EDR idea for SCOR: the cloud keeps the history of every file it has seen; when
a disposition changes from Unknown to Malicious, every endpoint that saw the file is identified (prevalence) and, if
the policy allows, the file is quarantined where it still exists. Lab 05-09 is built around it.

### 5.2 Asset inventory and MDM

You cannot protect what you do not know. **Asset inventory** answers: which devices exist, who owns them, what runs
on them, are they protected. Sources include MDM/UEM, EDR, network access control (ISE), vulnerability scanners, DHCP/
DNS and CMDBs — no single one is complete (lab 05-10).

**Mobile Device Management (MDM)** / Unified Endpoint Management enrols devices and enforces configuration:

| Capability | Examples |
|---|---|
| Enrolment / ownership | corporate-owned (fully managed), BYOD (work profile / user enrolment), kiosk |
| Configuration profiles | Wi-Fi/VPN/certificates, passcode, encryption, OS update rules, restrictions |
| App management | required/blocked apps, managed app config, app protection policies |
| Compliance policies | jailbreak/root, encryption, OS version, passcode, required apps (EDR) |
| Actions | lock, wipe / selective wipe, retire, locate |
| Inventory | serial, model, OS, MAC (Wi-Fi), apps, last check-in |

**ISE + MDM:** ISE queries the MDM over its API during authorization and uses attributes such as registration and
compliance status (`MDM:DeviceRegisterStatus`, `MDM:DeviceCompliantStatus` style dictionary attributes) in
authorization rules: unregistered → redirect to MDM onboarding; registered but non-compliant → remediation; compliant →
access. This is **agentless posture** for mobile devices. Cisco's Meraki Systems Manager and third-party MDMs integrate
this way; check the ISE MDM integration guide for supported vendors and attribute names.

### 5.3 Posture assessment

**Posture** = checking that an endpoint meets security requirements **before and while** it has access.

| Element | Meaning (ISE terminology) |
|---|---|
| Condition | one test: file, registry, application, service, anti-malware installed / definitions age, patch management, disk encryption, firewall, USB, compound |
| Requirement | condition(s) + OS + **remediation** (AV update, Windows update, launch program, link, file distribution, message) |
| Posture policy | which requirements apply to which identity group / OS; mandatory, optional, audit |
| Client provisioning | which Secure Client version + posture/compliance modules + profile each OS receives |
| Posture status | **Unknown**, **NonCompliant**, **Compliant** (session attribute `Session:PostureStatus`) |
| Settings | remediation timer, grace period, **reassessment** interval, default status for non-agent devices, acceptable use |

Flow: authenticate → *Unknown* → redirect + limited access → agent assesses → ISE evaluates requirements → **CoA**
→ re-authorize with Compliant / NonCompliant result (module 06, lab 06-07 builds the switch side).

Agent options: **Secure Client ISE Posture module** (persistent), **temporal agent** (downloaded per session, no
remediation), **agentless posture** (scripts run over remote management), **MDM compliance** for mobiles. Free
assessor for this module: **OpenSCAP** with SCAP Security Guide profiles (lab 05-06) — rules ≈ conditions,
`--remediate` ≈ remediation, mandatory list ≈ mandatory requirements. A percentage score never decides posture;
mandatory requirements do.

### 5.4 Cisco Secure Client and Secure Malware Analytics

**Cisco Secure Client** (formerly AnyConnect) is a modular endpoint platform:

| Module | Function | Integrates with |
|---|---|---|
| VPN (core) | TLS/DTLS and IKEv2 remote-access VPN | Secure Firewall, Secure Access VPNaaS |
| ISE Posture | posture assessment + remediation | ISE |
| Network Access Manager | 802.1X supplicant, MACsec | ISE, switches/WLC |
| Network Visibility Module (NVM) | per-flow endpoint telemetry (user, process, hash, destination) as IPFIX | Secure Network Analytics, Splunk |
| Umbrella / Secure Access roaming | DNS and web security off-network, user identity | Secure Access / Umbrella |
| Zero Trust Access | client-based ZTNA with posture | Secure Access |
| Secure Endpoint deployment | installs/manages the EPP/EDR connector | Secure Endpoint |
| ThousandEyes endpoint agent | digital experience monitoring | ThousandEyes |
| DART | diagnostics bundle | TAC |

**Cisco Secure Malware Analytics** (formerly Threat Grid) is the **sandbox**: files (and URLs) run in instrumented
VMs; the report gives a **threat score**, **behavioural indicators** each with severity and confidence, process tree,
network streams, dropped artefacts, and IOCs. Sources: Secure Endpoint (automatic/manual submission of unknown files),
Secure Email, Secure Firewall file policy, Secure Access, and the API. Read the score together with the indicators;
a low score means "no evidence observed", not "safe" (evasion, wrong VM, no user interaction). Use **private**
submissions for internal documents (lab 05-07).

### 5.5 Configuring Cisco Secure Endpoint

```mermaid
flowchart TB
    ORG["Organisation (console)"] --> G1["Group: Finance"] & G2["Group: Servers"]
    G1 --> P1["Policy (per OS): modes, engines,<br/>exclusions, outbreak lists, isolation"]
    G2 --> P2["Policy: server-specific exclusions"]
    P1 --> C1["Connectors (endpoints)"]
    OC["Outbreak Control:<br/>simple/advanced custom detections,<br/>app block/allow lists, IP lists, endpoint IOCs"] -.-> P1 & P2
```

| Setting | Options / notes |
|---|---|
| Groups | computers belong to one group; group → policy per OS; parent/child for inheritance |
| Policy modes | **Audit** (detect only), **Protect** (quarantine/block), **Triage** style policies for investigation; check the console for your release's names |
| File conviction mode | audit / quarantine |
| Engines (Windows examples) | TETRA (local AV signatures), SPERO (ML on file features), Exploit Prevention, Malicious Activity Protection (behaviour, e.g. ransomware), Script Protection, System Process Protection, Behavioural Protection |
| Exclusions | path, file extension, process, threat name, wildcard; **Cisco-maintained** sets + custom; keep custom ones narrow (exact path + signer) |
| Outbreak control | **simple custom detection** (SHA-256 list), **advanced custom detection** (signature patterns), **application blocking** / **allowed applications**, **network IP block/allow lists** (Device Flow Correlation), **endpoint IOCs** |
| Isolation | enable in policy, define allow-list (management/IR/DNS); start/stop from console or API |
| Connector | deployment package per group; update policy; tamper protection / connector password |
| API v1 | HTTP Basic (client ID : API key), regional hosts; computers, events, event types, isolation, file lists (lab 05-05) |

A list only acts where a **policy references it**; an engine in **audit** only reports; an exclusion silently removes
files from both — the three most common reasons an attack "got past" Secure Endpoint (lab 05-09).

### 5.6 Interpreting Secure Endpoint events

| Event (console wording varies by release) | Meaning | Typical action |
|---|---|---|
| Threat Detected | file convicted at creation/scan | check that a quarantine event follows |
| Threat Quarantined | file moved to quarantine | confirm no execution before; monitor |
| Quarantine Failure | convicted but could not quarantine (locked, excluded, permissions, audit) | investigate host; manual removal; isolate if executed |
| Executed Malware | a convicted file **ran** | isolate, triage, credential reset |
| Retrospective Detection | file seen earlier is now convicted | scope with prevalence/trajectory |
| Exploit Prevention / Malicious Activity / Script / Process protection | behavioural engines fired | review process tree; may be block or audit |
| Vulnerable Application Detected | known-CVE application observed | patch; may raise priority of other events |
| Cloud IOC / Indications of Compromise | behaviour pattern correlated in the cloud | triage by severity |
| Endpoint isolation start/stop | containment changes | audit trail |

**Device Trajectory** = everything one computer did (parent/child processes, files, network) — answers "what
happened here?". **File Trajectory** = every computer that saw one SHA-256, first/last seen, who created/executed it —
answers "how far did it spread?". **Prevalence** = number of computers with the file; low prevalence + unknown
disposition is suspicious. Always ask: **Did it execute? Is it still present? Did it talk out?** (labs 05-03, 05-09).

### 5.7 Cisco Secure Email Threat Defense

**Secure Email Threat Defense (ETD)** is a cloud-native e-mail security service for **Microsoft 365**: it receives a
copy of mail through a **journal rule**, analyses it (Talos intelligence, URL/attachment analysis including sandboxing,
sender and conversation context, ML for BEC/scams), and uses the **Microsoft Graph API** to act on messages already
in mailboxes.

| Element | Notes |
|---|---|
| Integration | consent to the ETD application in Microsoft Entra ID; read-only for visibility, read/write for remediation |
| Message source | journal rule to the ETD journaling address; scope it to all mail (incl. internal, shared mailboxes) |
| Directions | inbound, outbound, **internal** (compromised internal accounts) |
| Verdicts | **BEC**, **Scam**, **Phishing**, **Malicious**, **Spam**, **Graymail**, **Neutral** (no threat) |
| Techniques / indicators | why the verdict was given: impersonation, credential harvesting, malicious attachment/URL, spoofing ... |
| Automated remediation | per verdict: move to Quarantine, Junk, Trash, or no action |
| Manual remediation | from the Messages page: move, reclassify; search by sender, subject, hash, URL |
| Safe senders | optional honouring of Microsoft safe-sender lists — never for BEC/Phishing/Malicious |

E-mail authentication behind verdicts: **SPF** (authorised sending IPs for the envelope domain), **DKIM** (signature
with `d=` domain), **DMARC** (alignment of SPF/DKIM domain with `From:` + policy none/quarantine/reject). A message can
pass all three and still be malicious (compromised partner or internal account), which is why content and behaviour
analysis matter (labs 05-04, 05-08, 05-11). ETD complements, not replaces, Secure Email Gateway deployments that sit in
the SMTP path.

## Configuration Reference

**Secure Endpoint (console paths, check your release):**

| Task | Path |
|---|---|
| Groups and policies | Management > Groups; Management > Policies |
| Exclusions | Management > Exclusions |
| Outbreak control | Outbreak Control > Custom Detections - Simple / Advanced; Application Control; Network - IP Block & Allow Lists; Endpoint IOC |
| Isolation | policy > Advanced Settings > Endpoint Isolation; Management > Computers > (computer) > Start Isolation |
| Events | Analysis > Events; Device Trajectory; File Trajectory; Prevalence |
| API credentials | Administration > API Credentials (read-only vs read & write) |

**Secure Endpoint API v1 (as used in lab 05-05):**

```text
GET    /v1/event_types
GET    /v1/events?event_type[]=<id>&start_date=<iso8601>       (follow metadata.links.next)
GET    /v1/computers?hostname[]=<name>
GET|PUT|DELETE /v1/computers/{connector_guid}/isolation
GET    /v1/file_lists/simple_custom_detections
POST   /v1/file_lists/{list_guid}/files/{sha256}
```

**ISE posture (3.x):** Work Centers > Posture > Policy Elements (conditions, remediations, requirements); Posture
Policy; Client Provisioning (resources + policy); Settings (general, reassessment). Authorization rules on
`Session:PostureStatus`. MDM: Administration > Network Resources > External MDM.

**OpenSCAP (free posture assessor):**

```bash
oscap info /usr/share/xml/scap/ssg/content/ssg-ubuntu2404-ds.xml
sudo oscap xccdf eval --profile <profile-id> --results results.xml --report report.html <datastream>
sudo oscap xccdf eval --profile <profile-id> --remediate --results results.xml <datastream>
```

**ETD:** Settings / Microsoft 365 authentication (read vs read/write), message source (journal address), policy
(directions, automated remediation per verdict, safe senders); Messages page for search and manual remediation.

**Free stacks:** Wazuh agent + manager (`ossec.conf`, local rules), ClamAV (`clamd`, `clamonacc` for on-access),
auditd rules, osquery packs, Postfix + rspamd (SPF/DKIM/DMARC, multimap, antivirus).

## Verification Commands

| What | Command / view |
|---|---|
| Wazuh agent connected | `/var/ossec/bin/agent_control -l` (manager) |
| ClamAV detection | `clamdscan --fdpass <file>`; `journalctl -u clamav-daemon` |
| auditd rule hits | `ausearch -k <key> -i` |
| osquery inventory | `osqueryi "select * from system_info;"` |
| OpenSCAP result | `oscap xccdf eval ...`; summary from `summarize_xccdf.py` |
| Secure Endpoint connector | console: Management > Computers (last seen, policy, version); endpoint: connector UI / diagnostics |
| Isolation state | `GET /v1/computers/{guid}/isolation` |
| ISE posture | Operations > RADIUS > Live Logs (Unknown → CoA → Compliant); posture reports |
| Mail authentication | `Authentication-Results:` header; `dig TXT _dmarc.corp.example.com`; rspamd `X-Spamd-Result` |
| ETD | Messages page: verdict, technique, remediation status |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Detections but nothing quarantined | policy/engine in audit | group's policy mode; move to protect after tuning |
| Known-bad file runs on one group only | exclusion or SCD list not attached | policy exclusions and outbreak lists |
| Quarantine Failure | file locked, excluded path, permissions | device trajectory; manual removal; isolate if executed |
| Isolation API call fails | read-only API credential; isolation disabled in policy; unsupported connector | credential scope; policy; connector version |
| Connector silent for days | agent disabled/uninstalled, tamper, offline | last seen; alert on silence; MDM compliance requires agent |
| Endpoint stays posture Unknown | redirect ACL/URL, no client provisioning match, agent cannot reach ISE | Live Logs, switch session details, DART |
| Always NonCompliant | condition for wrong product/OS, old compliance module | posture report per requirement; update compliance module |
| Compliant laptop no full access | no CoA / rule order | CoA settings; rule order (module 06) |
| Mobile device non-compliant but allowed | authorization only checks MDM registration | add MDM compliant condition |
| ETD remediation failed | read-only consent; mailbox not in scope | re-consent read/write; journal scope |
| Internal phishing untouched | internal direction not scanned | scan directions + journal rule scope |
| BEC delivered | BEC action none; safe-sender bypass | per-verdict actions; restrict safe-sender bypass |

## Knowledge Check

**Q1.** What can an EDR do that an EPP alone cannot?

<details><summary>Answer</summary>

Record continuous endpoint telemetry, detect on behaviour and on new intelligence after the fact (retrospective
detection), show how a threat moved (trajectory, prevalence), support hunting, and run response actions such as
isolation. EPP decides at a point in time whether to block.

</details>

**Q2.** A file was *Unknown* yesterday on 40 endpoints and is *Malicious* today. What does Secure Endpoint do and what
do you do?

<details><summary>Answer</summary>

It raises retrospective detections on the endpoints that saw the file and, where the policy quarantines and the file is
still present, quarantines it. You scope with File Trajectory/prevalence, look for *Executed Malware* or network
activity, isolate hosts where it executed, and check for quarantine failures (audit policies, exclusions).

</details>

**Q3.** Name three Secure Endpoint settings that can make a known-bad hash run although it is on a simple custom
detection list.

<details><summary>Answer</summary>

The list is not attached to the computer's policy; the policy/file conviction is in audit mode; an exclusion (path,
process, wildcard) covers the file. (Also: the endpoint has not yet pulled the updated policy.)

</details>

**Q4.** Which three posture statuses does ISE use, and what triggers the move from the first to the others?

<details><summary>Answer</summary>

Unknown, NonCompliant, Compliant. The agent's assessment result: ISE evaluates the requirements, updates the session's
posture status and sends a CoA so the switch re-authorizes the session with the new result.

</details>

**Q5.** How does ISE use an MDM for mobile devices, and what common mistake gives non-compliant phones access?

<details><summary>Answer</summary>

ISE queries the MDM during authorization and uses attributes such as registration and compliance status in
authorization rules. The mistake is to check only registration (enrolled) and not compliance.

</details>

**Q6.** Why is a sandbox threat score of 8 not proof that a file is safe?

<details><summary>Answer</summary>

Samples can detect VMs, wait for time or user interaction, need a specific OS/runtime, or fetch payloads only under
conditions not met in the sandbox. A low score means no malicious behaviour was observed in that run; combine it with
reputation, prevalence and source.

</details>

**Q7.** Which Secure Client module provides endpoint flow telemetry with process and user context, and which product
consumes it?

<details><summary>Answer</summary>

The Network Visibility Module (NVM), exporting IPFIX to Secure Network Analytics (or a SIEM such as Splunk).

</details>

**Q8.** What is the difference between Device Trajectory and File Trajectory?

<details><summary>Answer</summary>

Device Trajectory shows the activity on one computer over time (processes, files, connections). File Trajectory shows
one file (SHA-256) across the organisation: which computers saw, created or executed it and when.

</details>

**Q9.** An ETD tenant shows correct verdicts but no message is ever moved. Give two causes.

<details><summary>Answer</summary>

The tenant is in visibility mode / automated remediation actions are "none"; or the Microsoft 365 application was
consented read-only, so Graph remediation calls fail.

</details>

**Q10.** A message passes SPF, DKIM and DMARC for `corp.example.com` and contains a credential-phishing link. How is
that possible and how does ETD handle it?

<details><summary>Answer</summary>

It was sent from a compromised internal (or partner) account, so authentication is valid. ETD analyses content, URLs
and behaviour, gives a Phishing verdict, and — if internal mail is in scope and remediation is enabled — moves it.

</details>

**Q11.** Why should safe-sender lists never bypass BEC or Phishing verdicts?

<details><summary>Answer</summary>

Attackers impersonate or compromise exactly the senders users trust (partners, executives); a bypass turns the trust
list into a delivery guarantee for those attacks.

</details>

**Q12.** What does endpoint isolation keep working, and why must you configure an allow-list?

<details><summary>Answer</summary>

The connector's communication with the Secure Endpoint cloud continues so you can investigate and release the host.
Other traffic is blocked, so IR tools, management servers or DNS you need during investigation must be allow-listed.

</details>

## Labs

| Lab | Level | Topics | Skills |
|---|---|---|---|
| [05-01 EPP vs EDR with Wazuh and ClamAV](labs/scor-lab-05-01-epp-vs-edr-wazuh-clamav/README.md) | Fundamentals | 5.1, 5.4 | prevention vs detection, EICAR, telemetry rules |
| [05-02 Asset inventory, MDM and posture basics](labs/scor-lab-05-02-asset-inventory-mdm-posture-basics/README.md) | Fundamentals | 5.2, 5.3 | osquery inventory, compliance rules, BYOD tiers |
| [05-03 Secure Endpoint policy and events](labs/scor-lab-05-03-secure-endpoint-policy-and-events/README.md) | Fundamentals | 5.5, 5.6 | groups, policies, engines, event reading |
| [05-04 Email Threat Defense fundamentals](labs/scor-lab-05-04-email-threat-defense-fundamentals/README.md) | Fundamentals | 5.7 | SPF/DKIM/DMARC, verdicts, Postfix + rspamd |
| [05-05 Secure Endpoint API: isolation and outbreak control](labs/scor-lab-05-05-secure-endpoint-api-isolation-outbreak-control/README.md) | Intermediate | 5.5, 5.6 | API playbook, paging, dry run, idempotency, 5 faults |
| [05-06 ISE posture and OpenSCAP compliance](labs/scor-lab-05-06-ise-posture-and-openscap-compliance/README.md) | Intermediate | 5.3, 5.2 | posture objects, authz by posture, OpenSCAP, 4 faults |
| [05-07 Malware Analytics sandbox and Secure Client](labs/scor-lab-05-07-malware-analytics-sandbox-secure-client/README.md) | Intermediate | 5.4, 5.1 | sandbox API, indicators, module map, 4 faults |
| [05-08 ETD policy and remediation](labs/scor-lab-05-08-email-threat-defense-policy-remediation/README.md) | Intermediate | 5.7 | modes, directions, per-verdict actions, 6 defects |
| [05-09 Endpoint incident: retrospective scoping](labs/scor-lab-05-09-endpoint-incident-retrospective-scoping/README.md) | Advanced | 5.1, 5.4, 5.5, 5.6 | timeline, prevalence, containment, policy root causes |
| [05-10 Compliance gap hunt: MDM × ISE × EDR](labs/scor-lab-05-10-compliance-gap-hunt-mdm-ise-edr/README.md) | Advanced | 5.2, 5.3 | inventory correlation, authz gaps, 10 findings |
| [05-11 Email campaign to endpoint response](labs/scor-lab-05-11-email-campaign-to-endpoint-response/README.md) | Advanced | 5.7, 5.6 | campaign clustering, remediation coverage, mail × endpoint join |

### References

- Cisco Secure Endpoint documentation: <https://docs.amp.cisco.com/>
- Cisco Secure Endpoint API: <https://developer.cisco.com/docs/secure-endpoint/>
- Cisco Secure Malware Analytics documentation: <https://developer.cisco.com/docs/secure-malware-analytics/>
- Cisco Secure Email Threat Defense user guide: <https://docs.etd.cisco.com/>
- Cisco ISE administrator guides: <https://www.cisco.com/c/en/us/support/security/identity-services-engine/series.html>
- Cisco SCOR v2.0 exam topics: see the registry [scor-350-701-v2.0.yaml](../../../certifications/scor-350-701-v2.0.yaml)
- OpenSCAP: <https://www.open-scap.org/>; SCAP Security Guide: <https://github.com/ComplianceAsCode/content>
- Wazuh documentation: <https://documentation.wazuh.com/>
- RFC 7208 (SPF), RFC 6376 (DKIM), RFC 7489 (DMARC): <https://www.rfc-editor.org/>
- NIST SP 800-83 Rev. 1, *Guide to Malware Incident Prevention and Handling*: <https://csrc.nist.gov/pubs/sp/800/83/r1/final>

## ملخص بالعربية

يغطي هذا الموديول حماية الأجهزة الطرفية والبريد. **EPP** يمنع الملفات الخبيثة قبل تشغيلها (التواقيع والسمعة والتعلم الآلي
وحماية الثغرات)، بينما **EDR** يفترض أن المنع قد يفشل فيسجّل كل ما يحدث على الجهاز (العمليات والملفات والاتصالات) ويكتشف
السلوك الخبيث لاحقاً ويتيح التحقيق والاستجابة مثل العزل. الفكرة الأهم هي **Retrospective detection**: ملف كان Unknown بالأمس
قد يصبح Malicious اليوم، فيُحدَّد كل جهاز رآه عبر File Trajectory و Prevalence. **MDM** يسجل الأجهزة ويفرض سياسات الامتثال
(التشفير وإصدار النظام ووجود EDR)، ويستخدم ISE خصائص MDM مثل التسجيل والامتثال في قواعد التفويض — والخطأ الشائع هو فحص
التسجيل فقط. **Posture** في ISE يتكون من Conditions و Requirements مع Remediation و Posture policy و Client provisioning،
والحالات Unknown ثم NonCompliant أو Compliant ثم CoA لإعادة التفويض، ويجب تفعيل إعادة التقييم الدورية. **Secure Client**
منصة وحدات (VPN و ISE Posture و NAM و NVM و Secure Access roaming و ZTNA)، و **Secure Malware Analytics** صندوق رمل يعطي
Threat score ومؤشرات سلوكية — والدرجة المنخفضة لا تعني أن الملف آمن. في **Secure Endpoint** تُبنى Groups و Policies (Audit
أو Protect) مع Engines و Exclusions و Outbreak control lists والعزل؛ وأكثر أسباب الفشل: وضع Audit واستثناءات واسعة وقوائم
غير مرتبطة بالسياسة. وأخيراً **Email Threat Defense** لـ Microsoft 365: نسخة البريد عبر Journal rule، وأحكام BEC و Scam
و Phishing و Malicious و Spam و Graymail و Neutral، ومعالجة تلقائية لكل حكم عبر Graph API تحتاج صلاحية قراءة/كتابة، مع
فحص البريد الداخلي وعدم السماح لقائمة Safe senders بتجاوز أحكام التهديد.
