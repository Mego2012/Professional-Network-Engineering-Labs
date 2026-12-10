# Lab 02-02-03 — Privileged Access Audit: Delegation Review, Fine-Grained Password Policies, Protected Users and AdminSDHolder

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-02-03-privileged-access-audit` |
| Track / Module | Windows Server — [02-02 OUs, Users and Groups](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), objects from Lab 02-02, DFL 2012 R2+; not CML-Free compatible |
| Exam mapping | AZ-802 — password policies, protected users, built-in admin groups, AD delegation; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Run a repeatable, read-only **privileged-access audit** and turn the output into prioritised findings.
- Find and remove **excessive delegations** (GenericAll on an OU) and members of **operator groups**.
- Explain **AdminSDHolder / SDProp** and repair accounts left with **adminCount=1** and disabled inheritance.
- Deploy **Fine-Grained Password Policies (PSOs)**: correct targets (users or *global security* groups), **precedence** rules, and verification with `Get-ADUserResultantPasswordPolicy`.
- Put administrators in **Protected Users** and predict/diagnose what stops working (NTLM, delegation, cached logon, weak Kerberos encryption).

## 2. Scenario

An external auditor will review Corp's Active Directory next month. A first look by the security team suggests
several problems: "the service desk can do anything in the Users OU", a former admin "cannot get his password
reset by the helpdesk", the new 16-character admin password policy "does not seem to apply", and someone created
a legacy policy for the IT department. You must produce an audit, fix each finding, and harden admin accounts with
Protected Users without breaking daily administration.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | PDC emulator (runs SDProp) | Windows Server 2025 (from Lab 02-01) | 2 / 4 GB | 1 |
| DC02 | Second DC | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| SRV01 | Member server for Protected Users tests | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| MGMT01 | Audit host with RSAT AD | Windows Server 2025 Desktop Experience | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` | — | 1 |

Evaluation media (180 days) is sufficient. Protected Users needs DCs running 2012 R2 or later (all lab DCs are 2025).
**Not CML-Free compatible** (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    DC01["DC01 PDC<br/>AdminSDHolder / SDProp<br/>Ethernet 10.0.100.10"] -- "Ethernet — port1" --- LAB
    DC02["DC02<br/>Ethernet 10.0.100.11"] -- "Ethernet — port2" --- LAB
    SRV01["SRV01<br/>Ethernet 10.0.100.20"] -- "Ethernet — port3" --- LAB
    MGMT01["MGMT01 audit<br/>Ethernet 10.0.100.40"] -- "Ethernet — port4" --- LAB
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | PDC emulator |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | DC |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | Member server |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | Audit host |

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabPrivilegeFault.ps1](scripts/Invoke-LabPrivilegeFault.ps1) | DC01 (instructor) | Injects findings A–D; `-WhatIf` |
| [scripts/Get-LabDelegationAudit.ps1](scripts/Get-LabDelegationAudit.ps1) | MGMT01 | Read-only audit: OU ACEs, privileged/operator groups, orphaned adminCount, PSO coverage, Protected Users |

## 8. Implementation Steps

**Task 0 — Inject (instructor, DC01)**

```powershell
'A','B','C','D' | ForEach-Object { .\Invoke-LabPrivilegeFault.ps1 -Fault $_ -WhatIf }
'A','B','C','D' | ForEach-Object { .\Invoke-LabPrivilegeFault.ps1 -Fault $_ }
```

**Task 1 — Baseline audit (MGMT01)**

```powershell
.\Get-LabDelegationAudit.ps1 | Sort-Object Severity, Area | Format-Table -AutoSize -Wrap
.\Get-LabDelegationAudit.ps1 | Export-Csv C:\Lab\audit-before.csv -NoTypeInformation
```

Classify each finding: *expected* (the Lab 02-02 reset-password delegation to GG-HelpDesk), *excessive*,
*orphaned*, *ineffective*. Fix the High items first.

**Task 2 — Excessive delegation and operator groups (Fault B)**

```powershell
dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' | Select-String 'GG-HelpDesk'
dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' /R 'CORP\GG-HelpDesk'          # removes ALL its ACEs on this OU
.\Grant-HelpDeskPasswordReset.ps1   # (from Lab 02-02) re-apply only the intended reset-password delegation
Remove-ADGroupMember 'Account Operators' -Members eevans -Confirm:$false
```

`dsacls /R` removes every ACE for the principal, including the legitimate one, which is why the intended
delegation is re-applied from code. Account Operators can manage most users and groups and log on to DCs; it
should be empty in a modern domain.

**Task 3 — AdminSDHolder orphan (Fault A)**

