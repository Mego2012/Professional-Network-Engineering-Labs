# 03-02 — DHCP and IPAM

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage Windows Server networking (DHCP, IPAM)"; Legacy MCSA mapping: 70-741 (Implement DHCP; Implement IPAM).

> DHCP failover, policies and IPAM are fully supported in Windows Server 2022/2025.
> The MCSA 70-741 exam that covered them retired on 2021-01-31. IPAM still exists but
> receives no new features; large estates increasingly use Azure-based or third-party
> DDI tooling. Treat IPAM as current-but-mature technology.

## Learning Objectives

- Explain the DORA exchange, lease renewal timers (T1 50 %, T2 87.5 %) and why relay agents are needed across subnets.
- Install and **authorize** a DHCP server in Active Directory, and explain what happens to an unauthorized server.
- Create IPv4 scopes, exclusions, reservations, superscopes and options at server, scope and reservation level.
- Deploy DHCP failover in **load-balance** and **hot-standby** modes and explain MCLT, state transitions and the shared secret.
- Configure DHCP relay on Cisco IOS (`ip helper-address`) and on Windows RRAS.
- Configure DHCPv6 (stateful and stateless) and its interaction with router advertisements (M/O flags).
- Provision IPAM with the GPO-based method and use it to monitor DHCP/DNS servers and address utilisation.

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-741 (retired 2021-01-31) | Implement DHCP (scopes, options, failover, policies, relay, DHCPv6); Implement IPAM (provisioning, server discovery, address space management) | Historical mapping |
| Modern — AZ-802 *Windows Server Administrator Associate* | Networking skill area: implement and manage DHCP and IPAM on Windows Server | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### DORA and lease timers

```mermaid
sequenceDiagram
    participant C as Client (0.0.0.0)
    participant R as Relay (R1 Gi2 10.0.10.1)
    participant S as DHCP server 10.0.100.21
    C->>R: DHCPDISCOVER (broadcast, UDP 68→67)
    R->>S: DISCOVER unicast, giaddr=10.0.10.1
    S->>R: DHCPOFFER 10.0.10.100 (scope chosen by giaddr)
    R->>C: OFFER
    C->>R: DHCPREQUEST (broadcast, server identifier 10.0.100.21)
    R->>S: REQUEST
    S->>R: DHCPACK (lease 8 days, options 3/6/15)
    R->>C: ACK
    Note over C,S: T1 = 50 % → unicast renew to server; T2 = 87.5 % → broadcast rebind to any server
```

The relay sets **giaddr** to the address of the interface on which the broadcast arrived. The Windows server selects the scope whose subnet contains giaddr — that is why a missing or wrong helper address produces "no offer", and why superscopes are needed when one interface carries several subnets (primary + secondary IP).

### Authorization

In an AD domain, the DHCP Server service checks the `CN=NetServices,CN=Services,CN=Configuration` container at start-up and periodically. A domain-joined server that is not listed **does not lease addresses** (event 1046). Only Enterprise Admins (or delegated principals) can authorize. Workgroup DHCP servers will stop leasing if they detect an authorized server on the subnet (rogue detection).

### Scopes, exclusions, reservations and option precedence

| Object | Purpose |
|---|---|
| Scope | Contiguous range for one subnet, plus lease duration |
| Exclusion range | Addresses inside the range never offered (static servers, printers) |
| Reservation | Fixed address for a MAC (`ClientId`); can carry its own options |
| Superscope | Groups scopes served on the same physical segment (multinet) |
| Multicast scope | MADCAP, 224.0.0.0/4 — rarely used |
| Policy | Conditional options/ranges by vendor class, user class, MAC, FQDN, relay agent info |

Options precedence (most specific wins): **Reservation → Policy (scope) → Scope → Policy (server) → Server**.

| Option | Name | Typical value |
|---|---|---|
| 003 | Router | 10.0.10.1 |
| 006 | DNS Servers | 10.0.100.10, 10.0.100.11 |
| 015 | DNS Domain Name | corp.example.com |
| 042 | NTP Servers | 10.0.100.10 |
| 043 / 060 | Vendor-specific / class identifier | Wireless APs, PXE |
| 066 / 067 | Boot server / boot file | Legacy PXE (prefer WDS/ConfigMgr IP helpers) |
| 150 | TFTP server (Cisco) | IP phones |

### DHCP failover

