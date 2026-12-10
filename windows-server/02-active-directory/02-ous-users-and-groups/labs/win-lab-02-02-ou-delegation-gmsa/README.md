# Lab 02-02 — OU Design, Bulk Users, AGDLP Groups, Delegation, gMSA and Recycle Bin

**Scope:** Modern — Windows Server 2022/2025 AD DS; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-02-ou-delegation-gmsa` |
| Track / Module | Windows Server — [02-02 OUs, Users and Groups](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), forest from Lab 02-01, Hyper-V/VMware/VirtualBox or GNS3 Windows templates; not CML-Free compatible |
| Exam mapping | AZ-802 — security principals, OUs, delegation, gMSA, Recycle Bin; legacy 70-742 |
| Validation status | Static review — scripts parsed and analysed with PSScriptAnalyzer, not executed on a hypervisor |

## 1. Objective

- Build a delegation- and GPO-friendly OU tree and redirect the default user/computer containers.
- Bulk-import users from CSV with initial passwords supplied as a SecureString.
- Implement AGDLP: role global groups nested into resource domain local groups.
- Delegate password reset/unlock on `OU=Users,OU=Corp` to `GG-HelpDesk` and prove it works only where intended.
- Create a gMSA (`gmsaWeb`) and run an IIS application pool on SRV01 under it.
- Enable the AD Recycle Bin and restore a deleted user with group memberships intact.

## 2. Scenario

Corp's new domain (from [Lab 02-01](../../../01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md))
still has every object in the default containers. The IT manager wants a clean
OU structure, staff created from the HR export, file-share permissions managed
only through groups, the service desk (Erin Evans) able to reset passwords for
staff but **not** for IT administrators, the intranet app pool to stop using a
shared password, and protection against accidental deletions.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01, DC02 | Domain controllers from Lab 02-01 | Windows Server 2025 | 2 |
| SRV01 | Domain member web server (`Install-WindowsFeature Web-Server -IncludeManagementTools`) | Windows Server 2025 Server Core | 1 |
| MGMT01 | Admin/HelpDesk test host with `RSAT-AD-Tools` | Windows Server 2025 Desktop Experience | 1 |
| LAB-SW | Virtual switch | Hyper-V internal vSwitch | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW 10.0.100.0/24 — corp.example.com"]
    end
    DC01["DC01 10.0.100.10<br/>DC/DNS/GC — scripts run here"] --- LAB
    DC02["DC02 10.0.100.11<br/>DC/DNS/GC"] --- LAB
    SRV01["SRV01 10.0.100.20<br/>IIS app pool as CORP\\gmsaWeb$"] --- LAB
    MGMT01["MGMT01 10.0.100.40<br/>eevans tests delegation"] --- LAB
    SRV01 -. "retrieves gMSA password (msDS-ManagedPassword)" .-> DC01
```

Logical OU/group design:

