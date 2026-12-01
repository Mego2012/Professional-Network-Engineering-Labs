<#
.SYNOPSIS
    Corrects TS-WIN-008: removes stale uses of a user's old password on a computer.

.DESCRIPTION
    On the caller computer identified by event 4740:
      - Lists and (with confirmation) unregisters scheduled tasks that run as the user.
      - Lists services configured to log on as the user (reported, not changed).
      - Prints the cmdkey command to delete saved Windows credentials; Credential
        Manager entries are per-user and must be removed in the user's own session.
    Finally unlocks the account in AD.

.PARAMETER ComputerName
    Caller computer (from event 4740).

.PARAMETER SamAccountName
    Affected account.

.EXAMPLE
    .\Remove-StaleCredential.ps1 -ComputerName CL07 -SamAccountName jdoe -WhatIf

.NOTES
    Requires PowerShell remoting to the client and rights to unlock the account.
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$ComputerName = 'CL07',
    [string]$SamAccountName = 'jdoe',
    [string]$NetBiosDomain = 'CORP'
)

$principal = "$NetBiosDomain\$SamAccountName"

$tasks = Invoke-Command -ComputerName $ComputerName -ScriptBlock {
    param($p)
    Get-ScheduledTask | Where-Object { $_.Principal.UserId -eq $p -or $_.Principal.UserId -eq ($p -split '\\')[1] } |
        Select-Object TaskPath, TaskName, @{ n = 'RunAs'; e = { $_.Principal.UserId } }
} -ArgumentList $principal

foreach ($t in $tasks) {
    if ($PSCmdlet.ShouldProcess("$ComputerName$($t.TaskPath)$($t.TaskName)", 'Unregister scheduled task using stale credentials')) {
        Invoke-Command -ComputerName $ComputerName -ScriptBlock {
            param($path, $name) Unregister-ScheduledTask -TaskPath $path -TaskName $name -Confirm:$false
        } -ArgumentList $t.TaskPath, $t.TaskName
    }
}

Get-CimInstance -ComputerName $ComputerName -ClassName Win32_Service |
    Where-Object { $_.StartName -eq $principal } |
    Select-Object Name, StartName, State

Write-Output "Ask $principal to run in their own session on ${ComputerName}: cmdkey /list  then  cmdkey /delete:<target>"

if ($PSCmdlet.ShouldProcess($principal, 'Unlock AD account')) {
    Unlock-ADAccount -Identity $SamAccountName
}
