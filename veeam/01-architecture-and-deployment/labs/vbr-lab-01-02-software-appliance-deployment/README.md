# Lab 01-02 — Deploy the Veeam Software Appliance and Complete Its Initial Configuration

**Scope:** Exam — VMCE+ (VBR v13). The Veeam Software Appliance does not exist in v12.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-01-02-software-appliance-deployment` |
| Track / Module | Veeam — [01 Architecture and Deployment](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first deployment of the Linux-based backup server from a clean VM |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | Veeam Software Appliance ISO v13 (free download, registration); Community Edition or free 30-day trial licence; Windows Server 2022/2025 evaluation (180-day, free); a TOTP authenticator app — details in section 3 |
| Exam mapping | VMCE+ 1.3 Configure and manage the Veeam Software Appliance; 1.2 Role of each core component |
| Validation status | Static review — written from the Veeam v13 Help Center, not executed on a hypervisor |

## 1. Objective

- Size and create a VM that meets the appliance prerequisites (UEFI, dedicated empty disks).
- Install the **Veeam Software Appliance** from ISO and complete the initial configuration: host name, static IP, DNS, time servers, the **Host Administrator** account with MFA and the **Security Officer** account.
- Explain the two management planes of the appliance: **Veeam Host Management** (operating system: network, time, updates, users) and the **backup server** (jobs, infrastructure).
- Connect to the backup server with the web UI and with the Windows console, register Hyper-V host HV01 and check the component layout.
- Measure the deployment against written acceptance criteria with a read-only PowerShell script.

## 2. Scenario

Corp's security team liked the design of lab 01-01 (workgroup backup server), but they want to stop patching and
hardening a Windows backup server by hand. VBR v13 ships the backup server as a pre-hardened Linux appliance whose
operating system is managed by Veeam. You deploy a second backup server, **VSA01**, as a pilot next to VBR01. The
change board accepts the pilot only if it meets the acceptance criteria in section 9.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VSA01 | Backup server on the Veeam Software Appliance | Veeam Software Appliance ISO v13, Generation 2 (UEFI) VM | 8 / 16 GB (v13 minimum; 6 vCPU are enough for up to 5 workloads) / two empty virtual disks of at least 240 GB each (Disk 1 system and configuration database, Disk 2 catalogs and backups) | 1 |
| HV01 | Hyper-V host with nested APP01/FS01 (from lab 01-01) | Windows Server 2025 Datacenter evaluation, Hyper-V role | 4 / 12 GB / 200 GB | 1 |
| DC01 | AD DS, DNS, time source for `corp.example.com` | Windows Server 2025 Standard evaluation | 2 / 4 GB / 60 GB | 1 |
| ADM01 | Admin workstation: VBR console and `Veeam.Backup.PowerShell` | Windows Server 2025 Standard evaluation (or Windows 11 Enterprise evaluation), workgroup | 2 / 4 GB / 60 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch or VMware host-only VMnet | — | 1 |

Software and licences:

- **Veeam Software Appliance ISO** for v13 — download it from veeam.com (free registration). Do not use ISOs from other sources.
- **Licence:** Community Edition (free) or the free 30-day trial licence. Check on veeam.com which licence types the appliance accepts in your build; the trial covers every feature used in this track.
- **Windows Server evaluation** (180 days) from the Microsoft Evaluation Center for HV01, DC01 and ADM01.
- An **authenticator app** (TOTP, RFC 6238) for MFA. The appliance clock and the phone clock must agree.

> The appliance **erases every disk attached to the VM** during installation. Attach only new, empty virtual disks.
> Its operating system, **Veeam JeOS**, is built on Rocky Linux from CIQ and is patched by Veeam Updater, not by you.
> Besides the ISO, Veeam also publishes a ready-made Hyper-V VM image and an OVA; this lab uses the ISO so you see every step.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS, NTP"]
        HV01["HV01 10.0.100.41<br/>Hyper-V + APP01/FS01"]
        VSA01["VSA01 10.0.100.47<br/>Software Appliance<br/>backup server + Host Management"]
        ADM01["ADM01 10.0.100.30<br/>console + PowerShell"]
    end
    ADM01 -- "HTTPS 443 web UI / console" --> VSA01
    ADM01 -- "HTTPS 10443 Host Management" --> VSA01
    VSA01 -- "NTP 123, DNS 53" --> DC01
    VSA01 -. "deploy + control 445/135/6160/6162/6163" .-> HV01
    HV01 == "data TCP 2500-3300" ==> VSA01
    VSA01 -- "eth0 - LAB-SW:port8" --- SEG
```

