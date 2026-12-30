<#
.SYNOPSIS
  Lab 04-11 leaver automation for Active Directory (run on DC01 or an admin host with RSAT). Supports -WhatIf.
.EXAMPLE
  .\Invoke-Leaver.ps1 -SamAccountName pmartin -Ticket HR-5521 -WhatIf
  .\Invoke-Leaver.ps1 -SamAccountName pmartin -Ticket HR-5521
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)][string]$SamAccountName,
    [Parameter(Mandatory = $true)][ValidatePattern('^HR-\d+$')][string]$Ticket,
    [string]$DisabledOU = 'OU=Disabled Users,DC=corp,DC=example,DC=com'
)
Import-Module ActiveDirectory
$user = Get-ADUser -Identity $SamAccountName -Properties MemberOf, Manager, Description
if ($user.SamAccountName -match '^(adm-|svc-)') { throw "Refusing to process privileged/service account $SamAccountName by this runbook" }

$groups = $user.MemberOf | Get-ADGroup | Select-Object -ExpandProperty Name
$record = [pscustomobject]@{ User = $SamAccountName; Ticket = $Ticket; Groups = ($groups -join ';'); When = (Get-Date).ToUniversalTime().ToString('o') }

if ($PSCmdlet.ShouldProcess($SamAccountName, 'Disable, reset password, remove groups, move to Disabled OU')) {
    Disable-ADAccount -Identity $user
    # Random password nobody knows: stops reuse if the account is re-enabled by mistake
    $bytes = New-Object byte[] 32; [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    Set-ADAccountPassword -Identity $user -Reset -NewPassword (ConvertTo-SecureString ([Convert]::ToBase64String($bytes)) -AsPlainText -Force)
    foreach ($g in $user.MemberOf) { Remove-ADGroupMember -Identity $g -Members $user -Confirm:$false }
    Set-ADUser -Identity $user -Description "Disabled $($record.When) $Ticket (was: $($user.Description))"
    Move-ADObject -Identity $user.DistinguishedName -TargetPath $DisabledOU
    # Federated sessions/tokens: revoke in the IdP too (Keycloak admin console or kcadm: users/<id>/logout)
}
$record | Export-Csv -Path ".\leaver-audit.csv" -Append -NoTypeInformation
$record
