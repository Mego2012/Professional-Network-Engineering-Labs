#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DFSN, ActiveDirectory
<#
.SYNOPSIS
    Creates AD sites/subnets and the domain-based DFS namespace for lab win-lab-04-02.

.DESCRIPTION
    - Creates AD site BR1, subnets for HQ and BR1, and a site link HQ-BR1.
    - Creates C:\DFSRoots\<Root> and the root share on every namespace server (remotely via CIM sessions).
    - Creates the DomainV2 namespace with ABE and adds the extra namespace servers as root targets.
    - Creates the folder with the first target as GlobalHigh, failback enabled, and adds the other targets.

.PARAMETER Domain
    DNS name of the domain.

.PARAMETER RootName
    Namespace root name. Default Files.

.PARAMETER NamespaceServer
    Namespace servers; the first creates the root.

.PARAMETER FolderName
    Namespace folder. Default Projects.

.PARAMETER FolderTarget
    UNC targets; the first is preferred (GlobalHigh).

.PARAMETER HqSiteName
    Existing AD site for HQ. Default Default-First-Site-Name.

.EXAMPLE
    .\New-LabDfsNamespace.ps1 -Domain corp.example.com -NamespaceServer DC01,SRV-FS02 -FolderTarget '\\SRV-FS01\Projects','\\SRV-FS02\Projects' -WhatIf

.NOTES
    Lab: win-lab-04-02-dfs-namespace-replication. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9.-]+$')][string]$Domain,
    [ValidatePattern('^[A-Za-z0-9-]+$')][string]$RootName = 'Files',
    [Parameter(Mandatory)][ValidateCount(1, 8)][string[]]$NamespaceServer,
    [ValidatePattern('^[A-Za-z0-9-]+$')][string]$FolderName = 'Projects',
    [Parameter(Mandatory)][ValidateCount(1, 8)][ValidatePattern('^\\\\[^\\]+\\[^\\]+$')][string[]]$FolderTarget,
    [string]$HqSiteName = 'Default-First-Site-Name'
)

$ErrorActionPreference = 'Stop'
$nsPath = "\\$Domain\$RootName"
$folderPath = "$nsPath\$FolderName"

# AD sites and subnets
if (-not (Get-ADReplicationSite -Filter "Name -eq 'BR1'") -and $PSCmdlet.ShouldProcess('BR1', 'Create AD site')) {
    New-ADReplicationSite -Name 'BR1'
}
$subnets = @{ '10.0.100.0/24' = $HqSiteName; '10.0.101.0/24' = 'BR1' }
foreach ($net in $subnets.Keys) {
    if (-not (Get-ADReplicationSubnet -Filter "Name -eq '$net'") -and $PSCmdlet.ShouldProcess($net, "Create subnet in $($subnets[$net])")) {
        New-ADReplicationSubnet -Name $net -Site $subnets[$net]
    }
}
if (-not (Get-ADReplicationSiteLink -Filter "Name -eq 'HQ-BR1'") -and $PSCmdlet.ShouldProcess('HQ-BR1', 'Create site link')) {
    New-ADReplicationSiteLink -Name 'HQ-BR1' -SitesIncluded $HqSiteName, 'BR1' -Cost 200 -ReplicationFrequencyInMinutes 15
}

# Root folder + share on each namespace server
foreach ($server in $NamespaceServer) {
    if ($PSCmdlet.ShouldProcess($server, "Create C:\DFSRoots\$RootName and share $RootName")) {
        $cim = New-CimSession -ComputerName $server
        try {
            Invoke-Command -ComputerName $server -ScriptBlock {
                param($r)
                New-Item -Path "C:\DFSRoots\$r" -ItemType Directory -Force | Out-Null
            } -ArgumentList $RootName
            if (-not (Get-SmbShare -CimSession $cim -Name $RootName -ErrorAction SilentlyContinue)) {
                New-SmbShare -CimSession $cim -Name $RootName -Path "C:\DFSRoots\$RootName" `
                    -ReadAccess 'NT AUTHORITY\Authenticated Users' -FullAccess 'BUILTIN\Administrators' | Out-Null
            }
        }
        finally { Remove-CimSession -CimSession $cim }
    }
}

# Namespace and root targets
if (-not (Get-DfsnRoot -Path $nsPath -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($nsPath, "Create DomainV2 namespace on $($NamespaceServer[0])")) {
        New-DfsnRoot -Path $nsPath -TargetPath "\\$($NamespaceServer[0])\$RootName" -Type DomainV2 `
            -EnableAccessBasedEnumeration $true | Out-Null
    }
}
foreach ($server in $NamespaceServer | Select-Object -Skip 1) {
    $target = "\\$server\$RootName"
    if (-not (Get-DfsnRootTarget -Path $nsPath -ErrorAction SilentlyContinue | Where-Object TargetPath -eq $target)) {
        if ($PSCmdlet.ShouldProcess($nsPath, "Add root target $target")) {
            New-DfsnRootTarget -Path $nsPath -TargetPath $target | Out-Null
        }
    }
}

# Folder and folder targets
foreach ($t in $FolderTarget) {
    if (-not (Test-Path -Path $t)) { Write-Warning "$t is not reachable yet - create the share first (New-LabDfsReplication.ps1)." }
}
if (-not (Get-DfsnFolder -Path $folderPath -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($folderPath, "Create folder with target $($FolderTarget[0])")) {
        New-DfsnFolder -Path $folderPath -TargetPath $FolderTarget[0] -EnableTargetFailback $true | Out-Null
    }
}
foreach ($t in $FolderTarget | Select-Object -Skip 1) {
    if (-not (Get-DfsnFolderTarget -Path $folderPath -ErrorAction SilentlyContinue | Where-Object TargetPath -eq $t)) {
        if ($PSCmdlet.ShouldProcess($folderPath, "Add folder target $t")) {
            New-DfsnFolderTarget -Path $folderPath -TargetPath $t | Out-Null
        }
    }
}
if ($PSCmdlet.ShouldProcess($FolderTarget[0], 'Set ReferralPriorityClass GlobalHigh')) {
    Set-DfsnFolderTarget -Path $folderPath -TargetPath $FolderTarget[0] -ReferralPriorityClass GlobalHigh | Out-Null
}

Get-DfsnFolderTarget -Path $folderPath -ErrorAction SilentlyContinue |
    Format-Table Path, TargetPath, State, ReferralPriorityClass -AutoSize
