# Lab 04-03 — BitLocker Management with KES Full Disk Encryption, Recovery Through KSC, and Detection Response with Narrow Exclusions

**Scope:** Modern — KSC 15.1 for Windows, KES for Windows 12.x managing **BitLocker** (Full Disk Encryption technology "BitLocker Drive Encryption"). Kaspersky's own Disk Encryption technology (FDE with Authentication Agent) is not used here. Option names and the recovery workflow location in the console differ between builds; confirm them in the KES and KSC help ("Managing BitLocker", "Granting access to an encrypted drive in offline mode").

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-04-03-encryption-and-detection-response` |
| Track / Module | Kaspersky — [04 Endpoint Protection Components](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — encryption lifecycle with recovery, incident handling and three faults |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (Generation 2 with vTPM), VMware Workstation (vTPM) — not GNS3 |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence that includes encryption; hypervisor with vTPM 2.0; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KES for Windows training — encryption, threat detection handling (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed against a real KSC/KES installation |

## 1. Objective

- Configure the KES policy to manage BitLocker on the system drive with TPM + PIN and verify encryption progress and protectors.
- Prove that the recovery data is escrowed in KSC and recover a device that cannot boot with its PIN, without anybody seeing a recovery password outside the recovery procedure.
- Handle a detection end to end: event triage in KSC, decision (true or false positive), **narrow** exclusion (hash, one component), restore from *Backup*, removal of the exclusion when the vendor fixes the tool.
- Diagnose three faults: no TPM, a conflicting BitLocker GPO, and an over-broad exclusion.

## 2. Scenario

Finance laptops must be encrypted before the audit, and the helpdesk must be
able to unlock a device when a user forgets the PIN — without storing recovery
passwords in spreadsheets. In the same week, the payroll team reports that KES
deleted their export tool `PayrollExport.com` from `C:\FinanceTools`. The
vendor confirms a false positive and promises a fixed build. The CISO accepts a
temporary exception, but only for that exact file and only for the component
that detected it.

> In this lab the "false positive" is the industry-standard EICAR test string.
> It is detected by agreement and lets you practise the workflow safely. Never
> use the exclusion technique below for a file you have not verified.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 (or a routed virtual switch) | 1 / 512 MB | 1 |
| DC01 | DC and DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| KSC01 | Administration Server | Windows Server 2022/2025 Desktop Experience | 4 / 8 GB | 1 |
| CL01 | Client to encrypt; UEFI, Secure Boot, **vTPM 2.0** | Windows 11 Enterprise | 2 / 4 GB | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | — | 2 |

Software and licences: KSC 15.1 and KES for Windows 12.x from the official
Kaspersky website (where available); your own **trial licence** — encryption
management is part of the higher KES editions, confirm your trial includes it.
Windows 11 requires TPM 2.0 anyway: Hyper-V → VM settings → *Security* →
*Enable Trusted Platform Module*; VMware Workstation → *Add → Trusted Platform
Module* (the VM must be encrypted). Take a checkpoint of CL01 **before** Task 2:
encryption of a VM disk is slow to undo.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        KSC01["KSC01 10.0.100.20<br/>KES policy: Full Disk Encryption (BitLocker)<br/>recovery data, events, Backup"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 10.0.10.51<br/>UEFI + vTPM 2.0<br/>C: BitLocker XTS-AES"]
    end
    SRV ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CLI
    CL01 -. "TCP 13000: encryption status, recovery data, detection events" .-> KSC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Encrypted client |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/Get-KesEncryptionEvidence.ps1](scripts/Get-KesEncryptionEvidence.ps1) | CL01 | TPM, BitLocker status, protector types and IDs (never the password), BitLocker GPO values, events |
| [scripts/Invoke-KesDetectionDrill.ps1](scripts/Invoke-KesDetectionDrill.ps1) | CL01 | Stages, checks and removes the simulated false positive (`-WhatIf`) |

## 8. Implementation Steps

### Task 1 — Pre-checks

On CL01:

```powershell
.\Get-KesEncryptionEvidence.ps1 | Format-List
```

Required: `TpmPresent True`, `TpmReady True`, `VolumeStatus FullyDecrypted`,
`BitLockerGpo none`. Take the checkpoint `pre-encryption`.

### Task 2 — Encryption policy

1. Create group `Workstations/HQ/Encrypted` and move CL01 into it. Create a KES policy there (inherits from HQ).
2. *Data Encryption → Full Disk Encryption*: technology **BitLocker Drive Encryption**; mode **Encrypt all hard drives** (system drive is enough for the lab); authentication **TPM + PIN** (allow the PIN to be set by the user at first prompt, minimum length per your policy); *Use hardware encryption* off; *Encrypt used disk space only* on (faster in a lab, acceptable for new devices); encryption method XTS-AES 256 if your build offers the choice. Lock the section.
3. Force synchronization. KES prompts the user on CL01 to set the PIN and restart (the exact dialog depends on the version). Set a PIN, restart, enter it at boot.
4. Watch progress:

```powershell
.\Get-KesEncryptionEvidence.ps1 | Format-List -Property VolumeStatus, EncryptionPercent, EncryptionMethod, ProtectionStatus, KeyProtectors
```

5. In KSC: device properties → encryption status / *Encrypted devices* list shows CL01 *Encrypted* when done.

### Task 3 — Recovery drill

1. Note the recovery key **ID** shown by `KeyProtectors` (`RecoveryPassword {GUID}`) — the ID, not the key.
2. Simulate a forgotten PIN: restart CL01 and press Esc at the PIN prompt (or enter a wrong PIN until the recovery screen appears). The BitLocker recovery screen shows a **Key ID**.
3. Helpdesk side, KSC01: open CL01 → *Grant access in offline mode* / BitLocker recovery (Web Console: *Operations → Data encryption and protection → Encrypted devices* in many builds), select the drive, match the Key ID, and read the recovery key. Read it to the user over a verified channel (callback to the registered number).
4. Enter the key on CL01. After logon, set a new PIN (`manage-bde -changepin C:` or via KES prompt) and, as the help recommends after a recovery, let KES rotate the recovery password (check whether your version does this automatically; otherwise `manage-bde -protectors -delete C: -type RecoveryPassword` followed by a synchronization so KES adds and escrows a new one — test on the lab VM only).
5. Record in the ticket: Key ID, time, who approved — never the key itself.

### Task 4 — Detection triage

1. Stage the incident on CL01:

```powershell
.\Invoke-KesDetectionDrill.ps1 -Stage Create
.\Invoke-KesDetectionDrill.ps1 -Stage Check
```

2. In KSC: *Monitoring & reporting → Events* (or the event selection from Lab 06-01): find *Object detected* / *Object deleted* for `C:\FinanceTools\PayrollExport.com`: component (File Threat Protection), detection name, action, user, time, SHA256.
3. Triage worksheet: Which component? Which action? Was the object copied to *Backup*? Is the detection name generic or specific? (Here: `EICAR-Test-File` — a test object.) Decision: the security team accepts it as the vendor-confirmed false positive **for this drill**.

### Task 5 — Narrow exclusion and restore

1. In the KES policy of `Workstations/HQ/Encrypted` → *General settings → Exclusions → Scan exclusions → Add*: object **by hash** (SHA256 from the event) or, if your build does not offer hash exclusions for this component, the exact path `C:\FinanceTools\PayrollExport.com`; protection component **File Threat Protection** only; comment `INC-2026-221 vendor FP, remove when build 4.2 ships`.
2. Force synchronization.
3. KSC: *Operations → Repositories → Backup* (MMC: *Repositories → Backup*): select the object from CL01 → **Restore**. On CL01:

```powershell
.\Invoke-KesDetectionDrill.ps1 -Stage Check
```

The file is back and readable. Run `New-KesDetectionTest.ps1 -Test Eicar` from Lab 04-01 in another folder: still detected — the exclusion is narrow.

4. When the "fixed build" arrives (end of the lab): delete the exclusion and the file (`-Stage Remove`).

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `Get-KesEncryptionEvidence.ps1` (CL01) | `FullyEncrypted`, 100 %, protection On, protectors `Tpm`/`TpmPin` + `RecoveryPassword {ID}`, no BitLocker GPO values |
| KSC device encryption status (KSC01) | CL01 encrypted; recovery data available for the Key ID |
| Recovery drill ticket | Key ID matched, approval recorded, PIN changed, recovery password rotated |
| *Events* for `PayrollExport.com` (KSC01) | Detection, deletion, later restore |
| `Invoke-KesDetectionDrill.ps1 -Stage Check` (CL01) | `Present and readable` after restore with the exclusion |
| `New-KesDetectionTest.ps1 -Test Eicar` in `%PUBLIC%\KesLabTest` (CL01) | Other test objects are still detected |

## 10. Expected Output

Representative output; IDs and dates vary.

```text
PS C:\Lab> .\Get-KesEncryptionEvidence.ps1 | Format-List
ComputerName      : CL01
TpmPresent        : True
TpmReady          : True
VolumeStatus      : FullyEncrypted
EncryptionPercent : 100
EncryptionMethod  : XtsAes256
ProtectionStatus  : On
KeyProtectors     : TpmPin {0F3C...-...}; RecoveryPassword {A1B2C3D4-...}
BitLockerGpo      : none (no BitLocker GPO values)
RecentEvents      : 2026-12-23 11:02 [845] BitLocker Drive Encryption recovery information for volume C: was backed up ...
```

The recovery-information event depends on where KES escrows the key; with
KES-managed BitLocker the authoritative copy is in KSC.

```text
PS C:\Lab> .\Invoke-KesDetectionDrill.ps1 -Stage Check     # after detection
File     : C:\FinanceTools\PayrollExport.com
Exists   : False
Readable : False
Sha256   :
Meaning  : Removed (detected and deleted, or not restored yet)
```

## 11. Troubleshooting Scenarios

### Fault A — Encryption never starts: no TPM

- **Break it:** Revert to `pre-encryption`, shut CL01 down, disable the vTPM, boot (Windows 11 runs with a warning in a lab), apply the policy.
- **Symptoms:** KSC shows an encryption error for CL01; `VolumeStatus FullyDecrypted`; KES reports that the TPM is unavailable.
- **Diagnose:** `Get-KesEncryptionEvidence.ps1` → `TpmPresent False`; BitLocker events; the KES encryption error event in KSC.
- **Root cause:** The policy requires TPM (+PIN); without a TPM BitLocker can use only a password/USB key protector, which the policy does not allow.
- **Fix:** Enable the vTPM (or, for hardware without TPM, a separate policy profile that allows password authentication — a weaker, documented exception).

### Fault B — Conflicting BitLocker GPO

- **Break it:** On DC01 create a GPO linked to the workstation OU with *Computer Configuration → Administrative Templates → Windows Components → BitLocker Drive Encryption → Operating System Drives → Require additional authentication at startup*: enabled, *Configure TPM startup PIN* = **Do not allow startup PIN with TPM**. `gpupdate /force` on CL01, then apply the KES policy.
- **Symptoms:** KES reports an encryption error; the PIN prompt never appears.
- **Diagnose:** `BitLockerGpo` shows values such as `UseTPMPIN=0`; `gpresult /h C:\Temp\gp.html` names the GPO.
- **Root cause:** Two managers for one feature: the GPO forbids what the KES policy requires.
- **Fix:** Choose one manager. Remove the BitLocker GPO settings for KES-managed devices (or filter the GPO), `gpupdate /force`, restart the encryption.

### Fault C — Over-broad exclusion

- **Break it:** Change the exclusion to `C:\FinanceTools\*` for **all** components.
- **Symptoms:** Nothing visible to users — that is the danger. `New-KesDetectionTest.ps1 -TestFolder C:\FinanceTools` reports *not detected*.
- **Diagnose:** Review exclusions in the policy (and in policy profiles); compare with the incident ticket.
- **Root cause:** A folder- and component-wide exclusion creates a malware drop zone.
- **Fix:** Restrict to the hash (or exact file) and to File Threat Protection; add an expiry reminder; audit exclusions monthly.

## 12. Final Solution

- `Workstations/HQ/Encrypted` KES policy: Full Disk Encryption with BitLocker, TPM + PIN, locked; CL01 fully encrypted with recovery data in KSC; no BitLocker GPO applies to the group.
- Recovery procedure documented: Key ID match in KSC, verified callback, PIN change and recovery-password rotation, ticket without secrets.
- Incident `INC-2026-221`: triaged, hash-scoped File Threat Protection exclusion, object restored from Backup, exclusion removed after the fix.
- R1 routes the segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- One feature, one manager: KES-managed BitLocker and BitLocker GPOs must not overlap.
- Escrow is only useful with a recovery process: identify by Key ID, verify the caller, rotate after use, never write the key into tickets.
- Triage before you exclude: component, action, detection name, hash, Backup copy.
- Exclusions are risk acceptances. Keep them as narrow as the evidence (hash, one component), commented and time-bound.

## 14. Cleanup and Reset

1. Revert CL01 to `pre-encryption` (fastest), or decrypt: set the KES policy to *Decrypt all hard drives* and wait for `FullyDecrypted`.
2. In KSC delete the `Workstations/HQ/Encrypted` policy and group (move CL01 back to `Workstations/HQ`), remove the exclusion, and delete the drill objects from *Backup*.
3. On CL01: `.\Invoke-KesDetectionDrill.ps1 -Stage Remove`.
4. On DC01 delete the conflicting BitLocker GPO from Fault B (`Remove-GPO -Name <name>`), then `gpupdate /force` on CL01.
5. If the vTPM was disabled for Fault A, enable it again before using CL01 in other labs.
