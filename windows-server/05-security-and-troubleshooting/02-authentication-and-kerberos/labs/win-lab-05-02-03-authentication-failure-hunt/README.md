# Lab 05-02-03 — Authentication Failure Hunt: SPN, Time, Encryption Types, Delegation and Secure Channel

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-02-03-authentication-failure-hunt` |
| Track / Module | Windows Server — [05-02 Authentication and Kerberos](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 + Windows 11 Enterprise evaluations; completed Lab 05-02 state; not CML-Free compatible |
| Exam mapping | AZ-802 — 7.3.f Kerberos and authentication, 7.3.g secure channel and computer account trust, 7.2.d Time service, 6.2.i authentication protocols |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Work a multi-fault authentication incident from the user's symptom to root cause using `klist`, `setspn`, `w32tm`, `nltest`, `Test-ComputerSecureChannel` and the KDC events 4768/4769/4771.
- Distinguish *missing / wrong-account SPN*, *clock skew*, *encryption-type mismatch*, *non-delegable account* and *broken secure channel* from their evidence.
- Repair each fault with the least-privilege, least-disruptive fix and verify end to end.
- Write a short incident record with timeline, root causes and preventive actions.

## 2. Scenario

Monday 08:15 at `corp.example.com`: users get credential prompts on the reports portal `http://web.corp.example.com`
(SRV01), the helpdesk's remote report job from SRV01 to the file server SRV02 fails for alice only, SRV02 logs
"trust relationship" errors, and the monitoring shows SRV01's clock drifting. A weekend "cleanup" changed SPNs,
time settings, encryption types and accounts. The faults are **layered**: fixing one can reveal the next. You
are the on-call identity engineer.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS, KDC, PDC emulator (authoritative time) | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| SRV01 | IIS reports portal on gMSA `gmsa-web`, RBCD front end | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| SRV02 | Back-end file server (`Reports` share) | Windows Server 2025/2022 Standard | 2 / 2 GB | 1 |
| CL01 | User client and investigation host (RSAT) | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

