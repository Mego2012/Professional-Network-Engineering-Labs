# Module 05-01 — Hardening and Security Policies

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area *Secure Windows Server on-premises and hybrid infrastructures* (inherited from AZ-801; confirm on the official AZ-802 study guide); Legacy MCSA mapping: 70-742/70-740 (security topics were deepened in the retired 70-744).

> **Legacy vs modern.** Content marked **[Legacy]** describes techniques that appeared in the
> retired MCSA exams and still exist in older estates (for example legacy Microsoft LAPS with the
> `AdmPwd` schema extension). Content marked **[Modern]** is what you should deploy on Windows
> Server 2022/2025 today (Windows LAPS, Credential Guard by default, SMB signing required by default
> on Windows Server 2025, WDAC).

## Learning Objectives

After this module you can:

- Explain why a hardened baseline matters and compare the Microsoft Security Baselines, CIS Benchmarks and DISA STIGs.
- Use the Microsoft Security Compliance Toolkit (SCT) — Policy Analyzer and LGPO — to compare, import and audit baselines.
- Deploy **Windows LAPS** (native, Windows Server 2019 April 2023 update and later) to AD DS, rotate and retrieve passwords, and migrate away from legacy LAPS.
- Describe the **enterprise access model** (successor of the tiered administration model), Tier 0/1/2 separation and Privileged Access Workstations (PAWs).
- Enable and verify **Credential Guard**, LSA protection (RunAsPPL) and explain what they protect against.
- Disable SMBv1, require SMB signing and encryption, and phase in NTLM restrictions using audit mode first.
- Explain AppLocker versus Windows Defender Application Control (WDAC, now *App Control for Business*).
- Audit local Administrators group membership across servers and remediate drift with Group Policy.

## Exam Mapping

| Track | Exam | Objective area | Coverage in this module |
|---|---|---|---|
| **Modern** | AZ-802 (Windows Server Administrator Associate) | Secure Windows Server operating system; secure a hybrid AD infrastructure; manage privileged access | Baselines, Windows LAPS, Credential Guard, SMB hardening, WDAC overview, tiering |
| **Legacy** | 70-742 Identity with Windows Server 2016 | Implement Group Policy; manage AD DS security | GPO-based baselines, restricted groups |
| **Legacy** | 70-740 Installation, Storage and Compute | Configure Windows Server security features | SMBv1 removal, Server Core attack surface |
| **Legacy (related)** | 70-744 Securing Windows Server 2016 | Privileged access, JEA, LAPS, Credential Guard, AppLocker | Historical depth for the same topics |

Blueprints change: confirm on the official Microsoft Learn exam page before you study.

## Key Concepts

### 1. Security baselines

A **baseline** is a documented, versioned set of configuration settings that every server of a
given role must meet. Three sources dominate:

| Source | Publisher | Format | Notes |
|---|---|---|---|
| Microsoft Security Baselines | Microsoft (part of SCT) | GPO backups, `.PolicyRules`, reports | Free; released per OS/feature update; tuned for compatibility |
| CIS Benchmarks | Center for Internet Security | PDF + Build Kits (GPO) | Level 1 (broadly safe) / Level 2 (high security) |
| DISA STIG | US DoD | SCAP/XCCDF, GPO packages | Very strict; common in government |

Microsoft also ships **OSConfig**-based security baselines for Windows Server 2025 that apply and
enforce settings with drift control (`Set-OSConfigDesiredConfiguration`). For AD-joined servers,
GPO remains the most common delivery mechanism.

### 2. Microsoft Security Compliance Toolkit (SCT)

| Tool | Purpose |
|---|---|
| **Policy Analyzer** | Compares GPOs, local policy and baselines; highlights conflicts and differences; exports to Excel |
| **LGPO.exe** | Imports/exports local policy (`/g` GPO backup, `/b` backup, `/parse`) — useful on workgroup servers and in images |
| **SetObjectSecurity / baseline scripts** | Ship with each baseline (`Baseline-ADImport.ps1`, `Baseline-LocalInstall.ps1`) |

