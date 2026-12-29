#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Read-only survey for lab 04-04-05: is this Hyper-V host able to do Discrete Device Assignment (DDA) and GPU
    partitioning (GPU-P), and which display / storage devices could be assigned?

.DESCRIPTION
    Reports host SR-IOV/IOMMU hints, candidate PCIe devices (display and NVMe/storage classes) with their location
    paths and memory ranges, devices already dismounted for DDA, partitionable GPUs and VMs that have devices or GPU
    partitions. It changes nothing. For a definitive per-device verdict also run Microsoft's SurveyDDA.ps1 (see the
    lab README).

.EXAMPLE
    .\Get-LabDeviceAssignmentReport.ps1 | Tee-Object -FilePath C:\Lab\dda-survey.txt

.NOTES
    Lab: win-lab-04-04-05-hyperv-dda-gpu-partitioning-basics. Static review only - not executed by the authors.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

'== Host'
$h = Get-VMHost
$os = Get-CimInstance Win32_OperatingSystem
[pscustomobject]@{
    Computer          = $env:COMPUTERNAME
    OS                = $os.Caption
    Build             = $os.BuildNumber
    IovSupport        = $h.IovSupport
    IovSupportReasons = ($h.IovSupportReasons -join '; ')
    IsVirtualMachine  = ((Get-CimInstance Win32_ComputerSystem).Model -match 'Virtual')
} | Format-List

'== Candidate devices (Display, SCSIAdapter/NVMe)'
$cands = Get-PnpDevice -PresentOnly | Where-Object { $_.Class -in 'Display', 'SCSIAdapter' -and $_.InstanceId -like 'PCI\*' }
foreach ($d in $cands) {
    $loc = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName DEVPKEY_Device_LocationPaths -ErrorAction SilentlyContinue).Data |
        Where-Object { $_ -like 'PCIROOT*' } | Select-Object -First 1
    $mem = Get-CimInstance -Query "ASSOCIATORS OF {Win32_PnPEntity.DeviceID='$($d.InstanceId.Replace('\','\\'))'} WHERE ResultClass = Win32_DeviceMemoryAddress" -ErrorAction SilentlyContinue
    $mmioMB = [math]::Round((($mem | ForEach-Object { [uint64]$_.EndingAddress - [uint64]$_.StartingAddress + 1 }) | Measure-Object -Sum).Sum / 1MB, 1)
    [pscustomobject]@{
        Class        = $d.Class
        Name         = $d.FriendlyName
        Status       = $d.Status
        LocationPath = $loc
        MmioMB       = $mmioMB
    }
}

'== Devices already dismounted from the host (available for DDA)'
Get-VMHostAssignableDevice -ErrorAction SilentlyContinue | Format-Table InstanceID, LocationPath -AutoSize

'== Partitionable GPUs (GPU-P)'
$pg = Get-Command Get-VMHostPartitionableGpu -ErrorAction SilentlyContinue
if ($pg) { Get-VMHostPartitionableGpu | Format-List Name, ValidPartitionCounts, PartitionCount } else { 'Get-VMHostPartitionableGpu not available on this OS' }

'== VMs with assigned devices or GPU partitions'
foreach ($vm in Get-VM) {
    $dda = Get-VMAssignableDevice -VMName $vm.Name -ErrorAction SilentlyContinue
    $gp = if ($pg) { Get-VMGpuPartitionAdapter -VMName $vm.Name -ErrorAction SilentlyContinue }
    [pscustomobject]@{
        VM                 = $vm.Name
        Version            = $vm.Version
        AutomaticStopAction = $vm.AutomaticStopAction
        LowMmioGB          = [math]::Round($vm.LowMemoryMappedIoSpace / 1GB, 2)
        HighMmioGB         = [math]::Round($vm.HighMemoryMappedIoSpace / 1GB, 2)
        DdaDevices         = @($dda).Count
        GpuPartitions      = @($gp).Count
    }
}
