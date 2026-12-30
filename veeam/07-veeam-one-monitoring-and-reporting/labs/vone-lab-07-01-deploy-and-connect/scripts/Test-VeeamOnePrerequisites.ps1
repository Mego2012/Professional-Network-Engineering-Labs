<#
.SYNOPSIS
    Pre-installation and post-installation checks for a lab Veeam ONE v13 server (MON01).

.DESCRIPTION
    Read-only checks; the script changes nothing on any machine.
      -Phase Pre   hardware (cores, RAM, free disk), OS build, DNS forward and reverse lookups for every
                   server Veeam ONE will monitor, and TCP reachability of the ports Veeam ONE uses to reach them.
      -Phase Post  Veeam ONE / Veeam Analytics / PostgreSQL / SQL Server services, local listening ports
                   (1239, 2714, 2741-2743, 2805, 5432) and membership of the Veeam ONE security groups.
    Thresholds follow the Veeam ONE 13 User Guide (all-in-one: 4 cores, 8 GB RAM minimum, 50 GB for the product).
    Port numbers are the defaults documented there; change them if your installation used other values.

.PARAMETER Phase
    Pre or Post.

.PARAMETER Target
    Hashtable of name -> ports to test from this machine. Defaults to the lab servers of vone-lab-07-01.

.EXAMPLE
    .\Test-VeeamOnePrerequisites.ps1 -Phase Pre
    .\Test-VeeamOnePrerequisites.ps1 -Phase Post | Format-Table -AutoSize

.NOTES
    Static review only: parsed, not executed against a live Veeam ONE installation. Representative output in the lab README.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Pre', 'Post')]
    [string]$Phase,

    [hashtable]$Target = @{
        'vbr01.corp.example.com' = @(443, 135, 445)     # Analytics Service install (VBR 13.0.1+: 443; older Windows VBR: WMI)
        'hv01.corp.example.com'  = @(135, 445)          # WMI / remote registry (plus dynamic RPC 49152-65535)
        'vbo01.corp.example.com' = @(4443, 5985, 135)   # VB365 REST API, WinRM, WMI
        'dc01.corp.example.com'  = @(53, 389)           # DNS and LDAP for domain accounts
    },

    [int]$MinCores = 4,
    [int]$MinRamGB = 8,
    [int]$MinFreeGB = 50
)

$ErrorActionPreference = 'Stop'
$results = [System.Collections.Generic.List[object]]::new()

function Add-Result {
    param([string]$Check, [string]$Item, [bool]$Pass, [string]$Detail)
    $results.Add([pscustomobject]@{
            Check  = $Check
            Item   = $Item
            Result = if ($Pass) { 'PASS' } else { 'FAIL' }
            Detail = $Detail
        })
}

if ($Phase -eq 'Pre') {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $cores = (Get-CimInstance -ClassName Win32_Processor | Measure-Object -Property NumberOfCores -Sum).Sum
    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    $sysDrive = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
    $freeGB = [math]::Round($sysDrive.FreeSpace / 1GB, 1)

    Add-Result 'Hardware' 'CPU cores' ($cores -ge $MinCores) "$cores (minimum $MinCores)"
    Add-Result 'Hardware' 'RAM GB' ($ramGB -ge $MinRamGB) "$ramGB (minimum $MinRamGB, 16 recommended)"
    Add-Result 'Hardware' "Free GB on $($env:SystemDrive)" ($freeGB -ge $MinFreeGB) "$freeGB (minimum $MinFreeGB + database)"
    Add-Result 'OS' 'Caption' ($os.Caption -match 'Windows Server 20(16|19|22|25)|Windows 1[01]') $os.Caption
    Add-Result 'OS' '64-bit' ($os.OSArchitecture -match '64') $os.OSArchitecture

    foreach ($name in $Target.Keys) {
        try {
            $a = Resolve-DnsName -Name $name -Type A -ErrorAction Stop | Where-Object { $_.Type -eq 'A' } | Select-Object -First 1
            Add-Result 'DNS' "$name A" $true $a.IPAddress
            try {
                $ptr = Resolve-DnsName -Name $a.IPAddress -Type PTR -ErrorAction Stop | Select-Object -First 1
                Add-Result 'DNS' "$($a.IPAddress) PTR" ($ptr.NameHost -like "$($name.Split('.')[0])*") $ptr.NameHost
            }
            catch {
                Add-Result 'DNS' "$($a.IPAddress) PTR" $false 'no PTR record (the Analytics Service needs reverse DNS)'
            }
        }
        catch {
            Add-Result 'DNS' "$name A" $false $_.Exception.Message
            continue
        }
        foreach ($port in $Target[$name]) {
            $t = Test-NetConnection -ComputerName $name -Port $port -WarningAction SilentlyContinue
            Add-Result 'TCP' "${name}:$port" $t.TcpTestSucceeded $(if ($t.TcpTestSucceeded) { 'open' } else { 'blocked or closed' })
        }
    }
}
else {
    $services = Get-Service | Where-Object { $_.DisplayName -match '^Veeam ONE|^Veeam Analytics|postgresql|^SQL Server \(' }
    if (-not $services) {
        Add-Result 'Service' 'Veeam ONE services' $false 'none found - is Veeam ONE installed on this machine?'
    }
    foreach ($s in $services) {
        Add-Result 'Service' $s.DisplayName ($s.Status -eq 'Running') $s.Status.ToString()
    }

    $ports = 1239, 2714, 2741, 2742, 2743, 2805, 5432
    $listening = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Select-Object -ExpandProperty LocalPort -Unique
    foreach ($p in $ports) {
        Add-Result 'Listen' "TCP $p" ($listening -contains $p) $(if ($listening -contains $p) { 'listening' } else { 'not listening (remote database or custom port?)' })
    }

    foreach ($g in 'Veeam ONE Administrators', 'Veeam ONE Power Users', 'Veeam ONE Read-Only Users') {
        try {
            $members = @(Get-LocalGroupMember -Group $g -ErrorAction Stop | Select-Object -ExpandProperty Name)
            Add-Result 'Group' $g ($members.Count -gt 0 -or $g -ne 'Veeam ONE Administrators') ($members -join ', ')
        }
        catch {
            Add-Result 'Group' $g $false 'group not found'
        }
    }
}

$results
$failed = @($results | Where-Object Result -EQ 'FAIL').Count
Write-Host ("{0} checks, {1} failed" -f $results.Count, $failed)
