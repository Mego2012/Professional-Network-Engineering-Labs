<#
.SYNOPSIS
    Applies DNS zones, records, forwarders and scavenging from a .psd1 or .json configuration.

.DESCRIPTION
    Desired-state style and idempotent: every item is read first and only created or changed
    when it differs from the configuration. Supported sections (see config\dns-config.psd1):
        DnsServer, Forwarders, PrimaryZones, ReverseZones, ConditionalForwarders,
        ARecords, CNameRecords, Scavenging
    Existing records with a different value are reported, and only replaced with -Force.
    Every decision is written to a CSV log and returned as an object.

.PARAMETER ConfigPath
    Path of the .psd1 or .json configuration.

.PARAMETER ComputerName
    DNS server to configure. Overrides DnsServer in the configuration.

.PARAMETER Force
    Replace A/CNAME records whose current data differs from the configuration.

.PARAMETER LogPath
    CSV log file.

.EXAMPLE
    .\Set-AcademyDnsConfiguration.ps1 -ConfigPath .\config\dns-config.psd1 -WhatIf

.EXAMPLE
    .\Set-AcademyDnsConfiguration.ps1 -ConfigPath .\config\dns-config.psd1 -ComputerName DC02 -Verbose

.NOTES
    Requires the DnsServer module (RSAT-DNS-Server) and DnsAdmins/Domain Admins rights.
    AD-integrated zones need the target server to be a domain controller.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [ValidatePattern('\.(psd1|json)$')]
    [string]$ConfigPath,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName,

    [Parameter()]
    [switch]$Force,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$LogPath = (Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath 'logs') -ChildPath ('Set-AcademyDnsConfiguration-{0:yyyyMMdd}.csv' -f (Get-Date)))
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop

try {
    Import-Module -Name DnsServer -ErrorAction Stop
    $config = Import-AcademyConfiguration -Path $ConfigPath
}
catch {
    Write-Error -Message "Initialisation failed: $($_.Exception.Message)"
    exit 1
}

$server = if ($ComputerName) { $ComputerName } elseif ($config.DnsServer) { [string]$config.DnsServer } else { $env:COMPUTERNAME }
$results = [System.Collections.Generic.List[object]]::new()

function Add-Result {
    param([string]$Item, [string]$Action, [string]$Status, [string]$Detail = '')
    $results.Add([pscustomobject]@{ Server = $server; Item = $Item; Action = $Action; Status = $Status; Detail = $Detail })
    $level = switch ($Status) { 'Changed' { 'Change' } 'Error' { 'Error' } 'WhatIf' { 'WhatIf' } 'Drift' { 'Warning' } default { 'Info' } }
    Write-AcademyLog -Path $LogPath -Level $level -Target $Item -Message "$Action - $Status $Detail"
}

# --- Forwarders -------------------------------------------------------------
if ($config.Forwarders) {
    try {
        $wanted = @($config.Forwarders | ForEach-Object -Process { [string]$_ })
        foreach ($ip in $wanted) { if (-not (Test-AcademyIPv4Address -Address $ip)) { throw "Invalid forwarder address $ip" } }
        $current = @((Get-DnsServerForwarder -ComputerName $server -ErrorAction Stop).IPAddress | ForEach-Object -Process { $_.IPAddressToString })
        if (Compare-Object -ReferenceObject $wanted -DifferenceObject $current) {
            if ($PSCmdlet.ShouldProcess($server, "Set forwarders $($wanted -join ', ')")) {
                Set-DnsServerForwarder -ComputerName $server -IPAddress $wanted -ErrorAction Stop
                Add-Result -Item 'Forwarders' -Action 'Set' -Status 'Changed' -Detail ($wanted -join ', ')
            }
            else { Add-Result -Item 'Forwarders' -Action 'Set' -Status 'WhatIf' -Detail ($wanted -join ', ') }
        }
        else { Add-Result -Item 'Forwarders' -Action 'Set' -Status 'InDesiredState' }
    }
    catch { Add-Result -Item 'Forwarders' -Action 'Set' -Status 'Error' -Detail $_.Exception.Message }
}

