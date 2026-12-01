# TS-WIN-001 — AD replication between HQ and Branch 1 domain controllers fails

| Item | Value |
|---|---|
| Domain | Active Directory |
| Difficulty | Advanced |
| Systems | DC01 (HQ, PDC emulator), DC02 (BR1), Windows Server 2022/2025 |
| Related module | [Windows Server — FSMO and Replication](../../../windows-server/02-active-directory/04-fsmo-and-replication/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    subgraph HQ["Site HQ — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS (AD-integrated)<br/>PDC emulator"]
    end
    subgraph BR1["Site BR1 — 10.1.100.0/24"]
        DC02["DC02 10.1.100.10<br/>DNS (AD-integrated)<br/>GC"]
    end
    ISP["ISP resolver<br/>198.51.100.53"]
    DC01 <-- "RPC replication over WAN<br/>(site link HQ-BR1)" --> DC02
    DC02 -. "DNS client points here (fault)" .-> ISP
```

> **Ticket #7002 (Branch 1 IT):** "A user created at HQ on Monday still cannot log on
> at Branch 1. Password resets made at HQ are not effective here either."

The branch had an Internet outage last week; a local technician "fixed slow web
browsing" on DC02 by changing its DNS settings.

## Symptoms

| Works | Does not work |
|---|---|
| DC02 pings DC01 by IP; WAN and RPC ports are open | New users/password changes from HQ do not appear on DC02 |
| Branch clients log on with existing accounts | `repadmin /showrepl` on DC02: inbound failures with **8524** |
| Internet browsing on DC02 (now "fast") | `Resolve-DnsName dc01.corp.example.com` on DC02 fails |
| Replication DC02 → DC01 (outbound) may still succeed | Directory Service event 2087 / 1925 on DC02 |

## Diagnostic Commands

**1. Overall replication health (from any DC).**

```text
PS C:\> repadmin /replsummary
Source DSA          largest delta    fails/total %%   error
 DC01                    3d.11h:02m:41s   5 /   5  100  (8524) The DSA operation is unable to proceed because of a DNS lookup failure.
 DC02                         08m:12s     0 /   5    0
```

**2. Detail on the failing destination (DC02).**

```text
PS C:\> repadmin /showrepl DC02
BR1\DC02
DSA Options: IS_GC
==== INBOUND NEIGHBORS ======================================
DC=corp,DC=example,DC=com
    HQ\DC01 via RPC
        DSA object GUID: 5f3a2c4e-7b1d-4c11-9e0f-1a2b3c4d5e6f
        Last attempt @ 2026-12-01 09:12:44 failed, result 8524 (0x214c):
            The DSA operation is unable to proceed because of a DNS lookup failure.
        41 consecutive failure(s).
        Last success @ 2026-11-27 22:01:05.
```

Error **8524** = DNS lookup failure; **1722** (RPC server unavailable) would point to a
firewall/port problem instead, and **8453** to permissions.

**3. DC02 locates its partner through the DSA GUID CNAME — test that name.**

```text
PS C:\> Resolve-DnsName 5f3a2c4e-7b1d-4c11-9e0f-1a2b3c4d5e6f._msdcs.corp.example.com
Resolve-DnsName : 5f3a2c4e-7b1d-4c11-9e0f-1a2b3c4d5e6f._msdcs.corp.example.com : DNS name does not exist

PS C:\> Get-DnsClientServerAddress -InterfaceAlias Ethernet -AddressFamily IPv4
InterfaceAlias  Interface Index  AddressFamily  ServerAddresses
--------------  ---------------  -------------  ---------------
Ethernet                      6  IPv4           {198.51.100.53}
```

The only resolver is the ISP's — it has never heard of `corp.example.com`.

**4. dcdiag confirms.**

```text
PS C:\> dcdiag /s:DC02 /test:dns /dnsbasic
   TEST: Basic (Basc)
      Error: No LDAP connectivity
      Warning: The DNS servers used by this DC do not host the zone corp.example.com
         DNS server: 198.51.100.53 (<name unavailable>)
         [Error details: 9003 (Type: Win32 - Description: DNS name does not exist.)]
   ......................... DC02 failed test DNS
```

**5. Event log evidence.**

```powershell
Get-WinEvent -ComputerName DC02 -FilterHashtable @{LogName='Directory Service'; Id=2087,1925} -MaxEvents 3 |
    Format-List TimeCreated, Id, Message
```

Event 2087: *Active Directory Domain Services could not resolve the following DNS
host name of the source domain controller to an IP address.*

## Root Cause Analysis

Replication partners are located by the CNAME `<DSA-GUID>._msdcs.<forest-root>`,
which exists only in AD-integrated DNS. DC02's DNS client was changed to the ISP
resolver (`broken/DnsClientSettings-DC02.json`), so every lookup of DC01's GUID
name fails and inbound replication stops. Outbound replication may still work
because DC01 still resolves DC02 correctly. The tombstone lifetime (180 days) gives
time to fix it, but long outages risk lingering objects.

**Root cause:** DC02's NIC DNS client points only to 198.51.100.53 (public/ISP DNS)
instead of AD-integrated DNS servers.

## Correction

Run [`fixed/Repair-DcDnsClient.ps1`](fixed/Repair-DcDnsClient.ps1) on DC02 (first with
`-WhatIf`). Fault injection for the lab: [`broken/Set-LabDcDnsFault.ps1`](broken/Set-LabDcDnsFault.ps1).

```diff
 DC02 Ethernet — IPv4 DNS servers
-198.51.100.53
+10.0.100.10   (DC01 — partner DC first)
+10.1.100.10   (DC02 itself)
 DNS Server role — forwarders
+198.51.100.53 (Internet names are resolved by the DNS service, not the DC's client)
```

Then `nltest /dsregdns`, `ipconfig /registerdns` and `repadmin /syncall DC02 /AdeP`
(all included in the script).

## Verification

```text
PS C:\> Resolve-DnsName 5f3a2c4e-7b1d-4c11-9e0f-1a2b3c4d5e6f._msdcs.corp.example.com | Select Name,Type,NameHost
Name                                                    Type  NameHost
----                                                    ----  --------
5f3a2c4e-7b1d-4c11-9e0f-1a2b3c4d5e6f._msdcs.corp.ex...  CNAME dc01.corp.example.com

PS C:\> repadmin /showrepl DC02 /errorsonly
Source DSA: (no errors)
PS C:\> repadmin /replsummary
 DC01                         04m:12s    0 /   5    0
PS C:\> dcdiag /s:DC02 /test:replications /test:dns
   ......................... DC02 passed test Replications
   ......................... DC02 passed test DNS
```

Create a test user on DC01 and confirm it appears on DC02 within the site-link
interval (`Get-ADUser test.repl -Server DC02`). Confirm web browsing from DC02 still
works through the forwarder.

## Lessons Learned

- A DC's DNS client must point only to AD-integrated DNS servers; Internet
  resolution belongs in **forwarders** or root hints.
- Monitor replication (`repadmin /replsummary` scheduled, or event 1925/2087/2088
  alerts) — this outage went unnoticed for three days.
- Distinguish error codes quickly: 8524 DNS, 1722 RPC/firewall, 1256/1908 network,
  8453 permissions, 8606/8614 lingering objects / tombstone.
- Restrict local admin changes on DCs; document "why" for every NIC setting.
