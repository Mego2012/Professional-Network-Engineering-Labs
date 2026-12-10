# Lab 02-01-03 — Permanent DC Failure: Role Seizure, Metadata and DNS Cleanup, and DC Rebuild from IFM

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-01-03-dc-failure-metadata-cleanup` |
| Track / Module | Windows Server — [02-01 AD DS Deployment](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), forest with DC01 + DC02 from Lab 02-01; not CML-Free compatible |
| Exam mapping | AZ-802 — deploy and manage DCs, troubleshoot FSMO roles, troubleshoot on-premises AD and name resolution; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Assess a domain after a **permanent DC failure** with `dcdiag`, `repadmin` and `nltest`, and decide between *restore* and *rebuild*.
- **Seize** FSMO roles from a DC that will never return, and know why it must never come back online.
- Perform **metadata cleanup** (server, NTDS Settings, computer object, SYSVOL replication membership) and **DNS cleanup** (A, NS, SRV, `_msdcs` CNAME).
- Create **Install From Media (IFM)** and rebuild the DC with the same name and IP.
- Recognise the symptoms of an incomplete cleanup and fix them.

## 2. Scenario

Last month DC02 took over the PDC emulator and RID master roles during maintenance. This morning its virtual
disk was corrupted beyond repair and there is no usable system-state backup newer than the tombstone lifetime.
Users in HQ report slow logons and password changes that "take a while", and the helpdesk cannot create new
users on DC01 once its RID pool runs out. Management wants DC02 back under the same name and address (hard-coded
in an old application) before the end of the day.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Surviving DC, GC, DNS; seizes PDC/RID; IFM source | Windows Server 2025 (from Lab 02-01) | 2 / 4 GB | 1 |
| DC02 | Failed DC, then a **new** VM with the same name | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| SRV01 | Member server for logon/locator tests | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` | — | 1 |

Evaluation media (180 days) is sufficient. **Not CML-Free compatible** (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    DC01["DC01<br/>after Task 2: all FSMO roles<br/>Ethernet 10.0.100.10"] -- "Ethernet — port1" --- LAB
    DC02["DC02 (failed → rebuilt)<br/>Ethernet 10.0.100.11"] -- "Ethernet — port2" --- LAB
    SRV01["SRV01<br/>Ethernet 10.0.100.20"] -- "Ethernet — port3" --- LAB
    DC01 -. "IFM: NTDS.dit + SYSVOL copy" .-> DC02
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 during the outage; then 10.0.100.11, 127.0.0.1 | Surviving DC |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10 during rebuild; then 10.0.100.10, 127.0.0.1 | Rebuilt DC |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | Member server |

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Remove-LabDeadDomainController.ps1](scripts/Remove-LabDeadDomainController.ps1) | DC01 | Safety check, FSMO seizure, ntdsutil metadata cleanup, DNS cleanup, leftover objects (`-WhatIf`, `ConfirmImpact High`) |
| [scripts/New-LabIfmMedia.ps1](scripts/New-LabIfmMedia.ps1) | DC01 | `ntdsutil ifm create sysvol full`, optional copy to the new DC02 |
| [Install-LabAdditionalDomainController.ps1 (Lab 02-01)](../win-lab-02-01-first-domain-controller/scripts/Install-LabAdditionalDomainController.ps1) | DC02 | Reference for promotion parameters |

## 8. Implementation Steps

**Task 0 — Set the stage (instructor)**

```powershell
# DC01: give DC02 two roles, let it replicate, then "lose" it
Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole PDCEmulator, RIDMaster -Confirm:$false
repadmin /syncall /AdeP
# Hyper-V host: hard failure (do NOT demote)
Stop-VM DC02 -TurnOff -Force
Rename-VM DC02 -NewName DC02-DEAD      # keep the disk for the post-mortem, never boot it again
```

**Task 1 — Assess (DC01)**

```powershell
dcdiag /e /q                                   # errors only, all DCs
repadmin /replsummary
netdom query fsmo
nltest /dclist:corp.example.com
Get-ADDomain | Select-Object PDCEmulator, RIDMaster, InfrastructureMaster
```

