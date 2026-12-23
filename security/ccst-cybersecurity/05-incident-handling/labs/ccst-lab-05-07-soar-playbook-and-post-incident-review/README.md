# Lab 05-07 — SOAR-Style Playbook Automation, Wazuh Active Response and Post-Incident Review

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-05-07-soar-playbook-and-post-incident-review` |
| Track / Module | Security — CCST Cybersecurity — [05 Incident Handling](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Wazuh SIEM01 + LNX01 agent + ATT01 from lab 05-01; Python 3.10+; all free; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 5.1, 5.3, 5.4 |
| Validation status | Static review — `soar_playbook.py` and `ir_metrics.py` were run here on the included sample data; Wazuh active response not executed in a live lab |

> **Safety:** the playbook never executes containment; it prints the command. Wazuh active
> response blocks only the lab attacker VM. Test activity targets only lab hosts in 10.0.110.0/24.

## 1. Objective

- Explain what SOAR adds to a SIEM by building a small playbook: ingest, enrich, score, decide, act, record.
- Encode escalation rules and compliance triggers (HIPAA, GDPR, PCI DSS, FERPA, FISMA data classes) in a playbook so notification duties are flagged automatically.
- Configure automated containment (Wazuh active response `firewall-drop`) and measure its effect and risks.
- Compute incident metrics (MTTD, MTTC, MTTR) and run a structured, blameless lessons-learned review (NIST SP 800-61 §3.4).

## 2. Scenario

The SOC from lab 05-01 drowns in alerts at night. Management approves "some automation" on two
conditions: anything touching regulated data must reach the privacy officer, and no system owned
by the records team may be blocked without approval. After a month the team must show metrics
and a lessons-learned review of the December incident (lab 05-06).

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| SIEM01 | Wazuh manager + playbook | Ubuntu Server 24.04 (from lab 05-01) | 4 / 8 GB | 1 |
| LNX01 | Protected server (agent) | Ubuntu Server 24.04 | 1 / 2 GB | 1 |
| ATT01 | Test activity | Ubuntu 24.04 + sshpass | 1 / 2 GB | 1 |
| SOC-NET | Isolated segment | Internal network / private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    ATT01["ATT01<br/>10.0.110.66"] -- "SSH failures" --> LNX01["LNX01 agent<br/>10.0.110.31"]
    LNX01 -- "events 1514/tcp" --> SIEM01["SIEM01 Wazuh<br/>10.0.110.10"]
    SIEM01 -- "active response: firewall-drop 10.0.110.66 (600 s)" --> LNX01
    SIEM01 -- "alerts.json" --> PB["soar_playbook.py<br/>enrich, score, escalate,<br/>dry-run containment, notify flags"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SIEM01 | ens3 | 10.0.110.10/24 | SIEM, playbook |
| LNX01 | ens3 | 10.0.110.31/24 | Agent |
| ATT01 | ens3 | 10.0.110.66/24 | Test activity |

## 6. VLAN Table

Not applicable — one isolated segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/soar_playbook.py](scripts/soar_playbook.py) | Dry-run playbook |
| [scripts/ir_metrics.py](scripts/ir_metrics.py) | MTTD/MTTC/MTTR |
| [configs/wazuh-active-response.xml](configs/wazuh-active-response.xml) | Active response block |
| [data/sample-alerts.jsonl](data/sample-alerts.jsonl) | Six synthetic Wazuh-format alerts (rule 100200 is a fictional custom IOC rule) |
| [data/assets.csv](data/assets.csv) | Asset inventory with criticality, data classes, containment permission |
| [data/ioc-list.txt](data/ioc-list.txt) | Local threat-intel indicators |
| [data/closed-cases.csv](data/closed-cases.csv) | Four closed cases for metrics |
| [data/lessons-learned-agenda.md](data/lessons-learned-agenda.md) | NIST 3.4.1 question set |
| `../ccst-lab-05-01-siem-monitoring-and-escalation/scripts/generate-auth-failures.sh` | Test activity |

## 8. Implementation Steps

**Task 1 — Run the playbook on sample data (5.1, 5.3)**

1. `cd scripts && python3 soar_playbook.py --alerts ../data/sample-alerts.jsonl --assets ../data/assets.csv --iocs ../data/ioc-list.txt --cases cases.jsonl`.
2. For each alert explain the score: `level × 5` + asset criticality (0/10/25) + 25 IOC hit + 15 if regulated data and level ≥ 7; thresholds S1 ≥ 90, S2 ≥ 70, S3 ≥ 45.
3. Check the two management conditions: FS01 (records team) containment shows *needs owner approval*; every S1/S2 on PHI/card/EU data flags the privacy officer with the frameworks.
4. Discuss one weakness of the scoring (e.g. the single failed SSH log-in becomes S3 with a block proposal only because the lab attacker IP is in the IOC list). Change one weight or threshold, re-run and record the effect.

**Task 2 — Run it on live alerts (5.1)**

1. ATT01: `bash ../ccst-lab-05-01-siem-monitoring-and-escalation/scripts/generate-auth-failures.sh ssh 10.0.110.31 10` (path relative to the labs folder).
2. SIEM01: `sudo tail -n 200 /var/ossec/logs/alerts/alerts.json > /tmp/live-alerts.jsonl` and run the playbook on it. Adjust `assets.csv` agent names to yours. Compare with the dashboard.

**Task 3 — Automated containment with Wazuh active response (5.1, 5.4)**

1. On SIEM01 confirm the rule ID for "sshd brute force … authentication failed" in your version: `sudo grep -n "brute force" /var/ossec/ruleset/rules/0095-sshd_rules.xml`.
2. Add [wazuh-active-response.xml](configs/wazuh-active-response.xml) inside `<ossec_config>` in `/var/ossec/etc/ossec.conf` (adjust `rules_id`), then `sudo systemctl restart wazuh-manager`.
3. Note T0 (UTC) and generate 10 SSH failures from ATT01. On LNX01: `sudo iptables -S | grep 10.0.110.66` or `sudo nft list ruleset | grep 10.0.110.66` (depends on how firewall-drop is implemented on your OS), and `sudo tail /var/ossec/logs/active-responses.log`.
4. From ATT01 `nc -vz 10.0.110.31 22` fails until the 600 s timeout expires; record block time − T0 (time to contain).
5. Risk discussion: what if the attacker spoofs or uses a shared NAT address (blocking the help desk)? Why add a whitelist (`<white_list>` in the `<global>` section) for management addresses, and why use timeouts?

**Task 4 — Metrics (5.4)**

1. `python3 ir_metrics.py ../data/closed-cases.csv`.
2. Add a fifth row for your task 3 exercise (first failure, alert time, block time, resolved = timeout end) and re-run.
3. Interpret: which metric does automation improve (MTTC), which does it not (MTTD for INC-2026-0405's 9.6 h overnight dwell — needs detection coverage or on-call)?

**Task 5 — Lessons-learned review (5.4)**

Hold a 60-minute blameless meeting for INC-2026-0412 (lab 05-06) or your lab 05-05 tabletop using
[lessons-learned-agenda.md](data/lessons-learned-agenda.md). Produce: one-page review, three
playbook changes (e.g. auto-escalate any `1102` on a server; IOC block on outbound to
198.51.100.77 with approval; FIM on `uploads/` directories), procedure updates and owners/dates.

**Task 6 — Compliance check of the automation (5.3)**

1. Which playbook output starts a regulatory clock and who confirms "awareness"? (The privacy officer, not the script.)
2. For FS01's S1 case run `notify_deadlines.py` (lab 05-02) with the case time and frameworks `gdpr hipaa pci`, and add the result to the case record.
3. Write two sentences on why automated actions must be logged as evidence (who/what acted, when) and covered by the IR policy's authority section.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Playbook | Output for six sample alerts + live run; `cases.jsonl` | Role of SOAR, enrichment, escalation (5.1) |
| Compliance triggers | Privacy-officer flags with frameworks; deadline output | Notification requirements in handling (5.3) |
| Active response | `active-responses.log`, firewall rule, `nc` failure, time to contain | Automated containment (5.1, 5.4) |
| Metrics | `ir_metrics.py` before/after your row | IR metrics (5.4) |
| Post-incident | One-page review with owners and dates | Post-incident activity §3.4 (5.4) |

## 10. Expected Output

Produced by running the scripts here on the included sample data:

```text
S3    2026-12-20T09:14:05 LNX01  rule 5760   score  60  sshd: authentication failed.
        -> contain (DRY-RUN, auto-approved): sudo nft add rule inet filter input ip saddr 10.0.110.66 drop   # on LNX01
