# Lab 01-01 — Server Core Deployment, Baseline and Remote Management

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-740.

| Item | Value |
|---|---|
| Lab ID | `win-lab-01-01-server-core-deployment` |
| Track / Module | Windows Server — [01-01 Installation and Deployment](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Hyper-V/VMware/VirtualBox or GNS3 Windows templates, Windows Admin Center (free); not CML-Free compatible |
| Exam mapping | AZ-802 — deploy and manage Windows Server; legacy 70-740 — install Windows Servers |
| Validation status | Static review — scripts parsed and analysed with PSScriptAnalyzer, not executed on a hypervisor |

## 1. Objective

- Install Windows Server 2025 as **Server Core** (SRV01) and **Desktop Experience** (MGMT01).
- Apply a repeatable post-install baseline with PowerShell (static IP, DNS, time zone, name, network profile).
- Enable remote management (WinRM, firewall groups) and manage the Core node from MGMT01 with PowerShell, Server Manager and Windows Admin Center.
- Install roles and features locally and remotely, including a feature that needs an offline `-Source`.
- Verify edition, installation type and activation state.

## 2. Scenario

A small company is standardising on Server Core for infrastructure roles. Before
the domain exists (built in [Lab 02-01](../../../../02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md)),
the team wants a scripted baseline that turns a fresh install into a manageable
server in minutes, and a Desktop Experience host (MGMT01) from which all
administration happens. Both servers are in a **workgroup** for now.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| SRV01 | Managed Server Core node | Windows Server 2025 Standard **Server Core** (Evaluation ISO is fine) | 2 / 2 GB / 40 GB | 1 |
| MGMT01 | Management host, RSAT, WAC | Windows Server 2025 Standard **Desktop Experience** | 2 / 4 GB / 60 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch with host NAT / VMware VMnet / VirtualBox NAT Network | — | 1 |

Windows Server 2022 media works identically; only the `sconfig` look differs slightly.
Mount the installation ISO on SRV01 as drive `D:` for Fault B.

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW — 10.0.100.0/24 (Hyper-V internal vSwitch, NAT gw 10.0.100.1)"]
    end
    SRV01["SRV01<br/>Server Core 2025<br/>Ethernet 10.0.100.20/24"] -- "Ethernet — port1" --- LAB
    MGMT01["MGMT01<br/>Desktop Experience + WAC<br/>Ethernet 10.0.100.40/24"] -- "Ethernet — port2" --- LAB
    MGMT01 -. "WinRM HTTP 5985<br/>WAC HTTPS 443" .-> SRV01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| Host NAT | vEthernet (LAB-SW) | 10.0.100.1/24 | — | — | Hyper-V `New-NetNat` gateway (or VMware/VirtualBox NAT) |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.1 | Server Core node |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.1 | Management host |

DNS points at the NAT gateway only because there is no domain yet. From Lab 02-01 on, every server points at the DCs.

## 6. VLAN Table

Not applicable — single untagged segment. Hyper-V mapping: both VMs on internal vSwitch `LAB-SW` (no VLAN ID set; `Get-VMNetworkAdapterVlan` shows *Untagged*). VMware: custom VMnet (e.g., VMnet10). VirtualBox: NAT Network `LAB-SW` 10.0.100.0/24.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Set-ServerBaseline.ps1](scripts/Set-ServerBaseline.ps1) | SRV01, MGMT01 | Static IP, DNS, time zone, network profile, rename |
| [scripts/Enable-LabRemoteManagement.ps1](scripts/Enable-LabRemoteManagement.ps1) | SRV01 (`-Role Target`), MGMT01 (`-Role Manager`) | WinRM, firewall groups, TrustedHosts |
| [scripts/Install-LabFeatureSet.ps1](scripts/Install-LabFeatureSet.ps1) | MGMT01 → SRV01 | Remote role/feature installation with optional `-Source` |
| [scripts/Test-ServerBaseline.ps1](scripts/Test-ServerBaseline.ps1) | MGMT01 → SRV01 | Read-only checks (Pass/Fail table) |

Machine-readable topology: [lab.yaml](lab.yaml). All scripts support `-WhatIf` for changes; run each once with `-WhatIf` first.

