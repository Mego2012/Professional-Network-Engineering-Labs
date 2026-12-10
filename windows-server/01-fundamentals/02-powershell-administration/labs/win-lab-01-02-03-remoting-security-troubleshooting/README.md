# Lab 01-02-03 — Remoting Security Troubleshooting: Double Hop, SPNs, NTLM Fallback, JEA Network Identity and Log Forensics

**Scope:** Modern — Windows Server 2022/2025, Windows PowerShell 5.1; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-01-02-03-remoting-security-troubleshooting` |
| Track / Module | Windows Server — [01-02 PowerShell Administration](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), domain from Lab 02-01, JEA endpoint from Lab 01-02, KDS root key; not CML-Free compatible |
| Exam mapping | AZ-802 — PowerShell remoting including double-hop and JEA; troubleshoot Kerberos; event logs; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Diagnose remoting failures **layer by layer** (name → TCP → listener → SPN → Kerberos ticket → authorization → endpoint) instead of guessing.
- Solve the **Kerberos double hop** with resource-based constrained delegation (RBCD) and explain why CredSSP is the wrong fix.
- Find and remove a **misplaced HTTP SPN** that breaks WinRM Kerberos authentication.
- Explain **NTLM fallback** when connecting by IP address, and choose between FQDN, HTTPS and TrustedHosts.
- Give a **JEA endpoint a network identity** with a gMSA, without giving the operator one.
- Use **script block logging** (event 4104) to reconstruct what an encoded command really did.

## 2. Scenario

The service desk now uses the JEA endpoint from [Lab 01-02](../win-lab-01-02-powershell-remoting-jea/README.md)
and admins run more work remotely. Four complaints arrive: (1) a deployment script run from MGMT01 through SRV01
gets *Access is denied* on `\\SRV02\Deploy`, (2) after the web team configured an IIS application pool on SRV01,
*nobody* can remote into SRV01 by name, (3) a junior admin "fixed" (1) by enabling CredSSP everywhere, and (4) the
new **FileOps** JEA endpoint cannot list the deployment share. Meanwhile the SOC forwards an alert about an encoded
PowerShell command on SRV01. Fix the faults, remove the risky workaround, and answer the SOC.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS/KDC | Windows Server 2025 (from Lab 02-01) | 2 / 2 GB | 1 |
| SRV01 | First hop, JEA endpoints HelpDesk and FileOps | Windows Server 2025 Server Core, domain member | 2 / 2 GB | 1 |
| SRV02 | Second hop, share `\\SRV02\Deploy` | Windows Server 2025 Server Core, domain member | 2 / 2 GB | 1 |
| MGMT01 | Admin host, diagnostics | Windows Server 2025 Desktop Experience, RSAT AD | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` | — | 1 |

Evaluation media (180 days) is sufficient. Script block logging must be enabled on SRV01 (Lab 01-02, Task 4).
**Not CML-Free compatible** (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    DC01["DC01 (KDC)<br/>Ethernet 10.0.100.10"] -- "Ethernet — port1" --- LAB
    SRV01["SRV01 first hop<br/>JEA HelpDesk / FileOps<br/>Ethernet 10.0.100.20"] -- "Ethernet — port2" --- LAB
    SRV02["SRV02 second hop<br/>\\SRV02\Deploy<br/>Ethernet 10.0.100.21"] -- "Ethernet — port3" --- LAB
    MGMT01["MGMT01<br/>Ethernet 10.0.100.40"] -- "Ethernet — port4" --- LAB
    MGMT01 == "hop 1: WinRM (Kerberos)" ==> SRV01
    SRV01 == "hop 2: SMB 445 (needs delegation)" ==> SRV02
    SRV01 -. "TGS-REQ for cifs/srv02 (S4U2Proxy)" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC/DNS/KDC |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | First hop |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10 | Second hop |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 | Admin host |

Add a reverse lookup zone `100.0.10.in-addr.arpa` on DC01 if it does not exist, so PTR lookups in the diagnostics work.

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabRemotingFault.ps1](scripts/Invoke-LabRemotingFault.ps1) | MGMT01 (instructor) | Setup (share, svc-web) and faults A, B, D, E, F; `-WhatIf` |
| [scripts/Test-LabRemotingPath.ps1](scripts/Test-LabRemotingPath.ps1) | MGMT01 | Read-only layered diagnosis (DNS, TCP, listener, SPN, ticket, Kerberos auth, CredSSP) |
| [scripts/Find-LabSuspiciousScriptBlock.ps1](scripts/Find-LabSuspiciousScriptBlock.ps1) | MGMT01 | Event 4104 search with block reassembly and indicators |

## 8. Implementation Steps

