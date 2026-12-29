# Lab 02-01-04 — RODC Basics: Direct Installation, Password Replication Policy Lists, Prepopulation and Compromise Response

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802 1.1.c and 1.1.d. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-01-04-rodc-install-and-prp-basics` |
| Track / Module | Windows Server — [02-01 AD DS Deployment](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Windows 11 Enterprise evaluation (90 days), DC01 from Lab 02-01; not CML-Free compatible |
| Exam mapping | AZ-802 1.1.c deploy RODCs · 1.1.d manage account security on an RODC |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- List the prerequisites of an RODC and install one **directly** (single step, as Domain Admin).
- Read the **default Allowed and Denied** Password Replication Policy (PRP) lists and explain *deny wins*.
- Add an **RODC-specific** allowed group and compare it with the domain-wide *Allowed RODC Password Replication Group*.
- **Prepopulate** a user and a computer; read the **Revealed** and **Authenticated-to** lists.
- Rehearse the **stolen-RODC response**: reset exactly the revealed accounts and remove the RODC.

## 2. Scenario

Before branch offices get RODCs (Lab 02-01-02), the identity team wants every engineer to see an RODC up close
in a single site: how it is installed, which secrets it may hold, how to tell which ones it *does* hold, and what to
do on the day one is stolen. RODC01 is installed in the HQ lab next to DC01 purely for training.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Writable DC/DNS/GC, all FSMO roles | Windows Server 2025 (from Lab 02-01) | 2 / 4 GB | 1 |
| RODC01 | Read-only DC, read-only DNS, GC | Windows Server 2025 Server Core evaluation | 2 / 2 GB | 1 |
| CL01 | Test client (domain joined) | Windows 11 Enterprise evaluation (or a member server) | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch 10.0.100.0/24 | Hyper-V internal switch with NAT / VMnet / NAT Network | — | 1 |

Free/evaluation media are sufficient. Three Windows VMs — **not CML-Free compatible** (no Windows images in CML).

**Prerequisites of an RODC** (all met by the Lab 02-01 forest): forest functional level Windows Server 2003 or higher;
at least one **writable** DC running Windows Server 2008 or later in the domain, reachable from the RODC; `adprep /rodcprep`
only for forests that were upgraded from Windows 2000/2003 and still lack the RODC permissions on DNS partitions.

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01 10.0.100.10<br/>RWDC, all FSMO"] --- SW["LAB-SW 10.0.100.0/24"]
    RODC["RODC01 10.0.100.12<br/>RODC, RO-DNS, GC"] --- SW
    CL["CL01 10.0.100.50<br/>DNS 10.0.100.12, 10.0.100.10"] --- SW
    DC01 -. "inbound-only replication + secrets allowed by PRP" .-> RODC
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| RODC01 | Ethernet | 10.0.100.12/24 | 10.0.100.1 | promotion: 10.0.100.10; after: 127.0.0.1, 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.12, 10.0.100.10 |

## 6. VLAN Table

Not applicable — one flat lab segment (`LAB-SW`, 10.0.100.0/24) without 802.1Q tagging.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Install-LabRodcDirect.ps1](scripts/Install-LabRodcDirect.ps1) | RODC01 | IP/DNS, writable-DC check, `Install-ADDSDomainController -ReadOnlyReplica` with explicit allow and deny lists |
| [scripts/Get-LabRodcSecretReport.ps1](scripts/Get-LabRodcSecretReport.ps1) | DC01 | PRP report, prepopulation, compromise response (random reset of revealed users) |

Both support `-WhatIf`; passwords come only from `Get-Credential` / `Read-Host -AsSecureString`.

## 8. Implementation Steps

**Task 1 — Groups and test accounts (DC01)**

```powershell
New-ADOrganizationalUnit -Name RodcLab -Path 'DC=corp,DC=example,DC=com'
New-ADGroup -Name GG-RODC01-Allowed -GroupScope Global -Path 'OU=RodcLab,DC=corp,DC=example,DC=com'
$pw = Read-Host 'Initial password for test users' -AsSecureString
'rodcuser1','rodcuser2','rodcadmin' | ForEach-Object {
    New-ADUser -Name $_ -Path 'OU=RodcLab,DC=corp,DC=example,DC=com' -AccountPassword $pw -Enabled $true }
