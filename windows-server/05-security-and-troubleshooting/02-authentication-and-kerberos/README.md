# Module 05-02 — Authentication and Kerberos

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area *Secure a hybrid Active Directory infrastructure* and *Troubleshoot AD DS* (inherited from AZ-800/AZ-801; confirm on the official AZ-802 study guide); Legacy MCSA mapping: 70-742/70-740.

> **Legacy vs modern.** **[Legacy]** items (RC4 tickets, unconstrained delegation, NTLMv1) still
> work but are being removed or disabled by default; **[Modern]** items (AES-only Kerberos,
> resource-based constrained delegation, Protected Users, gMSA, Kerberos armoring) are the
> recommended design for Windows Server 2022/2025.

## Learning Objectives

- Compare NTLM (challenge/response) with Kerberos (ticket-based, mutual authentication) and explain when Windows falls back to NTLM.
- Walk through the AS, TGS and AP exchanges and name the key used to encrypt each ticket.
- Register, list and de-duplicate Service Principal Names with `setspn`, and relate SPNs to service accounts and gMSAs.
- Inspect and purge tickets with `klist`, and decode the most common Kerberos error codes.
- Distinguish unconstrained, constrained (KCD, with or without protocol transition) and resource-based constrained delegation (RBCD).
- Explain the 5-minute clock-skew tolerance and how the AD time hierarchy prevents it.
- Use the Protected Users group and authentication policies to harden privileged accounts.
- Rotate the `krbtgt` password safely and know when a double rotation is needed.
- Troubleshoot the **secure channel** and computer account trust: password rotation, restored VMs, duplicate names, and repair without rejoining (AZ-802 7.3.g).

## Exam Mapping

| Track | Exam | Objective area | Coverage |
|---|---|---|---|
| **Modern** | AZ-802 | Secure AD DS (privileged accounts, Protected Users, delegation); troubleshoot AD DS authentication and time | Full module |
| **Modern** | AZ-802 7.3.g | Troubleshoot secure channel and computer account trust issues | Section 10; labs 02-04-04 and 05-05-04 |
| **Legacy** | 70-742 | Manage service authentication (gMSA, SPNs, Kerberos delegation); configure account policies | SPNs, delegation, policies |
| **Legacy** | 70-740 | Install and configure servers in a domain (time sync, domain join) | Time hierarchy |

## Key Concepts

### 1. NTLM versus Kerberos

| | NTLM (v2) | Kerberos v5 (RFC 4120) |
|---|---|---|
| Model | Challenge/response, server asks DC to verify (pass-through) | Tickets issued by the KDC (every DC), presented to services |
| Mutual authentication | No | Yes (AP-REP) |
| Delegation | No | Yes (constrained / RBCD) |
| DC load | Every authentication hits a DC | Tickets cached (default 10 h TGT lifetime) |
| Requires name | Works with IP address | Needs an SPN that maps to an account (name-based) |
| Relay / pass-the-hash risk | High | Lower (pass-the-ticket still possible) |
| Ports | Inside the application protocol | TCP/UDP 88 (KDC), 464 (kpasswd) |

Windows uses **Negotiate** (SPNEGO): it tries Kerberos and falls back to NTLM when there is no SPN,
the target is addressed by IP address, the client cannot reach a KDC, or the target is not in a
trusted realm. Every fallback is a security and troubleshooting signal; find them with NTLM
auditing ([Module 05-01](../01-hardening-and-security-policies/README.md)) and event 4624
*Authentication Package: NTLM*.

### 2. The Kerberos exchanges

```mermaid
sequenceDiagram
    participant C as Client (alice@CORP.EXAMPLE.COM)
    participant K as KDC on DC01 (AS + TGS)
    participant S as Service SRV01 (HTTP/web.corp.example.com)
    C->>K: AS-REQ (pre-auth: timestamp encrypted with alice's key)
    K-->>C: AS-REP: TGT (encrypted with krbtgt key) + session key (encrypted with alice's key)
    Note over K: Event 4768 (TGT requested)
    C->>K: TGS-REQ: TGT + authenticator, SPN = HTTP/web.corp.example.com
    K-->>C: TGS-REP: service ticket (encrypted with svc-web key) + service session key
    Note over K: Event 4769 (service ticket requested)
    C->>S: AP-REQ: service ticket + authenticator
    S-->>C: AP-REP (mutual authentication, optional)
    Note over S: Event 4624 logon type 3, package Kerberos
```

