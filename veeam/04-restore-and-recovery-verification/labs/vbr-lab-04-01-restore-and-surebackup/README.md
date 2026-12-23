# Lab 04-01 — Restore Operations, Secure Restore and SureBackup Verification on Hyper-V

**Scope:** Exam — VMCE+ (VBR v13). Also valid for v12 (legacy VMCE v12); SureBackup cmdlets need v12 or later.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-04-01-restore-and-surebackup` |
| Track / Module | Veeam — [04 Restore and Recovery Verification](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — restore methods compared and verified, virtual lab and SureBackup |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence; labs 01-01 and 03-01 objects; Windows Server evaluation (180-day, free) |
| Exam mapping | VMCE+ — restore scenarios, Instant Recovery, Veeam Explorers, secure restore, SureBackup |
| Validation status | Static review — scripts written against the Veeam PowerShell reference, not executed |

## 1. Objective

- Seed verifiable data (file hashes, an AD object) and back it up.
- Perform an entire VM restore of APP01 with an audited reason, and an Instant Recovery with *Migrate to production*.
- Restore deleted files from FS01 and verify them against a SHA-256 manifest.
- Restore a deleted AD user with Veeam Explorer for Active Directory from the backup of nested DC03.
- Run a secure restore with Microsoft Defender on the mount server.
- Build a virtual lab, an application group and SureBackup job `SB-APP01`; interpret the results.

## 2. Scenario

Corp's auditors ask for proof that backups can actually be restored. In one
afternoon you must demonstrate the restore types the DR plan relies on and set
up a weekly automated verification job whose report goes to the auditors.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, **mount server**, Microsoft Defender enabled | Windows Server 2025 + VBR | 4 / 8 GB | 1 |
| HV01 | Hyper-V host for production nested VMs **and** the virtual lab | Windows Server 2025 Datacenter, Hyper-V | 4 / 16 GB | 1 |
| APP01, FS01 (nested) | Protected VMs (lab 03-01) | Windows Server 2025 | 2 / 2 GB, 1 / 1 GB | 2 |
| DC03 (nested) | Additional DC of corp.example.com, protected by job `BJ-HV-INFRA` | Windows Server 2025 Core | 2 / 2 GB | 1 |
| DC01 | Primary DC / DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| LAB-SW | Lab segment | Hyper-V private virtual switch | — | 1 |

Create DC03 as a nested VM on HV01 (10.0.100.53), promote it as an additional
DC/DNS/GC (see the Windows Server track lab `win-lab-02-01-first-domain-controller`)
and back it up with a new application-aware job `BJ-HV-INFRA` to `LAB-REPO-01`.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — production 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        VBR01["VBR01 10.0.100.40<br/>mount server + Defender<br/>route 10.199.100.0/24 via 10.0.100.60"]
        HV01["HV01 10.0.100.41"]
    end
    subgraph PROD["HV01 NESTED-SW (production)"]
        APP01["APP01 10.0.100.51"]
        FS01["FS01 10.0.100.52"]
        DC03["DC03 10.0.100.53"]
    end
    subgraph VLAB["HV01 virtual lab VLAB-HV01 (isolated switch)"]
        PA["Proxy appliance<br/>prod 10.0.100.60 / isolated 10.0.100.1"]
        DC03I["DC03 copy 10.0.100.53<br/>masq 10.199.100.53"]
        APP01I["APP01 copy 10.0.100.51<br/>masq 10.199.100.51"]
    end
    HV01 --- PROD
    HV01 --- VLAB
    VBR01 -. "masquerade 10.199.100.0/24" .-> PA
```

## 5. IP Addressing Table

| Device | Interface | IPv4 (production) | Masquerade (virtual lab) | Notes |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | — | DNS |
| VBR01 | Ethernet | 10.0.100.40/24 | — | Static route added by VBR during SureBackup |
| HV01 | vEthernet (NESTED-SW) | 10.0.100.41/24 | — | Hosts the virtual lab |
| APP01 | Ethernet | 10.0.100.51/24 | 10.199.100.51 | Verified VM |
| FS01 | Ethernet | 10.0.100.52/24 | — | File restore source |
| DC03 | Ethernet | 10.0.100.53/24 | 10.199.100.53 | Application group (DC, DNS, GC roles) |
| Proxy appliance | production NIC / isolated NIC | 10.0.100.60/24 | isolated gateway 10.0.100.1 | Created by the virtual lab wizard |

## 6. VLAN Table

Not applicable — no VLANs. The virtual lab creates its own **isolated Hyper-V switch**; the
network mapping is:

