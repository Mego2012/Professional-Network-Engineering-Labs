# Lab 05-01 — Two-Site Hyper-V Replication with Re-IP, Failover Plan, Failover and Failback

**Scope:** Exam — VMCE+ (VBR v13; Veeam Recovery Orchestrator concepts). Also valid for v12 (legacy VMCE v12).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-05-01-hyperv-replication-failover` |
| Track / Module | Veeam — [05 Replication and Disaster Recovery](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — two-site replication with re-IP, failover plan and failback |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 (Community Edition or free trial); Windows Server evaluation (180-day, free); Ubuntu Server 24.04 (free) for RTR01; ~48 GB RAM |
| Exam mapping | VMCE+ — replication, failover/failback, failover plans, DR planning |
| Validation status | Static review — scripts written against the Veeam PowerShell reference, not executed |

## 1. Objective

- Build a DR site (10.1.100.0/24) with its own backup server **VBRDR01**, Hyper-V host **HV02** and DC/DNS **DC04**.
- Create replication job `RJ-HQ-TO-DR` for APP01 and FS01 with network mapping, **re-IP rules** and a 30-minute schedule.
- Create failover plan `FP-HQ` (FS01 first, then APP01).
- Simulate the loss of HQ, run the failover plan, update DNS, verify users can reach the applications.
- Fail back to HQ and commit; compare achieved RPO/RTO with targets.

## 2. Scenario

Corp's business continuity plan requires the order system (APP01) and file
shares (FS01) to be back within **1 hour (RTO)** with at most **30 minutes of
data loss (RPO)** if the HQ server room is lost. A small DR room at the branch
(site 1) has one Hyper-V host. You implement replication with Veeam and run
the first DR exercise.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| RTR01 | Router between HQ and DR (WAN simulator) | Ubuntu Server 24.04, `net.ipv4.ip_forward=1` | 1 / 1 GB | 1 |
| HV01 | HQ Hyper-V host, source proxy; nested APP01 (10.0.100.51), FS01 (10.0.100.52) | Windows Server 2025 Datacenter | 4 / 12 GB | 1 |
| DC01 | HQ DC/DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| VBRDR01 | DR backup server (owns replication), workgroup | Windows Server 2025 + VBR v13 (v12 works) | 4 / 8 GB | 1 |
| HV02 | DR Hyper-V host, target proxy | Windows Server 2025 Datacenter | 4 / 12 GB | 1 |
| DC04 | DR DC/DNS (additional DC of corp.example.com, always on) | Windows Server 2025 | 2 / 4 GB | 1 |
| LAB-SW, DR-SW | HQ and DR segments | Hyper-V private virtual switches | — | 2 |

DC04 is a normal additional DC at the DR site — AD is protected by AD
replication, not by Veeam replicas. This avoids booting replicated DCs next to
live ones.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["HQ — LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        HV01["HV01 10.0.100.41"]
        APP01["APP01 10.0.100.51 (nested)"]
        FS01["FS01 10.0.100.52 (nested)"]
        HV01 --- APP01
        HV01 --- FS01
    end
    subgraph DR["DR — DR-SW 10.1.100.0/24"]
        DC04["DC04 10.1.100.10"]
        VBRDR01["VBRDR01 10.1.100.40"]
        HV02["HV02 10.1.100.41<br/>APP01_replica / FS01_replica<br/>(after re-IP 10.1.100.51/.52)"]
    end
    RTR01["RTR01<br/>eth0 10.0.100.1<br/>eth1 10.1.100.1"]
    HQ -- "RTR01 eth0 - LAB-SW:port1" --- RTR01
    RTR01 -- "eth1 - DR-SW:port1" --- DR
    HV01 == "replication RCT changed blocks<br/>TCP 2500-3300" ==> HV02
    VBRDR01 -. "6160/6162/6163 control" .-> HV01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| RTR01 | eth0 | 10.0.100.1/24 | — | — |
| RTR01 | eth1 | 10.1.100.1/24 | — | — |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.1.100.10, 127.0.0.1 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 | Ethernet | 10.0.100.51/24 → DR 10.1.100.51/24 | 10.0.100.1 → 10.1.100.1 | 10.0.100.10, 10.1.100.10 → 10.1.100.10, 10.0.100.10 |
| FS01 | Ethernet | 10.0.100.52/24 → DR 10.1.100.52/24 | 10.0.100.1 → 10.1.100.1 | as APP01 |
| DC04 | Ethernet | 10.1.100.10/24 | 10.1.100.1 | 10.0.100.10, 127.0.0.1 |
| VBRDR01 | Ethernet | 10.1.100.40/24 | 10.1.100.1 | 10.1.100.10 |
| HV02 | Ethernet | 10.1.100.41/24 | 10.1.100.1 | 10.1.100.10 |

RTR01 netplan (`/etc/netplan/50-lab.yaml`) plus `sysctl -w net.ipv4.ip_forward=1`
(persist in `/etc/sysctl.d/90-lab.conf`):

```yaml
network:
  version: 2
  ethernets:
    eth0: {addresses: [10.0.100.1/24]}
    eth1: {addresses: [10.1.100.1/24]}
