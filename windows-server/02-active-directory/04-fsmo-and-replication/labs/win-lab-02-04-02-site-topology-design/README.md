# Lab 02-04-02 — Hub-and-Spoke Site Topology: Link Costs, Schedules, Change Notification, Bridgeheads and KCC

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-04-02-site-topology-design` |
| Track / Module | Windows Server — [02-04 FSMO and Replication](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), topology from Lab 02-04, three private vSwitches; not CML-Free compatible |
| Exam mapping | AZ-802 — deploy DCs, configure and manage AD DS sites and replication; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Translate a WAN diagram into **sites, subnets and site links** with costs that express preference.
- Control *when* and *how fast* inter-site replication happens: **interval**, **schedule** and **change notification**.
- Decide whether **site link transitivity** ("Bridge all site links") fits the network and build an explicit **site link bridge**.
- Set and verify **preferred bridgehead servers**, and understand the risk if a preferred bridgehead fails.
- Identify the **ISTG**, read KCC-generated **connection objects**, and trigger the KCC with `repadmin /kcc`.

## 2. Scenario

Corp adds Branch 2 (BR2), reached over a slow, expensive link that is saturated by video conferencing during the
day. BR1 has a fast 1 Gbit/s link to HQ, and there is a low-bandwidth backup circuit between BR1 and BR2. Rules from
the network team: BR1 must see changes from HQ within seconds; BR2 may replicate only at night; traffic between
BR1 and BR2 is allowed only through HQ unless HQ is unreachable; only DC01 in HQ talks to the branches.
Lab 02-04 already created sites HQ and BR1 and DC BR1-DC01.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01, DC02 | HQ DCs (DC01 preferred bridgehead) | Windows Server 2025 (from Lab 02-01) | 2 / 2–4 GB | 2 |
| BR1-DC01 | BR1 DC/DNS/GC | Windows Server 2025 Server Core (from Lab 02-04) | 2 / 2 GB | 1 |
| BR2-DC01 | BR2 writable DC/DNS/GC (new) | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| RTR01 | Router with NICs HQ, BR1, BR2 | Windows Server 2025 Server Core, IP forwarding | 1 / 1 GB | 1 |
| LAB-SW, BR1-SW, BR2-SW | Segments | Hyper-V private switches | — | 3 |

Eight nodes, about 12 GB RAM. Evaluation media is sufficient. **Not CML-Free compatible** (no Windows images in
CML; node count). BR2-DC01 uses 10.2.100.11 so it does not collide with BR2-RODC01 (10.2.100.10) from Lab 02-01-02
if you combine both labs.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["Site HQ — LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>preferred bridgehead"]
        DC02["DC02 10.0.100.11"]
    end
    subgraph BR1["Site BR1 — BR1-SW 10.1.100.0/24"]
        B1["BR1-DC01 10.1.100.10"]
    end
    subgraph BR2["Site BR2 — BR2-SW 10.2.100.0/24"]
        B2["BR2-DC01 10.2.100.11"]
    end
    RTR01["RTR01<br/>HQ 10.0.100.1 · BR1 10.1.100.1 · BR2 10.2.100.1"]
    DC01 --- RTR01
    DC02 --- RTR01
    RTR01 --- B1
    RTR01 --- B2
    DC01 -. "HQ-BR1 cost 100, 15 min, notify" .- B1
    DC01 -. "HQ-BR2 cost 200, 60 min, 18:00-07:00" .- B2
    B1 -. "BR1-BR2 cost 500, 180 min (backup)" .- B2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | AD site |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | HQ |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | HQ |
| BR1-DC01 | Ethernet | 10.1.100.10/24 | 10.1.100.1 | 10.0.100.10, 127.0.0.1 | BR1 |
| BR2-DC01 | Ethernet | 10.2.100.11/24 | 10.2.100.1 | during promotion 10.0.100.10; then 10.0.100.10, 127.0.0.1 | BR2 |
| RTR01 | HQ / BR1 / BR2 | 10.0.100.1 / 10.1.100.1 / 10.2.100.1 (/24) | — | 10.0.100.10 | — |

## 6. VLAN Table

No 802.1Q VLANs — one private virtual switch per site segment: `LAB-SW` (HQ), `BR1-SW` (BR1), `BR2-SW` (BR2); RTR01
has one NIC in each.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Set-LabSiteTopologyDesign.ps1](scripts/Set-LabSiteTopologyDesign.ps1) | DC01 | Site BR2, three site links, schedule, change notification, transitivity off + bridge, preferred bridgeheads (`-WhatIf`) |
| [scripts/Get-LabReplicationTopology.ps1](scripts/Get-LabReplicationTopology.ps1) | any DC | Read-only report: sites/ISTG/bridgeheads, links, transport, connection objects |

## 8. Implementation Steps

**Task 1 — Router and BR2 segment (RTR01)**

```powershell
Rename-NetAdapter -Name 'Ethernet 3' -NewName BR2          # check MAC first: Get-NetAdapter
New-NetIPAddress -InterfaceAlias BR2 -IPAddress 10.2.100.1 -PrefixLength 24
Set-NetIPInterface -InterfaceAlias HQ, BR1, BR2 -Forwarding Enabled
```

**Task 2 — Baseline report (DC01)**

```powershell
.\Get-LabReplicationTopology.ps1 | Format-Table -AutoSize -Wrap | Out-File C:\Lab\topology-before.txt
```

**Task 3 — Apply the design and promote BR2-DC01**

```powershell
.\Set-LabSiteTopologyDesign.ps1 -WhatIf
.\Set-LabSiteTopologyDesign.ps1 -RemoveDefaultLink
```

Promote BR2-DC01 (static IP first, DNS 10.0.100.10). Because subnet 10.2.100.0/24 exists, the wizard places it in BR2:

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSDomainController -DomainName corp.example.com -SiteName BR2 -InstallDns -Credential (Get-Credential CORP\Administrator) `
    -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM') -WhatIf
