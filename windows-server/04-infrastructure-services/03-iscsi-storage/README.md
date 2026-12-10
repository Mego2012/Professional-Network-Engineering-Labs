# 04-03 — iSCSI Storage

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage storage and file services (block storage)"; Legacy MCSA mapping: 70-740 (Implement storage solutions — iSCSI, MPIO).

> The iSCSI Target Server role and the Microsoft iSCSI Initiator are still included in Windows
> Server 2022/2025. In production, block storage usually comes from a dedicated SAN or from
> Storage Spaces Direct; the in-box target is ideal for labs, test clusters and small sites.
> The iSNS Server feature and the "iSCSI Target Storage Provider (VDS/VSS)" are legacy.

## Learning Objectives

- Explain iSCSI components (initiator, target, portal, IQN, LUN, session, connection) and the TCP 3260 transport.
- Deploy the iSCSI Target Server: virtual disks (VHDX), targets, initiator access lists and listener bindings.
- Connect the Microsoft iSCSI Initiator with persistent sessions and one-way or mutual CHAP, using secure credential input.
- Configure MPIO with two isolated storage networks and choose a load-balance policy.
- Design storage networking (dedicated VLANs/NICs, jumbo frames, no default gateway, no NIC teaming for iSCSI).
- Troubleshoot discovery, login (CHAP, ACL) and path failures.

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-740 (retired 2021-01-31) | Implement server storage: configure iSCSI target and initiator, iSNS, MPIO, Datacenter Bridging | Historical mapping |
| Modern — AZ-802 *Windows Server Administrator Associate* | Manage storage: configure block storage connectivity and storage for clusters (iSCSI/MPIO, S2D) | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### Components

| Term | Meaning | Example |
|---|---|---|
| Initiator | SCSI client that sends commands over TCP | `iqn.1991-05.com.microsoft:srv-cln01.corp.example.com` |
| Target | Server object that exposes LUNs to permitted initiators | `iqn.1991-05.com.microsoft:srv-iscsi01-cluster-target` |
| IQN | iSCSI Qualified Name: `iqn.<yyyy-mm>.<reversed domain>:<unique>` | as above |
| Portal | IP address + TCP port (default **3260**) of a target interface | 10.0.110.50:3260 |
| LUN | Logical unit; on Windows target = a VHDX file | `E:\iSCSI\Witness.vhdx` |
| Session / connection | Logged-in relationship (I_T nexus) / TCP connection inside it | one session per path with MPIO |
| Discovery | SendTargets to a portal, or iSNS (legacy) | `New-IscsiTargetPortal` |

Windows target access control uses **initiator IDs** (`IQN:`, `IPAddress:`, `MACAddress:`, `DNSName:`). Use IQNs — they survive IP changes. Optional **CHAP** authenticates the initiator (one-way); **mutual CHAP** also authenticates the target. CHAP secrets are 12–16 characters on the Microsoft initiator. CHAP is authentication only, **not** encryption — isolate storage traffic (or use IPsec, rarely done).

### Storage network design

```mermaid
flowchart LR
    subgraph INIT["SRV-CLN01 (initiator)"]
        M1["Mgmt NIC<br/>10.0.100.71"]
        S1["iSCSI-A NIC<br/>10.0.110.71"]
        S2["iSCSI-B NIC<br/>10.0.111.71"]
    end
    subgraph TGT["SRV-ISCSI01 (target)"]
        TM["Mgmt NIC<br/>10.0.100.50"]
        T1["iSCSI-A NIC<br/>10.0.110.50"]
        T2["iSCSI-B NIC<br/>10.0.111.50"]
    end
    S1 -- "VLAN 110 path A, TCP 3260" --- T1
    S2 -- "VLAN 111 path B, TCP 3260" --- T2
    M1 -- "VLAN 100 (no iSCSI)" --- TM
```

