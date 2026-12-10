# Lab 05-04 — Advanced Audit Policy, Lockout Investigation and Windows Event Forwarding

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-04-advanced-audit-and-wef` |
| Track / Module | Windows Server — [05-04 Auditing and Event Logs](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 + Windows 11 Enterprise evaluations; not CML-Free compatible |
| Exam mapping | AZ-802 — monitor and troubleshoot, auditing (modern); 70-742 / 70-740 (legacy MCSA) |
| Validation status | Static review — scripts and steps not executed in a live lab |

## 1. Objective

- Deploy an advanced audit policy by GPO to domain controllers and member servers and verify it with `auditpol`.
- Generate and investigate an account lockout (4740/4625/4771) and find the source computer.
- Detect a privileged group change (4728/4732) and a cleared log (1102).
- Build a source-initiated Windows Event Forwarding subscription to WEC01 and confirm security events arrive in *ForwardedEvents*.
- Create an Event Viewer custom view for the security team.

## 2. Scenario

The helpdesk at `corp.example.com` is flooded with *account locked out* calls for user `jdoe`, and
the security team wants to know immediately when anyone is added to *Domain Admins* or clears a
log. Today, auditing is left at defaults and events disappear within hours. You will introduce an
audit baseline, central collection on WEC01 and repeatable queries.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS, PDC emulator, event source | Windows Server 2022/2025 Datacenter | 2 / 4 GB | 1 |
| SRV01 | Member server (file shares), event source | Windows Server 2022/2025 Standard | 2 / 2 GB | 1 |
| WEC01 | Windows Event Collector | Windows Server 2022/2025 Standard | 2 / 4 GB | 1 |
| CL01 | Client to generate failed logons | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch | — | 1 |

Prerequisites: users `jdoe` (standard) and `adm0-alice` (Domain Admins); account lockout policy in
the Default Domain Policy: threshold 5, duration 15 min, reset counter 15 min.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01<br/>10.0.100.50<br/>bad passwords for jdoe"] -- "SMB / Kerberos" --> SRV01["SRV01<br/>10.0.100.20"]
    CL01 -- "AS-REQ (4771)" --> DC01["DC01 (PDC)<br/>10.0.100.10<br/>4740, 4728"]
    DC01 -- "WinRM HTTP 5985<br/>source-initiated push" --> WEC01["WEC01<br/>10.0.100.40<br/>ForwardedEvents"]
    SRV01 -- "WinRM HTTP 5985" --> WEC01
    subgraph LAB-NET["LAB-NET — VLAN 100 — 10.0.100.0/24"]
        CL01
        SRV01
        DC01
        WEC01
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS | Description |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 | PDC emulator |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 | Event source |
| WEC01 | Ethernet | 10.0.100.40/24 | 10.0.100.10 | Collector, `wec01.corp.example.com` |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10 | Client |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved) | All lab VMs |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabAdvancedAuditPolicy.ps1](scripts/Set-LabAdvancedAuditPolicy.ps1) | DC01 / SRV01 (single host test) | auditpol baseline, 4688 command line, Security log size |
| [scripts/New-LabWefSubscription.ps1](scripts/New-LabWefSubscription.ps1) | WEC01 | `wecutil qc`, subscription XML, `wecutil cs` |
| [scripts/Search-LabSecurityEvent.ps1](scripts/Search-LabSecurityEvent.ps1) | WEC01 / any admin host | Lockout, failed logon, group change and log-cleared investigations |

Library equivalent for daily reporting: [Get-AcademyEventLogSummary.ps1](../../../../scripts/Get-AcademyEventLogSummary.ps1).

## 8. Implementation Steps

**Task 1 — Audit GPOs (DC01, GPMC)**

1. Create `SEC-Audit-DomainControllers` linked to *Domain Controllers* and `SEC-Audit-MemberServers`
   linked to `OU=Servers`.
2. In each, configure *Computer Configuration > Policies > Windows Settings > Security Settings >
   Advanced Audit Policy Configuration* according to the table in the [module](../../README.md)
   (DCs additionally: Kerberos Authentication Service, Kerberos Service Ticket Operations, Directory Service Changes).
3. *Security Options > Audit: Force audit policy subcategory settings ... to override audit policy category settings* = **Enabled**.
4. *Event Log > Maximum security log size* = 1048576 KB, retention *Overwrite as needed*.

Single-host alternative (shows exactly what the GPO does):

```powershell
.\Set-LabAdvancedAuditPolicy.ps1 -Role DomainController -WhatIf
.\Set-LabAdvancedAuditPolicy.ps1 -Role DomainController
```

**Task 2 — Collector (WEC01)**

```powershell
New-ADGroup -Name GG-WEF-Sources -GroupScope Global -GroupCategory Security -Path 'OU=Groups,DC=corp,DC=example,DC=com'
Add-ADGroupMember -Identity GG-WEF-Sources -Members (Get-ADComputer DC01), (Get-ADComputer SRV01)
.\New-LabWefSubscription.ps1 -SourceGroup 'CORP\GG-WEF-Sources' -WhatIf
.\New-LabWefSubscription.ps1 -SourceGroup 'CORP\GG-WEF-Sources'
```

**Task 3 — Source GPO (DC01)** — `SEC-WEF-Sources`, linked to *Domain Controllers* and `OU=Servers`:

- *Administrative Templates > Windows Components > Event Forwarding > Configure target Subscription Manager* =
  `Server=http://wec01.corp.example.com:5985/wsman/SubscriptionManager/WEC,Refresh=60`