```

AD Sites: create site `DR` with subnet 10.1.100.0/24 and place DC04 in it.

## 6. VLAN Table

Not applicable — each site is one untagged segment; RTR01 routes between them. On HV02 create external switch `DR-SW` (same name as the mapping target) bound to its NIC with MAC spoofing enabled on the physical host.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Test-DrSiteReadiness.ps1](scripts/Test-DrSiteReadiness.ps1) | VBRDR01 | Ping, Veeam ports to HV01/HV02, DNS via DC04, time offset |
| [scripts/Get-VbrReplicaStatus.ps1](scripts/Get-VbrReplicaStatus.ps1) | VBRDR01 | Replicas, newest point age vs RPO, recent sessions, failover plans |
| [scripts/Update-DrDnsRecord.ps1](scripts/Update-DrDnsRecord.ps1) | DC04 | Runbook DNS step: A records to DR (or HQ) addresses, TTL 300 s |

## 8. Implementation Steps

**Task 1 — DR site.** Build RTR01, DC04 (promote as additional DC in site `DR`),
HV02 (Hyper-V, external switch `DR-SW`) and VBRDR01 (VBR installation as in
lab 01-01, workgroup). On DC01 lower the TTL of `app01` and `fs01` A records to
300 s. On VBRDR01 store `CORP\svc-vbr-hv` and add **both** HV01 and HV02 as
managed Hyper-V hosts. Run `.\Test-DrSiteReadiness.ps1` → all `OK True`.

**Task 2 — Replication job** (*Home → Replication Job → Virtual machine → Hyper-V*):

1. Name `RJ-HQ-TO-DR`; tick **Separate virtual networks (enable network
   mapping)** and **Different IP addressing scheme (enable re-IP)**.
2. VMs: APP01, FS01 from HV01. Destination host HV02, path `D:\Replicas`,
   replica name suffix `_replica`.
3. *Network*: map source `NESTED-SW` → target `DR-SW`.
4. *Re-IP*: source `10.0.100.*` mask 255.255.255.0 → target `10.1.100.*`,
   mask 255.255.255.0, gateway 10.1.100.1, DNS 10.1.100.10 and 10.0.100.10.
5. *Job settings*: restore points to keep 8; repository for replica metadata
   on VBRDR01; source proxy HV01 (on-host), target proxy HV02.
6. *Guest processing*: application-aware with `CORP\svc-vbr-guest`.
7. *Schedule*: periodically every **30 minutes**. Run it.

**Task 3 — Failover plan** (*Home → Failover Plan → Hyper-V*): `FP-HQ`,
add FS01 (boot delay 60 s) then APP01 (boot delay 60 s); post-failover script
(optional) to call `Update-DrDnsRecord.ps1` remotely.

**Task 4 — Pre-failover checks.** `.\Get-VbrReplicaStatus.ps1 -RpoMinutes 30`
→ both VMs `RpoMet True`. Create a test file `\\fs01\Finance\before-dr.txt`
and note the time.

**Task 5 — Simulate HQ loss.** Shut down APP01 and FS01 on HV01 and
disconnect RTR01 `eth0` (or stop HV01). Note the time (RTO clock starts).

**Task 6 — Failover.** *Home → Failover Plans → FP-HQ → Start* → choose the
latest restore point. Watch FS01_replica and APP01_replica power on, state
`Failover`. In the replica console run `Get-NetIPConfiguration` → 10.1.100.5x.

**Task 7 — DNS and validation.** On DC04:

```powershell
.\Update-DrDnsRecord.ps1 -Direction Failover -WhatIf
.\Update-DrDnsRecord.ps1 -Direction Failover
```

From a DR client: `Resolve-DnsName app01.corp.example.com` → 10.1.100.51;
open `\\fs01\Finance` (file from Task 4 present if it was created before the
last replication run). Stop the RTO clock. Write some new data on FS01_replica.

**Task 8 — Failback.** Reconnect HQ (RTR01 eth0, HV01 up — original VMs stay
off). *Home → Replicas → Active → FS01_replica, APP01_replica → Failback to
production → original VM*: changes are synchronised back, originals start at HQ
(state `Failback`). Validate, then `Update-DrDnsRecord.ps1 -Direction Failback`
and **Commit failback**. Replication resumes on schedule.

## 9. Verification

| Check | Proves |
|---|---|
| `Test-DrSiteReadiness.ps1` | DR infrastructure reachable, ports open, time in sync |
| `Get-VbrReplicaStatus.ps1 -RpoMinutes 30` | Replicas exist and meet RPO |
| On HV02 `Get-VMSnapshot -VMName APP01_replica` | Restore points as checkpoints |
| Replica `Get-NetIPConfiguration` during failover | Re-IP applied |
| `Resolve-DnsName app01.corp.example.com -Server 10.1.100.10` | DNS points to DR address |
| Console state `Ready` after commit | Failback completed and replication resumed |
| Exercise log | RTO achieved (Task 5→7) and data loss (RPO) documented |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Get-VbrReplicaStatus.ps1 -RpoMinutes 30 | Format-Table -AutoSize
Job         VM    Points NewestPoint         AgeMinutes RpoMet
---         --    ------ -----------         ---------- ------
RJ-HQ-TO-DR APP01      8 2026-12-04 14:30:41         12   True
RJ-HQ-TO-DR FS01       8 2026-12-04 14:31:05         11   True
```

