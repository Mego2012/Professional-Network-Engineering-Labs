# Lab 04-03 — iSCSI Target Server, CHAP and MPIO

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-03-iscsi-mpio` |
| Track / Module | Windows Server — [04-03 iSCSI Storage](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — two-path MPIO, CHAP and cluster LUNs on top of the basics in [04-03-02](../win-lab-04-03-02-iscsi-target-basics/README.md) |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (free, 180 days); Hyper-V/VMware/VirtualBox host; in-box iSCSI Target and MPIO; not CML-Free compatible |
| Exam mapping | Modern: AZ-802 manage storage (block storage, MPIO) — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement server storage" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — scripts not executed |

## 1. Objective

- Build two isolated storage VLANs and dedicate one NIC per path on target and initiator.
- Install the iSCSI Target Server, restrict the listener to storage IPs, create a data LUN and a witness LUN, and allow only the cluster nodes' IQNs.
- Protect the target with one-way CHAP using secrets entered at secure prompts.
- Connect the initiator over both paths with persistent, multipath-enabled sessions and MPIO Round Robin.
- Prove path redundancy by disconnecting one storage vNIC during I/O.

## 2. Scenario

The infrastructure team is preparing shared storage for a two-node file server
cluster ([Lab 04-05](../../../05-failover-clustering/labs/win-lab-04-05-failover-cluster-fs/README.md)).
No SAN is available in the lab, so SRV-ISCSI01 provides block storage. Storage
must survive the loss of a NIC or switch path, and only the cluster nodes may log in.
This lab configures SRV-CLN01; repeat the initiator part on SRV-CLN02 for the cluster lab.

## 3. Required Devices

| Device | Role | Image | NICs | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 | 1 | 1 |
| SRV-ISCSI01 | iSCSI Target Server | Windows Server 2022/2025 + 60 GB data VHDX (E:) | 3 | 1 |
| SRV-CLN01 | Initiator (future cluster node 1) | Windows Server 2022/2025 | 3 | 1 |
| SRV-CLN02 | Optional second initiator (cluster node 2) | Windows Server 2022/2025 | 3 | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph T["SRV-ISCSI01"]
        T0["Mgmt 10.0.100.50"]
        TA["iSCSI-A 10.0.110.50"]
        TB["iSCSI-B 10.0.111.50"]
    end
    subgraph I["SRV-CLN01"]
        I0["Mgmt 10.0.100.71"]
        IA["iSCSI-A 10.0.110.71"]
        IB["iSCSI-B 10.0.111.71"]
    end
    DC01["DC01 10.0.100.10"]
    I0 --- |"VLAN 100"| T0
    I0 --- DC01
    IA === |"VLAN 110 — path A<br/>TCP 3260, MTU 9014"| TA
    IB === |"VLAN 111 — path B<br/>TCP 3260, MTU 9014"| TB
```

## 5. IP Addressing Table

| Device | NIC (renamed) | IPv4 | Gateway | DNS registration |
|---|---|---|---|---|
| DC01 | Mgmt | 10.0.100.10/24 | 10.0.100.1 | Yes |
| SRV-ISCSI01 | Mgmt | 10.0.100.50/24 | 10.0.100.1 | Yes |
| SRV-ISCSI01 | iSCSI-A | 10.0.110.50/24 | none | No |
| SRV-ISCSI01 | iSCSI-B | 10.0.111.50/24 | none | No |
| SRV-CLN01 | Mgmt | 10.0.100.71/24 | 10.0.100.1 | Yes |
| SRV-CLN01 | iSCSI-A | 10.0.110.71/24 | none | No |
| SRV-CLN01 | iSCSI-B | 10.0.111.71/24 | none | No |
| SRV-CLN02 | Mgmt / iSCSI-A / iSCSI-B | 10.0.100.72, 10.0.110.72, 10.0.111.72 | 10.0.100.1 on Mgmt only | Mgmt only |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | vNICs | Notes |
|---|---|---|---|---|
| LAB-TRUNK (Private) | 100 | 10.0.100.0/24 | all Mgmt | Management, AD |
| LAB-TRUNK (Private) | 110 | 10.0.110.0/24 | iSCSI-A on target and initiators | Storage path A |
| LAB-TRUNK (Private) | 111 | 10.0.111.0/24 | iSCSI-B on target and initiators | Storage path B |

