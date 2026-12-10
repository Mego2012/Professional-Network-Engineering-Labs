#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    FSRM classification, file management task, storage report and shadow copies for F:\Data (lab 04-01-02).

.DESCRIPTION
    1. Installs FS-Resource-Manager, creates F:\Data\{Public,Projects}, F:\Quarantine and sample files.
    2. Classification property 'Confidentiality' (ordered list Confidential > Internal > Public).
    3. Rules: Folder Classifier sets Public on F:\Data\Public; Content Classifier sets Confidential on any file
       containing the string CONFIDENTIAL. Runs classification and waits for it.
    4. File management job: files under F:\Data\Public classified Confidential are moved (expiration) to F:\Quarantine
       nightly at 02:00.
    5. Interactive storage report (FilesByProperty on Confidentiality, LargeFiles >= 5 MB).
    6. Shadow copy storage (10 %) on F: and one shadow copy now; share 'Data' with SMB encryption and ABE.
    Honours -WhatIf.

.PARAMETER SmtpServer
    Optional SMTP relay for FSRM notifications (lab default: none configured).

.EXAMPLE
    .\Set-LabFsrmClassification.ps1 -WhatIf

.NOTES
    Lab: win-lab-04-01-02-disks-fsrm-classification-smb-quic. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$SmtpServer
)

$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ShouldProcess('FS-Resource-Manager', 'Install feature')) {
    Install-WindowsFeature -Name FS-Resource-Manager -IncludeManagementTools | Out-Null
}
if ($WhatIfPreference) { Write-Output 'WhatIf: remaining FSRM steps skipped (module not loaded yet).'; return }
Import-Module FileServerResourceManager

# 1. Folders and samples -----------------------------------------------------------------
foreach ($p in 'F:\Data\Public', 'F:\Data\Projects', 'F:\Quarantine') { New-Item -Path $p -ItemType Directory -Force | Out-Null }
Set-Content -Path 'F:\Data\Public\menu.txt' -Value 'Canteen menu - week 3'
Set-Content -Path 'F:\Data\Public\salaries.txt' -Value 'CONFIDENTIAL - salary bands 2026 (lab sample)'
Set-Content -Path 'F:\Data\Projects\plan.txt' -Value 'CONFIDENTIAL - project Orion plan (lab sample)'
$big = New-Object byte[] (6MB); [System.IO.File]::WriteAllBytes('F:\Data\Projects\image.bin', $big)

if ($SmtpServer -and $PSCmdlet.ShouldProcess('FSRM global settings', "SMTP server $SmtpServer")) {
    Set-FsrmSetting -SmtpServer $SmtpServer -AdminEmailAddress 'fileadmins@corp.example.com' -FromEmailAddress 'fsrm@corp.example.com'
}

# 2. Property ----------------------------------------------------------------------------
if (-not (Get-FsrmClassificationPropertyDefinition -Name 'Confidentiality' -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('Confidentiality', 'Create ordered-list classification property')) {
    $values = 'Confidential', 'Internal', 'Public' | ForEach-Object { New-FsrmClassificationPropertyValue -Name $_ }
    New-FsrmClassificationPropertyDefinition -Name 'Confidentiality' -Type OrderedList -PossibleValue $values | Out-Null
}

# 3. Rules -------------------------------------------------------------------------------
if (-not (Get-FsrmClassificationRule -Name 'Public folder' -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('Public folder', 'Create folder classification rule')) {
    New-FsrmClassificationRule -Name 'Public folder' -Property 'Confidentiality' -PropertyValue 'Public' `
        -Namespace @('F:\Data\Public') -ClassificationMechanism 'Folder Classifier' -ReevaluateProperty Aggregate | Out-Null
}
if (-not (Get-FsrmClassificationRule -Name 'Contains CONFIDENTIAL' -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('Contains CONFIDENTIAL', 'Create content classification rule')) {
    New-FsrmClassificationRule -Name 'Contains CONFIDENTIAL' -Property 'Confidentiality' -PropertyValue 'Confidential' `
        -Namespace @('F:\Data') -ClassificationMechanism 'Content Classifier' -Parameters @('StringEx=Min=1;Expr=CONFIDENTIAL') `
        -ReevaluateProperty Aggregate | Out-Null
}
if ($PSCmdlet.ShouldProcess('F:\Data', 'Run classification now')) {
    Start-FsrmClassification -Confirm:$false
    Wait-FsrmClassification
}

# 4. File management job -----------------------------------------------------------------
$fmj = 'Move confidential out of Public'
if (-not (Get-FsrmFileManagementJob -Name $fmj -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($fmj, 'Create file management job')) {
    $action = New-FsrmFmjAction -Type Expiration -ExpirationFolder 'F:\Quarantine'
    $cond = New-FsrmFmjCondition -Property 'Confidentiality' -Condition Equal -Value 'Confidential'
    $days = 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'
    $sched = New-FsrmScheduledTask -Time (Get-Date -Hour 2 -Minute 0 -Second 0) -Weekly $days
    New-FsrmFileManagementJob -Name $fmj -Namespace @('F:\Data\Public') -Action $action -Condition $cond -Schedule $sched | Out-Null
}

# 5. Storage report ----------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess('Lab classification report', 'Run interactive storage report')) {
    New-FsrmStorageReport -Name 'Lab classification report' -Namespace @('F:\Data') -ReportType @('FilesByProperty', 'LargeFiles') `
        -PropertyName 'Confidentiality' -LargeFileMinimum 5MB -Interactive | Out-Null
}

# 6. Shadow copies and share -------------------------------------------------------------
if ($PSCmdlet.ShouldProcess('F:', 'Shadow copy storage 10 % and one shadow copy')) {
    & vssadmin.exe add shadowstorage /for=F: /on=F: /maxsize=10% | Out-Null
    Invoke-CimMethod -ClassName Win32_ShadowCopy -MethodName Create -Arguments @{ Volume = 'F:\'; Context = 'ClientAccessible' } | Out-Null
}
if (-not (Get-SmbShare -Name 'Data' -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('Data', 'Create encrypted ABE share')) {
    New-SmbShare -Name 'Data' -Path 'F:\Data' -ChangeAccess "$env:USERDOMAIN\Domain Users" -FullAccess "$env:USERDOMAIN\Domain Admins" `
        -FolderEnumerationMode AccessBased -EncryptData $true | Out-Null
}

Get-FsrmClassificationRule | Format-Table Name, Property, PropertyValue, ClassificationMechanism, Namespace -AutoSize
Write-Output 'Check a file: (Get-FsrmClassification -Path F:\Data\Public\salaries.txt) | Format-Table Name, Value'
