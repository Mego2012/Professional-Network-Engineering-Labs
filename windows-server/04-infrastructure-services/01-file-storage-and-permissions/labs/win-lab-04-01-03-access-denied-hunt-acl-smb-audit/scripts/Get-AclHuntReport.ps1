#Requires -Version 5.1
<#
.SYNOPSIS
    Read-only evidence collector for lab 04-01-03 (run elevated on SRV-FS01, or -ClientOnly on CL01).

.DESCRIPTION
    Server mode: per folder owner, protection (inheritance), ACEs with unresolved SIDs flagged, share permissions,
    share/server encryption settings, audit policy for the file subcategories and the latest failure events
    4656/4663 (object access) and 5145 (detailed file share) for -User.
    -ClientOnly: tests the UNC paths as the logged-on user and prints the user's group SIDs (whoami /groups).

.PARAMETER Root
    Share folder (default E:\Projects).

.PARAMETER User
    Account name to filter Security events (default: all).

.PARAMETER ClientOnly
    Client-side checks only.

.EXAMPLE
    .\Get-AclHuntReport.ps1 -User svc-report

.EXAMPLE
    .\Get-AclHuntReport.ps1 -ClientOnly

.NOTES
    Lab: win-lab-04-01-03-access-denied-hunt-acl-smb-audit. Static review only - not executed on an emulator.
#>
[CmdletBinding()]
param(
    [string]$Root = 'E:\Projects',
    [string]$User,
    [switch]$ClientOnly
)

if ($ClientOnly) {
    foreach ($sub in '', 'Alpha', 'Beta', 'Reports') {
        $unc = "\\srv-fs01.corp.example.com\Projects\$sub"
        $ok = $true
        try { Get-ChildItem -Path $unc -ErrorAction Stop | Out-Null } catch { $ok = $false; $msg = $_.Exception.Message }
        [pscustomobject]@{ Path = $unc; Access = $(if ($ok) { 'OK' } else { $msg }) }
    }
    & whoami.exe /groups /fo csv | ConvertFrom-Csv | Where-Object 'Group Name' -match 'Projects|Reporting' |
        Format-Table 'Group Name', SID -AutoSize
    return
}

Write-Output '== NTFS'
foreach ($p in $Root, "$Root\Alpha", "$Root\Beta", "$Root\Reports") {
    try { $acl = Get-Acl -Path $p -ErrorAction Stop } catch { Write-Output "$p : cannot read ACL - $($_.Exception.Message)"; continue }
    $aces = $acl.Access | ForEach-Object {
        $id = $_.IdentityReference.Value
        $flag = if ($id -match '^S-1-5-21-') { ' [UNRESOLVED SID]' } else { '' }
        '{0}{1} {2} {3}{4}' -f $id, $flag, $_.AccessControlType, $_.FileSystemRights, $(if ($_.IsInherited) { ' (inherited)' } else { '' })
    }
    [pscustomobject]@{ Path = $p; Owner = $acl.Owner; Protected = $acl.AreAccessRulesProtected; Aces = ($aces -join '; ') } | Format-List
}

Write-Output '== Share'
Get-SmbShareAccess -Name 'Projects' | Format-Table AccountName, AccessControlType, AccessRight -AutoSize
Get-SmbShare -Name 'Projects' | Format-List Name, Path, FolderEnumerationMode, EncryptData
Get-SmbServerConfiguration | Format-List EncryptData, RejectUnencryptedAccess, RequireSecuritySignature, EnableSMB1Protocol

Write-Output '== Audit policy'
& auditpol.exe /get /subcategory:"File System,File Share,Detailed File Share"

Write-Output '== Latest failure events (Security 4656/4663/5145)'
$ev = Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4656, 4663, 5145; StartTime = (Get-Date).AddHours(-2) } -MaxEvents 200 -ErrorAction SilentlyContinue |
    Where-Object { $_.Keywords -band 0x10000000000000 }
if ($User) { $ev = $ev | Where-Object { $_.Message -match [regex]::Escape($User) } }
$ev | Select-Object -First 10 TimeCreated, Id, @{ n = 'Summary'; e = { ($_.Message -split "`n")[0] } } | Format-Table -Wrap
