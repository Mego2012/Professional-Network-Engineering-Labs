# Lab 07-02 — Veeam ONE Alarms, Business View and Dashboards: CSV Categorisation, Owner Routing, Suppression, Ticketing Script, Remediation and Shared Dashboards

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Monitor, Manage, Analyze*, Veeam ONE v13).

| Item | Value |
|---|---|
| Lab ID | `vone-lab-07-02-alarms-business-view-and-dashboards` |
| Track / Module | Veeam — [07 Veeam ONE: Monitoring, Alarms, Business View and Reporting](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — design decisions, injected faults with an answer key |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | MON01 from lab 07-01 with a 30-day evaluation or NFR licence; VBR01 with the Analytics Service; Python 3 on MON01; optional VBO01; lab SMTP relay |
| Exam mapping | VMCE+ 2.1–2.12 (Veeam ONE course content blocks — course outline, not exam objectives) |
| Validation status | Static review — product steps not executed. `bv_csv.py` and `alarm_ticket.py` were run with the sample data in `scripts/` (Python 3.13 on Linux; script outputs below are real) |

## 1. Objective

- Build a **Business View** model (SLA tier, application) from an inventory file with a validated CSV, set **group owners**, and hide/exclude what should not be categorised.
- Create alarms with linked rules, **assignment and exclusions**, routing to the **Business View group owner**, and **suppression** during backup activity and a maintenance schedule.
- Send alarm events into a lab ticket queue with the **Run script** notification, with de-duplication and owner routing.
- Use a **remediation action** with manual approval and explain when automatic resolution is acceptable.
- Design alarms for a **VMware Cloud Director** tenant and for **Veeam Backup for Microsoft 365** jobs.
- Build a tier **dashboard** from widgets, **share** it and a **Report Builder** pack safely; meet measurable criteria and fix injected faults.

## 2. Scenario

After lab 07-01 everyone gets the same alarm mail. Application owners ignore it because 90 % is not theirs, and the
on-call engineer is woken every night by CPU alarms caused by the backup window. Management wants a dashboard per SLA
tier. Your design must deliver: (1) each alarm reaches the owner of the affected service, (2) zero host-CPU alarms
caused by backup activity, (3) one ticket per incident instead of one per trigger, (4) a Tier 1 dashboard that
executives can open without a Veeam ONE login of their own being created for each.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| MON01 | Veeam ONE all-in-one + ticket spool | Windows Server 2025 + Veeam ONE v13 + Python 3 | 4 / 16 GB | 1 |
| VBR01 | Backup server | Windows Server 2025 + VBR v13 | 4 / 8 GB | 1 |
| HV01 | Hyper-V: APP01, FS01, DB01, WEB01 | Windows Server 2025 Datacenter evaluation | 8 / 32 GB | 1 |
| VBO01 | VB365 (optional) | Windows Server 2025 + VB365 Community Edition | 4 / 8 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| ADM01 | Browser, Client | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        MON01["MON01 10.0.100.42<br/>Veeam ONE + alarm_ticket.py<br/>C:\\VeeamONE\\tickets"]
        VBR01["VBR01 10.0.100.40"]
        HV01["HV01 10.0.100.41<br/>APP01 .51 / FS01 .52<br/>DB01 .70 / WEB01 .71"]
        VBO01["VBO01 10.0.100.65"]
        ADM01["ADM01 10.0.100.30"]
        DC01["DC01 10.0.100.10"]
    end
    VBR01 --> MON01
    HV01 --> MON01
    VBO01 --> MON01
    MON01 -- "email to BV group owners" --> ADM01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| MON01 | Ethernet | 10.0.100.42/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 (VM) | Ethernet | 10.0.100.51/24 | 10.0.100.1 | 10.0.100.10 |
| FS01 (VM) | Ethernet | 10.0.100.52/24 | 10.0.100.1 | 10.0.100.10 |
| VBO01 | Ethernet | 10.0.100.65/24 | 10.0.100.1 | 10.0.100.10 |
| DB01 (VM) | Ethernet | 10.0.100.70/24 | 10.0.100.1 | 10.0.100.10 |
| WEB01 (VM) | Ethernet | 10.0.100.71/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/bv_csv.py](scripts/bv_csv.py) | MON01 / ADM01 | Builds a Business View CSV from an inventory and JSON rules; validates any Business View CSV (mandatory columns, ObjectType values, duplicates, contradictory exclusions) |
| [scripts/inventory-sample.csv](scripts/inventory-sample.csv) | — | Example inventory (Hyper-V VM IDs are placeholders — export your own) |
| [scripts/rules-sample.json](scripts/rules-sample.json) | — | Example rules: SLA tier and application, exclusion of templates |
| [scripts/alarm_ticket.py](scripts/alarm_ticket.py) | MON01 | Target of the alarm *Run script* notification: opens, de-duplicates, routes and closes JSON tickets in a spool folder |

## 8. Implementation Steps

### Part A — Business View from a validated CSV (topic 2.4)