Decision record: no backup younger than the tombstone lifetime and a single-domain forest with a healthy GC →
**rebuild** (do not restore). Note the impact of each missing role: PDC (password-change urgency, time source,
account lockout processing, GPO editing target), RID (new security principals once DC01's pool is exhausted).

**Task 2 — Seize roles and clean up (DC01)**

```powershell
.\Remove-LabDeadDomainController.ps1 -SeizeRoles -WhatIf
.\Remove-LabDeadDomainController.ps1 -SeizeRoles
```

`ntdsutil` shows a confirmation dialog for *remove selected server*. If the one-line form fails, use the
interactive sequence: `ntdsutil` → `metadata cleanup` → `connections` → `connect to server DC01` → `quit` →
`select operation target` → `list sites` → `select site 0` → `list servers in site` → `select server <n>` → `quit`
→ `remove selected server` → `quit` → `quit`. Deleting the DC's computer object in *Active Directory Users and
Computers* (choose *This Domain Controller is permanently offline…*) performs the same cleanup.

**Task 3 — Make DC01 a sound single DC**

```powershell
# PDC emulator of the forest root syncs from an external/reliable source (here: the host NAT gateway as NTP is
# not guaranteed; use any reachable NTP server you control)
w32tm /config /manualpeerlist:"10.0.100.1,0x8" /syncfromflags:manual /reliable:yes /update
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 127.0.0.1
dcdiag /test:FsmoCheck /test:Advertising /test:KnowsOfRoleHolders
```

**Task 4 — Verify the cleanup**

```powershell
Get-ADDomainController -Filter * | Select-Object Name, OperationMasterRoles
Get-ADObject -SearchBase (Get-ADRootDSE).configurationNamingContext -LDAPFilter '(name=DC02)'      # nothing
Get-DnsServerResourceRecord -ZoneName _msdcs.corp.example.com | Where-Object { $_.RecordData.DomainName -like '*dc02*' -or $_.RecordData.HostNameAlias -like '*dc02*' }
Get-ADObject -SearchBase 'CN=Domain System Volume,CN=DFSR-GlobalSettings,CN=System,DC=corp,DC=example,DC=com' -LDAPFilter '(name=DC02)'
```

**Task 5 — Rebuild DC02 from IFM**

1. Create a new VM `DC02` (Server Core), set 10.0.100.11/24, gateway 10.0.100.1, DNS **10.0.100.10**, rename to DC02, restart.
2. On DC01: `.\New-LabIfmMedia.ps1 -CopyToComputer 10.0.100.11 -Credential (Get-Credential DC02\Administrator)`
   (add 10.0.100.11 to TrustedHosts temporarily — DC02 is not a domain member).
3. On DC02:

```powershell
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools
Install-ADDSDomainController -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) `
    -InstallationMediaPath C:\IFM -InstallDns -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM') -WhatIf
Install-ADDSDomainController -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) `
    -InstallationMediaPath C:\IFM -InstallDns -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM') -Force
```

Only changes made after the IFM snapshot replicate over the network. After the reboot delete `C:\IFM` on both
servers, set DC02's DNS client to `10.0.100.10, 127.0.0.1` and DC01's to `10.0.100.11, 127.0.0.1`.

**Task 6 — Restore role placement**

```powershell
Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole RIDMaster -Confirm:$false   # transfer, not seize
```

Keep the PDC emulator on DC01 (forest root time source configured in Task 3).

## 9. Verification

| Command | What it proves |
|---|---|
| `netdom query fsmo` | Every role on a living DC |
| `dcdiag /e /q` | No errors on DC01 and the new DC02 |
| `repadmin /showrepl DC02` and `repadmin /replsummary` | Inbound replication succeeded, no failures, no stale partner named DC02 with an old GUID |
| `Get-ADDomainController DC02 \| Select Name, IsGlobalCatalog, InvocationId` | New DC with a **new** InvocationId |
| `Get-SmbShare SYSVOL, NETLOGON` on DC02 and `dfsrmig /getglobalstate` | SYSVOL shared (DFSR) |
| `nltest /dsgetdc:corp.example.com /pdc` on SRV01 | PDC emulator located on DC01 |
| `Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.com -Type SRV` | Exactly two DC targets (DC01, DC02), no orphans |

## 10. Expected Output

Representative output during Task 1:

```text
PS C:\> netdom query fsmo
Schema master               DC01.corp.example.com
Domain naming master        DC01.corp.example.com
PDC                         DC02.corp.example.com
RID pool manager            DC02.corp.example.com
Infrastructure master       DC01.corp.example.com
The command completed successfully.

PS C:\> repadmin /replsummary
Source DSA          largest delta    fails/total %%   error
 DC02                      03h:14m:22s    5 /   5  100  (1722) The RPC server is unavailable.
```

After Task 2 and Task 5:

```text
PS C:\> Get-ADDomainController -Filter * | Select-Object Name, OperationMasterRoles

Name OperationMasterRoles
---- --------------------
DC01 {SchemaMaster, DomainNamingMaster, PDCEmulator, InfrastructureMaster}
DC02 {RIDMaster}
```

## 11. Troubleshooting Scenarios

**Fault A — Promotion with the same name fails: object already exists**

