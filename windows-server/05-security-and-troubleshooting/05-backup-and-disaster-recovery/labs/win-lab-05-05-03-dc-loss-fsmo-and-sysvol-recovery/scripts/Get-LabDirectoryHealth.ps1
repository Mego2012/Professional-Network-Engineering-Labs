<#
.SYNOPSIS
    One-page AD health check after a DC recovery (read-only).

.DESCRIPTION
    Reports, for the domain controllers in the domain:
      - FSMO role holders and whether each holder answers on LDAP 389;
      - DC objects that no longer answer (candidates for metadata cleanup);
      - DNS: _ldap._tcp.dc._msdcs SRV records and NS records that point to a missing DC;
      - repadmin /replsummary failures and dcdiag /q errors per reachable DC;
      - SYSVOL: share present, DFSR replicated-folder state (WMI DfsrReplicatedFolderInfo) and GPOs
        whose SYSVOL folder or version does not match AD (Get-GPO versions vs gpt.ini);
      - secure channel of the member servers given in -MemberServer (nltest /sc_verify).
    Nothing is changed.

.PARAMETER MemberServer
    Member servers whose secure channel should be verified. Default: SRV02.

.EXAMPLE
    .\Get-LabDirectoryHealth.ps1 -MemberServer SRV02 | Format-Table -Wrap

.NOTES
    Lab: win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery. Run on a DC (DC02) as Domain Admin.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$MemberServer = @('SRV02')
)

Import-Module -Name ActiveDirectory, GroupPolicy, DnsServer -ErrorAction Stop
$domain = Get-ADDomain
$forest = Get-ADForest
$dcs = Get-ADDomainController -Filter *

function New-Row {
    param($Area, $Item, $Status, $Detail)
    [pscustomobject]@{ Area = $Area; Item = $Item; Status = $Status; Detail = $Detail }
}

$alive = @{}
foreach ($dc in $dcs) {
    $alive[$dc.HostName] = Test-NetConnection -ComputerName $dc.HostName -Port 389 -InformationLevel Quiet -WarningAction SilentlyContinue
    New-Row -Area 'DC' -Item $dc.HostName -Status $(if ($alive[$dc.HostName]) { 'OK' } else { 'UNREACHABLE' }) -Detail "Site $($dc.Site), GC $($dc.IsGlobalCatalog)"
}

$roles = @{ SchemaMaster = $forest.SchemaMaster; DomainNamingMaster = $forest.DomainNamingMaster; PDCEmulator = $domain.PDCEmulator
    RIDMaster = $domain.RIDMaster; InfrastructureMaster = $domain.InfrastructureMaster }
foreach ($r in $roles.GetEnumerator()) {
    $ok = $alive.ContainsKey($r.Value) -and $alive[$r.Value]
    New-Row -Area 'FSMO' -Item $r.Key -Status $(if ($ok) { 'OK' } else { 'HOLDER DOWN' }) -Detail $r.Value
}

$zone = $domain.DNSRoot
$srv = Get-DnsServerResourceRecord -ZoneName "_msdcs.$zone" -Name "_ldap._tcp.dc" -RRType Srv -ErrorAction SilentlyContinue
foreach ($record in $srv) {
    $target = $record.RecordData.DomainName.TrimEnd('.')
    if (-not ($dcs.HostName -contains $target) -or -not $alive[$target]) {
        New-Row -Area 'DNS' -Item "_ldap._tcp.dc._msdcs SRV -> $target" -Status 'STALE' -Detail 'Remove after metadata cleanup'
    }
}
foreach ($ns in Get-DnsServerResourceRecord -ZoneName $zone -RRType NS -ErrorAction SilentlyContinue) {
    $target = $ns.RecordData.NameServer.TrimEnd('.')
    if ($alive.ContainsKey($target) -and -not $alive[$target]) {
        New-Row -Area 'DNS' -Item "NS $target" -Status 'STALE' -Detail "Zone $zone"
    }
}

$repl = & repadmin.exe /replsummary 2>&1
New-Row -Area 'Replication' -Item 'repadmin /replsummary' -Status $(if ($repl -match '\s[1-9]\d*\s+/\s+\d+') { 'ERRORS' } else { 'OK' }) -Detail (($repl | Where-Object { $_ -match 'fails|error' }) -join ' | ')
foreach ($dc in $dcs | Where-Object { $alive[$_.HostName] }) {
    $diag = & dcdiag.exe /s:$($dc.HostName) /q 2>&1
    New-Row -Area 'dcdiag' -Item $dc.HostName -Status $(if ($diag) { 'ERRORS' } else { 'OK' }) -Detail (($diag | Select-Object -First 3) -join ' | ')
}

foreach ($dc in $dcs | Where-Object { $alive[$_.HostName] }) {
    $share = Get-CimInstance -ClassName Win32_Share -ComputerName $dc.HostName -Filter "Name='SYSVOL'" -ErrorAction SilentlyContinue
    $dfsr = Get-CimInstance -Namespace root/MicrosoftDfs -ClassName DfsrReplicatedFolderInfo -ComputerName $dc.HostName -ErrorAction SilentlyContinue |
        Where-Object ReplicatedFolderName -EQ 'SYSVOL Share'
    New-Row -Area 'SYSVOL' -Item $dc.HostName -Status $(if ($share -and $dfsr.State -eq 4) { 'OK' } else { 'CHECK' }) `
        -Detail "Share=$([bool]$share) DfsrState=$($dfsr.State) (4 = Normal, 2 = Initial sync, 5 = In error)"
}

foreach ($gpo in Get-GPO -All) {
    $path = "\\$($domain.PDCEmulator)\SYSVOL\$zone\Policies\{$($gpo.Id)}"
    $machineMissing = $gpo.Computer.DSVersion -gt 0 -and -not (Test-Path -Path "$path\Machine")
    if ($machineMissing -or $gpo.Computer.DSVersion -ne $gpo.Computer.SysvolVersion -or $gpo.User.DSVersion -ne $gpo.User.SysvolVersion) {
        New-Row -Area 'GPO' -Item $gpo.DisplayName -Status 'INCONSISTENT' -Detail "Computer AD/SYSVOL $($gpo.Computer.DSVersion)/$($gpo.Computer.SysvolVersion); Machine folder present: $(-not $machineMissing)"
    }
}

foreach ($member in $MemberServer) {
    $sc = & nltest.exe "/server:$member" "/sc_verify:$zone" 2>&1
    New-Row -Area 'SecureChannel' -Item $member -Status $(if ($sc -match 'NERR_Success') { 'OK' } else { 'BROKEN' }) -Detail (($sc | Select-Object -First 3) -join ' | ')
}
