<#
.SYNOPSIS
    Creates and links the GPOs that prepare Windows clients for the Cisco network
    (project 07-cisco-microsoft-integrated-infrastructure).

.DESCRIPTION
    Creates two GPOs with the GroupPolicy module and links them to
    OU=Workstations,OU=CORP:

      CORP-Client-Network-Baseline
        - Wired AutoConfig service (dot3svc) set to Automatic, so the 802.1X
          supplicant runs at boot (required for machine authentication).
        - Windows Time: NT5DS (domain hierarchy) for members; DC01 (PDC) follows HQ-R1.
        - DNS suffix search list corp.example.com.
        - Disable LLMNR (name resolution must use the DCs).
      CORP-Client-Firewall-Logging
        - Windows Defender Firewall enabled on the Domain profile, dropped
          packets logged, ICMP echo allowed from the management VLAN.

    The wired 802.1X profile itself (PEAP or EAP-TLS, "User or computer
    authentication") lives in "Computer Configuration > Policies > Windows
    Settings > Security Settings > Wired Network (IEEE 802.3) Policies". That
    node has no PowerShell provider; create it once in the GPMC editor (README
    section 7) or import a profile exported with "netsh lan export profile".

    Static review only - not executed on an emulator.

.EXAMPLE
    .\New-ClientBaselineGpo.ps1 -WhatIf

.EXAMPLE
    .\New-ClientBaselineGpo.ps1 -TargetOu 'OU=Workstations,OU=CORP,DC=corp,DC=example,DC=com' -Verbose
#>
#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$TargetOu = 'OU=Workstations,OU=CORP,DC=corp,DC=example,DC=com',

    [ValidateNotNullOrEmpty()]
    [string]$DnsSuffix = 'corp.example.com',

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$ManagementSubnet = '10.0.99.0/24'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy

function Get-OrCreateGpo {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([Parameter(Mandatory = $true)][string]$Name, [string]$Comment)
    $gpo = Get-GPO -Name $Name -ErrorAction SilentlyContinue
    if (-not $gpo -and $PSCmdlet.ShouldProcess($Name, 'Create GPO')) {
        $gpo = New-GPO -Name $Name -Comment $Comment
    }
    return $gpo
}

function Set-PolicyValue {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$GpoName,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$ValueName,
        [Parameter(Mandatory = $true)][ValidateSet('String', 'DWord', 'ExpandString', 'MultiString')][string]$Type,
        [Parameter(Mandatory = $true)]$Value
    )
    if ($PSCmdlet.ShouldProcess("$GpoName : $Key\$ValueName", "Set $Type = $Value")) {
        Set-GPRegistryValue -Name $GpoName -Key $Key -ValueName $ValueName -Type $Type -Value $Value | Out-Null
    }
}

# ---------------- GPO 1: network baseline ----------------
$baseline = 'CORP-Client-Network-Baseline'
Get-OrCreateGpo -Name $baseline -Comment 'dot3svc, time, DNS suffix, LLMNR off - project 07' | Out-Null

# dot3svc start type 2 = Automatic. This key is outside the Policies hive, so the value
# persists ("tattoos") if the GPO is later removed - acceptable for a service start type.
Set-PolicyValue -GpoName $baseline -Key 'HKLM\SYSTEM\CurrentControlSet\Services\dot3svc' -ValueName 'Start' -Type DWord -Value 2
# Windows Time client: domain hierarchy
Set-PolicyValue -GpoName $baseline -Key 'HKLM\SOFTWARE\Policies\Microsoft\W32Time\Parameters' -ValueName 'Type' -Type String -Value 'NT5DS'
Set-PolicyValue -GpoName $baseline -Key 'HKLM\SOFTWARE\Policies\Microsoft\W32Time\TimeProviders\NtpClient' -ValueName 'Enabled' -Type DWord -Value 1
# DNS suffix search list
Set-PolicyValue -GpoName $baseline -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' -ValueName 'SearchList' -Type String -Value $DnsSuffix
# Turn off multicast name resolution (LLMNR)
Set-PolicyValue -GpoName $baseline -Key 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' -ValueName 'EnableMulticast' -Type DWord -Value 0

# ---------------- GPO 2: firewall and logging ----------------
$firewall = 'CORP-Client-Firewall-Logging'
Get-OrCreateGpo -Name $firewall -Comment 'Defender Firewall domain profile + logging - project 07' | Out-Null
$fwKey = 'HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'
Set-PolicyValue -GpoName $firewall -Key $fwKey -ValueName 'EnableFirewall' -Type DWord -Value 1
Set-PolicyValue -GpoName $firewall -Key $fwKey -ValueName 'DefaultInboundAction' -Type DWord -Value 1
Set-PolicyValue -GpoName $firewall -Key "$fwKey\Logging" -ValueName 'LogDroppedPackets' -Type DWord -Value 1
Set-PolicyValue -GpoName $firewall -Key "$fwKey\Logging" -ValueName 'LogFileSize' -Type DWord -Value 16384

$domain = ($TargetOu -split ',' | Where-Object { $_ -like 'DC=*' } | ForEach-Object { $_.Substring(3) }) -join '.'
$gpoSession = "$domain\$firewall"
if ($PSCmdlet.ShouldProcess($gpoSession, "Allow ICMPv4 echo from $ManagementSubnet")) {
    $store = Open-NetGPO -PolicyStore $gpoSession
    if (-not (Get-NetFirewallRule -GPOSession $store -Name 'CORP-ICMP-MGMT' -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -GPOSession $store -Name 'CORP-ICMP-MGMT' -DisplayName 'CORP ICMP echo from MGMT' `
            -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -RemoteAddress $ManagementSubnet -Action Allow -Profile Domain | Out-Null
    }
    Save-NetGPO -GPOSession $store
}

# ---------------- Links ----------------
foreach ($name in $baseline, $firewall) {
    $linked = (Get-GPInheritance -Target $TargetOu).GpoLinks | Where-Object { $_.DisplayName -eq $name }
    if (-not $linked -and $PSCmdlet.ShouldProcess($TargetOu, "Link $name")) {
        New-GPLink -Name $name -Target $TargetOu -LinkEnabled Yes | Out-Null
    }
}

Write-Output "GPOs linked to $TargetOu. On a client: gpupdate /force ; gpresult /r ; sc.exe qc dot3svc ; w32tm /query /source"
