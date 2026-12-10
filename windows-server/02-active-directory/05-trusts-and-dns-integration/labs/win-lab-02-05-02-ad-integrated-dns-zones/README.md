# Lab 02-05-02 — AD-Integrated DNS Zones: Replication Scopes, Application Partition, Records, Delegation and Stub Zone

**Scope:** Modern — Windows Server 2022/2025 DNS integrated with AD DS; maps to AZ-802. Legacy MCSA mapping: 70-741.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-05-02-ad-integrated-dns-zones` |
| Track / Module | Windows Server — [02-05 Trusts and DNS Integration](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 100 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Windows 11 Enterprise evaluation (90 days), forest from Lab 02-01, one private vSwitch; not CML-Free compatible |
| Exam mapping | AZ-802 — integrate DNS with AD DS, create and manage zones and records; legacy 70-741 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Explain where AD-integrated zones live: `DomainDnsZones`, `ForestDnsZones`, the legacy domain partition and custom application partitions, and which DCs receive each **replication scope**.
- Create a **reverse lookup zone** with replication scope *Forest* and **secure dynamic updates** only.
- Create a **custom application directory partition**, enlist a second DC and store a zone in it.
- Create and verify static **A, PTR, CNAME, TXT and MX** records; know the difference from dynamically registered records.
- **Delegate** a sub-domain (`apps.corp.example.com`) to a non-DC DNS server with a correct glue record.
- Build an AD-integrated **stub zone** and compare it with a conditional forwarder (used in Lab 02-05).

## 2. Scenario

Corp's DNS has grown organically: the reverse zone was never created, application teams want to run their own
`apps` sub-domain on SRV01, the monitoring team wants a zone that only replicates to the HQ DCs, and the domain
`partner.example.org` of a supplier must be resolvable without hard-coding its name server IPs in a forwarder.
You lay out the zones correctly before the forest trust project (Lab 02-05) starts. Prerequisites: forest
`corp.example.com` with DC01 and DC02 ([Lab 02-01](../../../01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md)).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01, DC02 | CORP DCs with AD-integrated DNS | Windows Server 2025 (from Lab 02-01) | 2 / 2–4 GB | 2 |
| SRV01 | CORP member with DNS Server role, file-backed zones | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| CL01 | CORP member client for tests | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Segment | Hyper-V private virtual switch | — | 1 |

Evaluation media is enough (Windows Server 180 days, Windows 11 Enterprise 90 days). The same four VMs run on
VMware Workstation, VirtualBox or GNS3 QEMU Windows templates. **Not CML-Free compatible** — CML ships no Windows images.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>corp.example.com, 100.0.10.in-addr.arpa,<br/>infra (custom partition), stub partner.example.org"]
        DC02["DC02 10.0.100.11<br/>same AD-integrated zones"]
        SRV01["SRV01 10.0.100.20<br/>file-backed: apps.corp.example.com,<br/>partner.example.org"]
        CL01["CL01 10.0.100.50<br/>Windows 11"]
    end
    DC01 -- "port1" --- SW(("LAB-SW"))
    DC02 -- "port2" --- SW
    SRV01 -- "port3" --- SW
    CL01 -- "port4" --- SW
    DC01 -. "delegation apps -> srv01 (glue 10.0.100.20)" .-> SRV01
    DC01 -. "stub zone: SOA/NS/glue transfer" .-> SRV01
```

Where each zone is stored:

| Zone | Type | Storage / scope | Replicates to |
|---|---|---|---|
| `corp.example.com` | Primary, AD-integrated | `DC=DomainDnsZones` (scope Domain) | all DNS servers on DCs of the domain |
| `_msdcs.corp.example.com` | Primary, AD-integrated | `DC=ForestDnsZones` (scope Forest) | all DNS servers on DCs of the forest |
| `100.0.10.in-addr.arpa` | Primary, AD-integrated | `DC=ForestDnsZones` (scope Forest) | all DNS servers on DCs of the forest |
| `infra.corp.example.com` | Primary, AD-integrated | `DC=hq.dns.corp.example.com` (scope Custom) | only DCs enlisted in the partition (DC01, DC02) |
| `partner.example.org` (DC01/DC02) | Stub, AD-integrated | `DC=DomainDnsZones` (scope Domain) | all DNS servers on DCs of the domain |
| `apps.corp.example.com`, `partner.example.org` (SRV01) | Primary, file-backed | `%SystemRoot%\System32\dns\*.dns` | zone transfer only |

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 |

