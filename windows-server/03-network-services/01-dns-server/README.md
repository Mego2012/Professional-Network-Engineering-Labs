# 03-01 — DNS Server on Windows Server

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage Windows Server networking (DNS)"; Legacy MCSA mapping: 70-741 (Networking with Windows Server 2016) — Implement DNS, Implement advanced DNS solutions.

> MCSA 70-741 retired on 2021-01-31. Every DNS feature in this module (AD-integrated zones,
> DNSSEC, DNS policies, scavenging) is still current in Windows Server 2022 and 2025; only
> the exam that used to test it is legacy.

## Learning Objectives

After this module you will be able to:

- Explain recursive versus iterative resolution and how a Windows DNS server chooses between forwarders, conditional forwarders and root hints.
- Create primary, secondary, stub and Active Directory-integrated zones and choose the correct replication scope (domain, forest, legacy, custom partition).
- Secure zone transfers and dynamic updates, and sign a zone with DNSSEC (KSK/ZSK, trust anchors, NRPT for validation on clients).
- Configure aging and scavenging without deleting live records.
- Build DNS policies (client subnets, zone scopes) for split-brain and geo-aware answers.
- Troubleshoot name resolution with `Resolve-DnsName`, `nslookup`, the DNS debug/analytic logs and `Test-DnsServer`.

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-741 (retired 2021-01-31) | "Implement Domain Name System (DNS)": install/configure DNS servers, create and configure zones and records, DNSSEC, DNS policies, scavenging | Historical mapping only |
| Modern — AZ-802 *Windows Server Administrator Associate* | Networking skill area: implement and manage DNS on Windows Server, integrate on-premises DNS with Azure (Azure DNS Private Resolver, conditional forwarding) | Confirm current objective wording on learn.microsoft.com — AZ-802 replaced AZ-800/AZ-801 on 2026-09-30 |

## Key Concepts

### Resolution path of a Windows DNS server

When a query arrives, the DNS Server service walks this decision list in order:

1. **Authoritative data** — if it hosts the zone (primary, secondary or AD-integrated), it answers authoritatively (`aa` flag).
2. **Cache** — a cached positive or negative answer within its TTL.
3. **Conditional forwarders** — if the name matches a conditional forwarder domain, the query goes only to those servers.
4. **Stub zone / delegation** — the server follows the NS records it knows for that child or remote zone.
5. **Forwarders** — the global forwarder list (tried in order, each with a timeout, default 3 s).
6. **Root hints** — iterative resolution from the root, unless *Use root hints if no forwarders are available* is disabled (`-UseRootHint $false`).

```mermaid
flowchart TD
    Q["Client query<br/>www.partner.example.org"] --> A{"Authoritative<br/>zone?"}
    A -- yes --> R1["Answer (aa)"]
    A -- no --> C{"In cache?"}
    C -- yes --> R2["Cached answer"]
    C -- no --> CF{"Conditional<br/>forwarder match?"}
    CF -- yes --> R3["Query listed masters only"]
    CF -- no --> S{"Stub zone /<br/>delegation?"}
    S -- yes --> R4["Query zone NS"]
    S -- no --> F{"Forwarders<br/>configured?"}
    F -- yes --> R5["Recursive query to forwarder"]
    F -- "no / all timed out" --> RH{"UseRootHint?"}
    RH -- yes --> R6["Iterate from root hints"]
    RH -- no --> R7["SERVFAIL"]
```

### Zone types

| Zone type | Storage | Writable | Typical use |
|---|---|---|---|
| Primary (file-backed) | `%SystemRoot%\System32\dns\<zone>.dns` | Yes, on one server | Standalone/DMZ DNS, lab zones |
| Secondary | Zone file, read-only copy via AXFR/IXFR | No | Off-site/DMZ redundancy, non-AD resolvers |
| Stub | SOA, NS and glue A records only, refreshed from masters | No | Track name servers of a partner or child zone that may change |
| AD-integrated primary | AD partition (DomainDnsZones/ForestDnsZones/domain/custom) | Yes, on every DC hosting it (multi-master) | Default for any AD domain |
| Conditional forwarder | Server config or AD (if replicated) | n/a | Send queries for one domain to specific servers |

**AD-integrated replication scope**

