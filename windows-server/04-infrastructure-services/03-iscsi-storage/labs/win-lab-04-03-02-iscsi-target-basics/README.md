# Lab 04-03-02 — iSCSI Fundamentals: Target, Initiator, Disks and Volumes

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-03-02-iscsi-target-basics` |
| Track / Module | Windows Server — [04-03 iSCSI Storage](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — first of three labs in this module |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (free, 180 days); any desktop/server hypervisor; in-box roles only; no nested virtualization; not CML-Free compatible (Windows images) |
| Exam mapping | Modern: AZ-802 5.3.i iSCSI, 5.3.a disks and volumes, 5.3.h NTFS/ReFS — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement server storage" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Install the iSCSI Target Server role service and restrict its listener to a dedicated storage network.
- Create an iSCSI virtual disk (VHDX LUN), a target and an IQN-based access list.
- Discover and log in from the Microsoft iSCSI Initiator with a persistent session bound to the storage NIC.
- Initialize the LUN (GPT), create a partition, choose NTFS or ReFS, and add a folder mount point.
- Expand the LUN online on the target and extend the volume on the initiator.

## 2. Scenario

The application team needs 20 GB of extra block storage on SRV-APP01 today and
expects it to grow. There is no SAN; SRV-ISCSI01 already has a large data volume
(E:). The storage traffic must stay off the management network. This lab is the
single-path foundation; [Lab 04-03 (intermediate)](../win-lab-04-03-iscsi-mpio/README.md)
adds a second path, MPIO and CHAP, and [Lab 04-03-03 (advanced)](../win-lab-04-03-03-iscsi-path-troubleshooting/README.md)
troubleshoots a broken multipath deployment.

## 3. Required Devices

| Device | Role | Image | NICs | vCPU / RAM | Qty |
|---|---|---|---|---|---|
| DC01 | DC, DNS for `corp.example.com` | Windows Server 2022/2025 (evaluation) | 1 | 2 / 2 GB | 1 |
| SRV-ISCSI01 | iSCSI Target Server | Windows Server 2022/2025 + 60 GB data VHDX (E:) | 2 | 2 / 2 GB | 1 |
| SRV-APP01 | iSCSI initiator | Windows Server 2022/2025 | 2 | 2 / 2 GB | 1 |
| LAB-SW | Hyper-V private switch (VLAN 100, 110) | Hyper-V private virtual switch | — | — | 1 |

Four nodes only. No nested virtualization is required. Windows Server images are not CML reference images, so the lab
is not CML-Free compatible even though it is small; use Hyper-V, VMware, VirtualBox or GNS3 with a self-built QEMU image.
Take a checkpoint named `Baseline` of all three VMs after domain join (used in section 14).

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01<br/>Mgmt 10.0.100.10"]
    subgraph T["SRV-ISCSI01"]
        T0["Mgmt 10.0.100.50<br/>(listener disabled)"]
        TA["iSCSI-A 10.0.110.50<br/>TCP 3260"]
        L["E:\iSCSI\App1.vhdx<br/>target app-target"]
    end
    subgraph I["SRV-APP01"]
        I0["Mgmt 10.0.100.73"]
        IA["iSCSI-A 10.0.110.73"]
        V["G: App1 (ReFS)<br/>+ C:\Mounts\App1"]
    end
    DC01 --- |"VLAN 100 10.0.100.0/24"| T0
    DC01 --- |"VLAN 100"| I0
    IA === |"VLAN 110 10.0.110.0/24<br/>single path, TCP 3260"| TA
```

## 5. IP Addressing Table

| Device | NIC (renamed) | IPv4 | Gateway | DNS server | Register in DNS |
|---|---|---|---|---|---|
| DC01 | Mgmt | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | Yes |
| SRV-ISCSI01 | Mgmt | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 | Yes |
| SRV-ISCSI01 | iSCSI-A | 10.0.110.50/24 | none | none | No |
| SRV-APP01 | Mgmt | 10.0.100.73/24 | 10.0.100.1 | 10.0.100.10 | Yes |
| SRV-APP01 | iSCSI-A | 10.0.110.73/24 | none | none | No |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | vNICs | Purpose |
|---|---|---|---|---|
| LAB-SW (Private) | 100 | 10.0.100.0/24 | Mgmt of all VMs | AD, DNS, management |
| LAB-SW (Private) | 110 | 10.0.110.0/24 | iSCSI-A of SRV-ISCSI01 and SRV-APP01 | Storage (not routed) |

