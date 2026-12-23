<#
.SYNOPSIS
    Read-only security baseline and inventory of a Windows endpoint (lab 03-01).
.DESCRIPTION
    Collects Microsoft Defender Antivirus state, Windows Defender Firewall profiles,
    BitLocker status, hardware facts and the installed-software list, and writes them
    to CSV files in -OutputPath. The script changes nothing on the computer.
.EXAMPLE
    .\Get-LabEndpointBaseline.ps1 -OutputPath C:\LabReports
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path -Path $env:PUBLIC -ChildPath 'LabReports')
)

if (-not (Test-Path -LiteralPath $OutputPath)) {
    New-Item -Path $OutputPath -ItemType Directory | Out-Null
}
$hostName = $env:COMPUTERNAME

# Defender
$mp = Get-MpComputerStatus
$defender = [pscustomobject]@{
    Computer                  = $hostName
    AMServiceEnabled          = $mp.AMServiceEnabled
    RealTimeProtectionEnabled = $mp.RealTimeProtectionEnabled
    IsTamperProtected         = $mp.IsTamperProtected
    SignatureVersion          = $mp.AntivirusSignatureVersion
    SignatureAgeDays          = $mp.AntivirusSignatureAge
    QuickScanAgeDays          = $mp.QuickScanAge
}

# Firewall profiles
$firewall = Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction, LogBlocked, LogFileName

# BitLocker (needs elevation; Windows Home has no BitLocker cmdlets)
try {
    $bitlocker = Get-BitLockerVolume -ErrorAction Stop |
        Select-Object MountPoint, VolumeStatus, ProtectionStatus, EncryptionPercentage, EncryptionMethod
} catch {
    $bitlocker = [pscustomobject]@{ MountPoint = 'n/a'; VolumeStatus = "Not readable: $($_.Exception.Message)" }
}

# Hardware inventory
$cs   = Get-CimInstance -ClassName Win32_ComputerSystem
$bios = Get-CimInstance -ClassName Win32_BIOS
$os   = Get-CimInstance -ClassName Win32_OperatingSystem
$cpu  = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1
$hardware = [pscustomobject]@{
    Computer     = $hostName
    Manufacturer = $cs.Manufacturer
    Model        = $cs.Model
    SerialNumber = $bios.SerialNumber
    BiosVersion  = $bios.SMBIOSBIOSVersion
    CPU          = $cpu.Name
    MemoryGB     = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    OS           = $os.Caption
    OSBuild      = $os.BuildNumber
    LastBoot     = $os.LastBootUpTime
}

# Software inventory from the 64-bit and 32-bit Uninstall keys
$keys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
$software = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName } |
    Select-Object @{n = 'Computer'; e = { $hostName } }, DisplayName, DisplayVersion, Publisher, InstallDate |
    Sort-Object DisplayName

$defender  | Export-Csv -Path (Join-Path $OutputPath "$hostName-defender.csv")  -NoTypeInformation
$firewall  | Export-Csv -Path (Join-Path $OutputPath "$hostName-firewall.csv")  -NoTypeInformation
$bitlocker | Export-Csv -Path (Join-Path $OutputPath "$hostName-bitlocker.csv") -NoTypeInformation
$hardware  | Export-Csv -Path (Join-Path $OutputPath "$hostName-hardware.csv")  -NoTypeInformation
$software  | Export-Csv -Path (Join-Path $OutputPath "$hostName-software.csv")  -NoTypeInformation

$defender
$firewall | Format-Table -AutoSize
"Software items: $(@($software).Count). Reports in $OutputPath"
