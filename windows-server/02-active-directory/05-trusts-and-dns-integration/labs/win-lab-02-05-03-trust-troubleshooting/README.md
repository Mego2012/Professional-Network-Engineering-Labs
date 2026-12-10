# Lab 02-05-03 — Forest Trust Troubleshooting: Name Suffix Routing, Kerberos Time Skew, Trust Password and Secure Channel Faults

**Scope:** Modern — Windows Server 2022/2025 AD DS forest trusts; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-05-03-trust-troubleshooting` |
| Track / Module | Windows Server — [02-05 Trusts and DNS Integration](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Windows 11 Enterprise evaluation (90 days), two-forest topology from Lab 02-05, Hyper-V recommended; not CML-Free compatible |
| Exam mapping | AZ-802 — forest trusts, multi-forest users, DNS integration, Kerberos/authentication and secure channel troubleshooting; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Build a repeatable **trust triage** with `Get-ADTrust`, `nltest /dsgetdc`, `nltest /sc_verify`, `netdom trust /verify`, `w32tm /stripchart`, `klist` and `Test-ComputerSecureChannel`.
- Fix a partner **UPN suffix that is not routed** across the forest trust (name suffix routing).
- Diagnose **Kerberos clock skew** (`KRB_AP_ERR_SKEW`) between forests and restore a correct time hierarchy on the partner PDC.
- Repair a **trust password mismatch** with `netdom trust /resetOneSide` on both sides — without deleting the trust.
- Repair a member server's **computer secure channel** (`Test-ComputerSecureChannel -Repair`).
- Separate DNS, time, trust and computer-account layers when several faults are present at once.

## 2. Scenario

Monday morning after a partner-side "identity cleanup" and a hypervisor maintenance window, partner engineers
cannot reach `\\SRV01\Partner`. Some fail only with their new e-mail-style logon name, some fail always, CORP
users report that SRV01 itself "lost its trust relationship", and the trust validation in *Active Directory Domains
and Trusts* fails. Four independent faults have been injected; find and fix each one, in an order that makes the
evidence trustworthy. Prerequisite: the completed two-forest lab
[Lab 02-05](../win-lab-02-05-forest-trust-dns/README.md) (forest trust, selective authentication, `GG-Partner-Engineers`,
share `Partner` on SRV01).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01, DC02 | CORP DCs/DNS (DC01 = PDC) | Windows Server 2025 (from Lab 02-05) | 2 / 2–4 GB | 2 |
| SRV01 | CORP resource server | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| LABDC01 | LAB forest root DC/DNS/PDC | Windows Server 2025 | 2 / 2 GB | 1 |
| CL01 | CORP Windows 11 client | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Segment | Hyper-V private virtual switch | — | 1 |

Evaluation media is enough. Fault B needs the hypervisor's guest time synchronisation disabled for LABDC01
(Hyper-V: *Time Synchronization* integration service; VMware Tools / VirtualBox Guest Additions have their own
setting). **Not CML-Free compatible** — CML ships no Windows images.

## 4. Topology

```mermaid
flowchart LR
    subgraph CORP["Forest corp.example.com (resources)"]
        DC01["DC01 10.0.100.10<br/>PDC (Fault C)"]
        DC02["DC02 10.0.100.11"]
        SRV01["SRV01 10.0.100.20<br/>\\\\SRV01\\Partner (Fault D)"]
        CL01["CL01 10.0.100.50<br/>Windows 11"]
    end
    subgraph LABF["Forest lab.example.net (accounts)"]
        LABDC01["LABDC01 10.0.100.30<br/>PDC (Faults A, B)"]
    end
    SW(("LAB-SW 10.0.100.0/24"))
    DC01 -- port1 --- SW
    DC02 -- port2 --- SW
    SRV01 -- port3 --- SW
    LABDC01 -- port4 --- SW
    CL01 -- port5 --- SW
    DC01 <== "two-way forest trust, CORP side selective authentication" ==> LABDC01
