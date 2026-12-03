<#
.SYNOPSIS
    Client-side, read-only checks that explain why KES policy settings may not be applied.

.DESCRIPTION
    Policy settings reach KES only if the chain works: Network Agent connected and
    synchronizing -> KES running -> profile activation data correct. The script checks the
    local end of that chain:
      * Network Agent (klnagent) and KES (avp) service state
      * Connection result from klnagchk.exe (server address and "OK" line)
      * Windows Security Center registration of the antivirus product, decoding productState
        into Enabled / UpToDate (Microsoft Defender should be passive or off when KES is active)
      * Whether the currently logged-on user is a member of the AD group used by a profile
        activation rule (from the user's Kerberos token, so a fresh logon is required after
        a membership change)
    The KSC console remains the authority for which policy and profiles are active
    (device properties > Applications > KES). Nothing is modified.

.PARAMETER ProfileGroup
    AD group used by the profile activation rule (DOMAIN\Group).

.PARAMETER KlnagchkPath
    Full path of klnagchk.exe (default Network Agent folder on 64-bit Windows; may differ).

.EXAMPLE
    .\Test-KscPolicyApplication.ps1

.EXAMPLE
    .\Test-KscPolicyApplication.ps1 -ProfileGroup 'CORP\GG-Kiosk-Devices'

.NOTES
    Lab: ksc-lab-03-01-policy-profiles-and-tasks. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$ProfileGroup = 'CORP\GG-Developers',
    [string]$KlnagchkPath = (Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath 'Kaspersky Lab\NetworkAgent\klnagchk.exe')
)

$ErrorActionPreference = 'Stop'
$out = [ordered]@{ Computer = $env:COMPUTERNAME }

foreach ($n in 'klnagent', 'avp') {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    $out["Service_$n"] = if ($s) { [string]$s.Status } else { 'NotInstalled' }
}

if (Test-Path -LiteralPath $KlnagchkPath) {
    $text = (& $KlnagchkPath 2>&1 | ForEach-Object { $_.ToString() }) -join "`n"
    $m = [regex]::Match($text, "Administration Server address:\s*'?([^'\r\n]+)'?", 'IgnoreCase')
    $out.AgentServer = if ($m.Success) { $m.Groups[1].Value } else { 'unparsed' }
    $out.AgentConnected = [regex]::IsMatch($text, '(Checking connection|Attempt to connect).*Administration Server.*\.\.\.\s*OK', 'IgnoreCase')
}
else {
    $out.AgentServer = 'klnagchk not found'
    $out.AgentConnected = $false
}

$av = Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue
$out.SecurityCenter = if ($av) {
    ($av | ForEach-Object {
            $hex = '{0:x6}' -f [int]$_.productState
            $enabled = $hex.Substring(2, 2) -in @('10', '11')
            $upToDate = $hex.Substring(4, 2) -eq '00'
            '{0} [enabled={1}, upToDate={2}]' -f $_.displayName, $enabled, $upToDate
        }) -join '; '
}
else { 'no AntiVirusProduct entries (Server SKU has no Security Center)' }

$groups = [System.Security.Principal.WindowsIdentity]::GetCurrent().Groups | ForEach-Object {
    try { $_.Translate([System.Security.Principal.NTAccount]).Value } catch { $_.Value }
}
$out.UserName = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$out.InProfileGroup = $groups -contains $ProfileGroup

$result = [pscustomobject]$out
$result | Format-List | Out-String | Write-Output

if ($result.Service_klnagent -ne 'Running' -or -not $result.AgentConnected) {
    Write-Warning 'Network Agent is not connected: policies cannot be delivered. Fix connectivity first (module 02 / TS-KSC-001).'
}
if ($result.Service_avp -ne 'Running') {
    Write-Warning 'KES service is not running: nothing can apply the policy.'
}
if (-not $result.InProfileGroup) {
    Write-Warning "Current user is not in $ProfileGroup (token). A profile using this group will not activate for this owner."
}
