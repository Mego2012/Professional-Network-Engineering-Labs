# Lab 03-04 — File Server Recovery Drill: Ransomware Rollback, Instant File Share Recovery and Bare-Metal Recovery of an Agent-Protected Server

**Scope:** Exam — VMCE+ (VBR v13). Remote bare metal recovery and the web UI steps are v13 features.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-03-04-agent-and-file-share-recovery-drill` |
| Track / Module | Veeam — [03 Backup Jobs and Agents](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — timed incident drill with measured RPO/RTO, fault injection and evidence |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence (remote bare metal recovery needs the Advanced/Premium package — check what your trial includes); lab 03-02 objects; Veeam Recovery Media ISO built by VBR; Windows Server evaluation (180-day, free) — details in section 3 |
| Exam mapping | VMCE+ 1.5 Veeam agents (bare-metal recovery); 1.6 Unstructured data recovery; 1.12 Restore scenarios; 1.16 Troubleshooting and support |
| Validation status | Static review — scripts checked with the PowerShell parser only; not executed |

## 1. Objective

- Respond to a simulated ransomware attack on a file share with the **least data loss** and **least user downtime**: pick between *instant file share recovery*, *roll back to a point in time*, *restore entire share* and *restore files*.
- Run **instant file share recovery** (SMB, read/write publish from the mount server) so users can keep working, then stop publishing.
- **Roll back** only the encrypted files to the last clean restore point and verify with a SHA-256 manifest.
- Rebuild a lost agent-protected server on new hardware with **Veeam Recovery Media** (local BMR) — or **remote bare metal recovery** from the web UI if licensed — and verify domain membership, share and data.
- Measure **RPO** and **RTO** against targets, collect a support-ready evidence pack, and fix two injected faults.

## 2. Scenario

Targets agreed with the business for SRV-FS02: **RPO ≤ 24 h** for the share (daily job) and **RTO ≤ 60 min** for
users to have working access to their files, **≤ 4 h** to have the server rebuilt. At 10:15 a user opens a
malicious attachment; files on `\\srv-fs02\Projects` are encrypted. Later in the day the server's system disk fails
(simulated by deleting the VM's C: disk). You are the on-call backup engineer and must keep a written timeline.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, proxy, **mount server**, repositories | Windows Server 2025 evaluation + VBR v13 (trial) | 4 / 8 GB | 1 |
| SRV-FS02 | File server with Veeam Agent (lab 03-02) | Windows Server 2025 evaluation, UEFI | 2 / 4 GB / 60 + 40 GB | 1 |
| SRV-FS02-NEW | Replacement "hardware" for BMR | Empty UEFI VM, boots the recovery ISO | 2 / 4 GB / 60 + 40 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| ADM01 | User and admin workstation, browser for the VBR web UI | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Licence notes (from the v13 Help Center): remote bare metal recovery is launched only from the **web UI** and requires
a Veeam Data Platform **Advanced or Premium** licence; Community Edition does not include it. Local BMR from recovery
media works without it. Check the trial licence package you received.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        ADM01["ADM01 10.0.100.30<br/>user + web UI"]
        VBR01["VBR01 10.0.100.40<br/>mount server, LAB-REPO-01"]
        FS02["SRV-FS02 10.0.100.22<br/>(attacked, later lost)"]
        NEW["SRV-FS02-NEW<br/>boots Recovery Media<br/>becomes 10.0.100.22"]
    end
    ADM01 -- "\\\\vbr01\\Projects published<br/>(instant file share recovery)" --> VBR01
    VBR01 == "rollback changed files" ==> FS02
    VBR01 == "bare-metal restore" ==> NEW
    NEW -- "Ethernet - LAB-SW:port14" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS02 / SRV-FS02-NEW (after restore) | Ethernet | 10.0.100.22/24 | 10.0.100.1 | 10.0.100.10 |
| SRV-FS02-NEW (recovery environment, before restore) | Ethernet | 10.0.100.24/24 (static, typed in the recovery UI) | 10.0.100.1 | 10.0.100.10 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Get-VbrDrillEvidence.ps1](scripts/Get-VbrDrillEvidence.ps1) | VBR01 | Read-only: exports agent, file and restore sessions and computes RPO/RTO from your timeline |
| [../vbr-lab-03-02-file-server-agent-and-file-share-backup/scripts/New-LabShareData.ps1](../vbr-lab-03-02-file-server-agent-and-file-share-backup/scripts/New-LabShareData.ps1) | SRV-FS02 | Manifest, **simulated** encryption (`-Action Encrypt`), verification |
| [../vbr-lab-03-03-file-share-archive-copy-and-restore/scripts/Measure-VbrFileRestore.ps1](../vbr-lab-03-03-file-share-archive-copy-and-restore/scripts/Measure-VbrFileRestore.ps1) | ADM01 / SRV-FS02 | Hash check of a published or restored share |

## 8. Implementation Steps

### Part A — Preparation (not timed)

1. Make sure `AJ-FS02-OS` and `FB-PROJECTS` have at least two successful runs. Run `FB-PROJECTS` once more now and
   then, on SRV-FS02, freeze the baseline: `.\New-LabShareData.ps1 -Action Manifest`. Copy
   `C:\LabManifest\projects-manifest.csv` to `C:\Drill\03-04\` on VBR01 (the manifest must survive the server loss).
2. Create the recovery media for SRV-FS02: *Inventory → Physical Infrastructure → PG-FS02 → SRV-FS02 → Create
   Recovery Media*; include network and storage drivers of the host; save the ISO to `C:\Drill\03-04\VeeamRecoveryMedia_SRV-FS02.iso`.
   If your licence allows remote BMR, enable **remote bare metal recovery** in the media options.
3. Write down the targets from section 2 in your drill log and start a clock.

### Part B — Incident 1: ransomware on the share (timed)

4. **T0 (attack).** On SRV-FS02 run `.\New-LabShareData.ps1 -Action Encrypt -Count 300` and note the printed time.
   Then run `-Action Change -Count 10` to simulate legitimate user work *after* the attack (these files must not be
   lost blindly — discuss).
5. **Detect.** From ADM01 open the share: `.locked` files and the ransom note. Record *DetectedTime*. Isolate: on
   SRV-FS02 `Revoke-SmbShareAccess -Name Projects -AccountName 'CORP\Domain Users' -Force` (users lose access).
6. **Decide (write down the reasoning).** Compare the four restore options for this case: restore entire share
   (slow, overwrites post-attack work), restore files (needs to know which files), **roll back to a point in time**
   (reverts only files changed after the chosen point), **instant file share recovery** (immediate access to a
   point-in-time copy while you clean up).
7. **Keep users working — instant file share recovery.** *Home → Backups → File share → FB-PROJECTS → Instant
   Recovery* (or the web UI): choose the restore point **before T0**, mount server **manual: VBR01**, access
   permissions: `CORP\Domain Users` read/write, reason "INC-0304 ransomware". On ADM01 open the published path shown in
   *Home → Instant Recovery* and run `Measure-VbrFileRestore.ps1 -RestoredPath <published path> -ManifestPath ...`
   → must show `Missing = 0`. Record *UsersWorkingTime*. Note the limits from the Help Center: files over 1 GB are
   read-only, folders cannot be renamed, administrators of the mount server can read the data.
8. **Clean the source.** On SRV-FS02 delete the ransom note and `*.locked` files
   (`Get-ChildItem D:\Shares\Projects -Recurse -Filter *.locked | Remove-Item`). Explain why deleting `.locked` files
   is safe only because a backup copy of the original names exists.
9. **Roll back.** *FB-PROJECTS → Restore → Roll back to a point in time* → restore point before T0 → target the
   original share. Then on SRV-FS02 `.\New-LabShareData.ps1 -Action Verify` → `Missing = 0`, `RansomArtifacts = 0`;
   the 10 post-attack edits are reported as *Changed* only if they were rolled back — record what happened to them.
10. **Stop publishing** the instant recovery share, restore share permissions
    (`Grant-SmbShareAccess -Name Projects -AccountName 'CORP\Domain Users' -AccessRight Change -Force`), record
    *RecoveredTime*. Run the evidence script on VBR01:

```powershell
.\Get-VbrDrillEvidence.ps1 -Since (Get-Date).AddHours(-3) -IncidentTime '<T0>' -DetectedTime '<detected>' -RecoveredTime '<users working>' -RtoTargetMinutes 60
```

### Part C — Incident 2: server loss and bare-metal recovery (timed)

11. **T0 (loss).** Run `AJ-FS02-OS` once (last good point), then shut down SRV-FS02 and **detach/delete its C: VHDX**
    (keep D: — in a real failure you would restore both; here D: also comes back from the agent image if you included
    it, otherwise from `FB-PROJECTS`). Disconnect SRV-FS02's network adapter so it can never return.
12. **Boot replacement hardware.** Create SRV-FS02-NEW (UEFI, Secure Boot template *Microsoft Windows*, same disk
    sizes), attach the recovery ISO, boot. In the recovery environment configure the network statically
    (10.0.100.24/24, DNS 10.0.100.10).
13. **Restore — choose one path and note why:**
    - *Local BMR:* *Bare Metal Recovery → Network storage → Veeam backup repository* → server `vbr01.corp.example.com`,
      default port proposed by the dialog (the v13 ports table lists TCP 10005 from a Windows agent to the backup
      server, and 6162 to the repository), credentials typed in the dialog → select `AJ-FS02-OS` and the restore point → *Manual restore* to map
      system volumes to the new disk → restore → reboot.
    - *Remote BMR (licensed):* on ADM01 open the VBR **web UI** → *Inventory → Protection Groups → Remote Bare Metal
      Recovery*, compare the **connection code** shown on the appliance with the one in the console, launch the
      wizard, choose machine, restore point and volume allocation, give a reason.
14. **Bring it into service.** After reboot SRV-FS02-NEW boots as SRV-FS02: set IP 10.0.100.22, check `Test-ComputerSecureChannel`
    (repair with `Test-ComputerSecureChannel -Repair -Credential (Get-Credential)` if the machine password changed
    after the restore point), recreate/verify the `Projects` share, restore D: data from `FB-PROJECTS` if it was not
    in the agent backup, and run `Measure-VbrFileRestore.ps1` against the manifest copy on VBR01. Rescan `PG-FS02`
    and run `AJ-FS02-OS` — the agent continues the chain (or starts a new one: record which). Record *RecoveredTime*.
15. Run `Get-VbrDrillEvidence.ps1` again with the Part C times and `-RtoTargetMinutes 240`.

## 9. Verification

| # | Criterion | Target | Check |
|---|---|---|---|
| 1 | Users working from a clean copy after the attack | ≤ 60 min from T0 | Timeline (`UsersWorkingTime - IncidentTime`) |
| 2 | Share fully cleaned after rollback | `Missing = 0`, `RansomArtifacts = 0` | `New-LabShareData.ps1 -Action Verify` |
| 3 | RPO of incident 1 | ≤ 24 h | `Get-VbrDrillEvidence.ps1` → `RpoMet = True` |
| 4 | Instant recovery share unpublished, permissions restored | — | *Home → Instant Recovery* empty; `Get-SmbShareAccess Projects` |
| 5 | SRV-FS02 rebuilt on new hardware, domain trust OK | ≤ 4 h from T0 | `Test-ComputerSecureChannel` → True; timeline `RtoMet = True` |
| 6 | Share data after BMR matches the manifest | `Missing = 0` | `Measure-VbrFileRestore.ps1` |
| 7 | Agent job runs successfully after recovery | Success | `Get-VBRComputerBackupJobSession -Name AJ-FS02-OS` |
| 8 | Evidence pack and written decision log | 3 CSV + timeline per incident | `C:\Drill\03-04` |

## 10. Expected Output

Representative output.

```text
PS C:\Drill> .\Get-VbrDrillEvidence.ps1 -Since (Get-Date).AddHours(-3) -IncidentTime '2026-12-22 10:15' -DetectedTime '2026-12-22 10:24' -RecoveredTime '2026-12-22 10:52' -RtoTargetMinutes 60

