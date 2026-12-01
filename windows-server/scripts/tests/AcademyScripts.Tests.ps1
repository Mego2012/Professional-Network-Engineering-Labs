<#
.SYNOPSIS
    Pester v5 tests for the academy script library.

.DESCRIPTION
    Tests the pure helpers in AcademyCommon.psm1 and the parameter validation metadata of the
    scripts. Nothing here contacts Active Directory, DNS, DHCP or remote computers: registry
    and clock access are replaced with Pester mocks, and scripts are inspected with Get-Command
    (which parses the param block without running the script). Runs on Windows PowerShell 5.1
    and PowerShell 7 on Windows, Linux or macOS.

.EXAMPLE
    Invoke-Pester -Path .\windows-server\scripts\tests -Output Detailed
#>

BeforeAll {
    Import-Module -Name (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'AcademyCommon.psm1') -Force
}

AfterAll {
    Remove-Module -Name AcademyCommon -ErrorAction SilentlyContinue
}

Describe 'Test-AcademySamAccountName' {
    It 'accepts <Name>' -TestCases @(
        @{ Name = 'jdoe' }
        @{ Name = 'a.smith' }
        @{ Name = 'svc-backup01' }
        @{ Name = '12345678901234567890' }
    ) {
        param($Name)
        Test-AcademySamAccountName -Name $Name | Should -BeTrue
    }

    It 'rejects <Name>' -TestCases @(
        @{ Name = '' }
        @{ Name = '123456789012345678901' }
        @{ Name = 'bad/user' }
        @{ Name = 'user@corp' }
        @{ Name = 'a*b' }
        @{ Name = '...' }
        @{ Name = 'trailingdot.' }
    ) {
        param($Name)
        Test-AcademySamAccountName -Name $Name | Should -BeFalse
    }
}

Describe 'Test-AcademyIPv4Address' {
    It 'validates dotted-quad addresses' {
        Test-AcademyIPv4Address -Address '10.0.100.10' | Should -BeTrue
        Test-AcademyIPv4Address -Address '192.0.2.53' | Should -BeTrue
        Test-AcademyIPv4Address -Address '10.0.100.256' | Should -BeFalse
        Test-AcademyIPv4Address -Address '10.0.100' | Should -BeFalse
        Test-AcademyIPv4Address -Address '2001:db8::1' | Should -BeFalse
    }
}

Describe 'Test-AcademyUserRecord' {
    It 'returns no problems for a valid row' {
        $row = [pscustomobject]@{ SamAccountName = 'asmith'; GivenName = 'Alex'; Surname = 'Smith'; Action = 'Present'; OU = 'OU=Sales,DC=corp,DC=example,DC=com' }
        @(Test-AcademyUserRecord -Record $row).Count | Should -Be 0
    }

    It 'reports missing fields, bad name, bad action and bad OU' {
        $row = [pscustomobject]@{ SamAccountName = 'bad/user'; GivenName = ''; Surname = 'X'; Action = 'Delete'; OU = 'Sales' }
        $problems = @(Test-AcademyUserRecord -Record $row)
        $problems | Should -Contain "Missing required field 'GivenName'"
        ($problems -join ' ') | Should -Match 'Invalid SamAccountName'
        ($problems -join ' ') | Should -Match 'Action must be Present or Disabled'
        ($problems -join ' ') | Should -Match 'OU must be a distinguished name'
    }

    It 'validates every row of the sample CSV except the deliberate bad one' {
        $csv = Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'sample-data/users.csv'
        $invalid = @(Import-Csv -Path $csv | Where-Object { @(Test-AcademyUserRecord -Record $_).Count -gt 0 })
        $invalid.Count | Should -Be 1
        $invalid[0].SamAccountName | Should -Be 'bad/user'
    }
}

Describe 'Get-AcademyUserAction' {
    It 'returns <Expected> for <Case>' -TestCases @(
        @{ Case = 'new present user'; Action = 'Present'; Existing = $null; Expected = 'Create' }
        @{ Case = 'new disabled user'; Action = 'Disabled'; Existing = $null; Expected = 'Skip' }
        @{ Case = 'enabled user to disable'; Action = 'Disabled'; Existing = @{ Enabled = $true; GivenName = 'Alex'; Surname = 'Smith' }; Expected = 'Disable' }
        @{ Case = 'already disabled'; Action = 'Disabled'; Existing = @{ Enabled = $false; GivenName = 'Alex'; Surname = 'Smith' }; Expected = 'NoChange' }
        @{ Case = 'identical user'; Action = 'Present'; Existing = @{ Enabled = $true; GivenName = 'Alex'; Surname = 'Smith'; Department = 'Sales'; Title = 'AM' }; Expected = 'NoChange' }
        @{ Case = 'changed department'; Action = 'Present'; Existing = @{ Enabled = $true; GivenName = 'Alex'; Surname = 'Smith'; Department = 'IT'; Title = 'AM' }; Expected = 'Update' }
        @{ Case = 'disabled user to re-enable'; Action = 'Present'; Existing = @{ Enabled = $false; GivenName = 'Alex'; Surname = 'Smith'; Department = 'Sales'; Title = 'AM' }; Expected = 'Update' }
    ) {
        param($Action, $Existing, $Expected)
        $row = [pscustomobject]@{ SamAccountName = 'asmith'; GivenName = 'Alex'; Surname = 'Smith'; Department = 'Sales'; Title = 'AM'; Action = $Action }
        $user = if ($Existing) { [pscustomobject]$Existing } else { $null }
        Get-AcademyUserAction -Record $row -ExistingUser $user | Should -Be $Expected
    }
}

