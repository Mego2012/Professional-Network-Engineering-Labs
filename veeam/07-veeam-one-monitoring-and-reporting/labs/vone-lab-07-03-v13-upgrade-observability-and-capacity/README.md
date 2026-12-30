# Lab 07-03 — Veeam ONE Custom Deployment and v12 → v13 Upgrade: Remote SQL Server and PostgreSQL, Evidence-Based Upgrade Validation, Intelligent Diagnostics, MFA, Deployment Projects and a Timed Fault Hunt

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Monitor, Manage, Analyze*, Veeam ONE v13).

| Item | Value |
|---|---|
| Lab ID | `vone-lab-07-03-v13-upgrade-observability-and-capacity` |
| Track / Module | Veeam — [07 Veeam ONE: Monitoring, Alarms, Business View and Reporting](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — production-style design, upgrade with proof, timed troubleshooting |
| Difficulty | Expert |
| Estimated time | 360 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | Veeam ONE v12.3 and v13 ISOs with an evaluation/NFR licence; SQL Server 2022 Developer; PostgreSQL 17; VBR01/HV01 from earlier labs; Python 3; TOTP app |
| Exam mapping | VMCE+ 2.1–2.12 (Veeam ONE course content blocks — course outline, not exam objectives) |
| Validation status | Static review — product steps not executed. `upgrade_check.py` and `repo_forecast.py` were run on the sample files in `scripts/` (Python 3.13); their outputs below are real |

## 1. Objective

- Design and build a **custom deployment**: Veeam ONE Server on MON01, Web Services on MONWEB01, monitoring database on SQL01, reporting database on PGS01.
- Capture **evidence** before an upgrade, upgrade **v12.3 → v13** (reporting database on PostgreSQL, Analytics Service upgrade), and **prove** the result with a script — no regression in collection, reports, alarms or schedules.
- Use v13 observability: **Intelligent Diagnostics** (offline signature import), **Access Management** with **MFA**, data collection mode review, Veeam Intelligence policy.
- Run a **deployment project** (compute) and an independent **repository forecast** (backup storage) and reconcile them into one capacity recommendation.
- Find and fix five injected faults within 60 minutes with written root causes.

## 2. Scenario

The pilot from labs 07-01/07-02 is going to production for 600 VMs and three backup servers. The architecture board
asks for a distributed deployment with remote databases, an upgrade to v13 that the change advisory board can
approve with evidence, MFA for every Veeam ONE login, and a capacity forecast for the next quarter that does not rely
on a single tool.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| MON01 | Veeam ONE Server | Windows Server 2025 evaluation | 4 / 16 GB | 1 |
| MONWEB01 | Veeam ONE Web Services | Windows Server 2025 evaluation | 2 / 8 GB | 1 |
| SQL01 | SQL Server 2022 Developer | Windows Server 2025 evaluation | 4 / 8 GB, separate data disk | 1 |
| PGS01 | PostgreSQL 17 | Windows Server 2025 or Linux | 2 / 4 GB, separate data disk | 1 |
| VBR01 | Backup server | Windows Server 2025 + VBR v13 | 4 / 8 GB | 1 |
| HV01 | Hyper-V host | Windows Server 2025 Datacenter evaluation | 8 / 32 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| ADM01 | Admin workstation, Client, Python | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        MON01["MON01 10.0.100.42<br/>Veeam ONE Server"]
        MONWEB01["MONWEB01 10.0.100.64<br/>Web Services :1239"]
        SQL01[("SQL01 10.0.100.62<br/>monitoring DB :1433")]
        PGS01[("PGS01 10.0.100.63<br/>reporting DB :5432")]
        VBR01["VBR01 10.0.100.40<br/>Analytics Service"]
        HV01["HV01 10.0.100.41"]
        ADM01["ADM01 10.0.100.30"]
        DC01["DC01 10.0.100.10"]
    end
    MON01 --> SQL01
    MON01 --> PGS01
    MONWEB01 -- "2741 / 2742 Web API, reporting" --> MON01
    MONWEB01 --> PGS01
    VBR01 -- "2805" --> MON01
    MON01 --> HV01
    ADM01 -- "HTTPS 1239" --> MONWEB01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| MON01 | Ethernet | 10.0.100.42/24 | 10.0.100.1 | 10.0.100.10 |
| SQL01 | Ethernet | 10.0.100.62/24 | 10.0.100.1 | 10.0.100.10 |
| PGS01 | Ethernet | 10.0.100.63/24 | 10.0.100.1 | 10.0.100.10 |
| MONWEB01 | Ethernet | 10.0.100.64/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment (production would place SQL01/PGS01 in a management VLAN).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/upgrade_check.py](scripts/upgrade_check.py) | ADM01 | Compares before/after evidence JSON; exits 1 on any regression |
| [scripts/evidence-before.json](scripts/evidence-before.json), [scripts/evidence-after.json](scripts/evidence-after.json) | — | Example evidence (build numbers are examples); the "after" file contains four deliberate regressions |
| [scripts/repo_forecast.py](scripts/repo_forecast.py) | ADM01 | Least-squares repository growth forecast with a what-if for new VMs |
| [scripts/repo-samples.csv](scripts/repo-samples.csv) | — | 29 days of example repository samples |

