#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules Hyper-V
<#
.SYNOPSIS
    Creates a secure generation 2 guest VM and optionally enables Hyper-V Replica for it.

.DESCRIPTION
    If the VM does not exist: creates a gen 2 VM with a dynamic VHDX on switch VM-EXT,
    Secure Boot (MicrosoftWindows template), a local key protector + vTPM, dynamic memory,
    access VLAN, production checkpoints and a DVD drive with the installation ISO as first
    boot device. With -EnableReplicaTo: enables replication every 5 minutes with 4 recovery
    points over Kerberos/HTTP and starts initial replication over the network.

.PARAMETER Name
    VM name.

.PARAMETER VhdRoot
    Folder for VM files.

.PARAMETER IsoPath
    Installation ISO (optional when the VM already exists).

.PARAMETER VlanId
    Access VLAN for the VM NIC. Default 10.

.PARAMETER EnableReplicaTo
    FQDN of the replica server.

.EXAMPLE
    .\New-LabGuestVM.ps1 -Name VM-WEB01 -VhdRoot D:\VMs -IsoPath D:\ISO\WS2022.iso -VlanId 10 -WhatIf

.EXAMPLE
    .\New-LabGuestVM.ps1 -Name VM-WEB01 -EnableReplicaTo HV02.corp.example.com

.NOTES
    Lab: win-lab-04-04-hyperv-vswitch-replica. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$Name,
    [ValidatePattern('^[A-Za-z]:\\')][string]$VhdRoot = 'D:\VMs',
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })][string]$IsoPath,
    [ValidateRange(1, 4094)][int]$VlanId = 10,
    [ValidatePattern('^[A-Za-z0-9.-]+$')][string]$EnableReplicaTo
)

$ErrorActionPreference = 'Stop'

if (-not (Get-VM -Name $Name -ErrorAction SilentlyContinue)) {
    if (-not $IsoPath) { throw 'IsoPath is required to create a new VM.' }
    if ($PSCmdlet.ShouldProcess($Name, 'Create generation 2 VM with Secure Boot, vTPM, VLAN and production checkpoints')) {
        $vhd = Join-Path -Path $VhdRoot -ChildPath "$Name\$Name.vhdx"
        New-VM -Name $Name -Generation 2 -MemoryStartupBytes 2GB -NewVHDPath $vhd -NewVHDSizeBytes 60GB `
            -SwitchName 'VM-EXT' -Path $VhdRoot | Out-Null
        Set-VMProcessor -VMName $Name -Count 2
        Set-VMMemory -VMName $Name -DynamicMemoryEnabled $true -MinimumBytes 1GB -MaximumBytes 4GB -Buffer 20
        Set-VMFirmware -VMName $Name -EnableSecureBoot On -SecureBootTemplate 'MicrosoftWindows'
        Set-VMKeyProtector -VMName $Name -NewLocalKeyProtector
        Enable-VMTPM -VMName $Name
        Set-VMNetworkAdapterVlan -VMName $Name -Access -VlanId $VlanId
        Set-VM -Name $Name -CheckpointType Production -AutomaticStopAction ShutDown -AutomaticStartAction Nothing
        $dvd = Add-VMDvdDrive -VMName $Name -Path $IsoPath -Passthru
        Set-VMFirmware -VMName $Name -FirstBootDevice $dvd
    }
}

if ($EnableReplicaTo) {
    if (Get-VMReplication -VMName $Name -ErrorAction SilentlyContinue) {
        Write-Verbose "$Name is already replicated."
    }
    elseif ($PSCmdlet.ShouldProcess($Name, "Enable replication to $EnableReplicaTo (5 min, 4 recovery points)")) {
        Enable-VMReplication -VMName $Name -ReplicaServerName $EnableReplicaTo -ReplicaServerPort 80 `
            -AuthenticationType Kerberos -ReplicationFrequencySec 300 -RecoveryHistory 4
        Start-VMInitialReplication -VMName $Name
    }
}

Get-VM -Name $Name -ErrorAction SilentlyContinue | Format-List Name, State, Generation, CheckpointType, ReplicationState
