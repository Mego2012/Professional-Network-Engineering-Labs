#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the five faults of lab 04-04-06 on HV01 (guest access, integration services, memory).
    Do not read before solving the lab.

.DESCRIPTION
    Faults are applied to VM-APP01 (Windows guest) and the HV01 host. Guest changes use PowerShell Direct with the
    credential you are prompted for, before the fault that breaks PowerShell Direct is applied.
    -Fault 1..5 or All. Supports -WhatIf.

.EXAMPLE
    .\Invoke-LabGuestFaults.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-04-04-06-hyperv-guest-access-integration-memory. Lab-owned VMs only. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$VMName = 'VM-APP01',
    [ValidateSet('1', '2', '3', '4', '5', 'All')][string]$Fault = 'All'
)

$ErrorActionPreference = 'Stop'
function Test-Selected([string]$n) { $Fault -eq 'All' -or $Fault -eq $n }
$cred = Get-Credential -Message "Local administrator of $VMName (used for PowerShell Direct)"

if ((Test-Selected '1') -and $PSCmdlet.ShouldProcess($VMName, 'Fault 1')) {
    Set-VMHost -EnableEnhancedSessionMode $false
    Invoke-Command -VMName $VMName -Credential $cred -ScriptBlock {
        Stop-Service TermService -Force
        Set-Service TermService -StartupType Disabled
    }
}
if ((Test-Selected '2') -and $PSCmdlet.ShouldProcess($VMName, 'Fault 2')) {
    Disable-VMIntegrationService -VMName $VMName -Name 'Guest Service Interface'
    Invoke-Command -VMName $VMName -Credential $cred -ScriptBlock { Set-Service vmicguestinterface -StartupType Disabled }
}
if ((Test-Selected '3') -and $PSCmdlet.ShouldProcess($VMName, 'Fault 3')) {
    Disable-VMIntegrationService -VMName $VMName -Name Heartbeat, 'Key-Value Pair Exchange'
}
if ((Test-Selected '4') -and $PSCmdlet.ShouldProcess($VMName, 'Fault 4')) {
    Stop-VM -Name $VMName -Force
    Set-VMMemory -VMName $VMName -DynamicMemoryEnabled $true -StartupBytes 512MB -MinimumBytes 512MB -MaximumBytes 768MB -Buffer 5 -Priority 10
    Start-VM -Name $VMName
}
if ((Test-Selected '5') -and $PSCmdlet.ShouldProcess($VMName, 'Fault 5')) {
    Start-Sleep -Seconds 60
    Invoke-Command -VMName $VMName -Credential $cred -ScriptBlock {
        $a = (Get-NetAdapter | Where-Object Status -eq Up | Select-Object -First 1).Name
        Remove-NetRoute -InterfaceAlias $a -DestinationPrefix 0.0.0.0/0 -Confirm:$false -ErrorAction SilentlyContinue
        Remove-NetIPAddress -InterfaceAlias $a -AddressFamily IPv4 -Confirm:$false -ErrorAction SilentlyContinue
        Set-NetIPInterface -InterfaceAlias $a -Dhcp Enabled
        Set-Service vmicvmsession -StartupType Disabled
        # Stopping the service ends this PowerShell Direct session; the error that follows is expected.
        Start-Process -FilePath sc.exe -ArgumentList 'stop vmicvmsession' -WindowStyle Hidden
    } -ErrorAction SilentlyContinue
}
Write-Output "Faults '$Fault' injected on $VMName."
