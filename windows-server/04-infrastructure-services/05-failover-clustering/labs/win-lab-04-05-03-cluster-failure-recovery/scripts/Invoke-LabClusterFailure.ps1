#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Simulates cluster failure scenarios from the physical lab host (Hyper-V cmdlets only).

.DESCRIPTION
    Scenarios (run one at a time, on the lab host that runs the cluster VMs):
      MgmtLoss       - disconnects the Mgmt vNIC of -Node (the Heartbeat network keeps the cluster joined)
      Partition      - disconnects Mgmt AND Heartbeat of -Node (the node is isolated from its partner)
      WitnessLoss    - disconnects both storage vNICs of SRV-ISCSI01 (disk witness and data LUN lost)
      QuorumLoss     - WitnessLoss, then hard power-off of -Node (the survivor keeps 1 of 3 votes)
      Restore        - reconnects every disconnected adapter of the lab VMs to the lab switch and starts
                       VMs that are off (nodes rejoin; forced-quorum cleanup stays a learner task)

.PARAMETER Scenario
    MgmtLoss, Partition, WitnessLoss, QuorumLoss or Restore.

.PARAMETER Node
    Cluster node VM affected. Default SRV-CLN01.

.PARAMETER SwitchName
    Lab switch used by Restore. Default LAB-TRUNK.

.EXAMPLE
    .\Invoke-LabClusterFailure.ps1 -Scenario Partition -Node SRV-CLN02 -WhatIf

.NOTES
    Lab: win-lab-04-05-03-cluster-failure-recovery. Take the checkpoint 'Cluster-Healthy' first.
    Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][ValidateSet('MgmtLoss', 'Partition', 'WitnessLoss', 'QuorumLoss', 'Restore')][string]$Scenario,
    [ValidateSet('SRV-CLN01', 'SRV-CLN02')][string]$Node = 'SRV-CLN01',
    [ValidateNotNullOrEmpty()][string]$SwitchName = 'LAB-TRUNK',
    [string[]]$LabVM = @('DC01', 'SRV-ISCSI01', 'SRV-CLN01', 'SRV-CLN02', 'CL01')
)

$ErrorActionPreference = 'Stop'

function Disconnect-LabAdapter {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param([string]$VMName, [string[]]$AdapterName)
    foreach ($a in $AdapterName) {
        if ($PSCmdlet.ShouldProcess("$VMName/$a", 'Disconnect virtual network adapter')) {
            Disconnect-VMNetworkAdapter -VMName $VMName -Name $a
        }
    }
}

switch ($Scenario) {
    'MgmtLoss' { Disconnect-LabAdapter -VMName $Node -AdapterName 'Mgmt' }
    'Partition' { Disconnect-LabAdapter -VMName $Node -AdapterName 'Mgmt', 'Heartbeat' }
    'WitnessLoss' { Disconnect-LabAdapter -VMName 'SRV-ISCSI01' -AdapterName 'iSCSI-A', 'iSCSI-B' }
    'QuorumLoss' {
        Disconnect-LabAdapter -VMName 'SRV-ISCSI01' -AdapterName 'iSCSI-A', 'iSCSI-B'
        Start-Sleep -Seconds 30
        if ($PSCmdlet.ShouldProcess($Node, 'Hard power-off (Stop-VM -TurnOff)')) { Stop-VM -Name $Node -TurnOff -Force }
    }
    'Restore' {
        foreach ($vm in Get-VM -Name $LabVM -ErrorAction SilentlyContinue) {
            foreach ($nic in Get-VMNetworkAdapter -VM $vm | Where-Object { -not $_.SwitchName }) {
                if ($PSCmdlet.ShouldProcess("$($vm.Name)/$($nic.Name)", "Reconnect to $SwitchName")) {
                    Connect-VMNetworkAdapter -VMNetworkAdapter $nic -SwitchName $SwitchName
                }
            }
            if ($vm.State -eq 'Off' -and $PSCmdlet.ShouldProcess($vm.Name, 'Start VM')) { Start-VM -VM $vm }
        }
    }
}
Get-VM -Name $LabVM -ErrorAction SilentlyContinue | Format-Table Name, State, Uptime
Get-VMNetworkAdapter -VMName $LabVM -ErrorAction SilentlyContinue | Format-Table VMName, Name, SwitchName, Status