Gateway 10.0.100.1 is the host NAT from Lab 02-01 and is not needed for this lab.

## 6. VLAN Table

No 802.1Q VLANs — all VMs attach untagged to the private virtual switch `LAB-SW` (VMware: one VMnet; VirtualBox:
internal network `LAB-SW`; GNS3: one Ethernet switch node).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Install-LabDelegatedDns.ps1](scripts/Install-LabDelegatedDns.ps1) | SRV01 | DNS role, forwarders, file-backed zones `apps.corp.example.com` and `partner.example.org`, transfer ACL |
| [scripts/New-LabDnsZoneLayout.ps1](scripts/New-LabDnsZoneLayout.ps1) | DC01 | Reverse zone, custom partition + zone, static records, delegation, stub zone (`-Step`, `-WhatIf`) |
| [scripts/Test-LabDnsResolution.ps1](scripts/Test-LabDnsResolution.ps1) | CL01 | Read-only: every test name against DC01 and DC02 |

Topology metadata: [lab.yaml](lab.yaml). Copy the scripts to `C:\Lab` on each machine (or run them from a share).

## 8. Implementation Steps

Take a checkpoint of DC01, DC02, SRV01 and CL01 before Task 1.

**Task 1 — Inspect the AD DNS partitions (DC01)**

```powershell
Get-DnsServerDirectoryPartition | Format-Table DirectoryPartitionName, State, Flags, ZoneCount
Get-DnsServerZone | Format-Table ZoneName, ZoneType, IsDsIntegrated, ReplicationScope, DirectoryPartitionName
dnscmd /enumdirectorypartitions
# the partitions are naming contexts of their own:
Get-ADObject -SearchBase (Get-ADRootDSE).configurationNamingContext -LDAPFilter '(objectClass=crossRef)' -Properties nCName |
    Where-Object nCName -like '*DnsZones*' | Select-Object nCName
```

Note that `corp.example.com` uses scope *Domain* and `_msdcs.corp.example.com` uses scope *Forest* — every DC in
the forest needs the `_msdcs` records to locate DCs of any domain.

**Task 2 — Reverse zone with secure updates (DC01)**

```powershell
.\New-LabDnsZoneLayout.ps1 -Step Reverse -WhatIf
.\New-LabDnsZoneLayout.ps1 -Step Reverse
# clients re-register their PTR records:
Invoke-Command dc02, srv01, cl01 { ipconfig /registerdns }
Get-DnsServerResourceRecord -ZoneName 100.0.10.in-addr.arpa -RRType Ptr
```

Secure dynamic updates mean only authenticated domain members can register, and the record's ACL is owned by the
computer that created it.

**Task 3 — Custom application partition (DC01)**

```powershell
.\New-LabDnsZoneLayout.ps1 -Step Partition
Get-DnsServerDirectoryPartition -Name hq.dns.corp.example.com -ComputerName DC02 | Format-List *
repadmin /syncall DC01 DC=hq,DC=dns,DC=corp,DC=example,DC=com /AdeP
Get-DnsServerZone -Name infra.corp.example.com -ComputerName DC02
```

A custom partition lets you choose exactly which DCs hold a zone — for example only the HQ DCs, not RODCs or
branch DCs. A DC that is not enlisted does not hold a replica.

**Task 4 — SRV01 as a non-DC DNS server**

On SRV01 (Server Core, local administrator):

```powershell
.\Install-LabDelegatedDns.ps1 -WhatIf
.\Install-LabDelegatedDns.ps1
Get-DnsServerZone apps.corp.example.com, partner.example.org
Get-DnsServerResourceRecord -ZoneName partner.example.org
```

**Task 5 — Static records (DC01)**

