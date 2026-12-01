<#
.SYNOPSIS
    Configures a Windows Event Collector and creates a source-initiated subscription.

.DESCRIPTION
    Runs 'wecutil qc /q', builds the subscription XML for the key security events used in the
    academy (4624 type 10, 4625, 4720, 4728, 4732, 4740, 4756, 4768/4769/4771 failures, 1102)
    plus System log errors, and creates or replaces the subscription with 'wecutil cs'.
    Sources are allowed by the SID of an AD group (resolved through .NET, no AD module needed).

.PARAMETER SubscriptionName
    Name of the subscription.

.PARAMETER SourceGroup
    Group (DOMAIN\name) whose computer members may forward events.

.PARAMETER DeliveryMode
    Normal, MinLatency or MinBandwidth.

.PARAMETER XmlPath
    Where to write the generated subscription XML.

.EXAMPLE
    .\New-LabWefSubscription.ps1 -SourceGroup 'CORP\GG-WEF-Sources' -WhatIf

.NOTES
    Lab: win-lab-05-04-advanced-audit-and-wef. Run elevated on WEC01.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]{3,64}$')]
    [string]$SubscriptionName = 'Academy-Security',

    [Parameter(Mandatory)]
    [ValidatePattern('^[^\\]+\\[^\\]+$')]
    [string]$SourceGroup,

    [Parameter()]
    [ValidateSet('Normal', 'MinLatency', 'MinBandwidth')]
    [string]$DeliveryMode = 'MinLatency',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$XmlPath = 'C:\WEF\Academy-Security.xml'
)

try {
    $sid = ([System.Security.Principal.NTAccount]$SourceGroup).Translate([System.Security.Principal.SecurityIdentifier]).Value
}
catch {
    Write-Error -Message "Cannot resolve $SourceGroup to a SID: $($_.Exception.Message)"
    exit 1
}

# XPath queries are embedded in a CDATA section of the subscription.
$query = @'
<QueryList>
  <Query Id="0" Path="Security">
    <Select Path="Security">*[System[(EventID=4625 or EventID=4720 or EventID=4728 or EventID=4732 or EventID=4740 or EventID=4756 or EventID=1102)]]</Select>
    <Select Path="Security">*[System[(EventID=4624)]] and *[EventData[Data[@Name='LogonType']='10']]</Select>
    <Select Path="Security">*[System[(EventID=4768 or EventID=4769 or EventID=4771)]] and *[EventData[Data[@Name='Status']!='0x0']]</Select>
  </Query>
  <Query Id="1" Path="System">
    <Select Path="System">*[System[(Level=1 or Level=2)]]</Select>
  </Query>
</QueryList>
'@

$subscription = @"
<Subscription xmlns="http://schemas.microsoft.com/2006/03/windows/events/subscription">
  <SubscriptionId>$SubscriptionName</SubscriptionId>
  <SubscriptionType>SourceInitiated</SubscriptionType>
  <Description>Academy key security events (lab 05-04)</Description>
  <Enabled>true</Enabled>
  <Uri>http://schemas.microsoft.com/wbem/wsman/1/windows/EventLog</Uri>
  <ConfigurationMode>$DeliveryMode</ConfigurationMode>
  <Query><![CDATA[$query]]></Query>
  <ReadExistingEvents>false</ReadExistingEvents>
  <TransportName>HTTP</TransportName>
  <ContentFormat>RenderedText</ContentFormat>
  <Locale Language="en-US"/>
  <LogFile>ForwardedEvents</LogFile>
  <AllowedSourceNonDomainComputers></AllowedSourceNonDomainComputers>
  <AllowedSourceDomainComputers>O:NSG:BAD:P(A;;GA;;;$sid)S:</AllowedSourceDomainComputers>
</Subscription>
"@

try {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Configure Windows Event Collector service (wecutil qc)')) {
        & wecutil.exe qc /q | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($XmlPath, 'Write subscription XML')) {
        New-Item -Path (Split-Path -Path $XmlPath -Parent) -ItemType Directory -Force | Out-Null
        Set-Content -Path $XmlPath -Value $subscription -Encoding UTF8 -ErrorAction Stop
    }
    if ($PSCmdlet.ShouldProcess($SubscriptionName, 'Create or replace subscription')) {
        $existing = & wecutil.exe es
        if ($existing -contains $SubscriptionName) {
            & wecutil.exe ds $SubscriptionName | Out-Null
        }
        & wecutil.exe cs $XmlPath
        if ($LASTEXITCODE -ne 0) { throw "wecutil cs failed ($LASTEXITCODE)" }
        & wecutil.exe gs $SubscriptionName
    }
}
catch {
    Write-Error -Message "Subscription setup failed: $($_.Exception.Message)"
    exit 1
}
