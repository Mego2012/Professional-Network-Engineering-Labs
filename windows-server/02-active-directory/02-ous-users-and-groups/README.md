# Module 02-02 — OUs, Users, Groups and Service Accounts

**Scope:** Modern — Windows Server 2022/2025 AD DS; maps to AZ-802 (Windows Server Administrator Associate). Legacy MCSA mapping: 70-742.

Once the forest exists, the day-to-day work is object management: designing an
OU structure that supports delegation and Group Policy, creating users in bulk,
nesting groups so permissions stay manageable, running services under managed
accounts instead of passwords in spreadsheets, and recovering deleted objects.

## Learning Objectives

- Design an OU hierarchy driven by **administration (delegation)** and **Group Policy**, not by the org chart alone.
- Delegate specific tasks (password reset, group membership) to non-admins with the Delegation of Control wizard and `dsacls`, and audit the resulting ACEs.
- Create and bulk-import users and computers with the ActiveDirectory module.
- Explain group types and scopes (global, domain local, universal) and apply **AGDLP / AGUDLP** nesting.
- Deploy **group Managed Service Accounts (gMSA)** including the KDS root key, and know where standalone MSAs and Windows Server 2025 **dMSAs** fit.
- Enable and use the **AD Recycle Bin**, and compare it with authoritative restore.
- Protect privileged accounts with Protected Users, `AdminSDHolder` awareness and fine-grained password policies.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **Modern — AZ-802** | *Deploy and manage AD DS in on-premises and cloud environments* — create and manage AD DS security principals (users, groups, gMSA), manage OUs and delegation, manage the AD Recycle Bin; *Secure Windows Server…* — protected users, privileged access | Based on the AZ-800/AZ-801 objectives consolidated into AZ-802 — **confirm on learn.microsoft.com**. |
| **Legacy — MCSA 70-742** (retired 2021-01-31) | *Install and configure AD DS* — create and manage AD users and computers, AD groups and OUs; *Manage and maintain AD DS* — service accounts, password policies, AD recycle bin | Same technology; MCSA also tested `dsadd`/`csvde`/`ldifde`, which are now secondary to PowerShell. |

## Key Concepts

### 1. OU design principles

OUs exist for two reasons: **delegating administration** and **targeting Group
Policy**. Everything else (reporting, mirroring departments) can be done with
attributes. A practical tiered design:

```mermaid
flowchart TD
    D["corp.example.com"] --> C["OU=Corp"]
    D --> A["OU=Admin (Tier 0 accounts, PAWs)<br/>blocked inheritance, tightly controlled"]
    C --> U["OU=Users"]
    C --> G["OU=Groups"]
    C --> CO["OU=Computers"]
    C --> S["OU=Servers"]
    C --> SA["OU=ServiceAccounts"]
    U --> UF["OU=Finance"]
    U --> US["OU=Sales"]
    U --> UI["OU=IT"]
    CO --> CW["OU=Workstations"]
    CO --> CL["OU=Laptops"]
    S --> SF["OU=FileServers"]
    S --> SW["OU=WebServers"]
```

- Keep users and computers in **separate OUs** — user and computer GPO settings are applied to different objects, and loopback is rarely needed when the design is clean.
- **Do not leave objects in the default `CN=Users` and `CN=Computers` containers**: they are containers, not OUs, so GPOs cannot be linked to them. Redirect defaults with `redirusr "OU=Users,OU=Corp,DC=corp,DC=example,DC=com"` and `redircmp "OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com"`.
- Enable **ProtectedFromAccidentalDeletion** on OUs (default in ADAC/PowerShell).
- Keep depth shallow (≤ 5 levels) — deep trees complicate inheritance and troubleshooting.

### 2. Delegation

Delegation writes **ACEs** on the OU's security descriptor, normally inherited
to descendant objects of a specific class.

| Task | Rights granted (on descendant `user` objects) |
|---|---|
| Reset passwords + force change at logon | Extended right *Reset Password*; Read/Write `pwdLastSet`; optionally Write `lockoutTime` (unlock) |
| Manage group membership | Read/Write `member` on descendant `group` objects |
| Join computers to a specific OU | Create/Delete `computer` objects in the OU; plus *Validated write to DNS host name / SPN* |

Tools: *Delegation of Control Wizard* (ADUC), `dsacls`, `Set-Acl` on the `AD:`
drive. Audit with `dsacls "OU=…"` or `(Get-Acl "AD:OU=…").Access`. **Remove** a
delegation by removing ACEs — the wizard cannot undo itself.

