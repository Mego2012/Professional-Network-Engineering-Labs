# Lab 05-11 — Enterprise Exposure Assessment: Joining Asset, Profiling and Data-Classification Evidence

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-05-11-enterprise-exposure-assessment` |
| Track / Module | Security — CCNA Cybersecurity — [05 Security Policies and Procedures](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Any OS with Python 3 (no VMs needed) |
| Requirements | Python 3 (standard library) — free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 5.1.a–e, 5.7.a–d, 5.8.a–e, 5.9.a–d |
| Validation status | Static review — `exposure.py` was run on the bundled data with the original and the corrected policy (section 10) |

## 1. Objective

- Combine evidence from all management disciplines, network and server profiles and data discovery into one exposure view.
- Derive asset criticality from the data an asset actually holds, not only from what the CMDB declares.
- Detect and fix a *design* fault in the definition of the critical asset address space.
- Triage every finding as **incident** (hand over to IR), **risk** (remediation plan) or **benign but fix the record**.
- Present a ranked, owner-assigned remediation plan and explain where the automatic ranking is misleading.

## 2. Scenario

The board of Harbor Health Partners (fictional) asks: "Where are we most exposed today?" The SOC has
all the ingredients from earlier work — CMDB, a data-discovery run, 30 days of Zeek flow summaries,
server-profile diffs, scanner results, an MDM export — but nobody has joined them. A policy file
([`data/policy.json`](data/policy.json)) written last year defines the critical zones and allowed paths.
It contains a design fault. Your assessment will decide next quarter's security budget, and it may
uncover something that is not a risk but an active incident.

## 3. Required Devices

| Device | Role | Suggested image | Licence | Qty |
|---|---|---|---|---|
| SOC01 | Assessor workstation | Any OS with Python 3.10+ | Free | 1 |

## 4. Topology

No lab network is built. The enterprise in the data:

```mermaid
flowchart TB
    subgraph users["users 172.20.10.0/24"]
        U41["172.20.10.41"]
        U88["172.20.10.88"]
    end
    subgraph servers["servers 172.20.20.0/24"]
        DC["dc01 .10"]
        WEB["web01 .21"]
        F1["file01 .30"]
        BK["backup01 .60"]
        APP["ehr-app01 .40"]
    end
    subgraph regulated["regulated 172.20.30.0/24 (critical)"]
        DB["ehr-db01 .15"]
        PAY["pay01 .40"]
    end
    subgraph research["research 172.20.41.0/24 (critical)"]
        F2["file02 .30"]
        LW["lab-ws22 .122 (unmanaged)"]
    end
    MG["mgmt 172.20.99.0/24"] -->|22| PAY
    APP -->|5432| DB
    BK -->|22| DB
    U88 -.->|"22 ?"| PAY
    U41 -->|445| F1
    LW -->|445| F2
    BK -->|"443 off-site backup"| EXT1["203.0.113.200"]
    F1 -.->|"443 ?"| EXT2["203.0.113.201"]
    WEB -.->|"443 22 h, 6667 ?"| EXT3["198.51.100.77/.78"]
