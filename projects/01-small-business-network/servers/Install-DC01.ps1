<#
.SYNOPSIS
    Builds DC01 for project 01-small-business-network: static IP, AD DS forest
    corp.example.com, DNS forwarder, reverse zones, OUs and a departmental file share.

.DESCRIPTION
    Run the script twice on a fresh Windows Server 2022 (Desktop Experience or Core):
      1. -Phase Promote    : renames the server, sets the static IP on VLAN 100,
                             installs AD DS + DNS + File Server roles and creates the
                             forest. The server reboots automatically at the end.
      2. -Phase PostConfig : after the reboot, adds the DNS forwarder to the
                             simulated ISP resolver, creates reverse lookup zones for
                             every LAN in the addressing plan, creates OUs and
                             groups, and publishes \\DC01\Shared with NTFS ACLs.

    DHCP is intentionally NOT installed: in this project HQ-R1 is the DHCP server
    (see README section 7). The DSRM password is read interactively with
    Read-Host -AsSecureString and never stored.

    Static review only - not executed on an emulator.

.PARAMETER Phase
    Promote or PostConfig.

.PARAMETER InterfaceAlias
    Name of the network adapter connected to HQ-SW1 Gi0/3 (default "Ethernet").

.EXAMPLE
    .\Install-DC01.ps1 -Phase Promote -WhatIf
    Shows every change the promote phase would make without applying it.

.EXAMPLE
    .\Install-DC01.ps1 -Phase PostConfig -Verbose
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Promote', 'PostConfig')]
    [string]$Phase,

    [string]$InterfaceAlias = 'Ethernet',
    [string]$ComputerName = 'DC01',
    [string]$IPAddress = '10.0.100.10',
    [int]$PrefixLength = 24,
    [string]$Gateway = '10.0.100.1',
    [string]$DomainName = 'corp.example.com',
    [string]$NetbiosName = 'CORP',
    [string]$Forwarder = '198.51.100.53',
    [string]$ShareRoot = 'D:\Shares\Shared'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-PromotePhase {
    if ($env:COMPUTERNAME -ne $ComputerName -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename to $ComputerName")) {
        Rename-Computer -NewName $ComputerName -Force
        Write-Warning 'Computer renamed. Reboot, then run -Phase Promote again.'
        return
    }

    $existing = Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -eq $IPAddress }
    if (-not $existing -and $PSCmdlet.ShouldProcess($InterfaceAlias, "Set static IPv4 $IPAddress/$PrefixLength gw $Gateway")) {
        Set-NetIPInterface -InterfaceAlias $InterfaceAlias -Dhcp Disabled
        New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress $IPAddress -PrefixLength $PrefixLength -DefaultGateway $Gateway | Out-Null
        # A DC points to itself (loopback) for DNS once promoted.
        Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses '127.0.0.1'
    }

    if ($PSCmdlet.ShouldProcess($ComputerName, 'Install AD-Domain-Services, DNS, FS-FileServer')) {
        Install-WindowsFeature -Name AD-Domain-Services, DNS, FS-FileServer -IncludeManagementTools | Out-Null
    }

    if ($PSCmdlet.ShouldProcess($DomainName, 'Create new AD DS forest (server reboots)')) {
        $dsrm = Read-Host -Prompt 'Directory Services Restore Mode password' -AsSecureString
        Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetbiosName `
            -ForestMode WinThreshold -DomainMode WinThreshold -InstallDns `
            -SafeModeAdministratorPassword $dsrm -NoRebootOnCompletion:$false -Force
    }
}

