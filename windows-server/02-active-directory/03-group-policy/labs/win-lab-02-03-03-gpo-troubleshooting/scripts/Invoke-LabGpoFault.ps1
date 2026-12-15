<#
.SYNOPSIS
    Injects the five Group Policy faults of lab win-lab-02-03-03-gpo-troubleshooting (instructor script).

.DESCRIPTION
    Run on DC01 as a Domain Admin. Faults:
      A  DFSR (SYSVOL replication) stopped and disabled on DC02, then CORP-C-Win11-Workstations edited on DC01
         -> GPC version replicates through AD, GPT (SYSVOL) on DC02 stays old
      B  WMI filter 'Windows 11 workstations' changed to Version LIKE "11.%" (Windows 11 reports 10.0.x)
      C  CORP-U-Finance-Desktop: user settings disabled (GpoStatus UserSettingsDisabled)
      D  New GPO CORP-C-Workstation-Tuning linked to OU=Workstations with loopback mode Replace
      E  Same GPO: slow link detection threshold 100000 kbps (every link is 'slow')
    Each fault honours -WhatIf.

.PARAMETER Fault
    A, B, C, D or E.

.EXAMPLE
    'A','B','C','D','E' | ForEach-Object { .\Invoke-LabGpoFault.ps1 -Fault $_ -WhatIf }

.NOTES
    Lab: win-lab-02-03-03-gpo-troubleshooting. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('A', 'B', 'C', 'D', 'E')]
    [string]$Fault,

    # Second domain controller whose DFSR service fault A stops.
    [ValidateNotNullOrEmpty()]
    [string]$ReplicaDC = 'dc02.corp.example.com'
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy, ActiveDirectory
$wks = 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com'
$sys = 'HKLM\Software\Policies\Microsoft\Windows\System'

switch ($Fault) {
    'A' {
        if ($PSCmdlet.ShouldProcess('DC02', 'Stop and disable DFSR; edit CORP-C-Win11-Workstations on DC01')) {
            Invoke-Command -ComputerName $ReplicaDC -ScriptBlock { Stop-Service DFSR -Force; Set-Service DFSR -StartupType Disabled }
            Set-GPRegistryValue -Name CORP-C-Win11-Workstations -Key 'HKLM\Software\Corp' -ValueName BuildTag -Type String -Value 'v2-after-fault' -Server dc01.corp.example.com | Out-Null
        }
    }
    'B' {
        $f = Get-ADObject -SearchBase "CN=SOM,CN=WMIPolicy,CN=System,$((Get-ADDomain).DistinguishedName)" `
            -LDAPFilter '(msWMI-Name=Windows 11 workstations)' -Properties 'msWMI-Parm2'
        if ($f -and $PSCmdlet.ShouldProcess($f.DistinguishedName, 'Rewrite WMI query to Version LIKE "11.%"')) {
            $q = 'SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "11.%" AND ProductType = "1"'
            $parm2 = '1;3;10;{0};WQL;root\CIMv2;{1};' -f $q.Length, $q
            Set-ADObject -Identity $f -Replace @{ 'msWMI-Parm2' = $parm2 }
        }
    }
    'C' {
        if ($PSCmdlet.ShouldProcess('CORP-U-Finance-Desktop', 'Disable user settings')) {
            (Get-GPO -Name CORP-U-Finance-Desktop).GpoStatus = 'UserSettingsDisabled'
        }
    }
    'D' {
        if ($PSCmdlet.ShouldProcess('CORP-C-Workstation-Tuning', "Create, link to $wks, loopback Replace")) {
            if (-not (Get-GPO -Name CORP-C-Workstation-Tuning -ErrorAction SilentlyContinue)) {
                New-GPO -Name CORP-C-Workstation-Tuning -Comment 'Performance tuning (contains a hidden problem)' | Out-Null
                New-GPLink -Name CORP-C-Workstation-Tuning -Target $wks | Out-Null
            }
            Set-GPRegistryValue -Name CORP-C-Workstation-Tuning -Key $sys -ValueName UserPolicyMode -Type DWord -Value 1 | Out-Null
        }
    }
    'E' {
        if ($PSCmdlet.ShouldProcess('CORP-C-Workstation-Tuning', 'Slow link threshold 100000 kbps')) {
            Set-GPRegistryValue -Name CORP-C-Workstation-Tuning -Key $sys -ValueName GroupPolicyMinTransferRate -Type DWord -Value 100000 | Out-Null
        }
    }
}
