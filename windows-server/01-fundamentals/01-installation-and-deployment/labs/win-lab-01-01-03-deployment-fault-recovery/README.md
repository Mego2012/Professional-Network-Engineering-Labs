# Lab 01-01-03 — Deployment Fault Recovery: Cloned Identity, Missing Payload, WinRM HTTPS Trust and Failed Specialize

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-740.

| Item | Value |
|---|---|
| Lab ID | `win-lab-01-01-03-deployment-fault-recovery` |
| Track / Module | Windows Server — [01-01 Installation and Deployment](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (PowerShell Direct and checkpoints required for the scripted faults), VMware Workstation or GNS3 with manual equivalents |
| Requirements | Windows Server 2025/2022 evaluation (180 days) + matching ISO, Hyper-V host, fleet from Lab 01-01-02; not CML-Free compatible |
| Exam mapping | AZ-802 — remote management, PowerShell Direct, VM checkpoints, troubleshoot connectivity; legacy 70-740 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Triage a fleet with a read-only health script before changing anything, and separate **network**, **transport**, **authentication** and **identity** problems.
- Detect and remove an **un-generalized clone** (duplicate computer name, machine SID and IP address).
- Repair a role install that fails because the **feature payload was removed**, choosing the right `install.wim` index.
- Replace a WinRM **HTTPS listener** bound to a certificate with the wrong name, and make the client trust it.
- Recover a server whose WinRM is disabled with **PowerShell Direct**, without network access.
- Recover a VM stuck in a **failed specialize pass** from a checkpoint and an offline answer-file fix.

## 2. Scenario

Two weeks after the rollout of [Lab 01-01-02](../win-lab-01-01-02-golden-image-unattend/README.md), the
service desk opens five tickets on the same morning: a new server "SRV05" was created by copying a VHDX, the
web team cannot add FTP to SRV02, the security team's switch to **WinRM over HTTPS** broke management of SRV03,
SRV04 "disappeared" from Windows Admin Center after a hardening script, and a freshly deployed SRV06 shows
*Windows could not complete the installation*. You are the escalation engineer. Work the tickets in the order
that removes ambiguity first (identity conflicts before anything that depends on name resolution).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| Hyper-V host | VM host, PowerShell Direct, checkpoints, NAT 10.0.100.1 | Windows 11 Pro/Enterprise or Windows Server with Hyper-V | — | 1 |
| MGMT01 | Management host, triage | Windows Server 2025 Desktop Experience (Lab 01-01) | 2 / 4 GB | 1 |
| SRV02, SRV03, SRV04 | Deployed nodes | Children of the golden VHDX (Lab 01-01-02) | 2 / 2 GB | 3 |
| SRV05 | Faulty clone (Fault A) | Full copy of SRV03 — **not generalized** | 2 / 2 GB | 1 |
| SRV06 | Faulty deployment (Fault E) | Child of the golden VHDX with a broken answer file | 2 / 2 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` with NAT | — | 1 |

Notes: the Windows Server 2025 evaluation ISO (same build as the golden image) must be available to attach to
SRV02. Six Windows VMs need about 14 GB of RAM; run SRV05 and SRV06 only during their faults if the host is small.
PowerShell Direct, `Mount-VHD` and checkpoints are Hyper-V features — on VMware use the VM console, snapshots and
a mounted VMDK. **Not CML-Free compatible** (no Windows images in CML; node count also exceeds CML-Free).

## 4. Topology

```mermaid
flowchart LR
    HOST["Hyper-V host 10.0.100.1<br/>PowerShell Direct (VMBus)"]
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    HOST --- LAB
    MGMT01["MGMT01<br/>Ethernet 10.0.100.40"] -- "Ethernet — port1" --- LAB
    SRV02["SRV02<br/>Ethernet 10.0.100.21<br/>Fault B"] -- "Ethernet — port2" --- LAB
    SRV03["SRV03<br/>Ethernet 10.0.100.22<br/>Fault C"] -- "Ethernet — port3" --- LAB
    SRV04["SRV04<br/>Ethernet 10.0.100.23<br/>Fault D"] -- "Ethernet — port4" --- LAB
    SRV05["SRV05 (clone)<br/>claims SRV03 / 10.0.100.22<br/>Fault A"] -- "Ethernet — port5" --- LAB
    SRV06["SRV06<br/>intended 10.0.100.24<br/>Fault E"] -- "Ethernet — port6" --- LAB
    HOST -. "Invoke-Command -VMName" .-> SRV04
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway / DNS | Static MAC | Description |
|---|---|---|---|---|---|
| Host NAT | vEthernet (LAB-SW) | 10.0.100.1/24 | — | — | NAT gateway |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 00-15-5D-64-00-21 | Web node |
| SRV03 | Ethernet | 10.0.100.22/24 | 10.0.100.1 | 00-15-5D-64-00-22 | File node |
| SRV04 | Ethernet | 10.0.100.23/24 | 10.0.100.1 | 00-15-5D-64-00-23 | Utility node |
| SRV05 | Ethernet | 10.0.100.22/24 (conflict) → removed | 10.0.100.1 | 00-15-5D-64-00-25 | Faulty clone, rebuilt as 10.0.100.25 |
| SRV06 | Ethernet | 10.0.100.24/24 | 10.0.100.1 | 00-15-5D-64-00-24 | New node |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | dynamic | Management host |

Add `10.0.100.24 SRV06` and `10.0.100.25 SRV05` to MGMT01's `hosts` file (no DNS server yet).

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabDeploymentFault.ps1](scripts/Invoke-LabDeploymentFault.ps1) | Hyper-V host (instructor) | Injects faults A–E, checkpoint `before-fault-<X>` first; `-WhatIf` supported |
| [scripts/Test-LabFleetHealth.ps1](scripts/Test-LabFleetHealth.ps1) | MGMT01 | Read-only triage: ping, 5985/5986, HTTPS certificate subject, reported name, machine SID, removed payloads, pending reboot |
| [../win-lab-01-01-02-golden-image-unattend/scripts](../win-lab-01-01-02-golden-image-unattend/scripts/New-LabVMFromGoldenImage.ps1) | Hyper-V host | Reused to rebuild SRV05 and SRV06 correctly |

