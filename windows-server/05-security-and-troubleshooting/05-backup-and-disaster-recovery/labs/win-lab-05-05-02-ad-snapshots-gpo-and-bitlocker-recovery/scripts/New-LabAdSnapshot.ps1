<#
.SYNOPSIS
    Creates, mounts, exposes and unmounts Active Directory snapshots (ntdsutil + dsamain).

.DESCRIPTION
    -Action Create   : creates a VSS snapshot of the AD database (ntdsutil snapshot create).
    -Action List     : lists snapshots (read-only).
    -Action Mount    : mounts the snapshot -SnapshotGuid (or the newest one) and starts dsamain.exe
                       on -LdapPort so the snapshot can be read with LDAP / AD cmdlets
                       (for example Get-ADUser -Server DC01:51389).
    -Action Unmount  : stops dsamain and unmounts the snapshot.
    Snapshots are read-only point-in-time copies; nothing is written back to AD by this script.
    Supports -WhatIf and -Confirm for Create, Mount and Unmount.

.PARAMETER Action
    Create, List, Mount or Unmount.

.PARAMETER SnapshotGuid
    Snapshot set GUID from -Action List (optional for Mount, required for Unmount).

.PARAMETER LdapPort
    LDAP port for dsamain. Default: 51389 (dsamain also uses the next three ports).

.EXAMPLE
    .\New-LabAdSnapshot.ps1 -Action Create

.EXAMPLE
    .\New-LabAdSnapshot.ps1 -Action Mount -LdapPort 51389 -WhatIf

.NOTES
    Lab: win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery. Run elevated on DC01 as Domain Admin.
    Schedule -Action Create daily with a scheduled task for a cheap "attribute time machine".
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Create', 'List', 'Mount', 'Unmount')]
    [string]$Action,

    [Parameter()]
    [ValidatePattern('^\{?[0-9A-Fa-f-]{36}\}?$')]
    [string]$SnapshotGuid,

    [Parameter()]
    [ValidateRange(1025, 65000)]
    [int]$LdapPort = 51389
)

function Invoke-Ntdsutil {
    param([string[]]$Arguments)
    $out = & ntdsutil.exe @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "ntdsutil failed: $($out -join ' ')" }
    $out
}

try {
    switch ($Action) {
        'List' {
            Invoke-Ntdsutil -Arguments 'snapshot', 'list all', 'quit', 'quit' |
                Select-String -Pattern '^\s*\d+:\s+(\S+)\s+\{([0-9a-fA-F-]+)\}' | ForEach-Object {
                    [pscustomobject]@{ Created = $_.Matches[0].Groups[1].Value; Guid = $_.Matches[0].Groups[2].Value; Line = $_.Line.Trim() }
                }
        }
        'Create' {
            if ($PSCmdlet.ShouldProcess('NTDS', 'Create AD snapshot')) {
                Invoke-Ntdsutil -Arguments 'activate instance ntds', 'snapshot', 'create', 'quit', 'quit' |
                    Select-String -Pattern 'Snapshot set'
            }
        }
        'Mount' {
            if (-not $SnapshotGuid) {
                $SnapshotGuid = (Invoke-Ntdsutil -Arguments 'snapshot', 'list all', 'quit', 'quit' |
                        Select-String -Pattern '\{([0-9a-fA-F-]{36})\}' | Select-Object -Last 1).Matches[0].Groups[1].Value
            }
            $guid = '{' + $SnapshotGuid.Trim('{', '}') + '}'
            if ($PSCmdlet.ShouldProcess($guid, "Mount snapshot and start dsamain on port $LdapPort")) {
                $mount = Invoke-Ntdsutil -Arguments 'snapshot', "mount $guid", 'quit', 'quit'
                $path = ($mount | Select-String -Pattern 'mounted as (\S+)').Matches[0].Groups[1].Value
                if (-not $path) { throw "Could not find the mount path in ntdsutil output: $($mount -join ' ')" }
                $dit = Join-Path -Path $path -ChildPath 'Windows\NTDS\ntds.dit'
                Start-Process -FilePath dsamain.exe -ArgumentList "-dbpath `"$dit`" -ldapport $LdapPort -allowNonAdminAccess" -WindowStyle Minimized
                Write-Output "Snapshot $guid mounted at $path; query it with -Server $($env:COMPUTERNAME):$LdapPort"
            }
        }
        'Unmount' {
            if (-not $SnapshotGuid) { throw 'Specify -SnapshotGuid to unmount.' }
            $guid = '{' + $SnapshotGuid.Trim('{', '}') + '}'
            if ($PSCmdlet.ShouldProcess($guid, 'Stop dsamain and unmount snapshot')) {
                Get-Process -Name dsamain -ErrorAction SilentlyContinue | Stop-Process -Force
                Invoke-Ntdsutil -Arguments 'snapshot', "unmount $guid", 'quit', 'quit' | Out-Null
            }
        }
    }
}
catch {
    Write-Error -Message "AD snapshot action '$Action' failed: $($_.Exception.Message)"
    exit 1
}
