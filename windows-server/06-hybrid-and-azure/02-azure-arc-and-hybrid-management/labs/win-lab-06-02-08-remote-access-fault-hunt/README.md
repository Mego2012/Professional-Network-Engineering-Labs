# Lab 06-02-08 — Remote Access Fault Hunt: OpenSSH Key ACLs, Subsystem and Default Shell, RDP Port and Firewall Scope, Arc Incoming Ports

**Scope:** Modern — Windows Server 2025, Windows 11, optional Azure Arc; maps to AZ-802 2.1.c and 2.1.d.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-08-remote-access-fault-hunt` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox; optional Azure for F6 |
| Requirements | State of Labs 06-02-02 and 06-02-05 on SRV-ARC01, a partner for fault injection; not CML-Free compatible |
| Exam mapping | AZ-802 2.1.c remote SSH · 2.1.d remote desktop access |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Diagnose SSH failures from **both ends**: `ssh -vvv` on the client, `sshd -t`/`sshd -T`, ACLs and *OpenSSH/Operational* on the server.
- Distinguish **authentication** faults (keys, ACLs, groups) from **session** faults (subsystem, default shell).
- Diagnose RDP failures layer by layer: listener and port, firewall scope, NLA, user rights.
- Recognise a **local Arc agent restriction** on incoming connections.
- Restore service and document root cause, fix and prevention for every fault.

## 2. Scenario

A contractor "tidied up" SRV-ARC01 over the weekend. Monday tickets:

| Ticket | Text |
|---|---|
| T1 | adm-ssh: "SSH asks me for a password — keys worked on Friday." |
| T2 | Automation team: "`Invoke-Command -HostName SRV-ARC01 -SSHTransport` fails, plain ssh works." |
| T3 | support1: "SSH logs in and the window closes immediately." |
| T4 | Helpdesk: "Remote Desktop can't connect to SRV-ARC01 at all." |
| T5 | (appears after T4 is fixed) "RDP still times out from our VLAN, works from the server console to itself." |
| T6 | On-call: "`az ssh arc` is refused; WAC in the portal still works." |

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| SRV-ARC01 | Target (sshd, RDP, optional Arc) | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| CL01 | Client (ssh, PowerShell 7, mstsc, Azure CLI) | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | 10.0.100.0/24 | Internal switch with NAT | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 10.0.100.50<br/>ssh -vvv · pwsh · mstsc · az ssh arc"] -- "TCP 22 / RDP" --> SRV["SRV-ARC01 10.0.100.31<br/>sshd · TermService · Arc agent"]
    DC01["DC01 10.0.100.10"] --- SW["LAB-SW 10.0.100.0/24"]
    SRV --- SW
    CL01 --- SW
    SRV -. "Arc reverse tunnel (F6)" .-> AZ["Azure"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-ARC01 | Ethernet | 10.0.100.31/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |
| (fault F5) | — | 10.0.200.0/24 | — | Wrong scope used by the contractor; no host there |

## 6. VLAN Table

Not applicable — single lab segment; "VLAN" in ticket T5 refers to the client subnet 10.0.100.0/24.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabRemoteAccessFault.ps1](scripts/Invoke-LabRemoteAccessFault.ps1) | SRV-ARC01 (partner) | Baseline capture, faults F1–F6, `-Restore` |
| [scripts/Get-LabRemoteAccessReport.ps1](scripts/Get-LabRemoteAccessReport.ps1) | SRV-ARC01 (learner) | Read-only OK/CHECK report |

## 8. Implementation Steps

**Task 1 — Known-good baseline (learner).** Checkpoint all VMs. On SRV-ARC01 run
`.\Get-LabRemoteAccessReport.ps1 | Export-Csv C:\Temp\ra-baseline.csv -NoTypeInformation`. From CL01 prove: key SSH as
adm-ssh and support1, `Enter-PSSession -HostName SRV-ARC01.corp.example.com -UserName 'corp\adm-ssh' -SSHTransport`,
`mstsc /v:SRV-ARC01.corp.example.com`, and (optional) `az ssh arc --resource-group rg-lab-arc --name SRV-ARC01 --local-user 'corp\adm-ssh'`.

**Task 2 — Injection (partner)**

```powershell
.\Invoke-LabRemoteAccessFault.ps1 -Fault F1, F2, F3, F4, F5, F6 -WhatIf
.\Invoke-LabRemoteAccessFault.ps1 -Fault F1, F2, F3, F4, F5, F6
```

**Task 3 — Hunt (learner).** Client side first, then server side:

```powershell
# CL01
ssh -vvv corp\adm-ssh@SRV-ARC01.corp.example.com 2>&1 | Select-String 'Offering|Authentications that can continue|Server accepts|subsystem|exit status'
Test-NetConnection SRV-ARC01.corp.example.com -Port 3389
Test-NetConnection SRV-ARC01.corp.example.com -Port 3390
# SRV-ARC01 (console)
.\Get-LabRemoteAccessReport.ps1 | Format-Table -AutoSize -Wrap
icacls C:\ProgramData\ssh\administrators_authorized_keys
Get-WinEvent -LogName OpenSSH/Operational -MaxEvents 20 | Format-List TimeCreated, Message
```

Compare with the baseline CSV. For each ticket record evidence, root cause, fix, verification and one prevention measure.

**Task 4 — Fix** each fault by hand (not with `-Restore`), then re-run the report and every client test from Task 1.

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | adm-ssh and support1 log on with keys; password logon still refused | `Test-LabRemoteAccess.ps1` from Lab 06-02-02 + `ssh -o PreferredAuthentications=password` |
| S2 | `Enter-PSSession -SSHTransport` returns PowerShell 7.x | `$PSVersionTable` |
| S3 | Interactive SSH opens PowerShell | Prompt |
| S4 | RDP from CL01 by FQDN succeeds with NLA on port 3389 | `mstsc`, event 1149 |
| S5 | Firewall group scope is 10.0.100.0/24 again | Report row *firewall group scope* |
| S6 | `az ssh arc` works (or documented as skipped without Azure) | CLI session |
| S7 | Report shows no `CHECK` rows; six written root-cause notes | Report, notes |

## 9. Verification

| Command | Expected after fixes |
|---|---|
| `.\Get-LabRemoteAccessReport.ps1` | Every row `OK` |
| `sshd -T \| findstr /i subsystem` | `subsystem powershell c:/progra~1/powershell/7/pwsh.exe -sshs -nologo` |
| `icacls C:\ProgramData\ssh\administrators_authorized_keys` | `BUILTIN\Administrators:(F)`, `NT AUTHORITY\SYSTEM:(F)` only |
| `Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' PortNumber` | 3389 |
| `azcmagent config list` | No `incomingconnections.ports` restriction (or one that includes 22) |

