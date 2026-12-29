# Lab 05-06 — Classifying an Intrusion with the Cyber Kill Chain and Diamond Model, and SOC Metrics

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-05-06-kill-chain-diamond-and-soc-metrics` |
| Track / Module | Security — CCNA Cybersecurity — [05 Security Policies and Procedures](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Any OS with Python 3 (no VMs needed) |
| Requirements | Python 3 (standard library) — free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 5.3, 5.10, 5.11 |
| Validation status | Static review — `killchain_metrics.py` was run on the bundled synthetic data (section 10) |

## 1. Objective

- Classify intrusion events into the seven Cyber Kill Chain phases and explain evidence that appears out of phase order.
- Place each event on a Diamond Model vertex (adversary, capability, infrastructure, victim) and pivot on shared infrastructure.
- Apply the incident-handling steps to the event list: what to detect, what to contain first, what to learn.
- Compute time to detect, time to respond, time to contain and time to control, and relate them to incident scope.

## 2. Scenario

Harbor Health Partners (fictional) closed incident IR-2026-031: a targeted phishing intrusion
that reached the research share before the proxy's DLP rule blocked a 1.2 GB upload. The
investigation produced twelve normalised events ([`data/events.csv`](data/events.csv)). The CISO
wants the incident expressed in two models the board and the threat-intel team understand, and
wants to know — using this and five earlier incidents — whether the SOC is getting faster and why
some incidents were so much bigger than others.

## 3. Required Devices

| Device | Role | Suggested image | Licence | Qty |
|---|---|---|---|---|
| SOC01 | Analyst workstation | Any OS with Python 3.10+ | Free | 1 |

## 4. Topology

No lab network is built. The intrusion in the data took this path (all addresses synthetic):

```mermaid
flowchart LR
    ADV["Adversary (unknown)"] -->|"E01 scraping<br/>198.51.100.23"| WEB["web01 /team pages"]
    ADV -->|"E02 phishing from<br/>harbor-health-portal.example"| USER["n.okafor<br/>ws-0150 172.20.10.50"]
    USER -->|"E05 GET svc.ps1"| STG["198.51.100.23<br/>staging"]
    USER -->|"E07 beacon 60 s :443"| C2["203.0.113.80<br/>C2 / exfil"]
    USER -->|"E10 SMB 445"| FS["file01 \\research"]
    USER -.->|"E12 1.2 GB upload blocked"| C2
```

## 5. IP Addressing Table

| Entity | Address | Role in the data |
|---|---|---|
| ws-0150 | 172.20.10.50 | Victim workstation |
| file01 | 172.20.20.30 | File server with the research share |
| 198.51.100.23 | RFC 5737 | Recon source and staging server |
| 203.0.113.80 | RFC 5737 | C2 and exfiltration endpoint |

## 6. VLAN Table

Not applicable — no network is built in this lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/events.csv](data/events.csv) | Twelve normalised events (time, source, description) |
| [data/my-classification.csv](data/my-classification.csv) | Your answer sheet |
| [data/incident-record.csv](data/incident-record.csv) | Milestone times of IR-2026-031 |
| [data/incident-history.csv](data/incident-history.csv) | Six incidents with milestones and hosts affected |
| [scripts/killchain_metrics.py](scripts/killchain_metrics.py) | `classify` (score + models) and `metrics` subcommands |
| [data/answer-key/classification-key.csv](data/answer-key/classification-key.csv) | Key — open after Task 2 |

## 8. Implementation Steps

**Task 1 — Read the events as an analyst (5.3).** Sort `events.csv` by time and answer: when did malicious
activity start? When did the SOC detect it? Which single event would you have wanted to alert on first, and
from which source (Sysmon EID 1 Word → PowerShell is the strongest early signal)?

**Task 2 — Classify (5.10).** Fill `kill_chain_phase` with one of `reconnaissance`, `weaponization`, `delivery`,
`exploitation`, `installation`, `command-and-control`, `actions-on-objectives`, and `diamond_vertex` with one of
`adversary`, `capability`, `infrastructure`, `victim`. Then score:

```bash
cp data/my-classification.csv my.csv   # edit my.csv
python3 scripts/killchain_metrics.py classify --events data/events.csv --answers my.csv --key data/answer-key/classification-key.csv
```

**Task 3 — Discuss the hard ones.**

- E03 is *weaponization* although it was observed at delivery time: the document was built two days earlier on the attacker's side. You never see weaponization directly; you infer it from artefacts.
- E08–E12 are all *actions on objectives*: the Kill Chain stops at the objective, so discovery, credential access, lateral movement and exfiltration collapse into one phase. That is why many SOCs add MITRE ATT&CK for post-compromise detail.
- E01 and E05 share 198.51.100.23: a Diamond **pivot** on infrastructure links reconnaissance to the second-stage server. Next pivot question: which other organisations or hosts contacted 198.51.100.23 or 203.0.113.80?
- The adversary vertex stays *unknown*; the Diamond Model is still useful without attribution.

**Task 4 — Defensive reading of the chain.** For each phase name one control that would have broken the chain
earlier (e.g. macro blocking for files from the Internet at exploitation, egress allow-listing at C2) and the
detection that already existed (DLP at actions on objectives).

**Task 5 — SOC metrics for the incident (5.11).**

```bash
python3 scripts/killchain_metrics.py metrics --record data/incident-record.csv
```

Read the definitions at the top of the script. Note that TTD starts at *delivery*: had the organisation chosen
"first evidence of any phase", the scraping in E01 would add almost three days. Write the definitions you will
use in the IR plan.

**Task 6 — Metrics and scope across incidents (5.11).**

```bash
python3 scripts/killchain_metrics.py metrics --history data/incident-history.csv
python3 scripts/killchain_metrics.py metrics --history data/incident-history.csv --exclude insider-misuse
```

Compare mean and median, then the correlation between TTD and hosts affected with and without the insider case.
Write two sentences: what the metrics say about the SOC (fast response and containment once alerted; slow
detection) and why six incidents are not enough to prove a trend.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Classification | `score` of at least 20/24, with a written reason for each miss | 5.10 |
| Diamond and pivot | Four vertices filled, one infrastructure pivot described | 5.10 |
| Process applied | Start, detection, first-alert opportunity and one control per phase | 5.3 |
| Metrics | TTD/TTR/TTC/time to control for IR-2026-031 and the history table | 5.11 |
| Scope analysis | Two-sentence interpretation incl. outlier and sample-size caveat | 5.11 |

## 10. Expected Output

Actual output of `classify` with the key as answers (kill-chain and Diamond views; vertex lines shortened):

```text
score 24/24

