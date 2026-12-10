# Lab 04-04-03 — Hyper-V Host Networking: SET Teaming, Tagged vNICs, Bandwidth and Adapter Policy

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-03-hyperv-set-teaming-and-qos` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — production-style converged host networking |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V (outer host), VMware Workstation with "Virtualize Intel VT-x/EPT" as an alternative outer host |
| Requirements | Windows Server 2022/2025 evaluation (free); physical host with VT-x/AMD-V and 24+ GB RAM; **nested virtualization** with two trunked vNICs on HV01; not CML-Free compatible (Windows images) |
| Exam mapping | Modern: AZ-802 3.1.k network adapter, 3.1.l NIC teaming on host and VM, 3.1.m virtual switch, 3.1.c nested virtualization — confirm on learn.microsoft.com; Legacy: MCSA 70-740 Hyper-V networking |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Build a Switch Embedded Teaming (SET) switch from two host NICs and choose its load-balancing algorithm.
- Create tagged host vNICs for management (VLAN 100) and live migration (VLAN 120) on the converged switch.
- Apply weight-based minimum bandwidth and vNIC-to-team-member affinity.
- Configure VM network adapter policy: access VLAN, DHCP guard, router guard, maximum bandwidth, port ACLs.
- Team two NICs **inside** a VM (requires `AllowTeaming` on the host side) and prove failover.
- Measure VM usage with resource metering and cap a virtual disk's IOPS.
- Explain why LBFO can no longer be bound to a Hyper-V switch and when DDA/GPU partitioning would need physical hardware.

## 2. Scenario

Corp Example's new Hyper-V hosts have two 25 GbE ports each. The design board wants a converged network: one
switch carries management, live migration and VM traffic, survives the loss of a port, and protects management
traffic when live migration saturates the links. The web VM must stay in VLAN 10, must never act as a DHCP server or
router by mistake, must not reach the live-migration network, and needs its own NIC redundancy for a vendor
appliance that only supports in-guest teaming. You prototype the design on a nested host before the hardware arrives.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | NICs | Qty |
|---|---|---|---|---|---|
| LABHOST | Physical outer host, private switch `LAB-TRUNK` | Windows Server 2025 / Windows 11 Pro, VT-x/AMD-V | 4+ cores / 24+ GB | — | 1 |
| DC01 | DC, DNS | Windows Server 2022/2025 (evaluation) | 2 / 2 GB | 1 (access VLAN 100) | 1 |
| HV01 | Nested Hyper-V host with SET | Windows Server 2022/2025 (evaluation) | 4 / 10 GB static | 2 (trunk 10,100,120) | 1 |
| VM-WEB01 | Guest, in-guest team | Windows Server 2022/2025 gen 2 | 2 / 2 GB | 2 | 1 |
| LAB-TRUNK | Private switch | Hyper-V private virtual switch | — | — | 1 |

Five nodes. **Nested virtualization requirements:** exposed virtualization extensions, static memory and MAC address
spoofing on *both* HV01 adapters. SET on virtual NICs is a lab technique (Microsoft supports SET only on certified
physical NICs). Device assignment (DDA) and GPU partitioning cannot be practised in a nested VM — they need a physical
host with a supported device; see the Key Concepts of the [module](../../README.md) and Microsoft Learn.

## 4. Topology

```mermaid
flowchart TB
    subgraph LABHOST["LABHOST — LAB-TRUNK (private)"]
        DC01["DC01<br/>VLAN 100 10.0.100.10"]
        subgraph HV01["HV01 (nested)"]
            P1["Ethernet<br/>trunk 10,100,120"]
            P2["Ethernet 2<br/>trunk 10,100,120"]
            SET["SETswitch<br/>EmbeddedTeaming, HyperVPort<br/>MinimumBandwidthMode Weight"]
            MG["vEthernet (Mgmt)<br/>VLAN 100 10.0.100.61<br/>weight 10"]
            LM["vEthernet (LM)<br/>VLAN 120 10.0.120.61<br/>weight 40, affinity Ethernet 2"]
            WEB["VM-WEB01<br/>NIC1 + NIC2 VLAN 10<br/>in-guest team 10.0.10.80"]
        end
    end
    P1 --- SET
    P2 --- SET
    SET --- MG
    SET --- LM
    SET --- WEB
    DC01 --- |"VLAN 100"| P1
