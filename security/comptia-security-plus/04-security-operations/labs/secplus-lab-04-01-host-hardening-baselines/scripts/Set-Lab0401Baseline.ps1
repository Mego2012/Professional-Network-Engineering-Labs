<#
.SYNOPSIS
  Lab 04-01: create and link a workstation security baseline GPO and an AppLocker audit policy.
.NOTES
  Run on DC01 (Windows Server 2022/2025 evaluation) as a Domain Admin in the lab domain corp.example.com.
  Static review only — not executed while writing the lab.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$GpoName = 'SEC-Workstation-Baseline',
    [string]$TargetOU = 'OU=Workstations,DC=corp,DC=example,DC=com'
)
Import-Module GroupPolicy -ErrorAction Stop

$gpo = Get-GPO -Name $GpoName -ErrorAction SilentlyContinue
if (-not $gpo) { $gpo = New-GPO -Name $GpoName -Comment 'Lab 04-01 baseline (CIS-inspired subset)' }

$settings = @(
    # Disable LLMNR (name-poisoning risk)
    @{ Key = 'HKLM\Software\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Type = 'DWord'; Value = 0 },
    # Disable SMBv1 client driver start
    @{ Key = 'HKLM\SYSTEM\CurrentControlSet\Services\mrxsmb10'; Name = 'Start'; Type = 'DWord'; Value = 4 },
    # Require SMB signing on the client
    @{ Key = 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name = 'RequireSecuritySignature'; Type = 'DWord'; Value = 1 },
    # PowerShell script block logging (feeds the SIEM in later labs)
    @{ Key = 'HKLM\Software\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'; Name = 'EnableScriptBlockLogging'; Type = 'DWord'; Value = 1 },
    # Microsoft Defender Antivirus: keep real-time protection on
    @{ Key = 'HKLM\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'; Name = 'DisableRealtimeMonitoring'; Type = 'DWord'; Value = 0 }
)
foreach ($s in $settings) {
    if ($PSCmdlet.ShouldProcess("$($s.Key)\$($s.Name)", "Set to $($s.Value)")) {
        Set-GPRegistryValue -Name $GpoName -Key $s.Key -ValueName $s.Name -Type $s.Type -Value $s.Value | Out-Null
    }
}

if (-not ((Get-GPInheritance -Target $TargetOU).GpoLinks.DisplayName -contains $GpoName)) {
    New-GPLink -Name $GpoName -Target $TargetOU -LinkEnabled Yes | Out-Null
}

# AppLocker: build an AUDIT-only policy from the default rules plus publisher rules for a reference machine.
# Generate the XML on CL01 first:  Get-AppLockerFileInformation -Directory 'C:\Program Files' -Recurse |
#   New-AppLockerPolicy -RuleType Publisher,Hash -User Everyone -Optimize -Xml | Out-File C:\Lab\applocker.xml
$xmlPath = 'C:\Lab\applocker.xml'
if (Test-Path $xmlPath) {
    [xml]$policy = Get-Content $xmlPath
    foreach ($rc in $policy.AppLockerPolicy.RuleCollection) { $rc.EnforcementMode = 'AuditOnly' }
    $policy.Save($xmlPath)
    Set-AppLockerPolicy -XmlPolicy $xmlPath -Ldap "LDAP://CN={$($gpo.Id)},CN=Policies,CN=System,DC=corp,DC=example,DC=com" -Merge
}
Get-GPOReport -Name $GpoName -ReportType Html -Path "C:\Lab\$GpoName.html"
Write-Output "GPO '$GpoName' configured and linked to $TargetOU. Report: C:\Lab\$GpoName.html"