Add-ADGroupMember GG-RODC01-Allowed -Members rodcuser1, rodcuser2, rodcadmin
Add-ADGroupMember 'Domain Admins' -Members rodcadmin      # deliberately privileged AND allowed
```

**Task 2 — Install the RODC directly (RODC01)**

```powershell
.\Install-LabRodcDirect.ps1 -Credential (Get-Credential CORP\Administrator) -WhatIf
.\Install-LabRodcDirect.ps1 -Credential (Get-Credential CORP\Administrator)
```

A direct installation creates the computer account and promotes in one step, so it needs Domain Admin rights on
the RODC console. When branch staff must do the work without those rights, use the staged method of Lab 02-01-02.

**Task 3 — After the reboot (RODC01)**

```powershell
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 127.0.0.1, 10.0.100.10
Get-ADDomainController -Identity RODC01 | Select-Object Name, IsReadOnly, IsGlobalCatalog, Site
repadmin /showrepl RODC01        # inbound only; no outbound partners
```

**Task 4 — Read the PRP (DC01)**

```powershell
.\Get-LabRodcSecretReport.ps1 | Sort-Object Category | Format-Table -AutoSize
```

Note the built-in deny entries (Administrators, Server/Backup/Account Operators, *Denied RODC Password Replication
Group* which contains Domain Admins, Enterprise Admins, Schema Admins, Cert Publishers, Group Policy Creator Owners,
krbtgt and DC accounts) and that `rodcadmin` is both allowed (by GG-RODC01-Allowed) and denied (through Domain Admins).

**Task 5 — Cache secrets two ways**

```powershell
# a) prepopulation from DC01
.\Get-LabRodcSecretReport.ps1 -Prepopulate 'rodcuser1', 'CL01$', 'rodcadmin' -WhatIf
.\Get-LabRodcSecretReport.ps1 -Prepopulate 'rodcuser1', 'CL01$', 'rodcadmin'
```

`rodcadmin` fails — deny wins. b) On CL01 (DNS pointing to RODC01 first) sign in as `rodcuser2`: the RODC forwards
the authentication to DC01, then requests the secret because rodcuser2 is allowed. Run the report again:
rodcuser2 now appears in **Revealed** and **Authenticated**, rodcadmin only in **Authenticated** if it signed in.

**Task 6 — Stolen RODC drill**

```powershell
.\Get-LabRodcSecretReport.ps1 -CompromiseResponse -WhatIf      # read the list first
.\Get-LabRodcSecretReport.ps1 -CompromiseResponse
```

Then shut RODC01 down (it is "gone") and on DC01 open *Active Directory Users and Computers → Domain Controllers*,
delete RODC01 and select **Reset all passwords for user accounts that were cached on this RODC** and **Reset all
passwords for computer accounts**; export the list when offered. Remove the server object in *Sites and Services*.
Deleting the account also removes the RODC's own `krbtgt_<number>` account, so tickets it issued become useless.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADDomainController RODC01 \| Select IsReadOnly, IsGlobalCatalog` | RODC and GC |
| `Get-ADComputer RODC01 -Properties msDS-RevealOnDemandGroup, msDS-NeverRevealGroup` | The PRP is stored on the RODC's computer object |
| `Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity RODC01 -RevealedAccounts` | Exactly rodcuser1, rodcuser2, CL01, RODC01, krbtgt_n |
| `Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity RODC01 -AuthenticatedAccounts` | Everyone who logged on through the RODC — candidates for the allow list |
| `Get-DnsServerZone -ComputerName RODC01 \| Select ZoneName, IsReadOnly` | Read-only DNS zones |
| `nltest /dsgetdc:corp.example.com /writable` on CL01 | The locator distinguishes writable from read-only DCs |

## 10. Expected Output

Representative output (numbers and names will differ):

```text
PS C:\Lab> .\Get-LabRodcSecretReport.ps1 -Prepopulate rodcadmin
WARNING/ERROR from Sync-ADObject for rodcadmin (secret not replicated - denied by the PRP)
Category      Name                                    ObjectClass
--------      ----                                    -----------
Allowed       GG-RODC01-Allowed                       group
Allowed       Allowed RODC Password Replication Group group
Denied        Denied RODC Password Replication Group  group
Denied        Administrators                          group
Revealed      rodcuser1                               user
Revealed      CL01                                    computer
Revealed      RODC01                                  computer
Revealed      krbtgt_51208                            user
Authenticated rodcuser2                               user
```

The exact error text for a denied prepopulation varies by version; the point is that no secret is replicated.

