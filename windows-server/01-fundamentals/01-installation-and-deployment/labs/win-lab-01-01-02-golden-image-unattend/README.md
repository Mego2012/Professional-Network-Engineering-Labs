# Lab 01-01-02 — Golden Image, Unattended Server Core Rollout and Fan-out Role Deployment

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-740 (deployment images).

| Item | Value |
|---|---|
| Lab ID | `win-lab-01-01-02-golden-image-unattend` |
| Track / Module | Windows Server — [01-01 Installation and Deployment](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (scripted), VMware Workstation or GNS3 QEMU templates (manual disk steps) |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Hyper-V host, optional Windows ADK (WSIM), Windows Admin Center (free); not CML-Free compatible |
| Exam mapping | AZ-802 — deploy and manage Windows Server, Windows Admin Center, PowerShell remoting; legacy 70-740 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Build a Server Core **reference VM** and generalize it with `sysprep /generalize /oobe /mode:vm` into a read-only golden VHDX.
- Write a per-node **answer file** (`unattend.xml`) for the *specialize* and *oobeSystem* passes (name, static IP, DNS, time zone, Administrator password) and a `SetupComplete.cmd` first-boot script.
- Deploy three servers (SRV02–SRV04) from **differencing disks** with the answer file injected offline, without touching their consoles.
- Roll out a **different role set per server in parallel** from MGMT01 with one CSV and `Invoke-Command` fan-out, with a dry run (`-WhatIf`) and a CSV report.
- Manage the new servers as a group in **Windows Admin Center** (bulk import).

## 2. Scenario

After [Lab 01-01](../win-lab-01-01-server-core-deployment/README.md) the team can baseline one server by hand.
The business now needs three more Server Core nodes (web, file and utility) this week and twenty more next
quarter. Installing from ISO each time takes 30 minutes per node and produces drift. The team will build
one patched reference image, generalize it, and stamp out servers whose identity comes only from a small
answer file. Roles are then pushed from MGMT01 according to a rollout CSV that can be reviewed in a change
ticket. The servers stay in the **workgroup** (the domain arrives in Module 02).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| Hyper-V host | Builds disks, runs VMs, NAT gateway 10.0.100.1 | Windows 11 Pro/Enterprise or Windows Server with Hyper-V | — | 1 |
| REF01 (temporary) | Reference VM, destroyed after capture | Windows Server 2025 Standard Server Core (evaluation) | 2 / 2 GB / 40 GB | 1 |
| MGMT01 | Management host, WAC, fan-out source | Windows Server 2025 Desktop Experience (from Lab 01-01) | 2 / 4 GB / 60 GB | 1 |
| SRV02, SRV03, SRV04 | Deployed Server Core nodes | Differencing disks of the golden VHDX | 2 / 2 GB / child disk | 3 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` with NAT (from Lab 01-01) | — | 1 |

Licensing and compatibility:

- Windows Server evaluation media is valid for **180 days** from installation of each VM; generalizing does not extend it. Every child inherits the reference VM's edition (`ServerStandardEval`).
- The scripted disk steps (`New-VHD -Differencing`, `Mount-VHD`) are Hyper-V-only. On VMware use linked clones and copy the answer file with a mounted VMDK or a floppy/ISO; in GNS3 use a QEMU template built from the golden disk (GNS3 linked clones behave like differencing disks).
- Windows System Image Manager (part of the free Windows ADK) is optional but recommended to validate the answer file.
- **Not CML-Free compatible:** CML does not ship Windows images; bringing your own QEMU images exceeds a fundamentals footprint anyway (five nodes, 10 GB RAM).

## 4. Topology

```mermaid
flowchart LR
    HOST["Hyper-V host<br/>vEthernet (LAB-SW) 10.0.100.1/24<br/>NAT + golden VHDX"]
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    HOST --- LAB
    MGMT01["MGMT01<br/>WAC + fan-out<br/>Ethernet 10.0.100.40/24"] -- "Ethernet — port1" --- LAB
    SRV02["SRV02 (web)<br/>Ethernet 10.0.100.21/24"] -- "Ethernet — port2" --- LAB
    SRV03["SRV03 (file)<br/>Ethernet 10.0.100.22/24"] -- "Ethernet — port3" --- LAB
    SRV04["SRV04 (utility)<br/>Ethernet 10.0.100.23/24"] -- "Ethernet — port4" --- LAB
    MGMT01 -. "WinRM 5985 (Invoke-Command fan-out)" .-> SRV02 & SRV03 & SRV04
```

Disk chain (on the host): `WS2025-Core-golden.vhdx` (read-only parent) ← `SRV02.vhdx`, `SRV03.vhdx`, `SRV04.vhdx` (differencing children).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Static MAC | Description |
|---|---|---|---|---|---|---|
| Host NAT | vEthernet (LAB-SW) | 10.0.100.1/24 | — | — | — | NAT gateway |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.1 | 00-15-5D-64-00-21 | Web node |
| SRV03 | Ethernet | 10.0.100.22/24 | 10.0.100.1 | 10.0.100.1 | 00-15-5D-64-00-22 | File node |
| SRV04 | Ethernet | 10.0.100.23/24 | 10.0.100.1 | 10.0.100.1 | 00-15-5D-64-00-23 | Utility node |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.1 | dynamic | Management host |

The static MAC is the `Identifier` in the answer file, so the address lands on the right adapter even if Windows names it differently.

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW` (no VLAN ID on any VM adapter).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabUnattendFile.ps1](scripts/New-LabUnattendFile.ps1) | Host or MGMT01 | Generates `unattend-<NAME>.xml` (specialize + oobeSystem); password via `Read-Host -AsSecureString` |
| [scripts/New-LabVMFromGoldenImage.ps1](scripts/New-LabVMFromGoldenImage.ps1) | Hyper-V host | Differencing disk, offline injection of answer file and SetupComplete, VM creation, `pre-firstboot` checkpoint |
| [scripts/SetupComplete.cmd](scripts/SetupComplete.cmd) | Each new node (by Setup, as SYSTEM) | Private profile, `Enable-PSRemoting`, firewall groups, log to `C:\Windows\Temp\SetupComplete.log` |
| [scripts/rollout.csv](scripts/rollout.csv) | MGMT01 | Server → feature list (change-ticket artefact) |
| [scripts/Invoke-LabRoleRollout.ps1](scripts/Invoke-LabRoleRollout.ps1) | MGMT01 | Parallel `Install-WindowsFeature` fan-out with dry run and CSV report |

