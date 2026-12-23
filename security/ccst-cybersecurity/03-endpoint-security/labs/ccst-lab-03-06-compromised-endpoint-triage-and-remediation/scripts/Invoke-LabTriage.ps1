<#
.SYNOPSIS
    Read-only live triage collection for a suspected infected Windows endpoint (lab 03-06).
.DESCRIPTION
    Collects, in order of volatility: network connections with owning process, running processes
    with command line and parent, DNS cache, scheduled tasks not from Microsoft paths, Run keys,
    local administrators, recent account/task/service events and Defender detections. Writes one
    text file per section plus a SHA-256 manifest to -OutputPath (use a USB/second disk in real life).
.EXAMPLE
    .\Invoke-LabTriage.ps1 -OutputPath E:\Triage
#>
[CmdletBinding()]
param([string]$OutputPath = "$env:PUBLIC\Triage-$(Get-Date -Format yyyyMMdd-HHmmss)")

New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
function Save([string]$Name, [scriptblock]$Block) {
    $file = Join-Path $OutputPath "$Name.txt"
    & $Block | Out-File -FilePath $file -Width 300
    Write-Verbose "Saved $file"
}

Save '01-netstat' { netstat -ano }
Save '02-tcp-connections' {
    Get-NetTCPConnection -State Established, SynSent | ForEach-Object {
        $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
        [pscustomobject]@{ Local = "$($_.LocalAddress):$($_.LocalPort)"; Remote = "$($_.RemoteAddress):$($_.RemotePort)"; State = $_.State; PID = $_.OwningProcess; Process = $p.ProcessName }
    } | Format-Table -AutoSize
}
Save '03-processes' { Get-CimInstance Win32_Process | Select-Object ProcessId, ParentProcessId, Name, CommandLine | Format-Table -AutoSize -Wrap }
Save '04-dns-cache' { Get-DnsClientCache | Select-Object Entry, Data, TimeToLive | Format-Table -AutoSize }
Save '05-scheduled-tasks' { Get-ScheduledTask | Where-Object { $_.Author -notlike 'Microsoft*' -and $_.TaskPath -notlike '\Microsoft\Windows\*' } |
        Select-Object TaskPath, TaskName, State, @{n = 'Action'; e = { ($_.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join ' | ' } } | Format-List }
Save '06-run-keys' {
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' | ForEach-Object {
        "[$_]"; Get-ItemProperty -Path $_ -ErrorAction SilentlyContinue | Select-Object * -ExcludeProperty PS* | Format-List
    }
}
Save '07-local-admins' { Get-LocalGroupMember Administrators | Format-Table -AutoSize; Get-LocalUser | Format-Table Name, Enabled, LastLogon, Description -AutoSize }
Save '08-events' {
    Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4720, 4732, 4698; StartTime = (Get-Date).AddDays(-1) } -ErrorAction SilentlyContinue |
        Select-Object TimeCreated, Id, Message | Format-List
}
Save '09-defender' { Get-MpThreatDetection | Format-List; Get-MpThreat | Format-List }
Get-ChildItem -LiteralPath $OutputPath -File | Get-FileHash -Algorithm SHA256 |
    Select-Object Hash, @{n = 'File'; e = { Split-Path $_.Path -Leaf } } | Export-Csv (Join-Path $OutputPath 'manifest-sha256.csv') -NoTypeInformation
"Triage saved to $OutputPath"