- *System Services > Windows Remote Management (WS-Management)* = Automatic
- *Restricted Groups* or GPP: add `NT AUTHORITY\NETWORK SERVICE` to built-in **Event Log Readers**.

On DC01 and SRV01: `gpupdate /force`, then `Restart-Service WinRM` (or reboot) so the new group membership applies.

**Task 4 — Generate a lockout (CL01)**

```powershell
1..6 | ForEach-Object { net use \\srv01.corp.example.com\IPC$ /user:CORP\jdoe WrongPassword$_ 2>$null }
```

(The literal wrong passwords are intentional test input, not credentials.)

**Task 5 — Investigate (WEC01 or DC01)**

```powershell
.\Search-LabSecurityEvent.ps1 -Scenario Lockout -ComputerName DC01 -Hours 1
.\Search-LabSecurityEvent.ps1 -Scenario FailedLogon -ComputerName SRV01 -Hours 1
Unlock-ADAccount -Identity jdoe
```

**Task 6 — Privileged group change and log clear**

```powershell
Add-ADGroupMember -Identity 'Domain Admins' -Members jdoe        # on DC01, simulates an incident
Remove-ADGroupMember -Identity 'Domain Admins' -Members jdoe -Confirm:$false
wevtutil cl Security                                              # on SRV01, simulates evidence destruction
.\Search-LabSecurityEvent.ps1 -Scenario GroupChange -ComputerName WEC01 -LogName ForwardedEvents
.\Search-LabSecurityEvent.ps1 -Scenario LogCleared -ComputerName WEC01 -LogName ForwardedEvents
```

**Task 7 — Custom view (WEC01)** — Event Viewer > *Create Custom View* > *By log: Forwarded Events*,
Event IDs `4728,4732,4756,4740,1102`, name *Academy - Critical security changes*; export it as XML for colleagues.

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `auditpol /get /subcategory:"Account Lockout","Security Group Management"` | DC01 | Policy effective |
| `Get-WinEvent -ListLog Security \| Select-Object MaximumSizeInBytes` | DC01, SRV01 | 1 GB log |
| `wecutil gr Academy-Security` | WEC01 | DC01 and SRV01 listed as *Active* |
| `Get-WinEvent -LogName ForwardedEvents -MaxEvents 5` | WEC01 | Events from both sources |
| `Search-LabSecurityEvent.ps1 -Scenario Lockout -ComputerName DC01` | WEC01 | Caller computer = CL01 |
| `Get-WinEvent -LogName 'Microsoft-Windows-Forwarding/Operational' -MaxEvents 5` | SRV01 | Event 100 *subscription created successfully* |

## 10. Expected Output

Representative output:

```text
PS C:\Labs> .\Search-LabSecurityEvent.ps1 -Scenario Lockout -ComputerName DC01 -Hours 1

TimeCreated     : 12/1/2026 10:22:41 AM
Id              : 4740
Host            : DC01.corp.example.com
LockedAccount   : jdoe
CallerComputer  : CL01
```

```text
PS C:\Labs> .\Search-LabSecurityEvent.ps1 -Scenario GroupChange -ComputerName WEC01 -LogName ForwardedEvents | Format-Table

TimeCreated           Id   Host                  Group         Member                                       ChangedBy
-----------           --   ----                  -----         ------                                       ---------
12/1/2026 10:31:07 AM 4728 DC01.corp.example.com Domain Admins CN=John Doe,OU=Staff,DC=corp,DC=example,DC=com adm0-alice
```

```text
C:\> wecutil gr Academy-Security
Subscription: Academy-Security
        RunTimeStatus: Active
        LastError: 0
        EventSources:
                DC01.corp.example.com
                        RunTimeStatus: Active
                        LastError: 0
                        LastHeartbeatTime: 2026-12-01T10:30:55.123
                SRV01.corp.example.com
                        RunTimeStatus: Active
                        LastError: 0
                        LastHeartbeatTime: 2026-12-01T10:30:58.456
```

## 11. Troubleshooting Scenarios

**Fault A — Security events not forwarded (System events are)**

