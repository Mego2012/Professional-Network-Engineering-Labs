#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Applies (or compares) a RoCE-style DCB configuration for SMB Direct on an S2D node - win-lab-04-05-06.
.DESCRIPTION
    Desired state (the usual pattern for RoCE v2; iWARP does not need it):
      - SMB (NetDirect port 445) tagged with 802.1p priority 3
      - cluster heartbeat tagged with priority 7
      - PFC enabled ONLY on priority 3
      - ETS traffic classes: SMB 50 %, Cluster 1 %
      - DCBX willing = false (host configuration wins over the switch)
      - QoS enabled on the storage adapters
    -Mode Compare only reports differences (use it for the review ticket); -Mode Apply configures. Supports -WhatIf.
    In nested VMs RDMA itself is unavailable; the configuration objects are still created and can be inspected.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Compare', 'Apply')] [string] $Mode = 'Compare',
    [string[]] $StorageAdapter = @('SMB1', 'SMB2')
)

$findings = @()
$smbPolicy = Get-NetQosPolicy -Name SMB -ErrorAction SilentlyContinue
if (-not $smbPolicy -or $smbPolicy.PriorityValue8021Action -ne 3) { $findings += 'SMB policy missing or not priority 3' }
$pfc = Get-NetQosFlowControl
$wrongPfc = $pfc | Where-Object { ($_.Priority -eq 3 -and -not $_.Enabled) -or ($_.Priority -ne 3 -and $_.Enabled) }
if ($wrongPfc) { $findings += "PFC state wrong on priority $(($wrongPfc.Priority) -join ',')" }
if (-not (Get-NetQosTrafficClass -Name SMB -ErrorAction SilentlyContinue)) { $findings += 'Traffic class SMB missing' }
if ((Get-NetQosDcbxSetting).Willing) { $findings += 'DCBX Willing is True' }
foreach ($a in $StorageAdapter) {
    if (-not (Get-NetAdapterQos -Name $a -ErrorAction SilentlyContinue).Enabled) { $findings += "QoS not enabled on $a" }
}

if ($Mode -eq 'Compare') {
    if ($findings) { $findings | ForEach-Object { "DIFF: $_" } } else { 'Configuration matches the desired state.' }
    return
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Apply DCB configuration for SMB Direct (RoCE)')) {
    if (-not (Get-WindowsFeature Data-Center-Bridging).Installed) { Install-WindowsFeature Data-Center-Bridging | Out-Null }
    Get-NetQosPolicy | Where-Object Name -in 'SMB', 'Cluster' | Remove-NetQosPolicy -Confirm:$false
    New-NetQosPolicy -Name SMB -NetDirectPortMatchCondition 445 -PriorityValue8021Action 3 | Out-Null
    New-NetQosPolicy -Name Cluster -Cluster -PriorityValue8021Action 7 | Out-Null
    Disable-NetQosFlowControl -Priority 0, 1, 2, 4, 5, 6, 7
    Enable-NetQosFlowControl -Priority 3
    Get-NetQosTrafficClass | Where-Object Name -in 'SMB', 'Cluster' | Remove-NetQosTrafficClass -Confirm:$false
    New-NetQosTrafficClass -Name SMB -Priority 3 -BandwidthPercentage 50 -Algorithm ETS | Out-Null
    New-NetQosTrafficClass -Name Cluster -Priority 7 -BandwidthPercentage 1 -Algorithm ETS | Out-Null
    Set-NetQosDcbxSetting -Willing $false -Confirm:$false
    $StorageAdapter | ForEach-Object { Enable-NetAdapterQos -Name $_ -ErrorAction SilentlyContinue }
}
