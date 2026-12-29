# Module 02-05 — Trusts and DNS Integration

**Scope:** Modern — Windows Server 2022/2025 AD DS and DNS Server; maps to AZ-802 (Windows Server Administrator Associate). Legacy MCSA mapping: 70-742 (trusts) and 70-741 (DNS).

Trusts let users of one domain or forest access resources in another; DNS is how
every AD client and DC finds each other — and how two forests find each other
before a trust can exist. This module covers trust types, directions and
transitivity, authentication scoping (selective authentication, SID filtering),
AD-integrated DNS zones and the SRV records of the DC locator, conditional
forwarders between forests and the basics of aging and scavenging.

## Learning Objectives

- Distinguish parent-child, tree-root, shortcut, external, forest and realm trusts by direction, transitivity and protocol.
- Describe the access-path rule "trust direction is opposite to access direction" and design a trust for a given business requirement.
- Configure name resolution between forests with conditional forwarders (forest-replicated) or stub zones, then create and validate a forest trust.
- Apply **selective authentication** and the *Allowed to Authenticate* right; explain **SID filtering** (quarantine) and SID history.
- Explain AD-integrated zones, replication scopes, secure dynamic updates and the role of `_msdcs` and SRV records.
- Configure DNS aging and scavenging safely and verify the DC locator end to end.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **Modern — AZ-802** | *Deploy and manage AD DS in on-premises and cloud environments* — configure and manage forest and domain trusts, multi-forest environments; *Implement and manage an on-premises and hybrid networking infrastructure* — implement Windows Server DNS (integrated zones, forwarders, conditional forwarders) | Wording follows the AZ-800 outline AZ-802 consolidated — **confirm on learn.microsoft.com**. |
| **Legacy — MCSA 70-742 / 70-741** (retired 2021-01-31) | 70-742: *Manage and maintain AD DS* — configure trusts (external, forest, shortcut, realm; SID filtering, name suffix routing, selective authentication); 70-741: *Implement DNS* — zones, forwarders, scavenging | Same technology. |

> **Hybrid note:** multi-forest identities synchronise to a single Microsoft Entra
> tenant with Entra Connect Sync or Cloud Sync without needing an AD trust;
> trusts are still needed for on-premises Kerberos access across forests.

## Key Concepts

### 1. Trust vocabulary

- **Trusting** domain (holds the resources) trusts the **trusted** domain (holds the accounts). The arrow of trust points from trusting to trusted; **access flows the opposite way**.
- **Direction**: one-way incoming, one-way outgoing, or two-way.
- **Transitivity**: whether A–B and B–C implies A–C.
- A trust gives *authentication* only; *authorisation* still requires adding foreign principals to resource ACLs/groups (they appear as **Foreign Security Principals** in `CN=ForeignSecurityPrincipals`).

```mermaid
flowchart LR
    subgraph CORP["Forest corp.example.com (resources: FS01)"]
        A["CORP domain<br/>TRUSTING"]
    end
    subgraph LAB["Forest lab.example.net (accounts: partner users)"]
        B["LAB domain<br/>TRUSTED"]
    end
    A -- "trusts (outgoing)" --> B
    B -. "users access resources" .-> A
```

### 2. Trust types