Describe 'Get-AcademyGeneratedPassword and ConvertTo-AcademySecureString' {
    It 'generates the requested length with all four character classes' {
        $chars = Get-AcademyGeneratedPassword -Length 20
        $chars.Count | Should -Be 20
        $text = -join $chars
        $text | Should -MatchExactly '[A-Z]'
        $text | Should -MatchExactly '[a-z]'
        $text | Should -Match '[0-9]'
        $text | Should -Match '[!#%+\-=?@^_]'
        $text | Should -Not -MatchExactly '[0O1lI]'
    }

    It 'produces different passwords on successive calls' {
        (-join (Get-AcademyGeneratedPassword)) | Should -Not -Be (-join (Get-AcademyGeneratedPassword))
    }

    It 'rejects lengths below 12' {
        { Get-AcademyGeneratedPassword -Length 8 } | Should -Throw
    }

    It 'builds a read-only SecureString of the same length' {
        $secure = ConvertTo-AcademySecureString -Character ([char[]]'Abcdef12345!xyz')
        $secure | Should -BeOfType [securestring]
        $secure.Length | Should -Be 15
        $secure.IsReadOnly() | Should -BeTrue
    }
}

Describe 'Get-AcademyThresholdStatus' {
    It 'rates higher-is-worse values' {
        Get-AcademyThresholdStatus -Value 50 -Warning 80 -Critical 95 | Should -Be 'OK'
        Get-AcademyThresholdStatus -Value 80 -Warning 80 -Critical 95 | Should -Be 'Warning'
        Get-AcademyThresholdStatus -Value 99 -Warning 80 -Critical 95 | Should -Be 'Critical'
    }

    It 'rates lower-is-worse values' {
        Get-AcademyThresholdStatus -Value 40 -Warning 20 -Critical 10 -LowerIsWorse | Should -Be 'OK'
        Get-AcademyThresholdStatus -Value 15 -Warning 20 -Critical 10 -LowerIsWorse | Should -Be 'Warning'
        Get-AcademyThresholdStatus -Value 5 -Warning 20 -Critical 10 -LowerIsWorse | Should -Be 'Critical'
    }

    It 'throws on inverted thresholds' {
        { Get-AcademyThresholdStatus -Value 1 -Warning 90 -Critical 80 } | Should -Throw
    }
}

Describe 'Get-AcademyBackupAgeStatus (clock mocked)' {
    BeforeEach {
        Mock -CommandName Get-Date -ModuleName AcademyCommon -MockWith { [datetime]'2026-12-01T12:00:00' }
    }

    It 'is OK for a backup 10 hours old' {
        $r = Get-AcademyBackupAgeStatus -LastSuccess ([datetime]'2026-12-01T02:00:00') -WarningHours 26 -CriticalHours 50
        $r.Status | Should -Be 'OK'
        $r.AgeHours | Should -Be 10
    }

    It 'is Warning for a backup 30 hours old' {
        (Get-AcademyBackupAgeStatus -LastSuccess ([datetime]'2026-11-30T06:00:00') -WarningHours 26 -CriticalHours 50).Status | Should -Be 'Warning'
    }

    It 'is Critical when no backup exists' {
        (Get-AcademyBackupAgeStatus -LastSuccess $null -WarningHours 26 -CriticalHours 50).Status | Should -Be 'Critical'
    }
}

Describe 'Test-AcademyPendingReboot (registry mocked)' {
    It 'returns true when the CBS RebootPending key exists' {
        Mock -CommandName Test-Path -ModuleName AcademyCommon -MockWith { $Path -like '*Component Based Servicing*' }
        Mock -CommandName Get-ItemProperty -ModuleName AcademyCommon -MockWith { $null }
        Test-AcademyPendingReboot | Should -BeTrue
    }

    It 'returns true for pending file rename operations' {
        Mock -CommandName Test-Path -ModuleName AcademyCommon -MockWith { $false }
        Mock -CommandName Get-ItemProperty -ModuleName AcademyCommon -MockWith { [pscustomobject]@{ PendingFileRenameOperations = @('\??\C:\Temp\a.dll') } }
        Test-AcademyPendingReboot | Should -BeTrue
    }

    It 'returns false when nothing is pending' {
        Mock -CommandName Test-Path -ModuleName AcademyCommon -MockWith { $false }
        Mock -CommandName Get-ItemProperty -ModuleName AcademyCommon -MockWith { $null }
        Test-AcademyPendingReboot | Should -BeFalse
        Should -Invoke -CommandName Test-Path -ModuleName AcademyCommon -Times 2 -Exactly
    }
}

