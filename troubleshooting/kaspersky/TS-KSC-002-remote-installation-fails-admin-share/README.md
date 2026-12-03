# TS-KSC-002 — Remote installation of Network Agent fails on all HQ workstations

| Item | Value |
|---|---|
| Domain | Endpoint security (Kaspersky Security Center) |
| Difficulty | Intermediate |
| Systems | KSC01 10.0.100.20 (KSC 15.1), DC01 (GPO), Windows 11 clients CL11–CL14 |
| Related lab | [ksc-lab-02-01-discovery-and-agent-push](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-01-discovery-and-agent-push/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    OLD["KSCPILOT 10.0.100.19<br/>(retired pilot server)"]
    KSC01["KSC01 10.0.100.20<br/>task: Install application remotely<br/>account .\Administrator"]
    subgraph HQ["Workstations/HQ 10.0.10.0/24"]
        CL11["CL11..CL14<br/>GPO firewall: SMB/RPC allowed<br/>only from 10.0.100.19"]
    end
    OLD -. "allowed (no longer exists)" .-> CL11
    KSC01 -- "SMB 445 / RPC 135 blocked" --x CL11
```

> **Ticket #KSC-2340 (Desktop team):** "The rollout task for the remaining 120 HQ
> PCs fails on every device. During the pilot in September the same task worked."

Background: the pilot ran on `KSCPILOT` (10.0.100.19). Production KSC01
(10.0.100.20) was built from a backup and the pilot VM was deleted. The
prerequisite GPO from the pilot was left unchanged. While troubleshooting, a
technician changed the task account to `.\Administrator`.

## Symptoms

| Works | Does not work |
|---|---|
| Devices are discovered by AD polling and moved into `Workstations/HQ` | Task results: *Failed to access ADMIN$*, *The RPC server is unavailable* ([broken/task-results.log](broken/task-results.log)) |
| Ping KSC01 → clients | `Test-NetConnection CL11 -Port 445` from KSC01 fails |
| Local logon and normal use of the clients | CL14 (technician added a local test exception) still fails, now with *Access denied* |

## Diagnostic Commands

1. **Readiness test from KSC01** with the lab script (task account typed at the prompt):

```text
PS C:\Lab> .\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL11.corp.example.com, CL14.corp.example.com
Computer               IPv4        Tcp445 Tcp135 AdminShare ServiceControl NetworkAgent KES
CL11.corp.example.com  10.0.10.61   False  False      False          False unknown      unknown
CL14.corp.example.com  10.0.10.64    True   True      False          False unknown      unknown
```

2. **Effective rules on a client** (CL11, local console):

```text
PS C:\> Get-NetFirewallRule -PolicyStore ActiveStore -DisplayName 'KSC push*' |
>>   Select-Object DisplayName, @{n='Remote';e={($_ | Get-NetFirewallAddressFilter).RemoteAddress}}
DisplayName                                         Remote
-----------                                         ------
KSC push - SMB (TCP 445)                            10.0.100.19
KSC push - RPC endpoint mapper (TCP 135)            10.0.100.19
KSC push - Service Control Manager (dynamic RPC)    10.0.100.19
```

3. **GPO source:** `gpresult /r /scope computer` lists *SEC - KSC Remote Install Prerequisites*; its rules are exported in [broken/ClientFirewallGpo.json](broken/ClientFirewallGpo.json).

4. **CL14 (port open, still failing):** the task account is `.\Administrator`. A local account connecting over the network receives a filtered token under UAC remote restrictions, so `ADMIN$` and the Service Control Manager deny access — the error text changes from *network path not found* to *access denied*.

## Root Cause Analysis

- The push method needs SMB (445) to `ADMIN$` and RPC to the Service Control
  Manager from the **Administration Server**. The GPO allows these only from
  10.0.100.19 — the retired pilot server. Traffic from KSC01 hits the default
  inbound block.
- The account change made things worse: even where ports are open, a local
  account is filtered by UAC remote restrictions; the task must use the domain
  account `CORP\svc-ksc-install`, which is a member of `GG-KSC-Installers`
  (local Administrators via GPO).

## Correction

1. Update the scope of the GPO rules to the current server (and any distribution
   point that performs push installs):
   [fixed/Set-KscPushFirewallScope.ps1](fixed/Set-KscPushFirewallScope.ps1)

   ```powershell
   .\Set-KscPushFirewallScope.ps1 -RemoteAddress 10.0.100.20 -WhatIf
   .\Set-KscPushFirewallScope.ps1 -RemoteAddress 10.0.100.20
   ```

2. Edit the task: account `CORP\svc-ksc-install` (do **not** set `LocalAccountTokenFilterPolicy` to work around UAC).
3. Remove the technician's local test exception on CL14 (`Remove-NetFirewallRule -DisplayName 'KSC push*'` in the local store).
4. Target configuration: [fixed/ClientFirewallGpo.json](fixed/ClientFirewallGpo.json).
5. After GPO refresh (or `Invoke-GPUpdate -Computer CL11 -Target Computer` from DC01 where WinRM is allowed), re-run the task for failed devices only.

## Verification

```text
PS C:\Lab> .\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL11.corp.example.com
Computer               IPv4        Tcp445 Tcp135 AdminShare ServiceControl NetworkAgent  KES
CL11.corp.example.com  10.0.10.61    True   True       True           True not installed not installed
```

- Task results: *Completed successfully* (KES may request a restart).
- On a client: `Get-Service klnagent, avp` → Running; `klnagchk` → connection OK.
- From a non-server address (10.0.100.50) `Test-NetConnection CL11 -Port 445` still fails — the exception remains narrowly scoped.

## Lessons Learned

- Firewall exceptions scoped to a server IP must be part of the server's lifecycle: when the server changes, the GPO changes. Better: scope to a small address group documented in the CMDB.
- Keep the task account a dedicated domain account; never Domain Admin, never local accounts.
- Run a readiness test (`Test-KscRemoteInstallReadiness.ps1`) on a few devices before mass deployment tasks.
- A change of error text (*path not found* → *access denied*) is a diagnostic clue: the network is fixed, authentication is not.
