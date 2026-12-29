# Lab 05-01-05 — App Control Enforcement Rollout: Supplemental Policy for a LOB App, Enforce Mode, Per-App Exploit Mitigations and SmartScreen Bypass Prevention

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-05-app-control-enforcement-rollout` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — build, enforce, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (2 VMs) |
| Requirements | End state of [lab 05-01-04](../win-lab-05-01-04-app-control-exploit-protection-smartscreen/README.md) — section 3 |
| Exam mapping | AZ-802 6.1.a, 6.1.b, 6.1.d (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Turn audit evidence into a **supplemental** App Control policy (publisher rules, hash fallback) for a line-of-business (LOB) application.
- Switch the base policy to **enforce** with a tested rollback path.
- Add per-program exploit mitigations in **audit** first, then enforce the ones that do not break the app.
- Prevent SmartScreen bypass for downloaded files in Edge and File Explorer.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | Base policy enforced; supplemental policy linked to it | `CiTool --list-policies` (BasePolicyID of supplemental = base PolicyID) |
| S2 | 7-Zip (the LOB stand-in) runs; an unapproved tool (`C:\Lab\Unapproved\` copy of any third-party exe) is blocked with 3077 | Test + event |
| S3 | `7zFM.exe` has *Arbitrary code guard* audit events reviewed and at least one mitigation enforced without breaking the app | `Get-ProcessMitigation -Name 7zFM.exe`, Security-Mitigations log |
| S4 | SmartScreen *Warn and prevent bypass* in File Explorer (`ShellSmartScreenLevel = Block`) and Edge override prevented for files | Registry policy, user test |

## 2. Scenario

The App Control pilot ran in audit for two weeks. The application owner of a file-archiving tool (7-Zip here) signs
off the evidence, and the security team wants enforcement plus stricter mitigations for the tool, because it parses
untrusted archives. Rollout tickets follow.

## 3. Required Devices

Same as lab 05-01-04: DC01 (10.0.100.10) and SRV01 (10.0.100.20, Desktop Experience).

**Requirements (lab.yaml `requirements`):**

- End state of lab 05-01-04 (audit base policy, GPO *SEC - Endpoint Protection*).
- Windows Server 2025 evaluation (180-day, free) x2; 7-Zip (free) installed on SRV01.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox. Take a checkpoint of SRV01 before task 2 — an enforced policy that blocks something critical is easiest to undo from a checkpoint.

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10<br/>GPO SEC - Endpoint Protection"] --- SW["LAB-SW"] --- S1["SRV01 10.0.100.20"]
    S1 --> B["Base: Lab Base (enforced)"]
    B --> SUP["Supplemental: Lab Supplemental - LOB<br/>Publisher rules for 7-Zip"]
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
| [scripts/New-LabSupplementalPolicy.ps1](scripts/New-LabSupplementalPolicy.ps1) | SRV01 | Supplemental policy from a folder scan; `-Enforce` switches the base; writes `.bak`; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Evidence review

```powershell
Get-WinEvent -LogName 'Microsoft-Windows-CodeIntegrity/Operational' -FilterXPath '*[System[EventID=3076]]' |
  Group-Object { $_.Properties[1].Value } | Sort-Object Count -Descending | Select-Object Count, Name -First 15
