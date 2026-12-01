# Project 08 — Active Directory Enterprise Deployment

| Item | Value |
|---|---|
| Project ID | `08-active-directory-enterprise-deployment` |
| Difficulty | Advanced |
| Estimated time | 12 hours (WAN 2 h, DC builds 4 h, design objects 3 h, testing 3 h) |
| Platforms | GNS3, EVE-NG or CML for the WAN; Hyper-V or VMware Workstation for the Windows VMs |
| Exam mapping | AZ-802 AD DS objectives (confirm on the official exam page); legacy 70-742 for historical reference; ENCOR 3.2.b, 1.4 for the WAN |
| Validation status | Static review — not executed on an emulator |

CORP runs one forest, `corp.example.com`, across a head office and two branches.
This project designs and builds the directory **together with** the Cisco WAN it
depends on: AD sites, subnets and site links that mirror the OSPF topology; a
writable DC in the well-secured branch and an RODC in the branch with weak
physical security; FSMO placement; a tiered administration model with
delegation; a GPO security baseline; the DNS design and a backup strategy.

Related modules: [ADDS deployment](../../windows-server/02-active-directory/01-adds-deployment/README.md),
[OUs, users and groups](../../windows-server/02-active-directory/02-ous-users-and-groups/README.md),
[FSMO and replication](../../windows-server/02-active-directory/04-fsmo-and-replication/README.md),
[Trusts and DNS integration](../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md),
[Multi-site domain architecture](../../docs/architecture/multi-site-domain.md).

## 1. Business Requirements

| ID | Requirement | Design response |
|---|---|---|
| BR-1 | Users at every site log on and resolve names even when the WAN is down. | A DC + DNS + GC in every site (DC03 writable at BR1, RODC01 at BR2); branch routers serve DHCP locally with the local DC as first DNS server. |
| BR-2 | BR2 is a shared building with no locked server room; a stolen DC must not expose privileged credentials. | RODC with a Password Replication Policy that only caches BR2 users/computers; Tier 0 accounts explicitly denied; delegated RODC admin without domain rights; BitLocker on the RODC (procedure in section 8). |
| BR-3 | Replication must not saturate the 20 Mb/s BR2 circuit during business hours. | Site link SL-HQ-BR2 cost 200 / 60 min; HQ-R1 shapes to 20 Mb/s and guarantees Kerberos/DNS/LDAP with LLQ. |
| BR-4 | Clients must authenticate against the nearest DC. | One AD subnet per site matching the IP plan (`10.<site>.0.0/16`); DC locator uses the client's site. |
| BR-5 | Domain Admin credentials must never be exposed on workstations or member servers. | Three-tier model, Tier 0 PAW VLAN 98, network ACL limiting RDP/WinRM to DCs from PAWs, logon-restriction GPO. |
| BR-6 | Branch help desk staff can reset passwords only for their own site. | `dsacls` delegations on `OU=Users,OU=<site>,OU=Sites,OU=CORP`. |
| BR-7 | AD can be recovered from accidental deletion within 1 hour and from total loss within 1 day. | AD Recycle Bin, daily system-state + bare-metal backups on DC01 and DC03, GPO exports; authoritative restore procedure in section 12. |
| BR-8 | A consistent security baseline across DCs and members. | `CORP-DC-Baseline`, `CORP-Member-Baseline`, domain password/lockout policy. |

## 2. Architecture

```mermaid
flowchart TB
    subgraph Forest["Forest corp.example.com (NetBIOS CORP) — FFL/DFL Windows Server 2016"]
        subgraph HQ["Site HQ 10.0.0.0/16 + 10.255.0.0/16"]
            DC01["DC01 GC<br/>Schema, Naming, PDC"]
            DC02["DC02 GC<br/>RID, Infrastructure"]
        end
        subgraph BR1["Site BR1 10.1.0.0/16"]
            DC03["DC03 GC (writable)"]
        end
        subgraph BR2["Site BR2 10.2.0.0/16"]
            RODC["RODC01 GC (read-only)<br/>read-only DNS"]
        end
    end
    HQ -- "SL-HQ-BR1 cost 100, 15 min,<br/>change notification" --- BR1
    HQ -- "SL-HQ-BR2 cost 200, 60 min" --- BR2
```

### Design decisions