## 8. Implementation Steps

**Task 0 — Prepare (instructor, Hyper-V host)**

```powershell
$cred = Get-Credential -UserName '.\Administrator' -Message 'Lab local Administrator'
'A','B','C','D','E' | ForEach-Object { .\Invoke-LabDeploymentFault.ps1 -Fault $_ -Credential $cred -WhatIf }
'A','B','C','D','E' | ForEach-Object { .\Invoke-LabDeploymentFault.ps1 -Fault $_ -Credential $cred }
```

On MGMT01 the security team's new policy is applied: remove the workgroup crutch so only HTTPS is used for SRV03.

```powershell
Set-Item WSMan:\localhost\Client\TrustedHosts -Value 'SRV02,SRV04,SRV05,SRV06,10.0.100.21,10.0.100.23,10.0.100.24,10.0.100.25' -Force
```

**Task 1 — Triage before touching anything (MGMT01)**

```powershell
.\Test-LabFleetHealth.ps1 -ComputerName SRV02, SRV03, SRV04, 10.0.100.22 -Credential $cred | Format-Table -AutoSize
arp -a | Select-String '10.0.100.22'          # run twice a few seconds apart: does the MAC change?
```

Write one line per ticket in the form *layer → evidence → hypothesis* before starting any fix.

**Task 2 — Fault A: un-generalized clone (identity first)**

Evidence: on the console of SRV05 `hostname` returns `SRV03`; `Get-NetIPAddress -AddressFamily IPv4` shows
10.0.100.22 with `AddressState Duplicate` on one of the two VMs (Windows runs duplicate address detection and
refuses an address already in use); the triage warns about a duplicate machine SID if both answered.

```powershell
# Hyper-V host: isolate the clone immediately, then rebuild it properly
Disconnect-VMNetworkAdapter -VMName SRV05
Stop-VM SRV05 -TurnOff -Force; Remove-VM SRV05 -Force; Remove-Item C:\Lab\VMs\SRV05 -Recurse -Force
cd ..\win-lab-01-01-02-golden-image-unattend\scripts
.\New-LabUnattendFile.ps1 -ComputerName SRV05 -IPAddress 10.0.100.25 -InterfaceIdentifier 00-15-5D-64-00-25
.\New-LabVMFromGoldenImage.ps1 -VMName SRV05 -GoldenVhdPath C:\Lab\Golden\WS2025-Core-golden.vhdx -UnattendPath .\unattend-SRV05.xml -MacAddress 00155D640025
```

Running `sysprep /generalize` *inside* the copied VM would also produce a new SID, but rebuilding from the golden
image is cleaner and is the only option once the clone has joined a domain or installed identity-bearing roles.

