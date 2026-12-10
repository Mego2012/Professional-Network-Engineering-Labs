# Lab 04-01-02 — Disks and Volumes, FSRM Classification and File Management, Shadow Copies, SMB Hardening and SMB over QUIC

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-01-02-disks-fsrm-classification-smb-quic` |
| Track / Module | Windows Server — [04-01 File Storage and Permissions](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — from raw disks to a hardened share published over QUIC |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (fits CML-Free per `tools/cml_lab.py plan`), Hyper-V/VMware for the Windows VMs bridged to the emulator |
| Requirements | Windows Server 2025 evaluation (180-day, free) for SRV-FS02; Windows Server 2022/2025 evaluation for DC01; Windows 11 Enterprise evaluation (90-day, free) x2; Cisco IOSv 15.9 (CML licence or own image) — details in section 3 |
| Exam mapping | Modern: AZ-802 "Configure disks and volumes", "Configure FSRM", "Configure SMB over QUIC", "Configure SMB settings and management" (confirm on learn.microsoft.com); Legacy: MCSA 70-740 disks/volumes |
| Scope | Modern — Windows Server 2025 (SMB over QUIC server), Windows 11 24H2 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Bring new disks online and lay them out with PowerShell: GPT, a sized NTFS partition with a drive letter, a ReFS volume on a **mount point**, then extend a partition online.
- Use FSRM beyond quotas: a classification property, folder and content classification rules, a file management task that acts on the classification, and storage reports.
- Enable shadow copies for user self-service restore (Previous Versions).
- Harden the SMB server (no SMB1, signing required, AES-GCM encryption, reject unencrypted access) and verify the negotiated session on the client.
- Publish the share with **SMB over QUIC** (certificate mapping, UDP 443) so an internet client reaches it while TCP 445 stays blocked at the edge.

## 2. Scenario

Corp Example adds SRV-FS02 (Windows Server 2025) for project data. Requirements: a 20 GB data disk that can be grown
without downtime, a separate archive volume that does not consume a drive letter, automatic detection of documents
marked CONFIDENTIAL — and removal of such documents from the Public folder every night — a weekly classification
report for the data owners, and Previous Versions for users. Sales staff on the road (CL-REMOTE) must reach the share
without VPN, but the security team refuses to expose TCP 445 to the internet.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-FS02 | File server, FSRM, SMB over QUIC | Windows Server 2025 + data VHDX 20 GB and 10 GB | 2 / 4 GB | 1 |
| R1 | Edge router, ACL `FROM-INTERNET` | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| CL01 | Internal domain client | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| CL-REMOTE | Workgroup laptop on the simulated internet | Windows 11 Enterprise 24H2 or later | 2 / 4 GB | 1 |
| LAB-SW | LAN segment | Hyper-V private switch / unmanaged switch | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) for SRV-FS02 — SMB over QUIC server is in every 2025 edition; 2 extra data VHDX (20 GB, 10 GB).
- Windows Server 2022 or 2025 evaluation (180-day, free) or licensed media for DC01.
- Windows 11 Enterprise evaluation (90-day, free) or Pro/Enterprise licence, 2 VMs; CL-REMOTE needs 24H2 or later for the QUIC client checks.
- Cisco IOSv 15.9 (CML reference platform image or own licensed image; CML-Free substitutes IOL-XE).
- Emulator: GNS3 2.2 (free), EVE-NG Community (free) or CML 2.x — fits CML-Free according to `tools/cml_lab.py plan`.

Create the test user `fin.user1` (password entered interactively in ADUC or with `Read-Host -AsSecureString`). Checkpoint all VMs as `pre-lab-04-01-02` before step 8.1.

## 4. Topology

```text
                 LAB-SW 10.0.100.0/24
   ┌────────────┬──────┴───────┬──────────────┐
 DC01         SRV-FS02        CL01        Gi0/0 .1
 .10          .41 (F:, C:\Mounts\Archive)  .50     R1
              UDP 443 (QUIC)                   Gi0/1 198.51.100.1  ACL FROM-INTERNET in
                                                      │
                                               CL-REMOTE 198.51.100.50
                                               hosts: fs.corp.example.com -> 10.0.100.41
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 | 10.0.100.1/24 / 198.51.100.1/24 | — | — |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS02 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |
| CL-REMOTE | Ethernet | 198.51.100.50/24 | 198.51.100.1 | none (hosts file) |

