# Lab 06-02-05 — SSH over Azure Arc and RDP Hardening: Key-Only sshd, PowerShell Remoting over SSH, WAC in the Portal, NLA by GPO and Remote Credential Guard

**Scope:** Modern — Windows Server 2025, Windows 11, Azure Arc; maps to AZ-802 2.1.c, 2.1.d and 2.1.a (portal part).

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-05-ssh-over-arc-and-rdp-hardening` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | Hyper-V or VirtualBox (DC01, SRV-ARC01, CL01) + Microsoft Azure (learner subscription) |
| Requirements | Lab 06-02-02 done, SRV-ARC01 domain-joined and Arc-enabled (agent 1.31+), Azure CLI with `ssh` extension, PowerShell 7 MSI; not CML-Free compatible |
| Exam mapping | AZ-802 2.1.c remote SSH · 2.1.d remote desktop access · 2.1.a WAC in the Azure portal |
| Validation status | Static review — not executed in Azure or on a hypervisor |

> **Cost.** SSH over Arc and the Windows Admin Center extension carry no separate charge at the time of writing; Arc
> management features you may have left enabled from earlier labs can. Remove the resource group in section 14.

## 1. Objective

- Harden sshd safely (backup, `sshd -t`, rollback): **key-only**, **AllowGroups** with lower-case `domain\group`, verbose logging.
- Add the **PowerShell 7 SSH subsystem** and use `Enter-PSSession -HostName … -SSHTransport`.
- Reach the server with **`az ssh arc`** through the Arc agent — no inbound port from outside — and block it locally with `azcmagent config`.
- Open **Windows Admin Center from the Azure portal** with *Reader* + *Windows Admin Center Administrator Login*.
- Enforce RDP **NLA, TLS, encryption and session limits by GPO**, control **user rights**, and use **Remote Credential Guard**.

## 2. Scenario

Administrators on call must reach SRV-ARC01 from home without a VPN. Security accepts SSH and WAC only through Azure Arc
(Entra sign-in + Azure RBAC + audit in the activity log) and requires that RDP inside the LAN never sends reusable
credentials to the server.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS, GPOs | Windows Server 2025 (Lab 02-01) | 2 / 4 GB | 1 |
| SRV-ARC01 | Target (sshd, RDP, WAC extension), Arc-enabled, in `OU=Servers,OU=Corp` | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| CL01 | Admin workstation (Azure CLI, PowerShell 7, mstsc) | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| Azure | `rg-lab-arc` with SRV-ARC01 | Learner subscription | — | 1 |

Groups (DC01): `GG-SSH-Admins` (adm-ssh), `GG-Server-Support` (support1) from Lab 06-02-02.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 10.0.100.50<br/>ssh · pwsh · az ssh arc · mstsc /remoteGuard"]
    SRV["SRV-ARC01 10.0.100.31<br/>sshd key-only · RDP NLA · WAC ext."]
    DC01["DC01 10.0.100.10<br/>GPO S-RDP-Hardening"]
    CL01 -- "LAN: TCP 22 / 3389" --> SRV
    DC01 --- SRV
    SRV -- "agent outbound 443" --> HC["Azure hybrid connectivity"]
    HOME["Admin at home<br/>Cloud Shell / az CLI / portal"] -- "HTTPS + Entra ID + RBAC" --> HC
    HC -. "reverse tunnel → localhost:22 / WAC" .-> SRV
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-ARC01 | Ethernet | 10.0.100.31/24 | 10.0.100.1 (NAT) | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 (NAT) | 10.0.100.10 |

DC01 forwards external names to the host's resolver so the Arc agent can resolve Azure endpoints.

## 6. VLAN Table

Not applicable — single lab segment with NAT.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Set-LabSshHardening.ps1](scripts/Set-LabSshHardening.ps1) | SRV-ARC01 | Hardened `sshd_config` with backup, `sshd -t`, rollback, `-Restore` |
| [scripts/enable-ssh-over-arc.sh](scripts/enable-ssh-over-arc.sh) | Cloud Shell / WSL / Git Bash | Provider, connectivity endpoint, SSH service config, `az ssh arc` |
| [scripts/New-LabRdpHardeningGpo.ps1](scripts/New-LabRdpHardeningGpo.ps1) | DC01 | GPO S-RDP-Hardening (NLA, TLS, encryption, limits, DisableRestrictedAdmin=0) |

## 8. Implementation Steps

**Task 1 — Harden sshd (SRV-ARC01, keep the VM console open)**

```powershell
New-ADGroup GG-SSH-Admins -GroupScope Global -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'   # on DC01
Add-ADGroupMember GG-SSH-Admins adm-ssh                                                            # on DC01
# SRV-ARC01: install PowerShell 7 (MSI) first, then
.\Set-LabSshHardening.ps1 -WhatIf
.\Set-LabSshHardening.ps1
```

From CL01: key logon as support1 and adm-ssh works; `ssh -o PreferredAuthentications=password corp\support1@SRV-ARC01`
is refused; a domain user outside both groups is refused even with a valid key. Read *OpenSSH/Operational* for the refusal reason.

**Task 2 — PowerShell remoting over SSH (CL01, PowerShell 7)**

```powershell
Enter-PSSession -HostName SRV-ARC01.corp.example.com -UserName 'corp\adm-ssh' -SSHTransport
$PSVersionTable.PSVersion; whoami; exit
Invoke-Command -HostName SRV-ARC01.corp.example.com -UserName 'corp\adm-ssh' -ScriptBlock { Get-Service sshd }
```

Note: JEA session configurations do not apply over SSH; this is a full-language session for an administrator.

**Task 3 — SSH over Azure Arc**

```bash
./enable-ssh-over-arc.sh rg-lab-arc SRV-ARC01 'corp\adm-ssh'
```

Then block the LAN path to prove the tunnel does not need it: on SRV-ARC01 set
`Set-NetFirewallRule -Name OpenSSH-Server-In-TCP -RemoteAddress 127.0.0.1` — `az ssh arc` still works (the agent connects to
`localhost:22`), LAN ssh from CL01 now fails. Restore the rule to `10.0.100.0/24` afterwards. The Azure activity log of the
machine shows the connectivity calls with your identity.

**Task 4 — Windows Admin Center in the Azure portal**

1. Portal → SRV-ARC01 → *Windows Admin Center* → **Install** (port 6516 default). Wait for the `AdminCenter` extension to report *Succeeded*.
2. Grant a second account (or yourself) only what is needed:

```powershell
$m = Get-AzConnectedMachine -ResourceGroupName rg-lab-arc -Name SRV-ARC01
New-AzRoleAssignment -SignInName helpdesk@corp.example.com -RoleDefinitionName 'Reader' -Scope $m.Id
New-AzRoleAssignment -SignInName helpdesk@corp.example.com -RoleDefinitionName 'Windows Admin Center Administrator Login' -Scope $m.Id
```

3. Sign in as that account → *Connect*. Compare: *Reader* alone shows the resource but cannot open WAC.

**Task 5 — RDP hardening by GPO (DC01)**

```powershell
.\New-LabRdpHardeningGpo.ps1
```

In the GPMC editor of `S-RDP-Hardening` add the user rights: *Computer Configuration → Policies → Windows Settings → Security
Settings → Local Policies → User Rights Assignment*: **Allow log on through Remote Desktop Services** = `Administrators`,
`CORP\GG-Server-Support`; **Deny log on through Remote Desktop Services** = `CORP\GG-Tier0-Admins` (create the group; Tier 0
accounts never log on to member servers). On SRV-ARC01 `gpupdate /force` and `gpresult /scope computer /h C:\Temp\rdp.html`.

**Task 6 — Remote Credential Guard (CL01)**

```powershell
mstsc /remoteGuard /v:SRV-ARC01.corp.example.com
# in the session:
klist          # tickets are requested through the client
dir \\DC01\SYSVOL   # works as you (Kerberos redirected)
```

Repeat with `mstsc /restrictedAdmin` as adm-ssh: `dir \\DC01\SYSVOL` now runs as `SRV-ARC01$`. Optional: enforce on CL01 with
GPO *System → Credentials Delegation → Restrict delegation of credentials to remote servers* (*Require Remote Credential Guard*).

**Task 7 — Fault injection (partner)**

| # | Injected fault |
|---|---|
| F1 | `AllowGroups` changed by hand to `CORP\GG-SSH-Admins` (upper case) and sshd restarted |
| F2 | On SRV-ARC01: `azcmagent config set incomingconnections.enabled false` |
| F3 | Learner is told to use `mstsc /remoteGuard /v:10.0.100.31` |
| F4 | The *Windows Admin Center Administrator Login* assignment removed from helpdesk |

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | Password SSH refused for everyone; key logon works only for members of the two groups | 3 test logons + OpenSSH/Operational |
| S2 | `Enter-PSSession -SSHTransport` returns PowerShell 7.x | `$PSVersionTable` |
| S3 | `az ssh arc` succeeds while LAN port 22 is restricted to 127.0.0.1 | Session + firewall rule |
| S4 | helpdesk opens WAC from the portal with Reader + WAC login only | Role list on the machine |
| S5 | `gpresult` shows S-RDP-Hardening; RDP from a client without NLA support is refused | `gpresult`, test with NLA disabled client setting |
| S6 | Remote Credential Guard session reaches SYSVOL as the user; no RCG by IP | `klist`, `whoami`, F3 explanation |

## 9. Verification

| Command | Expected |
|---|---|
| `sshd -T \| findstr /i "passwordauthentication allowgroups"` (elevated, SRV-ARC01) | `passwordauthentication no`, `allowgroups corp\gg-ssh-admins corp\gg-server-support` |
| `azcmagent config list` | `incomingconnections.enabled` true (or unset) |
| `Get-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc -MachineName SRV-ARC01` | `AdminCenter Succeeded` |
| `Get-AzRoleAssignment -Scope <machine id>` | Reader + Windows Admin Center Administrator Login for helpdesk |
| `Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'` | Values from the GPO |
| `Get-ItemProperty HKLM:\System\CurrentControlSet\Control\Lsa DisableRestrictedAdmin` | 0 |