IncidentTime     : 22/12/2026 10:15:00
DetectedTime     : 22/12/2026 10:24:00
RecoveredTime    : 22/12/2026 10:52:00
LastGoodBackup   : 22/12/2026 09:41:12
RpoMinutes       : 34
RpoMet           : True
RtoMinutes       : 37
RtoMet           : True
DetectionMinutes : 9

Evidence written to C:\Drill\03-04 (agent 5, file 5, restore 2 sessions)
```

## 11. Troubleshooting Scenarios

### Fault A — Rollback restores encrypted files

- **Break it:** run `FB-PROJECTS` **after** T0 (before you notice), then roll back to the *latest* point.
- **Symptoms:** rollback succeeds, but `-Action Verify` still shows hundreds of *Missing* (renamed to `.locked`) files.
- **Diagnose:** compare the restore point time with T0; the latest point already contains encrypted data.
- **Fix:** roll back to the last point **before** T0. Lesson: the RPO of a ransomware recovery is set by the last *clean* point, which is why detection time matters and why scheduled jobs after an attack must be paused (disable `FB-PROJECTS` during the incident).

### Fault B — Recovery environment cannot reach the repository

- **Break it:** in the recovery environment leave the NIC on DHCP (no DHCP on LAB-SW), or on VBR01 block inbound TCP 10005 (agent → backup server in the v13 ports table).
- **Symptoms:** *Network storage → Veeam backup repository* fails to connect; remote BMR appliance never appears in the web UI.
- **Diagnose:** recovery environment *Tools → Command prompt*: `ipconfig`, `ping 10.0.100.40`; on VBR01 `Get-NetFirewallRule -Direction Inbound | Where-Object DisplayName -like '*Veeam*'`.
- **Fix:** static IP and DNS in the recovery UI; restore the Veeam firewall rules. Remote BMR also does not support NAT.

### Fault C — Restored server lost its domain trust

- **Break it:** before Part C, reset the computer account of SRV-FS02 on DC01 (`Reset-ComputerMachinePassword` from the server after the backup, or reset the account in ADUC).
- **Symptoms:** after BMR, logon with domain accounts fails: "The trust relationship between this workstation and the primary domain failed".
- **Fix:** log on with the local administrator, `Test-ComputerSecureChannel -Repair -Credential (Get-Credential)`. Lesson: BMR restores the machine password as of the restore point.

For any unresolved error collect logs: *Menu → Help → Support Information* (Export Logs wizard) on VBR01, and from the
recovery environment *Tools → Export logs* to a USB/network folder. Logs on SRV-FS02 are under
`C:\ProgramData\Veeam\Endpoint`.

## 12. Final Solution

- Incident 1: instant file share recovery published the pre-attack point from VBR01 within the RTO; rollback to the last clean point removed all ransomware artifacts; publishing stopped; `FB-PROJECTS` re-enabled.
- Incident 2: SRV-FS02 rebuilt on SRV-FS02-NEW from `AJ-FS02-OS` via Veeam Recovery Media (local or remote BMR), domain trust verified, share data verified, agent job running again.
- Evidence pack in `C:\Drill\03-04` — [Get-VbrDrillEvidence.ps1](scripts/Get-VbrDrillEvidence.ps1).

## 13. Lessons Learned

- For ransomware on a share, **rollback** beats "restore entire share": it touches only changed files and keeps post-point work outside the attacked set — but you must choose a point **before** the attack.
- **Instant file share recovery** buys user access time; it is not the cleanup. Stop publishing when done — the published data is readable by the mount server's administrators.
- Pause scheduled backups of an attacked source, or the newest restore points fill with encrypted data and short retention pushes the clean points out.
- Create and test **recovery media** before you need it; keep the manifest and the ISO off the server that may die.
- A drill is only useful with a written timeline and measured RPO/RTO.

## 14. Cleanup and Reset

1. Make sure no file share is still published (*Home → Instant Recovery*) and that `FB-PROJECTS` and `AJ-FS02-OS` are enabled.
2. Decide which SRV-FS02 to keep: delete the old (disconnected) VM or the rebuilt one; never run both on the network (same name and SID).
3. Remove `C:\Drill\03-04` and the recovery ISO when finished (the ISO contains drivers and network settings).
4. Reset the share data: `.\New-LabShareData.ps1 -Action Verify`; if needed delete `D:\Shares\Projects` and run `-Action Seed` again, then run `FB-PROJECTS` for a fresh baseline.
5. Or revert all lab VMs to the checkpoints taken before Part A.
