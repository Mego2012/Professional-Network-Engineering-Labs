<#
.SYNOPSIS
    Instructor script: injects the layered authentication faults of Lab 05-02-03.

.DESCRIPTION
    Starting from the working state of Lab 05-02 (IIS site on gMSA gmsa-web with SPN
    HTTP/web.corp.example.com on SRV01, RBCD from SRV01 to SRV02), injects one or more faults:
      SpnMoved       HTTP/web.corp.example.com removed from gmsa-web and registered on SRV02$
      TimeSkew       SRV01 stops synchronising time and is set 8 minutes ahead
      EncryptionType gmsa-web limited to RC4 while CL01 accepts AES only
      Delegation     the user alice is marked "sensitive and cannot be delegated"
      SecureChannel  the SRV02 computer password is reset on the DC only (broken trust)
    Use -Fault All for the full exercise. Run only in the isolated lab after taking checkpoints
    of every VM. Supports -WhatIf and -Confirm.

.PARAMETER Fault
    One or more fault names, or All.

.PARAMETER WebSpn
    The web SPN. Default: HTTP/web.corp.example.com.

.EXAMPLE
    .\Invoke-LabAuthFaultInjection.ps1 -Fault All -WhatIf

.EXAMPLE
    .\Invoke-LabAuthFaultInjection.ps1 -Fault SpnMoved, TimeSkew

.NOTES
    Lab: win-lab-05-02-03-authentication-failure-hunt. Run on DC01 as Domain Admin with PowerShell
    remoting to SRV01 and CL01 working (inject SecureChannel last: it breaks remoting to SRV02).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('SpnMoved', 'TimeSkew', 'EncryptionType', 'Delegation', 'SecureChannel', 'All')]
    [string[]]$Fault,

    [Parameter()]
    [ValidatePattern('^[A-Za-z]+/[A-Za-z0-9.-]+$')]
    [string]$WebSpn = 'HTTP/web.corp.example.com',

    # Member server for the time-skew fault and client for the encryption-type fault.
    [ValidateNotNullOrEmpty()]
    [string]$ServerName = 'SRV01',

    [ValidateNotNullOrEmpty()]
    [string]$ClientName = 'CL01'
)

Import-Module -Name ActiveDirectory -ErrorAction Stop
if ($Fault -contains 'All') { $Fault = 'SpnMoved', 'TimeSkew', 'EncryptionType', 'Delegation', 'SecureChannel' }

try {
    if ($Fault -contains 'SpnMoved' -and $PSCmdlet.ShouldProcess($WebSpn, 'Move SPN from gmsa-web to SRV02$')) {
        Set-ADServiceAccount -Identity gmsa-web -ServicePrincipalNames @{ Remove = $WebSpn } -ErrorAction Stop
        Set-ADComputer -Identity SRV02 -ServicePrincipalNames @{ Add = $WebSpn } -ErrorAction Stop
    }

    if ($Fault -contains 'TimeSkew' -and $PSCmdlet.ShouldProcess('SRV01', 'Disable time sync and move clock +8 minutes')) {
        Invoke-Command -ComputerName $ServerName -ErrorAction Stop -ScriptBlock {
            Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters' -Name Type -Value 'NoSync'
            Restart-Service -Name w32time
            Set-Date -Date (Get-Date).AddMinutes(8) | Out-Null
        }
    }

    if ($Fault -contains 'EncryptionType' -and $PSCmdlet.ShouldProcess('gmsa-web / CL01', 'RC4-only account, AES-only client')) {
        Set-ADServiceAccount -Identity gmsa-web -KerberosEncryptionType RC4 -ErrorAction Stop
        Invoke-Command -ComputerName $ClientName -ErrorAction Stop -ScriptBlock {
            $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters'
            if (-not (Test-Path -Path $key)) { New-Item -Path $key -Force | Out-Null }
            New-ItemProperty -Path $key -Name SupportedEncryptionTypes -Value 24 -PropertyType DWord -Force | Out-Null  # AES128 + AES256
        }
    }

    if ($Fault -contains 'Delegation' -and $PSCmdlet.ShouldProcess('alice', 'Set AccountNotDelegated')) {
        Set-ADAccountControl -Identity alice -AccountNotDelegated $true -ErrorAction Stop
    }

    if ($Fault -contains 'SecureChannel' -and $PSCmdlet.ShouldProcess('SRV02$', 'Reset machine password on the DC only')) {
        $bytes = [byte[]]::new(48)
        [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        # Random machine password nobody knows: built straight into a SecureString, never stored as plain text.
        $throwaway = [System.Security.SecureString]::new()
        foreach ($c in [Convert]::ToBase64String($bytes).ToCharArray()) { $throwaway.AppendChar($c) }
        $throwaway.MakeReadOnly()
        Set-ADAccountPassword -Identity (Get-ADComputer -Identity SRV02) -Reset -NewPassword $throwaway -ErrorAction Stop
        Remove-Variable -Name throwaway, bytes
    }
    Write-Warning -Message "Injected: $($Fault -join ', '). Ask the learner to start from the user's complaint, not from this list."
}
catch {
    Write-Error -Message "Fault injection failed: $($_.Exception.Message)"
    exit 1
}
