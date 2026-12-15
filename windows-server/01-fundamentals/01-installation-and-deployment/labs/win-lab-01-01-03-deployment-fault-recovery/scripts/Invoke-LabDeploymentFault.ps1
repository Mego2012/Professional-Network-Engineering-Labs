<#
.SYNOPSIS
    Injects one of the five deployment faults of lab win-lab-01-01-03 into the lab fleet (instructor script).

.DESCRIPTION
    Runs on the Hyper-V host (elevated). Faults B-D are applied inside the guests with PowerShell Direct
    (Invoke-Command -VMName), so they work even when the guest network is broken. Faults A and E create
    new VMs. Every fault first takes a checkpoint named 'before-fault-<letter>' so it can be undone.

      A  SRV05 = full copy of SRV03's disk, booted without sysprep (duplicate name, SID and IP)
      B  SRV02 : payload of Web-Ftp-Server removed from the component store (Uninstall-WindowsFeature -Remove)
      C  SRV03 : HTTPS WinRM listener bound to a self-signed certificate for the wrong name (SRV03-OLD)
      D  SRV04 : WinRM service stopped/disabled and the WinRM firewall group disabled
      E  SRV06 : new VM from the golden image with an invalid ComputerName in the answer file

.PARAMETER Fault
    Fault letter (A-E).

.PARAMETER Credential
    Local Administrator of the guests (used by PowerShell Direct).

.PARAMETER GoldenVhdPath
    Golden VHDX (fault E). Default C:\Lab\Golden\WS2025-Core-golden.vhdx

.PARAMETER VMRoot
    VM folder, default C:\Lab\VMs

.EXAMPLE
    .\Invoke-LabDeploymentFault.ps1 -Fault C -Credential (Get-Credential .\Administrator) -WhatIf

.NOTES
    Lab: win-lab-01-01-03-deployment-fault-recovery. Validation status: static review - not executed.
    Students should not read this script before attempting the diagnosis.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('A', 'B', 'C', 'D', 'E')]
    [string]$Fault,

    [Parameter(Mandatory)]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential,

    [ValidateNotNullOrEmpty()]
    [string]$GoldenVhdPath = 'C:\Lab\Golden\WS2025-Core-golden.vhdx',

    [ValidateNotNullOrEmpty()]
    [string]$VMRoot = 'C:\Lab\VMs',

    # Name of the VM that fault D builds with a broken answer file.
    [ValidateNotNullOrEmpty()]
    [string]$FaultVMName = 'SRV06'
)

$ErrorActionPreference = 'Stop'

function Save-LabCheckpoint {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$VMName, [string]$Letter)
    if ($PSCmdlet.ShouldProcess($VMName, "Checkpoint before-fault-$Letter")) {
        Checkpoint-VM -Name $VMName -SnapshotName "before-fault-$Letter"
    }
}

switch ($Fault) {
    'A' {
        $target = Join-Path -Path $VMRoot -ChildPath 'SRV05\SRV05.vhdx'
        if ($PSCmdlet.ShouldProcess('SRV05', 'Create full (merged) copy of SRV03 disk and boot it without sysprep')) {
            $null = New-Item -Path (Split-Path $target) -ItemType Directory -Force
            Convert-VHD -Path (Get-VMHardDiskDrive -VMName SRV03).Path -DestinationPath $target -VHDType Dynamic
            $vm = New-VM -Name SRV05 -Generation 2 -MemoryStartupBytes 2GB -VHDPath $target -SwitchName LAB-SW -Path $VMRoot
            Set-VMNetworkAdapter -VMName SRV05 -StaticMacAddress 00155D640025
            Start-VM -VM $vm
        }
    }
    'B' {
        Save-LabCheckpoint -VMName SRV02 -Letter B
        if ($PSCmdlet.ShouldProcess('SRV02', 'Uninstall-WindowsFeature Web-Ftp-Server -Remove (delete payload)')) {
            Invoke-Command -VMName SRV02 -Credential $Credential -ScriptBlock {
                Uninstall-WindowsFeature -Name Web-Ftp-Server -Remove | Out-Null
            }
        }
    }
    'C' {
        Save-LabCheckpoint -VMName SRV03 -Letter C
        if ($PSCmdlet.ShouldProcess('SRV03', 'Create HTTPS listener with certificate CN=SRV03-OLD')) {
            Invoke-Command -VMName SRV03 -Credential $Credential -ScriptBlock {
                $cert = New-SelfSignedCertificate -DnsName 'SRV03-OLD' -CertStoreLocation Cert:\LocalMachine\My
                Get-ChildItem -Path WSMan:\localhost\Listener | Where-Object { $_.Keys -contains 'Transport=HTTPS' } |
                    Remove-Item -Recurse -Force
                $null = New-Item -Path WSMan:\localhost\Listener -Transport HTTPS -Address * -CertificateThumbPrint $cert.Thumbprint -Force
                if (-not (Get-NetFirewallRule -Name 'LAB-WinRM-HTTPS' -ErrorAction SilentlyContinue)) {
                    $null = New-NetFirewallRule -Name 'LAB-WinRM-HTTPS' -DisplayName 'Lab WinRM HTTPS (5986)' -Direction Inbound -Protocol TCP -LocalPort 5986 -Action Allow
                }
            }
        }
    }
    'D' {
        Save-LabCheckpoint -VMName SRV04 -Letter D
        if ($PSCmdlet.ShouldProcess('SRV04', 'Disable WinRM service and WinRM firewall group')) {
            Invoke-Command -VMName SRV04 -Credential $Credential -ScriptBlock {
                Disable-NetFirewallRule -DisplayGroup 'Windows Remote Management'
                Set-Service -Name WinRM -StartupType Disabled
                Stop-Service -Name WinRM -Force
            }
        }
    }
    'E' {
        $tool = Join-Path -Path $PSScriptRoot -ChildPath '..\..\win-lab-01-01-02-golden-image-unattend\scripts'
        $xmlPath = Join-Path -Path $env:TEMP -ChildPath 'unattend-SRV06.xml'
        if ($PSCmdlet.ShouldProcess('SRV06', 'Create VM with an answer file whose ComputerName is invalid')) {
            $pw = Read-Host -Prompt 'Local Administrator password for SRV06 (lab only)' -AsSecureString
            & (Join-Path $tool 'New-LabUnattendFile.ps1') -ComputerName $FaultVMName -IPAddress 10.0.100.24 `
                -InterfaceIdentifier 00-15-5D-64-00-24 -AdministratorPassword $pw -Path $xmlPath | Out-Null
            # 'SRV06_UTILITY_NODE' is 18 characters and contains '_' - invalid for ComputerName.
            (Get-Content -Path $xmlPath -Raw).Replace('<ComputerName>SRV06</ComputerName>', '<ComputerName>SRV06_UTILITY_NODE</ComputerName>') |
                Set-Content -Path $xmlPath -Encoding UTF8
            & (Join-Path $tool 'New-LabVMFromGoldenImage.ps1') -VMName SRV06 -GoldenVhdPath $GoldenVhdPath `
                -UnattendPath $xmlPath -MacAddress 00155D640024 -VMRoot $VMRoot
            Remove-Item -Path $xmlPath -Force
        }
    }
}
