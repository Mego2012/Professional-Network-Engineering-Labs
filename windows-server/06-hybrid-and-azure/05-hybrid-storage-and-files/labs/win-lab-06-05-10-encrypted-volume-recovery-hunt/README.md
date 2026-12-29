# Lab 06-05-10 — Encrypted Volume Recovery Hunt: Recovery-Mode Boot, Missing Escrow, Moved Data Disk, Damaged Metadata with repair-bde and Rotation Audit

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-10-encrypted-volume-recovery-hunt` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — five incidents, instructor fault steps, answer key |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (instructor steps use Hyper-V cmdlets on the host) |
| Requirements | Completed lab 06-05-08; Windows Server 2025 x3; three extra VHDX — section 3 |
| Exam mapping | AZ-802 5.3.j, 5.3.k, 7.2.g (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 BitLocker recovery |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

> **Safety.** Incident 4 deliberately overwrites the start of a **lab VHDX**. Run the instructor step only against the
> 2 GB `ARCH` disk created for this lab, never against a host or production disk.

## 1. Objective

- Recover a server stuck at the BitLocker recovery screen by matching the Key ID with the right AD record among stale ones.
- Find and fix volumes whose recovery information never reached AD DS.
- Unlock a data disk moved to another server, and decide what protectors it should have afterwards.
- Rebuild a volume with damaged BitLocker metadata using `repair-bde` and a recovery password or key package.
- Audit escrow and rotation across servers and produce a clean state.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | SRV-APP01 boots without the recovery screen and `C:` has `Tpm` + one new `RecoveryPassword` | `Get-BitLockerVolume C:` |
| S2 | `Get-LabBitLockerAudit.ps1` shows **no** `NOT ESCROWED` rows | Audit output |
| S3 | The HR disk on SRV-APP02 is unlocked, has a new recovery password escrowed under **SRV-APP02**, auto-unlock on | Audit + `Get-BitLockerVolume` |
| S4 | `RESTORE` volume contains the 20 test files of `ARCH` with identical hashes | `Get-FileHash` comparison file |
| S5 | Every recovery password revealed during the lab is rotated; stale AD records reviewed and removed | Audit output after clean-up |

## 2. Scenario

After a weekend of maintenance the on-call engineer reports: SRV-APP01 asks for a recovery key at boot, the HR disk
was moved to SRV-APP02 "and is locked", and the archive volume shows as RAW. Internal audit asks at the same time for
proof that every encrypted volume is recoverable and that used passwords are rotated.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, escrow store | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-APP01 | Encrypted server (C:, E:, F: = ARCH) | Windows Server 2025, Gen 2, vTPM | 2 / 4 GB | 1 |
| SRV-APP02 | Receives the HR disk; repair target `RESTORE` | Windows Server 2025, Gen 2, vTPM | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Starting state: [lab 06-05-08](../win-lab-06-05-08-bitlocker-server-volumes/README.md) complete (GPO, encrypted SRV-APP01).
- Windows Server 2025 evaluation (180-day, free) x3; Hyper-V host access for the instructor.
- VHDX files: `HR` (4 GB, encrypted, auto-unlock on SRV-APP01), `ARCH` (2 GB, encrypted, 20 test files), `RESTORE` (3 GB, empty).

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10<br/>msFVE-RecoveryInformation<br/>(SRV-APP01, SRV-APP02)"] --- SW["LAB-SW 10.0.100.0/24"]
    SW --- A1["SRV-APP01 10.0.100.60<br/>C: vTPM · F: ARCH (damaged)"]
    SW --- A2["SRV-APP02 10.0.100.61<br/>HR disk (moved) · RESTORE"]
    A1 -. "HR.vhdx moved by instructor" .-> A2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV-APP01 | Ethernet | 10.0.100.60/24 | 10.0.100.10 |
| SRV-APP02 | Ethernet | 10.0.100.61/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Get-LabBitLockerAudit.ps1](scripts/Get-LabBitLockerAudit.ps1) | DC01 or an admin host with RSAT + WinRM to the servers | Read-only: escrow status per recovery password, age, stale AD records |

## 8. Implementation Steps

### Task 1 — Baseline (before the instructor starts)

On SRV-APP01 create `HR` (E:, auto-unlock) and `ARCH` (F:) as in lab 06-05-08, put 20 files on `F:` and store
`Get-FileHash F:\* | Export-Csv C:\Lab\arch-hashes.csv` **on DC01** (not on the volume that will be damaged).
Run the audit and keep the output: `.\Get-LabBitLockerAudit.ps1 -ComputerName SRV-APP01, SRV-APP02`.

### Task 2 — Instructor injects (answer key material)

Run on the indicated machine; learners look away.

```powershell
# I1 - SRV-APP01: create two stale recovery records, then change the measured boot path (Hyper-V host)
#   (on SRV-APP01) 1..2 | % { Add-BitLockerKeyProtector C: -RecoveryPasswordProtector | Out-Null }
#   back up all of them, then remove the two new protectors again -> stale AD records remain
Stop-VM SRV-APP01; Set-VMFirmware SRV-APP01 -EnableSecureBoot Off; Start-VM SRV-APP01