- *Break it:* skip Task 2 (or only seize roles) and try Task 5.
- *Symptoms:* `Install-ADDSDomainController` stops during prerequisites: an account/domain controller with the name DC02 already exists; or promotion succeeds but `repadmin` shows two DC02 server objects with `CNF:` mangled names.
- *Diagnose:* `Get-ADObject -LDAPFilter '(name=DC02*)' -SearchBase (Get-ADRootDSE).configurationNamingContext`; `Get-ADComputer DC02 -Properties PrimaryGroupID` (516 = DC).
- *Root cause:* the old DC's NTDS Settings, server and computer objects still exist; metadata cleanup was never done.
- *Fix:* run Task 2 against the old object (before promotion) and retry; if duplicates already exist, demote the new DC02, clean up both, promote again.

**Fault B — Clients still try the dead DC**

- *Break it:* run the script with `-WhatIf` only for the DNS part (or delete records only in `corp.example.com` and not in `_msdcs`).
- *Symptoms:* random 15–30 s logon delays on SRV01; `nltest /dsgetdc:corp.example.com /force` sometimes returns DC02 while it is offline; `dcdiag /test:DNS` reports a missing/extra NS or CNAME.
- *Diagnose:* `Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.com -Type SRV`; `Get-DnsServerResourceRecord -ZoneName corp.example.com -RRType NS`.
- *Root cause:* the DC locator and zone delegation still advertise the dead DC (SRV, NS and the `<DSA GUID>._msdcs` CNAME used by replication).
- *Fix:* remove the stale records in **both** zones (rerun the script) and `ipconfig /flushdns` / `Clear-DnsClientCache` on clients.

**Fault C — The "dead" DC is switched back on**

- *Break it (concept only, isolated network!):* start DC02-DEAD on a separate private switch.
- *Symptoms (if it were connected):* two DCs claim the RID master; duplicate RID pools → duplicate SIDs; replication of conflicting changes; Directory Service events about role ownership conflicts.
- *Diagnose:* `netdom query fsmo` on each; event logs on the old DC.
- *Root cause:* a DC whose roles were seized still believes it owns them.
- *Fix:* never reconnect it. Wipe the disk. If it happened, disconnect immediately, force-demote it (`Uninstall-ADDSDomainController -ForceRemoval`) offline, then repeat metadata cleanup.

## 12. Final Solution

DC01 seized PDC and RID from the failed DC02, the old DC02 server, NTDS Settings, computer and SYSVOL membership
objects were removed with ntdsutil metadata cleanup, and every stale A/NS/SRV/CNAME record was deleted from
`corp.example.com` and `_msdcs.corp.example.com`. A new VM named DC02 (10.0.100.11) was promoted from IFM created on
DC01, received the RID master by transfer, and replication and DNS are clean. Scripts:
[Remove-LabDeadDomainController.ps1](scripts/Remove-LabDeadDomainController.ps1) ·
[New-LabIfmMedia.ps1](scripts/New-LabIfmMedia.ps1).

## 13. Lessons Learned

- Transfer when the holder is alive; **seize** only when it will never return — and then make sure it never does.
- A failed DC is not gone until its metadata **and** DNS records are gone; the `_msdcs` zone is the one people forget.
- Rebuilding is usually faster and safer than restoring a DC; restore is for when *data* is lost, not a DC.
- IFM shortens initial replication over slow links, but it contains password hashes — store and delete it like a backup.
- Re-using a name and IP is fine **after** cleanup; the new DC gets a new InvocationId and DSA GUID.

> **ملاحظة:** بعد الاستيلاء (Seize) على أدوار FSMO لا تُعِد تشغيل وحدة التحكم القديمة على الشبكة أبداً.

### References

- Clean up AD DS server metadata: <https://learn.microsoft.com/windows-server/identity/ad-ds/deploy/ad-ds-metadata-cleanup>
- Transfer or seize FSMO roles: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/transfer-or-seize-operation-master-roles-in-ad-ds>
- Install-ADDSDomainController (InstallationMediaPath): <https://learn.microsoft.com/powershell/module/addsdeployment/install-addsdomaincontroller>

## 14. Cleanup and Reset

- Delete IFM media on DC01 and DC02: `Remove-Item C:\IFM -Recurse -Force`.
- Delete the failed VM and its disk on the host: `Remove-VM DC02-DEAD -Force` and remove its folder.
- Remove 10.0.100.11 from TrustedHosts on DC01: `Set-Item WSMan:\localhost\Client\TrustedHosts -Value '' -Force`.
- Optionally move roles back to the layout of Lab 02-01 (`Move-ADDirectoryServerOperationMasterRole -Identity DC01 -OperationMasterRole RIDMaster`).
- To repeat the lab from scratch, revert **all** lab DCs and SRV01 together to the checkpoint taken before Task 0 (never one DC alone). In GNS3 delete the project.
