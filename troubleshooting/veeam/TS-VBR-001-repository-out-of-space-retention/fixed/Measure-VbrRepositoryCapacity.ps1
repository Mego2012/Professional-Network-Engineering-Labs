<#
.SYNOPSIS
    Estimates peak repository capacity for a forward-incremental Veeam job (planning aid for TS-VBR-001).

.DESCRIPTION
    Pure calculation - no Veeam cmdlets, nothing is changed. Models a forward incremental chain with a
    periodic full every -FullIntervalDays days and short-term retention of -RetentionDays days:
      - A chain is deleted only when the newest chain alone satisfies retention, so at the peak
        ceil(RetentionDays / FullIntervalDays) + 1 chains exist.
      - Without fast clone (NTFS, SMB, NAS) every full costs its full compressed size.
      - With fast clone (ReFS 64 KB / XFS reflink) a synthetic full costs roughly one increment.
      - GFS fulls kept on the same repository add one full each (or one increment with fast clone,
        a conservative approximation because shared blocks diverge over time).
    Compare the result with the volume size and keep at least 10-20 % free space.

.PARAMETER SourceGB
    Used size of the protected data in GB.

.PARAMETER DailyChangePercent
    Daily change rate in percent (default 5).

.PARAMETER CompressionRatio
    Size after compression and deduplication as a fraction of the source (default 0.5).

.PARAMETER RetentionDays
    Short-term retention in days (default 14).

.PARAMETER FullIntervalDays
    Days between fulls (default 7).

.PARAMETER GfsFulls
    Number of GFS fulls kept on this repository (weekly + monthly + yearly).

.PARAMETER FastClone
    Repository supports block cloning (ReFS / XFS reflink) and synthetic fulls are used.

.EXAMPLE
    .\Measure-VbrRepositoryCapacity.ps1 -SourceGB 80 -DailyChangePercent 4 -GfsFulls 12

.EXAMPLE
    .\Measure-VbrRepositoryCapacity.ps1 -SourceGB 80 -DailyChangePercent 4 -GfsFulls 0 -FastClone

.NOTES
    Ticket: TS-VBR-001. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    For production sizing also use the Veeam calculators referenced on bp.veeam.com.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateRange(1, 1000000)]
    [double]$SourceGB,

    [ValidateRange(0.1, 100)]
    [double]$DailyChangePercent = 5,

    [ValidateRange(0.05, 1)]
    [double]$CompressionRatio = 0.5,

    [ValidateRange(1, 3650)]
    [int]$RetentionDays = 14,

    [ValidateRange(1, 365)]
    [int]$FullIntervalDays = 7,

    [ValidateRange(0, 200)]
    [int]$GfsFulls = 0,

    [switch]$FastClone
)

$fullGB = $SourceGB * $CompressionRatio
$incGB = $SourceGB * ($DailyChangePercent / 100) * $CompressionRatio
$chains = [math]::Ceiling($RetentionDays / $FullIntervalDays) + 1
$incrementsPerChain = $FullIntervalDays - 1

$firstFull = $fullGB
$laterFullCost = if ($FastClone) { $incGB } else { $fullGB }
$fullsGB = $firstFull + ($chains - 1) * $laterFullCost
$incsGB = $chains * $incrementsPerChain * $incGB
$gfsGB = $GfsFulls * $laterFullCost

[pscustomobject]@{
    FullSizeGB        = [math]::Round($fullGB, 1)
    IncrementSizeGB   = [math]::Round($incGB, 1)
    ChainsAtPeak      = $chains
    RestorePointsPeak = $chains * $FullIntervalDays
    FullsGB           = [math]::Round($fullsGB, 1)
    IncrementsGB      = [math]::Round($incsGB, 1)
    GfsGB             = [math]::Round($gfsGB, 1)
    PeakTotalGB       = [math]::Round($fullsGB + $incsGB + $gfsGB, 1)
    FastClone         = [bool]$FastClone
}
