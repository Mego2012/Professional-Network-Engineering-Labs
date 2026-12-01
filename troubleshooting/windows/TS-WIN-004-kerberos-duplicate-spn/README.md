# TS-WIN-004 — SQL application logons fail with "Cannot generate SSPI context"

| Item | Value |
|---|---|
| Domain | Authentication (Kerberos SPNs) |
| Difficulty | Advanced |
| Systems | DC01 (KDC), SQL01 (SQL Server, service account CORP\svc-sql), CL01 (client) |
| Related module | [Windows Server — Authentication and Kerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
sequenceDiagram
    participant CL as CL01 (app client)
    participant KDC as DC01 (KDC)
    participant SQL as SQL01 (runs as CORP\svc-sql)
    CL->>KDC: TGS-REQ MSSQLSvc/sql01.corp.example.com:1433
    Note over KDC: SPN found on svc-sql AND SQL01$<br/>→ KDC event 11 (duplicate)
    KDC-->>CL: KRB_ERROR (or ticket encrypted for the wrong account)
    CL->>SQL: SQL login (Kerberos / fallback)
    SQL-->>CL: "Cannot generate SSPI context" / NTLM fallback
```

> **Ticket #7061:** "The ERP client fails at login with *The target principal name is
> incorrect. Cannot generate SSPI context.* Started after the DBA reinstalled SQL
> Server on Friday."

## Symptoms

| Works | Does not work |
|---|---|
| SQL authentication (SQL logins) | Windows-integrated logons from clients: *Cannot generate SSPI context* |
| Connections made **on** SQL01 itself (local NTLM/loopback) | Double-hop scenarios (reporting server → SQL01) fail completely |
| Other Kerberos services (file shares) | Some clients silently connect with NTLM (`auth_scheme = NTLM` in sys.dm_exec_connections) |

## Diagnostic Commands

**1. Check the KDC's System log on the DCs.**

```powershell
Get-WinEvent -ComputerName DC01 -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kerberos-Key-Distribution-Center'; Id=11} -MaxEvents 3 |
    Format-List TimeCreated, Message
```

```text
The KDC encountered duplicate names while processing a Kerberos authentication request.
The duplicate name is MSSQLSvc/sql01.corp.example.com:1433 (of type DS_SERVICE_PRINCIPAL_NAME).
This may result in authentication failures or downgrades to NTLM.
```

**2. Find every holder of the SPN.**

```text
C:\> setspn -Q MSSQLSvc/sql01.corp.example.com:1433
Checking domain DC=corp,DC=example,DC=com
CN=svc-sql,OU=Service Accounts,OU=Corp,DC=corp,DC=example,DC=com
        MSSQLSvc/sql01.corp.example.com:1433
        MSSQLSvc/sql01.corp.example.com
CN=SQL01,OU=Servers,OU=Corp,DC=corp,DC=example,DC=com
        MSSQLSvc/sql01.corp.example.com:1433
        MSSQLSvc/sql01.corp.example.com
        WSMAN/sql01.corp.example.com
        HOST/sql01.corp.example.com
        ...
Existing SPN found!
```

**3. Forest-wide duplicate scan.**

```text
C:\> setspn -X -F
Checking forest DC=corp,DC=example,DC=com
Processing entry 412
MSSQLSvc/sql01.corp.example.com:1433 is registered on these accounts:
        CN=svc-sql,OU=Service Accounts,OU=Corp,DC=corp,DC=example,DC=com
        CN=SQL01,OU=Servers,OU=Corp,DC=corp,DC=example,DC=com
found 2 group of duplicate SPNs.
```

**4. Which account actually runs the service?**

```powershell
Get-CimInstance -ComputerName SQL01 Win32_Service -Filter "Name='MSSQLSERVER'" | Select Name, StartName, State
# Name         StartName      State
# MSSQLSERVER  CORP\svc-sql   Running
```

The service runs as `svc-sql`, so the SPN must exist **only** on `svc-sql`.

**5. Client side.**

```text
C:\> klist purge
C:\> klist get MSSQLSvc/sql01.corp.example.com:1433
Error calling API LsaCallAuthenticationPackage (GetTicket substatus): 0x...
```

(If a ticket *is* issued but encrypted with SQL01$'s key, SQL Server — running as
svc-sql — cannot decrypt it: same user-visible SSPI error.)

## Root Cause Analysis

The KDC maps an SPN to exactly one account to know which long-term key encrypts the
service ticket. During the reinstall, SQL Server was briefly run as NT SERVICE /
NetworkService and the DBA "fixed" Kerberos by registering the MSSQLSvc SPNs manually
on the SQL01 computer account with `setspn -A` (no duplicate check), then switched the
service back to `svc-sql`, which already held them. With two holders the KDC logs event
11 and authentication fails or downgrades to NTLM.

**Root cause:** duplicate SPNs `MSSQLSvc/sql01.corp.example.com[:1433]` on both
`CORP\svc-sql` and `CORP\SQL01$`. (A *missing* SPN gives a similar error with no KDC
event 11 — `setspn -Q` returning "No such SPN found" distinguishes it.)

## Correction

Run [`fixed/Repair-DuplicateSpn.ps1`](fixed/Repair-DuplicateSpn.ps1) (fault reproduction:
[`broken/Set-LabDuplicateSpn.ps1`](broken/Set-LabDuplicateSpn.ps1)). Manual equivalent:

```text
C:\> setspn -D MSSQLSvc/sql01.corp.example.com:1433 SQL01
C:\> setspn -D MSSQLSvc/sql01.corp.example.com SQL01
```

```diff
 CORP\SQL01$ servicePrincipalName
-MSSQLSvc/sql01.corp.example.com:1433
-MSSQLSvc/sql01.corp.example.com
```

State descriptions: [`broken/SPN-Registrations-Broken.md`](broken/SPN-Registrations-Broken.md),
[`fixed/SPN-Registrations-Fixed.md`](fixed/SPN-Registrations-Fixed.md). Clients must
`klist purge` (or log off/on) to drop cached failures.

## Verification

```text
C:\> setspn -X -F
found 0 group of duplicate SPNs.
C:\> klist purge && klist get MSSQLSvc/sql01.corp.example.com:1433
#1>     Client: alice @ CORP.EXAMPLE.COM
        Server: MSSQLSvc/sql01.corp.example.com:1433 @ CORP.EXAMPLE.COM
        KerbTicket Encryption Type: AES-256-CTS-HMAC-SHA1-96
```

```sql
SELECT session_id, auth_scheme FROM sys.dm_exec_connections WHERE session_id = @@SPID;
-- auth_scheme = KERBEROS
```

No new KDC event 11 on DC01/DC02.

## Lessons Learned

- Always use `setspn -S` (checks for duplicates) — never `-A`.
- SPNs belong to the account that runs the service; use gMSAs so SQL can register its
  own SPNs safely.
- Run `setspn -X -F` periodically and alert on KDC event 11.
- When a service account changes, update SPNs (and constrained delegation) in the same
  change.