Describe 'Write-AcademyLog and ConvertTo-AcademyHtmlReport' {
    It 'appends CSV rows to the log file' {
        $log = Join-Path -Path $TestDrive -ChildPath 'logs/test.csv'
        Write-AcademyLog -Path $log -Message 'first' -Level Info -Target 'unit'
        Write-AcademyLog -Path $log -Message 'second' -Level Change -Target 'unit'
        $rows = @(Import-Csv -Path $log)
        $rows.Count | Should -Be 2
        $rows[1].Level | Should -Be 'Change'
    }

    It 'renders sections, encodes the title and colour-codes status cells' {
        $data = @([pscustomobject]@{ Name = 'DC01'; Status = 'Critical' })
        $html = ConvertTo-AcademyHtmlReport -Title 'Report <test>' -Section @(@{ Heading = 'Servers'; Data = $data }, @{ Heading = 'Empty'; Data = @() })
        $html | Should -Match '<h1>Report &lt;test&gt;</h1>'
        $html | Should -Match '<td class="critical">Critical</td>'
        $html | Should -Match 'No data.'
    }
}

Describe 'Import-AcademyConfiguration' {
    It 'loads the shipped DNS (.psd1) and DHCP (.json) configurations' {
        $root = Split-Path -Path $PSScriptRoot -Parent
        $dns = Import-AcademyConfiguration -Path (Join-Path -Path $root -ChildPath 'config/dns-config.psd1')
        $dhcp = Import-AcademyConfiguration -Path (Join-Path -Path $root -ChildPath 'config/dhcp-config.json')
        $dns.PrimaryZones[0].Name | Should -Be 'corp.example.com'
        @($dns.ARecords).Count | Should -BeGreaterThan 0
        $dhcp.Scopes[0].ScopeId | Should -Be '10.0.10.0'
        $dhcp.Failover.PartnerServer | Should -Be 'DC02'
    }

    It 'rejects unsupported extensions' {
        $file = Join-Path -Path $TestDrive -ChildPath 'config.txt'
        Set-Content -Path $file -Value 'x = 1'
        { Import-AcademyConfiguration -Path $file } | Should -Throw '*Unsupported*'
    }
}

Describe 'Script parameter validation (parsed, not executed)' {
    It '<Script> supports -WhatIf and has comment-based help with an example' -TestCases @(
        @{ Script = 'New-AcademyADUser.ps1' }
        @{ Script = 'Import-AcademyADUsersFromCsv.ps1' }
        @{ Script = 'Set-AcademyADGroupMembership.ps1' }
        @{ Script = 'Set-AcademyDnsConfiguration.ps1' }
        @{ Script = 'Set-AcademyDhcpConfiguration.ps1' }
        @{ Script = 'Get-AcademyServerHealth.ps1' }
        @{ Script = 'Test-AcademyBackupStatus.ps1' }
        @{ Script = 'Get-AcademyEventLogSummary.ps1' }
        @{ Script = 'New-AcademyInfrastructureReport.ps1' }
    ) {
        param($Script)
        $path = Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath $Script
        $cmd = Get-Command -Name $path
        $cmd.Parameters.Keys | Should -Contain 'WhatIf'
        $cmd.Parameters.Keys | Should -Contain 'Confirm'
        (Get-Content -Path $path -Raw) | Should -Match '\.EXAMPLE'
    }

    It 'New-AcademyADUser SamAccountName pattern accepts jdoe and rejects bad/user' {
        $cmd = Get-Command -Name (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'New-AcademyADUser.ps1')
        $attr = $cmd.Parameters['SamAccountName'].Attributes | Where-Object { $_ -is [System.Management.Automation.ValidatePatternAttribute] }
        'jdoe' | Should -Match $attr.RegexPattern
        'bad/user' | Should -Not -Match $attr.RegexPattern
        'thisnameiswaytoolongforsam' | Should -Not -Match $attr.RegexPattern
    }

    It 'New-AcademyADUser takes the initial password only as SecureString' {
        $cmd = Get-Command -Name (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'New-AcademyADUser.ps1')
        $cmd.Parameters['InitialPassword'].ParameterType | Should -Be ([securestring])
        $cmd.ParameterSets.Name | Should -Contain 'Generated'
        $cmd.ParameterSets.Name | Should -Contain 'Supplied'
    }

    It 'Test-AcademyBackupStatus limits JobHistory to 1-20' {
        $cmd = Get-Command -Name (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'Test-AcademyBackupStatus.ps1')
        $range = $cmd.Parameters['JobHistory'].Attributes | Where-Object { $_ -is [System.Management.Automation.ValidateRangeAttribute] }
        $range.MinRange | Should -Be 1
        $range.MaxRange | Should -Be 20
    }

    It 'Set-AcademyADGroupMembership only allows Add or Sync modes' {
        $cmd = Get-Command -Name (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'Set-AcademyADGroupMembership.ps1')
        $set = $cmd.Parameters['Mode'].Attributes | Where-Object { $_ -is [System.Management.Automation.ValidateSetAttribute] }
        $set.ValidValues | Should -Be @('Add', 'Sync')
    }
}