**Task 0 — Prepare (instructor, MGMT01 as CORP\Administrator)**

```powershell
.\Invoke-LabRemotingFault.ps1 -Fault Setup -WhatIf
.\Invoke-LabRemotingFault.ps1 -Fault Setup
'A','B','D','E','F' | ForEach-Object { .\Invoke-LabRemotingFault.ps1 -Fault $_ }
```

Fault B blocks access to SRV01 by name, so work the tasks in order 1 → 5. Before each fix, run
`.\Test-LabRemotingPath.ps1 -ComputerName <target>` and note which layer fails first.

**Task 1 — Misplaced HTTP SPN (Fault B)**

```powershell
Enter-PSSession srv01.corp.example.com
# WinRM cannot process the request ... Kerberos ... error code 0x80090322 ... The target principal name is incorrect.
.\Test-LabRemotingPath.ps1 -ComputerName srv01.corp.example.com     # Layer 4 FAIL: SPN registered on CN=svc-web
setspn -Q HTTP/srv01.corp.example.com
```

WinRM over HTTP asks the KDC for a ticket to `HTTP/srv01.corp.example.com`. Normally no such SPN exists and the KDC
maps `HTTP` to the computer's `HOST` SPN, encrypting the ticket with SRV01$'s key. With the SPN on `svc-web` the
ticket is encrypted with svc-web's key, which SRV01 cannot decrypt. Fix:

```powershell
Set-ADUser svc-web -ServicePrincipalNames @{ Remove = 'HTTP/srv01.corp.example.com', 'HTTP/SRV01' }
klist purge            # drop the bad cached ticket on MGMT01
```

If IIS really must run under svc-web with Kerberos, give the web site its **own host name** (e.g. `web.corp.example.com`,
a DNS A record) and register `HTTP/web.corp.example.com` on svc-web — never the server's own name.

**Task 2 — Connecting by IP (Fault C, no injection)**

```powershell
Enter-PSSession 10.0.100.20
# ...the destination computer is not in the TrustedHosts list... or use HTTPS transport...
.\Test-LabRemotingPath.ps1 -ComputerName 10.0.100.20               # Layer 1 FAIL: IP address -> NTLM
```

An IP address has no SPN, so the client falls back to NTLM, which does not authenticate the server; WinRM therefore
demands TrustedHosts or HTTPS. Correct answers, in order of preference: use the FQDN; use an HTTPS listener with a
certificate containing the IP; register an IP SPN (supported by newer Kerberos clients, rarely worth the effort).
Adding `*` to TrustedHosts is not an acceptable fix.

**Task 3 — Double hop (Fault A) and the CredSSP workaround (Fault F)**

```powershell
Invoke-Command srv01.corp.example.com { Get-ChildItem \\srv02.corp.example.com\Deploy }   # Access is denied
Invoke-Command srv01.corp.example.com { klist }      # only a ticket for SRV01's own services, no forwardable TGT
Get-WSManCredSSP                                       # the junior admin's change: client delegates to srv01
```

CredSSP "works" because it sends your **reusable credentials** to SRV01; anyone with admin rights on SRV01 can
then harvest them. Remove it and configure RBCD on the **resource** (SRV02), allowing SRV01 to delegate to it:

```powershell
Disable-WSManCredSSP -Role Client
Invoke-Command srv01.corp.example.com { Disable-WSManCredSSP -Role Server }
Set-ADComputer SRV02 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer SRV01)
Invoke-Command srv01.corp.example.com { klist purge -li 0x3e7 }   # SRV01's computer account refreshes its tickets
Invoke-Command srv01.corp.example.com { Get-ChildItem \\srv02.corp.example.com\Deploy }
```

RBCD is configured by whoever administers the resource, needs no domain-admin change to SRV01, and does not
expose credentials. Members of *Protected Users* and accounts marked *sensitive and cannot be delegated* are
excluded from delegation by design — use a normal admin account for this test.

**Task 4 — JEA endpoint needs a network identity (Fault D)**

```powershell
$hd = Get-Credential CORP\helpdesk1
Invoke-Command srv01.corp.example.com -ConfigurationName FileOps -Credential $hd { Get-ChildItem \\srv02.corp.example.com\Deploy }
# Access is denied
```

A JEA **virtual account** is a local identity; on the network it authenticates as the computer account `SRV01$`,
which has no right on the share. The operator's own credentials never leave SRV01 (that is the point of JEA).
Give the endpoint a gMSA that has exactly the network rights it needs:

```powershell
# DC01
if (-not (Get-KdsRootKey)) { Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(-10)) }   # lab only
New-ADServiceAccount -Name gmsaJeaFileOps -DNSHostName gmsaJeaFileOps.corp.example.com -PrincipalsAllowedToRetrieveManagedPassword 'SRV01$'
Add-ADGroupMember GG-SRV-Helpdesk -Members 'gmsaJeaFileOps$'     # lab shortcut: reuse the share's read group
# SRV01
Invoke-Command srv01.corp.example.com {
    klist purge -li 0x3e7
    Install-ADServiceAccount gmsaJeaFileOps     # needs RSAT-AD-PowerShell on SRV01
    New-PSSessionConfigurationFile -Path C:\ProgramData\JEA\FileOps.pssc -SessionType RestrictedRemoteServer `
        -GroupManagedServiceAccount 'CORP\gmsaJeaFileOps' -TranscriptDirectory C:\ProgramData\JEA\Transcripts `
        -RoleDefinitions @{ 'CORP\GG-SRV-Helpdesk' = @{ RoleCapabilities = 'FileOps' } }
    Register-PSSessionConfiguration -Name FileOps -Path C:\ProgramData\JEA\FileOps.pssc -Force
}
```

In production create a dedicated `GG-Deploy-Read` group for the gMSA rather than reusing the operators' group.

**Task 5 — Forensics (Fault E)**

```powershell
.\Find-LabSuspiciousScriptBlock.ps1 -ComputerName srv01.corp.example.com -Hours 4 | Format-List
```

Answer the SOC: who ran it (UserId SID → `Get-ADUser -Identity <SID>`), when, through which host (correlate
with WinRM Operational event 91 / Security 4624 logon type 3 on SRV01) and what it did (the decoded text in
4104 — script block logging records the code after decoding). Then check that the transcript folder is not
writable by ordinary users: `icacls C:\ProgramData\PSTranscripts`.

## 9. Verification

| Command | What it proves |
|---|---|
| `.\Test-LabRemotingPath.ps1 -ComputerName srv01.corp.example.com` | All layers PASS; CredSSP client disabled |
| `setspn -Q HTTP/srv01*` | No HTTP SPN on a user account |
| `Invoke-Command srv01.corp.example.com { Get-ChildItem \\srv02.corp.example.com\Deploy }` | Second hop works without CredSSP |
| `Get-ADComputer SRV02 -Properties PrincipalsAllowedToDelegateToAccount` | RBCD lists SRV01 |
| `Invoke-Command srv01.corp.example.com { Get-WSManCredSSP }` | Server role disabled |
| `Invoke-Command srv01… -ConfigurationName FileOps -Credential $hd { Get-ChildItem \\srv02…\Deploy }` | JEA endpoint reaches the share as the gMSA |
| `Invoke-Command srv01… -ConfigurationName FileOps -Credential $hd { whoami }` | Fails: `whoami` is not a visible command (JEA still constrained) |

## 10. Expected Output

Representative output (before Task 1):

```text
PS C:\Lab> .\Test-LabRemotingPath.ps1 -ComputerName srv01.corp.example.com

Layer Check                                       Result Detail
----- -----                                       ------ ------
    1 DNS A record                                PASS   srv01.corp.example.com -> 10.0.100.20
    2 TCP 5985                                    PASS   10.0.100.20
    2 TCP 5986                                    FAIL   10.0.100.20
    3 WinRM identify (anonymous)                  PASS   listener answers
    4 SPN HTTP/srv01.corp.example.com             FAIL   registered on: CN=svc-web,OU=Lab,DC=corp,DC=example,DC=com
    5 Kerberos ticket HTTP/srv01.corp.example.com PASS   Server: HTTP/srv01.corp.example.com @ CORP.EXAMPLE.COM
    6 WinRM Kerberos auth                         FAIL   WinRM cannot process the request ... 0x80090322 ...
    7 CredSSP client disabled                     FAIL   The machine is configured to allow delegating fresh credentials to: wsman/srv01.corp.example.com
```

Note layer 5 *passes* — the client gets a ticket; it is simply for the wrong account. TCP 5986 failing is
expected (no HTTPS listener in this lab).

```text
PS C:\Lab> .\Find-LabSuspiciousScriptBlock.ps1 -ComputerName srv01.corp.example.com -Hours 4 | Format-List

Computer      : srv01.corp.example.com
TimeCreated   : 09/12/2026 15:12:44
Level         : Verbose
User          : S-1-5-21-…-500
ScriptBlockId : 6c0e3a51-…
Parts         : 1/1
Indicators    : lab-01-02-03 marker
Preview       : Get-Process | Sort-Object CPU -Descending | Select-Object -First 3; Write-Output 'lab-01-02-03 marker'
```

## 11. Troubleshooting Scenarios

Faults A–F above are the core exercise. Two more appear when students apply the fixes:

**Fault G — RBCD configured but second hop still denied**