```

## 5. IP Addressing Table

See [data/assets.csv](data/assets.csv) for the eight assessed assets; zones are defined in the policy file.

| Zone | Subnet | Critical? (intended) |
|---|---|---|
| users | 172.20.10.0/24 | No |
| servers | 172.20.20.0/24 | No |
| regulated | 172.20.30.0/24 | Yes |
| research | 172.20.41.0/24 | Yes (CUI enclave) |
| mgmt | 172.20.99.0/24 | No (but privileged source) |

## 6. VLAN Table

The zones above are VLAN-backed subnets in the fictional enterprise; no VLANs are built in this lab.

## 7. Configuration Files

| File | Evidence type | Objective |
|---|---|---|
| [data/policy.json](data/policy.json) | Critical zones, allowed paths, data-class floors, SLAs | All |
| [data/assets.csv](data/assets.csv) | CMDB extract | 5.1.a, 5.1.b |
| [data/data-scan.csv](data/data-scan.csv) | Data discovery results | 5.9.a–d |
| [data/flows-30d.csv](data/flows-30d.csv) | 30-day flow summary (Zeek) | 5.7.a–d |
| [data/server-deviations.csv](data/server-deviations.csv) | Server-profile diffs vs baseline | 5.8.a–e |
| [data/vulns.csv](data/vulns.csv) | Findings with patch age | 5.1.d, 5.1.e |
| [data/mdm-endpoints.csv](data/mdm-endpoints.csv) | MDM export | 5.1.c |
| [scripts/exposure.py](scripts/exposure.py) | Joins everything, ranks exposure | All |
| [data/answer-key/policy-fixed.json](data/answer-key/policy-fixed.json) | Corrected policy — open after Task 2 | 5.7.d |

## 8. Implementation Steps

**Task 1 — First run.** `python3 scripts/exposure.py --data data --policy data/policy.json`. Read the policy design
warning before anything else.

**Task 2 — Fix the critical asset address space (5.7.d).** The zone `all-internal` (172.20.0.0/16) makes every asset
critical, so every user → file-share flow becomes a "violation" and real violations drown. Copy the policy, remove that
zone, re-run with your copy and compare: which finding disappeared, and which remained? (`file01` stays critical — but
because of its *data*, not its subnet.)

**Task 3 — Data-derived criticality (5.9.a–d, 5.1.a).** Explain each CRITICALITY finding. `file01` holds a 9 600-row EHR
extract (PHI) in a common share: the data left the regulated zone, so either the data moves back or the server inherits
regulated-zone controls. `lab-ws22` and the phone M-402 hold the HH-ONC-2 protocol (IP) and are unmanaged.

**Task 4 — Network profile findings (5.7.a–c).** For each EGRESS, PORT and DURATION finding decide: the 31.5 GB to
203.0.113.201 from file01 matches the `rclone.exe` task in its server profile (throughput + task = undocumented sync or
exfiltration); web01's 22-hour TLS session and outbound 6667 (IRC) with an `ircd-client` process as `www-data` match a
known-exploited CMS flaw — treat as an **active incident**. The 400 GB to 203.0.113.200 is the contracted off-site
backup (in `allowed_external`) and is correctly not reported.

**Task 5 — Server profile findings (5.8.a–e).** Classify each PROFILE line: `anydesk` as root on the EHR database
(remote-access tool, unauthorised application — incident or at least immediate removal); `svc_sql` logging in
interactively (service accounts should never have interactive sessions); `postgres_exporter` on 0.0.0.0:9187 (probably
monitoring added without a change record — benign but bind it to the monitoring interface and record it); the
`SyncShares` task running `rclone` from `C:\Windows\Temp` as SYSTEM; web01's loopback 6010 (an SSH session with X11
forwarding — benign, but the baseline says `X11Forwarding no`, so it is configuration drift).

**Task 6 — Management findings (5.1.b–e).** Patch and vulnerability lines: which are overdue against the SLA, which are
known-exploited, which assets have no management agent at all. Remember that `pay01`'s user-subnet SSH flows (12 flows
from 172.20.10.88) break the allowed-path list for the PCI zone.

**Task 7 — Challenge the ranking.** The script ranks web01 first because it has the most findings. Argue for your own
top three, weighing data held, exploitability and evidence of active compromise. Then fill the triage table (section 11)
and the remediation plan (owner from `assets.csv`, due date from the SLA).

### Success criteria (measurable)

| # | Criterion |
|---|---|
| 1 | Policy fixed: no design warning; the `file01` REACH finding disappears and no other finding changes |
| 2 | All 22 findings (corrected policy) triaged as incident / risk / benign-but-fix, matching the key for at least 20 |
| 3 | Two incidents handed over with evidence: web01 (IRC, 22 h session, exploited CMS) and ehr-db01/file01 (anydesk, rclone sync to 203.0.113.201) |
| 4 | Remediation plan with owner and due date for every *risk* item |
| 5 | Written justification for a top three that differs from or confirms the script's ranking |

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Asset/criticality | Two CRITICALITY corrections, CMDB update requests | 5.1.a, 5.9 |
| Configuration | Drift (X11) and unauthorised software identified | 5.1.b, 5.8.e |
| MDM | M-402 and lab-ws22 actions | 5.1.c |
| Patch/vulnerability | Overdue and exploited items prioritised | 5.1.d, 5.1.e |
| Network profile | Throughput, duration, port and critical-space findings explained | 5.7.a–d |
| Server profile | Five elements triaged | 5.8.a–e |
| Data | PHI sprawl, PSI in the PCI zone, IP on unmanaged devices | 5.9.a–d |

## 10. Expected Output

Actual output with the shipped (faulty) policy — first lines:

```text
== Policy design checks ==
  WARNING critical zone 'all-internal' 172.20.0.0/16 covers 100% of all assets - the critical asset space is meaningless

