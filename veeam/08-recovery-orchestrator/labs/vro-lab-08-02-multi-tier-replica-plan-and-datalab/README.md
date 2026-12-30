# Lab 08-02 — Multi-Tier Replica Plan with vSphere Tags, Ordered Recovery Groups, Verification Steps and a DataLab Test with a Domain Controller Lab Group

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Scale, Automate, Secure*, Veeam Recovery Orchestrator 13).

| Item | Value |
|---|---|
| Lab ID | `vro-lab-08-02-multi-tier-replica-plan-and-datalab` |
| Track / Module | Veeam — [08 Veeam Recovery Orchestrator](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — application dependencies, isolated testing, injected faults with an answer key |
| Difficulty | Advanced |
| Estimated time | 300 minutes |
| Platforms | VMware Workstation (nested ESXi), Hyper-V (nested), GNS3 (via tools/gns3_lab.py) |
| Requirements | VRO01 from lab 08-01; vSphere 8 (vCenter + 2 nested ESXi, evaluation or VMUG Advantage licences if available to you); VBRDR01 with VBR v13; Windows evaluation VMs; Python 3 |
| Exam mapping | VMCE+ 3.1–3.7 (Orchestrator course content blocks — course outline, not exam objectives) |
| Validation status | Static review — product steps not executed. `plan_order.py` was run on `app-map-sample.json` (Python 3.13); its output below is real |

## 1. Objective

- Turn an application dependency map into a recovery order and an RTO estimate **before** building the plan.
- Use **vSphere tags** so that Orchestrator creates recovery groups (*Category – Tag*) automatically, and understand the synchronisation delay.
- Build a **replica plan** with ordered groups, a **parallel** web tier, **critical** verification steps, *On critical error* behaviour and **reprotection** from a template job.
- Create a **DataLab** from a VBR virtual lab with a **domain controller lab group**, run a readiness check, a malware flag scan and an on-demand **DataLab test**.
- Diagnose five injected faults with measurable success criteria.

## 2. Scenario

The ERP system has three tiers: SQL Server on DB01, an application service on APP01 and two IIS front ends (WEB01,
WEB02). It is replicated every hour to the DR site with VBR. The business accepts **RPO 1 hour, RTO 60 minutes**.
The previous DR test failed because the web servers started before the database and the application service crashed
without Active Directory. You must deliver a plan that recovers in the right order, proves each tier works, and can be
tested every week without touching production.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| RTR01 | WAN router HQ ↔ DR | Ubuntu Server 24.04 with IP forwarding | 1 / 1 GB | 1 |
| VRO01 | Orchestrator | Windows Server 2025 + Orchestrator 13 | 4 / 16 GB | 1 |
| VCSA01 | vCenter | vCenter Server Appliance 8 (tiny) | 2 / 14 GB | 1 |
| ESX01 | HQ host: DB01, APP01, WEB01, WEB02 | Nested ESXi 8 | 8 / 32 GB | 1 |
| ESX02 | DR host: replicas, virtual lab | Nested ESXi 8 | 8 / 32 GB | 1 |
| VBRDR01 | DR backup server + agent | Windows Server 2025 + VBR v13 | 4 / 8 GB | 1 |
| DC01 | AD DS, DNS (backed up by BJ-DC for the lab group) | Windows Server 2025 | 2 / 4 GB | 1 |
| ADM01 | Browser, Python | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW, DR-SW | Site segments | Virtual switches / port groups | — | 2 |

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["HQ 10.0.100.0/24"]
        DC01["DC01 .10"]
        VRO01["VRO01 .66"]
        VCSA01["VCSA01 .67"]
        ESX01["ESX01 .68<br/>DB01 .70 APP01 .51<br/>WEB01 .71 WEB02 .72"]
        ADM01["ADM01 .30"]
    end
    subgraph DR["DR 10.1.100.0/24"]
        VBRDR01["VBRDR01 .40<br/>RJ-ERP, BJ-DC, VL-DR<br/>Orchestrator agent"]
        ESX02["ESX02 .68<br/>replicas re-IP 10.1.100.x<br/>virtual lab VL-DR (isolated)"]
    end
    RTR01["RTR01<br/>10.0.100.1 / 10.1.100.1"]
    HQ --- RTR01 --- DR
    VRO01 -- "8888" --> VBRDR01
    VRO01 -- "443" --> VCSA01
    ESX01 -. "RJ-ERP hourly" .-> ESX02
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| RTR01 | eth0 / eth1 | 10.0.100.1/24 / 10.1.100.1/24 | — | — |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 | Ethernet | 10.0.100.51/24 (replica 10.1.100.51) | 10.0.100.1 | 10.0.100.10 |
| VRO01 | Ethernet | 10.0.100.66/24 | 10.0.100.1 | 10.0.100.10 |
| VCSA01 | Ethernet | 10.0.100.67/24 | 10.0.100.1 | 10.0.100.10 |
| ESX01 | vmk0 | 10.0.100.68/24 | 10.0.100.1 | 10.0.100.10 |
| DB01 | Ethernet | 10.0.100.70/24 (replica 10.1.100.70) | 10.0.100.1 | 10.0.100.10 |
| WEB01 | Ethernet | 10.0.100.71/24 (replica 10.1.100.71) | 10.0.100.1 | 10.0.100.10 |
| WEB02 | Ethernet | 10.0.100.72/24 (replica 10.1.100.72) | 10.0.100.1 | 10.0.100.10 |
| VBRDR01 | Ethernet | 10.1.100.40/24 | 10.1.100.1 | 10.0.100.10 |
| ESX02 | vmk0 | 10.1.100.68/24 | 10.1.100.1 | 10.0.100.10 |

## 6. VLAN Table

| Network | Use |
|---|---|
| `PG-HQ` (untagged, LAB-SW) | HQ production |
| `PG-DR` (untagged, DR-SW) | DR production after failover |
| `VL-DR isolated` (created by the virtual lab, no uplink) | DataLab tests — masquerade addresses through the proxy appliance |

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/plan_order.py](scripts/plan_order.py) | ADM01 | Orders recovery groups from a dependency map, detects cycles, estimates plan RTO (sequence vs parallel) |
| [scripts/app-map-sample.json](scripts/app-map-sample.json) | — | ERP dependency map with recovery/verification minutes per VM |

