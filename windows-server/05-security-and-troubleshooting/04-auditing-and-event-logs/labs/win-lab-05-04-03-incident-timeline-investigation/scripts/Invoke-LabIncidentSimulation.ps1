<#
.SYNOPSIS
    Instructor script: replays a small, harmless intrusion so learners can reconstruct it from events.

.DESCRIPTION
    Stages (each can be skipped):
      1. BruteForce   - -Attempts failed authentications against DC01 for each account in -TargetUser
                        (random wrong passwords, generated and discarded) -> 4625/4771, maybe 4740.
      2. Account      - creates the user svc-update (password typed at a secure prompt) and adds it
                        to Domain Admins -> 4720, 4722, 4738, 4728.
      3. Persistence  - registers the scheduled task \Microsoft\Windows\UpdateCheck on SRV01 running a
                        CPU-burning PowerShell loop as SYSTEM ("coin miner") -> 4698, 4688, 4104.
      4. ClearLog     - clears the Security log on SRV01 -> 1102 (forwarded copies survive on WEC01).
    Nothing malicious is downloaded or executed. Run only in the isolated lab after checkpoints.
    Supports -WhatIf and -Confirm.

.PARAMETER TargetUser
    Accounts to "spray". Default: alice, bob, adm0-alice.

.PARAMETER Attempts
    Failed attempts per account. Default: 6.

.PARAMETER Stage
    Stages to run. Default: all four.

.EXAMPLE
    .\Invoke-LabIncidentSimulation.ps1 -WhatIf

.EXAMPLE
    .\Invoke-LabIncidentSimulation.ps1 -Stage BruteForce, Account

.NOTES
    Lab: win-lab-05-04-03-incident-timeline-investigation. Run on CL01 (stage 1) or DC01 as Domain Admin
    with PowerShell remoting to SRV01. Requires the advanced audit policy of Lab 05-04 including
    "Audit Other Object Access Events" (4698) and process creation with command line (4688).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$TargetUser = @('alice', 'bob', 'adm0-alice'),

    [Parameter()]
    [ValidateRange(1, 50)]
    [int]$Attempts = 6,

    [Parameter()]
    [ValidateSet('BruteForce', 'Account', 'Persistence', 'ClearLog')]
    [string[]]$Stage = @('BruteForce', 'Account', 'Persistence', 'ClearLog'),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$DomainController = 'dc01.corp.example.com',

    # Member server used for the persistence and log-clearing stages.
    [ValidateNotNullOrEmpty()]
    [string]$ServerName = 'SRV01'
)

Add-Type -AssemblyName System.DirectoryServices.AccountManagement
try {
    if ($Stage -contains 'BruteForce' -and $PSCmdlet.ShouldProcess(($TargetUser -join ', '), "$Attempts failed logons each against $DomainController")) {
        $context = New-Object -TypeName System.DirectoryServices.AccountManagement.PrincipalContext -ArgumentList 'Domain', $DomainController
        foreach ($user in $TargetUser) {
            for ($i = 1; $i -le $Attempts; $i++) {
                $wrong = [guid]::NewGuid().ToString('N')
                $null = $context.ValidateCredentials($user, $wrong)
                Start-Sleep -Milliseconds 500
            }
        }
        $context.Dispose()
    }

    if ($Stage -contains 'Account' -and $PSCmdlet.ShouldProcess('svc-update', 'Create user and add to Domain Admins')) {
        Import-Module -Name ActiveDirectory -ErrorAction Stop
        New-ADUser -Name 'svc-update' -Description 'Windows update helper' -Enabled $true `
            -AccountPassword (Read-Host -AsSecureString -Prompt 'Password for svc-update') -ErrorAction Stop
        Add-ADGroupMember -Identity 'Domain Admins' -Members 'svc-update' -ErrorAction Stop
    }

    if ($Stage -contains 'Persistence' -and $PSCmdlet.ShouldProcess('SRV01', 'Register CPU-burning scheduled task UpdateCheck')) {
        Invoke-Command -ComputerName $ServerName -ErrorAction Stop -ScriptBlock {
            $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
                -Argument '-NoProfile -WindowStyle Hidden -Command "$x=0; while ($true) { $x = ($x + 1) % 1000003 }"'
            $trigger = New-ScheduledTaskTrigger -AtStartup
            $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
            Register-ScheduledTask -TaskName 'UpdateCheck' -TaskPath '\Microsoft\Windows\' -Action $action -Trigger $trigger `
                -Principal $principal -Force | Out-Null
            Start-ScheduledTask -TaskName 'UpdateCheck' -TaskPath '\Microsoft\Windows\'
        }
    }

    if ($Stage -contains 'ClearLog' -and $PSCmdlet.ShouldProcess('SRV01 Security log', 'Clear')) {
        Start-Sleep -Seconds 60   # give WEF time to forward the earlier events
        Invoke-Command -ComputerName $ServerName -ErrorAction Stop -ScriptBlock { & wevtutil.exe cl Security }
    }
    Write-Warning -Message ('Simulation finished at {0:s}. Note the time but do not tell the learners.' -f (Get-Date))
}
catch {
    Write-Error -Message "Simulation failed: $($_.Exception.Message)"
    exit 1
}