## 10. Expected Output

Representative report during the hunt (abridged):

```text
Area  Check                                     Result Value
----  -----                                     ------ -----
SSH   sshd running                              OK     Running
SSH   sshd -t                                   OK     no errors
SSH   powershell subsystem path exists          CHECK  subsystem powershell c:/program files/powershell/7/pwsh.exe -sshs -nologo
SSH   admin keys ACL = Administrators + SYSTEM  CHECK  BUILTIN\Administrators:FullControl NT AUTHORITY\SYSTEM:FullControl NT AUTHORITY\Authenticated Users:Read...
SSH   DefaultShell exists                       CHECK  C:\Windows\System32\WindowsPowerShell\v1.0\powershel.exe
RDP   PortNumber = 3389                         CHECK  3390
RDP   firewall group ports                      CHECK  3389
RDP   firewall group scope                      OK     10.0.200.0/24
Arc   incomingconnections settings              OK     incomingconnections.ports  6516
```

Note that `sshd -t` passes for F2: the line is syntactically valid; it simply runs a program called `c:/program`.
Rows marked `OK` with a value (scope, Arc) are informational — the learner judges them.

## 11. Troubleshooting Scenarios

Answer key — open after Task 4.

<details><summary>T1 / F1 — Admin key ignored</summary>

