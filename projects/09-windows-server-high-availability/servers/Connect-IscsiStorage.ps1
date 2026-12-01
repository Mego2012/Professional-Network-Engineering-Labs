<#
.SYNOPSIS
    Connects a cluster node to SRV-ISCSI01 over two independent paths with MPIO
    (project 09-windows-server-high-availability).

.DESCRIPTION
    - Installs Multipath-IO and claims iSCSI devices for the Microsoft DSM
      (Enable-MSDSMAutomaticClaim -BusType iSCSI); a reboot is required once.
    - Starts the Microsoft iSCSI Initiator service and sets it to Automatic.
    - Registers both portals, each bound to the matching local storage address:
          10.0.110.<node> -> 10.0.110.30   (fabric A, HQ-CSW1)
          10.0.111.<node> -> 10.0.111.30   (fabric B, HQ-CSW2)
    - Connects one persistent, multipath-enabled session per path (optional CHAP).
    - Sets the MPIO load-balance policy to Round Robin.
    - On node 1 only (-InitializeDisks) brings the new LUNs online and formats them
      (1 GB witness: NTFS no letter; data: ReFS label "FS01-Data").

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Connect-IscsiStorage.ps1 -NodeNumber 1 -InitializeDisks -WhatIf

.EXAMPLE
    .\Connect-IscsiStorage.ps1 -NodeNumber 2
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 2)]
    [int]$NodeNumber,

    [ValidateNotNullOrEmpty()][string]$TargetIqnSuffix = 'fsclu01-target',
    [System.Management.Automation.PSCredential]$ChapCredential,
    [switch]$InitializeDisks
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$octet = 20 + $NodeNumber

if (-not (Get-WindowsFeature -Name Multipath-IO).Installed -and $PSCmdlet.ShouldProcess('Multipath-IO', 'Install feature')) {
    Install-WindowsFeature -Name Multipath-IO | Out-Null
    Write-Warning 'MPIO installed. Reboot, then run this script again.'
    return
}
if ($PSCmdlet.ShouldProcess('MSDSM', 'Claim iSCSI devices, Round Robin default')) {
    Enable-MSDSMAutomaticClaim -BusType iSCSI
    Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy RR
}
if ($PSCmdlet.ShouldProcess('MSiSCSI', 'Start service, Automatic')) {
    Set-Service -Name MSiSCSI -StartupType Automatic
    Start-Service -Name MSiSCSI
}

$paths = @(
    @{ Local = "10.0.110.$octet"; Portal = '10.0.110.30' },
    @{ Local = "10.0.111.$octet"; Portal = '10.0.111.30' }
)
foreach ($p in $paths) {
    if (-not (Get-IscsiTargetPortal -ErrorAction SilentlyContinue | Where-Object { $_.TargetPortalAddress -eq $p.Portal }) -and
        $PSCmdlet.ShouldProcess($p.Portal, "Add portal via $($p.Local)")) {
        New-IscsiTargetPortal -TargetPortalAddress $p.Portal -InitiatorPortalAddress $p.Local | Out-Null
    }
}

$target = Get-IscsiTarget | Where-Object { $_.NodeAddress -like "*$TargetIqnSuffix" } | Select-Object -First 1
if (-not $target) { throw "No target ending in '$TargetIqnSuffix' discovered. Check Install-IscsiTargetServer.ps1 and InitiatorIds." }

foreach ($p in $paths) {
    $session = Get-IscsiSession -ErrorAction SilentlyContinue |
        Where-Object { $_.TargetNodeAddress -eq $target.NodeAddress -and $_.InitiatorPortalAddress -eq $p.Local }
    if (-not $session -and $PSCmdlet.ShouldProcess($target.NodeAddress, "Connect path $($p.Local) -> $($p.Portal)")) {
        $connect = @{
            NodeAddress            = $target.NodeAddress
            TargetPortalAddress    = $p.Portal
            InitiatorPortalAddress = $p.Local
            IsPersistent           = $true
            IsMultipathEnabled     = $true
        }
        if ($ChapCredential) {
            $connect.AuthenticationType = 'ONEWAYCHAP'
            $connect.ChapUsername = $ChapCredential.UserName
            $connect.ChapSecret = $ChapCredential.GetNetworkCredential().Password
        }
        Connect-IscsiTarget @connect | Out-Null
    }
}

if ($InitializeDisks) {
    $disks = Get-Disk | Where-Object { $_.BusType -eq 'iSCSI' -and $_.PartitionStyle -eq 'RAW' } | Sort-Object Size
    foreach ($d in $disks) {
        $isWitness = $d.Size -le 2GB
        if ($PSCmdlet.ShouldProcess("Disk $($d.Number) ($([math]::Round($d.Size / 1GB)) GB)", 'Online, GPT, format')) {
            Set-Disk -Number $d.Number -IsOffline $false
            Initialize-Disk -Number $d.Number -PartitionStyle GPT
            $part = New-Partition -DiskNumber $d.Number -UseMaximumSize
            if ($isWitness) {
                Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel 'Witness' -Confirm:$false | Out-Null
            }
            else {
                Format-Volume -Partition $part -FileSystem ReFS -NewFileSystemLabel 'FS01-Data' -Confirm:$false | Out-Null
            }
        }
    }
}

Get-IscsiSession | Select-Object TargetNodeAddress, InitiatorPortalAddress, IsConnected, IsPersistent |
    Format-Table -AutoSize | Out-String | Write-Output
Write-Output 'Verify paths: mpclaim.exe -s -d   (each LUN must show 2 paths)'
