# Lab 05-02 — Kerberos SPNs, klist, Resource-Based Constrained Delegation and Protected Users

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-02-kerberos-spn-and-delegation` |
| Track / Module | Windows Server — [05-02 Authentication and Kerberos](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 + Windows 11 Enterprise evaluations; not CML-Free compatible |
| Exam mapping | AZ-802 — secure and troubleshoot AD DS authentication (modern); 70-742 (legacy MCSA) |
| Validation status | Static review — scripts and steps not executed in a live lab |

## 1. Objective

- Run an IIS site under a gMSA and register its HTTP SPNs without creating duplicates.
- Prove with `klist` that the browser uses Kerberos (AES256) rather than NTLM.
- Reproduce the PowerShell remoting *double hop* failure and fix it with resource-based constrained delegation (RBCD).
- Add an administrator to Protected Users and observe the effect on NTLM and TGT lifetime.
- Diagnose a missing SPN, a duplicate SPN and clock skew from client and DC evidence.

## 2. Scenario

The reporting team runs an intranet site `http://web.corp.example.com` on SRV01 that reads files
from `\\SRV02\Reports` as the signed-in user. Users are prompted for credentials and the site
cannot reach the share. Administrators also complain that from a remoting session on SRV01 they
cannot open `\\SRV02\Reports` (*Access is denied*). You must fix authentication end to end with
Kerberos-only, least-privilege delegation, and harden the Tier 0 account `adm0-alice`.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS, KDC, PDC emulator | Windows Server 2022/2025 Datacenter | 2 / 4 GB | 1 |
| SRV01 | IIS front-end (`web.corp.example.com`), remoting hop 1 | Windows Server 2022/2025 Standard | 2 / 4 GB | 1 |
| SRV02 | Back-end file server, share `Reports` | Windows Server 2022/2025 Standard | 2 / 2 GB | 1 |
| CL01 | Domain-joined client with browser and RSAT | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch | — | 1 |

Prerequisites: domain `corp.example.com` (DFL 2016+), users `alice` (standard) and `adm0-alice`
(Domain Admins), global group `GG-WebServers` containing the SRV01 computer account.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01<br/>10.0.100.50<br/>browser / PSRemoting"] -- "HTTP Negotiate<br/>HTTP/web.corp.example.com" --> SRV01["SRV01<br/>10.0.100.20<br/>IIS app pool = gmsa-web$"]
    SRV01 -- "SMB as user (S4U2Proxy)<br/>cifs/SRV02.corp.example.com" --> SRV02["SRV02<br/>10.0.100.21<br/>\\SRV02\Reports"]
    CL01 -. "AS / TGS (TCP/UDP 88)" .-> DC01["DC01<br/>10.0.100.10<br/>KDC, DNS, PDC"]
    SRV01 -. "S4U2Proxy TGS" .-> DC01
    subgraph LAB-NET["LAB-NET — VLAN 100 — 10.0.100.0/24"]
        DC01
        SRV01
        SRV02
        CL01
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS | DNS records |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 | `dc01.corp.example.com` |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 | `srv01`, **A** `web.corp.example.com` → 10.0.100.20 |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.10 | `srv02.corp.example.com` |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10 | `cl01.corp.example.com` |

`web` is an **A record**, not a CNAME, so the browser requests `HTTP/web.corp.example.com`.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, not required) | All lab VMs (client placed in the server segment for simplicity) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabServiceAccountSpn.ps1](scripts/Set-LabServiceAccountSpn.ps1) | DC01 | KDS root key, gMSA, AES-only, duplicate-safe HTTP SPNs |
| [scripts/Set-LabResourceBasedDelegation.ps1](scripts/Set-LabResourceBasedDelegation.ps1) | DC01 / CL01 (RSAT) | Configure RBCD on SRV02 for SRV01 and purge tickets |
| [scripts/Get-LabKerberosDiagnostic.ps1](scripts/Get-LabKerberosDiagnostic.ps1) | CL01 | DNS, time offset, KDC, `klist get`, DC failure events |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — DNS record and gMSA with SPNs (DC01)**

```powershell
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name web -IPv4Address 10.0.100.20
.\Set-LabServiceAccountSpn.ps1 -AccountName gmsa-web -SiteHostName web.corp.example.com -RetrieverGroup GG-WebServers -WhatIf
.\Set-LabServiceAccountSpn.ps1 -AccountName gmsa-web -SiteHostName web.corp.example.com -RetrieverGroup GG-WebServers
setspn -L CORP\gmsa-web$
```

