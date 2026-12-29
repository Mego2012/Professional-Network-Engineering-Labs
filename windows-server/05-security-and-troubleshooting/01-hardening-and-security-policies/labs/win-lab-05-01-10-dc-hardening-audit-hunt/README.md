# Lab 05-01-10 — DC Hardening Audit Hunt: AS-REP Roastable Admin, Reversible-Encryption PSO, Backup Operators, Open RDP, LDAP Signing Regression and Unmanaged DSRM Password

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-10-dc-hardening-audit-hunt` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Hardened end state of [lab 05-01-09](../win-lab-05-01-09-domain-controller-hardening/README.md) — section 3 |
| Exam mapping | AZ-802 6.1.g, 6.2.d, 6.2.e, 6.2.f (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 AD DS |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

> **Ethics and scope.** This is a defensive audit. You identify configurations that *would* enable attacks such as
> AS-REP roasting; you do not run attack tools. Only work in your own lab domain.

## 1. Objective

- Audit domain controllers and privileged accounts against a known-good state, using a report and native tools.
- Explain the attack path each regression opens and the order in which to close them.
- Back up the DSRM password with Windows LAPS and prove it is retrievable.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | No enabled user with `DoesNotRequirePreAuth`; no PSO with `ReversibleEncryptionEnabled` | `Get-ADUser -Filter 'DoesNotRequirePreAuth -eq $true'`, `Get-ADFineGrainedPasswordPolicy -Filter *` |
| S2 | `Get-ADUserResultantPasswordPolicy adm.alex` returns *PSO-Admins* | Output |
| S3 | Account/Server/Print/Backup Operators empty | Report |
| S4 | RDP to DC01 from a host other than PAW01 fails; no inbound allow rule with `RemoteAddress Any` for 3389 | Test + `Get-NetFirewallAddressFilter` |
| S5 | `LDAPServerIntegrity 2` on both DCs | Report |
| S6 | `Get-LapsADPassword DC01 -AsPlainText` returns `Account : Administrator` (DSRM) with `Source EncryptedDSRMPassword` | Output |

## 2. Scenario

An internal audit is due on Monday. Over the last month several "temporary" changes were made on the DCs: a backup
vendor needed access, a legacy application team needed an old password setting, and someone troubleshooting an LDAP
client changed a security option. Find everything before the auditors do.

## 3. Required Devices

Same as lab 05-01-09: DC01 (10.0.100.10), DC02 (10.0.100.11), PAW01 (10.0.100.51).

**Requirements (lab.yaml `requirements`):**

- Hardened end state of lab 05-01-09; domain functional level 2016 or later (LAPS encryption, needed for DSRM backup).
- Windows Server 2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (free) with RSAT.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox. A second Windows host on the segment (or DC02) to test RDP from a non-PAW address.

## 4. Topology

```mermaid
flowchart LR
    PAW["PAW01 10.0.100.51"] --- SW["LAB-SW 10.0.100.0/24"]
    SW --- DC1["DC01 10.0.100.10<br/>GPO SEC - LAPS DCs (DSRM)"]
    SW --- DC2["DC02 10.0.100.11"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |
| PAW01 | Ethernet | 10.0.100.51/24 | 10.0.100.10, 10.0.100.11 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabDcHardeningFault.ps1](scripts/Invoke-LabDcHardeningFault.ps1) | DC01 | `-Baseline` (DSRM backup by LAPS) and `-Fault F1..F6` — **answer key**; `-WhatIf` |
| [../win-lab-05-01-09-domain-controller-hardening/scripts/Get-LabDcHardeningReport.ps1](../win-lab-05-01-09-domain-controller-hardening/scripts/Get-LabDcHardeningReport.ps1) | PAW01 | Read-only report reused from lab 05-01-09 |

## 8. Implementation Steps

### Task 1 — Known-good state

```powershell
# DC01
.\Invoke-LabDcHardeningFault.ps1 -Baseline
Invoke-Command DC01, DC02 { gpupdate /force; Invoke-LapsPolicyProcessing }
# PAW01
Get-LapsADPassword DC01 -AsPlainText
..\..\win-lab-05-01-09-domain-controller-hardening\scripts\Get-LabDcHardeningReport.ps1 | Export-Csv C:\Lab\good.csv -NoTypeInformation
```

Checkpoint all VMs.

### Task 2 — Injection (partner)

`.\Invoke-LabDcHardeningFault.ps1 -Fault F1,F2,F3,F4,F5,F6` on DC01 (prompts for two lab passwords), then
`gpupdate /force` on both DCs.

### Task 3 — Hunt

Run the report again and compare with `good.csv` (`Compare-Object` on `Item`, `Value`). Not every regression is in
the report — use targeted checks too:

