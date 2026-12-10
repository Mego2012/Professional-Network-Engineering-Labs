# Lab 03-01 — DNS Zones, Secure Transfers, Conditional Forwarding and DNSSEC

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-01-dns-zones-dnssec` |
| Track / Module | Windows Server — [03-01 DNS Server](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — core zone, transfer, forwarding and DNSSEC build |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (90-day, free); any hypervisor (Hyper-V, VMware Workstation, VirtualBox) or GNS3/CML with self-built Windows images — 3 VMs + 1 vSwitch fit CML-Free |
| Exam mapping | Modern: AZ-802 networking (DNS) — confirm on learn.microsoft.com; Legacy: MCSA 70-741 "Implement DNS" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — scripts checked for syntax conventions, not executed on a hypervisor |

## 1. Objective

- Build an AD-integrated forward and reverse zone with secure dynamic updates on DC01.
- Host a file-backed zone `lab.example.net` on DC01 and transfer it securely (IXFR + NOTIFY) to a secondary on SRV-DNS01.
- Simulate a partner domain on SRV-DNS01 and reach it from the corporate DNS through a forest-replicated conditional forwarder.
- Configure global forwarders with root-hint fallback, and aging/scavenging aligned with DHCP lease length.
- Sign `corp.example.com` with DNSSEC, distribute the trust anchor and enforce validation through an NRPT rule.
- Return a different answer to a subset of clients with a DNS policy (zone scope + client subnet).

## 2. Scenario

Corp Example Ltd. runs its AD forest `corp.example.com` on DC01. The lab team
also needs a non-AD zone, `lab.example.net`, available from a DMZ-style DNS
server (SRV-DNS01) that is not a domain controller. A partner, simulated by the
zone `partner.example.org` on SRV-DNS01, must be resolvable by all corporate
users. Security requires that zone transfers go only to named servers and that
the corporate zone be DNSSEC-signed. Finally, the intranet team wants the lab
client range (`10.0.100.48/28`) to reach a test copy of the intranet site while
everybody else keeps the production address.

## 3. Required Devices

| Device | Role | OS / image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Forest root DC, AD-integrated DNS, Key Master | Windows Server 2022 or 2025 Datacenter/Standard (Desktop Experience) | 2 / 4 GB | 1 |
| SRV-DNS01 | Workgroup DNS server: secondary for `lab.example.net`, primary for `partner.example.org` | Windows Server 2022/2025 (Server Core is fine) | 2 / 2 GB | 1 |
| CL01 | Domain-joined test client | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |

Prerequisite: DC01 is already a domain controller for `corp.example.com`
(see [AD DS deployment](../../../../02-active-directory/01-adds-deployment/README.md)).
CL01 is joined to the domain. SRV-DNS01 stays in a workgroup on purpose, so the
transfer must work over the classic AXFR/IXFR mechanism rather than AD replication.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 2 VMs
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Hypervisor: Hyper-V, VMware Workstation, VirtualBox (free) or GNS3/CML with self-built Windows QEMU images

## 4. Topology

```mermaid
flowchart LR
    subgraph HV["Hyper-V host — vSwitch LAB-PRIVATE (VLAN 100)"]
        DC01["DC01<br/>10.0.100.10/24<br/>corp.example.com (AD, signed)<br/>lab.example.net (primary)"]
        DNS01["SRV-DNS01<br/>10.0.100.12/24<br/>lab.example.net (secondary)<br/>partner.example.org (primary)"]
        CL01["CL01<br/>10.0.100.50/24<br/>DNS 10.0.100.10"]
    end
    DC01 -- "AXFR/IXFR TCP 53 + NOTIFY<br/>lab.example.net" --> DNS01
    DC01 -- "conditional forwarder<br/>partner.example.org" --> DNS01
    CL01 -- "queries UDP/TCP 53" --> DC01
    DC01 -. "forwarders 192.0.2.53 / 198.51.100.53<br/>(simulated ISP, optional)" .-> ISP["Simulated resolvers"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS servers | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet (vNIC on LAB-PRIVATE) | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 then 10.0.100.10 | DC + DNS |
| SRV-DNS01 | Ethernet | 10.0.100.12/24 | 10.0.100.1 | 127.0.0.1 | Workgroup DNS |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 | Client in policy subnet 10.0.100.48/28 |
| Simulated ISP resolvers | — | 192.0.2.53, 198.51.100.53 | — | — | RFC 5737; only reachable if you add a router VM |

The gateway 10.0.100.1 is optional; all lab traffic stays inside 10.0.100.0/24.

## 6. VLAN Table

| Hyper-V vSwitch | Type | VLAN ID | Subnet | VMs | Command |
|---|---|---|---|---|---|
| LAB-PRIVATE | Private (or Internal) | 100 (access) | 10.0.100.0/24 | DC01, SRV-DNS01, CL01 | `Set-VMNetworkAdapterVlan -VMName DC01 -Access -VlanId 100` |

On VMware Workstation use a LAN segment `LAB-100`; on VirtualBox use an internal network `LAB-100` (VLAN tagging is not needed when the segment is isolated).

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-DnsLabPrimary.ps1](scripts/Initialize-DnsLabPrimary.ps1) | DC01 | Zones, records, forwarders, conditional forwarder, scavenging, DNSSEC, DNS policy |
| [scripts/Initialize-DnsLabSecondary.ps1](scripts/Initialize-DnsLabSecondary.ps1) | SRV-DNS01 | Install DNS, partner primary zone, secondary zone for `lab.example.net` |
| [scripts/Test-DnsLab.ps1](scripts/Test-DnsLab.ps1) | CL01 (or any node) | Automated verification of every objective |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare the VMs and network**