| Topic | Decision | Reasoning |
|---|---|---|
| Domains | Single forest, single domain | No legal/administrative separation requirement; one domain is simplest to secure and operate. |
| Functional level | Windows Server 2016 (`WinThreshold`) | Highest level in Server 2022; enables PAM features and Kerberos armoring. |
| Branch DCs | Writable at BR1, RODC at BR2 | BR1 has a secure server room and 100 Mb/s; BR2 has neither. An RODC cannot originate changes, and only cached secrets are exposed if stolen. |
| Global catalogs | All DCs are GCs | Single-domain forest: no phantom problem, so the Infrastructure Master can be anywhere; universal-group lookups never cross the WAN. |
| FSMO | DC01: Schema, Naming, PDC; DC02: RID, Infrastructure | Forest-wide roles together on the most protected DC; PDC on the best-connected DC (time root, password changes, GPO editing). RID on a second DC so a DC01 outage does not stop RID pool issuance. |
| Site links | No DEFAULTIPSITELINK; costs mirror OSPF (100 Mb/s → 100, 20 Mb/s → 200) | Keeps the KCC topology aligned with what the routers actually do. |
| "Bridge all site links" | Left enabled (default) | Lets BR1 and BR2 find each other through HQ if needed; the routed WAN is fully transitive. |
| Branch DHCP | IOS DHCP on branch routers | Survives WAN loss without a Windows DHCP server per branch; AD design is the focus here (Windows DHCP failover is in project 09). |
| Time | PDC emulator syncs to external NTP; all routers sync to DC01 (or the local DC) | One time root for Kerberos, logs and network devices. |

### Tiered administration model

```mermaid
flowchart LR
    T0["Tier 0<br/>DCs, AD, PAWs, PKI<br/>GG-T0-DC-Admins"]
    T1["Tier 1<br/>member servers, RODC local admin<br/>GG-T1-Server-Admins"]
    T2["Tier 2<br/>workstations, users<br/>GG-T2-Helpdesk-site, GG-T2-Desktop-site"]
    T0 -- "may control" --> T1
    T1 -- "may control" --> T2
    T2 -. "must never log on to" .-> T1
    T1 -. "must never log on to" .-> T0
```

OU layout (created by `New-TieredAdminModel.ps1`):

```text
corp.example.com
├── Domain Controllers                (Tier 0, CORP-DC-Baseline, CORP-Tier0-Logon-Restrict)
└── CORP                              (CORP-Member-Baseline)
    ├── Admin
    │   ├── Tier0 ─ Accounts, Groups, PAW
    │   ├── Tier1 ─ Accounts, Groups
    │   └── Tier2 ─ Accounts, Groups
    ├── Servers                        (delegated to GG-T1-Server-Admins)
    └── Sites
        ├── HQ  ─ Users, Computers     (delegated to GG-T2-*-HQ)
        ├── BR1 ─ Users, Computers     (delegated to GG-T2-*-BR1)
        └── BR2 ─ Users, Computers     (delegated to GG-T2-*-BR2)
```

## 3. Physical Topology

```mermaid
flowchart LR
    subgraph HQs["HQ"]
        R1["HQ-R1"]
        CSW["HQ-CSW1"]
        DC01["DC01"]
        DC02["DC02"]
        PAW["PAW01"]
        CLH["CL-HQ01"]
    end
    subgraph B1["Branch 1"]
        B1R["BR1-R1"]
        B1S["BR1-SW1"]
        DC03["DC03"]
        CL1["CL-BR1-01"]
    end
    subgraph B2["Branch 2"]
        B2R["BR2-R1"]
        B2S["BR2-SW1"]
        RODC["RODC01"]
        CL2["CL-BR2-01"]
    end
    R1 -- "Gi0/0 — Gi0/1" --- CSW
    CSW -- "Gi0/2" --- DC01
    CSW -- "Gi0/3" --- DC02
    CSW -- "Gi1/0" --- PAW
    CSW -- "Gi1/1" --- CLH
    R1 -- "Gi0/1 — Gi0/0 100 Mb/s" --- B1R
    R1 -- "Gi0/2 — Gi0/0 20 Mb/s" --- B2R
    B1R -- "Gi0/1 — Gi0/0 trunk" --- B1S
    B1S -- "Gi0/1" --- DC03
    B1S -- "Gi0/2" --- CL1
    B2R -- "Gi0/1 — Gi0/0 trunk" --- B2S
    B2S -- "Gi0/1" --- RODC
    B2S -- "Gi0/2" --- CL2
```

