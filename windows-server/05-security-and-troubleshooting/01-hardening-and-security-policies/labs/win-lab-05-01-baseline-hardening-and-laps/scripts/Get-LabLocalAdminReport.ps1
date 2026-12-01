<#
.SYNOPSIS
    Audits local Administrators group membership against an approved list.

.DESCRIPTION
    Queries the built-in Administrators group (SID S-1-5-32-544, so it works on localized
    systems) on each target and flags every member that is not in the approved list.
    Output is one object per member with an Approved flag; optionally exported to CSV.

.PARAMETER ComputerName
    Servers to audit.

.PARAMETER ApprovedMember
    Account names that are allowed (for example CORP\GG-Tier1-Admins, SRV01\Administrator).
    Comparison is case-insensitive; the special token '<COMPUTER>' is replaced with the
    target computer name.

.PARAMETER CsvPath
    Optional CSV report path.

.EXAMPLE
    .\Get-LabLocalAdminReport.ps1 -ComputerName SRV01, SRV02 -ApprovedMember 'CORP\Domain Admins', 'CORP\GG-Tier1-Admins', '<COMPUTER>\Administrator'

.NOTES
    Lab: win-lab-05-01-baseline-hardening-and-laps. Read-only.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ApprovedMember,

    [Parameter()]
    [ValidatePattern('\.csv$')]
    [string]$CsvPath
)

$report = foreach ($computer in $ComputerName) {
    try {
        $members = Invoke-Command -ComputerName $computer -ErrorAction Stop -ScriptBlock {
            Get-LocalGroupMember -SID 'S-1-5-32-544' | Select-Object -Property Name, ObjectClass, PrincipalSource
        }
        $allowed = $ApprovedMember | ForEach-Object -Process { $_.Replace('<COMPUTER>', $computer) }
        foreach ($member in $members) {
            [pscustomobject]@{
                ComputerName    = $computer
                Member          = $member.Name
                ObjectClass     = $member.ObjectClass
                PrincipalSource = $member.PrincipalSource
                Approved        = [bool]($allowed -contains $member.Name)
            }
        }
    }
    catch {
        Write-Warning -Message "Failed to query ${computer}: $($_.Exception.Message)"
    }
}

$unapproved = @($report | Where-Object -FilterScript { -not $_.Approved })
if ($unapproved.Count -gt 0) {
    Write-Warning -Message "$($unapproved.Count) unapproved local administrator entries found."
}
if ($CsvPath) {
    $report | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8
}
$report
