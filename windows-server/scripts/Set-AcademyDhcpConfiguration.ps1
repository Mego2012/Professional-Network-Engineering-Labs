<#
.SYNOPSIS
    Applies DHCPv4 scopes, options, exclusions, reservations and failover from a configuration file.

.DESCRIPTION
    Reads a .json or .psd1 file (see config\dhcp-config.json) and, idempotently:
      1. Authorises the DHCP server in AD (optional) and sets server-level options 6/15.
      2. Creates each scope (or reports drift), sets option 3 (router), lease duration,
         exclusion ranges and reservations.
      3. Creates a failover relationship (load balance or hot standby) for all configured
         scopes, or adds missing scopes to an existing relationship.
    The failover shared secret is requested with Read-Host -AsSecureString and only converted
    for the single cmdlet call that requires it; it is never written to disk or logs.

.PARAMETER ConfigPath
    Path of the .json or .psd1 configuration.

.PARAMETER ComputerName
    DHCP server; overrides DhcpServer in the configuration.

.PARAMETER SharedSecret
    Optional failover shared secret (SecureString). Prompted when failover requires it.

.PARAMETER SkipFailover
    Do not configure failover even if enabled in the configuration.

.PARAMETER LogPath
    CSV log file.

.EXAMPLE
    .\Set-AcademyDhcpConfiguration.ps1 -ConfigPath .\config\dhcp-config.json -WhatIf

.EXAMPLE
    .\Set-AcademyDhcpConfiguration.ps1 -ConfigPath .\config\dhcp-config.json -ComputerName DC01 -SkipFailover

.NOTES
    Requires the DhcpServer module (RSAT-DHCP), DHCP Administrators rights and, for
    authorisation, Enterprise Admin (or delegated) rights.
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
    [securestring]$SharedSecret,

    [Parameter()]
    [switch]$SkipFailover,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$LogPath = (Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath 'logs') -ChildPath ('Set-AcademyDhcpConfiguration-{0:yyyyMMdd}.csv' -f (Get-Date)))
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop

try {
    Import-Module -Name DhcpServer -ErrorAction Stop
    $config = Import-AcademyConfiguration -Path $ConfigPath
}
catch {
    Write-Error -Message "Initialisation failed: $($_.Exception.Message)"
    exit 1
}

$server = if ($ComputerName) { $ComputerName } elseif ($config.DhcpServer) { [string]$config.DhcpServer } else { $env:COMPUTERNAME }
$results = [System.Collections.Generic.List[object]]::new()

function Add-Result {
    param([string]$Item, [string]$Action, [string]$Status, [string]$Detail = '')
    $results.Add([pscustomobject]@{ Server = $server; Item = $Item; Action = $Action; Status = $Status; Detail = $Detail })
    $level = switch ($Status) { 'Changed' { 'Change' } 'Error' { 'Error' } 'WhatIf' { 'WhatIf' } 'Drift' { 'Warning' } default { 'Info' } }
    Write-AcademyLog -Path $LogPath -Level $level -Target $Item -Message "$Action - $Status $Detail"
}

# --- Authorisation and server options -------------------------------------------
if ($config.AuthorizeInAD) {
    try {
        $authorised = Get-DhcpServerInDC -ErrorAction Stop | Where-Object -FilterScript { $_.DnsName -like "$server*" }
        if ($authorised) { Add-Result -Item $server -Action 'Authorize' -Status 'InDesiredState' }
        elseif ($PSCmdlet.ShouldProcess($server, 'Authorize DHCP server in AD')) {
            Add-DhcpServerInDC -DnsName $server -ErrorAction Stop
            Add-Result -Item $server -Action 'Authorize' -Status 'Changed'
        }
        else { Add-Result -Item $server -Action 'Authorize' -Status 'WhatIf' }
    }
    catch { Add-Result -Item $server -Action 'Authorize' -Status 'Error' -Detail $_.Exception.Message }
}

