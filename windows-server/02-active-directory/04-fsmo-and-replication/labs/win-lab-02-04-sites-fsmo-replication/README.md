# Lab 02-04 — Sites, Subnets, Branch DC, FSMO Transfer and Seizure, Replication Health

**Scope:** Modern — Windows Server 2022/2025 AD DS; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-04-sites-fsmo-replication` |
| Track / Module | Windows Server — [02-04 FSMO and Replication](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), forest from Lab 02-01, two private vSwitches (Hyper-V/VMware/VirtualBox or GNS3); not CML-Free compatible |
| Exam mapping | AZ-802 — FSMO roles, multi-site AD DS, replication troubleshooting; legacy 70-742 |
| Validation status | Static review — scripts parsed and analysed with PSScriptAnalyzer, not executed on a hypervisor |

## 1. Objective

- Route two lab segments through a Windows RRAS router and model them as AD sites HQ and BR1.
- Create subnets and a dedicated site link with a 15-minute interval; promote a branch DC that lands in BR1.
- Transfer PDC emulator and RID master roles, then simulate the loss of a role holder and seize roles correctly.
- Anchor the time hierarchy on the PDC emulator and move it with the role.
- Measure replication with `repadmin`, AD replication cmdlets and DFSR state; diagnose blocked RPC and a missing subnet.

## 2. Scenario

Corp opened branch office BR1 with its own server segment. Branch users must
authenticate locally, replication must cross the WAN at most every 15 minutes,
and the operations team wants a rehearsed procedure for FSMO maintenance and for
losing a DC permanently. The forest is the one from
[Lab 02-01](../../../01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01, DC02 | HQ domain controllers | Windows Server 2025 | 2 / 2–4 GB | 2 |
| BR1-DC01 | Branch DC, DNS, GC | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| RTR01 | LAN router (RRAS), 2 NICs | Windows Server 2025 Server Core | 1 / 1 GB | 1 |
| LAB-SW, BR1-SW | Virtual switches | Hyper-V **private** vSwitches | — | 2 |

In this lab RTR01 replaces the host NAT as gateway 10.0.100.1 (disconnect the
NAT or move it to another address). To let the PDC sync from RTR01, enable its
NTP server: `Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\NtpServer -Name Enabled -Value 1; Restart-Service W32Time` and allow UDP 123.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["Site HQ — LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>PDC/RID/Infra/Schema/Naming"]
        DC02["DC02 10.0.100.11"]
    end
    subgraph BR1["Site BR1 — BR1-SW 10.1.100.0/24"]
        BRDC["BR1-DC01 10.1.100.10<br/>DNS, GC"]
    end
    RTR01["RTR01 (RRAS)<br/>HQ 10.0.100.1 | BR1 10.1.100.1"]
    DC01 --- RTR01
    DC02 --- RTR01
    RTR01 --- BRDC
    DC01 -. "site link HQ-BR1<br/>cost 100, 15 min" .- BRDC
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | AD site |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | HQ |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | HQ |
| BR1-DC01 | Ethernet | 10.1.100.10/24 | 10.1.100.1 | 10.0.100.10 during promotion; then 10.0.100.10, 127.0.0.1 | BR1 |
| RTR01 | HQ | 10.0.100.1/24 | — | — | — |
| RTR01 | BR1 | 10.1.100.1/24 | — | — | — |

## 6. VLAN Table

No 802.1Q VLANs — each segment is a separate virtual switch. Hyper-V mapping: `LAB-SW` (private) = HQ 10.0.100.0/24 (DC01, DC02, RTR01 NIC "HQ"); `BR1-SW` (private) = BR1 10.1.100.0/24 (BR1-DC01, RTR01 NIC "BR1"). VMware: two LAN segments; VirtualBox: two internal networks. (A single vSwitch with VLAN IDs 100/101 on the VM adapters and a trunked RTR01 is an equivalent alternative.)

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Initialize-LabRouter.ps1](scripts/Initialize-LabRouter.ps1) | RTR01 | NIC naming/IP, RRAS LAN routing |
| [scripts/New-LabSiteTopology.ps1](scripts/New-LabSiteTopology.ps1) | DC01 | Sites, subnets, site link, DC move |
| [scripts/Move-LabFsmoRole.ps1](scripts/Move-LabFsmoRole.ps1) | DC01/DC02 | Transfer or seize roles with before/after table |
| [scripts/Set-LabPdcTimeSource.ps1](scripts/Set-LabPdcTimeSource.ps1) | PDC / other DCs | Time hierarchy |
| [scripts/Test-LabReplicationHealth.ps1](scripts/Test-LabReplicationHealth.ps1) | any DC | FSMO, site/subnet consistency, partner metadata, DFSR, time |

The branch DC is promoted with the Lab 02-01 script
[Install-LabAdditionalDomainController.ps1](../../../01-adds-deployment/labs/win-lab-02-01-first-domain-controller/scripts/Install-LabAdditionalDomainController.ps1).
Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Router**

```powershell
Get-NetAdapter | Select-Object Name, MacAddress          # on RTR01, note which MAC is on which vSwitch
.\Initialize-LabRouter.ps1 -HqMacAddress <mac-on-LAB-SW> -Br1MacAddress <mac-on-BR1-SW> -WhatIf
.\Initialize-LabRouter.ps1 -HqMacAddress <mac-on-LAB-SW> -Br1MacAddress <mac-on-BR1-SW>
```

From DC01: `Test-NetConnection 10.1.100.1` succeeds.

**Task 2 — Sites, subnets, site link (DC01)**

```powershell
.\New-LabSiteTopology.ps1 -WhatIf
.\New-LabSiteTopology.ps1
```

**Task 3 — Promote BR1-DC01**

Set its IP (10.1.100.10/24, gw 10.1.100.1, DNS 10.0.100.10), rename, install AD DS binaries, then:

```powershell
.\Install-LabAdditionalDomainController.ps1 -SiteName BR1 -ReplicationSourceDC dc01.corp.example.com
```

Because 10.1.100.0/24 maps to BR1, the wizard also proposes BR1 automatically. After reboot: `Set-DnsServerForwarder -IPAddress 10.0.100.1`.

**Task 4 — Transfer roles**

```powershell
.\Move-LabFsmoRole.ps1 -TargetDC DC02 -Role PDCEmulator, RIDMaster -WhatIf
.\Move-LabFsmoRole.ps1 -TargetDC DC02 -Role PDCEmulator, RIDMaster
netdom query fsmo
```

**Task 5 — Simulate loss of DC02 and seize**

1. Shut DC02 down and treat it as destroyed (do **not** start it again).
2. On DC01: `.\Move-LabFsmoRole.ps1 -TargetDC DC01 -Role PDCEmulator, RIDMaster -Seize`.
3. Metadata cleanup: `Get-ADComputer DC02 | Remove-ADObject -Recursive -Confirm:$false` (removes NTDS Settings) — or delete DC02 in *Active Directory Sites and Services* and confirm "This domain controller is permanently offline".
4. Remove DC02's DNS records (`Get-DnsServerResourceRecord` in `corp.example.com` and `_msdcs`) and rebuild a new DC02 later with Lab 02-01 scripts.

**Task 6 — Time hierarchy**

```powershell
.\Set-LabPdcTimeSource.ps1 -Role Pdc            # on the current PDC emulator (DC01)
.\Set-LabPdcTimeSource.ps1 -Role DomainMember   # on BR1-DC01 and every other DC
```

**Task 7 — Health and forced replication**

```powershell
New-ADUser -Name 'Repl Test' -SamAccountName repltest -Path 'OU=IT,OU=Users,OU=Corp,DC=corp,DC=example,DC=com'
repadmin /syncall DC01 /AdeP
Get-ADUser repltest -Server BR1-DC01
.\Test-LabReplicationHealth.ps1
```

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADReplicationSite -Filter * \| Select Name` | HQ and BR1 exist (default site renamed) |
| `Get-ADReplicationSiteLink HQ-BR1` | Cost 100, `ReplicationFrequencyInMinutes 15` |
| `Get-ADDomainController BR1-DC01 \| Select Site, IsGlobalCatalog` | BR1, True |
| `Get-ADReplicationConnection -Filter * -Server BR1-DC01` | KCC/ISTG created inbound connection from an HQ bridgehead |
| `nltest /dsgetsite` on BR1-DC01 | `BR1` |
| `netdom query fsmo` | Holders after transfer/seizure |
| `.\Test-LabReplicationHealth.ps1` | Consistent site placement, `LastReplicationResult 0`, SYSVOL `Normal`, small time offsets |
| `repadmin /showrepl BR1-DC01` | Inbound from HQ via `RPC` with "was successful" for all partitions |