Failover (RFC draft-based, Windows Server 2012+) replicates leases between **exactly two** servers per relationship, per scope.

| Mode | Behaviour | Use |
|---|---|---|
| Load balance (default 50/50) | Both serve clients; split by hash of MAC (RFC 3074) | Two servers in the same site |
| Hot standby | Active serves; standby holds a reserve (default 5 %) of addresses to use only if partner is down | Branch with central standby |

Important parameters:

- **MCLT (Maximum Client Lead Time)** — how far a server may extend a lease beyond what the partner knows; also how long a server in *PARTNER DOWN* waits before taking over the whole pool. Default 1 hour.
- **State switchover interval** — automatic transition from *COMMUNICATION INTERRUPTED* to *PARTNER DOWN* after N minutes (off by default).
- **Shared secret** — HMAC-MD5 authentication of failover messages (TCP 647).
- **States:** NORMAL, COMMUNICATION INTERRUPTED, PARTNER DOWN, RECOVER, RECOVER WAIT, RECOVER DONE.

Failover replaces the older **80/20 split-scope** design. Server-level options are *not* replicated — configure them on both servers or use scope options.

```mermaid
flowchart LR
    CL["Clients VLAN 10<br/>10.0.10.0/24"] --> R1["R1 Gi2 10.0.10.1<br/>ip helper-address x2"]
    R1 -- "unicast relay" --> D1["SRV-DHCP01<br/>10.0.100.21<br/>Active 50 %"]
    R1 -- "unicast relay" --> D2["SRV-DHCP02<br/>10.0.100.22<br/>Active 50 %"]
    D1 <-- "failover TCP 647<br/>lease updates, shared secret" --> D2
```

### Dynamic DNS registration

By default Windows clients register their own A record and the DHCP server registers the PTR. With secure zones, set the DHCP server to register on behalf of clients using a dedicated, low-privilege account (`Set-DhcpServerDnsCredential`) so records are not owned by the DHCP computer account — important when two failover partners both update the same records. Avoid putting DHCP servers that run on DCs in the DnsUpdateProxy group without a credential.

### DHCPv6

| Mode | RA flags | DHCPv6 provides |
|---|---|---|
| SLAAC only | M=0, O=0 | Nothing (RDNSS in RA may provide DNS) |
| Stateless DHCPv6 | M=0, O=1 | Options only (DNS, domain list) |
| Stateful DHCPv6 | M=1 | Addresses + options |

Windows DHCPv6 never sends a default gateway — that always comes from router advertisements. Relay on Cisco: `ipv6 dhcp relay destination 2001:db8:0:100::21`.

### IPAM

IPAM discovers and manages DHCP, DNS, DC and NPS servers in one or more forests and tracks address blocks, ranges and individual addresses.

| Element | Detail |
|---|---|
| Server placement | Member server; **cannot** be a domain controller; one IPAM server per forest for management (multiple allowed) |
| Database | Windows Internal Database or SQL Server |
| Provisioning | **Group Policy based** (recommended): `Invoke-IpamGpoProvisioning` creates three GPOs (`<prefix>_DHCP`, `<prefix>_DNS`, `<prefix>_DC_NPS`) that grant the IPAM server access, open firewall rules and share audit logs; or **manual** |
| Discovery | `Add-IpamDiscoveryDomain`, then managed servers must be marked *Managed* and have the GPO applied |
| Security groups | IPAM Administrators, IPAM ASM Administrators, IPAM MSM Administrators, IPAM IP Audit Administrators, IPAM Users |

## Configuration Reference

```powershell
# Install, create the local security groups, authorize in AD
Install-WindowsFeature -Name DHCP -IncludeManagementTools
Add-DhcpServerSecurityGroup
Add-DhcpServerInDC -DnsName 'srv-dhcp01.corp.example.com' -IPAddress 10.0.100.21
# Suppress the Server Manager post-install notification
Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name 'ConfigurationState' -Value 2

# Server-level options (not replicated by failover)
Set-DhcpServerv4OptionValue -DnsServer 10.0.100.10,10.0.100.11 -DnsDomain 'corp.example.com'

# Scope, exclusion, router option, reservation
Add-DhcpServerv4Scope -Name 'VLAN10-USERS' -StartRange 10.0.10.1 -EndRange 10.0.10.254 `
    -SubnetMask 255.255.255.0 -LeaseDuration 8.00:00:00 -State Active
