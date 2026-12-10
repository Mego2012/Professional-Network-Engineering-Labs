<#
.SYNOPSIS
    Creates a Hyper-V VM from a generalized golden VHDX using a differencing disk and an injected unattend.xml.

.DESCRIPTION
    Implements Task 4 of lab win-lab-01-01-02-golden-image-unattend. Runs on the Hyper-V host (elevated):
      1. New-VHD -Differencing child disk on top of the read-only golden VHDX
      2. Mount-VHD, copy unattend.xml to \Windows\Panther\unattend.xml and SetupComplete.cmd
         to \Windows\Setup\Scripts\, Dismount-VHD
      3. New-VM (generation 2) on switch LAB-SW with a static MAC that matches the answer file
      4. Checkpoint 'pre-firstboot' (so the specialize pass can be replayed) and Start-VM

.PARAMETER VMName
    Name of the VM (also used for the disk file name).

.PARAMETER GoldenVhdPath
    Path of the sysprepped golden VHDX. Mark it read-only; children break if the parent changes.

.PARAMETER UnattendPath
    Answer file produced by New-LabUnattendFile.ps1.

.PARAMETER SetupCompletePath
    SetupComplete.cmd to inject. Default: the copy next to this script.

.PARAMETER MacAddress
    Static MAC without separators, e.g. 00155D640021.

.PARAMETER VMRoot
    Folder for VM configuration and disks. Default C:\Lab\VMs

.PARAMETER SwitchName
    Hyper-V switch, default LAB-SW.

.PARAMETER MemoryStartupBytes
    Startup memory, default 2 GB.

.EXAMPLE
    .\New-LabVMFromGoldenImage.ps1 -VMName SRV02 -GoldenVhdPath C:\Lab\Golden\WS2025-Core-golden.vhdx -UnattendPath .\unattend-SRV02.xml -MacAddress 00155D640021 -WhatIf

.NOTES
    Lab: win-lab-01-01-02-golden-image-unattend. Validation status: static review - not executed.
    Requires the Hyper-V PowerShell module and elevation on the host.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$VMName,

    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$GoldenVhdPath,

    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$UnattendPath,

    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$SetupCompletePath = (Join-Path -Path $PSScriptRoot -ChildPath 'SetupComplete.cmd'),

    [Parameter(Mandatory)]
    [ValidatePattern('^[0-9A-Fa-f]{12}$')]
    [string]$MacAddress,

    [ValidateNotNullOrEmpty()]
    [string]$VMRoot = 'C:\Lab\VMs',

    [ValidateNotNullOrEmpty()]
    [string]$SwitchName = 'LAB-SW',

    [ValidateRange(1GB, 16GB)]
    [long]$MemoryStartupBytes = 2GB
)

$ErrorActionPreference = 'Stop'

if (Get-VM -Name $VMName -ErrorAction SilentlyContinue) {
    throw "A VM named $VMName already exists. Remove it first (see section 14 of the lab)."
}
$null = Get-VMSwitch -Name $SwitchName
$vmFolder = Join-Path -Path $VMRoot -ChildPath $VMName
$childVhd = Join-Path -Path $vmFolder -ChildPath "$VMName.vhdx"

if ($PSCmdlet.ShouldProcess($childVhd, "Create differencing disk of $GoldenVhdPath and inject answer file")) {
    $null = New-Item -Path $vmFolder -ItemType Directory -Force
    $null = New-VHD -Path $childVhd -ParentPath $GoldenVhdPath -Differencing
    $disk = Mount-VHD -Path $childVhd -Passthru | Get-Disk
    try {
        $osPart = $disk | Get-Partition | Where-Object {
            $_.DriveLetter -and (Test-Path -Path ('{0}:\Windows\System32' -f $_.DriveLetter))
        } | Select-Object -First 1
        if (-not $osPart) { throw 'No partition with \Windows\System32 found; is the VHDX a Windows image?' }
        $os = '{0}:' -f $osPart.DriveLetter
        $null = New-Item -Path "$os\Windows\Panther", "$os\Windows\Setup\Scripts" -ItemType Directory -Force
        Copy-Item -Path $UnattendPath -Destination "$os\Windows\Panther\unattend.xml" -Force
        Copy-Item -Path $SetupCompletePath -Destination "$os\Windows\Setup\Scripts\SetupComplete.cmd" -Force
    }
    finally {
        Dismount-VHD -Path $childVhd
    }
}

if ($PSCmdlet.ShouldProcess($VMName, "Create generation 2 VM on $SwitchName with MAC $MacAddress and start it")) {
    $vm = New-VM -Name $VMName -Generation 2 -MemoryStartupBytes $MemoryStartupBytes -VHDPath $childVhd `
        -SwitchName $SwitchName -Path $VMRoot
    Set-VMProcessor -VM $vm -Count 2
    Set-VMNetworkAdapter -VMName $VMName -StaticMacAddress $MacAddress
    Set-VM -VM $vm -AutomaticCheckpointsEnabled $false
    Checkpoint-VM -VM $vm -SnapshotName 'pre-firstboot'
    Start-VM -VM $vm
    Get-VM -Name $VMName | Select-Object Name, State, Generation,
        @{ Name = 'Mac'; Expression = { (Get-VMNetworkAdapter -VMName $VMName).MacAddress } },
        @{ Name = 'Disk'; Expression = { $childVhd } }
}
