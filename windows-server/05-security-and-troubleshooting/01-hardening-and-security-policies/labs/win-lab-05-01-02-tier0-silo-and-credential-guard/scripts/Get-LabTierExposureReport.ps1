<#
.SYNOPSIS
    Reports Tier 0 credential exposure and built-in privileged group hygiene (read-only).

.DESCRIPTION
    For the lab domain the script reports:
      - members of the built-in operator groups (Account, Server, Print and Backup Operators),
        which should be empty in a tiered model;
      - every member of Domain Admins / Enterprise Admins / Schema Admins / the Tier 0 group
        with its authentication policy silo and whether it is in Protected Users;
      - successful logons (event 4624, logon types 2, 10 and 11) of those accounts on the
        computers named in -ComputerName during the last -Hours hours: each hit means Tier 0
        credentials were typed on a lower-tier device.
    Nothing is changed. Requires the ActiveDirectory module and remote event log access.

.PARAMETER ComputerName
    Lower-tier computers to search for Tier 0 logons, for example SRV01 and CL01.

.PARAMETER TierZeroGroup
    Additional Tier 0 group. Default: GG-Tier0-Admins.

.PARAMETER Hours
    Look-back window for the logon search. Default: 24.

.EXAMPLE
    .\Get-LabTierExposureReport.ps1 -ComputerName SRV01, CL01 -Hours 8

.NOTES
    Lab: win-lab-05-01-02-tier0-silo-and-credential-guard. Run on PAW01 (RSAT) as a Tier 0 admin.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$TierZeroGroup = 'GG-Tier0-Admins',

    [Parameter()]
    [ValidateRange(1, 720)]
    [int]$Hours = 24
)

Import-Module -Name ActiveDirectory -ErrorAction Stop

$operatorGroups = 'Account Operators', 'Server Operators', 'Print Operators', 'Backup Operators'
foreach ($group in $operatorGroups) {
    $members = @(Get-ADGroupMember -Identity $group -ErrorAction SilentlyContinue)
    [pscustomobject]@{
        Check   = 'BuiltInOperatorGroup'
        Object  = $group
        Finding = if ($members.Count -eq 0) { 'OK - empty' } else { 'REVIEW - ' + ($members.SamAccountName -join ', ') }
    }
}

$privileged = foreach ($group in 'Domain Admins', 'Enterprise Admins', 'Schema Admins', $TierZeroGroup) {
    Get-ADGroupMember -Identity $group -Recursive -ErrorAction SilentlyContinue | Where-Object objectClass -EQ 'user'
}
$protected = @(Get-ADGroupMember -Identity 'Protected Users' -ErrorAction SilentlyContinue).SamAccountName
$accounts = $privileged | Sort-Object -Property SamAccountName -Unique

foreach ($account in $accounts) {
    $user = Get-ADUser -Identity $account.SamAccountName -Properties AuthenticationPolicySilo, AccountNotDelegated
    [pscustomobject]@{
        Check   = 'Tier0Account'
        Object  = $user.SamAccountName
        Finding = 'Silo={0}; ProtectedUsers={1}; NotDelegated={2}' -f `
            ($(if ($user.AuthenticationPolicySilo) { ($user.AuthenticationPolicySilo -split ',')[0] -replace '^CN=' } else { 'NONE' })),
            ($protected -contains $user.SamAccountName), $user.AccountNotDelegated
    }
}

$names = @($accounts.SamAccountName)
$start = (Get-Date).AddHours(-$Hours)
foreach ($computer in $ComputerName) {
    try {
        $events = Get-WinEvent -ComputerName $computer -FilterHashtable @{ LogName = 'Security'; Id = 4624; StartTime = $start } -ErrorAction Stop
    }
    catch {
        Write-Warning -Message "${computer}: cannot read the Security log ($($_.Exception.Message))"
        continue
    }
    foreach ($event in $events) {
        $xml = [xml]$event.ToXml()
        $data = @{}
        foreach ($d in $xml.Event.EventData.Data) { $data[$d.Name] = $d.'#text' }
        if ($names -contains $data['TargetUserName'] -and $data['LogonType'] -in '2', '10', '11') {
            [pscustomobject]@{
                Check   = 'Tier0Exposure'
                Object  = "$computer\$($data['TargetUserName'])"
                Finding = "EXPOSED - logon type $($data['LogonType']) at $($event.TimeCreated)"
            }
        }
    }
}
