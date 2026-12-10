# Lab 02-01-02 — Branch Site with a Staged RODC, Password Replication Policy and Delegated RODC Administration

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-01-02-branch-rodc-prp` |
| Track / Module | Windows Server — [02-01 AD DS Deployment](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Windows 11 Enterprise evaluation (90 days), forest from Lab 02-01; not CML-Free compatible |
| Exam mapping | AZ-802 — deploy RODCs, manage account security on an RODC, AD DS sites; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Create an AD DS **site**, **subnet** and **site link** for a branch office.
- Perform a **staged RODC installation**: a Domain Admin pre-creates the account; a branch technician in a **delegated administrator group** completes the promotion without domain-wide rights.
- Design a **Password Replication Policy (PRP)**: allow branch users and computers, keep privileged accounts denied, and **prepopulate** passwords.
- Explain what an RODC does when it receives a request for an account it has not cached, and prove branch logons survive a **WAN failure**.
- Read the **Revealed** and **Authenticated-to** lists to support the response to a stolen RODC.

## 2. Scenario

Corp opens Branch 2 in a shared building with no secure server room. The branch needs local logons and name
resolution even when the WAN link to HQ is down, but a server stolen from the branch must not expose the
passwords of administrators or HQ staff. Policy: a **read-only** domain controller in BR2; only branch staff and
branch computers may have their secrets cached; the branch IT contact (`br2admin`) may patch and restart the
RODC but must not become a Domain Admin. This builds on the forest from
[Lab 02-01](../win-lab-02-01-first-domain-controller/README.md).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01, DC02 | HQ writable DCs/DNS/GC | Windows Server 2025 (from Lab 02-01) | 2 / 2–4 GB | 2 |
| RTR01 | Router HQ ↔ BR2, two NICs (`HQ`, `BR2`) | Windows Server 2025 Server Core, IP forwarding | 1 / 1 GB | 1 |
| BR2-RODC01 | Read-only DC, read-only DNS, GC | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| BR2-CL01 | Branch client | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW, BR2-SW | Virtual switches | Two Hyper-V **private** switches | — | 2 |

Licences: Windows Server evaluation (180 days) and Windows 11 Enterprise evaluation (90 days) are sufficient.
Seven nodes and about 13 GB RAM — **not CML-Free compatible** (CML ships no Windows images and limits node count).
If you already built Lab 02-04, RTR01 can simply get a third NIC for BR2.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["Site HQ — LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>Ethernet"]
        DC02["DC02 10.0.100.11<br/>Ethernet"]
    end
    subgraph BR2["Site BR2 — BR2-SW 10.2.100.0/24"]
        RODC["BR2-RODC01 10.2.100.10<br/>RODC, RO-DNS, GC — Ethernet"]
        CL["BR2-CL01 10.2.100.50<br/>Ethernet"]
    end
    RTR01["RTR01<br/>HQ 10.0.100.1 | BR2 10.2.100.1"]
    DC01 -- "LAB-SW port1" --- RTR01
    DC02 -- "LAB-SW port2" --- RTR01
    RTR01 -- "BR2-SW port1" --- RODC
    RTR01 --- CL
    DC01 -. "site link HQ-BR2, cost 200, 60 min<br/>inbound-only replication to RODC" .-> RODC
```

(RTR01 connects to LAB-SW port3 and BR2-SW port1; BR2-RODC01 is on BR2-SW port2, BR2-CL01 on port3.)

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | AD site |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | HQ |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | HQ |
| RTR01 | HQ | 10.0.100.1/24 | — | 10.0.100.10 | — |
| RTR01 | BR2 | 10.2.100.1/24 | — | — | — |
| BR2-RODC01 | Ethernet | 10.2.100.10/24 | 10.2.100.1 | during promotion 10.0.100.10, 10.0.100.11; after: 127.0.0.1, 10.0.100.10 | BR2 |
| BR2-CL01 | Ethernet | 10.2.100.50/24 | 10.2.100.1 | 10.2.100.10, 10.0.100.10 | BR2 |

RTR01 replaces the host NAT as gateway 10.0.100.1 (as in Lab 02-04).

## 6. VLAN Table

