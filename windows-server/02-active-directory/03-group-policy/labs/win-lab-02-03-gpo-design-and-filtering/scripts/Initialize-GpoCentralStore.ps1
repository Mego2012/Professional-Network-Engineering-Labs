<#
.SYNOPSIS
    Creates or updates the Group Policy Central Store in SYSVOL.

.DESCRIPTION
    Implements Task 1 of lab win-lab-02-03-gpo-design-and-filtering. Run on DC01 as a
    Domain Admin. Copies ADMX/ADML templates from a source folder (default: the local
    C:\Windows\PolicyDefinitions of this DC, or an extracted Windows 11 ADMX package)
    to \\<domain>\SYSVOL\<domain>\Policies\PolicyDefinitions. Only the chosen language
    folder is copied. Newer files overwrite older ones; nothing is deleted.
    SYSVOL DFSR then replicates the store to every DC.

.PARAMETER DomainName
    DNS domain name.

.PARAMETER SourcePath
    Folder that contains *.admx files and a language subfolder.

.PARAMETER Language
    ADML language folder to copy (default en-US).

.EXAMPLE
    .\Initialize-GpoCentralStore.ps1 -WhatIf

.EXAMPLE
    .\Initialize-GpoCentralStore.ps1 -SourcePath 'C:\ADMX\Windows11\PolicyDefinitions'

.NOTES
    Lab: win-lab-02-03-gpo-design-and-filtering. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$DomainName = 'corp.example.com',

    [ValidateScript({ Test-Path -Path (Join-Path $_ '*.admx') })]
    [string]$SourcePath = "$env:windir\PolicyDefinitions",

    [ValidatePattern('^[a-z]{2}-[A-Z]{2}$')]
    [string]$Language = 'en-US'
)

$ErrorActionPreference = 'Stop'
$store = "\\$DomainName\SYSVOL\$DomainName\Policies\PolicyDefinitions"

foreach ($dir in $store, (Join-Path $store $Language)) {
    if (-not (Test-Path $dir) -and $PSCmdlet.ShouldProcess($dir, 'Create directory')) {
        New-Item -Path $dir -ItemType Directory | Out-Null
    }
}

$copies = @(
    @{ From = Get-ChildItem -Path $SourcePath -Filter *.admx -File; To = $store }
    @{ From = Get-ChildItem -Path (Join-Path $SourcePath $Language) -Filter *.adml -File; To = (Join-Path $store $Language) }
)
$copied = 0
foreach ($set in $copies) {
    foreach ($file in $set.From) {
        $target = Join-Path $set.To $file.Name
        $needs = -not (Test-Path $target) -or ((Get-Item $target).LastWriteTimeUtc -lt $file.LastWriteTimeUtc)
        if ($needs -and $PSCmdlet.ShouldProcess($target, 'Copy template')) {
            Copy-Item -Path $file.FullName -Destination $target -Force
            $copied++
        }
    }
}

[pscustomobject]@{
    CentralStore = $store
    AdmxFiles    = @(Get-ChildItem -Path $store -Filter *.admx -ErrorAction SilentlyContinue).Count
    AdmlFiles    = @(Get-ChildItem -Path (Join-Path $store $Language) -Filter *.adml -ErrorAction SilentlyContinue).Count
    CopiedNow    = $copied
}