| Production network | Isolated network | Proxy appliance isolated IP | Masquerade network |
|---|---|---|---|
| NESTED-SW (10.0.100.0/24) | VLAB-HV01 isolated switch | 10.0.100.1 (production gateway address) | 10.199.100.0/24 |

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Set-LabRestoreScenario.ps1](scripts/Set-LabRestoreScenario.ps1) | FS01, DC01/DC03 | Seed and verify test files (SHA-256 manifest) and the AD test user |
| [scripts/Restore-VbrLabVm.ps1](scripts/Restore-VbrLabVm.ps1) | VBR01 | List restore points and run an audited entire VM restore |
| [scripts/Start-VbrLabSureBackup.ps1](scripts/Start-VbrLabSureBackup.ps1) | VBR01 | Start `SB-APP01` and report sessions |

## 8. Implementation Steps

**Task 1 — Seed data and back up.**

```powershell
# FS01
.\Set-LabRestoreScenario.ps1 -Mode SeedFiles
# DC01 (replicates to DC03)
.\Set-LabRestoreScenario.ps1 -Mode SeedAD
```

Wait for AD replication (`repadmin /syncall /AdeP` on DC01), then run
`BJ-HV-AAP` and `BJ-HV-INFRA` (console *Start*, or `Start-VBRJob`).

**Task 2 — Simulate incidents.** On FS01 delete `D:\Shares\Finance\invoice-0001.txt`
… `invoice-0005.txt`; on DC01 `.\Set-LabRestoreScenario.ps1 -Mode DeleteAD`.

**Task 3 — Entire VM restore of APP01** (simulated failed update):

```powershell
.\Restore-VbrLabVm.ps1 -Reason 'LAB-INC-01 failed update on APP01' -WhatIf
.\Restore-VbrLabVm.ps1 -Reason 'LAB-INC-01 failed update on APP01'
```

In the console wizard the equivalent offers **Quick rollback** — use it in a
second run and compare the duration (only changed blocks are restored).

**Task 4 — Instant Recovery.** Shut down APP01 on HV01 and rename it
`APP01-broken`. Console: *Home → Backups → Disk → BJ-HV-AAP → APP01 →
Instant Recovery → Microsoft Hyper-V*: restore to HV01, original name, power on.
APP01 runs within minutes from `LAB-REPO-01`. Log on, check the application,
then *Home → Instant Recovery → APP01 → Migrate to production*. Delete
`APP01-broken` afterwards.

**Task 5 — Guest file restore and Veeam Explorer for AD.**

1. *Backups → BJ-HV-AAP → FS01 → Restore guest files → Microsoft Windows*;
   select the latest point, browse `D:\Shares\Finance`, select
   `invoice-0001..0005.txt` → *Restore → Keep* (original location). On FS01:
   `.\Set-LabRestoreScenario.ps1 -Mode VerifyFiles` → all `HashMatch True`.
2. *Backups → BJ-HV-INFRA → DC03 → Restore application items → Microsoft
   Active Directory objects*. In Veeam Explorer for AD, open `OU=RestoreLab`,
   select `RestoreLab Auditor` → *Restore to corp.example.com* (credentials of a
   domain admin, typed at the prompt). On DC01: `-Mode VerifyAD` →
   `UserPresent True`, `InGroup True`.

**Task 6 — Secure restore.** Ensure Microsoft Defender is enabled on VBR01
(mount server). Restore FS01 to a new location (*Entire VM restore → Restore to
a new location*, name `FS01-SECURE`, network disconnected) and tick **Scan the
restored machine for malware prior to performing the recovery** with action
*Proceed with recovery but disable network adapters*. To see a detection, put
the harmless EICAR test string in a file on FS01 before the backup. Read the
scan log in the session.

**Task 7 — SureBackup.**

1. *Backup Infrastructure → SureBackup → Virtual Labs → Add*: name
   `VLAB-HV01`, host HV01, **Advanced single-host** networking; proxy appliance
   production IP 10.0.100.60/24 (gateway 10.0.100.1, DNS 10.0.100.10); network
   mapping NESTED-SW → isolated, isolated gateway 10.0.100.1, masquerade
   10.199.100.0/24.
2. *Application Groups → Add*: `AG-INFRA`, add DC03 from `BJ-HV-INFRA` with
   roles **Domain Controller**, **DNS Server**, **Global Catalog**.
3. *SureBackup Job → Add*: `SB-APP01`, virtual lab `VLAB-HV01`, application
   group `AG-INFRA` (keep running), linked job `BJ-HV-AAP` (verify APP01 only;
   role *Web server* or a custom script test for TCP 1433 if SQL Express is installed),
   enable **Validate backup file integrity** and **Scan for malware**, schedule weekly Sunday 08:00,
   email report.
4. Run it: `.\Start-VbrLabSureBackup.ps1 -Verbose`.

## 9. Verification

