# Lab 05-01 — Security Baseline, SMB Hardening, Windows LAPS and Local Admin Audit

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-baseline-hardening-and-laps` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Microsoft Security Compliance Toolkit (free); not CML-Free compatible |
| Exam mapping | AZ-802 — secure Windows Server OS (modern); 70-742 / 70-740 (legacy MCSA) |
| Validation status | Static review — scripts and steps not executed in a live lab |

## 1. Objective

- Import a Microsoft Security Compliance Toolkit baseline into AD and link it to a pilot OU.
- Measure the hardening state of servers before and after with a repeatable script.
- Remove SMBv1, require SMB signing on server and client and encrypt a sensitive share.
- Deploy Windows LAPS with AD password encryption and retrieve a password as an authorized reader.
- Audit local Administrators membership and remediate an unapproved entry.

## 2. Scenario

An internal audit at `corp.example.com` found that every member server uses the same local
Administrator password set during imaging, that SMBv1 is still installed on an old file server
(SRV01), and that a former contractor's account is a local administrator on SRV02. The security
team asks you to bring the server tier to the Microsoft baseline, prove it with a report, and put
local administrator passwords under Windows LAPS readable only by the Tier 1 admin group.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS, forest root `corp.example.com`, DFL 2016 or higher | Windows Server 2022/2025 Datacenter (Desktop Experience) | 2 / 4 GB | 1 |
| SRV01 | Member server, file shares | Windows Server 2022/2025 Standard (Server Core) | 2 / 2 GB | 1 |
| SRV02 | Member server, management host (RSAT, SCT tools) | Windows Server 2022/2025 Standard (Desktop Experience) | 2 / 4 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch / VMware LAN segment / VirtualBox internal network | — | 1 |

Prerequisite: the domain from [Module 02-01](../../../../02-active-directory/01-adds-deployment/README.md)
with OU `OU=Servers,DC=corp,DC=example,DC=com`, child OU `OU=Pilot`, and the global group
`GG-Tier1-Admins`. Download the *Windows Server 2022 (or 2025) Security Baseline* and *Policy
Analyzer* from the Microsoft Security Compliance Toolkit page to SRV02 (`C:\SCT`).

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01<br/>10.0.100.10/24<br/>AD DS, DNS"] -- Ethernet --- NET(("LAB-NET<br/>VLAN 100<br/>10.0.100.0/24"))
    SRV01["SRV01 (Core)<br/>10.0.100.20/24<br/>File server"] -- Ethernet --- NET
    SRV02["SRV02<br/>10.0.100.21/24<br/>Mgmt host, SCT"] -- Ethernet --- NET
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (not present) | 127.0.0.1 | Domain controller |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | File server |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10 | Management host |

The lab is isolated; the gateway address is reserved but no router is required.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved) | DC01, SRV01, SRV02 (untagged on the private vSwitch) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Get-LabHardeningState.ps1](scripts/Get-LabHardeningState.ps1) | SRV02 | Read-only before/after hardening report |
| [scripts/Set-LabSmbHardening.ps1](scripts/Set-LabSmbHardening.ps1) | SRV01 | Remove SMBv1, require signing, encrypt share |
| [scripts/Enable-LabWindowsLaps.ps1](scripts/Enable-LabWindowsLaps.ps1) | DC01 | Schema, permissions and GPO for Windows LAPS |
| [scripts/Get-LabLocalAdminReport.ps1](scripts/Get-LabLocalAdminReport.ps1) | SRV02 | Audit local Administrators membership |

Machine-readable topology: [lab.yaml](lab.yaml). All scripts support `-WhatIf` where they change state.

## 8. Implementation Steps

**Task 1 — Baseline measurement (SRV02)**

```powershell
New-Item -Path C:\LabReports -ItemType Directory -Force | Out-Null
.\Get-LabHardeningState.ps1 -ComputerName SRV01, SRV02 -CsvPath C:\LabReports\before.csv | Format-Table
```

Record the *before* state; you will compare it at the end.

**Task 2 — Import the security baseline into a pilot OU (SRV02 with GPMC/RSAT)**

```powershell
$gpoPath = 'C:\SCT\Windows Server 2022 Security Baseline\GPOs'
Import-GPO -BackupGpoName 'MSFT Windows Server 2022 - Member Server' -Path $gpoPath `
    -TargetName 'SEC-Baseline-MemberServer' -CreateIfNeeded
New-GPLink -Name 'SEC-Baseline-MemberServer' -Target 'OU=Pilot,OU=Servers,DC=corp,DC=example,DC=com'
Get-ADComputer SRV01 | Move-ADObject -TargetPath 'OU=Pilot,OU=Servers,DC=corp,DC=example,DC=com'
```