> Members of protected groups (Domain Admins, Account Operators, Backup Operators…)
> get their ACL overwritten every 60 min by **SDProp** from `AdminSDHolder`, so
> OU delegation does **not** apply to them — by design. `adminCount=1` marks such
> accounts (and stays set even after they leave the group).

### 3. Users and computers

- Key identifiers: `sAMAccountName` (≤ 20 chars, pre-Windows 2000 logon `CORP\jdoe`), `userPrincipalName` (`jdoe@corp.example.com`, used for Entra ID sync — add a routable UPN suffix with `Set-ADForest -UPNSuffixes @{Add='example.com'}` in production), `objectSid`, `objectGUID`.
- Bulk creation: CSV → `Import-Csv | ForEach-Object { New-ADUser … }`. Initial passwords come from a SecureString prompt or a password generator, never a literal in the script.
- **Pre-staging computers**: `New-ADComputer -Name CL01 -Path "OU=Workstations,…"` lets a non-admin join that computer into the correct OU (with the delegation above).
- Default domain password/lockout policy lives in the *Default Domain Policy* GPO; **Fine-Grained Password Policies** (PSOs) override it for groups: `New-ADFineGrainedPasswordPolicy`, `Add-ADFineGrainedPasswordPolicySubject`.

### 4. Groups — type and scope

| Scope | Can contain (members) | Can be granted permissions on | Replicated in GC |
|---|---|---|---|
| **Global (GG)** | Users/computers/global groups from the **same domain** | Resources in any domain of the forest or trusting domains | Group object yes, membership no |
| **Domain local (DL)** | Users, global & universal groups from any trusted domain; DL groups from the same domain | Resources in the **same domain** only | Not with membership |
| **Universal (UG)** | Users, global & universal groups from any domain in the forest | Any domain in the forest | **Yes, including membership** |

Type: **Security** (has a SID, usable in ACLs) or **Distribution** (email lists only).

**AGDLP**: **A**ccounts → **G**lobal groups (by role) → **D**omain **L**ocal groups (by resource + permission) → **P**ermissions.
**AGUDLP** inserts **U**niversal groups to aggregate global groups from several domains.

```mermaid
flowchart LR
    U1["alice (Finance)"] --> GG["GG-Finance-Users<br/>(Global, role)"]
    U2["bob (Finance)"] --> GG
    U3["carol (Audit)"] --> GGA["GG-Audit-Users"]
    GG --> DLRW["DL-FS01-Finance-RW<br/>(Domain local, resource+right)"]
    GGA --> DLRO["DL-FS01-Finance-RO"]
    DLRW --> P1["NTFS Modify on<br/>\\\\FS01\\Finance"]
    DLRO --> P2["NTFS Read on<br/>\\\\FS01\\Finance"]
```

Why bother: when a new auditor joins you change one global group; when a new
share is created you create two DL groups and nest the roles. ACLs never contain
users. Token size grows with group count — keep nesting purposeful (Kerberos
`MaxTokenSize` is 48 KB by default on current Windows).

### 5. Service accounts

| Type | Password | Used on | Notes |
|---|---|---|---|
| Regular user account | Human-managed (often never changed) | Any | Avoid — the classic Kerberoasting target |
| **sMSA** (standalone MSA, 2008 R2) | Auto, 30 days | **One** computer | Legacy; superseded by gMSA |
| **gMSA** (2012+) | Auto, computed by DCs from the **KDS root key**; 240-byte random, rotated every 30 days | Many computers listed in `PrincipalsAllowedToRetrieveManagedPassword` | Services, scheduled tasks, IIS app pools, SQL Server; not for interactive logon |
| **dMSA** (delegated MSA, Windows Server 2025) | Auto, machine-bound | Replaces/migrates an existing service account | Disables the old account's password; requires 2025 DCs |

gMSA prerequisites: a **KDS root key** (`Add-KdsRootKey -EffectiveImmediately`
— which still waits 10 hours so all DCs replicate it; in an isolated lab you can
backdate with `-EffectiveTime ((Get-Date).AddHours(-10))`), domain functional
level 2012+ (any current level), and the consuming host in the allowed group.
On the host: `Install-ADServiceAccount gmsaWeb` then `Test-ADServiceAccount gmsaWeb`.

### 6. Recovering deleted objects