```powershell
# Lab host: second vNIC for storage, access VLAN 110, guest-visible device names
Add-VMNetworkAdapter -VMName SRV-APP01 -SwitchName LAB-SW -Name iSCSI-A -DeviceNaming On
Set-VMNetworkAdapterVlan -VMName SRV-APP01 -VMNetworkAdapterName iSCSI-A -Access -VlanId 110
Set-VMNetworkAdapterVlan -VMName SRV-APP01 -VMNetworkAdapterName 'Network Adapter' -Access -VlanId 100
```

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabBasicIscsiTarget.ps1](scripts/New-LabBasicIscsiTarget.ps1) | SRV-ISCSI01 | Role, listener on storage IP only, VHDX LUN, target `app-target`, IQN ACL, mapping |
| [scripts/Connect-LabBasicIscsiDisk.ps1](scripts/Connect-LabBasicIscsiDisk.ps1) | SRV-APP01 | MSiSCSI service, portal, persistent login, GPT disk, NTFS/ReFS volume G:, mount point |
| [scripts/Remove-LabBasicIscsi.ps1](scripts/Remove-LabBasicIscsi.ps1) | SRV-APP01 then SRV-ISCSI01 | Cleanup (section 14) |

All scripts support `-WhatIf`/`-Confirm` and contain no secrets (this lab uses no CHAP).

## 8. Implementation Steps

**Task 1 — Storage NICs.** On both servers rename the adapters (`Rename-NetAdapter`; use `Get-NetAdapterAdvancedProperty -DisplayName 'Hyper-V Network Adapter Name'` to identify them) and address the storage NIC without gateway or DNS registration:

```powershell
New-NetIPAddress -InterfaceAlias iSCSI-A -IPAddress 10.0.110.73 -PrefixLength 24     # 10.0.110.50 on SRV-ISCSI01
Set-DnsClient -InterfaceAlias iSCSI-A -RegisterThisConnectionsAddress $false
```

**Task 2 — Read the initiator IQN.** On SRV-APP01 start the initiator service once, then read the IQN:

```powershell
Start-Service MSiSCSI; (Get-InitiatorPort).NodeAddress
# iqn.1991-05.com.microsoft:srv-app01.corp.example.com
```

**Task 3 — Target.** On SRV-ISCSI01 (E: online and formatted):

```powershell
.\New-LabBasicIscsiTarget.ps1 -ManagementIP 10.0.100.50 -InitiatorIqn 'iqn.1991-05.com.microsoft:srv-app01.corp.example.com' -WhatIf
.\New-LabBasicIscsiTarget.ps1 -ManagementIP 10.0.100.50 -InitiatorIqn 'iqn.1991-05.com.microsoft:srv-app01.corp.example.com'
```

The access list is what makes the target visible: an initiator whose IQN is not listed discovers the portal but no targets.

**Task 4 — Initiator, disk and volume.** On SRV-APP01:

```powershell
.\Connect-LabBasicIscsiDisk.ps1 -FileSystem ReFS -MountFolder C:\Mounts\App1 -WhatIf
.\Connect-LabBasicIscsiDisk.ps1 -FileSystem ReFS -MountFolder C:\Mounts\App1
```

Choose **ReFS** for data volumes that need integrity streams/large files (no boot volume, no NTFS compression, EFS or disk quotas), **NTFS** when the application needs those NTFS features. The same volume is reachable as `G:\` and `C:\Mounts\App1`.

**Task 5 — Online expansion.** Copy some files to G:, then on SRV-ISCSI01 grow the LUN while it is in use, and on SRV-APP01 rescan and extend:

```powershell
Resize-IscsiVirtualDisk -Path E:\iSCSI\App1.vhdx -SizeBytes 30GB              # SRV-ISCSI01
Update-HostStorageCache                                                     # SRV-APP01
$max = (Get-PartitionSupportedSize -DriveLetter G).SizeMax
Resize-Partition -DriveLetter G -Size $max
```

**Task 6 — Persistence test.** Restart SRV-APP01. G: must return without manual action (persistent login + MSiSCSI Automatic).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Listener | `Get-IscsiTargetServerSetting \| Select-Object -ExpandProperty Portals` (target) | Only 10.0.110.50 (and IPv6 link-local) enabled |
| Target | `Get-IscsiServerTarget app-target \| fl Status,InitiatorIds,LunMappings` | Connected, one IQN, one LUN |
| Session | `Get-IscsiSession \| ft InitiatorPortalAddress,TargetNodeAddress,IsConnected,IsPersistent` | One persistent session from 10.0.110.73 |
| Connection path | `Get-IscsiConnection \| ft InitiatorAddress,TargetAddress,TargetPortNumber` | 10.0.110.73 → 10.0.110.50:3260 (not the Mgmt IP) |
| Disk | `Get-Disk \| Where-Object BusType -eq iSCSI \| ft Number,PartitionStyle,OperationalStatus,Size` | GPT, Online, 30 GB after Task 5 |
| Volume | `Get-Volume -DriveLetter G`; `Get-Partition -DriveLetter G \| Select-Object -ExpandProperty AccessPaths` | ReFS, label App1, drive letter and mount folder |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-IscsiConnection | Format-Table InitiatorAddress, TargetAddress, TargetPortNumber

InitiatorAddress TargetAddress TargetPortNumber
---------------- ------------- ----------------
10.0.110.73      10.0.110.50               3260

PS C:\> Get-Volume -DriveLetter G | Format-Table DriveLetter, FileSystem, FileSystemLabel, Size, SizeRemaining

DriveLetter FileSystem FileSystemLabel        Size SizeRemaining
----------- ---------- ---------------        ---- -------------
G           ReFS       App1            31.94 GB      30.61 GB
```

