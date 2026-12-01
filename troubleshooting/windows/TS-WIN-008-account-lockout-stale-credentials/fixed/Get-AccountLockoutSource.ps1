<#
.SYNOPSIS
    Finds where an account's lockouts and bad-password attempts come from.

.DESCRIPTION
    1. Queries the PDC emulator's Security log for event 4740 (account locked out)
       for the given user and returns the Caller Computer Name of each lockout.
    2. Lists every DC's badPwdCount / lastBadPasswordAttempt for the user.
    3. Optionally (-CallerComputer) queries that computer for event 4625 (failed
       logon) to identify the process and logon type that used the old password.
    Read-only: makes no changes.

.PARAMETER SamAccountName
    Account to investigate.

.PARAMETER Hours
    How far back to search.

.PARAMETER CallerComputer
    Computer named in 4740 to drill into.

.EXAMPLE
    .\Get-AccountLockoutSource.ps1 -SamAccountName jdoe -Hours 24
    .\Get-AccountLockoutSource.ps1 -SamAccountName jdoe -CallerComputer CL07

.NOTES
    Requires the ActiveDirectory module, Event Log Readers on DCs, and auditing of
    Account Lockout (Logon/Logoff) and Logon failures. Static review; not executed.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SamAccountName,
    [int]$Hours = 24,
    [string]$CallerComputer
)

Import-Module ActiveDirectory -ErrorAction Stop
$since = (Get-Date).AddHours(-$Hours)
$pdc = (Get-ADDomain).PDCEmulator

Write-Verbose "Querying $pdc for event 4740"
Get-WinEvent -ComputerName $pdc -FilterHashtable @{ LogName = 'Security'; Id = 4740; StartTime = $since } -ErrorAction SilentlyContinue |
    Where-Object { $_.Properties[0].Value -eq $SamAccountName } |
    ForEach-Object {
        [pscustomobject]@{
            TimeCreated    = $_.TimeCreated
            Account        = $_.Properties[0].Value
            CallerComputer = $_.Properties[1].Value
            ReportedBy     = $pdc
        }
    }

Get-ADDomainController -Filter * | ForEach-Object {
    $u = Get-ADUser -Identity $SamAccountName -Server $_.HostName -Properties badPwdCount, lastBadPasswordAttempt, LockedOut
    [pscustomobject]@{
        DomainController       = $_.HostName
        BadPwdCount            = $u.badPwdCount
        LastBadPasswordAttempt = $u.lastBadPasswordAttempt
        LockedOut              = $u.LockedOut
    }
} | Format-Table -AutoSize

if ($CallerComputer) {
    Get-WinEvent -ComputerName $CallerComputer -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = $since } -ErrorAction SilentlyContinue |
        Where-Object { $_.Properties[5].Value -eq $SamAccountName } |
        Select-Object -First 10 |
        ForEach-Object {
            [pscustomobject]@{
                TimeCreated = $_.TimeCreated
                LogonType   = $_.Properties[10].Value
                ProcessName = $_.Properties[18].Value
                Status      = '0x{0:X}' -f $_.Properties[7].Value
                SubStatus   = '0x{0:X}' -f $_.Properties[9].Value
            }
        }
}
