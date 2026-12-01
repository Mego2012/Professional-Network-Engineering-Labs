<#
.SYNOPSIS
    Shared helper functions for the academy Windows Server script library.

.DESCRIPTION
    Pure helper functions (no Active Directory, DNS or DHCP calls) so they can be unit-tested
    with Pester on any platform: logging, configuration loading, validation, password
    generation, threshold evaluation and HTML report rendering.
#>

Set-StrictMode -Version Latest

function Write-AcademyLog {
    <#
    .SYNOPSIS
        Appends one structured row to a CSV log file and mirrors it to the verbose stream.
    .EXAMPLE
        Write-AcademyLog -Path C:\Logs\run.csv -Message 'Created user jdoe' -Level Info -Target jdoe
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [Parameter()]
        [ValidateSet('Info', 'Warning', 'Error', 'Change', 'WhatIf')]
        [string]$Level = 'Info',

        [Parameter()]
        [string]$Target = ''
    )
    $row = [pscustomobject]@{
        Timestamp = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        Level     = $Level
        Target    = $Target
        Message   = $Message
        User      = [Environment]::UserName
    }
    $folder = Split-Path -Path $Path -Parent
    if ($folder -and -not (Test-Path -Path $folder)) {
        New-Item -Path $folder -ItemType Directory -Force -WhatIf:$false | Out-Null
    }
    $row | Export-Csv -Path $Path -Append -NoTypeInformation -Encoding UTF8 -WhatIf:$false
    Write-Verbose -Message "[$Level] $Target $Message"
}

function Import-AcademyConfiguration {
    <#
    .SYNOPSIS
        Loads a .psd1 or .json configuration file and returns it as an object.
    .DESCRIPTION
        .psd1 files are read with Import-PowerShellDataFile (data only, no code execution).
        .json files are read with ConvertFrom-Json. Both results support dot-notation access.
    .EXAMPLE
        $cfg = Import-AcademyConfiguration -Path .\config\dns-config.psd1
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
        [string]$Path
    )
    switch ([System.IO.Path]::GetExtension($Path).ToLowerInvariant()) {
        '.psd1' { return Import-PowerShellDataFile -Path $Path }
        '.json' { return (Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json) }
        default { throw "Unsupported configuration format: $Path (use .psd1 or .json)" }
    }
}

function Test-AcademySamAccountName {
    <#
    .SYNOPSIS
        Returns $true when a string is a valid pre-Windows 2000 logon name (sAMAccountName).
    .DESCRIPTION
        1-20 characters, not only dots/spaces, none of the characters " / \ [ ] : ; | = , + * ? < > @
    .EXAMPLE
        Test-AcademySamAccountName -Name 'jdoe'
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Name
    )
    if ($Name.Length -lt 1 -or $Name.Length -gt 20) { return $false }
    if ($Name -match '["/\\\[\]:;|=,+*?<>@]') { return $false }
    if ($Name -match '^[. ]+$') { return $false }
    if ($Name.EndsWith('.')) { return $false }
    return $true
}

function Test-AcademyIPv4Address {
    <#
    .SYNOPSIS
        Returns $true for a dotted-quad IPv4 address.
    .EXAMPLE
        Test-AcademyIPv4Address -Address 10.0.100.10
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Address
    )
    $parsed = $null
    return ($Address -match '^(\d{1,3}\.){3}\d{1,3}$') -and [System.Net.IPAddress]::TryParse($Address, [ref]$parsed)
}

