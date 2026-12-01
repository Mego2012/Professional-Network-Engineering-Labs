<#
.SYNOPSIS
    Verifies the HelpDesk JEA endpoint from an administrator's and an operator's view.

.DESCRIPTION
    Implements the verification step of lab win-lab-01-02-powershell-remoting-jea.
      * As administrator (default): lists the endpoint, its permissions and the
        effective command set for a given user via Get-PSSessionCapability (remotely).
      * With -OperatorCredential: connects to the endpoint as the operator, runs an
        allowed command (Get-Service Spooler) and a forbidden one (Stop-Computer)
        and reports which succeeded.
    Read-only: no configuration is changed.

.PARAMETER ComputerName
    Server hosting the endpoint.

.PARAMETER EndpointName
    Session configuration name.

.PARAMETER UserName
    Account whose capabilities are listed (DOMAIN\user).

.PARAMETER OperatorCredential
    Credential of the HelpDesk operator for the live connection test.

.EXAMPLE
    .\Test-HelpDeskJeaEndpoint.ps1 -ComputerName srv01.corp.example.com

.EXAMPLE
    .\Test-HelpDeskJeaEndpoint.ps1 -OperatorCredential (Get-Credential CORP\helpdesk1)

.NOTES
    Lab: win-lab-01-02-powershell-remoting-jea. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName = 'srv01.corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$EndpointName = 'HelpDesk',

    [ValidatePattern('^[A-Za-z0-9-]+\\[A-Za-z0-9._-]+$')]
    [string]$UserName = 'CORP\helpdesk1',

    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $OperatorCredential = [System.Management.Automation.PSCredential]::Empty
)

if ($OperatorCredential -eq [System.Management.Automation.PSCredential]::Empty) {
    Write-Verbose "Listing endpoint $EndpointName capabilities for $UserName on $ComputerName"
    Invoke-Command -ComputerName $ComputerName -ScriptBlock {
        $ep = $using:EndpointName
        $user = $using:UserName
        Get-PSSessionConfiguration -Name $ep | Select-Object Name, RunAsVirtualAccount, Permission | Format-List | Out-String
        'Visible commands for {0}:' -f $user
        Get-PSSessionCapability -ConfigurationName $ep -Username $user |
            Sort-Object Name | Select-Object CommandType, Name | Format-Table -AutoSize | Out-String
    }
    return
}

$session = New-PSSession -ComputerName $ComputerName -ConfigurationName $EndpointName -Credential $OperatorCredential
try {
    $tests = @(
        @{ Label = 'Allowed: Get-Service Spooler'; Block = { Get-Service -Name Spooler } },
        @{ Label = 'Allowed: Get-NetIPConfiguration'; Block = { Get-NetIPConfiguration } },
        @{ Label = 'Forbidden: Stop-Computer'; Block = { Stop-Computer -WhatIf } },
        @{ Label = 'Forbidden: Restart-Service WinRM'; Block = { Restart-Service -Name WinRM } }
    )
    foreach ($t in $tests) {
        try {
            Invoke-Command -Session $session -ScriptBlock $t.Block -ErrorAction Stop | Out-Null
            [pscustomobject]@{ Test = $t.Label; Result = 'Succeeded' }
        }
        catch {
            [pscustomobject]@{ Test = $t.Label; Result = "Blocked: $($_.Exception.Message.Split([Environment]::NewLine)[0])" }
        }
    }
}
finally {
    Remove-PSSession -Session $session
}
