# Lab 08-01 — Deploy Veeam Recovery Orchestrator 13: Scopes, Roles, MFA, VBR Agent, Hyper-V Recovery Location and a First Restore Plan

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Scale, Automate, Secure*, Veeam Recovery Orchestrator 13).

| Item | Value |
|---|---|
| Lab ID | `vro-lab-08-01-deploy-and-first-restore-plan` |
| Track / Module | Veeam — [08 Veeam Recovery Orchestrator](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first deployment and first plan, every step verified |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | Orchestrator 13 with a 30-day VDP Premium evaluation or NFR licence; VBR v13 with a Hyper-V backup of APP01 and DB01; Windows evaluation images; TOTP app; lab SMTP relay |
| Exam mapping | VMCE+ 3.1–3.7 (Orchestrator course content blocks — course outline, not exam objectives) |
| Validation status | Static review — product steps not executed; the PowerShell script was reviewed by reading only |

## 1. Objective

- Verify the Orchestrator deployment limits and network paths with a script, then install Orchestrator 13 on VRO01.
- Configure access: a scope, an Administrator group, a Plan Author and a Plan Operator, and **MFA** for every user.
- Deploy the **Orchestrator agent** to VBR01 and see backup jobs become **recovery groups**.
- Build a **Microsoft Hyper-V recovery location** whose network mapping isolates restored machines.
- Create a **restore plan** with two ordered groups and RTO/RPO targets, pass a **readiness check**, publish the **Plan Definition** report and run the restore.

## 2. Scenario

Auditors found that the ERP restore procedure is a 14-page Word document last used two years ago. Management bought
Veeam Data Platform Premium. Your first deliverable: Orchestrator in place, the ERP database and application server
in a restore plan that anyone with the Plan Operator role can run, and a report that proves the plan is ready — all
without touching production (restores go to an isolated virtual switch).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| VRO01 | Orchestrator server (all components) | Windows Server 2025 evaluation | 4 / 16 GB, 120 GB | 1 |
| VBR01 | Backup server | Windows Server 2025 + VBR v13 | 4 / 8 GB | 1 |
| HV01 | Hyper-V host, APP01 and DB01, switch `RECOVERY-ISO` | Windows Server 2025 Datacenter evaluation | 8 / 32 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| ADM01 | Browser | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        VRO01["VRO01 10.0.100.66<br/>Orchestrator + Web UI :9898<br/>embedded Veeam ONE, SQL Express, PostgreSQL"]
        VBR01["VBR01 10.0.100.40<br/>Orchestrator agent :8888<br/>job BJ-ERP (APP01, DB01)"]
        HV01["HV01 10.0.100.41<br/>APP01 .51 / DB01 .70<br/>RECOVERY-ISO (no uplink)"]
        DC01["DC01 10.0.100.10"]
        ADM01["ADM01 10.0.100.30"]
    end
    VRO01 -- "135/445/RPC deploy, 8888 agent" --> VBR01
    VBR01 -- "443" --> VRO01
    VRO01 -- "WMI / Hyper-V" --> HV01
    ADM01 -- "HTTPS 9898" --> VRO01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 (VM) | Ethernet | 10.0.100.51/24 | 10.0.100.1 | 10.0.100.10 |
| VRO01 | Ethernet | 10.0.100.66/24 | 10.0.100.1 | 10.0.100.10 |
| DB01 (VM) | Ethernet | 10.0.100.70/24 | 10.0.100.1 | 10.0.100.10 |

Restored copies keep their addresses but sit on `RECOVERY-ISO`, a private Hyper-V switch with no uplink.

## 6. VLAN Table

Not applicable — single untagged server segment; isolation uses a separate private virtual switch.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Test-VroPrerequisites.ps1](scripts/Test-VroPrerequisites.ps1) | VRO01 | Read-only check of OS, not-a-DC, no Veeam ONE/Enterprise Manager, DNS and ports to VBR01/HV01 (and 8888 after agent deployment) |

## 8. Implementation Steps

### Part A — Prepare and install (topic 3.1)

1. Create AD groups `CORP\GG-VRO-Admins`, `CORP\GG-VRO-Authors-ERP`, `CORP\GG-VRO-Operators-ERP` with one user each,
   and service accounts `CORP\svc-vro` (Orchestrator services) and `CORP\svc-vro-agent` (agent). Passwords are typed
   at the prompt. Grant `svc-vro-agent` local Administrator on VBR01 and the **Veeam Backup Administrator** role in
   VBR; make sure it is **not** subject to VBR MFA (Orchestrator cannot connect through an MFA-enforced account).
