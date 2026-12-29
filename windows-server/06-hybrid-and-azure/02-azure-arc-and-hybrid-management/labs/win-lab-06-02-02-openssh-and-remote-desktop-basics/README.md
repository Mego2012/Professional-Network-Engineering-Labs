# Lab 06-02-02 — OpenSSH and Remote Desktop Basics on Windows Server 2025: Keys, Default Shell, NLA and Scoped Firewall Rules

**Scope:** Modern — Windows Server 2025 and Windows 11; maps to AZ-802 2.1.c and 2.1.d.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-02-openssh-and-remote-desktop-basics` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025 evaluation (DC01, SRV-MGT01), Windows 11 Enterprise evaluation (CL01), lab forest; no Azure needed; not CML-Free compatible |
| Exam mapping | AZ-802 2.1.c remote SSH · 2.1.d remote desktop access |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Enable the **preinstalled** OpenSSH server on Windows Server 2025 and know where its files and logs are.
- Restrict SSH with a **scoped firewall rule** and the **OpenSSH Users** group.
- Log on with an **Ed25519 key** as a standard user (`authorized_keys`) and as an administrator (`administrators_authorized_keys` + ACL).
- Change the **default shell** to PowerShell.
- Enable **Remote Desktop** with **NLA**, grant access through **Remote Desktop Users**, and find event 1149 and logon type 10.

## 2. Scenario

The server team wants scriptable remote access to new Windows Server 2025 hosts from the same SSH tooling they use for
Linux, plus RDP for the help desk — without making the help desk local administrators and without exposing either
protocol beyond the management subnet.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS | Windows Server 2025 (Lab 02-01) | 2 / 4 GB | 1 |
| SRV-MGT01 | Managed server | Windows Server 2025 Datacenter evaluation (Desktop Experience) | 2 / 4 GB | 1 |
| CL01 | Admin workstation | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | 10.0.100.0/24 | Internal switch | — | 1 |

Accounts (create on DC01): `support1` (member of `GG-Server-Support`), `adm-ssh` (member of `Domain Admins` for this lab only).

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 10.0.100.50<br/>ssh · ssh-keygen · mstsc"] -- "TCP 22 / TCP 3389" --> SRV["SRV-MGT01 10.0.100.32<br/>sshd · TermService"]
    SRV --- SW["LAB-SW 10.0.100.0/24"]
    CL01 --- SW
    DC01["DC01 10.0.100.10"] --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-MGT01 | Ethernet | 10.0.100.32/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single lab segment `LAB-SW` without 802.1Q.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Enable-LabRemoteAccess.ps1](scripts/Enable-LabRemoteAccess.ps1) | SRV-MGT01 | `-Component Ssh` / `-Component Rdp` |
| [scripts/Test-LabRemoteAccess.ps1](scripts/Test-LabRemoteAccess.ps1) | CL01 | TCP tests and non-interactive key logon test |

## 8. Implementation Steps

**Task 1 — Accounts (DC01)**

```powershell
New-ADGroup GG-Server-Support -GroupScope Global -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
foreach ($u in 'support1','adm-ssh') {
  New-ADUser $u -Path 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -Enabled $true -AccountPassword (Read-Host -AsSecureString "$u password")
}
Add-ADGroupMember GG-Server-Support support1
Add-ADGroupMember 'Domain Admins' adm-ssh     # lab only - remove in cleanup
```

**Task 2 — Enable SSH (SRV-MGT01, elevated)**

Server Manager → *Local Server* → **Remote SSH Access: Disabled** shows the GUI way; we use the script:

```powershell
.\Enable-LabRemoteAccess.ps1 -Component Ssh -WhatIf
.\Enable-LabRemoteAccess.ps1 -Component Ssh
Get-Content C:\ProgramData\ssh\sshd_config | Select-String -Pattern '^Match|^\s+AuthorizedKeysFile|^Subsystem'
```

Note the default block at the end of `sshd_config`:
`Match Group administrators` → `AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys`.

**Task 3 — Keys for a standard user (CL01, signed in as support1)**

```powershell
ssh-keygen -t ed25519 -f $env:USERPROFILE\.ssh\id_ed25519     # protect the key with a passphrase
ssh corp\support1@SRV-MGT01.corp.example.com                    # password logon once, creates the profile
# In that SSH session (PowerShell after Task 2):
New-Item -ItemType Directory $env:USERPROFILE\.ssh -Force
# Paste the content of CL01's id_ed25519.pub into the next file, then exit
notepad $env:USERPROFILE\.ssh\authorized_keys
```

Back on CL01: `.\Test-LabRemoteAccess.ps1 -SshUser 'corp\support1'` → SSH logon **PASS** without a password.

**Task 4 — Keys for an administrator**

Generate a key as `adm-ssh` on CL01 and append the **public** key to `C:\ProgramData\ssh\administrators_authorized_keys` on
SRV-MGT01 (an elevated session there). Check the ACL: `icacls C:\ProgramData\ssh\administrators_authorized_keys` must list
only Administrators and SYSTEM. Run `.\Test-LabRemoteAccess.ps1 -SshUser 'corp\adm-ssh'`.

Try the wrong place on purpose: put the admin key only in `C:\Users\adm-ssh\.ssh\authorized_keys` — the logon falls back to a password.

**Task 5 — Remote Desktop (SRV-MGT01)**

```powershell
.\Enable-LabRemoteAccess.ps1 -Component Rdp
```

From CL01: `mstsc /v:SRV-MGT01.corp.example.com` as `support1` (works — Remote Desktop Users), then as a domain user not in the
group (refused: not authorized for remote logon). Sign in twice more as admins to see the limit of **two** concurrent
administrative sessions (the third is asked to disconnect one).

**Task 6 — Evidence (SRV-MGT01)**

```powershell
Get-WinEvent -LogName 'OpenSSH/Operational' -MaxEvents 10 | Select-Object TimeCreated, Id, Message
Get-WinEvent -LogName 'Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational' -MaxEvents 10 |
    Where-Object Id -eq 1149 | Select-Object TimeCreated, Message
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4624} -MaxEvents 50 |
    Where-Object { $_.Properties[8].Value -eq 10 } | Select-Object -First 5 TimeCreated, @{n='User';e={$_.Properties[5].Value}}