## 8. Implementation Steps

**Task 0 — Hypervisor network (Hyper-V host, elevated)**

```powershell
New-VMSwitch -Name LAB-SW -SwitchType Internal
New-NetIPAddress -InterfaceAlias 'vEthernet (LAB-SW)' -IPAddress 10.0.100.1 -PrefixLength 24
New-NetNat -Name LAB-NAT -InternalIPInterfaceAddressPrefix 10.0.100.0/24
```

**Task 1 — Install the operating systems**

1. Boot SRV01 from the ISO, choose *Windows Server 2025 Standard* (**not** "Desktop Experience"), custom install on the empty disk.
2. Set the local Administrator password at the prompt (lab-only password of your choice; never record it in files).
3. Repeat for MGMT01 choosing *Desktop Experience*.
4. On SRV01, `sconfig` starts automatically. Explore it, then choose option **15** to exit to PowerShell.

**Task 2 — Baseline both servers**

Copy the `scripts` folder to each server (e.g., via the VM's ISO or `Copy-VMFile`), then:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
.\Set-ServerBaseline.ps1 -NewName SRV01 -IPAddress 10.0.100.20 -DnsServer 10.0.100.1 -WhatIf
.\Set-ServerBaseline.ps1 -NewName SRV01 -IPAddress 10.0.100.20 -DnsServer 10.0.100.1 -Restart
# On MGMT01
.\Set-ServerBaseline.ps1 -NewName MGMT01 -IPAddress 10.0.100.40 -DnsServer 10.0.100.1 -Restart
```

The script disables DHCP on the adapter, removes old addresses, sets DNS, time
zone and moves the profile from Public to Private before renaming.

**Task 3 — Remote management**

```powershell
# SRV01
.\Enable-LabRemoteManagement.ps1 -Role Target -EnableRemoteDesktop
# MGMT01 (workgroup: Kerberos cannot vouch for SRV01, so add it to TrustedHosts)
.\Enable-LabRemoteManagement.ps1 -Role Manager -TrustedHost SRV01, 10.0.100.20
$cred = Get-Credential -UserName 'SRV01\Administrator' -Message 'SRV01 local admin'
Enter-PSSession -ComputerName SRV01 -Credential $cred
```

Add SRV01 to Server Manager on MGMT01 (*Manage → Add Servers → DNS*, then right-click → *Manage As…* with `SRV01\Administrator`).

**Task 4 — Install roles remotely**

```powershell
.\Install-LabFeatureSet.ps1 -ComputerName SRV01 -Credential $cred -WhatIf
.\Install-LabFeatureSet.ps1 -ComputerName SRV01 -Credential $cred -FeatureName FS-FileServer, DNS, Windows-Server-Backup
# .NET 3.5 needs the payload from the ISO mounted on SRV01 as D:
.\Install-LabFeatureSet.ps1 -ComputerName SRV01 -Credential $cred -FeatureName NET-Framework-Core -Source 'D:\sources\sxs'
```

**Task 5 — Windows Admin Center on MGMT01**

Download the current WAC installer from Microsoft on the host, copy it to MGMT01
and install it (gateway mode, self-signed certificate for the lab, port 443).
Browse to `https://MGMT01`, *Add → Servers → SRV01*, supply `SRV01\Administrator`
credentials and open *Overview*, *Roles & features* and *Events*.

**Task 6 — Licensing**

```powershell
Invoke-Command -ComputerName SRV01 -Credential $cred -ScriptBlock {
    cscript.exe //Nologo C:\Windows\System32\slmgr.vbs /dli
    DISM.exe /Online /Get-CurrentEdition
}
```

With evaluation media you will see `ServerStandardEval` and a 180-day expiry; with
a volume or retail key, *Licensed*.

## 9. Verification

| Command (from MGMT01) | What it proves |
|---|---|
| `Test-WSMan -ComputerName SRV01` | WinRM listener reachable on 5985 |
| `.\Test-ServerBaseline.ps1 -ComputerName SRV01 -Credential $cred` | IP static, DNS correct, profile not Public, WinRM running, license state |
| `Invoke-Command SRV01 -Credential $cred { Get-WindowsFeature | ? Installed }` | Requested roles installed |
| `Get-Item WSMan:\localhost\Client\TrustedHosts` | Manager trusts only the intended hosts |
| WAC *Overview* page for SRV01 | Gateway → target remoting works |
| `Invoke-Command SRV01 -Credential $cred { (Get-ComputerInfo).WindowsInstallationType }` | Returns `Server Core` |

## 10. Expected Output

Representative output (build numbers, dates and IDs will differ):

```text
PS C:\Lab> .\Test-ServerBaseline.ps1 -ComputerName SRV01 -Credential $cred

Check             Value             Pass
-----             -----             ----
Installation type Server Core       True
Static IPv4       10.0.100.20       True
DNS client        10.0.100.1        True
Network profile   Private           True
WinRM service     Running/Automatic True
License status    1                 True
Time zone         UTC               True

7 checks, 0 failed
```

```text
PS C:\Lab> .\Install-LabFeatureSet.ps1 -ComputerName SRV01 -Credential $cred -FeatureName FS-FileServer, DNS, Windows-Server-Backup

Success RestartNeeded ExitCode Features
------- ------------- -------- --------
   True            No  Success File Server, DNS Server, Windows Server Backup

Name                  DisplayName            InstallState
----                  -----------            ------------
FS-FileServer         File Server               Installed
DNS                   DNS Server                Installed
Windows-Server-Backup Windows Server Backup     Installed
```

```text
PS C:\> cscript //Nologo C:\Windows\System32\slmgr.vbs /dli
Name: Windows(R), ServerStandardEval edition
Description: Windows(R) Operating System, TIMEBASED_EVAL channel
Partial Product Key: XXXXX
License Status: Licensed
Timebased activation expiration: 259140 minute(s) (180 day(s))
```

## 11. Troubleshooting Scenarios

**Fault A — Network profile left on Public**

- *Break it:* on SRV01 `Set-NetConnectionProfile -InterfaceAlias Ethernet -NetworkCategory Public`; on the Hyper-V host add a second subnet route or test from a VM on another subnet (e.g., 10.0.101.0/24 behind the NAT host).
- *Symptoms:* `Enter-PSSession SRV01` from another subnet fails with *WinRM cannot complete the operation… firewall exception… Public*; from the same subnet it still works. `Test-ServerBaseline.ps1` shows `Network profile Public False`.
- *Diagnose:*
  ```powershell
  Get-NetConnectionProfile
  Get-NetFirewallRule -Name WINRM-HTTP-In-TCP-PUBLIC | Get-NetFirewallAddressFilter   # RemoteAddress : LocalSubnet
  Test-NetConnection SRV01 -Port 5985
  ```
- *Root cause:* the built-in WinRM inbound rule for the Public profile is scoped to the local subnet only.
- *Fix:* `Set-NetConnectionProfile -InterfaceAlias Ethernet -NetworkCategory Private` (or join the domain, which makes it *DomainAuthenticated*).

**Fault B — Feature install without a source**

- *Break it:* dismount the ISO from SRV01 and run `.\Install-LabFeatureSet.ps1 -ComputerName SRV01 -Credential $cred -FeatureName NET-Framework-Core` (the lab segment has no route to Windows Update, or block it with a host firewall rule).
- *Symptoms:* script warns "Payload removed…"; Install-WindowsFeature fails with `0x800f0906` / `0x800f081f` "The source files could not be found".
- *Diagnose:* `Get-WindowsFeature NET-Framework-Core -ComputerName SRV01` shows `InstallState : Removed`; `C:\Windows\Logs\DISM\dism.log` and `CBS.log` show the source search.
- *Root cause:* .NET 3.5 binaries are not in the component store by default.
- *Fix:* mount matching media and pass `-Source D:\sources\sxs`; in production set the GPO *Computer Configuration → Administrative Templates → System → Specify settings for optional component installation and component repair*.

**Fault C — TrustedHosts missing on MGMT01 (workgroup authentication)**

- *Break it:* on MGMT01 `Clear-Item WSMan:\localhost\Client\TrustedHosts -Force`.
- *Symptoms:* `Enter-PSSession SRV01 -Credential $cred` fails: *The WinRM client cannot process the request… the destination computer is not in the TrustedHosts list… or use HTTPS transport*.
- *Diagnose:* `Get-Item WSMan:\localhost\Client\TrustedHosts` returns empty; `Test-WSMan SRV01` (anonymous identify) still succeeds — proving the network path is fine and the problem is authentication.
- *Root cause:* without a domain, Kerberos cannot authenticate SRV01; WinRM refuses NTLM to hosts that are not explicitly trusted (or reached over HTTPS).
- *Fix:* re-run `Enable-LabRemoteManagement.ps1 -Role Manager -TrustedHost SRV01,10.0.100.20`. Long-term: join the domain or use an HTTPS listener.

## 12. Final Solution

SRV01 (Server Core, 10.0.100.20) and MGMT01 (Desktop Experience, 10.0.100.40)
have static addressing, Private network profile, UTC time, remoting enabled and
SRV01 trusted by MGMT01. SRV01 runs File Server, DNS Server, Windows Server
Backup and .NET 3.5 installed remotely from MGMT01, and is visible in Server
Manager and Windows Admin Center. Scripts:
[Set-ServerBaseline.ps1](scripts/Set-ServerBaseline.ps1) ·
[Enable-LabRemoteManagement.ps1](scripts/Enable-LabRemoteManagement.ps1) ·
[Install-LabFeatureSet.ps1](scripts/Install-LabFeatureSet.ps1) ·
[Test-ServerBaseline.ps1](scripts/Test-ServerBaseline.ps1).

## 13. Lessons Learned

- Decide Server Core vs Desktop Experience at install time — there is no conversion since 2016.
- Script the baseline: renaming, addressing and DNS done by hand are the most common source of drift.
- Remote management failures are usually **network profile**, **firewall** or **authentication** problems; `Test-WSMan` separates "reachable" from "authorised".
- TrustedHosts is a workgroup crutch; in production use Kerberos (domain) or HTTPS listeners.
- Keep matching installation media (or a repair source share) for Features on Demand and .NET 3.5.
- Check evaluation expiry early — converting a DC from evaluation is not supported.

> **ملاحظة:** الخطأ الأكثر شيوعاً في المختبرات هو ترك ملف الشبكة على Public، مما يجعل WinRM يقبل الاتصالات من الشبكة المحلية فقط.

## 14. Cleanup and Reset

Later labs in this module (and Lab 01-02) reuse SRV01 and MGMT01. Before cleaning up, take a checkpoint
named `01-01-baseline` on both VMs if you want to continue without rebuilding.

**Option A — revert checkpoints (fastest).** If you checkpointed the freshly installed VMs before Task 2:

```powershell
# Hyper-V host, elevated
Get-VMSnapshot -VMName SRV01, MGMT01 | Format-Table VMName, Name, CreationTime
Restore-VMSnapshot -VMName SRV01 -Name 'post-install' -Confirm:$false
Restore-VMSnapshot -VMName MGMT01 -Name 'post-install' -Confirm:$false
```

**Option B — remove what the lab created, keep the VMs.**

```powershell
# From MGMT01
Uninstall-WindowsFeature -ComputerName SRV01 -Credential $cred -Name DNS, Windows-Server-Backup, NET-Framework-Core -WhatIf
Uninstall-WindowsFeature -ComputerName SRV01 -Credential $cred -Name DNS, Windows-Server-Backup, NET-Framework-Core -Restart
Clear-Item WSMan:\localhost\Client\TrustedHosts -Force
# Windows Admin Center: Settings > Apps > Installed apps > Windows Admin Center > Uninstall
```

**Option C — tear down the whole lab (Hyper-V host).**

```powershell
Stop-VM -Name SRV01, MGMT01 -TurnOff -Force
Remove-VM -Name SRV01, MGMT01 -Force          # then delete the VHDX files from the VM folder
Remove-NetNat -Name LAB-NAT -Confirm:$false
Remove-VMSwitch -Name LAB-SW -Force
```

In GNS3, stop all nodes and delete the project (rebuild it later with
`python3 tools/gns3_lab.py build <lab-dir>` or `tools/gns3_launcher.py`); linked-clone disks are discarded with the project. Evaluation media keeps counting down while VMs
exist — rebuild rather than re-arm when the 180 days run out.
