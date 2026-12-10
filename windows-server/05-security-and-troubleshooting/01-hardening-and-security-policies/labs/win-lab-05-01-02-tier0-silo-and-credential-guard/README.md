# Lab 05-01-02 — Tier 0 Isolation: Authentication Policy Silo, Logon Restrictions and Credential Guard

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-01-02-tier0-silo-and-credential-guard` |
| Track / Module | Windows Server — [05-01 Hardening and Security Policies](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (recommended: Credential Guard needs VBS in the guest), VMware Workstation, GNS3 (silo part only) |
| Requirements | Windows Server 2025/2022 + Windows 11 Enterprise evaluations; Hyper-V Gen 2 VMs with Secure Boot and vTPM for Credential Guard; not CML-Free compatible |
| Exam mapping | AZ-802 — 6.1.c Credential Guard, 6.1.e OS security by GPO, 6.2.e restrict access to DCs, 6.2.g built-in admin groups, 6.2.i authentication methods |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Separate Tier 0 from Tier 1/2 with **Deny log on** user rights delivered by Group Policy.
- Clean the built-in operator groups and control privileged group membership by GPO.
- Enable Kerberos armoring and claims, then build an **authentication policy silo** so Tier 0 accounts can obtain a TGT only from DCs and the PAW — first in audit mode, then enforced.
- Enable **Credential Guard** and LSA protection on the PAW and a member server and prove they are running.
- Measure Tier 0 credential exposure before and after with a read-only report.

## 2. Scenario

After the baseline project of Lab 05-01, a penetration test at `corp.example.com` still reached Domain Admin in
two hours: a helpdesk technician had used his Domain Admin account to fix a laptop (CL01), and the attacker
dumped the cached credential from LSASS. The CISO asks for the *enterprise access model* in practice: Tier 0
accounts may only be used on domain controllers and a dedicated privileged access workstation (PAW01), lower
tiers must refuse Tier 0 logons, and credential theft from memory must be blocked on the PAW and servers.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS, PDC emulator, Tier 0 | Windows Server 2025 Datacenter (Desktop Experience); 2022 works | 2 / 4 GB | 1 |
| SRV01 | Tier 1 member server | Windows Server 2025 Standard (Gen 2, Secure Boot, vTPM) | 2 / 4 GB | 1 |
| PAW01 | Tier 0 privileged access workstation with RSAT | Windows 11 Enterprise 24H2 (Gen 2, Secure Boot, vTPM) | 2 / 4 GB | 1 |
| CL01 | Tier 2 user workstation | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch / VMware LAN segment | — | 1 |

Licences and images: Windows Server 2025/2022 evaluation (180 days) and Windows 11 Enterprise evaluation
(90 days) from the Microsoft Evaluation Center; RSAT is a Windows 11 *Optional feature* (free). Credential Guard
needs virtualization-based security inside the guest: on Hyper-V use Generation 2 VMs with Secure Boot and a
virtual TPM (`Set-VMKeyProtector -VMName PAW01 -NewLocalKeyProtector; Enable-VMTPM -VMName PAW01`) and check the
[Credential Guard requirements](https://learn.microsoft.com/windows/security/identity-protection/credential-guard/#hardware-and-software-requirements)
for your host. QEMU/GNS3 guests usually cannot run VBS — do Tasks 1–5 there and read Task 6. Windows images
are not shipped with Cisco CML, so the lab is not CML-Free compatible. Domain functional level must be
Windows Server 2012 R2 or higher.

## 4. Topology

```mermaid
flowchart LR
    subgraph T0["Tier 0 silo: Tier0-Silo"]
        DC01["DC01<br/>10.0.100.10/24<br/>AD DS, DNS, KDC"]
        PAW01["PAW01 (Win 11)<br/>10.0.100.51/24<br/>RSAT, Credential Guard"]
    end
    SRV01["SRV01 (Tier 1)<br/>10.0.100.20/24<br/>Credential Guard"]
    CL01["CL01 (Tier 2)<br/>10.0.100.50/24"]
    DC01 -- "Ethernet / port1" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    SRV01 -- "Ethernet / port2" --- SW
    PAW01 -- "Ethernet / port3" --- SW
    CL01 -- "Ethernet / port4" --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (reserved) | 127.0.0.1 | Domain controller, KDC |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Tier 1 server |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 | Tier 2 workstation |
