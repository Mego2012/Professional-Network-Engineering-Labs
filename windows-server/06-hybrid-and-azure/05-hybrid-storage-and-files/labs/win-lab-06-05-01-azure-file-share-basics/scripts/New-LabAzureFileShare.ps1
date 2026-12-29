#Requires -Modules Az.Accounts, Az.Resources, Az.Storage
<#
.SYNOPSIS
    Creates the resource group, storage account and file share for win-lab-06-05-01.
.DESCRIPTION
    Idempotent: existing objects are reused. Every resource is tagged lab=win-lab-06-05-01 so that
    the cleanup step can find it. No secret is written to disk or to the console.
.EXAMPLE
    Connect-AzAccount
    .\New-LabAzureFileShare.ps1 -Suffix 4821 -WhatIf
    .\New-LabAzureFileShare.ps1 -Suffix 4821
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidatePattern('^[a-z0-9]{3,8}$')] [string] $Suffix,
    [string] $Location = 'westeurope',
    [string] $ResourceGroupName = 'rg-lab-06-05-01',
    [string] $ShareName = 'finance',
    [ValidateRange(1, 102400)] [int] $QuotaGiB = 100
)
$ErrorActionPreference = 'Stop'
$tags = @{ lab = 'win-lab-06-05-01'; owner = $env:USERNAME; expires = (Get-Date).AddDays(2).ToString('yyyy-MM-dd') }
$accountName = "stlabfiles$Suffix"

if (-not (Get-AzContext)) { throw 'Run Connect-AzAccount first.' }

if (-not (Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create resource group')) {
        New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $tags | Out-Null
    }
}

$sa = Get-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $accountName -ErrorAction SilentlyContinue
if (-not $sa -and $PSCmdlet.ShouldProcess($accountName, 'Create StorageV2 Standard_LRS account')) {
    $sa = New-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $accountName -Location $Location `
        -Kind StorageV2 -SkuName Standard_LRS -EnableHttpsTrafficOnly $true -MinimumTlsVersion TLS1_2 `
        -AllowBlobPublicAccess $false -Tag $tags
}

if ($PSCmdlet.ShouldProcess($accountName, 'Enable share soft delete (7 days)')) {
    Update-AzStorageFileServiceProperty -ResourceGroupName $ResourceGroupName -StorageAccountName $accountName `
        -EnableShareDeleteRetentionPolicy $true -ShareRetentionDays 7 | Out-Null
}

$share = Get-AzRmStorageShare -ResourceGroupName $ResourceGroupName -StorageAccountName $accountName -Name $ShareName -ErrorAction SilentlyContinue
if (-not $share -and $PSCmdlet.ShouldProcess($ShareName, "Create share ($QuotaGiB GiB, TransactionOptimized)")) {
    $share = New-AzRmStorageShare -ResourceGroupName $ResourceGroupName -StorageAccountName $accountName `
        -Name $ShareName -QuotaGiB $QuotaGiB -AccessTier TransactionOptimized
}

[pscustomobject]@{
    ResourceGroup  = $ResourceGroupName
    StorageAccount = $accountName
    Share          = $ShareName
    UncPath        = "\\$accountName.file.core.windows.net\$ShareName"
    QuotaGiB       = $QuotaGiB
}