```

Authentication path for `pengineer1@labpartner.example.org` on CL01 → SRV01:

```mermaid
sequenceDiagram
    participant CL01
    participant DC01 as DC01 (CORP KDC)
    participant LABDC01 as LABDC01 (LAB KDC)
    participant SRV01
    CL01->>DC01: AS-REQ for UPN pengineer1@labpartner.example.org
    DC01-->>CL01: referral only if *.labpartner.example.org is routed (Fault A)
    CL01->>LABDC01: AS-REQ / TGS-REQ (clock within 5 min - Fault B)
    LABDC01-->>CL01: referral TGT for CORP (inter-forest key - Fault C)
    CL01->>DC01: TGS-REQ for cifs/srv01 (Allowed to Authenticate checked)
    DC01-->>CL01: service ticket (SRV01 key from AD - Fault D)
    CL01->>SRV01: AP-REQ
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | Domain |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | corp.example.com |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | corp.example.com |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | corp.example.com |
| LABDC01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.30, 127.0.0.1 | lab.example.net |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | corp.example.com |

## 6. VLAN Table

No 802.1Q VLANs — all VMs attach untagged to the private virtual switch `LAB-SW` (VMware: one VMnet; VirtualBox:
internal network; GNS3: one Ethernet switch node). Both forests share the segment to keep the lab small.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabTrustFault.ps1](scripts/Invoke-LabTrustFault.ps1) | LABDC01 (A, B), DC01 (C, D) — instructor | Injects the four faults; `-WhatIf`; trust password prompted with `Read-Host -AsSecureString` |
| [scripts/Test-LabTrustHealth.ps1](scripts/Test-LabTrustHealth.ps1) | DC01 | Read-only: trust attributes, partner SRV records, DC locator, trust secure channel, time offset, name suffixes, SRV01 secure channel |

Scripts from Lab 02-05 (`Add-LabConditionalForwarder.ps1`, `Grant-LabAllowedToAuthenticate.ps1`) remain useful for
comparison. Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 0 — Baseline and fault injection (instructor)**

Add CL01 to `corp.example.com` (`Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart`).
Take a checkpoint of all five VMs, then capture a healthy baseline and inject the faults:

```powershell
# DC01
.\Test-LabTrustHealth.ps1 | Export-Clixml C:\Lab\trust-baseline.xml
# Hyper-V host (needed for Fault B)
Disable-VMIntegrationService -VMName LABDC01 -Name 'Time Synchronization'
# LABDC01 as LAB\Administrator
.\Invoke-LabTrustFault.ps1 -Fault A -WhatIf
.\Invoke-LabTrustFault.ps1 -Fault A
.\Invoke-LabTrustFault.ps1 -Fault B
# DC01 as CORP Enterprise Admin
.\Invoke-LabTrustFault.ps1 -Fault C          # prompts for a throw-away trust password
.\Invoke-LabTrustFault.ps1 -Fault D
```

**Task 1 — Reproduce the user symptoms (CL01, logged on as a CORP user)**

```powershell
net use \\srv01.corp.example.com\Partner /user:LAB\pengineer1 *
net use \\srv01.corp.example.com\Partner /user:pengineer1@labpartner.example.org *
net use \\dc01.corp.example.com\NETLOGON          # CORP user - tests SRV01 vs DC behaviour
klist
```

Record each error text (for example *The trust relationship between this workstation and the primary domain failed*,
*There are currently no logon servers available*, *The user name or password is incorrect*).

**Task 2 — Triage from DC01 (bottom-up)**

```powershell
.\Test-LabTrustHealth.ps1 | Format-Table -AutoSize -Wrap
Compare-Object (Import-Clixml C:\Lab\trust-baseline.xml) (.\Test-LabTrustHealth.ps1) -Property Check, Status
Get-WinEvent -LogName System -MaxEvents 50 | Where-Object ProviderName -in 'Microsoft-Windows-Security-Kerberos', 'NETLOGON' |
    Format-Table TimeCreated, Id, ProviderName, Message -Wrap
```

Work the layers in order: DNS/DC locator → time → trust secret → computer secure channels → name suffixes →
authorization. Fixing time first avoids chasing Kerberos errors that are only side effects.

**Task 3 — Fix time on the partner PDC (Fault B)**