## 8. Implementation Steps

### Part A — Custom deployment on v12.3 (topics 2.1, 2.2)

1. SQL01: install SQL Server 2022 Developer with the database files on the data disk; allow TCP 1433 from MON01 only.
   Grant the Veeam ONE setup account the rights the setup needs to create the database (or pre-create it with the
   SQL script from the Veeam ONE ISO and grant `db_owner`).
2. MON01: run setup → **custom** installation → *Veeam ONE Server* only; database server `SQL01`; service account
   `CORP\svc-vone`; data collection mode *Veeam backup data and virtual infrastructure*.
3. MONWEB01: setup → *Veeam ONE Web Services*, point it to MON01. Install the **Veeam ONE Client** on ADM01 and point
   it to MON01.
4. Connect VBR01 and HV01 (lab 07-01 method). Import the Business View CSV, alarms and dashboard from lab 07-02
   (export/import alarm definitions; recreate the dashboard).

### Part B — Evidence, upgrade to v13, proof (topics 2.12, 2.2)

5. Capture `before.json` (format in [upgrade_check.py](scripts/upgrade_check.py)): last collection result per server,
   Analytics Service/agent version on VBR01, row counts of three reports you rely on, a test alarm you trigger now,
   and the last delivery of each schedule. Back up the SQL database (`BACKUP DATABASE` to the data disk) and take a
   checkpoint of MON01/MONWEB01.
6. PGS01: install PostgreSQL 17 on the data disk; `listen_addresses` to the server IP; in `pg_hba.conf` allow only
   `10.0.100.42/32` and `10.0.100.64/32` with `scram-sha-256`; create the role for Veeam ONE with **superuser**
   (required for installation, upgrade and operation per the user guide), password typed at the `psql` prompt.
7. Upgrade MON01 with the v13 ISO: component review, licence, service account, configuration check, **Reporting
   Database** → *Use existing instance* `PGS01:5432` with native authentication, ports, **Upgrade Analytics Service
   agents** (VBR01), certificate, Hyper-V guest credentials, apply updates. Then upgrade MONWEB01 and the Client.
8. Capture `after.json` the same way (re-trigger the same test alarm). Run
   `python upgrade_check.py before.json after.json`. Fix every FAIL (typical: Analytics Service not upgraded, a
   schedule lost its recipients, report history re-collection still running after 13.1+). Rerun until
   `UPGRADE VALIDATED`. Attach the output to the change record.

### Part C — v13 observability and access (topics 2.8, 2.12, 2.5–2.7)

9. Web Client → **Intelligent Diagnostics**: note the package version and servers with VID disabled. Simulate an
   offline site: download the signature `.package` file on ADM01 and **Import Signatures** in *Data Collection*.
10. *Access Management*: add `CORP\GG-VONE-Admins` (Administrator role) and a scoped *Backup Administrators* role for
    VBR01 only. Enable **MFA** for all users; enrol your admin in the TOTP app (initial setup only in the Web Client);
    disable MFA for the read-only report service account only if a scheduled process needs it — document why.
11. Write the **Veeam Intelligence** policy for your organisation: Basic vs Advanced mode, which data Advanced mode
    reads, that queries leave the organisation, administrators only, not with Community Edition.
12. Review the **data collection mode**: calculate whether 600 VMs justify *large-scale* mode, and list what you
    would lose (20 s → 5 min vSphere real-time sampling, VM file collection). Do **not** switch in the lab; write the
    decision. Re-check VB365 and VCD monitoring requirements for the production rollout (ports 4443/443, rights).

### Part D — Capacity: deployment project vs forecast (topic 2.11, 2.9, 2.10)

13. Web Client → *Deployment Projects* → new project `Q1 ERP expansion`: container = HV01 (or the cluster); scenario
    = add 4 VMs **modelled on APP01** with a due date 30 days out, plus evict nothing. Read the result (success,
    warnings or failure) and the recommendations.
14. Copy 4+ weeks of repository usage (Veeam ONE repository capacity report, or daily samples) into a CSV like
    `repo-samples.csv`, then run
    `python repo_forecast.py samples.csv --add-vms 4 --vm-full-gb 120 --change-rate 0.05 --retention 14`.
15. Reconcile: the deployment project answers *can the hosts run them?*, the forecast answers *can the repository
    keep them?* Write one recommendation with both numbers, and add both reports to the monthly Report Builder pack
    with your branding.

### Part E — Timed fault hunt (60 minutes, all topics)

16. Ask a colleague (or use the list in section 11 in random order) to inject five faults while you are away. Start
    a timer, find each one using only Veeam ONE screens, Windows tools and the scripts, and write root cause + fix.