```mermaid
flowchart TD
    D["DC=corp,DC=example,DC=com"] --> CORP["OU=Corp"]
    D --> ADM["OU=Admin"]
    CORP --> USERS["OU=Users<br/>(GG-HelpDesk: Reset Password)"]
    USERS --> F["OU=Finance: aadams, bbrown"]
    USERS --> S["OU=Sales: cclark, ddavis"]
    USERS --> I["OU=IT: eevans, ffischer"]
    CORP --> GR["OU=Groups: GG-*, DL-*"]
    CORP --> CMP["OU=Computers > OU=Workstations"]
    CORP --> SRV["OU=Servers > FileServers, WebServers"]
    CORP --> SA["OU=ServiceAccounts: gmsaWeb"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 |

## 6. VLAN Table

Not applicable — one untagged server segment. Hyper-V: all VMs on internal vSwitch `LAB-SW` (no VLAN ID); VMware: one VMnet; VirtualBox: NAT Network `LAB-SW`.

## 7. Configuration Files

| Script / data | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabOUStructure.ps1](scripts/New-LabOUStructure.ps1) | DC01 | OU tree + `redirusr`/`redircmp` |
| [scripts/New-LabGroupModel.ps1](scripts/New-LabGroupModel.ps1) | DC01 | AGDLP groups and nesting |
| [scripts/lab-users.csv](scripts/lab-users.csv) | — | HR export (6 users) |
| [scripts/Import-LabUser.ps1](scripts/Import-LabUser.ps1) | DC01 | Bulk user creation + role group membership |
| [scripts/Grant-HelpDeskPasswordReset.ps1](scripts/Grant-HelpDeskPasswordReset.ps1) | DC01 | `dsacls` delegation (and `-Revoke`) |
| [scripts/New-LabGroupManagedServiceAccount.ps1](scripts/New-LabGroupManagedServiceAccount.ps1) | DC01 | KDS root key, GG-WebServers, gMSA |
| [scripts/Enable-LabRecycleBin.ps1](scripts/Enable-LabRecycleBin.ps1) | DC01 | Enable Recycle Bin, restore a user |

Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — OU structure**

```powershell
.\New-LabOUStructure.ps1 -WhatIf
.\New-LabOUStructure.ps1 -RedirectDefaults
Move-ADObject -Identity (Get-ADComputer SRV01).DistinguishedName -TargetPath 'OU=WebServers,OU=Servers,OU=Corp,DC=corp,DC=example,DC=com'
Move-ADObject -Identity (Get-ADComputer MGMT01).DistinguishedName -TargetPath 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com'
```

**Task 2 — Groups (before users, so memberships can be set during import)**

```powershell
.\New-LabGroupModel.ps1 -WhatIf
.\New-LabGroupModel.ps1
```

**Task 3 — Import users**

```powershell
.\Import-LabUser.ps1 -WhatIf
.\Import-LabUser.ps1            # prompts once for the initial password
.\New-LabGroupModel.ps1         # re-run: now adds eevans to GG-HelpDesk
```

**Task 4 — Delegate password reset**

```powershell
.\Grant-HelpDeskPasswordReset.ps1 -WhatIf
.\Grant-HelpDeskPasswordReset.ps1
```

Make ffischer an administrator to see AdminSDHolder in action:
`Add-ADGroupMember 'Domain Admins' -Members ffischer` and wait up to 60 minutes
(or trigger SDProp: on the PDC emulator, `$root=[ADSI]'LDAP://RootDSE'; $root.Put('runProtectAdminGroupsTask',1); $root.SetInfo()`).

Test on MGMT01 as eevans (first logon forces a password change):

```powershell
$hd = Get-Credential CORP\eevans
Start-Process powershell.exe -Credential $hd -ArgumentList '-NoExit','-Command','Import-Module ActiveDirectory'
# in the new window:
Set-ADAccountPassword -Identity cclark -Reset -NewPassword (Read-Host -AsSecureString 'New password')
Set-ADUser cclark -ChangePasswordAtLogon $true
Set-ADAccountPassword -Identity ffischer -Reset -NewPassword (Read-Host -AsSecureString)   # expected: Access is denied
```

**Task 5 — gMSA for the web app pool**

```powershell
# DC01
.\New-LabGroupManagedServiceAccount.ps1 -WhatIf
.\New-LabGroupManagedServiceAccount.ps1 -WebServer SRV01 -LabBackdateKdsKey
# SRV01 (as Domain Admin)
klist purge -li 0x3e7                       # refresh computer ticket so new group membership is seen
Install-WindowsFeature RSAT-AD-PowerShell
Install-ADServiceAccount -Identity gmsaWeb
Test-ADServiceAccount -Identity gmsaWeb
Import-Module WebAdministration
New-WebAppPool -Name Intranet
Set-ItemProperty IIS:\AppPools\Intranet -Name processModel -Value @{ userName = 'CORP\gmsaWeb$'; identityType = 3 }
```

`identityType = 3` is *SpecificUser*; IIS accepts the gMSA without a password.

**Task 6 — Recycle Bin**

```powershell
.\Enable-LabRecycleBin.ps1 -WhatIf
.\Enable-LabRecycleBin.ps1
Remove-ADUser -Identity cclark -Confirm:$false
.\Enable-LabRecycleBin.ps1 -RestoreSamAccountName cclark
```

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADOrganizationalUnit -SearchBase 'OU=Corp,DC=corp,DC=example,DC=com' -Filter * \| Measure-Object` | 12 OUs under Corp, all protected |
| `Get-ADDomain \| Select UsersContainer, ComputersContainer` | Defaults redirected to the Corp OUs |
| `Get-ADGroupMember DL-FS01-Finance-RW -Recursive` | aadams, bbrown reach the DL group only via GG-Finance-Users |
| `dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' \| Select-String HelpDesk` | Three inherited ACEs for GG-HelpDesk |
| eevans resets cclark: success; ffischer: *Access is denied* | Delegation scope and AdminSDHolder |
| `Test-ADServiceAccount gmsaWeb` on SRV01 | `True` |
| `Get-ADUser cclark -Properties MemberOf` after restore | GG-Sales-Users membership restored |

## 10. Expected Output

Representative output:

```text
PS C:\Lab> Get-ADGroupMember DL-FS01-Finance-RW -Recursive | Select-Object Name, SamAccountName

Name        SamAccountName
----        --------------
Alice Adams aadams
Bob Brown   bbrown
```

```text
PS C:\Lab> dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' | Select-String 'HelpDesk'

Allow CORP\GG-HelpDesk         SPECIAL ACCESS for Reset Password   <Inherited to user>
Allow CORP\GG-HelpDesk         SPECIAL ACCESS for pwdLastSet       <Inherited to user>
                                  WRITE PROPERTY
                                  READ PROPERTY
Allow CORP\GG-HelpDesk         SPECIAL ACCESS for lockoutTime      <Inherited to user>
                                  WRITE PROPERTY
                                  READ PROPERTY
```

```text
[SRV01]: PS C:\> Test-ADServiceAccount -Identity gmsaWeb
True

PS C:\Lab> Get-ADServiceAccount gmsaWeb -Properties PrincipalsAllowedToRetrieveManagedPassword | Format-List Name, SamAccountName, PrincipalsAllowedToRetrieveManagedPassword
Name                                       : gmsaWeb
SamAccountName                             : gmsaWeb$
PrincipalsAllowedToRetrieveManagedPassword : {CN=GG-WebServers,OU=Groups,OU=Corp,DC=corp,DC=example,DC=com}
```

```text
PS C:\Lab> .\Enable-LabRecycleBin.ps1 -RestoreSamAccountName cclark
Name            : Carol Clark
                  DEL:5b1e0c3d-8a4f-4b6e-9d2a-1c7f3e9a0b42
lastKnownParent : OU=Sales,OU=Users,OU=Corp,DC=corp,DC=example,DC=com
whenChanged     : 28/11/2026 11:20:41

SamAccountName DistinguishedName                                          MemberOf
-------------- -----------------                                          --------
cclark         CN=Carol Clark,OU=Sales,OU=Users,OU=Corp,DC=corp,DC=...   {CN=GG-Sales-Users,OU=Groups,OU=Corp,...}
```

## 11. Troubleshooting Scenarios

**Fault A — Delegation applied to the wrong OU**

- *Break it:* `.\Grant-HelpDeskPasswordReset.ps1 -Revoke`, then `.\Grant-HelpDeskPasswordReset.ps1 -OUDistinguishedName 'OU=Finance,OU=Users,OU=Corp,DC=corp,DC=example,DC=com'`.
- *Symptoms:* eevans can reset aadams (Finance) but gets *Access is denied* for cclark (Sales).
- *Diagnose:* `dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com'` shows no GG-HelpDesk ACE; `dsacls 'OU=Sales,…'` shows none inherited; `(Get-Acl "AD:CN=Carol Clark,OU=Sales,OU=Users,OU=Corp,DC=corp,DC=example,DC=com").Access | ? IdentityReference -like '*HelpDesk*'` is empty.
- *Root cause:* the ACEs were written one level too deep; inheritance flows down only.
- *Fix:* revoke on Finance (`-Revoke -OUDistinguishedName 'OU=Finance,…'`) and grant on `OU=Users,OU=Corp`.

**Fault B — gMSA cannot be installed on the web server**

