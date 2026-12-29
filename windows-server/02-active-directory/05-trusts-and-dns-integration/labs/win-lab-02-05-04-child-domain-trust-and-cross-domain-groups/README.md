# Lab 02-05-04 — Child Domain, Automatic Parent-Child Trust and Cross-Domain Group Nesting (AGUDLP)

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802 1.2.a and 1.3.b. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-05-04-child-domain-trust-and-cross-domain-groups` |
| Track / Module | Windows Server — [02-05 Trusts and DNS Integration](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), forest from Lab 02-01; not CML-Free compatible |
| Exam mapping | AZ-802 1.2.a trusts · 1.3.b users and groups in multi-domain environments |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Create a **child domain** and the **DNS delegation** for it in the parent zone.
- Inspect the automatic **two-way transitive parent-child trust** with `Get-ADTrust`, `nltest` and `netdom`, and verify it.
- Explain the trust types you could add (shortcut, external, forest, realm) and when each is used.
- Apply **AGUDLP** across two domains: accounts → global groups per domain → a universal group → a domain local group on the resource → permission.
- Learn which **cross-domain memberships** each group scope accepts, and why universal group changes replicate to every GC.

## 2. Scenario

Corp opens an EMEA division that wants its own domain for delegated administration and password policy, inside
the same forest. Sales staff in both HQ and EMEA must share files on `\\SRV01\Sales` in the root domain. The help desk
needs a group design that survives more divisions later without touching the file server's ACL again.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Root domain DC/DNS/GC (from Lab 02-01) | Windows Server 2025 | 2 / 4 GB | 1 |
| EMEA-DC01 | First DC/DNS/GC of `emea.corp.example.com` | Windows Server 2025 Server Core evaluation | 2 / 2 GB | 1 |
| SRV01 | Root member, file share `Sales`, RSAT AD PowerShell | Windows Server 2025 Server Core evaluation | 2 / 2 GB | 1 |
| LAB-SW | 10.0.100.0/24 | Internal switch / NAT network | — | 1 |

Evaluation media are sufficient; no other licence needed. Not CML-Free compatible (no Windows images).

## 4. Topology

```mermaid
flowchart TB
    subgraph F["Forest corp.example.com"]
        ROOT["corp.example.com (CORP)<br/>DC01 10.0.100.10<br/>SRV01 10.0.100.20"]
        CHILD["emea.corp.example.com (EMEA)<br/>EMEA-DC01 10.0.100.40"]
        ROOT <== "parent-child trust<br/>two-way, transitive, automatic" ==> CHILD
    end
    subgraph G["Group chain for \\\\SRV01\\Sales"]
        U1["hq-sales1 (CORP)"] --> GG1["GG-HQ-Sales (CORP, global)"]
        U2["emea-sales1 (EMEA)"] --> GG2["GG-EMEA-Sales (EMEA, global)"]
        GG1 --> UG["UG-Sales-All (CORP, universal)"]
        GG2 --> UG
        UG --> DL["DL-SRV01-Sales-Modify (CORP, domain local)"]
        DL --> P["Share + NTFS Modify on SRV01"]
    end
