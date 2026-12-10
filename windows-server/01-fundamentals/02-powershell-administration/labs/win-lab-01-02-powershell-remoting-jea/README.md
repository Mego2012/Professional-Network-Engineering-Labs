# Lab 01-02 — PowerShell Remoting, JEA HelpDesk Endpoint and Audit Logging

**Scope:** Modern — Windows Server 2022/2025, Windows PowerShell 5.1; maps to AZ-802. Legacy MCSA mapping: 70-740 / 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-01-02-powershell-remoting-jea` |
| Track / Module | Windows Server — [01-02 PowerShell Administration](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), domain from Lab 02-01, Hyper-V/VMware/VirtualBox or GNS3 Windows templates; not CML-Free compatible |
| Exam mapping | AZ-802 — PowerShell remoting, JEA, restrict administrative access; legacy 70-740/70-742 |
| Validation status | Static review — scripts parsed and analysed with PSScriptAnalyzer, not executed on a hypervisor |

## 1. Objective

- Run a parallel (fan-out) inventory across servers with `Invoke-Command` and export it to CSV.
- Build a JEA endpoint that lets non-admin HelpDesk staff restart only the Print Spooler and Windows Time services and read basic status.
- Prove that forbidden commands are blocked and that every JEA session is transcribed.
- Enable script block logging, module logging and transcription, and find the resulting 4104/4103 events.
- Practise `-WhatIf`/`-Confirm` on every state-changing script.

## 2. Scenario

The HelpDesk regularly asks server admins to restart the print spooler on SRV01.
Management wants HelpDesk to do it themselves **without** being local
administrators, with every action recorded. Security also requires PowerShell
activity logging on all servers. The domain `corp.example.com` already exists
(complete [Lab 02-01](../../../../02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md)
first, or build DC01 with its scripts), and SRV01/MGMT01 from
[Lab 01-01](../../../01-installation-and-deployment/labs/win-lab-01-01-server-core-deployment/README.md)
are joined to it (`Add-Computer -DomainName corp.example.com -Credential (Get-Credential) -Restart`) with DNS pointing at 10.0.100.10.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Domain controller, DNS | Windows Server 2025 | 2 / 2 GB | 1 |
| SRV01 | JEA target | Windows Server 2025 Server Core, domain member | 2 / 2 GB | 1 |
| MGMT01 | Admin host (RSAT-AD-PowerShell) | Windows Server 2025 Desktop Experience, domain member | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal vSwitch with NAT | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW 10.0.100.0/24 — corp.example.com"]
    end
    DC01["DC01<br/>AD DS + DNS<br/>10.0.100.10"] --- LAB
    SRV01["SRV01 (Core)<br/>JEA endpoint 'HelpDesk'<br/>10.0.100.20"] --- LAB
    MGMT01["MGMT01<br/>admin + helpdesk1 tests<br/>10.0.100.40"] --- LAB
    MGMT01 -. "WinRM 5985 Kerberos<br/>-ConfigurationName HelpDesk" .-> SRV01
    MGMT01 -. "Invoke-Command fan-out" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | FQDN |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | dc01.corp.example.com |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | srv01.corp.example.com |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 | mgmt01.corp.example.com |

## 6. VLAN Table

Not applicable — single untagged lab segment. Hyper-V: all VMs on internal vSwitch `LAB-SW`, no VLAN ID; VMware: one custom VMnet; VirtualBox: NAT Network `LAB-SW`.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/New-HelpDeskTestAccount.ps1](scripts/New-HelpDeskTestAccount.ps1) | DC01 | OU=Lab, group `GG-SRV-Helpdesk`, user `helpdesk1` |
| [scripts/Get-LabServerInventory.ps1](scripts/Get-LabServerInventory.ps1) | MGMT01 | Fan-out inventory, CSV export |
| [scripts/Install-HelpDeskJeaEndpoint.ps1](scripts/Install-HelpDeskJeaEndpoint.ps1) | SRV01 | Role capability + session configuration + registration |
| [scripts/Enable-PowerShellAuditLogging.ps1](scripts/Enable-PowerShellAuditLogging.ps1) | SRV01 | Script block / module logging, transcription |
| [scripts/Test-HelpDeskJeaEndpoint.ps1](scripts/Test-HelpDeskJeaEndpoint.ps1) | MGMT01 | Capability listing and live allowed/forbidden tests |

Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — HelpDesk identity (DC01)**

```powershell
.\New-HelpDeskTestAccount.ps1 -WhatIf
.\New-HelpDeskTestAccount.ps1          # prompts for helpdesk1's initial password
```

`helpdesk1` is a plain domain user. It is *not* in Remote Management Users or
Administrators on SRV01 — the JEA registration grants connect rights to the mapped group only.

**Task 2 — Fan-out inventory (MGMT01, as CORP\Administrator)**

```powershell
Install-WindowsFeature RSAT-AD-PowerShell
.\Get-LabServerInventory.ps1 -CsvPath C:\Lab\inventory.csv
Import-Csv C:\Lab\inventory.csv | Format-Table Computer, InstallType, LastHotfix, FreeGB_C
```

Use FQDNs: Kerberos needs the SPN `HTTP/srv01.corp.example.com` (registered automatically for the computer account), whereas IP addresses fall back to NTLM and require TrustedHosts.

**Task 3 — Build the JEA endpoint (SRV01)**

```powershell
Enter-PSSession srv01.corp.example.com           # from MGMT01, as admin
# copy scripts to C:\Lab first (Copy-Item -ToSession)
C:\Lab\Install-HelpDeskJeaEndpoint.ps1 -WhatIf
C:\Lab\Install-HelpDeskJeaEndpoint.ps1 -Confirm:$false
```

Registration restarts WinRM, so your admin session will drop — reconnect.
Inspect the generated files:
`C:\Program Files\WindowsPowerShell\Modules\LabJEA\RoleCapabilities\HelpDeskOperator.psrc` and `C:\ProgramData\JEA\HelpDesk.pssc`.

**Task 4 — Audit logging (SRV01)**

```powershell
C:\Lab\Enable-PowerShellAuditLogging.ps1 -WhatIf
C:\Lab\Enable-PowerShellAuditLogging.ps1
```

In production, deploy the same settings by GPO
([Module 02-03](../../../../02-active-directory/03-group-policy/README.md)).

**Task 5 — Use the endpoint as helpdesk1 (MGMT01)**

```powershell
$hd = Get-Credential CORP\helpdesk1
Enter-PSSession -ComputerName srv01.corp.example.com -ConfigurationName HelpDesk -Credential $hd
[srv01.corp.example.com]: PS> Get-Command                # only the whitelisted commands
[srv01.corp.example.com]: PS> Restart-Service -Name Spooler
[srv01.corp.example.com]: PS> Restart-Service -Name WinRM # rejected by ValidateSet
[srv01.corp.example.com]: PS> Exit-PSSession
```

**Task 6 — Verify capability and transcripts**

```powershell
.\Test-HelpDeskJeaEndpoint.ps1
.\Test-HelpDeskJeaEndpoint.ps1 -OperatorCredential $hd
Invoke-Command srv01.corp.example.com { Get-ChildItem C:\ProgramData\JEA\Transcripts | Select-Object -Last 3 }
```

## 9. Verification

| Command | What it proves |
|---|---|
| `.\Get-LabServerInventory.ps1` | Kerberos remoting to all three servers in parallel |
| `Invoke-Command srv01 { Get-PSSessionConfiguration HelpDesk }` | Endpoint registered, `RunAsVirtualAccount True`, permission `CORP\GG-SRV-Helpdesk AccessAllowed` |
| `.\Test-HelpDeskJeaEndpoint.ps1` | `Get-PSSessionCapability` lists only the whitelisted commands for helpdesk1 |
| `.\Test-HelpDeskJeaEndpoint.ps1 -OperatorCredential $hd` | Allowed commands succeed, forbidden ones are blocked |
| Transcript files in `C:\ProgramData\JEA\Transcripts` | Each JEA session is recorded with the real user name and the virtual account |
| `Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-PowerShell/Operational';Id=4104} -MaxEvents 3` (SRV01) | Script block logging active |

