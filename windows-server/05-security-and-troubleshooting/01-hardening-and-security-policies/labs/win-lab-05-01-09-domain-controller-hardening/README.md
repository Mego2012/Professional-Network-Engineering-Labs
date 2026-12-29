# Lab 05-01-09 — Domain Controller Hardening: Password Policy and PSOs, DC Logon Restrictions, LDAP Signing, Built-in Groups and Risky Account Options

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-09-domain-controller-hardening` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 evaluation x2, Windows 11 Enterprise evaluation — section 3 |
| Exam mapping | AZ-802 6.2.a, 6.2.d, 6.2.e, 6.2.f, 6.2.g (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 AD DS |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Measure the current DC hardening state with a read-only report.
- Configure the domain password and lockout policy and **fine-grained password policies** (PSOs).
- Restrict who can log on to DCs and from where; enable LDAP signing/channel binding audit, then require.
- Empty the operator groups, keep Enterprise/Schema Admins empty, and remove risky account options.

## 2. Scenario

A new domain (`corp.example.com`) was built quickly for a pilot and is about to become production. Before go-live
you harden the two DCs, document each change and keep the report as evidence.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, PDC emulator | Windows Server 2025 evaluation (Server Core) | 2 / 3 GB | 1 |
| DC02 | DC | Windows Server 2025 evaluation (Server Core) | 2 / 3 GB | 1 |
| PAW01 | Tier 0 admin workstation, RSAT | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (free) with RSAT.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox.
- Seed accounts (create them first): `svc.legacy` with *Do not require Kerberos preauthentication*, `adm.alex` in Domain Admins, `it.robin` in Server Operators, `hd.sam` in Account Operators.

## 4. Topology

```mermaid
flowchart LR
    PAW["PAW01 10.0.100.51<br/>Tier 0 admin"] --- SW["LAB-SW 10.0.100.0/24"]
    SW --- DC1["DC01 10.0.100.10"]
    SW --- DC2["DC02 10.0.100.11"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |
| PAW01 | Ethernet | 10.0.100.51/24 | 10.0.100.10, 10.0.100.11 |

## 6. VLAN Table

Not applicable — one untagged segment; in production, PAWs and DCs live in their own management VLANs.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Get-LabDcHardeningReport.ps1](scripts/Get-LabDcHardeningReport.ps1) | PAW01 | Read-only report: accounts, groups, password policy/PSOs, LDAP, logon rights, Spooler |

## 8. Implementation Steps

### Task 1 — Baseline report

```powershell
.\Get-LabDcHardeningReport.ps1 | Where-Object { -not $_.Ok } | Format-Table Area, Item, Value, Expected
```

Keep the file `C:\Lab\dc-hardening-<date>.txt` as "before".

### Task 2 — Password policies (6.2.a)

```powershell
Set-ADDefaultDomainPasswordPolicy -Identity corp.example.com -MinPasswordLength 14 -PasswordHistoryCount 24 `
  -LockoutThreshold 10 -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00 -ComplexityEnabled $true
New-ADFineGrainedPasswordPolicy -Name PSO-Admins -Precedence 10 -MinPasswordLength 20 -PasswordHistoryCount 24 `
  -LockoutThreshold 5 -LockoutDuration 00:30:00 -LockoutObservationWindow 00:30:00 -ComplexityEnabled $true -MaxPasswordAge 180.00:00:00
New-ADFineGrainedPasswordPolicy -Name PSO-ServiceAccounts -Precedence 20 -MinPasswordLength 30 -PasswordHistoryCount 24 `
  -LockoutThreshold 0 -ComplexityEnabled $true -MaxPasswordAge 365.00:00:00
