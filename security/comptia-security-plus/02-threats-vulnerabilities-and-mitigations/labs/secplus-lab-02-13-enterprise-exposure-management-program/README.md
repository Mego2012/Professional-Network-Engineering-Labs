# Lab 02-13 — Enterprise Exposure-Management Program

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-13-enterprise-exposure-management-program` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 300 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 + Python 3 (free); Greenbone/OpenVAS and nmap optional (free) |
| Exam mapping | CompTIA Security+ SY0-801 — 2.1.b, 2.3.f, 2.3.i, 2.3.l, 2.3.m, 2.3.o, 2.4.a–e, 2.4.h–o, 2.4.q–u |
| Validation status | Static review — `exposure_program.py` was **run here** with both configurations; section 10 is real output. No scanner was run |

## 1. Objective

- Combine **inventory, vulnerability, attack-surface, cloud, SaaS and supplier** data into one residual-risk view across
  four sites — the program-level counterpart of lab 02-07.
- Treat **data quality** (deduplication keys, stale scans, expired exceptions) as security controls.
- Turn scores into **remediation waves** with SLA due dates and defend the judgement calls a formula cannot make.

**Success criteria (measurable):** your repaired `config/inherited.json` prints `items: 21; wave counts: {1: 5, 2: 9, 3:
5, 4: 2}` with no NOTE line; your remediation plan gives an action and an owner for every wave-1 item and a
compensating control for VPN01 (no patch exists); you explain the six configuration faults in one sentence each.

## 2. Scenario

You inherit the vulnerability-management program of `corp.example.com` (HQ, branch BR1, a plant and a cloud account).
The quarterly risk report goes to the board next week; your predecessor's configuration says everything is under control.
The CISO asks you to verify the report before signing it.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| VMGT | Runs `exposure_program.py` (optional scanners) | Ubuntu 24.04, Python 3.10+ | Yes | 1 |
| SW1 | Management segment | Hypervisor internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph IN["data/"]
        A["assets.csv<br/>HQ · BR1 · PLANT"]
        F["findings.csv<br/>scanner + manual"]
        X["external-scan.csv<br/>attack surface"]
        C["cloud.json<br/>buckets · SGs · repos · SaaS · suppliers"]
        E["exceptions.csv<br/>risk acceptances"]
    end
    IN --> P["exposure_program.py<br/>dedupe -> score -> exceptions -> freshness -> waves"]
    CFG["config/*.json"] --> P
    P --> R["Board report<br/>residual exposure by site, waves, due dates"]
```

## 5. IP Addressing Table

| Address | Role |
|---|---|
| 10.2.99.70 | VMGT |
| 203.0.113.10–11 | HQ public services (VPN portal, WEB01) |
| 198.51.100.40 | BR1 firewall SSL-VPN |

## 6. VLAN Table

Not applicable — the lab processes exported data. The plant's OT assets (HMI-2, PLC-1) are assumed to be in an isolated
OT VLAN, which is the compensating control in the exception register.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/exposure_program.py](scripts/exposure_program.py) | Merge, score, waves, report |
| [config/inherited.json](config/inherited.json) | Predecessor's configuration — start here |
| [config/program.json](config/program.json) | Reference configuration (check only at the end) |
| [data/](data/) | Inventory, findings, external scans, cloud posture, exceptions |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Faults and judgement calls |

## 8. Implementation Steps

1. **Read the data first.** Count assets per site and type (network, server, hypervisor, identity, IoT, OT, wireless).
   Which Security+ 2.4 categories appear in `findings.csv`, and which threat vectors (2.3) does each site expose?
2. **Run the inherited configuration.** `python3 scripts/exposure_program.py --config config/inherited.json --data data`.
   Note the NOTE line, the item count and any "EXPIRED!" marker.
3. **Reconcile.** For every row in `assets.csv`, `findings.csv`, `cloud.json` and `external-scan.csv`, check that it
   appears in the report or has a reason not to. Missing items are your faults.
