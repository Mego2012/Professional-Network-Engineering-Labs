<#
.SYNOPSIS
    Deploys the simulated hybrid environment of lab win-lab-06-01-02: two peered VNets, three VMs, a Key Vault and
    a managed identity that lets AZ-DC1 read its promotion secrets.

.DESCRIPTION
    - vnet-hq-sim 10.0.0.0/16 (snet-hq 10.0.100.0/24) with DC01 10.0.100.10 - the "on-premises" datacenter
    - vnet-corp-azure 10.50.0.0/16 (snet-identity 10.50.1.0/24, snet-apps 10.50.2.0/24) with AZ-DC1 and AZ-APP1
    - VNet peering in both directions (stands in for site-to-site VPN or ExpressRoute)
    - Key Vault (RBAC authorization) with secrets 'dsrm-password', 'join-user' and 'join-password', entered with
      Read-Host -AsSecureString / Get-Credential - never typed into the script
    - System-assigned managed identity on AZ-DC1 with the role 'Key Vault Secrets User' on that vault only
    All VMs: static private IP on the NIC, no public IP. AZ-DC1 gets a 16 GiB data disk with caching None.

.PARAMETER ResourceGroupName
    Resource group. Default rg-lab-azdc-hybrid. Cleanup deletes it (and purges the vault).

.PARAMETER Location
    Azure region. Default westeurope.

.PARAMETER VaultName
    Globally unique Key Vault name. Default kv-lab-azdc-<5 random characters>.

.EXAMPLE
    Connect-AzAccount; .\Deploy-LabHybridSim.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-01-02-hq-to-azure-dc-extension. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-azdc-hybrid',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope',

    [ValidatePattern('^[a-zA-Z][a-zA-Z0-9-]{2,23}$')]
    [string]$VaultName = ('kv-lab-azdc-' + -join ((97..122) | Get-Random -Count 5 | ForEach-Object { [char]$_ }))
)

$ErrorActionPreference = 'Stop'
$tags = @{ Lab = 'win-lab-06-01-02'; Environment = 'lab'; AutoDelete = 'true' }
if (-not (Get-AzContext)) { throw 'Run Connect-AzAccount first.' }

if (-not $PSCmdlet.ShouldProcess($ResourceGroupName, "Deploy VNets, peering, vault $VaultName and three VMs")) { return }

$null = New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $tags -Force

$hq = New-AzVirtualNetwork -ResourceGroupName $ResourceGroupName -Location $Location -Name 'vnet-hq-sim' -AddressPrefix '10.0.0.0/16' `
    -Subnet (New-AzVirtualNetworkSubnetConfig -Name 'snet-hq' -AddressPrefix '10.0.100.0/24') -Tag $tags -Force
$az = New-AzVirtualNetwork -ResourceGroupName $ResourceGroupName -Location $Location -Name 'vnet-corp-azure' -AddressPrefix '10.50.0.0/16' `
    -Subnet (New-AzVirtualNetworkSubnetConfig -Name 'snet-identity' -AddressPrefix '10.50.1.0/24'),
            (New-AzVirtualNetworkSubnetConfig -Name 'snet-apps' -AddressPrefix '10.50.2.0/24') -Tag $tags -Force

# Both VNets resolve through DC01 until AZ-DC1 is promoted (Task 6 reorders this).
foreach ($v in $hq, $az) {
    $v.DhcpOptions = New-Object Microsoft.Azure.Commands.Network.Models.PSDhcpOptions
    $v.DhcpOptions.DnsServers = [System.Collections.Generic.List[string]]@('10.0.100.10')
    $null = $v | Set-AzVirtualNetwork
}
$null = Add-AzVirtualNetworkPeering -Name 'hq-to-azure' -VirtualNetwork $hq -RemoteVirtualNetworkId $az.Id -AllowForwardedTraffic
$null = Add-AzVirtualNetworkPeering -Name 'azure-to-hq' -VirtualNetwork $az -RemoteVirtualNetworkId $hq.Id -AllowForwardedTraffic