function Test-AcademyUserRecord {
    <#
    .SYNOPSIS
        Validates one user row from a bulk CSV and returns a list of problems (empty = valid).
    .EXAMPLE
        Import-Csv .\sample-data\users.csv | ForEach-Object { Test-AcademyUserRecord -Record $_ }
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [psobject]$Record
    )
    $problems = [System.Collections.Generic.List[string]]::new()
    foreach ($field in 'SamAccountName', 'GivenName', 'Surname', 'Action') {
        $prop = $Record.PSObject.Properties[$field]
        if ($null -eq $prop -or [string]::IsNullOrWhiteSpace([string]$prop.Value)) {
            $problems.Add("Missing required field '$field'")
        }
    }
    $sam = $Record.PSObject.Properties['SamAccountName']
    if ($sam -and -not [string]::IsNullOrWhiteSpace([string]$sam.Value) -and -not (Test-AcademySamAccountName -Name ([string]$sam.Value))) {
        $problems.Add("Invalid SamAccountName '$($sam.Value)'")
    }
    $action = $Record.PSObject.Properties['Action']
    if ($action -and -not [string]::IsNullOrWhiteSpace([string]$action.Value) -and @('Present', 'Disabled') -notcontains [string]$action.Value) {
        $problems.Add("Action must be Present or Disabled, got '$($action.Value)'")
    }
    $ou = $Record.PSObject.Properties['OU']
    if ($ou -and -not [string]::IsNullOrWhiteSpace([string]$ou.Value) -and [string]$ou.Value -notmatch '^OU=.+,DC=.+$') {
        $problems.Add("OU must be a distinguished name, got '$($ou.Value)'")
    }
    return , $problems.ToArray()
}

function Get-AcademyUserAction {
    <#
    .SYNOPSIS
        Decides what a bulk import must do for one record given the existing AD user (or $null).
    .DESCRIPTION
        Returns Create, Update, Disable, NoChange or Skip. Comparison covers the attributes the
        import manages (GivenName, Surname, Department, Title, Enabled).
    .EXAMPLE
        Get-AcademyUserAction -Record $row -ExistingUser $null
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [psobject]$Record,

        [Parameter()]
        [AllowNull()]
        [psobject]$ExistingUser
    )
    $wantDisabled = ([string]$Record.Action -eq 'Disabled')
    if ($null -eq $ExistingUser) {
        if ($wantDisabled) { return 'Skip' }
        return 'Create'
    }
    if ($wantDisabled) {
        if ($ExistingUser.Enabled) { return 'Disable' }
        return 'NoChange'
    }
    foreach ($attr in 'GivenName', 'Surname', 'Department', 'Title') {
        $wanted = $Record.PSObject.Properties[$attr]
        $current = $ExistingUser.PSObject.Properties[$attr]
        $wantedValue = if ($wanted) { [string]$wanted.Value } else { '' }
        $currentValue = if ($current) { [string]$current.Value } else { '' }
        if ($wantedValue -and $wantedValue -cne $currentValue) { return 'Update' }
    }
    if (-not $ExistingUser.Enabled) { return 'Update' }
    return 'NoChange'
}

function Get-AcademyGeneratedPassword {
    <#
    .SYNOPSIS
        Generates a random password as a character array using a cryptographic RNG.
    .DESCRIPTION
        Guarantees at least one upper-case letter, lower-case letter, digit and symbol, excludes
        ambiguous characters (0 O 1 l I) and uses rejection sampling to avoid modulo bias.
        Returns [char[]] so the caller can build a SecureString without a plaintext literal.
    .EXAMPLE
        $chars = Get-AcademyGeneratedPassword -Length 16
    #>
    [CmdletBinding()]
    [OutputType([char[]])]
    param(
        [Parameter()]
        [ValidateRange(12, 128)]
        [int]$Length = 16
    )
    $sets = @(
        'ABCDEFGHJKLMNPQRSTUVWXYZ',
        'abcdefghijkmnopqrstuvwxyz',
        '23456789',
        '!#%+-=?@^_'
    )
    $all = -join $sets
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $buffer = [byte[]]::new(1)
        # Unbiased random index in [0, Max) using rejection sampling (Max <= 128).
        $nextIndex = {
            param([int]$Max)
            $limit = 256 - (256 % $Max)
            do { $rng.GetBytes($buffer) } while ($buffer[0] -ge $limit)
            [int]($buffer[0] % $Max)
        }
        $chars = [System.Collections.Generic.List[char]]::new()
        foreach ($set in $sets) { $chars.Add($set[(& $nextIndex $set.Length)]) }
        while ($chars.Count -lt $Length) { $chars.Add($all[(& $nextIndex $all.Length)]) }
        # Fisher-Yates shuffle so the guaranteed classes are not always first.
        for ($i = $chars.Count - 1; $i -gt 0; $i--) {
            $j = & $nextIndex ($i + 1)
            $tmp = $chars[$i]; $chars[$i] = $chars[$j]; $chars[$j] = $tmp
        }
        return , $chars.ToArray()
    }
    finally {
        $rng.Dispose()
    }
}