| PAW01 | Ethernet | 10.0.100.51/24 | 10.0.100.1 | 10.0.100.10 | Tier 0 PAW |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, no router) | All nodes, untagged on the private vSwitch |

In production the PAW sits in its own management VLAN with firewall rules that only allow it to reach
Tier 0 management ports; one flat segment keeps the lab small.

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Get-LabTierExposureReport.ps1](scripts/Get-LabTierExposureReport.ps1) | PAW01 | Read-only: operator groups, Tier 0 silo/Protected Users status, Tier 0 logons on lower tiers |
| [scripts/New-LabTierZeroSilo.ps1](scripts/New-LabTierZeroSilo.ps1) | DC01 | Armoring GPOs, authentication policy, silo, silo membership (audit or enforce) |
| [scripts/Enable-LabCredentialGuard.ps1](scripts/Enable-LabCredentialGuard.ps1) | PAW01, SRV01 | VBS, Credential Guard (no UEFI lock) and LSA protection; `-Status` report |

Machine-readable topology: [lab.yaml](lab.yaml). Every script that changes state supports `-WhatIf`.

## 8. Implementation Steps

**Task 1 — Tier 0 objects and the "before" picture (DC01, then PAW01)**

```powershell
# DC01 - the password is typed at a secure prompt, never stored
New-ADOrganizationalUnit -Name Tier0 -Path 'DC=corp,DC=example,DC=com'
New-ADGroup -Name GG-Tier0-Admins -GroupScope Global -GroupCategory Security -Path 'OU=Tier0,DC=corp,DC=example,DC=com'
New-ADUser -Name adm0-alice -Path 'OU=Tier0,DC=corp,DC=example,DC=com' -Enabled $true `
    -AccountPassword (Read-Host -AsSecureString -Prompt 'Password for adm0-alice')
Add-ADGroupMember -Identity GG-Tier0-Admins -Members adm0-alice
Add-ADGroupMember -Identity 'Domain Admins' -Members adm0-alice
Add-ADGroupMember -Identity 'Server Operators' -Members helpdesk01     # simulated legacy finding
```

Sign in to CL01 once as `CORP\adm0-alice` (the bad habit you are going to stop), sign out, then on PAW01:

```powershell
.\Get-LabTierExposureReport.ps1 -ComputerName SRV01, CL01 | Format-Table -AutoSize
```

Expect `EXPOSED` for CL01 and `REVIEW` for *Server Operators*.

**Task 2 — Built-in groups and privileged membership by GPO (PAW01, GPMC)**

```powershell
Remove-ADGroupMember -Identity 'Server Operators' -Members helpdesk01 -Confirm:$false
```

Create GPO `SEC-T1T2-Admins` linked to `OU=Servers` and `OU=Workstations`. In *Computer Configuration >
Preferences > Control Panel Settings > Local Users and Groups* add an **Update** item for
`Administrators (built-in)` that adds `CORP\GG-Tier1-Admins` (servers) — Tier 0 groups are never added to
lower-tier local Administrators.

**Task 3 — Deny Tier 0 logons on lower tiers (PAW01, GPMC)**

Create GPO `SEC-DenyTier0-LowerTiers`, link it to `OU=Servers` and `OU=Workstations` (never to *Domain
Controllers*). In *Computer Configuration > Policies > Windows Settings > Security Settings > Local Policies >
User Rights Assignment* add `CORP\GG-Tier0-Admins`, `CORP\Domain Admins`, `CORP\Enterprise Admins` and
`CORP\Schema Admins` to:

| User right | Effect |
|---|---|
| Deny log on locally | No console logon |
| Deny log on through Remote Desktop Services | No RDP |
| Deny log on as a batch job | No scheduled tasks with Tier 0 credentials |
| Deny log on as a service | No services running as Tier 0 |

Do **not** add *Deny access to this computer from the network* for Domain Admins on servers in this lab:
it breaks PowerShell remoting management from the PAW. Run `gpupdate /force` on SRV01 and CL01 and try to sign
in to CL01 as `adm0-alice` — *The sign-in method you're trying to use isn't allowed*.

**Task 4 — Armoring, authentication policy and silo in AUDIT mode (DC01)**

```powershell
.\New-LabTierZeroSilo.ps1 -UserAccount adm0-alice -ComputerAccount DC01, PAW01 -WhatIf
.\New-LabTierZeroSilo.ps1 -UserAccount adm0-alice -ComputerAccount DC01, PAW01 -Verbose
gpupdate /force
```

Run `gpupdate /force` on PAW01, SRV01 and CL01 and **restart PAW01** (the client armoring setting and the
silo claim are read at computer logon). Then sign in to PAW01 as `adm0-alice` (allowed) and from SRV01 run
`runas /user:CORP\adm0-alice cmd` (would be blocked). On DC01 read the audit events:

```powershell
Get-WinEvent -LogName 'Microsoft-Windows-Authentication/AuthenticationPolicyFailures-DomainController' -MaxEvents 20 |
    Format-Table TimeCreated, Id, Message -Wrap