```text
PS C:\> Get-IscsiServerTarget app-target | Format-List TargetName, Status, InitiatorIds

TargetName   : app-target
Status       : Connected
InitiatorIds : {IQN:iqn.1991-05.com.microsoft:srv-app01.corp.example.com}
```

## 11. Troubleshooting Scenarios

**Fault A — IQN typo in the access list (target not discovered)**

- *Break it:* `Set-IscsiServerTarget -TargetName app-target -InitiatorIds 'IQN:iqn.1991-05.com.microsoft:srv-app1.corp.example.com'`, then on SRV-APP01 `Update-IscsiTarget` after disconnecting.
- *Symptoms:* the portal is added without error, but `Get-IscsiTarget` returns nothing; after a reboot G: is missing.
- *Diagnose:* compare `(Get-InitiatorPort).NodeAddress` on SRV-APP01 with `(Get-IscsiServerTarget app-target).InitiatorIds` on the target.
- *Root cause:* the target only advertises itself to initiators in its access list.
- *Fix:* `Set-IscsiServerTarget -TargetName app-target -InitiatorIds 'IQN:iqn.1991-05.com.microsoft:srv-app01.corp.example.com'`, then `Update-IscsiTarget` and `Connect-IscsiTarget ... -IsPersistent $true`.

**Fault B — Portal added on the management address**

- *Break it:* `New-IscsiTargetPortal -TargetPortalAddress 10.0.100.50` (no initiator portal).
- *Symptoms:* discovery fails with a connection error (*"The target did not respond in time"* / no targets) because the listener on 10.0.100.50 is disabled; if you had left it enabled, storage traffic would silently use the management network.
- *Diagnose:* `Test-NetConnection 10.0.100.50 -Port 3260` (fails) vs `Test-NetConnection 10.0.110.50 -Port 3260` (succeeds); `Get-IscsiTargetServerSetting` on the target.
- *Fix:* `Remove-IscsiTargetPortal -TargetPortalAddress 10.0.100.50 -Confirm:$false` and add the 10.0.110.50 portal with `-InitiatorPortalAddress 10.0.110.73`.

**Fault C — Volume not extended after LUN growth**

- *Symptoms:* the target shows 30 GB, Disk Management on SRV-APP01 still shows 20 GB (or unallocated space after the partition).
- *Diagnose:* `Get-Disk -Number <n> | fl Size, AllocatedSize`; `Get-PartitionSupportedSize -DriveLetter G`.
- *Root cause:* the initiator did not rescan, or the partition was not extended.
- *Fix:* `Update-HostStorageCache`, then `Resize-Partition` to `SizeMax`.

## 12. Final Solution

- SRV-ISCSI01: role FS-iSCSITarget-Server, listener only on 10.0.110.50, LUN `E:\iSCSI\App1.vhdx` (dynamic, 30 GB after expansion) mapped to `app-target`, ACL = SRV-APP01 IQN ([New-LabBasicIscsiTarget.ps1](scripts/New-LabBasicIscsiTarget.ps1)).
- SRV-APP01: MSiSCSI Automatic, portal 10.0.110.50 via 10.0.110.73, persistent session, GPT disk with ReFS volume `G:` (label App1) also mounted at `C:\Mounts\App1` ([Connect-LabBasicIscsiDisk.ps1](scripts/Connect-LabBasicIscsiDisk.ps1)).

## 13. Lessons Learned

- iSCSI is just SCSI over TCP 3260: target (server), initiator (client), IQN (identity), LUN (VHDX file on Windows).
- The IQN access list is the first security boundary; a wrong IQN looks like "no storage", not like "access denied".
- Bind the portal to the storage NIC on both sides; otherwise traffic can drift to the management network.
- A single path has no redundancy — losing the NIC or VLAN loses the disk. The intermediate lab fixes this with MPIO.
- LUNs and volumes grow online in two steps: target (`Resize-IscsiVirtualDisk`) and initiator (rescan + `Resize-Partition`).

## 14. Cleanup and Reset

1. **Fastest:** shut down the VMs and revert to the `Baseline` checkpoint on the lab host:
   `Restore-VMCheckpoint -VMName SRV-ISCSI01, SRV-APP01 -Name Baseline -Confirm:$false`.
2. **Script removal (keeps the VMs):** on SRV-APP01 `.\Remove-LabBasicIscsi.ps1 -Role Initiator`, then on SRV-ISCSI01
   `.\Remove-LabBasicIscsi.ps1 -Role Target -DeleteVhdx` (both prompt for confirmation; add `-WhatIf` first).
3. Remove the storage vNIC if you will not continue to [Lab 04-03](../win-lab-04-03-iscsi-mpio/README.md):
   `Remove-VMNetworkAdapter -VMName SRV-APP01 -Name iSCSI-A` on the lab host.