| Device | Image / VM | Notes |
|---|---|---|
| HQ-R1, BR1-R1, BR2-R1 | IOSv 15.9(3)M | Production: ISR 4000 / Catalyst 8200 |
| HQ-CSW1, BR1-SW1, BR2-SW1 | IOSvL2 15.2 | |
| DC01, DC02, DC03 | Windows Server 2022, 2 vCPU, 4 GB, extra 20 GB disk E: for backups | |
| RODC01 | Windows Server 2022 **Server Core**, 2 vCPU, 2 GB, vTPM for BitLocker | |
| PAW01, clients | Windows 11 Enterprise | |

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph A0["OSPF area 0 (MD5)"]
        R1["HQ-R1 10.0.0.1"]
        C["HQ-CSW1 10.0.0.2"]
        B1["BR1-R1 10.1.0.1"]
        B2["BR2-R1 10.2.0.1"]
    end
    C -- "10.255.0.0/30 cost 1" --- R1
    R1 -- "10.255.1.0/30 cost 1000" --- B1
    R1 -- "10.255.2.0/30 cost 5000" --- B2
    C --- H1["10.0.10/98/99/100.0/24"]
    B1 --- S1["10.1.10/99/100.0/24"]
    B2 --- S2["10.2.10/99/100.0/24"]
