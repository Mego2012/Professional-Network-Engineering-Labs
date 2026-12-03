<#
.SYNOPSIS
    Queries the Veeam Backup & Replication REST API (jobs and recent sessions) with an OAuth2 token.

.DESCRIPTION
    Implements Task 7 of lab vbr-lab-06-01-security-monitoring-automation. Requires PowerShell 7+.
      1. Prompts for credentials with Get-Credential (a dedicated, MFA-excluded automation account
         with the Backup Viewer role is recommended).
      2. Requests an access token: POST /api/oauth2/token (grant_type=password).
      3. Calls GET /api/v1/jobs and GET /api/v1/sessions with the bearer token.
      4. Every request carries the x-api-version header. The correct value depends on the VBR build;
         look it up in the REST API reference for your version and pass it with -ApiVersion.
    The token lives only in memory. The script changes nothing on the server.

.PARAMETER VbrServer
    Backup server FQDN (default vbr01.corp.example.com).

.PARAMETER Port
    REST API port (default 9419).

.PARAMETER ApiVersion
    Value of the x-api-version header for your VBR build (default 1.1-rev0; check the reference).

.PARAMETER SkipCertificateCheck
    LAB ONLY: accept the self-signed backup server certificate. In production import the certificate instead.

.EXAMPLE
    .\Invoke-VbrRestApiQuery.ps1 -ApiVersion '1.1-rev0' -SkipCertificateCheck

.NOTES
    Lab: vbr-lab-06-01-security-monitoring-automation. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    REST API reference: https://helpcenter.veeam.com/docs/vbr/rest/
#>
#Requires -Version 7.0
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$VbrServer = 'vbr01.corp.example.com',

    [ValidateRange(1, 65535)]
    [int]$Port = 9419,

    [ValidatePattern('^\d+\.\d+-rev\d+$')]
    [string]$ApiVersion = '1.1-rev0',

    [switch]$SkipCertificateCheck
)

$ErrorActionPreference = 'Stop'
$base = "https://${VbrServer}:$Port"
$common = @{ SkipCertificateCheck = [bool]$SkipCertificateCheck }

$cred = Get-Credential -Message "VBR REST API account on $VbrServer"
$form = @{
    grant_type = 'password'
    username   = $cred.UserName
    password   = $cred.GetNetworkCredential().Password
}
$token = Invoke-RestMethod @common -Method Post -Uri "$base/api/oauth2/token" `
    -Headers @{ 'x-api-version' = $ApiVersion } -Body $form -ContentType 'application/x-www-form-urlencoded'
$form = $null

$headers = @{
    'x-api-version' = $ApiVersion
    Authorization   = "Bearer $($token.access_token)"
}

$jobs = Invoke-RestMethod @common -Uri "$base/api/v1/jobs" -Headers $headers
$jobs.data | Select-Object name, type, isDisabled | Format-Table -AutoSize | Out-Host

$sessions = Invoke-RestMethod @common -Uri "$base/api/v1/sessions?limit=10" -Headers $headers
$sessions.data | Select-Object name, sessionType, state, @{ n = 'result'; e = { $_.result.result } }, creationTime
