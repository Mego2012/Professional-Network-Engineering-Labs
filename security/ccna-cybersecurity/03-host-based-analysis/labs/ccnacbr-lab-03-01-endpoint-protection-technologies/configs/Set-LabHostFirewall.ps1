<#
Lab 03-01 CL1 (Windows 11) - host firewall baseline with Windows Defender Firewall. Run as administrator in the lab VM only.
Not executed in the authoring environment (static review).
#>
Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -DefaultOutboundAction Allow `
    -LogAllowed False -LogBlocked True -LogFileName '%systemroot%\system32\LogFiles\Firewall\pfirewall.log' -LogMaxSizeKilobytes 16384
New-NetFirewallRule -DisplayName 'LAB RDP from admin subnet' -Direction Inbound -Protocol TCP -LocalPort 3389 `
    -RemoteAddress 10.20.99.0/24 -Action Allow -Profile Domain,Private
New-NetFirewallRule -DisplayName 'LAB block outbound 4444' -Direction Outbound -Protocol TCP -RemotePort 4444 -Action Block
Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, LogBlocked
