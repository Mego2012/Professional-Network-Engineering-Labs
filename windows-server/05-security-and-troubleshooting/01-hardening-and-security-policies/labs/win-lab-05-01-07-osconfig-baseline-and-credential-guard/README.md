# Lab 05-01-07 — OSConfig Security Baseline and Credential Guard on Windows Server 2025: Apply, Read Compliance, Record a Deviation, Verify VBS

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-07-osconfig-baseline-and-credential-guard` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Hyper-V (Gen 2 VM with vTPM and nested virtualization) |
| Requirements | Windows Server 2025 evaluation x2, Microsoft.OSConfig module — section 3 |
| Exam mapping | AZ-802 6.1.c, 6.1.f (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Prepare a VM for virtualization-based security (VBS) and enable **Credential Guard** without UEFI lock.
- Verify Credential Guard with three independent sources (WMI, msinfo32, `LsaIso.exe`).
- Apply the **OSConfig** member server baseline, export a compliance report and explain non-compliant items.
- Record a documented deviation and watch **drift control** revert an undocumented change.

## 2. Scenario

New Windows Server 2025 member servers must ship with the Microsoft baseline and Credential Guard. Before the image
team automates it, you build SRV02 by hand and write down what each step changes.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV02 | Member server | Windows Server 2025 evaluation, Gen 2, Secure Boot, vTPM | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2.
- Microsoft.OSConfig module (free, PowerShell Gallery). For an isolated lab: `Save-Module Microsoft.OSConfig -Path <usb>` on a connected machine.
- Hyper-V host: `Set-VMProcessor SRV02 -ExposeVirtualizationExtensions $true`, `Set-VMKeyProtector SRV02 -NewLocalKeyProtector`, `Enable-VMTPM SRV02` (VM off).

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10"] --- SW["LAB-SW 10.0.100.0/24"] --- S2["SRV02 10.0.100.21<br/>VBS · Credential Guard · OSConfig baseline"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Enable-LabOSConfigAndCG.ps1](scripts/Enable-LabOSConfigAndCG.ps1) | SRV02 | `-Part CredentialGuard`, `-Part Baseline`, `-Part Report`; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — VBS prerequisites

```powershell
# host (VM off)
Get-VMFirmware SRV02 | Select-Object SecureBoot, SecureBootTemplate
Get-VMSecurity SRV02 | Select-Object TpmEnabled
Get-VMProcessor SRV02 | Select-Object ExposeVirtualizationExtensions
# guest
Confirm-SecureBootUEFI
Get-Tpm | Select-Object TpmPresent, TpmReady
```

### Task 2 — Credential Guard

```powershell
.\Enable-LabOSConfigAndCG.ps1 -Part CredentialGuard -WhatIf
.\Enable-LabOSConfigAndCG.ps1 -Part CredentialGuard
Restart-Computer
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
  Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
Get-Process LsaIso
```

`SecurityServicesRunning` value **1** = Credential Guard, **2** = memory integrity (HVCI). `LsaIso.exe` is the isolated
LSA process. Without UEFI lock (`LsaCfgFlags = 2`), Credential Guard can be turned off by policy/registry later;
with lock (`1`) it needs a firmware-level opt-out — use lock only after the pilot.

On Windows Server 2025 domain members that meet the requirements, Credential Guard may already be on by default; your
explicit configuration documents the intent. Never enable it on domain controllers.

### Task 3 — OSConfig baseline

Checkpoint SRV02 first. Then:

```powershell
.\Enable-LabOSConfigAndCG.ps1 -Part Baseline
Restart-Computer
.\Enable-LabOSConfigAndCG.ps1 -Part Report
Import-Csv C:\Lab\osconfig-compliance.csv | Where-Object Status -ne 'Compliant' | Format-Table -AutoSize
```

Explain each non-compliant item: some need a restart, some conflict with an existing GPO, some are not applicable.

### Task 4 — Deviation and drift

1. Pick a setting the application team cannot live with yet (for example a specific *Security Options* value). Record
   the deviation:
   `Set-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WS2025/MemberServer -Name <SettingName> -Value <Value>`.
2. Change a **different** baseline setting manually in `secpol.msc` and note the time.
3. Wait for the next drift-control refresh (or restart) and run the report again: the manual change is reverted, the
   recorded deviation stays. Write both results down.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| VBS | `Win32_DeviceGuard.VirtualizationBasedSecurityStatus` | 2 (running) |
| Credential Guard | `SecurityServicesRunning`, `Get-Process LsaIso` | Contains 1; process present |
| msinfo32 | *System Summary* | *Credential Guard* listed under *Virtualization-based security Services Running* |
| Baseline | `Get-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WS2025/MemberServer` | Mostly Compliant; exceptions explained |
| Deviation | Report row for the chosen setting | Your value, Compliant |
| Drift | Report after refresh | Manual change reverted |

## 10. Expected Output

```text
PS> Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard | Select VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
VirtualizationBasedSecurityStatus SecurityServicesConfigured SecurityServicesRunning
--------------------------------- -------------------------- -----------------------
                                2 {1}                        {1}

PS> .\Enable-LabOSConfigAndCG.ps1 -Part Report
Name          Count
----          -----
Compliant       301
NotCompliant      9
```

(Counts are representative; the number of settings depends on the baseline version.)

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| `VirtualizationBasedSecurityStatus` 0 | Secure Boot off, nested virtualization not exposed, or registry not applied | Check task 1 items; restart after changes |
| Credential Guard configured but not running | Hardware/firmware requirement missing; policy sets `LsaCfgFlags 0` | `gpresult`, DeviceGuard policy key |
| `Set-OSConfigDesiredConfiguration` fails | Module missing, not Windows Server 2025, or wrong scenario name | `Get-Module -ListAvailable Microsoft.OSConfig`; check `[Environment]::OSVersion` |
| Setting keeps flipping | GPO and OSConfig both own it | Decide one owner (lab 05-01-08) |
| RDP or app breaks after baseline | Baseline hardening (NTLM, SMB, RDP settings) | Record a deviation or fix the app; revert to checkpoint if locked out |

## 12. Final Solution

SRV02 runs VBS with Credential Guard (no UEFI lock), the OSConfig member server baseline is applied with one recorded
deviation, and the compliance CSV documents every non-compliant item with its reason.

## 13. Lessons Learned

- Credential Guard has prerequisites (Gen 2, Secure Boot, VBS) — verify them before blaming the policy.
- UEFI lock is a deliberate one-way door; pilot without it.
- OSConfig baselines are enforced state, not one-time scripts: deviations must be recorded, not hand-edited.

## 14. Cleanup and Reset

```powershell
Remove-OSConfigDesiredConfiguration -Scenario SecurityBaseline/WS2025/MemberServer
Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Control\Lsa -Name LsaCfgFlags -Value 0
Remove-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard -Name EnableVirtualizationBasedSecurity, RequirePlatformSecurityFeatures
Restart-Computer
```

Removing the scenario stops enforcement but does not necessarily restore every previous value — reverting to the
pre-lab checkpoint is the reliable reset. Keep SRV02 in this state if you continue with lab 05-01-08.