## 9. Verification

| # | Criterion (measurable) | Check |
|---|---|---|
| 1 | Four-tier custom deployment working; Web Client served by MONWEB01 | `https://monweb01.corp.example.com:1239/` |
| 2 | `upgrade_check.py` prints `UPGRADE VALIDATED: 0 problem(s)` | Saved output in change record |
| 3 | PostgreSQL accepts connections only from MON01 and MONWEB01 | `psql` from ADM01 is rejected by `pg_hba.conf` |
| 4 | Every interactive user has MFA *Configured* | *Access Management → Multi-Factor Authentication* |
| 5 | Signature package version updated offline | Intelligent Diagnostics dashboard |
| 6 | Deployment project result and forecast result recorded with dates | Notebook / Report Builder pack |
| 7 | 5/5 faults found within 60 minutes, root causes written | Answer key comparison |

## 10. Expected Output

Script outputs below are real runs on the sample files; product screens are representative.

```text
> python upgrade_check.py evidence-before.json evidence-after.json
ok    version 12.3.0.4180 -> 13.2.0.8221
ok    report 'Protected VMs' rows 6 -> 6
ok    report 'Tier 1 RPO compliance' rows 31 -> 31
FAIL  collection: VBO01 last session Failed
FAIL  analytics service on VBR01 is 12.3.0.4180, Veeam ONE is 13.2.0.8221 - upgrade it
FAIL  report 'Backup Job History' rows 140 -> 98 (drop > 10 %)
FAIL  schedule 'Protected VMs daily' missing after upgrade
UPGRADE NOT VALIDATED: 4 problem(s)

> python repo_forecast.py repo-samples.csv --add-vms 4 --vm-full-gb 120 --change-rate 0.05 --retention 14
growth_gb_per_day    16.8
threshold_gb         3600.0
extra_gb_what_if     816.0
used_pct_now         87.3
days_left            7
crosses_on           2027-01-04
verdict              ACT NOW
```

Without the what-if (`python repo_forecast.py repo-samples.csv`) the same repository has 55 days left
(`ACT WITHIN 90 DAYS`): the expansion, not organic growth, is what breaks the quarter.

## 11. Troubleshooting Scenarios

Answer key for the fault hunt.

| # | Injected fault | Symptom | Root cause and fix |
|---|---|---|---|
| 1 | `pg_hba.conf` line for MONWEB01 removed, PostgreSQL reloaded | Reports fail to render / Web Client errors; monitoring alarms still work | Reporting path uses PostgreSQL, monitoring path uses SQL Server. Restore the rule, `SELECT pg_reload_conf();` |
| 2 | Firewall on MON01 blocks TCP 2805 from VBR01 | VBR01 data stale; Analytics Service shows connection errors | Analytics Service sends data to MON01 on 2805; reopen the port for VBR01 only |
| 3 | PTR record of MON01 deleted | Analytics Service repair fails | Two-way DNS is a documented requirement; recreate PTR |
| 4 | Test user removed from TOTP, MFA reset not done | User locked out at login | Administrator resets MFA for the user; user re-enrols in the Web Client |
| 5 | Report schedule recipient changed to a non-existent domain | *View delivery results* shows failure; drop folder empty | Fix recipients; add a "silence" check (daily report expected) to catch it next time |

Extra challenge: SQL01 data disk at 98 % — explain the effect on monitoring (SQL Server) versus reporting (PostgreSQL), and why Express edition (10 GB) would have hit this earlier.

## 12. Final Solution

- Custom deployment: MON01 (Server), MONWEB01 (Web Services), SQL01 (monitoring DB), PGS01 (reporting DB, restricted `pg_hba.conf`).
- Upgraded to v13 with validated evidence ([upgrade_check.py](scripts/upgrade_check.py) output `UPGRADE VALIDATED`); Analytics Service upgraded on VBR01.
- MFA for all interactive users; scoped Backup Administrators role; documented Veeam Intelligence policy; offline signature import procedure.
- Capacity recommendation combining the deployment project and [repo_forecast.py](scripts/repo_forecast.py), delivered in the branded monthly pack.

## 13. Lessons Learned

- In v13 the reporting path (PostgreSQL) and the monitoring path (SQL Server) fail independently — troubleshoot them separately.
- An upgrade is "done" when the evidence says so: collection, history, alarms and schedules, compared before/after.
- MFA belongs on every console login; SSO users get MFA from the identity provider, not from Veeam ONE.
- Two independent capacity answers (compute and backup storage) are more convincing than one perfect-looking report.

## 14. Cleanup and Reset

1. Remove injected faults (firewall rule, PTR, `pg_hba.conf`, schedule recipients) if not done during the hunt.
2. Reset MFA for test users or delete them; remove the scoped role.
3. Delete the deployment project `Q1 ERP expansion` and the test report schedules.
4. If you rebuild later: keep the SQL backup and a `pg_dump` of the reporting database; revert MON01/MONWEB01 checkpoints only together with the databases.