function ConvertTo-AcademySecureString {
    <#
    .SYNOPSIS
        Converts a character array into a read-only SecureString without a plaintext literal.
    .EXAMPLE
        $secure = ConvertTo-AcademySecureString -Character (Get-AcademyGeneratedPassword)
    #>
    [CmdletBinding()]
    [OutputType([securestring])]
    param(
        [Parameter(Mandatory)]
        [char[]]$Character
    )
    $secure = [System.Security.SecureString]::new()
    foreach ($c in $Character) { $secure.AppendChar($c) }
    $secure.MakeReadOnly()
    return $secure
}

function Get-AcademyThresholdStatus {
    <#
    .SYNOPSIS
        Maps a numeric value to OK, Warning or Critical.
    .DESCRIPTION
        By default higher values are worse (CPU %, memory %). Use -LowerIsWorse for values such
        as free disk percent.
    .EXAMPLE
        Get-AcademyThresholdStatus -Value 92 -Warning 80 -Critical 90
    .EXAMPLE
        Get-AcademyThresholdStatus -Value 8 -Warning 20 -Critical 10 -LowerIsWorse
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [double]$Value,

        [Parameter(Mandatory)]
        [double]$Warning,

        [Parameter(Mandatory)]
        [double]$Critical,

        [Parameter()]
        [switch]$LowerIsWorse
    )
    if ($LowerIsWorse) {
        if ($Critical -gt $Warning) { throw 'With -LowerIsWorse, Critical must be <= Warning.' }
        if ($Value -le $Critical) { return 'Critical' }
        if ($Value -le $Warning) { return 'Warning' }
        return 'OK'
    }
    if ($Critical -lt $Warning) { throw 'Critical must be >= Warning.' }
    if ($Value -ge $Critical) { return 'Critical' }
    if ($Value -ge $Warning) { return 'Warning' }
    return 'OK'
}

function Get-AcademyBackupAgeStatus {
    <#
    .SYNOPSIS
        Evaluates the age of the last successful backup against warning/critical hours.
    .EXAMPLE
        Get-AcademyBackupAgeStatus -LastSuccess (Get-Date).AddHours(-30) -WarningHours 26 -CriticalHours 50
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [AllowNull()]
        [Nullable[datetime]]$LastSuccess,

        [Parameter(Mandatory)]
        [ValidateRange(1, 8760)]
        [int]$WarningHours,

        [Parameter(Mandatory)]
        [ValidateRange(1, 8760)]
        [int]$CriticalHours
    )
    if ($null -eq $LastSuccess -or [datetime]$LastSuccess -le [datetime]'1900-01-01') {
        return [pscustomobject]@{ AgeHours = $null; Status = 'Critical'; Reason = 'No successful backup recorded' }
    }
    $age = [math]::Round(((Get-Date) - [datetime]$LastSuccess).TotalHours, 1)
    $status = Get-AcademyThresholdStatus -Value $age -Warning $WarningHours -Critical $CriticalHours
    return [pscustomobject]@{ AgeHours = $age; Status = $status; Reason = "Last success $age hours ago" }
}

