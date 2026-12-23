<#
.SYNOPSIS
    Client-side probes for KES security controls: Web Control (URL access), Firewall application
    rules (same URL through two different programs), Application Control (start of an unknown
    executable) and Device Control (removable devices and their instance IDs).

.DESCRIPTION
    Probes:
      * Web      - requests each URL with Invoke-WebRequest (powershell.exe) and with curl.exe.
                   Web Control blocks per URL for every program; a KES Firewall application rule
                   blocks only the program it names. Comparing both separates the two controls.
      * AppCtl   - compiles a tiny console program with the .NET Framework compiler (csc.exe,
                   present on Windows 11) into a user-writable folder and starts it. Under an
                   Application Control allow-list the new, unknown file should be blocked.
      * Devices  - lists removable disks with their PnP instance IDs, which are needed for the
                   Device Control trusted device list.
    Nothing is changed except the compiled test program (deleted with -CleanUp). Supports -WhatIf.

.EXAMPLE
    .\Test-KesSecurityControl.ps1 -Probe Web | Format-Table -AutoSize

.EXAMPLE
    .\Test-KesSecurityControl.ps1 -Probe AppCtl

.NOTES
    Lab: ksc-lab-04-02-web-device-app-control-rollout. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Web', 'AppCtl', 'Devices')]
    [string[]]$Probe = @('Web', 'AppCtl', 'Devices'),
    [string[]]$Url = @(
        'http://intranet.corp.example.com:8088/',
        'http://social.corp.example.com:8088/',
        'http://files.corp.example.com:8088/download/tool.zip'
    ),
    [string]$TestFolder = (Join-Path -Path $env:PUBLIC -ChildPath 'Downloads\KesAppCtlTest'),
    [switch]$CleanUp
)

$ErrorActionPreference = 'Stop'

if ('Web' -in $Probe) {
    foreach ($u in $Url) {
        $ps = try {
            $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 10
            "HTTP $($r.StatusCode)"
        }
        catch { 'Blocked/failed: ' + $_.Exception.Message.Split([Environment]::NewLine)[0] }
        $curlOut = & curl.exe --silent --show-error --max-time 10 --output NUL --write-out '%{http_code}' $u 2>&1
        [pscustomobject]@{
            Probe      = 'Web'
            Url        = $u
            PowerShell = $ps
            CurlExe    = "$curlOut"
        }
    }
}

if ('AppCtl' -in $Probe) {
    $csc = Join-Path -Path $env:WINDIR -ChildPath 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    $exe = Join-Path -Path $TestFolder -ChildPath 'LabUnknownTool.exe'
    if ($CleanUp) {
        if ($PSCmdlet.ShouldProcess($TestFolder, 'Remove test folder')) { Remove-Item -LiteralPath $TestFolder -Recurse -Force -ErrorAction SilentlyContinue }
    }
    elseif ($PSCmdlet.ShouldProcess($exe, 'Compile and start an unknown test executable')) {
        if (-not (Test-Path -LiteralPath $csc)) { throw "csc.exe not found at $csc" }
        New-Item -Path $TestFolder -ItemType Directory -Force | Out-Null
        $src = Join-Path -Path $TestFolder -ChildPath 'LabUnknownTool.cs'
        Set-Content -LiteralPath $src -Value 'class P { static void Main() { System.Console.WriteLine("LabUnknownTool ran"); } }'
        $null = & $csc /nologo /out:$exe $src
        $started = try {
            $p = Start-Process -FilePath $exe -Wait -PassThru -NoNewWindow
            "Started, exit code $($p.ExitCode)"
        }
        catch { 'Blocked: ' + $_.Exception.Message }
        [pscustomobject]@{ Probe = 'AppCtl'; File = $exe; Sha256 = (Get-FileHash -LiteralPath $exe).Hash; Result = $started }
    }
}

if ('Devices' -in $Probe) {
    Get-CimInstance -ClassName Win32_DiskDrive | Where-Object { $_.InterfaceType -eq 'USB' -or $_.MediaType -match 'Removable' } |
        ForEach-Object {
            [pscustomobject]@{
                Probe      = 'Devices'
                Model      = $_.Model
                Interface  = $_.InterfaceType
                InstanceId = $_.PNPDeviceID
            }
        }
}
