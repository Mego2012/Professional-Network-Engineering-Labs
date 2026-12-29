<#
.SYNOPSIS
    Adds the perimeter subnet, its NSG and two VMs (AZ-RODC1, AZ-WEB1) to the environment of Lab 06-01-02.

.DESCRIPTION
    - Subnet snet-perimeter 10.50.3.0/24 in vnet-corp-azure with NSG nsg-perimeter:
        inbound HTTPS 443 from anywhere inside the VNet (stand-in for an application gateway),
        AD DS ports between the RODC (10.50.3.4) and the writable DCs (10.50.1.4, 10.0.100.10) in both directions.
    Azure's default NSG rules already allow traffic inside the VNet; the explicit allow rules document intent.
    - Outbound rule on nsg-perimeter that denies AZ-WEB1 (10.50.3.10) from reaching the writable DCs directly:
      the web tier may only use the RODC. This is what makes subnet-to-site mapping and PRP matter.
    - AZ-RODC1 10.50.3.4 (static on the NIC, no public IP, 16 GiB data disk with caching None)
    - AZ-WEB1 10.50.3.10 (static on the NIC, no public IP, NIC DNS server 10.50.3.4 = the RODC only)

.PARAMETER ResourceGroupName
    Resource group of Lab 06-01-02. Default rg-lab-azdc-hybrid.

.EXAMPLE
    .\Deploy-LabAzurePerimeter.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-01-03-azure-rodc-and-site-fault-hunt. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-azdc-hybrid'
)

$ErrorActionPreference = 'Stop'
$tags = @{ Lab = 'win-lab-06-01-03'; Environment = 'lab'; AutoDelete = 'true' }
$vnet = Get-AzVirtualNetwork -ResourceGroupName $ResourceGroupName -Name 'vnet-corp-azure'
$location = $vnet.Location
$writable = @('10.50.1.4', '10.0.100.10')
$adTcp = @('53', '88', '135', '389', '445', '464', '636', '3268-3269', '49152-65535')

if (-not $PSCmdlet.ShouldProcess('snet-perimeter', 'Create NSG, subnet and VMs AZ-RODC1, AZ-WEB1')) { return }

$rules = @(
    New-AzNetworkSecurityRuleConfig -Name 'Allow-HTTPS-VNet' -Priority 100 -Direction Inbound -Access Allow -Protocol Tcp `
        -SourceAddressPrefix VirtualNetwork -SourcePortRange '*' -DestinationAddressPrefix '10.50.3.10' -DestinationPortRange 443
    New-AzNetworkSecurityRuleConfig -Name 'Allow-AD-From-RWDC-TCP' -Priority 110 -Direction Inbound -Access Allow -Protocol Tcp `
        -SourceAddressPrefix $writable -SourcePortRange '*' -DestinationAddressPrefix '10.50.3.4' -DestinationPortRange $adTcp
    New-AzNetworkSecurityRuleConfig -Name 'Allow-AD-Web-To-RODC' -Priority 120 -Direction Inbound -Access Allow -Protocol '*' `
        -SourceAddressPrefix '10.50.3.10' -SourcePortRange '*' -DestinationAddressPrefix '10.50.3.4' -DestinationPortRange '*'
    New-AzNetworkSecurityRuleConfig -Name 'Deny-Web-To-RWDC' -Priority 100 -Direction Outbound -Access Deny -Protocol '*' `
        -SourceAddressPrefix '10.50.3.10' -SourcePortRange '*' -DestinationAddressPrefix $writable -DestinationPortRange '*'
    New-AzNetworkSecurityRuleConfig -Name 'Allow-RODC-To-RWDC-TCP' -Priority 110 -Direction Outbound -Access Allow -Protocol Tcp `
        -SourceAddressPrefix '10.50.3.4' -SourcePortRange '*' -DestinationAddressPrefix $writable -DestinationPortRange $adTcp
)
$nsg = New-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -Location $location -Name 'nsg-perimeter' -SecurityRules $rules -Tag $tags -Force
$null = Add-AzVirtualNetworkSubnetConfig -VirtualNetwork $vnet -Name 'snet-perimeter' -AddressPrefix '10.50.3.0/24' -NetworkSecurityGroup $nsg
$vnet = $vnet | Set-AzVirtualNetwork
$subnetId = ($vnet.Subnets | Where-Object Name -EQ 'snet-perimeter').Id

$cred = Get-Credential -Message 'Local administrator for AZ-RODC1 and AZ-WEB1'
$perimeterVms = @(
    @{ Name = 'AZ-RODC1'; Ip = '10.50.3.4'; DataDisk = $true; Dns = @() }
    # NIC-level DNS overrides the VNet list: the web tier may only talk to the RODC.
    @{ Name = 'AZ-WEB1'; Ip = '10.50.3.10'; DataDisk = $false; Dns = @('10.50.3.4') }
)
foreach ($v in $perimeterVms) {
    $nicArgs = @{ ResourceGroupName = $ResourceGroupName; Location = $location; Name = "$($v.Name)-nic"
        SubnetId = $subnetId; PrivateIpAddress = $v.Ip; Tag = $tags; Force = $true }
    if ($v.Dns.Count) { $nicArgs.DnsServer = $v.Dns }
    $nic = New-AzNetworkInterface @nicArgs
    $cfg = New-AzVMConfig -VMName $v.Name -VMSize 'Standard_B2s'
    $cfg = Set-AzVMOperatingSystem -VM $cfg -Windows -ComputerName $v.Name -Credential $cred -ProvisionVMAgent -EnableAutoUpdate
    $cfg = Set-AzVMSourceImage -VM $cfg -PublisherName 'MicrosoftWindowsServer' -Offer 'WindowsServer' -Skus '2025-datacenter-azure-edition' -Version 'latest'
    $cfg = Set-AzVMOSDisk -VM $cfg -Name "$($v.Name)-osdisk" -CreateOption FromImage -StorageAccountType StandardSSD_LRS
    $cfg = Add-AzVMNetworkInterface -VM $cfg -Id $nic.Id -Primary
    if ($v.DataDisk) {
        $cfg = Add-AzVMDataDisk -VM $cfg -Name "$($v.Name)-ntds" -Lun 0 -CreateOption Empty -DiskSizeInGB 16 -Caching None -StorageAccountType StandardSSD_LRS
    }
    $null = New-AzVM -ResourceGroupName $ResourceGroupName -Location $location -VM $cfg -Tag $tags
}
Get-AzEffectiveNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -NetworkInterfaceName 'AZ-WEB1-nic' |
    Select-Object -ExpandProperty EffectiveSecurityRules | Select-Object Name, Direction, Access, DestinationAddressPrefix