$cred = Get-Credential -Message 'Local administrator for the three VMs (DC01 promotion turns it into CORP\Administrator)'
$hq = Get-AzVirtualNetwork -ResourceGroupName $ResourceGroupName -Name 'vnet-hq-sim'
$az = Get-AzVirtualNetwork -ResourceGroupName $ResourceGroupName -Name 'vnet-corp-azure'

$vms = @(
    @{ Name = 'DC01'; SubnetId = $hq.Subnets[0].Id; Ip = '10.0.100.10'; DataDisk = $true; Identity = $false }
    @{ Name = 'AZ-DC1'; SubnetId = ($az.Subnets | Where-Object Name -EQ 'snet-identity').Id; Ip = '10.50.1.4'; DataDisk = $true; Identity = $true }
    @{ Name = 'AZ-APP1'; SubnetId = ($az.Subnets | Where-Object Name -EQ 'snet-apps').Id; Ip = '10.50.2.4'; DataDisk = $false; Identity = $false }
)
foreach ($v in $vms) {
    $nic = New-AzNetworkInterface -ResourceGroupName $ResourceGroupName -Location $Location -Name "$($v.Name)-nic" `
        -SubnetId $v.SubnetId -PrivateIpAddress $v.Ip -Tag $tags -Force
    $vmArgs = @{ VMName = $v.Name; VMSize = 'Standard_B2s' }
    if ($v.Identity) { $vmArgs.IdentityType = 'SystemAssigned' }
    $cfg = New-AzVMConfig @vmArgs
    $cfg = Set-AzVMOperatingSystem -VM $cfg -Windows -ComputerName $v.Name -Credential $cred -ProvisionVMAgent -EnableAutoUpdate
    $cfg = Set-AzVMSourceImage -VM $cfg -PublisherName 'MicrosoftWindowsServer' -Offer 'WindowsServer' -Skus '2025-datacenter-azure-edition' -Version 'latest'
    $cfg = Set-AzVMOSDisk -VM $cfg -Name "$($v.Name)-osdisk" -CreateOption FromImage -StorageAccountType StandardSSD_LRS
    $cfg = Add-AzVMNetworkInterface -VM $cfg -Id $nic.Id -Primary
    if ($v.DataDisk) {
        $cfg = Add-AzVMDataDisk -VM $cfg -Name "$($v.Name)-ntds" -Lun 0 -CreateOption Empty -DiskSizeInGB 16 -Caching None -StorageAccountType StandardSSD_LRS
    }
    $null = New-AzVM -ResourceGroupName $ResourceGroupName -Location $Location -VM $cfg -Tag $tags
}

# Key Vault with Azure RBAC; the signed-in admin needs 'Key Vault Secrets Officer' to write the secrets.
$kv = New-AzKeyVault -ResourceGroupName $ResourceGroupName -VaultName $VaultName -Location $Location -EnableRbacAuthorization -Tag $tags
$me = (Get-AzContext).Account.Id
$null = New-AzRoleAssignment -SignInName $me -RoleDefinitionName 'Key Vault Secrets Officer' -Scope $kv.ResourceId
Start-Sleep -Seconds 60   # RBAC propagation

$join = Get-Credential -Message 'Domain account that may promote DCs (e.g. CORP\Administrator after DC01 is promoted)'
# The user name is not secret, but keeping it next to the password lets the script read one consistent pair.
$null = Set-AzKeyVaultSecret -VaultName $VaultName -Name 'join-user' -SecretValue (ConvertTo-SecureString -String $join.UserName -AsPlainText -Force)
$null = Set-AzKeyVaultSecret -VaultName $VaultName -Name 'join-password' -SecretValue $join.Password
$null = Set-AzKeyVaultSecret -VaultName $VaultName -Name 'dsrm-password' -SecretValue (Read-Host -AsSecureString 'DSRM password for AZ-DC1')

$principal = (Get-AzVM -ResourceGroupName $ResourceGroupName -Name 'AZ-DC1').Identity.PrincipalId
$null = New-AzRoleAssignment -ObjectId $principal -RoleDefinitionName 'Key Vault Secrets User' -Scope $kv.ResourceId

[pscustomobject]@{ ResourceGroup = $ResourceGroupName; Vault = $VaultName; AzDc1Identity = $principal }
