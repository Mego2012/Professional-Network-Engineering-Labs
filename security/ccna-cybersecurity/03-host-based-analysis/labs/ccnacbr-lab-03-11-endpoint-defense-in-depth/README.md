# Lab 03-11 — Endpoint Defense in Depth: Purple-Team Replay Against Six Layers

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-03-11-endpoint-defense-in-depth` |
| Track / Module | Security — CCNA Cybersecurity — [03 Host-Based Analysis](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04 with Python 3 and jq (free); optional Windows 11 evaluation VM with Microsoft Defender and Sysmon |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 3.1.a–c, 3.2, 3.5 |
| Validation status | Static review — `did_eval.py` was run here with both policies and with an over-blocking variant; section 10 is real output. The policy is a vendor-neutral model of Windows controls; event IDs are those commonly documented for Defender/Sysmon/Windows and were not produced on a real endpoint here |

## 1. Objective

- Explain what each host control decides on: host firewall (network 5-tuple), antimalware (file content), HIDS (host events), application
  control (what may run), attack surface reduction (behaviours) — 3.1.a–c.
- Read the Windows components an attack touches: Office parent/child processes, user-writable paths, services, LSASS, the Security log (3.2).
- Interpret each layer's log line and see when a rule **cannot** fire because the event is never collected (3.5).
- Build defense in depth across the attack chain without breaking business.

**Success criteria (measurable):** your policy yields `S1 S2 S3 S4 S6 S7 = PREVENTED`, `S5 S8 = DETECTED` (or better), `L1–L4 = ALLOWED`,
and at least five layers act on the attack chain; all seven faults (answer key F1–F7) documented with the step they affected.

## 2. Scenario

A purple-team exercise replayed an intrusion against WS-FIN05: RDP brute force, macro document, dropper in Temp, persistence service,
C2, LSASS read and log clearing. The blue team saw almost nothing, although "every control is deployed". You have the policy export and the
replay. Make the controls actually work — and the CFO's printing and the IT department's software updates must keep working.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Policy evaluation | Ubuntu 24.04 | Yes | 1 |
| WS-FIN05 (optional) | Real endpoint for Task 7 | Windows 11 Enterprise evaluation | Yes (evaluation) | 1 |

## 4. Topology

```mermaid
flowchart LR
    I["Internet 203.0.113.0/24"] -->|"S1 RDP"| WS["WS-FIN05<br/>10.20.10.85"]
    J["Jump host 10.20.99.15"] -->|"L1 RDP"| WS
    WS -->|"S6 tcp/8443"| C2["203.0.113.60"]
    WS -->|"L4 tcp/443"| SaaS["198.51.100.20"]
    WS -->|"forwarded events"| SIEM["SIEM / HIDS manager"]
```

## 5. IP Addressing Table

| Host | Address |
|---|---|
| WS-FIN05 | 10.20.10.85 |
| Jump host | 10.20.99.15 |
| Internal DNS | 10.20.0.53 |
| SaaS (legitimate) | 198.51.100.20 |
| Attacker / C2 | 203.0.113.50 / 203.0.113.60 |

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/replay.json](data/replay.json) | 4 legitimate + 8 attack steps |
| [configs/initial/policy.json](configs/initial/policy.json) | Policy as deployed (faulty) |
| [configs/final/policy.json](configs/final/policy.json) | Corrected policy |
| [scripts/did_eval.py](scripts/did_eval.py) | Layer-by-layer evaluator |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

**Task 1 — Map steps to OS components (3.2).** For each S-step in `jq '.steps[]' data/replay.json` name the Windows component involved
(process tree, `%LOCALAPPDATA%\Temp`, Service Control Manager, LSASS, Security event log) and which layer *should* act.

**Task 2 — Baseline run.** `python3 scripts/did_eval.py configs/initial/policy.json data/replay.json`. For each MISSED or DETECTED step,
read the `note` lines: is the control absent, excluded, in audit, disabled, or blind because the event is not forwarded?

**Task 3 — Fix network layer (3.1.c).** Copy to `configs/work.json`. Fix inbound rule order and outbound default; enable drop logging.
Re-run — check L1 and L4 are still ALLOWED.

**Task 4 — Fix content and execution layers (3.1.b).** Antimalware exclusions, ASR mode, application-control mode and allowed paths. Which
legitimate step breaks when you switch ASR to block? Add the narrowest possible exclusion.

**Task 5 — Fix detection layer (3.1.a, 3.5).** Enable the service-creation rule and forward the missing event IDs. Explain why an enabled
rule produced nothing.

**Task 6 — Depth review.** From the final run, list for each attack step the layers that act. Where is there only one layer? Which later
step would still catch the attacker if that layer failed? Why does `allow_signed: true` let `powershell.exe` through application control?

**Task 7 — Optional real endpoint.** On a Windows 11 evaluation VM: set the two ASR rules to audit and then block (Group Policy or
`Set-MpPreference -AttackSurfaceReductionRules_Ids ... -AttackSurfaceReductionRules_Actions AuditMode|Enabled`), open the EICAR test file
in a user Temp folder, and read Microsoft-Windows-Windows Defender/Operational. Use the EICAR string only — no real malware.

## 9. Verification

| Check | Pass condition |
|---|---|
| Baseline | Summary shows S1, S3, S4, S5, S6, S8 MISSED |
| Fixed | Summary matches the success criteria; last line lists ASR, HIDS, antimalware, app control, firewall |
| No over-blocking | No `BROKEN` line |

## 10. Expected Output

As run here (summary lines; full per-layer output is printed by the tool):

```text
$ python3 scripts/did_eval.py configs/initial/policy.json data/replay.json
[S3] Payload written to Temp (known signature LAB.Loader.A): MISSED (0 layers)
     note     antimalware  path excluded by 'C:\Users\*\AppData\Local\Temp\' - not scanned