if ($config.ServerOptions) {
    try {
        $dns = @($config.ServerOptions.DnsServer)
        foreach ($ip in $dns) { if (-not (Test-AcademyIPv4Address -Address ([string]$ip))) { throw "Invalid DNS server $ip" } }
        if ($PSCmdlet.ShouldProcess($server, "Server options 6=$($dns -join ',') 15=$($config.ServerOptions.DnsDomain)")) {
            Set-DhcpServerv4OptionValue -ComputerName $server -DnsServer $dns -DnsDomain $config.ServerOptions.DnsDomain -Force -ErrorAction Stop
            Add-Result -Item 'ServerOptions' -Action 'Set' -Status 'Changed'
        }
        else { Add-Result -Item 'ServerOptions' -Action 'Set' -Status 'WhatIf' }
    }
    catch { Add-Result -Item 'ServerOptions' -Action 'Set' -Status 'Error' -Detail $_.Exception.Message }
}

# --- Scopes ------------------------------------------------------------------------
$scopeIds = [System.Collections.Generic.List[string]]::new()
foreach ($scope in @($config.Scopes)) {
    if ($null -eq $scope) { continue }
    $id = [string]$scope.ScopeId
    try {
        foreach ($addr in $id, $scope.StartRange, $scope.EndRange, $scope.SubnetMask, $scope.Router) {
            if (-not (Test-AcademyIPv4Address -Address ([string]$addr))) { throw "Invalid address '$addr' in scope $($scope.Name)" }
        }
        $scopeIds.Add($id)
        $lease = [timespan]::FromHours([double]$scope.LeaseDurationHours)
        $existing = Get-DhcpServerv4Scope -ComputerName $server -ScopeId $id -ErrorAction SilentlyContinue
        if ($existing) {
            $drift = @()
            if ($existing.StartRange.IPAddressToString -ne $scope.StartRange) { $drift += "StartRange $($existing.StartRange)" }
            if ($existing.EndRange.IPAddressToString -ne $scope.EndRange) { $drift += "EndRange $($existing.EndRange)" }
            if ($existing.LeaseDuration -ne $lease) {
                if ($PSCmdlet.ShouldProcess($id, "Set lease duration $lease")) {
                    Set-DhcpServerv4Scope -ComputerName $server -ScopeId $id -LeaseDuration $lease -ErrorAction Stop
                }
            }
            $status = if ($drift) { 'Drift' } else { 'InDesiredState' }
            Add-Result -Item $id -Action 'AddScope' -Status $status -Detail ($drift -join '; ')
        }
        elseif ($PSCmdlet.ShouldProcess("$id ($($scope.Name))", "Add scope $($scope.StartRange)-$($scope.EndRange)")) {
            Add-DhcpServerv4Scope -ComputerName $server -Name $scope.Name -StartRange $scope.StartRange -EndRange $scope.EndRange `
                -SubnetMask $scope.SubnetMask -LeaseDuration $lease -State Active -ErrorAction Stop
            Add-Result -Item $id -Action 'AddScope' -Status 'Changed' -Detail $scope.Name
        }
        else {
            Add-Result -Item $id -Action 'AddScope' -Status 'WhatIf' -Detail $scope.Name
            continue
        }

        if ($PSCmdlet.ShouldProcess($id, "Option 3 router $($scope.Router)")) {
            Set-DhcpServerv4OptionValue -ComputerName $server -ScopeId $id -Router $scope.Router -ErrorAction Stop
        }

        $currentExclusions = @(Get-DhcpServerv4ExclusionRange -ComputerName $server -ScopeId $id -ErrorAction SilentlyContinue)
        foreach ($ex in @($scope.Exclusions)) {
            if ($null -eq $ex) { continue }
            $present = $currentExclusions | Where-Object -FilterScript { $_.StartRange.IPAddressToString -eq $ex.StartRange -and $_.EndRange.IPAddressToString -eq $ex.EndRange }
            if (-not $present -and $PSCmdlet.ShouldProcess($id, "Add exclusion $($ex.StartRange)-$($ex.EndRange)")) {
                Add-DhcpServerv4ExclusionRange -ComputerName $server -ScopeId $id -StartRange $ex.StartRange -EndRange $ex.EndRange -ErrorAction Stop
                Add-Result -Item $id -Action 'AddExclusion' -Status 'Changed' -Detail "$($ex.StartRange)-$($ex.EndRange)"
            }
        }

        foreach ($res in @($scope.Reservations)) {
            if ($null -eq $res) { continue }
            $current = Get-DhcpServerv4Reservation -ComputerName $server -IPAddress $res.IPAddress -ErrorAction SilentlyContinue
            if ($current) {
                $status = if ($current.ClientId -eq $res.ClientId) { 'InDesiredState' } else { 'Drift' }
                Add-Result -Item $res.IPAddress -Action 'AddReservation' -Status $status -Detail "ClientId $($current.ClientId)"
                continue
            }
            if ($PSCmdlet.ShouldProcess($res.IPAddress, "Reserve for $($res.ClientId) ($($res.Name))")) {
                Add-DhcpServerv4Reservation -ComputerName $server -ScopeId $id -IPAddress $res.IPAddress -ClientId $res.ClientId `
                    -Name $res.Name -Description $res.Description -ErrorAction Stop
                Add-Result -Item $res.IPAddress -Action 'AddReservation' -Status 'Changed' -Detail $res.Name
            }
        }
    }
    catch { Add-Result -Item $id -Action 'AddScope' -Status 'Error' -Detail $_.Exception.Message }
}

