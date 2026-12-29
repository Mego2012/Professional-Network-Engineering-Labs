# Module 02-04 — FSMO Roles, Sites and Replication

**Scope:** Modern — Windows Server 2022/2025 AD DS; maps to AZ-802 (Windows Server Administrator Associate). Legacy MCSA mapping: 70-742.

AD DS is a multi-master database: any writable DC accepts changes and replicates
them to its partners. A handful of operations cannot be multi-master, so they are
assigned to single **Flexible Single Master Operation (FSMO)** role holders.
Replication efficiency across WAN links is governed by **sites**, **subnets** and
**site links**, which the **KCC** turns into a connection topology. This module
covers all of it, plus the tools to keep replication — and SYSVOL — healthy.

## Learning Objectives

- Name the five FSMO roles, their scope (forest/domain), what breaks when each is unavailable, and recommended placement.
- Transfer and seize FSMO roles with PowerShell and `ntdsutil`, and know when seizure is appropriate.
- Design sites, subnets and site links (cost, schedule, interval), and explain bridgehead servers and site link bridging.
- Explain how the KCC and ISTG build intra-site and inter-site connection objects; describe change notification and urgent replication.
- Monitor and troubleshoot replication with `repadmin`, `dcdiag` and the ActiveDirectory replication cmdlets.
- Explain USN, invocation ID, up-to-dateness vector and high-watermark, and why **USN rollback** happens and how to avoid it.
- Verify SYSVOL replication with DFSR and know how to perform authoritative/non-authoritative SYSVOL restores; recognise FRS as legacy.
- Configure the forest time hierarchy anchored on the forest-root PDC emulator.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **Modern — AZ-802** | *Deploy and manage AD DS in on-premises and cloud environments* — manage FSMO roles; configure and manage multi-site environments (sites, subnets, site links, replication); troubleshoot AD DS replication; *Monitor and troubleshoot Windows Server environments* | Wording follows the AZ-800/AZ-801 outlines AZ-802 consolidated — **confirm on learn.microsoft.com**. |
| **Legacy — MCSA 70-742** (retired 2021-01-31) | *Manage and maintain AD DS* — configure and manage FSMO roles; *Install and configure AD DS* — configure sites and replication | FRS-to-DFSR migration (`dfsrmig`) was a 70-742/2008-era topic; Windows Server 2019+ DCs cannot be promoted into a domain still using FRS. |

## Key Concepts

### 1. The five FSMO roles

| Role | Scope | Responsibility | If unavailable |
|---|---|---|---|
| **Schema Master** | Forest | Only DC that can write schema changes (`adprep /forestprep`, Exchange schema extensions) | Schema updates fail; day-to-day work unaffected |
| **Domain Naming Master** | Forest | Adds/removes domains and application partitions | Cannot add/remove domains or app partitions |
| **RID Master** | Domain | Allocates RID pools (500 RIDs by default) to DCs so each can create SIDs | DCs create objects until their pool runs out, then object creation fails |
| **PDC Emulator** | Domain | Authoritative time source (forest root PDC = top of forest time hierarchy), preferred target for password changes (urgent replication), account lockout processing, GPMC default edit target, legacy NT4 compatibility | Time drift, lockout inconsistencies, users see "wrong password" right after a change at remote DCs, GPO editing issues — **most visible outage** |
| **Infrastructure Master** | Domain | Updates cross-domain object references (phantoms) | In multi-domain forests where not all DCs are GCs, cross-domain group memberships show stale names. Irrelevant if every DC is a GC or the forest has one domain |

Placement guidance:

- Small/medium forests: keep all roles on one well-connected, well-backed-up DC in the hub site — simplifies operations.
- Keep **PDC emulator and RID master together** (both domain-level, related load).
- Place the PDC emulator close to the most users/administrators.
- Infrastructure master on a non-GC **only** if some DCs are not GCs (rare today).

### 2. Transfer vs seize

| | Transfer | Seize |
|---|---|---|
| When | Current holder online (maintenance, decommission) | Holder permanently lost / will never return |
| How | `Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole PDCEmulator,RIDMaster` | Same cmdlet with `-Force` (tries a transfer first, then seizes) or `ntdsutil roles` → `seize` |
| Data loss | None — the old holder replicates its last changes first | Possible: changes not yet replicated from the old holder are lost; a RID master seized from a stale DC can issue duplicate RID pools |
| Old holder | Can stay in service | **Must never come back online** with the old database — rebuild it, then metadata cleanup |