```powershell
.\New-LabDnsZoneLayout.ps1 -Step Records
Get-DnsServerResourceRecord -ZoneName corp.example.com -Name intranet | Format-List HostName, RecordType, TimeStamp, RecordData
Get-DnsServerResourceRecord -ZoneName corp.example.com -Name cl01 | Format-List HostName, TimeStamp
```

Static records have no time stamp (`TimeStamp` empty) and are never scavenged; dynamic registrations such as `cl01`
carry a time stamp that aging uses (Lab 02-05 Task 6).

**Task 6 — Delegate apps.corp.example.com (DC01)**

```powershell
.\New-LabDnsZoneLayout.ps1 -Step Delegation
Get-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName apps
Resolve-DnsName portal.apps.corp.example.com -Server 10.0.100.11      # DC02 got the delegation by AD replication
```

The delegation is an NS record plus a glue A record inside the parent zone; because the parent is AD-integrated,
the delegation replicates to DC02 without any extra configuration.

**Task 7 — Stub zone for partner.example.org (DC01)**

```powershell
.\New-LabDnsZoneLayout.ps1 -Step Stub
Start-Sleep -Seconds 30
Get-DnsServerZone partner.example.org | Format-List ZoneName, ZoneType, IsDsIntegrated, ReplicationScope, MasterServers
Get-DnsServerResourceRecord -ZoneName partner.example.org        # only SOA, NS and glue A
```

A stub zone holds **only** SOA, NS and glue records and refreshes them from the masters itself, so if the partner
adds or changes a name server the stub follows. A conditional forwarder (Lab 02-05) only knows the IPs you typed.

**Task 8 — Test from the client (CL01)**

```powershell
.\Test-LabDnsResolution.ps1 | Format-Table -AutoSize
Resolve-DnsName www.apps.corp.example.com
Resolve-DnsName partner.example.org -Type MX
Clear-DnsClientCache
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Reverse zone scope | `Get-DnsServerZone 100.0.10.in-addr.arpa` | `IsDsIntegrated True`, `ReplicationScope Forest`, `DynamicUpdate Secure` |
| Partition enlistment | `Get-DnsServerDirectoryPartition hq.dns.corp.example.com -ComputerName DC02` | Flags include `Enlisted` |
| Custom zone on DC02 | `Get-DnsServerZone infra.corp.example.com -ComputerName DC02` | `ReplicationScope Custom` |
| Delegation | `Resolve-DnsName apps.corp.example.com -Type NS -Server 10.0.100.10` | `srv01.corp.example.com` |
| Delegated name | `Resolve-DnsName portal.apps.corp.example.com` | 10.0.100.20 |
| Stub zone contents | `Get-DnsServerResourceRecord -ZoneName partner.example.org` on DC01 | SOA, NS `srv01`/`ns1`, glue A only |
| Partner MX | `Resolve-DnsName partner.example.org -Type MX` on CL01 | `10 mail.partner.example.org` |
| Whole lab | `Test-LabDnsResolution.ps1 \| Where-Object Result -ne 'OK'` | no output |

## 10. Expected Output

Representative output (not captured from a run; details vary by build):

```text
PS C:\Lab> Get-DnsServerZone | Where-Object { -not $_.IsAutoCreated } | Format-Table ZoneName, ZoneType, IsDsIntegrated, ReplicationScope -AutoSize

ZoneName                  ZoneType IsDsIntegrated ReplicationScope
--------                  -------- -------------- ----------------
_msdcs.corp.example.com   Primary  True           Forest
100.0.10.in-addr.arpa     Primary  True           Forest
corp.example.com          Primary  True           Domain
infra.corp.example.com    Primary  True           Custom
partner.example.org       Stub     True           Domain
TrustAnchors              Primary  True           Forest
```

```text
PS C:\Lab> .\Test-LabDnsResolution.ps1 -DnsServer 10.0.100.11 | Format-Table Name, Type, Result, Answer -AutoSize

