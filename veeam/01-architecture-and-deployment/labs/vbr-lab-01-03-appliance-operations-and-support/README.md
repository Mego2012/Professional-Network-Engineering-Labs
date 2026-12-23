# Lab 01-03 — Operate the Veeam Appliances: Infrastructure Appliance Repository, Lockdown, Updates and Support Bundles

**Scope:** Exam — VMCE+ (VBR v13). Appliances do not exist in v12.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-01-03-appliance-operations-and-support` |
| Track / Module | Veeam — [01 Architecture and Deployment](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — day-2 operations of the appliances, security approvals and a support case |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VSA01 from lab 01-02; Veeam Infrastructure Appliance ISO v13 (free download); free 30-day trial licence recommended; Windows Server evaluation (180-day, free); TOTP app — details in section 3 |
| Exam mapping | VMCE+ 1.3 Configure and manage the Veeam Software Appliance; 1.2 Core components; 1.10 Security concepts; 1.16 Troubleshooting and working with support |
| Validation status | Static review — written from the Veeam v13 Help Center, not executed on a hypervisor |

## 1. Objective

- Deploy a **Veeam Infrastructure Appliance** (VIA) in the *Hardened Repository* role and explain which backup infrastructure roles an infrastructure appliance can and cannot hold.
- Add the appliance to the backup server with certificate-based trust, create an immutable repository with fast clone, and prove immutability.
- Enable **Backup Infrastructure Lockdown** and run the Host Administrator → Security Officer approval workflow.
- Review how **Veeam Updater** keeps appliances patched, and plan an update window.
- Collect a **support bundle** and exported logs and write a support case that a Veeam engineer can act on.
- Troubleshoot a re-pairing failure and a blocked infrastructure change.

## 2. Scenario

The appliance pilot from lab 01-02 is accepted. Before production, operations must show that they can run it: add an
immutable repository without giving anybody SSH or root, stop new (possibly compromised) servers from being added
silently, keep the appliances patched, and open a useful support case on the first day something breaks. The
security team acts as Security Officer and will approve or decline requests during the lab.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VSA01 | Backup server (from lab 01-02) | Veeam Software Appliance v13 | 8 / 16 GB / 2 × 256 GB | 1 |
| VIA01 | Hardened repository | Veeam Infrastructure Appliance ISO v13, Generation 2 VM, **UEFI Secure Boot enabled** | 4 / 8 GB / 128 GB system + 256 GB data (check the VIA system requirements for minimums) | 1 |
| HV01 | Hyper-V host with nested APP01 | Windows Server 2025 Datacenter evaluation | 4 / 12 GB / 200 GB | 1 |
| DC01 | AD DS, DNS, NTP | Windows Server 2025 Standard evaluation | 2 / 4 GB / 60 GB | 1 |
| ADM01 | Console, PowerShell, browser | Windows Server 2025 Standard evaluation, workgroup | 2 / 4 GB / 60 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch / VMware host-only | — | 1 |

Licences: the **free 30-day trial licence** is recommended for this lab. Veeam Updater stops working when the licence is
expired or invalid, and community reports say Community Edition behaves differently with appliance-based hardened
repositories — check the current edition comparison on veeam.com. Download the Veeam Infrastructure Appliance ISO only
from veeam.com.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS, NTP"]
        HV01["HV01 10.0.100.41<br/>Hyper-V, APP01"]
        VSA01["VSA01 10.0.100.47<br/>backup server"]
        VIA01["VIA01 10.0.100.48<br/>Infrastructure Appliance<br/>Hardened Repository role"]
        ADM01["ADM01 10.0.100.30<br/>console, browser"]
    end
    ADM01 -- "443 console / 10443 Host Mgmt" --> VSA01
    VSA01 -. "certificate-based control" .-> VIA01
    HV01 == "backup data 2500-3300" ==> VIA01
    VIA01 -- "eth0 - LAB-SW:port10" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS / NTP | Name |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | dc01.corp.example.com |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 | adm01 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 | hv01.corp.example.com |
| VSA01 | eth0 | 10.0.100.47/24 | 10.0.100.1 | 10.0.100.10 | vsa01.corp.example.com |
| VIA01 | eth0 | 10.0.100.48/24 | 10.0.100.1 | 10.0.100.10 | via01.corp.example.com |

DNS on DC01: `Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name via01 -IPv4Address 10.0.100.48 -CreatePtr`.

## 6. VLAN Table

Not applicable — single untagged server segment. In production place repositories in their own VLAN with only
VBR-to-repository and proxy-to-repository flows allowed.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Test-ApplianceOperations.ps1](scripts/Test-ApplianceOperations.ps1) | ADM01 | Read-only: VIA01 exposure (10443/22 closed), repository registration, last job result, support bundle presence |

## 8. Implementation Steps

**Task 1 — Prepare VIA01.** Create a Generation 2 VM with two disks and Secure Boot (Secure Boot is mandatory for
the infrastructure appliance):

```powershell
New-VM -Name VIA01 -Generation 2 -MemoryStartupBytes 8GB -SwitchName LAB-SW -NewVHDPath 'D:\VMs\VIA01\os.vhdx' -NewVHDSizeBytes 128GB
Set-VMProcessor -VMName VIA01 -Count 4
New-VHD -Path 'D:\VMs\VIA01\data.vhdx' -SizeBytes 256GB -Dynamic | Out-Null
Add-VMHardDiskDrive -VMName VIA01 -Path 'D:\VMs\VIA01\data.vhdx'
Add-VMDvdDrive -VMName VIA01 -Path 'D:\ISO\VeeamInfrastructureAppliance_13.iso'
Set-VMFirmware -VMName VIA01 -EnableSecureBoot On -SecureBootTemplate MicrosoftUEFICertificateAuthority -FirstBootDevice (Get-VMDvdDrive -VMName VIA01)
```

**Task 2 — Install and configure VIA01.** Boot the ISO, choose **Standard (Multi-Disk) Deployment** (separate system
and data volume groups), confirm, reboot. In the text-based initial configuration: licence agreements, host name
`via01`, static IP 10.0.100.48/24, gateway 10.0.100.1, DNS 10.0.100.10, NTP 10.0.100.10, **appliance role: Hardened
Repository**, Host Administrator `veeamadmin` with MFA, Security Officer `veeamso`. Write down why you chose
*Hardened Repository* and not *Infrastructure Server* (the role list, and that off-host proxy, tape server and NDMP
server roles cannot run on an infrastructure appliance, are in the module README).

**Task 3 — Add VIA01 to the backup server.** In the console connected to VSA01: *Backup Infrastructure → Managed
Servers → Add Server* and choose the Veeam Infrastructure Appliance / Veeam Hardened Repository type, name
`via01.corp.example.com`. No user name or password is asked: trust is certificate-based. Compare with lab 02-01,
where you had to create a Linux user, grant temporary sudo and use single-use credentials.

**Task 4 — Immutable repository.** *Backup Repositories → Add Repository → Direct attached storage → Linux (Hardened
Repository)*, server VIA01, name `VIA-HR-01`, path on the data volume (use *Browse*/*Populate*), **Use fast cloning
on XFS volumes**, **Make recent backups immutable for 7 days** (7 is the minimum), immutability mode *Classic*.
Create job `BJ-VSA-APP01` (APP01 on HV01 → `VIA-HR-01`, 7 restore points, weekly synthetic full) and run it.

**Task 5 — Shrink the attack surface of VIA01.** Help Center guidance is to disable the Host Management web UI on
appliance hardened repositories. On the VIA01 console (TUI) disable web UI access, then from ADM01 confirm that
TCP 10443 on VIA01 no longer answers. From now on VIA01 is managed only from its local console.

**Task 6 — Backup Infrastructure Lockdown.** On VSA01 Host Management (`https://vsa01.corp.example.com:10443`) as
`veeamadmin`: *Backup Infrastructure → Backup Infrastructure Lockdown → Submit Request*. Lockdown is enabled at once.
In the console try to add ADM01 as a new Windows managed server — the operation must be refused. Record the message.