**Task 2 — IIS site under the gMSA (SRV01)**

```powershell
Restart-Computer            # so SRV01 picks up its new GG-WebServers membership
Install-WindowsFeature Web-Server, Web-Windows-Auth, Web-Mgmt-Console, RSAT-AD-PowerShell
Install-ADServiceAccount -Identity gmsa-web
Test-ADServiceAccount -Identity gmsa-web          # True
Import-Module WebAdministration
New-WebAppPool -Name WebPool
Set-ItemProperty IIS:\AppPools\WebPool -Name processModel -Value @{ userName = 'CORP\gmsa-web$'; identityType = 3 }
New-Website -Name Reports -Port 80 -HostHeader web.corp.example.com -PhysicalPath C:\inetpub\reports -ApplicationPool WebPool
Set-WebConfigurationProperty -Filter /system.webServer/security/authentication/anonymousAuthentication -PSPath IIS:\ -Location Reports -Name enabled -Value $false
Set-WebConfigurationProperty -Filter /system.webServer/security/authentication/windowsAuthentication -PSPath IIS:\ -Location Reports -Name enabled -Value $true
Set-WebConfigurationProperty -Filter /system.webServer/security/authentication/windowsAuthentication -PSPath IIS:\ -Location Reports -Name useAppPoolCredentials -Value $true
```

`useAppPoolCredentials = true` makes kernel-mode authentication decrypt tickets with the gMSA key,
which matches the account owning the SPN. Without it, IIS uses the SRV01 computer key and tickets fail.

**Task 3 — Verify Kerberos from CL01** (add `web.corp.example.com` to the *Local intranet* zone via GPO or Internet Options)

```powershell
klist purge
Invoke-WebRequest -Uri http://web.corp.example.com -UseDefaultCredentials | Select-Object StatusCode
klist | Select-String -Pattern 'Server:|Encryption Type'
.\Get-LabKerberosDiagnostic.ps1 -ServicePrincipalName HTTP/web.corp.example.com -DomainController DC01
```

**Task 4 — Reproduce the double hop (CL01 as alice with rights on SRV01)**

```powershell
New-SmbShare -Name Reports -Path C:\Reports -ReadAccess 'CORP\Domain Users' -CimSession SRV02
Enter-PSSession -ComputerName SRV01
Get-ChildItem \\SRV02\Reports        # Access is denied: SRV01 has no credential for the second hop
Exit-PSSession
```

**Task 5 — Fix with RBCD (CL01 with RSAT or DC01)**

```powershell
.\Set-LabResourceBasedDelegation.ps1 -BackEnd SRV02 -FrontEnd SRV01 -PurgeFrontEndTickets -WhatIf
.\Set-LabResourceBasedDelegation.ps1 -BackEnd SRV02 -FrontEnd SRV01 -PurgeFrontEndTickets
Invoke-Command -ComputerName SRV01 -ScriptBlock { Get-ChildItem \\SRV02\Reports }
```

The back-end (SRV02) now lists SRV01 as allowed to act on behalf of users. Because the remoting
session authenticated with Kerberos, SRV01 uses S4U2Self + S4U2Proxy to obtain
`cifs/SRV02.corp.example.com` for the user. If the hop still fails, wait 15 minutes (KDC negative
cache) or purge the SYSTEM ticket cache as the script does.

**Task 6 — Protected Users (DC01)**

```powershell
Add-ADGroupMember -Identity 'Protected Users' -Members adm0-alice
Set-ADUser -Identity adm0-alice -AccountNotDelegated $true
```

Sign in to CL01 as `adm0-alice`, then:

```powershell
klist tgt                                         # end time = start + 4 hours, AES-256
net use \\10.0.100.21\Reports                     # fails: IP forces NTLM, which is blocked for Protected Users
net use \\srv02.corp.example.com\Reports          # succeeds with Kerberos
```