| `-ReplicationScope` | Partition | Replicates to |
|---|---|---|
| `Forest` | ForestDnsZones | All DNS servers that are DCs in the forest (use for `_msdcs`) |
| `Domain` | DomainDnsZones | All DNS servers that are DCs in the domain (default) |
| `Legacy` | Domain partition | All DCs in the domain, DNS installed or not (Windows 2000 compatibility) |
| `Custom` | Named application partition | DCs enlisted in that partition |

AD-integrated zones replicate through AD replication, so there is no separate zone transfer between DCs and you gain **secure dynamic updates** (only the owner of a record — a Kerberos principal — may update it).

### Zone transfers

- **AXFR** transfers the whole zone; **IXFR** (RFC 1995) transfers only changes since a serial number.
- The primary sends **NOTIFY** (RFC 1996) to listed secondaries so they pull immediately instead of waiting for the SOA refresh interval.
- Windows defaults: transfers *not allowed* for new file-backed zones; allowed only to servers listed in the Name Servers tab for AD-integrated zones. Best practice: `-SecureSecondaries TransferToSecureServers` with an explicit IP list.
- Secondaries are refreshed according to the SOA timers: Refresh, Retry, Expire (a secondary that cannot reach a master for the Expire interval stops answering for the zone), and Minimum/negative-cache TTL.

### Records you must know

| Record | Purpose | PowerShell |
|---|---|---|
| A / AAAA | Name to IPv4/IPv6 | `Add-DnsServerResourceRecordA`, `Add-DnsServerResourceRecordAAAA` |
| PTR | Reverse lookup | `Add-DnsServerResourceRecordPtr`, or `-CreatePtr` on the A record |
| CNAME | Alias | `Add-DnsServerResourceRecordCName` |
| MX | Mail exchanger with preference | `Add-DnsServerResourceRecordMX` |
| SRV | Service location (`_ldap._tcp.dc._msdcs`) | `Add-DnsServerResourceRecord -Srv` |
| NS / SOA | Delegation and zone authority | `Add-DnsServerResourceRecord -NS`, `Set-DnsServerResourceRecord` |
| TXT | SPF, verification strings | `Add-DnsServerResourceRecord -Txt` |

Domain controllers register their SRV records through the Netlogon service (`%SystemRoot%\System32\config\netlogon.dns`); `nltest /dsregdns` re-registers them.

### Aging and scavenging

Scavenging deletes stale *dynamically registered* records (static records have a zero timestamp and are never scavenged). Three settings interact:

| Setting | Scope | Meaning |
|---|---|---|
| No-refresh interval (default 7 days) | Zone | Window after a timestamp update during which a refresh from the client is ignored (reduces AD replication) |
| Refresh interval (default 7 days) | Zone | Window in which the client must refresh; after NoRefresh + Refresh the record becomes stale |
| Scavenging period (default 7 days) | Server | How often the server runs the scavenging job |

A record is eligible for deletion when `timestamp + NoRefresh + Refresh < now`. Enable aging on the zone **and** scavenging on (ideally) a single server. Turning scavenging on with intervals shorter than the DHCP lease duration deletes active clients — set Refresh to at least the lease length.

### DNSSEC

DNSSEC signs every RRset with an RRSIG so a validating resolver can prove an answer is authentic and unmodified.

| Element | Role |
|---|---|
| ZSK (Zone Signing Key) | Signs the zone's RRsets; rolled frequently (Windows default 90 days) |
| KSK (Key Signing Key) | Signs the DNSKEY RRset; its hash (DS record) is placed in the parent zone; default rollover 755 days |
| DNSKEY / RRSIG / DS | Public keys / signatures / delegation signer |
| NSEC3 | Authenticated denial of existence without zone walking (Windows default) |
| Trust anchor | A DNSKEY or DS that a resolver trusts; distributed by AD to all DCs when the Key Master enables it |
| Key Master | The single DNS server that generates and rolls keys for a zone |
| NRPT | Name Resolution Policy Table (GPO) — tells Windows clients to require validation for a namespace |

Windows clients are *non-validating stub resolvers*: validation is done by the DNS server, and the NRPT tells clients to check the AD (Authenticated Data) bit for chosen namespaces.

### DNS policies (Windows Server 2016+)

Policies decide how to answer based on criteria such as client subnet, transport protocol, interface, FQDN, query type and time of day.

