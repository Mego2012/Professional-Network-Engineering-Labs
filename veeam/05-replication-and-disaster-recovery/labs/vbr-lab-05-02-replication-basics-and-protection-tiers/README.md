# Lab 05-02 — Replication Basics and Protection Tiers: Choose Backup, Replica or CDP per Workload, Replicate on One Site and Test Failover Safely

**Scope:** Exam — VMCE+ (VBR v13). Hyper-V replication works the same way in v12.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-05-02-replication-basics-and-protection-tiers` |
| Track / Module | Veeam — [05 Replication and Disaster Recovery](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first replication job on one site, no WAN, no re-IP |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 (Community Edition or the free 30-day trial); labs 01-01 and 03-01 objects; HV03 on Windows Server Datacenter evaluation (180-day, free) — details in section 3 |
| Exam mapping | VMCE+ 1.7 Replication capabilities; 1.8 Backups vs replicas vs CDP; 1.1 Veeam's data protection strategy |
| Validation status | Static review — script checked with the PowerShell parser only; not executed |

## 1. Objective

- Translate business RPO/RTO into a **protection tier** per workload: backup only, backup + replica, or CDP (vSphere).
- Create a Hyper-V **replication job** (source host → target host, restore points as checkpoints) and a **replica from backup**.
- Measure the replication RPO from the hypervisor side (checkpoint times) and the job side (session times).
- Perform **Failover now** and **Undo failover** safely and explain what happens to data written during failover.
- Explain where replication fits in Veeam's 3-2-1-1-0 strategy and why a replica is **not** a backup.

## 2. Scenario

The IT manager asks: "We have backups — why would we also need replicas?" You must answer with numbers. You classify
the lab workloads, then show on one site how fast a replica comes up compared with a restore, and what a replica does
**not** protect against.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server (owns the replication job) | Windows Server 2025 + VBR v13 | 4 / 8 GB | 1 |
| HV01 | Source Hyper-V host with FS01, APP01 | Windows Server 2025 Datacenter | 4 / 12 GB | 1 |
| HV03 | Target Hyper-V host, replicas on `D:\Replicas`, external switch `NESTED-SW` on LAB-SW | Windows Server 2025 Datacenter evaluation | 2 / 8 GB / 60 + 100 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Licence: replication is part of Community Edition within its workload limit (check veeam.com); use the free 30-day
trial if you need more. CDP needs VMware vSphere with vCenter and is **not** available for Hyper-V — it is covered
here as a design decision only.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24 (one site, one subnet)"]
        DC01["DC01 10.0.100.10"]
        VBR01["VBR01 10.0.100.40<br/>RJ-FS01-LOCAL<br/>RJ-FS01-FROMBACKUP"]
        HV01["HV01 10.0.100.41<br/>FS01 (source)"]
        HV03["HV03 10.0.100.43<br/>FS01_replica, FS01_bkreplica<br/>(powered off, checkpoints)"]
    end
    HV01 == "changed blocks (RCT)<br/>every 30 min" ==> HV03
    VBR01 -. "replica from backup:<br/>reads LAB-REPO-01, not HV01" .-> HV03
    HV03 -- "Ethernet - LAB-SW:port19" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| HV03 | Ethernet | 10.0.100.43/24 | 10.0.100.1 | 10.0.100.10 |
| FS01 / FS01_replica | Ethernet | 10.0.100.52/24 (same address — never run both) | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment. Because source and replica share the subnet, no re-IP is needed;
lab 05-01 covers a routed DR site with re-IP.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Measure-HvReplicaPoints.ps1](scripts/Measure-HvReplicaPoints.ps1) | HV03 | Read-only: replica checkpoints per VM, newest point age vs RPO target, intervals between points |

## 8. Implementation Steps

**Task 1 — Protection tiers (design, 20 min).** Fill in the table, then compare with the module README sections 1
and 6:

| Workload | Business RPO / RTO | Tier (backup / + replica / CDP) | Why |
|---|---|---|---|
| FS01 file server | 4 h / 1 h | | |
| APP01 line-of-business app | 30 min / 15 min | | |
| Payment database on vSphere | 10 s / 15 min | | |
| Test VMs | 24 h / 2 days | | |
| Domain controllers | 24 h / 1 h (another DC exists) | | |
| Archive server | 1 week / 1 week | | |

Expected direction: test VMs and archive → backup only; DCs → backup plus a second DC (AD replication, not Veeam
replicas); FS01 → backup + replica or Instant Recovery; APP01 → backup + replica every 15–30 min; payment DB → CDP
(vSphere only) **plus** backups. A replica alone is never enough: corruption and ransomware replicate too.

**Task 2 — Prepare HV03.** Install Hyper-V, create external switch `NESTED-SW` bound to its LAB-SW adapter (enable MAC
spoofing on HV03's own vNIC in the outer host), folder `D:\Replicas`. In VBR add HV03 as a managed Hyper-V host with
credential `CORP\svc-vbr-hv` (add the account to HV03's local Administrators).

**Task 3 — Replication job.** *Home → Replication Job → Virtual machine*: name `RJ-FS01-LOCAL`, source FS01 (HV01),
destination host HV03, path `D:\Replicas`, replica name suffix `_replica`, **restore points to keep: 4**, network
mapping not needed (same switch name), re-IP not needed, source proxy HV01 (on-host), target proxy HV03, schedule
**periodically every 30 minutes**. PowerShell equivalent of the core settings:

```powershell
$hv03 = Get-VBRServer -Name 'hv03.corp.example.com'
$fs01 = Find-VBRHvEntity -Name 'FS01'
Add-VBRHvReplicaJob -Name 'RJ-FS01-LOCAL' -Server $hv03 -Path 'D:\Replicas' -Entity $fs01 -Suffix '_replica' -Description 'Lab 05-02'
```

Run it three times (or wait 90 minutes). On HV03:

```powershell
.\Measure-HvReplicaPoints.ps1 -RpoTargetMinutes 30
```

**Task 4 — Replica from backup.** Create `RJ-FS01-FROMBACKUP`: same VM, suffix `_bkreplica`, **data source: backup
repository** `LAB-REPO-01` (the replica is built from the newest `BJ-HV-AAP` restore point), schedule *after*
`BJ-HV-AAP`. Run it. Compare in both sessions: where data was read from, data read, duration, and load on HV01 (watch
`Get-Counter '\Hyper-V Virtual Storage Device(*)\Read Bytes/sec'` on HV01 during each run). Write down the RPO
consequence: the replica is never newer than the last backup.

**Task 5 — Failover test with a marker file.** On FS01 create `C:\Marker\before.txt` and run `RJ-FS01-LOCAL`. Then:

1. Shut down FS01 on HV01 (simulates a failure — the replica would conflict with the same IP otherwise).
2. *Home → Replicas → Ready → FS01 → Failover now* → newest point, reason "Lab 05-02 test". Measure the time from
   clicking *Failover* to a successful `Test-NetConnection 10.0.100.52 -Port 445` from VBR01.
3. On the running replica check `C:\Marker\before.txt` exists; create `C:\Marker\during-failover.txt`.
4. **Undo failover**. Confirm on HV03 that the replica is powered off and that the post-failover checkpoint was
   discarded (the during-failover file is gone if you fail over again). Start FS01 on HV01 again.

**Task 6 — Compare.** Fill in: time to service with replica failover (Task 5) vs Instant Recovery from backup (lab
04-01) vs full restore (estimate from lab 04-01). Explain why a replica does not count as the "1" (offline/immutable)
or the "0" (verified) in 3-2-1-1-0.

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Tier table complete; replica never the only protection | Peer review |
| 2 | `RJ-FS01-LOCAL` keeps ≤ 4 checkpoints, newest age ≤ 30 min | `Measure-HvReplicaPoints.ps1` → `RpoMet = True` |
| 3 | Replica from backup created without reading HV01 storage | Session log shows the repository as source |
| 4 | Failover succeeded, marker file present, service reachable | `Test-NetConnection ... -Port 445` |
| 5 | Undo failover returned the replica to *Ready*, FS01 production running | Console *Replicas → Ready*; `Get-VM FS01` on HV01 |
| 6 | Measured failover time recorded and compared with restore options | Notebook |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Measure-HvReplicaPoints.ps1 -RpoTargetMinutes 30

ReplicaVM        : FS01_replica
State            : Off
RestorePoints    : 4
Oldest           : 22/12/2026 09:00:41
Newest           : 22/12/2026 10:30:52
NewestAgeMinutes : 12.4
RpoMet           : True
IntervalsMinutes : 30.1, 30.0, 30.1

ReplicaVM        : FS01_bkreplica
State            : Off
RestorePoints    : 1
NewestAgeMinutes : 640.2
RpoMet           : False
```