Workflow: download the baseline → import GPO backups into AD (`Import-GPO`) → link to a **test OU**
→ compare with Policy Analyzer → pilot → link to production OUs by tier and role.

### 3. Windows LAPS

Every Windows machine has a built-in local Administrator. If all servers share one password, one
compromise gives lateral movement everywhere ("pass-the-hash"). LAPS sets a **unique, random,
automatically rotated** password per machine and stores it in AD DS (or Microsoft Entra ID).

| Feature | Legacy Microsoft LAPS **[Legacy]** | Windows LAPS **[Modern]** |
|---|---|---|
| Delivery | MSI + CSE on every host | Built into Windows (Server 2019+ with April 2023 update, 2022, 2025) |
| Schema | `ms-Mcs-AdmPwd`, `ms-Mcs-AdmPwdExpirationTime` | `msLAPS-Password`, `msLAPS-EncryptedPassword`, `msLAPS-PasswordExpirationTime`, `msLAPS-EncryptedDSRMPassword` |
| Encryption in AD | No (ACL protection only) | Yes (requires domain functional level 2016) |
| Password history | No | Yes (encrypted mode) |
| DSRM password backup | No | Yes (on DCs) |
| PowerShell module | `AdmPwd.PS` | `LAPS` (`Get-LapsADPassword`, `Reset-LapsPassword`) |
| Post-authentication actions | No | Reset password / log off / reboot after use |
| Windows Server 2025 | — | Automatic account management, passphrases, image-rollback detection |

Deployment outline: `Update-LapsADSchema` → `Set-LapsADComputerSelfPermission -Identity <OU>` →
GPO *Computer Configuration > Administrative Templates > System > LAPS* (backup directory, password
complexity/length/age, encryption, authorized decryptors) → `Invoke-LapsPolicyProcessing` →
`Get-LapsADPassword -Identity SRV01 -AsPlainText` (only for authorized readers).

### 4. Enterprise access model and tiering

The classic **tiered administration model** separates credentials by the value of what they control:

```mermaid
flowchart TB
    subgraph T0["Tier 0 — Identity control plane"]
        DC["Domain controllers<br/>AD CS, Entra Connect, ADFS"]
        T0A["Tier 0 admin accounts<br/>(adm0-*)"]
        PAW0["Tier 0 PAW"]
    end
    subgraph T1["Tier 1 — Servers and applications"]
        SRV["Member servers<br/>SQL, file, web"]
        T1A["Tier 1 admin accounts<br/>(adm1-*)"]
    end
    subgraph T2["Tier 2 — User devices"]
        WS["Workstations / VDI"]
        T2A["Helpdesk accounts<br/>(adm2-*)"]
    end
    PAW0 --> DC
    T0A -- "logon allowed" --> DC
    T1A -- "logon allowed" --> SRV
    T2A -- "logon allowed" --> WS
    T1A -. "DENY logon (GPO user rights)" .-> DC
    T0A -. "DENY logon — never expose T0 creds" .-> WS
```

Rules: credentials of a higher tier must **never** be typed on a lower-tier host (control flows
down, exposure must not flow up). Enforce with GPO user rights
*Deny log on locally / through Remote Desktop Services / as a batch job / as a service* and with
**Authentication Policies and Silos** (Kerberos armoring, DFL 2012 R2+). Microsoft's current
**enterprise access model** extends tiering into *control plane, management plane, data/workload
plane, user access and app access* to cover cloud and hybrid.

A **PAW** is a hardened, dedicated device used only for administration: no email, no web browsing,
Credential Guard on, application allow-listing, outbound traffic restricted to management targets.

### 5. Credential theft mitigations