```powershell
# Host: add storage vNICs and tag them (repeat per VM)
Add-VMNetworkAdapter -VMName SRV-CLN01 -SwitchName LAB-TRUNK -Name iSCSI-A
Add-VMNetworkAdapter -VMName SRV-CLN01 -SwitchName LAB-TRUNK -Name iSCSI-B
Set-VMNetworkAdapterVlan -VMName SRV-CLN01 -VMNetworkAdapterName iSCSI-A -Access -VlanId 110
Set-VMNetworkAdapterVlan -VMName SRV-CLN01 -VMNetworkAdapterName iSCSI-B -Access -VlanId 111
```

Enable *Device naming* (`Set-VMNetworkAdapter -DeviceNaming On`) so guest NICs can be identified and renamed. In a fully isolated private switch, separate VLANs are logically equivalent to two physical storage switches.

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-LabIscsiTarget.ps1](scripts/Initialize-LabIscsiTarget.ps1) | SRV-ISCSI01 | Role, listener binding, LUNs, target ACL, CHAP |
| [scripts/Connect-LabIscsiInitiator.ps1](scripts/Connect-LabIscsiInitiator.ps1) | SRV-CLN01 (and SRV-CLN02) | Storage NIC settings, MPIO, portals, two CHAP sessions, verification |

## 8. Implementation Steps

**Task 1 — Storage NICs (both servers).** Rename guest NICs to `Mgmt`, `iSCSI-A`, `iSCSI-B`; assign the addresses above. The initiator script also clears the gateway, disables DNS registration and sets jumbo frames on the storage NICs.

**Task 2 — Get the initiator IQNs.** On each node: `(Get-InitiatorPort).NodeAddress` → e.g. `iqn.1991-05.com.microsoft:srv-cln01.corp.example.com`.

**Task 3 — Target.**

```powershell
.\Initialize-LabIscsiTarget.ps1 -ManagementIP 10.0.100.50 `
    -InitiatorIqn 'iqn.1991-05.com.microsoft:srv-cln01.corp.example.com','iqn.1991-05.com.microsoft:srv-cln02.corp.example.com' -WhatIf
```

Run without `-WhatIf`; you are prompted for the CHAP user name and secret (12–16 characters) via `Get-Credential`.

**Task 4 — MPIO and sessions (SRV-CLN01).** First run installs MPIO and asks for a reboot; run again after the reboot:

```powershell
.\Connect-LabIscsiInitiator.ps1 -TargetPortal 10.0.110.50,10.0.111.50 -InitiatorPortal 10.0.110.71,10.0.111.71 -WhatIf
.\Connect-LabIscsiInitiator.ps1 -TargetPortal 10.0.110.50,10.0.111.50 -InitiatorPortal 10.0.110.71,10.0.111.71
```

You enter the same CHAP secret with `Read-Host -AsSecureString`.

**Task 5 — Disk.** On SRV-CLN01 only (the cluster lab will take it over): `Get-Disk | Where-Object BusType -eq iSCSI | Where-Object Size -gt 10GB | Initialize-Disk -PartitionStyle GPT -PassThru | New-Partition -UseMaximumSize -AssignDriveLetter | Format-Volume -FileSystem NTFS -NewFileSystemLabel Data1`.

**Task 6 — Path failure test.** Start a large copy to the new volume, then on the host `Disconnect-VMNetworkAdapter -VMName SRV-CLN01 -Name iSCSI-A`. The copy continues; `mpclaim -s -d <n>` shows one path failed. Reconnect with `Connect-VMNetworkAdapter -VMName SRV-CLN01 -Name iSCSI-A -SwitchName LAB-TRUNK`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Listener | `Get-IscsiTargetServerSetting \| Select-Object -ExpandProperty Portals` | 10.0.100.50 Enabled False |
| Target | `Get-IscsiServerTarget \| fl TargetName,Status,InitiatorIds,EnableChap,LunMappings` | Connected, two IQNs, CHAP True, two LUNs |
| Sessions | `Get-IscsiSession \| ft TargetNodeAddress,InitiatorPortalAddress,IsConnected,IsPersistent,AuthenticationType` | Two sessions, ONEWAYCHAP, persistent |
| MPIO | `mpclaim -s -d` | Two MPIO disks (Data1, Witness), policy RR |
| Single disk per LUN | `Get-Disk \| Where-Object BusType -eq iSCSI` | 2 disks (not 4) |

## 10. Expected Output

Representative output.

```text
C:\> mpclaim -s -d