- Two separate subnets/VLANs, one NIC per path, **no default gateway** and no DNS registration on storage NICs.
- Use **MPIO**, not NIC teaming/LBFO or SET, for iSCSI path redundancy (teaming is unsupported for the software initiator's data path).
- Jumbo frames (MTU 9014 on Windows, 9000+ on switches) end-to-end, or not at all.
- Disable the target listener on the management IP (`Set-IscsiTargetServerSetting -IP 10.0.100.50 -Enable $false`).

### MPIO and DSM policies

The Microsoft DSM (`msdsm`) claims iSCSI disks after `Enable-MSDSMAutomaticClaim -BusType iSCSI` (requires a reboot the first time). Without MPIO, two sessions to the same LUN appear as **two disks** — dangerous.

| Policy | Code | Behaviour |
|---|---|---|
| Failover Only | FOO | One active path, others standby |
| Round Robin | RR | All paths active, I/O rotated (default for most arrays with Windows target) |
| Round Robin with Subset | RRWS | Active subset + standby paths |
| Least Queue Depth | LQD | Path with fewest outstanding I/Os |
| Weighted Paths | WP | Admin-assigned weights |
| Least Blocks | LB | Path with fewest pending bytes |

### Windows target specifics

- LUNs are VHDX files (dynamic by default, `-UseFixed` for fixed; differencing supported). Maximum 64 TB.
- The target is cluster-aware (HA target via a clustered *iSCSI Target Server* role).
- Snapshots via the VSS provider; LUN resize with `Resize-IscsiVirtualDisk` (then extend the partition on the initiator).

## Configuration Reference

```powershell
# ---- Target (SRV-ISCSI01) ----
Install-WindowsFeature -Name FS-iSCSITarget-Server -IncludeManagementTools
Set-IscsiTargetServerSetting -IP 10.0.100.50 -Enable $false        # no iSCSI on management NIC
New-IscsiVirtualDisk -Path 'E:\iSCSI\Data1.vhdx' -SizeBytes 40GB
New-IscsiVirtualDisk -Path 'E:\iSCSI\Witness.vhdx' -SizeBytes 1GB -UseFixed
New-IscsiServerTarget -TargetName 'cluster-target' -InitiatorIds @(
    'IQN:iqn.1991-05.com.microsoft:srv-cln01.corp.example.com',
    'IQN:iqn.1991-05.com.microsoft:srv-cln02.corp.example.com')
Add-IscsiVirtualDiskTargetMapping -TargetName 'cluster-target' -Path 'E:\iSCSI\Data1.vhdx'
Add-IscsiVirtualDiskTargetMapping -TargetName 'cluster-target' -Path 'E:\iSCSI\Witness.vhdx'
$chap = Get-Credential -UserName 'cluster-initiators' -Message 'CHAP secret (12-16 characters)'
Set-IscsiServerTarget -TargetName 'cluster-target' -EnableChap $true -Chap $chap

# ---- Initiator (SRV-CLN01) ----
Set-Service -Name MSiSCSI -StartupType Automatic; Start-Service -Name MSiSCSI
Install-WindowsFeature -Name Multipath-IO
Enable-MSDSMAutomaticClaim -BusType iSCSI          # reboot once after first enable
Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy RR
New-IscsiTargetPortal -TargetPortalAddress 10.0.110.50 -InitiatorPortalAddress 10.0.110.71
New-IscsiTargetPortal -TargetPortalAddress 10.0.111.50 -InitiatorPortalAddress 10.0.111.71
$target = Get-IscsiTarget | Where-Object NodeAddress -like '*cluster-target'
Connect-IscsiTarget -NodeAddress $target.NodeAddress -TargetPortalAddress 10.0.110.50 `
    -InitiatorPortalAddress 10.0.110.71 -IsPersistent $true -IsMultipathEnabled $true `
    -AuthenticationType ONEWAYCHAP -ChapUsername 'cluster-initiators' -ChapSecret $plainSecretFromSecurePrompt
# repeat for 10.0.111.50 / 10.0.111.71, then bring the disk online
Get-Disk | Where-Object BusType -eq 'iSCSI' | Initialize-Disk -PartitionStyle GPT
```

`(Get-InitiatorPort).NodeAddress` shows the initiator IQN to put in the target ACL.

## Verification Commands

| Command | Look for |
|---|---|
| `Get-IscsiServerTarget` (target) | Status Connected, InitiatorIds, LunMappings, EnableChap |
| `Get-IscsiVirtualDisk` | Path, Size, Status |
| `Get-IscsiTargetServerSetting` | Portals enabled only on storage IPs |
| `Get-IscsiSession` (initiator) | Two sessions, IsConnected, IsPersistent, AuthenticationType |
| `Get-IscsiConnection` | Initiator/target addresses per path |
| `mpclaim -s -d` / `mpclaim -s -d <disk#>` | One MPIO disk, policy RR, two paths Active/Optimized |
| `Get-MSDSMAutomaticClaimSettings` | iSCSI True |
| `Get-Disk \| Where-Object BusType -eq iSCSI` | Exactly one disk per LUN |
| `Test-NetConnection 10.0.110.50 -Port 3260` | TCP reachability per path |

## Troubleshooting

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| Discovery finds no targets | Initiator IQN/IP not in target ACL (target hidden), listener disabled on that IP, firewall | `Get-IscsiServerTarget`, `Get-IscsiTargetServerSetting`, port 3260 |
| Login fails "Authentication failure" (0xEFFF0009 / status 0x00000201) | CHAP user/secret mismatch, mutual CHAP not configured on both | iSCSIPrt events 1/3, re-enter secret |
| Same LUN visible twice | MPIO not installed or not claiming iSCSI | `mpclaim -s -d`, `Enable-MSDSMAutomaticClaim` + reboot |
| Disk disappears after reboot | Session not persistent / service manual | `Get-IscsiSession \| fl IsPersistent`, MSiSCSI startup type |
| Slow/erratic I/O | MTU mismatch (jumbo on one side), storage traffic on management VLAN | `ping -f -l 8972 10.0.110.50` |
| Path failure not survived | Both sessions on same subnet/NIC; FOO with only one path | `Get-IscsiConnection` |

## Knowledge Check

**Q1.** What is the default iSCSI TCP port and why should storage NICs have no default gateway?

<details><summary>Answer</summary>

TCP 3260. Storage traffic must stay on the isolated, directly connected storage subnets; a gateway could route iSCSI over the wrong interface or expose it, and causes Windows to prefer unexpected paths.

</details>

**Q2.** Why is MPIO required before connecting two sessions to the same target?

<details><summary>Answer</summary>

Without the MPIO DSM claiming the device, Windows sees each session's LUN as a separate disk; writing to both can corrupt data. MPIO merges the paths into one multipath disk.

</details>

**Q3.** Which initiator ID type is preferred in the target's access list?

<details><summary>Answer</summary>

`IQN:` — it is unique per host and does not change with IP address or NIC replacement.

</details>

**Q4.** Does CHAP encrypt iSCSI traffic?

<details><summary>Answer</summary>

No. CHAP only authenticates (challenge/response). Data remains clear text; isolation via dedicated VLANs is the primary protection.

</details>

**Q5.** What is the difference between Round Robin and Failover Only?

<details><summary>Answer</summary>

Round Robin uses all active paths for I/O in rotation (throughput + redundancy); Failover Only uses one path and switches to a standby path only on failure.

</details>

**Q6.** Why is NIC teaming not used for iSCSI with the Microsoft initiator?

<details><summary>Answer</summary>

Microsoft does not support teaming for the software iSCSI data path; MPIO provides path redundancy and load balancing at the storage layer with faster, SCSI-aware failover.

</details>

**Q7.** How do you grow a LUN served by the Windows target?

<details><summary>Answer</summary>

`Resize-IscsiVirtualDisk -Path <vhdx> -SizeBytes <new>` on the target, then rescan disks (`Update-HostStorageCache`) and extend the partition (`Resize-Partition`) on the initiator.

</details>

**Q8.** What happens to the target listener after `Set-IscsiTargetServerSetting -IP 10.0.100.50 -Enable $false`?

<details><summary>Answer</summary>

The target no longer listens on that address, so initiators cannot discover or log in over the management network; only the remaining enabled portals are used.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-04-03-02-iscsi-target-basics](labs/win-lab-04-03-02-iscsi-target-basics/README.md) | Fundamentals | Single-path target and initiator, IQN ACL, persistent login, GPT disk with NTFS/ReFS volume and mount point, online LUN expansion |
| [win-lab-04-03-iscsi-mpio](labs/win-lab-04-03-iscsi-mpio/README.md) | Intermediate | iSCSI Target Server with two storage VLANs, CHAP via secure prompt, MPIO Round Robin initiator, data and witness LUNs for a cluster |
| [win-lab-04-03-03-iscsi-path-troubleshooting](labs/win-lab-04-03-03-iscsi-path-troubleshooting/README.md) | Advanced | Five simultaneous faults (IQN ACL, listener, firewall, LUN mapping, MPIO policy) isolated per path and node |

