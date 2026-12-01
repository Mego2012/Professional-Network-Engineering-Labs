#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds department folders, AGDLP groups, NTFS ACLs, SMB shares and FSRM policy on SRV-FS01.

.DESCRIPTION
    For each department:
      - global role group G-<Dept> and domain local groups DL-FS-<Dept>-Modify / -Read (G nested in Modify)
      - folder <Root>\<Dept> with inheritance broken and explicit ACEs
    Then:
      - share 'Departments' (ABE, EncryptData, CachingMode None) and 'Home$' (ABE)
      - SMB1 disabled, signing required
      - FSRM quota templates, department quotas, home auto-apply quota,
        file group 'Lab Blocked Media', active file screen with IT exception.

.PARAMETER Root
    Root folder for department data. Default E:\Shares.

.PARAMETER HomeRoot
    Root folder for home folders. Default E:\Home.

.PARAMETER Department
    Department names.

.PARAMETER GroupOU
    DN of the OU where groups are created.

.EXAMPLE
    .\New-LabDepartmentShare.ps1 -Root 'E:\Shares' -Department Finance,HR,IT -WhatIf

.NOTES
    Lab: win-lab-04-01-ntfs-fsrm-abe. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z]:\\')][string]$Root = 'E:\Shares',
    [ValidatePattern('^[A-Za-z]:\\')][string]$HomeRoot = 'E:\Home',
    [ValidateCount(1, 20)][ValidatePattern('^[A-Za-z0-9]+$')][string[]]$Department = @('Finance', 'HR', 'IT'),
    [ValidatePattern('^OU=.+,DC=.+$')][string]$GroupOU = 'OU=Groups,DC=corp,DC=example,DC=com'
)

$ErrorActionPreference = 'Stop'
foreach ($f in 'FS-Resource-Manager', 'RSAT-AD-PowerShell') {
    if (-not (Get-WindowsFeature -Name $f).Installed -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install $f")) {
        Install-WindowsFeature -Name $f -IncludeManagementTools | Out-Null
    }
}
Import-Module ActiveDirectory
$netbios = (Get-ADDomain).NetBIOSName

$FSR = [System.Security.AccessControl.FileSystemRights]
$OICI = [System.Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
$NoInherit = [System.Security.AccessControl.InheritanceFlags]::None
$NoProp = [System.Security.AccessControl.PropagationFlags]::None
$InheritOnly = [System.Security.AccessControl.PropagationFlags]::InheritOnly

function New-LabAce {
    param([string]$Identity, $Rights, $Inherit = $OICI, $Propagation = $NoProp)
    [System.Security.AccessControl.FileSystemAccessRule]::new($Identity, $Rights, $Inherit, $Propagation, 'Allow')
}

function Set-LabExplicitAcl {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path, [System.Security.AccessControl.FileSystemAccessRule[]]$Rule)
    if ($PSCmdlet.ShouldProcess($Path, 'Replace ACL (inheritance disabled)')) {
        $acl = Get-Acl -Path $Path
        $acl.SetAccessRuleProtection($true, $false)
        foreach ($existing in @($acl.Access)) { [void]$acl.RemoveAccessRule($existing) }
        foreach ($r in $Rule) { $acl.AddAccessRule($r) }
        Set-Acl -Path $Path -AclObject $acl
    }
}

function New-LabGroup {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Scope)
    if (-not (Get-ADGroup -Filter "Name -eq '$Name'") -and $PSCmdlet.ShouldProcess($Name, "Create $Scope group")) {
        New-ADGroup -Name $Name -GroupScope $Scope -GroupCategory Security -Path $GroupOU
    }
}

$baseRules = @(
    (New-LabAce 'BUILTIN\Administrators' $FSR::FullControl),
    (New-LabAce 'NT AUTHORITY\SYSTEM' $FSR::FullControl)
)

# Root folders
foreach ($p in $Root, $HomeRoot) {
    if (-not (Test-Path -Path $p) -and $PSCmdlet.ShouldProcess($p, 'Create folder')) { New-Item -Path $p -ItemType Directory | Out-Null }
}
Set-LabExplicitAcl -Path $Root -Rule ($baseRules + (New-LabAce "$netbios\Domain Users" $FSR::ReadAndExecute $NoInherit))
Set-LabExplicitAcl -Path $HomeRoot -Rule ($baseRules + @(
        (New-LabAce 'CREATOR OWNER' $FSR::FullControl $OICI $InheritOnly),
        (New-LabAce "$netbios\Domain Users" ($FSR::ReadAndExecute -bor $FSR::CreateDirectories) $NoInherit)
    ))

