# TS-WIN-003 — Users cannot access the application server; Kerberos reports clock skew

| Item | Value |
|---|---|
| Domain | Authentication (Kerberos / Windows Time) |
| Difficulty | Intermediate |
| Systems | DC01 (PDC emulator), SRV-APP01 (member server), CL01 (client) |
| Related module | [Windows Server — Authentication and Kerberos](../../../windows-server/05-security-and-troubleshooting/02-authentication-and-kerberos/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
sequenceDiagram
    participant CL as CL01 (10:12:00)
    participant DC as DC01 KDC (10:12:00)
    participant APP as SRV-APP01 (clock 10:21:05)
    CL->>DC: TGS-REQ for cifs/srv-app01
    DC-->>CL: Service ticket
    CL->>APP: AP-REQ (authenticator time 10:12:00)
    APP-->>CL: KRB_AP_ERR_SKEW (difference 9 min > 5 min)
    APP->>DC: AS-REQ for its own machine account (timestamp 10:21:05)
    DC-->>APP: KDC_ERR_PREAUTH_FAILED / skew (event 4771, code 0x25)
```

> **Ticket #7044:** "Since Monday, the finance application on SRV-APP01 keeps asking
> for a password and then says *access denied*. Other servers are fine."

## Symptoms

| Works | Does not work |
|---|---|
| Ping/RDP by IP address to SRV-APP01 | `\\SRV-APP01\Finance` → repeated credential prompts / access denied |
| All other servers via Kerberos | Domain users cannot log on interactively at SRV-APP01 ("trust relationship" or "time difference" message) |
| SRV-APP01 local administrator logon | Group Policy refresh on SRV-APP01 fails |

The server's clock reads 9 minutes ahead of everyone else.

## Diagnostic Commands

**1. Compare clocks (from a healthy machine).**

```text
C:\> w32tm /stripchart /computer:srv-app01.corp.example.com /samples:3 /dataonly
Tracking srv-app01.corp.example.com [10.0.100.40:123].
10:12:10, +545.2210813s
10:12:12, +545.2211045s
10:12:14, +545.2211292s
```

+545 s ≈ 9 minutes. Default Kerberos tolerance (*Maximum tolerance for computer
clock synchronization*) is **5 minutes**.

**2. Look for Kerberos failures on the DC.**

```powershell
Get-WinEvent -ComputerName DC01 -FilterHashtable @{LogName='Security'; Id=4771} -MaxEvents 5 |
    Where-Object { $_.Message -match 'SRV-APP01' } | Format-List TimeCreated, Message
```

```text
Kerberos pre-authentication failed.
Account Information:   Account Name: SRV-APP01$
Network Information:   Client Address: ::ffff:10.0.100.40
Additional Information: Failure Code: 0x25    Pre-Authentication Type: 2
```

Failure code **0x25** = `KRB_AP_ERR_SKEW` (clock skew too great). On the client,
System log event 4 / 14 (Security-Kerberos) or `klist` errors show
`0xc0000133 STATUS_TIME_DIFFERENCE_AT_DC`.

**3. Check tickets on SRV-APP01.**

```text
C:\> klist
Current LogonId is 0:0x3e7
Cached Tickets: (0)
C:\> klist get krbtgt
Error calling API LsaCallAuthenticationPackage (GetTicket substatus): 0xc0000133
```

**4. Why is the clock wrong? Ask the time service.**

```text
C:\> w32tm /query /source
Local CMOS Clock
C:\> w32tm /query /configuration | findstr /i "Type NtpServer"
NtpServer: time.unreachable.example.net,0x8 (Local)
Type: NTP (Local)
```

The server has been taken out of the domain time hierarchy (Type should be
**NT5DS**) and points at a peer that never answers — see
[`broken/w32tm-SRV-APP01-broken.txt`](broken/w32tm-SRV-APP01-broken.txt).

**5. Confirm the domain hierarchy itself is healthy.**

```text
C:\> w32tm /monitor /domain:corp.example.com
DC01.corp.example.com[10.0.100.10:123]:
    ICMP: 0ms delay
    NTP: +0.0000000s offset from DC01.corp.example.com
        RefID: 10.0.0.1 [10.0.0.1]
DC02.corp.example.com[10.1.100.10:123]:
    NTP: -0.0031204s offset from DC01.corp.example.com
```

## Root Cause Analysis

Kerberos authenticators contain a timestamp; KDCs and services reject messages whose
time differs by more than the tolerance (replay protection). SRV-APP01's w32time was
manually configured (during an old application vendor install) to a non-existent NTP
peer. Without synchronisation the VM's clock drifted forward; once the drift passed 5
minutes, both the machine account (event 4771/0x25) and users accessing its services
failed. Hyper-V time integration had also been disabled on that VM, removing the last
correction source.

**Root cause:** SRV-APP01 Windows Time configured with `/syncfromflags:manual` to an
unreachable peer instead of the domain hierarchy (NT5DS), causing > 5 min skew.

## Correction

Run [`fixed/Repair-DomainTimeSync.ps1`](fixed/Repair-DomainTimeSync.ps1) on SRV-APP01
(fault reproduction: [`broken/Set-LabTimeSkewFault.ps1`](broken/Set-LabTimeSkewFault.ps1)):

```diff
 SRV-APP01 w32time
-Type: NTP   NtpServer: time.unreachable.example.net,0x8
+Type: NT5DS (w32tm /config /syncfromflags:domhier /update)
```

```text
C:\> w32tm /config /syncfromflags:domhier /update
C:\> net stop w32time && net start w32time
C:\> w32tm /resync /rediscover
C:\> klist purge
```

If the offset is large, `w32tm /resync` may refuse (MaxPosPhaseCorrection); correct
the clock once with `Set-Date` then resync. Do **not** raise the Kerberos tolerance.

## Verification

```text
C:\> w32tm /query /source
DC01.corp.example.com
C:\> w32tm /stripchart /computer:dc01.corp.example.com /samples:2 /dataonly
10:23:40, +00.0012334s
C:\> klist get krbtgt
#0>     Client: SRV-APP01$ @ CORP.EXAMPLE.COM
        Server: krbtgt/CORP.EXAMPLE.COM @ CORP.EXAMPLE.COM
C:\> gpupdate /force
Computer Policy update has completed successfully.
```

From CL01: `Test-Path \\SRV-APP01\Finance` returns `True`; `klist` shows a
`cifs/SRV-APP01.corp.example.com` ticket. No new 4771/0x25 events for SRV-APP01.

## Lessons Learned

- Only the forest-root PDC emulator should use external NTP sources
  (`/reliable:yes`); everything else uses NT5DS.
- Monitor offset (`w32tm /monitor`, or SCOM/Zabbix checks) and alert at 1 minute,
  well below the 5-minute Kerberos limit.
- For virtual DCs, disable host time synchronisation (or VMICTimeProvider) so the
  hypervisor cannot fight the domain hierarchy; for member VMs, keep one source.
- Vendor installers that change time settings must be reviewed.

> **ملاحظة:** فرق التوقيت الذي يتجاوز 5 دقائق يكسر Kerberos حتى لو كانت كلمة المرور صحيحة.
