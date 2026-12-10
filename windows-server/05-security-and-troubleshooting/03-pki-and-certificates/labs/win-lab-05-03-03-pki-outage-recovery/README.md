# Lab 05-03-03 — PKI Outage: Expired CRL, Broken AIA and a Sub-CA on Hold — Diagnosis and Recovery

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-03-03-pki-outage-recovery` |
| Track / Module | Windows Server — [05-03 PKI and Certificates](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 180 minutes (plus 90 minutes waiting time after injection) |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 + Windows 11 Enterprise evaluations; the PKI from Labs 05-03 and 05-03-02; not CML-Free compatible |
| Exam mapping | Supplementary — AD CS operations are outside the AZ-80x blueprints; supports certificate-dependent AZ-802 topics (LDAPS, SMB over QUIC) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Back up a certification authority (database, key, configuration) before touching it.
- Diagnose a multi-fault PKI outage with `certutil -verify -urlfetch`, `pkiview.msc`, the CAPI2 log and CA service state.
- Recover from an **expired CRL** on an issuing CA that has been down, a **broken AIA** publication and an issuing CA certificate wrongly placed **on hold** by the offline root.
- Clear client caches correctly and write a PKI operations runbook with monitoring thresholds.

## 2. Scenario

Monday morning at `corp.example.com`: HTTPS to `web.corp.example.com` shows revocation errors, VPN and Wi-Fi
certificate checks fail, and LDAPS clients log chain errors. Over the weekend the issuing CA server was shut down for
"maintenance", somebody "tidied up" the CertEnroll folder, and the root CA was booted for a routine CRL refresh by an
operator who used the wrong serial number. You must restore trust without re-issuing every certificate.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS (`pki` CNAME) | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| CA-ROOT01 | Offline standalone root `CORP-ROOT-CA` (workgroup) | Windows Server 2025/2022 Standard | 1 / 2 GB | 1 |
| CA-ISS01 | Enterprise issuing CA `CORP-ISSUING-CA01`, IIS `/CertEnroll` | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| SRV01 | HTTPS server with the `CorpWebServer` certificate from Lab 05-03-02 | Windows Server 2025/2022 Standard | 2 / 2 GB | 1 |
| CL01 | Client, investigation host | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

The transfer VHDX `E:\PKI-Transfer` from Lab 05-03 moves files to and from the offline root. A second data disk
`E:` (or any folder outside C:) on CA-ISS01 holds the CA backup. Licences: Windows Server evaluation (180 days),
Windows 11 Enterprise evaluation (90 days). Six nodes; not CML-Free compatible (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    ROOT["CA-ROOT01 (offline)<br/>10.0.100.30/24<br/>CORP-ROOT-CA"] -. "transfer VHDX<br/>root CRL" .- ISS
    ISS["CA-ISS01<br/>10.0.100.31/24<br/>CORP-ISSUING-CA01<br/>http://pki.corp.example.com/CertEnroll"] -- "Ethernet / port3" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    DC01["DC01<br/>10.0.100.10/24"] -- "Ethernet / port1" --- SW
    ROOT -- "Ethernet / port2<br/>(disconnected)" --- SW
    SRV01["SRV01<br/>10.0.100.20/24<br/>HTTPS web"] -- "Ethernet / port4" --- SW
    CL01["CL01 (Win 11)<br/>10.0.100.50/24"] -- "Ethernet / port5" --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS | Notes |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 | CNAME `pki` → `ca-iss01.corp.example.com` |
| CA-ROOT01 | Ethernet | 10.0.100.30/24 | none | Workgroup, NIC disconnected |
| CA-ISS01 | Ethernet | 10.0.100.31/24 | 10.0.100.10 | CDP/AIA web server |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 | `web.corp.example.com` |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10 | Client |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved) | All nodes; CA-ROOT01 only during file transfer |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Backup-LabCertificationAuthority.ps1](scripts/Backup-LabCertificationAuthority.ps1) | CA-ISS01, CA-ROOT01 | Database + key backup (password from a secure prompt), registry, templates |
| [scripts/Test-LabCertificateChain.ps1](scripts/Test-LabCertificateChain.ps1) | CL01, SRV01 | Read-only `certutil -verify -urlfetch` summary of CDP/AIA/revocation problems |
| [scripts/Invoke-LabPkiFaultInjection.ps1](scripts/Invoke-LabPkiFaultInjection.ps1) | CA-ISS01, CA-ROOT01 (instructor) | Injects the three faults (initial state of the exercise) |

## 8. Implementation Steps

**Task 1 — Healthy baseline and backups (before any fault)**

```powershell
# CA-ISS01
.\Backup-LabCertificationAuthority.ps1 -WhatIf
.\Backup-LabCertificationAuthority.ps1 -BackupRoot E:\CABackup
# CL01 - export the web certificate and the issuing CA certificate for later tests
certutil -urlcache * delete
.\Test-LabCertificateChain.ps1 -Path C:\LabPki\web.cer
```

Export `web.cer` from SRV01 (`Export-Certificate -Cert Cert:\LocalMachine\My\<thumbprint> -FilePath \\cl01\c$\LabPki\web.cer`)
and record the healthy result. Checkpoint all VMs as `pre-05-03-03`.

**Task 2 — Inject (instructor)**

```powershell
# CA-ISS01 - at least 90 minutes before the learners start
.\Invoke-LabPkiFaultInjection.ps1 -Fault ShortCrl, BrokenAia -WhatIf
.\Invoke-LabPkiFaultInjection.ps1 -Fault ShortCrl, BrokenAia
# CA-ROOT01 (transfer disk attached)
.\Invoke-LabPkiFaultInjection.ps1 -Fault HoldSubCa
```

Copy the new root CRL from the transfer disk to `C:\Windows\System32\CertSrv\CertEnroll` on CA-ISS01 (the
"routine refresh"). After 90 minutes the issuing CA CRL has expired.

**Task 3 — Triage (learner, CL01)**

```powershell
certutil -urlcache * delete
.\Test-LabCertificateChain.ps1 -Path C:\LabPki\web.cer | Format-List
certutil -url C:\LabPki\web.cer          # GUI: retrieve CRLs/AIA one by one
Invoke-WebRequest http://pki.corp.example.com/CertEnroll/ -UseBasicParsing | Select-Object StatusCode
```

Enable and read the CAPI2 log: `wevtutil sl Microsoft-Windows-CAPI2/Operational /e:true`, repeat the test, then
`Get-WinEvent -LogName Microsoft-Windows-CAPI2/Operational -MaxEvents 50` (events 11 *Build chain*, 53 *Verify revocation*,
30 *Verify chain policy*). On CA-ISS01 open `pkiview.msc`. Write down every finding before fixing anything.

**Task 4 — Recover the root/sub-CA trust first (CA-ROOT01)** — the hold breaks every certificate below the issuing CA:

```powershell
certutil -view -restrict "Disposition=21" -out "SerialNumber,CommonName,RevokedReason"   # 21 = revoked
certutil -revoke <serial-of-CORP-ISSUING-CA01> unrevoke
certutil -crl
Copy-Item C:\Windows\System32\CertSrv\CertEnroll\CORP-ROOT-CA.crl E:\PKI-Transfer\ -Force
```

Only reason **6 (Certificate Hold)** can be undone with `unrevoke`. Any other reason means building a new issuing CA
certificate and re-issuing leaf certificates — that is the real-world cost of a wrong serial number.

**Task 5 — Bring the issuing CA back and publish a fresh CRL (CA-ISS01)**

```powershell
Copy-Item E:\PKI-Transfer\CORP-ROOT-CA.crl C:\Windows\System32\CertSrv\CertEnroll\ -Force
Get-Content C:\LabPkiFault\original-settings.txt
certutil -setreg CA\CRLPeriodUnits 1
certutil -setreg CA\CRLPeriod Weeks
certutil -setreg CA\CRLOverlapUnits 12
certutil -setreg CA\CRLOverlapPeriod Hours
certutil -setreg CA\CRLDeltaPeriodUnits 1
Set-Service -Name CertSvc -StartupType Automatic
Start-Service -Name CertSvc
certutil -crl
```

Use the values recorded in `original-settings.txt` if they differ from the ones above (Lab 05-03 standard: base CRL
1 week, overlap 12 hours, delta 1 day).

**Task 6 — Repair AIA (CA-ISS01)**

```powershell
Move-Item C:\LabPkiFault\*_CORP-ISSUING-CA01*.crt C:\Windows\System32\CertSrv\CertEnroll\
certutil -getreg CA\CACertPublicationURLs     # confirm the HTTP AIA template still matches the file name
```

**Task 7 — Clear client caches and re-test (CL01, SRV01)**

```powershell
certutil -urlcache * delete
certutil -setreg chain\ChainCacheResyncFiletime @now
.\Test-LabCertificateChain.ps1 -Path C:\LabPki\web.cer
```

**Task 8 — Runbook** — write `PKI-Runbook.md` in your documentation share: CRL publication calendar, monitoring
(alert when a CRL has less than 50 % of its validity left — `pkiview.msc` thresholds or a scheduled
`certutil -verify -urlfetch`), offline-root ceremony checklist with two-person verification of serial numbers, and the
backup/restore procedure (`Restore-CARoleService`).

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `.\Test-LabCertificateChain.ps1 -Path C:\LabPki\web.cer` | CL01 | `RevocationCheck Passed`, no problems listed |
| `certutil -verify -urlfetch C:\LabPki\web.cer \| findstr /i "Verified revocation"` | CL01 | All CDP/AIA URLs *Verified*; *Leaf certificate revocation check passed* |
| `pkiview.msc` | CA-ISS01 | All locations *OK* for both CAs |
| `certutil -getreg CA\CRLPeriod*` | CA-ISS01 | Back to 1 week / overlap 12 hours |
| `Get-Service CertSvc` | CA-ISS01 | *Running*, startup *Automatic* |
| `certutil -view -restrict "Disposition=21" -out SerialNumber` | CA-ROOT01 | Issuing CA serial no longer listed as revoked |
| `.\Test-LabTlsEndpoint.ps1 -HostName web.corp.example.com` (Lab 05-03-02) | CL01 | `ChainValid True` |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Test-LabCertificateChain.ps1 -Path C:\LabPki\web.cer | Format-List     # during the outage

Certificate     : web.cer
ChainVerified   : False
RevocationCheck : Failed or incomplete
ExitCode        : -2146885616
Problems        : ERROR: Verifying leaf certificate revocation status returned The certificate is revoked. 0x80092010 (-2146885616 CRYPT_E_REVOKED) |
                  Error retrieving URL: Not found (404). 0x80190194 ... http://pki.corp.example.com/CertEnroll/ca-iss01.corp.example.com_CORP-ISSUING-CA01.crt |
                  ---------------- Expired "Base CRL (1a)" Time: 0 ...
RawOutput       : C:\LabPki\verify\web-20261210-091512.txt
```