qwinsta
```

## 9. Verification

| Check | Expected |
|---|---|
| `Get-Service sshd` | Running, Automatic |
| `Get-NetFirewallRule -Name OpenSSH-Server-In-TCP \| Get-NetFirewallAddressFilter` | RemoteAddress 10.0.100.0/24 |
| `Test-LabRemoteAccess.ps1` as support1 and adm-ssh | TCP 22, TCP 3389, SSH key logon all PASS |
| SSH session `$PSVersionTable.PSEdition` | `Desktop` (Windows PowerShell default shell) |
| `Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' UserAuthentication` | 1 |
| RDP as a user outside Remote Desktop Users | Refused |
| Event 1149 and 4624 type 10 | Present for each RDP logon |

## 10. Expected Output

Representative `Test-LabRemoteAccess.ps1 -SshUser 'corp\adm-ssh'`:

```text
Test                            Result Detail
----                            ------ ------
TCP 22                          PASS   10.0.100.32
TCP 3389                        PASS   10.0.100.32
SSH key logon as corp\adm-ssh   PASS   Desktop | corp\adm-ssh
```

Representative failure when the admin key is in the user profile only: `Result FAIL`, detail ending in
`Permission denied (publickey,password,keyboard-interactive).` — BatchMode refuses to fall back to a password prompt.

## 11. Troubleshooting Scenarios

**Fault A — Admin key ignored**

- *Break it:* `icacls C:\ProgramData\ssh\administrators_authorized_keys /grant 'Users:R'`.
- *Symptoms:* adm-ssh is asked for a password; OpenSSH/Operational logs a message about bad permissions on the file.
- *Fix:* re-run the ACL line from the script (Administrators + SYSTEM only).

**Fault B — SSH times out from another subnet**

- *Break it:* connect from a host outside 10.0.100.0/24 (or scope the rule to 10.0.200.0/24).
- *Symptoms:* `Test-NetConnection -Port 22` fails, sshd is running and listening.
- *Fix:* correct the rule scope; remember both the firewall and `OpenSSH Users` must allow the user.

**Fault C — RDP works for admins only**

- *Break it:* `Remove-LocalGroupMember 'Remote Desktop Users' 'CORP\GG-Server-Support'`.
- *Symptoms:* support1 gets *the connection was denied because the user account is not authorized for remote login*.
- *Fix:* restore the membership (or the GPO *Restricted Groups* entry) — never add support staff to Administrators.

## 12. Final Solution

sshd runs automatically on SRV-MGT01, reachable only from 10.0.100.0/24, default shell Windows PowerShell; support1 logs on
with a key from its profile, adm-ssh with a key in `administrators_authorized_keys` (Administrators + SYSTEM ACL). RDP is
enabled with NLA, firewall scoped to the management subnet, granted through Remote Desktop Users. Scripts:
[Enable-LabRemoteAccess.ps1](scripts/Enable-LabRemoteAccess.ps1) · [Test-LabRemoteAccess.ps1](scripts/Test-LabRemoteAccess.ps1).

## 13. Lessons Learned

- Windows Server 2025 ships OpenSSH server installed but disabled; on 2019/2022 it is a capability to add.
- Administrators' keys live in one machine-wide file whose ACL matters as much as its content.
- Use `domain\user@host` with ssh; quote or escape the backslash in some shells.
- NLA and Remote Desktop Users are the minimum RDP baseline; scope the firewall and never expose 3389 to the Internet.
- Event 1149 (network authentication) and 4624 type 10 (interactive remote logon) tell different parts of the RDP story.

> **ملاحظة:** مفاتيح المسؤولين لا تُقرأ من ملف المستخدم بل من `administrators_authorized_keys`، ويجب أن تكون صلاحياته لـ Administrators وSYSTEM فقط.

### References

- Get started with OpenSSH for Windows: <https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse>
- OpenSSH key management: <https://learn.microsoft.com/windows-server/administration/openssh/openssh_keymanagement>
- OpenSSH server configuration (DefaultShell, AllowGroups): <https://learn.microsoft.com/windows-server/administration/openssh/openssh_server_configuration>

## 14. Cleanup and Reset

1. SRV-MGT01: `Stop-Service sshd; Set-Service sshd -StartupType Disabled`; `Remove-Item C:\ProgramData\ssh\administrators_authorized_keys`; `Remove-ItemProperty HKLM:\SOFTWARE\OpenSSH -Name DefaultShell`.
2. SRV-MGT01: `Set-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server' fDenyTSConnections 1`; `Disable-NetFirewallRule -DisplayGroup 'Remote Desktop'`; `Remove-LocalGroupMember 'Remote Desktop Users' 'CORP\GG-Server-Support'`.
3. DC01: `Remove-ADGroupMember 'Domain Admins' adm-ssh -Confirm:$false`; remove `support1`, `adm-ssh` and `GG-Server-Support` if not reused in Labs 06-02-05/08.
4. CL01: delete `%USERPROFILE%\.ssh` of both test users. Or revert all VMs to the checkpoint taken before Task 1.
