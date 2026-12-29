# Lab 02-02-04 — Service Account Modernization and Group Hygiene: Kerberoastable Audit, gMSA and dMSA Migration, Scope Conversion and Token Size

**Scope:** Modern — Windows Server 2025; maps to AZ-802 1.3.a and 1.3.c. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-02-04-service-accounts-and-group-hygiene` |
| Track / Module | Windows Server — [02-02 OUs, Users, Groups and Service Accounts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025 evaluation (DCs and hosts must be 2025 for dMSA), forest and OU design from Labs 02-01/02-02; not CML-Free compatible |
| Exam mapping | AZ-802 1.3.a users and groups · 1.3.c service accounts |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Audit the domain for **user accounts with SPNs** (Kerberoasting targets), their password age and encryption types, and for services that log on with domain user accounts.
- Choose the right identity per service: **virtual account**, **sMSA**, **gMSA**, **dMSA** or (last resort) a hardened user account.
- Migrate a two-node IIS farm to a **gMSA**, moving its SPN without creating a duplicate.
- Migrate a legacy Windows service to a **delegated MSA (dMSA)** with the Windows Server 2025 start/complete workflow.
- Apply the **group scope conversion** rules and measure **token size** (transitive group count).
- Audit **who may create objects in OUs**, the precondition for dMSA abuse ("BadSuccessor"-class issues).
- Diagnose four injected faults against measurable success criteria.

## 2. Scenario

An internal audit found eleven service accounts with passwords older than five years, two of them with SPNs and
`Password never expires`. Your brief: remove static passwords from the web farm (SRV01, SRV02 — app pool identity
`CORP\svc-weblegacy`, SPN `HTTP/web.corp.example.com`) and from a reporting service on SRV01 (`ReportSvc`, runs as
`CORP\svc-report`, vendor will not support reconfiguration), clean up group scopes that block a planned
multi-domain design, and prove nothing broke.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS/GC, KDS root key | Windows Server 2025 (from Lab 02-01) | 2 / 4 GB | 1 |
| SRV01 | IIS node 1 + ReportSvc | Windows Server 2025 evaluation, IIS | 2 / 3 GB | 1 |
| SRV02 | IIS node 2 | Windows Server 2025 evaluation, IIS | 2 / 3 GB | 1 |
| LAB-SW | 10.0.100.0/24 | Internal switch with NAT | — | 1 |

Evaluation media are sufficient. **dMSA requires Windows Server 2025 domain controllers and hosts**; on 2022 do the
gMSA and group parts and read the dMSA part. Not CML-Free compatible (no Windows images).

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01 10.0.100.10<br/>KDS root key, gmsa-web, dmsa-report"] --- SW["LAB-SW 10.0.100.0/24"]
    SRV01["SRV01 10.0.100.21<br/>IIS DefaultAppPool, ReportSvc"] --- SW
    SRV02["SRV02 10.0.100.22<br/>IIS DefaultAppPool"] --- SW
    SRV01 -. "retrieve gMSA password (member of GG-gMSA-WebHosts)" .-> DC01
    SRV02 -. "retrieve gMSA password" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10 |
| SRV02 | Ethernet | 10.0.100.22/24 | 10.0.100.1 | 10.0.100.10 |
| web.corp.example.com | DNS A records | 10.0.100.21, 10.0.100.22 (round robin) | — | — |

## 6. VLAN Table

Not applicable — single lab segment `LAB-SW` 10.0.100.0/24 without 802.1Q.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Get-LabServiceAccountInventory.ps1](scripts/Get-LabServiceAccountInventory.ps1) | DC01 | Read-only audit: SPN users, managed accounts, service logons, token size, OU CreateChild ACEs |
| [scripts/Invoke-LabServiceAccountMigration.ps1](scripts/Invoke-LabServiceAccountMigration.ps1) | DC01 / SRV01 / SRV02 | `-Mode Gmsa`, `GmsaHost`, `DmsaStart`, `DmsaComplete` |

## 8. Implementation Steps

**Task 0 — Starting state (DC01, SRV01, SRV02)**

```powershell
# DC01: OU and the two legacy accounts (passwords prompted)
New-ADOrganizationalUnit -Name 'Service Accounts' -Path 'DC=corp,DC=example,DC=com' -ErrorAction SilentlyContinue
foreach ($n in 'svc-weblegacy', 'svc-report') {
    New-ADUser -Name $n -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com' -PasswordNeverExpires $true -Enabled $true `
        -AccountPassword (Read-Host "Password for $n" -AsSecureString)
}
setspn -S HTTP/web.corp.example.com CORP\svc-weblegacy
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name web -IPv4Address 10.0.100.21
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name web -IPv4Address 10.0.100.22
# SRV01 and SRV02: IIS with Windows authentication, app pool as svc-weblegacy (credential prompted)
Install-WindowsFeature Web-Server, Web-Windows-Auth -IncludeManagementTools
# SRV01 only: a stand-in for the vendor service, running as svc-report
New-Service -Name ReportSvc -BinaryPathName 'C:\Windows\System32\svchost.exe -k netsvcs' -Credential (Get-Credential CORP\svc-report) -StartupType Manual
```

`ReportSvc` is a placeholder that will not actually start (it only needs a logon identity for the migration
exercise); a real lab can install any small service that runs under a domain account.

**Task 1 — Audit**

```powershell
.\Get-LabServiceAccountInventory.ps1 | Sort-Object Section | Format-Table -AutoSize
```

Record: which users have SPNs (Kerberoastable — any domain user can request a ticket encrypted with their key),
password ages, whether AES-only is set, which services run as which account, and any non-admin `CreateChild` ACEs on OUs.

**Task 2 — Choose the identity (fill in the decision table)**

| Service | Runs on | Needs network identity? | Choice | Why |
|---|---|---|---|---|
| IIS farm | 2 hosts | Yes (Kerberos to SQL later) | **gMSA** | Multi-host, password managed by DCs, 30-day rotation |
| ReportSvc | 1 host | Yes | **dMSA** | Vendor cannot reconfigure; migration keeps the old account's permissions |
| Local log shipper | 1 host | No | **Virtual account** (`NT SERVICE\<name>`) | Machine identity on the network is enough |
| Third-party app without MSA support | 1 host | Yes | Hardened user | 25+ char random password, FGPP, deny interactive/RDP logon, AES-only, monitored |

**Task 3 — gMSA for the web farm**

```powershell
# DC01
.\Invoke-LabServiceAccountMigration.ps1 -Mode Gmsa -WhatIf
.\Invoke-LabServiceAccountMigration.ps1 -Mode Gmsa
# SRV01, then SRV02
.\Invoke-LabServiceAccountMigration.ps1 -Mode GmsaHost
```

The SPN moves from `svc-weblegacy` to `gmsa-web` (an SPN must be unique in the forest). `klist purge -li 0x3e7`
gives the computer a new TGT that contains its new group (GG-gMSA-WebHosts) without a reboot.

**Task 4 — Retire the old web account**

```powershell
Disable-ADAccount svc-weblegacy
Invoke-WebRequest http://web.corp.example.com -UseDefaultCredentials -UseBasicParsing | Select-Object StatusCode   # from DC01
klist | Select-String 'HTTP/web'                                                                               # Kerberos ticket for the SPN
```

**Task 5 — dMSA for ReportSvc (Windows Server 2025)**

```powershell
# SRV01: allow the host to use dMSAs (policy value; also available as a GPO setting under Kerberos)
New-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters' -Force |
    New-ItemProperty -Name DelegatedMSAEnabled -Value 1 -PropertyType DWord -Force
