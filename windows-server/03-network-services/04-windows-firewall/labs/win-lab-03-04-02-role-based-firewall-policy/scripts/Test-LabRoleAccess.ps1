#Requires -Version 5.1
<#
.SYNOPSIS
    Tests the lab 03-04-02 access matrix from one vantage point (read-only).

.DESCRIPTION
    Uses Test-NetConnection (TCP) for each expected-open and expected-blocked port and compares the
    outcome with the design. Run on CL01 (-Role User), ADM01 (-Role Admin) or SRV-WEB01 (-Role WebServer).

.PARAMETER Role
    User, Admin or WebServer.

.EXAMPLE
    .\Test-LabRoleAccess.ps1 -Role User | Format-Table -AutoSize

.NOTES
    Lab: win-lab-03-04-02-role-based-firewall-policy. Static review only - not executed on an emulator.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('User', 'Admin', 'WebServer')]
    [string]$Role
)

$matrix = @{
    User      = @(
        @('srv-fs01.corp.example.com', 445, 'Open'), @('srv-fs01.corp.example.com', 3389, 'Blocked'),
        @('srv-web01.corp.example.com', 80, 'Open'), @('srv-web01.corp.example.com', 3389, 'Blocked'),
        @('srv-web01.corp.example.com', 5985, 'Blocked'))
    Admin     = @(
        @('srv-fs01.corp.example.com', 3389, 'Open'), @('srv-fs01.corp.example.com', 5985, 'Open'),
        @('srv-fs01.corp.example.com', 445, 'Blocked'), @('srv-web01.corp.example.com', 3389, 'Open'),
        @('srv-web01.corp.example.com', 5985, 'Open'))
    WebServer = @(
        @('10.0.100.10', 53, 'Open'), @('10.0.100.10', 445, 'Open'), @('10.0.100.40', 445, 'Open'),
        @('10.0.100.40', 3389, 'Blocked'), @('10.0.10.50', 445, 'Blocked'))
}

foreach ($row in $matrix[$Role]) {
    $ok = Test-NetConnection -ComputerName $row[0] -Port $row[1] -InformationLevel Quiet -WarningAction SilentlyContinue
    $actual = if ($ok) { 'Open' } else { 'Blocked' }
    [pscustomobject]@{
        Target   = $row[0].Split('.')[0]
        Port     = $row[1]
        Expected = $row[2]
        Actual   = $actual
        Result   = $(if ($actual -eq $row[2]) { 'Pass' } else { 'Fail' })
    }
}