```powershell
# LABDC01 - the forest root PDC must sync from a reliable source, here DC01 for the lab
w32tm /query /status
w32tm /config /manualpeerlist:10.0.100.10,0x8 /syncfromflags:manual /reliable:yes /update
Restart-Service w32time
w32tm /resync /rediscover
w32tm /stripchart /computer:dc01.corp.example.com /samples:3 /dataonly
klist purge
```

Leave the Hyper-V Time Synchronization integration service disabled on DCs that have a proper NTP hierarchy, or
re-enable it consistently — but never let two sources fight over a DC's clock.

**Task 4 — Fix the trust password (Fault C)**

`nltest /sc_verify:lab.example.net` and `netdom trust corp.example.com /domain:lab.example.net /verify` fail on DC01.
Reset the trust password to the **same** new value on both sides (each command prompts for its admin password):

```powershell
# DC01 (CORP side)
netdom trust corp.example.com /domain:lab.example.net /resetOneSide /passwordT:<new-trust-password> /userO:CORP\Administrator /passwordO:*
# LABDC01 (LAB side)
netdom trust lab.example.net /domain:corp.example.com /resetOneSide /passwordT:<new-trust-password> /userO:LAB\Administrator /passwordO:*
# verify both directions from DC01
netdom trust corp.example.com /domain:lab.example.net /verify /twoway /userD:LAB\Administrator /passwordD:*
nltest /sc_verify:lab.example.net
```

Type the trust password only at the console — never store it in a script or ticket. Windows changes it again
automatically after the reset.

**Task 5 — Repair SRV01's secure channel (Fault D)**

Remoting to SRV01 fails, so use the VM console (local Administrator):

```powershell
Test-ComputerSecureChannel -Verbose                       # False
nltest /sc_query:corp.example.com
Test-ComputerSecureChannel -Repair -Server dc01.corp.example.com -Credential (Get-Credential CORP\Administrator)
klist -li 0x3e7 purge
Test-ComputerSecureChannel                                 # True
```

`Reset-ComputerMachinePassword -Server dc01.corp.example.com -Credential (Get-Credential)` is an alternative. Do
**not** unjoin and rejoin the domain as a first reaction: it needs a local account, a reboot and often a pre-staged
computer object, while the repair keeps the existing account, its SID, group memberships and ACEs.

**Task 6 — Route the new UPN suffix (Fault A)**

```powershell
# DC01
netdom trust corp.example.com /domain:lab.example.net /namesuffixes:lab.example.net
```

If `*.labpartner.example.org` is not listed, open *Active Directory Domains and Trusts* → `corp.example.com` →
*Properties* → *Trusts* → `lab.example.net` → *Properties* → *Name Suffix Routing* → **Refresh**; the suffix appears as
*New* / disabled. Enable it there, or with the index shown by netdom:

```powershell
netdom trust corp.example.com /domain:lab.example.net /namesuffixes:lab.example.net /togglesuffix:2
netdom trust corp.example.com /domain:lab.example.net /namesuffixes:lab.example.net
```

**Task 7 — Prove the fix (CL01)**

```powershell
net use * /delete /y
klist purge
net use \\srv01.corp.example.com\Partner /user:pengineer1@labpartner.example.org *
net use \\dc02.corp.example.com\NETLOGON /user:LAB\pengineer1 *      # must still FAIL - selective authentication
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Whole report | `Test-LabTrustHealth.ps1 \| Where-Object Status -eq 'FAIL'` on DC01 | no output |
| Trust attributes | `Get-ADTrust lab.example.net \| Format-List Direction, ForestTransitive, SelectiveAuthentication` | `BiDirectional`, `True`, `True` |
| Trust secure channel | `nltest /sc_verify:lab.example.net` | `Trust Verification Status = 0 0x0 NERR_Success` |
| Time | `w32tm /stripchart /computer:labdc01.lab.example.net /samples:3 /dataonly` | offset well under 300 s |
| Suffix routing | `netdom trust corp.example.com /domain:lab.example.net /namesuffixes:lab.example.net` | `*.labpartner.example.org` Enabled |
| SRV01 channel | `Invoke-Command srv01 { Test-ComputerSecureChannel }` | `True` |
| UPN logon | `net use \\srv01.corp.example.com\Partner /user:pengineer1@labpartner.example.org *` on CL01 | success |
| Selective auth still enforced | `net use \\dc02.corp.example.com\NETLOGON /user:LAB\pengineer1 *` | fails |

## 10. Expected Output

Representative output before the fixes (not captured from a run; error texts vary by build):

```text
PS C:\Lab> .\Test-LabTrustHealth.ps1 | Format-Table Check, Status, Detail -AutoSize -Wrap

