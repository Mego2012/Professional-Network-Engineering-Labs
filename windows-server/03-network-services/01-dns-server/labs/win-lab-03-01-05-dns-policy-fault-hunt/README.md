# Lab 03-01-05 — DNS Policy Fault Hunt: Client Subnets, Zone Scopes, Processing Order, Block Lists, Recursion Scopes and RRL

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-01-05-dns-policy-fault-hunt` |
| Track / Module | Windows Server — [03-01 DNS Server](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — six layered faults, evidence-driven |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox, GNS3 (via tools/gns3_lab.py, self-built Windows images) |
| Requirements | Windows Server 2022/2025 evaluation ×2, Windows 11 Enterprise evaluation ×2; forest `corp.example.com` on DC01 |
| Exam mapping | Modern AZ-802 4.1.e DNS policies — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2022/2025 DNS |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Read a DNS policy configuration as a decision path: server-level policies → zone-level policies, each in **processing order**, first match wins.
- Verify **client subnet** objects, **zone scopes** and the records inside each scope.
- Tell apart a block-list policy (`IGNORE`/`DENY`), a **recursion scope** policy (`-ApplyOnRecursion`) and a zone-level answer policy.
- Recognise **response rate limiting** side effects and use exception lists.
- Restore six faults and pass a measurable query matrix from both sites.

## 2. Scenario

SRV-DNS02 gives HQ and branch users the nearest web server for `www.app.example.com`, blocks an advertising domain and
forwards corporate names to DC01. After a contractor "optimized" it, tickets arrive: branch users reach the HQ web
server or nothing, the partner portal is unreachable, corporate names fail, and lookups time out under load.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC + DNS `corp.example.com` (forwarder target) | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-DNS02 | Workgroup policy DNS server | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| CL01 | HQ client | Windows 11 Enterprise | 2 / 4 GB | 1 |
| CL02 | Branch client | Windows 11 Enterprise | 2 / 4 GB | 1 |

The two "sites" are two halves of one /24 (HQ `10.0.100.0/25`, BRANCH `10.0.100.128/25`), so no router is needed.

## 4. Topology

```mermaid
flowchart LR
    C1["CL01 10.0.100.50 (HQ)"]
    C2["CL02 10.0.100.200 (BRANCH)"]
    subgraph S["SRV-DNS02 10.0.100.13"]
        P1["Server policies<br/>1 BlockAds (IGNORE *.ads.example.net)<br/>2 RecursionInternal → InternalRecursion"]
        P2["app.example.com policies<br/>1 HQToHQ → HQScope 10.0.100.21<br/>2 BranchToBranch → BranchScope 10.0.100.22<br/>default scope 10.0.100.20"]
        RRL["RRL 10/s, exception HQ+BRANCH"]
    end
    D["DC01 10.0.100.10<br/>corp.example.com"]
    C1 --> S
    C2 --> S
    S -- "forwarder (InternalRecursion)" --> D
```

## 5. IP Addressing Table

| Device / object | IPv4 | Notes |
|---|---|---|
| DC01 | 10.0.100.10/24 | Forwarder target |
| SRV-DNS02 | 10.0.100.13/24 | DNS client 127.0.0.1 |
| CL01 | 10.0.100.50/24 | DNS 10.0.100.13 — subnet HQ |
| CL02 | 10.0.100.200/24 | DNS 10.0.100.13 — subnet BRANCH |
| www (default / HQScope / BranchScope) | 10.0.100.20 / .21 / .22 | Web servers (records only) |
| partner.example.net | 10.0.100.30 | Must resolve |
| tracker.ads.example.net | 10.0.100.31 | Must be blocked |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| 100 | 10.0.100.0/24 | One segment; DNS client subnets split it into HQ and BRANCH |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-DnsPolicyLab.ps1](scripts/Initialize-DnsPolicyLab.ps1) | SRV-DNS02 | Healthy baseline (idempotent) |
| [scripts/Test-DnsPolicyMatrix.ps1](scripts/Test-DnsPolicyMatrix.ps1) | CL01 (`-Site HQ`), CL02 (`-Site Branch`) | PASS/FAIL query matrix |
| [scripts/Invoke-DnsPolicyFaults.ps1](scripts/Invoke-DnsPolicyFaults.ps1) | SRV-DNS02 | Injects faults 1–6 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Baseline.** On SRV-DNS02 run `.\Initialize-DnsPolicyLab.ps1`; on DC01 make sure `dc01.corp.example.com` resolves.
Run the matrix on both clients — every line must be PASS. Save the output as the healthy reference. Checkpoint all VMs.

**Task 2 — Read the design.** Draw the decision path for a query from CL02 for `www.app.example.com` and for
`dc01.corp.example.com`, naming each policy, its level and processing order.

**Task 3 — Inject and hunt.** `.\Invoke-DnsPolicyFaults.ps1` on SRV-DNS02, then the matrix on both clients. Evidence commands:

```powershell
Get-DnsServerClientSubnet
Get-DnsServerQueryResolutionPolicy | Format-Table Name, Action, ProcessingOrder, IsEnabled -AutoSize
Get-DnsServerQueryResolutionPolicy -ZoneName app.example.com | Format-List Name, ProcessingOrder, Criteria, Content
Get-DnsServerZoneScope -ZoneName app.example.com
Get-DnsServerResourceRecord -ZoneName app.example.com -ZoneScope BranchScope
Get-DnsServerRecursionScope
Get-DnsServerResponseRateLimiting; Get-DnsServerResponseRateLimitingExceptionlist
Set-DnsServerDiagnostics -Answers $true -Queries $true -ReceivePackets $true   # analytic logging alternative: Microsoft-Windows-DNSServer/Analytical
```

Record symptom → evidence → cause → fix per fault; re-run the matrix after each fix (faults hide each other).

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | CL01: www → 10.0.100.21; CL02: www → 10.0.100.22 | Matrix line 1 on both clients |
| 2 | partner.example.net → 10.0.100.30 from both sites | Matrix line 2 |
| 3 | dc01.corp.example.com resolves through recursion from both sites | Matrix line 3 |
| 4 | tracker.ads.example.net gets no answer | Matrix line 4 |
| 5 | 30-query burst: 0 failures from both sites; RRL still enabled with an exception list | Matrix line 5; `Get-DnsServerResponseRateLimiting` |
| 6 | No policy named AllSitesDefault; BRANCH subnet is 10.0.100.128/25 | Evidence commands |

## 10. Expected Output

Representative output (healthy and during faults).

```text
PS CL02> .\Test-DnsPolicyMatrix.ps1 -Site Branch          # healthy
Check                                   Answer        Result
-----                                   ------        ------
www.app.example.com -> 10.0.100.22      10.0.100.22   PASS
partner.example.net resolves            10.0.100.30   PASS
dc01.corp.example.com via recursion     10.0.100.10   PASS
tracker.ads.example.net is blocked      (none)        PASS
Burst of 30 queries                     0 failed      PASS

