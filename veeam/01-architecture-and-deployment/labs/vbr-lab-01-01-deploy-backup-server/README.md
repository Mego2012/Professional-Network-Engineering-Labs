# Lab 01-01 — Deploy a Veeam Backup Server and Register a Hyper-V Host with Least Privilege

**Scope:** Exam — VMCE+ (VBR v13). Works with v12 (legacy VMCE v12 mapping) with the differences noted.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-01-01-deploy-backup-server` |
| Track / Module | Veeam — [01 Architecture and Deployment](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first Windows-based backup server, inventory and repository |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 Community Edition (free); Windows Server 2022/2025 evaluation (180-day, free); Hyper-V host with nested virtualization |
| Exam mapping | VMCE+ — core components, deployment, initial configuration, security best practices |
| Validation status | Static review — scripts written against the Veeam PowerShell reference, not executed on a hypervisor |

## 1. Objective

- Prepare a Windows Server VM as backup server **VBR01** in a **workgroup**, with a dedicated ReFS backup volume.
- Install Veeam Backup & Replication (Windows installation, bundled PostgreSQL) and the console.
- Prepare Hyper-V host **HV01** (domain member of `corp.example.com`) with a least-privilege service account.
- Store the host credential in Credentials Manager and register HV01 with PowerShell.
- Create a Windows backup repository on `D:\VeeamBackups` and verify services, ports, inventory and licence.
- Diagnose two deployment faults: blocked SMB during component deployment and a console/server connection problem.

## 2. Scenario

Corp (domain `corp.example.com`) runs its server workloads on a Hyper-V host.
Until now backups were Windows Server Backup jobs on each VM, which nobody
tested. Management approved Veeam. The security team insists that the backup
server is **not** joined to `corp.example.com` and that Veeam only receives the
minimum rights it needs. You build the first backup server and connect it to the
production Hyper-V host. Later labs of this track build on this deployment.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, console, PostgreSQL, default proxy/repository | Windows Server 2025 Standard (Desktop Experience), workgroup | 4 / 8 GB / 80 GB OS + 200 GB data | 1 |
| HV01 | Hyper-V host (on-host proxy) running 2 small nested VMs (`APP01`, `FS01`) | Windows Server 2025 Datacenter with Hyper-V, nested virtualization | 4 / 12 GB / 200 GB | 1 |
| DC01 | Existing DC and DNS for `corp.example.com` (from the Windows Server track) | Windows Server 2025 Standard | 2 / 4 GB / 60 GB | 1 |
| LAB-SW | Lab segment | Hyper-V private virtual switch (or internal switch + NAT at 10.0.100.1 if Internet access is needed for downloads) | — | 1 |

Software: Veeam Backup & Replication ISO (v13 recommended; v12 works) and a
licence — **Community Edition** is enough (check the current instance limit
on veeam.com). Windows Server 2022 works for all VMs.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10<br/>AD DS / DNS corp.example.com"]
        VBR01["VBR01 (workgroup)<br/>10.0.100.40<br/>VBR + PostgreSQL<br/>D: ReFS VeeamBackups"]
        HV01["HV01<br/>10.0.100.41<br/>Hyper-V, on-host proxy"]
    end
    subgraph NEST["HV01 NESTED-SW (internal)"]
        APP01["APP01 test VM"]
        FS01V["FS01 test VM"]
    end
    VBR01 -- "Ethernet - LAB-SW:port1" --- SEG
    HV01 -- "Ethernet - LAB-SW:port2" --- SEG
    DC01 -- "Ethernet - LAB-SW:port3" --- SEG
    HV01 --- NEST
    VBR01 -. "445/135 deploy, 6160/6162/6163 control" .-> HV01
    HV01 == "backup data TCP 2500-3300" ==> VBR01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Domain |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | corp.example.com |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 (optional) | 10.0.100.10 | workgroup, DNS suffix corp.example.com |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 | corp.example.com |

Create DNS A records for `vbr01.corp.example.com` (10.0.100.40) on DC01 so that
hosts can resolve the workgroup backup server:
`Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name vbr01 -IPv4Address 10.0.100.40`.

## 6. VLAN Table

Not applicable — single untagged server segment. On Hyper-V all three VMs connect to the private switch `LAB-SW` without a VLAN ID; on VMware use one host-only VMnet.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Initialize-VbrServerHost.ps1](scripts/Initialize-VbrServerHost.ps1) | VBR01 | Static IP, DNS, workgroup check, ReFS 64 KB backup volume, rename |
| [scripts/Initialize-HyperVLabHost.ps1](scripts/Initialize-HyperVLabHost.ps1) | HV01 | Hyper-V role, nested switch, `CORP\svc-vbr-hv` in local Administrators, SMB-In rule |
| [scripts/Register-VbrLabInfrastructure.ps1](scripts/Register-VbrLabInfrastructure.ps1) | VBR01 | Store credential, add HV01, add repository `LAB-REPO-01` |
| [scripts/Test-VbrDeployment.ps1](scripts/Test-VbrDeployment.ps1) | VBR01 | Read-only verification of services, ports, inventory and licence |

All scripts support `-WhatIf`, prompt for credentials and contain no secrets.

## 8. Implementation Steps

**Task 1 — Prepare VBR01.** Add a second 200 GB virtual disk, then:

```powershell
Get-Disk | Where-Object PartitionStyle -eq 'RAW'           # note the disk number
.\Initialize-VbrServerHost.ps1 -BackupDiskNumber 1 -WhatIf
.\Initialize-VbrServerHost.ps1 -BackupDiskNumber 1 -Verbose
Restart-Computer
```

ReFS with 64 KB clusters lets Veeam use **block cloning** (fast clone), which
makes synthetic full backups almost free in I/O and space. Keeping VBR01 in a
workgroup is the security decision of this lab.

**Task 2 — Install Veeam Backup & Replication.** Mount the ISO and run the
setup on VBR01:

1. Choose *Install Veeam Backup & Replication* (Windows installation).
2. Provide the licence file, or continue without one to run **Community Edition**.
3. Let setup install the missing prerequisites (.NET, Visual C++ runtimes) and
   keep the default **PostgreSQL** instance (v12+ default).
4. Keep the default service account (LocalSystem) — the server is in a workgroup.
5. Leave the default ports (Veeam Backup Service 9392 for the console).

> **v13 note:** v13 can alternatively be deployed as the **Veeam Software
> Appliance** (Linux-based). This lab uses the Windows installation because it
> is closest to the v12 experience and runs on any hypervisor. The rest of the
> lab is identical for an appliance-based backup server except for Task 1.

After setup, open the console once and connect to `localhost` to confirm it
works. Change the location of the *Default Backup Repository* later — it lives
on `C:` by default.

**Task 3 — Prepare HV01.** On DC01 create the service account:

```powershell
New-ADUser -Name 'svc-vbr-hv' -SamAccountName 'svc-vbr-hv' -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com' `
    -AccountPassword (Read-Host -AsSecureString 'svc-vbr-hv password') -Enabled $true -PasswordNeverExpires $true