- **Client subnet** — named group of IPv4/IPv6 subnets (`Add-DnsServerClientSubnet`).
- **Zone scope** — an alternate set of records inside one zone (`Add-DnsServerZoneScope`).
- **Query resolution policy** — maps criteria to zone scopes, or to `DENY`/`IGNORE` actions (`Add-DnsServerQueryResolutionPolicy`).
- **Recursion scope / policy** — enables recursion only for internal clients (split-brain on one server).
- **Zone transfer policy** — restricts AXFR/IXFR by criteria.

Typical uses: split-brain (internal vs. external answers on one server), geo-location traffic management, application load balancing with weighted scopes, blocking malicious domains.

### Client-side tools

| Tool | When to use |
|---|---|
| `Resolve-DnsName` | Preferred; uses the Windows resolver or a specific server (`-Server`), supports `-DnssecOk`, `-DnsOnly`, `-NoHostsFile` |
| `nslookup` | Bypasses the client cache and resolver policy; good for "ask this server directly" tests |
| `ipconfig /displaydns`, `Clear-DnsClientCache` | Inspect / flush client cache |
| `Get-DnsClientServerAddress` | Confirm which DNS servers an interface uses |
| `Get-DnsClientNrptPolicy` | Show effective NRPT rules |

## Configuration Reference

```powershell
# Install the role and management tools
Install-WindowsFeature -Name DNS -IncludeManagementTools

# AD-integrated forward zone with secure dynamic updates, replicated to all domain DNS servers
Add-DnsServerPrimaryZone -Name 'corp.example.com' -ReplicationScope 'Domain' -DynamicUpdate 'Secure'

# AD-integrated reverse zone for 10.0.100.0/24
Add-DnsServerPrimaryZone -NetworkId '10.0.100.0/24' -ReplicationScope 'Domain' -DynamicUpdate 'Secure'

# File-backed primary zone (no AD), transfers allowed only to 10.0.100.12, NOTIFY enabled
Add-DnsServerPrimaryZone -Name 'lab.example.net' -ZoneFile 'lab.example.net.dns' -DynamicUpdate 'None'
Set-DnsServerPrimaryZone -Name 'lab.example.net' -SecureSecondaries 'TransferToSecureServers' `
    -SecondaryServers '10.0.100.12' -Notify 'NotifyServers' -NotifyServers '10.0.100.12'

# Secondary zone (on the secondary server)
Add-DnsServerSecondaryZone -Name 'lab.example.net' -ZoneFile 'lab.example.net.dns' -MasterServers '10.0.100.10'

# Stub zone, AD-integrated so all DCs learn the partner's name servers
Add-DnsServerStubZone -Name 'partner.example.org' -MasterServers '10.0.100.12' -ReplicationScope 'Forest'

# Conditional forwarder stored in AD (alternative to the stub zone above, not both)
Add-DnsServerConditionalForwarderZone -Name 'partner.example.org' -MasterServers '10.0.100.12' -ReplicationScope 'Forest'

# Global forwarders, fall back to root hints, 3-second timeout
Set-DnsServerForwarder -IPAddress '192.0.2.53','198.51.100.53' -UseRootHint $true -Timeout 3
Get-DnsServerRootHint

# Records
Add-DnsServerResourceRecordA -ZoneName 'corp.example.com' -Name 'intranet' -IPv4Address '10.0.100.40' -CreatePtr
Add-DnsServerResourceRecordCName -ZoneName 'corp.example.com' -Name 'www' -HostNameAlias 'intranet.corp.example.com'
Add-DnsServerResourceRecordMX -ZoneName 'corp.example.com' -Name '.' -MailExchange 'mail.corp.example.com' -Preference 10

# Aging and scavenging
Set-DnsServerZoneAging -Name 'corp.example.com' -Aging $true -NoRefreshInterval '7.00:00:00' -RefreshInterval '7.00:00:00'
Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval '7.00:00:00'

# DNSSEC — sign with default parameters (RSA/SHA-256, NSEC3), distribute trust anchors via AD
Invoke-DnsServerZoneSign -ZoneName 'corp.example.com' -SignWithDefault -Force
Set-DnsServerDnsSecZoneSetting -ZoneName 'corp.example.com' -DistributeTrustAnchor 'DnsKey'

