#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Enables wired 802.1X (PEAP-MSCHAPv2) on a lab client.

.DESCRIPTION
    Lab alternative to the Wired Network (IEEE 802.3) Group Policy. Sets the
    Wired AutoConfig service (dot3svc) to Automatic, starts it, generates a LAN
    profile that validates the NPS server name and the trusted root CA
    thumbprint, and applies it to the chosen interface with netsh lan.
    Authentication mode is machineOrUser so the computer authenticates before logon.

.PARAMETER NpsServerName
    Server name expected in the NPS certificate.

.PARAMETER RootCaThumbprint
    Thumbprint (40 hex characters, spaces optional) of the root CA that issued the NPS certificate.

.PARAMETER InterfaceName
    Wired interface alias. Default Ethernet.

.EXAMPLE
    .\Set-Lab8021xClient.ps1 -NpsServerName srv-nps01.corp.example.com -RootCaThumbprint 'a1b2...' -WhatIf

.NOTES
    Lab: win-lab-03-03-nps-8021x-radius. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$NpsServerName,

    [Parameter(Mandatory)]
    [ValidateScript({ ($_ -replace '\s', '') -match '^[0-9A-Fa-f]{40}$' })]
    [string]$RootCaThumbprint,

    [ValidateNotNullOrEmpty()]
    [string]$InterfaceName = 'Ethernet'
)

$ErrorActionPreference = 'Stop'

# The LAN profile expects the thumbprint as lower-case byte pairs separated by spaces
$hex = ($RootCaThumbprint -replace '\s', '').ToLower()
$thumb = (0..19 | ForEach-Object { $hex.Substring($_ * 2, 2) }) -join ' '

$profileXml = @"
<?xml version="1.0"?>
<LANProfile xmlns="http://www.microsoft.com/networking/LAN/profile/v1">
  <MSM>
    <security>
      <OneXEnforced>false</OneXEnforced>
      <OneXEnabled>true</OneXEnabled>
      <OneX xmlns="http://www.microsoft.com/networking/OneX/v1">
        <authMode>machineOrUser</authMode>
        <EAPConfig>
          <EapHostConfig xmlns="http://www.microsoft.com/provisioning/EapHostConfig">
            <EapMethod>
              <Type xmlns="http://www.microsoft.com/provisioning/EapCommon">25</Type>
              <VendorId xmlns="http://www.microsoft.com/provisioning/EapCommon">0</VendorId>
              <VendorType xmlns="http://www.microsoft.com/provisioning/EapCommon">0</VendorType>
              <AuthorId xmlns="http://www.microsoft.com/provisioning/EapCommon">0</AuthorId>
            </EapMethod>
            <Config xmlns="http://www.microsoft.com/provisioning/EapHostConfig">
              <Eap xmlns="http://www.microsoft.com/provisioning/BaseEapConnectionPropertiesV1">
                <Type>25</Type>
                <EapType xmlns="http://www.microsoft.com/provisioning/MsPeapConnectionPropertiesV1">
                  <ServerValidation>
                    <DisableUserPromptForServerValidation>true</DisableUserPromptForServerValidation>
                    <ServerNames>$NpsServerName</ServerNames>
                    <TrustedRootCA>$thumb</TrustedRootCA>
                  </ServerValidation>
                  <FastReconnect>true</FastReconnect>
                  <InnerEapOptional>false</InnerEapOptional>
                  <Eap xmlns="http://www.microsoft.com/provisioning/BaseEapConnectionPropertiesV1">
                    <Type>26</Type>
                    <EapType xmlns="http://www.microsoft.com/provisioning/MsChapV2ConnectionPropertiesV1">
                      <UseWinLogonCredentials>true</UseWinLogonCredentials>
                    </EapType>
                  </Eap>
                  <EnableQuarantineChecks>false</EnableQuarantineChecks>
                  <RequireCryptoBinding>false</RequireCryptoBinding>
                </EapType>
              </Eap>
            </Config>
          </EapHostConfig>
        </EAPConfig>
      </OneX>
    </security>
  </MSM>
</LANProfile>
"@

if ($PSCmdlet.ShouldProcess('dot3svc', 'Set Wired AutoConfig to Automatic and start it')) {
    Set-Service -Name dot3svc -StartupType Automatic
    Start-Service -Name dot3svc
}

if (-not (Get-NetAdapter -Name $InterfaceName -ErrorAction SilentlyContinue)) {
    throw "Interface '$InterfaceName' not found."
}

if ($PSCmdlet.ShouldProcess($InterfaceName, "Apply PEAP LAN profile validating $NpsServerName")) {
    $path = Join-Path -Path $env:TEMP -ChildPath 'lab-8021x-profile.xml'
    Set-Content -Path $path -Value $profileXml -Encoding UTF8
    try {
        & netsh.exe lan add profile filename="$path" interface="$InterfaceName"
        & netsh.exe lan reconnect interface="$InterfaceName"
    }
    finally {
        Remove-Item -Path $path -Force -ErrorAction SilentlyContinue
    }
}

& netsh.exe lan show interfaces