```

### Traffic that crosses the WAN (and how the network treats it)

| Flow | Ports | Class on HQ-R1 → BR2 |
|---|---|---|
| DNS, Kerberos, kpasswd, LDAP | 53, 88, 464, 389 TCP/UDP | `CM-AD-CONTROL` — LLQ 10 % |
| DRS replication (RPC), SMB (SYSVOL via DFSR), GC | 135, 49152–65535, 445, 3268 | `CM-AD-REPLICATION` — 30 % of remaining |
| Everything else | — | fair-queue |

RPC dynamic ports can be pinned (registry `TCP/IP Port` under
`NTDS\Parameters` and DFSR `Set-DfsrServiceConfiguration -RPCPort`) if a firewall
is later placed in the WAN path.

### DC locator in action

A client in `10.2.10.0/24` asks DNS for
`_ldap._tcp.BR2._sites.dc._msdcs.corp.example.com`. RODC01 answers. If RODC01
does not hold the user's password, it forwards the Kerberos request to a writable
DC in HQ over the WAN and, if the account is in `GG-RODC-Allowed-BR2`, caches
the password for next time.

## 5. Addressing Plan

Site numbering follows [ADDRESSING-STANDARD.md](../../docs/conventions/ADDRESSING-STANDARD.md).

| Site | AD subnet(s) | VLAN 10 USERS | VLAN 98 T0-PAW | VLAN 99 MGMT | VLAN 100 SERVERS |
|---|---|---|---|---|---|
| HQ | 10.0.0.0/16, 10.255.0.0/16 | 10.0.10.0/24 gw .1 (HQ-CSW1) | 10.0.98.0/24 | 10.0.99.0/24 | 10.0.100.0/24 |
| BR1 | 10.1.0.0/16 | 10.1.10.0/24 gw .1 (BR1-R1 Gi0/1.10) | — | 10.1.99.0/24 | 10.1.100.0/24 |
| BR2 | 10.2.0.0/16 | 10.2.10.0/24 gw .1 (BR2-R1 Gi0/1.10) | — | 10.2.99.0/24 | 10.2.100.0/24 |

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| HQ-R1 | Lo0 / Gi0/0 / Gi0/1 / Gi0/2 | 10.0.0.1/32, 10.255.0.1/30, 10.255.1.1/30, 10.255.2.1/30 | hub |
| HQ-CSW1 | Lo0 / Gi0/1 | 10.0.0.2/32, 10.255.0.2/30 | SVIs .1 in VLANs 10/98/99/100 |
| BR1-R1 | Lo0 / Gi0/0 | 10.1.0.1/32, 10.255.1.2/30 | subinterfaces .10/.99/.100, native .999 |
| BR2-R1 | Lo0 / Gi0/0 | 10.2.0.1/32, 10.255.2.2/30 | subinterfaces .10/.99/.100, native .999 |
| BR1-SW1 / BR2-SW1 | Vlan99 | 10.1.99.11/24, 10.2.99.11/24 | management |
| DC01 / DC02 | Ethernet | 10.0.100.11/24, 10.0.100.12/24 | DNS client: partner, then self |
| DC03 | Ethernet | 10.1.100.11/24 | DNS client: 10.0.100.11, then self |
| RODC01 | Ethernet | 10.2.100.11/24 | DNS client: 10.0.100.11, then self |
| PAW01 | Ethernet | 10.0.98.10/24 | static |
| Clients | Ethernet | DHCP .50–.254 | DNS: local DC, then DC01 |

DNS zones: `corp.example.com` and `_msdcs.corp.example.com` (AD-integrated,
secure only); reverse `0.10`, `1.10`, `2.10`, `255.10.in-addr.arpa` (forest
scope). The RODC hosts read-only copies and refers updates to a writable DC.

## 6. Device Configurations

| Device | File | Highlights |
|---|---|---|
| HQ-R1 | [configs/HQ-R1.cfg](configs/HQ-R1.cfg) | OSPF hub, fast hellos on WAN, hierarchical shaper + LLQ for AD to BR2 |
| HQ-CSW1 | [configs/HQ-CSW1.cfg](configs/HQ-CSW1.cfg) | VLAN 98 PAW, `ACL-DC-PROTECT` (RDP/WinRM to DCs only from PAWs), IOS DHCP for HQ users |
| BR1-R1 | [configs/BR1-R1.cfg](configs/BR1-R1.cfg) | router-on-a-stick, local DHCP with DNS = DC03 then DC01 |
| BR1-SW1 | [configs/BR1-SW1.cfg](configs/BR1-SW1.cfg) | access, trunk with native 999 |
| BR2-R1 | [configs/BR2-R1.cfg](configs/BR2-R1.cfg) | same pattern, DNS = RODC01 then DC01 |
| BR2-SW1 | [configs/BR2-SW1.cfg](configs/BR2-SW1.cfg) | access |

Network devices take NTP from the DC hierarchy (`ntp server 10.0.100.11`, branch
routers prefer their local DC), which in turn follows the PDC emulator.

## 7. Server Configurations

| Order | Script | Run on | Purpose |
|---|---|---|---|
| 1 | [Install-DomainController.ps1](servers/Install-DomainController.ps1) `-Role ForestRoot` | DC01 | `Network` then `Promote` phases; new forest |
| 2 | [New-AdSiteTopology.ps1](servers/New-AdSiteTopology.ps1) | DC01 | sites, subnets, site links, remove DEFAULTIPSITELINK |
| 3 | Install-DomainController.ps1 `-Role Additional -SiteName HQ` | DC02 | additional DC/GC/DNS |
| 4 | [Set-FsmoAndDnsDesign.ps1](servers/Set-FsmoAndDnsDesign.ps1) | DC01 | FSMO transfers, PDC time root, zones, forwarders, scavenging |
| 5 | [New-TieredAdminModel.ps1](servers/New-TieredAdminModel.ps1) | DC01 / PAW01 | OUs, tier groups, delegations, RODC groups, Recycle Bin |
| 6 | Install-DomainController.ps1 `-Role Additional -SiteName BR1` | DC03 | branch writable DC |
| 7 | Install-DomainController.ps1 `-Role ReadOnly -SiteName BR2` | RODC01 | RODC with PRP and delegated admin |
| 8 | [New-SecurityBaselineGpo.ps1](servers/New-SecurityBaselineGpo.ps1) | DC01 / PAW01 | password policy, three GPOs |
| 9 | [Backup-ActiveDirectory.ps1](servers/Backup-ActiveDirectory.ps1) | DC01, DC03 | WSB policy + GPO export |

All scripts accept `-WhatIf`/`-Confirm`, take credentials only through
`Get-Credential` / `Read-Host -AsSecureString`, and are idempotent (safe to re-run).

### Manual GPO settings (no cmdlet exists for user-rights assignment)

`CORP-Tier0-Logon-Restrict` → Computer Configuration → Policies → Windows Settings →
Security Settings → Local Policies → User Rights Assignment:

| Right | Groups |
|---|---|
| Deny log on locally | `GG-T1-Server-Admins`, `GG-T2-Helpdesk-*`, `GG-T2-Desktop-*` |
| Deny log on through Remote Desktop Services | same groups |
| Deny access to this computer from the network | `Local account and member of Administrators group` (S-1-5-114) |

Mirror the pattern one tier down (deny Tier 0 accounts on servers/workstations) so
Tier 0 credentials are never typed outside Tier 0. Add Tier 0 accounts to
**Protected Users** once all DCs run 2012 R2+ (they do).

### RODC password replication policy (verify after step 7)

```powershell
Get-ADDomainControllerPasswordReplicationPolicy -Identity RODC01 -Allowed
Get-ADDomainControllerPasswordReplicationPolicy -Identity RODC01 -Denied
# Pre-populate BR2 users so first logon works during a WAN outage
Get-ADGroupMember GG-RODC-Allowed-BR2 | ForEach-Object {
    Sync-ADObject -Object $_.DistinguishedName -Source DC01 -Destination RODC01 -PasswordOnly }
