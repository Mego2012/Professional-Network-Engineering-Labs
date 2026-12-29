<#
.SYNOPSIS
    Installs the Connected Machine agent (if needed) and onboards the server with a service principal and tags.

.DESCRIPTION
    Task 2 of lab win-lab-06-02-04-arc-at-scale-policy-and-patching. Run elevated on SRV-ARC01 and SRV-ARC02.
    The service principal is entered with Get-Credential (user name = AppId, password = secret) and is never stored.
    Note: azcmagent receives the secret as a command-line argument for the duration of the call; in production use a
    certificate (--service-principal-cert) or run the official script from a deployment tool that protects the value.

.PARAMETER TenantId
    Tenant ID.

.PARAMETER SubscriptionId
    Subscription ID.

.PARAMETER Role
    Value of the Role tag (File or App).

.PARAMETER PatchGroup
    Value of the PatchGroup tag. Default Wave1.

.EXAMPLE
    .\Connect-LabArcServerSp.ps1 -TenantId 00000000-0000-0000-0000-000000000000 -SubscriptionId 00000000-0000-0000-0000-000000000000 -Role File -WhatIf

.NOTES
    Lab: win-lab-06-02-04-arc-at-scale-policy-and-patching. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [guid]$TenantId,

    [Parameter(Mandatory)]
    [guid]$SubscriptionId,

    [Parameter(Mandatory)]
    [ValidateSet('File', 'App')]
    [string]$Role,

    [ValidateNotNullOrEmpty()]
    [string]$PatchGroup = 'Wave1',

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc-scale',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope'
)

$ErrorActionPreference = 'Stop'
$agent = Join-Path $env:ProgramFiles 'AzureConnectedMachineAgent\azcmagent.exe'
if (-not (Test-Path $agent) -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Connected Machine agent')) {
    $msi = Join-Path $env:TEMP 'AzureConnectedMachineAgent.msi'
    Invoke-WebRequest -Uri 'https://aka.ms/AzureConnectedMachineAgent' -OutFile $msi -UseBasicParsing
    $p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /qn /l*v `"$env:TEMP\azcmagent-install.log`"" -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "Agent install failed ($($p.ExitCode))." }
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Connect to $ResourceGroupName with a service principal")) {
    $sp = Get-Credential -Message 'Onboarding service principal: AppId as user name, secret as password'
    & $agent connect --service-principal-id $sp.UserName --service-principal-secret $sp.GetNetworkCredential().Password `
        --tenant-id $TenantId --subscription-id $SubscriptionId --resource-group $ResourceGroupName --location $Location `
        --tags "Lab=win-lab-06-02-04,Role=$Role,PatchGroup=$PatchGroup" --cloud AzureCloud
    $code = $LASTEXITCODE
    Remove-Variable sp
    if ($code -ne 0) { throw "azcmagent connect returned $code - check the role assignment scope and run 'azcmagent check'." }
}
& $agent show