```

Audit mode logs what *would* fail; enforced mode logs the failure. See the event reference in
[Authentication policies and silos](https://learn.microsoft.com/windows-server/security/credentials-protection-and-management/authentication-policies-and-authentication-policy-silos).

**Task 5 — Enforce (DC01)** — only when the audit log shows nothing unexpected and a break-glass Domain Admin
**outside** the silo exists and has been tested:

```powershell
.\New-LabTierZeroSilo.ps1 -UserAccount adm0-alice -ComputerAccount DC01, PAW01 -Enforce -Verbose
```

**Task 6 — Credential Guard and LSA protection (PAW01 and SRV01, elevated)**

```powershell
.\Enable-LabCredentialGuard.ps1 -Status
.\Enable-LabCredentialGuard.ps1 -WhatIf
.\Enable-LabCredentialGuard.ps1
Restart-Computer
# after restart
.\Enable-LabCredentialGuard.ps1 -Status
```

`msinfo32` > *System Summary* also lists *Virtualization-based security Services Running: Credential Guard*.

**Task 7 — "After" report (PAW01)**

```powershell
klist purge
.\Get-LabTierExposureReport.ps1 -ComputerName SRV01, CL01 -Hours 1 | Format-Table -AutoSize
```

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `Get-ADAuthenticationPolicySilo -Identity Tier0-Silo \| fl Name,Enforce,Members` | DC01 | Silo enforced; members adm0-alice, DC01, PAW01 |
| `Get-ADUser adm0-alice -Properties AuthenticationPolicySilo` | PAW01 | Account is assigned to the silo |
| `klist` (as adm0-alice) | PAW01 | TGT *End Time* about 4 hours after *Start Time* (policy TGT lifetime) |
| `runas /user:CORP\adm0-alice cmd` | SRV01 | Fails: silo restricts where the TGT can be obtained |
| Interactive logon as adm0-alice | CL01 | Refused by *Deny log on locally* |
| `gpresult /scope computer /r` | SRV01 | `SEC-DenyTier0-LowerTiers`, `SEC-T0-Client-Armoring` applied |
| `.\Enable-LabCredentialGuard.ps1 -Status` | PAW01 | `VbsStatus 2`, `CredentialGuardRunning True`, `RunAsPPL 1` |
| `Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Wininit'; Id=12}` | PAW01 | LSASS started as a protected process |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Get-LabTierExposureReport.ps1 -ComputerName SRV01, CL01 | Format-Table -AutoSize

Check                Object              Finding
-----                ------              -------
BuiltInOperatorGroup Account Operators   OK - empty
BuiltInOperatorGroup Server Operators    REVIEW - helpdesk01
BuiltInOperatorGroup Print Operators     OK - empty
BuiltInOperatorGroup Backup Operators    OK - empty
Tier0Account         Administrator       Silo=NONE; ProtectedUsers=False; NotDelegated=False
Tier0Account         adm0-alice          Silo=NONE; ProtectedUsers=False; NotDelegated=False
Tier0Exposure        CL01\adm0-alice     EXPOSED - logon type 2 at 12/09/2026 09:41:12
```

After Task 7, `Server Operators` is empty, adm0-alice shows `Silo=Tier0-Silo`, and no `Tier0Exposure` rows
remain (the built-in Administrator stays outside the silo as the documented break-glass account).

```text
PS C:\Labs> .\Enable-LabCredentialGuard.ps1 -Status