## 10. Expected Output

Representative output (times, build numbers and hotfix IDs will differ):

```text
PS C:\Lab> .\Get-LabServerInventory.ps1 | Format-Table Computer, InstallType, Build, FreeGB_C, StoppedAutoSvc

Computer                InstallType Build FreeGB_C StoppedAutoSvc
--------                ----------- ----- -------- --------------
dc01.corp.example.com   Server      26100     41.7
srv01.corp.example.com  Server Core 26100     30.2
mgmt01.corp.example.com Server      26100     44.9 edgeupdate
```

```text
PS C:\Lab> .\Test-HelpDeskJeaEndpoint.ps1
Name                : HelpDesk
RunAsVirtualAccount : true
Permission          : CORP\GG-SRV-Helpdesk AccessAllowed

Visible commands for CORP\helpdesk1:
CommandType Name
----------- ----
Function    Clear-Host
Function    Exit-PSSession
Function    Get-Command
Function    Get-FormatData
Function    Get-Help
Function    Measure-Object
Function    Out-Default
Function    Select-Object
Cmdlet      Clear-DnsClientCache
Cmdlet      Get-NetIPConfiguration
Cmdlet      Get-Process
Cmdlet      Get-Service
Cmdlet      Get-WinEvent
Cmdlet      Resolve-DnsName
Cmdlet      Restart-Service
Cmdlet      Test-NetConnection
Application ipconfig.exe
```