# --- Forward and reverse primary zones -------------------------------------------
foreach ($zone in @($config.PrimaryZones) + @($config.ReverseZones)) {
    if ($null -eq $zone) { continue }
    $isReverse = [bool]$zone.NetworkId
    $label = if ($isReverse) { [string]$zone.NetworkId } else { [string]$zone.Name }
    try {
        $zoneName = $label
        if ($isReverse) {
            $octets = ($label -split '/')[0].Split('.')
            $zoneName = '{0}.{1}.{2}.in-addr.arpa' -f $octets[2], $octets[1], $octets[0]
        }
        if (Get-DnsServerZone -ComputerName $server -Name $zoneName -ErrorAction SilentlyContinue) {
            Add-Result -Item $zoneName -Action 'AddZone' -Status 'InDesiredState'
            continue
        }
        if ($PSCmdlet.ShouldProcess("$zoneName on $server", 'Add AD-integrated primary zone')) {
            $zoneParams = @{ ComputerName = $server; ReplicationScope = $zone.ReplicationScope; DynamicUpdate = $zone.DynamicUpdate; ErrorAction = 'Stop' }
            if ($isReverse) { $zoneParams.NetworkId = $label } else { $zoneParams.Name = $label }
            Add-DnsServerPrimaryZone @zoneParams
            Add-Result -Item $zoneName -Action 'AddZone' -Status 'Changed' -Detail "Scope $($zone.ReplicationScope)"
        }
        else { Add-Result -Item $zoneName -Action 'AddZone' -Status 'WhatIf' }
    }
    catch { Add-Result -Item $label -Action 'AddZone' -Status 'Error' -Detail $_.Exception.Message }
}

