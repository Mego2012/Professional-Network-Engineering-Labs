<#
.SYNOPSIS
    Builds one HTML infrastructure report covering AD DS, DNS, DHCP and server health.

.DESCRIPTION
    Sections (each collected independently; a failing section is reported, not fatal):
      - AD forest/domain: functional levels, FSMO role holders, domain controllers,
        counts of enabled/disabled users, stale users (no logon for -StaleDays), computers,
        AD Recycle Bin state.
      - DNS: zones on -DnsServer with type, AD integration, dynamic update and record counts.
      - DHCP: scopes on -DhcpServer with utilisation (Get-DhcpServerv4ScopeStatistics) and
        failover relationships.
      - Server health: calls Get-AcademyServerHealth.ps1 -PassThru for -ComputerName.
    The report is written to <OutputFolder>\InfrastructureReport-<timestamp>.html.

.PARAMETER DomainController
    DC used for AD queries.

.PARAMETER DnsServer
    DNS server to inventory.

.PARAMETER DhcpServer
    DHCP server to inventory.

.PARAMETER ComputerName
    Servers for the health section. Defaults to all domain controllers.

.PARAMETER StaleDays
    Users without logon for this many days are counted as stale (30-365).

.PARAMETER OutputFolder
    Report folder. Default: reports next to the script.

.EXAMPLE
    .\New-AcademyInfrastructureReport.ps1 -DomainController DC01 -DnsServer DC01 -DhcpServer DC01 -WhatIf

.EXAMPLE
    .\New-AcademyInfrastructureReport.ps1 -DomainController DC01 -DnsServer DC01 -DhcpServer DC01 -ComputerName DC01, DC02, SRV01

.NOTES
    Requires RSAT modules ActiveDirectory, DnsServer and DhcpServer on the machine running the
    report; missing modules produce a "not available" row. Read-only on all targets.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9.-]{1,253}$')]
    [string]$DomainController,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9.-]{1,253}$')]
    [string]$DnsServer = $DomainController,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9.-]{1,253}$')]
    [string]$DhcpServer = $DomainController,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9.-]{1,253}$')]
    [string[]]$ComputerName,

    [Parameter()]
    [ValidateRange(30, 365)]
    [int]$StaleDays = 90,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$OutputFolder = (Join-Path -Path $PSScriptRoot -ChildPath 'reports')
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop
$sections = [System.Collections.Generic.List[hashtable]]::new()

function Get-SectionError {
    param([string]$Area, [System.Management.Automation.ErrorRecord]$Record)
    Write-Warning -Message "${Area}: $($Record.Exception.Message)"
    [pscustomobject]@{ Area = $Area; Status = 'Warning'; Detail = "Not available: $($Record.Exception.Message)" }
}

# --- Active Directory ------------------------------------------------------------
try {
    Import-Module -Name ActiveDirectory -ErrorAction Stop
    $forest = Get-ADForest -Server $DomainController -ErrorAction Stop
    $domain = Get-ADDomain -Server $DomainController -ErrorAction Stop
    $dcs = @(Get-ADDomainController -Filter * -Server $DomainController -ErrorAction Stop)
    $users = @(Get-ADUser -Filter * -Properties LastLogonDate -Server $DomainController -ErrorAction Stop)
    $cutoff = (Get-Date).AddDays(-$StaleDays)
    $stale = @($users | Where-Object -FilterScript { $_.Enabled -and ($null -eq $_.LastLogonDate -or $_.LastLogonDate -lt $cutoff) })
    $computers = @(Get-ADComputer -Filter * -Server $DomainController -ErrorAction Stop)
    $recycle = (Get-ADOptionalFeature -Identity 'Recycle Bin Feature' -Server $DomainController).EnabledScopes.Count -gt 0

    $sections.Add(@{ Heading = 'Active Directory overview'; Data = [pscustomobject]@{
                Forest              = $forest.Name
                ForestMode          = $forest.ForestMode
                Domain              = $domain.DNSRoot
                DomainMode          = $domain.DomainMode
                SchemaMaster        = $forest.SchemaMaster
                DomainNamingMaster  = $forest.DomainNamingMaster
                PDCEmulator         = $domain.PDCEmulator
                RIDMaster           = $domain.RIDMaster
                InfrastructureMaster = $domain.InfrastructureMaster
                RecycleBin          = $(if ($recycle) { 'OK' } else { 'Warning' })
            }
        })
    $sections.Add(@{ Heading = 'Domain controllers'; Data = @($dcs | Select-Object -Property HostName, IPv4Address, Site, OperatingSystem, IsGlobalCatalog, IsReadOnly) })
    $sections.Add(@{ Heading = 'Object counts'; Data = [pscustomobject]@{
                EnabledUsers  = @($users | Where-Object -FilterScript { $_.Enabled }).Count
                DisabledUsers = @($users | Where-Object -FilterScript { -not $_.Enabled }).Count
                StaleUsers    = $stale.Count
                StaleStatus   = Get-AcademyThresholdStatus -Value $stale.Count -Warning 1 -Critical 25
                Computers     = $computers.Count
            }
        })
    if (-not $ComputerName) { $ComputerName = @($dcs | ForEach-Object -Process { $_.HostName }) }
}
catch {
    $sections.Add(@{ Heading = 'Active Directory overview'; Data = (Get-SectionError -Area 'AD DS' -Record $_) })
}