2. On VRO01 (domain member, Desktop Experience, not a DC): `.\Test-VroPrerequisites.ps1 -VbrServer vbr01.corp.example.com`.
   All PASS before you continue.
3. Run setup from the ISO with the default settings (local SQL Server Express — evaluation only — and local PostgreSQL
   for the embedded Veeam ONE reporting database), service account `svc-vro` (local Administrator, *Log on as a
   service*). Licence: your VDP Premium evaluation or NFR file.
4. Open `https://vro01.corp.example.com:9898/` from ADM01 and complete the initial configuration wizard: server name
   `VRO01 - HQ`, contact `dr-team@corp.example.com`.

### Part B — Access and MFA (topic 3.1)

5. *Administration → Scopes → Add* `ERP`. *Administration → Roles*: `GG-VRO-Admins` = Administrator (Default Scope);
   `GG-VRO-Authors-ERP` = **Plan Author** in `ERP`; `GG-VRO-Operators-ERP` = **Plan Operator** in `ERP`.
   Users also need *Allow log on locally* on VRO01 (domain GPO or local policy).
6. *Roles → Enable MFA*. Log on as each user, scan the QR code with the authenticator, confirm. Check that statuses
   are *Configured*. Note: keep two administrators so one can reset the other's MFA.
7. *Settings*: SMTP server (lab relay), report subscription to `dr-team@corp.example.com`; check report retention
   (defaults: full 1 year, summary 3 years) and set the UI inactivity timeout to 30 minutes.

### Part C — Connect VBR and build the recovery location (topics 3.2, 3.5)

8. *Administration → Infrastructure → Veeam Data Platform → Deploy Agent → Windows*: server `vbr01.corp.example.com`
   (DNS name, not IP), credentials `svc-vro-agent`. Wait up to 15 minutes for synchronisation, then rerun the
   prerequisites script with `-AgentInstalled` (TCP 8888 open). Note that VBR01 received the **Clean Room** role
   (first connected server).
9. *Infrastructure → Hyper-V*: connect HV01 (administrative account).
10. On HV01 create the private switch `RECOVERY-ISO`. In Orchestrator: *Recovery Locations → Add → Microsoft Hyper-V*:
    name `HQ-ISOLATED`, host HV01, storage path `D:\Recovered`, **network mapping** production switch → `RECOVERY-ISO`,
    backup server VBR01, backup file selection **Automatic**. Leave Instant VM Recovery off for now (you test it in Fault C).
11. *Inventory Access*: add to scope `ERP` the recovery group created from job `BJ-ERP`, the recovery location
    `HQ-ISOLATED` and the credentials needed by verification steps.

### Part D — First restore plan (topics 3.3, 3.4, 3.6)

12. As the Plan Author: *Recovery Plans → Add → Restore plan* `ERP - restore (isolated)`; contacts; recovery groups:
    create two **custom groups** `ERP-DB` (DB01) and `ERP-APP` (APP01) — or use the job group and order machines;
    location `HQ-ISOLATED`; **RPO 24 h, RTO 60 min**; default report template.
13. Edit the plan: order `ERP-DB` before `ERP-APP`; group options: *Recover VMs in* sequence; *On critical error* halt.
    Add steps for DB01: *Check VM Heartbeat* and (if the isolated network has no DNS) skip port checks; for APP01:
    *Check VM Heartbeat*. Save and **Enable** the plan.
14. Run **Check** (readiness check). Fix anything red (credentials, location resources). Publish the **Plan Definition
    Report** (summary and full) and download both.
15. As the Plan Operator: **Run** the plan (retype your password). Watch the steps; afterwards confirm APP01 and DB01
    copies run on `RECOVERY-ISO` only. Download the **Plan Execution** report. **Reset** the plan when finished.

### Part E — Read the integration (topics 3.5, 3.7)

