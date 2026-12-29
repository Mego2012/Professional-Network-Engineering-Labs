#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - injects the six faults of win-lab-06-06-05. Run on PROXY01 as a Domain Admin (uses remoting to DC02
    and SRV01); cloud-side faults are printed for the partner to apply in the portal.
.DESCRIPTION
    F1 PROXY01: inbound rule for the proxy static RPC port removed and replaced by a block rule
    F2 DC02   : AzureADPasswordProtectionDCAgent service stopped and disabled
    F3 Portal : Entra -> Password protection -> 'Enable password protection on Windows Server Active Directory' = No
    F4 SRV01  : azcmagent config set extensions.enabled false
    F5 VM-AZ01: outbound Windows Firewall block to 168.63.129.16 (run inside the VM)
    F6 Azure  : VM-AZ01 resource-level Defender for Servers pricing set to Free
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault,
    [int] $RpcPort = 50001
)
$ErrorActionPreference = 'Stop'

foreach ($f in $Fault) {
    if (-not $PSCmdlet.ShouldProcess($f, 'Inject')) { continue }
    switch ($f) {
        'F1' {
            Remove-NetFirewallRule -Name LAB-PwdProtProxy-RPC -ErrorAction SilentlyContinue
            New-NetFirewallRule -Name LAB-Hardening-Block -DisplayName 'Hardening - block high RPC' -Direction Inbound -Protocol TCP `
                -LocalPort $RpcPort -Action Block | Out-Null
        }
        'F2' { Invoke-Command -ComputerName DC02 { Stop-Service AzureADPasswordProtectionDCAgent; Set-Service AzureADPasswordProtectionDCAgent -StartupType Disabled } }
        'F3' { Write-Output "F3 (portal): Entra admin center > Password protection > 'Enable password protection on Windows Server Active Directory' = No" }
        'F4' { Invoke-Command -ComputerName SRV01 { & "$env:ProgramW6432\AzureConnectedMachineAgent\azcmagent.exe" config set extensions.enabled false } }
        'F5' { Write-Output "F5 (inside VM-AZ01): New-NetFirewallRule -Name LAB-Block-Wire -Direction Outbound -RemoteAddress 168.63.129.16 -Action Block" }
        'F6' { Write-Output 'F6 (Azure): Invoke-AzRestMethod -Method PUT -Path "<VM-AZ01 id>/providers/Microsoft.Security/pricings/virtualMachines?api-version=2024-01-01" -Payload ''{"properties":{"pricingTier":"Free"}}''' }
    }
    Write-Output "Injected $f"
}