On DC01, `Microsoft-Windows-Authentication/ProtectedUserFailures-DomainController` logs the NTLM rejection (event 100).

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `setspn -X -F` | DC01 | No duplicate SPNs in the forest |
| `setspn -Q HTTP/web*` | DC01 | SPNs owned by `gmsa-web$` only |
| `klist` after browsing | CL01 | Ticket for `HTTP/web.corp.example.com`, `AES-256-CTS-HMAC-SHA1-96` |
| `Get-ADComputer SRV02 -Properties PrincipalsAllowedToDelegateToAccount` | DC01 | SRV01 listed |
| `Invoke-Command -ComputerName SRV01 { Get-ChildItem \\SRV02\Reports }` | CL01 | Double hop works |
| `Get-WinEvent -FilterHashtable @{LogName='Security';Id=4769} -MaxEvents 5` | DC01 | TGS requests for `cifs/SRV02...` with *Transited services* populated (S4U2Proxy) |
| `klist tgt` as adm0-alice | CL01 | 4-hour TGT lifetime |

## 10. Expected Output

Representative output:

```text
PS C:\> klist

Current LogonId is 0:0x5a1f3

Cached Tickets: (2)

#0>     Client: alice @ CORP.EXAMPLE.COM
        Server: krbtgt/CORP.EXAMPLE.COM @ CORP.EXAMPLE.COM
        KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96
        Ticket Flags 0x40e10000 -> forwardable renewable initial pre_authent name_canonicalize
        Start Time: 11/28/2026 9:02:11 (local)
        End Time:   11/28/2026 19:02:11 (local)
        Kdc Called: DC01.corp.example.com

#1>     Client: alice @ CORP.EXAMPLE.COM
        Server: HTTP/web.corp.example.com @ CORP.EXAMPLE.COM
        KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96
        Ticket Flags 0x40a10000 -> forwardable renewable pre_authent name_canonicalize
        Kdc Called: DC01.corp.example.com
```

```text
PS C:\Labs> .\Get-LabKerberosDiagnostic.ps1 -ServicePrincipalName HTTP/web.corp.example.com -DomainController DC01

ServicePrincipalName : HTTP/web.corp.example.com
HostResolvesTo       : 10.0.100.20
TimeOffsetSeconds    : 0.0021
KdcLocated           : True
TicketObtained       : True
TicketEncryption     : AES-256-CTS-HMAC-SHA1-96
RecentKdcFailures    : 0
```

```text
C:\> setspn -Q HTTP/web*
Checking domain DC=corp,DC=example,DC=com
CN=gmsa-web,CN=Managed Service Accounts,DC=corp,DC=example,DC=com
        HTTP/web
        HTTP/web.corp.example.com

Existing SPN found!
```

## 11. Troubleshooting Scenarios

**Fault A — Missing SPN (prompt for credentials, NTLM fallback)**

- *Break it:* `Set-ADServiceAccount gmsa-web -ServicePrincipalNames @{Remove='HTTP/web.corp.example.com'}`.
- *Symptoms:* on CL01 `klist get HTTP/web.corp.example.com` fails with `0x7 KDC_ERR_S_PRINCIPAL_UNKNOWN`;
  the site still opens (NTLM) or prompts; SRV01 Security log event 4624 shows *Authentication Package: NTLM*.
- *Diagnose:* `Get-LabKerberosDiagnostic.ps1` (`TicketObtained : False`); `setspn -Q HTTP/web*`.
- *Root cause:* the KDC cannot map the SPN to an account, so no ticket can be issued.
- *Fix:* re-run `Set-LabServiceAccountSpn.ps1`; `klist purge` on CL01 and retest.

**Fault B — Duplicate SPN (KRB_AP_ERR_MODIFIED)**

- *Break it:* `setspn -A HTTP/web.corp.example.com CORP\SRV01$` (note `-A` does not check).
- *Symptoms:* intermittent 401 errors; SRV01 System log event 4 *Kerberos client received a
  KRB_AP_ERR_MODIFIED error*; the KDC may refuse issuance with event 11 (duplicate SPN) on DC01.
- *Diagnose:* `setspn -X -F` lists `HTTP/web.corp.example.com` under two accounts.
- *Root cause:* ticket encrypted with a key that does not match the account decrypting it.
- *Fix:* `setspn -D HTTP/web.corp.example.com CORP\SRV01$`; always add SPNs with `setspn -S`.

**Fault C — Clock skew**

- *Break it:* on CL01 stop time sync (`Stop-Service w32time`) and set the clock 10 minutes ahead (`Set-Date (Get-Date).AddMinutes(10)`); on Hyper-V also disable *Time synchronization* integration for CL01.
- *Symptoms:* new logons/ticket requests fail; DC01 Security log event **4771** with *Failure Code 0x25*;
  CL01 System log event 4 or 7 from `Microsoft-Windows-Security-Kerberos` mentioning *KRB_AP_ERR_SKEW*.
