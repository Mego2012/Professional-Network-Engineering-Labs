#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds the disk layout of lab 04-04-07 on HV01: a read-only parent, a differencing child for VM-FS01, a dynamic
    data VHDX, a legacy VHD to convert and a VHD Set, then prints the chain.

.EXAMPLE
    .\New-LabVhdSet.ps1 -ParentPath D:\Hyper-V\VHDs\WS2025-Parent.vhdx -WhatIf

.NOTES
    Lab: win-lab-04-04-07-hyperv-vhd-management-replica. Static review only - not executed by the authors.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ParentPath,
    [string]$Root = 'D:\Hyper-V\VHDs',
    [string]$VMName = 'VM-FS01',
    [string]$SwitchName = 'SET-LAB'
)

$ErrorActionPreference = 'Stop'
$os = Join-Path $Root "$VMName-OS.vhdx"
$data = Join-Path $Root "$VMName-Data.vhdx"
$legacy = Join-Path $Root "$VMName-Archive.vhd"
$set = Join-Path $Root 'CLU-Shared.vhds'

if ($PSCmdlet.ShouldProcess($ParentPath, 'Mark parent read-only')) {
    Set-ItemProperty -Path $ParentPath -Name IsReadOnly -Value $true
}
if (-not (Test-Path $os) -and $PSCmdlet.ShouldProcess($os, 'Create differencing disk')) {
    New-VHD -Path $os -ParentPath $ParentPath -Differencing | Out-Null
}
if (-not (Test-Path $data) -and $PSCmdlet.ShouldProcess($data, 'Create 20 GB dynamic VHDX')) {
    New-VHD -Path $data -SizeBytes 20GB -Dynamic | Out-Null
}
if (-not (Test-Path $legacy) -and $PSCmdlet.ShouldProcess($legacy, 'Create 4 GB fixed VHD (to convert later)')) {
    New-VHD -Path $legacy -SizeBytes 4GB -Fixed | Out-Null
}
if (-not (Test-Path $set) -and $PSCmdlet.ShouldProcess($set, 'Create 10 GB VHD Set')) {
    New-VHD -Path $set -SizeBytes 10GB -Dynamic | Out-Null
}
if (-not (Get-VM -Name $VMName -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($VMName, 'Create VM')) {
    New-VM -Name $VMName -Generation 2 -MemoryStartupBytes 2GB -VHDPath $os -SwitchName $SwitchName | Out-Null
    Add-VMHardDiskDrive -VMName $VMName -Path $data -ControllerType SCSI
    Add-VMHardDiskDrive -VMName $VMName -Path $legacy -ControllerType SCSI
}

Get-ChildItem $Root -Include *.vhd, *.vhdx, *.vhds -Recurse | ForEach-Object { Get-VHD -Path $_.FullName } |
    Format-Table Path, VhdFormat, VhdType, @{ n = 'SizeGB'; e = { $_.Size / 1GB } }, @{ n = 'FileGB'; e = { [math]::Round($_.FileSize / 1GB, 2) } }, ParentPath -AutoSize
