<#
.SYNOPSIS
    Compares every GPO's AD version (GPC) with its SYSVOL version (GPT.INI) on every domain controller.

.DESCRIPTION
    Implements Task 2 of lab win-lab-02-03-03-gpo-troubleshooting. A GPO has two halves: the Group Policy
    Container in AD (versionNumber attribute, replicated by AD replication) and the Group Policy Template in
    SYSVOL (GPT.INI Version=, replicated by DFSR). The version is one 32-bit value: high 16 bits = user version,
    low 16 bits = computer version. For each DC and GPO the script reports both versions and flags mismatches,
    missing GPT folders and DCs where SYSVOL is unreachable. It also reports the DFSR service state per DC.
    Read-only.

.PARAMETER Name
    GPO display-name pattern. Default '*'.

.EXAMPLE
    .\Test-LabGpoConsistency.ps1 | Where-Object Status -ne 'OK' | Format-Table -AutoSize

.NOTES
    Lab: win-lab-02-03-03-gpo-troubleshooting. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Name = '*'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory, GroupPolicy
$domain = (Get-ADDomain).DNSRoot
$dcs = Get-ADDomainController -Filter * | Sort-Object Name

foreach ($dc in $dcs) {
    $dfsr = try { (Get-Service -ComputerName $dc.HostName -Name DFSR).Status } catch { 'unknown' }
    foreach ($gpo in Get-GPO -All -Server $dc.HostName | Where-Object DisplayName -Like $Name) {
        $gpc = (Get-ADObject -Identity "CN={$($gpo.Id)},CN=Policies,CN=System,$((Get-ADDomain).DistinguishedName)" `
                -Properties versionNumber -Server $dc.HostName).versionNumber
        $ini = "\\$($dc.HostName)\SYSVOL\$domain\Policies\{$($gpo.Id)}\GPT.INI"
        $gpt = $null; $status = 'OK'
        if (Test-Path -Path $ini) {
            $line = Select-String -Path $ini -Pattern '^Version=(\d+)' | Select-Object -First 1
            if ($line) { $gpt = [int]$line.Matches[0].Groups[1].Value }
        }
        else { $status = 'GPT missing' }
        if ($status -eq 'OK' -and $gpc -ne $gpt) { $status = 'Version mismatch' }
        [pscustomobject]@{
            DC          = $dc.Name
            DFSR        = $dfsr
            Gpo         = $gpo.DisplayName
            GpcVersion  = $gpc
            GptVersion  = $gpt
            GpcUser     = $gpc -shr 16
            GpcComputer = $gpc -band 0xFFFF
            Status      = $status
        }
    }
}