```text
PS C:\Lab> .\Test-HelpDeskJeaEndpoint.ps1 -OperatorCredential $hd

Test                             Result
----                             ------
Allowed: Get-Service Spooler     Succeeded
Allowed: Get-NetIPConfiguration  Succeeded
Forbidden: Stop-Computer         Blocked: The term 'Stop-Computer' is not recognized as the name of a cmdlet...
Forbidden: Restart-Service WinRM Blocked: Cannot validate argument on parameter 'Name'. The argument "WinRM" does not belong to the set "Spooler,W32Time"...
```

## 11. Troubleshooting Scenarios

**Fault A — Role capability file in the wrong folder**

- *Break it:* on SRV01 `Rename-Item 'C:\Program Files\WindowsPowerShell\Modules\LabJEA\RoleCapabilities' RoleCapability`.
- *Symptoms:* helpdesk1 connects, but `Get-Command` shows only the default RestrictedRemoteServer functions; `Restart-Service` is "not recognized". Admin-side, `Get-PSSessionCapability` lists no cmdlets; on newer builds the connect fails with *"The role capability 'HelpDeskOperator' could not be found"*.
- *Diagnose:* `Get-PSSessionCapability -ConfigurationName HelpDesk -Username CORP\helpdesk1`; `Get-ChildItem -Recurse 'C:\Program Files\WindowsPowerShell\Modules\LabJEA'`; confirm `$env:PSModulePath` contains the Program Files path.
- *Root cause:* JEA discovers `.psrc` files only in a folder named exactly `RoleCapabilities` inside a module on the module path; the role name equals the file's base name.
- *Fix:* rename the folder back. No re-registration is needed — role capabilities are read at connect time.

**Fault B — User not in the mapped group / stale Kerberos ticket**

- *Break it:* on DC01 `Remove-ADGroupMember GG-SRV-Helpdesk -Members helpdesk1 -Confirm:$false`; then re-add it and test immediately from an existing logon session that uses cached tickets.
- *Symptoms:* `Enter-PSSession … -ConfigurationName HelpDesk` returns *Access is denied* (no mapping at all), or after re-adding still denied until the token refreshes.
- *Diagnose:* `Get-ADPrincipalGroupMembership helpdesk1`; on MGMT01 `klist` (check ticket time); `Get-WinEvent Microsoft-Windows-WinRM/Operational -MaxEvents 10` on SRV01.
- *Root cause:* the endpoint's security descriptor allows only groups in `RoleDefinitions`; group membership is evaluated from the Kerberos ticket/token, which reflects membership at logon.
- *Fix:* restore membership; `klist purge` (or log off/on) so a new ticket carries the group SID.

