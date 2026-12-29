#Requires -Modules Az.Accounts, Az.Storage, Az.PrivateDns
<#
.SYNOPSIS
    ANSWER KEY - injects the six faults of win-lab-06-05-05. Learners must not read this file first.
.DESCRIPTION
    Run on SRV-FS01 as a Domain Admin with Az context set to the lab subscription.
      F1 Remove the VNet link of privatelink.file.core.windows.net (VM-APP01 resolves the public IP)
      F2 Remove the AzureServices bypass from the storage firewall (Azure File Sync cannot reach the share)
      F3 Downgrade the default share-level permission to Reader
      F4 Add a deny-write ACE for DL-Finance-Modify on Budget (via the server endpoint, so it syncs)
      F5 Register a nightly "inventory scan" task that reads every file (mass recall of tiered files)
      F6 Simulate a bad cutover: Robocopy /MIR from an empty folder over the Archive folder of the share
    Every change is printed. Use -WhatIf to preview.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault,
    [Parameter(Mandatory)] [string] $StorageAccountName,
    [string] $ResourceGroupName = 'rg-lab-06-05-05',
    [string] $EndpointPath = 'D:\Finance'
)
$ErrorActionPreference = 'Stop'

foreach ($f in $Fault) {
    switch ($f) {
        'F1' {
            $link = Get-AzPrivateDnsVirtualNetworkLink -ResourceGroupName $ResourceGroupName -ZoneName 'privatelink.file.core.windows.net'
            if ($PSCmdlet.ShouldProcess($link.Name, 'Remove private DNS zone VNet link')) { $link | Remove-AzPrivateDnsVirtualNetworkLink }
        }
        'F2' {
            if ($PSCmdlet.ShouldProcess($StorageAccountName, 'Storage firewall bypass: None')) {
                Update-AzStorageAccountNetworkRuleSet -ResourceGroupName $ResourceGroupName -Name $StorageAccountName -Bypass None | Out-Null
            }
        }
        'F3' {
            if ($PSCmdlet.ShouldProcess($StorageAccountName, 'Default share permission: Reader')) {
                Set-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $StorageAccountName -DefaultSharePermission StorageFileDataSmbShareReader | Out-Null
            }
        }
        'F4' {
            $p = Join-Path $EndpointPath 'Budget'
            if ($PSCmdlet.ShouldProcess($p, 'Deny write for CORP\DL-Finance-Modify')) { icacls $p /deny 'CORP\DL-Finance-Modify:(OI)(CI)(W)' | Out-Null }
        }
        'F5' {
            $scan = 'Get-ChildItem D:\Finance -Recurse -File | ForEach-Object { $null = Get-FileHash $_.FullName }'
            $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -Command `"$scan`""
            if ($PSCmdlet.ShouldProcess('LabInventoryScan', 'Register scheduled task (runs now and daily 02:00)')) {
                Register-ScheduledTask -TaskName LabInventoryScan -Action $action -Trigger (New-ScheduledTaskTrigger -Daily -At 2am) -User SYSTEM -Force | Out-Null
                Start-ScheduledTask -TaskName LabInventoryScan
            }
        }
        'F6' {
            $empty = New-Item (Join-Path $env:TEMP 'empty-archive') -ItemType Directory -Force
            $target = "\\$StorageAccountName.file.core.windows.net\finance\Archive"
            if ($PSCmdlet.ShouldProcess($target, 'robocopy /MIR from an empty folder')) { robocopy $empty.FullName $target /MIR /R:1 /W:1 /NP | Out-Null }
        }
    }
    Write-Output "Injected $f"
}
