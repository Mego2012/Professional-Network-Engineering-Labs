# Lab 04-04-04 — Hyper-V Basics on Two Hosts: VM Network Adapters, SET and In-Guest Teaming, Live Migration and Replica

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-04-hyperv-adapter-teaming-replica-basics` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — guided build, no injected faults |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (outer host), GNS3 (via tools/gns3_lab.py, bring-your-own Windows image), VMware Workstation with nested VT-x |
| Requirements | Windows Server 2025 evaluation ×4 (DC01, HV01, HV02, VM-WEB01); physical host 6+ cores / 32+ GB RAM with SLAT; nested virtualization; not CML-Free compatible |
| Exam mapping | Modern AZ-802 3.1.i high availability, 3.1.k network adapters, 3.1.l NIC teaming, 3.1.m virtual switch, 3.1.n Hyper-V Replica — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 Hyper-V |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Build a **Switch Embedded Teaming (SET)** switch from two NICs on each of two hosts.
- Tune a VM's **synthetic network adapter** (static MAC, VMQ/vRSS view, DHCP guard, router guard) and build an **in-guest team** from two VM NICs.
- Move a running VM between hosts with **shared-nothing live migration** using Kerberos.
- Protect the VM with **Hyper-V Replica** and run a **test failover**.

## 2. Scenario

A branch office receives two small Hyper-V hosts but no shared storage. The web VM must survive a NIC failure on
either host, be movable during host patching without downtime, and be recoverable on the second host if the first one
dies.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| LABHOST | Physical outer host, private switch `LAB-SW` | Windows Server 2025 / Windows 11 Pro with SLAT | 6+ cores / 32 GB | 1 |
| DC01 | AD DS + DNS `corp.example.com` | Windows Server 2025 | 2 / 2 GB | 1 |
| HV01, HV02 | Nested Hyper-V hosts, two vNICs each | Windows Server 2025 | 4 / 8 GB static each | 2 |
| VM-WEB01 | Generation 2 guest with two NICs | Windows Server 2025 | 2 / 2 GB | 1 |

On LABHOST, for HV01 and HV02 (VMs off): `Set-VMProcessor -ExposeVirtualizationExtensions $true`, static memory,
and `Set-VMNetworkAdapter -MacAddressSpoofing On` on **both** vNICs (SET members inside a nested host need it).
Both hosts are domain members; give each a second data disk `D:`.

## 4. Topology

```mermaid
flowchart TB
    DC["DC01 10.0.100.10"]
    subgraph HV01["HV01 10.0.100.61"]
        S1["SET-LAB (Ethernet + Ethernet 2)"]
        WEB["VM-WEB01 NIC1+NIC2<br/>in-guest team 10.0.100.80"]
    end
    subgraph HV02["HV02 10.0.100.62"]
        S2["SET-LAB (Ethernet + Ethernet 2)"]
        REP["VM-WEB01 (replica)"]
    end
    LS["LAB-SW 10.0.100.0/24"]
    DC --- LS
    S1 --- LS
    S2 --- LS
    WEB --- S1
    WEB -. "live migration (Kerberos)" .-> S2
    WEB -. "Replica HTTP 80, 5 min" .-> REP
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| HV01 | vEthernet (SET-LAB) | 10.0.100.61/24 | 10.0.100.10 |
| HV02 | vEthernet (SET-LAB) | 10.0.100.62/24 | 10.0.100.10 |
| VM-WEB01 | Team `WEB-TEAM` | 10.0.100.80/24 | 10.0.100.10 |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| untagged | 10.0.100.0/24 | Flat lab segment on LAB-SW; VLAN tagging is covered in [lab 04-04-03](../win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-LabHyperVHost.ps1](scripts/Initialize-LabHyperVHost.ps1) | HV01, HV02 | Hyper-V role, SET switch, host address, Kerberos live migration, Replica listener |

## 8. Implementation Steps

**Task 1 — Hosts.** On each host run the script twice (first run installs the role and restarts):

```powershell
.\Initialize-LabHyperVHost.ps1 -HostAddress 10.0.100.61 -WhatIf     # HV01 (use .62 on HV02)
.\Initialize-LabHyperVHost.ps1 -HostAddress 10.0.100.61
```

**Task 2 — Kerberos delegation (DC01).** Live migration and Replica started from a remote console need constrained
delegation; in this lab you run commands on the source host, which needs none. For the remote case:

```powershell
Get-ADComputer HV01 | Set-ADObject -Add @{ 'msDS-AllowedToDelegateTo' = @('Microsoft Virtual System Migration Service/HV02', 'Microsoft Virtual System Migration Service/HV02.corp.example.com', 'cifs/HV02', 'cifs/HV02.corp.example.com') }
```

**Task 3 — VM adapter settings (HV01).**

```powershell
New-VM -Name VM-WEB01 -Generation 2 -MemoryStartupBytes 2GB -NewVHDPath D:\Hyper-V\VHDs\VM-WEB01.vhdx -NewVHDSizeBytes 40GB -SwitchName SET-LAB
Add-VMNetworkAdapter -VMName VM-WEB01 -SwitchName SET-LAB -Name NIC2
Rename-VMNetworkAdapter -VMName VM-WEB01 -Name 'Network Adapter' -NewName NIC1
Set-VMNetworkAdapter -VMName VM-WEB01 -DhcpGuard On -RouterGuard On -AllowTeaming On -DeviceNaming On
Get-VMNetworkAdapter -VMName VM-WEB01 | Format-Table Name, MacAddress, DhcpGuard, RouterGuard, AllowTeaming, VmqWeight
```

Install Windows in VM-WEB01 (attach the ISO with `Add-VMDvdDrive`). `-AllowTeaming On` is required for an in-guest team;
`-DeviceNaming On` passes the vNIC names into the guest.