```

## 5. IP Addressing Table

| Device | Interface | VLAN | IPv4 | Gateway |
|---|---|---|---|---|
| DC01 | Ethernet | 100 | 10.0.100.10/24 | 10.0.100.1 |
| HV01 | vEthernet (Mgmt) | 100 | 10.0.100.61/24 | 10.0.100.1 |
| HV01 | vEthernet (LM) | 120 | 10.0.120.61/24 | none |
| VM-WEB01 | Team `WebTeam` (NIC1 + NIC2) | 10 | 10.0.10.80/24 | 10.0.10.1 (not present; intra-VLAN tests only) |
| (test) HV01 temporary vNIC | vEthernet (Test10) | 10 | 10.0.10.61/24 | — |

## 6. VLAN Table

| Level | Object | Mode | VLANs | Command |
|---|---|---|---|---|
| LABHOST | HV01 adapters (both) | Trunk | 10, 100, 120 | `Set-VMNetworkAdapterVlan -VMName HV01 -Trunk -AllowedVlanIdList '10,100,120' -NativeVlanId 0` |
| LABHOST | DC01 | Access | 100 | `Set-VMNetworkAdapterVlan -VMName DC01 -Access -VlanId 100` |
| HV01 | Host vNIC Mgmt | Access | 100 | in [New-LabSetSwitch.ps1](scripts/New-LabSetSwitch.ps1) |
| HV01 | Host vNIC LM | Access | 120 | in [New-LabSetSwitch.ps1](scripts/New-LabSetSwitch.ps1) |
| HV01 | VM-WEB01 NIC1/NIC2 | Access | 10 | in [Set-LabVMNetworkPolicy.ps1](scripts/Set-LabVMNetworkPolicy.ps1) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabSetSwitch.ps1](scripts/New-LabSetSwitch.ps1) | HV01 (console) | SET switch, LB algorithm, Mgmt/LM vNICs with VLANs, IPs, bandwidth weights, team mapping |
| [scripts/Set-LabVMNetworkPolicy.ps1](scripts/Set-LabVMNetworkPolicy.ps1) | HV01 | VM-WEB01: two adapters, VLAN, AllowTeaming, DHCP/router guard, bandwidth, port ACL, metering, IOPS cap |
| [scripts/Remove-LabSetConfiguration.ps1](scripts/Remove-LabSetConfiguration.ps1) | HV01 | Cleanup (section 14) |

## 8. Implementation Steps

**Task 1 — Outer host (LABHOST, HV01 off).**

```powershell
Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true -Count 4
Set-VMMemory -VMName HV01 -DynamicMemoryEnabled $false -StartupBytes 10GB
if ((Get-VMNetworkAdapter -VMName HV01).Count -lt 2) { Add-VMNetworkAdapter -VMName HV01 -SwitchName LAB-TRUNK }
Get-VMNetworkAdapter -VMName HV01 | Set-VMNetworkAdapter -MacAddressSpoofing On -DeviceNaming On
Set-VMNetworkAdapterVlan -VMName HV01 -Trunk -AllowedVlanIdList '10,100,120' -NativeVlanId 0
Checkpoint-VM -Name HV01 -SnapshotName Baseline
```

Inside HV01 install Hyper-V (`Install-WindowsFeature Hyper-V -IncludeManagementTools -Restart`) and rename the NICs to `Ethernet` and `Ethernet 2`.

**Task 2 — SET switch (HV01 console).**

```powershell
.\New-LabSetSwitch.ps1 -ManagementIP 10.0.100.61 -MigrationIP 10.0.120.61 -WhatIf
.\New-LabSetSwitch.ps1 -ManagementIP 10.0.100.61 -MigrationIP 10.0.120.61
```

SET is always switch-independent; *HyperVPort* pins each vNIC to one member (predictable), *Dynamic* also balances outbound flows.
Since Windows Server 2022 an LBFO team cannot be bound to a new Hyper-V switch — try `New-NetLbfoTeam` + `New-VMSwitch -NetAdapterName <team>` only if you want to see the error, then remove the team.

**Task 3 — Guest VM.** Create VM-WEB01 (gen 2, OS installed, **off**), then:

```powershell
Get-VMNetworkAdapter -VMName VM-WEB01 | Where-Object Name -eq 'Network Adapter' | Remove-VMNetworkAdapter
.\Set-LabVMNetworkPolicy.ps1 -VMName VM-WEB01 -VlanId 10 -MaxMbps 500 -WhatIf
.\Set-LabVMNetworkPolicy.ps1 -VMName VM-WEB01 -VlanId 10 -MaxMbps 500
Start-VM VM-WEB01
```

**Task 4 — In-guest NIC teaming (VM-WEB01).** Inside the guest (Windows Server supports LBFO in a VM in switch-independent mode):

```powershell
New-NetLbfoTeam -Name WebTeam -TeamMembers 'NIC1','NIC2' -TeamingMode SwitchIndependent -LoadBalancingAlgorithm Dynamic -Confirm:$false
New-NetIPAddress -InterfaceAlias WebTeam -IPAddress 10.0.10.80 -PrefixLength 24
```

Device naming makes `NIC1`/`NIC2` visible in the guest (`Get-NetAdapterAdvancedProperty -DisplayName 'Hyper-V Network Adapter Name'`).

**Task 5 — Test path.** On HV01 add a temporary host vNIC in VLAN 10 to test the guest:

```powershell
Add-VMNetworkAdapter -ManagementOS -Name Test10 -SwitchName SETswitch
Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName Test10 -Access -VlanId 10
New-NetIPAddress -InterfaceAlias 'vEthernet (Test10)' -IPAddress 10.0.10.61 -PrefixLength 24
ping -t 10.0.10.80
```

**Task 6 — Failover tests.** (a) Guest team: `Disconnect-VMNetworkAdapter -VMName VM-WEB01 -Name NIC1` — the ping continues; `Get-NetLbfoTeamMember` in the guest shows NIC1 *Disconnected*. Reconnect. (b) Host team: on LABHOST `Disconnect-VMNetworkAdapter -VMName HV01 -Name 'Network Adapter'` (first member) — Mgmt and the ping survive on `Ethernet 2`; `Get-VMSwitchTeam` still lists both members. Reconnect.

**Task 7 — Port ACL and guards.** From VM-WEB01 `Test-NetConnection 10.0.120.61` fails (ACL denies the LM subnet; the VM would also need a route, so check the ACL counters with `Get-VMNetworkAdapterAcl`). Install the DHCP role in VM-WEB01 and authorize nothing — with DHCP guard on, its offers are dropped (a test client on VLAN 10 gets no lease).

**Task 8 — Metering and IOPS.** Generate disk and network load in VM-WEB01 for a few minutes, then:

```powershell
Measure-VM -VMName VM-WEB01 | Format-List AvgCPU, AvgRAM, TotalDisk, AggregatedAverageNormalizedIOPS, NetworkMeteredTrafficReport
Get-VMHardDiskDrive -VMName VM-WEB01 | Format-List Path, MinimumIOPS, MaximumIOPS
```

## 9. Verification

| Check | Command (HV01 unless noted) | Expected |
|---|---|---|
| SET | `Get-VMSwitchTeam SETswitch \| fl NetAdapterInterfaceDescription, TeamingMode, LoadBalancingAlgorithm` | Two members, SwitchIndependent, HyperVPort |
| Bandwidth mode | `Get-VMSwitch SETswitch \| fl BandwidthReservationMode, DefaultFlowMinimumBandwidthWeight` | Weight, 50 |
| Host vNICs | `Get-VMNetworkAdapterVlan -ManagementOS` | Mgmt access 100, LM access 120 |
| Weights | `Get-VMNetworkAdapter -ManagementOS \| ft Name, BandwidthPercentage` | Mgmt ≈ 10 %, LM ≈ 40 % (relative share of the minimum) |
| Affinity | `Get-VMNetworkAdapterTeamMapping -ManagementOS -VMNetworkAdapterName LM` | Ethernet 2 |
| VM policy | `Get-VMNetworkAdapter VM-WEB01 \| ft Name, AllowTeaming, DhcpGuard, RouterGuard` | On, On, On for NIC1/NIC2 |
| ACL | `Get-VMNetworkAdapterAcl -VMName VM-WEB01` | Deny Both 10.0.120.0/24 on each NIC |
| Guest team | `Get-NetLbfoTeam` (VM-WEB01) | WebTeam Up, SwitchIndependent |
| IOPS cap | `Get-VMHardDiskDrive VM-WEB01 \| fl MaximumIOPS` | 500 |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-VMSwitchTeam -Name SETswitch | Format-List

Name                           : SETswitch
Id                             : 4b2d1c0e-...-...
NetAdapterInterfaceDescription : {Microsoft Hyper-V Network Adapter, Microsoft Hyper-V Network Adapter #2}
TeamingMode                    : SwitchIndependent
LoadBalancingAlgorithm         : HyperVPort
```

