<#
.SYNOPSIS
    Creates a GPO WMI filter (msWMI-Som object) and links it to a GPO.

.DESCRIPTION
    Implements Task 4 of lab win-lab-02-03-gpo-design-and-filtering. The GroupPolicy
    module has no WMI-filter cmdlets, so the script does what GPMC does:
      1. Creates an msWMI-Som object in CN=SOM,CN=WMIPolicy,CN=System,<domain> with
         msWMI-Name, msWMI-Parm1 (description), msWMI-Parm2 (query definition),
         msWMI-ID, msWMI-Author, msWMI-CreationDate and msWMI-ChangeDate.
      2. Writes gPCWMIFilter = "[<domain>;{<filter id>};0]" on the GPO's container
         object in CN=Policies,CN=System.
    Default filter: Windows 11 workstations
      SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "10.0.2%" AND ProductType = "1"
    (Windows 11 builds are 22000 and later; ProductType 1 = workstation.)

.PARAMETER FilterName
    Display name of the WMI filter.

.PARAMETER Query
    WQL query (root\CIMv2 namespace).

.PARAMETER GpoName
    GPO to associate with the filter. A GPO can have only one WMI filter.

.PARAMETER DomainName
    DNS domain name.

.EXAMPLE
    .\New-LabWmiFilter.ps1 -WhatIf

.EXAMPLE
    .\New-LabWmiFilter.ps1 -FilterName 'Member servers' -Query 'SELECT * FROM Win32_OperatingSystem WHERE ProductType = "3"' -GpoName 'CORP-C-Servers'

.NOTES
    Lab: win-lab-02-03-gpo-design-and-filtering. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$FilterName = 'Windows 11 workstations',

    [ValidatePattern('^SELECT\s+.+\s+FROM\s+\w+')]
    [string]$Query = 'SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "10.0.2%" AND ProductType = "1"',

    [ValidateNotNullOrEmpty()]
    [string]$GpoName = 'CORP-C-Win11-Workstations',

    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$DomainName = 'corp.example.com'
)

#Requires -Modules ActiveDirectory, GroupPolicy
$ErrorActionPreference = 'Stop'

$domainDN = (Get-ADDomain -Identity $DomainName).DistinguishedName
$somPath = "CN=SOM,CN=WMIPolicy,CN=System,$domainDN"

$existing = Get-ADObject -SearchBase $somPath -LDAPFilter "(&(objectClass=msWMI-Som)(msWMI-Name=$FilterName))" -Properties 'msWMI-ID'
if ($existing) {
    $filterId = $existing.'msWMI-ID'
    Write-Verbose "WMI filter '$FilterName' exists with ID $filterId."
}
else {
    $filterId = '{' + ([guid]::NewGuid().ToString().ToUpperInvariant()) + '}'
    $now = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss.ffffff-000')
    $parm2 = '1;3;10;{0};WQL;root\CIMv2;{1};' -f $Query.Length, $Query
    $attrs = @{
        'msWMI-Name'         = $FilterName
        'msWMI-Parm1'        = "Lab filter: $FilterName"
        'msWMI-Parm2'        = $parm2
        'msWMI-Author'       = "$env:USERNAME@$DomainName"
        'msWMI-ID'           = $filterId
        'msWMI-CreationDate' = $now
        'msWMI-ChangeDate'   = $now
    }
    if ($PSCmdlet.ShouldProcess("$somPath", "Create WMI filter '$FilterName'")) {
        New-ADObject -Name $filterId -Type 'msWMI-Som' -Path $somPath -OtherAttributes $attrs
    }
}

$gpo = Get-GPO -Name $GpoName
$gpoDN = "CN={$($gpo.Id)},CN=Policies,CN=System,$domainDN"
$link = "[$DomainName;$filterId;0]"
if ($PSCmdlet.ShouldProcess($GpoName, "Set gPCWMIFilter = $link")) {
    Set-ADObject -Identity $gpoDN -Replace @{ gPCWMIFilter = $link }
}

Get-GPO -Name $GpoName | Select-Object DisplayName, @{ Name = 'WmiFilter'; Expression = { $_.WmiFilter.Name } },
    @{ Name = 'Query'; Expression = { $_.WmiFilter.Query } }
