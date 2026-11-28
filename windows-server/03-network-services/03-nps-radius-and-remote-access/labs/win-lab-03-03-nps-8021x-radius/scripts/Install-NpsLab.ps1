#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prepares SRV-NPS01 as the RADIUS server for lab win-lab-03-03-nps-8021x-radius.

.DESCRIPTION
    - Installs the Network Policy and Access Services role (NPAS).
    - Registers NPS in Active Directory (membership of 'RAS and IAS Servers').
    - Creates the AD groups used as policy conditions (needs RSAT AD PowerShell).
    - Adds the switch as a RADIUS client; the shared secret is read twice with
      Read-Host -AsSecureString, compared, decoded only in memory and zeroed.
    - Enables Success/Failure auditing for the 'Network Policy Server' subcategory
      so events 6272/6273 are written to the Security log.
    - Enables the built-in NPS firewall rules.
    - Warns if no certificate with the Server Authentication EKU exists (needed for PEAP).
    Network policies themselves are created in the NPS console (no cmdlet exists); see the lab README.

.PARAMETER RadiusClientName
    Friendly name of the RADIUS client (used in policy conditions).

.PARAMETER RadiusClientAddress
    Source IP address of the RADIUS client (switch Vlan100 address).

.PARAMETER Domain
    AD domain to register NPS in.

.PARAMETER GroupOU
    Distinguished name of the OU for the policy groups.

.EXAMPLE
    .\Install-NpsLab.ps1 -RadiusClientName SW1 -RadiusClientAddress 10.0.100.1 -WhatIf

.NOTES
    Lab: win-lab-03-03-nps-8021x-radius. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]{1,32}$')]
    [string]$RadiusClientName,

    [Parameter(Mandatory)]
    [ipaddress]$RadiusClientAddress,

    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$Domain = 'corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$GroupOU = 'OU=Groups,DC=corp,DC=example,DC=com'
)

$ErrorActionPreference = 'Stop'

function ConvertFrom-LabSecureString {
    param([Parameter(Mandatory)][securestring]$SecureString)
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureString)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

# 1. Role
foreach ($feature in 'NPAS', 'RSAT-AD-PowerShell') {
    if (-not (Get-WindowsFeature -Name $feature).Installed) {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install $feature")) {
            Install-WindowsFeature -Name $feature -IncludeManagementTools | Out-Null
        }
    }
}
Import-Module ActiveDirectory

# 2. Register in AD
$computer = Get-ADComputer -Identity $env:COMPUTERNAME
$rasGroup = Get-ADGroup -Identity 'RAS and IAS Servers'
$isMember = Get-ADGroupMember -Identity $rasGroup | Where-Object SID -eq $computer.SID
if (-not $isMember -and $PSCmdlet.ShouldProcess($Domain, "Register $env:COMPUTERNAME in RAS and IAS Servers")) {
    & netsh.exe ras add registeredserver domain=$Domain server=$env:COMPUTERNAME
    Write-Warning 'Restart the server (or at least the IAS service) so the new group membership takes effect.'
}

# 3. Policy groups
foreach ($group in 'NPS-Wired-Access', 'NPS-Network-Admins') {
    if (-not (Get-ADGroup -Filter "Name -eq '$group'")) {
        if ($PSCmdlet.ShouldProcess($group, "Create global security group in $GroupOU")) {
            New-ADGroup -Name $group -GroupScope Global -GroupCategory Security -Path $GroupOU `
                -Description 'Used as an NPS network policy condition (lab 03-03)'
        }
    }
}

# 4. RADIUS client
Import-Module NPS
if (Get-NpsRadiusClient | Where-Object Name -eq $RadiusClientName) {
    Write-Verbose "RADIUS client $RadiusClientName already exists; use Set-NpsRadiusClient to change it."
}
elseif ($PSCmdlet.ShouldProcess($RadiusClientName, "Add RADIUS client $RadiusClientAddress")) {
    $first = Read-Host -AsSecureString -Prompt "Shared secret for $RadiusClientName"
    $second = Read-Host -AsSecureString -Prompt 'Confirm shared secret'
    $plain = ConvertFrom-LabSecureString -SecureString $first
    if ($plain -ne (ConvertFrom-LabSecureString -SecureString $second)) { throw 'Shared secrets do not match.' }
    if ($plain.Length -lt 16) { throw 'Use a shared secret of at least 16 characters.' }
    New-NpsRadiusClient -Name $RadiusClientName -Address $RadiusClientAddress.IPAddressToString -SharedSecret $plain | Out-Null
    $plain = $null
}

# 5. Auditing and firewall
if ($PSCmdlet.ShouldProcess('Network Policy Server audit subcategory', 'Enable success and failure auditing')) {
    & auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable | Out-Null
}
if ($PSCmdlet.ShouldProcess('Network Policy Server firewall rules', 'Enable')) {
    Get-NetFirewallRule -DisplayGroup 'Network Policy Server' | Enable-NetFirewallRule
}

# 6. Certificate check for PEAP
$serverAuthOid = '1.3.6.1.5.5.7.3.1'
$cert = Get-ChildItem -Path Cert:\LocalMachine\My | Where-Object {
    $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date) -and ($_.EnhancedKeyUsageList.ObjectId -contains $serverAuthOid)
}
if (-not $cert) {
    Write-Warning 'No valid certificate with Server Authentication EKU found. Enrol the RAS and IAS Server template before configuring PEAP.'
}
else {
    $cert | Select-Object Subject, Thumbprint, NotAfter | Format-Table -AutoSize
}

Get-NpsRadiusClient | Format-Table Name, Address, Enabled -AutoSize
