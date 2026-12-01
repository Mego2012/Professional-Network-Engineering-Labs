# Fixed state — CORP-Workstation-Baseline scope

| Setting | Value in the fixed state |
|---|---|
| GPO | `CORP-Workstation-Baseline` (GPO status: Enabled; user configuration disabled) |
| Linked to | `OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com` |
| Security filtering | `Authenticated Users` — Read + Apply Group Policy (includes all computer accounts) |
| `CORP\GG-Workstation-Admins` | Removed from the GPO's delegation list |
| WMI filter | None |
| Default computer container | Redirected with `redircmp` to `OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com` |
| Location of laptops LT-0141 … LT-0158 | `OU=Workstations,OU=Corp,...` |

If the GPO must target only a subset of computers, filter on a **computer** group
(for example `GG-Baseline-Pilot-Computers`) and keep `Authenticated Users` with
**Read** only, so that computers can still read the GPO (MS16-072 behaviour).