## 10. Expected Output

Representative `Set-LabSshHardening.ps1` tail:

```text
Applied. Backup: C:\ProgramData\ssh\sshd_config.bak-20270104103015
PubkeyAuthentication yes
PasswordAuthentication no
AllowGroups corp\gg-ssh-admins corp\gg-server-support
LogLevel VERBOSE
Subsystem powershell c:/progra~1/powershell/7/pwsh.exe -sshs -nologo
Match Group administrators
```

Representative `az ssh arc` start (wording varies by CLI version): the CLI reports that it is connecting through the
Arc relay, then the Windows PowerShell or cmd prompt of SRV-ARC01 appears as `corp\adm-ssh`.

## 11. Troubleshooting Scenarios

Answer key for Task 7.

<details><summary>F1 — Everybody refused after a "harmless" edit</summary>

- *Evidence:* key is offered and accepted, then the logon is refused; OpenSSH/Operational shows the user is not in any allowed group (VERBOSE).
- *Root cause:* group names in `AllowGroups`/`DenyGroups` must be lower case on Windows.
- *Fix:* `Set-LabSshHardening.ps1` (writes lower case) or edit, `sshd -t`, `Restart-Service sshd`. Always keep a second session open.

</details>

<details><summary>F2 — `az ssh arc` refused, LAN SSH fine</summary>

