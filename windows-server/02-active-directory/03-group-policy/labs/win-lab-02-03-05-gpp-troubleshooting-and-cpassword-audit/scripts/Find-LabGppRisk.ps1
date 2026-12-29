<#
.SYNOPSIS
    Read-only scan of SYSVOL preference XML files for risky or broken patterns.

.DESCRIPTION
    Lab win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit. Walks
    \\<domain>\SYSVOL\<domain>\Policies\{GUID}\(Machine|User)\Preferences\**\*.xml and reports:
      CPassword      any element with a non-empty cpassword attribute (MS14-025: the key is public, treat as plaintext)
      ReplaceOnFile  Files/Folders/Shortcuts items with action R (recreated every refresh - data loss risk)
      StopOnError    items whose bypassErrors attribute is not "1" in a collection with more than one item
                     (the attribute mirrors the Common-tab option 'Stop processing items in this extension if an
                     error occurs'; confirm a finding on the item's Common tab before changing it)
      DriveConflict  the same drive letter mapped by more than one GPO (last processed GPO wins)
      ContextFilter  FilterGroup with userContext="0" inside User preferences (tests the computer, not the user)
    The GPO display name is resolved with Get-GPO. Nothing is changed; findings are objects for Format-Table/Export-Csv.

.PARAMETER Domain
    DNS domain name. Default corp.example.com.

.EXAMPLE
    .\Find-LabGppRisk.ps1 | Sort-Object Finding | Format-Table -AutoSize -Wrap

.NOTES
    Lab: win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Domain = 'corp.example.com'
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy
$root = "\\$Domain\SYSVOL\$Domain\Policies"
$drives = [System.Collections.Generic.List[object]]::new()

Get-ChildItem -Path $root -Directory | ForEach-Object {
    $guid = $_.Name.Trim('{', '}')
    $gpoName = (Get-GPO -Guid $guid -ErrorAction SilentlyContinue).DisplayName
    if (-not $gpoName) { $gpoName = "<orphaned $($_.Name)>" }
    Get-ChildItem -Path $_.FullName -Recurse -Filter *.xml -ErrorAction SilentlyContinue |
        Where-Object FullName -Match '\\Preferences\\' | ForEach-Object {
            $file = $_.FullName
            $half = if ($file -match '\\Machine\\') { 'Computer' } else { 'User' }
            [xml]$xml = Get-Content -LiteralPath $file -Raw
            $items = $xml.DocumentElement.ChildNodes | Where-Object { $_.NodeType -eq 'Element' }

            foreach ($node in $xml.SelectNodes('//*[@cpassword]')) {
                if ($node.cpassword) {
                    [pscustomobject]@{ Finding = 'CPassword'; Gpo = $gpoName; Half = $half; Item = $node.ParentNode.name; File = $file
                        Detail = 'cpassword present - remove the item, change that password everywhere it was used' }
                }
            }
            foreach ($item in $items) {
                $props = $item.Properties
                if (-not $props) { continue }
                if ($xml.DocumentElement.LocalName -in 'Files', 'Folders', 'Shortcuts' -and $props.action -eq 'R') {
                    [pscustomobject]@{ Finding = 'ReplaceOnFile'; Gpo = $gpoName; Half = $half; Item = $item.name; File = $file
                        Detail = 'Replace recreates the item on every refresh' }
                }
                if ($items.Count -gt 1 -and $item.bypassErrors -ne '1') {
                    [pscustomobject]@{ Finding = 'StopOnError'; Gpo = $gpoName; Half = $half; Item = $item.name; File = $file
                        Detail = 'An error in this item stops the remaining items of the extension' }
                }
                if ($xml.DocumentElement.LocalName -eq 'Drives' -and $props.letter) {
                    $drives.Add([pscustomobject]@{ Letter = $props.letter; Gpo = $gpoName; Path = $props.path })
                }
                if ($half -eq 'User') {
                    foreach ($f in $item.SelectNodes('.//FilterGroup')) {
                        if ($f.userContext -eq '0') {
                            [pscustomobject]@{ Finding = 'ContextFilter'; Gpo = $gpoName; Half = $half; Item = $item.name; File = $file
                                Detail = "Targets group $($f.name) with 'Computer in group' inside a user item" }
                        }
                    }
                }
            }
        }
}

$drives | Group-Object Letter | Where-Object { ($_.Group.Gpo | Sort-Object -Unique).Count -gt 1 } | ForEach-Object {
    [pscustomobject]@{ Finding = 'DriveConflict'; Gpo = ($_.Group.Gpo -join ', '); Half = 'User'; Item = "$($_.Name):"; File = ''
        Detail = 'Paths: ' + ($_.Group.Path -join ' | ') + ' - the GPO processed last (highest precedence) wins' }
}