| Control | Protects against | How to enable | Verify |
|---|---|---|---|
| **Credential Guard** | Pass-the-hash / ticket theft from LSASS memory (secrets isolated in VBS `LSAIso`) | Default on for eligible Windows 11 22H2+/Server 2025 domain members; GPO *Device Guard > Turn On Virtualization Based Security* | `msinfo32` (*Credential Guard: Running*); `Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard` |
| **LSA protection** (RunAsPPL) | Non-protected processes reading LSASS | `HKLM\SYSTEM\CurrentControlSet\Control\Lsa\RunAsPPL = 1` (or 2 for UEFI-lock-less) | Event 12 in System log (`Wininit`) |
| **Protected Users** group | NTLM, DES/RC4, unconstrained delegation, cached credentials for members | Add Tier 0 accounts | See [Module 05-02](../02-authentication-and-kerberos/README.md) |
| **Restricted Admin / Remote Credential Guard** | Credentials left on RDP targets | `mstsc /remoteGuard` | Event 4624 logon type 10 vs 9 |

Credential Guard is **not supported on domain controllers** (it brings no benefit to the NTDS
database process and can break some auth packages); protect DCs with physical/virtual isolation and
Tier 0 discipline instead.

### 6. SMB hardening

| Setting | Recommendation | PowerShell |
|---|---|---|
| SMBv1 | Remove (absent by default since Server 2019) | `Uninstall-WindowsFeature FS-SMB1`; `Set-SmbServerConfiguration -EnableSMB1Protocol $false` |
| SMB signing | **Required** on server and client (default on Server 2025 for all connections) | `Set-SmbServerConfiguration -RequireSecuritySignature $true`; `Set-SmbClientConfiguration -RequireSecuritySignature $true` |
| SMB encryption | Per share for sensitive data or server-wide | `Set-SmbShare -Name Finance -EncryptData $true` |
| Guest / insecure guest logons | Disabled | `Set-SmbClientConfiguration -EnableInsecureGuestLogons $false` |
| NTLM over SMB (2025) | Block NTLM for outbound SMB where possible | `Set-SmbClientConfiguration -BlockNTLM $true` |

Signing defeats NTLM relay to SMB; the CPU cost on modern hardware is small, but measure on large
file servers.

### 7. NTLM restriction roadmap

NTLM cannot be removed in one step. Use the **audit → restrict → block** sequence with the GPO
settings under *Security Options > Network security: Restrict NTLM*:

1. *Audit NTLM authentication in this domain* = **Enable all** (on DCs) and *Audit incoming NTLM
   traffic* = **Enable auditing for all accounts** (on servers).
2. Collect events from `Microsoft-Windows-NTLM/Operational` (IDs 8001–8004) for 30+ days.
3. Fix applications (SPNs, use FQDNs instead of IP addresses, enable Kerberos).
4. Add exceptions (*Add server exceptions in this domain*), then set *Restrict NTLM: NTLM
   authentication in this domain* to **Deny all** for chosen scopes.
5. Always set *LAN Manager authentication level* to **Send NTLMv2 response only. Refuse LM & NTLM** (level 5).

### 8. Application control

| | AppLocker | WDAC / App Control for Business |
|---|---|---|
| Enforcement point | User mode (AppID service) | Kernel (code integrity) + user mode |
| Scope | Per user/group | Per device |
| Rules | Path, publisher, hash | Signer, hash, file attributes, Managed Installer, ISG |
| Security boundary | No (defense in depth) | Yes — Microsoft services it as a security feature |
| Recommendation | Use for per-user exceptions on top of WDAC | Primary allow-listing on servers and PAWs |

Start any policy in **audit mode**, review events (AppLocker: `Microsoft-Windows-AppLocker/*`; WDAC:
`Microsoft-Windows-CodeIntegrity/Operational` 3076 audit / 3077 block), then enforce.

### 9. Local administrator hygiene

Local Administrators membership drifts over time ("just for the install"). Control it with:

- GPO **Restricted Groups** **[Legacy]** — replaces the whole membership (can remove legitimate entries).
- GPO **Preferences > Local Users and Groups** with *Update* action **[Modern]** — add/remove specific members, item-level targeting.
- Domain groups per server or per role (`SRV01-LocalAdmins`) following AGDLP (see [Module 02-02](../../02-active-directory/02-ous-users-and-groups/README.md)).
- Regular audits with `Get-LocalGroupMember -Group Administrators` remotely (lab 05-01 script).

