<#
.SYNOPSIS
    Injects (or removes) the four faults of the advanced fault hunt, entirely through Azure Resource Manager.

.DESCRIPTION
    Run from the admin PC with Az PowerShell; AD changes are pushed to DC01 with Invoke-AzVMRunCommand, so no
    inbound port is opened. Faults (all four are injected together by default; do not read this script before the hunt):
      F1  AD subnet 10.50.3.0/24 deleted, so perimeter clients fall back to the Azure-WEU /16 subnet object
      F2  NSG rule on nsg-perimeter denying RPC dynamic ports from the writable DCs to the RODC
      F3  svc-web added to Backup Operators (a member of the RODC deny list)
      F4  data disk of AZ-RODC1 switched to ReadWrite host caching
    -Restore undoes all four. The script writes C:\Lab\faults-injected.txt on DC01 only as a marker (no answers).

.PARAMETER ResourceGroupName
    Default rg-lab-azdc-hybrid.

.PARAMETER Restore
    Remove the faults instead of injecting them.

.EXAMPLE
    .\Invoke-LabRodcFaultHunt.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-01-03-azure-rodc-and-site-fault-hunt. Validation status: static review - not executed.
    Changing disk caching may briefly detach the disk; run it while AZ-RODC1 is idle.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-azdc-hybrid',

    [switch]$Restore
)

$ErrorActionPreference = 'Stop'

$adInject = @'
Remove-ADReplicationSubnet -Identity '10.50.3.0/24' -Confirm:$false
Add-ADGroupMember -Identity 'Backup Operators' -Members 'svc-web'
New-Item -ItemType Directory -Path C:\Lab -Force | Out-Null
Set-Content -Path C:\Lab\faults-injected.txt -Value (Get-Date -Format o)
'@
$adRestore = @'
if (-not (Get-ADReplicationSubnet -Filter "Name -eq '10.50.3.0/24'")) {
    New-ADReplicationSubnet -Name '10.50.3.0/24' -Site 'Azure-DMZ' -Location 'Azure West Europe perimeter'
}
Remove-ADGroupMember -Identity 'Backup Operators' -Members 'svc-web' -Confirm:$false -ErrorAction SilentlyContinue
Remove-Item C:\Lab\faults-injected.txt -ErrorAction SilentlyContinue
'@

$action = if ($Restore) { 'Restore' } else { 'Inject' }
if (-not $PSCmdlet.ShouldProcess($ResourceGroupName, "$action faults F1-F4")) { return }

$null = Invoke-AzVMRunCommand -ResourceGroupName $ResourceGroupName -VMName 'DC01' -CommandId 'RunPowerShellScript' `
    -ScriptString $(if ($Restore) { $adRestore } else { $adInject })

$nsg = Get-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -Name 'nsg-perimeter'
$ruleName = 'Deny-RPC-Dynamic-To-RODC'
if ($Restore) {
    if ($nsg.SecurityRules.Name -contains $ruleName) {
        $null = Remove-AzNetworkSecurityRuleConfig -NetworkSecurityGroup $nsg -Name $ruleName
        $null = $nsg | Set-AzNetworkSecurityGroup
    }
} else {
    $null = Add-AzNetworkSecurityRuleConfig -NetworkSecurityGroup $nsg -Name $ruleName -Priority 105 -Direction Inbound `
        -Access Deny -Protocol Tcp -SourceAddressPrefix '10.50.1.4', '10.0.100.10' -SourcePortRange '*' `
        -DestinationAddressPrefix '10.50.3.4' -DestinationPortRange '49152-65535'
    $null = $nsg | Set-AzNetworkSecurityGroup
}

$vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name 'AZ-RODC1'
$caching = if ($Restore) { 'None' } else { 'ReadWrite' }
$null = Set-AzVMDataDisk -VM $vm -Lun 0 -Caching $caching
$null = $vm | Update-AzVM

Write-Output "$action complete. Wait 15 minutes (site cache, replication schedule) before starting the hunt."
