# CL07 — sources of the old credential (broken state)

| Location on CL07 | Detail | Retries |
|---|---|---|
| Scheduled task `\Finance-Report-Sync` | Runs as `CORP\jdoe`, every 15 minutes, stored logon from before the reset | 1 failed logon per run (logon type 4 — batch) |
| Credential Manager (jdoe's profile) | Windows credential for `srv-fs01.corp.example.com` saved when mapping drive F: with "Remember my credentials" | Each reconnect attempt of F: (logon type 3 — network) |

Domain account lockout policy (Default Domain Policy): threshold 5 invalid attempts,
observation window 15 minutes, lockout duration 15 minutes. Two sources retrying the
old secret every few minutes reach the threshold within minutes of every unlock.