PS CL02> .\Test-DnsPolicyMatrix.ps1 -Site Branch          # faults injected
www.app.example.com -> 10.0.100.22      10.0.100.20   FAIL
partner.example.net resolves            (none)        FAIL
dc01.corp.example.com via recursion     (none)        FAIL
tracker.ads.example.net is blocked      (none)        PASS
Burst of 30 queries                     21 failed     FAIL
```

## 11. Troubleshooting Scenarios

<details><summary>Fault 1 — BRANCH subnet shrunk to /26</summary>

`Get-DnsServerClientSubnet` shows BRANCH 10.0.100.128/26 (128–191); CL02 at .200 matches no policy and gets the default scope answer 10.0.100.20. `Set-DnsServerClientSubnet -Name BRANCH -Action REPLACE -IPv4Subnet 10.0.100.128/25`.

</details>

<details><summary>Fault 2 — catch-all policy ahead of the site policies</summary>

After fault 1, CL02 receives 10.0.100.21. Zone policy `AllSitesDefault` (criteria `ClientSubnet EQ,HQ,BRANCH`, processing order 1) sends everyone to HQScope; first match wins. Remove it (or move it below the site policies).

</details>

<details><summary>Fault 3 — record missing in BranchScope</summary>

After fault 2, CL02 gets no address: the branch policy matches but the `www` A record is absent in `BranchScope` (`Get-DnsServerResourceRecord -ZoneScope BranchScope`). Records in the default scope are not used as a fallback. Re-add `www` 10.0.100.22 to BranchScope.

</details>

<details><summary>Fault 4 — block list too broad</summary>

`BlockAds` now has `FQDN EQ,*.example.net`, so the partner portal is silently ignored too (client times out). Restore `EQ,*.ads.example.net`. Prefer `DENY` (REFUSED) over `IGNORE` when you want faster, visible failures; `IGNORE` hides the block from users.

</details>

<details><summary>Fault 5 — recursion policy on the wrong interface</summary>

Default recursion scope `.` has recursion disabled; `RecursionInternal` should enable it for queries arriving on 10.0.100.13 but now matches 10.0.100.31, which the server does not own. Corporate names fail with REFUSED/SERVFAIL. Set `ServerInterfaceIP EQ,10.0.100.13`.

</details>

<details><summary>Fault 6 — hostile RRL profile</summary>

Burst queries fail: RRL is at 1 response/s with LeakRate 0 and TruncateRate 0 (no leaked or truncated replies to let legitimate clients retry) and the exception list is gone. Restore 10/10/5 s, LeakRate 3, TruncateRate 2 and the `LabClients` exception list; consider `-Mode LogOnly` when tuning.

</details>

## 12. Final Solution

Re-running `Initialize-DnsPolicyLab.ps1` restores the healthy design: client subnets HQ /25 and BRANCH /25; zone
policies HQToHQ (1) and BranchToBranch (2) with `www` in each scope; server policies BlockAds (`*.ads.example.net`,
IGNORE) and RecursionInternal (interface 10.0.100.13 → InternalRecursion); RRL 10/s with exception list.

## 13. Lessons Learned

- Policies are evaluated server-level first, then zone-level, each by processing order — first match wins.
- A scoped answer needs the record in that scope; the default scope is not a fallback.
- Client-subnet objects are configuration: a wrong mask silently changes who matches.
- Block lists and recursion policies fail quietly (`IGNORE`, REFUSED); keep a positive and a negative test per policy.
- RRL protects against reflection, but needs leak/truncate rates and exceptions for known heavy clients.

## 14. Cleanup and Reset

1. Revert to the Task 1 checkpoints, or re-run `Initialize-DnsPolicyLab.ps1` on SRV-DNS02.
2. To remove the lab completely from SRV-DNS02: remove all query resolution policies, client subnets, the `InternalRecursion` scope (re-enable recursion on `.`), zones `app.example.com` and `example.net`, and set `Set-DnsServerResponseRateLimiting -Mode Disable`.
3. Turn off diagnostic logging if you enabled it (`Set-DnsServerDiagnostics -All $false`).