Before seizing the RID master, make sure the new holder has replicated as much
as possible (`repadmin /syncall /AdeP`). Numeric aliases accepted by the cmdlet:
PDCEmulator 0, RIDMaster 1, InfrastructureMaster 2, SchemaMaster 3, DomainNamingMaster 4.

### 3. Sites, subnets and site links

```mermaid
flowchart LR
    subgraph HQ["Site HQ — subnet 10.0.100.0/24"]
        DC01["DC01<br/>PDC, RID, Infra, Schema, Naming<br/>bridgehead"]
        DC02["DC02"]
    end
    subgraph BR1["Site BR1 — subnet 10.1.100.0/24"]
        BRDC["BR1-DC01<br/>bridgehead"]
    end
    DC01 <-->|"intra-site: ring, change notification<br/>(15 s initial / 3 s between partners)"| DC02
    DC01 <-->|"site link HQ-BR1<br/>cost 100, replicate every 15 min<br/>RPC over IP, compressed"| BRDC
```

| Object | Purpose |
|---|---|
| **Site** | Set of well-connected subnets; controls DC locator (clients find a DC in their own site), replication topology, DFS/SYSVOL referrals, GPO site links |
| **Subnet** | Maps IP ranges to a site; a client whose IP matches no subnet gets a random DC (Netlogon event 5807 lists such clients in `%SystemRoot%\debug\netlogon.log`) |
| **Site link** | Connects two or more sites with **cost** (lower preferred), **replication interval** (minimum 15 min, default 180) and **schedule** |
| **Site link bridge** | Transitivity of site links; *Bridge all site links* is on by default — turn it off only for non-fully-routed networks and then create explicit bridges |
| **Bridgehead server** | DC chosen per site (and per partition) by the ISTG to replicate inter-site; can be set manually as *preferred*, but then you must provide redundancy yourself |

Inter-site replication is **compressed** and scheduled; intra-site replication
is uncompressed and driven by **change notification**. You can enable change
notification on a site link (`options` attribute bit 1, value 1) for fast WANs.
**Urgent replication** (immediate, even inter-site if notification is on) is
triggered by account lockouts, changes to the RID manager, LSA secrets and DC
machine-account changes; password changes are pushed to the PDC emulator
immediately regardless of site.

### 4. KCC and connection objects

- The **Knowledge Consistency Checker** runs on every DC every 15 minutes and builds **intra-site** connection objects as a bidirectional ring with extra shortcuts so that no DC is more than 3 hops away.
- One DC per site is the **Inter-Site Topology Generator (ISTG)**; it creates inter-site connections between bridgeheads following the least-cost site link paths.
- Connection objects appear under *NTDS Settings* of the **receiving** DC — replication is always **pull**.
- Manual connection objects are never deleted by the KCC; avoid them unless you have a reason. `repadmin /kcc` forces a KCC run.

### 5. Replication internals

| Term | Meaning |
|---|---|
| **USN** (Update Sequence Number) | Per-DC 64-bit counter incremented on every local write |
| **Invocation ID** | GUID identifying a DC's database instance; changes after a supported restore, so partners treat it as a new replica |
| **High-watermark vector** | Per partner: highest USN already received from that partner (avoids re-sending) |
| **Up-to-dateness vector (UTDV)** | Per originating DC: highest originating USN this DC has seen (propagation dampening) |
| **Conflict resolution** | Attribute version number → originating time → originating DSA GUID; name conflicts produce `CNF:` objects; objects created in deleted parents go to *LostAndFound* |
| **Tombstone lifetime** | 180 days (forests created on 2003 SP1+). A DC offline longer is a **lingering-object** risk; strict replication consistency quarantines it (event 2042) |

**USN rollback**: restoring a DC from a VM snapshot or disk image (not with a
supported AD backup) on a hypervisor without VM-GenerationID support rolls back
its USN while keeping the same invocation ID. Partners believe they already have
those USNs, so new changes from that DC are silently ignored. Symptoms: event
**2095**, Netlogon paused, `Dsa Not Writable` registry value = 4. Fix: demote
(force) and rebuild the DC. Prevention: supported backup tools, hypervisors with
VM-GenerationID (Hyper-V 2012+, current VMware/KVM), and never copy DC VHDs.

### 6. SYSVOL replication: DFSR

SYSVOL (GPTs, logon scripts) replicates with **DFS Replication** — remote
differential compression, per-file, multi-master with last-writer-wins.
**FRS** was deprecated and is unsupported on Windows Server 2019+ DCs (legacy).
Check migration state with `dfsrmig /getglobalstate` (must be *Eliminated*).

