#Requires -Version 5.1
<#
.SYNOPSIS
    Collects read-only RADIUS evidence on an NPS server for lab 03-03-03.

.DESCRIPTION
    - Security log 6272 (granted) / 6273 (denied) with user, client friendly name, policy and reason code.
    - System log events 13 (request from an unknown RADIUS client address) and 18 (invalid
      Message-Authenticator, usually a shared-secret mismatch) from the NPS source.
    - RADIUS clients, Server Authentication certificates and the state of the NPS firewall rules.

.PARAMETER Minutes
    How far back to search (default 60).

.EXAMPLE
    .\Get-RadiusLabEvidence.ps1 -Minutes 30

.NOTES
    Lab: win-lab-03-03-03-radius-8021x-fault-hunt. Static review only - not executed on an emulator.
    Run elevated: reading the Security log requires administrative rights.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 10080)]
    [int]$Minutes = 60
)

$since = (Get-Date).AddMinutes(-$Minutes)

function Get-EventField {
    param($Xml, [string]$Name)
    ($Xml.Event.EventData.Data | Where-Object Name -eq $Name).'#text'
}

Write-Verbose 'Security log 6272/6273'
Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 6272, 6273; StartTime = $since } -ErrorAction SilentlyContinue |
    ForEach-Object {
        $x = [xml]$_.ToXml()
        [pscustomobject]@{
            TimeCreated = $_.TimeCreated
            Id          = $_.Id
            Result      = $(if ($_.Id -eq 6272) { 'Granted' } else { 'Denied' })
            User        = Get-EventField $x 'FullyQualifiedSubjectUserName'
            Client      = Get-EventField $x 'ClientName'
            Policy      = Get-EventField $x 'NetworkPolicyName'
            ReasonCode  = Get-EventField $x 'ReasonCode'
        }
    } | Format-Table -AutoSize

Write-Verbose 'System log NPS events 13 and 18'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'NPS'; Id = 13, 18; StartTime = $since } -ErrorAction SilentlyContinue |
    Select-Object TimeCreated, Id, @{ n = 'Message'; e = { $_.Message.Split([Environment]::NewLine)[0] } } |
    Format-Table -AutoSize -Wrap

Get-NpsRadiusClient | Format-Table Name, Address, Enabled -AutoSize

Get-ChildItem -Path Cert:\LocalMachine\My | Where-Object { $_.EnhancedKeyUsageList.ObjectId -contains '1.3.6.1.5.5.7.3.1' } |
    Format-Table Subject, Issuer, NotAfter, Thumbprint -AutoSize

Get-NetFirewallRule -DisplayGroup 'Network Policy Server' -ErrorAction SilentlyContinue |
    Format-Table DisplayName, Enabled, Direction, Action -AutoSize
