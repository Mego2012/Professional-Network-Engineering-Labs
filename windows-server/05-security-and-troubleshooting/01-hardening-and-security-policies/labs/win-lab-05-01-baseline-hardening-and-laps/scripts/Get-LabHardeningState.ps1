<#
.SYNOPSIS
    Reports the hardening state of one or more lab servers (read-only).

.DESCRIPTION
    Collects SMBv1 state, SMB signing requirements, LmCompatibilityLevel, LSA protection
    (RunAsPPL), Credential Guard status and the Windows LAPS policy source for each target.
    Nothing is changed on the targets. Results are written to the pipeline and, optionally,
    to a CSV file.

.PARAMETER ComputerName
    One or more servers to query. Defaults to the local computer.

.PARAMETER CsvPath
    Optional path of a CSV report.

.EXAMPLE
    .\Get-LabHardeningState.ps1 -ComputerName SRV01, SRV02 -CsvPath C:\LabReports\hardening.csv

.NOTES
    Lab: win-lab-05-01-baseline-hardening-and-laps. Requires PowerShell remoting (WinRM)
    and local administrator rights on the targets.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = @($env:COMPUTERNAME),

    [Parameter()]
    [ValidatePattern('\.csv$')]
    [string]$CsvPath
)

$collector = {
    $lsa = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -ErrorAction SilentlyContinue
    $smbServer = Get-SmbServerConfiguration
    $smbClient = Get-SmbClientConfiguration
    $guard = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -ErrorAction SilentlyContinue
    $lapsPolicy = Test-Path -Path 'HKLM:\Software\Microsoft\Policies\LAPS'
    [pscustomobject]@{
        ComputerName           = $env:COMPUTERNAME
        SMB1Enabled            = $smbServer.EnableSMB1Protocol
        ServerSigningRequired  = $smbServer.RequireSecuritySignature
        ClientSigningRequired  = $smbClient.RequireSecuritySignature
        InsecureGuestLogons    = $smbClient.EnableInsecureGuestLogons
        LmCompatibilityLevel   = $lsa.LmCompatibilityLevel
        RunAsPPL               = $lsa.RunAsPPL
        CredentialGuardRunning = [bool]($guard -and ($guard.SecurityServicesRunning -contains 1))
        LapsGpoPresent         = $lapsPolicy
    }
}

$results = foreach ($computer in $ComputerName) {
    try {
        if ($computer -eq $env:COMPUTERNAME) {
            & $collector
        }
        else {
            Invoke-Command -ComputerName $computer -ScriptBlock $collector -ErrorAction Stop |
                Select-Object -Property * -ExcludeProperty PSComputerName, RunspaceId, PSShowComputerName
        }
    }
    catch {
        Write-Warning -Message "Could not query ${computer}: $($_.Exception.Message)"
    }
}

if ($CsvPath) {
    $results | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8
    Write-Verbose -Message "Report written to $CsvPath"
}
$results