Add-DhcpServerv4ExclusionRange -ScopeId 10.0.10.0 -StartRange 10.0.10.1 -EndRange 10.0.10.49
Set-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -Router 10.0.10.1
Add-DhcpServerv4Reservation -ScopeId 10.0.10.0 -IPAddress 10.0.10.60 -ClientId '00-15-5D-0A-0A-60' -Name 'PRN-FLOOR1'

# Superscope for a multinet segment
Add-DhcpServerv4Superscope -SuperscopeName 'FLOOR1-MULTINET' -ScopeId 10.0.10.0,10.0.11.0

# Failover — load balance 50/50 (secret obtained securely, see lab script)
Add-DhcpServerv4Failover -Name 'DHCP01-DHCP02' -PartnerServer 'srv-dhcp02.corp.example.com' `
    -ScopeId 10.0.10.0 -LoadBalancePercent 50 -MaxClientLeadTime 01:00:00 `
    -AutoStateTransition $true -StateSwitchInterval 00:30:00 -SharedSecret $plainSecret

# Failover — hot standby alternative
Add-DhcpServerv4Failover -Name 'HQ-BR1-STANDBY' -PartnerServer 'srv-dhcp02.corp.example.com' `
    -ScopeId 10.1.10.0 -ServerRole Active -ReservePercent 5 -SharedSecret $plainSecret

# DNS dynamic updates on behalf of clients
Set-DhcpServerv4DnsSetting -DynamicUpdates Always -DeleteDnsRROnLeaseExpiry $true -UpdateDnsRRForOlderClients $true
Set-DhcpServerDnsCredential -Credential (Get-Credential 'CORP\svc-dhcpdns') -ComputerName 'srv-dhcp01.corp.example.com'

# DHCPv6 stateful scope
Add-DhcpServerv6Scope -Prefix 2001:db8:0:10:: -Name 'VLAN10-V6' -PreferredLifeTime 4.00:00:00 -ValidLifeTime 8.00:00:00
Set-DhcpServerv6OptionValue -Prefix 2001:db8:0:10:: -DnsServer 2001:db8:0:100::10 -DomainSearchList 'corp.example.com'

# IPAM (on member server SRV-IPAM01)
Install-WindowsFeature -Name IPAM -IncludeManagementTools
Invoke-IpamServerProvisioning -ProvisioningMethod Automatic -GpoPrefix 'IPAM'
Invoke-IpamGpoProvisioning -Domain 'corp.example.com' -GpoPrefixName 'IPAM' -IpamServerFqdn 'srv-ipam01.corp.example.com'
Add-IpamDiscoveryDomain -Name 'corp.example.com' -DiscoverDc $true -DiscoverDns $true -DiscoverDhcp $true
```

Cisco IOS relay (router or SVI):

```text
interface GigabitEthernet2
 description VLAN10-USERS
 ip address 10.0.10.1 255.255.255.0
 ip helper-address 10.0.100.21
 ip helper-address 10.0.100.22
 ipv6 address 2001:DB8:0:10::1/64
 ipv6 nd managed-config-flag
 ipv6 dhcp relay destination 2001:DB8:0:100::21
```

`ip helper-address` also forwards other UDP broadcasts (TFTP 69, DNS 53, TACACS 49, NetBIOS 137/138, time 37) unless restricted with `no ip forward-protocol udp <port>`.

## Verification Commands

| Command | Look for |
|---|---|
| `Get-DhcpServerInDC` | Both servers listed (authorized) |
| `Get-DhcpServerv4Scope` | State Active, correct mask, lease duration |
| `Get-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -All` | Option 3 at scope level, 6/15 inherited from server |
| `Get-DhcpServerv4ScopeStatistics` | PercentageInUse, Free, Reserved |
| `Get-DhcpServerv4Lease -ScopeId 10.0.10.0` | Client leases, AddressState (Active, ActiveReservation) |
| `Get-DhcpServerv4Failover` | State Normal, Mode LoadBalance/HotStandby, LoadBalancePercent, MCLT |
| `Invoke-DhcpServerv4FailoverReplication -Name DHCP01-DHCP02` | Re-syncs scope configuration (not leases) to partner |
| `Get-DhcpServerv4DnsSetting` | DynamicUpdates, DeleteDnsRROnLeaseExpiry |
| `Get-WinEvent -LogName 'Microsoft-Windows-Dhcp-Server/Operational' -MaxEvents 20` | Authorization, failover state events |
| `show ip interface GigabitEthernet2` (IOS) | "Helper addresses are 10.0.100.21 10.0.100.22" |
| `debug ip dhcp server packet` / `debug ip udp` (IOS, lab only) | Relayed DISCOVER/OFFER |
| Client: `ipconfig /all`, `ipconfig /release` + `/renew` | DHCP server, lease times, options |
| `Get-IpamServerInventory` | Managed servers, ManageabilityStatus, access status |

