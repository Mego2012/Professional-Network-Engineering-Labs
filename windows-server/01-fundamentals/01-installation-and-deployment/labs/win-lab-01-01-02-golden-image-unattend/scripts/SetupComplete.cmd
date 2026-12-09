@echo off
rem SetupComplete.cmd - lab win-lab-01-01-02-golden-image-unattend (static review, not executed)
rem Windows Setup runs %WINDIR%\Setup\Scripts\SetupComplete.cmd as SYSTEM after setup finishes and
rem before the first logon screen. Keep it short, idempotent and logged; it runs only once.
set LOG=%WINDIR%\Temp\SetupComplete.log
echo %DATE% %TIME% SetupComplete start >> %LOG%
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ^
  "Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private;" ^
  "Enable-PSRemoting -Force -SkipNetworkProfileCheck;" ^
  "Enable-NetFirewallRule -DisplayGroup 'Windows Remote Management','Remote Event Log Management','File and Printer Sharing';" ^
  "Set-Item WSMan:\localhost\Service\Auth\Basic -Value $false" >> %LOG% 2>&1
echo %DATE% %TIME% SetupComplete end, exit %ERRORLEVEL% >> %LOG%