| Method | Prerequisite | Restores | Notes |
|---|---|---|---|
| **AD Recycle Bin** | Forest level 2008 R2+; enable once (irreversible) | All attributes including group memberships (linked values) | `Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects` → `Restore-ADObject`; ADAC GUI; default deleted-object lifetime = tombstone lifetime (180 days) |
| Tombstone reanimation | None | Only attributes kept on tombstones (most are stripped) | Pre-Recycle-Bin method, legacy |
| **Authoritative restore** | System-state backup, DSRM | Everything as of the backup | `ntdsutil "authoritative restore" "restore subtree …"`; used when Recycle Bin wasn't enabled or for mass corruption |

### 7. Protecting privileged accounts

- **Protected Users** group: no NTLM, no DES/RC4 in Kerberos, no unconstrained delegation, 4-hour TGT, no cached credentials. Add admins (never service accounts or computer accounts).
- "Account is sensitive and cannot be delegated" on admin accounts.
- Separate admin accounts (`adm-alice`) from daily accounts; tiered administration (Tier 0 = DCs/AD).
- **Windows LAPS** (built into Windows Server 2019+ with April 2023 updates and 2025) for local admin passwords, stored encrypted in AD or Entra ID.

## Configuration Reference

```powershell
# OUs
New-ADOrganizationalUnit -Name Corp -Path 'DC=corp,DC=example,DC=com'
New-ADOrganizationalUnit -Name Users -Path 'OU=Corp,DC=corp,DC=example,DC=com'
Get-ADOrganizationalUnit -Filter * | Select-Object DistinguishedName, ProtectedFromAccidentalDeletion
redircmp 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com'

# Users
$pw = Read-Host -AsSecureString -Prompt 'Initial password'
New-ADUser -Name 'Alice Adams' -GivenName Alice -Surname Adams -SamAccountName aadams `
    -UserPrincipalName aadams@corp.example.com -Department Finance `
    -Path 'OU=Finance,OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -AccountPassword $pw -Enabled $true -ChangePasswordAtLogon $true
Set-ADAccountPassword -Identity aadams -Reset -NewPassword (Read-Host -AsSecureString)
Unlock-ADAccount -Identity aadams
Search-ADAccount -LockedOut | Select-Object SamAccountName
Search-ADAccount -AccountInactive -TimeSpan 90.00:00:00 -UsersOnly

# Groups (AGDLP)
New-ADGroup -Name GG-Finance-Users -GroupScope Global -GroupCategory Security -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
New-ADGroup -Name DL-FS01-Finance-RW -GroupScope DomainLocal -GroupCategory Security -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
Add-ADGroupMember -Identity GG-Finance-Users -Members aadams
Add-ADGroupMember -Identity DL-FS01-Finance-RW -Members GG-Finance-Users
Get-ADGroupMember -Identity DL-FS01-Finance-RW -Recursive

# Delegation: HelpDesk resets passwords for users in OU=Users
dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' /I:S /G 'CORP\GG-HelpDesk:CA;Reset Password;user'
dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' /I:S /G 'CORP\GG-HelpDesk:RPWP;pwdLastSet;user'
dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' /I:S /G 'CORP\GG-HelpDesk:RPWP;lockoutTime;user'

# gMSA
Add-KdsRootKey -EffectiveImmediately          # production: wait 10 h before first gMSA
New-ADServiceAccount -Name gmsaWeb -DNSHostName gmsaWeb.corp.example.com `
    -PrincipalsAllowedToRetrieveManagedPassword GG-WebServers -Path 'OU=ServiceAccounts,OU=Corp,DC=corp,DC=example,DC=com'
Install-ADServiceAccount -Identity gmsaWeb    # on the member server
Test-ADServiceAccount -Identity gmsaWeb

# Recycle Bin
Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target corp.example.com
Get-ADObject -Filter 'samAccountName -eq "aadams"' -IncludeDeletedObjects | Restore-ADObject

# Fine-grained password policy for admins
New-ADFineGrainedPasswordPolicy -Name PSO-Admins -Precedence 10 -MinPasswordLength 16 -LockoutThreshold 5 `
    -ComplexityEnabled $true -MaxPasswordAge 180.00:00:00 -LockoutDuration 00:30:00 -LockoutObservationWindow 00:30:00
Add-ADFineGrainedPasswordPolicySubject -Identity PSO-Admins -Subjects 'Domain Admins'
Get-ADUserResultantPasswordPolicy -Identity adm-alice
```

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-ADOrganizationalUnit -Filter * \| Sort-Object DistinguishedName` | Expected tree, all `ProtectedFromAccidentalDeletion = True` |
| `Get-ADUser -SearchBase 'OU=Users,OU=Corp,…' -Filter * -Properties Department \| Group-Object Department` | Users landed in correct OUs/departments |
| `Get-ADGroupMember DL-FS01-Finance-RW -Recursive` | Users reach the DL group only through the GG |
| `dsacls 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com'` | `Allow CORP\GG-HelpDesk SPECIAL ACCESS for Reset Password` inherited to user objects |
| `Get-KdsRootKey` | One key with `EffectiveTime` in the past |
| `Get-ADServiceAccount gmsaWeb -Properties PrincipalsAllowedToRetrieveManagedPassword` | Allowed group listed |
| `Test-ADServiceAccount gmsaWeb` (on the server) | `True` |
| `Get-ADOptionalFeature 'Recycle Bin Feature' \| Select-Object EnabledScopes` | Not empty — feature enabled |