4. **Repair one setting at a time**, recording item and wave counts after each change.
5. **Challenge the scores.** For each wave-1 and wave-2 item write the action (patch, configuration change, compensating
   control, removal of exposure, contract change) and the owner from `assets.csv`. Where the formula is wrong (for
   example an EoL camera on the Internet in wave 2), override it and justify the override.
6. **Exceptions.** For each exception decide: still valid? controls verifiable? renewal or remediation plan?
7. **Optional — real data.** Scan two lab-owned VMs with nmap and Greenbone, convert the results into `findings.csv`
   rows and re-run.
8. **Board summary.** Five bullet points: residual exposure by site, the three biggest risks, overdue items, expired
   acceptances, decisions needed (budget for HMI-2 replacement, supplier contract).

## 9. Verification

| Check | How | Expected |
|---|---|---|
| Item and wave counts | last lines of the output | `items: 21; wave counts: {1: 5, 2: 9, 3: 5, 4: 2}` |
| No misattribution | `grep NOTE` | no output |
| Expired exception reopened | `grep FS-OLD` | `[exception EXPIRED 2026-11-30 - back to open]` |
| Stale scan surfaced | `grep "external scan"` | `external scan 211 days old` |
| SLA | wave-1 due date | `2027-01-06` |

## 10. Expected Output

Real output from this repository's run with the reference configuration:

```text
$ python3 exposure_program.py --config ../config/program.json --data ../data
wave due          risk site  asset                   topic  finding / status
1    2027-01-06   60.0 HQ    VPN01                   2.4.j  Pre-auth RCE in web portal - no patch yet (vendor mitigation a
1    2027-01-06   44.1 HQ    WEB01                   2.4.b  Web framework deserialisation flaw - patch available
1    2027-01-06   43.2 BR1   BR1-FW                  2.4.b  Firewall OS SSL-VPN heap overflow - patch available
1    2027-01-06   26.0 CLOUD msp-example             2.3.i  supplier with domain admin via RMM and no MFA; last review 202
1    2027-01-06   16.2 HQ    FS-OLD                  2.4.k  SMBv1 and NTLMv1 enabled
2    2027-01-29   24.0 HQ    IDP                     2.4.q  MFA not enforced for admins; legacy auth allowed
2    2027-01-29   24.0 CLOUD corp-hr-exports         2.4.u  bucket publicly readable
2    2027-01-29   22.0 CLOUD sg-legacy-admin         2.4.s  port 3389 open to the Internet (misconfiguration)
2    2027-01-29   21.0 CLOUD corp/infra-scripts      2.4.t  2 secrets in a public repository
2    2027-01-29   20.0 BR1   external attack surface 2.4.e  external scan 211 days old - exposure UNKNOWN, rescan
2    2027-01-29   18.2 PLANT PLC-1                   2.4.h  PLC accepts unauthenticated Modbus writes
2    2027-01-29   16.4 HQ    HV01                    2.4.i  VM escape advisory unpatched
2    2027-01-29   12.9 BR1   BR1-CAM1                2.4.c  Camera firmware end of life; RTSP exposed to Internet
2    2027-01-29   11.9 HQ    WEB01                   2.4.e  SSH with password authentication exposed
3    2027-03-30    9.0 CLOUD free-filedrop.example.n 2.4.n  unsanctioned SaaS used by 41 users (shadow IT)
3    2027-03-30    7.0 HQ    FS-OLD                  2.4.a  Operating system out of support [exception EXPIRED 2026-11-30 - back to open]
3    2027-03-30    6.8 PLANT PLANT-SENS              2.4.o  Zigbee default trust-center link key
3    2027-03-30    3.8 HQ    PRN01                   2.4.s  Default admin password on web UI
3    2027-03-30    3.6 BR1   PRN01                   2.4.s  Telnet and SNMP v1 'public' enabled
4    -             5.3 PLANT HMI-2                   2.4.c  Obsolete OS - no vendor [accepted until 2027-06-30]
4    -             1.9 BR1   BR1-AP1                 2.4.o  WPA2-PSK shared key unchanged for 4 years; WPS enabled [accepted until 2027-03-31]

residual exposure by site: HQ=183, CLOUD=102, BR1=82, PLANT=30
items: 21; wave counts: {1: 5, 2: 9, 3: 5, 4: 2}
```

