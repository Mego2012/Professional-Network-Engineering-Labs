<#
.SYNOPSIS
    Idempotently creates, updates and disables AD users from a CSV file and writes a report.

.DESCRIPTION
    Expected CSV columns (see sample-data\users.csv):
        SamAccountName, GivenName, Surname, Department, Title, OU, Groups, Action
    Action is Present (create or update) or Disabled (disable and optionally move).
    Groups is a semicolon-separated list of groups to ensure membership in.

    For every row the script validates the record, reads the existing account, decides the
    action (Create / Update / Disable / NoChange / Skip / Invalid) with Get-AcademyUserAction and
    applies it. Running the same file twice makes no further changes. New accounts receive the
    initial password supplied as SecureString (prompted once if not given) and must change it
    at first logon. A per-row result CSV and a CSV log are written.

.PARAMETER CsvPath
    Input CSV file.

.PARAMETER InitialPassword
    Initial password for newly created accounts (SecureString). Prompted if omitted and needed.

.PARAMETER DisabledOU
    Optional OU DN where disabled accounts are moved.

.PARAMETER UpnSuffix
    UPN suffix for new users.

.PARAMETER ReportPath
    Result CSV. Default: reports\Import-AcademyADUsers-<timestamp>.csv next to the script.

.PARAMETER LogPath
    CSV log. Default: logs\Import-AcademyADUsers-<date>.csv next to the script.

.PARAMETER Server
    Optional domain controller to target.

.EXAMPLE
    .\Import-AcademyADUsersFromCsv.ps1 -CsvPath .\sample-data\users.csv -WhatIf

.EXAMPLE
    $pw = Read-Host -Prompt 'Initial password for new users' -AsSecureString
    .\Import-AcademyADUsersFromCsv.ps1 -CsvPath .\sample-data\users.csv -InitialPassword $pw -DisabledOU 'OU=Disabled,OU=Staff,DC=corp,DC=example,DC=com'

.NOTES
    Requires the ActiveDirectory module and rights to create/modify users in the target OUs.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [ValidatePattern('\.csv$')]
    [string]$CsvPath,

    [Parameter()]
    [securestring]$InitialPassword,

    [Parameter()]
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$DisabledOU,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$UpnSuffix = 'corp.example.com',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ReportPath = (Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath 'reports') -ChildPath ('Import-AcademyADUsers-{0:yyyyMMdd-HHmmss}.csv' -f (Get-Date))),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$LogPath = (Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath 'logs') -ChildPath ('Import-AcademyADUsers-{0:yyyyMMdd}.csv' -f (Get-Date))),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$Server
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop

try {
    Import-Module -Name ActiveDirectory -ErrorAction Stop
}
catch {
    Write-Error -Message "ActiveDirectory module not available: $($_.Exception.Message)"
    exit 1
}

$adParams = @{}
if ($Server) { $adParams.Server = $Server }
$rows = @(Import-Csv -Path $CsvPath -Encoding UTF8)
$results = [System.Collections.Generic.List[object]]::new()
Write-AcademyLog -Path $LogPath -Message "Processing $($rows.Count) rows from $CsvPath" -Target $CsvPath

