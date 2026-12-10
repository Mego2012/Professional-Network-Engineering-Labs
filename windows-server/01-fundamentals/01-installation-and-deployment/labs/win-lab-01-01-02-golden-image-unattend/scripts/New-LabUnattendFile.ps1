<#
.SYNOPSIS
    Generates a per-node unattend.xml (specialize + oobeSystem passes) for a generalized Server Core image.

.DESCRIPTION
    Implements Task 3 of lab win-lab-01-01-02-golden-image-unattend. The answer file sets:
      specialize : computer name, time zone, static IPv4 address, default gateway, DNS servers
      oobeSystem : local Administrator password (encoded, NOT encrypted), EULA/OOBE pages hidden
    The password is read with Read-Host -AsSecureString unless -AdministratorPassword is passed.
    Unattend "encoding" is only Base64 of UTF-16LE(password + 'AdministratorPassword'): treat the
    file as a secret, keep it out of source control and delete it after deployment (see section 14).

.PARAMETER ComputerName
    NetBIOS name of the new server (15 characters max).

.PARAMETER IPAddress
    Static IPv4 address, e.g. 10.0.100.21.

.PARAMETER PrefixLength
    Prefix length, default 24.

.PARAMETER Gateway
    Default gateway, default 10.0.100.1 (Hyper-V host NAT).

.PARAMETER DnsServer
    One or more DNS servers, default 10.0.100.1.

.PARAMETER InterfaceIdentifier
    Adapter identifier for Microsoft-Windows-TCPIP: the MAC address in 00-15-5D-xx-xx-xx form (recommended,
    matches the static MAC set on the VM) or the interface name ('Ethernet').

.PARAMETER TimeZone
    Windows time zone ID, default 'UTC'.

.PARAMETER AdministratorPassword
    SecureString for the local Administrator. Prompted for when omitted.

.PARAMETER Path
    Output file. Default .\unattend-<ComputerName>.xml

.EXAMPLE
    .\New-LabUnattendFile.ps1 -ComputerName SRV02 -IPAddress 10.0.100.21 -InterfaceIdentifier 00-15-5D-64-00-21 -WhatIf

.NOTES
    Lab: win-lab-01-01-02-golden-image-unattend. Validation status: static review - not executed.
    Validate the output with Windows System Image Manager (Windows ADK) against the image catalog.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$ComputerName,

    [Parameter(Mandatory)]
    [ipaddress]$IPAddress,

    [ValidateRange(8, 30)]
    [int]$PrefixLength = 24,

    [ipaddress]$Gateway = '10.0.100.1',

    [ipaddress[]]$DnsServer = @('10.0.100.1'),

    [ValidateNotNullOrEmpty()]
    [string]$InterfaceIdentifier = 'Ethernet',

    [ValidateNotNullOrEmpty()]
    [string]$TimeZone = 'UTC',

    [securestring]$AdministratorPassword,

    [ValidateNotNullOrEmpty()]
    [string]$Path = (Join-Path -Path (Get-Location) -ChildPath "unattend-$ComputerName.xml")
)

$ErrorActionPreference = 'Stop'

if (-not $AdministratorPassword) {
    $AdministratorPassword = Read-Host -Prompt "Local Administrator password for $ComputerName (lab only)" -AsSecureString
}

# Encode as Windows Setup expects for PlainText=false: Base64(UTF-16LE(password + 'AdministratorPassword')).
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($AdministratorPassword)
try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($plain + 'AdministratorPassword'))
}
finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    Remove-Variable -Name plain -ErrorAction SilentlyContinue
}

$comp = 'processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS"'
$dnsXml = ($DnsServer | ForEach-Object -Begin { $i = 0 } -Process {
        $i++; "            <IpAddress wcm:action=`"add`" wcm:keyValue=`"$i`">$_</IpAddress>"
    }) -join "`n"

$xml = @"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
  <settings pass="specialize">
    <component name="Microsoft-Windows-Shell-Setup" $comp>
      <ComputerName>$ComputerName</ComputerName>
      <TimeZone>$TimeZone</TimeZone>
      <RegisteredOrganization>Corp Lab</RegisteredOrganization>
    </component>
    <component name="Microsoft-Windows-TCPIP" $comp>
      <Interfaces>
        <Interface wcm:action="add">
          <Identifier>$InterfaceIdentifier</Identifier>
          <Ipv4Settings>
            <DhcpEnabled>false</DhcpEnabled>
          </Ipv4Settings>
          <UnicastIpAddresses>
            <IpAddress wcm:action="add" wcm:keyValue="1">$IPAddress/$PrefixLength</IpAddress>
          </UnicastIpAddresses>
          <Routes>
            <Route wcm:action="add">
              <Identifier>0</Identifier>
              <Prefix>0.0.0.0/0</Prefix>
              <NextHopAddress>$Gateway</NextHopAddress>
            </Route>
          </Routes>
        </Interface>
      </Interfaces>
    </component>
    <component name="Microsoft-Windows-DNS-Client" $comp>
      <Interfaces>
        <Interface wcm:action="add">
          <Identifier>$InterfaceIdentifier</Identifier>
          <DNSServerSearchOrder>
$dnsXml
          </DNSServerSearchOrder>
        </Interface>
      </Interfaces>
    </component>
  </settings>
  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-Shell-Setup" $comp>
      <OOBE>
        <HideEULAPage>true</HideEULAPage>
        <SkipMachineOOBE>true</SkipMachineOOBE>
      </OOBE>
      <UserAccounts>
        <AdministratorPassword>
          <Value>$encoded</Value>
          <PlainText>false</PlainText>
        </AdministratorPassword>
      </UserAccounts>
    </component>
  </settings>
</unattend>
"@

# Parse before writing: a malformed answer file stops Windows Setup in the specialize pass.
[void][xml]$xml

if ($PSCmdlet.ShouldProcess($Path, "Write unattend.xml for $ComputerName ($IPAddress/$PrefixLength)")) {
    Set-Content -Path $Path -Value $xml -Encoding UTF8
    Write-Warning "$Path contains an encoded (not encrypted) password. Delete it after deployment."
    Get-Item -Path $Path
}
