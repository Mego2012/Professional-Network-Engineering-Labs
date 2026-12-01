# TS-WIN-007 — Clients in the new building get APIPA addresses from the new DHCP server

| Item | Value |
|---|---|
| Domain | Windows network services (DHCP) |
| Difficulty | Beginner |
| Systems | DHCP02 (10.0.100.13, new), DHCP01 (10.0.100.12), DC01, Building 2 clients (10.2.10.0/24) |
| Related module | [Windows Server — DHCP and IPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    C["Building 2 clients<br/>VLAN 10 — 10.2.10.0/24"] --> SVI["BLDG2-DSW1 Vlan10 10.2.10.1<br/>ip helper-address 10.0.100.13"]
    SVI -- "relayed DHCPDISCOVER (giaddr 10.2.10.1)" --> D2["DHCP02 10.0.100.13<br/>scope 10.2.10.0/24<br/>NOT authorized (fault)"]
    D2 -. "authorization check (LDAP)" .-> AD["AD configuration partition<br/>CN=NetServices"]
```

> **Ticket #7144:** "Building 2 opened today. Every PC shows *Unidentified network*
> with a 169.254 address. The network team swears the relay works."

## Symptoms

| Works | Does not work |
|---|---|
| Building 1 clients (served by DHCP01) | All Building 2 clients get 169.254.x.x (APIPA) |
| Static-IP devices in Building 2 reach the network | DHCP02 scope shows 0 addresses in use |
| Relay: discovers do arrive at DHCP02 (packet capture) | DHCP02 never sends an OFFER |

## Diagnostic Commands

**1. Client view.**

```text
C:\> ipconfig /all | findstr /C:"Autoconfiguration IPv4" /C:"DHCP Enabled"
   DHCP Enabled. . . . . . . . . . . : Yes
   Autoconfiguration IPv4 Address. . : 169.254.31.7(Preferred)
```

**2. Prove the relay delivers to the server (on DHCP02).**

```text
PS C:\> pktmon filter add -p 67
PS C:\> pktmon start --capture --pkt-size 0 ; Start-Sleep 30 ; pktmon stop
PS C:\> pktmon etl2txt PktMon.etl | Select-String "10.2.10.1"
... IP: 10.2.10.1.67 > 10.0.100.13.67: UDP, length 300  (BOOTP/DHCP Request)
```

Discovers arrive from giaddr 10.2.10.1 — the network side is fine.

**3. Is the server allowed to lease?**

```text
PS C:\> Get-DhcpServerInDC
IPAddress     DnsName
---------     -------
10.0.100.12   dhcp01.corp.example.com
```

DHCP02 is not in the authorized list.

**4. The service says so itself.**

```powershell
Get-WinEvent -ComputerName DHCP02 -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-DHCP-Server'; Id=1046} -MaxEvents 1 |
    Format-List TimeCreated, Message
```

```text
The DHCP/BINL service on the local machine, belonging to the Windows Administrative
domain corp.example.com, has determined that it is not authorized to serve clients
on this network for the Windows domain: corp.example.com.
```

**5. Scope and statistics.**

```text
PS C:\> Get-DhcpServerv4Scope -ComputerName DHCP02 | Select ScopeId, Name, State
ScopeId     Name          State
10.2.10.0   BLDG2-USERS   Active
PS C:\> Get-DhcpServerv4ScopeStatistics -ComputerName DHCP02
ScopeId     Free   InUse  PercentageInUse
10.2.10.0   230    0      0
```

## Root Cause Analysis

To stop rogue DHCP servers, a **domain-joined** Windows DHCP server checks
`CN=NetServices,CN=Services,CN=Configuration,...` at start-up (and periodically,
default every 60 min). If its name/IP is not listed it refuses to lease and logs event
1046. The installer completed role installation and scope creation but skipped the
post-install wizard step "Authorize", which needs Enterprise Admins rights the
installing technician did not have.

**Root cause:** DHCP02 is not authorized in Active Directory
([`broken/DhcpAuthorization-Broken.json`](broken/DhcpAuthorization-Broken.json)).

## Correction

Run [`fixed/Approve-DhcpServerInAD.ps1`](fixed/Approve-DhcpServerInAD.ps1) as an
Enterprise Admin (fault reproduction:
[`broken/Set-LabDhcpUnauthorized.ps1`](broken/Set-LabDhcpUnauthorized.ps1)).

```diff
 Authorized DHCP servers (AD)
  dhcp01.corp.example.com  10.0.100.12
+ dhcp02.corp.example.com  10.0.100.13
```

```powershell
Add-DhcpServerInDC -DnsName dhcp02.corp.example.com -IPAddress 10.0.100.13
Restart-Service -Name DHCPServer          # on DHCP02, to re-check immediately
```

## Verification

```text
PS C:\> Get-DhcpServerInDC
IPAddress     DnsName
10.0.100.12   dhcp01.corp.example.com
10.0.100.13   dhcp02.corp.example.com

PS C:\> Get-WinEvent -ComputerName DHCP02 -FilterHashtable @{LogName='System'; Id=1044} -MaxEvents 1
... is authorized to serve clients on this network ...

C:\(client)> ipconfig /renew & ipconfig | findstr IPv4
   IPv4 Address. . . . . . . . . . . : 10.2.10.21
PS C:\> Get-DhcpServerv4Lease -ComputerName DHCP02 -ScopeId 10.2.10.0 | Select IPAddress, HostName
```

Confirm DHCP01 is unaffected and that only one server answers for 10.2.10.0/24 (or
configure DHCP failover between DHCP01 and DHCP02).

## Lessons Learned

- Authorization is part of the DHCP build checklist; delegate it to a
  limited group via the NetServices container if technicians cannot be Enterprise
  Admins.
- When clients get APIPA, split the problem: did the request reach the server
  (capture/statistics), and did the server answer (events 1046/1044/1056)?
- Workgroup (non-domain) Windows DHCP servers are not checked and will lease even when
  unauthorized — another reason to keep DHCP servers domain-joined.