Machine-readable topology: [lab.yaml](lab.yaml). Every `.ps1` supports `-WhatIf`.

## 8. Implementation Steps

**Task 1 — Build the reference VM (REF01)**

1. Create a generation 2 VM `REF01` on `LAB-SW`, install Windows Server 2025 Standard **Server Core** from the evaluation ISO.
2. Patch it (`sconfig` option 6 or `Install-WindowsUpdate` from a module you trust; with no Internet, skip) and add only what every server needs — nothing node-specific (no name, no static IP, no roles that store identity such as AD DS or a CA).
3. Optional, to save time later: pre-stage payloads that are not in the component store, e.g. `Install-WindowsFeature NET-Framework-Core -Source D:\sources\sxs`.

**Task 2 — Generalize and capture**

```powershell
# On REF01 (console). /mode:vm skips hardware re-detection: only valid if children run on the same hypervisor.
C:\Windows\System32\Sysprep\sysprep.exe /generalize /oobe /shutdown /mode:vm
```

`/generalize` removes the machine SID, computer name and hardware-specific state; Setup rebuilds them on each
child in the *specialize* pass. When REF01 is off, on the host:

```powershell
New-Item C:\Lab\Golden -ItemType Directory -Force
Copy-Item (Get-VMHardDiskDrive -VMName REF01).Path C:\Lab\Golden\WS2025-Core-golden.vhdx
Set-ItemProperty C:\Lab\Golden\WS2025-Core-golden.vhdx -Name IsReadOnly -Value $true   # protect the parent
Remove-VM REF01 -Force     # never boot the reference VM again unless you plan to re-capture
```

> Do not boot the golden disk itself: the first boot consumes the generalized state. To update the image, keep a
> pre-sysprep checkpoint of REF01 instead of deleting it, apply updates there, and sysprep again.

**Task 3 — Generate the answer files**