| Message | Encrypted with | Contains |
|---|---|---|
| Pre-auth data | User's long-term key (derived from password) | Timestamp — proves knowledge of password, defeats offline AS-REP roasting |
| TGT | `krbtgt` account key | User SID, group SIDs (PAC), session key, lifetime |
| Service ticket | Service account key (the account owning the SPN) | PAC, service session key |
| Authenticator | Session key | Client name, timestamp (checked against clock skew) |

The **PAC** (Privilege Attribute Certificate) carries group memberships; services build the access
token from it. Since the 2022 *PAC hardening* updates, DCs validate PAC signatures strictly.

### 3. Service Principal Names

An SPN (`serviceclass/host[:port][/servicename]`) tells the KDC **which account's key** encrypts the
ticket. Rules:

- Register SPNs for both the short name and the FQDN when clients use both (`HTTP/web`, `HTTP/web.corp.example.com`).
- An SPN must be **unique in the forest**. Duplicates cause `KRB_AP_ERR_MODIFIED` or silent NTLM fallback.
- Computer accounts own `HOST/` SPNs automatically (`HOST` aliases `CIFS`, `HTTP` for local system services, etc.).
- When a service runs as a domain user or gMSA, the SPN goes on **that** account.
- HTTP SPNs use the host name the browser resolves — the **A record name**, not a CNAME target (a CNAME is followed to the canonical name).

| Command | Purpose |
|---|---|
| `setspn -L svc-web` | List SPNs of an account |
| `setspn -S HTTP/web.corp.example.com CORP\svc-web` | Add after checking forest-wide for duplicates (`-A` does not check) |
| `setspn -D HTTP/web CORP\svc-web` | Delete |
| `setspn -X -F` | Search the forest for duplicate SPNs |
| `setspn -Q HTTP/*` | Query who owns matching SPNs |

**gMSA** (group Managed Service Account) — DCs generate and rotate a 240-byte password automatically
(KDS root key required: `Add-KdsRootKey -EffectiveImmediately` and wait 10 h, or backdate only in labs).
Use gMSAs for services: no human ever knows the password, which kills Kerberoasting for that account.

### 4. Encryption types

**[Modern]** Use AES256-CTS-HMAC-SHA1-96. **[Legacy]** RC4-HMAC is deprecated; Microsoft is
disabling RC4 by default for the KDC in phases (Windows Server 2025 and later updates). Accounts
without AES keys (password never changed since DFL 2008 was raised) can only get RC4 tickets — reset
their passwords. The `msDS-SupportedEncryptionTypes` attribute (bit flags 0x8 AES128, 0x10 AES256)
controls what a service account advertises. Kerberoasting attacks target RC4 service tickets
because they are fast to crack offline.

### 5. Delegation

Delegation lets a front-end service act as the user towards a back-end service (double hop).

| Type | Configured on | Scope | Risk | Notes |
|---|---|---|---|---|
| **Unconstrained** **[Legacy]** | Front-end account (`TRUSTED_FOR_DELEGATION`) | Any service | Very high: user's TGT is cached on the front-end | DCs have it by design; remove from all other hosts |
| **Constrained (KCD), Kerberos only** | Front-end (`msDS-AllowedToDelegateTo`) | Listed SPNs | Medium | Needs Domain Admin to configure; same domain |
| **KCD with protocol transition** | Front-end (`TRUSTED_TO_AUTH_FOR_DELEGATION`) | Listed SPNs | Higher: S4U2Self lets front-end get tickets for any user | For non-Kerberos front-end auth (forms, certificates) |
| **Resource-based (RBCD)** **[Modern]** | **Back-end** resource (`msDS-AllowedToActOnBehalfOfOtherIdentity`) | Back-end decides who may delegate | Medium, owner-controlled | Works across domains/forests (trusts); configure with `Set-ADComputer -PrincipalsAllowedToDelegateToAccount` |

Accounts that must **never** be delegated: set *Account is sensitive and cannot be delegated* or add
them to **Protected Users**.

### 6. Time and clock skew

