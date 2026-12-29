<#
.SYNOPSIS
    Deploys the Azure side of lab win-lab-06-01-01: resource group, VNet, NSGs and two VMs without public IPs.

.DESCRIPTION
    Creates, in one tagged resource group:
      - VNet vnet-corp-azure 10.50.0.0/16 with snet-identity 10.50.1.0/24 and snet-apps 10.50.2.0/24
      - NSG nsg-identity: AD DS ports from the VNet only, everything else from the Internet denied (default rules)
      - AZ-DC1: NIC with STATIC private IP 10.50.1.4, no public IP, OS disk + 16 GiB data disk with host caching None
      - AZ-APP1: NIC with static private IP 10.50.2.4, no public IP
    The VNet DNS setting is left at "Azure-provided" on purpose: Task 5 of the lab changes it after promotion.
    The local administrator credential of the VMs is prompted with Get-Credential; nothing secret is stored.

.PARAMETER ResourceGroupName
    Resource group to create. Default rg-lab-azdc. Cleanup deletes this group.

.PARAMETER Location
    Azure region. Default westeurope. Use a region where Standard_B2s is available to you.

.PARAMETER VmSize
    VM size. Default Standard_B2s (2 vCPU, 4 GiB) - the smallest size that runs a DC comfortably.

.EXAMPLE
    Connect-AzAccount; .\Deploy-LabAzureDc.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-01-01-azure-dc-foundation. Validation status: static review - not executed.
    Cost drivers: two B2s VMs, two Standard SSD OS disks and one 16 GiB data disk. Deallocate between sessions.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-azdc',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope',

    [ValidateNotNullOrEmpty()]
    [string]$VmSize = 'Standard_B2s'
)

$ErrorActionPreference = 'Stop'
$tags = @{ Lab = 'win-lab-06-01-01'; Environment = 'lab'; AutoDelete = 'true' }

if (-not (Get-AzContext)) { throw 'Run Connect-AzAccount first (and Set-AzContext for the right subscription).' }

if ($PSCmdlet.ShouldProcess($ResourceGroupName, "Create resource group in $Location")) {
    $null = New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $tags -Force
}

# NSG for the identity subnet: allow AD DS traffic only from inside the VNet (VirtualNetwork service tag).
$adRules = @(
    @{ Name = 'Allow-AD-TCP'; Priority = 100; Protocol = 'Tcp'; Ports = @('53', '88', '135', '389', '445', '464', '636', '3268-3269', '49152-65535') }
    @{ Name = 'Allow-AD-UDP'; Priority = 110; Protocol = 'Udp'; Ports = @('53', '88', '123', '389', '464') }
)
$ruleObjects = foreach ($r in $adRules) {
    New-AzNetworkSecurityRuleConfig -Name $r.Name -Priority $r.Priority -Direction Inbound -Access Allow `
        -Protocol $r.Protocol -SourceAddressPrefix VirtualNetwork -SourcePortRange '*' `
        -DestinationAddressPrefix '*' -DestinationPortRange $r.Ports
}

if ($PSCmdlet.ShouldProcess('vnet-corp-azure', 'Create NSG, VNet and subnets')) {
    $nsg = New-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -Location $Location -Name 'nsg-identity' `
        -SecurityRules $ruleObjects -Tag $tags -Force
    $snId = New-AzVirtualNetworkSubnetConfig -Name 'snet-identity' -AddressPrefix '10.50.1.0/24' -NetworkSecurityGroup $nsg
    $snApp = New-AzVirtualNetworkSubnetConfig -Name 'snet-apps' -AddressPrefix '10.50.2.0/24'
    $vnet = New-AzVirtualNetwork -ResourceGroupName $ResourceGroupName -Location $Location -Name 'vnet-corp-azure' `
        -AddressPrefix '10.50.0.0/16' -Subnet $snId, $snApp -Tag $tags -Force
}

$cred = $null

$vms = @(
    @{ Name = 'AZ-DC1'; Subnet = 'snet-identity'; Ip = '10.50.1.4'; DataDisk = $true; Zone = '1' }
    @{ Name = 'AZ-APP1'; Subnet = 'snet-apps'; Ip = '10.50.2.4'; DataDisk = $false; Zone = '1' }
)

foreach ($v in $vms) {
    if (-not $PSCmdlet.ShouldProcess($v.Name, "Create VM $VmSize, static NIC IP $($v.Ip), no public IP")) { continue }
    if (-not $cred) {
        $cred = Get-Credential -Message 'Local administrator for AZ-DC1 and AZ-APP1 (becomes the forest admin on promotion)'
    }
    $subnetId = ($vnet.Subnets | Where-Object Name -EQ $v.Subnet).Id
    # Supplying -PrivateIpAddress makes the allocation method Static on the Azure NIC.
    $nic = New-AzNetworkInterface -ResourceGroupName $ResourceGroupName -Location $Location -Name "$($v.Name)-nic" `
        -SubnetId $subnetId -PrivateIpAddress $v.Ip -Tag $tags -Force

    $cfg = New-AzVMConfig -VMName $v.Name -VMSize $VmSize -Zone $v.Zone
    $cfg = Set-AzVMOperatingSystem -VM $cfg -Windows -ComputerName $v.Name -Credential $cred -ProvisionVMAgent -EnableAutoUpdate
    $cfg = Set-AzVMSourceImage -VM $cfg -PublisherName 'MicrosoftWindowsServer' -Offer 'WindowsServer' `
        -Skus '2025-datacenter-azure-edition' -Version 'latest'
    $cfg = Set-AzVMOSDisk -VM $cfg -Name "$($v.Name)-osdisk" -CreateOption FromImage -StorageAccountType StandardSSD_LRS
    $cfg = Add-AzVMNetworkInterface -VM $cfg -Id $nic.Id -Primary
    if ($v.DataDisk) {
        # AD DS database, logs and SYSVOL go here: host caching MUST be None.
        $cfg = Add-AzVMDataDisk -VM $cfg -Name "$($v.Name)-ntds" -Lun 0 -CreateOption Empty -DiskSizeInGB 16 `
            -Caching None -StorageAccountType StandardSSD_LRS
    }
    $cfg = Set-AzVMBootDiagnostic -VM $cfg -Enable
    $null = New-AzVM -ResourceGroupName $ResourceGroupName -Location $Location -VM $cfg -Tag $tags
}

Get-AzVM -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue |
    Select-Object Name, @{ n = 'Size'; e = { $_.HardwareProfile.VmSize } },
        @{ n = 'DataDiskCaching'; e = { ($_.StorageProfile.DataDisks | ForEach-Object Caching) -join ',' } }