[S7] Credential theft: LSASS memory read: DETECTED (1 layer)
     detect   ASR          Defender event 1122: LSASS credential theft rule (audit)
     note     HIDS         rule 92300 enabled but event 10 is not forwarded - it can never fire
[S8] Anti-forensics: Security log cleared: MISSED (0 layers)
     note     HIDS         rule 92200 enabled but event 1102 is not forwarded - it can never fire
== summary: L1=ALLOWED L2=ALLOWED L3=ALLOWED L4=ALLOWED S1=MISSED S2=DETECTED S3=MISSED S4=MISSED S5=MISSED S6=MISSED S7=DETECTED S8=MISSED
== layers that acted on the attack chain: ASR

$ python3 scripts/did_eval.py configs/final/policy.json data/replay.json
[S1] RDP brute force from Internet via NAT: PREVENTED (1 layer)
     prevent  firewall     'default inbound' HOSTFW DROP INBOUND TCP 203.0.113.50 -> WS-FIN05:3389
[S4] Payload executed from Temp: PREVENTED (1 layer)
     prevent  app control  event 8004: C:\Users\f.karim\AppData\Local\Temp\upd.exe blocked
[S7] Credential theft: LSASS memory read: PREVENTED (2 layers)
== summary: L1=ALLOWED L2=ALLOWED L3=ALLOWED L4=ALLOWED S1=PREVENTED S2=PREVENTED S3=PREVENTED S4=PREVENTED S5=DETECTED S6=PREVENTED S7=PREVENTED S8=DETECTED
== layers that acted on the attack chain: ASR, HIDS, antimalware, app control, firewall
```

Over-blocking variant (final policy without the ASR exclusion and without the outbound 443 rule):

```text
[L3] Excel opens a print helper: BROKEN by ASR
[L4] Browser HTTPS to SaaS: BROKEN by firewall
```

## 11. Troubleshooting Scenarios

The seven planted faults and three over-blocking traps are in the [answer key](answer-key/ANSWER-KEY.md). Environment issues:

| Symptom | Cause | Fix |
|---|---|---|
| `ValueError: ... does not appear to be an IPv4 or IPv6 network` | Host bits set in a CIDR (`10.20.99.15/24`) | Use `/32` for a host or the network address |
| `KeyError: 'exclusions'` | Key removed instead of emptied | Use `[]` |
| Exclusion does not match | Missing trailing `\` or wrong wildcard | Paths are matched case-insensitively with `*` wildcards as a prefix |

## 12. Final Solution

Use `configs/final/policy.json`: jump-host-only RDP, outbound default block with 443 and internal DNS, dropped packets logged; ASR rules
in block with a `splwow64.exe` exclusion; no Temp exclusion; application control enforced on admin-writable paths and signed code; rule 61138
enabled; events 10 and 1102 forwarded.

## 13. Lessons Learned

- "Deployed" is not "effective": audit modes, exclusions and disabled rules turn controls into decoration.
- A detection rule is only as good as the log pipeline that feeds it.
- Defense in depth is measured along the attack chain, not per control.
- Every hardening change needs a legitimate-use regression test.

## 14. Cleanup and Reset

`rm -f configs/work.json`. On the optional Windows VM, revert the ASR rules to their previous state, delete the EICAR file and revert to the
pre-lab snapshot.
