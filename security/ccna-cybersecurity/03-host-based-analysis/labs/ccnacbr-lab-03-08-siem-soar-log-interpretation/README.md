# Lab 03-08 — SIEM and SOAR Log Interpretation: a Playbook That Closed a Compromise

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-03-08-siem-soar-log-interpretation` |
| Track / Module | Security — CCNA Cybersecurity — [03 Host-Based Analysis](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04 with Python 3 and jq (free); optional Wazuh OVA or Shuffle SOAR |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 3.3.a–e, 3.4.a–c, 3.5 |
| Validation status | Static review — `soar_sim.py` was run here with both playbooks; section 10 is real output. No real SIEM/SOAR platform was used |

## 1. Objective

- Interpret SIEM alerts (rule, level, agent, data fields, ATT&CK tags) and SOAR playbook output (enrichment, TI check, decision, containment).
- Find why automation closed true positives: deduplication, enrichment field, rule order, default action.
- Keep chain of custody inside automation (collect and hash before quarantine).
- Attribute alerts to assets and users, separate IOCs from IOAs, and label evidence types.

**Success criteria (measurable):** the initial playbook closes all 5 alerts; your fixed playbook escalates A-901–A-904 as **four** separate
cases and closes only A-905 as benign; containment order is collect → hash → quarantine; all six faults (answer key) documented.

## 2. Scenario

The SOC's morning dashboard was empty — every alert had been auto-closed. At 10:00 the finance director reported a strange payment
approval request sent from r.ali's account. You have the SIEM alerts, the enrichment tables and the SOAR playbook. Find out what the alerts
said, why the playbook ignored them, and fix it.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Python 3, jq, simulator | Ubuntu 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    EP["Endpoints and VPN-GW<br/>(agents)"] --> SIEM["SIEM alerts<br/>siem-alerts.jsonl"]
    SIEM --> SOAR["SOAR playbook<br/>playbook.json"]
    T["assets.csv / users.csv /<br/>threat-intel.csv"] --> SOAR
    SOAR --> OUT["decision + containment"]
```

## 5. IP Addressing Table

| Host | Address | Criticality |
|---|---|---|
| VPN-GW | 10.20.100.5 | high |
| VPN client pool | 10.20.200.0/24 | — |
| FIN-LT07 (r.ali) | 10.20.10.57 | high |
| HR-WS02 (m.yusuf) | 10.20.10.63 | high |
| IT-LAB01 | 10.20.99.70 | low (approved AV tests) |
| External | 203.0.113.120 (ledger-sync.example) | unknown |

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/siem-alerts.jsonl](data/siem-alerts.jsonl) | Five SIEM alerts |
| [data/assets.csv](data/assets.csv), [data/users.csv](data/users.csv), [data/threat-intel.csv](data/threat-intel.csv) | Enrichment tables |
| [configs/initial/playbook.json](configs/initial/playbook.json) | Playbook as handed over (faulty) |
| [configs/final/playbook.json](configs/final/playbook.json) | Corrected playbook |
| [scripts/soar_sim.py](scripts/soar_sim.py) | Playbook simulator |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

**Task 1 — Read the alerts (3.5).** `jq -r '[.id,.time,.rule_id,.level,.agent.name,.data.user // "-"] | @tsv' data/siem-alerts.jsonl` and
`jq '.data' data/siem-alerts.jsonl`. For each alert: what event happened, on which host, for which user? Decode the A-902 command prefix
(`SQBFAFgA` → UTF-16LE base64). What do the ATT&CK tags say?

**Task 2 — Run the playbook as handed over.** `python3 scripts/soar_sim.py configs/initial/playbook.json data/siem-alerts.jsonl data`.
Read each enrichment line: which asset was looked up and with which field? Why do A-902 and A-904 appear as one case?

**Task 3 — Fix the logic.** Copy the playbook to `configs/work.json`. Fix the dedup key, the asset lookup field, the decision rule order
and the default action; re-run after each change and note which alert changes verdict.

**Task 4 — Containment and custody (3.3.e).** With alerts now escalating, read the `contain` line. What is wrong with quarantining first?
Fix the order.

