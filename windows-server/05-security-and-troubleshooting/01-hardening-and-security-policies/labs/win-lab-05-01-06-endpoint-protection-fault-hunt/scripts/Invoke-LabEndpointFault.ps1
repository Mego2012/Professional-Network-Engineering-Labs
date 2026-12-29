#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - injects the six faults of win-lab-05-01-06. Run on SRV01 (F1, F2, F4), DC01 (F3, F6); F5 is a
    Hyper-V host step that is printed, not executed.
.DESCRIPTION
    F1 Base policy re-deployed without rule option 17 (Allow Supplemental Policies) - LOB supplemental ignored
    F2 Rogue supplemental policy 'Helpdesk Tools' allows C:\Lab\Unapproved\tool.exe by hash
    F3 GPO 'Legacy Desktop Settings' (link order 1 on OU=Servers) sets EnableSmartScreen = 0
    F4 Scheduled task 'DownloadsCleanup' runs Unblock-File on all users' Downloads every 15 minutes
    F5 Host: Secure Boot disabled on the SRV01 VM (VBS requirements no longer met)
    F6 GPO 'Legacy Desktop Settings' also sets Credential Guard (LsaCfgFlags) = 0
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault,
    [string] $Work = 'C:\Lab\AppControl',
    [string] $DomainDn = 'DC=corp,DC=example,DC=com'
)
$ErrorActionPreference = 'Stop'
$legacy = 'Legacy Desktop Settings'

function Get-LegacyGpo {
    $g = Get-GPO -Name $legacy -ErrorAction SilentlyContinue
    if (-not $g) {
        $g = New-GPO -Name $legacy -Comment 'Imported from old domain - do not edit'
        New-GPLink -Name $legacy -Target "OU=Servers,$DomainDn" -Order 1 | Out-Null
    }
    $g
}

foreach ($f in $Fault) {
    switch ($f) {
        'F1' {
            $xml = Join-Path $Work 'LabBase-Audit.xml'
            if ($PSCmdlet.ShouldProcess($xml, 'Remove option 17 and redeploy')) {
                Set-RuleOption -FilePath $xml -Option 17 -Delete
                $id = ([xml](Get-Content $xml)).SiPolicy.PolicyID
                CiTool.exe --update-policy (ConvertFrom-CIPolicy -XmlFilePath $xml -BinaryFilePath (Join-Path $Work "$id.cip")) --json | Out-Null
            }
        }
        'F2' {
            $base = ([xml](Get-Content (Join-Path $Work 'LabBase-Audit.xml'))).SiPolicy.PolicyID
            $sup = Join-Path $Work 'Helpdesk.xml'
            if ($PSCmdlet.ShouldProcess($sup, 'Rogue supplemental policy')) {
                New-CIPolicy -FilePath $sup -ScanPath 'C:\Lab\Unapproved' -Level Hash -UserPEs -MultiplePolicyFormat
                Set-CIPolicyIdInfo -FilePath $sup -PolicyName 'Helpdesk Tools' -SupplementsBasePolicyID $base | Out-Null
                $id = ([xml](Get-Content $sup)).SiPolicy.PolicyID
                CiTool.exe --update-policy (ConvertFrom-CIPolicy -XmlFilePath $sup -BinaryFilePath (Join-Path $Work "$id.cip")) --json | Out-Null
            }
        }
        'F3' {
            if ($PSCmdlet.ShouldProcess($legacy, 'EnableSmartScreen = 0')) {
                Get-LegacyGpo | Out-Null
                Set-GPRegistryValue -Name $legacy -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' -ValueName EnableSmartScreen -Type DWord -Value 0 | Out-Null
            }
        }
        'F4' {
            if ($PSCmdlet.ShouldProcess('DownloadsCleanup', 'Register MOTW-stripping task')) {
                $cmd = 'Get-ChildItem C:\Users\*\Downloads -File -Recurse -ErrorAction SilentlyContinue | Unblock-File'
                $act = New-ScheduledTaskAction -Execute powershell.exe -Argument "-NoProfile -Command `"$cmd`""
                $trg = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 15)
                Register-ScheduledTask -TaskName DownloadsCleanup -Action $act -Trigger $trg -User SYSTEM -Force | Out-Null
            }
        }
        'F5' { Write-Output 'F5 (Hyper-V host): Stop-VM SRV01; Set-VMFirmware SRV01 -EnableSecureBoot Off; Start-VM SRV01' }
        'F6' {
            if ($PSCmdlet.ShouldProcess($legacy, 'Credential Guard disabled by policy')) {
                Get-LegacyGpo | Out-Null
                Set-GPRegistryValue -Name $legacy -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard' -ValueName LsaCfgFlags -Type DWord -Value 0 | Out-Null
            }
        }
    }
    Write-Output "Injected $f"
}