# Departments
foreach ($dept in $Department) {
    New-LabGroup -Name "G-$dept" -Scope Global
    New-LabGroup -Name "DL-FS-$dept-Modify" -Scope DomainLocal
    New-LabGroup -Name "DL-FS-$dept-Read" -Scope DomainLocal
    if (-not $WhatIfPreference -and -not (Get-ADGroupMember -Identity "DL-FS-$dept-Modify" | Where-Object Name -eq "G-$dept")) {
        Add-ADGroupMember -Identity "DL-FS-$dept-Modify" -Members "G-$dept"
    }
    $path = Join-Path -Path $Root -ChildPath $dept
    if (-not (Test-Path -Path $path) -and $PSCmdlet.ShouldProcess($path, 'Create folder')) { New-Item -Path $path -ItemType Directory | Out-Null }
    Set-LabExplicitAcl -Path $path -Rule ($baseRules + @(
            (New-LabAce "$netbios\DL-FS-$dept-Modify" $FSR::Modify),
            (New-LabAce "$netbios\DL-FS-$dept-Read" $FSR::ReadAndExecute)
        ))
}

# Shares and SMB hardening
$shares = @(
    @{ Name = 'Departments'; Path = $Root; Encrypt = $true },
    @{ Name = 'Home$'; Path = $HomeRoot; Encrypt = $true }
)
foreach ($s in $shares) {
    if (-not (Get-SmbShare -Name $s.Name -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($s.Name, "Create share on $($s.Path)")) {
        New-SmbShare -Name $s.Name -Path $s.Path -FullAccess 'NT AUTHORITY\Authenticated Users' `
            -FolderEnumerationMode AccessBased -EncryptData $s.Encrypt -CachingMode None | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Disable SMB1, require signing')) {
    Set-SmbServerConfiguration -EnableSMB1Protocol $false -RequireSecuritySignature $true -Confirm:$false
}

# FSRM
Import-Module FileServerResourceManager
$warn = New-FsrmAction -Type Event -EventType Warning -Body 'Quota for [Quota Path] has reached [Quota Threshold]% of [Quota Limit MB] MB.'
$threshold = New-FsrmQuotaThreshold -Percentage 85 -Action $warn
$templates = @{ 'Dept 500 MB Hard' = 500MB; 'Dept 1 GB Hard' = 1GB; 'Home 200 MB Hard' = 200MB }
foreach ($name in $templates.Keys) {
    if (-not (Get-FsrmQuotaTemplate -Name $name -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($name, 'Create quota template')) {
        New-FsrmQuotaTemplate -Name $name -Size $templates[$name] -Threshold $threshold | Out-Null
    }
}
foreach ($dept in $Department) {
    $path = Join-Path -Path $Root -ChildPath $dept
    if (-not (Get-FsrmQuota -Path $path -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($path, 'Apply quota Dept 500 MB Hard')) {
        New-FsrmQuota -Path $path -Template 'Dept 500 MB Hard' | Out-Null
    }
}
if (-not (Get-FsrmAutoQuota -Path $HomeRoot -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($HomeRoot, 'Auto-apply Home 200 MB Hard')) {
    New-FsrmAutoQuota -Path $HomeRoot -Template 'Home 200 MB Hard' | Out-Null
}
if (-not (Get-FsrmFileGroup -Name 'Lab Blocked Media' -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('Lab Blocked Media', 'Create file group')) {
    New-FsrmFileGroup -Name 'Lab Blocked Media' -IncludePattern @('*.mp3', '*.mp4', '*.mkv', '*.avi', '*.iso') | Out-Null
}
if (-not (Get-FsrmFileScreen -Path $Root -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($Root, 'Create active file screen')) {
    $screenEvent = New-FsrmAction -Type Event -EventType Warning -Body '[Source Io Owner] tried to save [Source File Path] (blocked group [Violated File Group]).'
    New-FsrmFileScreen -Path $Root -IncludeGroup 'Lab Blocked Media', 'Executable Files' -Active -Notification $screenEvent | Out-Null
}
$itPath = Join-Path -Path $Root -ChildPath 'IT'
if ((Test-Path -Path $itPath) -and -not (Get-FsrmFileScreenException -Path $itPath -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($itPath, 'Allow executables (file screen exception)')) {
        New-FsrmFileScreenException -Path $itPath -IncludeGroup 'Executable Files' | Out-Null
    }
}

Get-SmbShare -Name Departments, 'Home$' -ErrorAction SilentlyContinue |
    Format-Table Name, Path, FolderEnumerationMode, EncryptData, CachingMode -AutoSize
