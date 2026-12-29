# Lab 06-05-08 — BitLocker on Server Volumes: vTPM OS Volume, Data Volume Auto-Unlock, AD DS Escrow, Recovery-Password Unlock and Rotation

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-08-bitlocker-server-volumes` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Hyper-V (Gen 2 + vTPM) or VMware Workstation 17 (vTPM) |
| Requirements | Windows Server 2025 evaluation x2; vTPM-capable hypervisor — section 3 |
| Exam mapping | AZ-802 5.3.j, 5.3.k, 7.2.g (first-level checks) — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 BitLocker |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Install BitLocker on Windows Server and configure an escrow GPO that refuses encryption until AD DS has the recovery password.
- Encrypt the OS volume with the vTPM and the data volume with a recovery password plus auto-unlock.
- Find the recovery password in AD DS by its Key ID and unlock a locked data volume with it.
- Suspend BitLocker safely for maintenance and rotate a recovery password after it has been used.

## 2. Scenario

SRV-APP01 holds HR exports on `E:` and will be moved to a co-location site. Audit requires encryption at rest, recovery
information held centrally (not on paper) and a tested recovery procedure before the move.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, GPO, RSAT BitLocker viewer | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-APP01 | Encrypted server, `C:` and data volume `E:` | Windows Server 2025, Gen 2, Secure Boot, vTPM, + 10 GB VHDX | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2.
- Hyper-V: *Settings > Security > Enable Trusted Platform Module* on a Gen 2 VM (`Set-VMKeyProtector -VMName SRV-APP01 -NewLocalKeyProtector; Enable-VMTPM -VMName SRV-APP01`). VMware Workstation 17: add a TPM (requires VM encryption).
- 10 GB data VHDX for SRV-APP01; `RSAT-Feature-Tools-BitLocker-RemoteAdminTool` on DC01 for the *BitLocker Recovery* tab.

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10<br/>GPO: BitLocker escrow<br/>msFVE-RecoveryInformation"] --- SW["LAB-SW 10.0.100.0/24"] --- APP["SRV-APP01 10.0.100.60<br/>C: TPM + RP · E: RP + auto-unlock<br/>XTS-AES 256"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV-APP01 | Ethernet | 10.0.100.60/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Enable-LabServerBitLocker.ps1](scripts/Enable-LabServerBitLocker.ps1) | SRV-APP01 | Checks the TPM, encrypts C: (TPM + recovery password) and E: (recovery password + auto-unlock), escrows both; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Escrow GPO (DC01)

Create GPO `SEC-BitLocker-Servers`, link it to the servers OU, and set under *Computer Configuration > Policies >
Administrative Templates > Windows Components > BitLocker Drive Encryption*:

| Policy | Setting |
|---|---|
| *Choose drive encryption method and cipher strength (Windows 10 [Version 1511] and later)* | OS and fixed: XTS-AES 256 |
| *Operating System Drives > Choose how BitLocker-protected operating system drives can be recovered* | Enabled; allow 48-digit recovery password; **Save to AD DS**: recovery passwords and key packages; **Do not enable BitLocker until recovery information is stored in AD DS** |
| *Fixed Data Drives > Choose how BitLocker-protected fixed drives can be recovered* | Same options for fixed drives |

### Task 2 — Feature and data volume (SRV-APP01)

```powershell
Install-WindowsFeature BitLocker -IncludeManagementTools -Restart
# after restart
Initialize-Disk 1 -PartitionStyle GPT; New-Partition 1 -UseMaximumSize -DriveLetter E | Format-Volume -FileSystem NTFS -NewFileSystemLabel HR
gpupdate /force; gpresult /r /scope computer | Select-String BitLocker
Get-Tpm | Select-Object TpmPresent, TpmReady
```

### Task 3 — Encrypt

```powershell
.\Enable-LabServerBitLocker.ps1 -WhatIf
.\Enable-LabServerBitLocker.ps1
manage-bde -status
```

### Task 4 — Find the escrowed password (DC01)

```powershell
$c = Get-ADComputer SRV-APP01
Get-ADObject -SearchBase $c.DistinguishedName -Filter 'objectClass -eq "msFVE-RecoveryInformation"' -Properties msFVE-RecoveryPassword, whenCreated |
  Select-Object Name, whenCreated
