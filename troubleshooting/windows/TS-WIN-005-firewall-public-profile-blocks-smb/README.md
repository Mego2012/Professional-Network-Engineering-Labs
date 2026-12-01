# TS-WIN-005 — File server shares unreachable after reboot although the server pings

| Item | Value |
|---|---|
| Domain | Windows security (Windows Defender Firewall / NLA) |
| Difficulty | Intermediate |
| Systems | SRV-FS01 (10.0.100.21), DC01 (10.0.100.10), Hyper-V host HV01, client CL01 |
| Related module | [Windows Server — Windows Firewall](../../../windows-server/03-network-services/04-windows-firewall/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    CL["CL01<br/>10.0.10.50"] -- "TCP 445 ✗ / ICMP ✓" --> FS["SRV-FS01 10.0.100.21<br/>NIC profile: Public (fault)<br/>SMB-In rule: Domain only"]
    FS -. "NLA domain detection at boot<br/>(LDAP to DC — DC still booting)" .-> DC["DC01 10.0.100.10"]
    HV["HV01 Hyper-V host<br/>start order: SRV-FS01 0 s, DC01 +120 s"] --- FS
    HV --- DC
```

> **Ticket #7090 (Monday 07:30):** "Nobody can open the S: drive. The server answers
> ping. Patching reboot of the Hyper-V host was on Sunday night."

## Symptoms

| Works | Does not work |
|---|---|
| `ping srv-fs01` from any client | `\\srv-fs01\shares` → *The network path was not found* (0x80070035) |
| DNS resolution of srv-fs01 | `Test-NetConnection srv-fs01 -Port 445` fails; RDP (also Domain-only) fails too |
| Console logon at SRV-FS01 with domain account (cached) | Other servers on the same host that booted later are fine |

## Diagnostic Commands

**1. From a client — separate name, routing and port.**

```text
PS C:\> Resolve-DnsName srv-fs01.corp.example.com | Select Name, IPAddress
srv-fs01.corp.example.com 10.0.100.21
PS C:\> Test-NetConnection srv-fs01 -Port 445
ComputerName     : srv-fs01
RemoteAddress    : 10.0.100.21
PingSucceeded    : True
TcpTestSucceeded : False
```

Name and routing are fine; only TCP 445 fails → host firewall or service.

**2. On SRV-FS01 — is the service listening?**

```text
PS C:\> Get-NetTCPConnection -LocalPort 445 -State Listen | Select LocalAddress, LocalPort
LocalAddress LocalPort
------------ ---------
0.0.0.0            445
```

**3. Which network profile is active?**

```text
PS C:\> Get-NetConnectionProfile
Name             : Network
InterfaceAlias   : Ethernet
NetworkCategory  : Public
IPv4Connectivity : Internet
```

A domain-joined server on its LAN must show `NetworkCategory : DomainAuthenticated`.

**4. Which profiles does the SMB rule apply to?**

```text
PS C:\> Get-NetFirewallRule -Name FPS-SMB-In-TCP | Select Name, Enabled, Profile, Action
Name           Enabled Profile Action
----           ------- ------- ------
FPS-SMB-In-TCP    True  Domain  Allow

PS C:\> Get-NetFirewallProfile -Name Public -PolicyStore ActiveStore | Select Name, Enabled, DefaultInboundAction
Name   Enabled DefaultInboundAction
Public    True                Block
```

**5. Why did NLA not detect the domain? Check the event log around boot.**

```powershell
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-NetworkProfile/Operational'; StartTime=(Get-Date).AddDays(-1)} |
    Select-Object TimeCreated, Id, Message -First 5
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='NETLOGON'; Id=5719} -MaxEvents 1
```

```text
NETLOGON 5719: This computer was not able to set up a secure session with a domain
controller in domain CORP due to the following: There are currently no logon servers
available to service the logon request.
```

Event 5719 at boot time and `Get-VM -ComputerName HV01 | Select Name, AutomaticStartDelay`
showing DC01 with a 120 s delay confirm the race.

## Root Cause Analysis

Windows Firewall applies rules per **profile**; NLA picks the profile at network
change/boot. It chooses *DomainAuthenticated* only if it can reach a DC for the
computer's domain (LDAP). On Sunday HV01 started SRV-FS01 before DC01 (DC01 had a
120 s automatic start delay), NLA could not reach any DC, and categorised the network
as *Public*. NLA did not re-detect later, so the server stayed Public. The corporate
baseline (correctly) allows SMB-In only on the Domain profile, and Public's default
inbound action is Block → TCP 445 dropped. ICMP Echo is allowed on all profiles, which
is why ping misleadingly worked.

**Root cause:** stale *Public* network classification on SRV-FS01 caused by VM boot
order (file server before DC); the SMB rule is Domain-profile only by design.

## Correction

1. Re-detect the network (on SRV-FS01) with
   [`fixed/Repair-DomainNetworkProfile.ps1`](fixed/Repair-DomainNetworkProfile.ps1):
   ```powershell
   Restart-Service NlaSvc -Force      # or disable/enable the NIC
   ```
2. Fix the cause on the host: DC01 start delay 0 s, SRV-FS01 180 s
   (`.\Repair-DomainNetworkProfile.ps1 -HyperVHost HV01`).

```diff
 HV01 automatic start delays
-DC01      120 s
-SRV-FS01    0 s
+DC01        0 s
+SRV-FS01  180 s
 SRV-FS01 NIC Ethernet
-NetworkCategory Public
+NetworkCategory DomainAuthenticated
```

Do **not** "fix" it by enabling SMB-In for the Public/Any profile — that would expose
SMB whenever the server is on an untrusted network. Fault reproduction:
[`broken/Set-LabPublicProfileFault.ps1`](broken/Set-LabPublicProfileFault.ps1); state
descriptions in [`broken/`](broken/FirewallState-SRV-FS01-Broken.md) and
[`fixed/`](fixed/FirewallState-SRV-FS01-Fixed.md).

## Verification

```text
PS C:\> Get-NetConnectionProfile | Select InterfaceAlias, NetworkCategory
InterfaceAlias NetworkCategory
-------------- ---------------
Ethernet       DomainAuthenticated

PS C:\(CL01)> Test-NetConnection srv-fs01 -Port 445 | Select TcpTestSucceeded
TcpTestSucceeded : True
PS C:\(CL01)> Get-SmbConnection -ServerName srv-fs01
```

Reboot HV01 in the next maintenance window and confirm SRV-FS01 comes up
DomainAuthenticated without intervention.

## Lessons Learned

- When a port fails but ping works, check the **active profile** before touching rules.
- Boot order matters: DCs (and DNS) first, then member servers — set start delays /
  dependencies on hypervisors and clusters.
- Alert on servers whose NIC is not `DomainAuthenticated` (simple scheduled
  `Get-NetConnectionProfile` check).
- Keep firewall rules scoped to the Domain profile; never widen scope to fix a
  classification problem.
