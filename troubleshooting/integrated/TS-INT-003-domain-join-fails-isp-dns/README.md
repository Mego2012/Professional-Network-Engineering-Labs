# TS-INT-003 — Branch PCs cannot join the domain although HQ is reachable

| Item | Value |
|---|---|
| Domain | Integrated (Cisco IOS DHCP ↔ Active Directory DNS) |
| Difficulty | Intermediate |
| Systems | BR1-R1 (IOSv, DHCP server + local Internet breakout), BR1-SW1 (IOSvL2), DC01/DC02 (10.0.100.10/.11), client CL-BR1-05 |
| Related module | [Windows Server — Trusts and DNS Integration](../../../windows-server/02-active-directory/05-trusts-and-dns-integration/) |
| Validation status | Static review — not executed on an emulator or lab host |

## Scenario

```mermaid
flowchart LR
    CL["CL-BR1-05<br/>10.1.10.x via DHCP"] --> SW["BR1-SW1<br/>VLAN 10"]
    SW -- "Gi0/0 ⇄ BR1-R1 Gi0/0 10.1.10.1" --> R1["BR1-R1<br/>DHCP pool BR1-USERS<br/>dns-server ?? (fault)"]
    R1 -- "Gi0/1 10.255.1.2 ⇄ HQ (10.0.0.0/8)" --> HQ["HQ: DC01 10.0.100.10<br/>DC02 10.0.100.11"]
    R1 -- "Gi0/2 198.51.100.2 — NAT / local Internet" --> ISP["ISP1<br/>resolver 198.51.100.53"]
```

> **Ticket #8090 (Branch 1 roll-out):** "None of the 12 new PCs can join
> `corp.example.com`. Error: *An Active Directory Domain Controller (AD DC) for the
> domain "corp.example.com" could not be contacted.* Internet works, and we can ping
> DC01."

## Symptoms

| Works | Does not work |
|---|---|
| Ping 10.0.100.10 (DC01) by IP from the branch | `Add-Computer -DomainName corp.example.com` fails |
| Internet browsing (local breakout, NAT) | `nslookup dc01.corp.example.com` → *Non-existent domain* |
| Existing branch printer with static IP | `nltest /dsgetdc:corp.example.com` → ERROR_NO_SUCH_DOMAIN |

Network reachability to the DC is proven by IP; the failure is in **locating** the
DC, which is pure DNS.

## Diagnostic Commands

**1. Client DNS configuration.**

```text
PS C:\> Get-DnsClientServerAddress -InterfaceAlias Ethernet -AddressFamily IPv4
InterfaceAlias Interface Index AddressFamily ServerAddresses
-------------- --------------- ------------- ---------------
Ethernet                    12 IPv4          {198.51.100.53}
PS C:\> ipconfig /all | findstr /C:"DHCP Server" /C:"DNS Servers"
   DHCP Server . . . . . . . . . . . : 10.1.10.1
   DNS Servers . . . . . . . . . . . : 198.51.100.53
```

DNS comes from DHCP, served by BR1-R1, and it is the **ISP's resolver**.

**2. The query the join depends on.**

```text
PS C:\> Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com
Resolve-DnsName : _ldap._tcp.dc._msdcs.corp.example.com : DNS name does not exist
PS C:\> Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com -Server 10.0.100.10 | Select NameTarget, Port
NameTarget            Port
dc01.corp.example.com  389
dc02.corp.example.com  389
```

Asking DC01 directly works → AD DNS is healthy; the client is just asking the wrong
server.

**3. Detail from the join log.**

```text
C:\> findstr /i "DsGetDcName" %windir%\debug\dcpromo.log %windir%\debug\NetSetup.LOG
NetpDsGetDcName: failed to find a DC in the specified domain: 0x54b, last error is 0x0
NetpValidateName: ... DNS name 'corp.example.com' ... RCODE_NAME_ERROR
```

**4. Find the source of the setting on BR1-R1.**

```text
BR1-R1# show running-config | section ip dhcp pool
ip dhcp pool BR1-USERS
 network 10.1.10.0 255.255.255.0
 default-router 10.1.10.1
 dns-server 198.51.100.53
 domain-name corp.example.com
 lease 2
BR1-R1# show ip dhcp binding | include 10.1.10.25
10.1.10.25      0100.5079.6668.25       Dec 03 2026 09:02 AM    Automatic  Active     GigabitEthernet0/0
```

## Root Cause Analysis

Domain join (and every later logon, GPO and Kerberos request) starts with the DC
locator querying SRV records in the AD zone. The branch router was built with the
ISP's resolver in its DHCP pool — copied from the ISP's turn-up sheet so that local
Internet breakout "works fast". Public resolvers know nothing about the private
`corp.example.com` zone, so the SRV query returns NXDOMAIN and the join fails, even
though routing to the DCs is fine.

**Root cause:** `dns-server 198.51.100.53` in the BR1-R1 DHCP pool BR1-USERS instead
of the AD-integrated DNS servers 10.0.100.10 and 10.0.100.11.

## Correction

BR1-R1 ([`fixed/BR1-R1.cfg`](fixed/BR1-R1.cfg); broken in [`broken/BR1-R1.cfg`](broken/BR1-R1.cfg)):

```diff
 ip dhcp pool BR1-USERS
- dns-server 198.51.100.53
+ dns-server 10.0.100.10 10.0.100.11
```

DCs: make sure they resolve Internet names via a forwarder
([`fixed/Set-DcDnsForwarder.ps1`](fixed/Set-DcDnsForwarder.ps1)). Clients renew
(`ipconfig /renew`) to pick up the new option 6; client states in
[`broken/CL-BR1-DnsClient-Broken.json`](broken/CL-BR1-DnsClient-Broken.json) →
[`fixed/CL-BR1-DnsClient-Fixed.json`](fixed/CL-BR1-DnsClient-Fixed.json).

If WAN resilience for DNS is required, deploy a DC/DNS server (or RODC) at the branch
and list it first — never add a public resolver as secondary, because clients may use
it at any time and intermittently fail.

## Verification

```text
C:\> ipconfig /renew & ipconfig /all | findstr "DNS Servers"
   DNS Servers . . . . . . . . . . . : 10.0.100.10
                                       10.0.100.11
C:\> nltest /dsgetdc:corp.example.com
           DC: \\DC02.corp.example.com
      Address: \\10.0.100.11
The command completed successfully
```

```powershell
Add-Computer -DomainName corp.example.com -OUPath 'OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com' `
    -Credential (Get-Credential CORP\svc-join) -Restart
Resolve-DnsName www.example.net      # Internet names still resolve (through DC forwarders)
```

## Lessons Learned

- Domain clients use **only** AD DNS; Internet resolution belongs to the DNS servers'
  forwarders.
- Build branch DHCP pools from the same template as HQ; validate option 6 during
  site acceptance (`ipconfig /all` on a test client).
- "Can ping the DC but cannot join" → check DNS before firewalls.
- Consider DHCP on Windows (centralised with relays) for consistent options and
  dynamic DNS registration, see
  [TS-INT-002](../TS-INT-002-dhcp-helper-points-to-wrong-server/README.md).