DNS: add an A record `fs.corp.example.com → 10.0.100.41` on DC01 (`Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name fs -IPv4Address 10.0.100.41`). 198.51.100.0/24 is RFC 5737 documentation space standing in for the internet.

## 6. VLAN Table

| VLAN | Name | Subnet | Members |
|---|---|---|---|
| — (untagged) | LAB | 10.0.100.0/24 | DC01, SRV-FS02, CL01, R1 Gi0/0 |
| — (point-to-point) | INTERNET | 198.51.100.0/24 | R1 Gi0/1, CL-REMOTE |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-LabDataDisk.ps1](scripts/Initialize-LabDataDisk.ps1) | SRV-FS02 | GPT, F: (NTFS 12 GB), ReFS archive on `C:\Mounts\Archive`; `-ExtendData` grows F: |
| [scripts/Set-LabFsrmClassification.ps1](scripts/Set-LabFsrmClassification.ps1) | SRV-FS02 | Classification property and rules, file management job, storage report, shadow copies, share `Data` |
| [scripts/Enable-LabSmbOverQuic.ps1](scripts/Enable-LabSmbOverQuic.ps1) | SRV-FS02 | SMB hardening, certificate, `New-SmbServerCertificateMapping`, UDP 443 rule |
| [scripts/Test-LabSmbClient.ps1](scripts/Test-LabSmbClient.ps1) | CL01, CL-REMOTE | Map the share over TCP or QUIC and show dialect, signing, encryption and transport |
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between LAN and internet, ACL allowing only UDP 443 to SRV-FS02 |

Host side (Hyper-V) before booting SRV-FS02:

```powershell
New-VHD -Path 'D:\VMs\SRV-FS02\Data.vhdx' -SizeBytes 20GB -Dynamic
New-VHD -Path 'D:\VMs\SRV-FS02\Archive.vhdx' -SizeBytes 10GB -Dynamic
'Data', 'Archive' | ForEach-Object { Add-VMHardDiskDrive -VMName SRV-FS02 -ControllerType SCSI -Path "D:\VMs\SRV-FS02\$_.vhdx" }
```

## 8. Implementation Steps

### 8.1 Disks and volumes (5.3.a)

```powershell
Get-Disk | Format-Table Number, FriendlyName, Size, PartitionStyle, OperationalStatus
.\Initialize-LabDataDisk.ps1 -DataDiskNumber 1 -ArchiveDiskNumber 2 -WhatIf
.\Initialize-LabDataDisk.ps1 -DataDiskNumber 1 -ArchiveDiskNumber 2
```

Answer the high-impact confirmation for each disk. Compare in Disk Management: F: is a basic GPT partition, the archive volume has no letter and appears as a folder under `C:\Mounts`.

### 8.2 FSRM, shadow copies and share (5.2.b)

```powershell
.\Set-LabFsrmClassification.ps1
Get-FsrmClassification -Path F:\Data\Public\salaries.txt | Format-Table Name, Value
Start-FsrmFileManagementJob -Name 'Move confidential out of Public' -Confirm:$false
Wait-FsrmFileManagementJob -Name 'Move confidential out of Public'
```

Open the interactive report under `%systemdrive%\StorageReports\Interactive`. In File Explorer on CL01, open `\\srv-fs02\Data\Projects`, change `plan.txt`, then restore the older content from **Properties → Previous Versions**.

### 8.3 Grow F: online

```powershell
.\Initialize-LabDataDisk.ps1 -DataDiskNumber 1 -ArchiveDiskNumber 2 -ExtendData
```