Then simulate a planned change: click **Revoke**. Because a Security Officer exists, the request waits. Log on as
`veeamso`, open *Overview*, **Decline** the first request (reason: no change ticket), let the Host Administrator
submit it again with a ticket number, **Approve** it, add ADM01, and enable lockdown again. Find all four events in
Host Management *Events* and in the backup console.

**Task 7 — Updates.** In Host Management open the updates area (Veeam Updater). Note: how often the appliance checks
`repository.veeam.com` (every 12 hours), the update history, and whether automatic installation is scheduled.
Configure a maintenance window outside the backup window (for example Sunday 06:00–08:00). Write two sentences on
why an update can interrupt the console connection and running jobs.

**Task 8 — Support case package (1.16).** Simulate a support case for "BJ-VSA-APP01 slower than expected":

1. Host Management → *Logs and Services → Logs → Create support bundle*: include application logs and appliance logs
   (include the configuration database only if support asks — it contains your configuration). Download it to ADM01.
2. Console → *Export Logs* wizard: scope = job `BJ-VSA-APP01` (and HV01), last 24 hours, destination `C:\Support`.
3. Write the case text with: product and build (*Help → About*), licence type, exact error/warning text, time line in
   UTC, what changed recently, what you already tested, and the attached file names. Keep it under 20 lines.
4. Remove the support bundle from the appliance after download (*Remove*), because it can contain sensitive data.

