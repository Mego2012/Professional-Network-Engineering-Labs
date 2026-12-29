#Requires -RunAsAdministrator
<#
.SYNOPSIS
    win-lab-05-01-05 - builds and activates a supplemental App Control policy for an application folder, and optionally
    switches the lab base policy from audit to enforce.
.DESCRIPTION
    Scans -AppPath with publisher rules (hash fallback), links the result to the base policy found by friendly name,
    converts both to binary and activates them with CiTool. -Enforce removes rule option 3 (Audit Mode) from the base.
    Always keep a copy of the previous XML: the script writes *.bak before changing the base.
.EXAMPLE
    .\New-LabSupplementalPolicy.ps1 -AppPath 'C:\Program Files\7-Zip' -WhatIf
.EXAMPLE
    .\New-LabSupplementalPolicy.ps1 -AppPath 'C:\Program Files\7-Zip' -Enforce
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string] $AppPath,
    [string] $BaseXml = 'C:\Lab\AppControl\LabBase-Audit.xml',
    [string] $SupplementalName = 'Lab Supplemental - LOB',
    [switch] $Enforce
)
$ErrorActionPreference = 'Stop'
$work = Split-Path $BaseXml
$baseId = ([xml](Get-Content $BaseXml)).SiPolicy.PolicyID
$supXml = Join-Path $work 'LabSupplemental.xml'

if ($PSCmdlet.ShouldProcess($AppPath, "Create supplemental policy for base $baseId")) {
    New-CIPolicy -FilePath $supXml -ScanPath $AppPath -Level Publisher -Fallback Hash -UserPEs -MultiplePolicyFormat
    Set-CIPolicyIdInfo -FilePath $supXml -PolicyName $SupplementalName -SupplementsBasePolicyID $baseId | Out-Null
    $supId = ([xml](Get-Content $supXml)).SiPolicy.PolicyID
    $cip = ConvertFrom-CIPolicy -XmlFilePath $supXml -BinaryFilePath (Join-Path $work "$supId.cip")
    CiTool.exe --update-policy $cip --json | Out-Null
    Write-Output "Supplemental $supId active"
}

if ($Enforce -and $PSCmdlet.ShouldProcess($BaseXml, 'Remove Audit Mode option (enforce)')) {
    Copy-Item $BaseXml "$BaseXml.bak" -Force
    Set-RuleOption -FilePath $BaseXml -Option 3 -Delete
    $cip = ConvertFrom-CIPolicy -XmlFilePath $BaseXml -BinaryFilePath (Join-Path $work "$baseId.cip")
    CiTool.exe --update-policy $cip --json | Out-Null
    Write-Output "Base $baseId now enforced - rollback: restore $BaseXml.bak and update again"
}

CiTool.exe --list-policies --json | ConvertFrom-Json | Select-Object -ExpandProperty Policies |
    Where-Object FriendlyName -like 'Lab*' | Select-Object FriendlyName, PolicyID, BasePolicyID, IsEnforced
