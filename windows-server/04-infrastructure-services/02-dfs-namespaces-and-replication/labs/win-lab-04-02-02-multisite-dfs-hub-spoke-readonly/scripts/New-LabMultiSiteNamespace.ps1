#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory, DFSN
<#
.SYNOPSIS
    AD sites and a site-costed, two-server domain namespace for lab 04-02-02 (run on DC01).

.DESCRIPTION
    1. Sites HQ (renamed from Default-First-Site-Name if needed), BR1, BR2 with subnets 10.0/10.1/10.2.100.0/24 and
       site links HQ-BR1 (cost 100) and HQ-BR2 (cost 200); no direct BR1-BR2 link.
    2. Root share Corp on DC01 and SRV-BR1-FS (created remotely with a CIM session).
    3. Domain-based namespace \\<domain>\Corp (Windows Server 2008 mode) with site costing and ABE, root targets on
       DC01 and SRV-BR1-FS.
    4. Folders Projects (targets SRV-FS01, SRV-BR1-FS) and Policies (targets SRV-FS01, SRV-BR1-FS, SRV-BR2-FS), target
       failback enabled. The target shares must exist (New-LabHubSpokeReplication.ps1 creates them).
    Honours -WhatIf.

.PARAMETER Domain
    DNS domain (default corp.example.com).

.EXAMPLE
    .\New-LabMultiSiteNamespace.ps1 -WhatIf

.NOTES
    Lab: win-lab-04-02-02-multisite-dfs-hub-spoke-readonly. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Domain = 'corp.example.com'
)

$ErrorActionPreference = 'Stop'

# 1. Sites ---------------------------------------------------------------------------------
if (-not (Get-ADReplicationSite -Filter "Name -eq 'HQ'")) {
    $default = Get-ADReplicationSite -Identity 'Default-First-Site-Name'
    if ($PSCmdlet.ShouldProcess('Default-First-Site-Name', 'Rename site to HQ')) { Rename-ADObject -Identity $default.DistinguishedName -NewName 'HQ' }
}
foreach ($s in 'BR1', 'BR2') {
    if (-not (Get-ADReplicationSite -Filter "Name -eq '$s'") -and $PSCmdlet.ShouldProcess($s, 'Create AD site')) { New-ADReplicationSite -Name $s }
}
$subnets = @{ '10.0.100.0/24' = 'HQ'; '10.1.100.0/24' = 'BR1'; '10.2.100.0/24' = 'BR2' }
foreach ($n in $subnets.Keys) {
    if (-not (Get-ADReplicationSubnet -Filter "Name -eq '$n'") -and $PSCmdlet.ShouldProcess($n, "Create subnet in $($subnets[$n])")) {
        New-ADReplicationSubnet -Name $n -Site $subnets[$n]
    }
}
foreach ($l in @(@('HQ-BR1', 'BR1', 100), @('HQ-BR2', 'BR2', 200))) {
    if (-not (Get-ADReplicationSiteLink -Filter "Name -eq '$($l[0])'") -and $PSCmdlet.ShouldProcess($l[0], "Create site link cost $($l[2])")) {
        New-ADReplicationSiteLink -Name $l[0] -SitesIncluded 'HQ', $l[1] -Cost $l[2] -ReplicationFrequencyInMinutes 15
    }
}

# 2. Root shares ---------------------------------------------------------------------------
foreach ($srv in 'DC01', 'SRV-BR1-FS') {
    if ($PSCmdlet.ShouldProcess("\\$srv\Corp", 'Create root folder and share')) {
        $cim = New-CimSession -ComputerName $srv
        Invoke-Command -ComputerName $srv -ScriptBlock { New-Item -Path 'C:\DFSRoots\Corp' -ItemType Directory -Force | Out-Null }
        if (-not (Get-SmbShare -CimSession $cim -Name 'Corp' -ErrorAction SilentlyContinue)) {
            New-SmbShare -CimSession $cim -Name 'Corp' -Path 'C:\DFSRoots\Corp' -ReadAccess 'Everyone' -FullAccess 'BUILTIN\Administrators' | Out-Null
        }
        Remove-CimSession $cim
    }
}

# 3. Namespace -----------------------------------------------------------------------------
$root = "\\$Domain\Corp"
if (-not (Get-DfsnRoot -Path $root -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($root, 'Create DomainV2 namespace')) {
    New-DfsnRoot -Path $root -TargetPath '\\DC01\Corp' -Type DomainV2 -EnableSiteCosting $true -EnableAccessBasedEnumeration $true | Out-Null
}
if (-not (Get-DfsnRootTarget -Path $root -ErrorAction SilentlyContinue | Where-Object TargetPath -like '\\SRV-BR1-FS*') -and
    $PSCmdlet.ShouldProcess($root, 'Add root target \\SRV-BR1-FS\Corp')) {
    New-DfsnRootTarget -Path $root -TargetPath '\\SRV-BR1-FS\Corp' | Out-Null
}

# 4. Folders -------------------------------------------------------------------------------
$folders = @{
    'Projects' = @('\\SRV-FS01\Projects', '\\SRV-BR1-FS\Projects')
    'Policies' = @('\\SRV-FS01\Policies', '\\SRV-BR1-FS\Policies', '\\SRV-BR2-FS\Policies')
}
foreach ($f in $folders.Keys) {
    $path = "$root\$f"
    $targets = $folders[$f]
    if (-not (Get-DfsnFolder -Path $path -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($path, "Create folder with $($targets[0])")) {
        New-DfsnFolder -Path $path -TargetPath $targets[0] -EnableTargetFailback $true | Out-Null
    }
    foreach ($t in $targets | Select-Object -Skip 1) {
        if (-not (Get-DfsnFolderTarget -Path $path -TargetPath $t -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($path, "Add target $t")) {
            New-DfsnFolderTarget -Path $path -TargetPath $t | Out-Null
        }
    }
}

Get-DfsnRoot -Path $root | Format-List Path, Type, State, Flags
Get-DfsnFolderTarget -Path "$root\Policies" | Format-Table Path, TargetPath, State, ReferralPriorityClass -AutoSize
