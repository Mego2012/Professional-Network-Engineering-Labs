# Lab 04-04 — Nested Hyper-V: VLAN Switching, Live Migration and Replica

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-hyperv-vswitch-replica` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V (outer host Windows Server 2022/2025 or Windows 11 Pro with ≥ 32 GB RAM); VMware Workstation with "Virtualize Intel VT-x/EPT" enabled as an alternative outer host |
| Exam mapping | Modern: AZ-802 manage Hyper-V and guest VMs — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement Hyper-V" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — scripts not executed |

## 1. Objective

- Prepare two nested Hyper-V hosts (HV01, HV02) on one physical lab host with trunked vNICs, MAC spoofing and exposed virtualization extensions.
- Build an external switch `VM-EXT` on each nested host with a VLAN-tagged management vNIC and a dedicated live-migration vNIC.
- Create a generation 2 VM with Secure Boot, vTPM, dynamic memory and production checkpoints in VLAN 10.
- Configure Kerberos-based live migration with constrained delegation and perform a shared-nothing live migration.
- Replicate the VM with Hyper-V Replica and run test, planned and reverse failovers.

## 2. Scenario

The virtualization team wants to rehearse host maintenance and site failover
without buying hardware. One physical lab host (LABHOST) runs two virtual
Hyper-V servers that behave like real hosts attached to an 802.1Q trunk. The
web VM must move between hosts without downtime for patching, and a replica
must be available on the second host with at most 5 minutes of data loss.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| LABHOST | Physical outer host with private switch `LAB-TRUNK` | Windows Server 2025 / Windows 11 Pro, VT-x/AMD-V | 8+ cores / 32+ GB | 1 |
| DC01 | DC, DNS (VM on LABHOST) | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| HV01 | Nested Hyper-V host 1 | Windows Server 2022/2025 Datacenter | 4 / 10 GB static | 1 |
| HV02 | Nested Hyper-V host 2, replica server | Windows Server 2022/2025 Datacenter | 4 / 10 GB static | 1 |
| VM-WEB01 | Generation 2 guest (inside HV01) | Windows Server 2022 Core | 2 / 2 GB dynamic | 1 |

## 4. Topology

```mermaid
flowchart TB
    subgraph LABHOST["LABHOST — private vSwitch LAB-TRUNK"]
        DC01["DC01<br/>access VLAN 100<br/>10.0.100.10"]
        subgraph HV01["HV01 (vNIC trunk 10,100,120 + MAC spoofing)"]
            S1["VM-EXT switch<br/>host vNIC VLAN 100: 10.0.100.61<br/>host vNIC LM VLAN 120: 10.0.120.61"]
            WEB["VM-WEB01 gen 2<br/>VLAN 10: 10.0.10.80"]
        end
        subgraph HV02["HV02 (vNIC trunk 10,100,120 + MAC spoofing)"]
            S2["VM-EXT switch<br/>host vNIC VLAN 100: 10.0.100.62<br/>host vNIC LM VLAN 120: 10.0.120.62"]
            REP["VM-WEB01 (replica, off)"]
        end
    end
    WEB --- S1
    S1 == "live migration VLAN 120" === S2
    S1 -. "Hyper-V Replica HTTP 80 (VLAN 100)" .-> S2
    DC01 --- S1
    DC01 --- S2
