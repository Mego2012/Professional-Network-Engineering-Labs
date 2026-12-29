#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Compute, Az.Security
<#
.SYNOPSIS
    Enables just-in-time VM access for RDP on vm-ws03 and optionally requests a time-boxed access window.

.DESCRIPTION
    Requires Microsoft Defender for Servers Plan 2 on the subscription (see the lab README for the cost note).
    -Mode Policy  : creates/overwrites JIT policy 'default' for the VM: port 3389, max 3 hours, allowed sources -AllowedSource.
    -Mode Request : opens 3389 for -SourceAddress for -Hours hours (must be within the policy limits).

.EXAMPLE
    .\Set-LabJitPolicy.ps1 -Mode Policy  -AllowedSource '203.0.113.0/24' -WhatIf
    .\Set-LabJitPolicy.ps1 -Mode Request -SourceAddress '203.0.113.50' -Hours 1

.NOTES
    Lab: win-lab-06-03-02-azure-availability-bastion-jit. Static review only - not executed.
    203.0.113.0/24 is a documentation range: replace it with your own public egress address.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Policy', 'Request')][string]$Mode = 'Policy',
    [string]$ResourceGroupName = 'rg-lab-0603-02',
    [string]$VMName = 'vm-ws03',
    [string[]]$AllowedSource = @('*'),
    [string]$SourceAddress,
    [ValidateRange(1, 3)][int]$Hours = 1
)

$ErrorActionPreference = 'Stop'
$vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName
$policyId = '/subscriptions/{0}/resourceGroups/{1}/providers/Microsoft.Security/locations/{2}/jitNetworkAccessPolicies/default' -f `
    (Get-AzContext).Subscription.Id, $ResourceGroupName, $vm.Location

if ($Mode -eq 'Policy') {
    $vmPolicy = @(@{
            id    = $vm.Id
            ports = @(@{ number = 3389; protocol = '*'; allowedSourceAddressPrefix = $AllowedSource; maxRequestAccessDuration = 'PT3H' })
        })
    if ($PSCmdlet.ShouldProcess($VMName, 'Set JIT policy for RDP 3389 (max 3 h)')) {
        Set-AzJitNetworkAccessPolicy -Kind 'Basic' -Location $vm.Location -Name 'default' `
            -ResourceGroupName $ResourceGroupName -VirtualMachine $vmPolicy | Out-Null
    }
    Get-AzJitNetworkAccessPolicy -ResourceGroupName $ResourceGroupName -Location $vm.Location -Name 'default' |
        Select-Object -ExpandProperty VirtualMachines | Select-Object -ExpandProperty Ports
}
else {
    if (-not $SourceAddress) { throw '-SourceAddress is required for -Mode Request.' }
    $request = @(@{
            id    = $vm.Id
            ports = @(@{ number = 3389; endTimeUtc = (Get-Date).ToUniversalTime().AddHours($Hours).ToString('o'); allowedSourceAddressPrefix = @($SourceAddress) })
        })
    if ($PSCmdlet.ShouldProcess($VMName, "Request RDP from $SourceAddress for $Hours h")) {
        Start-AzJitNetworkAccessPolicy -ResourceId $policyId -VirtualMachine $request | Out-Null
    }
    Get-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -Name "nsg-$VMName" |
        Select-Object -ExpandProperty SecurityRules | Sort-Object Priority |
        Format-Table Name, Priority, Access, SourceAddressPrefix, DestinationPortRange -AutoSize
}