| Restore type | When | How (summary) |
|---|---|---|
| **Non-authoritative** | One DC's SYSVOL is broken/stale | On that DC set `msDFSR-Enabled=FALSE` on its SYSVOL Subscription object, replicate AD, set back to `TRUE`, run `dfsrdiag pollad`; it resyncs from partners (event 4614 → 4604) |
| **Authoritative** | All copies bad; restore one good copy and force it everywhere | On the source DC set `msDFSR-Options=1` and disable SYSVOL subscription on all DCs, re-enable source first (event 4602), then others |

DFSR health: `Get-WinEvent -LogName 'DFS Replication'`, `dfsrdiag replicationstate`,
`Get-CimInstance -Namespace root\MicrosoftDFS -ClassName DfsrReplicatedFolderInfo`
(State 4 = Normal), events 2213 (dirty shutdown, replication paused) and 4012
(content freshness — offline longer than `MaxOfflineTimeInDays`, default 60).

### 7. Time hierarchy

Domain members → any DC of their domain; DCs → PDC emulator of their domain (or
a parent-domain DC); forest-root PDC → **reliable external NTP**. Configure only
the forest-root PDC:
`w32tm /config /manualpeerlist:"ntp.example.net,0x8" /syncfromflags:manual /reliable:yes /update`.
When you move the PDC role, configure the new holder and reset the old one to
`/syncfromflags:domhier`. On virtual DCs disable hypervisor time sync for the
guest (Hyper-V: *Time synchronization* integration service — at least for the PDC).

## Configuration Reference

```powershell
# FSMO: view, transfer, seize
netdom query fsmo
Get-ADDomain | Select-Object PDCEmulator, RIDMaster, InfrastructureMaster
Get-ADForest | Select-Object SchemaMaster, DomainNamingMaster
Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole PDCEmulator, RIDMaster -WhatIf
Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole SchemaMaster -Force   # seize if DC01 is gone

# Sites, subnets, site links
Get-ADReplicationSite -Filter 'Name -eq "Default-First-Site-Name"' | Rename-ADObject -NewName HQ
New-ADReplicationSite -Name BR1
New-ADReplicationSubnet -Name 10.0.100.0/24 -Site HQ -Location 'HQ server room'
New-ADReplicationSubnet -Name 10.1.100.0/24 -Site BR1
New-ADReplicationSiteLink -Name HQ-BR1 -SitesIncluded HQ, BR1 -Cost 100 -ReplicationFrequencyInMinutes 15 -InterSiteTransportProtocol IP
Set-ADReplicationSiteLink -Identity HQ-BR1 -Replace @{ options = 1 }    # change notification on the link
Move-ADDirectoryServer -Identity BR1-DC01 -Site BR1
Set-ADReplicationSite -Identity BR1 -UniversalGroupCachingEnabled $true   # if BR1 had no GC

# Replication operations
repadmin /kcc *
repadmin /syncall DC01 /AdeP
repadmin /replicate BR1-DC01 DC01 "DC=corp,DC=example,DC=com"
Sync-ADObject -Object 'CN=Alice Adams,OU=Finance,OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -Source DC01 -Destination BR1-DC01

# Time on PDC emulator
w32tm /config /manualpeerlist:"10.0.100.1,0x8" /syncfromflags:manual /reliable:yes /update
w32tm /query /status
```

## Verification Commands

| Command | What to look for |
|---|---|
| `netdom query fsmo` | Holder of each of the 5 roles |
| `repadmin /replsummary` | `fails/total` 0; largest delta < site link interval + a few minutes |
| `repadmin /showrepl * /csv \| ConvertFrom-Csv \| ? 'Number of Failures' -gt 0` | Every failing partner/partition |
| `repadmin /queue DC01` | Inbound queue near 0 |
| `repadmin /showutdvec DC02 DC=corp,DC=example,DC=com` | UTDV: every DC listed with recent timestamps |
| `Get-ADReplicationPartnerMetadata -Target DC01 -Partition *` | `LastReplicationSuccess`, `LastReplicationResult` 0 |
| `Get-ADReplicationFailure -Scope Site -Target BR1` | Empty list |
| `Get-ADReplicationConnection -Filter *` | KCC-generated connections (`AutoGenerated True`) |
| `dcdiag /test:replications /test:kccevent /test:topology /e` | All passed |
| `nltest /dsgetsite` (on a client) | Client's site matches its subnet |
| `w32tm /monitor` | All DCs within milliseconds of the PDC |

