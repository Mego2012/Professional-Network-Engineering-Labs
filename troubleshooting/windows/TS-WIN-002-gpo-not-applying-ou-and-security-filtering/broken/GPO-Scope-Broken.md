# Broken state — CORP-Workstation-Baseline scope (exported description)

| Setting | Value in the broken state |
|---|---|
| GPO | `CORP-Workstation-Baseline` (GPO status: Enabled) |
| Linked to | `OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com` (link enabled, not enforced) |
| Security filtering | `CORP\GG-Workstation-Admins` (a **user** group) — Read + Apply Group Policy |
| Authenticated Users | **Removed** from the delegation list (no Read) |
| Domain Computers | Not present |
| WMI filter | None |
| Default computer container | `CN=Computers,DC=corp,DC=example,DC=com` (never redirected) |
| Location of new laptops LT-0141 … LT-0158 | `CN=Computers` (joined with `Add-Computer` without `-OUPath`) |

Computer configuration settings in the GPO (not applied anywhere in the broken state):

- Interactive logon: machine inactivity limit = 900 seconds
- Windows Defender Firewall: Domain profile On, inbound default Block
- Audit Policy: Logon/Logoff — Success and Failure
- BitLocker: require TPM, XTS-AES 256 for OS drives
