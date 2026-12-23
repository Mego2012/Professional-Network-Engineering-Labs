# Lab 03-03 — Endpoint Policy Compliance Audit for a Regulated Clinic

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-03-03-endpoint-policy-compliance-audit` |
| Track / Module | Security — CCST Cybersecurity — [03 Endpoint Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox (GNS3 with QEMU templates optional) |
| Requirements | 2 × Windows 11 Enterprise evaluation (vTPM for BitLocker), Ubuntu Server 24.04 LTS, Python 3, temporary NAT for winget/apt; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 3.1, 3.3, 3.4 |
| Validation status | Static review — commands and scripts not executed in a live lab; only `byod_check.py` was run against the sample register |

## 1. Objective

- Translate a written endpoint security standard into measurable checks and map each check to PCI DSS, HIPAA and GDPR drivers.
- Audit two Windows laptops and a Linux server automatically: anti-malware, host firewall, administrator membership, disk encryption, patch age, approved software and backup age.
- Audit a BYOD register for device management, encryption, app distribution and configuration state.
- Remediate findings with the right tool: firewall profiles, local groups, Defender exclusions, silent program deployment, BitLocker with a recovery key, patching and a verified backup.
- Produce a before/after compliance report with evidence and open exceptions.

## 2. Scenario

*Example Dental Group* treats patients (health data → HIPAA-style obligations; some patients
are EU residents → GDPR) and takes card payments at reception (PCI DSS). An insurer requires
proof that endpoints meet the practice's [Endpoint Security Standard](data/endpoint-policy.md)
before renewing the cyber policy. CL01 (reception) was set up carefully; CL02 (the dentist's
laptop) was configured by a temporary support contractor; LNX01 holds the practice-management
database. Seven staff phones are used for e-mail under the BYOD programme. You have one
afternoon to audit, fix what you can and document the rest.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| CL01 | Reception laptop (reference) | Windows 11 Enterprise evaluation, vTPM enabled | 2 / 4 GB | 1 |
| CL02 | Dentist laptop (seeded findings) | Windows 11 Enterprise evaluation, vTPM enabled | 2 / 4 GB | 1 |
| LNX01 | Practice-management server and audit workstation | Ubuntu Server 24.04 LTS with ClamAV (from lab 03-02) | 1 / 2 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch / VirtualBox internal network | — | 1 |

vTPM: Hyper-V Generation 2 VM → *Security → Enable Trusted Platform Module*; VMware → *Add →
Trusted Platform Module* (requires VM encryption); VirtualBox 7 → *System → TPM 2.0*.
Each Windows VM needs a second virtual disk (E:) for backups. Checkpoint all VMs as `pre-03-03`.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 reception<br/>10.0.10.21/24"] --- NET(("LAB-NET<br/>10.0.10.0/24"))
    CL02["CL02 dentist<br/>10.0.10.22/24"] --- NET
    LNX01["LNX01 practice server<br/>10.0.10.31/24<br/>audit scripts, BYOD register"] --- NET
    BYOD["BYOD register<br/>data/byod-devices.csv<br/>(7 phones, not emulated)"] -.-> LNX01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| CL01 | Ethernet | 10.0.10.21/24 | — | 10.0.10.31 | Reception laptop |
| CL02 | Ethernet | 10.0.10.22/24 | — | 10.0.10.31 | Dentist laptop |
| LNX01 | ens3 | 10.0.10.31/24 | — | local | Server / audit host |

## 6. VLAN Table

Not applicable — one isolated untagged segment; segmentation is covered in module 02.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [data/endpoint-policy.md](data/endpoint-policy.md) | — | The standard being audited (EP-01 … EP-10) with regulatory drivers |
| [data/approved-software.csv](data/approved-software.csv) | CL01, CL02 | Approved Software List (wildcard patterns) |
| [data/byod-devices.csv](data/byod-devices.csv) | LNX01 | BYOD register exported from the (imaginary) MDM |
| [scripts/Set-LabComplianceFindings.ps1](scripts/Set-LabComplianceFindings.ps1) | CL02 | Seeds reversible findings (`-Undo`, `-WhatIf`) |
| [scripts/Test-LabEndpointCompliance.ps1](scripts/Test-LabEndpointCompliance.ps1) | CL01, CL02 | Read-only PASS/FAIL check of EP-01…EP-07 |
| [scripts/check-linux-compliance.sh](scripts/check-linux-compliance.sh) | LNX01 | Read-only PASS/FAIL check for Ubuntu |
| [scripts/byod_check.py](scripts/byod_check.py) | LNX01 | BYOD register check against EP-09 |

## 8. Implementation Steps

**Task 1 — Prepare the audit (all)**

1. Copy the `data` and `scripts` folders to `C:\Lab0303` on CL01 and CL02 and to `~/lab0303` on LNX01.
2. On CL02 (elevated): `Set-ExecutionPolicy -Scope Process RemoteSigned`; `C:\Lab0303\scripts\Set-LabComplianceFindings.ps1 -BackupRoot E:\Backups -WhatIf`, then without `-WhatIf`.
3. On LNX01 seed two findings yourself and create the approved admin account:
   ```bash
   sudo adduser --gecos "" labadmin && sudo usermod -aG sudo labadmin
   sudo usermod -aG sudo intern
   echo 'intern ALL=(ALL) NOPASSWD: /usr/bin/apt' | sudo tee /etc/sudoers.d/90-contractor
   sudo chmod 440 /etc/sudoers.d/90-contractor && sudo visudo -c
   ```
4. Read [endpoint-policy.md](data/endpoint-policy.md) and, for each EP item, write in your report *which command or script line* proves it. This is the step auditors call "defining the test procedure".

**Task 2 — Baseline audit, before remediation (3.1, 3.3, 3.4)**

1. On CL01 and CL02:
   ```powershell
   cd C:\Lab0303\scripts
   .\Test-LabEndpointCompliance.ps1 -ApprovedSoftwareCsv ..\data\approved-software.csv -BackupRoot E:\Backups -CsvPath "C:\Lab0303\$env:COMPUTERNAME-before.csv"
   ```
2. On LNX01: `sudo bash ~/lab0303/scripts/check-linux-compliance.sh /var/backups/practice | tee ~/lnx01-before.txt`.
3. Hardware inventory/asset register (EP-08): on each Windows VM `Get-CimInstance Win32_BIOS | Select-Object SerialNumber, SMBIOSBIOSVersion` and `Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model`; on LNX01 `sudo cat /sys/class/dmi/id/product_serial`. Build `asset-register.csv` (asset tag, hostname, owner, serial, OS/build, location, data classification). A device that is on the network but not in the register is a finding.
4. BYOD (EP-09): `python3 ~/lab0303/scripts/byod_check.py ~/lab0303/data/byod-devices.csv --as-of 2026-12-20 --out ~/byod-result.csv`.
5. Fill the *before* column of a findings table: policy ID, device, finding, regulation affected, risk (low/medium/high), owner.

**Task 3 — Remediate OS security features (CL02, 3.1)**

1. Firewall: `Set-NetFirewallProfile -Profile Public -Enabled True`.
2. Defender exclusion: `Remove-MpPreference -ExclusionPath 'C:\Temp\Tools'`; then check `Get-WinEvent -LogName 'Microsoft-Windows-Windows Defender/Operational' | Where-Object Id -eq 5007 | Select-Object -First 3 TimeCreated, Message` to see when the exclusion had been added (useful evidence for the contractor conversation).
3. Admin rights: create the approved group and remove the contractor:
   ```powershell
   New-LocalGroup -Name LAB-ITADMINS -Description 'Approved IT admins'
   Add-LocalGroupMember -Group Administrators -Member LAB-ITADMINS
   Remove-LocalGroupMember -Group Administrators -Member temp.support
   Disable-LocalUser -Name temp.support
   ```
4. LNX01: `sudo gpasswd -d intern sudo`; `sudo rm /etc/sudoers.d/90-contractor`; `sudo visudo -c`.

**Task 4 — Program deployment and software inventory (CL02, 3.3)**

1. The unapproved *LabRemoteAssist* entry: in the real world you would uninstall it (`winget uninstall`, the vendor uninstaller or `msiexec /x {ProductCode} /qn`). Here run `Set-LabComplianceFindings.ps1 -Undo` **only after** tasks 3 and 5 (it also restores the other seeded items) — or delete the key manually: `Remove-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\LabRemoteAssist'`.
2. Deploy an approved tool silently from an approved source (temporary NAT):
   ```powershell
   winget install --id 7zip.7zip --exact --silent --accept-package-agreements --accept-source-agreements
   winget list --id 7zip.7zip
   ```
   Record the command, version and time in a *deployment log* (EP-10). Explain why a silent, scripted install is easier to audit than "the user downloaded it".
