<#
.SYNOPSIS
    Reproduces TS-WIN-008: creates a scheduled task on a client that runs as a domain user.

.DESCRIPTION
    Lab-only fault injection on CL07. Registers a scheduled task that runs every
    15 minutes as the given domain user and maps a share on SRV-FS01. The user's
    password is requested interactively with Get-Credential and is stored only by the
    Task Scheduler (never in this script). After the task exists, change the user's
    password in AD (as an administrator would on a reset): the task keeps retrying
    the old password and locks the account out.

.PARAMETER TaskName
    Name of the scheduled task.

.PARAMETER UserName
    Domain account the task runs as.

.EXAMPLE
    .\New-LabStaleCredentialTask.ps1 -WhatIf

.NOTES
    Isolated lab only. Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$TaskName = 'Finance-Report-Sync',
    [string]$UserName = 'CORP\jdoe'
)

$credential = Get-Credential -UserName $UserName -Message "Enter the CURRENT password of $UserName (lab only)"

$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -Command "Test-Path \\srv-fs01.corp.example.com\Finance\Reports"'
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes 15)

if ($PSCmdlet.ShouldProcess("$env:COMPUTERNAME\$TaskName", "Register task running as $UserName")) {
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger `
        -User $credential.UserName -Password $credential.GetNetworkCredential().Password -RunLevel Limited | Out-Null
    Write-Warning "Task registered. Now reset $UserName's password in AD to start the lockout loop."
}