16. List in your notes which VBR objects Orchestrator used (job, restore points, mount server), what the agent does,
    what would change for a Linux VBR appliance (remote data collection in Host Management, Windows mount server), and
    one task you would automate later with a Custom Script step or the REST API.

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Prerequisite script: 0 FAIL before install; TCP 8888 open after agent deployment | Script output |
| 2 | Three users, three roles, MFA *Configured* for all | *Administration → Roles* |
| 3 | VBR01 connected, agent healthy, Clean Room role shown | *Administration → Infrastructure* |
| 4 | Plan Author in `ERP` sees only items added to the scope | Log on as author |
| 5 | Readiness check green; plan VERIFIED for the check | *Recovery Plans* |
| 6 | Plan Definition and Execution reports downloaded; restored VMs only on `RECOVERY-ISO` | Reports; Hyper-V Manager |
| 7 | Achieved RTO ≤ 60 min | Execution report / dashboard RTO pane |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Test-VroPrerequisites.ps1 -VbrServer vbr01.corp.example.com -AgentInstalled | Format-Table -AutoSize

Area     Item                                   Result Detail
----     ----                                   ------ ------
OS       Windows Server 2016-2025               PASS   Microsoft Windows Server 2025 Standard Evaluation
OS       64-bit                                 PASS   64-bit
OS       Not Server Core                        PASS   Desktop Experience
OS       Not a domain controller                PASS   DomainRole=3
Software No Veeam ONE / Enterprise Manager here PASS   none found
DNS      vbr01.corp.example.com                 PASS   10.0.100.40
TCP      vbr01.corp.example.com:135             PASS   open
TCP      vbr01.corp.example.com:445             PASS   open
TCP      vbr01.corp.example.com:8888            PASS   open
DNS      hv01.corp.example.com                  PASS   10.0.100.41
TCP      hv01.corp.example.com:135              PASS   open
TCP      hv01.corp.example.com:445              PASS   open
12 checks, 0 failed
```

```text
Plan: ERP - restore (isolated)     State: VERIFIED   Mode: ENABLED       (representative)
Readiness check  Groups 2  Machines 2  Errors 0  Warnings 0
RPO target 24 h  Achieved 9 h 12 min   RTO target 60 min  Estimated/achieved 31 min
```

## 11. Troubleshooting Scenarios

### Fault A — Agent deployment fails

- **Break it:** enforce VBR MFA for `svc-vro-agent`, or add VBR01 by IP address and change its IP later.
- **Symptoms:** *Deploy Agent* fails / server becomes unreachable after the IP change.
- **Fix:** use a service account without MFA (with the required roles) and DNS names; re-add the server if it was added by IP.

### Fault B — Plan Author cannot pick the recovery location

- **Break it:** remove `HQ-ISOLATED` from scope `ERP` in *Inventory Access*.
- **Symptoms:** location list empty in the plan wizard; readiness check fails on location.
- **Fix:** an Administrator adds the location (and credentials) to the scope; new scopes start empty.

### Fault C — Agent backup cannot be restored

- **Break it:** (analysis) add a Veeam Agent backup to the plan while the location has Instant VM Recovery disabled.
- **Symptoms:** readiness check / plan validation reports the location as unsuitable.
- **Fix:** enable **Instant VM Recovery** for the location — mandatory for Veeam Agent backups.

## 12. Final Solution

- VRO01: Orchestrator 13, MFA on, scope `ERP` with Plan Author / Plan Operator groups, SMTP and report subscription, 30-minute UI timeout.
- VBR01: Orchestrator agent, Clean Room role. HV01 connected; recovery location `HQ-ISOLATED` with network mapping to `RECOVERY-ISO`.
- Restore plan `ERP - restore (isolated)`: DB before APP, sequence, halt on critical error, RPO 24 h / RTO 60 min, readiness check green, Plan Definition + Execution reports archived.

## 13. Lessons Learned

- Orchestrator is only as good as the scope design: authors and operators see exactly what an Administrator gives them.
- Run the readiness check after every change — it is cheap and catches missing credentials and resources.
- An isolated network mapping lets you run a real restore plan without any production impact.
- The Plan Definition report replaces the outdated Word runbook — and is regenerated automatically every day.

## 14. Cleanup and Reset

1. **Reset** the plan; delete the restored VMs from HV01 (`Remove-VM` and their folders under `D:\Recovered`).
2. Keep VRO01, scopes, roles and the agent for labs 08-02 and 08-03.
3. If you stop here: disable MFA or delete the test users; remove the agent from VBR01 (*Infrastructure → Uninstall agent*); uninstall Orchestrator and its SQL Server/PostgreSQL instances.
