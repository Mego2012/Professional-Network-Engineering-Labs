<#
.SYNOPSIS
    Configures (or removes) resource-based constrained delegation from a front-end to a back-end.

.DESCRIPTION
    Sets msDS-AllowedToActOnBehalfOfOtherIdentity on the back-end computer so that the listed
    front-end computers may delegate users' identities to it (S4U2Proxy). Existing principals
    are preserved unless -Remove is used. Optionally purges the SYSTEM ticket cache on the
    front-end so the change is effective immediately instead of after the KDC negative cache
    (about 15 minutes).

.PARAMETER BackEnd
    Computer that receives delegated connections (resource).

.PARAMETER FrontEnd
    Computer(s) allowed to delegate to the back-end.

.PARAMETER Remove
    Remove the listed front-ends instead of adding them.

.PARAMETER PurgeFrontEndTickets
    Run 'klist -li 0x3e7 purge' on each front-end through PowerShell remoting.

.EXAMPLE
    .\Set-LabResourceBasedDelegation.ps1 -BackEnd SRV02 -FrontEnd SRV01 -PurgeFrontEndTickets -WhatIf

.EXAMPLE
    .\Set-LabResourceBasedDelegation.ps1 -BackEnd SRV02 -FrontEnd SRV01 -Remove

.NOTES
    Lab: win-lab-05-02-kerberos-spn-and-delegation. Requires write permission on the back-end
    computer object (no Domain Admin needed for RBCD).
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$BackEnd,

    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string[]]$FrontEnd,

    [Parameter()]
    [switch]$Remove,

    [Parameter()]
    [switch]$PurgeFrontEndTickets
)

try {
    Import-Module -Name ActiveDirectory -ErrorAction Stop
    $resource = Get-ADComputer -Identity $BackEnd -Properties PrincipalsAllowedToDelegateToAccount -ErrorAction Stop
    $current = @($resource.PrincipalsAllowedToDelegateToAccount)
    $requested = @($FrontEnd | ForEach-Object -Process { (Get-ADComputer -Identity $_ -ErrorAction Stop).DistinguishedName })

    if ($Remove) {
        $desired = @($current | Where-Object -FilterScript { $requested -notcontains $_ })
        $action = "Remove $($FrontEnd -join ', ') from RBCD list"
    }
    else {
        $desired = @(($current + $requested) | Select-Object -Unique)
        $action = "Allow $($FrontEnd -join ', ') to delegate to $BackEnd"
    }

    if ($PSCmdlet.ShouldProcess($BackEnd, $action)) {
        if ($desired.Count -eq 0) {
            Set-ADComputer -Identity $BackEnd -PrincipalsAllowedToDelegateToAccount $null -ErrorAction Stop
        }
        else {
            Set-ADComputer -Identity $BackEnd -PrincipalsAllowedToDelegateToAccount $desired -ErrorAction Stop
        }
    }

    if ($PurgeFrontEndTickets) {
        foreach ($computer in $FrontEnd) {
            if ($PSCmdlet.ShouldProcess($computer, 'Purge SYSTEM (0x3e7) Kerberos ticket cache')) {
                Invoke-Command -ComputerName $computer -ScriptBlock { & klist.exe -li 0x3e7 purge } -ErrorAction Stop | Out-Null
            }
        }
    }

    Get-ADComputer -Identity $BackEnd -Properties PrincipalsAllowedToDelegateToAccount |
        Select-Object -Property Name, PrincipalsAllowedToDelegateToAccount
}
catch {
    Write-Error -Message "RBCD configuration failed: $($_.Exception.Message)"
    exit 1
}
