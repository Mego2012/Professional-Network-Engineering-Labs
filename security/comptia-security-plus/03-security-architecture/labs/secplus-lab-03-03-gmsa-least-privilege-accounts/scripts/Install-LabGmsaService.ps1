<#
.SYNOPSIS
    Security+ lab 03-03: on SRV-APP01, install the gMSA and run the "ReportSvc" service under it.
.NOTES
    Reboot SRV-APP01 (or run klist purge -li 0x3e7) after it was added to the host group so the computer
    ticket contains the new group. Requires RSAT AD PowerShell on the server.
#>
[CmdletBinding()]
param([string]$GmsaName = 'gmsa-report', [string]$ServiceName = 'ReportSvc')

Install-ADServiceAccount -Identity $GmsaName
if (-not (Test-ADServiceAccount -Identity $GmsaName)) { throw "This host cannot retrieve the $GmsaName password" }

# The service account name ends with '$'; the password is empty because Windows fetches it from AD.
$svc = Get-CimInstance Win32_Service -Filter "Name='$ServiceName'"
$result = $svc | Invoke-CimMethod -MethodName Change -Arguments @{ StartName = "CORP\$GmsaName`$"; StartPassword = '' }
if ($result.ReturnValue -ne 0) { throw "Change failed with code $($result.ReturnValue)" }

# Grant only the rights the service needs: log on as a service (granted automatically by services.msc/sc.exe
# on change) and NTFS modify on its data folder - nothing else, no local admin.
$acl = Get-Acl 'D:\ReportData'
$rule = [System.Security.AccessControl.FileSystemAccessRule]::new("CORP\$GmsaName`$", 'Modify', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
$acl.AddAccessRule($rule); Set-Acl 'D:\ReportData' $acl
Restart-Service $ServiceName
Get-CimInstance Win32_Service -Filter "Name='$ServiceName'" | Select-Object Name, StartName, State