## Configuration Reference

```powershell
# --- Baseline import (SCT) ---------------------------------------------------
Import-GPO -BackupGpoName 'MSFT Windows Server 2022 - Member Server' `
    -Path 'C:\SCT\Windows Server 2022 Security Baseline\GPOs' `
    -TargetName 'SEC-Baseline-MemberServer' -CreateIfNeeded
New-GPLink -Name 'SEC-Baseline-MemberServer' -Target 'OU=Pilot,OU=Servers,DC=corp,DC=example,DC=com'

# --- Windows LAPS -----------------------------------------------------------
Update-LapsADSchema -Verbose
Set-LapsADComputerSelfPermission -Identity 'OU=Servers,DC=corp,DC=example,DC=com'
Set-LapsADReadPasswordPermission -Identity 'OU=Servers,DC=corp,DC=example,DC=com' -AllowedPrincipals 'CORP\GG-Tier1-Admins'
Invoke-LapsPolicyProcessing                       # on the managed server
Get-LapsADPassword -Identity SRV01 -AsPlainText    # authorized readers only
Reset-LapsPassword                                 # force rotation locally

# --- SMB ------------------------------------------------------------------------
Set-SmbServerConfiguration -EnableSMB1Protocol $false -RequireSecuritySignature $true -Confirm:$false
Set-SmbClientConfiguration -RequireSecuritySignature $true -EnableInsecureGuestLogons $false -Confirm:$false

# --- LSA protection --------------------------------------------------------
New-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RunAsPPL -Value 1 -PropertyType DWord -Force

# --- NTLM level 5 via registry (prefer GPO) --------------------------------
Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name LmCompatibilityLevel -Value 5
```

LGPO on a workgroup server:

```text
LGPO.exe /g "C:\SCT\Windows Server 2022 Security Baseline\GPOs\{GUID}"
LGPO.exe /b C:\Backup\LocalPolicy
```

## Verification Commands

| Command | What it proves |
|---|---|
| `gpresult /h C:\Temp\rsop.html` / `gpresult /r /scope computer` | Baseline GPOs are applied and win precedence |
| `Get-SmbServerConfiguration \| Select-Object EnableSMB1Protocol,RequireSecuritySignature,EncryptData` | SMB server hardening state |
| `Get-WindowsFeature FS-SMB1` | SMBv1 binaries removed (*Removed* / *Available* not *Installed*) |
| `Get-SmbConnection \| Select-Object ServerName,Dialect,Signed,Encrypted` | Live sessions negotiate 3.1.1 and are signed |
| `Get-LapsADPassword -Identity SRV01` | Password present, expiration time, encrypted flag |
| `Get-WinEvent -LogName 'Microsoft-Windows-LAPS/Operational' -MaxEvents 20` | LAPS processing cycles, errors (10025 = backup succeeded on AD) |
| `(Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard).SecurityServicesRunning` | `1` in the array = Credential Guard running |
| `Get-WinEvent -LogName 'Microsoft-Windows-NTLM/Operational' -MaxEvents 50` | NTLM usage while in audit mode |
| `Get-LocalGroupMember -Group Administrators` | Local admin membership matches policy |
| `auditpol /get /category:*` | Audit baseline in place (see [Module 05-04](../04-auditing-and-event-logs/README.md)) |

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| Baseline GPO linked but settings absent | WMI filter/security filtering, link order, loopback, slow link | `gpresult /h`, *Denied GPOs* list; `Get-GPInheritance` | Correct filtering/precedence; `gpupdate /force` |
| Old NAS/printer cannot reach shares after hardening | Device only speaks SMBv1 or cannot sign | `Get-SmbSession`; SMBServer event 3000 (SMB1 access audit) | Replace/upgrade device; temporary per-host exception only with risk acceptance |
| `Get-LapsADPassword` returns nothing | Schema not extended, self-permission missing, GPO not applied, DFL < 2016 with encryption | `Microsoft-Windows-LAPS/Operational` events 10059/10027; `Find-LapsADExtendedRights` | Run missing deployment step; `Invoke-LapsPolicyProcessing` |
| LAPS password returned but *Access denied* to decrypt | Reader not in *Authorized password decryptors* | `Get-LapsADPassword` shows `Source: EncryptedPassword` and `DecryptionStatus: Unauthorized` | Add group to the GPO setting |
| Credential Guard *Configured* but not *Running* | VBS prerequisites (Secure Boot, virtualization extensions, nested virtualization for VMs) | `msinfo32`, `Win32_DeviceGuard` | Enable Secure Boot/TPM on the VM (`Set-VMFirmware`, `Enable-VMTPM`), nested virtualization |
| Applications break after NTLM *Deny* | Missing SPN, IP-based access, legacy app | NTLM/Operational 4001-4004 block events | Add exceptions; fix SPN; revert to audit |
| Admins locked out of server by Deny-logon rights | Wrong group in *Deny log on* user right | `gpresult`, `secedit /export /cfg` | Correct the GPO from a DC/PAW; never deny `Administrators` broadly |