Install-ADDSDomainController -DomainName corp.example.com -SiteName BR2 -InstallDns -Credential (Get-Credential CORP\Administrator) `
    -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM')
```

Then rerun `.\Set-LabSiteTopologyDesign.ps1` so BR2-DC01 becomes BR2's preferred bridgehead.

**Task 4 — Let the KCC rebuild connections**

```powershell
repadmin /kcc * /async          # every DC recalculates; the ISTG of each site builds inter-site connections
Start-Sleep -Seconds 60
.\Get-LabReplicationTopology.ps1 | Format-Table -AutoSize -Wrap
repadmin /showconn DC01
```

Expected: intra-site ring DC01 ↔ DC02 in HQ; inter-site connections only between bridgeheads DC01 ↔ BR1-DC01 and
DC01 ↔ BR2-DC01; no BR1-DC01 ↔ BR2-DC01 connection while HQ is reachable (cost 100+200 = 300 < 500 via the bridge).

**Task 5 — Prove the timing rules**

```powershell
# HQ -> BR1 with change notification: seconds
New-ADUser -Name notify-test -Server DC01; Start-Sleep 30
Get-ADUser notify-test -Server BR1-DC01            # found
# HQ -> BR2 during the closed window: not replicated until 18:00
New-ADUser -Name schedule-test -Server DC01
repadmin /showrepl BR2-DC01 | Select-String -Context 0,3 'HQ\\DC01'
repadmin /replicate BR2-DC01 DC01 'DC=corp,DC=example,DC=com'   # manual replication ignores the schedule
```

**Task 6 — Failover of the bridgehead**