## 10. Expected Output

Representative output:

```text
C:\> netdom query fsmo
Schema master               DC01.corp.example.com
Domain naming master        DC01.corp.example.com
PDC                         DC02.corp.example.com
RID pool manager            DC02.corp.example.com
Infrastructure master       DC01.corp.example.com
The command completed successfully.
```

```text
C:\> repadmin /showrepl BR1-DC01

BR1\BR1-DC01
DSA Options: IS_GC
Site Options: (none)
DSA object GUID: 8c2f1e77-3b9d-4a61-8f0e-5d7c2a9b1e30
DSA invocationID: 8c2f1e77-3b9d-4a61-8f0e-5d7c2a9b1e30

==== INBOUND NEIGHBORS ======================================

DC=corp,DC=example,DC=com
    HQ\DC01 via RPC
        DSA object GUID: 4a7d9e10-6c2b-4f8e-b1a3-0e9d5c7f2a64
        Last attempt @ 2026-12-01 10:15:02 was successful.

CN=Configuration,DC=corp,DC=example,DC=com
    HQ\DC01 via RPC
        Last attempt @ 2026-12-01 10:15:02 was successful.
```

```text
PS C:\Lab> .\Test-LabReplicationHealth.ps1   (excerpt)
=== DC site placement ===
DC       IPv4        Site SubnetSite Consistent
--       ----        ---- ---------- ----------
DC01     10.0.100.10 HQ   HQ               True
DC02     10.0.100.11 HQ   HQ               True
BR1-DC01 10.1.100.10 BR1  BR1              True

=== SYSVOL (DFSR) ===
DC       State  Healthy
--       -----  -------
DC01     Normal    True
DC02     Normal    True
BR1-DC01 Normal    True
```

