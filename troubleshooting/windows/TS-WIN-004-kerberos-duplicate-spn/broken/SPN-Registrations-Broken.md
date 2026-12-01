# SPN registrations — broken state

| Account | servicePrincipalName values |
|---|---|
| `CORP\svc-sql` (user, runs MSSQLSERVER on SQL01) | `MSSQLSvc/sql01.corp.example.com:1433`, `MSSQLSvc/sql01.corp.example.com` |
| `CORP\SQL01$` (computer) | `HOST/SQL01`, `HOST/sql01.corp.example.com`, `RestrictedKrbHost/SQL01`, `RestrictedKrbHost/sql01.corp.example.com`, `WSMAN/sql01.corp.example.com`, **`MSSQLSvc/sql01.corp.example.com:1433`**, **`MSSQLSvc/sql01.corp.example.com`** |

The two bold SPNs are duplicates: they exist on both the service account and the
computer account.