| Area | Commands |
|---|---|
| Accounts | `Get-ADUser -Filter 'DoesNotRequirePreAuth -eq $true' -Properties MemberOf`; `Get-ADFineGrainedPasswordPolicy -Filter * \| Select Name, Precedence, ReversibleEncryptionEnabled, MinPasswordLength, AppliesTo`; `Get-ADUserResultantPasswordPolicy adm.alex` |
| Groups | `Get-ADGroupMember 'Backup Operators'`; `Get-ADGroup 'Domain Admins' -Properties member` |
| Network access | `Get-NetFirewallRule -Direction Inbound -Enabled True -Action Allow \| Where { ($_ \| Get-NetFirewallPortFilter).LocalPort -eq 3389 } \| Get-NetFirewallAddressFilter` |
| LDAP | Report row `LDAPServerIntegrity` per DC; Directory Service events 2886/2887 on DC02 |
| DSRM | `Get-LapsADPassword DC01`; `gpresult /scope computer /r` on DC01; `Get-GPRegistryValue -Name 'SEC - LAPS DCs' -Key 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\LAPS'`; LAPS/Operational log |

### Task 4 — Fix and prove S1–S6

Prioritise by blast radius: anything that exposes a Domain Admin credential (F1, F2) first, then Tier 0 access paths
(F3, F4), then protocol (F5) and recovery (F6). After F2, the affected admins' passwords must be **changed** — a
password stored with reversible encryption stays stored that way until it is set again.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-ADUser -Filter 'DoesNotRequirePreAuth -eq $true'`; PSO list | Empty; no reversible PSO |
| S2 | `Get-ADUserResultantPasswordPolicy adm.alex` | PSO-Admins |
| S3 | Report Group rows | All 0 members |
| S4 | `Test-NetConnection DC01 -Port 3389` from DC02 | `TcpTestSucceeded : False` |
| S5 | Report | `LDAPServerIntegrity 2` on DC01 and DC02 |
| S6 | `Get-LapsADPassword DC01 -AsPlainText` | `Source : EncryptedDSRMPassword` |

## 10. Expected Output

```text
PS> Get-ADFineGrainedPasswordPolicy -Filter * | Select Name, Precedence, ReversibleEncryptionEnabled, MinPasswordLength
Name                 Precedence ReversibleEncryptionEnabled MinPasswordLength
----                 ---------- --------------------------- -----------------
PSO-LegacyApp                 5                        True                 8
PSO-Admins                   10                       False                20
PSO-ServiceAccounts          20                       False                30

PS> Get-LapsADPassword DC01 -AsPlainText          # after F6 is fixed and the policy processed
ComputerName        : DC01
Account             : Administrator
Password            : (24 random characters)
Source              : EncryptedDSRMPassword
DecryptionStatus    : Success
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Attack path opened | Fix | Prevention |
|---|---|---|---|
| F1 | Any domain user can request an AS-REP for `adm.backup` and crack it offline (AS-REP roasting) — a Domain Admin | `Set-ADAccountControl adm.backup -DoesNotRequirePreAuth $false`; reset its password; question why it is a Domain Admin at all | Scheduled report; Protected Users for admins |
| F2 | PSO with precedence 5 beats PSO-Admins: 8-character, non-complex, stored with reversible encryption for all Domain Admins | Remove the PSO; force password changes for affected admins | PSO change review; precedence plan documented |
| F3 | Backup Operators can log on to DCs and back up `ntds.dit`/registry hives → offline hash extraction | Remove `svc.backup`; give the backup product a dedicated, documented mechanism | Keep operator groups empty; alert on membership change (event 4728/4732) |
| F4 | RDP to a DC from any host, bypassing the PAW requirement | Remove `RDP-Vendor`; keep only rules scoped to PAW01 | Manage DC firewall only by GPO with *local rule merge* disabled |
| F5 | Unsigned LDAP binds allowed on DC02 → LDAP relay / credential interception | Set *Require signing* (2) — if the GPO defines it, the next security policy refresh may restore it; fix it at the source | DC settings only by GPO; compare DCs to each other |
| F6 | DSRM password not backed up/rotated → shared, stale offline admin credential | `ADBackupDSRMPassword = 1`; `Invoke-LapsPolicyProcessing`; verify retrieval | Treat DSRM as a managed Tier 0 secret |

</details>

## 12. Final Solution

All six regressions reverted, affected passwords changed, DC firewall scoped to PAW01, LDAP signing required on both
DCs, DSRM passwords backed up and encrypted by Windows LAPS. The before/after reports and the fault table form the
audit evidence (S1–S6).

## 13. Lessons Learned

- "Temporary" exceptions on Tier 0 rarely get removed without a scheduled report.
- PSO precedence is a silent override; review all PSOs, not only the one you expect.
- Operator groups and local firewall rules are easy-to-miss paths around DC restrictions.
- DSRM is a real administrator account — manage it like one.

## 14. Cleanup and Reset

```powershell
Remove-ADFineGrainedPasswordPolicy PSO-LegacyApp -Confirm:$false -ErrorAction SilentlyContinue
Remove-ADUser adm.backup -Confirm:$false; Remove-ADUser svc.backup -Confirm:$false
Remove-NetFirewallRule -Name RDP-Vendor -ErrorAction SilentlyContinue
Remove-GPO 'SEC - LAPS DCs'
```

Or revert DC01, DC02 and PAW01 to the checkpoint taken in task 1 (or to their pre-lab checkpoints).
