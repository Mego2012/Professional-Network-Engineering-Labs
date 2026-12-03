# TS-VBR-006 — All Hyper-V backup jobs fail after server security baseline GPO was linked

| Item | Value |
|---|---|
| Domain | Backup and recovery (Veeam Backup & Replication) |
| Difficulty | Advanced |
| Systems | VBR01 (workgroup), HV01 (domain member, on-host proxy), DC01 (GPO) — VBR v12/v13 |
| Related lab | [Lab 01-01 — Deploy a Veeam Backup Server](../../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-01-deploy-backup-server/README.md) |
| Related module | [Veeam 01 — Architecture and Deployment](../../../veeam/01-architecture-and-deployment/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    VBR01["VBR01 10.0.100.40<br/>backup server"] -- "TCP 6160/6162/6163<br/>BLOCKED" --x HV01
    subgraph HV01["HV01 10.0.100.41 (OU=Servers-Hardened)"]
        FW["Windows Firewall<br/>Domain profile: Block inbound<br/>Apply local rules: No (GPO)"]
        SVC["Veeam services listening<br/>6160 / 6162 / 6163"]
    end
    DC01["DC01 10.0.100.10<br/>GPO-Server-Baseline"] -. "Group Policy" .-> FW
```

> **Ticket #8355 (Backup operations):** "Since this morning all Hyper-V jobs
> fail. Yesterday the security team moved the Hyper-V hosts into the new
> *Servers-Hardened* OU. Nothing was changed in Veeam."

## Symptoms

| Works | Does not work |
|---|---|
| Ping, RDP, SMB (`\\hv01\c$`) from VBR01 to HV01 | `BJ-HV-AAP`, `BJ-HV-INFRA` fail for all VMs |
| Veeam services on HV01 are running | *Managed Servers → hv01 → Rescan* fails |
| Jobs that do not involve HV01 (agent job, config backup) | Replication `RJ-HQ-TO-DR` fails at source |

## Diagnostic Commands

**1. Job session error** (representative wording)

```text
Error: Failed to connect to Veeam Data Mover Service on host 'hv01.corp.example.com', port 6162
Unable to connect to the remote server
```

**2. Port tests from VBR01**

```text
PS C:\> 6160, 6162, 6163, 445 | ForEach-Object {
>>   Test-NetConnection hv01.corp.example.com -Port $_ -WarningAction SilentlyContinue |
>>   Select-Object RemotePort, TcpTestSucceeded }
RemotePort TcpTestSucceeded
---------- ----------------
      6160            False
      6162            False
      6163            False
       445             True
```

**3. Are the services listening on HV01?**

```text
PS C:\> Get-NetTCPConnection -State Listen -LocalPort 6160, 6162, 6163 | Select-Object LocalAddress, LocalPort, OwningProcess
LocalAddress LocalPort OwningProcess
------------ --------- -------------
0.0.0.0           6160          3012
0.0.0.0           6162          2876
0.0.0.0           6163          3340
```

Services are fine; the path is blocked on the host.

**4. Effective firewall policy on HV01**

```text
PS C:\> Get-NetFirewallProfile -PolicyStore ActiveStore -Name Domain |
>>   Select-Object Name, Enabled, DefaultInboundAction, AllowLocalFirewallRules
Name   Enabled DefaultInboundAction AllowLocalFirewallRules
----   ------- -------------------- -----------------------
Domain    True                Block                   False

PS C:\> Get-NetFirewallRule -PolicyStore ActiveStore -Direction Inbound -Enabled True |
>>   Where-Object DisplayName -like 'Veeam*' | Measure-Object | Select-Object Count
Count
-----
    0
PS C:\> Get-NetFirewallRule -PolicyStore PersistentStore -DisplayName 'Veeam*' | Measure-Object | Select-Object Count
Count
-----
    6
```

The local Veeam rules exist (PersistentStore) but are not in the active policy.

**5. Which GPO does that?** `gpresult /h hv01.html` on HV01 → *Windows Defender
Firewall → Domain Profile → Apply local firewall rules: No* from
`GPO-Server-Baseline`. Exported state:
[broken/HV01-firewall-effective.json](broken/HV01-firewall-effective.json).

## Root Cause Analysis

When Veeam deploys its components to a Windows server it creates **local**
inbound firewall rules for 6160, 6162, 6163 and the data mover range. The new
security baseline GPO enforces the domain firewall profile with *Apply local
firewall rules: No* — a sensible hardening setting that makes only GPO-defined
rules effective — but the GPO contains rules only for RDP, WinRM and SMB. As
soon as HV01 applied the GPO, the Veeam local rules were ignored, so VBR01 could
still reach SMB (445) but none of the Veeam service ports. The same would happen
on any other managed Windows server (repositories, proxies, agents) placed in
that OU.

## Correction

Keep the hardening; define the Veeam rules in Group Policy, scoped to the
backup infrastructure — [fixed/Set-VeeamGpoFirewallRules.ps1](fixed/Set-VeeamGpoFirewallRules.ps1):

```powershell
.\Set-VeeamGpoFirewallRules.ps1 -WhatIf
.\Set-VeeamGpoFirewallRules.ps1 -TargetOu 'OU=Servers-Hardened,DC=corp,DC=example,DC=com'
```

- `VBR-Control-In`: TCP 6160, 6162, 6163 from 10.0.100.40 and 10.1.100.40 only.
- `VBR-DataMover-In`: TCP 2500–3300 from 10.0.100.0/24 and 10.1.100.0/24.
- On HV01: `gpupdate /force`, then rescan the host in VBR.

Resulting state: [fixed/HV01-firewall-effective.json](fixed/HV01-firewall-effective.json).
Do **not** "fix" it by setting *Apply local firewall rules: Yes* globally or by
opening all inbound traffic — that undoes the security work.

## Verification

| Check | Expected |
|---|---|
| `Test-NetConnection hv01 -Port 6160/6162/6163` from VBR01 | `True` |
| `Get-NetFirewallRule -PolicyStore ActiveStore -Name VBR-*` on HV01 | Two GPO rules, enabled |
| Same test from a non-backup host (e.g. DC01) to 6162 | `False` — scoping works |
| *Rescan* of hv01 in VBR | Success |
| Next run of `BJ-HV-AAP` and `RJ-HQ-TO-DR` | `Success` |

## Lessons Learned

- Veeam's automatically created local firewall rules do not survive a GPO that disables local rule merge — include Veeam ports in the server baseline.
- Build firewall rules from the **Used Ports** page for your exact version and scope them to backup servers/subnets.
- Coordinate security baselines with the backup team; add "Veeam rescan and test job" to the GPO change checklist.
- `Test-NetConnection` from the backup server plus `Get-NetTCPConnection -State Listen` on the target separates "service down" from "path blocked" in two commands.

> **ملاحظة:** عند تعطيل دمج قواعد الجدار الناري المحلية عبر GPO تصبح قواعد Veeam المحلية بلا تأثير، ويجب تعريف منافذ Veeam داخل GPO نفسها.