Link labels: VSA01 `eth0` — LAB-SW port8; ADM01 `Ethernet` — port9; HV01 — port2; DC01 — port3 (all 10.0.100.0/24).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Name |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | dc01.corp.example.com |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 | adm01 (workgroup) |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 | hv01.corp.example.com |
| VSA01 | eth0 (name shown by the appliance may differ) | 10.0.100.47/24 | 10.0.100.1 | 10.0.100.10 | vsa01.corp.example.com |

On DC01 create the A record before the installation:
`Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name vsa01 -IPv4Address 10.0.100.47 -CreatePtr`.

## 6. VLAN Table

Not applicable — single untagged server segment (LAB-SW). The appliance gets an access port without a VLAN ID.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Test-VsaDeployment.ps1](scripts/Test-VsaDeployment.ps1) | ADM01 | Read-only acceptance test: DNS, open/closed ports, backup server inventory, licence |

The appliance itself is configured only through its installer, Host Management and the backup server UI. It has no
general-purpose shell for you to script against — that is part of its security model.

## 8. Implementation Steps

**Task 1 — Create the VM.** On the physical host (Hyper-V example):

```powershell
New-VM -Name VSA01 -Generation 2 -MemoryStartupBytes 16GB -SwitchName LAB-SW -NewVHDPath 'D:\VMs\VSA01\os.vhdx' -NewVHDSizeBytes 256GB
Set-VMProcessor -VMName VSA01 -Count 8
Set-VMMemory -VMName VSA01 -DynamicMemoryEnabled $false
New-VHD -Path 'D:\VMs\VSA01\data.vhdx' -SizeBytes 256GB -Dynamic | Out-Null
Add-VMHardDiskDrive -VMName VSA01 -Path 'D:\VMs\VSA01\data.vhdx'
Add-VMDvdDrive -VMName VSA01 -Path 'D:\ISO\VeeamSoftwareAppliance_13.iso'
Set-VMFirmware -VMName VSA01 -FirstBootDevice (Get-VMDvdDrive -VMName VSA01) -SecureBootTemplate MicrosoftUEFICertificateAuthority
```

Use the ISO file name you downloaded. The Secure Boot template for Linux guests on Hyper-V is
`MicrosoftUEFICertificateAuthority`; if the installer does not boot, check the appliance requirements for Secure Boot
support in your build. Use fixed memory: the appliance sizes services at boot. On VMware Workstation choose
*Other Linux 64-bit*, UEFI firmware and two disks.

**Task 2 — Install.** Boot the VM from the ISO and choose to install the **Veeam Backup & Replication** appliance
(the same ISO family also produces the *Veeam Infrastructure Appliance* for proxies and hardened repositories — that
is lab 01-03). Accept the licence agreements and confirm that all disks will be erased. Wait for the installation to
finish and the VM to reboot into the initial configuration wizard.

**Task 3 — Initial configuration (local console).** The default method is the web-based initial configuration, which
needs a DHCP address; because this segment has no DHCP server, use the **text-based UI (TUI)** on the VM console. Set,
in this order:

| Setting | Value | Why it matters |
|---|---|---|
| Host name | `vsa01` (domain suffix `corp.example.com`) | Certificates and the console connection use the name |
| Network | Static 10.0.100.47/24, gateway 10.0.100.1, DNS 10.0.100.10 | DHCP addresses break the console connection after a lease change |
| Time | NTP server 10.0.100.10 (DC01) | TOTP MFA and Kerberos fail when the clock drifts |
| Host Administrator | Default `veeamadmin`; set a password at the prompt (never write it down in the lab notes); enrol MFA by scanning the QR code | This account manages the operating system through Veeam Host Management |
| Security Officer | Default `veeamso`; set an initial password | Approves sensitive Host Administrator actions. If you skip it, enabling it later requires reinstalling the appliance |

Record in your lab notebook: host name, IP, which accounts exist, and that the Security Officer was configured.

**Task 4 — Security Officer first log-on.** From ADM01 browse to `https://vsa01.corp.example.com:10443`
(Veeam Host Management web UI). Accept the self-signed certificate after comparing its thumbprint with the one shown
on the appliance console. Log on as `veeamso` and complete the first-log-on setup: new password (15 characters minimum, mixed classes), MFA,
save the **recovery token** in a sealed envelope or password safe, and set the **configuration backup passphrase**
and hint. The passphrase protects sensitive data in encrypted configuration backups — lab 01-04 needs it. Log off.

