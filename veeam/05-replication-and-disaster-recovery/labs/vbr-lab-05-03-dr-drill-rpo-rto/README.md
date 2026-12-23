# Lab 05-03 — DR Drill with Measured RPO and RTO: Planned Migration, Unplanned Site Loss, Failover Plan, DNS Cut-over, Failback and a Written CDP Decision

**Scope:** Exam — VMCE+ (VBR v13). Builds on the two-site lab 05-01; works on v12 as well.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-05-03-dr-drill-rpo-rto` |
| Track / Module | Veeam — [05 Replication and Disaster Recovery](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — timed two-site drill with fault injection and an evidence report |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | The two-site lab 05-01 with `RJ-HQ-TO-DR` and `FP-HQ`; VBR v13 (Community Edition within limits or the free 30-day trial); Windows Server evaluation (180-day, free); Ubuntu Server 24.04 (free); ~48 GB RAM |
| Exam mapping | VMCE+ 1.7 Replication capabilities; 1.8 Backups vs replicas vs CDP; 1.1 Data protection strategy |
| Validation status | Static review — scripts checked with the PowerShell parser only; not executed |

## 1. Objective

- Run a **planned failover** (maintenance/migration) and prove zero data loss with marker files.
- Run an **unplanned failover** of the whole HQ site with failover plan `FP-HQ`, cut over DNS, and measure **RPO** (data lost) and **RTO** (service down) with independent probes.
- Keep the DR workloads **protected** while running at DR, then **fail back** and **commit failback**.
- Diagnose three injected faults typical of real DR tests.
- Write a decision: where would **CDP** (vSphere) or **Veeam Recovery Orchestrator** change the measured numbers, and at what cost.

## 2. Scenario

The auditors want evidence that APP01 (RTO 30 min, RPO 30 min) and FS01 (RTO 60 min, RPO 60 min) can run at the DR
site. You run two exercises on the lab 05-01 topology: a planned weekend migration to DR and back, and an unannounced
"HQ power loss". Every number in your report must come from a log, not from memory.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| RTR01 | Router HQ ↔ DR (WAN simulator, can "cut" HQ) | Ubuntu Server 24.04 | 1 / 1 GB | 1 |
| HV01 | HQ Hyper-V host (APP01, FS01) | Windows Server 2025 Datacenter | 4 / 12 GB | 1 |
| DC01 | HQ DC/DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| VBRDR01 | DR backup server owning replication; runs the probes | Windows Server 2025 + VBR v13 | 4 / 8 GB | 1 |
| HV02 | DR Hyper-V host (replicas) | Windows Server 2025 Datacenter | 4 / 12 GB | 1 |
| DC04 | DR DC/DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| LAB-SW, DR-SW | HQ and DR segments | Hyper-V private switches | — | 2 |

Same images and licences as lab 05-01. No additional software.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["HQ — LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        HV01["HV01 10.0.100.41<br/>APP01 .51, FS01 .52"]
    end
    subgraph DR["DR — DR-SW 10.1.100.0/24"]
        DC04["DC04 10.1.100.10<br/>DNS"]
        VBRDR["VBRDR01 10.1.100.40<br/>RJ-HQ-TO-DR, FP-HQ<br/>probes"]
        HV02["HV02 10.1.100.41<br/>APP01_replica → .1.100.51<br/>FS01_replica → .1.100.52"]
    end
    RTR01["RTR01<br/>10.0.100.1 / 10.1.100.1<br/>'site loss' = eth0 down"]
    HV01 == "replication every 30 min" ==> HV02
    HQ --- RTR01 --- DR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 (production) | IPv4 after failover | DNS |
|---|---|---|---|---|
| RTR01 | eth0 / eth1 | 10.0.100.1/24 / 10.1.100.1/24 | — | — |
| DC01 | Ethernet | 10.0.100.10/24 | — | 127.0.0.1 |
| HV01 | Ethernet | 10.0.100.41/24 | — | 10.0.100.10 |
| APP01 | Ethernet | 10.0.100.51/24 | 10.1.100.51/24 (re-IP) | 10.1.100.10, 10.0.100.10 |
| FS01 | Ethernet | 10.0.100.52/24 | 10.1.100.52/24 (re-IP) | 10.1.100.10, 10.0.100.10 |
| DC04 | Ethernet | 10.1.100.10/24 | — | 127.0.0.1 |
| VBRDR01 | Ethernet | 10.1.100.40/24 | — | 10.1.100.10 |
| HV02 | Ethernet | 10.1.100.41/24 | — | 10.1.100.10 |

## 6. VLAN Table

Not applicable — the two sites are separate untagged segments routed by RTR01 (see lab 05-01).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Watch-ServiceAvailability.ps1](scripts/Watch-ServiceAvailability.ps1) | VBRDR01 | Probes `app01:3389` and `fs01:445` by **DNS name** every 5 s, logs transitions, reports outage minutes vs RTO |
| [../vbr-lab-05-01-hyperv-replication-failover/scripts/Update-DrDnsRecord.ps1](../vbr-lab-05-01-hyperv-replication-failover/scripts/Update-DrDnsRecord.ps1) | DC04 | DNS cut-over to DR addresses and back |
| [../vbr-lab-05-01-hyperv-replication-failover/scripts/Get-VbrReplicaStatus.ps1](../vbr-lab-05-01-hyperv-replication-failover/scripts/Get-VbrReplicaStatus.ps1) | VBRDR01 | Replica points and RPO from the Veeam side |
| [../vbr-lab-05-02-replication-basics-and-protection-tiers/scripts/Measure-HvReplicaPoints.ps1](../vbr-lab-05-02-replication-basics-and-protection-tiers/scripts/Measure-HvReplicaPoints.ps1) | HV02 | Replica checkpoints and RPO from the hypervisor side |

## 8. Implementation Steps

### Part A — Preparation (not timed)

1. Confirm lab 05-01 is in its final state: `RJ-HQ-TO-DR` succeeds every 30 min, `FP-HQ` exists, replicas *Ready*.
2. Lower DNS TTL for `app01` and `fs01` to 60 s on DC01/DC04 a day before (in the lab: now) — explain why this is a
   prerequisite and not a failover step.
3. Marker files for RPO measurement: on APP01 and FS01 create a scheduled task that appends the current time to
   `C:\Marker\heartbeat.txt` every minute:

```powershell
$a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -Command "Add-Content C:\Marker\heartbeat.txt (Get-Date -Format s)"'
$t = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1)
New-Item -ItemType Directory C:\Marker -Force | Out-Null
Register-ScheduledTask -TaskName LabHeartbeat -Action $a -Trigger $t -User 'SYSTEM' -RunLevel Highest
```

4. On VBRDR01 start the probes in a separate window and leave them running for the whole lab:

```powershell
.\Watch-ServiceAvailability.ps1 -Target 'APP01-RDP=app01.corp.example.com:3389','FS01-SMB=fs01.corp.example.com:445' -DurationMinutes 240
```

### Part B — Exercise 1: planned failover (target: zero data loss, APP01 downtime ≤ 15 min)

5. *Home → Replicas → Ready → APP01 → Planned Failover* (PowerShell: `Start-VBRHvReplicaFailover -RestorePoint <point> -Planned`).
   Veeam runs an incremental sync while APP01 runs, shuts APP01 down, runs a final sync and fails over.
6. On DC04 update DNS for `app01` only:
   `.\Update-DrDnsRecord.ps1 -Direction Failover -Map @{ app01 = @('10.0.100.51', '10.1.100.51') }`.
7. Verify on the replica: the last line of `C:\Marker\heartbeat.txt` is the minute APP01 was shut down → **RPO 0**.
8. Fail back: *Replicas → Active → APP01 → Failback to production* (original VM, original host), then **Commit
   failback**; DNS back with the same `-Map` and `-Direction Failback`. Record the probe outage for APP01 for both switch-overs.

### Part C — Exercise 2: unplanned loss of HQ (targets: APP01 RTO 30 / RPO 30 min, FS01 60 / 60 min)

9. Wait for at least 10 minutes after a replication cycle (unknown to the operator in a real incident). **T0:** on
   RTR01 `sudo ip link set eth0 down` and power off HV01 (hard *Turn Off*). Note the time.
10. **Declare** (who decides, which criteria — write it in the log), then on VBRDR01 start **FP-HQ** with the newest
    points: FS01 first, 60 s delay, APP01.
11. **DNS:** `Update-DrDnsRecord.ps1 -Direction Failover` on DC04 (DC01 is gone — DC04 must hold the zone as AD-integrated).
    On VBRDR01 `Clear-DnsClientCache` (the probes use the OS resolver).
12. **Validate:** RDP to APP01 at 10.1.100.51, open `\\fs01\` shares, run `Get-VbrReplicaStatus.ps1`.
13. **Measure RPO:** last line of `heartbeat.txt` on each replica vs T0. **Measure RTO:** stop the probes after both
    services are back, then `.\Watch-ServiceAvailability.ps1 -Report -RtoMinutes 30`.
14. **Operate at DR:** while the replicas run in *Failover* state create a backup job on VBRDR01 for the two running
    replicas to a DR repository (any Windows repository on HV02's data disk is fine in the lab) and run it once — DR
    workloads must not be unprotected.
15. **Return:** bring HQ back (`ip link set eth0 up`, start HV01 — keep the old APP01/FS01 **powered off**), run
    *Failback to production* for the plan, verify, **Commit failback**, DNS `-Direction Failback`, re-enable
    `RJ-HQ-TO-DR` and run it once.

### Part D — Report and decision

16. Fill in the table and attach the CSV and logs:

| Service | Target RPO / RTO | Measured RPO | Measured RTO | Met? | Largest contributor to RTO |
|---|---|---|---|---|---|
| APP01 planned | 0 / 15 min | | | | |
| APP01 unplanned | 30 / 30 min | | | | |
| FS01 unplanned | 60 / 60 min | | | | |

17. Decision paragraph: the payment system (vSphere) needs RPO 10 s — explain why replication cannot meet it, what
    **CDP** requires (vCenter, I/O filter on ESXi, CDP proxies, bandwidth for the full write rate) and why it does not
    replace backups. Name which steps of your drill **Veeam Recovery Orchestrator** would automate or test in
    isolation (DNS step, readiness checks, test in a lab group, auto-generated reports).

## 9. Verification

| # | Criterion | Target | Check |
|---|---|---|---|
| 1 | Planned failover lost no data | RPO 0 | `heartbeat.txt` last line = shutdown minute |
| 2 | APP01 unplanned RTO / RPO | ≤ 30 / ≤ 30 min | `-Report` output; heartbeat vs T0 |
| 3 | FS01 unplanned RTO / RPO | ≤ 60 / ≤ 60 min | Same |
| 4 | DR workloads backed up while failed over | 1 successful session | VBRDR01 job history |
| 5 | Failback committed, replication running again | Replicas *Ready*, job Success | Console; `Get-VbrReplicaStatus.ps1` |
| 6 | Report table and CDP/Orchestrator decision written | — | Notebook |

## 10. Expected Output

Representative output.

```text
PS C:\Drill> .\Watch-ServiceAvailability.ps1 -Report -RtoMinutes 30