## Knowledge Check

**Q1.** Why does a shared local Administrator password across all servers create a lateral movement risk, and which feature removes it?

<details><summary>Answer</summary>

An attacker who extracts the NTLM hash on one server can reuse it (pass-the-hash) on every server
with the same password. Windows LAPS assigns a unique random password per computer, stores it in AD
DS or Entra ID (optionally encrypted) and rotates it automatically.

</details>

**Q2.** Which domain functional level is required for Windows LAPS password encryption in AD DS?

<details><summary>Answer</summary>

Windows Server 2016 DFL. Below that, Windows LAPS can only store the password in clear text protected by ACLs (like legacy LAPS).

</details>

**Q3.** Name the SCT tool you would use to find conflicting settings between your existing GPOs and the Microsoft baseline.

<details><summary>Answer</summary>

Policy Analyzer — it loads GPO backups, local policy and `.PolicyRules` files side by side and highlights differences and conflicts.

</details>

**Q4.** In the tiered model, may a Tier 0 administrator log on interactively to a helpdesk workstation to fix a problem? Why?

<details><summary>Answer</summary>

No. Typing Tier 0 credentials on a Tier 2 device exposes them to anything that already compromised
that device. Use a Tier 2 account or remote tools from a PAW without credential exposure; enforce with Deny-logon user rights and authentication silos.

</details>

**Q5.** Why should Credential Guard not be enabled on domain controllers?

<details><summary>Answer</summary>

It is not supported there and gives no benefit: DCs hold the credential database itself (NTDS.dit),
not cached derived credentials in LSASS that VBS could isolate. Protect DCs through Tier 0 isolation.

</details>

**Q6.** Which PowerShell commands require SMB signing on both server and client side?

<details><summary>Answer</summary>

`Set-SmbServerConfiguration -RequireSecuritySignature $true` and `Set-SmbClientConfiguration -RequireSecuritySignature $true` (or the GPO *Microsoft network server/client: Digitally sign communications (always)*).

</details>

**Q7.** What is the correct order for restricting NTLM in a domain?

<details><summary>Answer</summary>

Audit (enable NTLM auditing on DCs and servers and collect NTLM/Operational events) → remediate
applications and add exceptions → restrict/deny for selected scopes → monitor. Never jump straight to *Deny all*.

</details>

**Q8.** Which application control technology is considered a security boundary, and which events show what it would block in audit mode?

<details><summary>Answer</summary>

WDAC (App Control for Business). In audit mode it logs event 3076 in `Microsoft-Windows-CodeIntegrity/Operational`; enforced blocks are 3077.

</details>

**Q9.** What is the drawback of GPO Restricted Groups compared to Group Policy Preferences for local admins?

<details><summary>Answer</summary>

