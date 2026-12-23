# Module 05 — Replication, Failover and Disaster Recovery

**Scope:** Exam — VMCE+ (Veeam Backup & Replication v13 and Veeam Recovery Orchestrator). Legacy mapping: VMCE v12 (exam retired 2026-03-31).

Backups protect data; **replicas** protect *time*. A replica is a ready-to-run
copy of a VM on a host at another site, kept current by a replication job. When
the primary site fails you power on the replicas in minutes, with network and
IP changes applied automatically. This module covers VM replication,
failover/failback states, failover plans, network mapping and re-IP, CDP,
RPO/RTO, writing a DR runbook, and Veeam Recovery Orchestrator, which is part
of the VMCE+ scope.

## Learning Objectives

- Explain how VM replication works on Hyper-V and vSphere and where replica restore points live.
- Configure a replication job with network mapping, re-IP rules, seeding and replica mapping.
- Perform and explain each state: failover, undo failover, planned failover, failback (commit/undo), permanent failover.
- Build a failover plan with boot order, delays and scripts.
- Explain Continuous Data Protection (CDP) and when it is worth the cost.
- Derive RPO and RTO targets and map them to replication, CDP and backup schedules.
- Write a DR runbook including DNS, authentication and client redirection steps.
- Describe what Veeam Recovery Orchestrator adds: orchestration plans, automated testing, documentation and compliance reports.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **VMCE+** | VBR replication, failover/failback, failover plans; Veeam Recovery Orchestrator plans, testing and reporting | VMCE+ covers VBR v13, Veeam ONE and Veeam Recovery Orchestrator; confirm details on veeam.com. |
| **Legacy — VMCE v12** (retired 2026-03-31) | Replication and failover in VBR | Orchestrator was a separate topic/course. |

## Key Concepts

### 1. RPO, RTO and the protection ladder

| Term | Definition | Driven by |
|---|---|---|
| **RPO** (Recovery Point Objective) | Maximum acceptable data loss, measured in time | Frequency of backups/replication (or CDP) |
| **RTO** (Recovery Time Objective) | Maximum acceptable time to restore service | Restore method: replica failover ≪ Instant Recovery < full restore |
| **WRT / MTD** | Work recovery time / maximum tolerable downtime | Business process, testing |

| Method | Typical RPO | Typical RTO |
|---|---|---|
| Daily backup + full restore | 24 h | Hours |
| Backup + Instant Recovery | Hours | Minutes (degraded performance) |
| Replication every 15–60 min | Minutes–1 h | Minutes |
| **CDP** (vSphere) | Seconds | Minutes |

### 2. How replication works

```mermaid
flowchart LR
    subgraph HQ["HQ 10.0.100.0/24"]
        SRC["APP01 on HV01<br/>(source)"]
        SPX["Source proxy<br/>(HV01 on-host)"]
    end
    subgraph DR["DR 10.1.100.0/24"]
        TPX["Target proxy<br/>(HV02 on-host)"]
        REP["APP01_replica on HV02<br/>powered off<br/>restore points = checkpoints"]
        VBR["VBRDR01 backup server<br/>(at the DR site!)"]
    end
    SRC --> SPX == "changed blocks (RCT/CBT)<br/>compressed, optional WAN accel" ==> TPX --> REP
    VBR -. "controls both sites" .-> SPX
    VBR -. "controls" .-> TPX
```

- The replication job reads changed blocks like a backup job, transfers them to
  a **target proxy** at the DR site and writes into the replica VM's disks.
- Replica restore points are kept as **snapshots** (vSphere) or
  **checkpoints** (Hyper-V) of the replica VM; the number of points is limited
  (configure *restore points to keep*).
- **Seeding** (initial copy from a backup shipped to the DR site) and **replica
  mapping** (to an existing VM) avoid sending the first full over the WAN.
- **Replication from backup** uses backup files as the source, removing load
  from production.
- Place the **backup server that owns replication at the DR site** (or have a
  standby one there with configuration backup): if HQ is lost with the backup
  server, nobody can click *Failover*.

### 3. Network mapping and re-IP