Prerequisite: the working end state of [Lab 05-02](../win-lab-05-02-kerberos-spn-and-delegation/README.md)
(gMSA `gmsa-web` with `HTTP/web.corp.example.com`, A record `web`, RBCD SRV01 → SRV02, user `alice`).
Remove any NTLM deny GPO from Lab 05-02-02 first. Licences: Windows Server (180-day) and Windows 11 Enterprise
(90-day) evaluations. Not CML-Free compatible.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 (Win 11)<br/>10.0.100.50/24<br/>user alice"] -- "HTTP Kerberos<br/>HTTP/web" --> SRV01
    SRV01["SRV01<br/>10.0.100.20/24<br/>IIS on gmsa-web"] -- "SMB, RBCD<br/>cifs/srv02" --> SRV02["SRV02<br/>10.0.100.21/24<br/>Reports share"]
    DC01["DC01<br/>10.0.100.10/24<br/>KDC, PDC time"] -- "Ethernet / port1" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    SRV01 -- "Ethernet / port2" --- SW
    SRV02 -- "Ethernet / port3" --- SW
    CL01 -- "Ethernet / port4" --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (reserved) | 127.0.0.1 | KDC, PDC emulator |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | `web.corp.example.com` A record |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10 | File server |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 | Client |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, no router) | All nodes, untagged |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabAuthFaultInjection.ps1](scripts/Invoke-LabAuthFaultInjection.ps1) | DC01 (instructor) | Injects the five faults (the lab's initial state) |
| [scripts/Get-LabAuthEvidence.ps1](scripts/Get-LabAuthEvidence.ps1) | CL01 or DC01 | Read-only evidence: failed 4768/4769/4771 with decoded codes, NETLOGON, Kerberos client errors, clock offset, secure channel |

The working baseline comes from Lab 05-02's [scripts](../win-lab-05-02-kerberos-spn-and-delegation/README.md#7-configuration-files);
the faults exist only in the injection script.

## 8. Implementation Steps

**Task 1 — Baseline and checkpoints (instructor)**

On CL01 as alice confirm the portal opens without a prompt and `klist` shows `HTTP/web.corp.example.com` with
AES256. On the Hyper-V host: `Checkpoint-VM -Name DC01, SRV01, SRV02, CL01 -SnapshotName 'pre-05-02-03'`.

**Task 2 — Inject (instructor, DC01)**

```powershell
.\Invoke-LabAuthFaultInjection.ps1 -Fault All -WhatIf
.\Invoke-LabAuthFaultInjection.ps1 -Fault All
```

Restart CL01 so the encryption-type value is read and no old tickets survive.

**Task 3 — Triage from the symptom (learner, CL01)**

```powershell
klist purge
klist get HTTP/web.corp.example.com
setspn -Q HTTP/web.corp.example.com
setspn -X -F                          # forest-wide duplicate SPN search
.\Get-LabAuthEvidence.ps1 -ComputerName SRV01, SRV02, CL01 -Minutes 30 | Sort-Object Time | Format-Table -Wrap
```

Build a table: symptom → evidence → hypothesis. Work one fault at a time and re-test after each fix.

**Task 4 — SPN on the wrong account (DC01)**

```powershell
Set-ADComputer -Identity SRV02 -ServicePrincipalNames @{ Remove = 'HTTP/web.corp.example.com' }
Set-ADServiceAccount -Identity gmsa-web -ServicePrincipalNames @{ Add = 'HTTP/web.corp.example.com' }
```

**Task 5 — Time (SRV01)**

```powershell
w32tm /query /status
w32tm /query /configuration | Select-String Type
w32tm /config /syncfromflags:domhier /update
Restart-Service w32time
w32tm /resync /rediscover
w32tm /stripchart /computer:dc01.corp.example.com /samples:3 /dataonly
```

**Task 6 — Encryption types (DC01, then CL01)**

```powershell
Get-ADServiceAccount gmsa-web -Properties msDS-SupportedEncryptionTypes, KerberosEncryptionType
Set-ADServiceAccount -Identity gmsa-web -KerberosEncryptionType AES128, AES256
```

The CL01 AES-only value is a **valid** hardening; the account was wrong, not the client. Keep the client setting.

**Task 7 — Delegation (DC01)** — alice is a normal user and must be delegable for this app:

```powershell
Get-ADUser alice -Properties AccountNotDelegated, MemberOf
Set-ADAccountControl -Identity alice -AccountNotDelegated $false
```

(Check first that alice is not in *Protected Users*: membership has the same effect and is correct for admins.)

**Task 8 — Secure channel (SRV02 console, local admin)**

```powershell
Test-ComputerSecureChannel -Verbose
nltest /sc_verify:corp.example.com
Test-ComputerSecureChannel -Repair -Credential (Get-Credential CORP\adm0-alice)
# alternative: Reset-ComputerMachinePassword -Server DC01 -Credential (Get-Credential)
```

**Task 9 — End-to-end test and incident record** — as alice on CL01: `klist purge`, open the portal,
run the report job; then write the record (timeline from the evidence output, five root causes, fixes, and the
preventive control for each: SPN change control, time monitoring, encryption-type standard, delegation review,
VM checkpoint policy).

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `setspn -Q HTTP/web.corp.example.com` | CL01 | Registered only on `gmsa-web` |
| `klist get HTTP/web.corp.example.com` | CL01 | Ticket obtained, `AES-256-CTS-HMAC-SHA1-96` |
| `w32tm /stripchart /computer:dc01 /samples:3 /dataonly` | SRV01 | Offset below a few hundred ms; `w32tm /query /source` = DC01 |
| `nltest /sc_verify:corp.example.com` | SRV02 | `Trusted DC Connection Status Status = 0 0x0 NERR_Success` |
| `Get-ADUser alice -Properties AccountNotDelegated` | DC01 | `False` |
| `Invoke-Command -ComputerName SRV01 { Get-ChildItem \\srv02\Reports }` | CL01 as alice | Double hop works via RBCD |
| `.\Get-LabAuthEvidence.ps1 -ComputerName SRV01, SRV02, CL01 -Minutes 10` | CL01 | No new failures; secure channel True everywhere |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Get-LabAuthEvidence.ps1 -ComputerName SRV01, SRV02, CL01 -Minutes 30 | Sort-Object Time | Format-Table -Wrap

Source Time                Event         Detail
------ ----                -----         ------
DC01   12/09/2026 08:02:10 4771          SRV01$ ->  from ::ffff:10.0.100.20: 0x25 (Clock skew too great), ticket enc
DC01   12/09/2026 08:03:44 5722          The session setup from the computer SRV02 failed to authenticate. ...
SRV02  12/09/2026 08:03:44 3210          NETLOGON: This computer could not authenticate with \\DC01.corp.example.com ...
CL01   12/09/2026 08:05:02 4             Microsoft-Windows-Security-Kerberos: The Kerberos client received a KRB_AP_ERR_MODIFIED error from the server srv02$ ...
SRV01  12/09/2026 08:10:17 Clock         Offset seen from CL01 : 08:10:17, +480.0012345s
SRV02  12/09/2026 08:10:18 SecureChannel Remoting failed: ... Kerberos authentication failed ...
```

```text
PS C:\> nltest /sc_verify:corp.example.com          # SRV02 after the repair
Flags: b0 HAS_IP  HAS_TIMESERV
Trusted DC Name \\DC01.corp.example.com
Trusted DC Connection Status Status = 0 0x0 NERR_Success
Trust Verification Status = 0 0x0 NERR_Success
The command completed successfully
```

## 11. Troubleshooting Scenarios

| # | Fault (injected) | Symptoms | Diagnostic evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | `SpnMoved` | Portal prompts for credentials / 401; Kerberos client event 4 *KRB_AP_ERR_MODIFIED* naming `srv02$` | `setspn -Q HTTP/web.corp.example.com` returns SRV02; `setspn -X` shows no duplicate | Ticket is encrypted with SRV02's key; IIS (running as gmsa-web) cannot decrypt it | Move the SPN back to gmsa-web (Task 4), `klist purge` |
| B | `TimeSkew` | SRV01 cannot authenticate to the DC; clients get *KRB_AP_ERR_SKEW* from the portal | 4771 code `0x25`; `w32tm /query /status` *Source: Local CMOS Clock*; offset +480 s | Time service set to `NoSync`; skew > 5 minutes (Kerberos policy) | Restore domain hierarchy sync (Task 5) |
| C | `EncryptionType` (visible after A) | `klist get` fails with *KDC has no support for encryption type* | 4769 failure `0xE`; account `msDS-SupportedEncryptionTypes = 4` (RC4) | Account RC4-only, client AES-only | Set AES on the account (Task 6); gMSA keys rotate automatically |
| D | `Delegation` | Report job fails only for alice: *Access denied* on `\\srv02\Reports` from SRV01 | `Get-ADUser alice -Properties AccountNotDelegated`; on SRV01 `klist` for alice lacks `cifs/srv02` ticket; other users work | User marked sensitive — no S4U2Proxy for this user | Clear the flag (Task 7) — only for non-privileged users |
| E | `SecureChannel` | SRV02: *trust relationship failed*; access to SRV02 also shows KRB_AP_ERR_MODIFIED | NETLOGON 3210 on SRV02, 5722 on DC01; `Test-ComputerSecureChannel` False | DC and SRV02 disagree on the machine password (in real life: old checkpoint/backup restored, duplicate name) | `Test-ComputerSecureChannel -Repair` or `Reset-ComputerMachinePassword` (Task 8); no rejoin needed |

**Why A and E look alike:** both produce *KRB_AP_ERR_MODIFIED* — a service ticket the target cannot decrypt.
The difference is *which* account holds the key: `setspn -Q` answers A, `nltest /sc_verify` answers E.

## 12. Final Solution

`HTTP/web.corp.example.com` is registered only on gmsa-web; gmsa-web supports AES128/AES256; SRV01 synchronises time
from the domain hierarchy (DC01 as PDC emulator); alice is delegable again while admins stay protected; SRV02's secure
channel is repaired; CL01 keeps its AES-only Kerberos client hardening. The incident record lists five root causes and
preventive controls. Scripts: [Invoke-LabAuthFaultInjection.ps1](scripts/Invoke-LabAuthFaultInjection.ps1) ·
[Get-LabAuthEvidence.ps1](scripts/Get-LabAuthEvidence.ps1).

## 13. Lessons Learned

- Start from the user's error, then let evidence pick the layer: name → SPN → ticket → time → keys → delegation → trust.
- KDC failure codes in 4768/4769/4771 (0x7, 0xE, 0x18, 0x25) are the fastest classifier; collect them centrally (see Module 05-04).
- `KRB_AP_ERR_MODIFIED` means "wrong key", which can be a misplaced SPN *or* a broken machine password.
- Fix the account, not the hardened client, when encryption types disagree.
- Secure channels break most often after restoring old VM checkpoints or backups — repair, do not rejoin.

> **ملاحظة:** الخطأ KRB_AP_ERR_MODIFIED يعني أن الخدمة لا تملك المفتاح الصحيح؛ تحقّق من مكان الـ SPN أولًا ثم من القناة الآمنة (secure channel).

## 14. Cleanup and Reset

**Option A — revert checkpoints (recommended).** Shut down all four VMs and restore `pre-05-02-03` on **all of
them together** (restoring only some VMs recreates the secure-channel and time faults).

**Option B — undo remaining changes manually** (if you fixed everything but want the client back to defaults):

```powershell
# CL01 - remove the AES-only client value (optional; it is a valid hardening)
Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters' -Name SupportedEncryptionTypes
# all members
klist purge
w32tm /resync
```

Then clean up the Lab 05-02 objects as described in its section 14 if you are done with the module.

**Option C — tear down.** Delete the VMs or the GNS3 project (`python3 tools/gns3_lab.py` / `tools/gns3_launcher.py`).