```text
PS C:\> Get-VMNetworkAdapterVlan -ManagementOS

VMName VMNetworkAdapterName Mode   VlanList
------ -------------------- ----   --------
       Mgmt                 Access 100
       LM                   Access 120
       Test10               Access 10
```

```text
PS C:\> Get-NetLbfoTeamMember          # inside VM-WEB01 during the NIC1 failure test
Name                    : NIC1
Team                    : WebTeam
OperationalStatus       : Failed
FailureReason           : PhysicalMediaDisconnected
Name                    : NIC2
Team                    : WebTeam
OperationalStatus       : Active
```

## 11. Troubleshooting Scenarios

**Fault A — In-guest team only uses one NIC / MAC flapping (AllowTeaming off)**

- *Break it:* `Set-VMNetworkAdapter -VMName VM-WEB01 -Name NIC2 -AllowTeaming Off`, then fail NIC1.
- *Symptoms:* when traffic moves to NIC2 the VM loses connectivity; the team reports NIC2 *Active* but nothing passes.
- *Diagnose:* `Get-VMNetworkAdapter VM-WEB01 | ft Name, AllowTeaming, MacAddressSpoofing`; the team sends with the MAC of NIC1, which the Hyper-V switch drops on NIC2's port without `AllowTeaming`.
- *Fix:* `-AllowTeaming On` on every team member's host adapter.