The inherited configuration, by contrast:

```text
$ python3 exposure_program.py --config ../config/inherited.json --data ../data
wave due          risk site  asset                   topic  finding / status
1    2027-01-29   40.0 HQ    VPN01                   2.4.j  Pre-auth RCE in web portal - no patch yet (vendor mitigation a
1    2027-01-29   29.4 HQ    WEB01                   2.4.b  Web framework deserialisation flaw - patch available
1    2027-01-29   28.8 BR1   BR1-FW                  2.4.b  Firewall OS SSL-VPN heap overflow - patch available
1    2027-01-29   16.2 HQ    FS-OLD                  2.4.k  SMBv1 and NTLMv1 enabled
2    2027-01-29   18.2 PLANT PLC-1                   2.4.h  PLC accepts unauthenticated Modbus writes
2    2027-01-29   16.4 HQ    HV01                    2.4.i  VM escape advisory unpatched
2    2027-01-29   16.0 HQ    IDP                     2.4.q  MFA not enforced for admins; legacy auth allowed
3    2027-03-30    8.6 BR1   BR1-CAM1                2.4.c  Camera firmware end of life; RTSP exposed to Internet
3    2027-03-30    7.9 HQ    WEB01                   2.4.e  SSH with password authentication exposed
3    2027-03-30    6.8 PLANT PLANT-SENS              2.4.o  Zigbee default trust-center link key
3    2027-03-30    3.8 HQ    PRN01                   2.4.s  Default admin password on web UI
3    2027-03-30    3.6 HQ    PRN01                   2.4.s  Telnet and SNMP v1 'public' enabled
4    -             5.3 PLANT HMI-2                   2.4.c  Obsolete OS - no vendor [accepted until 2027-06-30]
4    -             2.1 HQ    FS-OLD                  2.4.a  Operating system out of support [accepted until 2026-11-30 (EXPIRED!)]
4    -             1.9 BR1   BR1-AP1                 2.4.o  WPA2-PSK shared key unchanged for 4 years; WPS enabled [accepted until 2027-03-31]

residual exposure by site: HQ=135, BR1=39, PLANT=30
items: 15; wave counts: {1: 4, 2: 3, 3: 5, 4: 3}
NOTE: finding on A-102 attributed to A-004 (HQ PRN01) - wrong owner/site
```

## 11. Troubleshooting Scenarios

The six faults in `config/inherited.json` are the core exercise ([answer key](answer-key/ANSWER-KEY.md)). Two more:

**Fault A — an asset with no criticality.** Blank the `criticality` of A-104. *Symptom:* `KeyError: ''`. *Root cause:*
the inventory has no validation; unclassified assets break scoring (or worse, silently score zero in other tools).
*Fix:* make criticality mandatory, default unknowns to `high` until classified.

**Fault B — the exception that never expires.** Change an `expires` value to `9999-12-31`. *Symptom:* the item stays in
wave 4 forever. *Root cause:* risk acceptances without review dates become permanent blind spots. *Fix:* cap exceptions
at 12 months and require re-approval with evidence that the compensating control still works.

## 12. Final Solution

`config/program.json` gives the reference report (section 10). The answer key lists the six faults and the expected
judgement calls for VPN01, HMI-2, PLC-1, the supplier and the branch camera.

## 13. Lessons Learned

- An exposure program is only as good as its **inventory keys, data freshness and exception hygiene**.
- **Cloud, SaaS and suppliers** are part of the attack surface; leaving them out produces a dangerously clean report.
- Scores rank work; **people decide actions** — zero-days, OT and EoL devices need mitigations other than patches.
- SLA clocks (7/30/90 days here) make risk visible and measurable for management.
- > **ملاحظة:** الاستثناء المنتهي يجب أن يعيد الثغرة إلى قائمة المعالجة تلقائياً، وإلا أصبح قبول المخاطر دائماً بلا مراجعة.

## 14. Cleanup and Reset

- Restore the inherited configuration with `git checkout -- config/inherited.json`.
- If you ran nmap/Greenbone, scan only lab-owned VMs, then delete the scan tasks and reports from the scanner.