3. LNX01 equivalent: `sudo apt install -y clamav` (if missing) and `dpkg-query -W clamav` in the deployment log.

**Task 5 — Encryption, patching and backup (CL02 + LNX01, 3.3 + 3.4)**

1. BitLocker on CL02 (vTPM required):
   ```powershell
   Get-Tpm | Select-Object TpmPresent, TpmReady
   Add-BitLockerKeyProtector -MountPoint C: -RecoveryPasswordProtector
   Enable-BitLocker -MountPoint C: -EncryptionMethod XtsAes256 -UsedSpaceOnly -TpmProtector
   (Get-BitLockerVolume -MountPoint C:).KeyProtector | Where-Object KeyProtectorType -eq RecoveryPassword | Select-Object KeyProtectorId, RecoveryPassword
   ```
   Store the 48-digit recovery password **outside** the VM (in the lab, a text file on the host; in production, AD/Entra ID or a password vault). Reboot if asked; watch `Get-BitLockerVolume` reach *FullyEncrypted*.
2. Patching: install pending updates (lab 03-02, task 1) on CL02; on LNX01 `sudo apt update && sudo apt upgrade -y` and confirm `unattended-upgrades` is enabled.
3. Backup: on CL02 copy the backup script from lab 03-01 and run `Backup-LabData.ps1 -Source C:\LabData -Destination E:\Backups` (create `C:\LabData` with sample files first). On LNX01:
   ```bash
   sudo mkdir -p /srv/practice /var/backups/practice && echo "appointments" | sudo tee /srv/practice/agenda.txt
   sudo tar -czf /var/backups/practice/practice-$(date +%Y%m%d-%H%M).tar.gz -C /srv practice
   sudo tar -tzf /var/backups/practice/practice-*.tar.gz | head
   ```
   A test restore to `/tmp/restore-test` (`tar -xzf ... -C /tmp/restore-test`) followed by `diff -r` proves the backup.

