# Lab 08-03 — Orchestrated DR Drill: Custom Scripts, Scheduled Tests, Failover–Failback–Commit with Measured RTO and RPO, Report Templates and Clean Room

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Scale, Automate, Secure*, Veeam Recovery Orchestrator 13).

| Item | Value |
|---|---|
| Lab ID | `vro-lab-08-03-dr-drill-custom-scripts-and-clean-room` |
| Track / Module | Veeam — [08 Veeam Recovery Orchestrator](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — real failover and failback, extensions, delegation, clean room, fault hunt with an answer key |
| Difficulty | Expert |
| Estimated time | 420 minutes |
| Platforms | VMware Workstation (nested ESXi), Hyper-V (nested), GNS3 (via tools/gns3_lab.py) |
| Requirements | Lab 08-02 completed; VBR01 at HQ with the Orchestrator agent; Microsoft Word on ADM01 (optional); RSAT DNS tools on VBRDR01; Python 3; evaluation or NFR licence |
| Exam mapping | VMCE+ 3.1–3.7 (Orchestrator course content blocks — course outline, not exam objectives) |
| Validation status | Static review — product steps not executed. `rto_evidence.py` was run on `drill-sample.csv` (Python 3.13) and its output below is real; `Update-DrDnsRecord.ps1` was reviewed by reading only |

## 1. Objective

- Extend a plan with a **PowerShell Custom Script** step fed by **parameter variables** (`%source_vm_name%`, `%target_vm_ip%`, `%plan_test_mode%`) that behaves safely during tests, failover and failback.
- Use **Veeam Job Actions** and step options (*Critical*, *Run During a DataLab Test*, *Run During Undo and Failback*, timeout, retries).
- **Schedule** weekly DataLab tests with a malware check and understand how RTO limits test duration.
- **Clone and customise** a report template with dynamic variables; delegate operation of the plan to a scope.
- Run a real **failover**, measure **achieved RTO and RPO** from evidence, **fail back** and **commit**; fail over a second plan through the **Clean Room** role while the production VBR server is down.
- Produce an audit pack (Plan Definition, Readiness, DataLab Test, Execution and Audit reports).

## 2. Scenario

The board wants proof, not promises: once a quarter the ERP service must really run from the DR site for one business
day and come back, with numbers. Users reach ERP by DNS name, so DNS must follow the machines. Security also asks you
to show that if ransomware takes out the HQ backup server, the DR site can still recover from its own backup server.
You run the drill end to end and hand over the evidence.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| RTR01 | WAN router HQ ↔ DR | Ubuntu Server 24.04 with IP forwarding | 1 / 1 GB | 1 |
| VRO01 | Orchestrator | Windows Server 2025 + Orchestrator 13 | 4 / 16 GB | 1 |
| VCSA01 | vCenter | vCenter Server Appliance 8 (tiny) | 2 / 14 GB | 1 |
| ESX01 / ESX02 | HQ / DR ESXi hosts | Nested ESXi 8 | 8 / 32 GB each | 2 |
| VBR01 | HQ backup server, replica job `RJ-ERP-HQ` (clean room scenario) | Windows Server 2025 + VBR v13 + agent | 4 / 8 GB | 1 |
| VBRDR01 | DR backup server, `RJ-ERP`, Clean Room role, RSAT DNS | Windows Server 2025 + VBR v13 + agent | 4 / 8 GB | 1 |
| DC01 | AD DS, DNS zone `corp.example.com` | Windows Server 2025 | 2 / 4 GB | 1 |
| ADM01 | Browser, Word, Python | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW, DR-SW | Site segments | Virtual switches / port groups | — | 2 |

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["HQ 10.0.100.0/24"]
        DC01["DC01 .10 DNS"]
        VBR01["VBR01 .40<br/>RJ-ERP-HQ (clean room test)"]
        VRO01["VRO01 .66"]
        VCSA01["VCSA01 .67"]
        ESX01["ESX01 .68<br/>DB01 APP01 WEB01 WEB02"]
        ADM01["ADM01 .30"]
    end
    subgraph DR["DR 10.1.100.0/24"]
        VBRDR01["VBRDR01 .40<br/>RJ-ERP, Clean Room role<br/>Update-DrDnsRecord.ps1"]
        ESX02["ESX02 .68<br/>replicas 10.1.100.51/.70/.71/.72"]
    end
    RTR01["RTR01"]
    HQ --- RTR01 --- DR
    VRO01 -- "8888" --> VBR01
    VRO01 -- "8888" --> VBRDR01
    VBRDR01 -- "DNS RPC (DnsAdmins)" --> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| RTR01 | eth0 / eth1 | 10.0.100.1/24 / 10.1.100.1/24 | — | — |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 | Ethernet | 10.0.100.51/24 → replica 10.1.100.51/24 | 10.0.100.1 / 10.1.100.1 | 10.0.100.10 |
| VRO01 | Ethernet | 10.0.100.66/24 | 10.0.100.1 | 10.0.100.10 |
| VCSA01 / ESX01 | Ethernet / vmk0 | 10.0.100.67/24 / 10.0.100.68/24 | 10.0.100.1 | 10.0.100.10 |
| DB01 | Ethernet | 10.0.100.70/24 → replica 10.1.100.70/24 | 10.0.100.1 / 10.1.100.1 | 10.0.100.10 |
| WEB01 / WEB02 | Ethernet | 10.0.100.71–72/24 → replicas 10.1.100.71–72/24 | 10.0.100.1 / 10.1.100.1 | 10.0.100.10 |
| VBRDR01 / ESX02 | Ethernet / vmk0 | 10.1.100.40/24 / 10.1.100.68/24 | 10.1.100.1 | 10.0.100.10 |

## 6. VLAN Table

| Network | Use |
|---|---|
| `PG-HQ` (untagged) | HQ production |
| `PG-DR` (untagged) | DR production after failover |
| `VL-DR isolated` | DataLab tests (from lab 08-02) |

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Update-DrDnsRecord.ps1](scripts/Update-DrDnsRecord.ps1) | VBRDR01 (Custom Script step) | Moves the A record to the recovered machine; no change in DataLab tests; `-WhatIf`; exit 1 on failure |
| [scripts/rto_evidence.py](scripts/rto_evidence.py) | ADM01 | Achieved RTO/RPO, group durations, slowest steps, failed critical steps from execution-report timings; exit 1 if the drill fails |
| [scripts/drill-sample.csv](scripts/drill-sample.csv) | — | Example step timings of one failover |