Check      Status Detail
-----      ------ ------
Trust      OK     Direction=BiDirectional ForestTransitive=True SelectiveAuth=True SIDFilteringQuarantined=False TGTDelegation=False
DNS        OK     _ldap._tcp.dc._msdcs.lab.example.net -> labdc01.lab.example.net
DNS        OK     _kerberos._tcp.lab.example.net -> labdc01.lab.example.net
DcLocator  OK     DC: \\labdc01.lab.example.net Address: \\10.0.100.30
SecureChan FAIL   Trust Verification Status = 5 0x5 ERROR_ACCESS_DENIED
Time       FAIL   Offset to labdc01.lab.example.net: 600.4 s
Suffixes   INFO   Name, Type, Status | 1. *.lab.example.net, Name Suffix, Enabled
Resource   FAIL   Connecting to remote server srv01.corp.example.com failed ... the security database on the server does not have a computer account for this workstation trust relationship
```

After all fixes:

```text
C:\> nltest /sc_verify:lab.example.net
Flags: b0 HAS_IP  HAS_TIMESERV
Trusted DC Name \\labdc01.lab.example.net
Trusted DC Connection Status Status = 0 0x0 NERR_Success
Trust Verification Status = 0 0x0 NERR_Success
The command completed successfully
```

## 11. Troubleshooting Scenarios

**Fault A — New partner UPN suffix not routed**

- *Symptoms:* `LAB\pengineer1` works but `pengineer1@labpartner.example.org` fails from CORP machines with *user name or password is incorrect*.
- *Diagnose:* `Get-ADForest lab.example.net | Select-Object UPNSuffixes` (on LABDC01) shows the new suffix;
  `netdom trust ... /namesuffixes:lab.example.net` on DC01 does not list it as Enabled.
- *Root cause:* the CORP KDC routes UPN logons into a trusted forest only for suffixes enabled in the trust's
  name suffix routing; suffixes added after trust creation start as new/disabled (and conflicting suffixes are never routed).
- *Fix:* Refresh the Name Suffix Routing list and enable `*.labpartner.example.org` (Task 6).

**Fault B — Partner PDC clock 10 minutes ahead**

- *Symptoms:* every cross-forest Kerberos logon fails; NTLM with `LAB\pengineer1` may still work, which hides the problem;
  Kerberos event *KRB_AP_ERR_SKEW* in the System log.
- *Diagnose:* `w32tm /stripchart /computer:labdc01.lab.example.net /dataonly` from DC01; `w32tm /query /source` on
  LABDC01 shows `Local CMOS Clock`; host integration service state with `Get-VMIntegrationService -VMName LABDC01`.
- *Root cause:* the forest root PDC of LAB has no time source and its clock drifted beyond the 5-minute Kerberos tolerance.
- *Fix:* configure a manual peer on the LAB PDC and resync (Task 3).

**Fault C — Trust password reset on one side**

- *Symptoms:* trust validation fails; cross-forest referrals fail even with correct time; `nltest /sc_verify` returns access denied.
- *Diagnose:* `nltest /sc_verify:lab.example.net`, `netdom trust ... /verify /twoway`; NETLOGON events on DC01 about the trusted domain.
- *Root cause:* the inter-forest trust secret (trustAuthIncoming/Outgoing on the trustedDomain objects) no longer matches on both sides.
- *Fix:* `netdom trust /resetOneSide` with the same `/passwordT` on both sides (Task 4) — recreating the trust would lose the selective-authentication ACEs.

**Fault D — SRV01 secure channel broken**

- *Symptoms:* CORP and LAB users alike fail to reach SRV01; remoting to SRV01 fails; on SRV01 domain logons fail
  with *the trust relationship between this workstation and the primary domain failed*.
- *Diagnose:* `Test-ComputerSecureChannel` and `nltest /sc_query:corp.example.com` on SRV01; `Get-ADComputer SRV01 -Properties PasswordLastSet` on DC01 shows a fresh timestamp nobody expected.
- *Root cause:* the machine password in AD no longer matches SRV01's local LSA secret, so SRV01 cannot decrypt service tickets or build a secure channel.
- *Fix:* `Test-ComputerSecureChannel -Repair -Credential` on the console (Task 5).

**Fault E (common mistake) — "Fixing" selective authentication by switching to forest-wide authentication**

- *Symptoms:* after the change partner users can authenticate to every CORP server, including DCs.
- *Diagnose:* `Get-ADTrust lab.example.net | Select-Object SelectiveAuthentication` returns `False`.
- *Root cause:* the real faults were elsewhere; widening authentication only masks them and removes the authentication firewall.
- *Fix:* `netdom trust corp.example.com /domain:lab.example.net /selectiveauth:yes`, then fix the actual layer.

## 12. Final Solution

LABDC01 syncs time from DC01 (offset under one second); the trust password was reset to the same value on both sides
and `nltest /sc_verify:lab.example.net` returns `NERR_Success`; SRV01's secure channel was repaired in place;
`*.labpartner.example.org` is enabled in name suffix routing on the CORP side; selective authentication stays on and
only SRV01 accepts `LAB\GG-Partner-Engineers`. `Test-LabTrustHealth.ps1` reports no FAIL. Scripts:
[Invoke-LabTrustFault.ps1](scripts/Invoke-LabTrustFault.ps1) · [Test-LabTrustHealth.ps1](scripts/Test-LabTrustHealth.ps1).

## 13. Lessons Learned

- Troubleshoot trusts bottom-up: DNS → time → trust secret → computer secure channels → name suffixes → authorization.
- Each forest root PDC needs a reliable time source; Kerberos breaks across forests at 5 minutes of skew.
- New UPN suffixes in a partner forest are not routed automatically — make enabling them part of the change process.
- Trust and machine secrets can be reset in place (`netdom /resetOneSide`, `Test-ComputerSecureChannel -Repair`); deleting and recreating objects loses ACLs.
- Never "fix" a trust by removing selective authentication or SID filtering.

> **ملاحظة:** افحص الثقة من الأسفل إلى الأعلى: DNS ثم الوقت ثم كلمة مرور الثقة ثم القناة الآمنة للحاسوب ثم توجيه لواحق الأسماء، ولا تعطّل المصادقة الانتقائية لإخفاء المشكلة.

### References

- Netdom trust: <https://learn.microsoft.com/windows-server/administration/windows-commands/netdom-trust>
- Nltest: <https://learn.microsoft.com/windows-server/administration/windows-commands/nltest>
- Test-ComputerSecureChannel: <https://learn.microsoft.com/powershell/module/microsoft.powershell.management/test-computersecurechannel>
- Windows Time service tools: <https://learn.microsoft.com/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings>
- Get-ADTrust: <https://learn.microsoft.com/powershell/module/activedirectory/get-adtrust>

## 14. Cleanup and Reset

Fastest: revert DC01, DC02, SRV01, LABDC01 and CL01 **together** to the checkpoint from Task 0 (reverting DCs
individually causes trust and machine-password mismatches — exactly the faults of this lab). Otherwise:

```powershell
# LABDC01 - remove the lab UPN suffix and restore the user's UPN
Set-ADUser -Identity pengineer1 -UserPrincipalName 'pengineer1@lab.example.net'
Set-ADForest -Identity lab.example.net -UPNSuffixes @{ Remove = 'labpartner.example.org' }
# Hyper-V host - re-enable guest time sync only if that is your standard for this VM
Enable-VMIntegrationService -VMName LABDC01 -Name 'Time Synchronization'
# CL01 - remove the test computer from the domain if it is not needed any more
Remove-Computer -UnjoinDomainCredential (Get-Credential CORP\Administrator) -Restart
```

On DC01 disable the now-orphaned suffix entry in Name Suffix Routing (Refresh removes it), delete
`C:\Lab\trust-baseline.xml`, and run `Test-LabTrustHealth.ps1` once more. To remove the trust and partner forest
entirely, follow section 14 of [Lab 02-05](../win-lab-02-05-forest-trust-dns/README.md). In GNS3 delete the project.