- *Evidence:* the CLI reports that the connection was refused by the agent / incoming connections disabled; `azcmagent config list` shows `incomingconnections.enabled false`.
- *Root cause:* local agent setting overrides anything configured in Azure.
- *Fix:* `azcmagent config set incomingconnections.enabled true` (only if policy allows it); optionally `incomingconnections.ports 22`.

</details>

<details><summary>F3 — Remote Credential Guard fails by IP address</summary>

- *Evidence:* connection by IP fails or falls back depending on client policy; by FQDN it works.
- *Root cause:* Remote Credential Guard and Restricted Admin need Kerberos to the target, which needs the host name (SPN), not an IP.
- *Fix:* connect by FQDN.

</details>

<details><summary>F4 — WAC in the portal: access denied</summary>

- *Evidence:* the resource is visible (Reader) but *Connect* fails with a permission message.
- *Root cause:* WAC login needs the dedicated role; Reader only covers the Azure resource view.
- *Fix:* reassign *Windows Admin Center Administrator Login* on the machine (or RG). Assignments at management group scope are not supported for this role.

</details>

## 12. Final Solution

sshd on SRV-ARC01 accepts keys only, for `corp\gg-ssh-admins` and `corp\gg-server-support`, logs verbosely and offers the
PowerShell 7 subsystem; on-call staff use `az ssh arc` and WAC from the portal through Arc with Entra ID and RBAC, no inbound
port. RDP is governed by `S-RDP-Hardening` (NLA, TLS, high encryption, limits, explicit allow/deny rights) and administrators
connect with Remote Credential Guard by FQDN.

## 13. Lessons Learned

- Change sshd like a firewall: backup, test (`sshd -t`), keep a session open, roll back automatically.
- Arc turns "remote access from anywhere" into an identity problem (Entra + RBAC) instead of a port-forwarding problem — and the server owner keeps a local veto (`incomingconnections`).
- Managing the Azure resource and logging on to the OS are separate permissions.
- NLA, TLS and user rights are the RDP baseline; Remote Credential Guard protects the credentials of the admin who connects.

> **ملاحظة:** عبر Arc لا يُفتح أي منفذ وارد؛ الصلاحية تأتي من Entra ID وAzure RBAC، ويبقى لمسؤول الخادم حق المنع محلياً.

### References

- SSH access to Azure Arc-enabled servers: <https://learn.microsoft.com/azure/azure-arc/servers/ssh-arc-overview>
- PowerShell remoting over SSH: <https://learn.microsoft.com/powershell/scripting/security/remoting/ssh-remoting-in-powershell>
- Manage Arc-enabled servers with Windows Admin Center in Azure: <https://learn.microsoft.com/windows-server/manage/windows-admin-center/azure/manage-arc-hybrid-machines>
- Remote Credential Guard: <https://learn.microsoft.com/windows/security/identity-protection/remote-credential-guard>

## 14. Cleanup and Reset

1. SRV-ARC01: `.\Set-LabSshHardening.ps1 -Restore`; reset the firewall rule scope to `10.0.100.0/24`; `azcmagent config clear incomingconnections.enabled`.
2. Azure: remove the WAC extension (`Remove-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc -MachineName SRV-ARC01 -Name AdminCenter`) and the two role assignments of helpdesk; delete the connectivity endpoint with `az rest --method delete` on the `endpoints/default` URI from the script.
3. DC01: `Remove-GPO S-RDP-Hardening`; remove `GG-SSH-Admins` and `GG-Tier0-Admins` if not reused in Lab 06-02-08.
4. If this is your last Arc lab: `azcmagent disconnect` and `Remove-AzResourceGroup -Name rg-lab-arc -Force`. Or revert all VMs to the pre-lab checkpoint after the Azure cleanup.