# DC01
.\Invoke-LabServiceAccountMigration.ps1 -Mode DmsaStart
# SRV01: restart the service so the host picks up the migration state
Restart-Service ReportSvc -ErrorAction SilentlyContinue
# DC01, after confirming the service works
.\Invoke-LabServiceAccountMigration.ps1 -Mode DmsaComplete
Get-ADUser svc-report -Properties * | Format-List Name, Enabled, msDS-*        # migration link/state attributes
Get-ADServiceAccount dmsa-report -Properties * | Format-List Name, msDS-*
```

The superseded account is kept (rollback with `Undo-ADServiceAccountMigration` / `Reset-ADServiceAccountMigration`) but its
password is no longer used for the service. dMSA is new: read the current Microsoft article before using it in production.

**Task 6 — Who may create dMSAs?**

```powershell
.\Get-LabServiceAccountInventory.ps1 -Section OuAcl | Format-Table Name, Detail -Wrap
```

Any principal with generic `CreateChild` (or create rights for `msDS-DelegatedManagedServiceAccount`) on an OU can create a
dMSA there. Remove unneeded create rights (`dsacls "<OU DN>" /R <principal>` or ADUC *Advanced Security*) and keep DCs patched.

**Task 7 — Group scope conversion and token size**

```powershell
New-ADGroup GG-Reports -GroupScope Global -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com'
New-ADGroup GG-AllStaff -GroupScope Global -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com'
Add-ADGroupMember GG-AllStaff -Members GG-Reports
Set-ADGroup GG-Reports -GroupScope Universal       # refused: a global group that is a member of another global group
Remove-ADGroupMember GG-AllStaff -Members GG-Reports -Confirm:$false
Set-ADGroup GG-Reports -GroupScope Universal       # now allowed
.\Get-LabServiceAccountInventory.ps1 -Section Token -TokenThreshold 20
```

Conversion rules: Global → Universal only if the group is not a member of another global group; Domain Local →
Universal only if it contains no other domain local group; Universal → Global only if it contains no other
universal group; Universal → Domain Local always.

**Task 8 — Fault hunt.** A partner runs the four fault injections from section 11 (one at a time or all together).
Close each against the success criteria.

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | No enabled **user** account holds an SPN except documented exceptions | `-Section Spn` shows only disabled/approved accounts |
| S2 | `Test-ADServiceAccount gmsa-web` is `True` on SRV01 **and** SRV02 | Run on both hosts |
| S3 | `setspn -X` reports no duplicates | `found 0 group of duplicate SPNs` |
| S4 | Web request from DC01 returns 200 using Kerberos | `klist` shows `HTTP/web.corp.example.com` |
| S5 | dMSA migration completed; svc-report password no longer used | `msDS-*` migration attributes on both objects show the completed link (names per current Learn article); ReportSvc logs on as the dMSA |
| S6 | No non-admin `CreateChild` on OUs except approved delegations | `-Section OuAcl` |

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADServiceAccount gmsa-web -Properties PrincipalsAllowedToRetrieveManagedPassword, servicePrincipalName` | Retrieval group and SPN on the gMSA |
| `Test-ADServiceAccount gmsa-web` (SRV01, SRV02) | The host can retrieve and use the password |
| `Get-ItemProperty IIS:\AppPools\DefaultAppPool -Name processModel` | App pool identity `CORP\gmsa-web$` |
| `setspn -Q HTTP/web.corp.example.com` and `setspn -X` | One holder, no duplicates |
| `Get-ADServiceAccount dmsa-report -Properties *` | dMSA exists and is linked to svc-report |
| `Get-ADGroup GG-Reports \| Select GroupScope` | Universal after the legal conversion |