== Findings per asset ==
...
file01 (criticality critical)
    DATA PHI outside the regulated zone: D:\Shares\Common\exports\ehr_extract_2026-10.csv (9600 records)
    CRITICALITY declared medium but data (PHI, PII) requires critical
    EGRESS 203.0.113.201:443 not approved, 31.5 GB in 30 days
    REACH 172.20.10.41 (users) -> :445 not in the allowed list (5200 flows)
...
```

Actual output with the corrected policy (`--policy data/answer-key/policy-fixed.json`):

```text
== Policy design checks ==

== Findings per asset ==
ehr-db01 (criticality critical)
    PROFILE listening-port: tcp 0.0.0.0:9187 postgres_exporter
    PROFILE account: svc_sql interactive logon (pts/0 from 172.20.99.5)
    PROFILE running-process: anydesk (user root)
    PROFILE application: anydesk 6.3.0
    VULN PostgreSQL privilege escalation (lab finding) cvss 8.8 known-exploited, patch 60 d > SLA 30 d
file01 (criticality critical)
    DATA PHI outside the regulated zone: D:\Shares\Common\exports\ehr_extract_2026-10.csv (9600 records)
    CRITICALITY declared medium but data (PHI, PII) requires critical
    EGRESS 203.0.113.201:443 not approved, 31.5 GB in 30 days
    PROFILE running-task: \Updater\SyncShares runas=SYSTEM action=C:\Windows\Temp\rclone.exe sync D:\Shares\Common remote:
    VULN SMB signing not required (lab finding) cvss 5.3 known-exploited
lab-ws22 (criticality high)
    CRITICALITY declared low but data (IP) requires high
    UNMANAGED endpoint holds IP
    VULN Missing three cumulative updates (lab finding) cvss 8.8 known-exploited, patch 95 d > SLA 14 d
mobile:M-402 (criticality high)
    MDM unmanaged Android of r.chen holds IP
pay01 (criticality critical)
    REACH 172.20.10.88 (users) -> :22 not in the allowed list (12 flows)
web01 (criticality high)
    EGRESS 198.51.100.77:443 not approved, 9.0 MB in 30 days
    DURATION 172.20.20.21 -> 198.51.100.77:443 lasted 22.0 h
    EGRESS 198.51.100.78:6667 not approved, 2.1 MB in 30 days
    PORT outbound 6667/tcp not approved
    PROFILE listening-port: tcp 127.0.0.1:6010 sshd (X11 forwarding)
    PROFILE running-process: ircd-client (user www-data)
    VULN Outdated CMS plug-in (lab finding) cvss 9.8 known-exploited

== Ranked exposure (criticality weight x findings) ==
  #1   21  web01          high
  #2   20  ehr-db01       critical
  #3   20  file01         critical
  #4    9  lab-ws22       high
  #5    4  pay01          critical
  #6    3  mobile:M-402   high