```powershell
# On the Hyper-V host
New-VMSwitch -Name 'LAB-PRIVATE' -SwitchType Private
'DC01','SRV-DNS01','CL01' | ForEach-Object {
    Connect-VMNetworkAdapter -VMName $_ -SwitchName 'LAB-PRIVATE'
    Set-VMNetworkAdapterVlan -VMName $_ -Access -VlanId 100
}
```

Give SRV-DNS01 its static address (`New-NetIPAddress -InterfaceAlias Ethernet -IPAddress 10.0.100.12 -PrefixLength 24 -DefaultGateway 10.0.100.1`) and rename it (`Rename-Computer SRV-DNS01 -Restart`).

**Task 2 — Build the secondary/partner server first**

The secondary must exist before DC01 can NOTIFY it, and the partner zone must
exist before the conditional forwarder can be tested.

```powershell
# On SRV-DNS01
.\Initialize-DnsLabSecondary.ps1 -PrimaryServer 10.0.100.10 -WhatIf   # review
.\Initialize-DnsLabSecondary.ps1 -PrimaryServer 10.0.100.10
```

The secondary zone will show *not loaded* until Task 3 grants the transfer — that is expected.

**Task 3 — Configure DC01**

```powershell
# On DC01 (Domain Admin)
.\Initialize-DnsLabPrimary.ps1 -SecondaryServer 10.0.100.12 -PartnerServer 10.0.100.12 `
    -Forwarder 192.0.2.53,198.51.100.53 -PolicyClientSubnet 10.0.100.48/28 -WhatIf
.\Initialize-DnsLabPrimary.ps1 -SecondaryServer 10.0.100.12 -PartnerServer 10.0.100.12 `
    -Forwarder 192.0.2.53,198.51.100.53 -PolicyClientSubnet 10.0.100.48/28
```

What the script does, step by step:

1. Ensures `corp.example.com` uses `-DynamicUpdate Secure` and creates the reverse zone `100.0.10.in-addr.arpa` (AD-integrated, Domain scope).
2. Adds static A records with PTRs (`intranet`, `srv-dns01`) and a CNAME (`www` → `intranet`).
3. Creates file-backed `lab.example.net`, adds records, restricts transfers to 10.0.100.12 and enables NOTIFY.
4. Adds a conditional forwarder for `partner.example.org` replicated forest-wide.
5. Sets global forwarders with `-UseRootHint $true`.
6. Enables aging on `corp.example.com` (4 days no-refresh, 4 days refresh — matching an 8-day DHCP lease) and server scavenging every 7 days.
7. Creates the zone scope `LabScope`, client subnet `LabClients` and a query resolution policy that answers `intranet` with 10.0.100.41 for those clients.
8. Signs `corp.example.com` with default DNSSEC settings and distributes the DNSKEY trust anchor through AD.

> **Order matters:** create the DNS policy zone scope **before** signing. Windows
> Server 2016+ signs zone scopes too, but adding records later to a signed zone
> scope triggers re-signing; doing it first keeps the lab predictable.

**Task 4 — Force and confirm the zone transfer**

