<#
.SYNOPSIS
    Installs and configures NPS on SRV-NPS01 as the RADIUS server for wired 802.1X/MAB
    (project 10-complete-enterprise-infrastructure). Device administration uses TACACS+
    on SRV-AAA01 in this project, so only access switches are RADIUS clients.

.DESCRIPTION
    - Installs the Network Policy and Access Services role (NPAS).
    - Registers NPS in Active Directory (RAS and IAS Servers group) so it can read
      user dial-in properties.
    - Creates one RADIUS client per Cisco device. The shared secret is read once
      with Read-Host -AsSecureString and must equal the "key" configured under
      "radius server NPS01" on HQ-ASW1 (CHANGE_ME_LAB_ONLY in the repo).
    - Optionally imports network policies from an XML file exported from a
      reference NPS (Export-NpsConfiguration). The policies to create are listed
      in README section 7 (EAP-TLS for computers, PEAP fallback, MAB for printers).
    - Checks that a computer certificate with the Server Authentication EKU is
      present, because PEAP and EAP-TLS fail without one.
    - Enables accounting to local log files (SQL-compatible format).

    Static review only - not executed on an emulator.

.PARAMETER RadiusClient
    Hashtable of client name -> source IPv4 address (the device's RADIUS source interface).

.PARAMETER PolicyTemplatePath
    Optional path of an NPS configuration XML to import.

.EXAMPLE
    .\Install-NpsRadius.ps1 -WhatIf

.EXAMPLE
    .\Install-NpsRadius.ps1 -PolicyTemplatePath C:\Build\nps-policies.xml -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateNotNullOrEmpty()]
    [hashtable]$RadiusClient = @{
        'HQ-ASW1' = '10.0.99.11'
    },

    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$PolicyTemplatePath,

    [ValidateNotNullOrEmpty()][string]$DomainName = 'corp.example.com',
    [ValidateNotNullOrEmpty()][string]$AccountingLogPath = 'C:\NPS\Logs'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name NPAS).Installed -and $PSCmdlet.ShouldProcess('NPAS', 'Install role')) {
    Install-WindowsFeature -Name NPAS -IncludeManagementTools | Out-Null
}
Import-Module NPS

if ($PSCmdlet.ShouldProcess($DomainName, "Register NPS server $env:COMPUTERNAME in AD")) {
    & netsh.exe nps add registeredserver domain=$DomainName server=$env:COMPUTERNAME | Out-Null
}

$secure = Read-Host -Prompt 'RADIUS shared secret (same as the radius server NPS01 key on HQ-ASW1)' -AsSecureString
# New-NpsRadiusClient only accepts a string; convert in memory, never written to disk.
$plain = [System.Net.NetworkCredential]::new('', $secure).Password
try {
    foreach ($name in $RadiusClient.Keys) {
        $address = $RadiusClient[$name]
        $existing = Get-NpsRadiusClient | Where-Object { $_.Name -eq $name }
        if ($existing) {
            if ($PSCmdlet.ShouldProcess($name, "Update RADIUS client $address")) {
                Set-NpsRadiusClient -Name $name -Address $address -SharedSecret $plain | Out-Null
            }
        }
        elseif ($PSCmdlet.ShouldProcess($name, "Create RADIUS client $address (vendor RADIUS Standard)")) {
            New-NpsRadiusClient -Name $name -Address $address -SharedSecret $plain -VendorName 'RADIUS Standard' | Out-Null
        }
    }
}
finally {
    $plain = $null
}

if ($PolicyTemplatePath -and $PSCmdlet.ShouldProcess($PolicyTemplatePath, 'Import NPS policies (replaces existing policies)')) {
    $backup = Join-Path -Path $env:TEMP -ChildPath ("nps-before-import-{0:yyyyMMddHHmm}.xml" -f (Get-Date))
    Export-NpsConfiguration -Path $backup
    Import-NpsConfiguration -Path $PolicyTemplatePath
    Write-Verbose "Previous configuration saved to $backup"
}

# Accounting to local text files (one file per day, IAS/DTS compatible)
if ($PSCmdlet.ShouldProcess($AccountingLogPath, 'Enable NPS accounting log files')) {
    New-Item -Path $AccountingLogPath -ItemType Directory -Force | Out-Null
    & netsh.exe nps set filelog path=$AccountingLogPath format=DTS frequency=DAILY deleteifull=YES | Out-Null
}

# Audit NPS authentication events (Event IDs 6272/6273) in the Security log
if ($PSCmdlet.ShouldProcess('Network Policy Server audit subcategory', 'Enable success and failure auditing')) {
    & auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable | Out-Null
}

$serverAuth = '1.3.6.1.5.5.7.3.1'
$certificates = @(Get-ChildItem -Path Cert:\LocalMachine\My |
        Where-Object { $_.NotAfter -gt (Get-Date) -and ($_.EnhancedKeyUsageList.ObjectId -contains $serverAuth) })
if ($certificates.Count -eq 0) {
    Write-Warning 'No valid Server Authentication certificate found. PEAP/EAP-TLS will fail until a certificate is enrolled (run Install-EnterpriseCa.ps1 first; RAS and IAS Server template autoenrolls).'
}

Get-NpsRadiusClient | Select-Object Name, Address, Enabled | Format-Table -AutoSize | Out-String | Write-Output
Write-Output 'Next: create the network policies listed in README section 7, then on HQ-ASW1: test aaa group NPS-GRP <user> <pass> new-code'