### 8.4 SMB hardening and SMB over QUIC (5.2.d, 5.2.e)

```powershell
.\Enable-LabSmbOverQuic.ps1 -WhatIf
.\Enable-LabSmbOverQuic.ps1
```

Copy `C:\Lab\smb-quic.cer` to CL-REMOTE (via the hypervisor's file copy or a USB/ISO image). On CL-REMOTE add `10.0.100.41 fs.corp.example.com` to `C:\Windows\System32\drivers\etc\hosts`.

### 8.5 Router

Paste [configs/final/R1.cfg](configs/final/R1.cfg) into R1 (replace `CHANGE_ME_LAB_ONLY` with your own lab secrets).

### 8.6 Clients

```powershell
# CL01 (internal, TCP)
.\Test-LabSmbClient.ps1 -ServerName srv-fs02.corp.example.com -UserName CORP\fin.user1
# CL-REMOTE (internet, QUIC) - elevated for the certificate import
.\Test-LabSmbClient.ps1 -UserName CORP\fin.user1 -Quic -TrustCertificatePath C:\Lab\smb-quic.cer
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Disk layout | `Get-Partition -DiskNumber 1,2 \| ft DiskNumber,DriveLetter,Size,AccessPaths` | F: about 20 GB after 8.3; archive with `C:\Mounts\Archive\` |
| File systems | `Get-Volume \| ft DriveLetter,FileSystemLabel,FileSystem` | Data NTFS, Archive ReFS |
| Classification | `Get-FsrmClassification -Path F:\Data\Projects\plan.txt` | `Confidentiality = Confidential` |
| File management job | `Get-ChildItem F:\Quarantine -Recurse` | `salaries.txt` moved there; `menu.txt` stays in Public |
| Shadow copies | `vssadmin list shadows /for=F:` | At least one shadow copy |
| SMB settings | `Get-SmbServerConfiguration \| fl EnableSMB1Protocol,RequireSecuritySignature,EncryptionCiphers,EnableSMBQUIC` | False, True, AES_256_GCM first, True |
| Certificate mapping | `Get-SmbServerCertificateMapping` | `fs.corp.example.com` with the certificate thumbprint |
| Edge | R1 `show access-lists FROM-INTERNET` | Hits on `udp ... eq 443`; hits on `deny tcp any any eq 445 log` if you try TCP |
| Remote client | `Test-LabSmbClient.ps1 -Quic` on CL-REMOTE | Dialect 3.1.1, Encrypted True, TCP 445 sessions 0 |

## 10. Expected Output

`Test-LabSmbClient.ps1` on CL-REMOTE (illustrative):

```text
The command completed successfully.

ServerName          ShareName UserName        Dialect Signed Encrypted
----------          --------- --------        ------- ------ ---------
fs.corp.example.com Data      CORP\fin.user1  3.1.1   True   True

TCP 445 sessions to fs.corp.example.com (10.0.100.41): 0  (0 while connected = QUIC transport)
```

R1 after a TCP attempt from CL-REMOTE:

```text
R1# show access-lists FROM-INTERNET
Extended IP access list FROM-INTERNET
    10 permit udp any host 10.0.100.41 eq 443 (412 matches)
    20 permit icmp any host 10.0.100.41 echo (4 matches)
    50 deny tcp any any eq 445 log (6 matches)
```

Classification after `Wait-FsrmClassification`:

```text
Name            Value
----            -----
Confidentiality Confidential
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| A | `Set-Disk -Number 2 -IsOffline $true` | `C:\Mounts\Archive` is an empty folder; apps writing there fail | `Get-Disk 2` → Offline; System log (`partmgr`/`disk`) | `Set-Disk -Number 2 -IsOffline $false`; check SAN policy with `Get-StorageSetting` |
| B | Delete the content rule's string or set its namespace to `F:\Other` | Nothing reaches `F:\Quarantine` | `Get-FsrmClassification` on the file shows `Public` only; FSRM report shows no Confidential files | Correct the rule, `Start-FsrmClassification`, rerun the job |
| C | `Remove-SmbServerCertificateMapping -Name fs.corp.example.com` | QUIC connect fails, TCP works internally | `Get-SmbServerCertificateMapping` empty; SMBServer and SMBClient Connectivity event logs | Recreate the mapping |
| D | Do not import `smb-quic.cer` on CL-REMOTE | `net use /TRANSPORT:QUIC` fails with a certificate/trust error | Certificate chain not trusted (self-signed) | Import into LocalMachine\Root, or use a certificate from a CA the clients trust |
| E | `Set-SmbServerConfiguration -EnableSMBQUIC $false -Force` | Remote client times out; ACL counter on UDP 443 keeps increasing | Server no longer listens for QUIC | Re-enable; confirm UDP 443 listener with `Get-NetUDPEndpoint -LocalPort 443` |
| F | Remove the UDP 443 firewall rule on SRV-FS02 | Same timeout as E | `Get-NetFirewallRule -DisplayName 'LAB SMB over QUIC*'`; firewall log drops on 443 | Restore the rule |

## 12. Final Solution

The final state is what the four scripts produce plus [configs/final/R1.cfg](configs/final/R1.cfg): F: (NTFS, grown to the full 20 GB disk), ReFS archive on a mount point, FSRM property `Confidentiality` with two rules, a nightly file management job moving Confidential files out of `F:\Data\Public`, shadow copies on F:, share `Data` with ABE and encryption, SMB1 removed and signing required, certificate mapping for `fs.corp.example.com`, UDP 443 open on the host and on R1 — and TCP 445 still blocked at the edge.

## 13. Lessons Learned

- Script disk layouts: `Initialize-Disk` → `New-Partition` → `Format-Volume` is repeatable; mount points save drive letters and let you add capacity under an existing path.
- Classification separates *what a file is* from *what to do with it*; file management jobs and reports act on the property, not on folder names.
- Ordered-list properties resolve conflicts between rules (folder says Public, content says Confidential) instead of the last rule silently winning.
- SMB over QUIC is still SMB 3.1.1 with encryption, carried in TLS 1.3 over UDP 443; the certificate name must match the name the client uses.
- Harden SMB on the server (signing, encryption, no SMB1) and verify on the client with `Get-SmbConnection` rather than assuming.

## 14. Cleanup and Reset

1. **Checkpoints (fastest).** `Restore-VMCheckpoint -VMName <vm> -Name 'pre-lab-04-01-02' -Confirm:$false` for every VM.
2. **Without checkpoints (SRV-FS02).** `Remove-SmbServerCertificateMapping -Name fs.corp.example.com -Confirm:$false`; remove the lab certificate from `Cert:\LocalMachine\My`;
   `Remove-NetFirewallRule -DisplayName 'LAB SMB over QUIC (UDP 443)'`; `Remove-SmbShare -Name Data -Force`;
   `Remove-FsrmFileManagementJob -Name 'Move confidential out of Public' -Confirm:$false`; `Get-FsrmClassificationRule | Remove-FsrmClassificationRule -Confirm:$false`;
   `Remove-FsrmClassificationPropertyDefinition -Name Confidentiality -Confirm:$false`; `Remove-FsrmStorageReport -Name 'Lab classification report' -Confirm:$false`;
   `vssadmin delete shadowstorage /for=F:`; then `Clear-Disk -Number 1,2 -RemoveData -RemoveOEM -Confirm:$false` (destroys the lab data).
3. **CL-REMOTE.** Remove the hosts entry and the lab certificate from `Cert:\LocalMachine\Root`.
4. **DC01.** `Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name fs -RRType A -Force`.
5. **Host.** Detach and delete `Data.vhdx` and `Archive.vhdx`. Emulator: delete the GNS3/EVE-NG/CML project (R1 holds no persistent state).
