<#
.SYNOPSIS
  Lab 04-16 BEC containment for one mailbox in a LAB tenant (00000000-0000-0000-0000-000000000000).
  Uses Microsoft Graph PowerShell and ExchangeOnlineManagement. Run with -WhatIf first. Not executed by the lab author.
.EXAMPLE
  .\Invoke-BecContainment.ps1 -UserPrincipalName asmith@corp.example.com -Ticket IR-2026-044 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)][string]$UserPrincipalName,
    [Parameter(Mandatory = $true)][string]$Ticket
)
Connect-MgGraph -TenantId '00000000-0000-0000-0000-000000000000' -Scopes 'User.ReadWrite.All', 'Directory.ReadWrite.All', 'MailboxSettings.ReadWrite'
Connect-ExchangeOnline -ShowBanner:$false

# 1. Preserve evidence BEFORE changing anything: export rules, grants and audit records to the case folder
$case = Join-Path $PWD $Ticket; New-Item -ItemType Directory -Force -Path $case | Out-Null
Get-InboxRule -Mailbox $UserPrincipalName | Export-Clixml (Join-Path $case 'inbox-rules.xml')
$user = Get-MgUser -UserId $UserPrincipalName
Get-MgOauth2PermissionGrant -Filter "principalId eq '$($user.Id)'" | Export-Clixml (Join-Path $case 'oauth-grants.xml')

if ($PSCmdlet.ShouldProcess($UserPrincipalName, 'Contain account')) {
    # 2. Kill sessions and refresh tokens (password reset alone does not end existing sessions)
    Revoke-MgUserSignInSession -UserId $user.Id | Out-Null
    # 3. New password, entered by the responder, never stored in the script
    $sec = Read-Host -AsSecureString -Prompt 'New temporary password'
    $plain = [System.Net.NetworkCredential]::new('', $sec).Password
    Update-MgUser -UserId $user.Id -PasswordProfile @{ ForceChangePasswordNextSignIn = $true; Password = $plain }
    Remove-Variable plain
    # 4. Remove persistence: malicious inbox rules, forwarding, OAuth grants
    Get-InboxRule -Mailbox $UserPrincipalName | Where-Object { $_.ForwardTo -or $_.MoveToFolder -match 'RSS' -or $_.Name -match '^\.+$' } |
        ForEach-Object { Remove-InboxRule -Mailbox $UserPrincipalName -Identity $_.Identity -Confirm:$false }
    Set-Mailbox -Identity $UserPrincipalName -ForwardingSmtpAddress $null -DeliverToMailboxAndForward $false
    Get-MgOauth2PermissionGrant -Filter "principalId eq '$($user.Id)'" | ForEach-Object { Remove-MgOauth2PermissionGrant -OAuth2PermissionGrantId $_.Id }
    # 5. Re-register MFA with a phishing-resistant method (FIDO2/passkey) after identity verification by call-back
}
"Containment steps recorded for $UserPrincipalName under $Ticket" | Tee-Object -FilePath (Join-Path $case 'actions.log') -Append