== Kill chain view (key) ==
  reconnaissance         E01                        first evidence 2026-12-01T22:10:05Z
  weaponization          E03                        first evidence 2026-12-04T08:12:31Z
  delivery               E02                        first evidence 2026-12-04T08:12:31Z
  exploitation           E04                        first evidence 2026-12-04T08:19:02Z
  installation           E05, E06                   first evidence 2026-12-04T08:19:04Z
  command-and-control    E07                        first evidence 2026-12-04T08:20:11Z
  actions-on-objectives  E08, E09, E10, E11, E12    first evidence 2026-12-05T13:02:40Z

== Diamond model (key) ==
  adversary       UNKNOWN - attribution not established
  capability      invoice-1204.docm macro document built 2026-12-02; scheduled task persistence \OneDriveSync; ...
  infrastructure  198.51.100.23 (scraping source); billing@harbor-health-portal.example (look-alike sender domain); ...
  victim          n.okafor on ws-0150 (user opened the document); \\file01\research (intellectual property)
```

Actual output of `metrics --record data/incident-record.csv --history data/incident-history.csv`:

```text
incident IR-2026-031
  time to detect     127.46 h
  time to respond      12.5 m
  time to contain      55.0 m
  time to control     19.33 h

incident     category                     TTD        TTR        TTC    control hosts
IR-2026-012  phishing-credential       40.0 m      8.0 m     25.0 m     3.33 h     1
IR-2026-017  malware-commodity          1.0 m      9.0 m     24.0 m     3.65 h     1
IR-2026-019  web-attack               29.83 h     20.0 m     2.00 h    26.00 h     2
IR-2026-024  ransomware-precursor     84.50 h     11.0 m     1.75 h    58.50 h     9
IR-2026-027  insider-misuse          678.00 h     2.00 h    19.00 h    70.00 h     3
IR-2026-031  targeted-intrusion      127.46 h     12.5 m     55.0 m    19.33 h     2

TTD: mean 153.41 h median 57.17 h; TTR: mean 0.50 h median 0.20 h; TTC: mean 4.08 h median 1.33 h; control: mean 30.14 h median 22.67 h;
Pearson r(TTD hours, hosts affected) = 0.09 over 6 incidents
```

With `--exclude insider-misuse` the last line becomes `Pearson r(TTD hours, hosts affected) = 0.46 over 5 incidents (excluded: insider-misuse)`.

## 11. Troubleshooting Scenarios

**Fault A — `KeyError: 'contained'`.** *Inject:* delete the `contained` line from a copy of the record. *Root
cause:* a milestone was never recorded during the incident. *Fix:* reconstruct it from the EDR/firewall audit log
and add it with a note; in the next post-incident review make milestone recording mandatory in the case tool.

**Fault B — negative time to detect.** *Inject:* set `detected` earlier than `first_malicious_activity`.
*Root cause:* mixed time zones (local time in one tool, UTC in another). *Fix:* normalise every source to UTC
before computing metrics; the `Z` suffix is mandatory in the lab data.

**Fault C — score is 0 although the answers look right.** *Root cause:* spelling (`C2` instead of
`command-and-control`, `Victim` with a capital letter). *Fix:* use the exact vocabulary; controlled vocabularies are
what make classifications comparable across analysts and tools.

## 12. Final Solution

The key in [data/answer-key/classification-key.csv](data/answer-key/classification-key.csv), a Diamond with
unknown adversary and an infrastructure pivot on 198.51.100.23, and the metrics in section 10 interpreted as:
response and containment are fast once an alert exists; detection is the weak point (median TTD above two days),
and the longest-dwell external incident (IR-2026-024) was also the widest — but the history is too small and too
mixed (the insider case) to claim a statistical relationship.

## 13. Lessons Learned

- The Kill Chain is about *where to break the attack*; the Diamond Model is about *relationships and pivots*. Use both.
- Weaponization and reconnaissance are mostly inferred; detection investments pay off from delivery onwards.
- Metric definitions (where TTD starts, what "contained" means) matter as much as the numbers; write them in the plan.
- Means hide outliers; report medians and per-category values, and do not draw trends from a handful of incidents.
- Longer dwell time usually gives the adversary more opportunity to widen scope — which is why TTD is the metric most SOCs try to reduce first.

## 14. Cleanup and Reset

Delete `my.csv` and any copies of the record you edited for the faults; `git checkout -- data/` restores the
originals. No VMs or network objects were created.