```

## 8. Implementation Procedure

1. **WAN** — load the six Cisco configs; verify `show ip ospf neighbor` on HQ-R1
   (three FULL adjacencies) and `show policy-map interface Gi0/2`.
2. **DC01** — `Install-DomainController.ps1 -Phase Network -NewComputerName DC01 -IPAddress 10.0.100.11 -DefaultGateway 10.0.100.1 -DnsServers 127.0.0.1`,
   reboot, `-Phase Promote -Role ForestRoot`.
3. **Sites** — on DC01 run `New-AdSiteTopology.ps1` (renames Default-First-Site-Name to `HQ`, so DC01 is
   already in HQ); verify with `Get-ADReplicationSiteLink -Filter *`. Sites must exist before any
   other DC is promoted with `-SiteName`.
4. **DC02** — Network phase with `-DnsServers 10.0.100.11`, then `-Role Additional -SiteName HQ`.
5. **FSMO + DNS** — `Set-FsmoAndDnsDesign.ps1`; `netdom query fsmo`.
6. **Tier model** — `New-TieredAdminModel.ps1` (must precede the RODC because the PRP groups are referenced).
7. **DC03** — Network phase (`10.1.100.11`, gw `10.1.100.1`, DNS `10.0.100.11`), then `-Role Additional -SiteName BR1`.
   Then set DNS client to `10.0.100.11, 127.0.0.1`.
8. **RODC01** — enable BitLocker on the OS volume first
   (`Install-WindowsFeature BitLocker; Enable-BitLocker -MountPoint C: -TpmProtector -UsedSpaceOnly`),
   then Network phase and `-Role ReadOnly -SiteName BR2`.
9. **Baseline** — `New-SecurityBaselineGpo.ps1`, then set the user rights in GPMC.
10. **Backups** — add disk E: to DC01 and DC03, run `Backup-ActiveDirectory.ps1 -TargetVolume E: -RunNow`.
11. **Clients** — join CL-HQ01, CL-BR1-01, CL-BR2-01; move them to `OU=Computers,OU=<site>,OU=Sites,OU=CORP`.
12. **Test** — sections 9 and 11.

## 9. Failure Scenarios

| ID | Failure | Inject | Expected behaviour | Recovery |
|---|---|---|---|---|
| FS-1 | BR2 WAN down | `shutdown` HQ-R1 Gi0/2 | OSPF dead after 20 s. BR2 users with cached credentials on RODC01 log on; users not in `GG-RODC-Allowed-BR2` (or never cached) fail; no password changes possible. DHCP continues from BR2-R1. | `no shutdown`; replication resumes on next 60-min schedule (`repadmin /syncall /AdeP` to force) |
| FS-2 | DC01 failure (holds Schema/Naming/PDC) | Power off DC01 | Logons continue via DC02/DC03; password changes still work but urgent replication to the PDC fails; time hierarchy falls back. If DC01 is permanently lost: **seize** PDC (and later Schema/Naming) on DC02 with `Move-ADDirectoryServerOperationMasterRole -Force`, then metadata cleanup. | Never bring a seized-from DC back online |
| FS-3 | Subnet missing | Delete `10.2.0.0/16` subnet object | BR2 clients get no site, DC locator returns any DC — logons cross the WAN; Netlogon Event 5807 on DCs, `NO_CLIENT_SITE` entries in `netlogon.log` | Recreate the subnet |
| FS-4 | Accidental OU deletion | Remove protection and delete `OU=Users,OU=BR1,...` | Users vanish; Recycle Bin allows `Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects \| Restore-ADObject` (restore parent OU first) | < 30 min with Recycle Bin |
| FS-5 | Stolen RODC | Assume RODC01 is stolen | `Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity RODC01 -RevealedAccounts` lists exposed accounts; delete the RODC computer object in ADUC choosing "reset passwords for user and computer accounts cached". Tier 0 was never cached. | Rebuild RODC01 |
| FS-6 | Time skew | On DC03 `Set-Date (Get-Date).AddMinutes(10)` with W32Time stopped | Kerberos fails for BR1 clients (`KRB_AP_ERR_SKEW`, Event 4771 0x25); replication with DC03 errors 1398 | Start W32Time, `w32tm /resync` |
| FS-7 | QoS removed during replication burst | `no service-policy output PM-WAN-BR2-SHAPE` + large GPO/SYSVOL change | Logon latency at BR2 rises sharply while DFSR transfers; restoring the shaper restores priority for Kerberos/DNS | Reapply policy |
| FS-8 | DNS misconfiguration on DC03 | Set DC03 DNS client to only `127.0.0.1` before first replication | "Island" DC: DC03 cannot locate partners, replication fails (Event 2087/2088) | Point to DC01 first, `ipconfig /registerdns`, `net stop netlogon & net start netlogon` |

## 10. Troubleshooting

```mermaid
flowchart TD
    A["Logon slow / fails at a branch"] --> B{"nltest /dsgetsite on client<br/>returns the right site?"}
    B -- "no" --> C["Subnet object missing or wrong<br/>Get-ADReplicationSubnet"]
    B -- "yes" --> D{"nltest /dsgetdc:corp.example.com<br/>returns local DC?"}
    D -- "no" --> E["Local DC down or SRV records missing:<br/>dcdiag /test:dns, nltest /dsregdns"]
    D -- "yes" --> F{"Kerberos errors?<br/>klist, Event 4771"}
    F -- "skew 0x25" --> G["w32tm /query /source, NTP chain"]
    F -- "none" --> H["Network: ping, OSPF, ACL-DC-PROTECT hits"]