**Fault B — Host loses management when a member fails (VLAN not on the second trunk)**

- *Break it:* on LABHOST set only the second HV01 adapter's trunk to `'10,120'` (`Set-VMNetworkAdapterVlan -VMName HV01 -VMNetworkAdapterName 'Network Adapter 2' -Trunk -AllowedVlanIdList '10,120' -NativeVlanId 0` — use the adapter name shown by `Get-VMNetworkAdapter -VMName HV01`), then disconnect the first adapter.
- *Symptoms:* Mgmt (VLAN 100) stops when the team fails over; LM still works.
- *Diagnose:* `Get-VMNetworkAdapterVlan -VMName HV01` on LABHOST — the members do not carry identical VLAN sets (on physical hosts: the two switch ports are configured differently).
- *Root cause:* SET requires every member to be connected to identically configured switch ports.
- *Fix:* allow 10,100,120 on both trunks.

**Fault C — Live migration starves management traffic**

- *Break it:* `Set-VMNetworkAdapter -ManagementOS -Name Mgmt -MinimumBandwidthWeight 0`.
- *Symptoms:* under heavy LM load RDP/WinRM to HV01 becomes sluggish; no errors.
- *Diagnose:* `Get-VMNetworkAdapter -ManagementOS | ft Name, MinimumBandwidthWeight, BandwidthPercentage`.
- *Fix:* restore weight 10 (weights only matter under congestion; they are a floor, not a cap).

**Fault D — Rogue DHCP from a VM**

- *Break it:* `Set-VMNetworkAdapter -VMName VM-WEB01 -DhcpGuard Off` with an active DHCP scope in VM-WEB01.
- *Symptoms:* clients in VLAN 10 receive leases from 10.0.10.80.
- *Fix:* `-DhcpGuard On` (and `-RouterGuard On` against rogue router advertisements/redirects).

## 12. Final Solution

- HV01: `SETswitch` (SET, HyperVPort, MinimumBandwidthMode Weight, default flow 50) on `Ethernet` + `Ethernet 2`; host vNICs `Mgmt` (VLAN 100, 10.0.100.61, weight 10) and `LM` (VLAN 120, 10.0.120.61, weight 40, affinity `Ethernet 2`) — [New-LabSetSwitch.ps1](scripts/New-LabSetSwitch.ps1).
- VM-WEB01: NIC1/NIC2 on SETswitch, VLAN 10, AllowTeaming/DhcpGuard/RouterGuard On, 500 Mbps cap, weight 5, ACL deny 10.0.120.0/24, metering on, OS disk 500 IOPS max — [Set-LabVMNetworkPolicy.ps1](scripts/Set-LabVMNetworkPolicy.ps1); in-guest LBFO team `WebTeam` 10.0.10.80/24.

## 13. Lessons Learned

- SET is the converged-networking teaming method for Hyper-V; LBFO stays for non-Hyper-V workloads and inside guests.
- All SET members must see identical VLANs and speeds; asymmetry only shows up during a failure.
- Minimum bandwidth weights protect critical host traffic under congestion; maximum bandwidth caps noisy VMs.
- In-guest teaming needs `AllowTeaming` on the host side; otherwise failover silently breaks.
- DHCP/router guards and port ACLs are cheap, per-adapter guard rails; set them in your VM templates.
- Resource metering and per-disk IOPS limits give evidence and control for chargeback and noisy neighbours; cluster-wide Storage QoS policies are in [Lab 04-05-02](../../../05-failover-clustering/labs/win-lab-04-05-02-cluster-hyperv-csv/README.md).
- DDA and GPU partitioning require physical, supported hardware — plan them on real hosts, not in nested labs.

## 14. Cleanup and Reset

1. **Fastest:** stop HV01 and revert on LABHOST: `Stop-VM HV01 -Force; Restore-VMCheckpoint -VMName HV01 -Name Baseline -Confirm:$false`.
2. **Script removal:** on HV01 remove the test vNIC (`Remove-VMNetworkAdapter -ManagementOS -Name Test10`), then run
   `.\Remove-LabSetConfiguration.ps1 -Scope Host -WhatIf` and without `-WhatIf` from the VM console (the management IP returns to `Ethernet`).
   In VM-WEB01 remove the team first if you keep the VM: `Remove-NetLbfoTeam -Name WebTeam -Confirm:$false`.
3. On LABHOST remove HV01's second adapter if no other lab needs it: `Get-VMNetworkAdapter -VMName HV01 | Select-Object -Last 1 | Remove-VMNetworkAdapter` (HV01 off).
