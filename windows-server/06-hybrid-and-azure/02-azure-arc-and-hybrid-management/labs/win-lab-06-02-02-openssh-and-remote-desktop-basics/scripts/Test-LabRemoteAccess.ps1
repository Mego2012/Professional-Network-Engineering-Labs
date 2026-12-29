<#
.SYNOPSIS
    Tests SSH and RDP reachability and key-based SSH logon from CL01 to SRV-MGT01.

.DESCRIPTION
    Verification script of lab win-lab-06-02-02-openssh-and-remote-desktop-basics. Run on CL01 as the user under test.
    BatchMode makes ssh fail instead of prompting for a password, so a PASS proves that key authentication worked.

.PARAMETER Server
    Default SRV-MGT01.corp.example.com.

.PARAMETER SshUser
    Account for the SSH test in the form domain\user. Default corp\support1.

.EXAMPLE
    .\Test-LabRemoteAccess.ps1 -SshUser 'corp\adm-ssh'

.NOTES
    Lab: win-lab-06-02-02-openssh-and-remote-desktop-basics. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Server = 'SRV-MGT01.corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$SshUser = 'corp\support1'
)

$results = foreach ($port in 22, 3389) {
    $t = Test-NetConnection -ComputerName $Server -Port $port -WarningAction SilentlyContinue
    [pscustomobject]@{ Test = "TCP $port"; Result = if ($t.TcpTestSucceeded) { 'PASS' } else { 'FAIL' }; Detail = $t.RemoteAddress }
}
$results

$out = & ssh.exe -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new "$SshUser@$Server" '$PSVersionTable.PSEdition; whoami' 2>&1
[pscustomobject]@{
    Test   = "SSH key logon as $SshUser"
    Result = if ($LASTEXITCODE -eq 0) { 'PASS' } else { 'FAIL' }
    Detail = ($out | Select-Object -Last 2) -join ' | '
}