```

All three servers share `LAB-SW` 10.0.100.0/24 (one site); the domain boundary is logical, not a network boundary.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | Domain |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | corp.example.com |
| EMEA-DC01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | promotion: 10.0.100.10; after: 127.0.0.1, 10.0.100.10 | emea.corp.example.com |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | corp.example.com |

## 6. VLAN Table

Not applicable — one lab segment without 802.1Q; both domains use the same subnet and AD site.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Install-LabChildDomain.ps1](scripts/Install-LabChildDomain.ps1) | EMEA-DC01 | IP/DNS, locator check, `Install-ADDSDomain -DomainType ChildDomain -CreateDnsDelegation` |
| [scripts/New-LabCrossDomainGroups.ps1](scripts/New-LabCrossDomainGroups.ps1) | SRV01 (RSAT) | Users, AGUDLP chain across domains, share and NTFS permission |

## 8. Implementation Steps

**Task 1 — Create the child domain (EMEA-DC01)**

```powershell
.\Install-LabChildDomain.ps1 -Credential (Get-Credential CORP\Administrator) -WhatIf
.\Install-LabChildDomain.ps1 -Credential (Get-Credential CORP\Administrator)
# after the reboot
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 127.0.0.1, 10.0.100.10
```

Creating a domain in an existing forest requires **Enterprise Admins** (the domain naming master on DC01 must be online).
The promotion writes an NS delegation for `emea` into the `corp.example.com` zone.

**Task 2 — Inspect and verify the trust (DC01)**

```powershell
Get-ADTrust -Filter * | Select-Object Name, Direction, TrustType, ForestTransitive, IntraForest, SIDFilteringQuarantined
nltest /domain_trusts /all_trusts /v
netdom trust corp.example.com /domain:emea.corp.example.com /verify
Get-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName emea
```

`IntraForest True`, `Direction BiDirectional`: the parent-child trust is created by promotion, cannot be removed
while the domain exists, and is **transitive** — every domain in the forest trusts every other through the tree.

**Task 3 — Know the other trust types (discussion, no build)**

| Trust | Between | Transitive | Typical reason |
|---|---|---|---|
| Parent-child / tree-root | Domains of one forest | Yes, automatic | Created by promotion |
| Shortcut | Two domains of one forest | Yes | Shorten the Kerberos referral path between deep domains |
| External | A domain and a domain in another forest | No | Access to one domain only (legacy, NTLM-friendly) |
| Forest | Two forest root domains | Yes (between the forests' domains) | M&A, partner forests; selective authentication possible (Lab 02-05) |
| Realm | A domain and a non-Windows Kerberos realm | Configurable | MIT Kerberos interop |

**Task 4 — Build the AGUDLP chain (SRV01)**

```powershell
Install-WindowsFeature RSAT-AD-PowerShell
.\New-LabCrossDomainGroups.ps1 -WhatIf
.\New-LabCrossDomainGroups.ps1
```

**Task 5 — Explore the scope rules**

```powershell
# Allowed: a global group from EMEA in a universal or domain local group of CORP (done by the script).
# Refused: a user from EMEA directly in a GLOBAL group of CORP
Add-ADGroupMember -Server DC01 -Identity GG-HQ-Sales -Members (Get-ADUser -Server EMEA-DC01.emea.corp.example.com emea-sales1)
# Allowed but poor design: EMEA user directly in the domain local group
Get-ADGroup -Server DC01 DL-SRV01-Sales-Modify | Select-Object GroupScope
```

| Scope | Members may come from | Can be used for permissions in |
|---|---|---|
| Global | Its own domain only (users, computers, global groups) | Any domain of the forest and trusting domains |
| Universal | Any domain of the forest (users, computers, global and universal groups) | Any domain of the forest; membership stored in every **GC** |
| Domain local | Any trusted domain (users, computers, global and universal groups) + domain local groups of its own domain | Its own domain only |

**Task 6 — Test access as an EMEA user**

From SRV01 (or a client) open a session as `EMEA\emea-sales1` and write a file:

```powershell
$c = Get-Credential EMEA\emea-sales1
New-PSDrive -Name S -PSProvider FileSystem -Root \\SRV01\Sales -Credential $c
Set-Content S:\emea-test.txt 'written by EMEA'
```

Kerberos uses a referral from the EMEA KDC to the CORP KDC through the parent-child trust to obtain the service
ticket for `cifs/SRV01.corp.example.com`.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADDomain -Server EMEA-DC01.emea.corp.example.com \| Select DNSRoot, ParentDomain` | Child domain exists below corp.example.com |
| `netdom trust corp.example.com /domain:emea.corp.example.com /verify` | Trust secret and secure channel are valid |
| `Resolve-DnsName -Name EMEA-DC01.emea.corp.example.com` on SRV01 | Delegation from the parent zone works |
| `(Get-ADGroup UG-Sales-All -Properties member).member` | Members from both domains |
| `whoami /groups` in a session of `EMEA\emea-sales1` on SRV01 | `CORP\UG-Sales-All` and `CORP\DL-SRV01-Sales-Modify` appear in the token |
| `Get-SmbShareAccess Sales` and `(Get-Acl C:\Shares\Sales).Access` | Only the domain local group is granted Change/Modify |

## 10. Expected Output

Representative output:

```text
PS C:\> Get-ADTrust -Filter * | Select Name, Direction, TrustType, IntraForest

Name                  Direction     TrustType IntraForest
----                  ---------     --------- -----------
emea.corp.example.com BiDirectional    Uplevel        True

PS C:\> netdom trust corp.example.com /domain:emea.corp.example.com /verify
The trust between emea.corp.example.com and corp.example.com has been successfully verified
The command completed successfully.
```

In Task 5 the attempt to put `EMEA\emea-sales1` into the global group `GG-HQ-Sales` ends with an error from
`Add-ADGroupMember` (the wording varies by version): a global group accepts members only from its own domain.

## 11. Troubleshooting Scenarios

**Fault A — Clients in the root domain cannot find EMEA DCs**