## Troubleshooting

| Symptom | Cause | Diagnose | Fix |
|---|---|---|---|
| HelpDesk "Access denied" resetting a user's password | Delegation on a different OU, or user is in a protected group (AdminSDHolder) | `dsacls` on the OU; `Get-ADUser x -Properties adminCount` | Delegate on the correct OU; do not delegate on privileged accounts |
| GPO not applying to new users | Users created in `CN=Users` container | `Get-ADUser x \| Select DistinguishedName` | Move to OU; `redirusr` |
| `Test-ADServiceAccount` returns False | Host not in allowed group, or host's Kerberos ticket predates group change | `Get-ADServiceAccount -Properties PrincipalsAllowedToRetrieveManagedPassword`; `klist -li 0x3e7` | Add computer to group; `klist purge -li 0x3e7` or reboot |
| `New-ADServiceAccount`: "Key does not exist" | No KDS root key, or not yet effective | `Get-KdsRootKey` | `Add-KdsRootKey`, wait/replicate |
| Restored user is missing group memberships | Recycle Bin was not enabled (tombstone reanimation) | `Get-ADOptionalFeature` | Re-add memberships; enable Recycle Bin now |
| Cannot add a global group from domain B to a global group in domain A | Global groups only contain members of their own domain | — | Use a universal or domain local group |
| User has too many groups — Kerberos failures | Token bloat | `whoami /groups \| measure` | Simplify nesting; remove stale groups |

## Knowledge Check

**Q1.** What are the two primary drivers for creating an OU?

<details><summary>Answer</summary>

Delegation of administration and Group Policy targeting. Other groupings can be achieved with attributes or groups.

</details>

**Q2.** Why can't you link a GPO to `CN=Users`, and how do you prevent new accounts landing there?

<details><summary>Answer</summary>

`CN=Users` is a container, not an OU; GPOs link only to sites, domains and OUs. Use `redirusr` (and `redircmp` for computers) to change the default location for accounts created without a path.

</details>

**Q3.** In AGDLP, which group scope receives the NTFS permission, and why?

<details><summary>Answer</summary>

The domain local group. It represents "resource + permission", can contain global/universal groups from any trusted domain, and is only valid in its own domain, matching where the resource lives.

</details>

**Q4.** Which group scope has its membership replicated to the global catalog, and what is the implication?

<details><summary>Answer</summary>

Universal. Membership changes cause forest-wide GC replication, so universal groups should contain global groups (stable) rather than individual users.

</details>

**Q5.** What does a gMSA need before it can be created, and how does a server use it?

<details><summary>Answer</summary>

A KDS root key in the forest (effective/replicated). The gMSA lists the computers (usually via a group) allowed to retrieve its password; the server runs `Install-ADServiceAccount`, and the service is configured with logon `CORP\gmsaWeb$` and no password.

</details>

**Q6.** A HelpDesk user can reset passwords for normal users but not for a former Domain Admin who was removed from the group last month. Why?

<details><summary>Answer</summary>

While the account was protected, SDProp replaced its ACL with AdminSDHolder's and disabled inheritance; `adminCount=1` remains. Re-enable inheritance on the account (and clear `adminCount`) after verifying it is no longer privileged.

</details>

**Q7.** What is restored by the AD Recycle Bin that tombstone reanimation loses?

<details><summary>Answer</summary>

All attributes, including linked attributes such as group memberships (`memberOf`/`member`) and manager links, because deleted objects keep their attributes for the deleted-object lifetime.

</details>

**Q8.** How do you give administrators a 16-character minimum password while users keep 12?

<details><summary>Answer</summary>

Create a Fine-Grained Password Policy (PSO) with `MinPasswordLength 16`, precedence lower than any other applicable PSO, and apply it to the admin global group with `Add-ADFineGrainedPasswordPolicySubject`.

</details>

**Q9.** What is a dMSA and which release introduced it?

<details><summary>Answer</summary>

