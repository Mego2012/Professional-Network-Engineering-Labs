#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Creates cluster Storage QoS policies and assigns them to the virtual disks of clustered VMs.

.DESCRIPTION
    Run on a node of CLU01 (CSV-based Hyper-V cluster; the Storage QoS Resource is created automatically).
      - Policy 'Gold'   : Dedicated, min/max applied to EACH virtual disk that uses it
      - Policy 'Bronze' : Aggregated, min/max SHARED by all virtual disks that use it
    Assigns -GoldVM disks to Gold and -BronzeVM disks to Bronze with Set-VMHardDiskDrive -QoSPolicyID,
    then shows the flows with Get-StorageQosFlow.

.PARAMETER GoldVM
    VMs whose disks get the Gold policy. Default VM-APP01.

.PARAMETER BronzeVM
    VMs whose disks get the Bronze policy (optional).

.EXAMPLE
    .\Set-LabStorageQosPolicy.ps1 -GoldVM VM-APP01 -WhatIf

.NOTES
    Lab: win-lab-04-05-02-cluster-hyperv-csv. IOPS are normalized to 8 KB. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$GoldVM = @('VM-APP01'),
    [string[]]$BronzeVM = @(),
    [ValidateRange(0, 1000000)][int]$GoldMinIops = 200,
    [ValidateRange(0, 1000000)][int]$GoldMaxIops = 1000,
    [ValidateRange(0, 1000000)][int]$BronzeMaxIops = 300
)

$ErrorActionPreference = 'Stop'

$gold = Get-StorageQosPolicy -Name Gold -ErrorAction SilentlyContinue
if (-not $gold -and $PSCmdlet.ShouldProcess('Gold', "Dedicated $GoldMinIops-$GoldMaxIops IOPS per disk")) {
    $gold = New-StorageQosPolicy -Name Gold -PolicyType Dedicated -MinimumIops $GoldMinIops -MaximumIops $GoldMaxIops
}
$bronze = Get-StorageQosPolicy -Name Bronze -ErrorAction SilentlyContinue
if (-not $bronze -and $PSCmdlet.ShouldProcess('Bronze', "Aggregated max $BronzeMaxIops IOPS shared")) {
    $bronze = New-StorageQosPolicy -Name Bronze -PolicyType Aggregated -MinimumIops 0 -MaximumIops $BronzeMaxIops
}

$assignments = @($GoldVM | ForEach-Object { @{ VM = $_; Policy = $gold } }) +
    @($BronzeVM | ForEach-Object { @{ VM = $_; Policy = $bronze } })
foreach ($a in $assignments) {
    $owner = (Get-ClusterGroup -Name $a.VM).OwnerNode.Name
    if ($a.Policy -and $PSCmdlet.ShouldProcess("$($a.VM) on $owner", "Assign policy $($a.Policy.Name)")) {
        Get-VMHardDiskDrive -ComputerName $owner -VMName $a.VM | Set-VMHardDiskDrive -QoSPolicyID $a.Policy.PolicyId
    }
}

Get-StorageQosPolicy | Format-Table Name, PolicyType, MinimumIops, MaximumIops, Status
Get-StorageQosFlow | Sort-Object InitiatorName |
    Format-Table InitiatorName, InitiatorNodeName, StorageNodeIOPs, Status, @{ n = 'File'; e = { Split-Path $_.FilePath -Leaf } }