## Troubleshooting

| Symptom | Likely cause | Diagnostic / fix |
|---|---|---|
| Clients get APIPA 169.254.x.x | Server not authorized (event 1046), service stopped, no relay, scope deactivated or exhausted | `Get-DhcpServerInDC`, `Get-DhcpServerv4ScopeStatistics`, `show ip interface` |
| Clients get an address but cannot leave the subnet | Option 003 missing or wrong | `Get-DhcpServerv4OptionValue -ScopeId ... -All` |
| Clients on remote VLAN only get addresses when one server is up | Helper address points to one server only | Add both helpers |
| Failover state COMMUNICATION INTERRUPTED | TCP 647 blocked, time skew > 1 minute, partner down | `Test-NetConnection srv-dhcp02 -Port 647`, `w32tm /query /status` |
| Failover creation fails "secret mismatch" / auth failure | Different shared secret or replication of mismatched scope config | Re-create relationship |
| Duplicate addresses | Overlapping scopes on two non-failover servers, static IP inside range | Exclusions, conflict detection `Set-DhcpServerSetting -ConflictDetectionAttempts 2` |
| Wrong scope assigned | Helper on wrong interface / giaddr from secondary IP | Superscope, check interface primary IP |
| IPAM shows "Blocked" access | GPOs not applied or server not set to Managed | `gpupdate /force` on target, `Set-IpamServerInventory -ManageabilityStatus Managed` |

## Knowledge Check

**Q1.** A newly installed, domain-joined DHCP server has an active scope but never leases addresses. What is the most likely reason?

<details><summary>Answer</summary>

It is not authorized in AD. The service logs event 1046 and stays silent. Authorize it with `Add-DhcpServerInDC` (Enterprise Admin rights) and restart the service.

</details>

**Q2.** How does a Windows DHCP server pick the scope for a relayed DISCOVER?

<details><summary>Answer</summary>

It uses the giaddr field inserted by the relay agent: the scope (or superscope) containing giaddr is used. For local broadcasts it uses the subnet of the interface that received the packet.

</details>

**Q3.** What is the difference between load-balance and hot-standby failover?

<details><summary>Answer</summary>

In load-balance both servers answer, splitting clients by a MAC hash according to the load-balance percentage. In hot standby only the active server answers; the standby keeps a reserve percentage of free addresses and serves new clients only when the partner is down (fully taking over after MCLT in PARTNER DOWN state).

</details>

**Q4.** Which option values are not replicated by DHCP failover?

<details><summary>Answer</summary>

Server-level options and server-level policies. Only scope-level configuration (options, reservations, exclusions, scope policies) is replicated. Configure server options on both partners, or use scope options.

</details>

**Q5.** What is MCLT?

<details><summary>Answer</summary>

Maximum Client Lead Time — the maximum time one server may extend a lease beyond the expiry known to its partner. It also defines how long a server in PARTNER DOWN waits before claiming the partner's free addresses.

</details>

**Q6.** In what order are DHCP options applied?

<details><summary>Answer</summary>

Reservation options override scope-level policy options, which override scope options, which override server-level policy options, which override server options.

</details>

**Q7.** A DHCPv6 stateful scope is configured but clients only receive SLAAC addresses. What is missing?

<details><summary>Answer</summary>

The router must advertise M=1 (`ipv6 nd managed-config-flag`) and relay to the DHCPv6 server (`ipv6 dhcp relay destination`) if the server is remote. Clients follow the RA flags.

</details>

**Q8.** Why must an IPAM server not be a domain controller, and what does GPO-based provisioning create?

<details><summary>Answer</summary>

Installing IPAM on a DC is unsupported (IPAM needs to be granted access to DCs as a separate principal and its security model conflicts with DC permissions). GPO provisioning creates three GPOs (`<prefix>_DHCP`, `<prefix>_DNS`, `<prefix>_DC_NPS`) that configure group memberships, firewall rules and share/log permissions on managed servers.

