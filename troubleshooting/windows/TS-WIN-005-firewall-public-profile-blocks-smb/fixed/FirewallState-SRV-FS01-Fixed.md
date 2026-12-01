# SRV-FS01 firewall and network profile — fixed state

| Item | Value |
|---|---|
| `Get-NetConnectionProfile` NetworkCategory | **DomainAuthenticated** (Name: corp.example.com) |
| Rule `FPS-SMB-In-TCP` | Unchanged: Enabled, Profile Domain (baseline kept) |
| Public profile | Unchanged: DefaultInboundAction Block |
| Boot sequence on host HV01 | DC01 automatic start delay 0 s; SRV-FS01 automatic start delay 180 s |
| Monitoring | Scheduled check alerts when any server NIC is not DomainAuthenticated |

The fix restores the correct profile and removes the boot race; the firewall rule is
**not** widened to Public/Any.
