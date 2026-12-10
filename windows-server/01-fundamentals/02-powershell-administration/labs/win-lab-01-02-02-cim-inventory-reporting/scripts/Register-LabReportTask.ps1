<#
.SYNOPSIS
    Registers the nightly inventory scheduled task on MGMT01 running as a group Managed Service Account.

.DESCRIPTION
    Implements Task 6 of lab win-lab-01-02-02-cim-inventory-reporting. Prerequisites (DC01, see README):
    KDS root key, gMSA gmsaReport with PrincipalsAllowedToRetrieveManagedPassword = MGMT01$, and the gMSA in
    a group that has read access on the targets. This script:
      1. Install-ADServiceAccount gmsaReport and Test-ADServiceAccount on MGMT01
      2. Grants the gMSA 'Log on as a batch job' implicitly via the task principal (LogonType Password)
      3. Register-ScheduledTask 'Lab\Daily Inventory' at -At every day, running Invoke-LabDailyReport.ps1
    No password is stored: Task Scheduler retrieves the gMSA password from AD.

.PARAMETER GmsaName
    gMSA sAMAccountName without '$'. Default gmsaReport.

.PARAMETER ScriptFolder
    Folder that holds Invoke-LabDailyReport.ps1 and LabReporting.psm1. Default C:\Lab\Reporting

.PARAMETER At
    Daily start time. Default 02:30.

.EXAMPLE
    .\Register-LabReportTask.ps1 -WhatIf

.NOTES
    Lab: win-lab-01-02-02-cim-inventory-reporting. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$GmsaName = 'gmsaReport',

    [ValidateNotNullOrEmpty()]
    [string]$ScriptFolder = 'C:\Lab\Reporting',

    [datetime]$At = '02:30'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

if ($PSCmdlet.ShouldProcess($GmsaName, 'Install-ADServiceAccount on this computer')) {
    Install-ADServiceAccount -Identity $GmsaName
}
if (-not $WhatIfPreference -and -not (Test-ADServiceAccount -Identity $GmsaName)) {
    throw "Test-ADServiceAccount $GmsaName returned False: check PrincipalsAllowedToRetrieveManagedPassword and klist purge -li 0x3e7."
}

$domain = (Get-ADDomain).NetBIOSName
$script = Join-Path -Path $ScriptFolder -ChildPath 'Invoke-LabDailyReport.ps1'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File `"$script`"" -WorkingDirectory $ScriptFolder
$trigger = New-ScheduledTaskTrigger -Daily -At $At
$principal = New-ScheduledTaskPrincipal -UserId "$domain\$GmsaName`$" -LogonType Password -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 1) -StartWhenAvailable -MultipleInstances IgnoreNew

if ($PSCmdlet.ShouldProcess('\Lab\Daily Inventory', "Register task as $domain\$GmsaName`$ daily at $($At.ToString('HH:mm'))")) {
    Register-ScheduledTask -TaskPath '\Lab\' -TaskName 'Daily Inventory' -Action $action -Trigger $trigger `
        -Principal $principal -Settings $settings -Force |
        Select-Object TaskPath, TaskName, State, @{ Name = 'RunAs'; Expression = { $_.Principal.UserId } }
}
