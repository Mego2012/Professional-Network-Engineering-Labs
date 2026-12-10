#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules NPS
<#
.SYNOPSIS
    Injects the NPS-side faults of lab 03-03-03 (answer key - for the instructor or lab partner).

.DESCRIPTION
    SecretMismatch (SRV-NPS02): sets RADIUS client SW1's shared secret to a random value generated in memory
        and never displayed.
    ClientRename (SRV-NPS01): recreates RADIUS client SW1 as SW-01 with the same address; the existing secret
        is re-entered at a secure prompt (it cannot be read back from NPS).
    All: applies the faults that belong to this computer name.

.PARAMETER Fault
    SecretMismatch, ClientRename or All.

.EXAMPLE
    .\Invoke-RadiusLabFault.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-03-03-03-radius-8021x-fault-hunt. Static review only - not executed on an emulator.
    Reset: README section 11 fixes or checkpoint pre-lab-03-03-03.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('All', 'SecretMismatch', 'ClientRename')]
    [string]$Fault
)

$ErrorActionPreference = 'Stop'
$me = $env:COMPUTERNAME.ToUpperInvariant()
$apply = @()
if ($Fault -in 'All', 'SecretMismatch' -and $me -eq 'SRV-NPS02') { $apply += 'SecretMismatch' }
if ($Fault -in 'All', 'ClientRename' -and $me -eq 'SRV-NPS01') { $apply += 'ClientRename' }
if (-not $apply) { Write-Warning "No selected fault applies to $me."; return }

$client = Get-NpsRadiusClient | Where-Object Name -eq 'SW1'
if (-not $client) { throw 'RADIUS client SW1 not found - complete lab 03-03 / Task 1 first.' }

foreach ($f in $apply) {
    if (-not $PSCmdlet.ShouldProcess("RADIUS client SW1 on $me", "Inject $f")) { continue }
    switch ($f) {
        'SecretMismatch' {
            $bytes = New-Object byte[] 24
            [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
            Set-NpsRadiusClient -Name 'SW1' -SharedSecret ([Convert]::ToBase64String($bytes)) | Out-Null
            [Array]::Clear($bytes, 0, $bytes.Length)
        }
        'ClientRename' {
            $secure = Read-Host -AsSecureString -Prompt 'Current shared secret of SW1 (re-entered for the renamed client)'
            $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
            try {
                Remove-NpsRadiusClient -Name 'SW1'
                New-NpsRadiusClient -Name 'SW-01' -Address $client.Address `
                    -SharedSecret ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)) | Out-Null
            }
            finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
        }
    }
    Write-Output "Injected $f on $me"
}
