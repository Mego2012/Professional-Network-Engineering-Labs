#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Validates and builds the two-node file server cluster for lab win-lab-04-05-failover-cluster-fs.

.DESCRIPTION
    1. Installs Failover-Clustering and FS-FileServer on every node.
    2. Runs Test-Cluster and stops if the report shows failed tests.
    3. Creates the cluster with the CNO in the given OU, ignoring storage subnets, without storage.
    4. Grants the CNO 'Create Computer objects' on the OU (so it can create the role's VCO).
    5. Adds the available disks: the smallest becomes the disk witness, the largest the data disk.
    6. Sets storage networks to role 0 and the management network to role 3.
    7. Creates the File Server for general use role and a continuously available, ABE share.

.PARAMETER Node
    Cluster nodes.

.PARAMETER ClusterName
    Cluster (CNO) name.

.PARAMETER ClusterIP
    Static IP of the cluster name.

.PARAMETER RoleName
    Client access point of the file server role.

.PARAMETER RoleIP
    Static IP of the role.

.PARAMETER ClusterOU
    OU for the CNO and VCO.

.PARAMETER StorageSubnet
    Subnets excluded from cluster use (iSCSI).

.PARAMETER SharePath
    Folder on the clustered data disk to share.

.EXAMPLE
    .\New-LabFileCluster.ps1 -Node SRV-CLN01,SRV-CLN02 -ClusterName CLU01 -ClusterIP 10.0.100.70 -RoleName FS-CLU01 -RoleIP 10.0.100.75 -ClusterOU 'OU=Clusters,DC=corp,DC=example,DC=com' -WhatIf

.NOTES
    Lab: win-lab-04-05-failover-cluster-fs. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateCount(2, 8)][string[]]$Node,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$ClusterName,
    [Parameter(Mandatory)][ipaddress]$ClusterIP,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$RoleName,
    [Parameter(Mandatory)][ipaddress]$RoleIP,
    [Parameter(Mandatory)][ValidatePattern('^OU=.+,DC=.+$')][string]$ClusterOU,
    [string[]]$StorageSubnet = @('10.0.110.0/24', '10.0.111.0/24'),
    [ValidatePattern('^[A-Za-z]:\\')][string]$SharePath = 'F:\Shared'
)

$ErrorActionPreference = 'Stop'

# 1. Features
if ($PSCmdlet.ShouldProcess(($Node -join ', '), 'Install Failover-Clustering and FS-FileServer')) {
    Invoke-Command -ComputerName $Node -ScriptBlock {
        Install-WindowsFeature -Name Failover-Clustering, FS-FileServer -IncludeManagementTools | Out-Null
    }
}
Import-Module FailoverClusters

if (-not (Get-Cluster -Name $ClusterName -ErrorAction SilentlyContinue)) {
    # 2. Validation
    if ($PSCmdlet.ShouldProcess(($Node -join ', '), 'Run cluster validation')) {
        New-Item -Path 'C:\Reports' -ItemType Directory -Force | Out-Null
        $report = Test-Cluster -Node $Node -Include 'Inventory', 'Network', 'System Configuration', 'Storage' `
            -ReportName "C:\Reports\Validate-$ClusterName"
        # Heuristic: the HTML report marks failed tests with the word 'Failed'
        if ((Get-Content -Path $report.FullName -Raw) -match '>\s*Failed\s*<') {
            throw "Validation reported failed tests - review $($report.FullName) before continuing."
        }
    }

    # 3. Cluster
    if ($PSCmdlet.ShouldProcess($ClusterName, "Create cluster $ClusterIP in $ClusterOU")) {
        New-Cluster -Name "CN=$ClusterName,$ClusterOU" -Node $Node -StaticAddress $ClusterIP.IPAddressToString `
            -NoStorage -IgnoreNetwork $StorageSubnet | Out-Null
    }
}

# 4. CNO may create the VCO
if ($PSCmdlet.ShouldProcess($ClusterOU, "Grant $ClusterName`$ Create Computer objects")) {
    $netbios = (Get-ADDomain).NetBIOSName
    & dsacls.exe $ClusterOU /G "$netbios\$ClusterName`$:CC;computer" | Out-Null
}

# 5. Disks
$available = Get-ClusterAvailableDisk -Cluster $ClusterName -ErrorAction SilentlyContinue | Sort-Object -Property Size
$witnessRes = $null; $dataRes = $null
if (@($available).Count -ge 2 -and $PSCmdlet.ShouldProcess($ClusterName, 'Add clustered disks (smallest = witness)')) {
    $witnessRes = $available[0] | Add-ClusterDisk
    $dataRes = $available[-1] | Add-ClusterDisk
}
elseif (@($available).Count -lt 2) {
    Write-Warning 'Fewer than two available disks; assuming they were added on a previous run.'
}

# 6. Networks
if ($PSCmdlet.ShouldProcess($ClusterName, 'Set cluster network roles')) {
    foreach ($net in Get-ClusterNetwork -Cluster $ClusterName) {
        # Prefix length from the dotted mask (AddressMask), e.g. 255.255.255.0 -> 24
        $bits = ($net.AddressMask.Split('.') | ForEach-Object { [Convert]::ToString([int]$_, 2) }) -join ''
        $cidr = '{0}/{1}' -f $net.Address, ($bits.ToCharArray() | Where-Object { $_ -eq '1' }).Count
        $net.Role = if ($StorageSubnet -contains $cidr) { 0 } else { 3 }
    }
}

# Quorum
if ($witnessRes -and $PSCmdlet.ShouldProcess($witnessRes.Name, 'Configure disk witness')) {
    Set-ClusterQuorum -Cluster $ClusterName -DiskWitness $witnessRes.Name | Out-Null
}

# 7. File server role and share
if (-not (Get-ClusterGroup -Cluster $ClusterName -Name $RoleName -ErrorAction SilentlyContinue)) {
    if ($dataRes -and $PSCmdlet.ShouldProcess($RoleName, "Create File Server role on $($dataRes.Name) ($RoleIP)")) {
        Add-ClusterFileServerRole -Cluster $ClusterName -Name $RoleName -Storage $dataRes.Name `
            -StaticAddress $RoleIP.IPAddressToString | Out-Null
    }
}
$owner = (Get-ClusterGroup -Cluster $ClusterName -Name $RoleName -ErrorAction SilentlyContinue).OwnerNode.Name
if ($owner -and $PSCmdlet.ShouldProcess("$RoleName\Shared", "Create continuously available share at $SharePath")) {
    Invoke-Command -ComputerName $owner -ScriptBlock {
        param($path, $scope)
        New-Item -Path $path -ItemType Directory -Force | Out-Null
        if (-not (Get-SmbShare -Name 'Shared' -ScopeName $scope -ErrorAction SilentlyContinue)) {
            New-SmbShare -Name 'Shared' -Path $path -ScopeName $scope -ContinuouslyAvailable $true `
                -FullAccess 'NT AUTHORITY\Authenticated Users' -FolderEnumerationMode AccessBased | Out-Null
        }
    } -ArgumentList $SharePath, $RoleName
}

Get-ClusterNode -Cluster $ClusterName -ErrorAction SilentlyContinue | Format-Table Name, State, NodeWeight, DynamicWeight -AutoSize
Get-ClusterQuorum -Cluster $ClusterName -ErrorAction SilentlyContinue | Format-List
Get-ClusterGroup -Cluster $ClusterName -ErrorAction SilentlyContinue | Format-Table Name, OwnerNode, State -AutoSize