```powershell
cd C:\Lab\scripts
.\New-LabUnattendFile.ps1 -ComputerName SRV02 -IPAddress 10.0.100.21 -InterfaceIdentifier 00-15-5D-64-00-21 -WhatIf
$pw = Read-Host 'Lab Administrator password' -AsSecureString
'SRV02,21','SRV03,22','SRV04,23' | ForEach-Object {
    $n, $o = $_ -split ','
    .\New-LabUnattendFile.ps1 -ComputerName $n -IPAddress "10.0.100.$o" -InterfaceIdentifier "00-15-5D-64-00-$o" -AdministratorPassword $pw
}
```

Optional: open one file in Windows System Image Manager, select the Windows image catalog for the golden image
and run *Tools → Validate Answer File*. WSIM reports settings placed in the wrong pass or misspelled components.

**Task 4 — Stamp out the servers (Hyper-V host, elevated)**

```powershell
$g = 'C:\Lab\Golden\WS2025-Core-golden.vhdx'
.\New-LabVMFromGoldenImage.ps1 -VMName SRV02 -GoldenVhdPath $g -UnattendPath .\unattend-SRV02.xml -MacAddress 00155D640021 -WhatIf
.\New-LabVMFromGoldenImage.ps1 -VMName SRV02 -GoldenVhdPath $g -UnattendPath .\unattend-SRV02.xml -MacAddress 00155D640021
.\New-LabVMFromGoldenImage.ps1 -VMName SRV03 -GoldenVhdPath $g -UnattendPath .\unattend-SRV03.xml -MacAddress 00155D640022
.\New-LabVMFromGoldenImage.ps1 -VMName SRV04 -GoldenVhdPath $g -UnattendPath .\unattend-SRV04.xml -MacAddress 00155D640023
```

Each VM boots, runs *specialize* (name, IP, DNS), *oobeSystem* (password, no OOBE pages), then
`SetupComplete.cmd`, and reaches the logon screen with remoting enabled — typically in a few minutes.

**Task 5 — Trust and reach the fleet from MGMT01**

```powershell
Set-Item WSMan:\localhost\Client\TrustedHosts -Value 'SRV02,SRV03,SRV04,10.0.100.21,10.0.100.22,10.0.100.23' -Concatenate -Force
'SRV02','SRV03','SRV04' | ForEach-Object { Add-Content C:\Windows\System32\drivers\etc\hosts "10.0.100.$(19 + [int]$_.Substring(4)) $_" }
$cred = Get-Credential -UserName '.\Administrator' -Message 'Local Administrator of the deployed nodes'
Invoke-Command -ComputerName SRV02, SRV03, SRV04 -Credential $cred -ScriptBlock { $env:COMPUTERNAME }
```

There is no DNS server yet, so the lab uses `hosts` entries; Module 02 replaces them with AD-integrated DNS.
`.\Administrator` means "the local account on whichever computer authenticates me", so one credential works on all nodes.

**Task 6 — Fan-out role rollout**

```powershell
Get-Content .\rollout.csv                                    # review the change
.\Invoke-LabRoleRollout.ps1 -Credential $cred -WhatIf        # dry run on every target (Install-WindowsFeature -WhatIf)
.\Invoke-LabRoleRollout.ps1 -Credential $cred                # parallel install, report RoleRollout-*.csv
```

**Task 7 — Windows Admin Center at scale**

On MGMT01 create `servers.txt` with one name per line (SRV02, SRV03, SRV04). In WAC choose *Add → Servers →
Import a list*, select the file, supply `.\Administrator` credentials once and tag the servers `lab-01-01-02`.
Filter the connection list by tag and open *Roles & features* on each node to confirm the rollout.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-VHD C:\Lab\VMs\SRV02\SRV02.vhdx \| Select VhdType, ParentPath` (host) | Child is *Differencing* on the golden parent |
| `Invoke-Command SRV02,SRV03,SRV04 -Credential $cred { Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias Ethernet* \| Select IPAddress, PrefixOrigin }` | Each node got its address from the answer file (`PrefixOrigin Manual`) |
| `Invoke-Command SRV02,SRV03,SRV04 -Credential $cred { (Get-CimInstance Win32_UserAccount -Filter "LocalAccount=True AND SID LIKE '%-500'").SID }` | Machine SIDs (prefix before `-500`) differ on every node — proof the image was generalized |
| `Invoke-Command SRV02,SRV03,SRV04 -Credential $cred { Get-Content C:\Windows\Temp\SetupComplete.log }` | First-boot script ran and logged its exit code |
| `Invoke-Command SRV02,SRV03,SRV04 -Credential $cred { Get-WindowsFeature \| ? Installed \| Select -Expand Name }` | Each node has exactly the roles from `rollout.csv` |
| `Import-Csv .\RoleRollout-*.csv` | Report shows `Success True` for every target |

## 10. Expected Output

Representative output (SIDs, dates and builds will differ):

```text
PS C:\Lab> Invoke-Command SRV02,SRV03,SRV04 -Credential $cred { (Get-CimInstance Win32_UserAccount -Filter "LocalAccount=True AND SID LIKE '%-500'").SID }
S-1-5-21-1180921713-2217846409-3570113351-500
S-1-5-21-3965307760-1016243208-2783407720-500
S-1-5-21-425189627-3291106588-1747385903-500
```

```text
PS C:\Lab> .\Invoke-LabRoleRollout.ps1 -Credential $cred

