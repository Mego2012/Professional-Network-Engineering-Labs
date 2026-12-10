<#
.SYNOPSIS
    Read-only health report for the CORP <-> LAB forest trust (lab win-lab-02-05-03-trust-troubleshooting).

.DESCRIPTION
    Run on DC01 as a CORP administrator. Returns one object per check (Check, Status, Detail, Hint):
      Trust        Get-ADTrust attributes (direction, forest transitive, selective authentication, SID filtering)
      DNS          SRV records of the partner forest (_ldap._tcp.dc._msdcs, _kerberos._tcp)
      DcLocator    nltest /dsgetdc for the partner forest
      SecureChan   nltest /sc_verify for the trust (trust password / secure channel to the partner)
      Time         offset to the partner PDC (w32tm /stripchart), Kerberos limit 5 minutes
      Suffixes     name suffix routing list (netdom trust /namesuffixes)
      Resource     SRV01 secure channel (Test-ComputerSecureChannel through remoting)
    Makes no changes, so it has no -WhatIf.

.PARAMETER PartnerForest
    Partner forest. Default lab.example.net.

.PARAMETER PartnerPdc
    Partner PDC emulator FQDN. Default labdc01.lab.example.net.

.PARAMETER ResourceServer
    CORP member that partner users access. Default srv01.corp.example.com.

.EXAMPLE
    .\Test-LabTrustHealth.ps1 | Format-Table -AutoSize -Wrap

.NOTES
    Lab: win-lab-02-05-03-trust-troubleshooting. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [string]$PartnerForest = 'lab.example.net',
    [string]$PartnerPdc = 'labdc01.lab.example.net',
    [string]$ResourceServer = 'srv01.corp.example.com'
)

Import-Module ActiveDirectory
$local = (Get-ADDomain).DNSRoot
function New-LabResult($Check, $Status, $Detail, $Hint) {
    [pscustomobject]@{ Check = $Check; Status = $Status; Detail = $Detail; Hint = $Hint }
}

# Trust object
try {
    $t = Get-ADTrust -Identity $PartnerForest -ErrorAction Stop
    $detail = "Direction=$($t.Direction) ForestTransitive=$($t.ForestTransitive) SelectiveAuth=$($t.SelectiveAuthentication) " +
        "SIDFilteringQuarantined=$($t.SIDFilteringQuarantined) TGTDelegation=$($t.TGTDelegation)"
    $status = if ($t.ForestTransitive -and $t.SelectiveAuthentication) { 'OK' } else { 'WARN' }
    New-LabResult 'Trust' $status $detail 'Expect a forest-transitive trust with selective authentication on the CORP side'
}
catch { New-LabResult 'Trust' 'FAIL' $_.Exception.Message 'Trust object missing - see Lab 02-05' }

# DNS
foreach ($srv in "_ldap._tcp.dc._msdcs.$PartnerForest", "_kerberos._tcp.$PartnerForest") {
    try {
        $r = Resolve-DnsName -Name $srv -Type SRV -DnsOnly -ErrorAction Stop | Where-Object Type -eq 'SRV'
        New-LabResult 'DNS' 'OK' "$srv -> $(($r.NameTarget | Sort-Object -Unique) -join ', ')" ''
    }
    catch { New-LabResult 'DNS' 'FAIL' "$srv : $($_.Exception.Message)" 'Check the conditional forwarder for the partner forest' }
}

# DC locator and trust secure channel
$out = & nltest.exe "/dsgetdc:$PartnerForest" 2>&1
New-LabResult 'DcLocator' ($(if ($LASTEXITCODE -eq 0) { 'OK' } else { 'FAIL' })) (($out | Select-Object -First 2) -join ' ') `
    'DNS or network path to the partner DC'
$out = & nltest.exe "/sc_verify:$PartnerForest" 2>&1
New-LabResult 'SecureChan' ($(if ($LASTEXITCODE -eq 0) { 'OK' } else { 'FAIL' })) (($out | Where-Object { $_ -match 'Status' }) -join ' ') `
    'Trust password mismatch -> netdom trust /resetOneSide with the same password on both sides'

# Time offset
$out = & w32tm.exe /stripchart "/computer:$PartnerPdc" /samples:1 /dataonly 2>&1
$m = ($out -join ' ') | Select-String -Pattern '([+-]\d+\.\d+)s'
if ($m) {
    $offset = [double]$m.Matches[0].Groups[1].Value
    $status = if ([math]::Abs($offset) -lt 300) { 'OK' } else { 'FAIL' }
    New-LabResult 'Time' $status ("Offset to {0}: {1:N1} s" -f $PartnerPdc, $offset) 'Kerberos default tolerance is 5 minutes (KRB_AP_ERR_SKEW)'
}
else { New-LabResult 'Time' 'FAIL' ($out -join ' ') "Cannot query time on $PartnerPdc (UDP 123 / name resolution)" }

# Name suffix routing
$out = & netdom.exe trust $local "/domain:$PartnerForest" "/namesuffixes:$PartnerForest" 2>&1
New-LabResult 'Suffixes' 'INFO' (($out | Where-Object { $_ -match '\S' -and $_ -notmatch 'command completed' }) -join ' | ') `
    'Every partner UPN suffix used for logons must be listed as Enabled'

# Resource server secure channel
try {
    $ok = Invoke-Command -ComputerName $ResourceServer -ScriptBlock { Test-ComputerSecureChannel } -ErrorAction Stop
    New-LabResult 'Resource' ($(if ($ok) { 'OK' } else { 'FAIL' })) "Test-ComputerSecureChannel on $ResourceServer = $ok" ''
}
catch {
    New-LabResult 'Resource' 'FAIL' $_.Exception.Message `
        "Remoting/Kerberos to $ResourceServer fails - check its secure channel on the console (Test-ComputerSecureChannel -Repair)"
}