```powershell
# On SRV-DNS01
Start-DnsServerZoneTransfer -Name 'lab.example.net' -FullTransfer
Get-DnsServerZone -Name 'lab.example.net' | Select-Object ZoneName,ZoneType,IsAutoCreated,LastZoneTransferResult
```

**Task 5 — NRPT rule for DNSSEC validation (CL01)**

In production this comes from a GPO (*Computer Configuration → Policies → Windows Settings → Name Resolution Policy*). For the lab, add it locally:

```powershell
Add-DnsClientNrptRule -Namespace '.corp.example.com' -DnsSecEnable -DnsSecValidationRequired
Get-DnsClientNrptPolicy
```

**Task 6 — Run the verification script**

```powershell
.\Test-DnsLab.ps1 -DnsServer 10.0.100.10 -SecondaryServer 10.0.100.12
```

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Zones and types | `Get-DnsServerZone -ComputerName DC01` | AD-integrated + file-backed zones exist, `corp.example.com` IsSigned = True |
| Transfer ACL | `Get-DnsServerZone lab.example.net \| fl SecureSecondaries,SecondaryServers,Notify,NotifyServers` | Only 10.0.100.12 may transfer |
| Secondary loaded | `Get-DnsServerZone -ComputerName SRV-DNS01 -Name lab.example.net` | ZoneType Secondary, data present |
| SOA serials match | `Resolve-DnsName lab.example.net -Type SOA -Server 10.0.100.10/12` | Secondary is current |
| Conditional forwarder | `Resolve-DnsName app.partner.example.org -Server 10.0.100.10` | DC01 forwards partner queries |
| Transfer denied to others | `nslookup` → `server 10.0.100.10` → `ls -d lab.example.net` from CL01 | Refused (CL01 is not an allowed secondary) |
| DNSSEC | `Resolve-DnsName corp.example.com -Type DNSKEY -DnssecOk -Server 10.0.100.10` | DNSKEY + RRSIG returned |
| Trust anchor | `Get-DnsServerTrustAnchor -Name corp.example.com` | Anchor distributed |
| Policy | `Resolve-DnsName intranet.corp.example.com` on CL01 | Returns 10.0.100.41 (LabScope) |
| Scavenging | `Get-DnsServerScavenging`, `Get-DnsServerZoneAging corp.example.com` | Aging enabled, intervals as designed |

## 10. Expected Output

Representative output; serial numbers, key tags and timestamps will differ.

```text
PS C:\> Get-DnsServerZone | Format-Table ZoneName,ZoneType,IsDsIntegrated,IsSigned,DynamicUpdate

ZoneName                ZoneType   IsDsIntegrated IsSigned DynamicUpdate
--------                --------   -------------- -------- -------------
_msdcs.corp.example.com Primary    True           False    Secure
100.0.10.in-addr.arpa   Primary    True           False    Secure
corp.example.com        Primary    True           True     Secure
lab.example.net         Primary    False          False    None
partner.example.org     Forwarder  True
TrustAnchors            Primary    True           False    None
```

```text
PS C:\> Resolve-DnsName intranet.corp.example.com      # from CL01 (10.0.100.50)

Name                           Type   TTL   Section    IPAddress
----                           ----   ---   -------    ---------
intranet.corp.example.com      A      3600  Answer     10.0.100.41

PS C:\> Resolve-DnsName intranet.corp.example.com -Server 10.0.100.10   # from DC01 itself (not in LabClients)

intranet.corp.example.com      A      3600  Answer     10.0.100.40
```

```text
PS C:\> Resolve-DnsName corp.example.com -Type DNSKEY -DnssecOk -Server 10.0.100.10

Name             Type   TTL  Section  Flags Protocol Algorithm Key
----             ----   ---  -------  ----- -------- --------- ---
corp.example.com DNSKEY 3600 Answer   257   DNSSEC   RSA/SHA-256 {3, 1, 0, 1...}
corp.example.com DNSKEY 3600 Answer   256   DNSSEC   RSA/SHA-256 {3, 1, 0, 1...}

Name        : corp.example.com
QueryType   : RRSIG
TypeCovered : DNSKEY
Algorithm   : RSA/SHA-256
Signer      : corp.example.com
```

```text
PS C:\> .\Test-DnsLab.ps1 -DnsServer 10.0.100.10 -SecondaryServer 10.0.100.12

Check                         Result Detail
-----                         ------ ------
corp.example.com A record     Pass   intranet -> 10.0.100.41
CNAME www                     Pass   www -> intranet.corp.example.com
Reverse lookup 10.0.100.12    Pass   srv-dns01.corp.example.com
Conditional forwarder         Pass   app.partner.example.org -> 10.0.100.80
SOA serial lab.example.net    Pass   primary 7 / secondary 7
DNSSEC DNSKEY present         Pass   2 DNSKEY records
```

