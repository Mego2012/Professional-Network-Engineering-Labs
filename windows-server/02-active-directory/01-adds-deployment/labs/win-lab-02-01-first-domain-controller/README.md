# Lab 02-01 — First Forest and Additional Domain Controller with PowerShell

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-01-first-domain-controller` |
| Track / Module | Windows Server — [02-01 AD DS Deployment](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Hyper-V/VMware/VirtualBox or GNS3 Windows templates; not CML-Free compatible |
| Exam mapping | AZ-802 — deploy and manage AD DS domain controllers; legacy 70-742 — install and configure AD DS |
| Validation status | Static review — scripts parsed and analysed with PSScriptAnalyzer, not executed on a hypervisor |

## 1. Objective

- Prepare two servers for promotion with correct IP, name and **DNS client** settings.
- Create forest `corp.example.com` (NetBIOS `CORP`) on DC01 with `Install-ADDSForest` and integrated DNS.
- Add DC02 as a second writable DC, DNS server and global catalog with `Install-ADDSDomainController`.
- Configure DNS forwarders and the final DC DNS-client order (partner first, loopback second).
- Verify DC locator SRV records, replication, SYSVOL and functional levels.
- Diagnose and fix a DC that uses a public resolver and a clock-skew problem.

## 2. Scenario

Corp is moving from a workgroup to Active Directory. The design calls for a
single-domain forest `corp.example.com` with two DCs in the HQ server segment
(10.0.100.0/24) for redundancy. Both DCs run DNS (AD-integrated zones) and are
global catalogs. Internet name resolution goes through DNS **forwarders** to the
lab gateway (10.0.100.1), which simulates the ISP resolver. This forest is the
foundation for every following Windows lab.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| DC01 | First DC, forest root, all FSMO roles | Windows Server 2025 Standard (Desktop Experience for the GUI consoles) | 2 / 4 GB / 60 GB | 1 |
| DC02 | Additional DC | Windows Server 2025 Standard Server Core | 2 / 2 GB / 40 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal vSwitch + NAT (10.0.100.1) | — | 1 |

Windows Server 2022 works too (functional level stays `WinThreshold`). On
Hyper-V, disable *Time synchronization* integration service on DCs only if you
want to practise Fault B; by default leave it enabled for DC02 and rely on the
domain hierarchy.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["Site Default-First-Site-Name — LAB-SW 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10<br/>DNS, GC, PDC/RID/Infra/Schema/Naming"]
        DC02["DC02<br/>10.0.100.11<br/>DNS, GC"]
    end
    GW["Host NAT / simulated ISP resolver<br/>10.0.100.1"]
    DC01 <-- "AD replication RPC, DFSR SYSVOL" --> DC02
    DC01 -- "DNS forwarder" --> GW
    DC02 -- "DNS forwarder" --> GW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client (final) | DNS forwarder |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | 10.0.100.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | 10.0.100.1 |

During the build DC01 uses `10.0.100.10, 127.0.0.1` (itself) because DC02 does not exist yet; Task 5 sets the final order.

## 6. VLAN Table

Not applicable — single untagged server segment. Hyper-V: both VMs on internal vSwitch `LAB-SW` without VLAN ID; VMware: one custom VMnet; VirtualBox: NAT Network `LAB-SW` with DHCP disabled.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Initialize-DomainControllerHost.ps1](scripts/Initialize-DomainControllerHost.ps1) | DC01, DC02 | Static IP, DNS client, rename, AD DS binaries; refuses non-AD DNS servers |
| [scripts/Install-LabForest.ps1](scripts/Install-LabForest.ps1) | DC01 | Prerequisite test + `Install-ADDSForest` |
| [scripts/Install-LabAdditionalDomainController.ps1](scripts/Install-LabAdditionalDomainController.ps1) | DC02 | SRV pre-check + `Install-ADDSDomainController` (optional `-ReadOnly`) |
| [scripts/Test-LabForestHealth.ps1](scripts/Test-LabForestHealth.ps1) | DC01 | Read-only health report |

Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare DC01 and DC02**

```powershell
# DC01
.\Initialize-DomainControllerHost.ps1 -NewName DC01 -IPAddress 10.0.100.10 -DnsServer 10.0.100.10, 127.0.0.1 -WhatIf
.\Initialize-DomainControllerHost.ps1 -NewName DC01 -IPAddress 10.0.100.10 -DnsServer 10.0.100.10, 127.0.0.1 -Restart
# DC02 (points at DC01 so it can locate the domain)
.\Initialize-DomainControllerHost.ps1 -NewName DC02 -IPAddress 10.0.100.11 -DnsServer 10.0.100.10, 127.0.0.1 -Restart
```

**Task 2 — Create the forest on DC01**

```powershell
.\Install-LabForest.ps1 -WhatIf
.\Install-LabForest.ps1 -FunctionalLevel WinThreshold     # use Win2025 only if every DC will be 2025
```

Enter a DSRM password when prompted. The prerequisite check warns about the
missing DNS delegation (expected — there is no parent `example.com` zone) and
about the static-IP/IPv6 configuration. DC01 reboots; log on as `CORP\Administrator`.

**Task 3 — DNS forwarder on DC01**

```powershell
Set-DnsServerForwarder -IPAddress 10.0.100.1 -UseRootHint $true
Resolve-DnsName www.example.org     # external name via forwarder
```

**Task 4 — Promote DC02**

```powershell
.\Install-LabAdditionalDomainController.ps1 -WhatIf
.\Install-LabAdditionalDomainController.ps1
```

The script first resolves `_ldap._tcp.dc._msdcs.corp.example.com`; it then asks
for `CORP\Administrator` credentials and a DSRM password. DC02 replicates from
DC01, installs DNS (AD-integrated zones arrive by replication) and becomes a GC.
After reboot configure its forwarder too: `Set-DnsServerForwarder -IPAddress 10.0.100.1`.

**Task 5 — Final DNS client order on both DCs**

```powershell
# DC01
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.0.100.11, 127.0.0.1
# DC02
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.0.100.10, 127.0.0.1
ipconfig /registerdns ; Restart-Service Netlogon
```

Pointing each DC at its partner first avoids the "island" problem where a DC
that only queries itself cannot find `_msdcs` records it has not yet replicated.

**Task 6 — Optional: staged RODC extension**

With a third VM (BR1-RODC1, 10.1.100.10 in a BR1 site — see Lab 02-04), pre-create
the account with `Add-ADDSReadOnlyDomainControllerAccount` and run
`.\Install-LabAdditionalDomainController.ps1 -ReadOnly -SiteName BR1 -CachedAccountAllowList 'CORP\GG-BR1-Staff'`.

## 9. Verification

| Command | What it proves |
|---|---|
| `.\Test-LabForestHealth.ps1` | Levels, FSMO holders, DC list with GC flag, DNS client sanity, SRV records, replication, SYSVOL |
| `Get-ADDomainController -Filter * \| ft Name,IPv4Address,IsGlobalCatalog,Site` | Two GCs in the default site |
| `dcdiag /test:dns /v /s:DC02` | DNS delegation, dynamic registration, forwarders pass |
| `repadmin /showrepl DC02` | Inbound replication of all five partitions from DC01 succeeds |
| `Get-DnsServerZone -ComputerName DC02` | `corp.example.com` and `_msdcs.corp.example.com` are DS-integrated on DC02 |
| `nltest /dsgetdc:corp.example.com /force` | Locator returns a DC with GC, KDC, TIMESERV, WRITABLE flags |
| `w32tm /query /status` on DC02 | Source is DC01 (PDC emulator) |

## 10. Expected Output

Representative output (GUIDs, timestamps and deltas will differ):

```text
PS C:\Lab> Get-ADDomainController -Filter * | Format-Table Name, IPv4Address, IsGlobalCatalog, IsReadOnly, Site

