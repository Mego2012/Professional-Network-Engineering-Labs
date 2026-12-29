# Lab 05-01-08 — OSConfig Drift Ownership and Windows LAPS Rollout: GPO vs OSConfig, Encrypted Passwords, Post-Authentication Actions and Four Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-08-osconfig-drift-and-laps-rollout` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — build, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 evaluation x3; SRV02 from [lab 05-01-07](../win-lab-05-01-07-osconfig-baseline-and-credential-guard/README.md) — section 3 |
| Exam mapping | AZ-802 6.1.f, 6.1.g (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025, Windows LAPS |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Find settings that both a GPO and the OSConfig baseline manage, and assign one owner per setting.
- Deploy Windows LAPS to AD DS with **password encryption**, a delegated reader group and **post-authentication actions**.
- Retrieve, rotate and audit LAPS passwords; read the LAPS event log.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | Ownership table for ≥ 3 overlapping settings; no setting changes value between two reports 4 hours apart | Two OSConfig reports + `gpresult` |
| S2 | `Get-LapsADPassword SRV02, SRV03 -AsPlainText` works for a member of `GG-LAPS-Readers`, `Source EncryptedPassword` | Output |
| S3 | A non-member (helpdesk) gets no password | Output |
| S4 | After logon with the LAPS account, the password changes within `PostAuthenticationResetDelay` | `ExpirationTimestamp`, LAPS log |

## 2. Scenario

Domain policy still configures some security options the new OSConfig baseline also enforces, and the audit flagged
"identical local Administrator passwords on all servers". You fix both on SRV02 and SRV03 (a new server still in
`OU=Staging`).

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | AD DS (DFL 2016+), GPMC | Windows Server 2025 evaluation | 1 |
| SRV02 | Member server, `OU=Servers`, OSConfig baseline | Windows Server 2025 evaluation | 1 |
| SRV03 | Member server, `OU=Staging` | Windows Server 2025 evaluation | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x3; domain functional level 2016 or later (needed for LAPS password encryption).
- SRV02 with the OSConfig member server baseline from lab 05-01-07 (or apply it in task 1).
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox. Users `adm.alex` (in `GG-LAPS-Readers` after task 2) and `hd.sam` (helpdesk, not a reader).

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10<br/>GPO SEC - Windows LAPS"] --- SW["LAB-SW 10.0.100.0/24"]
    SW --- S2["SRV02 10.0.100.21<br/>OU=Servers · OSConfig"]
    SW --- S3["SRV03 10.0.100.22<br/>OU=Staging"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.10 |
| SRV03 | Ethernet | 10.0.100.22/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabLapsPolicy.ps1](scripts/Set-LabLapsPolicy.ps1) | DC01 | Schema, permissions, reader group, GPO with encryption and post-authentication actions; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Who owns which setting?

```powershell
# SRV02
gpresult /scope computer /x C:\Lab\rsop.xml
Get-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WS2025/MemberServer | Select-Object Name, @{n='Value';e={$_.Value}}, @{n='Status';e={$_.Compliance.Status}} | Export-Csv C:\Lab\osc-1.csv -NoTypeInformation
```

Compare the Security Options and Audit Policy sections of the RSoP with the OSConfig list (for example minimum
password length, *Network security: LAN Manager authentication level*, *Interactive logon: Machine inactivity limit*).
Build a table *Setting | GPO value | OSConfig value | Owner | Action*. Rules of thumb: domain-wide account policy
stays in the domain GPO; server-local hardening moves to OSConfig; a conflicting GPO setting is removed or set to
*Not configured* for the server OU, or the OSConfig value is recorded as a deviation.

### Task 2 — Windows LAPS

```powershell
# DC01
.\Set-LabLapsPolicy.ps1 -WhatIf
.\Set-LabLapsPolicy.ps1 -TargetOu 'OU=Servers,DC=corp,DC=example,DC=com'
Add-ADGroupMember GG-LAPS-Readers -Members adm.alex
# SRV02
gpupdate /force; Invoke-LapsPolicyProcessing
Get-WinEvent -LogName 'Microsoft-Windows-LAPS/Operational' -MaxEvents 10 | Select-Object TimeCreated, Id, Message
```

### Task 3 — Use it

```powershell
# as adm.alex (new logon so the group membership is in the token)
Get-LapsADPassword -Identity SRV02 -AsPlainText
Reset-LapsPassword                                  # on SRV02: rotate now
Find-LapsADExtendedRights -Identity 'OU=Servers,DC=corp,DC=example,DC=com'
```

Log on to SRV02 locally with `.\Administrator` and the LAPS password, then check `ExpirationTimestamp` again: the post-
authentication action schedules a reset after the grace period (8 hours here; shorten it to 1 for the lab).

### Task 4 — Tickets (partner injects; answer key in section 11)

1. *"Since last week, the 'Machine inactivity limit' on SRV02 keeps changing between 900 and 600 seconds."*
2. *"Helpdesk member hd.sam was given read rights on the OU by a colleague but still sees no password — is that right?"*
3. *"SRV03 never shows a LAPS password."*
4. *"An admin used SRV02's LAPS password on Monday; on Friday it was still valid."*

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | Two OSConfig reports, 4 h apart, + RSoP | No value flips; table complete |
| S2 | `Get-LapsADPassword SRV02 -AsPlainText` as `adm.alex` | Password, `Source : EncryptedPassword`, `DecryptionStatus : Success` |
| S3 | Same as `hd.sam` | No password / unauthorized decryption |
| S4 | `Get-LapsADPassword SRV02` before/after logon + grace period | New `PasswordUpdateTime` |

## 10. Expected Output

```text
PS> Get-LapsADPassword -Identity SRV02 -AsPlainText
ComputerName        : SRV02
DistinguishedName   : CN=SRV02,OU=Servers,DC=corp,DC=example,DC=com
Account             : Administrator
Password            : (20 random characters)
PasswordUpdateTime  : 29/12/2026 09:12:44
ExpirationTimestamp : 28/01/2027 09:12:44
Source              : EncryptedPassword
DecryptionStatus    : Success
AuthorizedDecryptor : CORP\GG-LAPS-Readers
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Inject | Root cause | Fix |
|---|---|---|---|
| 1 | Set *Interactive logon: Machine inactivity limit* = 600 in a GPO linked to `OU=Servers` while OSConfig enforces 900 | Two owners: GPO refresh writes 600, OSConfig drift control writes 900 | Remove the GPO setting (OSConfig owns it) or record a deviation in OSConfig; document in the ownership table |
| 2 | `Set-LapsADReadPasswordPermission -AllowedPrincipals CORP\hd.sam` | With encryption, reading the attribute is not enough: only the **encryption principal** (`GG-LAPS-Readers`) can decrypt (`DecryptionStatus Unauthorized`) | Correct behaviour — remove the stray read permission (`dsacls`/ADUC) unless helpdesk is meant to be a reader; then add them to the group |
| 3 | SRV03 stays in `OU=Staging`, which has neither the GPO link nor self-permission | No policy, no `Set-LapsADComputerSelfPermission` → LAPS event about missing policy/permission | Move SRV03 to `OU=Servers` (or extend `-TargetOu`), `gpupdate`, `Invoke-LapsPolicyProcessing` |
| 4 | Set `PostAuthenticationActions = 0` in the GPO | No reset after use | Restore value 3 (reset + log off) or 1 (reset only); choose `PostAuthenticationResetDelay` |

</details>

## 12. Final Solution

Ownership table agreed; conflicting GPO settings removed for the server OU. Windows LAPS manages the local
Administrator on SRV02 and SRV03, passwords are encrypted for `GG-LAPS-Readers`, rotate every 30 days and after use.
S1–S4 met.

## 13. Lessons Learned

- Two configuration engines on one setting cause drift loops; ownership must be explicit.
- LAPS encryption separates *reading the attribute* from *decrypting the password*.
- LAPS works per OU: policy link **and** self-permission are both needed.
- Post-authentication actions turn a shared secret into a short-lived one.

## 14. Cleanup and Reset

```powershell
# DC01
Remove-GPO -Name 'SEC - Windows LAPS'; Remove-ADGroup GG-LAPS-Readers -Confirm:$false
# SRV02, SRV03
Reset-LapsPassword -ErrorAction SilentlyContinue; gpupdate /force
```

The LAPS schema extension cannot be removed (schema changes are permanent) — that is harmless. Revert member servers
to their checkpoints for a full reset.
