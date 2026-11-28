<#
.SYNOPSIS
    Collects a fan-out inventory from lab servers with Invoke-Command.

.DESCRIPTION
    Implements Task 2 of lab win-lab-01-02-powershell-remoting-jea. Run on MGMT01 as a
    domain administrator. Queries every target in parallel over WinRM (Kerberos) and
    returns one object per server: OS, build, installation type, last boot, last
    hotfix, free space on C:, and stopped automatic services. Optionally exports CSV.
    The script is read-only apart from writing the optional CSV file.

.PARAMETER ComputerName
    Servers to query (FQDNs preferred so Kerberos is used).

.PARAMETER CsvPath
    Optional path of a CSV report.

.PARAMETER ThrottleLimit
    Maximum concurrent connections (Invoke-Command default is 32).

.EXAMPLE
    .\Get-LabServerInventory.ps1 -ComputerName dc01.corp.example.com, srv01.corp.example.com

.EXAMPLE
    .\Get-LabServerInventory.ps1 -CsvPath C:\Lab\inventory.csv

.NOTES
    Lab: win-lab-01-02-powershell-remoting-jea. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = @('dc01.corp.example.com', 'srv01.corp.example.com', 'mgmt01.corp.example.com'),

    [ValidatePattern('\.csv$')]
    [string]$CsvPath,

    [ValidateRange(1, 128)]
    [int]$ThrottleLimit = 32
)

$collector = {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='C:'"
    $stopped = Get-CimInstance -ClassName Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" |
        Where-Object { $_.Name -notin 'sppsvc', 'RemoteRegistry', 'gupdate', 'MapsBroker' }
    $hotfix = Get-HotFix | Sort-Object -Property InstalledOn -Descending -ErrorAction SilentlyContinue | Select-Object -First 1
    [pscustomobject]@{
        OS             = $os.Caption
        Build          = $os.BuildNumber
        InstallType    = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').InstallationType
        LastBoot       = $os.LastBootUpTime
        LastHotfix     = $hotfix.HotFixID
        FreeGB_C       = [math]::Round($disk.FreeSpace / 1GB, 1)
        StoppedAutoSvc = ($stopped.Name -join ';')
    }
}

$results = Invoke-Command -ComputerName $ComputerName -ScriptBlock $collector -ThrottleLimit $ThrottleLimit `
    -ErrorAction SilentlyContinue -ErrorVariable remoteErrors |
    Select-Object @{ Name = 'Computer'; Expression = { $_.PSComputerName } }, OS, Build, InstallType, LastBoot,
        LastHotfix, FreeGB_C, StoppedAutoSvc

foreach ($e in $remoteErrors) {
    Write-Warning ("{0}: {1}" -f $e.TargetObject, $e.Exception.Message)
}

if ($CsvPath) {
    $results | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8
    Write-Verbose "Report written to $CsvPath"
}
$results