Name IPv4Address IsGlobalCatalog IsReadOnly Site
---- ----------- --------------- ---------- ----
DC01 10.0.100.10            True      False Default-First-Site-Name
DC02 10.0.100.11            True      False Default-First-Site-Name
```

```text
PS C:\Lab> Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.com -Type SRV | Where-Object Type -eq SRV

Name                                     Type TTL  Section NameTarget             Priority Weight Port
----                                     ---- ---  ------- ----------             -------- ------ ----
_ldap._tcp.dc._msdcs.corp.example.com    SRV  600  Answer  dc01.corp.example.com  0        100    389
_ldap._tcp.dc._msdcs.corp.example.com    SRV  600  Answer  dc02.corp.example.com  0        100    389
```

```text
C:\> repadmin /replsummary
Replication Summary Start Time: 2026-11-28 10:42:13

Beginning data collection for replication summary, this may take awhile:
  ....

Source DSA          largest delta    fails/total %%   error
 DC01                      04m:12s    0 /   5    0
 DC02                      03m:58s    0 /   5    0

Destination DSA     largest delta    fails/total %%   error
 DC01                      03m:58s    0 /   5    0
 DC02                      04m:12s    0 /   5    0
```

```text
C:\> nltest /dsgetdc:corp.example.com /force
           DC: \\DC02.corp.example.com
      Address: \\10.0.100.11
     Dom Guid: 3f1c2a9e-0b6d-4c1e-9a77-6d2f1c8e4b10
     Dom Name: corp.example.com
  Forest Name: corp.example.com
 Dc Site Name: Default-First-Site-Name