Name          : APP01-RDP
FirstDown     : 2026-12-22 14:02:11
BackUp        : 2026-12-22 14:19:47
Endpoint      : app01.corp.example.com:3389
OutageMinutes : 17.6
RtoMet        : True

Name          : FS01-SMB
FirstDown     : 2026-12-22 14:02:11
BackUp        : 2026-12-22 14:16:30
Endpoint      : fs01.corp.example.com:445
OutageMinutes : 14.3
RtoMet        : True
```

The report counts the first outage of each endpoint in the CSV; run Part B and Part C with separate `-LogPath` files.

## 11. Troubleshooting Scenarios

### Fault A — Replicas unreachable after failover

- **Break it:** before Part C remove the re-IP rule from `RJ-HQ-TO-DR` and run the job.
- **Symptoms:** replicas boot with 10.0.100.x on DR-SW; probes stay DOWN even after DNS update.
- **Diagnose:** Hyper-V console of the replica: `ipconfig`; job settings *Re-IP*.
- **Fix:** undo failover, restore the rule, run the job, fail over again — the RTO clock keeps running (record it).

### Fault B — Application starts before its dependency

- **Break it:** change `FP-HQ` order to APP01 first with 0 s delay and make APP01's test service depend on a share on FS01 (e.g. a startup script that maps `\\fs01\data`).
- **Symptoms:** APP01 boots, service fails or the mapped drive is missing; manual restart needed.
- **Fix:** restore the order and delay; add a post-failover check per tier. Lesson: failover plans encode dependencies.

### Fault C — Nobody can press "Failover"

- **Break it:** (discussion + optional) imagine the replication job owned by a backup server at HQ; or stop the Veeam services on VBRDR01 at T0.
- **Symptoms:** no console, no failover; replicas exist on HV02 but are not started.
- **Fix:** the backup server that owns replication belongs at DR (as in this lab); keep a configuration backup off-site and know the manual procedure (start the replica's latest checkpoint in Hyper-V only as last resort — it breaks the replica chain). Record the extra time this would cost.

## 12. Final Solution

- Exercise 1: APP01 planned failover and failback with RPO 0; DNS changed and reverted.
- Exercise 2: `FP-HQ` failover after simulated HQ loss, DNS cut-over on DC04, measured RPO/RTO, DR backup job for running replicas, failback committed, replication resumed.
- Evidence: availability CSV and report ([Watch-ServiceAvailability.ps1](scripts/Watch-ServiceAvailability.ps1)), heartbeat files, Veeam session logs, decision paragraph.

## 13. Lessons Learned

- **RTO is mostly people and DNS**, not the hypervisor: declaration, DNS TTL and validation dominate the clock.
- Planned failover gives zero data loss because it syncs after shutting the source down; unplanned failover loses everything since the last replication cycle.
- Measure from the client side (TCP probes by DNS name) — job "Success" is not service availability.
- Protect workloads while they run at DR and plan the failback window before you fail over.
- Second-level RPO needs CDP (vSphere) and still needs backups for history and immutability.

## 14. Cleanup and Reset

1. Make sure every replica is back in *Ready* state (no *Failover* or *Failback* pending) and `RJ-HQ-TO-DR` is enabled.
2. Disable and delete the temporary DR backup job and its backups on VBRDR01.
3. Remove the `LabHeartbeat` scheduled task and `C:\Marker` on APP01 and FS01; restore DNS TTLs.
4. Restore `FP-HQ` order/delays and the re-IP rule if you changed them in the faults; on RTR01 `sudo ip link set eth0 up`.
5. Archive `C:\Drill\05-03` with the report, then delete it from VBRDR01.