```text
PS C:\> Get-NetIPConfiguration      # inside APP01_replica after failover
InterfaceAlias       : Ethernet
IPv4Address          : 10.1.100.51
IPv4DefaultGateway   : 10.1.100.1
DNSServer            : 10.1.100.10
                       10.0.100.10
```

```text
PS C:\Lab> .\Update-DrDnsRecord.ps1 -Direction Failover
Host                   Old         New         Direction
----                   ---         ---         ---------
app01.corp.example.com 10.0.100.51 10.1.100.51 Failover
fs01.corp.example.com  10.0.100.52 10.1.100.52 Failover
```

## 11. Troubleshooting Scenarios

### Fault A — Re-IP rule missing

- **Break it:** before Task 6 remove the re-IP rule from `RJ-HQ-TO-DR` (or set the source mask to `10.0.200.*`).
- **Symptoms:** replicas boot but are unreachable; ping to 10.1.100.51 fails; inside the guest the IP is still 10.0.100.51 with gateway 10.0.100.1.
- **Diagnose:** replica console `Get-NetIPConfiguration`; failover session log has no re-IP step; job settings show no rule.
- **Root cause:** without a matching re-IP rule Veeam does not change the guest IP configuration. See [TS-VBR-005](../../../../troubleshooting/veeam/TS-VBR-005-replica-failover-wrong-ip/README.md).
- **Fix:** *Undo failover*, add the rule to the job (re-IP is applied by the failover operation from the job's settings), then fail over again — during a real disaster with no time to undo, set the IP manually in the replica console and fix the job afterwards.

### Fault B — Network mapping missing

- **Break it:** remove the mapping NESTED-SW → DR-SW.
- **Symptoms:** replica NICs are not connected (no switch named NESTED-SW on HV02) — link down in the guest.
- **Diagnose:** `Get-VMNetworkAdapter -VMName APP01_replica` on HV02 → `SwitchName` empty.
- **Fix:** add the mapping and rerun the job; for the current failover connect the adapter manually: `Connect-VMNetworkAdapter -VMName APP01_replica -SwitchName DR-SW`.

### Fault C — Backup server lost with HQ

- **Discussion fault:** in a variant where VBR01 at HQ owns replication, stop VBR01 and try to fail over.
- **Symptom:** no console available to start failover.
- **Lesson:** replication must be owned by a backup server at the DR site (this lab's design) or a standby server with an offsite configuration backup.

## 12. Final Solution

- DR site: RTR01 routing, DC04 (site DR), HV02 with `DR-SW`, VBRDR01 owning replication — readiness by [Test-DrSiteReadiness.ps1](scripts/Test-DrSiteReadiness.ps1).
- `RJ-HQ-TO-DR`: APP01, FS01 → HV02, mapping NESTED-SW→DR-SW, re-IP 10.0.100.* → 10.1.100.* (GW 10.1.100.1, DNS 10.1.100.10/10.0.100.10), 8 points, every 30 min, AAP.
- Failover plan `FP-HQ` (FS01 → APP01, 60 s delays); runbook DNS step [Update-DrDnsRecord.ps1](scripts/Update-DrDnsRecord.ps1); RPO monitoring [Get-VbrReplicaStatus.ps1](scripts/Get-VbrReplicaStatus.ps1).

## 13. Lessons Learned

- DR is a process: replicas, re-IP, DNS, AD at DR, credentials and a runbook all have to work together.
- Re-IP and network mapping are defined **before** the disaster; test them with every exercise.
- Lower DNS TTLs in advance; failover without DNS changes looks like a failed failover to users.
- Keep AD at the DR site as a live DC instead of replicating DCs.
- Measure RTO/RPO in exercises and report them; Veeam Recovery Orchestrator automates testing and produces this evidence for auditors.

> **ملاحظة:** بدون قواعد Re-IP تعمل النسخ في موقع التعافي بعناوين الموقع الرئيسي ولا يمكن الوصول إليها.

## 14. Cleanup and Reset

1. Finish any open failover: *Undo failover* or complete *Failback → Commit failback* so that production VMs run at HQ.
2. Disable `RJ-HQ-TO-DR`; keep it for lab 05-03, or delete it with *Delete from disk* to remove the replica VMs on HV02.
3. Delete failover plan `FP-HQ` if not needed and remove the DNS changes made by `Update-DrDnsRecord.ps1` (point records back to 10.0.100.x).
4. Or revert both sites to their pre-lab checkpoints.
