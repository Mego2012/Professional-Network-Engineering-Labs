<#
.SYNOPSIS
    Unattended promotion of AZ-DC1 into site Azure-WEU with secrets read from Key Vault through the VM's managed identity.

.DESCRIPTION
    Designed for Invoke-AzVMRunCommand (runs as SYSTEM, no interactive prompts). Steps:
      1. Requests an access token for https://vault.azure.net from the Instance Metadata Service (IMDS)
         using the VM's system-assigned managed identity.
      2. Reads the secrets join-user, join-password and dsrm-password from the vault (REST API).
      3. Initializes the RAW data disk as F: and installs AD DS.
      4. Promotes the server as an additional DC/DNS/GC of corp.example.com in site Azure-WEU,
         with NTDS/logs/SYSVOL on F:, then restarts.
    The secret values exist only in memory as SecureString/PSCredential objects; they are never written to disk or output.

.PARAMETER VaultName
    Name of the Key Vault created by Deploy-LabHybridSim.ps1.

.PARAMETER SiteName
    AD DS site for the new DC. Default Azure-WEU (must exist - Task 4 creates it).

.EXAMPLE
    Invoke-AzVMRunCommand -ResourceGroupName rg-lab-azdc-hybrid -VMName AZ-DC1 -CommandId RunPowerShellScript `
        -ScriptPath .\Install-LabAzureDcFromKeyVault.ps1 -Parameter @{ VaultName = 'kv-lab-azdc-abcde' }

.NOTES
    Lab: win-lab-06-01-02-hq-to-azure-dc-extension. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$VaultName,

    [ValidateNotNullOrEmpty()]
    [string]$DomainName = 'corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$SiteName = 'Azure-WEU'
)

$ErrorActionPreference = 'Stop'

function Get-VaultSecret {
    param([string]$Name, [string]$Token)
    $uri = "https://$VaultName.vault.azure.net/secrets/$($Name)?api-version=7.4"
    $value = (Invoke-RestMethod -Uri $uri -Headers @{ Authorization = "Bearer $Token" }).value
    ConvertTo-SecureString -String $value -AsPlainText -Force
}

$imds = 'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fvault.azure.net'
$token = (Invoke-RestMethod -Uri $imds -Headers @{ Metadata = 'true' }).access_token

$userSecure = Get-VaultSecret -Name 'join-user' -Token $token
$userName = [System.Net.NetworkCredential]::new('', $userSecure).Password
$joinCred = [System.Management.Automation.PSCredential]::new($userName, (Get-VaultSecret -Name 'join-password' -Token $token))
$dsrm = Get-VaultSecret -Name 'dsrm-password' -Token $token
Remove-Variable token

if (-not (Resolve-DnsName -Name "_ldap._tcp.$SiteName._sites.dc._msdcs.$DomainName" -Type SRV -ErrorAction SilentlyContinue) -and
    -not (Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$DomainName" -Type SRV -ErrorAction SilentlyContinue)) {
    throw "Cannot locate a DC of $DomainName - check the VNet DNS servers (10.0.100.10) and the peering."
}

$raw = Get-Disk | Where-Object PartitionStyle -EQ 'RAW'
if ($raw -and $PSCmdlet.ShouldProcess("Disk $($raw.Number)", 'Initialize as F: (ADDS)')) {
    $null = $raw | Initialize-Disk -PartitionStyle GPT -PassThru | New-Partition -DriveLetter F -UseMaximumSize |
        Format-Volume -FileSystem NTFS -NewFileSystemLabel ADDS -Confirm:$false
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Promote as DC of $DomainName in site $SiteName and restart")) {
    $null = Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
    Install-ADDSDomainController -DomainName $DomainName -SiteName $SiteName -InstallDns -NoGlobalCatalog:$false `
        -DatabasePath 'F:\NTDS' -LogPath 'F:\NTDS' -SysvolPath 'F:\SYSVOL' `
        -Credential $joinCred -SafeModeAdministratorPassword $dsrm -Force
}
