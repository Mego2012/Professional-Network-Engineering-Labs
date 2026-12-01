#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Connects a cluster node to the lab iSCSI target over two MPIO paths with CHAP.

.DESCRIPTION
    1. Hardens the storage NICs (no gateway, no DNS registration, jumbo frames).
    2. Starts the MSiSCSI service (Automatic).
    3. Installs Multipath-IO and enables automatic claim for iSCSI; exits asking for a
       reboot if MPIO was just installed.
    4. Adds one target portal per path, then connects a persistent, multipath-enabled
       ONEWAYCHAP session per path. The CHAP secret is read with Read-Host -AsSecureString
       and only decoded in memory for Connect-IscsiTarget.

.PARAMETER TargetPortal
    Target portal addresses, one per path.

.PARAMETER InitiatorPortal
    Local storage NIC addresses, same order as TargetPortal.

.PARAMETER StorageInterface
    Interface aliases of the storage NICs.

.PARAMETER TargetNamePattern
    Wildcard matched against discovered target IQNs.

.PARAMETER ChapUserName
    CHAP user name configured on the target.

.EXAMPLE
    .\Connect-LabIscsiInitiator.ps1 -TargetPortal 10.0.110.50,10.0.111.50 -InitiatorPortal 10.0.110.71,10.0.111.71 -WhatIf

.NOTES
    Lab: win-lab-04-03-iscsi-mpio. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateCount(1, 4)][ipaddress[]]$TargetPortal,
    [Parameter(Mandatory)][ValidateCount(1, 4)][ipaddress[]]$InitiatorPortal,
    [ValidateNotNullOrEmpty()][string[]]$StorageInterface = @('iSCSI-A', 'iSCSI-B'),
    [ValidateNotNullOrEmpty()][string]$TargetNamePattern = '*cluster-target*',
    [ValidateNotNullOrEmpty()][string]$ChapUserName = 'cluster-initiators'
)

$ErrorActionPreference = 'Stop'
if ($TargetPortal.Count -ne $InitiatorPortal.Count) { throw 'TargetPortal and InitiatorPortal must have the same number of entries.' }

# 1. Storage NIC hygiene
foreach ($nic in $StorageInterface) {
    if (-not (Get-NetAdapter -Name $nic -ErrorAction SilentlyContinue)) { Write-Warning "Interface $nic not found"; continue }
    if ($PSCmdlet.ShouldProcess($nic, 'Remove gateway, disable DNS registration, set MTU 9014')) {
        Get-NetRoute -InterfaceAlias $nic -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
            Remove-NetRoute -Confirm:$false
        Set-DnsClient -InterfaceAlias $nic -RegisterThisConnectionsAddress $false
        Set-NetAdapterAdvancedProperty -Name $nic -RegistryKeyword '*JumboPacket' -RegistryValue 9014 -ErrorAction SilentlyContinue
    }
}

# 2. Initiator service
if ($PSCmdlet.ShouldProcess('MSiSCSI', 'Set Automatic and start')) {
    Set-Service -Name MSiSCSI -StartupType Automatic
    Start-Service -Name MSiSCSI
}

# 3. MPIO
if (-not (Get-WindowsFeature -Name Multipath-IO).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Multipath-IO')) {
        Install-WindowsFeature -Name Multipath-IO | Out-Null
        Write-Warning 'MPIO installed. Reboot, then run this script again.'
        return
    }
}
if ($PSCmdlet.ShouldProcess('MSDSM', 'Claim iSCSI devices, default policy Round Robin')) {
    if (-not (Get-MSDSMAutomaticClaimSettings).iSCSI) {
        Enable-MSDSMAutomaticClaim -BusType iSCSI
        Write-Warning 'Automatic claim enabled; a reboot is required before connecting multiple sessions.'
    }
    Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy RR
}

# 4. Portals and sessions
for ($i = 0; $i -lt $TargetPortal.Count; $i++) {
    $tp = $TargetPortal[$i].IPAddressToString
    $ip = $InitiatorPortal[$i].IPAddressToString
    if (-not (Get-IscsiTargetPortal -ErrorAction SilentlyContinue | Where-Object TargetPortalAddress -eq $tp)) {
        if ($PSCmdlet.ShouldProcess($tp, "Add target portal via $ip")) {
            New-IscsiTargetPortal -TargetPortalAddress $tp -InitiatorPortalAddress $ip | Out-Null
        }
    }
}

$target = Get-IscsiTarget -ErrorAction SilentlyContinue | Where-Object NodeAddress -like $TargetNamePattern
if (-not $target) {
    if ($WhatIfPreference) { Write-Verbose 'WhatIf: target discovery skipped.'; return }
    throw "No target matching $TargetNamePattern - check the target ACL (InitiatorIds)."
}

$secure = $null
for ($i = 0; $i -lt $TargetPortal.Count; $i++) {
    $tp = $TargetPortal[$i].IPAddressToString
    $ip = $InitiatorPortal[$i].IPAddressToString
    $existing = Get-IscsiConnection -ErrorAction SilentlyContinue |
        Where-Object { $_.TargetAddress -eq $tp -and $_.InitiatorAddress -eq $ip }
    if ($existing) { Write-Verbose "Session $ip -> $tp already exists"; continue }
    if ($PSCmdlet.ShouldProcess("$ip -> $tp", 'Connect persistent multipath ONEWAYCHAP session')) {
        if (-not $secure) { $secure = Read-Host -AsSecureString -Prompt "CHAP secret for $ChapUserName" }
        $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try {
            Connect-IscsiTarget -NodeAddress $target.NodeAddress -TargetPortalAddress $tp -InitiatorPortalAddress $ip `
                -IsPersistent $true -IsMultipathEnabled $true -AuthenticationType ONEWAYCHAP `
                -ChapUsername $ChapUserName -ChapSecret ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)) | Out-Null
        }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    }
}

Get-IscsiSession | Format-Table InitiatorPortalAddress, TargetNodeAddress, IsConnected, IsPersistent, AuthenticationType -AutoSize
& mpclaim.exe -s -d