Next: shared storage is consumed by [failover clustering](../05-failover-clustering/README.md).

### References

- Microsoft Learn — iSCSI Target Server overview: <https://learn.microsoft.com/windows-server/storage/iscsi/iscsi-target-server>
- Microsoft Learn — IscsiTarget / iSCSI PowerShell modules: <https://learn.microsoft.com/powershell/module/iscsitarget/>, <https://learn.microsoft.com/powershell/module/iscsi/>
- Microsoft Learn — MPIO PowerShell module: <https://learn.microsoft.com/powershell/module/mpio/>
- RFC 7143 (iSCSI protocol, consolidated)

## ملخص بالعربية

**iSCSI** ينقل أوامر SCSI فوق TCP على المنفذ 3260. الـ **initiator** هو الخادم الذي يستخدم القرص، والـ **target** هو الخادم الذي يقدّم الأقراص (LUN)، وفي Windows يكون كل LUN ملف VHDX. يُعرَّف كل طرف باسم **IQN**، ويحدد الـ target قائمة الـ initiators المسموح لهم، ويمكن إضافة **CHAP** للمصادقة (وليس للتشفير).

أفضل تصميم: شبكتان منفصلتان للتخزين (VLAN 110 و111) دون بوابة افتراضية، و**MPIO** بدلاً من NIC teaming لدمج المسارين في قرص واحد مع سياسة Round Robin. بدون MPIO سيظهر نفس الـ LUN كقرصين وقد تتلف البيانات.

للتحقق استخدم `Get-IscsiSession` و`mpclaim -s -d`، وعند فشل الدخول افحص قائمة الـ initiators وكلمة سر CHAP، ويجب إدخال الأسرار عبر `Get-Credential` أو `Read-Host -AsSecureString` وليس كنص صريح.