**Task 5 — Host Administrator tour.** Log on to the same URL as `veeamadmin` with MFA and open each area; write one
sentence per area in your notebook:

1. **Network** — interface, DNS, host name; **Time** — time servers and time zone.
2. **Updates** — how Veeam delivers OS and product updates to the appliance (the appliance is patched by Veeam, not by `apt`/`dnf`).
3. **Users and roles** — Host Administrator, Security Officer; notice that there is no root log-on for daily work.
4. **Remote access** — web UI, SSH and root shell access are *off* or restricted by default; leave them that way.
5. **Logs/events** — where appliance events are listed (used in lab 01-03).

**Task 6 — Connect to the backup server.** The backup server runs on the same appliance. Open
`https://vsa01.corp.example.com/` (backup server web UI, TCP 443) and complete the backup-server first-run wizard
(licence: Community Edition or trial). Then install the **Veeam Backup & Replication Console** on ADM01 from the
download page and connect it to `vsa01.corp.example.com`. Compare what the web UI and the Windows console show.

**Task 7 — Register HV01.** In the console: *Backup Infrastructure → Managed Servers → Add Server → Microsoft
Hyper-V → Hyper-V server* → `hv01.corp.example.com` with the stored credential `CORP\svc-vbr-hv` from lab 01-01
(add it in *Credentials and Passwords* if this is a fresh appliance). Watch the components that are pushed to HV01
(Installer, Data Mover, Hyper-V Integration). Then look at *Backup Repositories*: note which default repository the
appliance created and on which disk.

**Task 8 — Component map.** Fill in this table from the console (it is the 1.2 deliverable):

