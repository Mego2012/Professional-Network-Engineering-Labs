# Windows Server Labs on Hyper-V

## Requirements

- Windows 10/11 Pro or Enterprise, or Windows Server, with the Hyper-V role:
  `Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All`
- Evaluation ISOs for Windows Server 2022/2025 and Windows 11.

## Lab network (PowerShell, run elevated on the host)

```powershell
# Isolated lab switch, plus a host vNIC so the host can manage the lab
New-VMSwitch -Name 'Academy-LAN' -SwitchType Internal
New-NetIPAddress -InterfaceAlias 'vEthernet (Academy-LAN)' -IPAddress 10.0.100.254 -PrefixLength 24

# Optional NAT for Internet access from the lab
New-NetNat -Name 'Academy-NAT' -InternalIPInterfaceAddressPrefix 10.0.100.0/24
```

## Create a server VM

```powershell
$name = 'DC01'
New-VM -Name $name -Generation 2 -MemoryStartupBytes 4GB -SwitchName 'Academy-LAN' `
       -NewVHDPath "D:\Lab\$name.vhdx" -NewVHDSizeBytes 60GB
Set-VMProcessor -VMName $name -Count 2
Add-VMDvdDrive -VMName $name -Path 'D:\ISO\WindowsServer2022.iso'
Set-VMFirmware -VMName $name -FirstBootDevice (Get-VMDvdDrive -VMName $name)
Checkpoint-VM -Name $name -SnapshotName 'pre-install'
Start-VM -Name $name
```

## VLANs

Hyper-V can tag a VM's adapter: `Set-VMNetworkAdapterVlan -VMName SRV-FS01 -Access -VlanId 100`.
Labs that model server VLANs give the mapping in section 6 (VLAN Table).

## Nested virtualization

The [Hyper-V](../../windows-server/04-infrastructure-services/04-hyper-v/README.md) and
[Failover Clustering](../../windows-server/04-infrastructure-services/05-failover-clustering/README.md)
labs run Hyper-V inside VMs:

```powershell
Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true
Get-VMNetworkAdapter -VMName HV01 | Set-VMNetworkAdapter -MacAddressSpoofing On
```

## Integrating Cisco emulation

Run the GNS3 VM or EVE-NG on Hyper-V and attach its adapter to `Academy-LAN`, so
that emulated Cisco devices and Windows VMs share the same Layer 2 network.