**Task 9 — Verify** from ADM01: `.\Test-ApplianceOperations.ps1 | Format-Table -AutoSize`.

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | VIA01 is a managed server and `VIA-HR-01` exists | Script rows `Managed server`, `Repository` |
| 2 | `BJ-VSA-APP01` last session `Success` | Script row `Last session` |
| 3 | Restore points are immutable for at least 7 days | Console: backup properties show *Immutable until*; *Delete from disk* is refused |
| 4 | VIA01 Host Management web UI and SSH are closed | Script rows `TCP 10443 closed`, `TCP 22 closed` are `True` |
| 5 | Lockdown blocks adding a managed server; revoke needs Security Officer approval | Events in Host Management and the console (declined + approved request) |
| 6 | Support package complete | `C:\Support` contains the bundle and exported logs; case text reviewed by a peer |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Test-ApplianceOperations.ps1 | Format-Table -AutoSize

Check              Target                  Passed Detail
-----              ------                  ------ ------
TCP 10443 closed   via01.corp.example.com  True   Host Management web UI disabled
TCP 22 closed      via01.corp.example.com  True   SSH not reachable
TCP 6162           via01.corp.example.com  True   Veeam Data Mover reachable
Managed server     via01.corp.example.com  True   Linux
Repository         VIA-HR-01               True   /mnt/... (example)
Last session       BJ-VSA-APP01            True   Success 2026-12-20 22:00
Support files      C:\Support              True   2 file(s), 184.3 MB
```

## 11. Troubleshooting Scenarios

### Fault A — The appliance refuses to join another backup server

- **Break it:** remove VIA01 from VSA01 (*Managed Servers → Remove*), then try to add it to the Windows backup server VBR01 from lab 01-01.
- **Symptoms:** the add-server wizard asks for a **pairing code** and fails without it.
- **Diagnose:** Help Center: a VIA keeps its connection to the backup server it was first added to; adding it to a different installation requires deleting the old connection and generating a pairing code.
- **Fix:** on the VIA01 console (TUI) → integration settings → delete the previous connection → generate a pairing code; enter it in the wizard within its validity period. Then move VIA01 back to VSA01 the same way. Lesson: an attacker who controls a different backup server cannot simply adopt your repository.

### Fault B — "Adding servers is not allowed" during a planned change

- **Break it:** keep lockdown enabled and ask a colleague to add HV02 (or ADM01) "urgently".
- **Symptoms:** the console refuses the new Windows/Linux managed server; existing jobs keep running.
- **Diagnose:** Host Management *Backup Infrastructure* shows lockdown enabled; *Events* shows no approved revoke request.
- **Root cause:** working as designed — lockdown restricts adding new Windows and Linux managed servers.
- **Fix:** follow the change process: Host Administrator submits *Revoke* with the change number, Security Officer approves, change is made, lockdown is re-enabled. Note in the case log who approved.

### Fault C — Repository wizard does not accept the immutability period

- **Break it:** set *Make recent backups immutable* to 3 days.
- **Symptoms:** the wizard does not accept the value.
- **Fix:** the hardened repository accepts 7–9999 days. Use 7, and size the repository for at least immutability + retention + one full.

## 12. Final Solution

- VIA01: Veeam Infrastructure Appliance, Hardened Repository role, 10.0.100.48, NTP/DNS 10.0.100.10, Host Management web UI disabled, managed by VSA01 with certificate trust.
- VSA01: repository `VIA-HR-01` (fast clone, 7-day immutability, Classic), job `BJ-VSA-APP01`; Backup Infrastructure Lockdown enabled; update window Sunday 06:00–08:00.
- Support package in `C:\Support` on ADM01 and a written case; verification — [Test-ApplianceOperations.ps1](scripts/Test-ApplianceOperations.ps1).

## 13. Lessons Learned

- Infrastructure appliances replace the manual hardening of lab 02-01 (user, sudo, SSH) with a pre-hardened OS and certificate trust; you lose shell access on purpose.
- The Security Officer turns OS-level changes (SSH, root shell, lockdown off, certificate changes, configuration restore) into four-eyes operations. Plan who holds that role and how to reach them at night.
- Lockdown protects against a common attack step: adding a rogue managed server to exfiltrate or delete backups.
- Updates on appliances are Veeam's job, but scheduling them is yours: keep them out of the backup window.
- A good support case has the build, licence, exact error, UTC time line and logs for that time range — and no secrets.

## 14. Cleanup and Reset

1. Disable job `BJ-VSA-APP01`. Immutable restore points cannot be deleted before the period ends — either keep VIA01 for 7 days or delete the whole VM (the lab data is disposable).
2. If you keep the appliances for lab 01-04, take checkpoints `post-lab-01-03` of VSA01 and VIA01 with the VMs powered off.
3. Otherwise remove the repository and VIA01 from VSA01, then `Stop-VM VIA01 -TurnOff; Remove-VM VIA01 -Force; Remove-Item D:\VMs\VIA01 -Recurse`, and remove the DNS record `via01`.
4. Delete `C:\Support` on ADM01 and the support bundle from VSA01 (*Logs and Services → Remove*).
5. Leave lockdown enabled if VSA01 continues to lab 01-04 (the drill expects it).