# I2 - SRV-APP01 (after I1 is solved): unlink the escrow GPO, gpupdate, add a 1 GB volume G: and encrypt it
#   Enable-BitLocker G: -RecoveryPasswordProtector -UsedSpaceOnly ; relink the GPO afterwards

# I3 - Hyper-V host: move HR.vhdx from SRV-APP01 to SRV-APP02
Remove-VMHardDiskDrive -VMName SRV-APP01 -ControllerType SCSI -ControllerNumber 0 -ControllerLocation 1
Add-VMHardDiskDrive -VMName SRV-APP02 -Path D:\Lab\HR.vhdx

# I4 - Hyper-V host: overwrite the first 64 KiB of the ARCH partition (ARCH.vhdx only!)
Stop-VM SRV-APP01
$d = Mount-VHD D:\Lab\ARCH.vhdx -Passthru | Get-Disk
if ($d.Size -gt 3GB) { throw 'Not the 2 GB ARCH disk - abort.' }
$p = Get-Partition -DiskNumber $d.Number | Where-Object Type -eq 'Basic'
$fs = [IO.File]::Open("\\.\PhysicalDrive$($d.Number)", 'Open', 'ReadWrite')
$fs.Position = $p.Offset; $fs.Write((New-Object byte[] 65536), 0, 65536); $fs.Close()
Dismount-VHD D:\Lab\ARCH.vhdx; Start-VM SRV-APP01
```

### Task 3 — Work the incidents

| # | Report | Start with |
|---|---|---|
| 1 | SRV-APP01 shows the BitLocker recovery screen | Key ID on screen; `Get-ADObject` records for SRV-APP01 sorted by `whenCreated` |
| 2 | Audit: a volume is not recoverable | `Get-LabBitLockerAudit.ps1`; `gpresult /r`; `Backup-BitLockerKeyProtector` |
| 3 | HR disk locked on SRV-APP02 | `Get-BitLockerVolume` on SRV-APP02; which computer object holds the HR record? |
| 4 | ARCH shows RAW on SRV-APP01 | `manage-bde -status` (volume not recognised), `Get-Volume`; `repair-bde` |
| 5 | Rotation | Audit again after 1–4; list every password typed today |

Recovery commands you will need:

```powershell
# 3 - SRV-APP02
Unlock-BitLocker -MountPoint H: -RecoveryPassword (Read-Host 'HR recovery password')
Add-BitLockerKeyProtector H: -RecoveryPasswordProtector; # then Backup-BitLockerKeyProtector for the new id (escrows under SRV-APP02)
Enable-BitLockerAutoUnlock H:                             # requires SRV-APP02's OS volume to be encrypted

# 4 - SRV-APP02 with ARCH.vhdx attached as a second disk, RESTORE as R:
repair-bde \\?\Volume{<ARCH volume GUID>}\ R: -rp (Read-Host 'ARCH recovery password') -Force
```

If `repair-bde` reports that it cannot find usable metadata with the password, use the **key package** escrowed in AD
DS (GPO option *recovery passwords and key packages*; export it with the sample script in Microsoft's BitLocker
recovery documentation) and run `repair-bde ... -kp <path-to-key-package>`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-BitLockerVolume C:` on SRV-APP01; reboot twice | Protection On, `Tpm` + new `RecoveryPassword`; no recovery screen |
| S2/S5 | `Get-LabBitLockerAudit.ps1 -ComputerName SRV-APP01, SRV-APP02` | No `NOT ESCROWED`, no `STALE AD RECORD` |
| S3 | `Get-BitLockerVolume H:` on SRV-APP02 | Unlocked, `AutoUnlockEnabled True` |
| S4 | `Compare-Object (Import-Csv C:\Lab\arch-hashes.csv).Hash (Get-FileHash R:\*).Hash` | No differences |

