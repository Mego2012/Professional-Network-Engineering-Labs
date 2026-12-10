#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Recovery actions for lab 04-02-03: resume after dirty shutdown, restore preserved files, non-authoritative resync.

.DESCRIPTION
    -Action Resume      : calls ResumeReplication on the DfsrVolumeConfig instance of the volume that holds
                          -ContentPath (after event 2213), on the local member.
    -Action RestoreConflicts : lists the preserved copies of -FileName (Get-DfsrPreservedFiles) and copies all
                          preserved files to -RestorePath outside the replicated folder (Restore-DfsrPreservedFiles
                          -RestoreToPath -CopyFiles); you then copy the wanted version back by hand.
    -Action Resync      : non-authoritative resync of -Member in two runs: -ResyncStep Disable (disable membership,
                          poll AD, wait for event 4114), then -ResyncStep Enable (enable, poll AD; expect 4614, 4604).
    Honours -WhatIf.

.PARAMETER Action
    Resume, RestoreConflicts or Resync.

.PARAMETER ContentPath
    Replicated folder path (default E:\Data).

.PARAMETER FileName
    File name to restore (RestoreConflicts), e.g. budget.txt.

.PARAMETER Member
    Member to resync (default SRV-FS02).

.PARAMETER ResyncStep
    Disable (default) or Enable.

.PARAMETER RestorePath
    Target folder for preserved copies (default E:\DfsrRestore, outside the replicated folder).

.EXAMPLE
    .\Restore-DfsrHuntMember.ps1 -Action Resume -WhatIf

.EXAMPLE
    .\Restore-DfsrHuntMember.ps1 -Action Resync -Member SRV-FS02

.NOTES
    Lab: win-lab-04-02-03-dfsr-backlog-recovery. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Resume', 'RestoreConflicts', 'Resync')]
    [string]$Action,
    [string]$ContentPath = 'E:\Data',
    [string]$FileName,
    [string]$Member = 'SRV-FS02',
    [ValidateSet('Disable', 'Enable')]
    [string]$ResyncStep = 'Disable',
    [string]$RestorePath = 'E:\DfsrRestore'
)

$ErrorActionPreference = 'Stop'

switch ($Action) {
    'Resume' {
        $guid = (Get-Volume -DriveLetter $ContentPath.Substring(0, 1)).UniqueId -replace '^\\\\\?\\Volume\{(.+)\}\\$', '$1'
        $vol = Get-CimInstance -Namespace 'root\MicrosoftDFS' -ClassName DfsrVolumeConfig -Filter "VolumeGuid='$guid'"
        if ($PSCmdlet.ShouldProcess("Volume $guid", 'ResumeReplication')) {
            Invoke-CimMethod -InputObject $vol -MethodName ResumeReplication | Out-Null
            Write-Output 'Resumed - expect event 2214 (database recovered) on this member.'
        }
    }
    'RestoreConflicts' {
        if (-not $FileName) { throw 'Specify -FileName.' }
        $manifest = Join-Path $ContentPath 'DfsrPrivate\ConflictAndDeletedManifest.xml'
        $hits = Get-DfsrPreservedFiles -Path $manifest | Where-Object { $_.Path -like "*\$FileName" } | Sort-Object PreservedTime -Descending
        if (-not $hits) { Write-Warning "No preserved copy of $FileName."; return }
        $hits | Format-Table Path, PreservedName, PreservedReason, PreservedTime -AutoSize
        if ($PSCmdlet.ShouldProcess($RestorePath, 'Copy preserved files out of ConflictAndDeleted')) {
            New-Item -Path $RestorePath -ItemType Directory -Force | Out-Null
            Restore-DfsrPreservedFiles -Path $manifest -RestoreToPath $RestorePath -CopyFiles
            Write-Output "Compare the versions under $RestorePath and copy the correct one back into $ContentPath."
        }
    }
    'Resync' {
        $group = 'RG-Hunt'
        $disable = $ResyncStep -eq 'Disable'
        if ($PSCmdlet.ShouldProcess($Member, "Resync step: $ResyncStep membership")) {
            Set-DfsrMembership -GroupName $group -FolderName 'Data' -ComputerName $Member -DisableMembership $disable -Force | Out-Null
            Update-DfsrConfigurationFromAD -ComputerName $Member
            if ($disable) { Write-Output "Wait for event 4114 on $Member, then run again with -ResyncStep Enable." }
            else { Write-Output "Expect 4614 (initial sync waiting) then 4604 (initialised) on $Member." }
        }
    }
}