| Feature | What it does |
|---|---|
| **Network mapping** | Connects replica NICs to the correct DR virtual switch / port group (e.g. HQ `NESTED-SW` → DR `DR-SW`) |
| **Re-IP rules** (Windows guests) | On failover, Veeam changes the guest IP configuration: source `10.0.100.*` / 255.255.255.0 → target `10.1.100.*`, gateway 10.1.100.1, DNS 10.1.100.10 | 
| Without re-IP | Replicas boot with HQ addresses in the DR subnet — unreachable (TS-VBR-005) |
| Alternative | Stretched L2 (same subnet at DR) — no re-IP needed, but routing/failure domain design is harder |

After a re-IP failover, **DNS** must point to the new addresses: dynamic DNS
registration by the guest, a scripted record update, or low TTLs set in
advance.

### 4. Failover and failback states

```mermaid
stateDiagram-v2
    [*] --> Ready: replication job running
    Ready --> Failover: Failover now (choose restore point)
    Ready --> Failover: Planned failover (final sync, source shut down)
    Failover --> Ready: Undo failover (discard changes on replica)
    Failover --> Failback: Failback to production (sync changes back)
    Failback --> Ready: Commit failback
    Failback --> Failover: Undo failback
    Failover --> Permanent: Permanent failover (replica becomes production)
    Permanent --> [*]
```

| Operation | Use |
|---|---|
| **Failover now** | Unplanned disaster; power on replica at chosen point; writes go to a new checkpoint/snapshot |
| **Planned failover** | Planned migration or maintenance: incremental sync, source powered off, final sync, then failover — no data loss |
| **Undo failover** | Test finished or production recovered; replica changes discarded |
| **Failback to production** | Copy replica changes back to the original VM (or to a restored/new VM), switch users back |
| **Commit failback** | Confirm production is fine; replica returns to *Ready* |
| **Permanent failover** | The replica becomes the production VM permanently; its restore points are removed and it leaves the job |

### 5. Failover plans

A failover plan groups replicas and starts them **in order** with delays
(e.g. DC/DNS first, 120 s, then SQL, 60 s, then application/web) and optional
pre-/post-failover scripts. Starting a plan performs failover of every member;
*Undo failover plan* reverts all of them. Test plans regularly — but remember a
plain failover test touches the real DR network; isolate it or use Orchestrator
lab testing.

### 6. Continuous Data Protection (CDP)

- Available for **VMware vSphere only** (I/O filter installed on ESXi through vCenter; standalone ESXi hosts are not
  supported); writes are captured continuously and sent to the DR site → RPO of seconds, short-term retention of any
  point in time (plus long-term points).
- Needs bandwidth for the full write rate, **CDP proxies** on both sides and supported vSphere versions. There is no
  CDP for Hyper-V — the best Hyper-V RPO is frequent replication (minutes).
- CDP replicas are not backups: corruption and ransomware writes are replicated in seconds too. Keep backups with
  immutability for history (3-2-1-1-0).

| Need | Use |
|---|---|
| History, immutability, verification, long retention | **Backup** (+ backup copy) |
| RTO of minutes with full performance, RPO minutes–hours | **Replica** (+ backup) |
| RPO of seconds on vSphere | **CDP** (+ backup) |
| RTO of minutes from backups without a second site | **Instant Recovery** |

### 7. DR runbook essentials

| Phase | Steps |
|---|---|
| Declare | Who can declare a disaster, criteria, communication tree |
| Prerequisites | DR backup server reachable, DR DC/DNS online, licences, credentials vault offline copy |
| Failover | Run failover plan; verify each tier (DC/DNS → DB → app → web) |
| Network | DNS records / TTL, firewall and VPN changes, public DNS or load balancer for external services |
| Validate | Application smoke tests, user acceptance |
| Operate | Back up the DR workloads (new backup job at DR!), monitor capacity |
| Return | Failback during a window; commit; resume replication |
| Document | Times achieved vs RTO/RPO, issues, improvements |

### 8. Veeam Recovery Orchestrator (VMCE+ scope)