```

## 11. Troubleshooting Scenarios

Triage key (corrected policy, 22 findings):

| Asset | Finding | Triage | Reason / action |
|---|---|---|---|
| ehr-db01 | 0.0.0.0:9187 postgres_exporter | Benign but fix | Monitoring; bind to monitoring interface, add change record |
| ehr-db01 | svc_sql interactive log-on | Risk | Service account misuse; deny interactive log-on, investigate who |
| ehr-db01 | anydesk process + application | **Incident** | Unapproved remote-access tool as root on the PHI database |
| ehr-db01 | PostgreSQL flaw, 60 d, exploited | Risk (urgent) | Patch now; SLA breached |
| file01 | PHI outside regulated zone | Risk | Move extract to the regulated zone or delete; DLP rule |
| file01 | Criticality medium → critical | Benign but fix | Update CMDB |
| file01 | 31.5 GB egress to 203.0.113.201 | **Incident** | Matches rclone task; undocumented transfer of a share holding PHI |
| file01 | SyncShares task (rclone from Temp as SYSTEM) | **Incident** | Persistence/exfiltration tool |
| file01 | SMB signing, exploited | Risk | Require signing |
| lab-ws22 | Criticality low → high | Benign but fix | Update CMDB |
| lab-ws22 | Unmanaged with IP | Risk | Enrol in management or isolate from the enclave |
| lab-ws22 | 95 d missing updates | Risk (urgent) | Patch; unmanaged explains the gap |
| M-402 | Unmanaged phone with IP | Risk | Enrol in MDM or remove the protocol; conditional access |
| pay01 | users → :22 | Risk | PCI zone allows SSH only from mgmt; find who at 172.20.10.88 |
| web01 | Egress 198.51.100.77:443 | **Incident** | 22 h session = tunnel/C2 |
| web01 | Duration 22 h | **Incident** | Same as above |
| web01 | Egress 198.51.100.78:6667 + port 6667 (2 findings) | **Incident** | IRC from a web server |
| web01 | 127.0.0.1:6010 X11 forwarding | Benign but fix | Config drift vs baseline (`X11Forwarding no`) |
| web01 | ircd-client as www-data | **Incident** | Web-server account running an IRC client |
| web01 | CMS flaw, exploited | **Incident** (likely entry point) | Patch after evidence collection |

Faults built into the lab:

**Fault A — over-broad critical zone (design).** Shown by the policy warning; fixed in Task 2.

**Fault B — ranking by count.** web01 ranks first because each correlated symptom counts separately (egress,
port, duration are one IRC/tunnel story). *Lesson:* de-duplicate correlated findings before ranking; the PHI database
with a remote-access tool is at least as urgent.

**Fault C — `KeyError` when you add an asset to `data-scan.csv` only.** *Inject:* add a row for `ws-0199`. *Root
cause:* data discovery found a host the CMDB does not know — an asset-management gap. *Fix:* add it to `assets.csv`
(and in real life, investigate the unknown host).

**Fault D — allowed-external list with ports omitted.** *Inject:* change `203.0.113.200:443` to `203.0.113.200`.
*Symptom:* the off-site backup appears as EGRESS 402 GB. *Fix:* keep `ip:port` entries; allow-lists must be specific.

## 12. Final Solution

Corrected policy without `all-internal`; two incident hand-overs (web01 compromise via the CMS plug-in with IRC and a
22-hour tunnel; ehr-db01/file01 with `anydesk` and an `rclone` sync of the PHI-bearing share to 203.0.113.201); a risk
register ordered: ehr-db01 patch and service-account control, PHI sprawl on file01, pay01 path control, lab-ws22 and
M-402 enrolment and patching, SMB signing; record fixes: CMDB criticality for file01 and lab-ws22, change records for
postgres_exporter and web01's SSH configuration.

## 13. Lessons Learned

- Criticality must follow the data; inventories that ignore data discovery under-protect the assets that matter.
- A critical address space that contains everything protects nothing; keep it small and explicit.
- Profiling evidence is strongest when network and server views agree (rclone task + 31.5 GB egress).
- An assessment can uncover active incidents; define the hand-over to IR before you start.
- Scores are conversation starters; de-duplicate correlated findings and let analysts justify the final order.

## 14. Cleanup and Reset

No VMs or network objects were created. Delete your policy copy and triage notes; `git checkout -- data/` restores
the originals after the fault exercises.
