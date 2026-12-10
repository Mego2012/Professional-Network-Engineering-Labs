# Lab 02-05 — Cross-Forest DNS, Forest Trust with Selective Authentication and DNS Scavenging

**Scope:** Modern — Windows Server 2022/2025 AD DS and DNS; maps to AZ-802. Legacy MCSA mapping: 70-742 (trusts), 70-741 (DNS).

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-05-forest-trust-dns` |
| Track / Module | Windows Server — [02-05 Trusts and DNS Integration](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), forest from Lab 02-01 plus a second forest, one private vSwitch (Hyper-V/VMware/VirtualBox or GNS3); not CML-Free compatible |
| Exam mapping | AZ-802 — forest trusts, Windows Server DNS; legacy 70-742 / 70-741 |
| Validation status | Static review — scripts parsed and analysed with PSScriptAnalyzer, not executed on a hypervisor |

## 1. Objective

- Build a second forest `lab.example.net` (NetBIOS `LAB`) as a business partner.
- Configure AD-integrated, forest-replicated conditional forwarders in both directions and verify cross-forest SRV resolution.
- Create a two-way forest trust, enable selective authentication on the CORP side and confirm SID filtering is on.
- Allow partner engineers to authenticate only to SRV01 and access a share there.
- Verify local DC locator records and enable aging/scavenging on `corp.example.com` safely.

## 2. Scenario

Corp is collaborating with engineering partner *Lab*, which runs its own forest.
Partner engineers need access to one share on SRV01 — and nothing else. Lab
staff must not even be able to authenticate to other Corp servers. Corp
administrators also noticed stale DNS records from re-imaged lab PCs and want
aging/scavenging configured. Prerequisites: forest `corp.example.com` with DC01/DC02
([Lab 02-01](../../../01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md))
and SRV01 as a member server.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01, DC02 | CORP DCs/DNS | Windows Server 2025 | 2 |
| SRV01 | CORP member, file share `Partner` | Windows Server 2025 Server Core | 1 |
| LABDC01 | Partner forest root DC/DNS | Windows Server 2025 (2 vCPU / 2 GB) | 1 |
| LAB-SW | Virtual switch | Hyper-V internal vSwitch | 1 |

Both forests share one segment to keep the lab small; in production they would be
connected by routed/VPN links with firewalls permitting the trust ports
(53, 88, 135 + RPC dynamic, 389, 445, 464, 3268).

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW 10.0.100.0/24"]
    end
    subgraph CORP["Forest corp.example.com (CORP) — resources"]
        DC01["DC01 10.0.100.10"]
        DC02["DC02 10.0.100.11"]
        SRV01["SRV01 10.0.100.20<br/>\\\\SRV01\\Partner"]
    end
    subgraph LABF["Forest lab.example.net (LAB) — accounts"]
        LABDC01["LABDC01 10.0.100.30<br/>GG-Partner-Engineers"]
    end
    DC01 --- SEG
    DC02 --- SEG
    SRV01 --- SEG
    LABDC01 --- SEG
    DC01 <== "two-way forest trust<br/>CORP side: selective authentication" ==> LABDC01
```

DNS resolution design:

```mermaid
flowchart LR
    C["CORP DNS (DC01, DC02)<br/>conditional forwarder lab.example.net -> 10.0.100.30<br/>scope: Forest"] <--> L["LAB DNS (LABDC01)<br/>conditional forwarder corp.example.com -> 10.0.100.10, 10.0.100.11<br/>scope: Forest"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | Domain |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | corp.example.com |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | corp.example.com |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | corp.example.com |
| LABDC01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.30, 127.0.0.1 | lab.example.net |

## 6. VLAN Table

Not applicable — single untagged segment shared by both forests. Hyper-V: all VMs on internal vSwitch `LAB-SW` (no VLAN ID); VMware: one VMnet; VirtualBox: NAT Network `LAB-SW`.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Add-LabConditionalForwarder.ps1](scripts/Add-LabConditionalForwarder.ps1) | DC01 and LABDC01 | Forest-replicated conditional forwarder + SRV test |
| [scripts/New-LabForestTrust.ps1](scripts/New-LabForestTrust.ps1) | DC01 | Forest trust (.NET API), selective authentication, verification |
| [scripts/Grant-LabAllowedToAuthenticate.ps1](scripts/Grant-LabAllowedToAuthenticate.ps1) | DC01 | *Allowed to Authenticate* on SRV01 for the partner group |
| [scripts/Set-LabDnsScavenging.ps1](scripts/Set-LabDnsScavenging.ps1) | DC01 | Zone aging, single scavenging server |
| [scripts/Test-LabTrustAndDns.ps1](scripts/Test-LabTrustAndDns.ps1) | DC01 | Read-only DNS/trust/port report |

The partner forest is built with the Lab 02-01 script
[Install-LabForest.ps1](../../../01-adds-deployment/labs/win-lab-02-01-first-domain-controller/scripts/Install-LabForest.ps1).
Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Partner forest (LABDC01)**

```powershell
New-NetIPAddress -InterfaceAlias Ethernet -IPAddress 10.0.100.30 -PrefixLength 24 -DefaultGateway 10.0.100.1
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.0.100.30, 127.0.0.1
Rename-Computer -NewName LABDC01 -Restart
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
.\Install-LabForest.ps1 -DomainName lab.example.net -NetBiosName LAB -WhatIf
.\Install-LabForest.ps1 -DomainName lab.example.net -NetBiosName LAB
# after reboot:
New-ADGroup -Name GG-Partner-Engineers -GroupScope Global -GroupCategory Security
New-ADUser -Name pengineer1 -AccountPassword (Read-Host -AsSecureString 'pengineer1 password') -Enabled $true
Add-ADGroupMember GG-Partner-Engineers -Members pengineer1
```

**Task 2 — Conditional forwarders**

```powershell
# DC01 (CORP)
.\Add-LabConditionalForwarder.ps1 -ZoneName lab.example.net -MasterServer 10.0.100.30 -WhatIf
.\Add-LabConditionalForwarder.ps1 -ZoneName lab.example.net -MasterServer 10.0.100.30
# LABDC01 (LAB)
.\Add-LabConditionalForwarder.ps1 -ZoneName corp.example.com -MasterServer 10.0.100.10, 10.0.100.11
```

Confirm on DC02 that the forwarder arrived by replication: `Get-DnsServerZone lab.example.net -ComputerName DC02`.

**Task 3 — Forest trust**

```powershell
.\New-LabForestTrust.ps1 -WhatIf
.\New-LabForestTrust.ps1 -PartnerForest lab.example.net -Direction Bidirectional   # prompts for LAB\Administrator
```

Time on both PDC emulators must be within 5 minutes (sync LABDC01 to the same source: `w32tm /config /manualpeerlist:10.0.100.1,0x8 /syncfromflags:manual /update`).

**Task 4 — Grant access to SRV01 only**

```powershell
.\Grant-LabAllowedToAuthenticate.ps1 -ComputerName SRV01 -Trustee 'LAB\GG-Partner-Engineers' -WhatIf
.\Grant-LabAllowedToAuthenticate.ps1 -ComputerName SRV01 -Trustee 'LAB\GG-Partner-Engineers'
# On SRV01: AGDLP with a foreign principal - create DL group in CORP and nest the LAB global group
New-ADGroup -Name DL-SRV01-Partner-RW -GroupScope DomainLocal -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
Add-ADGroupMember DL-SRV01-Partner-RW -Members (Get-ADGroup GG-Partner-Engineers -Server lab.example.net)
Invoke-Command srv01.corp.example.com {
    New-Item C:\Shares\Partner -ItemType Directory -Force | Out-Null
    New-SmbShare -Name Partner -Path C:\Shares\Partner -ChangeAccess 'CORP\DL-SRV01-Partner-RW'
    icacls C:\Shares\Partner /grant 'CORP\DL-SRV01-Partner-RW:(OI)(CI)M'
}
```

(If `OU=Groups,OU=Corp` does not exist, run Lab 02-02 first or omit `-Path`.)

**Task 5 — Test as the partner**

On LABDC01 (or a LAB client) as `LAB\pengineer1`: `dir \\srv01.corp.example.com\Partner` succeeds;
`dir \\dc02.corp.example.com\NETLOGON` fails with the authentication-firewall error. Check tickets with `klist`.

**Task 6 — DNS aging and scavenging (DC01)**

```powershell
.\Set-LabDnsScavenging.ps1 -WhatIf
.\Set-LabDnsScavenging.ps1
.\Test-LabTrustAndDns.ps1        # add -SiteName HQ if you completed Lab 02-04
```

## 9. Verification

| Command | What it proves |
|---|---|
| `.\Test-LabTrustAndDns.ps1` | Forwarder present and DS-integrated on every CORP DNS DC; partner SRV resolves; local locator records exist; trust properties; ports open |
| `Get-ADTrust -Filter *` | `Direction BiDirectional`, `ForestTransitive True`, `SelectiveAuthentication True` |
| `netdom trust corp.example.com /domain:lab.example.net /verify /UserD:LAB\Administrator /PasswordD:*` | Trust verified in both directions |
| `nltest /domain_trusts /all_trusts` | `lab.example.net (NT 5) (Forest Trust) (Direct Outbound) (Direct Inbound) (Attr: foresttrans cross-org)` — *cross-org* = selective auth |
| `dsacls (Get-ADComputer SRV01).DistinguishedName \| Select-String Partner` | Allowed to Authenticate ACE |
| Partner access test (Task 5) | SRV01 allowed, other servers refused |
| `Get-DnsServerZoneAging corp.example.com` | Aging on, 7 d / 7 d, ScavengeServers 10.0.100.10 |

## 10. Expected Output

Representative output:

```text
PS C:\Lab> Get-ADTrust -Filter * | Format-List Name, Direction, ForestTransitive, SelectiveAuthentication, SIDFilteringForestAware, SIDFilteringQuarantined

