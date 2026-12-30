<#
.SYNOPSIS
  Export IAM audit evidence from Active Directory for lab 05-11 (run on DC01 or a domain-joined admin host).
.DESCRIPTION
  Read-only. Produces accounts.csv and privileged.csv in the format iam_audit.py expects, plus a SHA-256
  manifest so the auditor can prove the evidence was not changed after collection.
  Requires the ActiveDirectory module (RSAT). Uses the current user's rights; no credentials are stored.
#>
[CmdletBinding()]
param(
    [string]$OutDir = "C:\AuditEvidence\IAM-$(Get-Date -Format yyyyMMdd)",
    [string[]]$Groups = @('Domain Admins', 'Backup Operators', 'Enterprise Admins')
)
Import-Module ActiveDirectory
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

Get-ADUser -Filter * -Properties EmployeeID, Enabled, LastLogonDate, WhenCreated |
    Select-Object SamAccountName, EmployeeID, Enabled,
        @{n = 'LastLogonDate'; e = { if ($_.LastLogonDate) { $_.LastLogonDate.ToString('yyyy-MM-dd') } } },
        @{n = 'WhenCreated'; e = { $_.WhenCreated.ToString('yyyy-MM-dd') } } |
    Export-Csv -Path (Join-Path $OutDir 'accounts.csv') -NoTypeInformation -Encoding UTF8

$rows = foreach ($g in $Groups) {
    Get-ADGroupMember -Identity $g -Recursive |
        Where-Object objectClass -eq 'user' |
        Select-Object SamAccountName, @{n = 'Group'; e = { $g } }
}
$rows | Export-Csv -Path (Join-Path $OutDir 'privileged.csv') -NoTypeInformation -Encoding UTF8

Get-ChildItem $OutDir -Filter *.csv | Get-FileHash -Algorithm SHA256 |
    Select-Object @{n = 'File'; e = { Split-Path $_.Path -Leaf } }, Hash |
    Export-Csv -Path (Join-Path $OutDir 'manifest-sha256.csv') -NoTypeInformation -Encoding UTF8
Write-Host "Evidence written to $OutDir (collected by $env:USERNAME at $(Get-Date -Format o))"
# Note: LastLogonDate comes from lastLogonTimestamp, which replicates with a delay of up to about 14 days by
# design. Treat it as approximate; query lastLogon on every DC when an exact date matters.
