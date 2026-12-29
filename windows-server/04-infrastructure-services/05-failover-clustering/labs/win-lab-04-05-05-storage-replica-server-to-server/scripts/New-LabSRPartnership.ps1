#Requires -Modules StorageReplica
<#
.SYNOPSIS
    Creates the server-to-server Storage Replica partnership of win-lab-04-05-05 (run on SRV-SR01).
.DESCRIPTION
    Checks that both servers have D: and L: with equal data-volume sizes, then creates RG01 (source) -> RG02
    (destination), synchronous by default, constrains replication to the 10.0.140.0/24 interfaces and prints the
    replica state. Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $Source = 'SRV-SR01',
    [string] $Destination = 'SRV-SR02',
    [ValidateSet('Synchronous', 'Asynchronous')] [string] $Mode = 'Synchronous',
    [uint64] $LogSizeInBytes = 8GB
)
$ErrorActionPreference = 'Stop'

$sizes = foreach ($c in $Source, $Destination) {
    Invoke-Command -ComputerName $c -ScriptBlock { [pscustomobject]@{ Computer = $env:COMPUTERNAME; Data = (Get-Partition -DriveLetter D).Size; Log = (Get-Partition -DriveLetter L).Size } }
}
$sizes | Format-Table Computer, @{ n = 'Data GB'; e = { [math]::Round($_.Data / 1GB, 2) } }, @{ n = 'Log GB'; e = { [math]::Round($_.Log / 1GB, 2) } }
if ($sizes[0].Data -ne $sizes[1].Data) { throw 'Data volumes must be exactly the same size.' }

if (-not (Get-SRPartnership -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess("$Source -> $Destination", "New-SRPartnership ($Mode)")) {
    New-SRPartnership -SourceComputerName $Source -SourceRGName RG01 -SourceVolumeName D: -SourceLogVolumeName L: `
        -DestinationComputerName $Destination -DestinationRGName RG02 -DestinationVolumeName D: -DestinationLogVolumeName L: `
        -ReplicationMode $Mode -LogSizeInBytes $LogSizeInBytes | Out-Null
    $srcIf = (Get-NetIPAddress -CimSession $Source -IPAddress '10.0.140.*').InterfaceIndex
    $dstIf = (Get-NetIPAddress -CimSession $Destination -IPAddress '10.0.140.*').InterfaceIndex
    Set-SRNetworkConstraint -SourceComputerName $Source -SourceRGName RG01 -SourceNWInterface $srcIf `
        -DestinationComputerName $Destination -DestinationRGName RG02 -DestinationNWInterface $dstIf
}

(Get-SRGroup -ComputerName $Destination).Replicas |
    Select-Object DataVolume, ReplicationMode, ReplicationStatus, @{ n = 'RemainingGB'; e = { [math]::Round($_.NumOfBytesRemaining / 1GB, 2) } }