For more information about a particular disk, use 'mpclaim -s -d #' where # is the MPIO disk number.

MPIO Disk    System Disk  LB Policy    DSM Name
-------------------------------------------------------------------------------
MPIO Disk1   Disk 1       RR           Microsoft DSM
MPIO Disk0   Disk 2       RR           Microsoft DSM

C:\> mpclaim -s -d 1
MPIO Disk1: 02 Paths, Round Robin, Symmetric Access
    Controlling DSM: Microsoft DSM
    SN: 600140516C4E6A1F4DFA9A0B3C9D1E2F
    Supported Load Balance Policies: FOO RR RRWS LQD WP LB

    Path ID          State              SCSI Address      Weight
    ---------------------------------------------------------------------------
    0000000077030001 Active/Optimized   003|000|001|000   0
    0000000077030000 Active/Optimized   003|000|000|000   0
```

```text
PS C:\> Get-IscsiSession | Format-Table InitiatorPortalAddress, TargetNodeAddress, IsConnected, AuthenticationType

InitiatorPortalAddress TargetNodeAddress                                          IsConnected AuthenticationType
---------------------- -----------------                                          ----------- ------------------
10.0.110.71            iqn.1991-05.com.microsoft:srv-iscsi01-cluster-target-target True        ONEWAYCHAP
10.0.111.71            iqn.1991-05.com.microsoft:srv-iscsi01-cluster-target-target True        ONEWAYCHAP
```

## 11. Troubleshooting Scenarios

**Fault A — CHAP secret mismatch**

- *Break it:* on SRV-ISCSI01 rerun `Set-IscsiServerTarget -TargetName cluster-target -EnableChap $true -Chap (Get-Credential)` with a different secret; on SRV-CLN01 `Disconnect-IscsiTarget -NodeAddress <iqn> -Confirm:$false` and reconnect with the old secret.
- *Symptoms:* `Connect-IscsiTarget` fails with *"Authentication Failure"*; discovery still lists the target; the iSCSI disks vanish from Disk Management.
- *Diagnose:* System log, source **iScsiPrt**, event 1 (*Initiator failed to connect to the target*) with login status 0x0201 (authentication failure); `Get-IscsiServerTarget | fl EnableChap,Chap` on the target.
- *Root cause:* the secret configured on the target differs from the one the initiator sends.
- *Fix:* reset the secret on both sides; reconnect with `-IsPersistent $true` (old persistent logins keep the old secret — remove them with `Unregister-IscsiSession` first).

**Fault B — MPIO not claiming iSCSI disks**

- *Break it:* `Disable-MSDSMAutomaticClaim -BusType iSCSI`, reboot SRV-CLN01.
- *Symptoms:* Disk Management shows **four** iSCSI disks; one copy of each LUN is Offline with *"The disk is offline because it has a duplicate disk signature"* (or similar policy message).
- *Diagnose:* `mpclaim -s -d` lists no MPIO disks; `Get-MSDSMAutomaticClaimSettings` shows iSCSI False.
- *Root cause:* each session presents the LUN as a separate device.
- *Fix:* `Enable-MSDSMAutomaticClaim -BusType iSCSI`, reboot. Never bring the duplicate disk online.

**Fault C — One path down (VLAN mismatch)**

- *Break it:* on the host `Set-VMNetworkAdapterVlan -VMName SRV-CLN01 -VMNetworkAdapterName iSCSI-B -Access -VlanId 112`.
- *Symptoms:* storage still works, but only one session exists after reconnect; `mpclaim` shows one path; iScsiPrt events 20/39 (connection lost / failed).
- *Diagnose:* `Test-NetConnection 10.0.111.50 -Port 3260` from SRV-CLN01 fails; `Get-VMNetworkAdapterVlan -VMName SRV-CLN01`.
- *Fix:* restore VLAN 111; the persistent session reconnects automatically.

**Fault D — Initiator not in the target ACL**

- *Symptoms:* SRV-CLN02 adds the portal but `Get-IscsiTarget` returns nothing.
- *Fix:* `Set-IscsiServerTarget -TargetName cluster-target -InitiatorIds <full list>` (the parameter replaces the list — include every IQN).

## 12. Final Solution

- SRV-ISCSI01: listener on 10.0.110.50 and 10.0.111.50 only; LUNs `E:\iSCSI\Data1.vhdx` (40 GB dynamic) and `E:\iSCSI\Witness.vhdx` (1 GB fixed) mapped to `cluster-target`, ACL = cluster node IQNs, one-way CHAP ([Initialize-LabIscsiTarget.ps1](scripts/Initialize-LabIscsiTarget.ps1)).
- SRV-CLN01: storage NICs without gateway/DNS registration, MTU 9014, MPIO claiming iSCSI with RR, two persistent ONEWAYCHAP sessions ([Connect-LabIscsiInitiator.ps1](scripts/Connect-LabIscsiInitiator.ps1)).

## 13. Lessons Learned

- Separate storage subnets and MPIO are what make iSCSI resilient — not NIC teaming.
- Install and enable MPIO **before** creating the second session; duplicate disks are a data-corruption risk.
- Use IQN-based ACLs and CHAP; treat CHAP as authentication only and keep storage VLANs non-routed.
- Persistent logins store the CHAP secret; when rotating secrets, clean old persistent logins.
- The Windows target is excellent for labs and small clusters; production clusters usually use a SAN or Storage Spaces Direct.

> **ملاحظة:** إذا ظهر نفس الـ LUN كقرصين فلا تجعل القرص الثاني Online أبداً — فعّل MPIO أولاً.

## 14. Cleanup and Reset

Keep the final state if you continue with [Lab 04-03-03](../win-lab-04-03-03-iscsi-path-troubleshooting/README.md) or the cluster labs in [04-05](../../../05-failover-clustering/README.md); they start from it. To reset this lab:

1. **Fastest — revert checkpoints.** If you took a `Baseline` checkpoint before Task 1 (recommended), on the lab host run
   `Get-VM DC01, SRV-ISCSI01, SRV-CLN01, SRV-CLN02 -ErrorAction SilentlyContinue | Stop-VM -TurnOff -Force` and then
   `Restore-VMCheckpoint -VMName SRV-ISCSI01, SRV-CLN01, SRV-CLN02 -Name Baseline -Confirm:$false`.
2. **Manual removal — initiator(s) first** (SRV-CLN01, SRV-CLN02):

   ```powershell
   Get-IscsiSession | Where-Object IsPersistent | Unregister-IscsiSession      # remove persistent logins (stores the CHAP secret)
   Get-IscsiTarget | Where-Object IsConnected | Disconnect-IscsiTarget -Confirm:$false
   Get-IscsiTargetPortal | Remove-IscsiTargetPortal -Confirm:$false
   Disable-MSDSMAutomaticClaim -BusType iSCSI                               # optional: return MPIO to defaults
   ```

3. **Target** (SRV-ISCSI01):

   ```powershell
   Remove-IscsiServerTarget -TargetName cluster-target
   Remove-IscsiVirtualDisk -Path E:\iSCSI\Data1.vhdx, E:\iSCSI\Witness.vhdx   # removes the objects, not the files
   Remove-Item E:\iSCSI\Data1.vhdx, E:\iSCSI\Witness.vhdx -Confirm
   Set-IscsiTargetServerSetting -IP 10.0.100.50 -Enable $true                  # restore the default listener
   ```

4. Optional: remove the role and feature (`Uninstall-WindowsFeature FS-iSCSITarget-Server`, `Uninstall-WindowsFeature Multipath-IO`, reboot) and the extra storage vNICs on the host (`Remove-VMNetworkAdapter -VMName SRV-CLN01 -Name iSCSI-A, iSCSI-B`).