S2    2026-12-20T09:14:19 LNX01  rule 5763   score  85  sshd: brute force trying to get access to the system. Authentication failed.
        -> escalate: page IR lead (S1/S2 per escalation matrix)
        -> contain (DRY-RUN, auto-approved): sudo nft add rule inet filter input ip saddr 10.0.110.66 drop   # on LNX01
skip  2026-12-20T09:20:44 LNX01  rule 5715 level 3 (< 5)
S2    2026-12-20T09:31:10 CL01   rule 60154  score  85  Administrators Group Changed
        -> escalate: page IR lead (S1/S2 per escalation matrix)
        -> notify privacy officer: possible HIPAA data - record discovery time
S2    2026-12-20T09:40:00 FS01   rule 550    score  75  Integrity checksum changed.
        -> escalate: page IR lead (S1/S2 per escalation matrix)
        -> notify privacy officer: possible GDPR, HIPAA, PCI DSS data - record discovery time
S1    2026-12-20T09:41:30 FS01   rule 100200 score 105  Outbound connection to IOC address
        -> escalate: page IR lead (S1/S2 per escalation matrix)
        -> contain (DRY-RUN, needs owner approval: Records team): sudo nft add rule inet filter output ip daddr 198.51.100.77 drop   # on FS01
        -> notify privacy officer: possible GDPR, HIPAA, PCI DSS data - record discovery time