- *Break it:* `Remove-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName emea -Force` on DC01.
- *Symptoms:* `Resolve-DnsName EMEA-DC01.emea.corp.example.com` fails on SRV01; EMEA users cannot authenticate to SRV01; `netdom trust … /verify` may fail with a locator error.
- *Diagnose:* `Get-DnsServerZoneDelegation -Name corp.example.com`; `nltest /dsgetdc:emea.corp.example.com` from SRV01.
- *Root cause:* the parent zone no longer refers `emea` queries to the child's DNS server.
- *Fix:* `Add-DnsServerZoneDelegation -Name corp.example.com -ChildZoneName emea -NameServer EMEA-DC01.emea.corp.example.com -IPAddress 10.0.100.40` (or store the child zone forest-wide).

**Fault B — EMEA user gets "Access denied" right after being added**

- *Break it:* create `emea-sales2`, add it to GG-EMEA-Sales, and immediately test Task 6 with a session that was opened earlier.
- *Symptoms:* access denied; `whoami /groups` lacks the CORP groups.
- *Root cause:* group membership is evaluated at logon (in the Kerberos ticket/PAC); existing sessions keep the old token, and the universal group change must also replicate to the GC used.
- *Fix:* sign out/in (or `klist purge`), check `repadmin /showrepl` to the GC, retry.

**Fault C — Trust verification fails after time drift**

- *Break it:* on EMEA-DC01 `Set-Date (Get-Date).AddMinutes(10)` after stopping `w32time`.
- *Symptoms:* `netdom trust … /verify` fails; Kerberos errors `KRB_AP_ERR_SKEW` (event 4 / 7 in System log).
- *Diagnose:* `w32tm /stripchart /computer:DC01 /samples:3`.
- *Root cause:* Kerberos tolerates 5 minutes of skew by default; child-domain DCs must follow the forest time hierarchy.
- *Fix:* `Start-Service w32time; w32tm /config /syncfromflags:domhier /update; w32tm /resync`.

## 12. Final Solution

`emea.corp.example.com` is a child domain with an automatic two-way transitive trust to `corp.example.com` and a DNS
delegation in the parent zone. Access to `\\SRV01\Sales` follows AGUDLP: `hq-sales1` → `GG-HQ-Sales`, `emea-sales1` →
`GG-EMEA-Sales` (EMEA) → `UG-Sales-All` → `DL-SRV01-Sales-Modify` → share Change + NTFS Modify. A new division only
needs its own global group added to `UG-Sales-All`. Scripts: [Install-LabChildDomain.ps1](scripts/Install-LabChildDomain.ps1) ·
[New-LabCrossDomainGroups.ps1](scripts/New-LabCrossDomainGroups.ps1).

## 13. Lessons Learned

- Domains inside a forest trust each other automatically and transitively; you add trusts only for shortcuts or other forests.
- Global groups collect people **per domain**, universal groups collect global groups **across domains**, domain local groups **receive permissions**.
- Universal group membership lives in every GC: keep it stable (nest global groups, not users) to limit replication.
- DNS delegation is part of creating a child domain; losing it looks like a trust problem.

> **ملاحظة:** المجموعة Global لا تقبل أعضاء من Domain آخر؛ اجمع مستخدمي كل Domain في Global ثم ضعها في Universal.

### References

- Install-ADDSDomain: <https://learn.microsoft.com/powershell/module/addsdeployment/install-addsdomain>
- Trust types and directions: <https://learn.microsoft.com/entra/identity/domain-services/concepts-forest-trust>
- Group scope: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/understand-security-groups>
- Get-ADTrust: <https://learn.microsoft.com/powershell/module/activedirectory/get-adtrust>

## 14. Cleanup and Reset

1. SRV01: `Remove-SmbShare Sales -Force; Remove-Item C:\Shares\Sales -Recurse -Force`; remove the CORP groups and `hq-sales1` (`Remove-ADGroup`, `Remove-ADUser`).
2. Remove the child domain (EMEA-DC01, as Enterprise Admin) — this deletes the domain and its trust:
   ```powershell
   Uninstall-ADDSDomainController -LastDomainControllerInDomain -RemoveApplicationPartitions -Credential (Get-Credential CORP\Administrator) `
       -LocalAdministratorPassword (Read-Host -AsSecureString 'New local admin password')
   ```
3. On DC01 confirm `Get-ADTrust -Filter *` is empty and remove the `emea` delegation and any stale `_msdcs` records.
4. Alternatively revert DC01, EMEA-DC01 and SRV01 together to the checkpoint taken before Task 1.
