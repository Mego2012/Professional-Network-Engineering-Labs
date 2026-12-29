#Requires -Modules Az.Accounts, Az.Compute, Az.KeyVault, Az.Resources
<#
.SYNOPSIS
    Read-only encryption report for an Azure VM (win-lab-06-05-09).
.DESCRIPTION
    Collects every fact needed to troubleshoot Azure VM disk encryption:
      - subscription feature registration Microsoft.Compute/EncryptionAtHost
      - VM size capability EncryptionAtHostSupported in the VM's region
      - VM SecurityProfile.EncryptionAtHost and power state
      - Azure Disk Encryption extension status and Get-AzVMDiskEncryptionStatus
      - Key Vault EnabledForDiskEncryption and region
      - managed disk encryption type (platform or customer-managed key)
    Changes nothing.
#>
[CmdletBinding()]
param(
    [string] $ResourceGroupName = 'rg-lab-06-05-09',
    [string] $VMName = 'vm-enc01',
    [string] $KeyVaultName
)
$ErrorActionPreference = 'Stop'
$vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName
$status = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName -Status
$feature = Get-AzProviderFeature -FeatureName EncryptionAtHost -ProviderNamespace Microsoft.Compute
$sku = Get-AzComputeResourceSku -Location $vm.Location |
    Where-Object { $_.ResourceType -eq 'virtualMachines' -and $_.Name -eq $vm.HardwareProfile.VmSize }
$eahCap = ($sku.Capabilities | Where-Object Name -eq 'EncryptionAtHostSupported').Value
$ade = Get-AzVMDiskEncryptionStatus -ResourceGroupName $ResourceGroupName -VMName $VMName
$ext = $vm.Extensions | Where-Object { $_.Publisher -eq 'Microsoft.Azure.Security' -and $_.VirtualMachineExtensionType -like 'AzureDiskEncryption*' }

$report = [ordered]@{
    VM                        = "$VMName ($($vm.HardwareProfile.VmSize), $($vm.Location))"
    PowerState                = ($status.Statuses | Where-Object Code -like 'PowerState/*').DisplayStatus
    FeatureEncryptionAtHost   = $feature.RegistrationState
    SizeSupportsEncryptAtHost = $eahCap
    VmEncryptionAtHost        = [bool]$vm.SecurityProfile.EncryptionAtHost
    AdeExtension              = if ($ext) { "$($ext.Name) $($ext.ProvisioningState)" } else { 'not installed' }
    AdeOsVolume               = $ade.OsVolumeEncrypted
    AdeDataVolumes            = $ade.DataVolumesEncrypted
}
foreach ($d in @($vm.StorageProfile.OsDisk.Name) + @($vm.StorageProfile.DataDisks.Name)) {
    $disk = Get-AzDisk -ResourceGroupName $ResourceGroupName -DiskName $d
    $report["Disk $d"] = "$($disk.Encryption.Type); ADE settings: $([bool]$disk.EncryptionSettingsCollection.Enabled)"
}
if ($KeyVaultName) {
    $kv = Get-AzKeyVault -VaultName $KeyVaultName
    $report['KeyVault'] = "$($kv.VaultName) in $($kv.Location); EnabledForDiskEncryption=$($kv.EnabledForDiskEncryption)"
}
[pscustomobject]$report
