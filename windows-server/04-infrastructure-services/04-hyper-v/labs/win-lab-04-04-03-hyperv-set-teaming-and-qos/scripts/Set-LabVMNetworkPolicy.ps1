#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Applies network adapter policy, guest NIC teaming permission, metering and per-disk IOPS limits to a VM.

.DESCRIPTION
    For the VM given by -VMName (VM-WEB01 in the lab), on SETswitch:
      - ensures two network adapters 'NIC1' and 'NIC2', access VLAN -VlanId, AllowTeaming On
        (required for NIC teaming inside the guest), DHCP guard and router guard On,
        maximum bandwidth -MaxMbps and minimum bandwidth weight -Weight
      - adds a port ACL that denies traffic between the VM and -DenyRemotePrefix (both directions)
      - enables resource metering
      - limits the first virtual hard disk to -MaxIops (normalized 8 KB IOPS)
    The VM must be off to add adapters; the other settings can be changed while it runs.

.PARAMETER VMName
    VM to configure. Default VM-WEB01.

.PARAMETER VlanId
    Access VLAN. Default 10.

.PARAMETER MaxMbps
    Maximum bandwidth per adapter in Mbps. Default 500.

.PARAMETER Weight
    Minimum bandwidth weight per adapter (0-100). Default 5.

.PARAMETER DenyRemotePrefix
    Prefix the VM must not talk to. Default 10.0.120.0/24 (live migration network).

.PARAMETER MaxIops
    Maximum normalized IOPS for the OS disk. Default 500 (0 = unlimited).

.EXAMPLE
    .\Set-LabVMNetworkPolicy.ps1 -VMName VM-WEB01 -VlanId 10 -WhatIf

.NOTES
    Lab: win-lab-04-04-03-hyperv-set-teaming-and-qos. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$VMName = 'VM-WEB01',
    [ValidateRange(1, 4094)][int]$VlanId = 10,
    [ValidateNotNullOrEmpty()][string]$SwitchName = 'SETswitch',
    [ValidateRange(10, 100000)][int]$MaxMbps = 500,
    [ValidateRange(0, 100)][int]$Weight = 5,
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')][string]$DenyRemotePrefix = '10.0.120.0/24',
    [ValidateRange(0, 1000000)][int]$MaxIops = 500
)

$ErrorActionPreference = 'Stop'
$vm = Get-VM -Name $VMName

foreach ($nic in 'NIC1', 'NIC2') {
    if (-not (Get-VMNetworkAdapter -VM $vm -Name $nic -ErrorAction SilentlyContinue)) {
        if ($vm.State -ne 'Off') { throw "$VMName must be off to add adapter $nic." }
        if ($PSCmdlet.ShouldProcess("$VMName/$nic", "Add adapter on $SwitchName")) {
            Add-VMNetworkAdapter -VM $vm -Name $nic -SwitchName $SwitchName -DeviceNaming On
        }
    }
    if ($PSCmdlet.ShouldProcess("$VMName/$nic", "VLAN $VlanId, AllowTeaming, guards, max $MaxMbps Mbps, weight $Weight")) {
        Set-VMNetworkAdapterVlan -VMName $VMName -VMNetworkAdapterName $nic -Access -VlanId $VlanId
        Set-VMNetworkAdapter -VMName $VMName -Name $nic -AllowTeaming On -DhcpGuard On -RouterGuard On `
            -MaximumBandwidth ([int64]$MaxMbps * 1000000) -MinimumBandwidthWeight $Weight
    }
    $acl = Get-VMNetworkAdapterAcl -VMName $VMName -VMNetworkAdapterName $nic |
        Where-Object { $_.RemoteAddress -eq $DenyRemotePrefix -and $_.Action -eq 'Deny' }
    if (-not $acl -and $PSCmdlet.ShouldProcess("$VMName/$nic", "Deny traffic to/from $DenyRemotePrefix")) {
        Add-VMNetworkAdapterAcl -VMName $VMName -VMNetworkAdapterName $nic -RemoteIPAddress $DenyRemotePrefix `
            -Direction Both -Action Deny
    }
}

if ($PSCmdlet.ShouldProcess($VMName, 'Enable resource metering')) { Enable-VMResourceMetering -VMName $VMName }

$disk = Get-VMHardDiskDrive -VMName $VMName | Select-Object -First 1
if ($disk -and $PSCmdlet.ShouldProcess($disk.Path, "Maximum IOPS $MaxIops")) {
    $disk | Set-VMHardDiskDrive -MaximumIOPS $MaxIops
}

Get-VMNetworkAdapter -VMName $VMName | Format-Table Name, SwitchName, MacAddressSpoofing, AllowTeaming, DhcpGuard, RouterGuard
Get-VMNetworkAdapterVlan -VMName $VMName
Get-VMNetworkAdapterAcl -VMName $VMName | Format-Table VMNetworkAdapterName, Direction, Action, RemoteAddress
