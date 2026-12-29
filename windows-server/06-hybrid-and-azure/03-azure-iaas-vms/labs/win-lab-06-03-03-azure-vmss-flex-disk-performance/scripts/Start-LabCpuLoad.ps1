<#
.SYNOPSIS
    In-guest script: starts a detached CPU load (one busy process per logical CPU) for -Minutes minutes.

.DESCRIPTION
    Sent with Invoke-AzVMRunCommand to every scale-set instance to trigger the autoscale scale-out rule.
    The processes are started with Start-Process so they keep running after Run Command returns.

.NOTES
    Lab: win-lab-06-03-03-azure-vmss-flex-disk-performance. Static review only - not executed.
#>
param([ValidateRange(5, 60)][int]$Minutes = 20)
$cmd = "`$end = (Get-Date).AddMinutes($Minutes); while ((Get-Date) -lt `$end) { [void][math]::Sqrt((Get-Random)) }"
1..[Environment]::ProcessorCount | ForEach-Object {
    Start-Process -FilePath powershell.exe -ArgumentList '-NoProfile', '-Command', $cmd -WindowStyle Hidden
}
"Started $([Environment]::ProcessorCount) load process(es) for $Minutes minutes on $env:COMPUTERNAME"