Kerberos authenticators carry timestamps; the default *Maximum tolerance for computer clock
synchronization* is **5 minutes**. Beyond that the KDC returns `KRB_AP_ERR_SKEW` (event 4771 with
failure code `0x25`). AD keeps time with the **domain hierarchy**: members sync from any DC,
DCs from the PDC emulator of their domain, child-domain PDCs from the forest root, and the
**forest-root PDC emulator** from a reliable external NTP source:

```powershell
w32tm /config /manualpeerlist:"0.pool.ntp.org,0x8 1.pool.ntp.org,0x8" /syncfromflags:manual /reliable:yes /update
w32tm /query /status ; w32tm /query /source ; w32tm /stripchart /computer:dc01.corp.example.com /samples:5 /dataonly
```

Virtual DCs: disable Hyper-V *Time synchronization* integration service for time sync *from* the
host (or at least ensure the host itself is accurate), otherwise the DC flaps between sources.

### 7. Protected Users and authentication policies

Members of **Protected Users** (DFL 2012 R2+ for DC-side protections):

- Cannot use NTLM, Digest or CredSSP — Kerberos only.
- Do not get DES or RC4 keys; AES only.
- TGT lifetime 4 hours, non-renewable beyond that.
- Cannot be delegated (constrained or unconstrained).
- No cached logon verifiers — offline logon fails when no DC is reachable.

Do **not** add service accounts or computer accounts. Add Tier 0 humans first and test.
**Authentication policies and silos** go further: restrict where an account may log on and set TGT
lifetime per account (requires Kerberos armoring / FAST — GPO *KDC support for claims, compound
authentication and Kerberos armoring*).

### 8. krbtgt rotation

All TGTs are signed with the `krbtgt` key; whoever knows it can forge **golden tickets**. The
account keeps the current and the previous password, so:

- Routine hygiene: reset `krbtgt` at a regular interval (for example every 180 days).
- After a suspected compromise: reset **twice**, waiting at least the maximum TGT lifetime plus
  replication time (default 10 h + replication) between resets, so legitimate TGTs remain valid
  after the first reset but forged ones die after the second.
- Check replication before and after (`repadmin /replsummary`); use Microsoft's *New-KrbtgtKeys.ps1*
  script, which simulates and validates.
- RODCs have their own `krbtgt_NNNNN` accounts.

### 9. Common Kerberos errors

| Code | Name | Typical cause |
|---|---|---|
| 0x6 | KDC_ERR_C_PRINCIPAL_UNKNOWN | User does not exist / wrong realm |
| 0x7 | KDC_ERR_S_PRINCIPAL_UNKNOWN | **No SPN** registered for requested service |
| 0xE | KDC_ERR_ETYPE_NOSUPP | No common encryption type (RC4 disabled, no AES keys) |
| 0x12 | KDC_ERR_CLIENT_REVOKED | Account disabled, locked or expired |
| 0x17 | KDC_ERR_KEY_EXPIRED | Password expired |
| 0x18 | KDC_ERR_PREAUTH_FAILED | **Wrong password** (event 4771) |
| 0x25 | KRB_AP_ERR_SKEW | **Clock skew** > 5 minutes |
| 0x29 | KRB_AP_ERR_MODIFIED | Ticket encrypted with a key the service cannot decrypt — **duplicate SPN** or wrong account |
| 0x1F | KRB_AP_ERR_BAD_INTEGRITY | Integrity check failed (often stale password on service) |
| 0x3C | KRB_ERR_GENERIC | Often token too large (`MaxTokenSize`), too many groups |

### 10. Secure channel and computer account trust (7.3.g)

Every domain member has a **computer account** with a password that the member changes itself (default every
**30 days**, *Domain member: Maximum machine account password age*). The **Netlogon secure channel** to a DC is
authenticated with that password; Kerberos service tickets for the computer are encrypted with keys derived from it.

| Cause of a broken trust | Typical trigger | Evidence |
|---|---|---|
| Password mismatch | VM restored from an old checkpoint/backup after the member already rotated its password | Netlogon **3210** / **5722** on DC or member; *"The trust relationship between this workstation and the primary domain failed"* |
| Account reset or deleted | Helpdesk *Reset Account* in ADUC, account deleted/recreated | 5722 on DC; `Get-ADComputer` missing or new SID |
| Duplicate computer name | Second machine joined with the same name | Original machine loses trust; 3210 |
| DC unreachable / DNS wrong | Member uses public or wrong DNS, firewall | `nltest /dsgetdc` fails; 5719 on member |
| Replication delay | Password changed on one DC, member authenticates against another | 3210 against the remote DC only; `repadmin /showobjmeta` on the computer object |
| Time skew | Wrong time source | 4771/0x25, W32Time events |

