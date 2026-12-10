<#
    LabReporting.psm1 - reusable CIM inventory functions for lab win-lab-01-02-02-cim-inventory-reporting.
    Validation status: static review - not executed.
    Exported: Get-LabCimInventory, ConvertTo-LabHtmlReport
#>
Set-StrictMode -Version Latest

function Get-LabCimInventory {
    <#
    .SYNOPSIS
        Returns one inventory object per server using CIM sessions (WSMan first, DCOM fallback).
    .DESCRIPTION
        Opens a CIM session per target. If WSMan (TCP 5985) fails and -AllowDcomFallback is set, retries with
        New-CimSessionOption -Protocol Dcom (RPC 135 + dynamic ports). Each object records the protocol used so
        the report shows which servers still lack WinRM. Read-only.
    .PARAMETER ComputerName
        Targets (FQDN recommended so Kerberos is used).
    .PARAMETER Credential
        Optional alternate credential.
    .PARAMETER AllowDcomFallback
        Retry with DCOM when WSMan fails.
    .EXAMPLE
        Get-LabCimInventory -ComputerName srv01.corp.example.com, srv02.corp.example.com -AllowDcomFallback
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('DNSHostName')]
        [string[]]$ComputerName,

        [System.Management.Automation.PSCredential]
        [System.Management.Automation.Credential()]
        $Credential = [System.Management.Automation.PSCredential]::Empty,

        [switch]$AllowDcomFallback
    )
    process {
        foreach ($c in $ComputerName) {
            $base = @{ ComputerName = $c; ErrorAction = 'Stop' }
            if ($Credential -ne [System.Management.Automation.PSCredential]::Empty) { $base.Credential = $Credential }
            $session = $null; $protocol = 'WSMan'; $err = ''
            try { $session = New-CimSession @base }
            catch {
                $err = $_.Exception.Message
                if ($AllowDcomFallback) {
                    try {
                        $session = New-CimSession @base -SessionOption (New-CimSessionOption -Protocol Dcom)
                        $protocol = 'DCOM'; $err = ''
                    }
                    catch { $err = "WSMan and DCOM failed: $($_.Exception.Message)" }
                }
            }
            if (-not $session) {
                [pscustomobject]@{ ComputerName = $c; Protocol = 'none'; OS = ''; Build = ''; LastBoot = $null
                    UptimeDays = $null; CFreeGB = $null; CFreePct = $null; MemoryGB = $null; StoppedAutoServices = ''
                    LastHotfix = ''; Status = 'Unreachable'; Error = $err }
                continue
            }
            try {
                $os = Get-CimInstance -CimSession $session -ClassName Win32_OperatingSystem
                $cs = Get-CimInstance -CimSession $session -ClassName Win32_ComputerSystem
                $disk = Get-CimInstance -CimSession $session -ClassName Win32_LogicalDisk -Filter "DeviceID='C:'"
                $svc = Get-CimInstance -CimSession $session -ClassName Win32_Service -Filter "StartMode='Auto' AND State<>'Running'"
                $hf = Get-CimInstance -CimSession $session -ClassName Win32_QuickFixEngineering |
                    Where-Object InstalledOn | Sort-Object InstalledOn -Descending | Select-Object -First 1
                $pct = [math]::Round(100 * $disk.FreeSpace / $disk.Size, 1)
                [pscustomobject]@{
                    ComputerName        = $cs.DNSHostName
                    Protocol            = $protocol
                    OS                  = $os.Caption
                    Build               = $os.BuildNumber
                    LastBoot            = $os.LastBootUpTime
                    UptimeDays          = [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 1)
                    CFreeGB             = [math]::Round($disk.FreeSpace / 1GB, 1)
                    CFreePct            = $pct
                    MemoryGB            = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
                    StoppedAutoServices = ($svc.Name -join ';')
                    LastHotfix          = if ($hf) { '{0} {1:yyyy-MM-dd}' -f $hf.HotFixID, $hf.InstalledOn } else { '' }
                    Status              = if ($pct -lt 15 -or $svc) { 'Warning' } else { 'OK' }
                    Error               = ''
                }
            }
            finally { Remove-CimSession -CimSession $session }
        }
    }
}

function ConvertTo-LabHtmlReport {
    <#
    .SYNOPSIS
        Converts inventory objects to a self-contained HTML page with status colouring.
    .PARAMETER InputObject
        Objects from Get-LabCimInventory.
    .PARAMETER Title
        Page title.
    .EXAMPLE
        Get-LabCimInventory -ComputerName srv01 | ConvertTo-LabHtmlReport | Set-Content report.html
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [pscustomobject[]]$InputObject,

        [string]$Title = 'Corp server inventory'
    )
    begin { $all = [System.Collections.Generic.List[object]]::new() }
    process { foreach ($o in $InputObject) { $all.Add($o) } }
    end {
        $css = 'body{font-family:Segoe UI,Arial;font-size:13px}table{border-collapse:collapse}' +
            'td,th{border:1px solid #999;padding:3px 6px}th{background:#dde}' +
            '.OK{background:#dfd}.Warning{background:#ffd}.Unreachable{background:#fdd}'
        $pre = "<h1>$Title</h1><p>Generated {0:yyyy-MM-dd HH:mm} on {1}: {2} servers, {3} not OK</p>" -f
            (Get-Date), $env:COMPUTERNAME, $all.Count, @($all | Where-Object Status -NE 'OK').Count
        $html = $all | Sort-Object Status, ComputerName |
            ConvertTo-Html -Title $Title -Head "<style>$css</style>" -PreContent $pre |
            Out-String
        # Colour each row by its Status cell (ConvertTo-Html has no per-row class option).
        foreach ($s in 'OK', 'Warning', 'Unreachable') {
            $html = $html -replace "<tr>(<td>[^<]*</td>(?:<td>[^<]*</td>)*?<td>$s</td>)", "<tr class=`"$s`">`$1"
        }
        $html
    }
}

Export-ModuleMember -Function Get-LabCimInventory, ConvertTo-LabHtmlReport