No 802.1Q VLANs — each segment is a separate private virtual switch: `LAB-SW` = HQ 10.0.100.0/24 (DC01, DC02,
RTR01 NIC `HQ`); `BR2-SW` = BR2 10.2.100.0/24 (BR2-RODC01, BR2-CL01, RTR01 NIC `BR2`).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabBranchRodcAccount.ps1](scripts/New-LabBranchRodcAccount.ps1) | DC01 | Site BR2, subnet, site link HQ-BR2, OU/groups, staged RODC account with PRP and delegated admins |
| [scripts/Install-LabRodc.ps1](scripts/Install-LabRodc.ps1) | BR2-RODC01 | IP/DNS, AD DS role, `Install-ADDSDomainController -UseExistingAccount` |
| [scripts/Get-LabRodcPrpReport.ps1](scripts/Get-LabRodcPrpReport.ps1) | DC01 / MGMT | PRP report (allowed, denied, revealed, authenticated) and prepopulation |

All scripts support `-WhatIf`; passwords are only read with `Read-Host -AsSecureString` / `Get-Credential`.

## 8. Implementation Steps

**Task 1 — Router (RTR01)**

```powershell
Rename-NetAdapter -Name 'Ethernet' -NewName HQ; Rename-NetAdapter -Name 'Ethernet 2' -NewName BR2   # check MACs first
New-NetIPAddress -InterfaceAlias HQ -IPAddress 10.0.100.1 -PrefixLength 24
New-NetIPAddress -InterfaceAlias BR2 -IPAddress 10.2.100.1 -PrefixLength 24
Set-NetIPInterface -InterfaceAlias HQ, BR2 -Forwarding Enabled
Enable-NetFirewallRule -Name FPS-ICMP4-ERQ-In    # allow ping through tests
```

**Task 2 — Site, groups and test accounts (DC01)**

```powershell
.\New-LabBranchRodcAccount.ps1 -WhatIf
.\New-LabBranchRodcAccount.ps1
$pw = Read-Host 'Initial password for branch test users' -AsSecureString
foreach ($u in 'br2user1', 'br2user2', 'br2admin') {
    New-ADUser -Name $u -SamAccountName $u -UserPrincipalName "$u@corp.example.com" -Path 'OU=BR2,OU=Branches,DC=corp,DC=example,DC=com' -AccountPassword $pw -Enabled $true
}
Add-ADGroupMember GG-BR2-Staff -Members br2user1, br2user2
Add-ADGroupMember GG-BR2-RODC-Admins -Members br2admin
```

`br2admin` is deliberately **not** in GG-BR2-Staff and not in any admin group.

**Task 3 — Review the staged account and PRP**

```powershell
Get-ADComputer BR2-RODC01 -Properties managedBy, msDS-RevealOnDemandGroup, msDS-NeverRevealGroup |
    Select-Object Name, managedBy, msDS-RevealOnDemandGroup, msDS-NeverRevealGroup
.\Get-LabRodcPrpReport.ps1 | Format-Table -AutoSize
```

The deny list contains *Denied RODC Password Replication Group* (Domain Admins, Enterprise Admins, Schema Admins,
Cert Publishers, Group Policy Creator Owners, krbtgt, DC computer accounts…) and **deny always wins** over allow.
The allow list has the domain-wide *Allowed RODC Password Replication Group* (empty by default) plus the two branch groups.

**Task 4 — Attach the RODC as the delegated admin (BR2-RODC01)**

```powershell
.\Install-LabRodc.ps1 -Credential (Get-Credential CORP\br2admin) -WhatIf
.\Install-LabRodc.ps1 -Credential (Get-Credential CORP\br2admin)
```

The managedBy group of a staged RODC may complete the promotion and later becomes a member of the RODC's local
Administrators (RODCs keep a local admin role separation; writable DCs do not).

**Task 5 — Post-promotion DNS and client**

```powershell
# BR2-RODC01 after reboot
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 127.0.0.1, 10.0.100.10
# BR2-CL01: static IP, DNS 10.2.100.10, 10.0.100.10, then join
Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -OUPath 'OU=BR2,OU=Branches,DC=corp,DC=example,DC=com' -Restart
# DC01: allow the client's secret to be cached
Add-ADGroupMember GG-BR2-Computers -Members 'BR2-CL01$'
```

The RODC hosts a **read-only** copy of the AD-integrated zones: when the client registers its A record, the RODC
refers the update to a writable DNS server and later pulls the record by replication.

**Task 6 — Prepopulate and observe caching (DC01)**

```powershell
.\Get-LabRodcPrpReport.ps1 -Prepopulate br2user1, 'BR2-CL01$' -WhatIf
.\Get-LabRodcPrpReport.ps1 -Prepopulate br2user1, 'BR2-CL01$'
.\Get-LabRodcPrpReport.ps1 | Where-Object Category -In 'Revealed', 'Authenticated'
```