| Component | Where it runs in this lab | How you know |
|---|---|---|
| Backup server and configuration database | VSA01 | *Managed Servers* shows the appliance; Host Management shows services |
| Backup proxy for HV01 VMs | HV01 (on-host proxy) | *Backup Proxies* / Hyper-V host properties |
| Backup repository | VSA01 data disk (default repository) | *Backup Repositories* path |
| Mount server | VSA01 (repository's mount server) | Repository properties → *Mount Server* |
| Console | ADM01 and the web UI | Connected session list |

**Task 9 — Acceptance test** from ADM01:

```powershell
.\Test-VsaDeployment.ps1 -Appliance vsa01.corp.example.com -HyperVHost hv01.corp.example.com | Format-Table -AutoSize
```

## 9. Verification

Acceptance criteria (all must be true):

| # | Criterion | How to check |
|---|---|---|
| 1 | `vsa01.corp.example.com` resolves to 10.0.100.47 forward and reverse | `Resolve-DnsName vsa01.corp.example.com`, `Resolve-DnsName 10.0.100.47` |
| 2 | Host Management web UI (TCP 10443) and backup server web UI (TCP 443) answer | `Test-VsaDeployment.ps1` rows `TCP 10443`, `TCP 443` |
| 3 | SSH (TCP 22) is **not** reachable | row `TCP 22 closed` is `True` |
| 4 | Host Administrator and Security Officer both log on with MFA | Manual: two successful log-ons, screenshots in the notebook |
| 5 | Appliance clock within 5 seconds of DC01 | Compare the time on the Host Management *Time* page with `Get-Date` on DC01 |
| 6 | HV01 registered and its Veeam services running | Console *Managed Servers*; on HV01 `Get-Service Veeam*` |
| 7 | Component map (Task 8) complete and correct | Peer review against the console |

## 10. Expected Output

Representative output; service names, paths and versions differ by build.

```text
PS C:\Lab> .\Test-VsaDeployment.ps1 -Appliance vsa01.corp.example.com -HyperVHost hv01.corp.example.com | Format-Table -AutoSize

Check            Target                    Passed Detail
-----            ------                    ------ ------
DNS forward      vsa01.corp.example.com    True   10.0.100.47
DNS reverse      10.0.100.47               True   vsa01.corp.example.com
TCP 10443        vsa01.corp.example.com    True   Host Management web UI
TCP 443          vsa01.corp.example.com    True   Backup server web UI / console
TCP 22 closed    vsa01.corp.example.com    True   SSH not reachable (expected)
Managed server   hv01.corp.example.com     True   HvServer
Repository       Default Backup Repository True   /var/lib/veeam/backups (example)
Licence          Community                 True   Status Valid
```

If the PowerShell connection to the appliance is not available from your console build, the script reports the
network checks only and prints a warning; use the console for criteria 6 and 7.

## 11. Troubleshooting Scenarios

### Fault A — MFA codes are always rejected

- **Break it:** in Host Management (*Time*) replace the NTP server with an unreachable address (for example 10.0.100.250), and on the physical host move the VSA01 VM clock forward by disabling time integration: `Disable-VMIntegrationService -VMName VSA01 -Name 'Time Synchronization'`. Wait for the clock to drift or set a wrong time zone.
- **Symptoms:** log-on to `:10443` fails after the password step with an invalid-code message; the Security Officer is locked out after three attempts.
- **Diagnose:** the local console of the appliance shows the current time; compare with DC01. `w32tm /query /status` on DC01 confirms DC01 is healthy, so the drift is on the appliance.
- **Root cause:** TOTP codes are valid only for a short window around the current time. A clock that differs by more than that window makes every code wrong.
- **Fix:** set the NTP server back to 10.0.100.10 from the local console (TUI), re-enable time integration only if your hypervisor guidance says so, and wait for the clock to synchronise. A locked Host Administrator is unlocked, or its MFA reset, by the Security Officer; a locked-out Security Officer uses its recovery token — this is why both accounts and the token must exist. Large clock jumps can also trip the appliance's *time shift protection* (reset by the Host Administrator in the TUI: *Host configuration → Reset time shift protection*); read *How Immutability Works* before resetting it on a production system.

### Fault B — HV01 cannot be added: name resolution on the appliance

- **Break it:** in Host Management set the appliance DNS server to 10.0.100.1 (no DNS service there), then try Task 7 again.
- **Symptoms:** the add-server wizard fails quickly with a host-not-found/resolve message; from ADM01 everything looks fine.
- **Diagnose:** `Resolve-DnsName hv01.corp.example.com -Server 10.0.100.1` from ADM01 fails; the appliance network page shows the wrong DNS server.
- **Root cause:** the backup server on the appliance resolves managed servers itself. Fixing DNS on the admin PC does not help.
- **Fix:** set DNS back to 10.0.100.10, retry. Add the appliance to DNS (A and PTR) because managed servers also connect back to it by name.

### Fault C (discussion) — Security Officer skipped

Ask a colleague to reinstall a second test appliance and choose *Skip setting up Security Officer*. List the
operations that then no longer need approval, and why the help center warns that enabling it later needs a reinstall.

## 12. Final Solution

- VSA01: Veeam Software Appliance v13, `vsa01.corp.example.com` 10.0.100.47/24, DNS and NTP 10.0.100.10, Host Administrator `veeamadmin` and Security Officer `veeamso` with MFA, SSH and root shell disabled (defaults kept).
- Backup server on VSA01: licence installed, credential `CORP\svc-vbr-hv`, managed Hyper-V host HV01, default repository on the appliance data disk.
- ADM01: VBR console connected to VSA01; acceptance test — [Test-VsaDeployment.ps1](scripts/Test-VsaDeployment.ps1).

## 13. Lessons Learned

- The appliance separates **operating-system administration** (Host Management, ports 10443/TUI) from **backup administration** (web UI/console). Two different sets of accounts, two audit trails.
- Time and DNS are prerequisites, not details: MFA, certificates and managed-server connections all fail without them.
- The Security Officer is a four-eyes control for the operating system; decide at installation time, because it cannot simply be switched on later.
- Fewer moving parts (no Windows patching, no domain membership, no general shell) is the security argument for the appliance; it also means you troubleshoot through Veeam tools, not with arbitrary Linux commands.

## 14. Cleanup and Reset

1. If later labs (01-03, 01-04) use VSA01, **keep it** and take a checkpoint `post-lab-01-02` with the VM powered off.
2. Otherwise: in the console remove HV01 from VSA01 (*Managed Servers → Remove*) so HV01 is not managed by two backup servers; on HV01 leave the Veeam services that VBR01 still uses.
3. Delete the VM: `Stop-VM VSA01 -TurnOff; Remove-VM VSA01 -Force; Remove-Item D:\VMs\VSA01 -Recurse` and remove the DNS record: `Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name vsa01 -RRType A -Force`.
4. Remove the authenticator entries for `veeamadmin` and `veeamso` from your phone.
5. GNS3: delete the project or rebuild with `python3 tools/gns3_lab.py build <lab-dir> --replace`.
