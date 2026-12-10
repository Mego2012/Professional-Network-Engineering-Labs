# Lab 05-02-02 — Password Policies, Account Security Options, NTLM Restriction and AES-Only Kerberos

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-02-02-password-policy-and-ntlm-restriction` |
| Track / Module | Windows Server — [05-02 Authentication and Kerberos](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 + Windows 11 Enterprise evaluations; not CML-Free compatible |
| Exam mapping | AZ-802 — 6.2.a password policies, 6.2.f user account security options, 6.2.i authentication protocols, 7.3.f Kerberos troubleshooting |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Review the default domain password and lockout policy and create **fine-grained password policies** for administrators and service accounts.
- Find and fix risky **user-account security options** (no pre-authentication, reversible encryption, delegable admins, RC4-only service accounts).
- **Audit NTLM** across the domain, identify the remaining NTLM dependencies and then **deny incoming NTLM** on one server.
- Move a service account and the servers to **AES-only Kerberos** and prove it with event 4769 and `klist`.

## 2. Scenario

The identity team of `corp.example.com` must close three audit findings: one password policy for everybody
(including Domain Admins and service accounts), user accounts with dangerous flags, and NTLM everywhere. The
target state is: admins and service accounts get stronger password rules than users, no account can be
AS-REP-roasted or delegated if privileged, the reports server SRV01 no longer accepts NTLM, and the Kerberos
tickets for the reporting service use AES only. Nothing may break the reporting application on the way.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS, KDC, PDC emulator | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| SRV01 | Reports server (`\\srv01\Reports` share), NTLM-restricted target | Windows Server 2025/2022 Standard | 2 / 2 GB | 1 |
| SRV02 | Legacy app server (generates NTLM by IP-based access) | Windows Server 2025/2022 Standard | 2 / 2 GB | 1 |
| CL01 | Domain client, RSAT | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

Licences: Windows Server evaluation (180 days), Windows 11 Enterprise evaluation (90 days). Domain functional
level 2008 or higher for PSOs (any supported DFL today). Not CML-Free compatible (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01<br/>10.0.100.10/24<br/>KDC, NTLM domain audit"] -- "Ethernet / port1" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    SRV01["SRV01<br/>10.0.100.20/24<br/>Reports share, NTLM denied"] -- "Ethernet / port2" --- SW
    SRV02["SRV02<br/>10.0.100.21/24<br/>Legacy app (NTLM client)"] -- "Ethernet / port3" --- SW
    CL01["CL01 (Win 11)<br/>10.0.100.50/24"] -- "Ethernet / port4" --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (reserved) | 127.0.0.1 | Domain controller |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Reports server |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10 | Legacy app server |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 | Client |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, no router) | All nodes, untagged |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabFineGrainedPasswordPolicy.ps1](scripts/Set-LabFineGrainedPasswordPolicy.ps1) | DC01 | Create/update `PSO-Admins` and `PSO-ServiceAccounts`, apply to groups, show resultant policy |
| [scripts/Get-LabAccountSecurityReport.ps1](scripts/Get-LabAccountSecurityReport.ps1) | CL01 (RSAT) | Read-only report of risky account flags |
| [scripts/Get-LabNtlmUsageReport.ps1](scripts/Get-LabNtlmUsageReport.ps1) | CL01 / DC01 | Read-only NTLM audit summary (8001–8004, 4001–4004, 4624 NTLM) |

## 8. Implementation Steps

**Task 1 — Test accounts (DC01)** — passwords are typed at secure prompts:

```powershell
New-ADGroup -Name GG-ServiceAccounts -GroupScope Global -GroupCategory Security -Path 'OU=Tier0,DC=corp,DC=example,DC=com'
New-ADUser -Name svc-reports -Path 'OU=Tier0,DC=corp,DC=example,DC=com' -Enabled $true `
    -AccountPassword (Read-Host -AsSecureString -Prompt 'Password for svc-reports (24+ chars)')
Add-ADGroupMember -Identity GG-ServiceAccounts -Members svc-reports
Set-ADUser -Identity svc-reports -ServicePrincipalNames @{ Add = 'HTTP/reports.corp.example.com' } -KerberosEncryptionType RC4
Set-ADAccountControl -Identity svc-reports -DoesNotRequirePreAuth $true      # the audit finding
Set-ADAccountControl -Identity adm0-alice -AccountNotDelegated $false
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name reports -IPv4Address 10.0.100.20
```