$lineNumber = 1
foreach ($row in $rows) {
    $lineNumber++
    $sam = [string]$row.SamAccountName
    $result = [ordered]@{ Line = $lineNumber; SamAccountName = $sam; Decision = $null; Applied = $false; Detail = '' }

    $problems = @(Test-AcademyUserRecord -Record $row)
    if ($problems.Count -gt 0) {
        $result.Decision = 'Invalid'
        $result.Detail = $problems -join '; '
        Write-AcademyLog -Path $LogPath -Level Error -Target $sam -Message "Line ${lineNumber}: $($result.Detail)"
        $results.Add([pscustomobject]$result)
        continue
    }

    try {
        $existing = Get-ADUser @adParams -Filter "SamAccountName -eq '$sam'" -Properties Department, Title, MemberOf -ErrorAction Stop
        $decision = Get-AcademyUserAction -Record $row -ExistingUser $existing
        $result.Decision = $decision
        $targetOU = if ($row.OU) { [string]$row.OU } else { $null }

        switch ($decision) {
            'Create' {
                if (-not $targetOU) { throw 'OU is required to create a user.' }
                if ($PSCmdlet.ShouldProcess($sam, "Create user in $targetOU")) {
                    if (-not $InitialPassword) {
                        $InitialPassword = Read-Host -Prompt 'Initial password for NEW accounts in this run' -AsSecureString
                    }
                    $displayName = "$($row.GivenName) $($row.Surname)"
                    $newUser = @{
                        Name = $displayName; DisplayName = $displayName; GivenName = $row.GivenName; Surname = $row.Surname
                        SamAccountName = $sam; UserPrincipalName = "$sam@$UpnSuffix"; Path = $targetOU
                        AccountPassword = $InitialPassword; Enabled = $true; ChangePasswordAtLogon = $true; ErrorAction = 'Stop'
                    }
                    if ($row.Department) { $newUser.Department = $row.Department }
                    if ($row.Title) { $newUser.Title = $row.Title }
                    New-ADUser @adParams @newUser
                    $result.Applied = $true
                }
            }
            'Update' {
                if ($PSCmdlet.ShouldProcess($sam, 'Update attributes / enable')) {
                    $set = @{ Identity = $existing.DistinguishedName; GivenName = $row.GivenName; Surname = $row.Surname; ErrorAction = 'Stop' }
                    if ($row.Department) { $set.Department = $row.Department }
                    if ($row.Title) { $set.Title = $row.Title }
                    Set-ADUser @adParams @set
                    if (-not $existing.Enabled) { Enable-ADAccount @adParams -Identity $existing.DistinguishedName -ErrorAction Stop }
                    $result.Applied = $true
                }
            }
            'Disable' {
                if ($PSCmdlet.ShouldProcess($sam, 'Disable account')) {
                    Disable-ADAccount @adParams -Identity $existing.DistinguishedName -ErrorAction Stop
                    Set-ADUser @adParams -Identity $existing.DistinguishedName -Description ("Disabled by import {0:yyyy-MM-dd}" -f (Get-Date)) -ErrorAction Stop
                    if ($DisabledOU) {
                        Move-ADObject @adParams -Identity $existing.DistinguishedName -TargetPath $DisabledOU -ErrorAction Stop
                    }
                    $result.Applied = $true
                }
            }
            default { }
        }

        # Move enabled users to the OU named in the CSV if they live elsewhere.
        if ($existing -and $decision -ne 'Disable' -and [string]$row.Action -eq 'Present' -and $targetOU) {
            $currentParent = ($existing.DistinguishedName -split ',', 2)[1]
            if ($currentParent -ne $targetOU -and $PSCmdlet.ShouldProcess($sam, "Move to $targetOU")) {
                Move-ADObject @adParams -Identity $existing.DistinguishedName -TargetPath $targetOU -ErrorAction Stop
                $result.Detail += "Moved to $targetOU. "
                $result.Applied = $true
            }
        }

        # Ensure group memberships (add only; removals are a separate, reviewed process).
        if ([string]$row.Action -eq 'Present' -and $row.Groups) {
            $currentGroups = @()
            if ($existing) {
                $currentGroups = @($existing.MemberOf | ForEach-Object -Process { (($_ -split ',', 2)[0]) -replace '^CN=', '' })
            }
            foreach ($g in ([string]$row.Groups -split ';' | ForEach-Object -Process { $_.Trim() } | Where-Object -FilterScript { $_ })) {
                if ($currentGroups -notcontains $g -and $PSCmdlet.ShouldProcess($sam, "Add to group $g")) {
                    Add-ADGroupMember @adParams -Identity $g -Members $sam -ErrorAction Stop
                    $result.Detail += "Added to $g. "
                    $result.Applied = $true
                }
            }
        }

        $level = if ($result.Applied) { 'Change' } elseif ($WhatIfPreference) { 'WhatIf' } else { 'Info' }
        Write-AcademyLog -Path $LogPath -Level $level -Target $sam -Message "Decision $decision. $($result.Detail)"
    }
    catch {
        $result.Decision = if ($result.Decision) { $result.Decision } else { 'Error' }
        $result.Detail += "ERROR: $($_.Exception.Message)"
        Write-AcademyLog -Path $LogPath -Level Error -Target $sam -Message $_.Exception.Message
    }
    $results.Add([pscustomobject]$result)
}

$reportFolder = Split-Path -Path $ReportPath -Parent
if (-not (Test-Path -Path $reportFolder)) { New-Item -Path $reportFolder -ItemType Directory -Force -WhatIf:$false | Out-Null }
$results | Export-Csv -Path $ReportPath -NoTypeInformation -Encoding UTF8 -WhatIf:$false
Write-AcademyLog -Path $LogPath -Message "Report written to $ReportPath" -Target $CsvPath

$results | Group-Object -Property Decision | Select-Object -Property Name, Count
$results
