<#
.SYNOPSIS
    Lists every Group Policy Preference item in the domain's GPOs with its action and item-level targeting.

.DESCRIPTION
    Implements Task 6 of lab win-lab-02-03-02-baseline-preferences-targeting. For each GPO, reads the XML report
    (Get-GPOReport -ReportType Xml) and extracts preference items (Drive Maps, Registry, Local Users and Groups,
    Printers, Shortcuts, Files, ...) for both Computer and User configuration: name, action (C/R/U/D), path/target,
    'remove when no longer applied', and a flattened description of the item-level targeting filters
    (e.g. FilterGroup CORP\GG-Finance-Users; FilterOs Windows 11). Read-only; run where GPMC/RSAT is installed.

.PARAMETER Name
    Limit to GPO display names matching this pattern. Default '*'.

.EXAMPLE
    .\Get-LabGppInventory.ps1 -Name 'CORP-*' | Format-Table -AutoSize -Wrap

.NOTES
    Lab: win-lab-02-03-02-baseline-preferences-targeting. Validation status: static review - not executed.
    The XML layout follows the GPMC report schema; extension element names can differ between versions, so the
    parser walks every element that carries a 'Properties' child instead of hard-coding types.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Name = '*'
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy

function Get-FilterText ($node) {
    $f = $node.SelectSingleNode('.//*[local-name()="Filters"]')
    if (-not $f) { return '' }
    ($f.ChildNodes | ForEach-Object {
        $attrs = ($_.Attributes | Where-Object { $_.Name -in 'name', 'bool', 'not', 'userContext', 'version', 'type' } |
            ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ','
        "$($_.LocalName)[$attrs]"
    }) -join ' '
}

foreach ($gpo in Get-GPO -All | Where-Object DisplayName -Like $Name) {
    $xml = [xml](Get-GPOReport -Guid $gpo.Id -ReportType Xml)
    foreach ($scope in 'Computer', 'User') {
        $root = $xml.SelectSingleNode("//*[local-name()='$scope']")
        if (-not $root) { continue }
        foreach ($item in $root.SelectNodes('.//*[*[local-name()="Properties"]]')) {
            $p = $item.SelectSingleNode('*[local-name()="Properties"]')
            [pscustomobject]@{
                Gpo        = $gpo.DisplayName
                Scope      = $scope
                Type       = $item.LocalName
                Item       = $item.GetAttribute('name')
                Action     = $p.GetAttribute('action')
                Target     = (@($p.GetAttribute('path'), $p.GetAttribute('key'), $p.GetAttribute('groupName'), $p.GetAttribute('letter')) | Where-Object { $_ }) -join ' '
                RemoveWhenNotApplied = $item.GetAttribute('removePolicy') -eq '1'
                Targeting  = Get-FilterText $item
            }
        }
    }
}