- *Evidence:* `ssh -vvv` shows the key offered, then the server continues with `password`; OpenSSH/Operational reports bad ownership or permissions on `administrators_authorized_keys`; ACL includes Authenticated Users.
- *Fix:* `icacls … /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' /remove '*S-1-5-11'`.
- *Prevention:* manage the file and its ACL by script or DSC/Machine Configuration, never by Explorer copy.

</details>

<details><summary>T2 / F2 — PowerShell over SSH fails</summary>

- *Evidence:* client reports that the subsystem request failed; `sshd -T` shows a path with a space.
- *Root cause:* sshd splits the Subsystem value at spaces; the 8.3 path `c:/progra~1/...` (or a path without spaces) is required.
- *Fix:* restore the 8.3 path, `sshd -t`, `Restart-Service sshd`.

</details>

<details><summary>T3 / F3 — Session closes immediately</summary>

- *Evidence:* authentication succeeds in `ssh -vvv`, then the channel closes with a non-zero exit status; `DefaultShell` points to a missing file.
- *Fix:* correct `HKLM:\SOFTWARE\OpenSSH\DefaultShell` (no restart needed). Non-interactive commands may still work, which is a useful clue.

</details>

<details><summary>T4 / F4 — RDP cannot connect</summary>

- *Evidence:* `Test-NetConnection -Port 3389` fails although TermService runs; the listener is on 3390 (`PortNumber`); the firewall group allows only 3389.
- *Fix:* set `PortNumber` back to 3389 and restart TermService. Changing the port is not a security control; if a different port is truly required, change the firewall and document it.

</details>

<details><summary>T5 / F5 — RDP times out from the LAN</summary>

- *Evidence:* report shows the group scoped to 10.0.200.0/24; a local connection works because loopback is not filtered.
- *Fix:* `Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Set-NetFirewallRule -RemoteAddress 10.0.100.0/24`; better, manage it by GPO so drift is reverted.

</details>

<details><summary>T6 / F6 — `az ssh arc` refused</summary>

- *Evidence:* WAC (port 6516) works through Arc, SSH does not; `azcmagent config list` shows `incomingconnections.ports 6516`.
- *Fix:* `azcmagent config set incomingconnections.ports 22,6516` (or clear the setting) — the server owner decides which ports Arc may forward.

</details>

## 12. Final Solution

SRV-ARC01 is back to the Lab 06-02-05 state: key-only sshd for two groups with the PowerShell 7 subsystem (8.3 path), a valid
default shell, an administrator key file with the strict ACL, RDP with NLA on 3389 scoped to 10.0.100.0/24, and Arc incoming
connections allowed for SSH and WAC.

## 13. Lessons Learned

- Read `ssh -vvv` in order: TCP → key exchange → authentication → channel/session; the layer that fails names the fault class.
- `sshd -t` checks syntax, not meaning; `sshd -T` shows the effective configuration.
- For RDP, check listener port, firewall port and scope, NLA, then user rights — in that order.
- Local Arc agent settings restrict what Azure can tunnel, independent of Azure RBAC.
- Capture a known-good baseline before changes; drift is obvious in a diff.

> **ملاحظة:** نجاح `sshd -t` لا يعني صحة الإعداد؛ استخدم `sshd -T` لرؤية القيم الفعلية، و`ssh -vvv` لمعرفة الطبقة التي فشلت.

### References

- OpenSSH server configuration for Windows: <https://learn.microsoft.com/windows-server/administration/openssh/openssh_server_configuration>
- Change the listening port for Remote Desktop: <https://learn.microsoft.com/windows-server/remote/remote-desktop-services/clients/change-listening-port>
- Azure Arc agent security - incoming connections: <https://learn.microsoft.com/azure/azure-arc/servers/security-overview>

## 14. Cleanup and Reset

1. If anything is still broken: `.\Invoke-LabRemoteAccessFault.ps1 -Restore` (partner) — restores sshd_config, ACL, DefaultShell, RDP port, firewall scope and the agent setting from `C:\LabFaults`.
2. Delete `C:\LabFaults` and `C:\Temp\ra-baseline.csv`.
3. Continue with the cleanup of Lab 06-02-05 if this is the end of the series, or revert the VMs to the checkpoints from Task 1.
