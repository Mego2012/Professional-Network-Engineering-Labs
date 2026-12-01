#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs and configures WSUS (WID) on SRV-WSUS01 for lab win-lab-04-06-wsus-and-backup.

.DESCRIPTION
    - Installs UpdateServices-WidDB + UpdateServices-Services and runs wsusutil postinstall.
    - Syncs from Microsoft Update, English only, selected products and classifications.
    - Enables client-side targeting and creates the computer groups.
    - Creates an automatic approval rule for Definition Updates on All Computers.
    - Enables a daily automatic synchronization and starts the first one.
    Note: WSUS was deprecated in September 2024 (no new features) but remains supported.

.PARAMETER ContentPath
    Local folder for update content.

.PARAMETER Product
    WSUS product titles to synchronize.

.PARAMETER Classification
    Classification titles to synchronize.

.PARAMETER Group
    Computer target groups to create.

.EXAMPLE
    .\Install-LabWsus.ps1 -ContentPath D:\WSUS -Product 'Windows Server 2022','Windows 11' -WhatIf

.NOTES
    Lab: win-lab-04-06-wsus-and-backup. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z]:\\')][string]$ContentPath = 'D:\WSUS',
    [ValidateCount(1, 20)][string[]]$Product = @('Windows Server 2022', 'Windows 11'),
    [ValidateCount(1, 10)][string[]]$Classification = @('Critical Updates', 'Security Updates', 'Definition Updates'),
    [ValidateCount(1, 20)][string[]]$Group = @('Servers-Pilot', 'Servers-Production', 'Workstations')
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name UpdateServices-Services).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install WSUS with Windows Internal Database')) {
        Install-WindowsFeature -Name UpdateServices-WidDB, UpdateServices-Services -IncludeManagementTools | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess($ContentPath, 'Run wsusutil postinstall')) {
    New-Item -Path $ContentPath -ItemType Directory -Force | Out-Null
    & "$env:ProgramFiles\Update Services\Tools\wsusutil.exe" postinstall "CONTENT_DIR=$ContentPath"
    if ($LASTEXITCODE -ne 0) { throw "wsusutil postinstall failed with exit code $LASTEXITCODE" }
}

if ($WhatIfPreference) { Write-Verbose 'WhatIf: skipping WSUS API configuration.'; return }
$wsus = Get-WsusServer -Name localhost -PortNumber 8530

if ($PSCmdlet.ShouldProcess('WSUS', 'Configure upstream, languages, client-side targeting')) {
    Set-WsusServerSynchronization -SyncFromMU | Out-Null
    $config = $wsus.GetConfiguration()
    $config.AllUpdateLanguagesEnabled = $false
    $config.SetEnabledUpdateLanguages([string[]]@('en'))
    $config.TargetingMode = 'Client'
    $config.Save()
}

# A metadata-only category sync is needed before products/classifications appear
$subscription = $wsus.GetSubscription()
if (-not (Get-WsusProduct | Where-Object { $_.Product.Title -in $Product })) {
    if ($PSCmdlet.ShouldProcess('WSUS', 'Synchronize categories only (first run)')) {
        $subscription.StartSynchronizationForCategoryOnly()
        while ($subscription.GetSynchronizationStatus() -ne 'NotProcessing') { Start-Sleep -Seconds 15 }
    }
}

if ($PSCmdlet.ShouldProcess('WSUS', "Select products: $($Product -join ', ')")) {
    Get-WsusProduct | Where-Object { $_.Product.Title -notin $Product } | Set-WsusProduct -Disable
    Get-WsusProduct | Where-Object { $_.Product.Title -in $Product } | Set-WsusProduct
    Get-WsusClassification | Where-Object { $_.Classification.Title -notin $Classification } | Set-WsusClassification -Disable
    Get-WsusClassification | Where-Object { $_.Classification.Title -in $Classification } | Set-WsusClassification
}

foreach ($g in $Group) {
    if (-not ($wsus.GetComputerTargetGroups() | Where-Object Name -eq $g) -and $PSCmdlet.ShouldProcess($g, 'Create computer group')) {
        $null = $wsus.CreateComputerTargetGroup($g)
    }
}

if (-not ($wsus.GetInstallApprovalRules() | Where-Object Name -eq 'Auto-Definitions')) {
    if ($PSCmdlet.ShouldProcess('Auto-Definitions', 'Create automatic approval rule (Definition Updates -> All Computers)')) {
        $rule = $wsus.CreateInstallApprovalRule('Auto-Definitions')
        $classes = New-Object -TypeName Microsoft.UpdateServices.Administration.UpdateClassificationCollection
        $null = $classes.Add(($wsus.GetUpdateClassifications() | Where-Object Title -eq 'Definition Updates'))
        $rule.SetUpdateClassifications($classes)
        $groups = New-Object -TypeName Microsoft.UpdateServices.Administration.ComputerTargetGroupCollection
        $null = $groups.Add(($wsus.GetComputerTargetGroups() | Where-Object Name -eq 'All Computers'))
        $rule.SetComputerTargetGroups($groups)
        $rule.Enabled = $true
        $rule.Save()
    }
}

if ($PSCmdlet.ShouldProcess('WSUS', 'Enable daily automatic sync at 02:00 and start a full synchronization')) {
    $subscription.SynchronizeAutomatically = $true
    $subscription.SynchronizeAutomaticallyTimeOfDay = [timespan]'02:00:00'   # UTC
    $subscription.NumberOfSynchronizationsPerDay = 1
    $subscription.Save()
    $subscription.StartSynchronization()
}

$wsus.GetComputerTargetGroups() | Select-Object Name
Write-Output 'Synchronization started; check progress with (Get-WsusServer).GetSubscription().GetSynchronizationProgress().'