Open **Policy Analyzer**, add the baseline `.PolicyRules` file and *Local policy* of SRV02, and
compare; note settings where your current configuration differs. On SRV01 run
`gpupdate /force` and `gpresult /r /scope computer` to confirm the GPO applies.

**Task 3 — SMB hardening (SRV01, elevated)**

```powershell
New-Item -Path D:\Shares\Finance -ItemType Directory -Force | Out-Null
New-SmbShare -Name Finance -Path D:\Shares\Finance -FullAccess 'CORP\GG-Finance' -ChangeAccess 'CORP\Domain Admins'
.\Set-LabSmbHardening.ps1 -EncryptShare Finance -WhatIf
.\Set-LabSmbHardening.ps1 -EncryptShare Finance -Verbose
Restart-Computer   # only if FS-SMB1 was removed
```

`-WhatIf` lists the changes first. The baseline GPO also sets signing; the script makes the effect
immediate and demonstrates the cmdlets.

**Task 4 — Windows LAPS (DC01 as Schema/Domain Admin)**

```powershell
.\Enable-LabWindowsLaps.ps1 -TargetOU 'OU=Servers,DC=corp,DC=example,DC=com' -ReaderGroup 'CORP\GG-Tier1-Admins' -WhatIf
.\Enable-LabWindowsLaps.ps1 -TargetOU 'OU=Servers,DC=corp,DC=example,DC=com' -ReaderGroup 'CORP\GG-Tier1-Admins'
```

Then on SRV01 and SRV02:

```powershell
gpupdate /force
Invoke-LapsPolicyProcessing
Get-WinEvent -LogName 'Microsoft-Windows-LAPS/Operational' -MaxEvents 5 | Format-List TimeCreated, Id, Message
```

Retrieve a password as a member of `GG-Tier1-Admins`:

```powershell
Get-LapsADPassword -Identity SRV01 -AsPlainText
```

**Task 5 — Local administrator audit (SRV02)**

```powershell
.\Get-LabLocalAdminReport.ps1 -ComputerName SRV01, SRV02 `
    -ApprovedMember 'CORP\Domain Admins', 'CORP\GG-Tier1-Admins', '<COMPUTER>\Administrator' `
    -CsvPath C:\LabReports\localadmins.csv
```

Remove the unapproved entry found on SRV02, then make the fix permanent with a GPO *Preferences >
Control Panel Settings > Local Users and Groups* item (action **Update**, group
`Administrators (built-in)`, *Delete all member users/groups* unchecked, add `CORP\GG-Tier1-Admins`).

```powershell
Invoke-Command -ComputerName SRV02 -ScriptBlock { Remove-LocalGroupMember -SID 'S-1-5-32-544' -Member 'CORP\contractor01' }
```

**Task 6 — After measurement**

```powershell
.\Get-LabHardeningState.ps1 -ComputerName SRV01, SRV02 -CsvPath C:\LabReports\after.csv | Format-Table
Compare-Object (Import-Csv C:\LabReports\before.csv) (Import-Csv C:\LabReports\after.csv) -Property ComputerName, SMB1Enabled, ServerSigningRequired
```

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `gpresult /r /scope computer` | SRV01 | `SEC-Baseline-MemberServer` and `SEC-WindowsLAPS-Servers` are applied |
| `Get-SmbServerConfiguration \| Select-Object EnableSMB1Protocol,RequireSecuritySignature` | SRV01 | `False` / `True` |
| `Get-WindowsFeature FS-SMB1` | SRV01 | Install state *Available* or *Removed* |
| `Get-SmbConnection` (after `dir \\SRV01\Finance`) | SRV02 | Dialect 3.1.1, `Signed` and `Encrypted` true for Finance |
| `Get-LapsADPassword -Identity SRV01` | SRV02 | `Source: EncryptedPassword`, expiration ~30 days ahead |
| `Get-LapsADPassword -Identity SRV01` as a non-reader | SRV02 | `DecryptionStatus: Unauthorized` — encryption works |
| `Get-LabLocalAdminReport.ps1 ...` | SRV02 | All entries `Approved = True` |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Get-LabHardeningState.ps1 -ComputerName SRV01, SRV02 | Format-Table ComputerName, SMB1Enabled, ServerSigningRequired, ClientSigningRequired, LmCompatibilityLevel