```text
PS C:\> certutil -revoke 1a00000002c4d1b6e2a9f0b3000000000002 unrevoke    # on CA-ROOT01
Unrevoking "1a00000002c4d1b6e2a9f0b3000000000002" -- Reason: Unrevoke
CertUtil: -revoke command completed successfully.
```

## 11. Troubleshooting Scenarios

**Fault A — Issuing CA certificate on hold (root CRL)**

- *Symptoms:* every certificate from CORP-ISSUING-CA01 fails with `CRYPT_E_REVOKED`, even freshly issued ones; the leaf itself is not on the issuing CA's CRL.
- *Diagnose:* `certutil -verify -urlfetch` marks the **intermediate** element revoked; `certutil -dump CORP-ROOT-CA.crl` lists the issuing CA serial with reason *Certificate Hold*.
- *Root cause:* wrong serial revoked on the offline root with reason 6.
- *Fix:* Task 4 (`unrevoke`, new root CRL, publish), then clear client caches (Task 7).

**Fault B — Expired base CRL after a CA outage**

- *Symptoms:* revocation status unknown (`CRYPT_E_REVOCATION_OFFLINE` 0x80092013) or *Expired Base CRL* in urlfetch output; strict clients (VPN, 802.1X, LDAPS) refuse connections, browsers may only warn.
- *Diagnose:* `certutil -dump CORP-ISSUING-CA01.crl` → *NextUpdate* in the past; `Get-Service CertSvc` stopped/disabled; registry shows a 1-hour CRL with no overlap.
- *Root cause:* CA offline longer than CRL validity + overlap.
- *Fix:* Task 5. If the CA cannot be started quickly, re-sign the existing CRL with a longer validity using `certutil -sign` (see Microsoft Learn) as an emergency bridge.