**Task 6 — Re-audit and report (all)**

1. Re-run the three checks of task 2 with `-after` file names.
2. BYOD: you cannot fix personal phones from the lab. For each non-compliant device write the MDM action: *block mail via conditional access until compliant*, *require enrolment*, *selective wipe of work data*, *raise passcode policy to 6 digits*, *remove side-loaded apps / retire device*.
3. Write the compliance report (one page): scope, method (scripts + manual checks), results table before/after per EP item and device, open exceptions with owner and due date, and which regulation each open item affects.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| CL02 OS security features fixed | `*-after.csv`: EP-01 exclusions none, EP-02 all profiles PASS, EP-03 PASS | 3.1 |
| Software inventory and deployment | EP-06 PASS; deployment log with winget command and version | 3.3 |
| Encryption | `Get-BitLockerVolume C:` → *FullyEncrypted*, *Protection On*; recovery key stored off-device | 3.3 |
| Patch compliance | EP-05 PASS on CL01/CL02; LNX01 `pending_security=0`, unattended-upgrades enabled | 3.4 |
| Backups | EP-07 PASS; hash-verified backup message; LNX01 restore `diff -r` silent | 3.3 |
| Asset register | Every lab device listed with serial and owner | 3.3 |
| BYOD | `byod-result.csv` + action per non-compliant device | 3.3 |
| Linux privileges | `check-linux-compliance.sh` EP-03 lines PASS | 3.1 |

## 10. Expected Output

Representative output (CL02 before remediation):

```text
PolicyId Check                                 Result Evidence
-------- -----                                 ------ --------
EP-01    Real-time protection on               PASS   RealTimeProtectionEnabled=True
EP-01    Signatures <= 2 days                  PASS   AntivirusSignatureAge=0
EP-01    No path exclusions                    FAIL   Exclusions=C:\Temp\Tools
EP-02    Firewall profile Domain               PASS   Enabled=True DefaultInbound=NotConfigured
EP-02    Firewall profile Private              PASS   Enabled=True DefaultInbound=NotConfigured
EP-02    Firewall profile Public               FAIL   Enabled=False DefaultInbound=NotConfigured
EP-03    Only approved local admins            FAIL   Members=Administrator;student;temp.support Unapproved=student;temp.support
EP-04    OS volume encrypted, protection on    FAIL   VolumeStatus=FullyDecrypted Protection=Off Method=None
EP-05    Newest update installed <= 30 days ago PASS  Newest=KB5000000 InstalledOn=... AgeDays=3
EP-06    Only approved software installed      FAIL   Unapproved=LabRemoteAssist 2.1
EP-07    Last backup <= 26 h old               FAIL   Latest=LabData-20261210-0200 AgeHours=240
Summary: 5 PASS, 6 FAIL
```