# NRPT rule on clients (normally pushed by GPO): require DNSSEC validation for corp.example.com
Add-DnsClientNrptRule -Namespace '.corp.example.com' -DnsSecEnable -DnsSecValidationRequired

# DNS policy — split answer for branch clients
Add-DnsServerClientSubnet -Name 'BranchSubnet' -IPv4Subnet '10.1.10.0/24'
Add-DnsServerZoneScope -ZoneName 'corp.example.com' -Name 'BranchScope'
Add-DnsServerResourceRecord -ZoneName 'corp.example.com' -ZoneScope 'BranchScope' -A -Name 'intranet' -IPv4Address '10.1.100.40'
Add-DnsServerQueryResolutionPolicy -Name 'BranchIntranet' -Action ALLOW -ClientSubnet 'EQ,BranchSubnet' `
    -ZoneScope 'BranchScope,1' -ZoneName 'corp.example.com'
```

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-DnsServerZone` | ZoneType, IsDsIntegrated, ReplicationScope, IsSigned, DynamicUpdate |
| `Get-DnsServerZone -Name lab.example.net \| Select-Object SecureSecondaries,SecondaryServers,Notify` | Transfer ACL matches the secondary IP list |
| `Get-DnsServerForwarder` | Forwarder IPs, `UseRootHint`, `Timeout` |
| `Get-DnsServerZone -Name partner.example.org` on a DC | `ZoneType = Forwarder` (conditional) or `Stub` |
| `Resolve-DnsName www.corp.example.com -Server 10.0.100.10` | Correct A/CNAME chain |
| `Resolve-DnsName corp.example.com -Type SOA -Server 10.0.100.12` | Serial on the secondary equals the primary's serial |
| `Resolve-DnsName corp.example.com -Type DNSKEY -DnssecOk` | DNSKEY and RRSIG records returned |
| `Get-DnsServerTrustAnchor -Name corp.example.com` | Trust anchor present on every DC |
| `Get-DnsServerScavenging` | ScavengingState, LastScavengeTime |
| `Get-DnsServerResourceRecord -ZoneName corp.example.com -RRType A \| Where-Object Timestamp` | Dynamic records with timestamps (scavengeable) |
| `Test-DnsServer -IPAddress 10.0.100.10 -ZoneName corp.example.com` | `Result = Success` |
| `Get-DnsServerQueryResolutionPolicy -ZoneName corp.example.com` | Policy enabled, processing order |
| `Get-DnsServerStatistics` | Recursion failures, transfer failures, update rejections |
| `dcdiag /test:dns /v` | DC-specific DNS health (delegation, dynamic registration, forwarders) |

## Troubleshooting

```mermaid
flowchart TD
    S["Name does not resolve"] --> C1{"Correct DNS server<br/>on client?<br/>Get-DnsClientServerAddress"}
    C1 -- no --> F1["Fix NIC / DHCP option 006"]
    C1 -- yes --> C2{"nslookup name server<br/>answers?"}
    C2 -- "timeout" --> F2["Port 53 UDP/TCP blocked<br/>or service stopped"]
    C2 -- "NXDOMAIN" --> C3{"Server authoritative?"}
    C3 -- yes --> F3["Record missing / wrong zone<br/>/ zone scope policy"]
    C3 -- no --> C4{"Forwarder / conditional<br/>forwarder reachable?"}
    C4 -- no --> F4["Fix forwarder IP or firewall,<br/>check UseRootHint"]
    C2 -- "SERVFAIL" --> C5{"Zone signed?"}
    C5 -- yes --> F5["Expired RRSIG / stale trust anchor"]
    C5 -- no --> F4
