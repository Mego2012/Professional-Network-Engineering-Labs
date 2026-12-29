# Lab 05-01-06 — Endpoint Protection Fault Hunt: App Control Policy Stack, SmartScreen Precedence, Mark of the Web and Credential Guard Prerequisites

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-06-endpoint-protection-fault-hunt` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (one fault is a VM firmware setting) |
| Requirements | End state of [lab 05-01-05](../win-lab-05-01-05-app-control-enforcement-rollout/README.md) and Credential Guard running — section 3 |
| Exam mapping | AZ-802 6.1.b, 6.1.c, 6.1.d (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Read an App Control **policy stack** (bases, supplementals, rule options) and explain the result for a given binary.
- Find which GPO wins for SmartScreen and why the Mark of the Web matters.
- Troubleshoot Credential Guard from **requirements** (firmware, VBS) to **configuration** (policy).

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | 7-Zip runs, `C:\Lab\Unapproved\tool.exe` is blocked (3077) | Test + CodeIntegrity log |
| S2 | `CiTool --list-policies` shows exactly one base and one supplemental with `Lab` names | Output |
| S3 | SmartScreen effective: `EnableSmartScreen 1`, `ShellSmartScreenLevel Block`; prompt shown for a fresh download | Registry, test |
| S4 | A newly downloaded file keeps `Zone.Identifier` for more than 30 minutes | `Get-Item -Stream *` |
| S5 | `SecurityServicesRunning` contains `1` (Credential Guard) and `VirtualizationBasedSecurityStatus` is `2` | `Win32_DeviceGuard` |
| S6 | Root-cause table for six faults, including which GPO is retired | Notes |

## 2. Scenario

A domain migration project imported old GPOs, a helpdesk lead "fixed" a tool problem on SRV01 and the virtualization
team rebuilt the VM configuration after a host failure. Now the security dashboard says Credential Guard is off,
an auditor ran an unapproved tool without trouble, the LOB app is blocked and nobody sees SmartScreen prompts.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | AD DS, GPMC | Windows Server 2025 evaluation | 1 |
| SRV01 | Member server, Gen 2 VM, vTPM, nested virtualization exposed | Windows Server 2025 evaluation, Desktop Experience | 1 |

**Requirements (lab.yaml `requirements`):**

- End state of lab 05-01-05 (enforced base + supplemental policy, GPO *SEC - Endpoint Protection*).
- Credential Guard running on SRV01: Gen 2 VM, Secure Boot, vTPM, `Set-VMProcessor SRV01 -ExposeVirtualizationExtensions $true` on the host, and Credential Guard enabled **without UEFI lock** (as in lab 05-01-07 or 05-01-02).
- Windows Server 2025 evaluation (180-day, free) x2; Hyper-V host access for fault F5.

## 4. Topology

```mermaid
flowchart LR
    H["Hyper-V host<br/>SRV01 firmware: Secure Boot, vTPM"] -.-> S1
    DC["DC01 10.0.100.10<br/>GPOs: SEC - Endpoint Protection · Legacy Desktop Settings?"] --- SW["LAB-SW"] --- S1["SRV01 10.0.100.20"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabEndpointFault.ps1](scripts/Invoke-LabEndpointFault.ps1) | SRV01 (F1, F2, F4), DC01 (F3, F6); F5 printed for the host | **Answer key** — six injections; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Baseline evidence (before injection)

```powershell
CiTool.exe --list-policies --json | ConvertFrom-Json | Select-Object -Expand Policies | Select FriendlyName, PolicyID, BasePolicyID
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
  Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
Confirm-SecureBootUEFI
gpresult /scope computer /r
```

### Task 2 — Injection (partner)

`.\Invoke-LabEndpointFault.ps1 -Fault F1,F2,F4` on SRV01, `-Fault F3,F6` on DC01, F5 on the host. Restart SRV01.

### Task 3 — Hunt

| Area | Evidence |
|---|---|
| App Control | `CiTool --list-policies`; open `LabBase-Audit.xml` `<Rules>`; CodeIntegrity 3077/3089 events for 7-Zip and `tool.exe` |
| SmartScreen | `gpresult /h`; *Winning GPO* for *Configure Windows Defender SmartScreen*; `Get-GPInheritance -Target 'OU=Servers,...'` |
| MOTW | Download a file, `Get-Item <file> -Stream *` now and after 15 minutes; `Get-ScheduledTask \| Where TaskPath -eq '\'` |
| Credential Guard | `Win32_DeviceGuard`; `msinfo32` (*Virtualization-based security*); `Confirm-SecureBootUEFI`; `Get-ItemProperty HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard`; System log *Wininit*/LSA events; host: `Get-VMFirmware SRV01`, `Get-VMSecurity SRV01` |