```

Classify each path: approved (7-Zip) / unapproved / unknown. Only approved software goes into the supplemental policy.

### Task 2 — Supplemental policy, then enforce

```powershell
.\New-LabSupplementalPolicy.ps1 -AppPath 'C:\Program Files\7-Zip' -WhatIf
.\New-LabSupplementalPolicy.ps1 -AppPath 'C:\Program Files\7-Zip'
# run 7-Zip and check that no new 3076 events appear for it, then:
.\New-LabSupplementalPolicy.ps1 -AppPath 'C:\Program Files\7-Zip' -Enforce
```

Copy another third-party executable to `C:\Lab\Unapproved\` and start it: *"Your organization used App Control
for Business to block this app"*; event **3077**.

> The script rescans 7-Zip on each run and replaces the supplemental policy with a new ID. In production keep one
> supplemental policy ID per application and update its version instead.

### Task 3 — Per-program mitigations, audit first

```powershell
Set-ProcessMitigation -Name 7zFM.exe -Enable AuditDynamicCode, AuditRemoteImageLoads, AuditLowLabelImageLoads
# open, create and extract several archives, then:
Get-WinEvent -LogName 'Microsoft-Windows-Security-Mitigations/UserMode' -MaxEvents 20 | Select-Object TimeCreated, Id, Message
Set-ProcessMitigation -Name 7zFM.exe -Enable BlockRemoteImageLoads, BlockLowLabelImageLoads
Get-ProcessMitigation -Name 7zFM.exe -RegistryConfigFilePath \\DC01\EP$\ep-baseline.xml   # merge into the GPO-delivered XML
```

Enforce only mitigations without audit hits during normal use. Exporting from one server and distributing via the
existing GPO keeps one source of truth (the GPO applies the XML at the next restart).

### Task 4 — SmartScreen bypass prevention (DC01)

```powershell
Set-GPRegistryValue -Name 'SEC - Endpoint Protection' -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' -ValueName ShellSmartScreenLevel -Type String -Value Block
Set-GPRegistryValue -Name 'SEC - Endpoint Protection' -Key 'HKLM\SOFTWARE\Policies\Microsoft\Edge' -ValueName PreventSmartScreenPromptOverrideForFiles -Type DWord -Value 1
```

On SRV01 after `gpupdate /force`: an unknown downloaded file shows the SmartScreen prompt **without** *Run anyway*.

### Task 5 — Tickets (partner injects; answer key in section 11)

1. *"After the 7-Zip update this morning, the archive tool is blocked."*
2. *"The audit team says App Control is still only auditing on SRV01."*
3. *"Since Tuesday, double-clicking a document inside an archive in 7-Zip does nothing."*
4. *"Admins can still click 'Run anyway' on downloaded tools."*

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `CiTool.exe --list-policies` | Base and supplemental listed; supplemental BasePolicyID = base PolicyID |
| S2 | Start 7-Zip and the unapproved exe | 7-Zip runs; the other is blocked, 3077 logged |
| S3 | `Get-ProcessMitigation -Name 7zFM.exe` | Chosen mitigations ON |
| S4 | `Get-ItemProperty HKLM:\SOFTWARE\Policies\Microsoft\Windows\System` | `ShellSmartScreenLevel : Block` |

## 10. Expected Output

```text
PS> Get-WinEvent -LogName Microsoft-Windows-CodeIntegrity/Operational -MaxEvents 1 | Format-List Id, Message
Id      : 3077
Message : Code Integrity determined that a process (\Device\HarddiskVolume3\Windows\explorer.exe) attempted to load
          \Device\HarddiskVolume3\Lab\Unapproved\tool.exe that did not meet the Enterprise signing level requirements
          or violated code integrity policy (Policy ID:{5d9c2a8e-...}).
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Inject | Root cause | Fix |
|---|---|---|---|
| 1 | Install a newer or older 7-Zip build signed differently, or replace `7z.dll` with a build from another source | Rules at **Hash** level (fallback) do not match new binaries; or the publisher differs | Rescan with `-Level Publisher` / `FilePublisher` and update the supplemental policy; prefer publisher rules for apps that update often |
| 2 | Restore `LabBase-Audit.xml.bak` and update the policy | Option 3 (Audit Mode) present again | `Set-RuleOption -Option 3 -Delete`, convert, `CiTool --update-policy` |
| 3 | `Set-ProcessMitigation -Name 7zFM.exe -Enable DisallowChildProcessCreation` | 7-Zip opens a document by starting the associated application as a **child process**; the mitigation was enforced without audit evidence | Read Security-Mitigations events, `Set-ProcessMitigation -Name 7zFM.exe -Disable DisallowChildProcessCreation`, use `AuditChildProcess` first |
| 4 | Set `ShellSmartScreenLevel` back to `Warn` in the GPO | *Warn* allows bypass; *Block* (= *Warn and prevent bypass*) does not | Set `Block` and Edge `PreventSmartScreenPromptOverrideForFiles = 1` |

</details>

## 12. Final Solution

Base policy *Lab Base* enforced with supplemental *Lab Supplemental - LOB* (publisher rules for 7-Zip); unapproved
binaries blocked (3077). 7-Zip has the mitigations that passed audit, distributed in `ep-baseline.xml`. SmartScreen is
*Warn and prevent bypass* in File Explorer and Edge. S1–S4 met, four tickets documented.

## 13. Lessons Learned

- Supplemental policies let application owners change their allow-list without touching the base.
- Publisher rules survive updates; hash rules do not.
- Audit mode exists for exploit mitigations too — use it.
- *Warn* SmartScreen is advice; *Block* is control.

## 14. Cleanup and Reset

```powershell
# SRV01 - remove supplemental first, then the base
(CiTool.exe --list-policies --json | ConvertFrom-Json).Policies | Where-Object FriendlyName -like 'Lab*' |
  Sort-Object { $_.PolicyID -eq $_.BasePolicyID } | ForEach-Object { CiTool.exe --remove-policy "{$($_.PolicyID)}" }
Set-ProcessMitigation -Name 7zFM.exe -Remove
```

On DC01 remove GPO *SEC - Endpoint Protection* (or keep it for lab 05-01-06). Restart SRV01, or revert to the checkpoint.