**Fault C — AIA returns 404**

- *Symptoms:* domain members often still work (they cache the intermediate from AD), but non-domain clients and urlfetch report `Error retrieving URL: Not found (404)` for the `.crt`; pkiview shows *AIA Location #1 Unable to download*.
- *Diagnose:* compare `certutil -getreg CA\CACertPublicationURLs` with the files in `CertEnroll`.
- *Fix:* Task 6; protect the folder with NTFS permissions and change control.

**Fault D — Fixed, but clients still fail**

- *Symptoms:* server-side checks are green, CL01 still reports the old error.
- *Root cause:* cached CRLs/OCSP responses and chain cache.
- *Fix:* `certutil -urlcache * delete`, `certutil -setreg chain\ChainCacheResyncFiletime @now`, retry; in production wait for cache expiry or push the commands.

## 12. Final Solution

CORP-ROOT-CA has published a new CRL without the issuing CA certificate; CORP-ISSUING-CA01 runs again with its standard
CRL schedule (base 1 week + 12 h overlap, delta 1 day) and a fresh CRL; the AIA certificate is back in `CertEnroll`; clients
validate the full chain online. A CA backup taken before recovery and a PKI runbook with CRL monitoring exist.
Scripts: [Backup-LabCertificationAuthority.ps1](scripts/Backup-LabCertificationAuthority.ps1) ·
[Test-LabCertificateChain.ps1](scripts/Test-LabCertificateChain.ps1) ·
[Invoke-LabPkiFaultInjection.ps1](scripts/Invoke-LabPkiFaultInjection.ps1).

