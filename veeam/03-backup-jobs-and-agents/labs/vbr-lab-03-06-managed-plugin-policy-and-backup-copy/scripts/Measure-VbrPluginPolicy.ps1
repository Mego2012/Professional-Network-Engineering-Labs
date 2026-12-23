<#
.SYNOPSIS
    Read-only inventory of managed plug-in protection (lab 03-06): protection group, discovered computer and
    Oracle databases, plug-in backup copy jobs and plug-in backups with their newest restore point.

.DESCRIPTION
    Runs on VBR01. Connects with Get-Credential and prints:
      1. the protection group(s) matching -ProtectionGroup and their discovered computers,
      2. the Oracle RMAN objects discovered on those computers (Get-VBRDiscoveredApplication -OracleRMAN),
      3. plug-in backup copy jobs (Get-VBRPluginJob) and whether they are enabled,
      4. backups whose name matches -BackupNameLike with creation time of the newest point and its age.
    The log-backup RPO is measured on the Oracle side with rman-lab.sh logrpo (lab 03-05 script); this script
    shows the Veeam side. Property names can differ slightly between builds; missing ones are left empty.

.EXAMPLE
    .\Measure-VbrPluginPolicy.ps1 -ProtectionGroup 'PG-ORACLE' -BackupNameLike '*ORA02*'

.NOTES
    Lab: vbr-lab-03-06-managed-plugin-policy-and-backup-copy. Validation status: static review (not executed).
#>
[CmdletBinding()]
param(
    [string]$Server = 'localhost',
    [string]$ProtectionGroup = 'PG-ORACLE',
    [string]$BackupNameLike = '*ORA02*'
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell -ErrorAction Stop
Connect-VBRServer -Server $Server -Credential (Get-Credential -Message "Veeam Backup & Replication on $Server")

try {
    $pg = @(Get-VBRProtectionGroup | Where-Object Name -like $ProtectionGroup)
    if ($pg.Count -eq 0) { Write-Warning "No protection group matches '$ProtectionGroup'" }
    else {
        Write-Output '--- Protection group and discovered computers ---'
        Get-VBRDiscoveredComputer -ProtectionGroup $pg |
            Select-Object Name, State, AgentStatus, PluginStatus, OSType | Format-Table -AutoSize | Out-String | Write-Output
    }

    Write-Output '--- Discovered Oracle RMAN objects ---'
    Get-VBRDiscoveredApplication -OracleRMAN | Select-Object Name, Type | Format-Table -AutoSize | Out-String | Write-Output

    Write-Output '--- Plug-in backup jobs (standalone) and plug-in backup copy jobs ---'
    Get-VBRPluginJob | Select-Object Name, Type, IsEnabled, Description | Format-Table -AutoSize | Out-String | Write-Output

    Write-Output "--- Backups matching '$BackupNameLike' ---"
    $now = Get-Date
    Get-VBRBackup | Where-Object Name -like $BackupNameLike | ForEach-Object {
        $newest = $_.LastPointCreationTime
        [pscustomobject]@{
            Backup          = $_.Name
            Repository      = ($_.GetRepository()).Name
            NewestPoint     = $newest
            AgeMinutes      = if ($newest) { [math]::Round(($now - $newest).TotalMinutes, 0) } else { $null }
        }
    } | Format-Table -AutoSize | Out-String | Write-Output
}
finally {
    Disconnect-VBRServer
}