Restricted Groups (*Members of this group*) overwrites the entire membership, silently removing any
entry not listed. GPP Local Users and Groups with *Update* can add/remove specific members and target items precisely.

</details>

## Labs

| Lab | Level | Purpose | Time |
|---|---|---|---|
| [win-lab-05-01-baseline-hardening-and-laps](labs/win-lab-05-01-baseline-hardening-and-laps/README.md) | Fundamentals | Import a security baseline, remove SMBv1/require signing, deploy Windows LAPS and audit local Administrators | 120 min |
| [win-lab-05-01-02-tier0-silo-and-credential-guard](labs/win-lab-05-01-02-tier0-silo-and-credential-guard/README.md) | Intermediate | Tier 0 isolation: Deny-logon rights, built-in group clean-up, Kerberos armoring, authentication policy silo for admins/DCs/PAW, Credential Guard | 150 min |
| [win-lab-05-01-03-baseline-drift-and-exploit-protection](labs/win-lab-05-01-03-baseline-drift-and-exploit-protection/README.md) | Advanced | OSConfig baseline and exploit protection by GPO, then hunt five injected drifts and remediate with a rollback file | 180 min |

Reusable tooling: [windows-server/scripts](../../scripts/README.md) (for example `Get-AcademyServerHealth.ps1`).

### References

- Microsoft Security Compliance Toolkit: <https://learn.microsoft.com/windows/security/operating-system-security/device-management/windows-security-configuration-framework/security-compliance-toolkit-10>
- Windows LAPS overview: <https://learn.microsoft.com/windows-server/identity/laps/laps-overview>
- Enterprise access model: <https://learn.microsoft.com/security/privileged-access-workstations/privileged-access-access-model>
- Credential Guard: <https://learn.microsoft.com/windows/security/identity-protection/credential-guard/>
- SMB security hardening: <https://learn.microsoft.com/windows-server/storage/file-server/smb-security-hardening>
- Restrict NTLM: <https://learn.microsoft.com/windows/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-ntlm-authentication-in-this-domain>
- App Control for Business: <https://learn.microsoft.com/windows/security/application-security/application-control/app-control-for-business/>

## ملخص بالعربية

تقوية الخوادم (Hardening) تعني تطبيق خط أساس أمني (Security Baseline) موثّق ومُصدَّر على كل خادم
بحسب دوره. توفّر Microsoft أداة Security Compliance Toolkit التي تحتوي على Policy Analyzer لمقارنة
السياسات وLGPO لاستيراد السياسات المحلية، ويُنصح دائماً بتجربة الـ baseline على OU تجريبية قبل التعميم.

ميزة Windows LAPS المدمجة في Windows Server 2019 (بعد تحديث أبريل 2023) و2022 و2025 تمنح كل جهاز
كلمة مرور فريدة وعشوائية لحساب المدير المحلي، وتخزّنها مشفّرة في AD DS (يتطلب مستوى المجال 2016)
وتدوّرها تلقائياً، مما يمنع هجمات pass-the-hash والتنقل الجانبي.

نموذج الطبقات (Tier 0/1/2) ونموذج الوصول المؤسسي (Enterprise Access Model) يمنعان كشف بيانات اعتماد
المستوى الأعلى على أجهزة المستوى الأدنى، ويُستخدم جهاز الإدارة المخصّص PAW لأعمال الإدارة فقط.
Credential Guard يعزل الأسرار عن ذاكرة LSASS باستخدام VBS، ولا يُفعَّل على وحدات التحكم بالمجال.

يجب إزالة SMBv1 وفرض توقيع SMB (signing) وتشفير المشاركات الحساسة، وتقييد NTLM بالتدريج:
تدقيق أولاً ثم إصلاح التطبيقات ثم المنع. للتحكم بالتطبيقات يُفضَّل WDAC لأنه حدّ أمني على مستوى
النواة، مع AppLocker للاستثناءات حسب المستخدم. وأخيراً يجب تدقيق عضوية مجموعة Administrators
المحلية بانتظام وضبطها عبر Group Policy Preferences.