- *Diagnose:* `w32tm /stripchart /computer:DC01 /samples:3 /dataonly` shows `+600s`;
  `Get-LabKerberosDiagnostic.ps1` warns about offset.
- *Root cause:* authenticator timestamp outside the 5-minute tolerance.
- *Fix:* `Start-Service w32time; w32tm /resync /force`; confirm `w32tm /query /source` = `DC01.corp.example.com`.

**Fault D — Double hop still denied after RBCD**

- *Break it:* add `alice` to Protected Users (or set *Account is sensitive and cannot be delegated*).
- *Symptoms:* `Invoke-Command -ComputerName SRV01 { Get-ChildItem \\SRV02\Reports }` returns *Access is denied* again.
- *Diagnose:* `Get-ADUser alice -Properties AccountNotDelegated, MemberOf`.
- *Fix:* remove the flag/membership for normal users; sensitive admins should use a PAW and not rely on delegation.

## 12. Final Solution

`web.corp.example.com` is an A record; the IIS site runs as `gmsa-web$` (AES-only) which owns
`HTTP/web` and `HTTP/web.corp.example.com`; kernel-mode authentication uses app-pool credentials.
SRV02 allows SRV01 via RBCD, solving both the remoting double hop and the web-to-share access with
no unconstrained delegation anywhere. `adm0-alice` is in Protected Users and marked sensitive.
Scripts: [Set-LabServiceAccountSpn.ps1](scripts/Set-LabServiceAccountSpn.ps1) ·
[Set-LabResourceBasedDelegation.ps1](scripts/Set-LabResourceBasedDelegation.ps1) ·
[Get-LabKerberosDiagnostic.ps1](scripts/Get-LabKerberosDiagnostic.ps1).

## 13. Lessons Learned

- The SPN decides which key encrypts the ticket: put it on the account that actually runs the service.
- `klist get <SPN>` is the fastest Kerberos test; `0x7` means SPN missing, `KRB_AP_ERR_MODIFIED` means wrong/duplicate owner.
- Accessing resources by IP address silently downgrades to NTLM — and fails for Protected Users.
- Prefer RBCD over classic KCD and never use unconstrained delegation outside DCs.
- Keep the time hierarchy intact; most "random" Kerberos outages after VM moves are clock skew.

> **ملاحظة:** مشكلة الـ double hop ليست خللاً في PowerShell؛ الخادم الأول لا يملك بيانات اعتماد المستخدم، والحل الآمن هو RBCD وليس CredSSP أو التفويض غير المقيّد.

## 14. Cleanup and Reset

Labs 05-02-02 and 05-02-03 reuse DC01, SRV01, SRV02 and CL01. Checkpoint them as `05-02-done` if you continue.

**Option A — revert checkpoints** (Hyper-V host): `Restore-VMSnapshot -VMName <VM> -Name 'pre-05-02' -Confirm:$false`
for DC01, SRV01, SRV02 and CL01. Revert all four together — reverting only the DC can leave a member with a
machine password the DC no longer knows (secure-channel failure, see Lab 05-02-03).

**Option B — remove what the lab created (DC01, Domain Admin).**

```powershell
Set-ADComputer -Identity SRV02 -PrincipalsAllowedToDelegateToAccount $null       # remove RBCD
Remove-ADGroupMember -Identity 'Protected Users' -Members adm0-alice -Confirm:$false
Set-ADServiceAccount -Identity gmsa-web -ServicePrincipalNames @{ Remove = 'HTTP/web.corp.example.com', 'HTTP/web' }
Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name web -RRType A -Force
Invoke-Command -ComputerName SRV01 -ScriptBlock {
    Remove-Website -Name Reports
    Remove-WebAppPool -Name WebPool
    Uninstall-ADServiceAccount -Identity gmsa-web
}
Invoke-Command -ComputerName SRV02 -ScriptBlock { Remove-SmbShare -Name Reports -Force }
Remove-ADServiceAccount -Identity gmsa-web -WhatIf
Remove-ADServiceAccount -Identity gmsa-web
```

If you skewed a clock in Fault C, re-sync it: `w32tm /resync /force` on the member. Purge tickets on CL01
(`klist purge`) so cached tickets do not hide the reset.

**Option C — tear down.** Delete the VMs or the GNS3 project (`python3 tools/gns3_lab.py` / `tools/gns3_launcher.py`
rebuild it from lab.yaml).
