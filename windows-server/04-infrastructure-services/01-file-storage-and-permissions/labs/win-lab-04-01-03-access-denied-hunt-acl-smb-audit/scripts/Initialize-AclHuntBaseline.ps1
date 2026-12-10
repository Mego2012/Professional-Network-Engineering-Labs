#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds the healthy baseline of lab 04-01-03 (run -Role DC on DC01, then -Role FileServer on SRV-FS01).

.DESCRIPTION
    DC         : OU=Lab Users, users proj.user1 and svc-report (passwords prompted with Read-Host -AsSecureString),
                 global groups G-Projects / G-Reporting, domain-local groups DL-Projects-Modify / DL-Projects-Read (AGDLP).
    FileServer : E:\Projects with Alpha, Beta, Reports; protected root ACL (SYSTEM, Administrators, CREATOR OWNER,
                 DL-Projects-Modify Modify, DL-Projects-Read Read & Execute); share Projects (Authenticated Users Change,
                 Administrators Full, ABE); SACL auditing failures for Everyone; audit policy File System, File Share and
                 Detailed File Share.
    Honours -WhatIf.

.PARAMETER Role
    DC or FileServer.

.PARAMETER Root
    Folder for the share (default E:\Projects on the data disk).

.EXAMPLE
    .\Initialize-AclHuntBaseline.ps1 -Role DC

.EXAMPLE
    .\Initialize-AclHuntBaseline.ps1 -Role FileServer -WhatIf

.NOTES
    Lab: win-lab-04-01-03-access-denied-hunt-acl-smb-audit. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('DC', 'FileServer')]
    [string]$Role,
    [string]$Root = 'E:\Projects'
)

$ErrorActionPreference = 'Stop'

if ($Role -eq 'DC') {
    Import-Module ActiveDirectory
    $base = (Get-ADDomain).DistinguishedName
    $ou = "OU=Lab Users,$base"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$ou'") -and $PSCmdlet.ShouldProcess($ou, 'Create OU')) {
        New-ADOrganizationalUnit -Name 'Lab Users' -Path $base
    }
    foreach ($g in @(@('G-Projects', 'Global'), @('G-Reporting', 'Global'), @('DL-Projects-Modify', 'DomainLocal'), @('DL-Projects-Read', 'DomainLocal'))) {
        if (-not (Get-ADGroup -Filter "Name -eq '$($g[0])'") -and $PSCmdlet.ShouldProcess($g[0], 'Create group')) {
            New-ADGroup -Name $g[0] -GroupScope $g[1] -GroupCategory Security -Path $ou
        }
    }
    foreach ($u in @(@('proj.user1', 'G-Projects'), @('svc-report', 'G-Reporting'))) {
        if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u[0])'") -and $PSCmdlet.ShouldProcess($u[0], 'Create user')) {
            $pw = Read-Host -AsSecureString -Prompt "Password for $($u[0])"
            New-ADUser -Name $u[0] -SamAccountName $u[0] -UserPrincipalName "$($u[0])@$((Get-ADDomain).DNSRoot)" `
                -Path $ou -AccountPassword $pw -Enabled $true
        }
        if ($PSCmdlet.ShouldProcess("$($u[0]) -> $($u[1])", 'Add group member')) { Add-ADGroupMember -Identity $u[1] -Members $u[0] }
    }
    if ($PSCmdlet.ShouldProcess('AGDLP nesting', 'G-Projects -> DL-Projects-Modify, G-Reporting -> DL-Projects-Read')) {
        Add-ADGroupMember -Identity 'DL-Projects-Modify' -Members 'G-Projects'
        Add-ADGroupMember -Identity 'DL-Projects-Read' -Members 'G-Reporting'
    }
    return
}

# FileServer ------------------------------------------------------------------------------
$dom = $env:USERDOMAIN
foreach ($p in $Root, "$Root\Alpha", "$Root\Beta", "$Root\Reports") {
    if (-not (Test-Path $p) -and $PSCmdlet.ShouldProcess($p, 'Create folder')) { New-Item -Path $p -ItemType Directory | Out-Null }
}
if ($PSCmdlet.ShouldProcess($Root, 'Set protected root ACL (icacls)')) {
    & icacls.exe $Root /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'BUILTIN\Administrators:(OI)(CI)F' 'CREATOR OWNER:(OI)(CI)(IO)F' `
        "$dom\DL-Projects-Modify:(OI)(CI)M" "$dom\DL-Projects-Read:(OI)(CI)RX" | Out-Null
    foreach ($sub in 'Alpha', 'Beta', 'Reports') {
        Set-Content -Path "$Root\$sub\readme.txt" -Value "Lab sample in $sub"
        & icacls.exe "$Root\$sub" /reset /T | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess($Root, 'Add SACL: Everyone, failures, full control')) {
    $acl = Get-Acl -Path $Root -Audit
    $rule = New-Object System.Security.AccessControl.FileSystemAuditRule('Everyone', 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Failure')
    $acl.AddAuditRule($rule)
    Set-Acl -Path $Root -AclObject $acl
}
if (-not (Get-SmbShare -Name 'Projects' -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('Projects', 'Create share')) {
    New-SmbShare -Name 'Projects' -Path $Root -ChangeAccess 'NT AUTHORITY\Authenticated Users' -FullAccess 'BUILTIN\Administrators' `
        -FolderEnumerationMode AccessBased | Out-Null
}
if ($PSCmdlet.ShouldProcess('Audit policy', 'Enable File System, File Share, Detailed File Share')) {
    & auditpol.exe /set /subcategory:"File System" /success:enable /failure:enable | Out-Null
    & auditpol.exe /set /subcategory:"File Share" /failure:enable | Out-Null
    & auditpol.exe /set /subcategory:"Detailed File Share" /failure:enable | Out-Null
}
& icacls.exe $Root
Get-SmbShareAccess -Name 'Projects' -ErrorAction SilentlyContinue | Format-Table AccountName, AccessControlType, AccessRight -AutoSize
