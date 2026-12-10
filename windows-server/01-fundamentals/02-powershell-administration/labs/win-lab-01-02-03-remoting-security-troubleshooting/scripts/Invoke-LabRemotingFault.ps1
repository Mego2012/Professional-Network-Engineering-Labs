<#
.SYNOPSIS
    Prepares the scenario and injects the remoting faults of lab win-lab-01-02-03 (instructor script).

.DESCRIPTION
    Run on MGMT01 as CORP\Administrator (RSAT AD installed). Each fault is independent:
      Setup : share \\SRV02\Deploy (read for GG-SRV-Helpdesk and Domain Admins), service account svc-web
      A     : no delegation path - removes any RBCD entry on SRV02 (classic double-hop failure)
      B     : registers HTTP/srv01.corp.example.com and HTTP/SRV01 on svc-web (duplicate/misplaced SPN)
      D     : JEA endpoint FileOps on SRV01 that runs as a virtual account and must read \\SRV02\Deploy
      E     : runs a harmless Base64-encoded command on SRV01 for the forensics task
      F     : enables CredSSP server role on SRV01 and client role on MGMT01 (the "quick fix" to remove)
    Fault C (connecting by IP) needs no injection. Every change honours -WhatIf.

.PARAMETER Fault
    Setup, A, B, D, E or F.

.EXAMPLE
    .\Invoke-LabRemotingFault.ps1 -Fault Setup -WhatIf

.NOTES
    Lab: win-lab-01-02-03-remoting-security-troubleshooting. Validation status: static review - not executed.
    Students should not read this script before the diagnosis.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Setup', 'A', 'B', 'D', 'E', 'F')]
    [string]$Fault
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$srv01 = 'srv01.corp.example.com'
$srv02 = 'srv02.corp.example.com'

switch ($Fault) {
    'Setup' {
        if ($PSCmdlet.ShouldProcess($srv02, 'Create C:\Deploy and share Deploy')) {
            Invoke-Command -ComputerName $srv02 -ScriptBlock {
                $null = New-Item -Path C:\Deploy -ItemType Directory -Force
                Set-Content -Path C:\Deploy\readme.txt -Value 'Deployment share - lab 01-02-03'
                if (-not (Get-SmbShare -Name Deploy -ErrorAction SilentlyContinue)) {
                    $null = New-SmbShare -Name Deploy -Path C:\Deploy -ReadAccess 'CORP\GG-SRV-Helpdesk', 'CORP\Domain Admins'
                }
                icacls C:\Deploy /grant 'CORP\GG-SRV-Helpdesk:(OI)(CI)RX' | Out-Null
            }
        }
        if (-not (Get-ADUser -Filter "SamAccountName -eq 'svc-web'") -and $PSCmdlet.ShouldProcess('svc-web', 'Create service account (password prompted)')) {
            $pw = Read-Host -Prompt 'Password for CORP\svc-web (lab only)' -AsSecureString
            New-ADUser -Name svc-web -SamAccountName svc-web -AccountPassword $pw -Enabled $true -Path 'OU=Lab,DC=corp,DC=example,DC=com'
        }
    }
    'A' {
        if ($PSCmdlet.ShouldProcess('SRV02', 'Clear PrincipalsAllowedToDelegateToAccount')) {
            Set-ADComputer -Identity SRV02 -PrincipalsAllowedToDelegateToAccount $null
        }
    }
    'B' {
        if ($PSCmdlet.ShouldProcess('svc-web', 'Add SPNs HTTP/srv01.corp.example.com and HTTP/SRV01')) {
            Set-ADUser -Identity svc-web -ServicePrincipalNames @{ Add = 'HTTP/srv01.corp.example.com', 'HTTP/SRV01' }
        }
    }
    'D' {
        if ($PSCmdlet.ShouldProcess($srv01, 'Register JEA endpoint FileOps (virtual account)')) {
            Invoke-Command -ComputerName $srv01 -ScriptBlock {
                $mod = 'C:\Program Files\WindowsPowerShell\Modules\LabJEA'
                $rc = Join-Path $mod 'RoleCapabilities\FileOps.psrc'
                $null = New-Item -Path (Split-Path $rc) -ItemType Directory -Force
                if (-not (Test-Path (Join-Path $mod 'LabJEA.psd1'))) { New-ModuleManifest -Path (Join-Path $mod 'LabJEA.psd1') }
                New-PSRoleCapabilityFile -Path $rc -VisibleCmdlets 'Get-ChildItem', 'Get-Content', 'Test-Path'
                New-PSSessionConfigurationFile -Path C:\ProgramData\JEA\FileOps.pssc -SessionType RestrictedRemoteServer `
                    -RunAsVirtualAccount -TranscriptDirectory C:\ProgramData\JEA\Transcripts `
                    -RoleDefinitions @{ 'CORP\GG-SRV-Helpdesk' = @{ RoleCapabilities = 'FileOps' } }
                Register-PSSessionConfiguration -Name FileOps -Path C:\ProgramData\JEA\FileOps.pssc -Force | Out-Null
            }
        }
    }
    'E' {
        $cmd = "Get-Process | Sort-Object CPU -Descending | Select-Object -First 3; Write-Output 'lab-01-02-03 marker'"
        $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
        if ($PSCmdlet.ShouldProcess($srv01, 'Run a harmless encoded command for the forensics task')) {
            Invoke-Command -ComputerName $srv01 -ScriptBlock { powershell.exe -NoProfile -EncodedCommand $using:enc | Out-Null }
        }
    }
    'F' {
        if ($PSCmdlet.ShouldProcess("$srv01 / MGMT01", 'Enable CredSSP server and client roles')) {
            Invoke-Command -ComputerName $srv01 -ScriptBlock { Enable-WSManCredSSP -Role Server -Force | Out-Null }
            Enable-WSManCredSSP -Role Client -DelegateComputer $srv01 -Force | Out-Null
        }
    }
}