ComputerName                : PAW01
VbsStatus                   : 2
CredentialGuardConfigured   : True
CredentialGuardRunning      : True
AvailableSecurityProperties : 1,2,3,5,7
LsaCfgFlags                 : 2
RunAsPPL                    : 1
```

```text
PS C:\> runas /user:CORP\adm0-alice cmd      # on SRV01, after enforcement
Enter the password for CORP\adm0-alice:
Attempting to start cmd as user "CORP\adm0-alice" ...
RUNAS ERROR: Unable to run - cmd
1327: Account restrictions are preventing this user from signing in. ...
```

## 11. Troubleshooting Scenarios

**Fault A — Tier 0 admin cannot sign in even on the PAW after enforcement**

- *Break it:* `Set-GPLink -Name SEC-T0-Client-Armoring -Target 'DC=corp,DC=example,DC=com' -LinkEnabled No`, then on PAW01 `gpupdate /force` and restart.
- *Symptoms:* adm0-alice gets *Account restrictions are preventing this user from signing in* on PAW01; DC01 logs failures in *AuthenticationPolicyFailures-DomainController*.
- *Diagnose:* on PAW01 `reg query HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters /v EnableCbacAndArmor`; `gpresult /scope computer /r`; on DC01 read the failure event — the device claim is missing.
- *Root cause:* the `UserAllowedToAuthenticateFrom` condition is evaluated against the **device's** silo claim, which is only sent in an armored (FAST) request. Without client armoring support the KDC cannot see that PAW01 is in the silo.
- *Fix:* re-enable the link, `gpupdate /force`, restart PAW01. Use the break-glass account if no Tier 0 admin can sign in.

**Fault B — PAW added later is not trusted**

- *Break it:* build a second PAW or remove PAW01 from the silo: `Revoke-ADAuthenticationPolicySiloAccess -Identity Tier0-Silo -Account (Get-ADComputer PAW01) -Confirm:$false`.
- *Symptoms:* same logon failure as Fault A, but armoring is enabled.
- *Diagnose:* `Get-ADComputer PAW01 -Properties AuthenticationPolicySilo`; `Get-ADAuthenticationPolicySilo Tier0-Silo | Select-Object -ExpandProperty Members`.
- *Root cause:* a silo needs both steps for each member: *granted access* (Members list) **and** *assigned* (`msDS-AssignedAuthNPolicySilo`). One without the other does not issue the claim.
- *Fix:* re-run `New-LabTierZeroSilo.ps1 -UserAccount adm0-alice -ComputerAccount DC01, PAW01 -Enforce`, restart PAW01.

**Fault C — Credential Guard configured but not running**

- *Break it:* on the Hyper-V host shut down SRV01 and `Disable-VMTPM -VMName SRV01; Set-VMFirmware -VMName SRV01 -EnableSecureBoot Off`, start it.
- *Symptoms:* `Enable-LabCredentialGuard.ps1 -Status` shows `CredentialGuardConfigured True`, `CredentialGuardRunning False`, `VbsStatus 1`.
- *Diagnose:* `AvailableSecurityProperties` lacks `2` (Secure Boot); `msinfo32` shows VBS *Enabled but not running*; `Get-VMFirmware -VMName SRV01`, `Get-VMSecurity -VMName SRV01` on the host.
- *Root cause:* VBS prerequisites missing (Secure Boot required by `RequirePlatformSecurityFeatures = 1`).
- *Fix:* `Set-VMFirmware -VMName SRV01 -EnableSecureBoot On -SecureBootTemplate MicrosoftWindows; Enable-VMTPM -VMName SRV01`, start the VM, check `-Status` again.

**Fault D — Administrators locked out of servers by Deny log on**

- *Break it:* add `CORP\GG-Tier1-Admins` to *Deny log on through Remote Desktop Services* in `SEC-DenyTier0-LowerTiers`.
- *Symptoms:* Tier 1 admins can no longer RDP to SRV01.
- *Diagnose:* on SRV01 `secedit /export /areas USER_RIGHTS /cfg C:\Temp\ur.inf` and look at `SeDenyRemoteInteractiveLogonRight`; `gpresult /h C:\Temp\gp.html` names the winning GPO.
- *Fix:* remove the group from the GPO from PAW01, `gpupdate /force`. Deny rights always win over Allow rights.

## 12. Final Solution

Tier 0 accounts (`GG-Tier0-Admins`, Domain/Enterprise/Schema Admins) are denied interactive, RDP, batch and
service logons on `OU=Servers` and `OU=Workstations`; built-in operator groups are empty and local Administrators
are managed by GPP. Domain controllers support claims and armoring (`SEC-T0-KDC-Armoring`), all clients request
armoring (`SEC-T0-Client-Armoring`), and the enforced `Tier0-Silo` with `Tier0-AuthPolicy` (TGT 240 minutes, only
from silo devices) contains adm0-alice, DC01 and PAW01. PAW01 and SRV01 run Credential Guard and LSA protection.
The built-in Administrator remains outside the silo as a monitored break-glass account.
Scripts: [New-LabTierZeroSilo.ps1](scripts/New-LabTierZeroSilo.ps1) ·
[Enable-LabCredentialGuard.ps1](scripts/Enable-LabCredentialGuard.ps1) ·
[Get-LabTierExposureReport.ps1](scripts/Get-LabTierExposureReport.ps1).

## 13. Lessons Learned

- Deny-logon user rights stop *casual* exposure; silos stop a stolen Tier 0 password from being used anywhere but Tier 0 devices. Use both.
- Always roll out silos in audit mode, read *AuthenticationPolicyFailures-DomainController*, then enforce — and test the break-glass account first.
- Silos depend on Kerberos armoring: KDC support on DCs, client support on every device that must present a device claim.
- Credential Guard protects derived credentials on PAWs and servers, not the AD database on DCs; DCs are protected by isolation.
- Built-in operator groups are hidden Tier 0 paths (Server Operators can log on to DCs and manage services); keep them empty.

> **ملاحظة:** طبّق الـ Silo في وضع التدقيق (Audit) أولًا، واحتفظ دائمًا بحساب طوارئ (break-glass) خارج الـ Silo ومُختبَر قبل التفعيل الإلزامي.

## 14. Cleanup and Reset

Lab 05-01-03 starts from DC01 and SRV01 with the Lab 05-01 baseline. If you continue, the silo can stay, but
**switch it back to audit mode** so later labs are not blocked.

**Option A — revert checkpoints** (Hyper-V host): restore `pre-05-01-02` on DC01, SRV01, PAW01 and CL01 together.

**Option B — remove what the lab created (DC01, break-glass Domain Admin).**

```powershell
Set-ADUser -Identity adm0-alice -AuthenticationPolicySilo $null
Get-ADComputer -Filter "Name -eq 'DC01' -or Name -eq 'PAW01'" | Set-ADComputer -AuthenticationPolicySilo $null
Set-ADAuthenticationPolicySilo -Identity Tier0-Silo -ProtectedFromAccidentalDeletion $false
Remove-ADAuthenticationPolicySilo -Identity Tier0-Silo -Confirm:$false
Set-ADAuthenticationPolicy -Identity Tier0-AuthPolicy -ProtectedFromAccidentalDeletion $false
Remove-ADAuthenticationPolicy -Identity Tier0-AuthPolicy -Confirm:$false
'SEC-T0-KDC-Armoring', 'SEC-T0-Client-Armoring', 'SEC-DenyTier0-LowerTiers', 'SEC-T1T2-Admins' |
    ForEach-Object { Remove-GPO -Name $_ -WhatIf }      # repeat without -WhatIf
Remove-ADGroupMember -Identity 'Domain Admins' -Members adm0-alice -Confirm:$false
```

On PAW01 and SRV01 remove Credential Guard (possible because the lab used *without UEFI lock*):
`Remove-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Control\Lsa -Name LsaCfgFlags, RunAsPPL` and
`Remove-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard -Name EnableVirtualizationBasedSecurity, RequirePlatformSecurityFeatures`, then restart.
Run `gpupdate /force` everywhere and `klist purge` on PAW01.

**Option C — tear down.** Delete the VMs or the GNS3 project (`python3 tools/gns3_lab.py` rebuilds it from lab.yaml).