`br2user2` is allowed but not prepopulated: its password is cached only after its first logon through the RODC
while the WAN is up (the RODC forwards the authentication to a writable DC and then requests replication of the secret).

**Task 7 — WAN failure test**

```powershell
# RTR01: cut the WAN
Disable-NetAdapter -Name HQ -Confirm:$false
```

On BR2-CL01 sign in as `br2user1` (cached → succeeds), as `br2user2` if it never logged on before (fails: the RODC
has no secret and cannot reach a writable DC), and as `CORP\Administrator` on a fresh profile (fails: denied by
PRP, never cached). Then run `nltest /dsgetdc:corp.example.com` on the client — it still finds BR2-RODC01.
Re-enable the adapter afterwards: `Enable-NetAdapter -Name HQ`.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADDomainController BR2-RODC01 \| Select Name, IsReadOnly, Site, IsGlobalCatalog` | RODC in site BR2, GC |
| `Get-ADReplicationSiteLink HQ-BR2 \| Select Cost, ReplicationFrequencyInMinutes, SitesIncluded` | Site link as designed |
| `repadmin /showrepl BR2-RODC01` | Inbound-only replication from HQ, no outbound partners |
| `.\Get-LabRodcPrpReport.ps1` | br2user1 and BR2-CL01$ in *Revealed*; no privileged account revealed |
| `nltest /dsgetdc:corp.example.com /force` on BR2-CL01 | Client uses its site's RODC (`DC: \\BR2-RODC01…`); see note on flags |
| `Get-LocalGroupMember Administrators` on BR2-RODC01 (as br2admin) | Delegated admin works without Domain Admin membership |
| `Get-DnsServerZone -ComputerName BR2-RODC01` | Zones present as read-only (`IsReadOnly True`) |

Note: `nltest /dsgetdc` prints the DC flags; for an RODC the writable flag (`WRITABLE`) is absent.

## 10. Expected Output

Representative output (names and times will differ):

```text
PS C:\Lab> .\Get-LabRodcPrpReport.ps1 | Format-Table -AutoSize

Category      Name                                   Class
--------      ----                                   -----
Allowed       Allowed RODC Password Replication Group group
Allowed       GG-BR2-Staff                           group
Allowed       GG-BR2-Computers                       group
Denied        Denied RODC Password Replication Group group
Denied        Account Operators                      group
Denied        Server Operators                       group
Denied        Backup Operators                       group
Denied        Administrators                         group
Revealed      br2user1                               user
Revealed      BR2-CL01                               computer
Revealed      BR2-RODC01                             computer
Revealed      krbtgt_12345                           user
Authenticated br2user1                               user
Authenticated br2user2                               user
```

The RODC has its **own krbtgt account** (`krbtgt_<number>`): tickets it issues cannot be used against writable DCs.

```text
PS C:\> Get-ADDomainController BR2-RODC01 | Select-Object Name, IsReadOnly, Site, IsGlobalCatalog