ComputerName Success RestartNeeded Features                                              Message
------------ ------- ------------- --------                                              -------
SRV02           True No            Web-Server;Web-Mgmt-Service                           Success
SRV03           True No            FS-FileServer;FS-Resource-Manager;FS-Data-Deduplication Success
SRV04           True No            Windows-Server-Backup;SNMP-Service                    Success

3 target(s), 0 failed. Report: C:\Lab\RoleRollout-20261209-1415.csv
```

```text
PS C:\> Get-VHD C:\Lab\VMs\SRV03\SRV03.vhdx | Select-Object VhdType, ParentPath

VhdType      ParentPath
-------      ----------
Differencing C:\Lab\Golden\WS2025-Core-golden.vhdx
```

## 11. Troubleshooting Scenarios

**Fault A — Answer file applied to the wrong adapter (no IP after first boot)**

- *Break it:* generate SRV04's file with `-InterfaceIdentifier 00-15-5D-64-00-99` (a MAC the VM does not have) and deploy it.
- *Symptoms:* SRV04 boots and has the right name, but `Test-NetConnection 10.0.100.23` fails; on the console the adapter shows a 169.254.x.x APIPA address.
- *Diagnose:* on SRV04 (Hyper-V console) `Get-NetAdapter | Select Name, MacAddress`; `Select-String -Path C:\Windows\Panther\UnattendGC\setupact.log -Pattern TCPIP` (setup logs record which interface settings were applied or skipped); compare with `Get-VMNetworkAdapter -VMName SRV04` on the host.
- *Root cause:* Microsoft-Windows-TCPIP and DNS-Client settings are keyed by `Identifier`; an unknown MAC means no interface matches, so the settings are silently not applied.
- *Fix:* configure the address with `New-NetIPAddress` now, then correct the generator input. Better: revert to the `pre-firstboot` checkpoint, fix `\Windows\Panther\unattend.xml` offline (`Mount-VHD`) and boot again.

**Fault B — Golden image booted after capture (children fail or are identical)**

- *Break it:* attach `WS2025-Core-golden.vhdx` directly to a test VM and boot it once (clear the read-only flag first — the reason it exists).
- *Symptoms:* the existing children stop with *The chain of virtual hard disks is broken* / parent modified errors; new children built afterwards skip the specialize settings or show the identity from that test boot.
- *Diagnose:* `Test-VHD C:\Lab\VMs\SRV02\SRV02.vhdx` fails; `Get-VHD` on the parent shows a newer `LastWriteTime`.
- *Root cause:* a differencing disk records block-level changes against an exact parent. Writing to the parent corrupts every child, and booting consumes the generalized state.
- *Fix:* restore the golden VHDX from backup (or re-capture from REF01's pre-sysprep checkpoint), set it read-only, and redeploy the children. In production store golden images on a read-only share and version them by date.

**Fault C — Fan-out partly fails**

- *Break it:* on SRV03 run `Stop-Service WinRM; Set-Service WinRM -StartupType Disabled`.
- *Symptoms:* the rollout report shows SRV02/SRV04 `Success True` and SRV03 `Session failed: … WinRM cannot complete the operation`; the run does not stop.
- *Diagnose:* `Test-NetConnection SRV03 -Port 5985` (TCP fails), `Test-WSMan SRV03`.
- *Root cause:* the target's WinRM listener is not running; the script deliberately treats each target independently.
- *Fix:* from the host use PowerShell Direct (VMBus, no network needed): `Invoke-Command -VMName SRV03 -Credential $cred { Set-Service WinRM -StartupType Automatic; Start-Service WinRM }`, then re-run the rollout — already-installed features are skipped.

## 12. Final Solution

A generalized, read-only golden VHDX of Windows Server 2025 Server Core is the parent of three differencing
disks. SRV02 (10.0.100.21), SRV03 (10.0.100.22) and SRV04 (10.0.100.23) received their identity only from
`unattend.xml` and `SetupComplete.cmd`, each has a unique machine SID, and each runs exactly the roles listed in
[rollout.csv](scripts/rollout.csv), installed in parallel from MGMT01 and recorded in a CSV report. All three are
managed as a tagged group in Windows Admin Center. Scripts:
[New-LabUnattendFile.ps1](scripts/New-LabUnattendFile.ps1) ·
[New-LabVMFromGoldenImage.ps1](scripts/New-LabVMFromGoldenImage.ps1) ·
[SetupComplete.cmd](scripts/SetupComplete.cmd) ·
[Invoke-LabRoleRollout.ps1](scripts/Invoke-LabRoleRollout.ps1).

## 13. Lessons Learned

- Always `sysprep /generalize` before cloning: unique SIDs and names are produced in the *specialize* pass, not by renaming afterwards.
- Keep identity out of the image and inside the answer file; keep roles out of the image and inside a reviewed rollout definition.
- An answer file setting that does not match (wrong pass, wrong identifier) is usually ignored silently — read `C:\Windows\Panther\setupact.log` / `setuperr.log` and `Panther\UnattendGC`.
- Answer-file passwords are only Base64-encoded. Treat the files as secrets and delete them (and cached copies under `\Windows\Panther`) after deployment.
- Fan-out tools must report per target and continue on failure; always do a `-WhatIf` run first.
- PowerShell Direct (`-VMName`) is the recovery path when the network or WinRM is broken.

> **ملاحظة:** لا تشغّل القرص الذهبي أبداً بعد تنفيذ sysprep، لأن الأقراص التفاضلية تعتمد على بقائه دون تغيير.

### References

- Sysprep overview: <https://learn.microsoft.com/windows-hardware/manufacture/desktop/sysprep--generalize--a-windows-installation>
- Answer files (unattend.xml): <https://learn.microsoft.com/windows-hardware/manufacture/desktop/update-windows-settings-and-scripts-create-your-own-answer-file-sxs>
- Add a custom script (SetupComplete.cmd): <https://learn.microsoft.com/windows-hardware/manufacture/desktop/add-a-custom-script-to-windows-setup>
- New-VHD: <https://learn.microsoft.com/powershell/module/hyper-v/new-vhd>

## 14. Cleanup and Reset

1. Delete the answer files that contain encoded passwords: `Remove-Item C:\Lab\scripts\unattend-*.xml`.
2. On each node, remove cached copies: `Invoke-Command SRV02,SRV03,SRV04 -Credential $cred { Remove-Item C:\Windows\Panther\unattend.xml -ErrorAction SilentlyContinue }`.
3. To repeat the lab from first boot, revert each VM to the checkpoint the script created:
   ```powershell
   'SRV02','SRV03','SRV04' | ForEach-Object { Restore-VMSnapshot -VMName $_ -Name 'pre-firstboot' -Confirm:$false }
   ```
4. To remove the servers completely (host, elevated):
   ```powershell
   'SRV02','SRV03','SRV04' | ForEach-Object {
       Stop-VM $_ -TurnOff -Force; Remove-VM $_ -Force; Remove-Item "C:\Lab\VMs\$_" -Recurse -Force }
   ```
   Keep `C:\Lab\Golden\WS2025-Core-golden.vhdx` for [Lab 01-01-03](../win-lab-01-01-03-deployment-fault-recovery/README.md).
5. On MGMT01 remove the trust and name entries:
   `Set-Item WSMan:\localhost\Client\TrustedHosts -Value '' -Force` (or re-add only SRV01), delete the three lines from `C:\Windows\System32\drivers\etc\hosts`, and remove the servers from Windows Admin Center (select → *Remove*).
6. In GNS3, delete the project; linked clones are discarded with it.
