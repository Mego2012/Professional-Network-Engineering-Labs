<#
.SYNOPSIS
    Applies the lab advanced audit baseline locally with auditpol and sizes the Security log.

.DESCRIPTION
    Backs up the current audit policy, enables the subcategories used in lab 05-04 (logon,
    lockout, credential validation, Kerberos, account and group management, policy change,
    process creation with command line) and sets the Security log to the requested size.
    In a domain, deliver the same settings through a GPO (Advanced Audit Policy Configuration);
    this script lets you see the effect on a single host and is fully -WhatIf aware.

.PARAMETER Role
    DomainController adds Kerberos and directory service subcategories.

.PARAMETER SecurityLogSizeMB
    Maximum Security log size in MB (64-4096).

.PARAMETER BackupPath
    CSV file that receives the current policy (auditpol /backup) before changes.

.EXAMPLE
    .\Set-LabAdvancedAuditPolicy.ps1 -Role DomainController -WhatIf

.EXAMPLE
    .\Set-LabAdvancedAuditPolicy.ps1 -Role MemberServer -SecurityLogSizeMB 1024

.NOTES
    Lab: win-lab-05-04-advanced-audit-and-wef. Run elevated.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('DomainController', 'MemberServer')]
    [string]$Role,

    [Parameter()]
    [ValidateRange(64, 4096)]
    [int]$SecurityLogSizeMB = 1024,

    [Parameter()]
    [ValidatePattern('\.csv$')]
    [string]$BackupPath = (Join-Path -Path $env:TEMP -ChildPath 'auditpol-backup.csv')
)

# Subcategory name -> 'S' success, 'F' failure, 'SF' both
$policy = [ordered]@{
    'Credential Validation'           = 'SF'
    'Logon'                           = 'SF'
    'Logoff'                          = 'S'
    'Account Lockout'                 = 'F'
    'Special Logon'                   = 'S'
    'User Account Management'         = 'SF'
    'Security Group Management'       = 'S'
    'Computer Account Management'     = 'S'
    'Audit Policy Change'             = 'S'
    'Authentication Policy Change'    = 'S'
    'Sensitive Privilege Use'         = 'SF'
    'Process Creation'                = 'S'
    'Security State Change'           = 'S'
    'Security System Extension'       = 'S'
}
if ($Role -eq 'DomainController') {
    $policy['Kerberos Authentication Service'] = 'SF'
    $policy['Kerberos Service Ticket Operations'] = 'SF'
    $policy['Directory Service Changes'] = 'S'
}

try {
    if ($PSCmdlet.ShouldProcess($BackupPath, 'Back up current audit policy')) {
        & auditpol.exe /backup /file:$BackupPath | Out-Null
    }

    foreach ($sub in $policy.Keys) {
        $success = if ($policy[$sub] -match 'S') { 'enable' } else { 'disable' }
        $failure = if ($policy[$sub] -match 'F') { 'enable' } else { 'disable' }
        if ($PSCmdlet.ShouldProcess($sub, "auditpol success:$success failure:$failure")) {
            & auditpol.exe /set /subcategory:"$sub" /success:$success /failure:$failure | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "auditpol failed for subcategory '$sub' ($LASTEXITCODE)" }
        }
    }

    if ($PSCmdlet.ShouldProcess('Process creation events', 'Include command line in event 4688')) {
        $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit'
        New-Item -Path $key -Force | Out-Null
        New-ItemProperty -Path $key -Name 'ProcessCreationIncludeCmdLine_Enabled' -Value 1 -PropertyType DWord -Force | Out-Null
    }

    if ($PSCmdlet.ShouldProcess('Security log', "Set maximum size to $SecurityLogSizeMB MB")) {
        $bytes = [int64]$SecurityLogSizeMB * 1MB
        & wevtutil.exe sl Security /ms:$bytes | Out-Null
    }

    & auditpol.exe /get /category:* | Select-String -Pattern 'Success|Failure'
}
catch {
    Write-Error -Message "Audit policy configuration failed: $($_.Exception.Message)"
    exit 1
}