## 11. Troubleshooting Scenarios

**Fault A — Global forwarder unreachable, root hints disabled**

- *Break it:* on DC01 `Set-DnsServerForwarder -IPAddress 10.0.100.99 -UseRootHint $false`.
- *Symptoms:* internal names resolve; any external name (and anything not covered by the conditional forwarder) returns `SERVFAIL` after ~3–6 seconds. `Resolve-DnsName www.example.com` → *"This operation returned because the timeout period expired"*.
- *Diagnose:* `Get-DnsServerForwarder` (unexpected IP, `UseRootHint False`); `Test-NetConnection 10.0.100.99 -Port 53` fails; `Get-DnsServerStatistics | Select-Object -ExpandProperty RecursionStatistics` shows growing `RecursionFailure`/`ServerFailure`.
- *Root cause:* the only forwarder does not exist and the server is not allowed to iterate from the root hints.
- *Fix:* `Set-DnsServerForwarder -IPAddress 192.0.2.53,198.51.100.53 -UseRootHint $true`, then `Clear-DnsServerCache -Force` to drop cached SERVFAILs.

**Fault B — Zone transfer refused (secondary not in the allow list)**

- *Break it:* on DC01 `Set-DnsServerPrimaryZone -Name lab.example.net -SecureSecondaries TransferToSecureServers -SecondaryServers 10.0.100.13`.
- *Symptoms:* on SRV-DNS01 the zone stays at the old serial; after `Start-DnsServerZoneTransfer -Name lab.example.net -FullTransfer` the DNS Server event log records event 6525/6522 (transfer refused / zone expired after the Expire interval). New records added on DC01 never appear on the secondary.
- *Diagnose:* compare `Resolve-DnsName lab.example.net -Type SOA` against both servers; on DC01 `Get-DnsServerZone lab.example.net | fl SecondaryServers,NotifyServers`.
- *Root cause:* the transfer ACL lists the wrong IP, so DC01 answers the AXFR/IXFR request with REFUSED.
- *Fix:* `Set-DnsServerPrimaryZone -Name lab.example.net -SecureSecondaries TransferToSecureServers -SecondaryServers 10.0.100.12 -Notify NotifyServers -NotifyServers 10.0.100.12`, then force the transfer on SRV-DNS01.

**Fault C — Scavenging deletes live client records**

- *Break it:* `Set-DnsServerZoneAging corp.example.com -NoRefreshInterval 01:00:00 -RefreshInterval 01:00:00` and `Start-DnsServerScavenging -Force` after waiting two hours with CL01 powered off for that period.
- *Symptoms:* `cl01.corp.example.com` no longer resolves; helpdesk cannot RDP by name.
- *Diagnose:* `Get-DnsServerZoneAging corp.example.com`; DNS Server event 2501 reports the number of scavenged records.
- *Root cause:* refresh window shorter than the DHCP lease/registration refresh (clients re-register every 24 h by default).
- *Fix:* restore 4-day/4-day (or 7/7) intervals; on CL01 run `ipconfig /registerdns`.

**Fault D — DNSSEC validation failure caused by a stale trust anchor**

- *Break it:* export the current DNSKEY with `Get-DnsServerResourceRecord -ZoneName corp.example.com -RRType DnsKey`, then unsign and re-sign the zone (`Invoke-DnsServerZoneUnsign -ZoneName corp.example.com -Force`; `Invoke-DnsServerZoneSign -ZoneName corp.example.com -SignWithDefault -Force`) and manually re-add the *old* key as a trust anchor with `Add-DnsServerTrustAnchor`.
- *Symptoms:* clients with the NRPT rule get *"Unsecured DNS packet"* / resolution failure for `*.corp.example.com`; clients without NRPT still work.
- *Diagnose:* `Get-DnsServerTrustAnchor -Name corp.example.com` (key tag does not match `Get-DnsServerSigningKey`), `Resolve-DnsName -DnssecOk` shows no AD flag.
- *Fix:* remove stale anchors and let the Key Master redistribute (`Set-DnsServerDnsSecZoneSetting -ZoneName corp.example.com -DistributeTrustAnchor DnsKey`).