**Task 3 — Fault B: payload removed on SRV02**

```powershell
Invoke-Command SRV02 -Credential $cred { Get-WindowsFeature Web-Ftp-Server }      # InstallState : Removed
Invoke-Command SRV02 -Credential $cred { Install-WindowsFeature Web-Ftp-Server }   # fails 0x800f081f / 0x800f0906
```

Attach the ISO on the host (`Set-VMDvdDrive` needs a DVD drive on gen 2: `Add-VMDvdDrive -VMName SRV02 -Path C:\ISO\WS2025.iso`),
then find the matching image index — the source must be the **same edition and build** as the running OS:

```powershell
Invoke-Command SRV02 -Credential $cred {
    Get-WindowsImage -ImagePath D:\sources\install.wim | Select-Object ImageIndex, ImageName
    (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').EditionID     # e.g. ServerStandardEval
    Install-WindowsFeature Web-Ftp-Server -Source 'wim:D:\sources\install.wim:1' -WhatIf
    Install-WindowsFeature Web-Ftp-Server -Source 'wim:D:\sources\install.wim:1'
}
```

Index 1 is normally *Standard (Server Core)* on evaluation media — confirm with the `Get-WindowsImage` output
rather than assuming. If the component store itself is damaged, `DISM /Online /Cleanup-Image /RestoreHealth
/Source:wim:D:\sources\install.wim:1 /LimitAccess` repairs it from the same source.

**Task 4 — Fault C: WinRM HTTPS certificate on SRV03**

```powershell
Enter-PSSession SRV03 -Credential $cred -UseSSL
# Error: The SSL certificate contains a common name (CN) that does not match the hostname,
#        and/or is signed by an unknown certificate authority.
$so = New-PSSessionOption -SkipCACheck -SkipCNCheck
Invoke-Command SRV03 -Credential $cred -UseSSL -SessionOption $so { Get-ChildItem WSMan:\localhost\Listener }
```

Succeeding with `-SkipCNCheck` proves transport and authentication work and isolates the certificate. Fix it on
SRV03 (via the bypass session or PowerShell Direct) and trust the new certificate on MGMT01:

```powershell
Invoke-Command SRV03 -Credential $cred -UseSSL -SessionOption $so {
    $c = New-SelfSignedCertificate -DnsName 'SRV03', '10.0.100.22' -CertStoreLocation Cert:\LocalMachine\My
    Get-ChildItem WSMan:\localhost\Listener | Where-Object { $_.Keys -contains 'Transport=HTTPS' } | Remove-Item -Recurse -Force
    New-Item WSMan:\localhost\Listener -Transport HTTPS -Address * -CertificateThumbPrint $c.Thumbprint -Force | Out-Null
    Export-Certificate -Cert $c -FilePath C:\Windows\Temp\SRV03-winrm.cer | Out-Null
    Get-ChildItem Cert:\LocalMachine\My | Where-Object Subject -EQ 'CN=SRV03-OLD' | Remove-Item
}
Copy-Item -FromSession (New-PSSession SRV03 -Credential $cred -UseSSL -SessionOption $so) C:\Windows\Temp\SRV03-winrm.cer -Destination C:\Lab\
Import-Certificate -FilePath C:\Lab\SRV03-winrm.cer -CertStoreLocation Cert:\LocalMachine\Root
Enter-PSSession SRV03 -Credential $cred -UseSSL      # now succeeds without skip options
```

In production the certificate comes from an enterprise CA (Module 05-03) with auto-enrolment, so no manual trust is needed.

**Task 5 — Fault D: WinRM disabled on SRV04 (PowerShell Direct)**

The network path is fine (ping works) but 5985 is closed and WAC shows *Can't connect*. From the **Hyper-V host**:

```powershell
Invoke-Command -VMName SRV04 -Credential $cred {
    Get-Service WinRM | Select-Object Status, StartType
    Set-Service WinRM -StartupType Automatic; Start-Service WinRM
    Enable-NetFirewallRule -DisplayGroup 'Windows Remote Management'
}
```

PowerShell Direct uses the VMBus, not the network, and needs only guest credentials and a running VM on the same host.

**Task 6 — Fault E: failed specialize pass on SRV06**

The console shows *Windows could not parse or process unattend answer file [C:\Windows\Panther\unattend.xml]
for pass [specialize]…* and the VM restarts into the same message. Setup cannot be resumed — recover instead:

```powershell
# Hyper-V host
Stop-VM SRV06 -TurnOff -Force
$os = (Mount-VHD C:\Lab\VMs\SRV06\SRV06.vhdx -Passthru | Get-Disk | Get-Partition | Where-Object { $_.DriveLetter -and (Test-Path "$($_.DriveLetter):\Windows") }).DriveLetter
Select-String -Path "${os}:\Windows\Panther\setuperr.log" -Pattern 'ComputerName|Shell-Setup' | Select-Object -Last 5
Dismount-VHD C:\Lab\VMs\SRV06\SRV06.vhdx
Restore-VMSnapshot -VMName SRV06 -Name 'pre-firstboot' -Confirm:$false     # back to before first boot
$os = (Mount-VHD C:\Lab\VMs\SRV06\SRV06.vhdx -Passthru | Get-Disk | Get-Partition | Where-Object { $_.DriveLetter -and (Test-Path "$($_.DriveLetter):\Windows") }).DriveLetter
(Get-Content "${os}:\Windows\Panther\unattend.xml" -Raw).Replace('SRV06_UTILITY_NODE', 'SRV06') | Set-Content "${os}:\Windows\Panther\unattend.xml" -Encoding UTF8
Dismount-VHD C:\Lab\VMs\SRV06\SRV06.vhdx
Start-VM SRV06
```

`ComputerName` accepts at most 15 characters and no `_`; the generator from Lab 01-01-02 validates this, which is
why the fault had to be injected by editing the XML after generation.

## 9. Verification

| Command | What it proves |
|---|---|
| `.\Test-LabFleetHealth.ps1 -ComputerName SRV02,SRV03,SRV04,SRV05,SRV06 -Credential $cred` | All targets reachable, each reports its own name, no duplicate SID warning, no `RemovedPayload` for Web-Ftp-Server |
| `arp -a \| Select-String 10.0.100.22` (twice) | One stable MAC (00-15-5d-64-00-22) for SRV03 |
| `Invoke-Command SRV02 -Credential $cred { Get-WindowsFeature Web-Ftp-Server }` | `Installed` |
| `Test-WSMan SRV03 -UseSSL` and `Enter-PSSession SRV03 -Credential $cred -UseSSL` | HTTPS listener with a trusted, matching certificate |
| `Test-NetConnection SRV04 -Port 5985` | WinRM reachable again |
| `Invoke-Command SRV06 -Credential $cred { hostname; Get-Content C:\Windows\Temp\SetupComplete.log }` | Specialize and SetupComplete finished |

## 10. Expected Output

Representative output during triage (before fixes; SIDs shortened):

```text
Target      Ping Http5985 Https5986 HttpsCertName  ReportedName MachineSid         RemovedPayload Error
------      ---- -------- --------- -------------  ------------ ----------         -------------- -----
SRV02       True     True     False                SRV02        S-1-5-21-118…-3351 Web-Ftp-Server
SRV03       True    False      True CN=SRV03-OLD                                                  
SRV04       True    False     False                                                               
10.0.100.22 True     True      True CN=SRV03-OLD   SRV03        S-1-5-21-396…-7720                

WARNING: 10.0.100.22 answered as SRV03 - name/IP conflict or stale name resolution
```

SRV03 shows `Http5985 False` only because TrustedHosts was narrowed — the TCP test itself succeeds when the
clone answers on 10.0.100.22; this is exactly the ambiguity Fault A creates. After all fixes:

```text
Target Ping Http5985 Https5986 HttpsCertName ReportedName RemovedPayload Error
------ ---- -------- --------- ------------- ------------ -------------- -----
SRV02  True     True     False               SRV02
SRV03  True     True      True CN=SRV03      SRV03
SRV04  True     True     False               SRV04
SRV05  True     True     False               SRV05
SRV06  True     True     False               SRV06
```

## 11. Troubleshooting Scenarios

The five faults above are the main exercise. Two further faults appear frequently when students fix them:

**Fault F — Wrong `install.wim` index**

- *Break it:* use `-Source 'wim:D:\sources\install.wim:4'` (Datacenter Desktop Experience) on Standard Server Core SRV02.
- *Symptoms:* the install still fails with `0x800f081f` although a source was given.
- *Diagnose:* `Get-WindowsImage -ImagePath D:\sources\install.wim -Index 4` shows a different edition/installation type; `C:\Windows\Logs\CBS\CBS.log` records the source was searched but no matching payload was found.
- *Root cause:* servicing accepts payload only from an image of the same edition, build and installation type.
- *Fix:* use the index whose `ImageName` matches the running edition; for patched servers also use media at the same cumulative update level or a repair share built from it.