## 11. Troubleshooting Scenarios

**Fault A — Replication blocked by a firewall rule**

- *Break it:* on BR1-DC01
  `New-NetFirewallRule -DisplayName 'LAB-FAULT Block RPC from HQ' -Direction Inbound -Protocol TCP -LocalPort RPCEPMap, RPC -RemoteAddress 10.0.100.0/24 -Action Block`.
  Create a user on BR1-DC01 (`New-ADUser -Name brtest -Server BR1-DC01`) and force HQ to pull it (`repadmin /replicate DC01 BR1-DC01 DC=corp,DC=example,DC=com`).
- *Symptoms:* HQ → BR1 pull (BR1 pulling from DC01) still works because BR1 initiates outbound, but `repadmin /showrepl DC01` shows inbound from BR1-DC01 failing with **1722 The RPC server is unavailable** (or 1753); objects created on BR1-DC01 never reach HQ; `repadmin /replsummary` lists BR1-DC01 as source with fails; Directory Service event 1311/1865 on the ISTG.
- *Diagnose:* `Test-NetConnection BR1-DC01 -Port 135` from DC01 fails; `Get-NetFirewallRule -DisplayName 'LAB-FAULT*'` on BR1-DC01; `portqry -n BR1-DC01 -e 135` if available.
- *Root cause:* AD replication uses RPC: TCP 135 endpoint mapper then a dynamic port (49152–65535). Both were blocked inbound from HQ.
- *Fix:* `Remove-NetFirewallRule -DisplayName 'LAB-FAULT Block RPC from HQ'`; `repadmin /syncall BR1-DC01 /AdeP`. In production, document required ports or restrict NTDS to a static port (`HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Parameters\TCP/IP Port`) and open only that.

**Fault B — Branch subnet missing**

- *Break it:* `Remove-ADReplicationSubnet -Identity 10.1.100.0/24 -Confirm:$false`.
- *Symptoms:* a client or member server in 10.1.100.0/24 runs `nltest /dsgetsite` → `HQ` or error, and authenticates against DC01/DC02 across the WAN (`nltest /dsgetdc:corp.example.com` shows `Dc Site Name: HQ`); DC01's `netlogon.log` and event **5807** list "clients … not in any site"; `Test-LabReplicationHealth.ps1` shows BR1-DC01 `SubnetSite <no subnet>` / `Consistent False`.
- *Diagnose:* `Get-ADReplicationSubnet -Filter *`; `Select-String 'NO_CLIENT_SITE' C:\Windows\debug\netlogon.log` on the DCs.
- *Root cause:* site membership of clients is determined only by subnet objects; the DC's own site is fixed by its server object, so BR1-DC01 stays in BR1 but nobody is steered to it.
- *Fix:* re-run `.\New-LabSiteTopology.ps1` (re-creates the subnet); `nltest /dsgetsite` after a Netlogon restart on the client.