```

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| Internal names resolve, Internet names fail | Forwarder unreachable and `UseRootHint` false, or UDP/TCP 53 outbound blocked | `Get-DnsServerForwarder`; `Resolve-DnsName example.com -Server <forwarder>` |
| Secondary zone shows "Zone not loaded by DNS server" | Transfer refused by master (not in SecondaryServers) or master unreachable | Event ID 6522/6525 on secondary, `Start-DnsServerZoneTransfer -Name <zone> -FullTransfer` |
| Clients' A records vanish overnight | Scavenging intervals shorter than DHCP lease | `Get-DnsServerZoneAging`, lease duration |
| Duplicate/stale records for re-imaged PCs | Secure updates: record owned by old computer account | Record security tab; set DHCP to update on behalf of clients with a DnsUpdateProxy credential |
| SERVFAIL for a signed zone after weeks | ZSK rollover failed / Key Master offline | `Get-DnsServerSigningKey`, DNS-Server event log |
| Branch users get HQ answers | Client subnet wrong or policy processing order | `Get-DnsServerClientSubnet`, `Get-DnsServerQueryResolutionPolicy` |
| DC cannot locate itself (`dcdiag` DNS errors) | SRV records not registered | `nltest /dsregdns`, check `_msdcs` zone |

Debug logging: `Set-DnsServerDiagnostics -All $true -LogFilePath C:\DNSLogs\dns.log -MaxMBFileSize 500000000` (turn off afterwards), or the lightweight **Microsoft-Windows-DNSServer/Analytical** ETW log.

## Knowledge Check

**Q1.** A DC has both a conditional forwarder for `partner.example.org` and global forwarders. Which is used for `www.partner.example.org`?

<details><summary>Answer</summary>

The conditional forwarder. Conditional forwarders are evaluated before the global forwarder list; global forwarders and root hints are used only if no more specific rule matches.

</details>

**Q2.** What is the practical difference between a stub zone and a conditional forwarder for the same domain?

<details><summary>Answer</summary>

A stub zone holds the SOA/NS/glue records of the remote zone and refreshes them automatically, so if the partner adds or changes name servers you follow the change. A conditional forwarder is a static list of IPs that you must maintain manually. Neither is authoritative.

</details>

**Q3.** Which replication scope should be used for `_msdcs.corp.example.com` and why?

<details><summary>Answer</summary>

`Forest` (ForestDnsZones). Every DC in every domain of the forest needs to locate DCs and GCs via the `_msdcs` records, so the zone must exist on all forest DNS servers.

</details>

**Q4.** A record was registered 10 days ago and never refreshed. Aging is 7 days no-refresh + 7 days refresh. Will scavenging delete it?

<details><summary>Answer</summary>

No. It becomes stale only after 14 days (no-refresh + refresh). Scavenging runs on the server's scavenging period, so deletion happens on the first scavenging run after day 14.

</details>

**Q5.** Why do you need both a DS record in the parent and a trust anchor on internal DCs when signing `corp.example.com`?

<details><summary>Answer</summary>

The DS record lets validating resolvers that start from the public root build a chain of trust. Internal DCs usually do not chain from the root for an internal namespace, so they need a configured trust anchor (distributed through AD) to validate the zone.

</details>

**Q6.** What does the NRPT do in a DNSSEC deployment?

<details><summary>Answer</summary>

Windows clients do not validate signatures themselves. An NRPT rule tells the client to request DNSSEC data for a namespace and to accept only answers in which the DNS server has set the AD (authenticated data) bit; IPsec can optionally protect the client-server leg.

</details>

**Q7.** Which three objects make up a DNS policy that returns a different IP for branch clients?

<details><summary>Answer</summary>

A client subnet (`Add-DnsServerClientSubnet`), a zone scope containing the alternate record (`Add-DnsServerZoneScope` plus a record with `-ZoneScope`) and a query resolution policy that maps the subnet to the scope (`Add-DnsServerQueryResolutionPolicy`).

</details>

**Q8.** A secondary zone answers correctly for a week, then all queries for the zone fail. The primary was decommissioned two weeks ago. Which SOA field explains this?

<details><summary>Answer</summary>

The **Expire** interval. When a secondary has failed to refresh from any master for the expire period, it considers its data invalid and stops answering for the zone.

</details>

**Q9.** Why might `nslookup` succeed while an application using the Windows resolver fails?

<details><summary>Answer</summary>

`nslookup` queries the DNS server directly and ignores the client cache, hosts file, suffix search list behaviour and NRPT. A stale negative cache entry, a wrong hosts entry or an NRPT rule requiring DNSSEC can make the resolver fail. Use `Resolve-DnsName` and `Clear-DnsClientCache`.

</details>

**Q10.** Which event IDs indicate zone transfer problems on a Windows secondary?

<details><summary>Answer</summary>

Event ID 6522 (zone expired/transfer failure from master) and 6525/6527-class events in the DNS Server log describing refused or failed transfers. On the master, check the zone's transfer settings.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-03-01-dns-zones-dnssec](labs/win-lab-03-01-dns-zones-dnssec/README.md) | Fundamentals | Build AD-integrated and file-backed zones, secure zone transfer, conditional forwarder, scavenging, DNSSEC signing and a first DNS policy |
| [win-lab-03-01-02-dns-split-brain-delegation](labs/win-lab-03-01-02-dns-split-brain-delegation/README.md) | Intermediate | Dual-homed edge DNS with split-brain zone scopes, recursion scopes, block/zone-transfer policies and RRL; child-zone delegation with a secured secondary |
| [win-lab-03-01-04-dnssec-signing-validation-nrpt](labs/win-lab-03-01-04-dnssec-signing-validation-nrpt/README.md) | Intermediate | Explicit KSK/ZSK, NSEC3 and RFC 5011 signing, distributed vs manual trust anchors, a validating workgroup resolver and NRPT enforcement, with four layered faults |
| [win-lab-03-01-03-dns-resolution-failure-hunt](labs/win-lab-03-01-03-dns-resolution-failure-hunt/README.md) | Advanced | Multi-fault hunt: stale static record, scavenging bound to a retired DC, forwarder loop, DNSSEC rollover vs trust anchor, non-replicated conditional forwarder, NRPT redirect |
| [win-lab-03-01-05-dns-policy-fault-hunt](labs/win-lab-03-01-05-dns-policy-fault-hunt/README.md) | Advanced | DNS policy fault hunt: client subnets, zone scopes, processing order, block list, recursion scope policy and RRL |

Related modules: [AD DS deployment](../../02-active-directory/01-adds-deployment/README.md), [trusts and DNS integration](../../02-active-directory/05-trusts-and-dns-integration/README.md), [DHCP and IPAM](../02-dhcp-and-ipam/README.md), CCNA [IP services](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md).

### References

- Microsoft Learn — DNS Server overview: <https://learn.microsoft.com/windows-server/networking/dns/dns-top>
- Microsoft Learn — DnsServer PowerShell module: <https://learn.microsoft.com/powershell/module/dnsserver/>
- Microsoft Learn — DNS policies overview: <https://learn.microsoft.com/windows-server/networking/dns/deploy/dns-policies-overview>
- Microsoft Learn — DNSSEC in Windows Server: <https://learn.microsoft.com/windows-server/networking/dns/dnssec-overview>
- RFC 1034 / RFC 1035 (DNS), RFC 1995 (IXFR), RFC 1996 (NOTIFY), RFC 4033–4035 (DNSSEC), RFC 5155 (NSEC3)

## ملخص بالعربية

خادم DNS في Windows Server هو أساس عمل Active Directory؛ فالعملاء ووحدات التحكم بالمجال (DC) يعثرون على بعضهم عبر سجلات SRV. عند وصول استعلام يتحقق الخادم أولاً من المناطق التي يستضيفها بشكل موثوق، ثم الذاكرة المؤقتة، ثم **conditional forwarders**، ثم مناطق stub، ثم **forwarders** العامة، وأخيراً **root hints**.

أنواع المناطق: **primary** (قابلة للكتابة على خادم واحد)، **secondary** (نسخة للقراءة فقط عبر AXFR/IXFR)، **stub** (تحتوي SOA وNS فقط وتتحدث تلقائياً)، و**AD-integrated** التي تُخزَّن داخل Active Directory وتتكرر مع تكرار AD وتسمح بالتحديث الديناميكي الآمن. يجب تقييد نقل المناطق إلى عناوين IP محددة باستخدام `Set-DnsServerPrimaryZone -SecureSecondaries`.

**Aging/Scavenging** يحذف السجلات الديناميكية القديمة فقط عندما تتجاوز مدة no-refresh + refresh، ويجب ألا تكون أقصر من مدة إيجار DHCP. **DNSSEC** يوقّع السجلات بمفاتيح KSK وZSK، ويوزّع AD الـ trust anchors على وحدات التحكم، ويستخدم العملاء جدول NRPT لطلب التحقق. **DNS policies** تسمح بإعطاء إجابات مختلفة حسب الشبكة الفرعية للعميل (split-brain أو حسب الموقع).

للتشخيص استخدم `Resolve-DnsName` و`nslookup` و`Test-DnsServer` و`dcdiag /test:dns`، وتحقق دائماً من أن العميل يستخدم خادم DNS الصحيح قبل البحث في أي شيء آخر.
