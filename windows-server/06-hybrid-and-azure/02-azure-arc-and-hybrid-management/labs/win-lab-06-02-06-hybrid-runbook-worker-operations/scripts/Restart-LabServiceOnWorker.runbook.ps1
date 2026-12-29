<#
.SYNOPSIS
    Runbook: restarts an allow-listed Windows service on the hybrid worker and reports disabled AD accounts.

.DESCRIPTION
    Runbook body for lab win-lab-06-02-06-hybrid-runbook-worker-operations (imported as Restart-LabServiceOnWorker).
    Must run on the hybrid worker group hwg-lab (-RunOn): the cloud sandbox cannot see local services or AD.
    The AD query uses the Automation credential asset LabAdReader; no secret is in the runbook.
    WEBHOOKDATA is accepted so that the same runbook can be triggered by a webhook or an Update Manager pre-event.

.PARAMETER ServiceName
    Service to restart. Only names in the allow list are accepted.

.PARAMETER WebhookData
    Filled by Azure Automation when started by a webhook. A JSON body like {"ServiceName":"Spooler"} overrides ServiceName.

.NOTES
    Lab: win-lab-06-02-06-hybrid-runbook-worker-operations. Validation status: static review - not executed.
#>
param(
    [string]$ServiceName = 'Spooler',
    [object]$WebhookData
)

$ErrorActionPreference = 'Stop'
$allowList = @('Spooler', 'W32Time', 'WinRM')

if ($WebhookData -and $WebhookData.RequestBody) {
    $body = $WebhookData.RequestBody | ConvertFrom-Json
    if ($body.ServiceName) { $ServiceName = $body.ServiceName }
    Write-Verbose "Started by webhook '$($WebhookData.WebhookName)'."
}
if ($ServiceName -notin $allowList) { throw "Service '$ServiceName' is not in the allow list ($($allowList -join ', '))." }

Write-Output "Worker: $env:COMPUTERNAME  Identity: $([Security.Principal.WindowsIdentity]::GetCurrent().Name)"
$svc = Get-Service -Name $ServiceName
Restart-Service -InputObject $svc -Force
$svc.Refresh()
[pscustomobject]@{ Service = $svc.Name; Status = [string]$svc.Status; RestartedAt = (Get-Date).ToString('s') }

$cred = Get-AutomationPSCredential -Name 'LabAdReader'
Import-Module ActiveDirectory
$disabled = Get-ADUser -Filter 'Enabled -eq $false' -SearchBase 'OU=Corp,DC=corp,DC=example,DC=com' -Server corp.example.com -Credential $cred
Write-Output "Disabled user accounts under OU=Corp: $(@($disabled).Count)"