## 8. Implementation Steps

### Part A — Custom script and job actions (topics 3.5, 3.7)

1. On DC01 add `CORP\svc-vro-dns` to **DnsAdmins** (password typed at the prompt). Install RSAT DNS tools on VBRDR01.
   Test by hand: `.\Update-DrDnsRecord.ps1 -VmName APP01 -TargetIp 10.1.100.51 -WhatIf`.
2. Orchestrator *Administration → Plan Steps → Add*: `Update DR DNS`, upload the script. Parameters: `VmName` =
   `%source_vm_name%`, `TargetIp` = `%target_vm_ip%`, `TestMode` = `%plan_test_mode%`. Common parameters:
   execution location **Veeam Backup server**, Windows credentials `svc-vro-dns` (add them to scope `ERP`),
   **Critical = Yes**, timeout 120 s, retries 2, *Run During a DataLab Test* = Yes (the script itself skips the change),
   *Run During Undo and Failback* = Yes.
3. Disable the plan, add `Update DR DNS` to each machine of ERP-APP and ERP-WEB **after** their verification steps
   (DB01 is reached by the app tier through its own DNS name — add it to DB01 as well). Keep the Pre-plan *Veeam Job
   Actions → stop RJ-ERP* and add a Post-plan *Veeam Job Actions → start* a DR-side backup job `BJ-ERP-DR` so failed-over
   machines are protected (alternative: group reprotect from lab 08-02).
4. Enable the plan, run the readiness check (expect 0 errors).