1. On HV01 export the real VM IDs: `Get-VM | Select-Object Name, Id | Export-Csv C:\Lab\vms.csv -NoTypeInformation`.
   Build `inventory.csv` with the columns of `inventory-sample.csv` (`Server` = the Hyper-V host or cluster name as
   connected in Veeam ONE, `ObjectType` = `HvVirtualMachine`, `MoRef` = the VM Id).
2. Adapt `rules-sample.json` to your names and run
   `python bv_csv.py build --inventory inventory.csv --rules rules.json --out C:\VeeamONE\bv.csv`.
   The script refuses unknown object types and duplicate objects; fix and rerun until it prints no PROBLEM line.
3. Veeam ONE Client → *Settings → Server Settings → Business View* → **Import categorization model from CSV file
   once** → `C:\VeeamONE\bv.csv`. Confirm categories *SLA Tier* and *Application* appear.
4. In the Business View inventory set an **owner email** on each *Application* group (ERP →
   `erp-owners@corp.example.com`, Web portal → `web-team@corp.example.com`, File services → `files-team@corp.example.com`).
   Add a **global exclusion rule** for VMs whose name ends with `-tmpl` and enable *Hide ungrouped objects*.
5. Explain in your notes why you used *import once* (static) and when you would switch to *From CSV file*
   synchronisation with a pre-import script instead — and why you cannot also sync vCenter tags/SCVMM properties.

### Part B — Alarms with routing and suppression (topics 2.3, 2.5)

6. Clone the predefined VM guest disk space alarm (or create a **VM** alarm) *BV - Guest disk low*: rule on guest disk
   free space (Warning < 15 %, Error < 8 %), **assigned to Business View → Application** (all groups), **excluded**
   WEB01 (it has its own web-team alarm). Notification: **Send email to Business View group owner** on *Errors and warnings*.
7. Open the Hyper-V **host CPU usage** alarm. Add **suppression during Veeam Backup activity** (works because VBR01 is
   connected) and a **schedule** suppression every Sunday 01:00–04:00 (patching window).
8. Create a **backup job** alarm *BV - Tier 1 job failed* assigned to the backup jobs that protect Tier 1 VMs, with two
   linked rules (job state = Failed **OR** job state = Warning for 2 consecutive sessions — use the rule options your
   build offers) and two notifications: email to `backup-team@corp.example.com` and **Run script**:
   `C:\Python313\python.exe C:\VeeamONE\alarm_ticket.py --spool C:\VeeamONE\tickets --route "ERP=erp-owners" "%1" "%2" "%3" "%4" "%5" "%6" "%7"`.
   Copy the script to `C:\VeeamONE\` and give the Veeam ONE service account read/execute there and modify on `tickets`.

### Part C — Remediation, VCD and VB365 alarm design (topics 2.3, 2.6, 2.7)

9. Open the remediation list for out-of-the-box backup alarms (*Remediation Actions* appendix of the user guide) and
   pick one with a predefined action that applies to your lab. Keep **Resolution type = Manual**, trigger the
   condition, then approve the action in the alarm (*Remediate*). Record the alarm state after success (Acknowledged).
10. Write a one-paragraph rule for when you would allow **Automatic** remediation (idempotent, low-risk, reversible).
11. **VCD design (paper):** for tenant `Org-ACME` write three alarms (Organization VDC storage usage > 85 %, vApp
    powered off unexpectedly, VM heartbeat lost) with assignment at the org VDC, notification to the tenant contact,
    and how **restricted access** lets the tenant see only its objects in a published dashboard.
12. **VB365 (if VBO01 exists):** enable/assign the VB365 *job state* and *repository free space* alarms; route to
    `m365-team@corp.example.com`. Disconnect VBO01's network for 15 minutes and observe the connection alarm.

### Part D — Dashboards, sharing and reporting techniques (topics 2.8–2.11)

13. Web Client → *Dashboards* → create `Tier 1 - Protection`: widgets from the VBR widget pack (job status, RPO,
    protected/unprotected VMs) with **scope = Business View group Tier 1**; add a Hyper-V widget (top VMs by CPU)
    with the same scope. Set preview colour and layout.
14. **Share:** enable **Direct link access**, copy the link, test it from ADM01, then **Reset Link** and prove the
    old link stops working. Decide whether *Public access* is acceptable for this dashboard and justify it.
15. Save three reports to **My Reports** (protected VMs for Tier 1, job history, repository capacity), run **Report
    Builder** to merge them into one "Tier 1 monthly pack", and **schedule** it monthly as PDF to the auditors' address.
16. In *Configuration → Reporting* confirm branding from lab 07-01 is applied in the scheduled PDF.

### Part E — Measure

17. Trigger each case once: fill APP01's disk (Tier 1, ERP), fail the Tier 1 job (rename APP01 temporarily as in lab
    06-02), start a backup of DB01 while watching HV01 CPU. Then run
    `python alarm_ticket.py --spool C:\VeeamONE\tickets --summary`.

## 9. Verification

| # | Criterion (measurable) | Check |
|---|---|---|
| 1 | `bv_csv.py validate` reports 0 problems for the imported file | Script output |
| 2 | Every VM except templates sits in one *SLA Tier* and one *Application* group | Business View tree; *Uncategorized* hidden |
| 3 | Disk alarm for APP01 reaches **only** `erp-owners@` | Drop folder: recipient list |
| 4 | **0** host CPU alarms during the DB01 backup | Alarm history for HV01 during the job window |
| 5 | Repeated job failure within 60 min = **1** ticket with `count ≥ 2`; resolution closes it | `--summary` output |
| 6 | Remediation approved and alarm becomes *Acknowledged* | Alarm details |
| 7 | Old direct link returns an error after *Reset Link* | Browser on ADM01 |
| 8 | Monthly Report Builder PDF delivered with the custom header | *View delivery results* |

## 10. Expected Output

Script outputs below were produced with the sample files in `scripts/`; Veeam ONE screens are representative.

```text
> python bv_csv.py build --inventory inventory-sample.csv --rules rules-sample.json --out bv.csv
wrote bv.csv - 6 objects, categories: {"SLA Tier": {"Tier 1 (RPO 1 h)": 2, "Tier 2 (RPO 24 h)": 2, "Excluded": 1, "(ungrouped)": 1}, "Application": {"ERP": 2, "File services": 1, "Web portal": 1, "Excluded": 1, "(ungrouped)": 1}}