Every 60 minutes SDProp on the PDC emulator copies the ACL of `CN=AdminSDHolder,CN=System` onto members of
protected groups, sets `adminCount=1` and disables inheritance. Nothing reverses this when the user leaves the group,
so OU delegations (like the helpdesk's reset right) no longer apply to ffischer.

```powershell
Get-ADUser ffischer -Properties adminCount, nTSecurityDescriptor |
    Select-Object adminCount, @{ n = 'InheritanceBlocked'; e = { $_.nTSecurityDescriptor.AreAccessRulesProtected } }
# Repair (only after confirming ffischer is no longer privileged)
Set-ADUser ffischer -Clear adminCount
$dn = (Get-ADUser ffischer).DistinguishedName
$acl = Get-Acl "AD:\$dn"; $acl.SetAccessRuleProtection($false, $false); Set-Acl "AD:\$dn" -AclObject $acl
```

`SetAccessRuleProtection($false, $false)` re-enables inheritance and drops nothing explicit; review remaining explicit
ACEs copied from AdminSDHolder with `dsacls $dn` and reset to the schema default if needed (`dsacls $dn /S /T` restores
default security on the object — test first).

**Task 4 — Fine-grained password policies (Faults C and D)**

```powershell
Get-ADUserResultantPasswordPolicy ffischer         # empty → Default Domain Policy applies despite PSO-Admins
Get-ADGroup GD-Admins | Select-Object Name, GroupCategory   # Distribution
Get-ADUserResultantPasswordPolicy eevans           # PSO-Legacy (precedence 5)
```

Rules: a PSO applies only to **users** and **global security groups**; when several PSOs apply, the one with the
**lowest precedence value** wins; a PSO linked directly to a user beats group-linked PSOs. Fix:

```powershell
Set-ADGroup GD-Admins -GroupCategory Security; Rename-ADObject (Get-ADGroup GD-Admins) -NewName GG-Tier0-Admins
Set-ADGroup GD-Admins -SamAccountName GG-Tier0-Admins
Add-ADGroupMember GG-Tier0-Admins -Members Administrator
Set-ADFineGrainedPasswordPolicy PSO-Admins -Precedence 1
Remove-ADFineGrainedPasswordPolicy PSO-Legacy -Confirm:$false    # after confirming nobody depends on it
Get-ADUserResultantPasswordPolicy ffischer
```

A PSO changes the rules for the *next* password change; existing passwords are not re-validated.

**Task 5 — Protected Users for admins**

```powershell
Add-ADGroupMember 'Domain Admins' -Members ffischer       # ffischer becomes a real admin again
Add-ADGroupMember 'Protected Users' -Members ffischer
```

Sign out and in as ffischer on MGMT01 (new TGT), then test from MGMT01:

```powershell
klist                                                     # TGT lifetime 4 hours, AES only
dir \\srv01.corp.example.com\c$                           # works (Kerberos)
dir \\10.0.100.20\c$                                      # fails: IP → NTLM, which Protected Users blocks
Invoke-Command srv01.corp.example.com { dir \\dc01\sysvol }   # fails: Protected Users cannot be delegated (no double hop)
```

On DC01, failures are logged in *Applications and Services Logs → Microsoft → Windows → Authentication*
(enable the ProtectedUserFailures-DomainController and ProtectedUserSuccesses-DomainController logs first).

**Task 6 — Re-audit**

```powershell
.\Get-LabDelegationAudit.ps1 | Export-Csv C:\Lab\audit-after.csv -NoTypeInformation
Compare-Object (Import-Csv C:\Lab\audit-before.csv) (Import-Csv C:\Lab\audit-after.csv) -Property Area, Object, Detail
```

## 9. Verification

| Command | What it proves |
|---|---|
| `.\Get-LabDelegationAudit.ps1 \| ? Severity -eq High` | No High findings remain |
| `dsacls 'OU=Users,OU=Corp,…' \| Select-String HelpDesk` | Only *Reset Password* / pwdLastSet rights for GG-HelpDesk |
| `Get-ADGroupMember 'Account Operators'` | Empty |
| `Get-ADUserResultantPasswordPolicy ffischer` | PSO-Admins, precedence 1 |
| `Get-ADFineGrainedPasswordPolicy -Filter * \| Select Name, Precedence, AppliesTo` | Only PSO-Admins, applied to a security group |
| `Get-ADGroupMember 'Protected Users'` | ffischer (and other tier-0 admins) |
| `klist` as ffischer | Ticket lifetime ≤ 4 h, `KerbTicket Encryption Type: AES-256…` |

## 10. Expected Output

Representative audit excerpt (before fixes):

```text
Area             Severity Object                                    Detail
----             -------- ------                                    ------
Delegation       High     OU=Users,OU=Corp,DC=corp,DC=example,DC=com CORP\GG-HelpDesk : GenericAll (object type 00000000-…, inherit All)
PrivilegedGroup  High     eevans                                    member of Account Operators
OrphanAdminCount High     ffischer                                  adminCount=1 but not in a protected group; inheritance disabled=True
PasswordPolicy   High     PSO-Admins                                applied to DISTRIBUTION group GD-Admins - has no effect
PasswordPolicy   Medium   PSO-Legacy                                weak: length 6, complexity False, precedence 5
Delegation       Info     OU=Users,OU=Corp,DC=corp,DC=example,DC=com CORP\GG-HelpDesk : ExtendedRight (object type 00299570-…, inherit Descendents)
```

`00299570-246d-11d0-a768-00aa006e0529` is the *Reset Password* extended right — the intended delegation.

```text
PS C:\> Get-ADUserResultantPasswordPolicy ffischer | Select-Object Name, Precedence, MinPasswordLength

Name       Precedence MinPasswordLength
----       ---------- -----------------
PSO-Admins          1                16
```

## 11. Troubleshooting Scenarios

Faults A–D are the main exercise. Two more appear during the fixes:

**Fault E — Helpdesk still cannot reset ffischer after Task 3**

- *Break it:* fix ffischer in Task 3 while he is still in Domain Admins (or re-add him in Task 5 and then test the helpdesk reset).
- *Symptoms:* within an hour `adminCount` is back to 1 and inheritance is disabled again; *Access is denied* for eevans.
- *Diagnose:* `Get-ADUser ffischer -Properties adminCount, MemberOf`; `repadmin /showobjmeta DC01 <ffischer DN>` shows nTSecurityDescriptor rewritten by DC01.
- *Root cause:* this is **by design**: protected accounts must not be manageable by delegated helpdesk staff.
- *Fix:* none — admins reset their passwords through a tier-0 process; only *former* admins are repaired as in Task 3.

**Fault F — A service stops after adding its account to Protected Users**

- *Break it:* add `svc-web` (Lab 01-02-03) or any service account that uses NTLM or delegation to Protected Users.
- *Symptoms:* service fails to start/authenticate after the next ticket renewal; Authentication logs show ProtectedUser failures.
- *Diagnose:* `Get-WinEvent -LogName 'Microsoft-Windows-Authentication/ProtectedUserFailures-DomainController' -MaxEvents 10` on the DC.
- *Root cause:* Protected Users is for interactive human admins; it disables NTLM, DES/RC4, delegation and credential caching for its members.
- *Fix:* remove service accounts from the group; use gMSAs (Lab 02-02) and mark admin accounts *Account is sensitive and cannot be delegated* where Protected Users is not possible.

## 12. Final Solution

GG-HelpDesk keeps only the Reset Password delegation on `OU=Users,OU=Corp`; Account Operators is empty;
ffischer's orphaned AdminSDHolder state was repaired and, once re-promoted, he is protected by SDProp and Protected
Users; PSO-Admins (16 characters, precedence 1) applies through the global security group GG-Tier0-Admins and the
weak PSO-Legacy is removed. The before/after audit CSVs document the remediation. Scripts:
[Invoke-LabPrivilegeFault.ps1](scripts/Invoke-LabPrivilegeFault.ps1) ·
[Get-LabDelegationAudit.ps1](scripts/Get-LabDelegationAudit.ps1).

## 13. Lessons Learned

- Delegation drifts: audit explicit ACEs regularly and re-apply intended delegations from code.
- adminCount=1 is sticky; it explains most "the helpdesk cannot reset this user" tickets.
- PSOs target users and **global security** groups only; lowest precedence wins; always verify the *resultant* policy.
- Protected Users is a strong, cheap control for human admins — and a breaking change for anything using NTLM, delegation or RC4.
- Operator groups are legacy high-privilege groups; keep them empty.

> **ملاحظة:** سياسات كلمات المرور الدقيقة (PSO) لا تُطبق إلا على المستخدمين والمجموعات الأمنية العامة، والأولوية الأقل رقماً هي التي تفوز.

### References

- AdminSDHolder and SDProp: <https://learn.microsoft.com/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory>
- Fine-grained password policies: <https://learn.microsoft.com/windows-server/identity/ad-ds/get-started/adac/fine-grained-password-policies>
- Protected Users security group: <https://learn.microsoft.com/windows-server/security/credentials-protection-and-management/protected-users-security-group>

## 14. Cleanup and Reset

```powershell
# DC01 / MGMT01
Remove-ADGroupMember 'Protected Users' -Members ffischer -Confirm:$false
Remove-ADGroupMember 'Domain Admins' -Members ffischer -Confirm:$false
Remove-ADFineGrainedPasswordPolicy PSO-Admins -Confirm:$false
Get-ADFineGrainedPasswordPolicy -Filter "Name -eq 'PSO-Legacy'" | Remove-ADFineGrainedPasswordPolicy -Confirm:$false
Get-ADGroup -Filter "Name -eq 'GG-Tier0-Admins' -or Name -eq 'GD-Admins'" | Remove-ADGroup -Confirm:$false
Remove-ADGroupMember 'Account Operators' -Members eevans -Confirm:$false -ErrorAction SilentlyContinue
Remove-Item C:\Lab\audit-*.csv
```

After removing ffischer from Domain Admins, repeat Task 3 so his account is not left orphaned again. Sign out
ffischer everywhere (Protected Users tickets expire within 4 hours). Alternatively revert all DCs together to the
checkpoint taken before Task 0. In GNS3 delete the project.
