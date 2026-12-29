#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY helper for win-lab-06-06-03 - injects ticket T3 on SRV01 and prints a status summary for all tickets.
.DESCRIPTION
    -Inject T3 : adds the MDE.Windows extension type to the local Arc extension block list (azcmagent) so that
                 Defender for Servers cannot (re)deploy Defender for Endpoint on this Arc server. The partner then
                 removes the existing MDE.Windows extension in the portal.
    -Status    : local evidence used to close T2/T3 - Arc agent config, extension list, MDE sensor service.
    -Undo      : clears the block list.
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('T3')] [string] $Inject,
    [switch] $Status,
    [switch] $Undo
)
$ErrorActionPreference = 'Stop'
$azcm = "$env:ProgramW6432\AzureConnectedMachineAgent\azcmagent.exe"

if ($Inject -eq 'T3' -and $PSCmdlet.ShouldProcess('azcmagent extensions.blocklist', 'Block MDE.Windows')) {
    & $azcm config set extensions.blocklist 'Microsoft.Azure.AzureDefenderForServers/MDE.Windows'
}
if ($Undo -and $PSCmdlet.ShouldProcess('azcmagent extensions.blocklist', 'Clear')) {
    & $azcm config clear extensions.blocklist
}
if ($Status) {
    & $azcm show
    & $azcm config list
    & $azcm extension list
    Get-Service Sense -ErrorAction SilentlyContinue | Select-Object Name, Status
}