- *Break it:* `Remove-ADGroupMember GG-WebServers -Members (Get-ADComputer SRV01) -Confirm:$false`, then on SRV01 `Uninstall-ADServiceAccount gmsaWeb` and `Install-ADServiceAccount gmsaWeb`. Variation: re-add the computer but skip `klist purge -li 0x3e7`.
- *Symptoms:* `Install-ADServiceAccount : Cannot install service account. Error Message: 'An unspecified error has occurred'`; `Test-ADServiceAccount` returns `False` with warning *"The test failed… the account is not allowed to retrieve the managed password"*; app pool `Intranet` stops with event 5059 (WAS).
- *Diagnose:* `Get-ADServiceAccount gmsaWeb -Properties PrincipalsAllowedToRetrieveManagedPassword`; `Get-ADGroupMember GG-WebServers`; on SRV01 `klist -li 0x3e7` (computer's TGT issue time vs group change).
- *Root cause:* only principals in `PrincipalsAllowedToRetrieveManagedPassword` can read `msDS-ManagedPassword`; the computer's existing Kerberos ticket does not carry the new group SID.
- *Fix:* re-add SRV01 to GG-WebServers, `klist purge -li 0x3e7` (or reboot), `Install-ADServiceAccount gmsaWeb`.

**Fault C — Restore fails because the Recycle Bin was never enabled**

- *Break it:* (fresh forest variant) delete ddavis **before** running Task 6, then enable the Recycle Bin.
- *Symptoms:* `Get-ADObject -Filter 'samAccountName -eq "ddavis"' -IncludeDeletedObjects` returns an object, but `Restore-ADObject` yields an account without department, group membership or other attributes (a reanimated tombstone) — or the object is absent if older than the tombstone lifetime.
- *Diagnose:* `Get-ADOptionalFeature 'Recycle Bin Feature'` — `EnabledScopes` was empty at deletion time; `Get-ADObject … -Properties *` shows most attributes stripped.
- *Root cause:* the Recycle Bin only preserves attributes for objects deleted **after** it is enabled.
- *Fix:* repopulate the attributes from HR data (re-run `Import-LabUser.ps1` after removing the stub) or perform an authoritative restore from backup; keep Recycle Bin enabled in every forest.

## 12. Final Solution

`OU=Corp` tree with Users (Finance/Sales/IT), Groups, Computers/Workstations,
Servers (FileServers/WebServers), ServiceAccounts, plus `OU=Admin`; defaults
redirected. Six users imported, AGDLP groups (GG-* → DL-FS01-*), GG-HelpDesk
holding Reset Password / pwdLastSet / lockoutTime on `OU=Users,OU=Corp`,
gMSA `gmsaWeb$` used by IIS app pool *Intranet* on SRV01, Recycle Bin enabled.
Scripts: [New-LabOUStructure.ps1](scripts/New-LabOUStructure.ps1) ·
[New-LabGroupModel.ps1](scripts/New-LabGroupModel.ps1) ·
[Import-LabUser.ps1](scripts/Import-LabUser.ps1) ·
[Grant-HelpDeskPasswordReset.ps1](scripts/Grant-HelpDeskPasswordReset.ps1) ·
[New-LabGroupManagedServiceAccount.ps1](scripts/New-LabGroupManagedServiceAccount.ps1) ·
[Enable-LabRecycleBin.ps1](scripts/Enable-LabRecycleBin.ps1).

## 13. Lessons Learned

- Design OUs for delegation and GPO targeting; use attributes for everything else.
- Grant permissions to domain local groups only; users go into global role groups.
- Delegation inherits downward — apply it at the highest OU that matches the intended scope.
- Privileged accounts are deliberately excluded from OU delegation by AdminSDHolder.
- gMSAs remove static service passwords; remember the KDS root key and the computer ticket refresh.
- Enable the Recycle Bin on day one — it does nothing for objects deleted before it was enabled.

> **ملاحظة:** في نموذج AGDLP لا تُمنح الصلاحيات للمستخدمين مباشرة أبداً؛ بل للمجموعة المحلية للمجال التي تضم مجموعات الأدوار العامة.

## 14. Cleanup and Reset

Labs 02-02-02 and 02-02-03 build on the OU tree, groups and users of this lab — clean up only when you are done
with the module, or take a checkpoint of **all** DCs together first.

**Option A — remove the objects (DC01, Domain Admin).** The Recycle Bin cannot be disabled once enabled; that is expected.

```powershell
# SRV01: gMSA and app pool
Remove-WebAppPool -Name Intranet
Uninstall-ADServiceAccount -Identity gmsaWeb
# DC01
Remove-ADServiceAccount -Identity gmsaWeb -Confirm:$false
Remove-ADGroupMember 'Domain Admins' -Members ffischer -Confirm:$false -ErrorAction SilentlyContinue
# Move SRV01/MGMT01 back to CN=Computers, undo redircmp/redirusr if -RedirectDefaults was used
Get-ADComputer -SearchBase 'OU=Corp,DC=corp,DC=example,DC=com' -Filter * | Move-ADObject -TargetPath 'CN=Computers,DC=corp,DC=example,DC=com'
redircmp 'CN=Computers,DC=corp,DC=example,DC=com'
redirusr 'CN=Users,DC=corp,DC=example,DC=com'
# Delete the OU trees (removes users, groups and the delegated ACEs with them)
foreach ($ou in 'OU=Corp,DC=corp,DC=example,DC=com', 'OU=Admin,DC=corp,DC=example,DC=com') {
    Get-ADOrganizationalUnit -SearchBase $ou -Filter * | Set-ADObject -ProtectedFromAccidentalDeletion $false
    Remove-ADOrganizationalUnit -Identity $ou -Recursive -Confirm:$false -WhatIf
}
```

Remove `-WhatIf` from the last command after checking the output. Deleted objects stay in the Recycle Bin for the
deleted-object lifetime (180 days by default).

**Option B — revert checkpoints** of DC01, DC02, SRV01 and MGMT01 taken before Task 1 — always all DCs together.
In GNS3 delete the project.