The setup account you created when installing Windows (here `student`) also appears as an
unapproved administrator — a realistic finding: install accounts are often forgotten. Decide
whether to remove it from Administrators or record an exception.

BYOD check (this output was produced by running the script on the sample register):

```text
BYOD-001  dr.rahman          COMPLIANT
BYOD-002  reception1         NON-COMPLIANT  passcode shorter than 6; OS 12 more than 2 major versions behind 15
BYOD-003  hygienist2         NON-COMPLIANT  not enrolled in device management (MDM)
BYOD-004  practice.manager   NON-COMPLIANT  no check-in for 19 days (configuration state unknown)
BYOD-005  dr.lopez           NON-COMPLIANT  device storage not encrypted
BYOD-006  locum.dentist      NON-COMPLIANT  jailbroken/rooted; apps from untrusted source 'sideloaded'
BYOD-007  it.admin           COMPLIANT

7 devices, 2 compliant, 5 non-compliant
```

## 11. Troubleshooting Scenarios

**Fault A — `Enable-BitLocker` fails: "A compatible TPM Security Device cannot be found"**

- Cause: VM without vTPM (or Generation 1 Hyper-V VM).
- Diagnose: `Get-Tpm` → `TpmPresent False`.
- Fix: shut down, enable the vTPM, boot, retry. If impossible, record EP-04 as an exception with a compensating control (no patient data stored locally) — do **not** use a password-only protector on a production laptop without policy approval.

**Fault B — EP-07 still FAIL after a fresh backup**

- Cause: the seeded folder from 10 days ago is newer by *name* but the script sorts by `LastWriteTime`; or the backup went to `C:\Backups` while the check reads `E:\Backups`.
- Diagnose: `Get-ChildItem E:\Backups | Sort-Object LastWriteTime | Format-Table Name, LastWriteTime`.
- Fix: run the backup to the path the policy defines; align the check parameter with the policy.

**Fault C — `visudo -c` reports a parse error / sudo stops working**

- Cause: a typo in a file under `/etc/sudoers.d/`.
- Fix: from the VM console `pkexec visudo -f /etc/sudoers.d/90-contractor` or boot to recovery mode; always edit with `visudo` and keep a root shell open while changing sudo rules.

**Fault D — winget: "No package found matching input criteria"**

- Cause: no Internet/NAT, or sources not initialised.
- Fix: attach NAT, `winget source update`, retry with `--exact --id`.

## 12. Final Solution

After remediation CL01 and CL02 pass EP-01 to EP-07 (or have a documented exception), LNX01
passes every line of `check-linux-compliance.sh`, the asset register lists every lab device,
the deployment log shows the silent 7-Zip install, the BitLocker recovery key is stored off the
device, and the report lists the five non-compliant BYOD phones with an MDM action each. The
checks are in [scripts/](scripts/), the standard in [data/endpoint-policy.md](data/endpoint-policy.md).

## 13. Lessons Learned

- A policy is only useful when every line can be tested; writing the test procedure exposes vague requirements.
- Compliance frameworks (PCI DSS, HIPAA, GDPR) rarely name a product; they require outcomes — protection from malware, access control, encryption, restorability — that you prove with evidence.
- Contractors and setup accounts are a common source of extra administrators and exclusions.
- BYOD is controlled through the *data* (enrolment, encryption, managed apps, conditional access), not by owning the device.
- Re-audit after fixing: a remediation without a passing re-test is not finished.

## 14. Cleanup and Reset

1. CL02: `Set-LabComplianceFindings.ps1 -Undo`; `Remove-LocalUser temp.support -ErrorAction SilentlyContinue`; to remove BitLocker before deleting the VM: `Disable-BitLocker -MountPoint C:`.
2. LNX01: `sudo deluser labadmin sudo` only if you do not need it; `sudo rm -rf /srv/practice /var/backups/practice /tmp/restore-test ~/lab0303`.
3. Delete `C:\Lab0303`, `C:\LabData` and `E:\Backups` on both Windows VMs, or revert all VMs to `pre-03-03`.