Our Site Name: Default-First-Site-Name
        Flags: GC DS LDAP KDC TIMESERV WRITABLE DNS_DC DNS_DOMAIN DNS_FOREST CLOSE_SITE FULL_SECRET WS DS_8 DS_9 DS_10
The command completed successfully
```

## 11. Troubleshooting Scenarios

**Fault A — DC uses a public/ISP resolver as its DNS client**

- *Break it:* on DC02 `Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 203.0.113.53` (RFC 5737 address standing in for an ISP resolver), then `Restart-Service Netlogon`.
- *Symptoms:* Netlogon events **5774/5781** ("dynamic registration of the DNS record … failed"); `dcdiag /test:dns` fails on DC02; clients that query DC02's DNS still work (the DNS *server* is fine), but DC02 cannot find DC01 by name, so `repadmin /showrepl DC02` shows *1722 The RPC server is unavailable* or *8524 DSA operation unable to proceed because of a DNS lookup failure*; `Test-LabForestHealth.ps1` shows `DnsOK False`.
- *Diagnose:*
  ```powershell
  Get-DnsClientServerAddress -InterfaceAlias Ethernet -AddressFamily IPv4
  Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.com -Type SRV
  Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'NETLOGON' } -MaxEvents 5
  ```
- *Root cause:* the DC's resolver does not host `corp.example.com`/`_msdcs`, so it cannot register or look up locator and CNAME (`<DSA-GUID>._msdcs`) records.
- *Fix:* restore `10.0.100.10, 127.0.0.1`; `ipconfig /registerdns`; `Restart-Service Netlogon`; `repadmin /syncall /AdeP`. External resolution belongs in `Set-DnsServerForwarder`.

**Fault B — Clock skew between DCs**

- *Break it:* on DC02 disable Hyper-V time sync for the VM (`Disable-VMIntegrationService -VMName DC02 -Name 'Time Synchronization'` on the host), stop the time service (`Stop-Service W32Time`) and set the clock 10 minutes ahead (`Set-Date (Get-Date).AddMinutes(10)`).
- *Symptoms:* `repadmin /showrepl DC02` reports *-2146893022 The target principal name is incorrect* or *1398 There is a time and/or date difference between the client and server*; Kerberos event **4** (KRB_AP_ERR_SKEW) in System log; logons via DC02 fail.
- *Diagnose:* `w32tm /stripchart /computer:dc01.corp.example.com /samples:3 /dataonly`; `w32tm /query /source` on DC02.
- *Root cause:* Kerberos rejects tickets when clocks differ by more than 5 minutes (default `MaxClockSkew`).
- *Fix:* `Start-Service W32Time; w32tm /config /syncfromflags:domhier /update; w32tm /resync /rediscover`. Configure only the **PDC emulator** (DC01) with an external source: `w32tm /config /manualpeerlist:"10.0.100.1,0x8" /syncfromflags:manual /reliable:yes /update`.

**Fault C — DC02 promotion attempted before DNS points to DC01**

- *Break it:* run `Install-LabAdditionalDomainController.ps1` on a fresh DC02 whose DNS is still `10.0.100.1`.
- *Symptoms:* the script stops with "Cannot resolve _ldap._tcp.dc._msdcs.corp.example.com using DNS server(s) 10.0.100.1"; without the pre-check, Server Manager shows "An Active Directory domain controller for the domain could not be contacted".
- *Diagnose:* `nslookup -type=srv _ldap._tcp.dc._msdcs.corp.example.com`.
- *Fix:* `Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.0.100.10, 127.0.0.1` and re-run.

## 12. Final Solution

Forest/domain `corp.example.com` (NetBIOS `CORP`) at functional level Windows
Server 2016 (`WinThreshold`), two writable DCs DC01 (10.0.100.10, all FSMO
roles) and DC02 (10.0.100.11), both GC and AD-integrated DNS with forwarder
10.0.100.1, cross-pointed DNS clients with loopback second, healthy replication
and shared SYSVOL/NETLOGON. Scripts:
[Initialize-DomainControllerHost.ps1](scripts/Initialize-DomainControllerHost.ps1) ·
[Install-LabForest.ps1](scripts/Install-LabForest.ps1) ·
[Install-LabAdditionalDomainController.ps1](scripts/Install-LabAdditionalDomainController.ps1) ·
[Test-LabForestHealth.ps1](scripts/Test-LabForestHealth.ps1).

## 13. Lessons Learned

- AD is DNS: nearly every promotion or replication failure starts with a wrong DNS client setting.
- A DC's NIC points only to AD DNS servers; public resolvers go into **forwarders**.
- Always run `Test-ADDS*Installation` (or `-WhatIf`) before promoting.
- Use the highest functional level all your DCs support — but only `Win2025` if every DC is 2025.
- Only the PDC emulator of the forest root should sync time from an external source.
- Keep the DSRM password in your privileged password vault; you need it exactly when AD is down.

> **ملاحظة:** وحدة التحكم بالمجال يجب ألا تستخدم DNS عاماً في إعدادات بطاقة الشبكة؛ ضع خوادم DNS الخارجية في Forwarders فقط.

## 14. Cleanup and Reset

Every later Active Directory lab builds on this forest. Take checkpoints `02-01-forest-ready` of DC01 and DC02
together (both DCs, same moment) before you clean up, and only revert **both** DCs together.

**Option A — revert checkpoints (recommended).**

```powershell
# Hyper-V host: revert BOTH DCs to the checkpoint taken before promotion (Task 1)
Stop-VM -Name DC01, DC02 -Force
Restore-VMSnapshot -VMName DC01 -Name 'pre-promotion' -Confirm:$false
Restore-VMSnapshot -VMName DC02 -Name 'pre-promotion' -Confirm:$false
```

Reverting only one DC of a running domain causes a USN rollback (see Module 02-04); Windows Server 2012+
VM-GenerationID protection mitigates this on supported hypervisors, but do not rely on it.

**Option B — demote and remove the forest.**

```powershell
# DC02 first (additional DC), then DC01 (last DC removes the domain)
Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'New local admin password') -WhatIf
Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString 'New local admin password') -DemoteOperationMasterRole:$false
# DC01 (last DC in the forest)
Uninstall-ADDSDomainController -LastDomainControllerInDomain -RemoveApplicationPartitions -LocalAdministratorPassword (Read-Host -AsSecureString 'New local admin password')
Uninstall-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools -Restart
```

Remove the DNS forwarder and restore the original DNS client settings from the IP table if the servers are reused.
In GNS3 delete the project (rebuild with `python3 tools/gns3_lab.py build <lab-dir>`).