## 12. Final Solution

The finished lab consists of:

- **DC01:** AD-integrated `corp.example.com` (secure updates, aging 4d/4d, DNSSEC-signed with NSEC3, trust anchor in AD), AD-integrated reverse zone `100.0.10.in-addr.arpa`, file-backed `lab.example.net` with transfers and NOTIFY limited to 10.0.100.12, forest-wide conditional forwarder `partner.example.org` → 10.0.100.12, forwarders 192.0.2.53/198.51.100.53 with root-hint fallback, scavenging every 7 days, and the `LabIntranet` query resolution policy — all produced by [Initialize-DnsLabPrimary.ps1](scripts/Initialize-DnsLabPrimary.ps1).
- **SRV-DNS01:** secondary `lab.example.net`, primary `partner.example.org` — [Initialize-DnsLabSecondary.ps1](scripts/Initialize-DnsLabSecondary.ps1).
- **CL01:** NRPT rule requiring validation for `.corp.example.com`; [Test-DnsLab.ps1](scripts/Test-DnsLab.ps1) reports Pass on all checks.

## 13. Lessons Learned

- AD-integrated zones remove the need for transfers between DCs; file-backed zones and non-DC secondaries still use AXFR/IXFR, so lock them down with an explicit IP list and NOTIFY.
- Prefer stub zones when the remote name servers change often and conditional forwarders when you need a fixed, firewall-friendly path. Never configure both for the same name.
- Scavenging is safe only when NoRefresh + Refresh is longer than the client re-registration cycle and DHCP lease; enable it on one server.
- DNSSEC on Windows is server-side validation; clients only enforce it through the NRPT. Keep the Key Master healthy — failed rollovers surface weeks later as SERVFAIL.
- DNS policies give split answers without a second server, but they are evaluated per server: every DC that hosts the zone needs the same client subnets, scopes and policies (or answers will differ by DC).

> **ملاحظة:** الـ conditional forwarder يُفحص قبل الـ forwarders العامة، لذلك إذا كانت إجابة نطاق الشريك خاطئة فابدأ بفحص `Get-DnsServerZone -Name partner.example.org` قبل فحص `Get-DnsServerForwarder`.

## 14. Cleanup and Reset

1. **Undo deliberate faults** from section 11 (forwarder, transfer ACL, aging intervals, trust anchor) or revert as below.
2. **Revert checkpoints (fastest).** Take a checkpoint named `pre-lab-03-01` on DC01, SRV-DNS01 and CL01 before Task 1;
   to reset run on the Hyper-V host
   `'DC01','SRV-DNS01','CL01' | ForEach-Object { Restore-VMCheckpoint -VMName $_ -Name 'pre-lab-03-01' -Confirm:$false }`.
   Revert DC01 only together with every other DC of the lab forest, otherwise you create a USN rollback.
3. **Remove the objects instead (no checkpoint).** On DC01:
   `Invoke-DnsServerZoneUnsign -ZoneName corp.example.com -Force`,
   `Remove-DnsServerQueryResolutionPolicy -Name LabIntranet -ZoneName corp.example.com -Force`,
   `Remove-DnsServerZoneScope -ZoneName corp.example.com -Name LabScope -Force`,
   `Remove-DnsServerClientSubnet -Name LabClients -Force`,
   `Remove-DnsServerZone -Name lab.example.net -Force`, `Remove-DnsServerZone -Name partner.example.org -Force`,
   `Remove-DnsServerForwarder -IPAddress 192.0.2.53,198.51.100.53 -Force` (then re-add your original forwarders) and `Set-DnsServerScavenging -ScavengingState $false`.
   Remove the lab records (`intranet`, `www`, `srv-dns01`) with `Remove-DnsServerResourceRecord`.
   On SRV-DNS01: `Remove-DnsServerZone -Name lab.example.net -Force` and `Remove-DnsServerZone -Name partner.example.org -Force`.
   On CL01: `Get-DnsClientNrptRule | Where-Object Namespace -eq '.corp.example.com' | Remove-DnsClientNrptRule -Force`
   and `Clear-DnsClientCache`.
4. **Emulator project.** GNS3: delete the project in `python3 tools/gns3_launcher.py` or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab.
   Hyper-V: remove the `LAB-PRIVATE` switch only if no other lab uses it.

> Labs 03-01-02 and 03-01-03 reuse DC01 and SRV-DNS01. Keep the final state if you continue immediately;
> they document the extra objects they add.