# --- Conditional forwarders ---------------------------------------------------------
foreach ($cf in @($config.ConditionalForwarders)) {
    if ($null -eq $cf) { continue }
    try {
        if (Get-DnsServerZone -ComputerName $server -Name $cf.Name -ErrorAction SilentlyContinue) {
            Add-Result -Item $cf.Name -Action 'AddConditionalForwarder' -Status 'InDesiredState'
            continue
        }
        if ($PSCmdlet.ShouldProcess($cf.Name, "Add conditional forwarder to $($cf.MasterServers -join ', ')")) {
            Add-DnsServerConditionalForwarderZone -ComputerName $server -Name $cf.Name -MasterServers @($cf.MasterServers) `
                -ReplicationScope $cf.ReplicationScope -ErrorAction Stop
            Add-Result -Item $cf.Name -Action 'AddConditionalForwarder' -Status 'Changed'
        }
        else { Add-Result -Item $cf.Name -Action 'AddConditionalForwarder' -Status 'WhatIf' }
    }
    catch { Add-Result -Item $cf.Name -Action 'AddConditionalForwarder' -Status 'Error' -Detail $_.Exception.Message }
}

# --- A records ----------------------------------------------------------------------
foreach ($rec in @($config.ARecords)) {
    if ($null -eq $rec) { continue }
    $fqdn = "$($rec.Name).$($rec.Zone)"
    try {
        if (-not (Test-AcademyIPv4Address -Address ([string]$rec.IPv4Address))) { throw "Invalid IPv4 address $($rec.IPv4Address)" }
        $existing = Get-DnsServerResourceRecord -ComputerName $server -ZoneName $rec.Zone -Name $rec.Name -RRType A -ErrorAction SilentlyContinue
        if ($existing) {
            $currentIps = @($existing | ForEach-Object -Process { $_.RecordData.IPv4Address.IPAddressToString })
            if ($currentIps -contains [string]$rec.IPv4Address) {
                Add-Result -Item $fqdn -Action 'AddA' -Status 'InDesiredState'
                continue
            }
            if (-not $Force) {
                Add-Result -Item $fqdn -Action 'AddA' -Status 'Drift' -Detail "Current $($currentIps -join ', '); use -Force to replace"
                continue
            }
            if ($PSCmdlet.ShouldProcess($fqdn, "Replace A record $($currentIps -join ', ') with $($rec.IPv4Address)")) {
                $existing | Remove-DnsServerResourceRecord -ComputerName $server -ZoneName $rec.Zone -Force -ErrorAction Stop
            }
        }
        if ($PSCmdlet.ShouldProcess($fqdn, "Add A $($rec.IPv4Address)")) {
            $aParams = @{ ComputerName = $server; ZoneName = $rec.Zone; Name = $rec.Name; IPv4Address = $rec.IPv4Address; ErrorAction = 'Stop' }
            if ($rec.CreatePtr) { $aParams.CreatePtr = $true }
            Add-DnsServerResourceRecordA @aParams
            Add-Result -Item $fqdn -Action 'AddA' -Status 'Changed' -Detail $rec.IPv4Address
        }
        else { Add-Result -Item $fqdn -Action 'AddA' -Status 'WhatIf' -Detail $rec.IPv4Address }
    }
    catch { Add-Result -Item $fqdn -Action 'AddA' -Status 'Error' -Detail $_.Exception.Message }
}

# --- CNAME records ------------------------------------------------------------------
foreach ($rec in @($config.CNameRecords)) {
    if ($null -eq $rec) { continue }
    $fqdn = "$($rec.Name).$($rec.Zone)"
    $alias = ([string]$rec.HostNameAlias).TrimEnd('.')
    try {
        $existing = Get-DnsServerResourceRecord -ComputerName $server -ZoneName $rec.Zone -Name $rec.Name -RRType CName -ErrorAction SilentlyContinue
        if ($existing) {
            $current = ([string]$existing[0].RecordData.HostNameAlias).TrimEnd('.')
            if ($current -eq $alias) {
                Add-Result -Item $fqdn -Action 'AddCName' -Status 'InDesiredState'
                continue
            }
            if (-not $Force) {
                Add-Result -Item $fqdn -Action 'AddCName' -Status 'Drift' -Detail "Current $current; use -Force to replace"
                continue
            }
            if ($PSCmdlet.ShouldProcess($fqdn, "Replace CNAME $current")) {
                $existing | Remove-DnsServerResourceRecord -ComputerName $server -ZoneName $rec.Zone -Force -ErrorAction Stop
            }
        }
        if ($PSCmdlet.ShouldProcess($fqdn, "Add CNAME -> $alias")) {
            Add-DnsServerResourceRecordCName -ComputerName $server -ZoneName $rec.Zone -Name $rec.Name -HostNameAlias $alias -ErrorAction Stop
            Add-Result -Item $fqdn -Action 'AddCName' -Status 'Changed' -Detail $alias
        }
        else { Add-Result -Item $fqdn -Action 'AddCName' -Status 'WhatIf' -Detail $alias }
    }
    catch { Add-Result -Item $fqdn -Action 'AddCName' -Status 'Error' -Detail $_.Exception.Message }
}

# --- Scavenging -------------------------------------------------------------------
if ($config.Scavenging -and $config.Scavenging.Enabled) {
    try {
        $s = $config.Scavenging
        if ($PSCmdlet.ShouldProcess($server, "Enable scavenging ($($s.NoRefreshDays)d/$($s.RefreshDays)d, every $($s.ScavengingIntervalDays)d)")) {
            Set-DnsServerScavenging -ComputerName $server -ScavengingState $true -ApplyOnAllZones `
                -NoRefreshInterval ([timespan]::FromDays($s.NoRefreshDays)) -RefreshInterval ([timespan]::FromDays($s.RefreshDays)) `
                -ScavengingInterval ([timespan]::FromDays($s.ScavengingIntervalDays)) -ErrorAction Stop
            Add-Result -Item 'Scavenging' -Action 'Set' -Status 'Changed'
        }
        else { Add-Result -Item 'Scavenging' -Action 'Set' -Status 'WhatIf' }
    }
    catch { Add-Result -Item 'Scavenging' -Action 'Set' -Status 'Error' -Detail $_.Exception.Message }
}

$results