## 8. Implementation Steps

### Part A — Design first (topic 3.4)

1. Time one manual boot + service start of each VM (or estimate) and fill `app-map.json` from the sample.
   Run `python plan_order.py app-map.json`. The design must MEET the 60-minute target; if not, change the web tier to
   parallel or reduce verification timeouts and rerun. Keep the output for the change record.

### Part B — Replication, virtual lab and tags (topics 3.2, 3.5)

2. On VBRDR01: replica job `RJ-ERP` (DB01, APP01, WEB01, WEB02) to ESX02, hourly, **re-IP** rule 10.0.100.x →
   10.1.100.x, network mapping `PG-HQ` → `PG-DR`. Backup job `BJ-DC` for DC01. Virtual lab `VL-DR` on ESX02 with a
   proxy appliance and an isolated network mapped from `PG-HQ` and `PG-DR`.
3. In vCenter create tag category `DR-App` (one tag per object) with tags `ERP-DB`, `ERP-APP`, `ERP-WEB` and assign
   them to DB01, APP01, WEB01/WEB02.
4. In Orchestrator: *Infrastructure* → connect VCSA01; *Deploy Agent* → `vbrdr01.corp.example.com`. Wait 15 minutes.
   Tags arrive through the embedded Veeam ONE; to avoid the >3 h wait open `https://vro01.corp.example.com:1239/` →
   *Configuration → Data Collection → Start report data collection*.
5. Check the recovery groups `DR-App – ERP-DB`, `DR-App – ERP-APP`, `DR-App – ERP-WEB` and the job group `RJ-ERP`. Add
   the three tag groups, template job (a copy of `RJ-ERP` called `TPL-REPROTECT`), credentials `CORP\svc-sqlcheck`
   (SQL login for verification) and the DataLab to scope `ERP` in *Inventory Access*.

### Part C — Replica plan with dependencies (topics 3.3, 3.4)

6. As Plan Author: *Add → Replica plan* `ERP - replica failover`; groups in this order: ERP-DB, ERP-APP, ERP-WEB;
   **RPO 60 min, RTO 60 min**; contacts.
7. Group options: ERP-DB — sequence, *On critical error: halt*; ERP-APP — sequence, halt; ERP-WEB — **parallel, max 2**,
   continue on error (one web node is enough to serve). ERP-WEB: **Reprotect group** with `TPL-REPROTECT`.
8. Steps: DB01 — *Process Replica VM*, *Check VM Heartbeat*, *Verify SQL Port*, *Verify SQL Database* (critical, SQL
   credentials, database `ERPDB`); APP01 — *Check VM Heartbeat*, *Start Service* `ERP-API`; WEB01/WEB02 — *Verify Web
   Site (IIS)* on `http://%target_vm_ip%/health`. Pre-plan: *Veeam Job Actions* → **stop** `RJ-ERP`, critical.
   Post-plan: *Send Email*.
9. Save, **Enable**, run **Check** (readiness) and publish the **Plan Definition Report**.

### Part D — DataLab test and malware scan (topic 3.6)

10. *Administration → DataLabs*: connect `VL-DR`, assign to scope `ERP`. Create lab group `DC-LAB` with DC01 from
    `BJ-DC`, step **Prepare VM as Domain Controller** (it runs first), then *Check Networks*, *Verify Domain Controller
    Port*, *Verify Global Catalog Port*.