```

On the physical host enable nested virtualization for HV01, then on HV01:

```powershell
Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true   # physical host, HV01 powered off
.\Initialize-HyperVLabHost.ps1 -WhatIf
.\Initialize-HyperVLabHost.ps1      # reboot after the role install, then run again
```

Create two small nested VMs (`APP01`, `FS01`, Generation 2, 1 GB RAM, any OS or
even an empty VHDX) on `NESTED-SW` so later labs have something to protect.

**Task 4 — Register HV01 and the repository.**

```powershell
.\Register-VbrLabInfrastructure.ps1 -WhatIf
.\Register-VbrLabInfrastructure.ps1 -Verbose
```

The script stores `CORP\svc-vbr-hv` in Credentials Manager (encrypted in the
configuration database), adds HV01 — Veeam pushes the Installer, Data Mover and
Hyper-V Integration services over SMB/RPC — and creates `LAB-REPO-01` on
`D:\VeeamBackups`. In the console you will see HV01 under *Managed Servers →
Microsoft Hyper-V* and the repository under *Backup Infrastructure → Backup
Repositories*.

**Task 5 — Restrict console access.** In the console open *Users and Roles*
and confirm only the local `vbradmin` account (create it on VBR01; do not use
the built-in Administrator) has the *Veeam Backup Administrator* role. MFA is
configured in Module 06.

**Task 6 — Verify** with [scripts/Test-VbrDeployment.ps1](scripts/Test-VbrDeployment.ps1) (section 9).

## 9. Verification

| Command (on VBR01) | Proves |
|---|---|
| `Get-Service Veeam*, postgresql*` | Backup server services and the bundled database are running |
| `.\Test-VbrDeployment.ps1 \| Format-Table` | Services, TCP 445/135/6160/6162/6163 to HV01, inventory and licence in one report |
| `Get-VBRServer \| Select Name, Type` | HV01 registered as `HvServer` |
| `Get-VBRBackupRepository \| Select Name, Path` | `LAB-REPO-01` at `D:\VeeamBackups` |
| `Get-VBRCredentials \| Select Name, Description` | Only the intended service account is stored |
| `(Get-CimInstance Win32_ComputerSystem).PartOfDomain` | `False` — VBR01 is not in the production domain |
| On HV01: `Get-Service Veeam*` | Veeam services installed by the backup server |

## 10. Expected Output

Representative output; names and dates differ.

```text
PS C:\Lab> .\Test-VbrDeployment.ps1 | Format-Table -AutoSize