## Troubleshooting

```mermaid
flowchart TD
    A[repadmin shows failures] --> B{Error code}
    B -- "1722 RPC server unavailable / 1753 no endpoints" --> C[Network/firewall: TCP 135 + 49152-65535, DNS name of partner]
    B -- "8524 DNS lookup failure" --> D[Partner CNAME <DSA GUID>._msdcs missing<br/>fix DC DNS client, register records]
    B -- "-2146893022 / 1396 target principal" --> E[Secure channel or time skew<br/>netdom resetpwd, w32tm]
    B -- "8606 / 8614 lingering objects, tombstone" --> F[repadmin /removelingeringobjects<br/>DC offline > TSL: rebuild]
    B -- "8453 access denied" --> G[Permissions / RODC topology]
    B -- "Event 2095 / Dsa Not Writable" --> H[USN rollback: force demote and rebuild]
```

| Symptom | Likely cause | Fix |
|---|---|---|
| Branch users authenticate at HQ across the WAN | Branch subnet not defined or mapped to wrong site | Create/fix `New-ADReplicationSubnet`; check `nltest /dsgetsite` and netlogon.log (5807) |
| Changes take hours to reach the branch | Default site link interval 180 min | Lower to 15 min or enable change notification on the link |
| "Access denied" creating users at one DC, event 16645 | RID pool exhausted and RID master unreachable | Restore connectivity to or transfer/seize RID master |
| Users get "password incorrect" right after resetting at a branch | PDC emulator unreachable (password chaining fails) | Restore PDC reachability; check urgent replication |
| GPO edits fail / old settings in GPMC | Editing on a DC with stale SYSVOL, DFSR stuck (event 2213) | Resume DFSR (`wmic`/`Invoke-CimMethod` ResumeReplication per event text), non-authoritative restore if needed |
| Old DC returns after seizure, duplicate roles | Old holder brought back online | Disconnect, force-demote/rebuild, metadata cleanup |

## Knowledge Check

**Q1.** Which FSMO roles are forest-wide and which are domain-wide?

<details><summary>Answer</summary>

Forest: Schema Master, Domain Naming Master. Domain: RID Master, PDC Emulator, Infrastructure Master.

</details>

**Q2.** Which FSMO role outage do users notice first, and why?

<details><summary>Answer</summary>

The PDC emulator: it is the domain time source, receives urgent password updates (password-mismatch chaining), processes lockouts and is GPMC's default target, so time drift, lockout and fresh-password problems appear quickly.

</details>

**Q3.** When is it acceptable to seize a role, and what must happen to the former holder?

<details><summary>Answer</summary>

Only when the holder is permanently unavailable (failed hardware, unrecoverable). The former holder must never reconnect with its old database: rebuild it, and perform metadata cleanup.

</details>

**Q4.** Why does the Infrastructure Master placement not matter in a single-domain forest?

<details><summary>Answer</summary>

There are no cross-domain references (phantoms) to update; and in any forest where every DC is a GC, each DC already has current data for all domains.

</details>

**Q5.** What are the three main attributes of a site link and their defaults?

<details><summary>Answer</summary>

Cost (default 100), replication interval (default 180 minutes, minimum 15), and schedule (default always available).

</details>

**Q6.** A client with IP 10.1.100.60 logs on through a DC in HQ although BR1-DC01 is next to it. What is the most likely cause?

<details><summary>Answer</summary>

Subnet 10.1.100.0/24 is not defined or is associated with the wrong site, so the DC locator cannot place the client in BR1. Netlogon event 5807 / netlogon.log lists such unmapped clients.

</details>

**Q7.** What is USN rollback, and what is the supported recovery?

<details><summary>Answer</summary>

A DC restored by unsupported means (snapshot/image without VM-GenerationID) reuses old USNs with the same invocation ID; partners ignore its new changes. The DC detects it (event 2095) and pauses Netlogon. Recovery: forcibly demote/rebuild the DC and clean up metadata.

</details>

**Q8.** Which protocol replicates SYSVOL on current domain controllers, and what is a non-authoritative SYSVOL restore?

<details><summary>Answer</summary>

DFS Replication (DFSR). A non-authoritative restore discards the local SYSVOL replica's state so the DC re-synchronises from its partners (msDFSR-Enabled false → true on its subscription object, then `dfsrdiag pollad`).

</details>

**Q9.** Which DC should sync time from an external NTP source?

<details><summary>Answer</summary>

