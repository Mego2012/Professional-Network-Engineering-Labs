<#
.SYNOPSIS
    Creates groups and manages memberships from a CSV file or parameters, following AGDLP.

.DESCRIPTION
    AGDLP: Accounts go into Global groups (GG-*), Global groups go into Domain Local groups
    (DL-*), and permissions are granted to Domain Local groups only.

    CSV columns (see sample-data\group-membership.csv):
        Group, GroupScope, GroupOU, Description, Member
    One row per (group, member). Missing groups are created with the given scope and OU.

    -Mode Add (default) only adds missing members. -Mode Sync also removes members that are not
    listed for that group in the input (ConfirmImpact High; review with -WhatIf first).

    AGDLP checks (warnings, never blocking unless -EnforceAgdlp):
      - users or computers added directly to a Domain Local group,
      - Domain Local groups nested into Global groups,
      - group names that do not match the GG-/DL-/UG- prefix of their scope.

.PARAMETER CsvPath
    Input CSV (parameter set Csv).

.PARAMETER Group
    Group name (parameter set Direct).

.PARAMETER Member
    Members to add (parameter set Direct).

.PARAMETER GroupScope
    Scope used when the group must be created (parameter set Direct).

.PARAMETER GroupOU
    OU DN used when the group must be created (parameter set Direct).

.PARAMETER Mode
    Add or Sync.

.PARAMETER EnforceAgdlp
    Skip changes that violate AGDLP instead of only warning.

.PARAMETER LogPath
    CSV log file.

.PARAMETER Server
    Optional domain controller.

.EXAMPLE
    .\Set-AcademyADGroupMembership.ps1 -CsvPath .\sample-data\group-membership.csv -WhatIf

.EXAMPLE
    .\Set-AcademyADGroupMembership.ps1 -Group GG-Sales -Member asmith, bjones -GroupScope Global -GroupOU 'OU=Groups,DC=corp,DC=example,DC=com'

.EXAMPLE
    .\Set-AcademyADGroupMembership.ps1 -CsvPath .\sample-data\group-membership.csv -Mode Sync -EnforceAgdlp -WhatIf

.NOTES
    Requires the ActiveDirectory module and rights to manage the groups.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', DefaultParameterSetName = 'Csv')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Csv')]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [ValidatePattern('\.csv$')]
    [string]$CsvPath,

    [Parameter(Mandatory, ParameterSetName = 'Direct')]
    [ValidatePattern('^[A-Za-z0-9 _.-]{1,64}$')]
    [string]$Group,

    [Parameter(Mandatory, ParameterSetName = 'Direct')]
    [ValidateNotNullOrEmpty()]
    [string[]]$Member,

    [Parameter(ParameterSetName = 'Direct')]
    [ValidateSet('Global', 'DomainLocal', 'Universal')]
    [string]$GroupScope = 'Global',

    [Parameter(ParameterSetName = 'Direct')]
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$GroupOU,

    [Parameter()]
    [ValidateSet('Add', 'Sync')]
    [string]$Mode = 'Add',

    [Parameter()]
    [switch]$EnforceAgdlp,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$LogPath = (Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath 'logs') -ChildPath ('Set-AcademyADGroupMembership-{0:yyyyMMdd}.csv' -f (Get-Date))),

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
$prefix = @{ Global = 'GG-'; DomainLocal = 'DL-'; Universal = 'UG-' }

if ($PSCmdlet.ParameterSetName -eq 'Csv') {
    $entries = @(Import-Csv -Path $CsvPath -Encoding UTF8)
}
else {
    $entries = foreach ($m in $Member) {
        [pscustomobject]@{ Group = $Group; GroupScope = $GroupScope; GroupOU = $GroupOU; Description = ''; Member = $m }
    }
}

$results = [System.Collections.Generic.List[object]]::new()