**Task 5 — Benign true positive.** Make sure A-905 (approved EICAR test on IT-LAB01) closes as benign **only** for that asset — why not
suppress rule 100800 globally?

**Task 6 — Attribution and evidence (3.3, 3.4).** Write: affected assets; users; IOCs vs IOAs; whether a threat actor can be named (and why not);
which records are best evidence (endpoint logs, collected files with hashes), corroborative (VPN-GW log for A-901) and indirect
(r.ali active on VPN and in the office within five minutes).

**Task 7 — Optional real platform.** Rebuild the corrected decision logic in Shuffle or as a Wazuh active-response script and replay the alerts.

## 9. Verification

| Check | Pass condition |
|---|---|
| Initial run | Summary shows 4 cases, all `close_low` |
| Fixed run | 5 cases: A-901–A-904 `escalate`, A-905 `close_benign` |
| Containment | `collect_file -> hash_file -> quarantine_file` without warning |
| Write-up | Assets, users, IOC/IOA, evidence types, actor statement |

## 10. Expected Output

As run here (abridged):

```text
$ python3 scripts/soar_sim.py configs/initial/playbook.json data/siem-alerts.jsonl data
[A-901] Multiple authentication failures then success (level 10) agent=VPN-GW
   enrich_asset via dstip=10.20.100.5: VPN-GW criticality=high remote access gateway
   enrich_user r.ali: privileged=yes approves payments
   check_ti ['10.20.200.41', '10.20.100.5']: not listed
   decide -> close_low
[A-902,A-904] Office application spawned a script interpreter (level 12) agent=FIN-LT07
   enrich_asset via dstip=None: ? criticality=unknown
   ...
   decide -> close_low
...
== summary: A-901: close_low; A-902,A-904: close_low; A-903: close_low; A-905: close_low

$ python3 scripts/soar_sim.py configs/final/playbook.json data/siem-alerts.jsonl data
...
[A-904] Office application spawned a script interpreter (level 12) agent=HR-WS02
   enrich_asset via agent=10.20.10.63: HR-WS02 criticality=high HR workstation
   enrich_user m.yusuf: privileged=no
   check_ti -: not listed
   decide -> escalate
   contain collect_file -> hash_file -> quarantine_file
[A-905] Antivirus detected EICAR test file (level 5) agent=IT-LAB01
   enrich_asset via agent=10.20.99.70: IT-LAB01 criticality=low AV test machine (approved EICAR tests)
   ...
   decide -> close_benign
== summary: A-901: escalate; A-902: escalate; A-903: escalate; A-904: escalate; A-905: close_benign
```

If you fix the decisions but not the containment order, escalated file alerts print
`!! file moved before it was collected and hashed`.

## 11. Troubleshooting Scenarios

The six planted playbook faults are in the [answer key](answer-key/ANSWER-KEY.md). Environment issues:

| Symptom | Cause | Fix |
|---|---|---|
| `KeyError: 'xyz'` in decide | Unknown condition name | Use `ti_hit`, `source_internal`, `level>=N`, `approved_test`, `privileged_user_or_high_asset` |
| `json.decoder.JSONDecodeError` | Trailing comma in the edited playbook | `jq . configs/work.json` |
| Asset shows `?` | Lookup field empty for that alert type | Look up by `agent` |

## 12. Final Solution

Use `configs/final/playbook.json`: dedup per rule and agent; asset lookup by agent; decision order approved-test → TI → level ≥ 12 →
privileged user or high-criticality asset → analyst queue; containment collect → hash → quarantine. A-901–A-903 form one incident
(r.ali credentials and FIN-LT07), A-904 is a second (HR data theft attempt), A-905 is an approved test.

## 13. Lessons Learned

- Automation multiplies both good and bad logic; test playbooks with known-true alerts.
- "Internal" is a location, not a trust level — VPN pools and compromised laptops are internal.
- Deduplication keys decide which assets you see.
- Collect and hash before you contain, even in automation.

## 14. Cleanup and Reset

`rm -f configs/work.json`. Nothing else is changed.