**Task 4 — In-guest team (VM-WEB01).** NIC teaming inside a VM supports only switch-independent mode with address-hash
load balancing and two members:

```powershell
New-NetLbfoTeam -Name WEB-TEAM -TeamMembers 'NIC1', 'NIC2' -TeamingMode SwitchIndependent -LoadBalancingAlgorithm TransportPorts -Confirm:$false
New-NetIPAddress -InterfaceAlias WEB-TEAM -IPAddress 10.0.100.80 -PrefixLength 24
Set-DnsClientServerAddress -InterfaceAlias WEB-TEAM -ServerAddresses 10.0.100.10
```

**Task 5 — Failure test.** From DC01 run `ping -t 10.0.100.80`; on HV01 disconnect one VM NIC
(`Disconnect-VMNetworkAdapter -VMName VM-WEB01 -Name NIC1`), then reconnect it (`Connect-VMNetworkAdapter … -SwitchName SET-LAB`).
Next, on LABHOST disconnect one of HV01's vNICs and watch the SET team keep the host and VM online.

**Task 6 — Shared-nothing live migration (HV01).**

```powershell
Move-VM -Name VM-WEB01 -DestinationHost HV02 -IncludeStorage -DestinationStoragePath D:\Hyper-V\VM-WEB01
```

Count lost pings (expect zero or one). Move it back the same way.

**Task 7 — Hyper-V Replica (HV01 → HV02).**

```powershell
Enable-VMReplication -VMName VM-WEB01 -ReplicaServerName HV02.corp.example.com -ReplicaServerPort 80 -AuthenticationType Kerberos -ReplicationFrequencySec 300 -RecoveryHistory 4
Start-VMInitialReplication -VMName VM-WEB01
Measure-VMReplication -VMName VM-WEB01                         # wait for Health Normal
Start-VMFailover -VMName VM-WEB01 -ComputerName HV02 -AsTest     # creates "VM-WEB01 - Test"
Stop-VMFailover -VMName VM-WEB01 -ComputerName HV02              # removes the test VM
```

## 9. Verification

| # | Criterion | Command |
|---|---|---|
| 1 | Both hosts have SET-LAB with two members, HyperVPort | `Get-VMSwitchTeam` |
| 2 | VM-WEB01 team shows two active members | `Get-NetLbfoTeamMember` in the guest |
| 3 | Pings continue when one VM NIC or one host NIC is disconnected | Task 5 |
| 4 | Live migration completes with ≤1 lost ping | Task 6 |
| 5 | Replication health Normal; test failover VM boots on HV02 on an isolated network | `Measure-VMReplication`; Task 7 |

## 10. Expected Output

Representative output.

```text
PS HV01> Get-VMSwitchTeam -Name SET-LAB | fl Name, NetAdapterInterfaceDescription, TeamingMode, LoadBalancingAlgorithm
Name                           : SET-LAB
NetAdapterInterfaceDescription : {Microsoft Hyper-V Network Adapter, Microsoft Hyper-V Network Adapter #2}
TeamingMode                    : SwitchIndependent
LoadBalancingAlgorithm         : HyperVPort

PS HV01> Measure-VMReplication -VMName VM-WEB01
Name     State       Health  LReplTime            PReplSize(M) AvgLatency AvgReplSize(M) Relationship
----     -----       ------  ---------            ------------ ---------- -------------- ------------
VM-WEB01 Replicating Normal  29/12/2026 10:15:02  0.02         00:00:01   1.4            Simple
```

## 11. Troubleshooting Scenarios

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Guest team members show *Faulted* / traffic stops on one member | `AllowTeaming` off on the VM adapters | `Set-VMNetworkAdapter -AllowTeaming On` |
| VMs behind the nested host get no traffic | MAC spoofing off on the host VM's vNICs at LABHOST | `Get-VMNetworkAdapter -VMName HV01 \| ft Name, MacAddressSpoofing` on LABHOST |
| `Move-VM` fails with "No credentials are available in the security package" | Started from a remote session without delegation | Run on the source host or configure constrained delegation (Task 2) |
| `Enable-VMReplication` fails "The server … is not configured as a Replica server" | Replica server settings or firewall rule missing on HV02 | `Get-VMReplicationServer`; enable the HTTP listener rule |
| Replication health *Warning* | Initial replication not started or long interruptions | `Measure-VMReplication`, `Resume-VMReplication -Resynchronize` |

## 12. Final Solution

HV01/HV02: `SET-LAB` (two members, HyperVPort), host vNIC 10.0.100.61/62, Kerberos live migration on 10.0.100.0/24,
Replica server with Kerberos on port 80. VM-WEB01: NIC1+NIC2 with DHCP/router guard and AllowTeaming, guest team
`WEB-TEAM` 10.0.100.80, replicated every 5 minutes to HV02 with 4 recovery points.

## 13. Lessons Learned

- SET replaces LBFO for Hyper-V switches; LBFO remains only for in-guest teaming.
- In-guest teaming needs `AllowTeaming` on each VM adapter and works switch-independent only.
- Shared-nothing live migration needs no cluster or shared storage — just matching switch names, compatible CPUs and authentication.
- Test failover proves Replica without touching production.

## 14. Cleanup and Reset

1. `Remove-VMReplication -VMName VM-WEB01` on HV01 and HV02; delete the replica VM on HV02 (`Remove-VM`, then its folder).
2. `Remove-VM VM-WEB01 -Force` and delete `D:\Hyper-V\VM-WEB01*`.
3. Remove the delegation added in Task 2 (`Set-ADObject -Clear msDS-AllowedToDelegateTo`).
4. Or revert HV01/HV02 to their *Baseline* checkpoints on LABHOST.