Diagnose and repair:

```powershell
Test-ComputerSecureChannel -Verbose                  # True/False from the member
nltest /sc_query:corp.example.com                    # which DC, status
nltest /sc_verify:corp.example.com                   # verify and rediscover
Test-ComputerSecureChannel -Repair -Credential (Get-Credential CORP\adm.alex)
Reset-ComputerMachinePassword -Server DC01 -Credential (Get-Credential)
netdom resetpwd /server:DC01 /userd:CORP\adm.alex /passwordd:*      # from the member; prompts for the password
```

Repair resets the account password from the member side and keeps group memberships, SID and GPO filtering — a
rejoin creates work (new SID if the account is deleted, lost memberships). A **domain controller's** own account is
a special case: follow the documented `netdom resetpwd` procedure (stop and disable the KDC service on that DC, reset
against another healthy DC, restart) instead of the member-side cmdlets.

## Configuration Reference

```powershell
# Service account and SPNs
New-ADServiceAccount -Name gmsa-web -DNSHostName gmsa-web.corp.example.com `
    -PrincipalsAllowedToRetrieveManagedPassword 'GG-WebServers' -KerberosEncryptionType AES256
Set-ADServiceAccount -Identity gmsa-web -ServicePrincipalNames @{Add = 'HTTP/web.corp.example.com', 'HTTP/web'}
Install-ADServiceAccount -Identity gmsa-web     # on the web server
Test-ADServiceAccount -Identity gmsa-web

# Constrained delegation (Kerberos only) from SRV01 to SQL on SRV02
Set-ADComputer -Identity SRV01 -Add @{'msDS-AllowedToDelegateTo' = 'MSSQLSvc/srv02.corp.example.com:1433'}

# Resource-based constrained delegation: SRV02 trusts SRV01
Set-ADComputer -Identity SRV02 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer SRV01)
Get-ADComputer SRV02 -Properties PrincipalsAllowedToDelegateToAccount

# Find and remove unconstrained delegation (exclude DCs)
Get-ADComputer -Filter {TrustedForDelegation -eq $true -and PrimaryGroupID -eq 515} | Set-ADAccountControl -TrustedForDelegation $false

# Protected Users and sensitive accounts
Add-ADGroupMember -Identity 'Protected Users' -Members adm0-alice
Set-ADUser -Identity adm0-alice -AccountNotDelegated $true

# Force AES on a service account
Set-ADUser -Identity svc-legacy -KerberosEncryptionType AES128, AES256
```

## Verification Commands

| Command | What it proves |
|---|---|
| `klist` / `klist tgt` | Tickets in the logon session, encryption type, flags (`forwardable`, `ok_as_delegate`), KDC used |
| `klist purge` / `klist -li 0x3e7 purge` | Clear user / computer (SYSTEM) tickets to force a fresh request |
| `klist get HTTP/web.corp.example.com` | Request a specific service ticket — fails with 0x7 if no SPN |
| `setspn -X -F` | No duplicate SPNs in the forest |
| `nltest /dsgetdc:corp.example.com /kdc` | Client can locate a KDC |
| `w32tm /query /status`, `w32tm /monitor` | Time source and offset across DCs |
| `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4768,4769,4771}` (on DCs) | KDC activity and failure codes |
| `Get-ADUser -Identity svc-web -Properties msDS-SupportedEncryptionTypes,ServicePrincipalName` | Account etypes and SPNs |

## Troubleshooting

```mermaid
flowchart TD
    A["Users prompted for credentials / access denied to a service"] --> B{"klist get SPN works?"}
    B -- "0x7 S_PRINCIPAL_UNKNOWN" --> C["Register SPN on the account running the service (setspn -S)"]
    B -- "ticket issued" --> D{"Service log: KRB_AP_ERR_MODIFIED?"}
    D -- yes --> E["Duplicate SPN or SPN on wrong account: setspn -X -F, setspn -Q"]
    D -- no --> F{"Event 4771 0x25 on DC?"}
    F -- yes --> G["Fix time: w32tm /resync, check PDC emulator source"]
    F -- no --> H{"Double hop to back-end fails?"}
    H -- yes --> I["Check delegation (KCD/RBCD), sensitive flag, Protected Users"]
    H -- no --> J["Check NTLM fallback (4624 package NTLM), etypes 0xE, token size"]
