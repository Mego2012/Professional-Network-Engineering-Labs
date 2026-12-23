<#
.SYNOPSIS
    Read-only check for common Windows privilege-escalation misconfigurations (lab 03-05).
.DESCRIPTION
    Runs as a standard user. Reports: services with unquoted paths containing spaces and the
    ACL of each folder in that path, AlwaysInstallElevated in HKLM and HKCU, local Administrators
    members, UAC settings, and pending/installed updates summary.
.EXAMPLE
    .\Find-LabWindowsPrivEsc.ps1 | Tee-Object C:\LabReports\privesc-before.txt
#>
[CmdletBinding()]
param()

'== Services with unquoted paths that contain spaces =='
$services = Get-CimInstance -ClassName Win32_Service | Where-Object {
    $_.PathName -and $_.PathName -notmatch '^\s*"' -and ($_.PathName -split '\.exe')[0] -match ' '
}
foreach ($s in $services) {
    [pscustomobject]@{ Name = $s.Name; StartMode = $s.StartMode; RunAs = $s.StartName; Path = $s.PathName } | Format-List
    $exe = ($s.PathName -split '\.exe')[0] + '.exe'
    $parts = $exe -split '\\'
    for ($i = 1; $i -lt $parts.Count - 1; $i++) {
        $folder = ($parts[0..$i] -join '\')
        if (Test-Path -LiteralPath $folder) {
            $writable = (Get-Acl -LiteralPath $folder).Access | Where-Object {
                $_.IdentityReference -match 'Users|Everyone|Authenticated Users' -and
                $_.FileSystemRights -match 'Write|Modify|FullControl' -and $_.AccessControlType -eq 'Allow'
            }
            if ($writable) { "  WRITABLE by non-admins: $folder ($($writable.IdentityReference -join ', '))" }
        }
    }
}

'== AlwaysInstallElevated (both = 1 means any user can install MSI packages as SYSTEM) =='
foreach ($k in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Installer', 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Installer') {
    $v = (Get-ItemProperty -Path $k -Name AlwaysInstallElevated -ErrorAction SilentlyContinue).AlwaysInstallElevated
    "  {0} = {1}" -f $k, $(if ($null -eq $v) { 'not set' } else { $v })
}

'== Local Administrators =='
Get-LocalGroupMember -Group Administrators | Select-Object Name, ObjectClass, PrincipalSource | Format-Table -AutoSize

'== UAC =='
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' |
    Select-Object EnableLUA, ConsentPromptBehaviorAdmin, PromptOnSecureDesktop | Format-List

'== Newest installed updates =='
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 3 HotFixID, InstalledOn | Format-Table -AutoSize