`GG-Tier0-Admins` and `adm0-alice` come from Lab 05-01-02; create them as in that lab if missing.

**Task 2 — Default policy and fine-grained policies (DC01)**

```powershell
Get-ADDefaultDomainPasswordPolicy
Set-ADDefaultDomainPasswordPolicy -Identity corp.example.com -MinPasswordLength 12 -LockoutThreshold 10 `
    -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00 -WhatIf
Set-ADDefaultDomainPasswordPolicy -Identity corp.example.com -MinPasswordLength 12 -LockoutThreshold 10 `
    -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00
.\Set-LabFineGrainedPasswordPolicy.ps1 -WhatIf
.\Set-LabFineGrainedPasswordPolicy.ps1 -Verbose
Get-ADUserResultantPasswordPolicy -Identity adm0-alice
```

The default policy can only be set in the *Default Domain Policy* scope (the cmdlet writes the domain head);
PSOs override it per user/global group, lowest precedence wins.

**Task 3 — Account security options (CL01 with RSAT)**

```powershell
.\Get-LabAccountSecurityReport.ps1 | Format-Table -AutoSize
Set-ADAccountControl -Identity svc-reports -DoesNotRequirePreAuth $false
Set-ADUser -Identity svc-reports -KerberosEncryptionType AES128, AES256
Get-ADGroupMember -Identity GG-Tier0-Admins | Set-ADAccountControl -AccountNotDelegated $true
Set-ADUser -Identity adm0-alice -LogonWorkstations 'PAW01,DC01'      # optional, legacy restriction
.\Get-LabAccountSecurityReport.ps1 | Format-Table -AutoSize
```

Then **reset the svc-reports password** (`Set-ADAccountPassword -Identity svc-reports -Reset -NewPassword (Read-Host -AsSecureString)`):
AES keys are derived at password change, so an old account without AES keys keeps failing until reset.

**Task 4 — Audit NTLM (DC01, GPMC)**

1. GPO `SEC-NTLM-Audit-DC` on *Domain Controllers*: *Security Options > Network security: Restrict NTLM: Audit NTLM authentication in this domain* = **Enable all**.
2. GPO `SEC-NTLM-Audit-Servers` on `OU=Servers`: *Network security: Restrict NTLM: Audit Incoming NTLM Traffic* = **Enable auditing for all accounts**; *Outgoing NTLM traffic to remote servers* = **Audit all**.
3. `gpupdate /force` everywhere. Generate traffic from SRV02 and CL01:

```powershell
dir \\10.0.100.20\Reports        # IP address -> no SPN -> NTLM
dir \\srv01.corp.example.com\Reports   # name -> Kerberos
```

4. Collect evidence: `.\Get-LabNtlmUsageReport.ps1 -ComputerName DC01, SRV01 -Hours 2 | Format-Table -AutoSize`.

**Task 5 — Deny incoming NTLM on SRV01 (GPMC)**

Create GPO `SEC-NTLM-Deny-SRV01`, security-filtered to SRV01: *Network security: Restrict NTLM: Incoming NTLM
traffic* = **Deny all domain accounts**. Fix the dependency first: change the legacy app on SRV02 to use
`\\srv01.corp.example.com\Reports` (update its config / mapped drive). Then `gpupdate /force` on SRV01 and repeat both
`dir` commands from SRV02.

**Task 6 — AES-only Kerberos (GPMC + CL01)**

In `SEC-NTLM-Audit-Servers` set *Network security: Configure encryption types allowed for Kerberos* =
**AES128_HMAC_SHA1, AES256_HMAC_SHA1, Future encryption types**. On CL01 as a domain user:

```powershell
klist purge
klist get HTTP/reports.corp.example.com
```

On DC01 confirm the ticket type: event **4769** for `HTTP/reports.corp.example.com` with *Ticket Encryption Type*
`0x12` (AES256). See [Kerberos encryption types](https://learn.microsoft.com/windows-server/security/kerberos/kerberos-authentication-overview)
and the current RC4 deprecation guidance on Microsoft Learn before disabling RC4 domain-wide.

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `Get-ADUserResultantPasswordPolicy adm0-alice` | DC01 | `PSO-Admins`, MinPasswordLength 16 |
| `Get-ADUserResultantPasswordPolicy svc-reports` | DC01 | `PSO-ServiceAccounts`, LockoutThreshold 0 |
| `.\Get-LabAccountSecurityReport.ps1` | CL01 | Only the expected `SPN on user` finding for svc-reports remains |
| `.\Get-LabNtlmUsageReport.ps1 -ComputerName SRV01` | CL01 | After Task 5: `BLOCKED` rows only for the test IP access, no Audit rows from the app |
| `dir \\10.0.100.20\Reports` | SRV02 | *Access is denied* — NTLM refused |
| `dir \\srv01.corp.example.com\Reports` | SRV02 | Works (Kerberos) |
| `klist get HTTP/reports.corp.example.com` | CL01 | `KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96` |
| 4769 *Ticket Encryption Type* | DC01 | `0x12`, never `0x17` (RC4) for this SPN |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Get-LabAccountSecurityReport.ps1 | Format-Table -AutoSize

SamAccountName PasswordLastSet      Issues
-------------- ---------------      ------
svc-reports    12/09/2026 09:02:11  NoPreAuth (AS-REP roastable); SPN on user (Kerberoastable); EncTypes=RC4
adm0-alice     12/01/2026 14:20:45  Privileged but delegable
```

```text
PS C:\Labs> .\Get-LabNtlmUsageReport.ps1 -ComputerName DC01, SRV01 -Hours 2 | Format-Table -AutoSize

Computer EventId Kind    Account          Workstation NtlmVersion Count
-------- ------- ----    -------          ----------- ----------- -----
DC01        8004 Audit   app01            SRV02                       14
SRV01       4624 Logon   CORP\app01       SRV02       NTLM V2         14
SRV01       8003 Audit   app01            SRV02                       14
```

```text
PS C:\> klist get HTTP/reports.corp.example.com
...
#1>     Client: user1 @ CORP.EXAMPLE.COM
        Server: HTTP/reports.corp.example.com @ CORP.EXAMPLE.COM
        KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96
```

## 11. Troubleshooting Scenarios

**Fault A — PSO does not apply**

- *Break it:* `Add-ADFineGrainedPasswordPolicySubject -Identity PSO-Admins -Subjects (Get-ADOrganizationalUnit -Filter "Name -eq 'Tier0'")` (or apply it to a domain-local group).
- *Symptoms:* the cmdlet errors or the PSO is linked but `Get-ADUserResultantPasswordPolicy adm0-alice` returns nothing (default policy).
- *Diagnose:* `Get-ADFineGrainedPasswordPolicySubject PSO-Admins`; `Get-ADGroup GG-Tier0-Admins | Select GroupScope`.
- *Root cause:* PSOs apply to users and **global** security groups only, not OUs or domain-local groups.
- *Fix:* apply the PSO to the global group (shadow group pattern if you think in OUs).

**Fault B — Application breaks after NTLM is denied**

- *Break it:* configure Task 5 before fixing the app path on SRV02.
- *Symptoms:* the legacy app on SRV02 reports *Access is denied* on `\\10.0.100.20\Reports`; SRV01 NTLM/Operational logs block event **4002**/**4003**.
- *Diagnose:* `Get-LabNtlmUsageReport.ps1 -ComputerName SRV01` shows `BLOCKED` with the app account; `klist` on SRV02 shows no ticket for `cifs/10.0.100.20`.
- *Root cause:* access by IP address has no matching SPN, so Windows falls back to NTLM.
- *Fix:* use the DNS name (Kerberos), or — only if truly needed — register an IP SPN and enable IP-based Kerberos (`TryIPSPN` client setting, see Microsoft Learn). Re-audit before denying again.

**Fault C — KDC_ERR_ETYPE_NOTSUPP after AES-only**

- *Break it:* create `svc-old` with an SPN, set `-KerberosEncryptionType RC4` and do not reset its password; request its ticket from a server that only allows AES.
- *Symptoms:* `klist get HTTP/old.corp.example.com` fails with *0x8009030e* / *KDC has no support for encryption type*; DC01 logs 4769 failure code **0xE**.
- *Diagnose:* `Get-ADUser svc-old -Properties msDS-SupportedEncryptionTypes, PasswordLastSet`.
- *Root cause:* the account allows only RC4, the client allows only AES — no common type.
- *Fix:* `Set-ADUser svc-old -KerberosEncryptionType AES128, AES256`, reset its password, `klist purge`, retry.

## 12. Final Solution

Default domain policy: 12 characters, lockout 10/15 minutes. `PSO-Admins` (precedence 10, 16 characters, lockout 5)
applies to `GG-Tier0-Admins`; `PSO-ServiceAccounts` (precedence 20, 24 characters, no lockout) to `GG-ServiceAccounts`.
svc-reports requires pre-authentication and uses AES only; Tier 0 admins are *sensitive and cannot be delegated*.
NTLM is audited domain-wide, SRV01 denies incoming NTLM for domain accounts, and the reporting service tickets are
AES256. Scripts: [Set-LabFineGrainedPasswordPolicy.ps1](scripts/Set-LabFineGrainedPasswordPolicy.ps1) ·
[Get-LabAccountSecurityReport.ps1](scripts/Get-LabAccountSecurityReport.ps1) ·
[Get-LabNtlmUsageReport.ps1](scripts/Get-LabNtlmUsageReport.ps1).

## 13. Lessons Learned

- One password policy per domain is a myth since 2008: use PSOs, applied to global groups.
- Service accounts should be gMSAs; where a user account must remain, give it a long password, no lockout, AES only and monitoring.
- NTLM restriction is a project, not a switch: audit, fix dependencies (IP access, CNAMEs without SPNs, local accounts), then deny per server.
- Changing `msDS-SupportedEncryptionTypes` is not enough; AES keys exist only after a password change.
- Access by IP address silently means NTLM — a common reason NTLM never goes away.

> **ملاحظة:** لا تمنع NTLM قبل مرحلة التدقيق (Audit)؛ الوصول عبر عنوان IP بدل الاسم يعني NTLM دائمًا.

## 14. Cleanup and Reset

Lab 05-02-03 reuses DC01, SRV01, SRV02 and CL01; remove the NTLM deny GPO before it (it would add a sixth fault).

**Option A — revert checkpoints** (Hyper-V host): restore `pre-05-02-02` on all four VMs together.

**Option B — remove what the lab created (DC01).**

```powershell
'SEC-NTLM-Audit-DC', 'SEC-NTLM-Audit-Servers', 'SEC-NTLM-Deny-SRV01' | ForEach-Object { Remove-GPO -Name $_ }
foreach ($pso in 'PSO-Admins', 'PSO-ServiceAccounts') {
    Set-ADFineGrainedPasswordPolicy -Identity $pso -ProtectedFromAccidentalDeletion $false
    Remove-ADFineGrainedPasswordPolicy -Identity $pso -Confirm:$false
}
Remove-ADUser -Identity svc-reports -Confirm:$false
Remove-ADGroup -Identity GG-ServiceAccounts -Confirm:$false
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name reports -RRType A -Force
Set-ADUser -Identity adm0-alice -LogonWorkstations $null
```

Keep the stronger default domain policy or set it back to your baseline values with
`Set-ADDefaultDomainPasswordPolicy`. Run `gpupdate /force` on all members and `klist purge` on CL01.

**Option C — tear down.** Delete the VMs or the GNS3 project.