| Check | Proves |
|---|---|
| `Restore-VbrLabVm.ps1` session result `Success` and reason in *History → Restore* | Audited full VM restore |
| Console *Home → Instant Recovery* empty after migration; APP01 runs from production storage | Instant Recovery finalized |
| `Set-LabRestoreScenario.ps1 -Mode VerifyFiles` → 20 × `HashMatch True` | Restored files are bit-identical |
| `-Mode VerifyAD` → `UserPresent True`, `InGroup True` | AD object and membership restored |
| Secure restore session log | Scan ran on the mount server; result and action recorded |
| `Start-VbrLabSureBackup.ps1 -ReportOnly` → `Success` | DC03 + APP01 booted, heartbeat/ping/application tests and integrity check passed |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Restore-VbrLabVm.ps1 -Reason 'LAB-INC-01 failed update on APP01'
Name  CreationTime        Type
----  ------------        ----
APP01 2026-12-03 22:07:41 Increment
APP01 2026-12-02 22:06:12 Increment
APP01 2026-12-01 22:09:55 Full

Name         : Restore APP01
Result       : Success
CreationTime : 2026-12-04 10:12:03
EndTime      : 2026-12-04 10:31:47
```

```text
PS C:\> .\Set-LabRestoreScenario.ps1 -Mode VerifyFiles | Select-Object -First 3
File             Present HashMatch
----             ------- ---------
invoice-0001.txt    True      True
invoice-0002.txt    True      True
invoice-0003.txt    True      True
```

SureBackup session (console, representative):

```text
DC03   Heartbeat test: passed   Ping test: passed   Domain Controller script: passed   DNS: passed
APP01  Heartbeat test: passed   Ping test: passed   Backup file validation: passed     Malware scan: no threats
Job finished with Success
```

## 11. Troubleshooting Scenarios

### Fault A — Application group missing the DC

- **Break it:** edit `SB-APP01` to use no application group and add a custom test for TCP 1433 or an application test that needs AD authentication.
- **Symptoms:** APP01 heartbeat and ping pass, but the application test fails or times out; boot is slow (waiting for domain).
- **Diagnose:** SureBackup session details per test; console *Open VM console* in the virtual lab shows "no logon servers available".
- **Root cause:** APP01 depends on AD/DNS, which are not running in the isolated network.
- **Fix:** add `AG-INFRA` (DC03 with DC/DNS/GC roles) and keep it running for the job.

### Fault B — Wrong masquerade or proxy appliance address

- **Break it:** change the proxy appliance production IP to 10.0.100.41 (HV01's address) or remove the masquerade network mapping.
- **Symptoms:** virtual lab fails to start (IP conflict) or ping tests fail for every VM; VBR01 has no working route to 10.199.100.0/24.
- **Diagnose:** `Get-NetRoute -DestinationPrefix 10.199.100.0/24` on VBR01; `Test-NetConnection 10.0.100.60`; ARP conflict events on HV01.
- **Fix:** use a free address (10.0.100.60) and the masquerade network 10.199.100.0/24.

### Fault C — File-level restore cannot mount

- **Break it:** stop the Veeam mount service on VBR01 (`Get-Service *Mount* | Stop-Service`).
- **Symptoms:** guest file restore fails to mount the restore point.
- **Diagnose:** session log; `Get-Service *Mount*`.
- **Fix:** start the service; in production place a mount server near the repository.

## 12. Final Solution

- Test data and AD object — [Set-LabRestoreScenario.ps1](scripts/Set-LabRestoreScenario.ps1).
- Audited entire VM restore — [Restore-VbrLabVm.ps1](scripts/Restore-VbrLabVm.ps1); Instant Recovery, guest file restore, Veeam Explorer for AD and secure restore from the console.
- Virtual lab `VLAB-HV01` (proxy 10.0.100.60, masquerade 10.199.100.0/24), application group `AG-INFRA` (DC03), SureBackup job `SB-APP01` weekly with integrity and malware checks — [Start-VbrLabSureBackup.ps1](scripts/Start-VbrLabSureBackup.ps1).

## 13. Lessons Learned

- Verify restores by **content** (hashes, application queries), not only by job status.
- Instant Recovery is a bridge, not a destination — migrate to production quickly.
- Application-item restore depends on application-aware backups; plan AAP for every DC, SQL and Exchange server.
- SureBackup turns "we think backups work" into a weekly report; dependency VMs belong in application groups.
- Use secure restore whenever ransomware is suspected — restoring the infection is the worst possible outcome.

> **ملاحظة:** نجاح مهمة النسخ لا يعني نجاح الاستعادة؛ استخدم SureBackup وتحقق من المحتوى فعلياً.

## 14. Cleanup and Reset

1. Stop any Instant Recovery session (*Home → Instant Recovery → Stop publishing*) and any running SureBackup session.
2. Delete restored copies (`APP01-restored`, files in `C:\Restore`) and the test AD object if still present.
3. Keep `VLAB-HV01`, `AG-INFRA` and `SB-APP01` for labs 04-02 and 04-03, or remove them (removing the virtual lab also removes its proxy appliance and isolated switch on HV01).
4. Or revert VBR01, HV01 and the nested VMs to their pre-lab checkpoints.
