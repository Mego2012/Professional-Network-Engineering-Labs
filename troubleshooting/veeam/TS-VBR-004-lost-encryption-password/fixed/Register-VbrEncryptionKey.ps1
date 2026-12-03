<#
.SYNOPSIS
    Creates a new Veeam encryption key from a secure prompt and records vault/hint metadata (TS-VBR-004 prevention).

.DESCRIPTION
    Run on the backup server. The script:
      1. Asks for the password twice with Read-Host -AsSecureString and compares the values in memory.
      2. Asks for the password-vault entry name; the hint stored with the key references that entry
         (the hint must never contain the password or a derivative of it).
      3. Adds the key with Add-VBREncryptionKey.
      4. Lists existing keys (description and modification time) so old keys can be reviewed.
    Selecting the key in the job (Storage > Advanced > Storage > Enable backup file encryption) is done
    in the console. Make sure the backup server is connected to Enterprise Manager (or KMS) BEFORE
    encrypting jobs so that password loss protection covers the new backups.

.PARAMETER JobName
    Job the key is intended for (used in the description).

.EXAMPLE
    .\Register-VbrEncryptionKey.ps1 -JobName BJ-HV-AAP -WhatIf

.NOTES
    Ticket: TS-VBR-004. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Add-VBREncryptionKey, Get-VBREncryptionKey, Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9 _-]+$')]
    [string]$JobName
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    if ($PSCmdlet.ShouldProcess("Encryption key for $JobName", 'Add')) {
        $pw1 = Read-Host -AsSecureString -Prompt 'New encryption password (min. 20 characters recommended)'
        $pw2 = Read-Host -AsSecureString -Prompt 'Repeat the password'
        $p1 = [System.Net.NetworkCredential]::new('', $pw1).Password
        $p2 = [System.Net.NetworkCredential]::new('', $pw2).Password
        $ok = ($p1 -ceq $p2) -and ($p1.Length -ge 12)
        $p1 = $null; $p2 = $null
        if (-not $ok) { throw 'Passwords differ or are shorter than 12 characters; no key created.' }

        $vault = Read-Host -Prompt 'Password vault entry name that now holds this password'
        if ([string]::IsNullOrWhiteSpace($vault)) { throw 'A vault entry is mandatory (see TS-VBR-004).' }

        Add-VBREncryptionKey -Password $pw1 -Description "$JobName | vault: $vault | created $(Get-Date -Format yyyy-MM-dd)" | Out-Null
    }
    Get-VBREncryptionKey | Select-Object Description, ModificationDate | Format-Table -AutoSize
}
finally {
    Disconnect-VBRServer
}