# --- Failover -------------------------------------------------------------------------
$fo = $config.Failover
if ($fo -and $fo.Enabled -and -not $SkipFailover -and $scopeIds.Count -gt 0) {
    try {
        $relationship = Get-DhcpServerv4Failover -ComputerName $server -Name $fo.Name -ErrorAction SilentlyContinue
        if ($relationship) {
            $missing = @($scopeIds | Where-Object -FilterScript { @($relationship.ScopeId | ForEach-Object -Process { $_.IPAddressToString }) -notcontains $_ })
            if ($missing.Count -eq 0) { Add-Result -Item $fo.Name -Action 'Failover' -Status 'InDesiredState' }
            elseif ($PSCmdlet.ShouldProcess($fo.Name, "Add scopes $($missing -join ', ') to failover")) {
                Add-DhcpServerv4FailoverScope -ComputerName $server -Name $fo.Name -ScopeId $missing -ErrorAction Stop
                Add-Result -Item $fo.Name -Action 'Failover' -Status 'Changed' -Detail "Added $($missing -join ', ')"
            }
        }
        elseif ($PSCmdlet.ShouldProcess($fo.Name, "Create $($fo.Mode) failover with $($fo.PartnerServer)")) {
            $foParams = @{
                ComputerName        = $server
                Name                = $fo.Name
                PartnerServer       = $fo.PartnerServer
                ScopeId             = $scopeIds.ToArray()
                MaxClientLeadTime   = [timespan]::FromMinutes([double]$fo.MaxClientLeadTimeMinutes)
                AutoStateTransition = $true
                StateSwitchInterval = [timespan]::FromMinutes([double]$fo.StateSwitchIntervalMinutes)
                ErrorAction         = 'Stop'
            }
            if ($fo.Mode -eq 'HotStandby') { $foParams.ServerRole = 'Active'; $foParams.ReservePercent = 5 }
            else { $foParams.LoadBalancePercent = [int]$fo.LoadBalancePercent }
            if ($fo.UseSharedSecret) {
                if (-not $SharedSecret) { $SharedSecret = Read-Host -Prompt 'DHCP failover shared secret' -AsSecureString }
                # Add-DhcpServerv4Failover only accepts a string; convert in memory for this call only.
                $foParams.SharedSecret = [System.Net.NetworkCredential]::new('', $SharedSecret).Password
            }
            Add-DhcpServerv4Failover @foParams
            $foParams.Remove('SharedSecret')
            Add-Result -Item $fo.Name -Action 'Failover' -Status 'Changed' -Detail "$($fo.Mode) with $($fo.PartnerServer)"
        }
        else { Add-Result -Item $fo.Name -Action 'Failover' -Status 'WhatIf' }
    }
    catch { Add-Result -Item $fo.Name -Action 'Failover' -Status 'Error' -Detail $_.Exception.Message }
}

$results