**Fault C — Over-permissive role (privilege escalation)**

- *Break it:* in the `.psrc` add `'Start-Process'` to `VisibleCmdlets`.
- *Symptoms:* none for the user — which is the problem. helpdesk1 can run `Start-Process cmd -ArgumentList '/c net localgroup administrators CORP\helpdesk1 /add'`, executed as the virtual account (local admin).
- *Diagnose:* review transcripts in `C:\ProgramData\JEA\Transcripts`; event 4104 on SRV01; `Get-LocalGroupMember Administrators`.
- *Root cause:* commands that launch processes, run arbitrary code or edit group membership defeat JEA.
- *Fix:* remove `Start-Process`, remove the added member, and review every visible command for parameter constraints.

## 12. Final Solution

SRV01 hosts endpoint **HelpDesk** (`RestrictedRemoteServer`, `NoLanguage`,
virtual account, transcripts in `C:\ProgramData\JEA\Transcripts`) mapping
`CORP\GG-SRV-Helpdesk` to role capability **HelpDeskOperator** in module
`LabJEA`. HelpDesk users can read services, processes, IP configuration and the
System log and restart only Spooler/W32Time. Script block, module logging and
transcription are on. Scripts:
[New-HelpDeskTestAccount.ps1](scripts/New-HelpDeskTestAccount.ps1) ·
[Get-LabServerInventory.ps1](scripts/Get-LabServerInventory.ps1) ·
[Install-HelpDeskJeaEndpoint.ps1](scripts/Install-HelpDeskJeaEndpoint.ps1) ·
[Enable-PowerShellAuditLogging.ps1](scripts/Enable-PowerShellAuditLogging.ps1) ·
[Test-HelpDeskJeaEndpoint.ps1](scripts/Test-HelpDeskJeaEndpoint.ps1).

## 13. Lessons Learned

- JEA turns "give them admin" into "give them these three commands", and logs who did what.
- Constrain parameters (`ValidateSet`, `ValidatePattern`); an unconstrained `Restart-Service` can stop security services.
- Never expose process-launching or code-executing commands through JEA.
- Use FQDNs for remoting to keep Kerberos; IPs silently drop to NTLM.
- Group changes need a fresh Kerberos ticket before they take effect.
- Script block logging (4104) is one of the most valuable detection sources on Windows — forward it centrally.

> **ملاحظة:** في JEA يتصل المستخدم بحسابه العادي، لكن الأوامر تُنفّذ بحساب افتراضي له صلاحيات مدير محلي، لذلك أي أمر غير مقيّد قد يؤدي إلى رفع الصلاحيات.

## 14. Cleanup and Reset

Lab 01-02-03 reuses the JEA endpoint, so take a checkpoint `01-02-done` of DC01, SRV01 and MGMT01 first if you continue.

**Option A — revert checkpoints.** `Restore-VMSnapshot -VMName DC01, SRV01, MGMT01 -Name '<checkpoint before Task 1>' -Confirm:$false`
on the Hyper-V host. Reverting a DC is safe here only because every DC of the lab domain is reverted to the same
point; never revert a single DC in a multi-DC domain (USN rollback, see Module 02-04).

**Option B — remove what the lab created.**

```powershell
# SRV01 (elevated): endpoint, role capability module, transcripts, logging policy values
Unregister-PSSessionConfiguration -Name HelpDesk -Force -WhatIf
Unregister-PSSessionConfiguration -Name HelpDesk -Force
Remove-Item 'C:\Program Files\WindowsPowerShell\Modules\LabJEA' -Recurse -Force
Remove-Item C:\ProgramData\JEA, C:\ProgramData\PSTranscripts -Recurse -Force
Remove-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell' -Recurse -Force   # only if no GPO manages it

# DC01: test identity
Remove-ADUser -Identity helpdesk1 -Confirm:$false
Remove-ADGroup -Identity GG-SRV-Helpdesk -Confirm:$false
```

Delete exported inventory CSVs from MGMT01. In GNS3 delete the project (rebuild with `python3 tools/gns3_lab.py build <lab-dir>`).
