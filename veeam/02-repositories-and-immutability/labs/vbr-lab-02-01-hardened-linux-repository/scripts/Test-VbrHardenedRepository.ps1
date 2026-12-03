<#
.SYNOPSIS
    Verifies the hardened repository from the backup server: network exposure, inventory and restore points.

.DESCRIPTION
    Implements the verification task of lab vbr-lab-02-01-hardened-linux-repository. Run on VBR01.
      1. Network exposure of the repository host: TCP 22 must be CLOSED after finalization,
         TCP 6162 (Veeam Data Mover) must be OPEN.
      2. Lists the backup repositories known to VBR and highlights the hardened repository by name.
      3. Lists backups stored on that repository and their restore points (newest first), so you can
         compare them with the immutable files reported by 'prepare-hardened-repo.sh status'.
    The script is read-only. Deleting backups to prove immutability is done in the console
    (Home > Backups > Disk > Delete from disk) as described in the lab README.

.PARAMETER RepositoryHost
    Name or IP of the hardened repository (default 10.0.100.45).

.PARAMETER RepositoryName
    Name of the repository object in VBR (default HARDENED-01).

.EXAMPLE
    .\Test-VbrHardenedRepository.ps1 -Verbose

.NOTES
    Lab: vbr-lab-02-01-hardened-linux-repository. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Get-VBRBackupRepository, Get-VBRBackup, Get-VBRRestorePoint,
    Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$RepositoryHost = '10.0.100.45',

    [string]$RepositoryName = 'HARDENED-01'
)

$ErrorActionPreference = 'Stop'

# 1. Exposure ---------------------------------------------------------------------------
$ssh = Test-NetConnection -ComputerName $RepositoryHost -Port 22 -WarningAction SilentlyContinue
$dm = Test-NetConnection -ComputerName $RepositoryHost -Port 6162 -WarningAction SilentlyContinue
[pscustomobject]@{
    Host             = $RepositoryHost
    'SSH 22 closed'  = -not $ssh.TcpTestSucceeded
    'DataMover 6162' = $dm.TcpTestSucceeded
} | Format-List

if ($ssh.TcpTestSucceeded) {
    Write-Warning 'SSH is reachable on the hardened repository. Run prepare-hardened-repo.sh finalize on its console.'
}

# 2. Inventory --------------------------------------------------------------------------
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    $repo = Get-VBRBackupRepository -Name $RepositoryName
    if (-not $repo) { throw "Repository '$RepositoryName' not found in VBR." }
    $repo | Select-Object Name, Path, Type | Format-List

    # 3. Backups and restore points on the repository -----------------------------------
    $backups = Get-VBRBackup | Where-Object { $_.RepositoryId -eq $repo.Id }
    foreach ($b in $backups) {
        Write-Verbose "Backup '$($b.Name)' (job $($b.JobName))"
        Get-VBRRestorePoint -Backup $b |
            Sort-Object CreationTime -Descending |
            Select-Object @{ n = 'Backup'; e = { $b.Name } }, Name, CreationTime, Type
    }
    if (-not $backups) { Write-Warning "No backups on $RepositoryName yet - run the job first." }
}
finally {
    Disconnect-VBRServer
}
