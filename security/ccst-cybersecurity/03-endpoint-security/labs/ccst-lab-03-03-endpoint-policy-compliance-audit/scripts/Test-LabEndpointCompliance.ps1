<#
.SYNOPSIS
    Check a Windows endpoint against the lab Endpoint Security Standard (lab 03-03).
.DESCRIPTION
    Read-only. Evaluates policy items EP-01..EP-07 (see data/endpoint-policy.md) and returns
    one object per check with Result PASS/FAIL and evidence. Use -CsvPath to save the result.
.EXAMPLE
    .\Test-LabEndpointCompliance.ps1 -ApprovedSoftwareCsv ..\data\approved-software.csv -BackupRoot E:\Backups -CsvPath C:\LabReports\CL02-before.csv
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ApprovedSoftwareCsv,
    [string]$BackupRoot = 'E:\Backups',
    [string[]]$AllowedAdmins = @('Administrator', 'LAB-ITADMINS'),
    [int]$MaxSignatureAgeDays = 2,
    [int]$MaxPatchAgeDays = 30,
    [int]$MaxBackupAgeHours = 26,
    [string]$CsvPath
)

$results = [System.Collections.Generic.List[object]]::new()
function Add-Result([string]$Id, [string]$Check, [bool]$Pass, [string]$Evidence) {
    $results.Add([pscustomobject]@{
        Computer = $env:COMPUTERNAME; PolicyId = $Id; Check = $Check
        Result = $(if ($Pass) { 'PASS' } else { 'FAIL' }); Evidence = $Evidence
    })
}

# EP-01 anti-malware
$mp = Get-MpComputerStatus
$exclusions = @((Get-MpPreference).ExclusionPath | Where-Object { $_ })
Add-Result 'EP-01' 'Real-time protection on' $mp.RealTimeProtectionEnabled "RealTimeProtectionEnabled=$($mp.RealTimeProtectionEnabled)"
Add-Result 'EP-01' "Signatures <= $MaxSignatureAgeDays days" ($mp.AntivirusSignatureAge -le $MaxSignatureAgeDays) "AntivirusSignatureAge=$($mp.AntivirusSignatureAge)"
Add-Result 'EP-01' 'No path exclusions' ($exclusions.Count -eq 0) ("Exclusions=" + ($exclusions -join ';'))

# EP-02 firewall
foreach ($p in Get-NetFirewallProfile) {
    $ok = ($p.Enabled -eq 'True') -and ($p.DefaultInboundAction -in 'Block', 'NotConfigured')
    Add-Result 'EP-02' "Firewall profile $($p.Name)" $ok "Enabled=$($p.Enabled) DefaultInbound=$($p.DefaultInboundAction)"
}

# EP-03 local administrators
$admins = Get-LocalGroupMember -Group 'Administrators' | ForEach-Object { ($_.Name -split '\\')[-1] }
$extra = @($admins | Where-Object { $_ -notin $AllowedAdmins })
Add-Result 'EP-03' 'Only approved local admins' ($extra.Count -eq 0) ("Members=" + ($admins -join ';') + " Unapproved=" + ($extra -join ';'))

# EP-04 BitLocker on the OS volume
try {
    $bl = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
    Add-Result 'EP-04' 'OS volume encrypted, protection on' ($bl.ProtectionStatus -eq 'On') "VolumeStatus=$($bl.VolumeStatus) Protection=$($bl.ProtectionStatus) Method=$($bl.EncryptionMethod)"
} catch {
    Add-Result 'EP-04' 'OS volume encrypted, protection on' $false "Cannot read BitLocker state: $($_.Exception.Message)"
}

# EP-05 patch age (newest installed hotfix)
$newest = Get-HotFix | Where-Object InstalledOn | Sort-Object InstalledOn -Descending | Select-Object -First 1
$age = if ($newest) { ((Get-Date) - $newest.InstalledOn).Days } else { 9999 }
Add-Result 'EP-05' "Newest update installed <= $MaxPatchAgeDays days ago" ($age -le $MaxPatchAgeDays) "Newest=$($newest.HotFixID) InstalledOn=$($newest.InstalledOn) AgeDays=$age"

# EP-06 approved software
$patterns = (Import-Csv -LiteralPath $ApprovedSoftwareCsv).pattern
$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
$installed = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and -not $_.SystemComponent }
$unapproved = @($installed | Where-Object { $name = $_.DisplayName; -not ($patterns | Where-Object { $name -like $_ }) })
Add-Result 'EP-06' 'Only approved software installed' ($unapproved.Count -eq 0) ("Unapproved=" + (($unapproved | ForEach-Object { "$($_.DisplayName) $($_.DisplayVersion)" }) -join ';'))

# EP-07 backup age
$latest = Get-ChildItem -LiteralPath $BackupRoot -Directory -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
$hours = if ($latest) { [int]((Get-Date) - $latest.LastWriteTime).TotalHours } else { 99999 }
Add-Result 'EP-07' "Last backup <= $MaxBackupAgeHours h old" ($hours -le $MaxBackupAgeHours) "Latest=$($latest.Name) AgeHours=$hours"

if ($CsvPath) { $results | Export-Csv -LiteralPath $CsvPath -NoTypeInformation }
$results | Format-Table PolicyId, Check, Result, Evidence -AutoSize -Wrap
"Summary: $(@($results | Where-Object Result -eq 'PASS').Count) PASS, $(@($results | Where-Object Result -eq 'FAIL').Count) FAIL"
