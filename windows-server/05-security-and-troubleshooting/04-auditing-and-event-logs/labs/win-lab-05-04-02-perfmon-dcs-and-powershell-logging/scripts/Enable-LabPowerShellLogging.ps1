<#
.SYNOPSIS
    Enables PowerShell script block logging, module logging and transcription, and sizes the logs.

.DESCRIPTION
    Writes the registry values behind the Administrative Templates policy
    "Windows Components > Windows PowerShell" (the same keys a GPO writes):
      ScriptBlockLogging  EnableScriptBlockLogging = 1                     -> event 4104
      ModuleLogging       EnableModuleLogging = 1, ModuleNames\* = *       -> event 4103
      Transcription       EnableTranscripting = 1, EnableInvocationHeader = 1, OutputDirectory
    and sets the maximum size of the PowerShell/Operational and Security logs with wevtutil.
    In production deliver the same settings by GPO and point transcripts to a write-only share.
    -Disable removes the values again. Supports -WhatIf and -Confirm.

.PARAMETER TranscriptDirectory
    Transcript output folder. Default: C:\PSTranscripts.

.PARAMETER OperationalLogSizeMB
    Maximum size of Microsoft-Windows-PowerShell/Operational in MB. Default: 256.

.PARAMETER SecurityLogSizeMB
    Maximum size of the Security log in MB. Default: 1024.

.PARAMETER Disable
    Remove the logging policy values (log sizes are left unchanged).

.EXAMPLE
    .\Enable-LabPowerShellLogging.ps1 -WhatIf

.NOTES
    Lab: win-lab-05-04-02-perfmon-dcs-and-powershell-logging. Run elevated on SRV01 (and DC01).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [ValidatePattern('^[A-Za-z]:\\')]
    [string]$TranscriptDirectory = 'C:\PSTranscripts',

    [Parameter()]
    [ValidateRange(16, 4096)]
    [int]$OperationalLogSizeMB = 256,

    [Parameter()]
    [ValidateRange(128, 8192)]
    [int]$SecurityLogSizeMB = 1024,

    [Parameter()]
    [switch]$Disable
)

$root = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell'
try {
    if ($Disable) {
        foreach ($sub in 'ScriptBlockLogging', 'ModuleLogging', 'Transcription') {
            if ((Test-Path -Path "$root\$sub") -and $PSCmdlet.ShouldProcess("$root\$sub", 'Remove policy key')) {
                Remove-Item -Path "$root\$sub" -Recurse -Force
            }
        }
        return
    }

    $values = @(
        @{ Key = "$root\ScriptBlockLogging"; Name = 'EnableScriptBlockLogging'; Value = 1; Type = 'DWord' },
        @{ Key = "$root\ModuleLogging"; Name = 'EnableModuleLogging'; Value = 1; Type = 'DWord' },
        @{ Key = "$root\ModuleLogging\ModuleNames"; Name = '*'; Value = '*'; Type = 'String' },
        @{ Key = "$root\Transcription"; Name = 'EnableTranscripting'; Value = 1; Type = 'DWord' },
        @{ Key = "$root\Transcription"; Name = 'EnableInvocationHeader'; Value = 1; Type = 'DWord' },
        @{ Key = "$root\Transcription"; Name = 'OutputDirectory'; Value = $TranscriptDirectory; Type = 'String' }
    )
    foreach ($v in $values) {
        if ($PSCmdlet.ShouldProcess("$($v.Key)\$($v.Name)", "Set to $($v.Value)")) {
            if (-not (Test-Path -Path $v.Key)) { New-Item -Path $v.Key -Force | Out-Null }
            New-ItemProperty -Path $v.Key -Name $v.Name -Value $v.Value -PropertyType $v.Type -Force | Out-Null
        }
    }

    if ($PSCmdlet.ShouldProcess($TranscriptDirectory, 'Create transcript folder (Administrators/SYSTEM full, users write-only)')) {
        New-Item -Path $TranscriptDirectory -ItemType Directory -Force | Out-Null
        & icacls.exe $TranscriptDirectory /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'Administrators:(OI)(CI)F' 'Authenticated Users:(CI)(WD,AD)' | Out-Null
    }

    if ($PSCmdlet.ShouldProcess('PowerShell/Operational and Security logs', 'Set maximum size')) {
        & wevtutil.exe sl 'Microsoft-Windows-PowerShell/Operational' "/ms:$($OperationalLogSizeMB * 1MB)"
        & wevtutil.exe sl Security "/ms:$($SecurityLogSizeMB * 1MB)"
    }

    Get-ChildItem -Path $root -Recurse | ForEach-Object { Get-ItemProperty -Path $_.PSPath } |
        Select-Object -Property PSChildName, EnableScriptBlockLogging, EnableModuleLogging, EnableTranscripting, OutputDirectory
}
catch {
    Write-Error -Message "PowerShell logging configuration failed: $($_.Exception.Message)"
    exit 1
}