```

| Question | Command |
|---|---|
| Replication health | `repadmin /replsummary`, `repadmin /showrepl * /csv`, `Get-ADReplicationFailure -Target DC03` |
| Topology generated by the KCC | `repadmin /kcc`, `Get-ADReplicationConnection -Filter *`, `repadmin /istg` |
| Site/DC selection | `nltest /dsgetsite`, `nltest /dsgetdc:corp.example.com /force`, `%windir%\debug\netlogon.log` |
| FSMO holders | `netdom query fsmo`, `Get-ADForest \| Select SchemaMaster,DomainNamingMaster` |
| DNS registration | `dcdiag /test:dns /v`, `Resolve-DnsName _ldap._tcp.BR2._sites.dc._msdcs.corp.example.com -Type SRV` |
| RODC cache | `Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity RODC01 -RevealedAccounts` |
| Delegation | `dsacls "OU=Users,OU=BR1,OU=Sites,OU=CORP,DC=corp,DC=example,DC=com"` |
| GPO application | `gpresult /h report.html`, `Get-GPResultantSetOfPolicy` |
| WAN | `show ip ospf neighbor`, `show policy-map interface Gi0/2`, `show access-lists ACL-DC-PROTECT` |

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T08-01 | `repadmin /replsummary` on DC01 | 0 failures, 4 DCs listed | to be recorded by learner |
| T08-02 | `netdom query fsmo` | Schema/Naming/PDC = DC01; RID/Infrastructure = DC02 | to be recorded by learner |
| T08-03 | `nltest /dsgetdc:corp.example.com` from CL-BR1-01 and CL-BR2-01 | DC03 (site BR1); RODC01 (site BR2) | to be recorded by learner |
| T08-04 | `Get-ADReplicationSiteLink -Filter *` | Two links, costs 100/200, intervals 15/60; no DEFAULTIPSITELINK | to be recorded by learner |
| T08-05 | Log on as a BR2 user, then `Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity RODC01 -RevealedAccounts` | User and CL-BR2-01 computer revealed; no Tier 0 account | to be recorded by learner |
| T08-06 | Attempt to create a user while connected to RODC01 (`New-ADUser -Server RODC01`) | Referral to a writable DC / write refused | to be recorded by learner |
| T08-07 | As `GG-T2-Helpdesk-BR1` member reset a BR1 user, then an HQ user | BR1 succeeds; HQ "Access is denied" | to be recorded by learner |
| T08-08 | RDP to DC01 from CL-HQ01 and from PAW01 | CL-HQ01 blocked (ACL log hit); PAW01 connects | to be recorded by learner |
| T08-09 | `gpresult /r /scope computer` on DC02 and CL-HQ01 | DC: CORP-DC-Baseline + Tier0 restrict; client: CORP-Member-Baseline | to be recorded by learner |
| T08-10 | FS-1 with a cached and an uncached BR2 user | Cached logs on; uncached fails | to be recorded by learner |
| T08-11 | FS-4 restore via Recycle Bin | All objects back with group memberships | to be recorded by learner |
| T08-12 | `Get-WBSummary` on DC01, DC03 | Last successful backup today | to be recorded by learner |
| T08-13 | `show ntp associations` on BR2-R1 and `w32tm /query /source` on CL-BR2-01 | Synced to RODC01/DC01; client source is a DC | to be recorded by learner |

## 12. Final Documentation

### As-built summary

| Item | Value |
|---|---|
| Forest / domain | `corp.example.com` / `CORP`, FFL+DFL `WinThreshold` |
| DCs | DC01, DC02 (HQ), DC03 (BR1), RODC01 (BR2); all GC + DNS |
| FSMO | DC01: Schema, Naming, PDC; DC02: RID, Infrastructure |
| Sites / subnets | HQ 10.0.0.0/16 + 10.255.0.0/16; BR1 10.1.0.0/16; BR2 10.2.0.0/16 |
| Site links | SL-HQ-BR1 100/15 min + change notification; SL-HQ-BR2 200/60 min |
| PRP (RODC01) | Allowed: `GG-RODC-Allowed-BR2`; Denied: default denied group + Tier 0 groups + BUILTIN\Administrators |
| GPOs | Default Domain Policy (password 14 chars, lockout 10/15 min), CORP-DC-Baseline, CORP-Member-Baseline, CORP-Tier0-Logon-Restrict |
| Backups | WSB daily 21:00 system state + BMR to E: on DC01/DC03, GPO export; Recycle Bin enabled |
| WAN | OSPF area 0; BR1 100 Mb/s cost 1000; BR2 20 Mb/s cost 5000, shaped with LLQ for AD control traffic |

### Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-12-01 | Initial design, WAN configs and build scripts (static review) |
| 1.1 | to be recorded by learner | As-built corrections |

### Runbook

**Add a new branch (BR3).** Allocate `10.3.0.0/16`; deploy BR3-R1/BR3-SW1 from
the BR1 templates; create site `BR3`, subnet `10.3.0.0/16`, site link
`SL-HQ-BR3` with a cost matching the circuit; add `HQ`, `BR1`, `BR2` site
OU/delegation pattern for `BR3` (`New-TieredAdminModel.ps1 -Sites BR3`); decide
writable vs RODC using the BR-2 criteria.

**Authoritative restore of a deleted object when the Recycle Bin cannot help**
(e.g. deleted before it was enabled): boot DC01 into DSRM
(`bcdedit /set safeboot dsrepair`), `wbadmin start systemstaterecovery -version:<id>`,
then `ntdsutil "activate instance ntds" "authoritative restore" "restore subtree <DN>" quit quit`,
remove the safeboot flag, reboot, verify replication of the restored objects.

**Seizing FSMO roles after permanent loss of DC01.** On DC02:
`Move-ADDirectoryServerOperationMasterRole -Identity DC02 -OperationMasterRole SchemaMaster,DomainNamingMaster,PDCEmulator -Force`,
then metadata cleanup (delete DC01 in *Active Directory Sites and Services*),
reconfigure the PDC time source on DC02, update `ntp server` on the routers.

**Monthly checks.** `repadmin /replsummary`, `dcdiag /e /q`, review RODC revealed
accounts, verify backups are newer than 7 days and test one restore per quarter
in an isolated lab, review membership of Tier 0 groups.