```

## 5. IP Addressing Table

| Device | Interface | VLAN | IPv4 | Gateway |
|---|---|---|---|---|
| DC01 | Ethernet | 100 | 10.0.100.10/24 | 10.0.100.1 |
| HV01 | vEthernet (VM-EXT) | 100 | 10.0.100.61/24 | 10.0.100.1 |
| HV01 | vEthernet (LM) | 120 | 10.0.120.61/24 | none |
| HV02 | vEthernet (VM-EXT) | 100 | 10.0.100.62/24 | 10.0.100.1 |
| HV02 | vEthernet (LM) | 120 | 10.0.120.62/24 | none |
| VM-WEB01 | Ethernet | 10 | 10.0.10.80/24 | 10.0.10.1 (optional router) |

## 6. VLAN Table

| Level | Switch / adapter | Mode | VLANs | Command |
|---|---|---|---|---|
| LABHOST | `LAB-TRUNK` → DC01 | Access | 100 | `Set-VMNetworkAdapterVlan -VMName DC01 -Access -VlanId 100` |
| LABHOST | `LAB-TRUNK` → HV01, HV02 | Trunk | 10, 100, 120 (native 0) | `Set-VMNetworkAdapterVlan -VMName HV01 -Trunk -AllowedVlanIdList '10,100,120' -NativeVlanId 0` |
| HV01/HV02 | Management OS vNIC `VM-EXT` | Access | 100 | `Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName VM-EXT -Access -VlanId 100` |
| HV01/HV02 | Management OS vNIC `LM` | Access | 120 | `Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName LM -Access -VlanId 120` |
| HV01/HV02 | VM-WEB01 vNIC | Access | 10 | `Set-VMNetworkAdapterVlan -VMName VM-WEB01 -Access -VlanId 10` |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-NestedHyperVHost.ps1](scripts/Initialize-NestedHyperVHost.ps1) | LABHOST | Create/prepare HV01/HV02: extensions, static memory, trunk vNIC, MAC spoofing |
| [scripts/Set-LabHyperVHostNetwork.ps1](scripts/Set-LabHyperVHostNetwork.ps1) | HV01, HV02 | Hyper-V role, VM-EXT switch, tagged management and LM vNICs, live migration settings, replica server |
| [scripts/New-LabGuestVM.ps1](scripts/New-LabGuestVM.ps1) | HV01 | Gen 2 VM, Secure Boot, vTPM, dynamic memory, VLAN 10, production checkpoint, replication |

## 8. Implementation Steps

**Task 1 — Outer host.** Install Windows Server on HV01/HV02 VMs (or let the script create empty VMs and attach the ISO), then with the VMs **off**:

```powershell
.\Initialize-NestedHyperVHost.ps1 -VMName HV01,HV02 -SwitchName LAB-TRUNK -MemoryGB 10 -WhatIf
.\Initialize-NestedHyperVHost.ps1 -VMName HV01,HV02 -SwitchName LAB-TRUNK -MemoryGB 10
```

**Task 2 — Nested hosts.** Inside HV01 (repeat on HV02 with its addresses), joined to `corp.example.com`:

```powershell
.\Set-LabHyperVHostNetwork.ps1 -ManagementIP 10.0.100.61 -MigrationIP 10.0.120.61 -PartnerHost HV02 -WhatIf
.\Set-LabHyperVHostNetwork.ps1 -ManagementIP 10.0.100.61 -MigrationIP 10.0.120.61 -PartnerHost HV02
```

The first run installs Hyper-V and reboots; run again afterwards. On the second run the script creates `VM-EXT` on the guest NIC (the IP moves to the host vNIC — expect a short disconnect; use the VM console), adds the `LM` vNIC, enables Kerberos live migration on 10.0.120.0/24, enables the replica server and its firewall rule, and configures constrained delegation for the partner (needs AD rights; RSAT-AD-PowerShell is installed if missing).

**Task 3 — Guest VM.** On HV01:

```powershell
.\New-LabGuestVM.ps1 -Name VM-WEB01 -VhdRoot D:\VMs -IsoPath D:\ISO\WS2022.iso -VlanId 10 -WhatIf
.\New-LabGuestVM.ps1 -Name VM-WEB01 -VhdRoot D:\VMs -IsoPath D:\ISO\WS2022.iso -VlanId 10
```

Install the OS, set 10.0.10.80/24, then `Checkpoint-VM -Name VM-WEB01 -SnapshotName Baseline` (production checkpoint).

**Task 4 — Live migration (shared-nothing).** From HV01 or any management host (Kerberos means you do not need to be logged on to the source):

```powershell
Move-VM -Name VM-WEB01 -ComputerName HV01 -DestinationHost HV02 -IncludeStorage -DestinationStoragePath D:\VMs\VM-WEB01
```

Run `ping -t 10.0.10.80` from a VLAN 10 VM — expect at most one lost packet. Move it back to HV01.

**Task 5 — Replica.** `.\New-LabGuestVM.ps1 -Name VM-WEB01 -EnableReplicaTo HV02.corp.example.com` (existing VM: only replication is configured). Wait for *Replicating / Normal*.

**Task 6 — Failovers.**

```powershell
# Test failover on HV02
Start-VMFailover -VMName VM-WEB01 -ComputerName HV02 -AsTest
Stop-VMFailover -VMName VM-WEB01 -ComputerName HV02
# Planned failover
Stop-VM -Name VM-WEB01 -ComputerName HV01
Start-VMFailover -VMName VM-WEB01 -ComputerName HV01 -Prepared
Start-VMFailover -VMName VM-WEB01 -ComputerName HV02
Set-VMReplication -VMName VM-WEB01 -ComputerName HV02 -Reverse
Start-VM -Name VM-WEB01 -ComputerName HV02
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Nested capability | `Get-VMProcessor -VMName HV01 \| fl ExposeVirtualizationExtensions` (LABHOST) | True |
| Trunk | `Get-VMNetworkAdapterVlan -VMName HV01` | Trunk, 10,100,120 |
| Host vNICs | `Get-VMNetworkAdapterVlan -ManagementOS` (HV01) | VM-EXT access 100, LM access 120 |
| Guest | `Get-VM VM-WEB01 \| fl Generation,CheckpointType,State`; `Get-VMFirmware VM-WEB01` | 2, Production, SecureBoot On |
| Migration | `Get-VMHost \| fl VirtualMachineMigrationEnabled,VirtualMachineMigrationAuthenticationType`; `Get-VMMigrationNetwork` | True, Kerberos, 10.0.120.0/24 |
| Replica | `Measure-VMReplication -VMName VM-WEB01` | State Replicating, Health Normal |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-VMNetworkAdapterVlan -VMName HV01      # on LABHOST