| Type | Between | Transitive | Direction | Created |
|---|---|---|---|---|
| **Parent-child** | Domain and child in the same tree | Yes | Two-way | Automatically when adding a child domain |
| **Tree-root** | Forest root and a new tree root | Yes | Two-way | Automatically when adding a tree |
| **Shortcut** | Two domains in the same forest | Partially (between those trees' descendants) | One- or two-way | Manually — shortens the Kerberos referral path across deep trees |
| **External** | A domain and a domain in another forest (or NT4) | **No** | One- or two-way | Manually; NTLM/Kerberos; **SID filtering on by default** |
| **Forest** | Two forest root domains (forest level 2003+) | **Yes, within each forest** (not to third forests) | One- or two-way | Manually; Kerberos; name suffix routing; SID filtering on by default |
| **Realm** | AD domain and a non-Windows Kerberos v5 realm | Configurable | One- or two-way | Manually (`netdom trust /realm`, `ksetup`) |

Forest trusts are **not transitive across forests**: if A trusts B and B trusts
C, A does not trust C. Use forest trusts for business partners/mergers where
whole forests must interoperate; use an external trust when only one domain on
each side matters or the other side is not a forest root.

### 3. Authentication scope and SID filtering

| Control | Default | Effect |
|---|---|---|
| **Forest-wide authentication** | Default for forest trusts | Trusted users authenticate like local users ("Authenticated Users" includes them) to every server; ACLs still decide access |
| **Selective authentication** | Optional | Trusted users can authenticate to a computer only if they hold **Allowed to Authenticate** on that *computer object* (set on the resource side). Use for partner forests |
| **SID filtering (quarantine)** | On for external and forest trusts | DC of the trusting side discards SIDs in the PAC that don't belong to the trusted domain/forest — blocks SID-history injection attacks. Disable only temporarily during migrations (`netdom trust /quarantine:no` for external; `/enablesidhistory:yes` for forest) |
| **Name suffix routing** | All suffixes of the trusted forest enabled | Controls which UPN/SPN suffixes are routed through the forest trust; conflicting suffixes are disabled |

Kerberos across a forest trust needs the KDCs on each side to issue **referral**
tickets; this requires DNS resolution of the other forest's domain names and
network access to its DCs (TCP/UDP 88, 389, 445, 464, 135 + RPC dynamic, 3268).

### 4. AD-integrated DNS

| Feature | Detail |
|---|---|
| Storage | Zone stored in an AD partition; every DNS-hosting DC in scope is a writable **primary** (multi-master) |
| Replication scope | `Forest` (ForestDnsZones — all DNS DCs in the forest; default for `_msdcs.<forestroot>`), `Domain` (DomainDnsZones — default for the domain zone), `Legacy` (domain partition — all DCs, Windows 2000 compatibility), or a custom application partition |
| Dynamic updates | **Secure only** — only authenticated computers can register, and the record's ACL ties it to the owner |
| Zone transfers | Not needed between DCs (AD replication); disable or restrict to listed secondaries |

**DC locator records** registered by Netlogon (list in `%SystemRoot%\System32\config\netlogon.dns`):

| Record | Purpose |
|---|---|
| `_ldap._tcp.dc._msdcs.corp.example.com` | Any DC of the domain |
| `_ldap._tcp.<site>._sites.dc._msdcs.corp.example.com` | DCs in a given site (site-aware locator) |
| `_kerberos._tcp.corp.example.com` / `_kerberos._udp` | KDCs |
| `_kpasswd._tcp` / `_udp` | Kerberos password change (464) |
| `_ldap._tcp.gc._msdcs.corp.example.com` / `_gc._tcp.corp.example.com` | Global catalogs (3268) |
| `_ldap._tcp.pdc._msdcs.corp.example.com` | PDC emulator |
| `<DSA-GUID>._msdcs.corp.example.com` CNAME | Replication partner lookup by GUID |
| `gc._msdcs.corp.example.com` A | All GCs |

### 5. Resolving another forest

| Method | Pros | Cons |
|---|---|---|
| **Conditional forwarder** (stored in AD, replicated forest-wide) | Simple; only the target name servers are needed | You must maintain the master IPs if the partner changes DCs |
| **Stub zone** | Learns NS/SOA/glue automatically from the partner zone | Needs zone transfer permission from the partner; AD-integrated stubs replicate |
| Secondary zone | Full copy | Heavy; exposes the whole partner zone |
| Delegation | For child namespaces you own | Not for unrelated forests |

Store conditional forwarders in AD with `-ReplicationScope Forest` so every DNS
server in your forest — not only the one you configured — resolves the partner.

### 6. Aging and scavenging

Dynamic records carry a **timestamp**. With aging enabled on a zone, a record is:

1. In the **No-refresh interval** (default 7 days) after a refresh — the timestamp is not updated, to reduce replication.
2. In the **Refresh interval** (default 7 days) — a refresh updates the timestamp.
3. **Stale** after no-refresh + refresh — eligible for deletion when a server with scavenging enabled runs.

Safe rollout: enable aging on the zone, wait at least no-refresh + refresh, then
enable scavenging on **one** DNS server (`Set-DnsServerScavenging`) so you know
which server deletes records. Static records (timestamp 0) are never scavenged.
Keep refresh interval ≥ the DHCP lease renewal / client re-registration period
(24 h for Windows by default).

## Configuration Reference

```powershell
# --- DNS: zones and locator ---
Get-DnsServerZone | Where-Object IsDsIntegrated | Select-Object ZoneName, ReplicationScope, DynamicUpdate
Set-DnsServerPrimaryZone -Name corp.example.com -DynamicUpdate Secure
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com
Resolve-DnsName -Type SRV _ldap._tcp.HQ._sites.dc._msdcs.corp.example.com
dcdiag /test:dns /dnsbasic /v

# --- Conditional forwarder to the partner forest (AD-stored, forest scope) ---
Add-DnsServerConditionalForwarderZone -Name lab.example.net -MasterServers 10.0.100.30 -ReplicationScope Forest
Get-DnsServerZone -Name lab.example.net | Select-Object ZoneName, ZoneType, ReplicationScope, MasterServers

# --- Stub zone alternative ---
Add-DnsServerStubZone -Name lab.example.net -MasterServers 10.0.100.30 -ReplicationScope Forest

# --- Forest trust (no native AD cmdlet creates trusts: use netdom or the .NET API) ---
$local  = [System.DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
$cred   = Get-Credential -Message 'Enterprise Admin of lab.example.net' -UserName 'LAB\Administrator'
$ctx    = New-Object System.DirectoryServices.ActiveDirectory.DirectoryContext('Forest', 'lab.example.net',
            $cred.UserName, $cred.GetNetworkCredential().Password)
$remote = [System.DirectoryServices.ActiveDirectory.Forest]::GetForest($ctx)
$local.CreateTrustRelationship($remote, [System.DirectoryServices.ActiveDirectory.TrustDirection]::Bidirectional)

# --- Selective authentication, SID filtering, verification ---
netdom trust corp.example.com /domain:lab.example.net /SelectiveAUTH:Yes /UserD:LAB\Administrator /PasswordD:*
netdom trust corp.example.com /domain:lab.example.net /verify /UserD:LAB\Administrator /PasswordD:*
Get-ADTrust -Filter * | Select-Object Name, Direction, ForestTransitive, SelectiveAuthentication, SIDFilteringForestAware, SIDFilteringQuarantined
nltest /domain_trusts /all_trusts /v
nltest /sc_verify:lab.example.net

# Grant "Allowed to Authenticate" on FS01 to a partner group (extended right on the computer object)
dsacls 'CN=FS01,OU=FileServers,OU=Servers,OU=Corp,DC=corp,DC=example,DC=com' /G 'LAB\GG-Partner-Engineers:CA;Allowed to Authenticate'

# --- Aging and scavenging ---
Set-DnsServerZoneAging -Name corp.example.com -Aging $true -NoRefreshInterval 7.00:00:00 -RefreshInterval 7.00:00:00
Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval 7.00:00:00 -ComputerName DC01
Get-DnsServerScavenging -ComputerName DC01
Start-DnsServerScavenging -ComputerName DC01 -Force    # manual run
```

`netdom … /PasswordD:*` prompts for the password interactively; never type it on the command line.

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-ADTrust -Filter *` | `Direction BiDirectional`, `ForestTransitive True`, `SelectiveAuthentication` as designed, `SIDFilteringForestAware`/`Quarantined` |
| `netdom trust corp.example.com /domain:lab.example.net /verify` | "The trust between corp.example.com and lab.example.net has been successfully verified" |
| `nltest /domain_trusts /all_trusts` | Partner listed with flags `(Forest Trust)` / `(Direct Outbound) (Direct Inbound)` |
| `Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example.net` (from CORP) | Partner DCs resolve via the conditional forwarder |
| `Get-DnsServerZone lab.example.net -ComputerName DC02` | Forwarder present on every DNS DC (forest scope) |
| `klist get cifs/fs01.corp.example.com` as a LAB user | Referral and service ticket issued across the trust |
| `Get-DnsServerZoneAging corp.example.com` / `Get-DnsServerScavenging` | Aging on, intervals, one scavenging server |

## Troubleshooting

```mermaid
flowchart TD
    A[Trust creation or access fails] --> B{Resolve partner SRV records?}
    B -- no --> C[Conditional forwarder missing / wrong IP / scope only on one DC]
    B -- yes --> D{Time within 5 min on both sides?}
    D -- no --> E[Fix PDC time sources]
    D -- yes --> F{Ports 88/389/445/135+RPC open between DCs?}
    F -- no --> G[Firewall]
    F -- yes --> H{Access denied only for some servers?}
    H -- yes --> I[Selective auth: grant Allowed to Authenticate on the computer]
    H -- no --> J[Resource ACL / group membership of foreign principal<br/>name suffix routing]
```

| Symptom | Cause | Fix |
|---|---|---|
| "The specified domain either does not exist or could not be contacted" when creating the trust | No name resolution of the partner forest | Conditional forwarders on both sides |
| Works from DC01, fails from DC02 | Conditional forwarder stored locally on DC01 only (not AD-integrated) | Recreate with `-ReplicationScope Forest` |
| Partner users get "The computer you are signing into is protected by an authentication firewall" | Selective authentication without *Allowed to Authenticate* | Grant the right on the target computer object |
| Migrated users lose access to old resources | SID history filtered by SID filtering | Re-ACL resources; temporarily allow SID history during migration only |
| UPN logons of partner users fail | Name suffix routing disabled for that suffix | `netdom trust … /namesuffixes` or the trust's *Name Suffix Routing* tab |
| Valid records vanish | Scavenging with too-short intervals or static-looking records created dynamically | Lengthen intervals, convert critical records to static |
| Clients cannot find a DC in their site | Site-specific SRV records missing | `nltest /dsregdns`, restart Netlogon, check subnets |

## Knowledge Check

**Q1.** Users in `lab.example.net` need to access a share in `corp.example.com`. Which domain is trusting, and which direction is the trust from corp's perspective?

<details><summary>Answer</summary>

corp.example.com is the trusting (resource) domain; it needs an **outgoing** trust to lab.example.net (lab has the matching incoming trust). Access flows opposite to the trust direction.

</details>

**Q2.** Forest A has a forest trust with B, and B with C. Can users in C access resources in A?

<details><summary>Answer</summary>

No. Forest trusts are transitive only within the two forests involved, not across a third forest. A needs its own trust with C.

</details>

**Q3.** When would you create a shortcut trust?

<details><summary>Answer</summary>

When users in one domain frequently access resources in another domain of the **same forest** located deep in a different tree; the shortcut reduces the Kerberos referral path and authentication latency.

</details>

**Q4.** What does selective authentication require on the resource side?

<details><summary>Answer</summary>

Granting the *Allowed to Authenticate* extended right to the trusted users/groups on each computer object they need to access, in addition to normal share/NTFS permissions.

</details>

**Q5.** What does SID filtering protect against?

<details><summary>Answer</summary>

Elevation via forged or injected SIDs (e.g., SID history containing a privileged SID of the trusting domain). The trusting DC removes SIDs that are not from the trusted domain/forest.

</details>

**Q6.** Why use `-ReplicationScope Forest` with a conditional forwarder?

<details><summary>Answer</summary>

So the forwarder is stored in the ForestDnsZones partition and replicated to every DNS server on a DC in the forest, giving consistent resolution regardless of which DC a client or DC queries.

</details>

**Q7.** Which SRV record does a client query to find a DC in its own site?

<details><summary>Answer</summary>

`_ldap._tcp.<SiteName>._sites.dc._msdcs.<domain>` (e.g., `_ldap._tcp.HQ._sites.dc._msdcs.corp.example.com`).

</details>

**Q8.** With no-refresh 7 days and refresh 7 days, after how long without refresh is a dynamic record eligible for scavenging?

<details><summary>Answer</summary>

After 14 days since its last timestamp (no-refresh + refresh), and it is actually removed at the next scavenging run on a server with scavenging enabled.

</details>

**Q9.** Which trust type would you use to integrate with an MIT Kerberos realm?

<details><summary>Answer</summary>

A realm trust (`netdom trust … /realm` or the New Trust Wizard), configurable as transitive or non-transitive, one- or two-way.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-02-05-02-ad-integrated-dns-zones](labs/win-lab-02-05-02-ad-integrated-dns-zones/README.md) | Fundamentals | AD-integrated zones and replication scopes, reverse zone with secure updates, custom application partition, static records, delegation of `apps` and a stub zone |
| [win-lab-02-05-forest-trust-dns](labs/win-lab-02-05-forest-trust-dns/README.md) | Intermediate | Second forest `lab.example.net`, forest-replicated conditional forwarders, two-way forest trust with selective authentication, SRV verification and DNS aging/scavenging |
| [win-lab-02-05-03-trust-troubleshooting](labs/win-lab-02-05-03-trust-troubleshooting/README.md) | Advanced | Multi-fault trust exercise: unrouted UPN suffix (name suffix routing), Kerberos time skew, one-sided trust password reset and a broken SRV01 secure channel |
| [win-lab-02-05-04-child-domain-trust-and-cross-domain-groups](labs/win-lab-02-05-04-child-domain-trust-and-cross-domain-groups/README.md) | Fundamentals | Child domain with DNS delegation, automatic parent-child trust inspection and verification, trust types, and AGUDLP group nesting across two domains |

Previous: [Module 02-04](../04-fsmo-and-replication/README.md).

### References

- How domain and forest trusts work: <https://learn.microsoft.com/entra/identity/domain-services/concepts-forest-trust>
- Netdom trust command reference: <https://learn.microsoft.com/windows-server/administration/windows-commands/netdom-trust>
- Forest.CreateTrustRelationship (.NET API): <https://learn.microsoft.com/dotnet/api/system.directoryservices.activedirectory.forest.createtrustrelationship>
- DnsServer PowerShell module: <https://learn.microsoft.com/powershell/module/dnsserver/>
- How DNS support for AD works (DC locator SRV records): <https://learn.microsoft.com/troubleshoot/windows-server/networking/verify-srv-dns-records-have-been-created>
- DNS aging and scavenging: <https://learn.microsoft.com/windows-server/networking/dns/manage-dns-aging-scavenging>

## ملخص بالعربية

**الثقة Trust** تسمح لمستخدمي مجال أو غابة بالوصول إلى موارد مجال أو غابة أخرى. المجال **الواثق** Trusting يملك
الموارد، والمجال **الموثوق** Trusted يملك الحسابات، واتجاه الوصول يكون عكس اتجاه الثقة. داخل الغابة تُنشأ
ثقة Parent-child و Tree-root تلقائياً وهي متعدية وثنائية الاتجاه، ويمكن إنشاء Shortcut لتقصير مسار Kerberos.
بين الغابات نستخدم **Forest Trust** المتعدية داخل الغابتين فقط وليس إلى غابة ثالثة، أو **External Trust** غير
المتعدية بين مجالين، و **Realm Trust** مع أنظمة Kerberos غير Windows.

لتقييد الشركاء نستخدم **Selective Authentication** حيث يجب منح حق "Allowed to Authenticate" على كائن
الكمبيوتر الهدف، بينما يحمي **SID Filtering** من حقن معرفات SID مزيفة عبر SID History وهو مفعّل افتراضياً.

قبل إنشاء الثقة يجب أن يحل كل طرف أسماء الطرف الآخر عبر **Conditional Forwarder** مخزّن في AD بنطاق تكرار
Forest حتى يصل إلى جميع خوادم DNS، أو عبر Stub Zone. مناطق DNS المدمجة مع AD تتكرر مع AD وتدعم التحديث
الديناميكي الآمن، وتحتوي على سجلات SRV التي يستخدمها محدد مواقع وحدات التحكم مثل
`_ldap._tcp.dc._msdcs` وسجلات المواقع `_sites`. أخيراً نفعّل **Aging and Scavenging** بحذر: نفعّل التقادم على
المنطقة وننتظر مجموع الفترتين ثم نفعّل التنظيف على خادم واحد فقط، علماً بأن السجلات الثابتة لا تُحذف.
