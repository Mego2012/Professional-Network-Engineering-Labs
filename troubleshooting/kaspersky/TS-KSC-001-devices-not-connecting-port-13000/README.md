# TS-KSC-001 — Devices stop connecting to the Kaspersky Administration Server

| Item | Value |
|---|---|
| Domain | Endpoint security (Kaspersky Security Center) |
| Difficulty | Intermediate |
| Systems | KSC01 (KSC 15.1, Windows Server 2022), Windows 11 clients CL01–CL08 |
| Related lab | [ksc-lab-01-01-administration-server-install](../../../kaspersky/01-architecture-and-deployment/labs/ksc-lab-01-01-administration-server-install/README.md), [ksc-lab-02-01-discovery-and-agent-push](../../../kaspersky/02-discovery-and-agent-deployment/labs/ksc-lab-02-01-discovery-and-agent-push/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    subgraph CLI["Clients 10.0.10.0/24"]
        CL05["CL05 10.0.10.55<br/>agent -> KSC01"]
        CL07["CL07 10.0.10.57<br/>agent -> KSC1 (typo)"]
    end
    R1["R1"]
    subgraph SRV["Servers 10.0.100.0/24"]
        KSC01["KSC01 10.0.100.20<br/>new GPO: firewall on,<br/>local rules NOT merged"]
        DC01["DC01 10.0.100.10<br/>GPO SEC - Server Firewall Baseline"]
    end
    CL05 -- "TCP 13000 dropped" --x KSC01
    CL07 -. "DNS: KSC1 not found" .-x DC01
    CLI --- R1 --- SRV
```

> **Ticket #KSC-2311 (Security operations):** "Since Tuesday morning the KSC
> dashboard shows almost every workstation as *not connected for a long
> time*. Two laptops we set up last week never showed up at all."

Change log: Monday evening the server team linked *SEC - Server Firewall
Baseline* to `OU=Servers` (KSC01 is in `OU=KSC,OU=Servers`).

## Symptoms

| Works | Does not work |
|---|---|
| Ping from clients to KSC01 (ICMP allowed by baseline) | Devices report to KSC; *Last connected* stops on Monday 22:00 |
| Administration Console on KSC01 itself | Administration Console from admin PCs (TCP 13291) |
| KES protection on clients keeps working locally (cached policy, direct updates fallback) | New policies/tasks never reach clients |
| DNS resolution of KSC01 | CL07/CL08 (new laptops) never appear as managed |

## Diagnostic Commands

1. **From a client — reachability of the agent port:**

```text
PS C:\> Test-NetConnection KSC01.corp.example.com -Port 13000
ComputerName     : KSC01.corp.example.com
RemoteAddress    : 10.0.100.20
RemotePort       : 13000
PingSucceeded    : True
TcpTestSucceeded : False
```

2. **Agent view:** `klnagchk` on CL05 (full capture: [broken/klnagchk-CL05.log](broken/klnagchk-CL05.log)) — correct address, *Transport level error ... timeout*.

3. **On KSC01 — is the service listening?**

```text
PS C:\> Get-NetTCPConnection -LocalPort 13000 -State Listen
LocalAddress LocalPort RemoteAddress RemotePort State  OwningProcess
------------ --------- ------------- ---------- -----  -------------
0.0.0.0      13000     0.0.0.0       0          Listen 2148
```

4. **On KSC01 — effective firewall policy:**

```text
PS C:\> Get-NetFirewallProfile -PolicyStore ActiveStore | Select-Object Name, Enabled, AllowLocalFirewallRules
Name    Enabled AllowLocalFirewallRules
----    ------- -----------------------
Domain     True                   False
Private    True                   False
Public     True                   False

PS C:\> Get-NetFirewallRule -PolicyStore ActiveStore | Where-Object { ($_ | Get-NetFirewallPortFilter).LocalPort -eq 13000 }
(no output)
```

The locally created KSC rules exist in the persistent (local) store but not in
the active store. Summary: [broken/FirewallPolicy-KSC01.json](broken/FirewallPolicy-KSC01.json).

5. **On KSC01 — which GPO did it:** `gpresult /h C:\Temp\gp.html` → *SEC - Server Firewall Baseline* → Windows Defender Firewall → *Apply local firewall rules: No*.

6. **New laptops:** `klnagchk` on CL07 shows `Administration Server address: 'KSC1.corp.example.com'`; `Resolve-DnsName KSC1.corp.example.com` fails.

## Root Cause Analysis

- The Network Agent service on clients and the Administration Server service
  are healthy; the TCP handshake to 13000 times out while ICMP works → a filter
  between them. R1 has no ACLs; the filter is on KSC01.
- KSC setup created **local** firewall rules for its ports. The new baseline GPO
  sets *Apply local firewall rules = No* for all profiles, so only GPO rules are
  active. No GPO contains rules for 13000/13291/13299/8080 → inbound agent and
  remote console connections are blocked.
- Separate, pre-existing issue surfaced by the same ticket: CL07/CL08 were
  installed from a stand-alone package built when the Network Agent package
  contained the typo `KSC1`. Those agents never connected at all.

## Correction

1. Keep the security baseline (local rules not merged) and deliver the KSC rules
   by a dedicated GPO linked to `OU=KSC,OU=Servers`:
   [fixed/Add-KscFirewallRuleToGpo.ps1](fixed/Add-KscFirewallRuleToGpo.ps1) (`-WhatIf` first).
2. `gpupdate /target:computer /force` on KSC01.
3. Correct the Network Agent installation package address, rebuild the
   stand-alone package, and on CL07/CL08 run (elevated) from the Network Agent
   folder: `klmover -address KSC01.corp.example.com` (check additional switches
   in the help), then `klnagchk`.
4. Target state: [fixed/FirewallPolicy-KSC01.json](fixed/FirewallPolicy-KSC01.json).

## Verification

```text
PS C:\> Get-NetFirewallRule -PolicyStore ActiveStore -Group 'Kaspersky Security Center' | Select-Object DisplayName, PolicyStoreSource
DisplayName                                     PolicyStoreSource
-----------                                     -----------------
KSC - Network Agent TLS (TCP 13000)             corp.example.com\SEC - KSC Administration Server Firewall
KSC - Device shutdown notifications (UDP 13000) corp.example.com\SEC - KSC Administration Server Firewall
...
```

- `Test-NetConnection KSC01.corp.example.com -Port 13000` from CL05 → `TcpTestSucceeded : True`.
- `klnagchk` on CL05 and CL07 → connection *OK*; CL07 address now `KSC01.corp.example.com`.
- Console: devices return to *OK* status within one synchronization interval; *Force synchronization* to speed up.
- Admin PCs reach the console on 13291; other servers in `OU=Servers` unaffected (baseline unchanged).

## Lessons Learned

- Firewall baselines that disable local rule merging must ship application rules for every server role in the same change — add a pre-change check for "which services listen on this host".
- Monitor the KSC widget *devices not connected for a long time* with an alert threshold; this outage was visible within one sync interval.
- Use a DNS alias for the server and verify the address in the Network Agent package before building stand-alone packages.
- `Test-NetConnection -Port 13000` plus `klnagchk` separate network problems from agent configuration problems in two commands.
