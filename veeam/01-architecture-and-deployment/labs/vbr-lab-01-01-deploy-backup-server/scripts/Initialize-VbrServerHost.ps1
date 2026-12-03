<#
.SYNOPSIS
    Prepares a Windows Server VM to become the Veeam backup server VBR01.

.DESCRIPTION
    Implements Task 1 of lab vbr-lab-01-01-deploy-backup-server. Run on the future backup
    server BEFORE installing Veeam Backup & Replication. The script:
      1. Configures a static IPv4 address, gateway and DNS client (corp.example.com DC).
      2. Warns if the server is joined to a domain (lab design: workgroup backup server).
      3. Initializes a dedicated data disk as ReFS with 64 KB clusters (block cloning for
         fast synthetic fulls) and assigns drive letter D: labelled VeeamBackups.
      4. Renames the computer (reboot required, not performed automatically).
    All changes honour -WhatIf / -Confirm.

    Veeam itself is installed interactively from the ISO afterwards (Task 2) because the
    setup options differ between versions; see the lab README.

.PARAMETER IPAddress
    Static IPv4 address of the backup server (default 10.0.100.40).

.PARAMETER PrefixLength
    Prefix length (default 24).

.PARAMETER Gateway
    Default gateway (default 10.0.100.1). Omit with -NoGateway on an isolated private switch.

.PARAMETER DnsServer
    DNS server(s) used to resolve corp.example.com hosts (default DC01 10.0.100.10).

.PARAMETER ComputerName
    New computer name (default VBR01).

.PARAMETER BackupDiskNumber
    Number of the RAW disk to format for backups (see Get-Disk). If omitted, the disk step is skipped.

.PARAMETER NoGateway
    Do not configure a default gateway.

.EXAMPLE
    .\Initialize-VbrServerHost.ps1 -BackupDiskNumber 1 -WhatIf

.EXAMPLE
    .\Initialize-VbrServerHost.ps1 -BackupDiskNumber 1 -Verbose

.NOTES
    Lab: vbr-lab-01-01-deploy-backup-server. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')]
    [string]$IPAddress = '10.0.100.40',

    [ValidateRange(8, 30)]
    [int]$PrefixLength = 24,

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')]
    [string]$Gateway = '10.0.100.1',

    [string[]]$DnsServer = @('10.0.100.10'),

    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$ComputerName = 'VBR01',

    [int]$BackupDiskNumber = -1,

    [switch]$NoGateway
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

# 1. Network configuration ---------------------------------------------------------------
$nic = Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Select-Object -First 1
if (-not $nic) { throw 'No connected network adapter found.' }
Write-Verbose "Using adapter '$($nic.Name)' (ifIndex $($nic.ifIndex))"

$existing = Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
if ($existing.IPAddress -contains $IPAddress) {
    Write-Verbose "$IPAddress already configured."
}
elseif ($PSCmdlet.ShouldProcess($nic.Name, "Set static IPv4 $IPAddress/$PrefixLength")) {
    Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
    $existing | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
    $ipParams = @{
        InterfaceIndex = $nic.ifIndex
        IPAddress      = $IPAddress
        PrefixLength   = $PrefixLength
    }
    if (-not $NoGateway) { $ipParams.DefaultGateway = $Gateway }
    New-NetIPAddress @ipParams | Out-Null
}

if ($PSCmdlet.ShouldProcess($nic.Name, "Set DNS servers $($DnsServer -join ', ')")) {
    Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $DnsServer
    # Lab hosts are in corp.example.com; a workgroup server needs the suffix to resolve short names.
    Set-DnsClientGlobalSetting -SuffixSearchList @('corp.example.com')
}

# 2. Domain membership check (design decision, not enforced) ----------------------------
$cs = Get-CimInstance -ClassName Win32_ComputerSystem
if ($cs.PartOfDomain) {
    $msg = '{0} is a member of {1}. The lab design keeps the backup server in a workgroup ' +
        'so that a compromised production domain cannot log on to it.'
    Write-Warning ($msg -f $env:COMPUTERNAME, $cs.Domain)
}

# 3. Backup volume -----------------------------------------------------------------------
if ($BackupDiskNumber -ge 0) {
    $disk = Get-Disk -Number $BackupDiskNumber
    if ($disk.PartitionStyle -ne 'RAW') {
        throw "Disk $BackupDiskNumber is not RAW (PartitionStyle $($disk.PartitionStyle)); refusing to touch it."
    }
    if ($PSCmdlet.ShouldProcess("Disk $BackupDiskNumber ($([math]::Round($disk.Size / 1GB)) GB)",
            'Initialize GPT, create D: and format ReFS 64 KB')) {
        Initialize-Disk -Number $BackupDiskNumber -PartitionStyle GPT
        New-Partition -DiskNumber $BackupDiskNumber -UseMaximumSize -DriveLetter D |
            Format-Volume -FileSystem ReFS -AllocationUnitSize 65536 -NewFileSystemLabel 'VeeamBackups' -Confirm:$false |
            Out-Null
        New-Item -Path 'D:\VeeamBackups' -ItemType Directory -Force | Out-Null
    }
}
else {
    Write-Verbose 'BackupDiskNumber not given: skipping backup volume creation.'
}

# 4. Rename ------------------------------------------------------------------------------
if ($env:COMPUTERNAME -ne $ComputerName -and
    $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename computer to $ComputerName")) {
    Rename-Computer -NewName $ComputerName -Force
    Write-Warning 'Restart the server before installing Veeam Backup & Replication.'
}

[pscustomobject]@{
    ComputerName = $ComputerName
    IPAddress    = "$IPAddress/$PrefixLength"
    DnsServers   = $DnsServer -join ', '
    PartOfDomain = $cs.PartOfDomain
    BackupVolume = if ($BackupDiskNumber -ge 0) { 'D: ReFS 64K' } else { 'not configured' }
}
