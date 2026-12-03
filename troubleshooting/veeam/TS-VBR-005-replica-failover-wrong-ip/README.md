# TS-VBR-005 — DR test: replicas start at the DR site but nobody can reach them

| Item | Value |
|---|---|
| Domain | Backup and recovery (Veeam Backup & Replication) |
| Difficulty | Intermediate |
| Systems | VBRDR01, HV02 (DR), APP01_replica, FS01_replica, DC04, RTR01 — VBR v12/v13 on Hyper-V |
| Related lab | [Lab 05-01 — Two-Site Hyper-V Replication](../../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-01-hyperv-replication-failover/README.md) |
| Related module | [Veeam 05 — Replication and Disaster Recovery](../../../veeam/05-replication-and-disaster-recovery/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    subgraph DR["DR site — DR-SW 10.1.100.0/24"]
        DC04["DC04 10.1.100.10"]
        VBRDR01["VBRDR01 10.1.100.40"]
        HV02["HV02 10.1.100.41"]
        APPR["APP01_replica<br/>still 10.0.100.51 GW 10.0.100.1"]
        FSR["FS01_replica<br/>still 10.0.100.52"]
        HV02 --- APPR
        HV02 --- FSR
    end
    RTR01["RTR01 10.1.100.1"] --- DR
    CL["DR client 10.1.100.80"] -. "ping 10.1.100.51 fails" .-> APPR
```

> **Ticket #8302 (DR exercise lead):** "Failover plan FP-HQ finished with
> *Success* at 10:14, both VMs are running on HV02, but the order app and the
> file share are unreachable. RTO clock is running."

## Symptoms

| Works | Does not work |
|---|---|
| Failover plan completed, replicas in state *Failover*, powered on | Ping/SMB/HTTP to 10.1.100.51 and .52 fail |
| Replica consoles (Hyper-V Manager) show Windows logged in | Replicas cannot reach DC04 or the gateway |
| DR infrastructure (DC04, VBRDR01, HV02) reachable | Users cannot open `\\fs01\Finance` or the order app |

## Diagnostic Commands

**1. Inside the replica** (Hyper-V console of APP01_replica)

```text
PS C:\> Get-NetIPConfiguration
InterfaceAlias       : Ethernet
IPv4Address          : 10.0.100.51
IPv4DefaultGateway   : 10.0.100.1
DNSServer            : 10.0.100.10
                       10.1.100.10
```

The guest still has its HQ configuration on the DR segment.

**2. Is the NIC connected to the right switch?** (HV02)

```text
PS C:\> Get-VMNetworkAdapter -VMName APP01_replica | Select-Object VMName, SwitchName, Status
VMName        SwitchName Status
------        ---------- ------
APP01_replica DR-SW      {Ok}
```

Network mapping worked — this is an addressing problem, not a switch problem.

**3. Failover session log** (console, *Home → Last 24 hours → FP-HQ*): no
re-IP step listed for either VM (representative: "Powering on replica VM",
"Waiting for heartbeat", but no "Applying re-IP rules").

**4. Job settings** — *Replicas → RJ-HQ-TO-DR → Edit → Re-IP*:

```text
Source IP 10.0.10.*  / 255.255.255.0  ->  Target 10.1.100.* / 255.255.255.0  GW 10.1.100.1  DNS 10.1.100.10, 10.0.100.10
```

See [broken/RJ-HQ-TO-DR-network-settings.json](broken/RJ-HQ-TO-DR-network-settings.json).

## Root Cause Analysis

Re-IP rules are applied by the failover operation to Windows guests whose
current address matches the **source** pattern. The rule was typed as
`10.0.10.*` instead of `10.0.100.*`; neither 10.0.100.51 nor 10.0.100.52
matched, so Veeam left the guest configuration untouched. The replicas booted
with HQ addresses and an HQ gateway in the 10.1.100.0/24 segment: no
communication beyond the (non-existent) local 10.0.100.0/24 subnet was possible.
The job never showed an error because a non-matching rule is not a
configuration error — it was simply never tested in a failover.

## Correction

**During the exercise (RTO running):**

- Preferred: *Undo failover* for the plan, fix the rule (below), start the plan again.
- If undo is not acceptable (real disaster): set the IPs through PowerShell
  Direct on HV02 —
  [fixed/Set-ReplicaGuestIp.ps1](fixed/Set-ReplicaGuestIp.ps1):
  ```powershell
  .\Set-ReplicaGuestIp.ps1 -VMName APP01_replica -IPAddress 10.1.100.51 -WhatIf
  .\Set-ReplicaGuestIp.ps1 -VMName APP01_replica -IPAddress 10.1.100.51
  .\Set-ReplicaGuestIp.ps1 -VMName FS01_replica  -IPAddress 10.1.100.52
  ```

**Permanent fix:** edit `RJ-HQ-TO-DR` → *Re-IP*: source `10.0.100.*` /
255.255.255.0 → target `10.1.100.*`, gateway 10.1.100.1, DNS 10.1.100.10,
10.0.100.10 — [fixed/RJ-HQ-TO-DR-network-settings.json](fixed/RJ-HQ-TO-DR-network-settings.json).
Then update DNS (`Update-DrDnsRecord.ps1 -Direction Failover` on DC04, lab 05-01).

## Verification

| Check | Expected |
|---|---|
| New test failover → replica `Get-NetIPConfiguration` | 10.1.100.51 / GW 10.1.100.1 / DNS 10.1.100.10 |
| Failover session log | Re-IP step present for each Windows replica |
| `Test-NetConnection 10.1.100.51 -Port 445` from a DR client | `True` |
| `Resolve-DnsName app01.corp.example.com -Server 10.1.100.10` | 10.1.100.51 |
| Undo failover / failback afterwards | Replicas back to *Ready*; HQ VMs unchanged |

## Lessons Learned

- Re-IP rules fail silently when they do not match; only a test failover proves them.
- Keep the DR addressing plan in the runbook and review job re-IP rules against it after every network change.
- Add DNS updates (and low TTLs) to the failover plan; re-IP without DNS still looks like an outage.
- Linux guests are not re-IP'd by Veeam — plan scripts or stretched networks for them.
- PowerShell Direct is a valuable emergency tool when a VM's network is wrong.

> **ملاحظة:** قاعدة Re-IP التي لا تطابق عنوان المصدر لا تُظهر أي خطأ؛ اختبر التعافي دائماً.
