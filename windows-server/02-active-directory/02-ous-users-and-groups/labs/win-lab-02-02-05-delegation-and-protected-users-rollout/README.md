# Lab 02-02-05 — AD Delegation Model and Protected Users Rollout: Least-Privilege Tasks with dsacls, Delegation Review, Readiness Checks and Four Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-02-05-delegation-and-protected-users-rollout` |
| Track / Module | Windows Server — [02-02 OUs, Users and Groups](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — build, review, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 evaluation x2, Windows 11 Enterprise evaluation — section 3 |
| Exam mapping | AZ-802 6.2.c, 6.2.h (confirm on learn.microsoft.com); legacy 70-742 |
| Scope | Modern — Windows Server 2025 AD DS |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Implement delegated tasks with exactly the rights needed (no *Full Control*), using `dsacls` and the Delegation of Control wizard for comparison.
- Report and review explicit delegations on OUs; remove over-delegation.
- Delegate group membership management to group owners (*Managed By* + *Manager can update membership list*).
- Roll out **Protected Users** for Tier 0 accounts after readiness checks; monitor with the Protected Users event logs.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | `hd.sam` (GG-Helpdesk) can reset password and unlock `staff.kim`, but cannot delete or move the account | Test from CL01 |
| S2 | `ops.lee` (GG-ServerOps) can join a new server to `OU=Servers` but cannot create users there | Test |
| S3 | Delegation report shows no ACE with `GenericAll` for non-admin groups on `OU=Staff` / `OU=Servers` | `-Part Report` |
| S4 | All `GG-Tier0-Admins` user members are in Protected Users; no service or computer account is | `Get-ADGroupMember 'Protected Users'` + readiness output |
| S5 | `adm.alex` gets a Kerberos TGT with AES and a 4-hour lifetime | `klist tgt` on CL01 |

## 2. Scenario

An audit found that the helpdesk group has *Full Control* on the staff OU and that Domain Admins log on everywhere
with NTLM. You introduce a delegation model and put the Tier 0 admins in Protected Users without breaking anything.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS (DFL 2016+) | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV01 | Member server, share `\\SRV01\Tools` | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| CL01 | Workstation with RSAT | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2; domain functional level 2016 or later.
- Windows 11 Enterprise evaluation (free) with RSAT.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox.
- Seed objects: OUs `Staff`, `Servers`; groups `GG-Helpdesk` (hd.sam), `GG-ServerOps` (ops.lee), `GG-Tier0-Admins` (adm.alex, adm.jo, `svc.sqlbackup`), user `staff.kim`; and the audit finding: `dsacls "OU=Staff,DC=corp,DC=example,DC=com" /I:T /G "CORP\GG-Helpdesk:GA"`.

## 4. Topology

```mermaid
flowchart LR
    CL["CL01 10.0.100.50<br/>hd.sam · ops.lee · adm.alex"] --- SW["LAB-SW 10.0.100.0/24"]
    SW --- DC["DC01 10.0.100.10<br/>OU=Staff · OU=Servers · Protected Users"]
    SW --- S1["SRV01 10.0.100.20<br/>\\\\SRV01\\Tools"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabDelegation.ps1](scripts/Set-LabDelegation.ps1) | DC01 | `-Part Delegate`, `-Part Report`, `-Part Readiness`; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Review the current state

```powershell
.\Set-LabDelegation.ps1 -Part Report | Format-Table OU, IdentityReference, ActiveDirectoryRights, Object, Property -AutoSize
```

`GenericAll` for GG-Helpdesk is the audit finding. Write down what the helpdesk actually needs (reset, unlock).

### Task 2 — Least-privilege delegation

```powershell
dsacls "OU=Staff,DC=corp,DC=example,DC=com" /R CORP\GG-Helpdesk      # remove the over-delegation first
.\Set-LabDelegation.ps1 -Part Delegate -WhatIf
.\Set-LabDelegation.ps1 -Part Delegate
.\Set-LabDelegation.ps1 -Part Report
```

Group owners: `Set-ADGroup GG-Project-X -ManagedBy (Get-ADUser staff.kim)` and tick *Manager can update membership
list* in ADUC (it adds a write-member ACE for the manager on that group). Compare one task with the *Delegation of
Control* wizard on a test OU: the wizard adds ACEs but cannot remove them later.

Test S1 and S2 from CL01 (`Set-ADAccountPassword -Reset`, `Unlock-ADAccount`, `Remove-ADUser` must fail;
`Add-Computer -DomainName corp.example.com -OUPath 'OU=Servers,...' -Credential (Get-Credential CORP\ops.lee)` on a new VM).

### Task 3 — Protected Users readiness

```powershell
.\Set-LabDelegation.ps1 -Part Readiness | Format-Table
# enable the diagnostic logs before adding members
wevtutil sl Microsoft-Windows-Authentication/ProtectedUserFailures-DomainController /e:true
wevtutil sl Microsoft-Windows-Authentication/ProtectedUserSuccesses-DomainController /e:true
```

Candidates: interactive human Tier 0 accounts with AES keys. Not candidates: service accounts (`svc.sqlbackup` has an
SPN), computer accounts, accounts that must use NTLM or delegation, or the only break-glass account.

Effects for members: no NTLM, no DES/RC4 pre-authentication, no Kerberos delegation, no cached logon credentials,
TGT lifetime 4 hours (no renewal beyond it).

### Task 4 — Rollout

```powershell
Add-ADGroupMember 'Protected Users' -Members adm.alex          # pilot one account
# adm.alex logs off and on at CL01, then:
klist tgt
Get-WinEvent -LogName Microsoft-Windows-Authentication/ProtectedUserSuccesses-DomainController -MaxEvents 5
Add-ADGroupMember 'Protected Users' -Members adm.jo            # after a pilot day
```

### Task 5 — Tickets (partner injects; answer key in section 11)

1. *"adm.alex cannot open `\\10.0.100.20\Tools` any more; `\\SRV01\Tools` works."*
2. *"The nightly SQL backup job fails since someone 'protected' all Tier 0 accounts."*
3. *"Helpdesk can reset staff passwords but cannot reset adm.jo's password."*
4. *"hd.sam deleted a user by mistake — how was that possible after the new model?"*

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1/S2 | Tests from CL01 | Allowed tasks work; delete/create users fail |
| S3 | `-Part Report` | No `GenericAll` for GG-Helpdesk / GG-ServerOps |
| S4 | `Get-ADGroupMember 'Protected Users'` | adm.alex, adm.jo only |
| S5 | `klist tgt` as adm.alex | `KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96`, end time 4 h after start |

## 10. Expected Output

```text
PS> klist tgt
Cached TGT:
ServiceName        : krbtgt
TargetName (SPN)   : krbtgt
ClientName         : adm.alex
DomainName         : CORP.EXAMPLE.COM
KerbTicket Encryption Type : AES-256-CTS-HMAC-SHA1-96
StartTime          : 12/29/2026 9:02:11 (local)
EndTime            : 12/29/2026 13:02:11 (local)
RenewUntil         : 12/29/2026 13:02:11 (local)

PS> .\Set-LabDelegation.ps1 -Part Readiness | Format-Table
Name          Class HasSpn PwdLastSet          AesLikely Candidate
----          ----- ------ ----------          --------- ---------
adm.alex      user   False 12/01/2026 08:10:00      True      True
adm.jo        user   False 12/02/2026 10:22:00      True      True
svc.sqlbackup user    True 11/15/2026 14:00:00      True     False
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Inject | Root cause | Fix |
|---|---|---|---|
| 1 | None — consequence of Protected Users | Access by IP address cannot use Kerberos (no SPN for an IP) → falls back to NTLM, which Protected Users blocks; ProtectedUserFailures event on the DC | Use names (FQDN); do not remove the user from the group |
| 2 | `Add-ADGroupMember 'Protected Users' -Members svc.sqlbackup` | Service account cannot use delegation/NTLM/cached credentials and its 4-hour TGT cannot be renewed for long jobs | Remove it; use a gMSA with constrained delegation if needed; keep Protected Users for humans |
| 3 | None — by design | `adm.jo` is in a protected group: SDProp applies the AdminSDHolder ACL every 60 minutes, removing OU-inherited helpdesk ACEs | Correct behaviour; Tier 0 passwords are reset by Tier 0 admins only |
| 4 | Re-add `GenericAll` or `Delete` (`SD`/`DC`) for GG-Helpdesk on `OU=Staff` | Leftover / re-introduced over-delegation | Remove the ACE (`dsacls /R` then re-apply the minimal set); schedule `-Part Report`; restore the user from the Recycle Bin |

</details>

## 12. Final Solution

GG-Helpdesk can reset/unlock users in `OU=Staff`; GG-ServerOps can create and join computers in `OU=Servers`; group
owners manage their group's members; the delegation report shows only these ACEs. Human Tier 0 accounts are members of
Protected Users with diagnostic logs enabled; service accounts are excluded.

## 13. Lessons Learned

- Delegate tasks, not *Full Control* — and keep a report so delegation can be reviewed.
- AdminSDHolder deliberately ignores OU delegation for privileged accounts.
- Protected Users is for people, not services or computers; NTLM-only paths (IP addresses, old apps) break.
- Pilot one account and watch the ProtectedUser logs before adding the rest.

## 14. Cleanup and Reset

```powershell
Remove-ADGroupMember 'Protected Users' -Members adm.alex, adm.jo, svc.sqlbackup -Confirm:$false -ErrorAction SilentlyContinue
dsacls "OU=Staff,DC=corp,DC=example,DC=com" /R CORP\GG-Helpdesk
dsacls "OU=Servers,DC=corp,DC=example,DC=com" /R CORP\GG-ServerOps
wevtutil sl Microsoft-Windows-Authentication/ProtectedUserFailures-DomainController /e:false
wevtutil sl Microsoft-Windows-Authentication/ProtectedUserSuccesses-DomainController /e:false
```

Or revert all VMs to their pre-lab checkpoints.