> python alarm_ticket.py --spool tickets --route "ERP$=erp-owners" "Backup job state" "APP01-ERP" "Job BJ-ERP failed" "2026-12-30 02:10:00" Warning Resolved 42
{"action": "opened", "key": "backup_job_state_app01_erp", "queue": "erp-owners", "count": 1}
> (same alarm again at 02:40, status Error)
{"action": "updated", "key": "backup_job_state_app01_erp", "queue": "erp-owners", "count": 2}
> (status Resolved at 03:40)
{"action": "closed", "key": "backup_job_state_app01_erp", "queue": "erp-owners", "count": 2}
```

The `(ungrouped)` object in the sample is the host HV01 — the rules only classify VMs, which is intended.

## 11. Troubleshooting Scenarios

Inject each fault, record symptoms, then compare with the answer key.

### Fault A — CSV import silently skips half the VMs

- **Break it:** in `bv.csv` change `HvVirtualMachine` to `VirtualMachine` for two rows (vSphere type on a Hyper-V VM) and import again.
- **Symptoms:** those VMs stay uncategorised.
- **Answer key:** ObjectType must match the platform (`HvVirtualMachine` for Hyper-V VMs) and MoRef must be the VM Id. Run `bv_csv.py validate` before every import; for type/ID mismatches, compare with *Export current categorization model*.

### Fault B — Real outage hidden by suppression

- **Break it:** set the host CPU alarm's schedule suppression to every day 00:00–23:59.
- **Symptoms:** a genuinely overloaded host never alarms.
- **Answer key:** suppression must be narrow (backup activity, named windows). If the condition persists after the window, Veeam ONE fires the alarm — but a 24 h window never ends. Remove it; use *Veeam Backup activity* instead.

### Fault C — Run script does nothing

- **Break it:** move `alarm_ticket.py` to your own profile folder and update the path.
- **Symptoms:** email arrives, no ticket; alarm action history shows the script failing.
- **Answer key:** the script runs **on the Veeam ONE server under the Veeam ONE service account**; the file must be in a location that account can read and execute, and the spool folder must be writable by it.

### Fault D — Business View categories disappear after a "harmless" change

- **Break it:** switch the categorisation source to *From vCenter Server and SCVMM*, then back.
- **Symptoms:** imported categories and owners are gone.
- **Answer key:** switching sources deletes previously imported categories; only one sync source can be active. Re-import the CSV and re-enter owners (keep `bv.csv` and the owner list in version control).

## 12. Final Solution

- Business View: *SLA Tier* and *Application* from `bv.csv` (validated), owners per application group, template exclusion, ungrouped hidden.
- Alarms: *BV - Guest disk low* → BV group owner; host CPU suppressed during backup activity and Sunday 01:00–04:00; *BV - Tier 1 job failed* → email + [alarm_ticket.py](scripts/alarm_ticket.py) spool with 60-minute de-duplication.
- One manual remediation action approved; written policy for automatic remediation.
- Paper design: three VCD tenant alarms with restricted access; VB365 job and repository alarms (if VBO01).
- Dashboard *Tier 1 - Protection* shared by direct link (reset tested); monthly Report Builder pack with branding.

## 13. Lessons Learned

- Business View turns infrastructure alarms into business alarms: routing to the group owner is what makes people read them.
- Suppression is a scalpel: tie it to backup activity or a named window, never to "always".
- A ticket per incident (de-duplicated) beats a mail per trigger; scripts run as the Veeam ONE service account on the Veeam ONE server.
- Sharing links are credentials: reset them when people leave, and do not make sensitive dashboards public.

## 14. Cleanup and Reset

1. Keep Business View, alarms and the dashboard for lab 07-03, or delete them in Alarm Management / Dashboards.
2. Restore APP01's name and delete the disk filler file; reconnect VBO01's network.
3. Remove the daily/monthly schedules or point them to the drop folder; reset the dashboard direct link.
4. Delete `C:\VeeamONE\tickets\*.json` when you no longer need the evidence.
