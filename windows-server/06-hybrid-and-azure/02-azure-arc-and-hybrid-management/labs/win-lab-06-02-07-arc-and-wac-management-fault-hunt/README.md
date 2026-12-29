# Lab 06-02-07 — Arc and Windows Admin Center Management Fault Hunt: Proxy, Extension Allow List, Machine Configuration, Rogue Patching and WAC Access

**Scope:** Modern — Windows Server 2025 (local VMs), Azure Arc, Windows Admin Center; maps to AZ-802 2.2.a–2.2.d and 2.1.a.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-07-arc-and-wac-management-fault-hunt` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Hyper-V or VirtualBox (DC01, WAC01, SRV-ARC01, SRV-ARC02) + Microsoft Azure (learner subscription) |
| Requirements | Labs 06-02-04 and 06-02-05 state, WAC gateway on member server WAC01, a partner to inject faults; not CML-Free compatible |
| Exam mapping | AZ-802 2.2.a · 2.2.b · 2.2.c · 2.2.d · 2.1.a |
| Validation status | Static review — not executed in Azure or on a hypervisor |

> **Cost drivers.** Same as Lab 06-02-04 (Log Analytics, Update Manager and Machine Configuration on two Arc servers) for one
> more day. Clean up in section 14.

## 1. Objective

- Work six tickets end-to-end: evidence → hypothesis → proof → fix → verification, without the injection list.
- Use the **local agent configuration** (`azcmagent config list`) as a first-class suspect: proxy, allow/block lists, feature switches.
- Separate **Azure-side** causes (RBAC, policy, maintenance configuration) from **server-side** causes (agent, Windows Update policy, delegation).
- Fix on-premises **WAC double hop** with resource-based constrained delegation and portal **WAC access** with the correct RBAC role.

## 2. Scenario

Monday 08:00, after a weekend "hardening" change by a contractor. Tickets:

| Ticket | Reported by | Text |
|---|---|---|
| T1 | Monitoring | SRV-ARC02 is *Disconnected* in Azure Arc since Saturday. |
| T2 | Platform team | AMA on SRV-ARC01 was removed by mistake; re-deploying it from Azure fails. |
| T3 | Security | Compliance for the SMBv1 baseline on SRV-ARC01 has not been updated for two days. |
| T4 | File service owner | SRV-ARC01 rebooted at 03:10 on Tuesday — patching is only allowed Saturday night. |
| T5 | Helpdesk | "I can see SRV-ARC01 in the portal but *Windows Admin Center* won't connect." |
| T6 | Server team | On the WAC01 gateway every SRV-ARC01 tool asks for credentials again; single sign-on worked last week. |

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| WAC01 | WAC gateway (member server — never a DC) | Windows Server 2025 Datacenter evaluation + WAC | 2 / 4 GB | 1 |
| SRV-ARC01 | Arc server `Role=File` | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| SRV-ARC02 | Arc server `Role=App` | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| Azure | `rg-lab-arc-scale` from Lab 06-02-04 | Learner subscription | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    ADM["Admin browser"] -- "HTTPS 443" --> WAC01["WAC01 10.0.100.40<br/>gateway"]
    WAC01 -- "WinRM 5985 (Kerberos, RBCD)" --> S1["SRV-ARC01 10.0.100.31"]
    WAC01 -- "WinRM" --> S2["SRV-ARC02 10.0.100.33"]
    DC01["DC01 10.0.100.10"] --- S1
    S1 -- "443 outbound" --> AZ["Azure: Arc · Policy · Update Manager · WAC extension"]
    S2 -- "443 outbound (via proxy?)" --> AZ
    HD["Helpdesk (portal)"] -- "Entra ID + RBAC" --> AZ
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| WAC01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| SRV-ARC01 | Ethernet | 10.0.100.31/24 | 10.0.100.1 (NAT) | 10.0.100.10 |
| SRV-ARC02 | Ethernet | 10.0.100.33/24 | 10.0.100.1 (NAT) | 10.0.100.10 |
| (none) | — | 10.0.100.250 | — | Address used by the fake proxy; nothing listens there |

## 6. VLAN Table

Not applicable — single lab segment with NAT.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabArcFaultInjection.ps1](scripts/Invoke-LabArcFaultInjection.ps1) | SRV-ARC01/02 (partner) | Injects/restores F1–F4 with saved state |
| [scripts/Get-LabArcHealthReport.ps1](scripts/Get-LabArcHealthReport.ps1) | SRV-ARC01/02 (learner) | Read-only evidence folder and CHECK summary |

## 8. Implementation Steps

**Task 1 — Baseline (learner, before the partner starts)**

Take checkpoints. Run `.\Get-LabArcHealthReport.ps1` on both servers and keep the folders as the *known-good* baseline.
In WAC01 add SRV-ARC01 and open *Files*, *Events*, *Services*; configure SSO with RBCD:

```powershell
# DC01 - allow the gateway to delegate to the target (resource-based constrained delegation)
Set-ADComputer -Identity SRV-ARC01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer WAC01)
Set-ADComputer -Identity SRV-ARC02 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer WAC01)
```

**Task 2 — Fault injection (partner only)**

```powershell
# SRV-ARC02
.\Invoke-LabArcFaultInjection.ps1 -Fault F1
# SRV-ARC01
.\Invoke-LabArcFaultInjection.ps1 -Fault F2
.\Invoke-LabArcFaultInjection.ps1 -Fault F3
.\Invoke-LabArcFaultInjection.ps1 -Fault F4
```

Then by hand: remove the AMA extension from SRV-ARC01 (`Remove-AzConnectedMachineExtension … -Name AzureMonitorWindowsAgent`);
F5 — remove *Windows Admin Center Administrator Login* of the helpdesk account on SRV-ARC01; F6 — on DC01
`Set-ADComputer SRV-ARC01 -PrincipalsAllowedToDelegateToAccount $null`. Wait at least 30 minutes before handing over.

**Task 3 — Hunt (learner).** For each ticket write down: evidence, hypothesis, proof command, fix, verification. Tools:

```powershell
.\Get-LabArcHealthReport.ps1                          # on each server; compare with the baseline folder
Compare-Object (Get-Content <baseline>\agent-config.txt) (Get-Content <new>\agent-config.txt)
Get-AzConnectedMachine -ResourceGroupName rg-lab-arc-scale | Select-Object Name, Status, LastStatusChange, AgentVersion
Get-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc-scale -MachineName SRV-ARC01
Get-AzPolicyState -ResourceGroupName rg-lab-arc-scale | Select-Object ResourceId, PolicyAssignmentName, ComplianceState, Timestamp
Get-AzRoleAssignment -Scope (Get-AzConnectedMachine -ResourceGroupName rg-lab-arc-scale -Name SRV-ARC01).Id
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='User32'; Id=1074} -MaxEvents 5   # who/what restarted the server
Get-ADComputer SRV-ARC01 -Properties PrincipalsAllowedToDelegateToAccount
```

KQL (workspace): `Heartbeat | summarize last=max(TimeGenerated) by Computer`; Resource Graph:
`patchinstallationresources | where id contains 'SRV-ARC01'` (installations from Update Manager only).

**Task 4 — Fix and verify** each ticket; re-run the health report until no unexpected `CHECK` lines remain.

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | Both machines *Connected* for ≥ 15 minutes | `Get-AzConnectedMachine` |
| S2 | AMA *Succeeded* on SRV-ARC01 and new `Heartbeat` rows | Extension list, KQL |
| S3 | SMBv1 assignment shows a compliance timestamp from today for SRV-ARC01 | `Get-AzPolicyState` |
| S4 | No Windows Update scheduled-install policy on SRV-ARC01; only Update Manager installs in history | Health report, Resource Graph |
| S5 | Helpdesk opens WAC from the portal; role list shows Reader + WAC Administrator Login only | Portal, `Get-AzRoleAssignment` |
| S6 | WAC01 opens SRV-ARC01 tools without a credential prompt | WAC session, `PrincipalsAllowedToDelegateToAccount` |
| S7 | Written root-cause note per ticket (one paragraph each) | Learner notes |

## 9. Verification

| Command | Expected after fixes |
|---|---|
| `azcmagent config list` (both servers) | No `proxy.url`; allow list either empty or containing AMA; `guestconfiguration.enabled` true/unset |
| `azcmagent show` (SRV-ARC02) | Connected |
| `Get-ItemProperty HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -ErrorAction SilentlyContinue` | No `AUOptions=4` |
| `Get-ADComputer SRV-ARC01 -Properties PrincipalsAllowedToDelegateToAccount` | `CN=WAC01,…` |
| `Get-AzConnectedMachineExtension … SRV-ARC01` | AMA, HybridWorker/AdminCenter etc. *Succeeded* |

## 10. Expected Output

Representative health-report summary on SRV-ARC01 during the hunt:

```text
Agent status: Connected
CHECK  extensions.allowlist = Microsoft.Compute/CustomScriptExtension
CHECK  guestconfiguration.enabled = false
CHECK  Windows Update policy AUOptions=4 (automatic scheduled install) competes with Update Manager schedules
```

Representative on SRV-ARC02:

```text
Agent status: Disconnected
CHECK  proxy.url = http://10.0.100.250:3128
```

`azcmagent check` on SRV-ARC02 lists the endpoints as unreachable through the proxy (exact text varies by agent version).

## 11. Troubleshooting Scenarios

Answer key — use only after Task 4.

<details><summary>T1 — SRV-ARC02 Disconnected (F1)</summary>

- *Evidence:* `azcmagent check` fails all endpoints; `proxy.url` points to 10.0.100.250 where nothing listens; `himds.log` shows proxy connection errors.
- *Fix:* `azcmagent config clear proxy.url` (or set the real proxy), `Restart-Service himds`. Status returns after the next heartbeat.
- *Prevention:* proxy settings belong in change control; for no-Internet sites use Private Link instead.

</details>

<details><summary>T2 — AMA cannot be re-deployed (F2)</summary>

- *Evidence:* deployment fails, extension status/`extension_logs` say the extension is not allowed by the local configuration; allow list contains only CustomScriptExtension.
- *Root cause:* local allow list wins over any Azure request (by design — subscription Owners cannot override it). Note the irony: the allow list permits the riskiest extension.
- *Fix:* `azcmagent config set extensions.allowlist "Microsoft.Azure.Monitor/AzureMonitorWindowsAgent,Microsoft.Azure.Automation.HybridWorker/HybridWorkerForWindows,Microsoft.AdminCenter/AdminCenter"`; re-run remediation of `lab-ama-arc`.

</details>

<details><summary>T3 — Machine Configuration silent (F3)</summary>

- *Evidence:* policy timestamp old for SRV-ARC01; `guestconfiguration.enabled false`; `gc_agent.log` has no new entries.
- *Fix:* `azcmagent config set guestconfiguration.enabled true` (services restart), then `Start-AzPolicyComplianceScan`.

</details>

<details><summary>T4 — Reboot outside the window (F4)</summary>

- *Evidence:* System event 1074 by `TrustedInstaller`/Windows Update at about 03:00; local policy `AUOptions=4, ScheduledInstallDay=0, ScheduledInstallTime=3`; no Update Manager installation in Resource Graph at that time.
- *Root cause:* Windows' own automatic updates still schedule installs; Update Manager does not disable them on Arc servers.
- *Fix:* remove the policy (here: `-Restore F4`; in production the GPO) and set *Configure Automatic Updates* to *Disabled* or *2 - Notify for download and auto install* where Update Manager owns patching.

</details>

<details><summary>T5 — WAC from the portal denied (F5)</summary>

- *Evidence:* helpdesk has Reader only; WAC extension healthy.
- *Fix:* assign *Windows Admin Center Administrator Login* on the machine (or RG) — not Contributor.

</details>

<details><summary>T6 — WAC01 asks for credentials (F6)</summary>

- *Evidence:* `PrincipalsAllowedToDelegateToAccount` empty on SRV-ARC01; SRV-ARC02 still fine.
- *Root cause:* without RBCD the gateway cannot use the user's Kerberos ticket for the second hop.
- *Fix:* `Set-ADComputer SRV-ARC01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer WAC01)`; on WAC01 `klist purge -li 0x3e7` (or reboot) so the gateway gets fresh tickets.

</details>

## 12. Final Solution

Both servers Connected with no proxy override, a local allow list that permits exactly the extensions in use, Machine
Configuration enabled and reporting, patching only through `mc-lab-wave1` (no competing Windows Update schedule), helpdesk
with Reader + WAC login on SRV-ARC01, and RBCD from WAC01 to both servers.

## 13. Lessons Learned

- Run `azcmagent config list` early: many "Azure problems" are local agent decisions.
- An allow list must be designed (which extensions, which owners), not typed in during a weekend.
- Two patch orchestrators equal unpredictable reboots — give patching one owner.
- RBAC for the Azure resource, the WAC role for OS access, RBCD for the on-premises gateway: three separate permission systems.
- Keep a known-good evidence baseline; diffs find faults faster than intuition.

> **ملاحظة:** إعدادات الـ Agent المحلية (Proxy وقوائم السماح وتعطيل الميزات) تتغلب على أي إعداد في Azure؛ افحصها أولاً.

### References

- Troubleshoot Connected Machine agent connection issues: <https://learn.microsoft.com/azure/azure-arc/servers/troubleshoot-agent-onboard>
- Extensions security and local allow/block lists: <https://learn.microsoft.com/azure/azure-arc/servers/security-extensions>
- Windows Admin Center: configure single sign-on with RBCD: <https://learn.microsoft.com/windows-server/manage/windows-admin-center/configure/user-access-control>
- Update Manager and Windows automatic updates: <https://learn.microsoft.com/azure/update-manager/configure-wu-agent>

## 14. Cleanup and Reset

1. Partner: on each server run `Invoke-LabArcFaultInjection.ps1 -Fault <Fx> -Restore` for any fault not already fixed; delete `C:\ArcLab`.
2. DC01: keep or clear RBCD (`Set-ADComputer <server> -PrincipalsAllowedToDelegateToAccount $null`) depending on whether WAC01 stays.
3. Azure: remove the helpdesk role assignments; if the Arc series is finished, follow section 14 of Lab 06-02-04 (policy assignments, `azcmagent disconnect`, `Remove-AzResourceGroup rg-lab-arc-scale -Force`, SP removal).
4. Or revert all four VMs to the checkpoints from Task 1 **after** the Azure cleanup.