**Fault G — PowerShell Direct refuses the credential**

- *Break it:* run `Invoke-Command -VMName SRV04 -Credential (Get-Credential SRV04\Admin)` with a non-existent account, or from a non-elevated host session.
- *Symptoms:* *The credential is invalid* or *You do not have permission to perform the operation*; the VM is running.
- *Diagnose:* `Get-VM SRV04 | Select State, Heartbeat` (running, OK), `whoami /groups | Select-String 'Hyper-V Administrators|Administrators'` on the host.
- *Root cause:* PowerShell Direct needs (1) elevation or Hyper-V Administrators membership on the host and (2) a valid **guest** account; host credentials mean nothing inside the guest.
- *Fix:* run elevated and use `.\Administrator` (or a guest domain account).

## 12. Final Solution

The fleet is back to a known-good state: SRV05 is rebuilt from the golden image with its own name, SID and
10.0.100.25; SRV02 has Web-Ftp-Server installed from the matching `install.wim` index; SRV03 has a single HTTPS
listener bound to a certificate for `SRV03`/`10.0.100.22` trusted by MGMT01; SRV04's WinRM service and firewall
group are restored via PowerShell Direct; SRV06 completed specialize after a checkpoint revert and an offline fix.
[Test-LabFleetHealth.ps1](scripts/Test-LabFleetHealth.ps1) reports every target healthy.

## 13. Lessons Learned

- Fix **identity conflicts first**: while two machines claim one name or IP, every other test is unreliable.
- Never copy a non-generalized disk to make a new server; rebuild from the golden image.
- "Source files could not be found" is a payload/source-match problem — match edition, build and index.
- `-SkipCACheck -SkipCNCheck` is a *diagnostic*, never a fix: it proves the certificate is the only problem.
- PowerShell Direct and offline VHD mounting are the recovery tools when the guest network or setup is broken.
- A failed specialize pass cannot be resumed; checkpoints taken before first boot make recovery a two-minute job.

> **ملاحظة:** ابدأ دائماً بإزالة تعارض الهوية (الاسم وعنوان IP) قبل أي إصلاح آخر، لأن كل اختبار لاحق يصبح غير موثوق.

### References

- PowerShell Direct: <https://learn.microsoft.com/virtualization/hyper-v-on-windows/user-guide/powershell-direct>
- Configure WinRM for HTTPS: <https://learn.microsoft.com/troubleshoot/windows-client/system-management-components/configure-winrm-for-https>
- Configure a Windows repair source: <https://learn.microsoft.com/windows-hardware/manufacture/desktop/configure-a-windows-repair-source>
- Windows Setup log files: <https://learn.microsoft.com/windows-hardware/manufacture/desktop/deployment-troubleshooting-and-log-files>

## 14. Cleanup and Reset

1. To repeat a single fault, revert its checkpoint on the host: `Restore-VMSnapshot -VMName SRV03 -Name before-fault-C -Confirm:$false` (B → SRV02, C → SRV03, D → SRV04).
2. Remove the extra VMs when finished:
   ```powershell
   'SRV05','SRV06' | ForEach-Object { Stop-VM $_ -TurnOff -Force; Remove-VM $_ -Force; Remove-Item "C:\Lab\VMs\$_" -Recurse -Force }
   Get-VMSnapshot -VMName SRV02, SRV03, SRV04 | Where-Object Name -Like 'before-fault-*' | Remove-VMSnapshot
   ```
3. On SRV03 remove the HTTPS listener, the `LAB-WinRM-HTTPS` firewall rule and the lab certificates if later labs should use HTTP only:
   `Remove-NetFirewallRule -Name LAB-WinRM-HTTPS`; on MGMT01 remove the imported certificate from `Cert:\LocalMachine\Root`.
4. Detach the ISO from SRV02 (`Remove-VMDvdDrive -VMName SRV02 -ControllerNumber 0 -ControllerLocation 1`, adjust to the location shown by `Get-VMDvdDrive`).
5. Restore MGMT01's TrustedHosts and `hosts` file to the values from Lab 01-01-02, or clear them.
6. In GNS3, delete the project.