## 13. Lessons Learned

- Fix from the top of the chain down: a revoked intermediate hides every lower-level fix.
- CRL validity + overlap is the maximum tolerable CA outage; size it deliberately and monitor NextUpdate.
- Use reason *Certificate Hold* only when you might undo it; every other reason is permanent.
- `certutil -verify -urlfetch` from a clean cache is the ground truth; browsers are lenient, VPN/802.1X/LDAPS are not.
- Back up the CA (database **and** key) before recovery, and practise the offline-root ceremony with a second person.

> **ملاحظة:** ابدأ الإصلاح من أعلى السلسلة (الجذر ثم الوسيط ثم الشهادة النهائية)، وامسح ذاكرة التخزين المؤقت لدى العملاء بعد الإصلاح.

## 14. Cleanup and Reset

**Option A — revert checkpoints (recommended).** Restore `pre-05-03-03` on DC01, CA-ROOT01, CA-ISS01, SRV01 and CL01
together, with the transfer VHDX detached.

**Option B — keep the recovered PKI.** Verify the settings in Task 5, then:

```powershell
# CA-ISS01
Remove-Item C:\LabPkiFault -Recurse -Force
# CL01 / SRV01
wevtutil sl Microsoft-Windows-CAPI2/Operational /e:false
Remove-Item C:\LabPki -Recurse -Force
```

Keep `E:\CABackup` only on an offline, access-controlled disk — it contains the CA private key. Shut down CA-ROOT01 and
detach the transfer disk. To remove the whole PKI follow section 14 of [Lab 05-03](../win-lab-05-03-two-tier-pki/README.md).

**Option C — tear down.** Delete the VMs (and the transfer/backup VHDX files) or the GNS3 project.