## 10. Expected Output

Representative output:

```text
PS C:\Lab> .\Get-LabServiceAccountInventory.ps1 -Section Spn | Format-Table -AutoSize
Section Name          Detail                    PasswordAgeDays AesOnly Privileged
------- ----          ------                    --------------- ------- ----------
Spn     svc-weblegacy HTTP/web.corp.example.com               0   False      False

PS C:\> setspn -X
Checking domain DC=corp,DC=example,DC=com
Processing entry 0
found 0 group of duplicate SPNs.

PS C:\> Test-ADServiceAccount -Identity gmsa-web
True
```

## 11. Troubleshooting Scenarios

**F1 — "Key does not exist" when creating the gMSA**

- *Inject:* in a fresh lab forest create the key with a future effective time: `Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(10))`.
- *Symptoms:* `New-ADServiceAccount` fails; the script stops with *KDS root key not effective*.
- *Diagnose:* `Get-KdsRootKey | Select EffectiveTime`.
- *Root cause:* DCs refuse to compute gMSA passwords until the key is effective (default 10 h, so all DCs have replicated it).
- *Fix (lab only):* `Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(-10))`. In production wait; never back-date in a multi-DC forest.

**F2 — gMSA works on SRV01 but not SRV02**

- *Inject:* `Remove-ADGroupMember GG-gMSA-WebHosts -Members (Get-ADComputer SRV02) -Confirm:$false`, then on SRV02 `klist purge -li 0x3e7`.
- *Symptoms:* `Test-ADServiceAccount` False on SRV02; app pool stops; WAS event 5021/5057.
- *Diagnose:* `Get-ADServiceAccount gmsa-web -Properties PrincipalsAllowedToRetrieveManagedPassword`; `Get-ADGroupMember GG-gMSA-WebHosts`.
- *Root cause:* the host is not an allowed retriever (or its TGT predates the membership).
- *Fix:* add SRV02$ back, `klist purge -li 0x3e7` on SRV02, `Test-ADServiceAccount`, recycle the pool.

**F3 — Kerberos to the web farm fails; NTLM fallback**

