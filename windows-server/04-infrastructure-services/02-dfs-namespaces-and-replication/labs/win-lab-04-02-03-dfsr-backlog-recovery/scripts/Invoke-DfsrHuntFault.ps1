#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects faults 2-6 of lab 04-02-03 from SRV-FS01 (ANSWER KEY - instructor use only).

.DESCRIPTION
    Fault 1 (dirty shutdown) is a host action: hard power-off SRV-FS02 (Stop-VM -TurnOff) while files are written;
    on boot DFSR logs 2213 and, with StopReplicationOnAutoRecovery = 1 (default), waits for ResumeReplication.
      2 Connection SRV-FS02 -> SRV-FS01 disabled (one-way replication).
      3 Files in E:\Data\Reports created with the Temporary attribute (never replicated).
      4 File filter extended with '*.xlsx' (spreadsheets silently excluded).
      5 SRV-FS02 membership set read-only (local edits on SRV-FS02 are discarded).
      6 Conflict: budget.txt edited on both members while the connection is disabled, then re-enabled.
    Fault 6 re-enables the connection of fault 2 at its end, so run 6 before 2 when using -Fault All.

.PARAMETER Fault
    2-6 or All (default: 6, 2, 3, 4, 5 in that order).

.PARAMETER Primary
    Primary member (default SRV-FS01, the computer this script runs on).

.PARAMETER Member
    Second member (default SRV-FS02).

.EXAMPLE
    .\Invoke-DfsrHuntFault.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-04-02-03-dfsr-backlog-recovery. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('2', '3', '4', '5', '6', 'All')]
    [string]$Fault = 'All',
    [string]$Primary = 'SRV-FS01',
    [string]$Member = 'SRV-FS02'
)

$ErrorActionPreference = 'Stop'
$group = 'RG-Hunt'
$list = if ($Fault -eq 'All') { '6', '2', '3', '4', '5' } else { @($Fault) }

foreach ($f in $list) {
    switch ($f) {
        '6' {
            if ($PSCmdlet.ShouldProcess('budget.txt', 'Fault 6: conflicting edits on both members')) {
                Set-DfsrConnection -GroupName $group -SourceComputerName $Primary -DestinationComputerName $Member -DisableConnection $true | Out-Null
                Set-DfsrConnection -GroupName $group -SourceComputerName $Member -DestinationComputerName $Primary -DisableConnection $true | Out-Null
                Update-DfsrConfigurationFromAD -ComputerName $Primary, $Member
                Start-Sleep -Seconds 60
                Set-Content -Path 'E:\Data\Finance\budget.txt' -Value 'Budget v2 - HQ edit (CFO numbers)'
                Invoke-Command -ComputerName $Member -ScriptBlock { Set-Content -Path 'E:\Data\Finance\budget.txt' -Value 'Budget v2 - branch edit (later)' }
                Set-DfsrConnection -GroupName $group -SourceComputerName $Primary -DestinationComputerName $Member -DisableConnection $false | Out-Null
                Set-DfsrConnection -GroupName $group -SourceComputerName $Member -DestinationComputerName $Primary -DisableConnection $false | Out-Null
                Update-DfsrConfigurationFromAD -ComputerName $Primary, $Member
            }
        }
        '2' {
            if ($PSCmdlet.ShouldProcess("$Member -> $Primary", 'Fault 2: disable connection')) {
                Set-DfsrConnection -GroupName $group -SourceComputerName $Member -DestinationComputerName $Primary -DisableConnection $true | Out-Null
                Update-DfsrConfigurationFromAD -ComputerName $Primary, $Member
            }
        }
        '3' {
            if ($PSCmdlet.ShouldProcess('E:\Data\Reports', 'Fault 3: files with Temporary attribute')) {
                New-Item -Path 'E:\Data\Reports' -ItemType Directory -Force | Out-Null
                1..5 | ForEach-Object {
                    $p = "E:\Data\Reports\report$_.csv"
                    Set-Content -Path $p -Value "id,value`n$_,42"
                    $item = Get-Item -Path $p
                    $item.Attributes = $item.Attributes -bor [System.IO.FileAttributes]::Temporary
                }
            }
        }
        '4' {
            if ($PSCmdlet.ShouldProcess('Data', "Fault 4: add '*.xlsx' to file filter")) {
                Set-DfsReplicatedFolder -GroupName $group -FolderName 'Data' -FileNameToExclude '~*, *.bak, *.tmp, *.xlsx' | Out-Null
            }
        }
        '5' {
            if ($PSCmdlet.ShouldProcess($Member, 'Fault 5: membership read-only')) {
                Set-DfsrMembership -GroupName $group -FolderName 'Data' -ComputerName $Member -ReadOnly $true -Force | Out-Null
                Update-DfsrConfigurationFromAD -ComputerName $Member
            }
        }
    }
}
Write-Output 'Faults 2-6 applied. Fault 1: hard power-off SRV-FS02 on the host while copying files to \\SRV-FS02\Data.'