Shut down DC01. Within the KCC failover period the ISTGs notice the preferred bridgehead is gone. Because DC01 is the
*only* preferred bridgehead in HQ, the KCC will **not** pick DC02 automatically — branches stop replicating with HQ.
Observe with `repadmin /showrepl BR1-DC01` (errors 1722/8524 for DC01), then fix the design: add DC02 as a second
preferred bridgehead (`Set-ADObject <DC02 server DN> -Add @{bridgeheadTransportList = <IP transport DN>}`) or clear
preferences entirely. Start DC01 again.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADReplicationSiteLink -Filter * \| ft Name, Cost, ReplicationFrequencyInMinutes` | Costs and intervals as designed |
| `.\Get-LabReplicationTopology.ps1 \| ? Section -eq Transport` | `Bridge all site links: False` |
| `.\Get-LabReplicationTopology.ps1 \| ? Section -eq Connection` | Inter-site connections only between bridgeheads; all KCC-generated |
| `Get-ADReplicationSite BR2 -Properties InterSiteTopologyGenerator` | ISTG of BR2 is BR2-DC01 |
| `repadmin /showrepl BR1-DC01` | Inbound from DC01 only, success |
| `Get-ADReplicationSiteLink HQ-BR2 -Properties ReplicationSchedule` | Schedule present (open 18:00–07:00) |

## 10. Expected Output

Representative output after Task 4:

```text
Section    Name               Detail
-------    ----               ------
Site       HQ                 DCs: DC01,DC02; ISTG: DC01; preferred bridgeheads: DC01
Site       BR1                DCs: BR1-DC01; ISTG: BR1-DC01; preferred bridgeheads: BR1-DC01
Site       BR2                DCs: BR2-DC01; ISTG: BR2-DC01; preferred bridgeheads: BR2-DC01
SiteLink   HQ-BR1             cost 100, every 15 min, notify True, sites HQ,BR1
SiteLink   HQ-BR2             cost 200, every 60 min, notify False, sites HQ,BR2
SiteLink   BR1-BR2            cost 500, every 180 min, notify False, sites BR1,BR2
Transport  IP                 Bridge all site links: False
Connection DC02 -> DC01       intra-site HQ; KCC-generated
Connection DC01 -> DC02       intra-site HQ; KCC-generated
Connection BR1-DC01 -> DC01   inter-site BR1->HQ; KCC-generated
Connection BR2-DC01 -> DC01   inter-site BR2->HQ; KCC-generated
Connection DC01 -> BR1-DC01   inter-site HQ->BR1; KCC-generated
Connection DC01 -> BR2-DC01   inter-site HQ->BR2; KCC-generated
```

## 11. Troubleshooting Scenarios

**Fault A — BR2-DC01 lands in the wrong site**

- *Break it:* promote BR2-DC01 before creating subnet 10.2.100.0/24 and without `-SiteName`.
- *Symptoms:* BR2-DC01 appears under HQ (or the site of the DC it promoted from); BR2 clients authenticate across the WAN.
- *Diagnose:* `Get-ADDomainController BR2-DC01 | Select Site`; `nltest /dsgetsite` on BR2-DC01.
- *Root cause:* the site of a new DC is chosen from subnet objects at promotion time and not re-evaluated later.
- *Fix:* create the subnet, then `Move-ADDirectoryServer -Identity BR2-DC01 -Site BR2`, `repadmin /kcc`.

**Fault B — Spoke-to-spoke connection appears**

- *Break it:* delete site link bridge HQ-BRIDGE, keep transitivity disabled.
- *Symptoms:* the KCC creates BR1-DC01 ↔ BR2-DC01 connections over the backup circuit; or BR2 only replicates via BR1.
- *Diagnose:* `.\Get-LabReplicationTopology.ps1 | ? Section -eq Connection`; `repadmin /showconn BR2-DC01`.
- *Root cause:* with transitivity off, two sites that do not share a site link (BR1 and BR2 via HQ) are only "connected" through an explicit bridge; otherwise the only direct path is BR1-BR2.
- *Fix:* recreate the bridge (or re-enable "Bridge all site links" if the network is fully routed), `repadmin /kcc`.

**Fault C — HQ to BR1 changes take 15 minutes again**

- *Break it:* `Set-ADReplicationSiteLink HQ-BR1 -Replace @{options = 0}`.
- *Symptoms:* new objects on DC01 appear on BR1-DC01 only at the next 15-minute interval.
- *Diagnose:* `Get-ADReplicationSiteLink HQ-BR1 -Properties options`; time a test change.
- *Root cause:* inter-site replication is schedule-driven unless change notification (options bit 0x1) is set on the link (or on the connection object).
- *Fix:* set `options = 1` again; enable notification only on links with spare bandwidth.

## 12. Final Solution

Sites HQ (10.0.100.0/24), BR1 (10.1.100.0/24) and BR2 (10.2.100.0/24) are connected by HQ-BR1 (100, 15 min,
change notification), HQ-BR2 (200, 60 min, open 18:00–07:00) and BR1-BR2 (500, backup). Site link transitivity is
off with bridge HQ-BRIDGE linking the two hub links; DC01, BR1-DC01 and BR2-DC01 are preferred bridgeheads (with
the lesson from Task 6 that HQ needs two). The KCC/ISTG-generated connections match the design. Scripts:
[Set-LabSiteTopologyDesign.ps1](scripts/Set-LabSiteTopologyDesign.ps1) ·
[Get-LabReplicationTopology.ps1](scripts/Get-LabReplicationTopology.ps1).

## 13. Lessons Learned

- Cost expresses preference, the interval and schedule express timing, notification removes the interval delay.
- Leave connection objects to the KCC; change site links, not connections.
- Preferred bridgeheads are a single point of failure unless you designate at least two per site (or none).
- Disabling transitivity only makes sense when the IP network itself is not fully routed; then bridges are mandatory.
- Every DC is placed into a site by subnet at promotion; create subnets first.

> **ملاحظة:** التكلفة تحدد المسار المفضل، والجدول الزمني يحدد وقت النسخ، والإشعار بالتغيير يلغي التأخير بين المواقع.

### References

- Active Directory replication concepts: <https://learn.microsoft.com/windows-server/identity/ad-ds/get-started/replication/active-directory-replication-concepts>
- Set-ADReplicationSiteLink: <https://learn.microsoft.com/powershell/module/activedirectory/set-adreplicationsitelink>

## 14. Cleanup and Reset

```powershell
# BR2-DC01: demote
Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'Local admin password')
# DC01: undo the design
Get-ADUser -Filter "Name -like '*-test'" | Remove-ADUser -Confirm:$false
Remove-ADReplicationSiteLinkBridge HQ-BRIDGE -Confirm:$false
Remove-ADReplicationSiteLink HQ-BR2 -Confirm:$false; Remove-ADReplicationSiteLink BR1-BR2 -Confirm:$false
Set-ADReplicationSiteLink HQ-BR1 -Cost 100 -ReplicationFrequencyInMinutes 15 -Replace @{ options = 0 }
Remove-ADReplicationSubnet '10.2.100.0/24' -Confirm:$false; Remove-ADReplicationSite BR2 -Confirm:$false
$ip = "CN=IP,CN=Inter-Site Transports,CN=Sites,$((Get-ADRootDSE).configurationNamingContext)"
Set-ADObject $ip -Replace @{ options = ([int](Get-ADObject $ip -Properties options).options -band (-bnot 2)) }
Get-ADObject -SearchBase "CN=Sites,$((Get-ADRootDSE).configurationNamingContext)" -LDAPFilter '(bridgeheadTransportList=*)' |
    Set-ADObject -Clear bridgeheadTransportList
repadmin /kcc *
```

Remove the BR2 NIC from RTR01. Alternatively revert **all** DCs together to the checkpoint taken before Task 3.
In GNS3 delete the project.
