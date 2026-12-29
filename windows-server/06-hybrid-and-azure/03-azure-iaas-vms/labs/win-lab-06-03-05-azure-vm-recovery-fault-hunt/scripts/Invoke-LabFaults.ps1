#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Compute, Az.Network
<#
.SYNOPSIS
    Injects the fault-hunt faults into the healthy baseline of lab 06-03-05. Do not read before solving the lab.

.DESCRIPTION
    Faults are injected with Azure Resource Manager calls and with Run Command. Guest changes that would cut the
    Run Command channel are scheduled 2 minutes later with a one-time scheduled task, so the call returns cleanly.
    -Fault selects one fault (1-7) or All. The lab README's answer key describes each fault and its repair.

.EXAMPLE
    .\Invoke-LabFaults.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-06-03-05-azure-vm-recovery-fault-hunt. Lab-owned resources only. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ResourceGroupName = 'rg-lab-0603-05',
    [ValidateSet('1', '2', '3', '4', '5', '6', '7', 'All')][string]$Fault = 'All'
)

$ErrorActionPreference = 'Stop'
$rg = $ResourceGroupName
$vmFs = Get-AzVM -ResourceGroupName $rg -Name vm-fs01
$loc = $vmFs.Location
function Test-Selected([string]$n) { $Fault -eq 'All' -or $Fault -eq $n }

function Invoke-Delayed([string]$VMName, [string]$Name, [string]$Command) {
    # one-time SYSTEM task 2 minutes from now; Run Command returns before the change takes effect
    $at = (Get-Date).AddMinutes(2).ToString('HH:mm')
    $script = "schtasks /Create /TN $Name /SC ONCE /ST $at /RU SYSTEM /RL HIGHEST /F /TR " +
    "`"powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand $([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Command)))`""
    Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName $VMName -CommandId RunPowerShellScript -ScriptString $script | Out-Null
}

if ((Test-Selected '3') -and $PSCmdlet.ShouldProcess('vm-fs01', 'Fault 3')) {
    $c = 'Get-Disk | Where-Object PartitionStyle -eq RAW | Initialize-Disk -PartitionStyle GPT -PassThru | ' +
    'New-Partition -DriveLetter F -UseMaximumSize | Format-Volume -FileSystem NTFS -NewFileSystemLabel Shares -Confirm:$false | Out-Null; ' +
    'New-Item F:\Shares\Finance -ItemType Directory -Force | Out-Null; ' +
    '$n = (Get-Partition -DriveLetter F).DiskNumber; Set-StorageSetting -NewDiskPolicy OfflineAll; Set-Disk -Number $n -IsOffline $true'
    Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-fs01 -CommandId RunPowerShellScript -ScriptString $c | Out-Null
}
if ((Test-Selected '1') -and $PSCmdlet.ShouldProcess('vm-fs01', 'Fault 1')) {
    $c = '$a = (Get-NetAdapter | Where-Object Status -eq Up | Select-Object -First 1).Name; ' +
    'Remove-NetIPAddress -InterfaceAlias $a -AddressFamily IPv4 -Confirm:$false; Remove-NetRoute -InterfaceAlias $a -DestinationPrefix 0.0.0.0/0 -Confirm:$false -ErrorAction SilentlyContinue; ' +
    'New-NetIPAddress -InterfaceAlias $a -IPAddress 10.20.1.99 -PrefixLength 24 -DefaultGateway 10.20.1.1 | Out-Null; ' +
    'Set-DnsClientServerAddress -InterfaceAlias $a -ServerAddresses 10.20.1.5'
    Invoke-Delayed -VMName vm-fs01 -Name LabFault1 -Command $c
}
if ((Test-Selected '2') -and $PSCmdlet.ShouldProcess('vm-mgmt01', 'Fault 2')) {
    $c = 'New-NetFirewallRule -DisplayName "Corp hardening - block metadata" -Direction Outbound -RemoteAddress 168.63.129.16 -Action Block | Out-Null; ' +
    'Restart-Service WindowsAzureGuestAgent -Force'
    Invoke-Delayed -VMName vm-mgmt01 -Name LabFault2 -Command $c
}
if ((Test-Selected '4') -and $PSCmdlet.ShouldProcess('ticket', 'Fault 4 is a change request, see README')) {
    Write-Output 'Fault 4: ticket only (resize vm-fs01 to Standard_D2ds_v5).'
}
if ((Test-Selected '5') -and $PSCmdlet.ShouldProcess('nsg-vm-fs01', 'Fault 5')) {
    $nsg = Get-AzNetworkSecurityGroup -ResourceGroupName $rg -Name nsg-vm-fs01
    $nsg | Add-AzNetworkSecurityRuleConfig -Name Vendor-Support-RDP -Priority 110 -Direction Inbound -Access Allow -Protocol Tcp `
        -SourceAddressPrefix Internet -SourcePortRange * -DestinationAddressPrefix * -DestinationPortRange 3389 | Set-AzNetworkSecurityGroup | Out-Null
}
if ((Test-Selected '6') -and $PSCmdlet.ShouldProcess('vnet-lab', 'Fault 6')) {
    $vnet = Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-lab
    Add-AzVirtualNetworkSubnetConfig -VirtualNetwork $vnet -Name AzureBastionSubnet -AddressPrefix 10.20.250.0/27 | Set-AzVirtualNetwork | Out-Null
}
if ((Test-Selected '7') -and $PSCmdlet.ShouldProcess('datadisk-vm-fs01-01', 'Fault 7')) {
    $other = @('1', '2', '3') | Where-Object { $_ -ne $vmFs.Zones[0] } | Select-Object -First 1
    $cfg = New-AzDiskConfig -Location $loc -CreateOption Empty -DiskSizeGB 16 -SkuName StandardSSD_LRS -Zone $other -Tag @{ lab = 'win-lab-06-03-05' }
    New-AzDisk -ResourceGroupName $rg -DiskName datadisk-vm-fs01-01 -Disk $cfg | Out-Null
}
Write-Output "Fault injection '$Fault' submitted. Guest faults 1 and 2 take effect about 2 minutes from now."
