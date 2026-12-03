<#
.SYNOPSIS
    Read-only pre-installation check for a Kaspersky Security Center Administration Server host.

.DESCRIPTION
    Runs on the future Administration Server (KSC01) before KSC setup and reports:
      * Operating system, domain membership and static IPv4 configuration
      * Memory and free space on the system drive and the drive planned for the shared folder
      * Presence and state of the SQL Server instance (service MSSQL$<instance> or MSSQLSERVER)
        and of the SQL Server Browser service needed for named instances
      * Forward and reverse DNS for the host name
      * Whether any process already listens on the ports KSC uses by default
    Minimum values are lab defaults, not Kaspersky's official requirements; compare the
    result with the "Hardware and software requirements" article for your KSC version.
    Nothing is modified.

.PARAMETER SqlInstanceName
    Name of the SQL Server instance planned for the KSC database. Use MSSQLSERVER for a
    default instance.

.PARAMETER SharedFolderDrive
    Drive letter that will hold the KSC shared folder (installation packages and updates).

.PARAMETER MinimumFreeGB
    Free space the shared-folder drive should have (lab default 40 GB).

.PARAMETER KscPort
    Ports that must be free before installation.

.EXAMPLE
    .\Test-KscServerPrerequisite.ps1

.EXAMPLE
    .\Test-KscServerPrerequisite.ps1 -SqlInstanceName MSSQLSERVER -SharedFolderDrive C

.NOTES
    Lab: ksc-lab-01-01-administration-server-install. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^[A-Za-z0-9_]{1,16}$')]
    [string]$SqlInstanceName = 'KSCSQL',

    [ValidatePattern('^[A-Za-z]$')]
    [string]$SharedFolderDrive = 'D',

    [ValidateRange(5, 2000)]
    [int]$MinimumFreeGB = 40,

    [int[]]$KscPort = @(13000, 13291, 13299, 14000, 8060, 8061, 8080)
)

$ErrorActionPreference = 'Stop'
$results = [System.Collections.Generic.List[object]]::new()

function Add-Result {
    param([string]$Check, [bool]$Passed, [string]$Detail)
    $results.Add([pscustomobject]@{ Check = $Check; Passed = $Passed; Detail = $Detail })
}

# Operating system and domain
$os = Get-CimInstance -ClassName Win32_OperatingSystem
$cs = Get-CimInstance -ClassName Win32_ComputerSystem
Add-Result 'Server OS' ($os.ProductType -ne 1) "$($os.Caption) build $($os.BuildNumber)"
Add-Result 'Domain member' ([bool]$cs.PartOfDomain) "Domain: $($cs.Domain)"
Add-Result 'Not a domain controller' ($cs.DomainRole -lt 4) "DomainRole=$($cs.DomainRole) (4/5 = DC; KSC on a DC is not recommended)"

# Memory
$ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
Add-Result 'Memory >= 8 GB (lab)' ($ramGB -ge 8) "$ramGB GB installed"

# Static IPv4
$ipIf = Get-NetIPInterface -AddressFamily IPv4 -ConnectionState Connected |
    Where-Object { $_.InterfaceAlias -notlike 'Loopback*' }
foreach ($i in $ipIf) {
    $addr = Get-NetIPAddress -InterfaceIndex $i.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
    Add-Result "Static IPv4 on $($i.InterfaceAlias)" ($i.Dhcp -eq 'Disabled') "$($addr.IPAddress -join ',') DHCP=$($i.Dhcp)"
}

# Disk space
$drive = Get-PSDrive -Name $SharedFolderDrive -PSProvider FileSystem -ErrorAction SilentlyContinue
if ($drive) {
    $freeGB = [math]::Round($drive.Free / 1GB, 1)
    Add-Result "Free space on ${SharedFolderDrive}:" ($freeGB -ge $MinimumFreeGB) "$freeGB GB free, $MinimumFreeGB GB wanted"
}
else {
    Add-Result "Drive ${SharedFolderDrive}: present" $false 'Drive not found; add a data disk or choose another drive'
}

# SQL Server
$svcName = if ($SqlInstanceName -eq 'MSSQLSERVER') { 'MSSQLSERVER' } else { "MSSQL`$$SqlInstanceName" }
$sql = Get-Service -Name $svcName -ErrorAction SilentlyContinue
Add-Result "SQL Server service $svcName" ($sql -and $sql.Status -eq 'Running') $(if ($sql) { "Status=$($sql.Status) StartType=$($sql.StartType)" } else { 'Not installed' })
if ($SqlInstanceName -ne 'MSSQLSERVER') {
    $browser = Get-Service -Name SQLBrowser -ErrorAction SilentlyContinue
    Add-Result 'SQL Server Browser (named instance)' ($browser -and $browser.Status -eq 'Running') $(if ($browser) { "Status=$($browser.Status)" } else { 'Not installed' })
}

# DNS
$fqdn = "$env:COMPUTERNAME.$($cs.Domain)"
try {
    $a = Resolve-DnsName -Name $fqdn -Type A -DnsOnly
    $ip = ($a | Where-Object Type -EQ 'A').IPAddress | Select-Object -First 1
    Add-Result 'Forward DNS' $true "$fqdn -> $ip"
    try {
        $ptr = Resolve-DnsName -Name $ip -Type PTR -DnsOnly
        Add-Result 'Reverse DNS' ($ptr.NameHost -like "$env:COMPUTERNAME*") "$ip -> $($ptr.NameHost)"
    }
    catch { Add-Result 'Reverse DNS' $false "No PTR for $ip (recommended for agent troubleshooting)" }
}
catch { Add-Result 'Forward DNS' $false "Cannot resolve $fqdn" }

# Port conflicts
$listening = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue
foreach ($p in $KscPort) {
    $owner = $listening | Where-Object LocalPort -EQ $p | Select-Object -First 1
    if ($owner) {
        $proc = (Get-Process -Id $owner.OwningProcess -ErrorAction SilentlyContinue).ProcessName
        Add-Result "TCP $p free" $false "In use by $proc (PID $($owner.OwningProcess))"
    }
    else { Add-Result "TCP $p free" $true 'Not in use' }
}

$results | Format-Table -AutoSize | Out-String -Width 200 | Write-Output
$failed = @($results | Where-Object { -not $_.Passed })
if ($failed.Count) {
    Write-Warning "$($failed.Count) check(s) failed. Fix them before running KSC setup."
}
else {
    Write-Output 'All prerequisite checks passed.'
}