- *Break it:* configure RBCD (Task 3) but skip `klist purge -li 0x3e7` on SRV01, or test with a member of *Protected Users*.
- *Symptoms:* `Access is denied` persists for up to the ticket lifetime (or permanently for the protected account).
- *Diagnose:* `Invoke-Command srv01… { klist -li 0x3e7 }` shows old tickets; `Get-ADUser <you> -Properties MemberOf, AccountNotDelegated`.
- *Root cause:* S4U2Proxy uses SRV01's cached TGT, issued before the change; delegation is prohibited for protected/sensitive accounts.
- *Fix:* purge SRV01's system tickets (or wait/reboot); use an account allowed to delegate.

**Fault H — gMSA endpoint fails to register / start**

- *Break it:* register the FileOps gMSA configuration before running `Install-ADServiceAccount` on SRV01, or with `PrincipalsAllowedToRetrieveManagedPassword` naming another host.
- *Symptoms:* connecting to FileOps fails with an error that the group managed service account could not be used/logon failed.
- *Diagnose:* `Invoke-Command srv01… { Test-ADServiceAccount gmsaJeaFileOps }` returns `False`.
- *Root cause:* SRV01$ cannot retrieve the gMSA password.
- *Fix:* correct the principals attribute, `klist purge -li 0x3e7`, `Install-ADServiceAccount`, then re-register the endpoint.

## 12. Final Solution

SRV01 is reachable by name with Kerberos again (no HTTP SPN on svc-web); connections by IP are documented as
NTLM-only and not used. CredSSP is disabled on both sides; the double hop to `\\SRV02\Deploy` works through RBCD
(`SRV02.PrincipalsAllowedToDelegateToAccount = SRV01$`). The FileOps JEA endpoint runs as `CORP\gmsaJeaFileOps$`
and can read the share while operators remain constrained. The SOC alert is answered from 4104 events and
correlated logons. Scripts: [Invoke-LabRemotingFault.ps1](scripts/Invoke-LabRemotingFault.ps1) ·
[Test-LabRemotingPath.ps1](scripts/Test-LabRemotingPath.ps1) ·
[Find-LabSuspiciousScriptBlock.ps1](scripts/Find-LabSuspiciousScriptBlock.ps1).

## 13. Lessons Learned

- Diagnose from the bottom: an anonymous `Test-WSMan` success proves the path and listener, so the fault is authentication or authorization.
- A service principal name belongs to exactly one account. An HTTP SPN on a service account for a *server's own name* breaks WinRM to that server.
- Connecting by IP means NTLM: no mutual authentication. Use names (or HTTPS) and keep TrustedHosts empty in a domain.
- CredSSP solves the double hop by exporting your credentials; RBCD solves it without that risk and is administered on the resource.
- JEA virtual accounts are local; a gMSA gives the endpoint a scoped network identity.
- Script block logging sees the decoded code — encoding hides commands from people, not from 4104.

> **ملاحظة:** لا تستخدم CredSSP لحل مشكلة "القفزة المزدوجة"؛ استخدم التفويض المقيد المعتمد على المورد (RBCD).

### References

- Making the second hop in PowerShell Remoting: <https://learn.microsoft.com/powershell/scripting/security/remoting/ps-remoting-second-hop>
- JEA session configurations (gMSA): <https://learn.microsoft.com/powershell/scripting/security/remoting/jea/session-configurations>
- Script block logging: <https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_logging_windows>

## 14. Cleanup and Reset

```powershell
# SRV01
Invoke-Command srv01.corp.example.com {
    Unregister-PSSessionConfiguration -Name FileOps -Force
    Remove-Item C:\ProgramData\JEA\FileOps.pssc, 'C:\Program Files\WindowsPowerShell\Modules\LabJEA\RoleCapabilities\FileOps.psrc' -Force
    Uninstall-ADServiceAccount -Identity gmsaJeaFileOps
    Disable-WSManCredSSP -Role Server
}
# SRV02
Invoke-Command srv02.corp.example.com { Remove-SmbShare -Name Deploy -Force; Remove-Item C:\Deploy -Recurse -Force }
# DC01 / MGMT01
Set-ADComputer SRV02 -PrincipalsAllowedToDelegateToAccount $null
Remove-ADServiceAccount gmsaJeaFileOps -Confirm:$false
Remove-ADUser svc-web -Confirm:$false
Disable-WSManCredSSP -Role Client
klist purge
```

Keep the HelpDesk endpoint from Lab 01-02 unless you also clean up that lab. Alternatively revert DC01, SRV01,
SRV02 and MGMT01 together to the checkpoint taken before Task 0 (all DCs together). In GNS3 delete the project.