A delegated Managed Service Account, introduced with Windows Server 2025: it can take over an existing service account (migrating its permissions) and binds authentication to the machine identity, disabling the original account's password use.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-02-02-ou-delegation-gmsa](labs/win-lab-02-02-ou-delegation-gmsa/README.md) | 1 Fundamentals | Build the Corp OU tree, bulk-import users from CSV, AGDLP groups, HelpDesk password-reset delegation, a gMSA for a web server, and Recycle Bin recovery |
| [win-lab-02-02-02-identity-lifecycle-automation](labs/win-lab-02-02-02-identity-lifecycle-automation/README.md) | 2 Intermediate | Joiner/mover/leaver reconciliation from an HR CSV feed with AGDLP role groups, contractor expiry, change log and stale-account hygiene |
| [win-lab-02-02-03-privileged-access-audit](labs/win-lab-02-02-03-privileged-access-audit/README.md) | 3 Advanced | Privileged access audit: excessive delegation, operator groups, orphaned adminCount (AdminSDHolder), fine-grained password policy targeting/precedence and Protected Users side effects |
| [win-lab-02-02-04-service-accounts-and-group-hygiene](labs/win-lab-02-02-04-service-accounts-and-group-hygiene/README.md) | 3 Advanced | Kerberoastable service-account audit, gMSA farm and dMSA migration, SPN uniqueness, group scope conversion rules, token size and OU create-right review with four injected faults |
| [win-lab-02-02-05-delegation-and-protected-users-rollout](labs/win-lab-02-02-05-delegation-and-protected-users-rollout/README.md) | 2 Intermediate | Least-privilege delegation with dsacls (helpdesk reset/unlock, computer join, group owners), delegation report, Protected Users readiness and pilot rollout with four tickets |

Previous: [Module 02-01](../01-adds-deployment/README.md) · Next: [Module 02-03 — Group Policy](../03-group-policy/README.md).

### References

- Best practices for OU design / delegation: <https://learn.microsoft.com/windows-server/identity/ad-ds/plan/delegating-administration-by-using-ou-objects>
- Active Directory security groups: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/understand-security-groups>
- Group Managed Service Accounts overview: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/group-managed-service-accounts-overview>
- Delegated Managed Service Accounts: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/delegated-managed-service-accounts/delegated-managed-service-accounts-overview>
- AD Recycle Bin step-by-step: <https://learn.microsoft.com/windows-server/identity/ad-ds/get-started/adac/active-directory-recycle-bin>
- Protected Users security group: <https://learn.microsoft.com/windows-server/security/credentials-protection-and-management/protected-users-security-group>

## ملخص بالعربية

تُنشأ الوحدات التنظيمية OU لسببين رئيسيين: **تفويض الإدارة** و**ربط سياسات المجموعة**. نفصل المستخدمين عن
الأجهزة، ولا نترك الحسابات في الحاويتين الافتراضيتين `CN=Users` و`CN=Computers` لأنهما ليستا OU ولا يمكن
ربط GPO بهما، ونستخدم `redirusr` و`redircmp` لتغيير المكان الافتراضي.

التفويض يعني إضافة صلاحيات ACE على الـ OU، مثل منح فريق الدعم حق "Reset Password" على كائنات المستخدمين عبر
معالج التفويض أو الأداة `dsacls`. حسابات المجموعات المحمية (مثل Domain Admins) لا يشملها التفويض لأن آلية
SDProp تعيد صلاحياتها من AdminSDHolder كل ساعة.

للمجموعات ثلاثة نطاقات: Global و Domain Local و Universal. نطبق نموذج **AGDLP**: الحسابات في مجموعات Global
حسب الدور، وهذه داخل مجموعات Domain Local حسب المورد والصلاحية، والصلاحيات تُمنح للمجموعة المحلية فقط. وفي
الغابات متعددة المجالات نضيف مجموعات Universal في الوسط (AGUDLP).

بدلاً من حسابات الخدمة بكلمات مرور ثابتة نستخدم **gMSA** التي تغيّر كلمة مرورها تلقائياً كل 30 يوماً، وتحتاج
مفتاح KDS Root Key، ويحدد الخصيصة `PrincipalsAllowedToRetrieveManagedPassword` الخوادم المسموح لها. أضاف
Windows Server 2025 نوعاً جديداً هو dMSA. وأخيراً نفعّل **سلة محذوفات AD** لاستعادة الكائنات المحذوفة بكل
خصائصها بما فيها عضويات المجموعات، ونحمي الحسابات المميزة بمجموعة Protected Users وسياسات كلمات مرور دقيقة PSO.
