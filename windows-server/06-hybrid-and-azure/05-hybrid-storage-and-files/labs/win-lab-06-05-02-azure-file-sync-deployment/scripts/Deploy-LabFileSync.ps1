#Requires -Modules Az.Accounts, Az.Resources, Az.Storage, Az.StorageSync
<#
.SYNOPSIS
    Builds the Azure side of win-lab-06-05-02 and the server endpoint on SRV-FS01.
.DESCRIPTION
    Run on SRV-FS01 after the Azure File Sync agent is installed and Connect-AzAccount succeeded.
    Steps: resource group -> storage account + share -> Storage Sync Service -> sync group + cloud
    endpoint -> server registration -> server endpoint with cloud tiering. Idempotent where the Az
    cmdlets allow it. Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidatePattern('^[a-z0-9]{3,8}$')] [string] $Suffix,
    [string] $Location = 'westeurope',
    [string] $ResourceGroupName = 'rg-lab-06-05-02',
    [string] $LocalPath = 'D:\Projects',
    [ValidateRange(1, 99)] [int] $VolumeFreeSpacePercent = 20,
    [ValidateRange(1, 365)] [int] $TierFilesOlderThanDays = 30
)
$ErrorActionPreference = 'Stop'
$tags = @{ lab = 'win-lab-06-05-02' }
$sa = "stlabsync$Suffix"; $sssName = 'sss-lab-06-05-02'; $share = 'projects'

if ((Get-Volume -DriveLetter $LocalPath[0]).FileSystem -ne 'NTFS') { throw "$LocalPath must be on an NTFS volume (ReFS is not supported for server endpoints)." }
if ($LocalPath[0] -eq $env:SystemDrive[0]) { Write-Warning 'Cloud tiering cannot be enabled on the system volume.' }

if ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create resource group, storage account and share')) {
    if (-not (Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction SilentlyContinue)) {
        New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $tags | Out-Null
    }
    $acct = Get-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $sa -ErrorAction SilentlyContinue
    if (-not $acct) {
        $acct = New-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $sa -Location $Location -Kind StorageV2 `
            -SkuName Standard_LRS -EnableHttpsTrafficOnly $true -MinimumTlsVersion TLS1_2 -AllowBlobPublicAccess $false -Tag $tags
    }
    if (-not (Get-AzRmStorageShare -ResourceGroupName $ResourceGroupName -StorageAccountName $sa -Name $share -ErrorAction SilentlyContinue)) {
        New-AzRmStorageShare -ResourceGroupName $ResourceGroupName -StorageAccountName $sa -Name $share -QuotaGiB 100 -AccessTier TransactionOptimized | Out-Null
    }
}

if ($PSCmdlet.ShouldProcess($sssName, 'Create Storage Sync Service, sync group and cloud endpoint')) {
    $sss = Get-AzStorageSyncService -ResourceGroupName $ResourceGroupName -Name $sssName -ErrorAction SilentlyContinue
    if (-not $sss) { $sss = New-AzStorageSyncService -ResourceGroupName $ResourceGroupName -Name $sssName -Location $Location -Tag $tags }
    $sg = Get-AzStorageSyncGroup -ParentObject $sss -Name $share -ErrorAction SilentlyContinue
    if (-not $sg) { $sg = New-AzStorageSyncGroup -ParentObject $sss -Name $share }
    if (-not (Get-AzStorageSyncCloudEndpoint -ParentObject $sg)) {
        New-AzStorageSyncCloudEndpoint -ParentObject $sg -Name "$share-cloud" -StorageAccountResourceId $acct.Id -AzureFileShareName $share | Out-Null
    }
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Register server and create server endpoint with cloud tiering')) {
    $server = Get-AzStorageSyncServer -ParentObject $sss | Where-Object { $_.FriendlyName -like "$env:COMPUTERNAME*" }
    if (-not $server) { $server = Register-AzStorageSyncServer -ParentObject $sss }
    if (-not (Test-Path $LocalPath)) { New-Item $LocalPath -ItemType Directory | Out-Null }
    if (-not (Get-AzStorageSyncServerEndpoint -ParentObject $sg | Where-Object ServerLocalPath -eq $LocalPath)) {
        New-AzStorageSyncServerEndpoint -ParentObject $sg -Name "$env:COMPUTERNAME-$share" -ServerResourceId $server.ResourceId `
            -ServerLocalPath $LocalPath -CloudTiering -VolumeFreeSpacePercent $VolumeFreeSpacePercent `
            -TierFilesOlderThanDays $TierFilesOlderThanDays | Out-Null
    }
}

if ($sg) {
    Get-AzStorageSyncServerEndpoint -ParentObject $sg |
        Select-Object ServerLocalPath, CloudTiering, VolumeFreeSpacePercent, TierFilesOlderThanDays, ProvisioningState
}
