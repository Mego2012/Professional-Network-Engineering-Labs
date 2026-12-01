# SRV-FS01 firewall and network profile — broken state

| Item | Value |
|---|---|
| NIC `Ethernet` IPv4 | 10.0.100.21/24, gateway 10.0.100.1, DNS 10.0.100.10, 10.0.100.11 |
| `Get-NetConnectionProfile` NetworkCategory | **Public** (Name: "Network", no DomainAuthenticated) |
| Rule `FPS-SMB-In-TCP` (File and Printer Sharing (SMB-In)) | Enabled, Profile **Domain**, Action Allow, TCP 445 |
| Rule `FPS-ICMP4-ERQ-In` (Echo Request) | Enabled, Profile **Any** |
| Public profile | Enabled, DefaultInboundAction Block |
| Domain profile | Enabled, DefaultInboundAction Block |
| Boot sequence on host HV01 | SRV-FS01 VM starts at 0 s; DC01 VM starts at +120 s (start delay) |

Effect: SMB-In does not apply to the active (Public) profile, so TCP 445 is blocked
by the default inbound action; ICMP is allowed in all profiles, so ping works.