Check          Target                         Passed Detail
-----          ------                         ------ ------
Service        postgresql-x64-15              True   Running
Service        VeeamBackupSvc                 True   Running
Service        VeeamDeploySvc                 True   Running
Service        VeeamTransportSvc              True   Running
TCP 445        hv01.corp.example.com          True   10.0.100.41
TCP 135        hv01.corp.example.com          True   10.0.100.41
TCP 6160       hv01.corp.example.com          True   10.0.100.41
TCP 6162       hv01.corp.example.com          True   10.0.100.41
TCP 6163       hv01.corp.example.com          True   10.0.100.41
Managed server VBR01                          True   Local
Managed server hv01.corp.example.com          True   HvServer
Repository     Default Backup Repository      True   C:\Backup
Repository     LAB-REPO-01                    True   D:\VeeamBackups
Licence        Community                      True   Free expires
```

The list of `Veeam*` services varies by version and installed components; the
PostgreSQL service name contains the bundled major version.

## 11. Troubleshooting Scenarios

### Fault A — Adding HV01 fails: SMB blocked

- **Break it:** on HV01 run `Disable-NetFirewallRule -Name 'FPS-SMB-In-TCP'`, remove HV01 from the console (*Managed Servers → Remove*), then re-run Task 4.
- **Symptoms:** the add-server wizard (or `Add-VBRHvHost`) fails while deploying components with a message about the network path / admin share not being accessible; HV01 is not listed.
- **Diagnose:**
  ```powershell
  Test-NetConnection hv01.corp.example.com -Port 445     # TcpTestSucceeded : False
  Test-NetConnection hv01.corp.example.com -Port 135     # True - RPC is fine
  Get-NetFirewallRule -Name FPS-SMB-In-TCP | Select Enabled   # on HV01: False
  ```
- **Root cause:** the initial component deployment copies installers to `\\HV01\ADMIN$` over SMB (TCP 445) before 6160/6162 exist. Without SMB the installer service cannot be pushed.
- **Fix:** `Enable-NetFirewallRule -Name FPS-SMB-In-TCP` on HV01 (or allow TCP 445 from 10.0.100.40 only) and add the host again. Once components are installed, day-to-day operation uses 6160/6162/6163 and the data mover range.

### Fault B — Console cannot connect from an admin workstation

- **Break it:** on VBR01 block inbound TCP 9392: `New-NetFirewallRule -DisplayName 'Lab block 9392' -Direction Inbound -Protocol TCP -LocalPort 9392 -Action Block`. Install the console on an admin PC (or DC01) and connect to `vbr01.corp.example.com`.
- **Symptoms:** the console login times out ("failed to connect to backup server"); the local console on VBR01 still works.
- **Diagnose:** from the admin PC `Test-NetConnection vbr01.corp.example.com -Port 9392` → `False`; on VBR01 `Get-NetTCPConnection -LocalPort 9392 -State Listen` shows the service listening, so the service is fine and the path is blocked.
- **Root cause:** the console talks to the Veeam Backup Service on TCP 9392; the block rule wins over Veeam's allow rule.
- **Fix:** `Remove-NetFirewallRule -DisplayName 'Lab block 9392'`. In production, allow 9392 only from the admin jump host subnet. Also check that the console version equals the server version — a mismatch gives a different, explicit error.

### Fault C (optional) — Backup server joined to the domain

Join VBR01 to `corp.example.com` and re-run `Initialize-VbrServerHost.ps1`: it
prints a warning. Discuss with your team why a Domain Admin compromise would
then reach the backup console, and unjoin it.

## 12. Final Solution

- VBR01: workgroup, 10.0.100.40/24, DNS 10.0.100.10, D: ReFS 64 KB `VeeamBackups`, Veeam Backup & Replication with bundled PostgreSQL — [Initialize-VbrServerHost.ps1](scripts/Initialize-VbrServerHost.ps1).
- HV01: Hyper-V host, `CORP\svc-vbr-hv` in local Administrators only, SMB-In enabled — [Initialize-HyperVLabHost.ps1](scripts/Initialize-HyperVLabHost.ps1).
- Veeam inventory: credential `CORP\svc-vbr-hv`, managed host HV01, repository `LAB-REPO-01` — [Register-VbrLabInfrastructure.ps1](scripts/Register-VbrLabInfrastructure.ps1).
- Verification report — [Test-VbrDeployment.ps1](scripts/Test-VbrDeployment.ps1).

## 13. Lessons Learned

- VBR is an orchestrator plus data movers; most failures are name resolution, ports or credentials between them — check those before reading job logs.
- Initial deployment of components needs SMB/RPC; steady state needs 6160/6162/6163 and 2500–3300. Firewalls must allow both phases.
- A workgroup (or separate management forest) backup server removes the most common ransomware path: stolen production domain credentials.
- One service account per purpose (hosts, guests, repositories) with only the rights that purpose needs.
- Move backups off the backup server's system drive; better still, use a separate hardened repository (Module 02).
- v13 offers the Veeam Software Appliance, which bakes these security choices in — evaluate it for new production deployments.

> **ملاحظة:** لا تضمّ خادم Veeam إلى نطاق الإنتاج، فاختراق حساب Domain Admin سيمنح المهاجم الوصول إلى النسخ الاحتياطية.

## 14. Cleanup and Reset

1. Keep VBR01, HV01, `LAB-REPO-01` and the credential `CORP\svc-vbr-hv` — every later Veeam lab builds on them.
2. To start over: in the console remove the repository (keep files only if you need them) and the managed server HV01, then uninstall Veeam Backup & Replication and its PostgreSQL instance from *Apps & Features* on VBR01.
3. On HV01 remove `CORP\svc-vbr-hv` from the local Administrators group; on DC01 disable or delete the account.
4. Or revert VBR01 and HV01 to the checkpoints taken before the lab.