The replica from backup fails a 30-minute RPO by design — its RPO equals the backup schedule.

## 11. Troubleshooting Scenarios

### Fault A — Replica powers on with no network

- **Break it:** on HV03 rename the external switch to `REPLICA-SW` and run the job, then fail over.
- **Symptoms:** replica boots, NIC shows *not connected*; `Test-NetConnection` fails.
- **Diagnose:** Hyper-V Manager → replica VM → network adapter; job settings *Network* step.
- **Fix:** add a **network mapping** `NESTED-SW → REPLICA-SW` in the job (or rename the switch), undo failover, rerun.

### Fault B — IP conflict during the test

- **Break it:** fail over while FS01 is still running on HV01.
- **Symptoms:** duplicate IP warnings, intermittent connections, users may write to either copy.
- **Fix:** undo failover, shut down the source first. Lesson: on a shared subnet a failover test must isolate either the source or the replica (SureBackup virtual labs or Orchestrator lab groups do this).

### Fault C — Job keeps more points than expected / target disk fills

- **Break it:** set restore points to 20 with a 30-minute schedule on a small `D:` volume.
- **Symptoms:** HV03 `D:` usage grows; job warnings about free space; checkpoint merges take long.
- **Fix:** right-size points to the RPO window you need; use backups (not replica checkpoints) for long retention.

## 12. Final Solution

- Tier table with backup-only, backup + replica and CDP decisions and reasons.
- HV03 managed by VBR; `RJ-FS01-LOCAL` (FS01 → HV03 `D:\Replicas`, 4 points, every 30 min, HV01/HV03 on-host proxies); `RJ-FS01-FROMBACKUP` (source `LAB-REPO-01`, after `BJ-HV-AAP`).
- Measured RPO — [Measure-HvReplicaPoints.ps1](scripts/Measure-HvReplicaPoints.ps1); failover/undo evidence and timing.

## 13. Lessons Learned

- Replicas buy **RTO** (minutes, full performance); backups buy **history, immutability and verification**. You need both for important systems.
- Replica restore points are hypervisor checkpoints — keep few; long retention belongs in backups.
- Replica from backup offloads production but inherits the backup's RPO.
- CDP is a vSphere feature for second-level RPO; on Hyper-V the best RPO is frequent replication.

## 14. Cleanup and Reset

1. Make sure no replica is in *Failover* state; FS01 must be running on HV01 only.
2. Disable both replication jobs; delete them with **Delete from disk** to remove `FS01_replica` and `FS01_bkreplica` from HV03 — never start a replica by hand outside a failover.
3. Remove HV03 from the managed servers if you do not keep it; remove `CORP\svc-vbr-hv` from its local Administrators.
4. Delete `C:\Marker` on FS01.