## 11. Troubleshooting Scenarios

**Fault A — "Allowed" privileged user never cached**

- *Break it:* already built in (rodcadmin).
- *Symptoms:* rodcadmin cannot log on through RODC01 when DC01 is down; prepopulation refused.
- *Diagnose:* `Get-ADPrincipalGroupMembership rodcadmin` shows Domain Admins; Domain Admins is a member of *Denied RODC Password Replication Group*.
- *Root cause:* deny always wins over allow in the PRP.
- *Fix:* by design — privileged accounts must never be cached on an RODC. Use a separate non-privileged account for branch work.

**Fault B — Promotion fails: "could not find a writable domain controller"**

- *Break it:* set RODC01's DNS client to 127.0.0.1 only before running the installation script.
- *Symptoms:* the script stops at the locator check; `Test-ADDSDomainControllerInstallation` reports it cannot contact the domain.
- *Diagnose:* `nltest /dsgetdc:corp.example.com /writable` fails; `Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.com -Type SRV` fails.
- *Root cause:* before promotion the server is not a DNS server; it must use a writable DC for DNS.
- *Fix:* DNS client 10.0.100.10 during promotion; 127.0.0.1 first only after the reboot.

**Fault C — Password changed on DC01, old one still works through the RODC during an outage**

- *Break it:* reset rodcuser1's password on DC01 and stop DC01 within a minute.
- *Symptoms:* on CL01 the **new** password fails through RODC01 while DC01 is down.
- *Root cause:* the RODC holds the cached secret from before the change until it replicates the new one (it does not get password changes urgently).
- *Fix:* start DC01, prepopulate again (`-Prepopulate rodcuser1`); in production, prepopulate after resets for branch users.

## 12. Final Solution

RODC01 is a read-only GC/DNS server installed in one step with an allow list of GG-RODC01-Allowed plus the domain-wide
allowed group, and the default deny list. Only rodcuser1, rodcuser2 and CL01 have their secrets cached; rodcadmin is
blocked by Domain Admins membership. The compromise drill reset exactly the revealed accounts. Scripts:
[Install-LabRodcDirect.ps1](scripts/Install-LabRodcDirect.ps1) · [Get-LabRodcSecretReport.ps1](scripts/Get-LabRodcSecretReport.ps1).

## 13. Lessons Learned

- Direct installation is quick but needs Domain Admin on the RODC; staged installation delegates it.
- The PRP lives on the RODC's computer object (`msDS-RevealOnDemandGroup`, `msDS-NeverRevealGroup`); deny wins.
- *Authenticated-to* tells you who **would** benefit from caching; *Revealed* tells you what an attacker **has**.
- After theft, reset exactly the revealed accounts — `ChangePasswordAtLogon` alone does not invalidate a stolen hash.

> **ملاحظة:** قائمة Revealed هي قائمة كلمات المرور التي يجب إعادة تعيينها فوراً إذا سُرق الـ RODC، لا أكثر ولا أقل.

### References

- Install-ADDSDomainController (`-ReadOnlyReplica`): <https://learn.microsoft.com/powershell/module/addsdeployment/install-addsdomaincontroller>
- Get-ADDomainControllerPasswordReplicationPolicy: <https://learn.microsoft.com/powershell/module/activedirectory/get-addomaincontrollerpasswordreplicationpolicy>
- Sync-ADObject (`-PasswordOnly`): <https://learn.microsoft.com/powershell/module/activedirectory/sync-adobject>

## 14. Cleanup and Reset

1. If RODC01 still exists, demote it as Domain Admin: `Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'Local admin password')`; otherwise make sure its computer account and server object were deleted (Task 6).
2. On DC01: remove the lab objects:
   ```powershell
   Remove-ADGroupMember 'Domain Admins' -Members rodcadmin -Confirm:$false
   Get-ADOrganizationalUnit 'OU=RodcLab,DC=corp,DC=example,DC=com' | Set-ADObject -ProtectedFromAccidentalDeletion $false -PassThru |
       Remove-ADOrganizationalUnit -Recursive -Confirm:$false
   ```
3. Remove stale RODC01 records from `corp.example.com` and `_msdcs.corp.example.com` (`Get-DnsServerResourceRecord … | ? RecordData -match '10.0.100.12'`).
4. Set CL01's DNS back to 10.0.100.10, or revert all VMs to the checkpoint taken before Task 1.