Veeam Recovery Orchestrator (VRO) sits on top of VBR (and Veeam ONE) and turns
DR plans into tested, documented, one-click workflows:

| Capability | Detail |
|---|---|
| **Orchestration plans** | Replica, CDP, restore (from backups, including to Azure or other platforms) and storage-snapshot plans with ordered groups and steps (check VM heartbeat, run script, verify application) |
| **Plan readiness checks** | Continuous checks that replicas, RPO, credentials and capacity still meet the plan |
| **Automated testing** | Starts plans in isolated lab groups (DataLabs) without touching production |
| **Documentation and reports** | Auto-generated plan definition, readiness, execution and test reports for auditors |
| **Scoped roles** | Site administrators and plan authors/operators with limited scope |

Licensing: part of the Veeam Data Platform Premium offering at the time of
writing — confirm current packaging on veeam.com.

## Configuration Reference

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential)

# Replicas and their newest restore point (RPO check)
foreach ($r in Get-VBRReplica) {
    $last = Get-VBRRestorePoint -Backup $r | Sort-Object CreationTime -Descending | Select-Object -First 1
    [pscustomobject]@{ Replica = $r.Name; Job = $r.JobName; Newest = $last.CreationTime;
                       AgeMinutes = [int]((Get-Date) - $last.CreationTime).TotalMinutes }
}

# Replication job sessions
Get-VBRBackupSession | Where-Object { $_.JobName -like 'RJ-*' } |
    Sort-Object CreationTime -Descending | Select-Object -First 5 JobName, Result, CreationTime
