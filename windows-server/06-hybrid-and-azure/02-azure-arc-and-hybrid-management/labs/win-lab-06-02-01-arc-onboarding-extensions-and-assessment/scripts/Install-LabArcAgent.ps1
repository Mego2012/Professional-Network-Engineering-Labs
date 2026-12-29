<#
.SYNOPSIS
    Installs the Azure Connected Machine agent on SRV-ARC01 and connects it interactively (device code).

.DESCRIPTION
    Task 2 of lab win-lab-06-02-01-arc-onboarding-extensions-and-assessment. Run elevated on the local VM SRV-ARC01
    (never on an Azure VM). Downloads the agent from the Microsoft short link, installs it silently with a log,
    runs `azcmagent connect --use-device-code` (sign in on any browser with your own account) and shows the result.
    No secret is stored: interactive onboarding uses your own sign-in.

.PARAMETER TenantId
    Tenant ID printed by Initialize-LabArcSubscription.ps1.

.PARAMETER SubscriptionId
    Subscription ID printed by Initialize-LabArcSubscription.ps1.

.PARAMETER ResourceGroupName
    Default rg-lab-arc.

.PARAMETER Location
    Default westeurope.

.EXAMPLE
    .\Install-LabArcAgent.ps1 -TenantId 00000000-0000-0000-0000-000000000000 -SubscriptionId 00000000-0000-0000-0000-000000000000 -WhatIf

.NOTES
    Lab: win-lab-06-02-01-arc-onboarding-extensions-and-assessment. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [guid]$TenantId,

    [Parameter(Mandatory)]
    [guid]$SubscriptionId,

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope'
)

$ErrorActionPreference = 'Stop'
$msi = Join-Path $env:TEMP 'AzureConnectedMachineAgent.msi'
$agent = Join-Path $env:ProgramFiles 'AzureConnectedMachineAgent\azcmagent.exe'

if (-not (Test-Path $agent)) {
    if ($PSCmdlet.ShouldProcess('SRV-ARC01', 'Download and install the Connected Machine agent')) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri 'https://aka.ms/AzureConnectedMachineAgent' -OutFile $msi -UseBasicParsing
        $p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /qn /l*v `"$env:TEMP\azcmagent-install.log`"" -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "Agent installation failed with exit code $($p.ExitCode). See $env:TEMP\azcmagent-install.log" }
    }
}

if ($PSCmdlet.ShouldProcess("$ResourceGroupName ($Location)", 'Connect to Azure Arc with device code sign-in')) {
    & $agent connect --resource-group $ResourceGroupName --tenant-id $TenantId --subscription-id $SubscriptionId `
        --location $Location --tags 'Lab=win-lab-06-02-01,Environment=Lab' --use-device-code
    if ($LASTEXITCODE -ne 0) { throw "azcmagent connect returned $LASTEXITCODE. Run 'azcmagent check --location $Location'." }
}

Get-Service himds, GCArcService, ExtensionService -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
if (Test-Path $agent) { & $agent show }
