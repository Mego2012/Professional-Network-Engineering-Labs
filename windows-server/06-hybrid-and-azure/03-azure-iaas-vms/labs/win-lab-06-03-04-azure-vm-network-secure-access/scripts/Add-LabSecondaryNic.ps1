#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Compute, Az.Network
<#
.SYNOPSIS
    Adds a secondary NIC in snet-mgmt to vm-web01 and enables accelerated networking on both NICs.

.DESCRIPTION
    - Deallocates the VM (adding/removing NICs and toggling accelerated networking need a stopped, deallocated VM).
    - Creates nic-vm-web01-mgmt (10.20.4.10 static, accelerated networking on) and attaches it as non-primary.
    - Enables accelerated networking on the primary NIC, then starts the VM.
    Checks first that the size supports two NICs and accelerated networking (Get-AzComputeResourceSku capabilities).

.EXAMPLE
    .\Add-LabSecondaryNic.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-03-04-azure-vm-network-secure-access. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ResourceGroupName = 'rg-lab-0603-04',
    [string]$VMName = 'vm-web01',
    [ipaddress]$MgmtIP = '10.20.4.10'
)

$ErrorActionPreference = 'Stop'
$vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName
$size = $vm.HardwareProfile.VmSize
$caps = (Get-AzComputeResourceSku -Location $vm.Location |
        Where-Object { $_.ResourceType -eq 'virtualMachines' -and $_.Name -eq $size }).Capabilities
$maxNics = [int]($caps | Where-Object Name -eq 'MaxNetworkInterfaces').Value
$accel = ($caps | Where-Object Name -eq 'AcceleratedNetworkingEnabled').Value
Write-Output "$size : MaxNetworkInterfaces=$maxNics AcceleratedNetworkingEnabled=$accel"
if ($maxNics -lt 2) { throw "$size supports only $maxNics NIC(s)." }

$vnet = Get-AzVirtualNetwork -ResourceGroupName $ResourceGroupName -Name vnet-lab
$mgmtSubnet = Get-AzVirtualNetworkSubnetConfig -VirtualNetwork $vnet -Name snet-mgmt

if ($PSCmdlet.ShouldProcess($VMName, 'Deallocate, add secondary NIC, enable accelerated networking, start')) {
    Stop-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName -Force | Out-Null

    $ipc = New-AzNetworkInterfaceIpConfig -Name ipconfig1 -Subnet $mgmtSubnet -PrivateIpAddress $MgmtIP.IPAddressToString -Primary
    $nic2 = New-AzNetworkInterface -ResourceGroupName $ResourceGroupName -Name "nic-$VMName-mgmt" -Location $vm.Location `
        -IpConfiguration $ipc -EnableAcceleratedNetworking:($accel -eq 'True') -Tag @{ lab = 'win-lab-06-03-04' }

    $nic1 = Get-AzNetworkInterface -ResourceId $vm.NetworkProfile.NetworkInterfaces[0].Id
    if ($accel -eq 'True') {
        $nic1.EnableAcceleratedNetworking = $true
        Set-AzNetworkInterface -NetworkInterface $nic1 | Out-Null
    }

    $vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName
    $vm.NetworkProfile.NetworkInterfaces[0].Primary = $true
    $vm = Add-AzVMNetworkInterface -VM $vm -Id $nic2.Id
    $vm.NetworkProfile.NetworkInterfaces[1].Primary = $false
    Update-AzVM -ResourceGroupName $ResourceGroupName -VM $vm | Out-Null
    Start-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName | Out-Null
}
Get-AzNetworkInterface -ResourceGroupName $ResourceGroupName | Where-Object { $_.VirtualMachine.Id -eq $vm.Id } |
    Format-Table Name, Primary, EnableAcceleratedNetworking, @{ n = 'IP'; e = { $_.IpConfigurations[0].PrivateIpAddress } }
