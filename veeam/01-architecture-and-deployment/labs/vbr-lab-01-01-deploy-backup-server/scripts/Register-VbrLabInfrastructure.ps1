<#
.SYNOPSIS
    Registers the lab Hyper-V host and a Windows backup repository in Veeam Backup & Replication.

.DESCRIPTION
    Implements Task 4 of lab vbr-lab-01-01-deploy-backup-server. Run on VBR01 after Veeam
    Backup & Replication is installed. The script:
      1. Imports the Veeam.Backup.PowerShell module and connects to the local backup server
         (connection credentials are prompted with Get-Credential, never stored).
      2. Prompts for CORP\svc-vbr-hv and stores it in Veeam Credentials Manager.
      3. Adds HV01 as a standalone Hyper-V host (Veeam deploys its services over SMB/RPC).
      4. Creates a Windows backup repository on D:\VeeamBackups of the backup server.
    Every change is wrapped in ShouldProcess, so -WhatIf shows what would be done.

.PARAMETER VbrServer
    Backup server to connect to (default localhost).

.PARAMETER HyperVHost
    FQDN of the Hyper-V host (default hv01.corp.example.com).

.PARAMETER HostAccount
    Account used for the Hyper-V host (default CORP\svc-vbr-hv).

.PARAMETER RepositoryName
    Name of the new repository (default LAB-REPO-01).

.PARAMETER RepositoryPath
    Folder on the backup server (default D:\VeeamBackups).

.EXAMPLE
    .\Register-VbrLabInfrastructure.ps1 -WhatIf

.NOTES
    Lab: vbr-lab-01-01-deploy-backup-server. Validation status: static review (cmdlets checked
    against the Veeam PowerShell reference, not executed).
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Get-VBRCredentials, Add-VBRCredentials, Get-VBRServer,
    Add-VBRHvHost, Get-VBRBackupRepository, Add-VBRBackupRepository, Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$VbrServer = 'localhost',

    [string]$HyperVHost = 'hv01.corp.example.com',

    [string]$HostAccount = 'CORP\svc-vbr-hv',

    [ValidatePattern('^[A-Za-z0-9 _-]+$')]
    [string]$RepositoryName = 'LAB-REPO-01',

    [string]$RepositoryPath = 'D:\VeeamBackups'
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell

$console = Get-Credential -Message "Veeam console account on $VbrServer"
Connect-VBRServer -Server $VbrServer -Credential $console
try {
    # 1. Credential for the Hyper-V host ---------------------------------------------------
    $stored = Get-VBRCredentials | Where-Object { $_.Name -eq $HostAccount } | Select-Object -First 1
    if (-not $stored) {
        if ($PSCmdlet.ShouldProcess('Credentials Manager', "Add $HostAccount")) {
            $hvCred = Get-Credential -UserName $HostAccount -Message 'Password of the Hyper-V host service account'
            $stored = Add-VBRCredentials -Credential $hvCred -Description 'Lab: local admin on Hyper-V hosts only'
        }
    }
    else {
        Write-Verbose "$HostAccount already stored in Credentials Manager."
    }

    # 2. Hyper-V host ----------------------------------------------------------------------
    if (Get-VBRServer -Name $HyperVHost -ErrorAction SilentlyContinue) {
        Write-Verbose "$HyperVHost is already managed."
    }
    elseif ($PSCmdlet.ShouldProcess($HyperVHost, 'Add standalone Hyper-V host')) {
        Add-VBRHvHost -Name $HyperVHost -Credentials $stored -Description 'Lab Hyper-V host (on-host proxy)' | Out-Null
    }

    # 3. Windows repository on the backup server --------------------------------------------
    if (Get-VBRBackupRepository -Name $RepositoryName -ErrorAction SilentlyContinue) {
        Write-Verbose "Repository $RepositoryName already exists."
    }
    elseif ($PSCmdlet.ShouldProcess($RepositoryName, "Add Windows repository at $RepositoryPath")) {
        $local = Get-VBRServer -Type Local
        Add-VBRBackupRepository -Name $RepositoryName -Server $local -Folder $RepositoryPath -Type WinLocal `
            -Description 'Lab primary repository (ReFS, block cloning)' | Out-Null
    }

    Get-VBRServer | Select-Object Name, Type | Sort-Object Type | Format-Table -AutoSize
    Get-VBRBackupRepository | Select-Object Name, Path | Format-Table -AutoSize
}
finally {
    Disconnect-VBRServer
}