**Fault C — Old FSMO holder returns after seizure**

- *Break it:* after Task 5, start the "destroyed" DC02 again.
- *Symptoms:* `netdom query fsmo` from DC02 still shows itself as PDC/RID; replication with DC02 fails or produces conflicting RID pools; event 2091/2092 (role ownership not confirmed).
- *Diagnose:* compare `netdom query fsmo /server:DC01` and `/server:DC02`; `repadmin /showrepl DC02`.
- *Root cause:* the seized role holder has a stale database and still believes it owns the roles.
- *Fix:* disconnect DC02 immediately, `Uninstall-ADDSDomainController -ForceRemoval -DemoteOperationMasterRole`, complete metadata cleanup, rebuild. This is why seizure is only for permanently lost DCs.

## 12. Final Solution

Sites HQ (10.0.100.0/24: DC01, DC02) and BR1 (10.1.100.0/24: BR1-DC01) joined by
site link HQ-BR1 (cost 100, 15 min); RTR01 routes between segments; BR1-DC01 is a
GC/DNS DC in BR1; FSMO roles transferred to DC02 and (after the simulated loss)
seized back to DC01 with metadata cleanup; the PDC emulator syncs time from
10.0.100.1 and all other DCs use the domain hierarchy; replication and DFSR
healthy. Scripts:
[Initialize-LabRouter.ps1](scripts/Initialize-LabRouter.ps1) ·
[New-LabSiteTopology.ps1](scripts/New-LabSiteTopology.ps1) ·
[Move-LabFsmoRole.ps1](scripts/Move-LabFsmoRole.ps1) ·
[Set-LabPdcTimeSource.ps1](scripts/Set-LabPdcTimeSource.ps1) ·
[Test-LabReplicationHealth.ps1](scripts/Test-LabReplicationHealth.ps1).

## 13. Lessons Learned

- Define every client subnet; missing subnets silently send branch logons across the WAN.
- AD replication needs RPC endpoint mapper plus dynamic ports between all DCs that replicate.
- Transfer whenever possible; seize only when the holder is gone for good — and never bring it back.
- The time source follows the PDC emulator role; update NTP config whenever you move it.
- Check SYSVOL (DFSR) as well as AD replication: GPOs need both.
- Never restore DCs from snapshots on platforms without VM-GenerationID (USN rollback).

> **ملاحظة:** نقل الدور (Transfer) آمن والخادم متصل، أما الاستيلاء (Seize) فيُستخدم فقط عند فقدان الخادم نهائياً، ولا يجوز إعادة الخادم القديم بعده.

## 14. Cleanup and Reset

Labs 02-04-02 and 02-04-03 extend this topology (site HQ, site BR1, RTR01, BR1-DC01). Clean up only when the
module is finished, or take a checkpoint of **all** DCs together.

**Demote and remove the branch (keeps the HQ forest):**

```powershell
# BR1-DC01
Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'Local admin password') -WhatIf
Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'Local admin password')
# DC01 - put the roles back on DC01 (transfer, DC02 must be online) and remove site objects
Move-ADDirectoryServerOperationMasterRole -Identity DC01 -OperationMasterRole 0,1,2,3,4 -Confirm:$false
Remove-ADReplicationSiteLink HQ-BR1 -Confirm:$false
Remove-ADReplicationSubnet '10.1.100.0/24' -Confirm:$false
Remove-ADReplicationSite BR1 -Confirm:$false
```

If DC02's roles were seized in Task 5, DC02 must be rebuilt (see [Lab 02-01-03](../../../01-adds-deployment/labs/win-lab-02-01-03-dc-failure-metadata-cleanup/README.md)),
not simply restarted. Revert the PDC time configuration with `w32tm /config /syncfromflags:domhier /update` on any
DC that is no longer PDC. Remove the firewall rule from Fault A if still present. Shut down RTR01 and restore the
host NAT as gateway 10.0.100.1. Alternatively revert **all** DCs together to the checkpoint taken before Task 1.
In GNS3 delete the project.