foreach ($groupEntries in ($entries | Group-Object -Property Group)) {
    $name = $groupEntries.Name
    $first = $groupEntries.Group[0]
    $scope = if ($first.GroupScope) { [string]$first.GroupScope } else { 'Global' }
    try {
        $adGroup = Get-ADGroup @adParams -Filter "Name -eq '$name'" -ErrorAction Stop
        if (-not $adGroup) {
            if (-not $first.GroupOU) { throw "Group $name does not exist and no GroupOU was given." }
            if ($PSCmdlet.ShouldProcess($name, "Create $scope security group in $($first.GroupOU)")) {
                $adGroup = New-ADGroup @adParams -Name $name -SamAccountName $name -GroupScope $scope -GroupCategory Security `
                    -Path $first.GroupOU -Description ([string]$first.Description) -PassThru -ErrorAction Stop
                Write-AcademyLog -Path $LogPath -Level Change -Target $name -Message "Created $scope group"
            }
            else {
                $results.Add([pscustomobject]@{ Group = $name; Member = '*'; Action = 'CreateGroup'; Status = 'WhatIf' })
                continue
            }
        }
        $scope = [string]$adGroup.GroupScope
        if (-not $name.StartsWith($prefix[$scope])) {
            Write-Warning -Message "AGDLP naming: $scope group '$name' should start with '$($prefix[$scope])'."
        }

        $currentMembers = @(Get-ADGroupMember @adParams -Identity $adGroup -ErrorAction Stop)
        $currentNames = @($currentMembers | ForEach-Object -Process { $_.SamAccountName })
        $wanted = @($groupEntries.Group | ForEach-Object -Process { ([string]$_.Member).Trim() } | Where-Object -FilterScript { $_ })

        foreach ($m in $wanted) {
            if ($currentNames -contains $m -or $currentNames -contains "$m`$") {
                $results.Add([pscustomobject]@{ Group = $name; Member = $m; Action = 'None'; Status = 'AlreadyMember' })
                continue
            }
            $obj = Get-ADObject @adParams -Filter "sAMAccountName -eq '$m' -or sAMAccountName -eq '$m`$'" -Properties groupType, objectClass -ErrorAction Stop |
                Select-Object -First 1
            if (-not $obj) {
                $results.Add([pscustomobject]@{ Group = $name; Member = $m; Action = 'Add'; Status = 'MemberNotFound' })
                Write-AcademyLog -Path $LogPath -Level Error -Target $name -Message "Member $m not found"
                continue
            }
            $violation = $null
            if ($scope -eq 'DomainLocal' -and $obj.objectClass -in @('user', 'computer')) {
                $violation = "AGDLP: account $m added directly to Domain Local group $name (use a Global group)."
            }
            elseif ($scope -eq 'Global' -and $obj.objectClass -eq 'group' -and (([int]$obj.groupType -band 4) -ne 0)) {
                $violation = "AGDLP: Domain Local group $m cannot be nested in Global group $name."
            }
            if ($violation) {
                Write-Warning -Message $violation
                if ($EnforceAgdlp) {
                    $results.Add([pscustomobject]@{ Group = $name; Member = $m; Action = 'Add'; Status = 'BlockedByAgdlp' })
                    Write-AcademyLog -Path $LogPath -Level Warning -Target $name -Message $violation
                    continue
                }
            }
            if ($PSCmdlet.ShouldProcess($name, "Add member $m")) {
                Add-ADGroupMember @adParams -Identity $adGroup -Members $obj.DistinguishedName -ErrorAction Stop
                Write-AcademyLog -Path $LogPath -Level Change -Target $name -Message "Added $m"
                $results.Add([pscustomobject]@{ Group = $name; Member = $m; Action = 'Add'; Status = 'Done' })
            }
            else {
                $results.Add([pscustomobject]@{ Group = $name; Member = $m; Action = 'Add'; Status = 'WhatIf' })
            }
        }

        if ($Mode -eq 'Sync') {
            foreach ($existingMember in $currentMembers) {
                $sam = ([string]$existingMember.SamAccountName).TrimEnd('$')
                if ($wanted -notcontains $sam -and $wanted -notcontains $existingMember.SamAccountName) {
                    if ($PSCmdlet.ShouldProcess($name, "Remove member $($existingMember.SamAccountName) (Sync mode)")) {
                        Remove-ADGroupMember @adParams -Identity $adGroup -Members $existingMember.DistinguishedName -Confirm:$false -ErrorAction Stop
                        Write-AcademyLog -Path $LogPath -Level Change -Target $name -Message "Removed $($existingMember.SamAccountName)"
                        $results.Add([pscustomobject]@{ Group = $name; Member = $existingMember.SamAccountName; Action = 'Remove'; Status = 'Done' })
                    }
                    else {
                        $results.Add([pscustomobject]@{ Group = $name; Member = $existingMember.SamAccountName; Action = 'Remove'; Status = 'WhatIf' })
                    }
                }
            }
        }
    }
    catch {
        Write-AcademyLog -Path $LogPath -Level Error -Target $name -Message $_.Exception.Message
        $results.Add([pscustomobject]@{ Group = $name; Member = ''; Action = 'Error'; Status = $_.Exception.Message })
    }
}

$results