Name       IsReadOnly Site IsGlobalCatalog
----       ---------- ---- ---------------
BR2-RODC01       True BR2             True
```

## 11. Troubleshooting Scenarios

**Fault A — Branch user cannot log on during the WAN outage although "allowed"**

- *Break it:* create `br2user3`, add it to GG-BR2-Staff, do **not** prepopulate and never log it on before cutting the WAN.
- *Symptoms:* *The trust relationship…* or *There are currently no logon servers available*; `br2user1` works.
- *Diagnose:* `.\Get-LabRodcPrpReport.ps1 | ? Name -eq br2user3` → only in *Allowed*, not *Revealed*.
- *Root cause:* "allowed" means *may be cached*, not *is cached*. Caching happens on first authentication through the RODC or by prepopulation.
- *Fix:* restore the WAN, prepopulate (`-Prepopulate br2user3`) or let the user log on once. Include prepopulation in the joiner process for branch staff.

**Fault B — Promotion as br2admin fails with "access denied"**

- *Break it:* stage the account without `-DelegatedAdministratorAccountName` (or add br2admin to the group after it already has a Kerberos ticket).
- *Symptoms:* `Install-ADDSDomainController -UseExistingAccount` fails verifying permissions; ADDSDeployment prerequisite check reports the user cannot attach to the account.
- *Diagnose:* `Get-ADComputer BR2-RODC01 -Properties managedBy`; `whoami /groups` on BR2-RODC01 as br2admin (GG-BR2-RODC-Admins missing → stale token).
- *Root cause:* only Domain Admins or the account's **managedBy** principal can attach a server to a staged RODC account.
- *Fix:* `Set-ADComputer BR2-RODC01 -ManagedBy (Get-ADGroup GG-BR2-RODC-Admins)`; sign out/in (new token) and retry.

**Fault C — Client keeps authenticating against HQ**

- *Break it:* delete subnet 10.2.100.0/24 (`Remove-ADReplicationSubnet '10.2.100.0/24'`).
- *Symptoms:* `nltest /dsgetsite` on BR2-CL01 returns an error or `HQ`; logons go across the WAN; Netlogon event 5807 on DCs (clients from unmapped subnets).
- *Diagnose:* `Get-ADReplicationSubnet -Filter *`; `C:\Windows\debug\netlogon.log` on a DC lists `NO_CLIENT_SITE` entries.
- *Root cause:* site coverage is computed from subnet objects; an unmapped client gets no site and uses any DC.
- *Fix:* recreate the subnet in site BR2, then `nltest /dsgetsite` and `klist purge` on the client.

## 12. Final Solution

Site BR2 (10.2.100.0/24) is linked to HQ by site link HQ-BR2 (cost 200, 60 min). BR2-RODC01 is a read-only GC
and read-only DNS server installed from a staged account by the delegated group GG-BR2-RODC-Admins. Its PRP allows
only GG-BR2-Staff and GG-BR2-Computers; the built-in deny group still blocks every privileged account; br2user1
and BR2-CL01$ are prepopulated so branch logons survive a WAN outage. Scripts:
[New-LabBranchRodcAccount.ps1](scripts/New-LabBranchRodcAccount.ps1) ·
[Install-LabRodc.ps1](scripts/Install-LabRodc.ps1) ·
[Get-LabRodcPrpReport.ps1](scripts/Get-LabRodcPrpReport.ps1).

## 13. Lessons Learned

- Stage RODC accounts centrally and let branch staff attach them: no Domain Admin credentials ever touch the branch.
- PRP: deny always wins, *allowed* is not *cached*, and prepopulation is part of onboarding.
- After an RODC is stolen, the *Revealed* list is exactly the set of passwords to reset; deleting the RODC account in ADUC offers to reset them.
- An RODC has its own krbtgt and replicates inbound only — a compromised RODC cannot push changes to HQ.
- Without correct subnet objects, site-aware placement (and the whole RODC design) does nothing.

> **ملاحظة:** وجود المستخدم في قائمة "المسموح" لا يعني أن كلمة مروره مخزنة؛ استخدم prepopulation قبل انقطاع الشبكة.

### References

- RODC planning and deployment: <https://learn.microsoft.com/windows-server/identity/ad-ds/deploy/rodc/install-a-windows-server-2012-active-directory-read-only-domain-controller--rodc---level-200->
- Add-ADDSReadOnlyDomainControllerAccount: <https://learn.microsoft.com/powershell/module/addsdeployment/add-addsreadonlydomaincontrolleraccount>
- Password Replication Policy administration: <https://learn.microsoft.com/powershell/module/activedirectory/get-addomaincontrollerpasswordreplicationpolicyusage>

## 14. Cleanup and Reset

1. Demote the RODC (BR2-RODC01, as Domain Admin):
   ```powershell
   Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'Local admin password') -WhatIf
   Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'Local admin password')
   ```
   If the RODC is gone (simulated theft), delete its computer object in *Active Directory Users and Computers →
   Domain Controllers* and choose to reset the passwords of revealed accounts; then delete the server object in Sites.
2. On DC01 remove what the lab created:
   ```powershell
   Remove-ADComputer BR2-CL01 -Confirm:$false
   'br2user1','br2user2','br2admin' | ForEach-Object { Remove-ADUser $_ -Confirm:$false }
   Get-ADOrganizationalUnit 'OU=BR2,OU=Branches,DC=corp,DC=example,DC=com' | Set-ADObject -ProtectedFromAccidentalDeletion $false -PassThru | Remove-ADOrganizationalUnit -Recursive -Confirm:$false
   Remove-ADReplicationSiteLink HQ-BR2 -Confirm:$false
   Remove-ADReplicationSubnet '10.2.100.0/24' -Confirm:$false
   Remove-ADReplicationSite BR2 -Confirm:$false
   ```
   Keep site HQ if Lab 02-04 is next.
3. Remove stale DNS records of BR2-RODC01 and BR2-CL01 from `corp.example.com` and `_msdcs` if any remain.
4. Alternatively revert **all** DCs together to the checkpoint taken before Task 2. In GNS3 delete the project.
