# CL07 — credential state after correction

| Location on CL07 | Detail |
|---|---|
| Scheduled task `\Finance-Report-Sync` | Removed. Replacement runs on SRV-APP01 as gMSA `CORP\gmsa-finrpt$` (no stored password). |
| Credential Manager (jdoe's profile) | Entry for `srv-fs01.corp.example.com` deleted (`cmdkey /delete:srv-fs01.corp.example.com`); drive F: mapped by GPO with the user's logon token instead. |
| Account `CORP\jdoe` | Unlocked; badPwdCount 0 on all DCs. |

Policy unchanged (threshold 5 / 15 min). Monitoring: alert on more than 3 event 4740
for the same account within 24 hours.