Name                                  Type  Result Answer
----                                  ----  ------ ------
intranet.corp.example.com             A     OK     10.0.100.20
files.corp.example.com                CNAME OK     srv01.corp.example.com
lab-owner.corp.example.com            TXT   OK     Owner: Infrastructure team
20.100.0.10.in-addr.arpa              PTR   OK     intranet.corp.example.com, srv01.corp.example.com
monitor.infra.corp.example.com        A     OK     10.0.100.20
apps.corp.example.com                 NS    OK     srv01.corp.example.com
portal.apps.corp.example.com          A     OK     10.0.100.20
www.apps.corp.example.com             CNAME OK     portal.apps.corp.example.com
www.partner.example.org               A     OK     10.0.100.20
partner.example.org                   MX    OK     10 mail.partner.example.org
_ldap._tcp.dc._msdcs.corp.example.com SRV   OK     dc01.corp.example.com:389, dc02.corp.example.com:389
```

## 11. Troubleshooting Scenarios

**Fault A — Lame delegation (wrong glue address)**

- *Break it (DC01):* `Remove-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName apps -Force`, then
  `Add-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName apps -NameServer srv01.corp.example.com -IPAddress 10.0.100.29`
  and `Clear-DnsServerCache -Force` on DC01 and DC02.
- *Symptoms:* `Resolve-DnsName portal.apps.corp.example.com` times out or returns *server failure*; everything
  else in `corp.example.com` resolves.
- *Diagnose:* `Resolve-DnsName portal.apps.corp.example.com -Server 10.0.100.20` works (the child zone is fine);
  `Get-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName apps` shows glue `10.0.100.29`;
  `Get-DnsServerResourceRecord -ZoneName corp.example.com -Name srv01` shows the real address 10.0.100.20.
- *Root cause:* the delegation's glue A record points to an address with no DNS server, so the parent refers queries into the void.
- *Fix:* `Set-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName apps -NameServer srv01.corp.example.com -IPAddress 10.0.100.20`
  (or remove and re-run `New-LabDnsZoneLayout.ps1 -Step Delegation`), then clear the server caches.

**Fault B — Stub zone cannot load (zone transfer refused)**

- *Break it (SRV01):* `Set-DnsServerPrimaryZone -Name partner.example.org -SecureSecondaries NoTransfer`; on DC01
  `Start-DnsServerZoneTransfer -Name partner.example.org -FullTransfer`.
- *Symptoms:* after the refresh/retry interval the stub on DC01 has no NS data or expires and `www.partner.example.org`
  stops resolving from CL01; the DNS Server event log on DC01 reports the failed transfer from 10.0.100.20.
- *Diagnose:* `Get-DnsServerZone partner.example.org` on DC01 (`IsShutdown`/`IsPaused`, no NS records in
  `Get-DnsServerResourceRecord`); on SRV01 `Get-DnsServerZone partner.example.org | Select-Object SecureSecondaries, SecondaryServers`;
  `nslookup` → `ls -d partner.example.org` from DC01 is refused.
- *Root cause:* a stub zone is loaded by a zone transfer of SOA/NS/glue — the master must allow transfers to the stub servers.
- *Fix:* rerun `Install-LabDelegatedDns.ps1` (restores `TransferToSecureServers` for 10.0.100.10/.11), then
  `Start-DnsServerZoneTransfer -Name partner.example.org -FullTransfer` on DC01.

**Fault C — DC not enlisted in the custom partition**

- *Break it (DC01):* `Unregister-DnsServerDirectoryPartition -Name hq.dns.corp.example.com -ComputerName DC02 -Force`.
- *Symptoms:* clients using DC02 as primary DNS get *name does not exist* or a failure for `monitor.infra.corp.example.com`;
  DC01 answers correctly.
- *Diagnose:* `Get-DnsServerZone -ComputerName DC02` no longer lists `infra.corp.example.com`;
  `Get-DnsServerDirectoryPartition -Name hq.dns.corp.example.com -ComputerName DC02` shows it is not enlisted;
  `Test-LabDnsResolution.ps1 -DnsServer 10.0.100.11 | Where-Object Result -ne 'OK'`.
- *Root cause:* custom-scope zones exist only on DNS servers enlisted in the partition — this is the intended
  behaviour for "HQ only" zones, so every server clients use must be enlisted or must forward/delegate to one that is.
- *Fix:* `Register-DnsServerDirectoryPartition -Name hq.dns.corp.example.com -ComputerName DC02`, then
  `repadmin /syncall DC01 DC=hq,DC=dns,DC=corp,DC=example,DC=com /AdeP`.

## 12. Final Solution

DC01 and DC02 host the AD-integrated zones `corp.example.com` (Domain), `_msdcs` and the reverse zone (Forest),
`infra.corp.example.com` in the custom partition `hq.dns.corp.example.com` (both DCs enlisted) and a domain-scoped
stub zone `partner.example.org`; `apps.corp.example.com` is delegated to SRV01 with glue 10.0.100.20; SRV01 allows
transfers of `partner.example.org` only to the CORP DNS servers; every name in `Test-LabDnsResolution.ps1` resolves
on both DCs. Scripts: [Install-LabDelegatedDns.ps1](scripts/Install-LabDelegatedDns.ps1) ·
[New-LabDnsZoneLayout.ps1](scripts/New-LabDnsZoneLayout.ps1) · [Test-LabDnsResolution.ps1](scripts/Test-LabDnsResolution.ps1).

## 13. Lessons Learned

- AD-integrated zones replicate with AD — choose the scope (Forest, Domain, Legacy, Custom) by who needs the zone.
- Use secure dynamic updates on AD-integrated zones; static records are never aged.
- A delegation is only as good as its NS and glue records; test the child server directly to separate parent from child problems.
- Stub zones follow changes to the partner's name servers; conditional forwarders need manual updates but need no zone transfer.
- Custom application partitions are an easy way to keep zones off branch DCs or RODCs — and an easy way to forget a DC.

> **ملاحظة:** المناطق المدمجة مع AD تتكرر عبر أقسام التطبيقات (DomainDnsZones و ForestDnsZones أو قسم مخصص)؛ اختر نطاق التكرار حسب من يحتاج المنطقة، وتحقق من سجل glue عند التفويض.

### References

- DNS zone replication in AD DS: <https://learn.microsoft.com/windows-server/networking/dns/zone-types>
- Add-DnsServerPrimaryZone: <https://learn.microsoft.com/powershell/module/dnsserver/add-dnsserverprimaryzone>
- Add-DnsServerDirectoryPartition: <https://learn.microsoft.com/powershell/module/dnsserver/add-dnsserverdirectorypartition>
- Add-DnsServerZoneDelegation: <https://learn.microsoft.com/powershell/module/dnsserver/add-dnsserverzonedelegation>
- Add-DnsServerStubZone: <https://learn.microsoft.com/powershell/module/dnsserver/add-dnsserverstubzone>

## 14. Cleanup and Reset

Lab 02-05 does not depend on these zones, so you can clean up straight away. Fastest: revert DC01, DC02, SRV01 and
CL01 together to the checkpoint taken before Task 1. Otherwise remove what the lab created:

```powershell
# DC01 (Enterprise Admin)
Remove-DnsServerZone -Name partner.example.org -Force
Remove-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName apps -Force
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name intranet -RRType A -Force
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name files -RRType CName -Force
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name lab-owner -RRType Txt -Force
Remove-DnsServerZone -Name infra.corp.example.com -Force
Remove-DnsServerDirectoryPartition -Name hq.dns.corp.example.com -Force
Remove-DnsServerZone -Name 100.0.10.in-addr.arpa -Force       # optional - most environments keep a reverse zone

# SRV01
Remove-DnsServerZone -Name apps.corp.example.com -Force
Remove-DnsServerZone -Name partner.example.org -Force
Uninstall-WindowsFeature DNS -IncludeManagementTools -Restart
```

Verify with `Get-DnsServerZone` on DC01 and DC02 (only the zones from Lab 02-01 remain) and
`Get-DnsServerDirectoryPartition` (only `DomainDnsZones` and `ForestDnsZones`). In GNS3 delete the project.