function Test-AcademyPendingReboot {
    <#
    .SYNOPSIS
        Returns $true when Windows reports a pending reboot (CBS, Windows Update or file rename).
    .DESCRIPTION
        Self-contained so it can be sent to remote computers with
        Invoke-Command -ScriptBlock ${function:Test-AcademyPendingReboot}.
    .EXAMPLE
        Test-AcademyPendingReboot
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    )
    foreach ($key in $keys) {
        if (Test-Path -Path $key) { return $true }
    }
    $session = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name 'PendingFileRenameOperations' -ErrorAction SilentlyContinue
    if ($session -and $session.PSObject.Properties['PendingFileRenameOperations'] -and $session.PendingFileRenameOperations) {
        return $true
    }
    return $false
}

function ConvertTo-AcademyHtmlReport {
    <#
    .SYNOPSIS
        Renders titled sections of objects into one self-contained HTML document.
    .DESCRIPTION
        Each section is a hashtable with Heading (string) and Data (objects). Cells whose text is
        exactly OK, Warning or Critical are colour-coded through CSS classes.
    .EXAMPLE
        ConvertTo-AcademyHtmlReport -Title 'Health' -Section @(@{ Heading = 'Disks'; Data = $disks })
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Title,

        [Parameter(Mandatory)]
        [hashtable[]]$Section
    )
    $css = @'
<style>
body { font-family: Segoe UI, Arial, sans-serif; margin: 24px; color: #1b1b1b; }
h1 { font-size: 22px; } h2 { font-size: 17px; margin-top: 28px; border-bottom: 1px solid #ccc; }
table { border-collapse: collapse; font-size: 13px; margin-top: 8px; }
th, td { border: 1px solid #c8c8c8; padding: 4px 8px; text-align: left; }
th { background: #eef1f5; }
td.ok { background: #e3f4e5; } td.warning { background: #fff4ce; } td.critical { background: #fde7e9; font-weight: 600; }
.meta { color: #555; font-size: 12px; }
</style>
'@
    $body = [System.Text.StringBuilder]::new()
    $encodedTitle = [System.Net.WebUtility]::HtmlEncode($Title)
    [void]$body.AppendLine("<h1>$encodedTitle</h1>")
    [void]$body.AppendLine("<p class=`"meta`">Generated $(Get-Date -Format 'yyyy-MM-dd HH:mm') by $([Environment]::UserName) on $([Environment]::MachineName)</p>")
    foreach ($s in $Section) {
        [void]$body.AppendLine("<h2>$([System.Net.WebUtility]::HtmlEncode([string]$s.Heading))</h2>")
        if ($null -eq $s.Data -or @($s.Data).Count -eq 0) {
            [void]$body.AppendLine('<p>No data.</p>')
            continue
        }
        $fragment = (@($s.Data) | ConvertTo-Html -Fragment) -join "`n"
        $fragment = $fragment -replace '<td>OK</td>', '<td class="ok">OK</td>'
        $fragment = $fragment -replace '<td>Warning</td>', '<td class="warning">Warning</td>'
        $fragment = $fragment -replace '<td>Critical</td>', '<td class="critical">Critical</td>'
        [void]$body.AppendLine($fragment)
    }
    return "<!DOCTYPE html>`n<html lang=`"en`"><head><meta charset=`"utf-8`"><title>$encodedTitle</title>$css</head><body>`n$($body.ToString())</body></html>"
}

Export-ModuleMember -Function Write-AcademyLog, Import-AcademyConfiguration, Test-AcademySamAccountName,
    Test-AcademyIPv4Address, Test-AcademyUserRecord, Get-AcademyUserAction, Get-AcademyGeneratedPassword,
    ConvertTo-AcademySecureString, Get-AcademyThresholdStatus, Get-AcademyBackupAgeStatus,
    Test-AcademyPendingReboot, ConvertTo-AcademyHtmlReport