### Part B — Scheduled testing, report template, delegation (topics 3.1, 3.6, 3.7)

5. *DataLabs → Test Schedules → New*: weekly Sunday 02:00, DataLab `VL-DR`, lab group `DC-LAB`, plan
   `ERP - replica failover`, **check restore points for malware**. Note: the test lasts as long as the plan **RTO**
   (60 min) and blocks other tests in that DataLab meanwhile.
6. *Reporting → Templates*: clone the default template as `Corp DR Template` (scope `ERP`), **Edit in Word**, add your
   header with Rich Text Content Controls `~PlanName`, `~SiteScopeName`, `~TargetRTO`, `~TargetRPO`, `~PlanContactName`.
   Select it as the plan's report template; generate a Plan Definition report and check the variables are filled.
7. Create scope `ERP-NIGHT` for the night operators: Plan Operator only, with plan access to `ERP - replica failover`
   only. Verify an operator can run checks/tests and run the enabled plan but cannot edit it.

### Part C — The drill: failover, evidence, failback, commit (topics 3.3, 3.4, 3.6)

8. Record the incident time (`--incident`) and the time of the replica restore point that will be used
   (`--restore-point`, from VBR replica properties). As Plan Operator click **Run** at `--declared` time; choose the
   latest restore point; retype your password.
9. Watch: Pre-plan stop RJ-ERP → DB01 → APP01 → WEB01/02 in parallel → DNS updates → Post-plan. From ADM01:
   `Resolve-DnsName app01.corp.example.com` returns 10.1.100.51; the ERP health page answers through the DR site.
10. Export the Plan Execution report, copy step start/end/result rows to `drill.csv` (columns as in the sample) and
    run `python rto_evidence.py drill.csv --rto 60 --rpo 60 --incident ... --restore-point ... --declared ...`.
11. After the "business day": **Failback** to the original location (the script's undo/failback run moves DNS back —
    verify), test the application at HQ, then **Commit failback**. Note the plan state after commit; resume RJ-ERP.

### Part D — Clean room failover (topic 3.5)

12. Make sure the **Clean Room** role is on **VBRDR01** (*Infrastructure → Veeam Data Platform → Assign Clean Room
    role*; lab 08-01 gave it to VBR01 by default). Create a small replica plan `HQ-tools - replica` over job
    `RJ-ERP-HQ` (owned by VBR01, replicating a test VM to ESX02).
13. Shut down VBR01 (simulated ransomware on the HQ backup server). Run `HQ-tools - replica`. Observe that Orchestrator
    switches to VBRDR01, **rescans the replica** to add it to the VBRDR01 configuration database, and completes the
    failover. Then undo failover, start VBR01 and resynchronise.

### Part E — Audit pack and fault hunt

14. Generate the **Plan Audit** report and collect: Plan Definition (custom template), Readiness Check, DataLab Test
    (from the scheduled run), Plan Execution, `rto_evidence.py` output. Store them with the change record.
15. Apply faults A–E (section 11) one at a time; record symptom, root cause and fix time.

## 9. Verification

| # | Criterion (measurable) | Check |
|---|---|---|
| 1 | DNS step: no change in DataLab test, record = 10.1.100.x after failover, = 10.0.100.x after failback | `Resolve-DnsName` + step log |
| 2 | Scheduled test exists; next run date shown; malware check on | *DataLabs → Test Schedules* |
| 3 | Report shows custom header with plan name, scope, RTO/RPO filled | Plan Definition report |
| 4 | Night operator can run but not edit the plan | Log on as operator |
| 5 | `rto_evidence.py` prints DRILL PASSED (RTO ≤ 60, RPO ≤ 60, no failed critical step) | Script output |
| 6 | Failback committed; RJ-ERP enabled and its next run succeeds | VBR job history |
| 7 | Clean room failover completed with VBR01 offline | Execution report shows VBRDR01 |
| 8 | 5/5 faults diagnosed with root cause | Notebook vs answer key |

## 10. Expected Output

Real run on the sample timings:

```text
> python rto_evidence.py drill-sample.csv --rto 60 --rpo 60 --incident "2026-12-30 09:00:00" --restore-point "2026-12-30 08:15:00" --declared "2026-12-30 09:12:00"
plan(s): ERP - replica failover
achieved RTO 28.3 min / target 60.0 min -> MET
achieved RPO 45.0 min / target 60.0 min -> MET
group durations (min): Pre-plan steps 1.2, Database 10.7, Application 8.8, Web 6.1, Post-plan steps 1.1
slowest steps: DB01 Process Replica VM 5.5 min; WEB02 Process Replica VM 4.9 min; APP01 Process Replica VM 4.7 min; WEB01 Process Replica VM 4.3 min; DB01 Check VM Heartbeat 3.3 min
warnings: 1; failed critical steps: none
DRILL PASSED
```

With `--rto 25 --rpo 30` the same data prints `MISSED` twice and `DRILL FAILED` (exit code 1); a critical step with
result `Error` also fails the drill. Representative custom script output in the step log:

```text
[Failover] APP01.corp.example.com currently 10.0.100.51; target 10.1.100.51
Updated: APP01.corp.example.com 10.0.100.51 -> 10.1.100.51 (TTL 300 s). Keep '10.0.100.51' for failback.
```

## 11. Troubleshooting Scenarios

| Fault | Break it | Symptoms | Answer key |
|---|---|---|---|
| A — DNS step halts the plan | Remove `svc-vro-dns` from DnsAdmins | Critical custom script fails after retries → plan HALTED | Restore the right; decide whether DNS is really critical; *Retry* or continue from the halted plan |
| B — Production DNS changed during a test | Map `TestMode` to a constant `False` instead of `%plan_test_mode%` | After the weekly test, users resolve APP01 to a lab address | The script relies on the variable; fix the mapping, restore the record, rerun a test and check no change |
| C — Scheduled test stops early / cannot be scheduled | Set plan RTO to 10 min; add a second schedule in the same DataLab during the first | Test ends at 10 min; second schedule rejected | Test duration = RTO (max RTO for several plans); DataLab busy until it ends |
| D — Script cannot run in-guest | Change execution location to *in-guest* for a Linux test VM | Step fails | In-guest scripts need Windows guests (and not Hyper-V restores); run on the VBR or Orchestrator server |
| E — Clean room failover fails | Leave the Clean Room role on VBR01, then shut VBR01 down | Plan cannot reach a backup server for the replica | Assign the Clean Room role to the remote server **before** the incident |

## 12. Final Solution

- Plan `ERP - replica failover`: Pre-plan stop RJ-ERP; DB → APP → WEB (parallel 2); `Update DR DNS` (critical, test-aware); Post-plan start `BJ-ERP-DR`; custom report template; ENABLED, VERIFIED.
- Weekly scheduled DataLab test with malware check; night-operator scope; audit pack archived.
- Drill evidence: achieved RTO and RPO inside targets; failback committed; replication resumed.
- Clean Room role on VBRDR01; clean room replica failover proven with VBR01 offline.

## 13. Lessons Learned

- Every script in a plan must know whether it runs in a test, a failover or a failback — `%plan_test_mode%` makes that possible.
- RTO is measured from the declaration, not from the first step; RPO from the incident back to the restore point used.
- Failback is not finished until it is committed; undo is your safety net until then.
- The Clean Room role must be planned before the incident — it is useless if it still sits on the server that was lost.

## 14. Cleanup and Reset

1. If anything is still failed over: fail back and commit (or undo failover) for both plans; check RJ-ERP and RJ-ERP-HQ run.
2. Check DNS records of DB01, APP01, WEB01, WEB02 point to 10.0.100.x; remove `svc-vro-dns` from DnsAdmins if not kept.
3. Delete the test schedule, the `ERP-NIGHT` scope and `HQ-tools - replica` if you will not keep them; restore fault changes.
4. To remove the whole module environment: uninstall agents from VBR01/VBRDR01, uninstall Orchestrator, delete the virtual lab and replicas, release evaluation licences.