## 10. Expected Output

```text
PS> .\Get-LabBitLockerAudit.ps1 -ComputerName SRV-APP01, SRV-APP02    # during incidents 1-3
Computer  Volume KeyId    State                       Escrowed AgeDays Finding
--------  ------ -----    -----                       -------- ------- -------
SRV-APP01 C:     5E2A91C0 FullyEncrypted/Unlocked     True           3 OK
SRV-APP01 G:     A07733D4 FullyEncrypted/Unlocked     False            NOT ESCROWED
SRV-APP01 -      19C4BB02 record only                 True           0 STALE AD RECORD
SRV-APP01 -      D2F01E77 record only                 True           0 STALE AD RECORD
SRV-APP02 H:     7B3C0A11 FullyEncrypted/Locked       False            NOT ESCROWED   <- record is under SRV-APP01
```

```text
PS> repair-bde \\?\Volume{...}\ R: -rp ******-******-... -Force
LOG INFO: 0x0000002a  Opening volume \\?\Volume{...}\ for reading
LOG INFO: 0x0000002b  Found BitLocker metadata ... Decrypting data ...
Repair successful.
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| # | Root cause | Fix | Prevention |
|---|---|---|---|
| 1 | Secure Boot change altered the TPM measurements; several AD records exist, only one matches the Key ID shown | Enter the password whose record name contains the displayed Key ID; re-enable Secure Boot; `manage-bde -protectors -add C: -tpm` if the TPM protector was removed; rotate the used password | `Suspend-BitLocker -RebootCount 1` before firmware changes |
| 2 | Volume encrypted while the escrow GPO was not applied | `Backup-BitLockerKeyProtector -MountPoint G: -KeyProtectorId <id>`; investigate why the GPO was unlinked | Keep "do not enable until stored in AD DS"; audit regularly |
| 3 | Auto-unlock keys are tied to the original server's OS volume; the record is stored under SRV-APP01's computer object | Unlock with the SRV-APP01 record; add a new recovery password and escrow it under SRV-APP02; enable auto-unlock; remove the old protector | Move disks with a runbook that re-keys on the destination |
| 4 | Boot sector of the BitLocker volume overwritten; metadata copies survive | `repair-bde` to `RESTORE` with `-rp` (or `-kp`); verify hashes; re-encrypt `RESTORE` and escrow | Key packages escrowed; volume-level backups |
| 5 | Passwords revealed in 1 and 3 still valid; stale records clutter AD | Rotate (add → escrow → remove old); delete reviewed stale records | Rotation procedure in every recovery runbook |

</details>

## 12. Final Solution

SRV-APP01 boots normally with Secure Boot on and fresh protectors; G: is escrowed; the HR disk lives on SRV-APP02 with
its own escrowed recovery password and auto-unlock; ARCH data was recovered with `repair-bde` into `RESTORE` with
matching hashes; the audit is clean and all revealed passwords are rotated.

## 13. Lessons Learned

- Key IDs are the join key between the recovery screen and AD DS — stale records make recovery slow and error-prone.
- Escrow must be enforced, then verified by audit; "it was configured" is not evidence.
- Moved disks keep their protectors but lose auto-unlock; re-key them on the new host.
- BitLocker keeps redundant metadata; `repair-bde` plus a key package recovers more than people expect.

## 14. Cleanup and Reset

```powershell
# Hyper-V host
Set-VMFirmware SRV-APP01 -EnableSecureBoot On
Remove-VMHardDiskDrive -VMName SRV-APP02 -ControllerType SCSI -ControllerNumber 0 -ControllerLocation 1
Remove-Item D:\Lab\HR.vhdx, D:\Lab\ARCH.vhdx, D:\Lab\RESTORE.vhdx      # only the lab disks
# DC01: remove msFVE-RecoveryInformation objects of SRV-APP01/02 created by this lab after review
```

Or revert all three VMs to their pre-lab checkpoints and delete the extra VHDX files.