Name                    : lab.example.net
Direction               : BiDirectional
ForestTransitive        : True
SelectiveAuthentication : True
SIDFilteringForestAware : False
SIDFilteringQuarantined : False
```

(`SIDFilteringForestAware False` is the secure default for forest trusts: SIDs
outside the trusted forest are filtered; `True` would mean SID history is
allowed — `/enablesidhistory:yes`.)

```text
C:\> nltest /domain_trusts /all_trusts
List of domain trusts:
    0: LAB lab.example.net (NT 5) (Forest Trust) (Direct Outbound) (Direct Inbound) ( Attr: foresttrans cross-org )
    1: CORP corp.example.com (NT 5) (Forest Tree Root) (Primary Domain) (Native)
The command completed successfully
```

```text
PS C:\Lab> .\Test-LabTrustAndDns.ps1   (excerpt)
=== Conditional forwarder on each DNS DC ===
DnsServer ZoneType  DsIntegr Masters     PartnerSRV              OK
--------- --------  -------- -------     ----------              --
DC01      Forwarder     True 10.0.100.30 labdc01.lab.example.net True
DC02      Forwarder     True 10.0.100.30 labdc01.lab.example.net True
```

```text
LAB\pengineer1> dir \\dc02.corp.example.com\NETLOGON
dir : The computer you are signing into is protected by an authentication firewall. The specified account is not
allowed to authenticate to the computer.
```

## 11. Troubleshooting Scenarios

**Fault A — Conditional forwarder stored on one DC only**

- *Break it:* on DC01 remove the forwarder (`Remove-DnsServerZone lab.example.net -Force`) and recreate it **without** AD storage: `Add-DnsServerConditionalForwarderZone -Name lab.example.net -MasterServers 10.0.100.30` (no `-ReplicationScope`).
- *Symptoms:* clients and servers using DC02 as DNS cannot resolve `lab.example.net`; trust validation or partner access fails intermittently depending on which DC answers; `Test-LabTrustAndDns.ps1` shows DC02 `ZoneType` empty, `OK False`, DC01 `DsIntegr False`.
- *Diagnose:* `Get-DnsServerZone lab.example.net -ComputerName DC02`; `Resolve-DnsName _ldap._tcp.dc._msdcs.lab.example.net -Server 10.0.100.11`.
- *Root cause:* a file-backed conditional forwarder exists only on the server where it was created.
- *Fix:* remove it and re-run `.\Add-LabConditionalForwarder.ps1 -ZoneName lab.example.net -MasterServer 10.0.100.30` (forest scope).

**Fault B — Selective authentication without Allowed to Authenticate**

- *Break it:* `.\Grant-LabAllowedToAuthenticate.ps1 -ComputerName SRV01 -Trustee 'LAB\GG-Partner-Engineers' -Revoke`.
- *Symptoms:* `LAB\pengineer1` gets "protected by an authentication firewall" also on SRV01 even though share and NTFS permissions are correct; Security log on DC01/DC02 shows event **4625/4768/4769** failures with status `0x13`/`0xC0000413` (authentication firewall).
- *Diagnose:* `Get-ADTrust lab.example.net | Select SelectiveAuthentication` → True; `dsacls` on the SRV01 computer object has no ACE for the partner group.
- *Root cause:* with selective authentication, the resource forest DC refuses service tickets for computers on which the trusted principal lacks the *Allowed to Authenticate* control-access right.
- *Fix:* re-grant with `Grant-LabAllowedToAuthenticate.ps1`; the user may need `klist purge` and a new logon.

**Fault C — Partner master server IP wrong**

- *Break it:* `Set-DnsServerConditionalForwarderZone -Name lab.example.net -MasterServers 10.0.100.31`.
- *Symptoms:* `Resolve-DnsName lab.example.net` times out (*DNS name does not exist* / *operation timed out*); `New-LabForestTrust.ps1` stops at the SRV pre-check; existing trust shows `nltest /sc_verify:lab.example.net` failing with `ERROR_NO_LOGON_SERVERS`.
- *Diagnose:* `Get-DnsServerZone lab.example.net | Select MasterServers`; `Resolve-DnsName lab.example.net -Server 10.0.100.30` (works directly).
- *Fix:* `.\Add-LabConditionalForwarder.ps1 -ZoneName lab.example.net -MasterServer 10.0.100.30` (updates masters).

## 12. Final Solution

Forest `lab.example.net` on LABDC01 (10.0.100.30); forest-replicated conditional
forwarders in both forests; two-way forest trust with selective authentication on
the CORP side and SID filtering at its default; `LAB\GG-Partner-Engineers`
nested in `CORP\DL-SRV01-Partner-RW` with *Allowed to Authenticate* only on SRV01
and Modify on `\\SRV01\Partner`; aging 7/7 days on `corp.example.com` with DC01 as
the single scavenger. Scripts:
[Add-LabConditionalForwarder.ps1](scripts/Add-LabConditionalForwarder.ps1) ·
[New-LabForestTrust.ps1](scripts/New-LabForestTrust.ps1) ·
[Grant-LabAllowedToAuthenticate.ps1](scripts/Grant-LabAllowedToAuthenticate.ps1) ·
[Set-LabDnsScavenging.ps1](scripts/Set-LabDnsScavenging.ps1) ·
[Test-LabTrustAndDns.ps1](scripts/Test-LabTrustAndDns.ps1).

## 13. Lessons Learned

- Every trust starts with DNS: store conditional forwarders in AD with forest scope.
- Trust direction is opposite to access direction; a trust authenticates, ACLs authorise.
- Use selective authentication for partners and grant *Allowed to Authenticate* per server.
- Keep SID filtering on except during a controlled migration window.
- Foreign principals belong in domain local groups (AGDLP across forests).
- Enable scavenging on one server only, after aging has been on for at least no-refresh + refresh.

> **ملاحظة:** الثقة تسمح بالمصادقة فقط؛ أما الوصول للموارد فيحتاج منح الصلاحيات لمجموعات الطرف الآخر داخل مجموعات Domain Local.

## 14. Cleanup and Reset

Lab 02-05-03 reuses this two-forest topology for its fault exercise — clean up only when you are finished, or take a
checkpoint of DC01, DC02, SRV01 and LABDC01 together.

**Remove the partner access and the trust (DC01, Enterprise Admin of CORP):**

```powershell
# remove the Allowed to Authenticate ACE while the LAB group name can still be resolved
dsacls (Get-ADComputer SRV01).DistinguishedName /R 'LAB\GG-Partner-Engineers'
Invoke-Command srv01.corp.example.com {
    Remove-SmbShare -Name Partner -Force
    Remove-Item C:\Shares\Partner -Recurse -Force
}
Remove-ADGroup DL-SRV01-Partner-RW -Confirm:$false
# remove both sides of the forest trust (prompts for both passwords)
netdom trust corp.example.com /domain:lab.example.net /remove /twoway /userD:LAB\Administrator /passwordD:* /userO:CORP\Administrator /passwordO:*
Get-ADTrust -Filter * | Format-Table Name, Direction, ForestTransitive   # expect no lab.example.net entry
```

**Remove the conditional forwarders:**

```powershell
Remove-DnsServerZone -Name lab.example.net -Force          # DC01 - forest-replicated, disappears from DC02 too
Invoke-Command labdc01.lab.example.net -Credential (Get-Credential LAB\Administrator) {
    Remove-DnsServerZone -Name corp.example.com -Force
}
```

**Revert DNS aging/scavenging (DC01):**

```powershell
Set-DnsServerZoneAging -Name corp.example.com -Aging $false
Set-DnsServerScavenging -ComputerName DC01 -ScavengingState $false
Get-DnsServerScavenging | Select-Object ScavengingState, ScavengingInterval
```

Records that were already scavenged are not restored — dynamic clients re-register (`ipconfig /registerdns`), static
records must be re-created. Finally shut down and delete LABDC01 (or revert it to its pre-lab checkpoint), or revert
all four VMs to the checkpoint taken before Task 1. In GNS3 delete the project.