Add-ADFineGrainedPasswordPolicySubject PSO-Admins -Subjects 'Domain Admins'
Get-ADUserResultantPasswordPolicy adm.alex
```

The domain policy is read only from GPOs linked at the **domain** root; PSOs apply to users and **global** groups;
lowest precedence wins. Prefer gMSAs over long service passwords where the application supports them.

### Task 3 — Restrict access to DCs (6.2.e)

Edit the *Default Domain Controllers Policy* (or a dedicated *SEC - DC Hardening* GPO linked to the DCs OU):

| Setting (Computer > Windows Settings > Security Settings > Local Policies > User Rights Assignment) | Value |
|---|---|
| Allow log on locally | Administrators |
| Allow log on through Remote Desktop Services | Administrators |
| Deny log on locally / through RDS / as a batch job / as a service | Tier 1 and Tier 2 admin groups, `Guests` |
| Access this computer from the network | Administrators, Authenticated Users, ENTERPRISE DOMAIN CONTROLLERS |

Windows Defender Firewall on DCs: inbound RDP (3389) and WinRM (5985/5986) only from `10.0.100.51` (PAW01):

```powershell
Set-NetFirewallRule -DisplayGroup 'Remote Desktop' -RemoteAddress 10.0.100.51
Set-NetFirewallRule -Name WINRM-HTTP-In-TCP -RemoteAddress 10.0.100.51
```

(Apply through the GPO for both DCs in production.)

### Task 4 — Harden the DCs (6.2.d)

```powershell
Invoke-Command DC01, DC02 { Stop-Service Spooler; Set-Service Spooler -StartupType Disabled }
```

LDAP signing and channel binding, audit first:

1. *Domain controller: LDAP server signing requirements* = **None** but enable diagnostic logging:
   `reg add HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics /v "16 LDAP Interface Events" /t REG_DWORD /d 2 /f`.
2. Watch Directory Service events **2889** (client using unsigned/simple bind) for a while; fix the clients.
3. Set *LDAP server signing requirements* = **Require signing** and *LDAP server channel binding token requirements* = **Always**.

### Task 5 — Account options and built-in groups (6.2.f, 6.2.g)

```powershell
Set-ADAccountControl svc.legacy -DoesNotRequirePreAuth $false
Get-ADUser -Filter 'adminCount -eq 1' | Set-ADAccountControl -AccountNotDelegated $true
Remove-ADGroupMember 'Server Operators' -Members it.robin -Confirm:$false
Remove-ADGroupMember 'Account Operators' -Members hd.sam -Confirm:$false
Set-ADUser adm.alex -Replace @{ 'msDS-SupportedEncryptionTypes' = 24 }   # AES128 + AES256
```

Replace the operator-group access with OU delegation (lab 02-02-05). Run the report again and keep it as "after".

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Password | `Get-ADDefaultDomainPasswordPolicy`; `Get-ADUserResultantPasswordPolicy adm.alex` | 14 chars; PSO-Admins for adm.alex |
| Logon | Log on to DC01 as a Tier 1 admin | *The sign-in method you're trying to use isn't allowed* |
| Firewall | RDP to DC01 from another host than PAW01 | Fails |
| LDAP | `Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters` | `LDAPServerIntegrity 2`, `LdapEnforceChannelBinding 2` |
| Groups/accounts | Report | All `Ok = True` except reviewed logon-right rows |

## 10. Expected Output

```text
PS> .\Get-LabDcHardeningReport.ps1 | Where-Object { -not $_.Ok } | Format-Table Area, Item, Value, Expected   # before
Area     Item                                   Value       Expected
----     ----                                   -----       --------
Account  svc.legacy DoesNotRequirePreAuth       True        False
Account  adm.alex privileged but delegable      False       True
Group    Account Operators                      1 members   0 members
Group    Server Operators                       1 members   0 members
Password Default MinPasswordLength              7           14
DC01     LDAPServerIntegrity                    1           2
DC01     Spooler StartType                      Automatic   Disabled
```

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| New domain password policy has no effect | Configured in a GPO linked to an OU, not the domain | Link at domain root (or use PSOs) |
| PSO not applied to a user | PSO linked to a domain-local or universal group | Use a global group or the user |
| Applications fail after *Require signing* | Clients doing simple binds over 389 | Events 2889 list them; use LDAPS or signing |
| Locked out of DCs | Deny rights hit your own admin group | Log on with the built-in Administrator / DSRM, fix GPO; test on one DC first |
| `Set-ADAccountControl -AccountNotDelegated` breaks a service | Service account needs delegation | Do not set it for service accounts; review case by case |

## 12. Final Solution

Domain policy 14 characters with lockout; PSOs for admins and service accounts; DC logon limited to Administrators
from PAW01; Spooler disabled; LDAP signing and channel binding required; operator groups empty; no account without
preauthentication; privileged accounts not delegable and AES-only.

## 13. Lessons Learned

- Measure before and after — the report is the change evidence.
- Restrict DC access in two layers: user rights and network (firewall/PAW).
- LDAP hardening is audit → fix clients → require.
- Built-in operator groups are hidden Tier 0 paths; delegation replaces them.

## 14. Cleanup and Reset

```powershell
Remove-ADFineGrainedPasswordPolicy PSO-Admins -Confirm:$false; Remove-ADFineGrainedPasswordPolicy PSO-ServiceAccounts -Confirm:$false
Invoke-Command DC01, DC02 { Set-Service Spooler -StartupType Automatic; Start-Service Spooler }
```

Undo the GPO changes (or remove *SEC - DC Hardening*), or revert all VMs to their pre-lab checkpoints. Keep the
hardened state if you continue with lab 05-01-10.
