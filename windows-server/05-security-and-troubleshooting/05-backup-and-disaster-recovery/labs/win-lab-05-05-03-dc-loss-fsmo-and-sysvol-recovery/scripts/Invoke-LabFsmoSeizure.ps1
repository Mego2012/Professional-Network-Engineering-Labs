<#
.SYNOPSIS
    Seizes the FSMO roles of a permanently failed domain controller and makes the new PDC emulator
    the authoritative time source.

.DESCRIPTION
    Shows the current role holders, verifies that the failed DC (-FailedDc) is really unreachable on
    LDAP 389 (a seizure while the old holder is alive causes duplicate roles), then seizes the roles
    with Move-ADDirectoryServerOperationMasterRole -Force to -TargetDc. Afterwards it configures the
    new PDC emulator to synchronise from -NtpServer (or its own clock with -UseLocalClock in an
    isolated lab) and marks it reliable. Never bring the failed DC back online after a seizure:
    rebuild it. Supports -WhatIf and -Confirm.

.PARAMETER FailedDc
    Name of the failed DC. Default: DC01.

.PARAMETER TargetDc
    DC that receives the roles. Default: the local computer.

.PARAMETER NtpServer
    External NTP peers for the new PDC emulator. Default: time.windows.com.

.PARAMETER UseLocalClock
    Isolated lab without Internet: use the local CMOS clock as reliable source.

.EXAMPLE
    .\Invoke-LabFsmoSeizure.ps1 -FailedDc DC01 -TargetDc DC02 -UseLocalClock -WhatIf

.NOTES
    Lab: win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery. Run elevated on DC02 as Domain Admin and
    Enterprise Admin (Schema/Domain Naming Master need Schema/Enterprise Admins).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$FailedDc = 'DC01',

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$TargetDc = $env:COMPUTERNAME,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$NtpServer = 'time.windows.com',

    [Parameter()]
    [switch]$UseLocalClock
)

Import-Module -Name ActiveDirectory -ErrorAction Stop
try {
    $domain = Get-ADDomain -Server $TargetDc
    $forest = Get-ADForest -Server $TargetDc
    $holders = [ordered]@{
        SchemaMaster = $forest.SchemaMaster; DomainNamingMaster = $forest.DomainNamingMaster
        PDCEmulator = $domain.PDCEmulator; RIDMaster = $domain.RIDMaster; InfrastructureMaster = $domain.InfrastructureMaster
    }
    $holders.GetEnumerator() | ForEach-Object { [pscustomobject]@{ Role = $_.Key; HolderBefore = $_.Value } }

    $toSeize = @($holders.Keys | Where-Object { $holders[$_] -like "$FailedDc.*" })
    if ($toSeize.Count -eq 0) { Write-Output "$FailedDc holds no FSMO role."; return }

    if (Test-NetConnection -ComputerName $FailedDc -Port 389 -InformationLevel Quiet -WarningAction SilentlyContinue) {
        throw "$FailedDc answers on LDAP 389. Transfer the roles (without -Force) instead of seizing them."
    }

    if ($PSCmdlet.ShouldProcess($TargetDc, "SEIZE roles $($toSeize -join ', ') from $FailedDc")) {
        Move-ADDirectoryServerOperationMasterRole -Identity $TargetDc -OperationMasterRole $toSeize -Force -Confirm:$false -ErrorAction Stop
    }

    if ($toSeize -contains 'PDCEmulator' -and $PSCmdlet.ShouldProcess($TargetDc, 'Configure as reliable time source')) {
        if ($UseLocalClock) {
            & w32tm.exe /config /syncfromflags:NO /reliable:YES /update | Out-Null
        }
        else {
            & w32tm.exe /config "/manualpeerlist:$NtpServer,0x8" /syncfromflags:MANUAL /reliable:YES /update | Out-Null
        }
        Restart-Service -Name w32time
    }

    & netdom.exe query fsmo
}
catch {
    Write-Error -Message "FSMO seizure failed: $($_.Exception.Message)"
    exit 1
}