VMName VMNetworkAdapterName Mode  VlanList
------ -------------------- ----  --------
HV01   Network Adapter      Trunk 0,10,100,120
```

```text
PS C:\> Measure-VMReplication -VMName VM-WEB01     # on HV01

Name     State       Health LReplTime            PReplSize(M) AvgLatency AvgReplSize(M) Relationship
----     -----       ------ ---------            ------------ ---------- -------------- ------------
VM-WEB01 Replicating Normal 01/12/2026 10:15:07  0.00         00:00:01   2.13           Simple
```

```text
PS C:\> Move-VM -Name VM-WEB01 -ComputerName HV01 -DestinationHost HV02 -IncludeStorage -DestinationStoragePath D:\VMs\VM-WEB01 -Verbose
VERBOSE: Move-VM will move the virtual machine "VM-WEB01" from host "HV01" to host "HV02".
PS C:\> Get-VM -ComputerName HV02 -Name VM-WEB01 | Select-Object Name, State, Uptime
Name     State   Uptime
----     -----   ------
VM-WEB01 Running 00:42:18
```

## 11. Troubleshooting Scenarios

**Fault A — VLAN ID mismatch on the guest**

- *Break it:* `Set-VMNetworkAdapterVlan -VMName VM-WEB01 -Access -VlanId 11` on HV01.
- *Symptoms:* VM-WEB01 loses all connectivity; the host and other VMs are fine.
- *Diagnose:* `Get-VMNetworkAdapterVlan -VMName VM-WEB01`; on LABHOST `Get-VMNetworkAdapterVlan -VMName HV01` — VLAN 11 is not in the trunk's allowed list, so frames are dropped at the outer switch.
- *Fix:* set VLAN 10 (or add VLAN 11 to the trunk if intended).

**Fault B — MAC address spoofing disabled on the nested host**

- *Break it:* on LABHOST `Set-VMNetworkAdapter -VMName HV01 -MacAddressSpoofing Off`.
- *Symptoms:* HV01's own management IP still works (its MAC is the vNIC's), but VM-WEB01 and the LM vNIC (different MACs) cannot communicate; live migration and replica fail.
- *Diagnose:* `Get-VMNetworkAdapter -VMName HV01 | fl MacAddressSpoofing`.
- *Fix:* `-MacAddressSpoofing On`.

**Fault C — Live migration fails with Kerberos (no delegation)**

- *Break it:* clear `msDS-AllowedToDelegateTo` on HV01's computer object; from a management PC run `Move-VM` HV01 → HV02.
- *Symptoms:* *"Failed to establish a connection with host 'HV02': No credentials are available in the security package (0x8009030E)"*; event 20306 in Hyper-V-VMMS-Admin.
- *Diagnose:* `Get-ADComputer HV01 -Properties msDS-AllowedToDelegateTo`.
- *Fix:* rerun `Set-LabHyperVHostNetwork.ps1` (delegation step) for both hosts; purge Kerberos tickets (`klist -li 0x3e7 purge`).

**Fault D — Replica firewall rule disabled**

- *Break it:* on HV02 `Disable-NetFirewallRule -DisplayName 'Hyper-V Replica HTTP Listener (TCP-In)'`.
- *Symptoms:* replication health goes Warning → Critical; `Measure-VMReplication` shows LReplTime not advancing; event 32000/32022-class errors on HV01.
- *Fix:* enable the rule, then `Resume-VMReplication -VMName VM-WEB01` (with `-Resynchronize` if required).

## 12. Final Solution

- LABHOST: HV01/HV02 with exposed virtualization extensions, 10 GB static memory, trunk vNIC 10/100/120, MAC spoofing on ([Initialize-NestedHyperVHost.ps1](scripts/Initialize-NestedHyperVHost.ps1)).
- HV01/HV02: `VM-EXT` external switch, management vNIC VLAN 100, `LM` vNIC VLAN 120, Kerberos live migration restricted to 10.0.120.0/24 with constrained delegation (`cifs`, `Microsoft Virtual System Migration Service`), replica server enabled with Kerberos/HTTP ([Set-LabHyperVHostNetwork.ps1](scripts/Set-LabHyperVHostNetwork.ps1)).
- VM-WEB01: gen 2, Secure Boot, vTPM, dynamic memory 1–4 GB, VLAN 10, production checkpoints, replicated to HV02 every 5 minutes with 4 recovery points ([New-LabGuestVM.ps1](scripts/New-LabGuestVM.ps1)).

## 13. Lessons Learned

- Nested labs need two things on the outer vNIC: a trunk with every inner VLAN and MAC spoofing.
- Keep virtual switch names identical on all hosts; live migration maps by name.
- Kerberos live migration is remote-friendly but depends on constrained delegation; CredSSP only works when signed in to the source.
- Production checkpoints are safe change points, not backups; Hyper-V Replica is DR, not HA — combine with clustering for HA.
- Always run a test failover after enabling replication; an untested replica is an assumption.

> **ملاحظة:** في البيئة المتداخلة (nested) يجب تفعيل MAC spoofing على بطاقة الخادم الافتراضي، وإلا فلن تعمل شبكة الأجهزة الداخلية.

## 14. Cleanup and Reset

1. **Stop replication first** so neither host keeps retrying: on HV01 and HV02 `Remove-VMReplication -VMName VM-WEB01` (run on both sides; the replica VM on HV02 stays registered — delete it with `Remove-VM -Name VM-WEB01 -ComputerName HV02 -Force` and remove its files from `D:\Replica`).
2. **Remove the guest:** `Stop-VM VM-WEB01 -TurnOff -Force; Get-VMSnapshot VM-WEB01 | Remove-VMSnapshot; Remove-VM VM-WEB01 -Force` and delete `D:\VMs\VM-WEB01`.
3. **Host settings (HV01, HV02):** `Disable-VMMigration`; `Get-VMMigrationNetwork | Remove-VMMigrationNetwork`; `Set-VMReplicationServer -ReplicationEnabled $false`; disable the *Hyper-V Replica HTTP Listener (TCP-In)* rule; clear `msDS-AllowedToDelegateTo` on the HV01/HV02 computer objects (`Set-ADComputer HV01 -Clear msDS-AllowedToDelegateTo`).
4. **Fastest reset:** on LABHOST revert HV01, HV02 and DC01 to the checkpoint taken after OS installation and domain join: `Restore-VMCheckpoint -VMName HV01, HV02, DC01 -Name Baseline -Confirm:$false` (VMs must be off).
5. **Remove the nested hosts completely** (on LABHOST): `Remove-VM HV01, HV02 -Force`, delete their VHDX files, and remove the private switch if no other lab uses it (`Remove-VMSwitch LAB-TRUNK -Force`).