Only the PDC emulator of the forest-root domain. Everything else follows the domain hierarchy (`/syncfromflags:domhier`).

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-02-04-sites-fsmo-replication](labs/win-lab-02-04-sites-fsmo-replication/README.md) | 1 Fundamentals | Two-site topology (HQ/BR1) with subnets and a site link, branch DC, FSMO transfer and simulated seizure, PDC time source and replication/DFSR health checks with firewall and subnet faults |
| [win-lab-02-04-02-site-topology-design](labs/win-lab-02-04-02-site-topology-design/README.md) | 2 Intermediate | Hub-and-spoke design with three sites: link costs, schedules, change notification, transitivity and bridges, preferred bridgeheads and KCC/ISTG verification |
| [win-lab-02-04-03-replication-failure-recovery](labs/win-lab-02-04-03-replication-failure-recovery/README.md) | 3 Advanced | repadmin-driven recovery: _msdcs CNAME loss (8524), disabled inbound replication, tombstone lifetime exceeded with lingering objects, USN-rollback protection and strict consistency |
| [win-lab-02-04-04-dc-connectivity-time-and-replication-triage](labs/win-lab-02-04-04-dc-connectivity-time-and-replication-triage/README.md) | 2 Intermediate | Branch triage in a fixed order: client DNS and DC locator, manual NTP peer and clock skew, firewall-blocked RPC (1722), SYSVOL not shared, broken secure channel repaired without rejoin |

Previous: [Module 02-03](../03-group-policy/README.md) · Next: [Module 02-05 — Trusts and DNS Integration](../05-trusts-and-dns-integration/README.md).

### References

- FSMO placement and optimization: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/fsmo-placement-and-optimization-on-ad-dcs>
- Transfer or seize FSMO roles: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/transfer-or-seize-operation-master-roles-in-ad-ds>
- Active Directory replication concepts: <https://learn.microsoft.com/windows-server/identity/ad-ds/get-started/replication/active-directory-replication-concepts>
- Troubleshooting AD replication: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/troubleshoot-adreplication-guidance>
- Detecting and recovering from a USN rollback: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/detect-and-recover-from-usn-rollback>
- Authoritative and non-authoritative SYSVOL restore (DFSR): <https://learn.microsoft.com/troubleshoot/windows-server/group-policy/force-authoritative-non-authoritative-synchronization>

## ملخص بالعربية

Active Directory قاعدة بيانات متعددة الرؤوس، لكن هناك خمس عمليات يجب أن ينفذها خادم واحد فقط وتسمى أدوار
**FSMO**: على مستوى الغابة Schema Master و Domain Naming Master، وعلى مستوى المجال RID Master الذي يوزع مجموعات
الأرقام لإنشاء SIDs، و**PDC Emulator** وهو مصدر الوقت ومعالج قفل الحسابات وتغييرات كلمات المرور العاجلة —
وتعطّله أول ما يلاحظه المستخدمون — و Infrastructure Master الذي لا أهمية لمكانه إذا كانت كل وحدات التحكم GC.

ننقل الأدوار (Transfer) والخادم الأصلي متصل باستخدام `Move-ADDirectoryServerOperationMasterRole`، ونستولي
عليها (Seize) بإضافة `-Force` فقط عند فقدان الخادم نهائياً، وبعدها لا يجوز إعادة الخادم القديم للشبكة.

**المواقع Sites** تمثل الشبكات جيدة الاتصال وترتبط بها **الشبكات الفرعية Subnets** حتى يجد العميل وحدة تحكم
قريبة منه. **روابط المواقع Site Links** لها تكلفة وفاصل تكرار (أقل قيمة 15 دقيقة) وجدول زمني. أداة KCC تبني
اتصالات التكرار تلقائياً داخل الموقع على شكل حلقة، و ISTG يبني الاتصالات بين المواقع عبر خوادم Bridgehead.

نراقب التكرار بالأوامر `repadmin /replsummary` و`repadmin /showrepl` و`Get-ADReplicationFailure`. من أخطر
المشكلات **USN Rollback** الناتجة عن استرجاع DC من لقطة Snapshot بطريقة غير مدعومة، وعلاجها إعادة بناء الخادم.
أما SYSVOL فيتكرر عبر **DFSR** (و FRS أصبح قديماً وغير مدعوم)، ويمكن إجراء استعادة غير موثوقة أو موثوقة له.
وأخيراً يُضبط الوقت بحيث يأخذ PDC Emulator في المجال الجذري الوقت من مصدر NTP خارجي وبقية الأجهزة تتبع التسلسل.