ComputerName SMB1Enabled ServerSigningRequired ClientSigningRequired LmCompatibilityLevel
------------ ----------- --------------------- --------------------- --------------------
SRV01              False                  True                  True                    5
SRV02              False                  True                  True                    5
```

```text
PS C:\> Get-LapsADPassword -Identity SRV01 -AsPlainText

ComputerName        : SRV01
DistinguishedName   : CN=SRV01,OU=Pilot,OU=Servers,DC=corp,DC=example,DC=com
Account             : Administrator
Password            : <20 random characters - shown only to authorized readers>
PasswordUpdateTime  : 11/28/2026 10:14:03 AM
ExpirationTimestamp : 12/28/2026 10:14:03 AM
Source              : EncryptedPassword
DecryptionStatus    : Success
AuthorizedDecryptor : CORP\GG-Tier1-Admins
```

```text
PS C:\> Get-SmbConnection | Format-Table ServerName, ShareName, Dialect, Signed, Encrypted

ServerName ShareName Dialect Signed Encrypted
---------- --------- ------- ------ ---------
SRV01      Finance   3.1.1   True   True
```

## 11. Troubleshooting Scenarios

**Fault A — LAPS password never appears in AD**

- *Break it:* on DC01 remove the self-permission: open *ADSI Edit* on `OU=Servers`, delete the
  `SELF` ACE for `msLAPS-EncryptedPassword` (or run the lab before `Set-LapsADComputerSelfPermission`).
- *Symptoms:* `Get-LapsADPassword -Identity SRV01` returns no password; LAPS/Operational on SRV01
  logs event **10059** (failed to update password in AD, *Access is denied* 0x80070005).
- *Diagnose:* `Get-WinEvent -LogName 'Microsoft-Windows-LAPS/Operational' -MaxEvents 10`;
  `Find-LapsADExtendedRights -Identity 'OU=Servers,DC=corp,DC=example,DC=com'`.
- *Root cause:* the computer account cannot write its own LAPS attributes.
- *Fix:* `Set-LapsADComputerSelfPermission -Identity 'OU=Servers,DC=corp,DC=example,DC=com'`, then `Invoke-LapsPolicyProcessing` on SRV01 (event 10029/10020 success).

**Fault B — Legacy client cannot open shares after hardening**

- *Break it:* on SRV02 run `Set-SmbClientConfiguration -RequireSecuritySignature $false -Force` and
  disable signing support through the registry
  `HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters\EnableSecuritySignature = 0`
  to simulate a client that cannot sign (or use an SMBv1-only appliance).
- *Symptoms:* `dir \\SRV01\Finance` fails with *System error 5* / *The specified network name is no
  longer available*; SMBServer logs warn about unsigned or SMB1 connection attempts.
- *Diagnose:* on SRV01 `Get-SmbServerConfiguration | Select-Object RequireSecuritySignature`;
  `Get-WinEvent -LogName 'Microsoft-Windows-SMBServer/Security' -MaxEvents 20`;
  `Get-WinEvent -LogName 'Microsoft-Windows-SMBServer/Audit' -MaxEvents 20` (SMB1 access auditing, event 3000).
- *Root cause:* the server requires signing (or no longer supports SMBv1) and the client cannot comply.
- *Fix:* restore signing on the client (set the value back to 1, `Set-SmbClientConfiguration -RequireSecuritySignature $true`).
  For real legacy devices, replace or upgrade; never re-enable SMBv1 server-wide.

**Fault C — Baseline GPO linked but not applied**

- *Break it:* in GPMC remove *Authenticated Users* from the *Security Filtering* of
  `SEC-Baseline-MemberServer` without adding *Domain Computers* to *Delegation* with Read.
- *Symptoms:* `gpresult /r /scope computer` lists the GPO under *The following GPOs were not applied
  because they were filtered out* (*Denied (Security)*); Policy Analyzer shows differences again.
- *Diagnose:* `Get-GPPermission -Name SEC-Baseline-MemberServer -All`.
- *Fix:* grant `Domain Computers` *Read* + *Apply group policy* (or restore Authenticated Users), `gpupdate /force`.

## 12. Final Solution

Member servers in `OU=Servers` receive the Microsoft member-server baseline and a Windows LAPS GPO
(AD backup, encryption, 20 characters, 30-day age, reset + logoff after use). SRV01 has SMBv1
removed, signing required and the Finance share encrypted. Local Administrators contain only the
built-in Administrator (LAPS-managed), `Domain Admins` and `GG-Tier1-Admins`, enforced by GPP.
Scripts: [Get-LabHardeningState.ps1](scripts/Get-LabHardeningState.ps1) ·
[Set-LabSmbHardening.ps1](scripts/Set-LabSmbHardening.ps1) ·
[Enable-LabWindowsLaps.ps1](scripts/Enable-LabWindowsLaps.ps1) ·
[Get-LabLocalAdminReport.ps1](scripts/Get-LabLocalAdminReport.ps1).

## 13. Lessons Learned

- Measure before and after: a CSV diff is the simplest evidence an auditor will accept.
- Pilot every baseline in a test OU with Policy Analyzer; some settings (NTLM, SMB signing, user rights) break legacy applications.
- Windows LAPS needs three things: schema, self-permission and a policy. When it fails, the LAPS/Operational log names the missing piece.
- Encrypted LAPS passwords separate *who can see the attribute* from *who can decrypt it* — audit the decryptor group as Tier 1 privileged.
- Prefer GPP *Update* over Restricted Groups for local admin control, and audit regularly because drift is inevitable.

> **ملاحظة:** لا تُعِد تفعيل SMBv1 على مستوى الخادم لحل مشكلة جهاز قديم؛ استبدل الجهاز أو حدّثه، لأن SMBv1 كان أساس هجمات مثل WannaCry.

## 14. Cleanup and Reset

Lab 05-01-02 and Lab 05-01-03 build on the domain from this lab. If you continue, take a checkpoint named
`05-01-done` on DC01, SRV01 and SRV02 instead of cleaning up.

**Option A — revert checkpoints (fastest, Hyper-V host, elevated).**

```powershell
Get-VMSnapshot -VMName DC01, SRV01, SRV02 | Format-Table VMName, Name, CreationTime
foreach ($vm in 'DC01', 'SRV01', 'SRV02') { Restore-VMSnapshot -VMName $vm -Name 'pre-05-01' -Confirm:$false }
```

**Option B — remove what the lab created (SRV02 with RSAT, as Domain Admin).**

```powershell
Remove-GPLink -Name 'SEC-Baseline-MemberServer' -Target 'OU=Pilot,OU=Servers,DC=corp,DC=example,DC=com'
Remove-GPO -Name 'SEC-Baseline-MemberServer' -WhatIf
Remove-GPO -Name 'SEC-Baseline-MemberServer'
Remove-GPO -Name 'SEC-WindowsLAPS-Servers'
Get-ADComputer SRV01 | Move-ADObject -TargetPath 'OU=Servers,DC=corp,DC=example,DC=com'
Invoke-Command -ComputerName SRV01 -ScriptBlock {
    Remove-SmbShare -Name Finance -Force
    Set-SmbServerConfiguration -RequireSecuritySignature $false -Force   # only to repeat the "before" measurement
}
Remove-Item C:\LabReports -Recurse -Force
```

Run `gpupdate /force` on SRV01 and SRV02. The Windows LAPS schema extension (`Update-LapsADSchema`) and the
OU permissions cannot be removed; they are harmless when no LAPS policy applies. Do **not** reinstall
SMBv1 — re-run the lab from a checkpoint if you need the vulnerable starting point.

**Option C — tear down.** Stop and delete the VMs (`Remove-VM -Name DC01, SRV01, SRV02 -Force`, then the
VHDX files) or, in GNS3, stop all nodes and delete the project; rebuild it with
`python3 tools/gns3_lab.py build <lab-dir>` or `tools/gns3_launcher.py`.