### Task 4 — Fix, prove S1–S5, document S6

Fix in an order that avoids re-work: firmware first (F5), then policy (F6, F3), then the App Control stack (F1, F2), then
the task (F4). Restart SRV01 after F5/F6 and after App Control base changes if `CiTool` asks for it.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | Run both binaries | 7-Zip runs; `tool.exe` blocked |
| S2 | `CiTool.exe --list-policies` | One base, one supplemental (`Lab ...`) |
| S3 | `Get-ItemProperty HKLM:\SOFTWARE\Policies\Microsoft\Windows\System` | `EnableSmartScreen 1`, `ShellSmartScreenLevel Block` |
| S4 | `Get-Item $f -Stream Zone.Identifier` after 30 min | Stream present |
| S5 | `Win32_DeviceGuard` | `VirtualizationBasedSecurityStatus 2`, `SecurityServicesRunning {1, ...}` |

## 10. Expected Output

```text
PS> Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard | Select VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
VirtualizationBasedSecurityStatus SecurityServicesConfigured SecurityServicesRunning
--------------------------------- -------------------------- -----------------------
                                0 {0}                        {0}                      <- during F5 + F6

PS> Confirm-SecureBootUEFI
False

PS> Get-WinEvent -LogName Microsoft-Windows-CodeIntegrity/Operational -MaxEvents 1 | Select Id, Message
   Id Message
   -- -------
 3077 Code Integrity determined that a process ... attempted to load ...\7-Zip\7zFM.exe that did not meet ...
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Evidence | Root cause | Fix | Prevention |
|---|---|---|---|---|
| F1 | 7-Zip blocked although the supplemental is listed; base XML lacks `Enabled:Allow Supplemental Policies` | A base without option 17 ignores supplementals | `Set-RuleOption -Option 17`, convert, `CiTool --update-policy` | Policy XML in version control; diff before deploy |
| F2 | Extra supplemental *Helpdesk Tools* allows `tool.exe` by hash | Unreviewed supplemental added locally | `CiTool --remove-policy {id}`; restrict who can deploy policies (only admins can — review admin group) | Signed policies, change control |
| F3 | Winning GPO for SmartScreen = *Legacy Desktop Settings*, link order 1 | Imported GPO with higher precedence | Remove the setting (or unlink/retire the GPO) | Review imported GPOs with Policy Analyzer before linking |
| F4 | Fresh downloads lose `Zone.Identifier` after ≤ 15 min; task *DownloadsCleanup* | `Unblock-File` strips MOTW, so SmartScreen and Office protections no longer apply | Delete the task | Monitor scheduled tasks created outside change control |
| F5 | `Confirm-SecureBootUEFI False`; VBS status 0; host `Get-VMFirmware` SecureBoot Off | VBS requirement not met after VM rebuild | Shut down, `Set-VMFirmware -EnableSecureBoot On -SecureBootTemplate MicrosoftWindows`, start | VM templates with Secure Boot and vTPM |
| F6 | After F5 is fixed VBS runs but `SecurityServicesRunning` lacks 1; policy `LsaCfgFlags 0` from *Legacy Desktop Settings* | Policy disables Credential Guard | Remove the setting/retire the GPO; restart | Same as F3 |

</details>

## 12. Final Solution

One base (enforced, option 17) and one LOB supplemental; rogue supplemental and *DownloadsCleanup* task removed;
*Legacy Desktop Settings* unlinked and archived; Secure Boot on; Credential Guard running; SmartScreen *Block* in
effect. S1–S6 met.

## 13. Lessons Learned

- In multi-policy App Control, supplementals only extend a base that allows them — and every extra supplemental is attack surface.
- GPO precedence decides security settings as much as the settings themselves.
- SmartScreen and other reputation checks depend on the Mark of the Web; tools that strip it disable them silently.
- Credential Guard needs hardware/firmware prerequisites **and** configuration; check both.

## 14. Cleanup and Reset

```powershell
# DC01
Remove-GPO -Name 'Legacy Desktop Settings'
# SRV01
Unregister-ScheduledTask DownloadsCleanup -Confirm:$false
```

Then use the cleanup of lab 05-01-05, or revert DC01 and SRV01 to their checkpoints (and re-enable Secure Boot on the host if you revert only the guest disk).
