# TS-WIN-006 — Clients cannot find a domain controller; logons and domain joins fail

| Item | Value |
|---|---|
| Domain | Windows network services (AD-integrated DNS) |
| Difficulty | Advanced |
| Systems | DC01 (10.0.100.10), DC02 (10.1.100.10), clients CL01/CL02 |
| Related module | [Windows Server — DNS Server](../../../windows-server/03-network-services/01-dns-server/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
sequenceDiagram
    participant CL as CL02 (new laptop)
    participant DNS as DC01 DNS
    participant NL as Netlogon on DC01/DC02
    NL->>DNS: Dynamic update of SRV/A records (every 24 h)
    DNS-->>NL: REFUSED (zone DynamicUpdate = None)
    Note over DNS: Records not refreshed → aged → scavenged
    CL->>DNS: SRV _ldap._tcp.dc._msdcs.corp.example.com ?
    DNS-->>CL: NXDOMAIN
    CL--xCL: "An AD DC for corp.example.com could not be contacted"
```

> **Ticket #7120:** "Since yesterday new laptops cannot join the domain and some users
> get *There are currently no logon servers available*." The DNS team applied a
> "DNS hardening" change 10 days ago.

## Symptoms

| Works | Does not work |
|---|---|
| Name resolution of hosts with **static** A records (dc01, srv-fs01) | `Add-Computer` → "domain controller could not be contacted" |
| Ping DCs by name and IP | `nltest /dsgetdc:corp.example.com` → ERROR_NO_SUCH_DOMAIN (1355) |
| Existing logged-on sessions | New logons on PCs that rebooted (cached logon only) |
| Internet name resolution | GPO processing errors (event 1054/1129 on clients) |

## Diagnostic Commands

**1. DC locator test from a client.**

```text
C:\> nltest /dsgetdc:corp.example.com
Getting DC name failed: Status = 1355 0x54b ERROR_NO_SUCH_DOMAIN
```

**2. Query the SRV records the locator uses.**

```text
PS C:\> Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com -Server 10.0.100.10
Resolve-DnsName : _ldap._tcp.dc._msdcs.corp.example.com : DNS name does not exist

PS C:\> Resolve-DnsName -Type SRV _kerberos._tcp.corp.example.com -Server 10.0.100.10
Resolve-DnsName : _kerberos._tcp.corp.example.com : DNS name does not exist

PS C:\> Resolve-DnsName dc01.corp.example.com -Server 10.0.100.10
Name                    Type TTL  Section IPAddress
dc01.corp.example.com   A    3600 Answer  10.0.100.10
```

Hosts resolve, locator records are gone.

**3. dcdiag DNS tests on the DC.**

```text
C:\> dcdiag /test:dns /v /s:DC01
   TEST: Dynamic update (Dyn)
      Error: Dynamic update is disabled on zone corp.example.com
   TEST: Records registration (RReg)
      Error: Missing SRV record at DNS server 10.0.100.10:
         _ldap._tcp.dc._msdcs.corp.example.com
   ......................... DC01 failed test DNS
```

**4. Netlogon on the DCs reports the failed registrations.**

```powershell
Get-WinEvent -ComputerName DC01 -FilterHashtable @{LogName='System'; ProviderName='NETLOGON'; Id=5774,5781} -MaxEvents 3 |
    Format-List TimeCreated, Id, Message
```

```text
Id 5774: The dynamic registration of the DNS record '_ldap._tcp.dc._msdcs.corp.example.com.
600 IN SRV 0 100 389 DC01.corp.example.com.' failed on the following DNS server ...
ADDITIONAL DATA  Error Value: DNS operation refused.
```

**5. Inspect zone and scavenging settings.**

```text
PS C:\> Get-DnsServerZone corp.example.com, _msdcs.corp.example.com | Select ZoneName, DynamicUpdate, IsDsIntegrated
ZoneName                 DynamicUpdate IsDsIntegrated
corp.example.com         None          True
_msdcs.corp.example.com  None          True
PS C:\> Get-DnsServerZoneAging corp.example.com | Select AgingEnabled, NoRefreshInterval, RefreshInterval
AgingEnabled NoRefreshInterval RefreshInterval
True         01:00:00          01:00:00
PS C:\> Get-DnsServerScavenging | Select ScavengingState, ScavengingInterval, LastScavengeTime
True  01:00:00  11/30/2026 3:00:12 PM
```

Full state: [`broken/DnsZoneSettings-Broken.json`](broken/DnsZoneSettings-Broken.json).

## Root Cause Analysis

Netlogon registers each DC's SRV, A and CNAME records dynamically and refreshes them
every 24 hours; aging timestamps are only updated by those refreshes. The hardening
change set **DynamicUpdate = None** (refused updates — event 5774) and shortened aging
to 1 h + 1 h with hourly scavenging. Once a record's timestamp was older than 2 hours,
scavenging deleted it, and Netlogon could not put it back. Static A records survived
because they have no timestamp.

**Root cause:** dynamic updates disabled on the AD-integrated zones, combined with
aggressive aging/scavenging, removed the DC locator SRV records.

## Correction

Run [`fixed/Repair-DcLocatorRecords.ps1`](fixed/Repair-DcLocatorRecords.ps1) (fault
reproduction: [`broken/Set-LabDnsUpdateFault.ps1`](broken/Set-LabDnsUpdateFault.ps1)).

```diff
 corp.example.com, _msdcs.corp.example.com
-DynamicUpdate: None
+DynamicUpdate: Secure
-NoRefresh 1 h / Refresh 1 h, scavenging every 1 h
+NoRefresh 7 d / Refresh 7 d, scavenging every 7 d (one server)
 On every DC
+nltest /dsregdns ; Restart-Service Netlogon ; ipconfig /registerdns
```

"Secure" (not "Nonsecure and secure") keeps the hardening intent: only authenticated
domain members can register or overwrite records.

## Verification

```text
PS C:\> Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com | Select NameTarget, Port
NameTarget             Port
dc01.corp.example.com   389
dc02.corp.example.com   389

C:\> nltest /dsgetdc:corp.example.com
           DC: \\DC01.corp.example.com
      Address: \\10.0.100.10
     Dom Name: corp.example.com
  Dc Site Name: HQ
        Flags: PDC GC DS LDAP KDC TIMESERV GTIMESERV WRITABLE DNS_DC DNS_DOMAIN DNS_FOREST CLOSE_SITE FULL_SECRET WS DS_8 DS_9 DS_10 KEYLIST
The command completed successfully

C:\> dcdiag /test:dns /s:DC01
   ......................... DC01 passed test DNS
```

Join a test laptop (`Add-Computer -DomainName corp.example.com -OUPath ... -Credential
(Get-Credential)`) and log on with a domain account that has no cached profile.

## Lessons Learned

- AD-integrated zones must allow **secure** dynamic updates; DC locator depends on it.
- Default aging (7 + 7 days) exists for a reason; never set it below the refresh cycle
  of the clients/DCs (Netlogon 24 h, DHCP lease-based updates).
- Run `dcdiag /test:dns` before and after any DNS change; alert on Netlogon 5774/5781.
- Enable scavenging on one server only so its effect is predictable and auditable.