# --- DNS -------------------------------------------------------------------------
try {
    Import-Module -Name DnsServer -ErrorAction Stop
    $zones = Get-DnsServerZone -ComputerName $DnsServer -ErrorAction Stop | Where-Object -FilterScript { -not $_.IsAutoCreated -and $_.ZoneName -ne 'TrustAnchors' }
    $zoneRows = foreach ($z in $zones) {
        $count = $null
        if ($z.ZoneType -eq 'Primary') {
            $count = @(Get-DnsServerResourceRecord -ComputerName $DnsServer -ZoneName $z.ZoneName -ErrorAction SilentlyContinue).Count
        }
        [pscustomobject]@{
            Zone          = $z.ZoneName
            Type          = $z.ZoneType
            ADIntegrated  = $z.IsDsIntegrated
            DynamicUpdate = $z.DynamicUpdate
            Reverse       = $z.IsReverseLookupZone
            Records       = $count
            Status        = $(if ($z.ZoneType -eq 'Primary' -and $z.DynamicUpdate -eq 'NonsecureAndSecure') { 'Warning' } else { 'OK' })
        }
    }
    $sections.Add(@{ Heading = "DNS zones on $DnsServer"; Data = @($zoneRows) })
}
catch {
    $sections.Add(@{ Heading = 'DNS'; Data = (Get-SectionError -Area 'DNS' -Record $_) })
}

# --- DHCP ------------------------------------------------------------------------
try {
    Import-Module -Name DhcpServer -ErrorAction Stop
    $scopeRows = foreach ($s in Get-DhcpServerv4Scope -ComputerName $DhcpServer -ErrorAction Stop) {
        $stats = Get-DhcpServerv4ScopeStatistics -ComputerName $DhcpServer -ScopeId $s.ScopeId -ErrorAction SilentlyContinue
        $pct = if ($stats) { [math]::Round($stats.PercentageInUse, 1) } else { 0 }
        [pscustomobject]@{
            ScopeId    = $s.ScopeId.IPAddressToString
            Name       = $s.Name
            Range      = "$($s.StartRange) - $($s.EndRange)"
            State      = $s.State
            InUse      = $(if ($stats) { $stats.InUse } else { $null })
            Free       = $(if ($stats) { $stats.Free } else { $null })
            PercentUse = $pct
            Status     = Get-AcademyThresholdStatus -Value $pct -Warning 80 -Critical 95
        }
    }
    $sections.Add(@{ Heading = "DHCP scopes on $DhcpServer"; Data = @($scopeRows) })
    $failover = @(Get-DhcpServerv4Failover -ComputerName $DhcpServer -ErrorAction SilentlyContinue |
            Select-Object -Property Name, PartnerServer, Mode, State, LoadBalancePercent, @{ Name = 'Scopes'; Expression = { ($_.ScopeId -join ', ') } })
    $sections.Add(@{ Heading = 'DHCP failover relationships'; Data = $failover })
}
catch {
    $sections.Add(@{ Heading = 'DHCP'; Data = (Get-SectionError -Area 'DHCP' -Record $_) })
}

# --- Server health ----------------------------------------------------------------
if ($ComputerName) {
    try {
        $health = & (Join-Path -Path $PSScriptRoot -ChildPath 'Get-AcademyServerHealth.ps1') -ComputerName $ComputerName -PassThru -WhatIf:$true
        $sections.Add(@{ Heading = 'Server health'; Data = @($health | Select-Object -Property ComputerName, Status, UptimeDays, CpuPercent, MemoryPercent, DiskStatus, PendingReboot, SystemErrors, StoppedServices) })
    }
    catch {
        $sections.Add(@{ Heading = 'Server health'; Data = (Get-SectionError -Area 'Health' -Record $_) })
    }
}

$html = ConvertTo-AcademyHtmlReport -Title 'Academy infrastructure report' -Section $sections.ToArray()
$path = Join-Path -Path $OutputFolder -ChildPath ('InfrastructureReport-{0:yyyyMMdd-HHmmss}.html' -f (Get-Date))
if ($PSCmdlet.ShouldProcess($path, 'Write infrastructure HTML report')) {
    try {
        New-Item -Path $OutputFolder -ItemType Directory -Force | Out-Null
        Set-Content -Path $path -Value $html -Encoding UTF8 -ErrorAction Stop
        Write-Information -MessageData "Report written to $path" -InformationAction Continue
        Get-Item -Path $path
    }
    catch {
        Write-Error -Message "Could not write ${path}: $($_.Exception.Message)"
        exit 1
    }
}
