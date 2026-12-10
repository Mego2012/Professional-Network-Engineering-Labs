<#
.SYNOPSIS
    Injects the trust faults of lab win-lab-02-05-03-trust-troubleshooting (instructor script).

.DESCRIPTION
    Faults and where to run them:
      A  LABDC01 (LAB\Administrator): adds UPN suffix labpartner.example.org to forest lab.example.net and moves
         pengineer1 to it. The CORP side does not route the new suffix until an admin enables it.
      B  LABDC01: stops LABDC01 from synchronising time and moves its clock forward by -SkewMinutes (default 10).
         On Hyper-V first disable the Time Synchronization integration service on the host (see README).
      C  DC01 (CORP Enterprise Admin): resets the CORP side of the trust password only (netdom /resetOneSide);
         the new trust password is typed at a secure prompt and never stored.
      D  DC01: resets SRV01's computer account password in AD to a random value, breaking SRV01's secure channel.
    Every change honours -WhatIf. Run the read-only Test-LabTrustHealth.ps1 before and after.

.PARAMETER Fault
    A, B, C or D.

.PARAMETER SkewMinutes
    Clock offset for Fault B. Kerberos tolerates 5 minutes by default.

.PARAMETER PartnerForest
    DNS name of the partner forest. Default lab.example.net.

.EXAMPLE
    .\Invoke-LabTrustFault.ps1 -Fault C -WhatIf

.NOTES
    Lab: win-lab-02-05-03-trust-troubleshooting. Validation status: static review - not executed.
    Faults are lab-only; never run this in production.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('A', 'B', 'C', 'D')]
    [string]$Fault,
    [ValidateRange(6, 60)]
    [int]$SkewMinutes = 10,
    [string]$PartnerForest = 'lab.example.net'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$here = (Get-ADDomain).DNSRoot

switch ($Fault) {
    'A' {
        if ($here -ne $PartnerForest) { throw "Fault A runs on LABDC01 ($PartnerForest); this is $here." }
        if ($PSCmdlet.ShouldProcess($PartnerForest, 'Add UPN suffix labpartner.example.org; set pengineer1 UPN')) {
            Set-ADForest -Identity $PartnerForest -UPNSuffixes @{ Add = 'labpartner.example.org' }
            Set-ADUser -Identity pengineer1 -UserPrincipalName 'pengineer1@labpartner.example.org'
        }
    }
    'B' {
        if ($here -ne $PartnerForest) { throw "Fault B runs on LABDC01 ($PartnerForest); this is $here." }
        Write-Warning 'On Hyper-V run on the host first: Disable-VMIntegrationService -VMName LABDC01 -Name "Time Synchronization"'
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Disable time sync and move clock +$SkewMinutes min")) {
            & w32tm.exe /config /syncfromflags:NO /update
            Restart-Service -Name w32time
            Set-Date -Date (Get-Date).AddMinutes($SkewMinutes) | Out-Null
        }
    }
    'C' {
        if ($here -eq $PartnerForest) { throw 'Fault C runs on DC01 (CORP).' }
        $trust = Get-ADTrust -Identity $PartnerForest
        if ($PSCmdlet.ShouldProcess("$here -> $($trust.Target)", 'netdom trust /resetOneSide (CORP side only)')) {
            $secure = Read-Host -AsSecureString 'Throw-away trust password for the CORP side only'
            $plain = [System.Net.NetworkCredential]::new('', $secure).Password
            try {
                & netdom.exe trust $here "/domain:$PartnerForest" /resetOneSide "/passwordT:$plain"
                if ($LASTEXITCODE -ne 0) { throw "netdom returned $LASTEXITCODE" }
            }
            finally { $plain = $null }
        }
    }
    'D' {
        if ($here -eq $PartnerForest) { throw 'Fault D runs on DC01 (CORP).' }
        $computer = Get-ADComputer -Identity SRV01
        if ($PSCmdlet.ShouldProcess($computer.DistinguishedName, 'Purge SRV01 system tickets and reset its machine password in AD')) {
            Invoke-Command -ComputerName srv01.$here -ScriptBlock { & klist.exe -li 0x3e7 purge | Out-Null }
            $random = [System.Security.SecureString]::new()
            $bytes = [byte[]]::new(64)
            [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
            foreach ($b in $bytes) { $random.AppendChar([char](33 + ($b % 94))) }
            Set-ADAccountPassword -Identity $computer -Reset -NewPassword $random
            $random.Dispose()
        }
    }
}
