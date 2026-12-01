# SPN registrations — fixed state

| Account | servicePrincipalName values |
|---|---|
| `CORP\svc-sql` (user, runs MSSQLSERVER on SQL01) | `MSSQLSvc/sql01.corp.example.com:1433`, `MSSQLSvc/sql01.corp.example.com` |
| `CORP\SQL01$` (computer) | `HOST/SQL01`, `HOST/sql01.corp.example.com`, `RestrictedKrbHost/SQL01`, `RestrictedKrbHost/sql01.corp.example.com`, `WSMAN/sql01.corp.example.com` |

Rule: an SPN belongs to the account **that runs the service**. Long term, replace
`svc-sql` with a group Managed Service Account (`CORP\gmsa-sql$`) and move the SPNs to
it; gMSAs rotate their own passwords.