11. Run an on-demand **malware scan** of the plan (replica plans: restore point malware **flag** check).
12. *Run Lab Test*: DataLab `VL-DR`, lab group `DC-LAB`, plan `ERP - replica failover`. Watch Pre-plan *Veeam Job
    Actions* — decide whether stopping `RJ-ERP` during a **test** is wanted; if not, set *Run Step During a DataLab Test*
    to **No** for that step. Download the **DataLab Test** report; plan state should be VERIFIED.

### Part E — Inject and fix (answer key in section 11)

13. Apply faults A–E one at a time, record symptoms and time to diagnose, then fix.

## 9. Verification

| # | Criterion (measurable) | Check |
|---|---|---|
| 1 | `plan_order.py` estimate ≤ 60 min and no design error | Script output |
| 2 | Three tag-based recovery groups visible in scope `ERP` | Plan wizard |
| 3 | Readiness check: 0 errors | Readiness Check report |
| 4 | Malware scan: no MALWARE ISSUE | Plan state / scan report |
| 5 | DataLab test: all critical steps Success; achieved RTO ≤ 60 min | DataLab Test report |
| 6 | Plan state VERIFIED, mode ENABLED | *Recovery Plans* |
| 7 | 5/5 faults diagnosed; each with root cause written | Notebook vs answer key |

## 10. Expected Output

Script output (real run on the sample file):

```text
> python plan_order.py app-map-sample.json
 #  group            mode        crit     min    cum  machines
 1  Database         sequence    yes     14.0   20.0  DB01
 2  Application      sequence    yes     11.0   31.0  APP01
 3  Web              parallel/2  no       9.0   40.0  WEB01, WEB02
estimated RTO 40.0 min, target 60 min: MEETS
```

`cum` includes the 6 minutes of pre/post-plan steps from the map. Representative DataLab summary:

```text
DataLab Test Report - ERP - replica failover        (representative)
Lab group DC-LAB: DC01  Prepare VM as Domain Controller  Success
ERP-DB:  DB01   Verify SQL Database   Success  (critical)
ERP-APP: APP01  Start Service ERP-API Success
ERP-WEB: WEB01, WEB02 Verify Web Site (IIS) Success
Achieved RTO 38 min (target 60 min)   Result: Success
```

## 11. Troubleshooting Scenarios

| Fault | Break it | Symptoms | Answer key |
|---|---|---|---|
| A — VM missing from its group | Create WEB03, tag it `ERP-WEB`, test immediately | WEB03 not in the plan | Tag sync goes through the embedded Veeam ONE and can take >3 h; force report data collection (1239) — and add WEB03 to `RJ-ERP`, a tag alone does not replicate it |
| B — Application fails verification | Move ERP-APP above ERP-DB | `Start Service ERP-API` fails/times out | Wrong dependency order; restore the order designed in Part A |
| C — Every VM fails in the DataLab | Remove lab group `DC-LAB` from the test | Services needing AD fail; heartbeat OK | DataLab needs a DC in a lab group with *Prepare VM as Domain Controller* |
| D — Plan halts at DB01 | Change `svc-sqlcheck` password in AD only | *Verify SQL Database* (critical) fails → HALTED | Update the credential in Orchestrator; readiness check would have caught missing credentials, not a wrong password |
| E — Malware issue | In VBR mark DB01's latest replica point as Suspicious/Infected (malware detection *Mark as infected*) | Scan → MALWARE WARNING/ISSUE | Investigate; choose an earlier clean point or mark clean only with evidence (lab 06-03) |

## 12. Final Solution

- Design: [plan_order.py](scripts/plan_order.py) output with DB → APP → WEB (parallel/2), estimate 40 min.
- vSphere tags `DR-App: ERP-DB / ERP-APP / ERP-WEB`; replica job `RJ-ERP` with re-IP; template job `TPL-REPROTECT`.
- Plan `ERP - replica failover`: ordered groups, critical SQL verification, IIS checks, Veeam Job Actions pre-step (skipped in tests), reprotect web tier, ENABLED and VERIFIED.
- DataLab `VL-DR` with default lab group `DC-LAB` (Prepare VM as Domain Controller first); DataLab Test report archived.

## 13. Lessons Learned

- Dependencies are designed on paper (or in a script) first; Orchestrator only executes the order you give it.
- Tags make DR membership self-service, but replication membership is still a VBR job decision — check both.
- A DataLab test without a domain controller tests nothing that matters for Windows applications.
- Decide per step whether it runs during tests: stopping production replication during a test is rarely wanted.

## 14. Cleanup and Reset

1. Power off the DataLab (Orchestrator powers it off after the test; check in VBR) and **reset** the plan.
2. Remove WEB03 and its tag; restore group order and the SQL credential; clear any malware marks you set for Fault E (with a note).
3. Keep the plan, DataLab and lab group for lab 08-03.