```

| Symptom | Diagnose | Fix |
|---|---|---|
| Browser prompts for credentials on intranet site | `klist get HTTP/<name>`; check the site is in the *Local intranet* zone | Add SPN on app pool identity; enable kernel-mode auth with correct `useAppPoolCredentials` |
| `The trust relationship between this workstation and the primary domain failed` | `Test-ComputerSecureChannel -Verbose` | `Test-ComputerSecureChannel -Repair -Credential (Get-Credential)` |
| Logons fail after VM restore from checkpoint | 4771 0x25 or secure channel errors; `w32tm /query /source` | Resync time; repair channel; avoid checkpoint restores of DCs |
| Kerberos fails only for some users | Token size (many groups) — event 31 / `KRB_ERR_GENERIC` | Clean up groups; `MaxTokenSize` is 48000 by default on modern Windows |
| App fails after adding admin to Protected Users | NTLM/RC4/delegation now blocked | Remove from group, fix app to use Kerberos AES, or use a separate account |

## Knowledge Check

**Q1.** Which account's key encrypts a TGT, and why does that make `krbtgt` so sensitive?

<details><summary>Answer</summary>

The `krbtgt` account key. Anyone with that key can forge TGTs with arbitrary group SIDs (golden tickets), which every DC will accept until the key is rotated twice.

</details>

**Q2.** A user reaches `\\10.0.100.20\share` successfully but `klist` shows no ticket for SRV01. Why?

<details><summary>Answer</summary>

Access by IP address has no matching SPN (`cifs/10.0.100.20` is not registered by default), so Negotiate fell back to NTLM. Use the DNS name.

</details>

**Q3.** What is the difference between `setspn -A` and `setspn -S`?

<details><summary>Answer</summary>

`-S` checks the forest for an existing identical SPN before adding it and refuses duplicates; `-A` adds without checking and can create duplicates.

</details>

**Q4.** Which failure code in event 4771 indicates clock skew, and what is the default tolerance?

<details><summary>Answer</summary>

`0x25` (KRB_AP_ERR_SKEW). The default maximum tolerance is 5 minutes.

</details>

**Q5.** Where is resource-based constrained delegation configured and why is that an advantage?

<details><summary>Answer</summary>

On the back-end resource (`msDS-AllowedToActOnBehalfOfOtherIdentity`, set with `-PrincipalsAllowedToDelegateToAccount`). The resource owner controls who may delegate to it without Domain Admin rights on the front-end, and it works across domain/forest trusts.

</details>

**Q6.** List four effects of adding a user to Protected Users.

<details><summary>Answer</summary>

No NTLM/Digest/CredSSP; no DES/RC4 (AES only); 4-hour non-renewable TGT; cannot be delegated; no cached credentials for offline logon.

</details>

**Q7.** Why must `krbtgt` be reset twice after a compromise, with a wait between resets?

<details><summary>Answer</summary>

DCs accept tickets signed with the current or previous key. One reset leaves the stolen key valid as "previous". Waiting at least the TGT lifetime plus replication time lets legitimate TGTs be renewed with the new key before the second reset invalidates the old key entirely.

</details>

**Q8.** Which time source should the forest-root PDC emulator use, and which should all other DCs use?

<details><summary>Answer</summary>

The forest-root PDC emulator syncs from a reliable external NTP source (`/syncfromflags:manual /reliable:yes`); all other DCs and members use the domain hierarchy (`/syncfromflags:domhier`).

</details>

**Q9.** A service ticket is issued, but the service rejects it with `KRB_AP_ERR_MODIFIED`. What do you check first?

<details><summary>Answer</summary>

Duplicate or misplaced SPNs (`setspn -X -F`, `setspn -Q`): the KDC encrypted the ticket with the key of the account that owns the SPN, which is not the account running the service.

</details>

**Q10.** A Hyper-V VM was restored from a 6-week-old checkpoint and now shows *"The trust relationship ... failed"*. Why, and what is the least disruptive fix?

<details><summary>Answer</summary>

The member changed its computer account password (30-day default) after the checkpoint; the restored VM presents the old password. Log on locally and run `Test-ComputerSecureChannel -Repair -Credential ...` (or `Reset-ComputerMachinePassword`) — no rejoin, SID and group memberships stay.

</details>

## Labs

| Lab | Level | Purpose | Time |
|---|---|---|---|
| [win-lab-05-02-kerberos-spn-and-delegation](labs/win-lab-05-02-kerberos-spn-and-delegation/README.md) | Fundamentals | gMSA web site with SPNs, klist, RBCD for the double hop, Protected Users, basic SPN/time faults | 120 min |
| [win-lab-05-02-02-password-policy-and-ntlm-restriction](labs/win-lab-05-02-02-password-policy-and-ntlm-restriction/README.md) | Intermediate | Fine-grained password policies, account security options, NTLM audit then deny on a server, AES-only Kerberos | 150 min |
| [win-lab-05-02-03-authentication-failure-hunt](labs/win-lab-05-02-03-authentication-failure-hunt/README.md) | Advanced | Layered incident: misplaced SPN, clock skew, encryption-type mismatch, non-delegable user and broken secure channel | 180 min |

Related: [Module 02-04 FSMO and replication](../../02-active-directory/04-fsmo-and-replication/README.md) (PDC emulator time role).

### References

- Kerberos authentication overview: <https://learn.microsoft.com/windows-server/security/kerberos/kerberos-authentication-overview>
- RFC 4120 — The Kerberos Network Authentication Service (V5): <https://www.rfc-editor.org/rfc/rfc4120>
- Kerberos constrained delegation overview: <https://learn.microsoft.com/windows-server/security/kerberos/kerberos-constrained-delegation-overview>
- Protected Users security group: <https://learn.microsoft.com/windows-server/security/credentials-protection-and-management/protected-users-security-group>
- Windows Time service for AD: <https://learn.microsoft.com/windows-server/networking/windows-time-service/how-the-windows-time-service-works>
- setspn: <https://learn.microsoft.com/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/cc731241(v=ws.11)>

## ملخص بالعربية

يعتمد Windows على بروتوكول Kerberos للمصادقة داخل المجال، ويعود إلى NTLM فقط عند غياب الـ SPN أو
عند الوصول عبر عنوان IP أو تعذّر الوصول إلى الـ KDC. في Kerberos يطلب العميل أولاً تذكرة TGT
(رسالة AS-REQ، الحدث 4768) مشفّرة بمفتاح الحساب krbtgt، ثم يطلب تذكرة خدمة (TGS-REQ، الحدث 4769)
مشفّرة بمفتاح الحساب المالك للـ SPN، ثم يقدّمها للخدمة (AP-REQ).

الـ SPN يجب أن يكون فريداً في الغابة؛ نستخدم `setspn -S` للإضافة مع الفحص و`setspn -X -F` لاكتشاف
التكرار، ونستخدم `klist` لعرض التذاكر وحذفها. يُفضّل تشغيل الخدمات بحسابات gMSA وتشفير AES بدلاً
من RC4.

أنواع التفويض (Delegation): غير المقيّد (خطير وقديم)، والمقيّد KCD، والمقيّد المعتمد على المورد
RBCD الذي يُضبط على الخادم الخلفي وهو الخيار الحديث. فرق الوقت المسموح هو 5 دقائق، وتجاوزه يعطي
الخطأ 0x25، لذلك يجب ضبط تسلسل الوقت بحيث يتزامن الـ PDC Emulator في جذر الغابة مع مصدر NTP خارجي.

مجموعة Protected Users تمنع NTLM وRC4 والتفويض والتخزين المؤقت لبيانات الاعتماد للحسابات الحساسة،
ويجب تدوير كلمة مرور krbtgt دورياً، ومرتين متتاليتين مع فاصل زمني بعد أي اختراق لإبطال تذاكر Golden Ticket.

**القناة الآمنة (Secure channel):** لكل جهاز عضو في المجال حساب كمبيوتر وكلمة مرور يغيّرها الجهاز تلقائياً كل 30 يوماً. عند
استعادة جهاز افتراضي من نقطة قديمة أو إعادة ضبط الحساب أو تكرار اسم الجهاز تنكسر الثقة (الأحداث 3210 و5722). نفحصها بالأمر
`Test-ComputerSecureChannel` ونصلحها بالخيار `-Repair` أو `Reset-ComputerMachinePassword` دون إعادة الانضمام للمجال.
