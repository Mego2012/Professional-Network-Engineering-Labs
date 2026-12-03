<#
.SYNOPSIS
    Tests whether Windows devices are ready for a KSC remote installation task that uses
    operating system resources (ADMIN$ + Service Control Manager).

.DESCRIPTION
    Run on the Administration Server (KSC01) with the same account the remote installation
    task will use. For every computer the script checks, without changing anything:
      1. DNS resolution of the name
      2. TCP 445 (SMB) and TCP 135 (RPC endpoint mapper) reachability, with a short timeout
      3. Access to \\<computer>\ADMIN$ with the supplied credential (mapped as a temporary
         PSDrive and removed again)
      4. Service Control Manager access over DCOM/RPC by querying the Network Agent service
         (klnagent) and KES service (avp) with a CIM session - this also shows whether the
         agent is already installed
    Credentials are requested with Get-Credential; nothing is stored.

.PARAMETER ComputerName
    One or more target computers (FQDN recommended).

.PARAMETER Credential
    Account used by the remote installation task, for example CORP\svc-ksc-install.

.PARAMETER TimeoutMs
    TCP connect timeout per port.

.EXAMPLE
    .\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL01.corp.example.com, CL02.corp.example.com

.EXAMPLE
    Get-ADComputer -SearchBase 'OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com' -Filter * |
        ForEach-Object DNSHostName | .\Test-KscRemoteInstallReadiness.ps1

.NOTES
    Lab: ksc-lab-02-01-discovery-and-agent-push. Validation status: static review.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory, ValueFromPipeline)]
    [string[]]$ComputerName,

    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = (Get-Credential -Message 'Account used by the KSC remote installation task (e.g. CORP\svc-ksc-install)'),

    [ValidateRange(200, 10000)]
    [int]$TimeoutMs = 1500
)

begin {
    function Test-TcpPort {
        param([string]$HostName, [int]$Port, [int]$Timeout)
        $client = [System.Net.Sockets.TcpClient]::new()
        try {
            $task = $client.ConnectAsync($HostName, $Port)
            return ($task.Wait($Timeout) -and $client.Connected)
        }
        catch { return $false }
        finally { $client.Dispose() }
    }
    $report = [System.Collections.Generic.List[object]]::new()
}

process {
    foreach ($c in $ComputerName) {
        $row = [ordered]@{
            Computer = $c; DnsOK = $false; IPv4 = ''; Tcp445 = $false; Tcp135 = $false
            AdminShare = $false; ServiceControl = $false; NetworkAgent = 'unknown'; KES = 'unknown'; Note = ''
        }
        try {
            $ip = (Resolve-DnsName -Name $c -Type A -DnsOnly -ErrorAction Stop | Where-Object Type -EQ 'A').IPAddress |
                Select-Object -First 1
            $row.DnsOK = [bool]$ip
            $row.IPv4 = $ip
        }
        catch { $row.Note = 'DNS lookup failed'; $report.Add([pscustomobject]$row); continue }

        $row.Tcp445 = Test-TcpPort -HostName $c -Port 445 -Timeout $TimeoutMs
        $row.Tcp135 = Test-TcpPort -HostName $c -Port 135 -Timeout $TimeoutMs

        if ($row.Tcp445) {
            $drive = 'KscChk' + ([guid]::NewGuid().ToString('N').Substring(0, 6))
            try {
                New-PSDrive -Name $drive -PSProvider FileSystem -Root ("\\{0}\ADMIN`$" -f $c) -Credential $Credential -ErrorAction Stop | Out-Null
                $row.AdminShare = Test-Path -Path "${drive}:\System32"
            }
            catch { $row.Note += "ADMIN share: $($_.Exception.Message) " }
            finally { Remove-PSDrive -Name $drive -ErrorAction SilentlyContinue }
        }

        if ($row.Tcp135) {
            $session = $null
            try {
                $opt = New-CimSessionOption -Protocol Dcom
                $session = New-CimSession -ComputerName $c -Credential $Credential -SessionOption $opt -ErrorAction Stop
                $svc = Get-CimInstance -CimSession $session -ClassName Win32_Service -Filter "Name='klnagent' OR Name='avp'"
                $row.ServiceControl = $true
                $na = $svc | Where-Object Name -EQ 'klnagent'
                $kes = $svc | Where-Object Name -EQ 'avp'
                $row.NetworkAgent = if ($na) { $na.State } else { 'not installed' }
                $row.KES = if ($kes) { $kes.State } else { 'not installed' }
            }
            catch { $row.Note += "RPC/DCOM: $($_.Exception.Message) " }
            finally { if ($session) { Remove-CimSession -CimSession $session } }
        }
        $report.Add([pscustomobject]$row)
    }
}

end {
    $report | Format-Table Computer, IPv4, Tcp445, Tcp135, AdminShare, ServiceControl, NetworkAgent, KES -AutoSize |
        Out-String -Width 200 | Write-Output
    $report | Where-Object Note | Select-Object Computer, Note | Format-List | Out-String | Write-Output
    $notReady = @($report | Where-Object { -not ($_.Tcp445 -and $_.AdminShare -and $_.ServiceControl) })
    if ($notReady.Count) {
        Write-Warning "$($notReady.Count) device(s) are not ready for push installation using operating system resources."
    }
}
