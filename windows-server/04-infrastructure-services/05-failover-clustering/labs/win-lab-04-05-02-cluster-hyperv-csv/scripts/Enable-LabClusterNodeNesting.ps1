#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prepares the cluster node VMs SRV-CLN01/SRV-CLN02 on the lab host to run Hyper-V (nested).

.DESCRIPTION
    Run on the physical lab host while the node VMs are OFF:
      - exposes virtualization extensions to each node VM
      - disables dynamic memory and sets static memory
      - adds a 'Converged' network adapter on the lab switch as a trunk (VLANs 10 and 120)
        with MAC address spoofing and device naming on (guest VMs and the LM vNIC use it)
      - takes a checkpoint 'Before-HyperV'

.PARAMETER VMName
    Node VMs. Default SRV-CLN01, SRV-CLN02.

.PARAMETER SwitchName
    Lab switch on the host. Default LAB-TRUNK.

.PARAMETER MemoryGB
    Static memory per node. Default 8.

.EXAMPLE
    .\Enable-LabClusterNodeNesting.ps1 -WhatIf

.NOTES
    Lab: win-lab-04-05-02-cluster-hyperv-csv. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateCount(2, 4)][string[]]$VMName = @('SRV-CLN01', 'SRV-CLN02'),
    [ValidateNotNullOrEmpty()][string]$SwitchName = 'LAB-TRUNK',
    [ValidateRange(6, 64)][int]$MemoryGB = 8
)

$ErrorActionPreference = 'Stop'

foreach ($name in $VMName) {
    $vm = Get-VM -Name $name
    if ($vm.State -ne 'Off') { throw "$name must be off." }
    if ($PSCmdlet.ShouldProcess($name, "Expose virtualization extensions, static $MemoryGB GB")) {
        Set-VMProcessor -VMName $name -ExposeVirtualizationExtensions $true
        Set-VMMemory -VMName $name -DynamicMemoryEnabled $false -StartupBytes ([int64]$MemoryGB * 1GB)
    }
    if (-not (Get-VMNetworkAdapter -VMName $name -Name Converged -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($name, "Add trunk adapter 'Converged' (VLANs 10,120) with MAC spoofing")) {
        Add-VMNetworkAdapter -VMName $name -SwitchName $SwitchName -Name Converged -DeviceNaming On
        Set-VMNetworkAdapter -VMName $name -Name Converged -MacAddressSpoofing On
        Set-VMNetworkAdapterVlan -VMName $name -VMNetworkAdapterName Converged -Trunk -AllowedVlanIdList '10,120' -NativeVlanId 0
    }
    if ($PSCmdlet.ShouldProcess($name, 'Checkpoint Before-HyperV')) {
        Checkpoint-VM -Name $name -SnapshotName 'Before-HyperV'
    }
}
Get-VMProcessor -VMName $VMName | Format-Table VMName, Count, ExposeVirtualizationExtensions
Get-VMNetworkAdapterVlan -VMName $VMName