summary: S1=1, S2=3, S3=1

$ python3 ir_metrics.py ../data/closed-cases.csv
group  cases   MTTD h   MTTC h   MTTR h
ALL        4     2.78     0.91    33.16
S1         1     1.23     1.13    98.80
S2         1     9.58     1.75    28.25
S3         2     0.16     0.38     2.80
longest dwell before detection: INC-2026-0405 (9.58 h)
```

Representative active-response log line on LNX01 (format varies by version):

```text
2026/12/20 09:52:31 active-response/bin/firewall-drop: Starting
2026/12/20 09:52:31 active-response/bin/firewall-drop: {"version":1,"origin":{"name":"node01","module":"wazuh-execd"},"command":"add","parameters":{"alert":{"rule":{"id":"5763"},"data":{"srcip":"10.0.110.66"}}}}
```

## 11. Troubleshooting Scenarios

**Fault A — active response never fires** — `rules_id` does not match the alert that actually fired (check the alert's `rule.id`), the block is outside `<ossec_config>`, or the manager was not restarted. `sudo /var/ossec/bin/wazuh-control status` and `ossec.log` errors.

**Fault B — your own SSH session from SIEM01/CL01 gets blocked** — you generated failures from a management address. Add it to `<white_list>`, wait for the timeout or remove the rule manually on LNX01.

**Fault C — playbook `KeyError: 'rule'`** — non-alert lines in the input (e.g. archives.json). Feed only `alerts.json` lines.

**Fault D — S1 alerts for routine FIM changes** — FIM on regulated folders without context (scheduled jobs). Add an allow-list for known writers or time windows; document the tuning decision in the lessons-learned output.

## 12. Final Solution

A working dry-run playbook with tuned weights and a live run, case records, Wazuh active
response blocking the lab attacker with measured time-to-contain and a whitelist, metrics before
and after the new case, a one-page lessons-learned review with three playbook improvements and a
compliance note on automated actions.

## 13. Lessons Learned

- SIEM finds, SOAR acts: enrichment and consistent decisions save analyst time, but rules encode your policy — review them.
- Automate low-risk, reversible actions (timed IP blocks); require approval for high-impact ones (critical servers).
- Automation flags compliance duties; humans with authority decide on awareness and notification.
- Metrics show where to invest: automation shortens containment, not detection gaps.
- Every incident should change something: playbooks, procedures, detections or training.

## 14. Cleanup and Reset

1. SIEM01: remove the `<active-response>` block, `sudo systemctl restart wazuh-manager`.
2. LNX01: remove any remaining block (`sudo /var/ossec/active-response/bin/firewall-drop` deletes on timeout; otherwise `iptables -D`/`nft delete rule` manually).
3. Delete `cases.jsonl` and `/tmp/live-alerts.jsonl`.