- *Break it:* remove NETWORK SERVICE from *Event Log Readers* on SRV01 (`Remove-LocalGroupMember -Group 'Event Log Readers' -Member 'NT AUTHORITY\NETWORK SERVICE'`), restart WinRM.
- *Symptoms:* `wecutil gr` shows SRV01 *Active* but ForwardedEvents only contains SRV01 System errors.
- *Diagnose:* on SRV01 `Get-WinEvent -LogName 'Microsoft-Windows-Forwarding/Operational' -MaxEvents 10` — event 105/102 *access denied* for channel Security.
- *Root cause:* the forwarding plug-in runs as NETWORK SERVICE, which cannot read the Security channel.
- *Fix:* restore membership (via GPO), `Restart-Service WinRM`.

**Fault B — Lockout events missing**

- *Break it:* on DC01 set the *basic* policy *Audit account logon events* = No auditing and disable
  *Force audit policy subcategory settings ...*, then `gpupdate /force`.
- *Symptoms:* repeat Task 4: account locks, but `Search-LabSecurityEvent.ps1 -Scenario Lockout` returns *No Lockout events*.
- *Diagnose:* `auditpol /get /subcategory:"Account Lockout"` shows *No Auditing*; `gpresult /h` shows both policy types.
- *Root cause:* basic category policy overwrote the advanced subcategories.
- *Fix:* remove the basic settings, re-enable the force option, `gpupdate /force`, verify with `auditpol`.

**Fault C — Source never registers**

- *Break it:* in `SEC-WEF-Sources` type the URL with `/wsman/subscriptionmanager/wec` in a wrong form (e.g. omit `/WEC`) or stop WinRM on SRV01.
- *Symptoms:* SRV01 absent from `wecutil gr`.
- *Diagnose:* `Test-WSMan wec01.corp.example.com` from SRV01; Forwarding/Operational event 105 with HTTP error; `winrm enumerate winrm/config/listener` on WEC01.
- *Fix:* correct the URL, start WinRM, `gpupdate /force`.

## 12. Final Solution

DCs and servers apply `SEC-Audit-*` GPOs (advanced policy only, 1 GB Security log). `SEC-WEF-Sources`
points them to WEC01 and lets NETWORK SERVICE read the Security log. WEC01 runs the
`Academy-Security` source-initiated subscription (minimum latency) for 4625, 4624 type 10,
4720, 4728/4732/4756, 4740, failing Kerberos events, 1102 and System errors. Investigations use
[Search-LabSecurityEvent.ps1](scripts/Search-LabSecurityEvent.ps1); configuration scripts:
[Set-LabAdvancedAuditPolicy.ps1](scripts/Set-LabAdvancedAuditPolicy.ps1) ·
[New-LabWefSubscription.ps1](scripts/New-LabWefSubscription.ps1).

## 13. Lessons Learned

- Auditing is useless if the log rolls over in hours: size it and forward it.
- Query lockouts on the PDC emulator; the caller computer field is the answer to "who is locking me out?".
- Filter at the source with FilterHashtable/XPath; never pull a whole Security log through the pipeline.
- Source-initiated WEF scales by group membership; NETWORK SERVICE read access is the classic missing piece.
- Alert on 1102 and privileged group changes first — high value, low volume.

> **ملاحظة:** حدث القفل 4740 يُسجَّل على الـ PDC Emulator، وحقل Caller Computer Name يخبرك بالجهاز الذي يرسل كلمات مرور خاطئة (غالباً خدمة أو محرك أقراص مُعيَّن ببيانات قديمة).

## 14. Cleanup and Reset

Labs 05-04-02 and 05-04-03 reuse DC01, SRV01, WEC01 and CL01 and **need the audit policy and the WEF
subscription from this lab**. Checkpoint the four VMs as `05-04-done` if you continue.

**Option A — revert checkpoints** (Hyper-V host): `Restore-VMSnapshot -VMName <VM> -Name 'pre-05-04' -Confirm:$false`.

**Option B — remove what the lab created.**

```powershell
# WEC01
wecutil ds Academy-Security
Clear-EventLog -LogName ForwardedEvents        # or: wevtutil cl ForwardedEvents
# DC01 (Domain Admin)
Remove-ADGroupMember -Identity 'Domain Admins' -Members jdoe -Confirm:$false   # if still present
Remove-GPO -Name 'SEC-WEF-Sources'
Remove-GPO -Name 'SEC-Audit-DomainControllers'
Remove-GPO -Name 'SEC-Audit-MemberServers'
Remove-ADGroup -Identity GG-WEF-Sources -Confirm:$false
Unlock-ADAccount -Identity jdoe
```

Run `gpupdate /force` and `auditpol /clear /y` (then `gpupdate /force` again) on DC01 and SRV01 to drop the
locally cached advanced audit settings, and remove the custom view XML from
`C:\ProgramData\Microsoft\Event Viewer\Views` on WEC01.

**Option C — tear down.** Delete the VMs or the GNS3 project.