```

The object name contains the date and the **Key ID** (GUID). Read the password itself in *ADUC > SRV-APP01 >
BitLocker Recovery* — only Domain Admins (or delegated groups) can read `msFVE-RecoveryPassword`.

### Task 5 — Lock and recover the data volume

```powershell
Disable-BitLockerAutoUnlock -MountPoint E:
Lock-BitLocker -MountPoint E: -ForceDismount
Get-BitLockerVolume E: | Select-Object LockStatus
(Get-BitLockerVolume E:).KeyProtector | Where-Object KeyProtectorType -eq RecoveryPassword | Select-Object KeyProtectorId
Unlock-BitLocker -MountPoint E: -RecoveryPassword (Read-Host 'Recovery password from AD DS')
Enable-BitLockerAutoUnlock -MountPoint E:
```

Match the Key ID shown by the volume with the AD record before typing — servers often have several old records.

### Task 6 — Rotate the used password

```powershell
$old = (Get-BitLockerVolume E:).KeyProtector | Where-Object KeyProtectorType -eq RecoveryPassword
Add-BitLockerKeyProtector -MountPoint E: -RecoveryPasswordProtector | Out-Null
$new = (Get-BitLockerVolume E:).KeyProtector | Where-Object { $_.KeyProtectorType -eq 'RecoveryPassword' -and $_.KeyProtectorId -ne $old.KeyProtectorId }
Backup-BitLockerKeyProtector -MountPoint E: -KeyProtectorId $new.KeyProtectorId
Remove-BitLockerKeyProtector -MountPoint E: -KeyProtectorId $old.KeyProtectorId
```

Add and escrow the new password **before** removing the old one, so the volume always has a recoverable protector.

### Task 7 — Maintenance without a recovery prompt

```powershell
Suspend-BitLocker -MountPoint C: -RebootCount 1
Restart-Computer          # pretend this is a firmware update
Get-BitLockerVolume C: | Select-Object ProtectionStatus    # back to On after the counted reboot
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Encryption | `Get-BitLockerVolume` | C: and E: `FullyEncrypted`, `XtsAes256`, Protection On |
| Protectors | `(Get-BitLockerVolume C:).KeyProtector` | `Tpm`, `RecoveryPassword`; E: `RecoveryPassword`, `ExternalKey` (auto-unlock) |
| Escrow | `Get-ADObject ... msFVE-RecoveryInformation` | One record per current protector (plus older ones) |
| Rotation | Key IDs on E: vs AD | New Key ID present in AD; old protector gone from the volume |
| Auto-unlock | `Get-BitLockerVolume E: \| Select AutoUnlockEnabled` | True |

## 10. Expected Output

```text
PS> manage-bde -status E:
Volume E: [HR]
    Conversion Status:    Used Space Only Encrypted
    Percentage Encrypted: 100.0%
    Encryption Method:    XTS-AES 256
    Protection Status:    Protection On
    Lock Status:          Unlocked
    Key Protectors:
        Numerical Password
        External Key (Required for automatic unlock)
```

## 11. Troubleshooting Scenarios

| # | How to break it | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | Unlink the GPO, `gpupdate`, then try `Enable-BitLocker` on a new volume | Encryption starts but no AD record appears | `gpresult`; `Get-ADObject` returns nothing new | Escrow policy not applied | Relink, `gpupdate`, then `Backup-BitLockerKeyProtector` for existing protectors |
| 2 | Disable the vTPM on the powered-off VM | `Enable-BitLocker -TpmProtector` fails; or at boot the recovery screen appears if C: was already encrypted | `Get-Tpm` → `TpmPresent False` | No TPM to seal the key | Re-enable the vTPM; enter the recovery password once; `manage-bde -protectors -add C: -tpm` |
| 3 | `Disable-BitLockerAutoUnlock -MountPoint E:` and restart | E: is locked after boot, apps fail | `Get-BitLockerVolume E:` → `LockStatus Locked` | Auto-unlock removed | Unlock with the recovery password; re-enable auto-unlock |

## 12. Final Solution

Both volumes use XTS-AES 256; `C:` is protected by the vTPM plus a recovery password, `E:` by a recovery password plus
auto-unlock; every current protector is escrowed in AD DS; the password used in task 5 has been rotated, and the
maintenance procedure uses `Suspend-BitLocker -RebootCount`.

## 13. Lessons Learned

- Enforce escrow by policy *before* encrypting; adding it afterwards is a manual clean-up.
- Recovery depends on matching the Key ID — keep AD records tidy and know who can read them.
- Rotate a recovery password once it has been revealed.
- Suspend, do not disable, BitLocker for firmware and boot changes.

## 14. Cleanup and Reset

```powershell
Disable-BitLocker -MountPoint E:, C:        # decryption runs in the background; watch manage-bde -status
Remove-GPO -Name SEC-BitLocker-Servers
```

Faster: revert SRV-APP01 to the pre-lab checkpoint and delete its `msFVE-RecoveryInformation` objects from AD DS
(`Get-ADObject ... | Remove-ADObject`) so later labs start without stale records.
