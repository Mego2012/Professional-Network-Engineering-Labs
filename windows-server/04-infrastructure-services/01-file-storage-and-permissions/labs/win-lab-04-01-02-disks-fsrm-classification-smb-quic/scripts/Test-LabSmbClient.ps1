#Requires -Version 5.1
<#
.SYNOPSIS
    Connects a client to \\<server>\Data over TCP or QUIC and shows how the session was built (lab 04-01-02).

.DESCRIPTION
    Optionally trusts the lab certificate (-TrustCertificatePath, needs elevation), maps the share with net.exe
    (net prompts for the password - nothing is stored) using /TRANSPORT:QUIC when -Quic is set, then reports
    Get-SmbConnection (dialect, signing, encryption), whether any TCP 445 session to the server exists, and the
    first entries of the share.

.PARAMETER ServerName
    Default fs.corp.example.com (CL-REMOTE resolves it with a hosts-file entry to 10.0.100.41).

.PARAMETER UserName
    Account for the connection, e.g. CORP\fin.user1.

.PARAMETER Quic
    Force the QUIC transport.

.PARAMETER TrustCertificatePath
    Path of smb-quic.cer exported by Enable-LabSmbOverQuic.ps1, imported into LocalMachine\Root.

.EXAMPLE
    .\Test-LabSmbClient.ps1 -UserName CORP\fin.user1 -Quic -TrustCertificatePath C:\Lab\smb-quic.cer

.NOTES
    Lab: win-lab-04-01-02-disks-fsrm-classification-smb-quic. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ServerName = 'fs.corp.example.com',
    [Parameter(Mandatory)] [string]$UserName,
    [switch]$Quic,
    [string]$TrustCertificatePath
)

if ($TrustCertificatePath -and $PSCmdlet.ShouldProcess($TrustCertificatePath, 'Import into LocalMachine\Root')) {
    Import-Certificate -FilePath $TrustCertificatePath -CertStoreLocation 'Cert:\LocalMachine\Root' | Out-Null
}

$unc = "\\$ServerName\Data"
$netArgs = @('use', $unc, "/user:$UserName", '/persistent:no')
if ($Quic) { $netArgs += '/TRANSPORT:QUIC' }
if ($PSCmdlet.ShouldProcess($unc, "net $($netArgs -join ' ')")) {
    & net.exe @netArgs
}

Get-SmbConnection -ServerName $ServerName -ErrorAction SilentlyContinue |
    Format-Table ServerName, ShareName, UserName, Dialect, Signed, Encrypted -AutoSize

$ip = (Resolve-DnsName -Name $ServerName -Type A -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
$tcp = @(Get-NetTCPConnection -RemotePort 445 -State Established -ErrorAction SilentlyContinue | Where-Object RemoteAddress -eq $ip)
Write-Output "TCP 445 sessions to $ServerName ($ip): $($tcp.Count)  (0 while connected = QUIC transport)"

Get-ChildItem -Path $unc -ErrorAction SilentlyContinue | Select-Object -First 5 Name, Length