</details>

**Q9.** Which UDP services does `ip helper-address` forward by default on IOS?

<details><summary>Answer</summary>

TFTP (69), DNS (53), Time (37), TACACS (49), NetBIOS name (137) and datagram (138), BOOTP/DHCP (67/68). Restrict with `no ip forward-protocol udp <port>`.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-03-02-dhcp-failover](labs/win-lab-03-02-dhcp-failover/README.md) | Fundamentals | Install and authorize two DHCP servers, first scope with reservation, load-balance failover, Cisco relay to both, secure DNS registration and GPO-provisioned IPAM |
| [win-lab-03-02-02-dhcp-multiscope-policies-ipv6](labs/win-lab-03-02-02-dhcp-multiscope-policies-ipv6/README.md) | Intermediate | Multi-subnet design behind an IOSv relay: superscope for a secondary subnet, vendor-class and MAC-OUI policies with option 150, printer reservations, name protection and stateful DHCPv6 relay |
| [win-lab-03-02-04-dhcp-hot-standby-failover-operations](labs/win-lab-03-02-04-dhcp-hot-standby-failover-operations/README.md) | Intermediate | Hot standby with reserve, MCLT and auto switchover; HA design comparison; configuration replication; four faults incl. a partner-down decision |
| [win-lab-03-02-03-dhcp-failover-recovery-rogue](labs/win-lab-03-02-03-dhcp-failover-recovery-rogue/README.md) | Advanced | Failover state machine under failure (PARTNER-DOWN, MCLT, recovery), partner rebuild from export, reservation drift and time skew, rogue DHCP containment with IOSvL2 DHCP snooping |
| [win-lab-03-02-05-dhcp-scope-fault-hunt](labs/win-lab-03-02-05-dhcp-scope-fault-hunt/README.md) | Advanced | Scope fault hunt: exclusions and conflicts, option precedence, pool exhaustion, filters, reservations and vendor-class policies |

Related: [DNS Server](../01-dns-server/README.md), CCNA [IP services (DHCP/DNS/NAT/NTP)](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md).

### References

- Microsoft Learn — DHCP overview: <https://learn.microsoft.com/windows-server/networking/technologies/dhcp/dhcp-top>
- Microsoft Learn — DHCP failover: <https://learn.microsoft.com/windows-server/networking/technologies/dhcp/dhcp-failover>
- Microsoft Learn — DhcpServer module: <https://learn.microsoft.com/powershell/module/dhcpserver/>
- Microsoft Learn — IPAM: <https://learn.microsoft.com/windows-server/networking/technologies/ipam/ipam-top>
- RFC 2131 (DHCP), RFC 2132 (options), RFC 3046 (relay agent information), RFC 3074 (load balancing), RFC 8415 (DHCPv6)

## ملخص بالعربية

يوزّع DHCP العناوين عبر تبادل **DORA** (Discover, Offer, Request, Ack). عندما يكون العميل في شبكة فرعية مختلفة عن الخادم يجب تفعيل **relay** على الموجّه (`ip helper-address` في Cisco)، ويضع الموجّه عنوانه في الحقل giaddr ليختار الخادم الـ scope الصحيح.

في بيئة Active Directory يجب **authorize** لخادم DHCP باستخدام `Add-DhcpServerInDC`، وإلا فلن يوزّع أي عنوان. الـ scope يحدد نطاق العناوين ومدة الإيجار، والـ exclusions تستبعد العناوين الثابتة، والـ reservations تثبت عنواناً لجهاز حسب MAC. ترتيب أولوية الخيارات: reservation ثم policy ثم scope ثم server. الخيار 003 (Router) ضروري للخروج من الشبكة.

**DHCP failover** يربط خادمين فقط: وضع **load balance** يوزع العملاء بينهما، ووضع **hot standby** يجعل خادماً احتياطياً. قيمة MCLT تحدد مدة الانتظار قبل الاستيلاء الكامل، وخيارات مستوى الخادم لا تتكرر بين الشريكين.

يعمل DHCPv6 حسب أعلام RA (M و O)، ولا يوزّع البوابة الافتراضية. أما **IPAM** فيُثبَّت على خادم عضو (ليس DC) ويُجهَّز بطريقة GPO لإدارة خوادم DHCP وDNS ومراقبة استخدام العناوين.