function Invoke-PostConfigPhase {
    Import-Module ActiveDirectory
    Import-Module DnsServer

    if ($PSCmdlet.ShouldProcess('DNS', "Forward external queries to $Forwarder")) {
        Set-DnsServerForwarder -IPAddress $Forwarder -UseRootHint $false
    }

    # Reverse zones for every subnet in the addressing plan.
    foreach ($net in '10.0.10.0/24', '10.0.20.0/24', '10.0.99.0/24', '10.0.100.0/24') {
        $o = $net.Split('/')[0].Split('.')
        $zoneName = "$($o[2]).$($o[1]).$($o[0]).in-addr.arpa"
        if (-not (Get-DnsServerZone -Name $zoneName -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess($net, 'Create AD-integrated reverse zone')) {
            Add-DnsServerPrimaryZone -NetworkId $net -ReplicationScope Domain -DynamicUpdate Secure
        }
    }

    # Infrastructure host records so admins can SSH by name.
    $records = @{ 'hq-r1' = '10.0.99.1'; 'hq-sw1' = '10.0.99.11'; 'hq-sw2' = '10.0.99.12'; 'ap1' = '10.0.99.21' }
    foreach ($name in $records.Keys) {
        if (-not (Get-DnsServerResourceRecord -ZoneName $DomainName -Name $name -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess("$name.$DomainName", "A $($records[$name])")) {
            Add-DnsServerResourceRecordA -ZoneName $DomainName -Name $name -IPv4Address $records[$name] -CreatePtr
        }
    }

    $domainDn = (Get-ADDomain).DistinguishedName
    $base = "OU=Company,$domainDn"
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq 'Company'" -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($base, 'Create OU tree')) {
        New-ADOrganizationalUnit -Name 'Company' -Path $domainDn -ProtectedFromAccidentalDeletion $true
        foreach ($ou in 'Users', 'Computers', 'Groups', 'Servers') {
            New-ADOrganizationalUnit -Name $ou -Path $base -ProtectedFromAccidentalDeletion $true
        }
    }

    foreach ($grp in 'GG-Staff', 'GG-Managers', 'DL-Shared-Modify', 'DL-Shared-Read') {
        if (-not (Get-ADGroup -Filter "Name -eq '$grp'" -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess($grp, 'Create group')) {
            $scope = if ($grp -like 'DL-*') { 'DomainLocal' } else { 'Global' }
            New-ADGroup -Name $grp -GroupScope $scope -GroupCategory Security -Path "OU=Groups,$base"
        }
    }
    if ($PSCmdlet.ShouldProcess('AGDLP', 'Nest global groups into domain-local groups')) {
        Add-ADGroupMember -Identity 'DL-Shared-Modify' -Members 'GG-Managers'
        Add-ADGroupMember -Identity 'DL-Shared-Read' -Members 'GG-Staff'
    }

    if (-not (Test-Path $ShareRoot) -and $PSCmdlet.ShouldProcess($ShareRoot, 'Create folder')) {
        New-Item -Path $ShareRoot -ItemType Directory -Force | Out-Null
    }
    if (-not (Get-SmbShare -Name 'Shared' -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess('\\DC01\Shared', 'Publish SMB share (access-based enumeration)')) {
        New-SmbShare -Name 'Shared' -Path $ShareRoot -FullAccess 'CORP\Domain Admins' `
            -ChangeAccess 'CORP\DL-Shared-Modify' -ReadAccess 'CORP\DL-Shared-Read' `
            -FolderEnumerationMode AccessBased | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($ShareRoot, 'Apply NTFS permissions (inheritance removed)')) {
        $acl = Get-Acl -Path $ShareRoot
        $acl.SetAccessRuleProtection($true, $false)
        $inherit = 'ContainerInherit,ObjectInherit'
        $rules = @(
            @('BUILTIN\Administrators', 'FullControl'),
            @('NT AUTHORITY\SYSTEM', 'FullControl'),
            @('CORP\DL-Shared-Modify', 'Modify'),
            @('CORP\DL-Shared-Read', 'ReadAndExecute')
        )
        foreach ($r in $rules) {
            $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($r[0], $r[1], $inherit, 'None', 'Allow')))
        }
        Set-Acl -Path $ShareRoot -AclObject $acl
    }

    # The PDC emulator is the domain time source; it follows HQ-R1, which follows ISP1.
    if ($PSCmdlet.ShouldProcess('W32Time', 'Sync PDC emulator from HQ-R1 (10.0.100.1)')) {
        & w32tm.exe /config /manualpeerlist:'10.0.100.1,0x8' /syncfromflags:manual /reliable:yes /update | Out-Null
        Restart-Service -Name W32Time
    }
    Write-Verbose 'PostConfig complete. Verify with: Get-ADDomain; Resolve-DnsName www.example.net; Get-SmbShare Shared'
}

switch ($Phase) {
    'Promote' { Invoke-PromotePhase }
    'PostConfig' { Invoke-PostConfigPhase }
}