- *Inject:* `setspn -S HTTP/web.corp.example.com CORP\svc-weblegacy` is refused by `-S` because the SPN exists, so inject with `Set-ADUser svc-weblegacy -Add @{servicePrincipalName='HTTP/web.corp.example.com'}`.
- *Symptoms:* browsers prompt or fall back to NTLM; `klist get HTTP/web.corp.example.com` fails with `KDC_ERR_S_PRINCIPAL_UNKNOWN`-class or duplicate errors; event 11 (KDC) on DC01.
- *Diagnose:* `setspn -X`, `setspn -Q HTTP/web.corp.example.com` lists two holders.
- *Root cause:* duplicate SPN; the KDC cannot decide which key to use.
- *Fix:* `Set-ADUser svc-weblegacy -Remove @{servicePrincipalName='HTTP/web.corp.example.com'}`; always use `setspn -S` (checks duplicates).

**F4 — Scope conversion refused**

- *Inject:* re-add GG-Reports (now Universal) and try `Set-ADGroup GG-Reports -GroupScope Global` after adding a universal group to it: `New-ADGroup UG-Nested -GroupScope Universal -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com'; Add-ADGroupMember GG-Reports -Members UG-Nested`.
- *Symptoms:* *The group type cannot be changed* / constraint violation.
- *Root cause:* a universal group that contains another universal group cannot become global.
- *Fix:* remove the nested universal group (or keep Universal); re-run the conversion.

## 12. Final Solution

The web farm runs as `CORP\gmsa-web$` (retrievable by GG-gMSA-WebHosts = SRV01$, SRV02$; SPN `HTTP/web.corp.example.com`;
AES only); `svc-weblegacy` is disabled with no SPN. ReportSvc is migrated to `dmsa-report`; `svc-report` remains for
rollback only. GG-Reports was converted to Universal legally; token sizes and OU create rights were audited and reduced.
Scripts: [Get-LabServiceAccountInventory.ps1](scripts/Get-LabServiceAccountInventory.ps1) ·
[Invoke-LabServiceAccountMigration.ps1](scripts/Invoke-LabServiceAccountMigration.ps1).

## 13. Lessons Learned

- A user account with an SPN is a Kerberoasting target; managed accounts with 120+ character random passwords are not crackable in practice.
- gMSA for multi-host services, dMSA (2025) to migrate an existing account in place, virtual accounts for local-only services.
- SPNs must be unique forest-wide: move them, never copy them; `setspn -S` and `setspn -X` are the safety net.
- Group membership changes reach a computer only with a new TGT (`klist purge -li 0x3e7` or reboot).
- Object-creation rights on OUs are security-relevant: new object types (dMSA) inherit old delegations.

> **ملاحظة:** حساب مستخدم عليه SPN وكلمة مرور قديمة هدف مثالي لهجوم Kerberoasting؛ الحل الترحيل إلى gMSA أو dMSA لا مجرد تغيير كلمة المرور.

### References

- Group Managed Service Accounts overview: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/group-managed-service-accounts-overview>
- Delegated Managed Service Accounts: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/delegated-managed-service-accounts/delegated-managed-service-accounts-overview>
- Group scope and conversion: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/understand-security-groups>
- setspn: <https://learn.microsoft.com/windows-server/administration/windows-commands/setspn>

## 14. Cleanup and Reset

1. SRV01/SRV02: set DefaultAppPool back to `ApplicationPoolIdentity` (`Set-ItemProperty IIS:\AppPools\DefaultAppPool -Name processModel.identityType -Value 4`), `Uninstall-ADServiceAccount gmsa-web`; on SRV01 `sc.exe delete ReportSvc` and remove the `DelegatedMSAEnabled` value.
2. DC01: if the dMSA migration is not complete, `Reset-ADServiceAccountMigration -Identity dmsa-report -SupersededAccount (Get-ADUser svc-report).DistinguishedName`; then
   ```powershell
   'gmsa-web','dmsa-report' | ForEach-Object { Remove-ADServiceAccount $_ -Confirm:$false }
   'svc-weblegacy','svc-report' | ForEach-Object { Remove-ADUser $_ -Confirm:$false }
   'GG-gMSA-WebHosts','GG-Reports','GG-AllStaff','UG-Nested' | ForEach-Object { Remove-ADGroup $_ -Confirm:$false -ErrorAction SilentlyContinue }
   Get-DnsServerResourceRecord -ZoneName corp.example.com -Name web | Remove-DnsServerResourceRecord -ZoneName corp.example.com -Force
   ```
3. Keep the KDS root key (other labs use it) unless you revert DC01 to its pre-lab checkpoint; reverting all three VMs together is the fastest reset.