```

Replication jobs, re-IP rules, failover, failback and failover plans are
configured and executed from the console in this track (*Home → Replicas* and
*Home → Failover Plans*). Failover operations are deliberately not scripted
here: a mistaken script run in production is itself a disaster.

## Verification Commands

| Check | What to look for |
|---|---|
| Console *Home → Replicas → Ready* | Replica state `Ready`, newest point within RPO |
| On HV02: `Get-VM *_replica*; Get-VMSnapshot -VMName APP01_replica` | Replica VM off; checkpoints = restore points |
| During failover: console state `Failover` | Replica running |
| In replica guest: `Get-NetIPConfiguration` | Re-IP applied (10.1.100.x, GW 10.1.100.1) |
| `Resolve-DnsName app01.corp.example.com` | Returns DR IP after DNS update |
| After commit failback | State back to `Ready`, replication job resumes |

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Replica boots with HQ IP and is unreachable | No re-IP rule / non-Windows guest / rule mask mismatch | Add re-IP rule (TS-VBR-005), or script IP change for Linux guests |
| Replica on wrong virtual switch / disconnected | Network mapping missing | Add network mapping in the job |
| Users still reach old IP after failover | DNS not updated, high TTL, client cache | Update records, lower TTL beforehand, `ipconfig /flushdns` |
| Failback very slow | Full digest calculation of the original VM | Use "quick rollback"-style sync of changed data when original VM exists; ensure CBT/RCT |
| Cannot fail over: backup server lost with HQ | Replication backup server placed at HQ | Run the replication backup server at DR; keep configuration backups offsite |
| Replication job fails at target | Target host storage full, proxy/ports between sites blocked | Check datastore/CSV space, 6160/6162 and 2500–3300 across the WAN firewall |
| App fails after failover | Dependency started in wrong order (DC after app) | Failover plan with ordered groups and delays |

## Knowledge Check

**Q1.** Where should the backup server that controls replication be placed, and why?

<details><summary>Answer</summary>

At the DR site, so it survives the loss of the primary site and can perform failover.

</details>

**Q2.** Difference between failover now and planned failover?

<details><summary>Answer</summary>

Failover now starts the replica from an existing restore point (possible data loss since the last sync). Planned failover performs an extra synchronisation, shuts down the source and syncs again before starting the replica — no data loss; used for migrations and planned maintenance.

</details>

**Q3.** What does permanent failover do?

<details><summary>Answer</summary>

Makes the replica the production VM: restore points are removed, the VM is removed from the replication job and there is no failback.

</details>

**Q4.** What are re-IP rules and which guests support them?

<details><summary>Answer</summary>

Rules that rewrite the guest IP settings (address, mask, gateway, DNS) during failover based on a source/target pattern. They apply to Windows guests.

</details>

**Q5.** Which platform supports Veeam CDP and what RPO does it give?

<details><summary>Answer</summary>

VMware vSphere (I/O filter based); RPO in seconds. Check your version for any Hyper-V support.

</details>

**Q6.** Define RPO and RTO with an example.

<details><summary>Answer</summary>

RPO is acceptable data loss (replication every 15 min → RPO 15 min); RTO is acceptable downtime until service is restored (failover plan completes in 20 min → RTO 20 min).

</details>

**Q7.** What is a failover plan used for?

<details><summary>Answer</summary>

To fail over a group of replicas in a defined order with delays and scripts (e.g. DC first, then database, then application), and to undo them together.

</details>

**Q8.** Name three things Veeam Recovery Orchestrator adds beyond VBR failover plans.

<details><summary>Answer</summary>

Automated non-disruptive testing in isolated labs, readiness checks, auto-generated documentation and compliance reports, multi-step workflows with application verification, scoped roles.

</details>

**Q9.** What does replica seeding achieve?

<details><summary>Answer</summary>

The first replica is built from a backup already present at the DR site, so only increments travel over the WAN.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vbr-lab-05-02-replication-basics-and-protection-tiers](labs/vbr-lab-05-02-replication-basics-and-protection-tiers/README.md) | Fundamentals | Protection tier design (backup, replica, CDP), one-site Hyper-V replication and replica from backup, measured replication RPO, failover and undo failover |
| [vbr-lab-05-01-hyperv-replication-failover](labs/vbr-lab-05-01-hyperv-replication-failover/README.md) | Intermediate | Two-site Hyper-V replication with network mapping and re-IP, failover plan, failover/failback and DNS update runbook |
| [vbr-lab-05-03-dr-drill-rpo-rto](labs/vbr-lab-05-03-dr-drill-rpo-rto/README.md) | Advanced | Timed two-site drill: planned failover with RPO 0, unplanned site loss with failover plan and DNS cut-over, client-side RTO probes, DR protection, failback, CDP/Orchestrator decision |

### References

- VBR User Guide — Replication, Failover and Failback, Failover Plans, CDP: <https://helpcenter.veeam.com/docs/vbr/>
- Veeam Recovery Orchestrator User Guide: <https://helpcenter.veeam.com/docs/vro/>
- Veeam PowerShell Reference: <https://helpcenter.veeam.com/docs/vbr/powershell/>

## ملخص بالعربية

**النسخة المتماثلة** (Replica) هي نسخة جاهزة للتشغيل من الجهاز الافتراضي على
مضيف في موقع التعافي (DR)، تُحدَّث عبر **Replication job** بنقل الكتل المتغيرة.
تُحفظ نقاط الاستعادة كـ checkpoints في Hyper-V أو snapshots في vSphere. عند
الكارثة يُنفَّذ **Failover**، ويمكن التراجع عنه (Undo failover)، أو تنفيذ
**Planned failover** دون فقدان بيانات، ثم **Failback** إلى الإنتاج مع
Commit أو Undo، أو **Permanent failover** لجعل النسخة هي الإنتاج نهائياً.
**Network mapping** يربط بطاقات الشبكة بالمبدّل الصحيح، و**Re-IP rules** تغيّر
عناوين أجهزة Windows تلقائياً إلى شبكة موقع التعافي، ويجب بعدها تحديث سجلات DNS.
**Failover plan** يشغّل الأجهزة بترتيب محدد (DC ثم قاعدة البيانات ثم التطبيق).
**CDP** يوفّر RPO بالثواني على vSphere. **RPO** هو مقدار فقدان البيانات المقبول
و**RTO** هو زمن التوقف المقبول. أما **Veeam Recovery Orchestrator** فيضيف خطط
تعافٍ مؤتمتة واختبارات معزولة وتقارير توثيق وامتثال، وهو ضمن نطاق VMCE+.
ويجب وضع خادم Veeam المسؤول عن التماثل في موقع التعافي.
