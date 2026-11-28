<#
.SYNOPSIS
    Enables PowerShell script block logging, module logging and transcription.

.DESCRIPTION
    Implements Task 4 of lab win-lab-01-02-powershell-remoting-jea. Writes the same
    registry policy values that the Group Policy settings under
    Computer Configuration > Administrative Templates > Windows Components >
    Windows PowerShell create. In production, configure them by GPO instead
    (see Module 02-03); this script is for a single lab server.

      HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging
          EnableScriptBlockLogging = 1
      HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging
          EnableModuleLogging = 1, ModuleNames\* = *
      HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\Transcription
          EnableTranscripting = 1, EnableInvocationHeader = 1, OutputDirectory = <path>

    It also enlarges the PowerShell Operational log so 4104 events are not lost.

.PARAMETER TranscriptPath
    Output directory for transcripts (local path or UNC of a write-only share).

.PARAMETER LogSizeMB
    Maximum size of Microsoft-Windows-PowerShell/Operational in MB.

.EXAMPLE
    .\Enable-PowerShellAuditLogging.ps1 -WhatIf

.NOTES
    Lab: win-lab-01-02-powershell-remoting-jea. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$TranscriptPath = 'C:\ProgramData\PSTranscripts',

    [ValidateRange(20, 4096)]
    [int]$LogSizeMB = 256
)

$ErrorActionPreference = 'Stop'
$base = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell'

$settings = @(
    @{ Key = "$base\ScriptBlockLogging"; Name = 'EnableScriptBlockLogging'; Value = 1; Type = 'DWord' }
    @{ Key = "$base\ModuleLogging"; Name = 'EnableModuleLogging'; Value = 1; Type = 'DWord' }
    @{ Key = "$base\ModuleLogging\ModuleNames"; Name = '*'; Value = '*'; Type = 'String' }
    @{ Key = "$base\Transcription"; Name = 'EnableTranscripting'; Value = 1; Type = 'DWord' }
    @{ Key = "$base\Transcription"; Name = 'EnableInvocationHeader'; Value = 1; Type = 'DWord' }
    @{ Key = "$base\Transcription"; Name = 'OutputDirectory'; Value = $TranscriptPath; Type = 'String' }
)

foreach ($s in $settings) {
    if ($PSCmdlet.ShouldProcess("$($s.Key)\$($s.Name)", "Set $($s.Type) = $($s.Value)")) {
        if (-not (Test-Path $s.Key)) { New-Item -Path $s.Key -Force | Out-Null }
        New-ItemProperty -Path $s.Key -Name $s.Name -Value $s.Value -PropertyType $s.Type -Force | Out-Null
    }
}

if (-not (Test-Path $TranscriptPath) -and $PSCmdlet.ShouldProcess($TranscriptPath, 'Create transcript directory')) {
    New-Item -Path $TranscriptPath -ItemType Directory -Force | Out-Null
}

$logName = 'Microsoft-Windows-PowerShell/Operational'
if ($PSCmdlet.ShouldProcess($logName, "Set maximum size $LogSizeMB MB")) {
    $log = Get-WinEvent -ListLog $logName
    $log.MaximumSizeInBytes = [int64]$LogSizeMB * 1MB
    $log.SaveChanges()
}

Get-ChildItem -Path $base -Recurse -ErrorAction SilentlyContinue |
    ForEach-Object { Get-ItemProperty -Path $_.PSPath } |
    Select-Object PSChildName, EnableScriptBlockLogging, EnableModuleLogging, EnableTranscripting, OutputDirectory
