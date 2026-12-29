# Lab 03-04 — Attribution and Chain of Custody

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-03-04-attribution-chain-of-custody` |
| Track / Module | Security — CCNA Cybersecurity — [03 Host-Based Analysis](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04 with Python 3 (free) |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 3.3.a–e, 3.4.a–c |
| Validation status | Static review — `custody.py` and `attribution_score.py` were run here; section 10 is real output (times and hashes depend on the run) |

> The threat-actor profiles are fictional. Real attribution to named groups or states is a high-stakes judgement made with
> intelligence sources this lab does not have.

## 1. Objective

- Explain the role of attribution in an investigation: which **assets** were affected, which **threat actor** is likely, which
  **indicators of compromise (IOC)** and **indicators of attack (IOA)** support it, and how **chain of custody** keeps the evidence usable.
- Run an evidence intake with hashes and a custody register; detect a modified copy.
- Separate IOCs (artifacts of something that happened) from IOAs (behaviour and intent in progress).
- Compare observed TTPs with actor profiles and state a confidence level.

**Success criteria (measurable):** two items acquired, one transferred and a tampered copy flagged `MISMATCH`; all ten observations
classified IOC/IOA with a reason; assets ranked by impact; an attribution statement per intrusion with confidence and alternatives.

## 2. Scenario

The CISO read your lab 03-03 timeline and asks two questions: "Who is behind this?" and "Can we hand the evidence to law enforcement
and HR?" Before answering, put the evidence under control, decide what was affected, and separate what you know from what you infer.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Evidence store, custody register, scoring script | Ubuntu 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    SRC["WEB02 / FS01 logs<br/>(lab 03-03 data)"] -->|"acquire + hash"| ST["evidence/ (read-only)<br/>custody.jsonl"]
    ST -->|"transfer"| B["analyst-b"]
    ST --> AN["IOC / IOA / assets"]
    AN --> AT["attribution_score.py<br/>vs fictional profiles"]
```

## 5. IP Addressing Table

| Entity | Address / name | Seen in |
|---|---|---|
| External SSH source | 198.51.100.23 | WEB02 auth.log |
| Download host | 203.0.113.50 | WEB02 history, proxy |
| C2 domain | upd-sync.example | WEB02 DNS |
| WS-RECEPTION | 10.20.10.77 | FS01 Security log |

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/custody.py](scripts/custody.py) | Evidence intake, transfer, verify, register |
| [scripts/attribution_score.py](scripts/attribution_score.py) | TTP/infrastructure/tool-mark overlap with profiles |
| [data/observations.csv](data/observations.csv) | Ten observations to classify IOC vs IOA |
| [data/asset-inventory.csv](data/asset-inventory.csv) | Assets, data, criticality, exposure |
| [data/case-ttps.json](data/case-ttps.json) | TTPs, infrastructure and tool marks observed in case IR-2026-118 |
| [data/actor-profiles.json](data/actor-profiles.json) | Two fictional actor profiles |

## 8. Implementation Steps

**Task 1 — Intake (3.3.e).** Use the logs of lab 03-03 as the "originals":

```bash
D=../ccnacbr-lab-03-03-log-interpretation-evidence-types/data
python3 scripts/custody.py acquire E001 $D/auth.log --by analyst-a --from web02 --method "scp of /var/log/auth.log (read-only account)"
python3 scripts/custody.py acquire E002 $D/win-security.jsonl --by analyst-a --from FS01 --method "wevtutil epl Security + JSON export"
python3 scripts/custody.py transfer E001 --from analyst-a --to analyst-b --purpose "timeline analysis"
python3 scripts/custody.py verify && python3 scripts/custody.py show
```

What fields does a custody record need (who, what, when, where from, how, hash, every hand-over)? Why are both MD5 and SHA-256 recorded?

**Task 2 — Break the chain.** `chmod u+w evidence/E002.jsonl && echo '{"EventID":4624}' >> evidence/E002.jsonl && python3 scripts/custody.py verify`.
Explain what the MISMATCH means legally and technically, and how to recover (re-acquire from the source or a verified copy, document the incident).

**Task 3 — Assets (3.3.a).** Using `data/asset-inventory.csv`, rank WEB02, FS01, WS-RECEPTION and DC01 by impact. Which asset was the
*target*, which was the *pivot*, and which is at risk next (helpdesk2 is a local admin on FS01; DC01 holds identities)?

**Task 4 — IOC vs IOA (3.3.c, 3.3.d).** Classify O1–O10 in `data/observations.csv`. Rule of thumb: an IOC is an artifact left by
an attack (hash, IP, domain, file path, registry value, user agent) — good for blocking and sweeping, easy for the attacker to change.
An IOA describes behaviour or intent (guessing then success, creating a UID 0 account, recon through WMI, clearing logs) — detects new
tools doing the same thing. Some observations can be both; say which part is which.

**Task 5 — Threat actor (3.3.b).** `python3 scripts/attribution_score.py data/case-ttps.json data/actor-profiles.json`. Then split the case:
which TTPs belong to WEB02 and which to FS01? Re-run with a WEB02-only and an FS01-only case file. What changes?

**Task 6 — Evidence types revisited (3.4).** For the attribution statement, label each supporting item: best (original log with hash),
corroborative (independent source agreeing), indirect (infrastructure overlap, tool marks, timing — all need inference and can be faked).

**Task 7 — Write it.** Two short attribution statements, each with: intrusion, likely actor, confidence (low/moderate/high), key evidence,
alternative hypotheses (copycat, shared tooling, insider at reception), and what would raise confidence.

## 9. Verification

| Check | Pass condition |
|---|---|
| Custody | Register shows 2 acquisitions + 1 transfer; verify shows `MISMATCH` for the edited item only |
| Assets | FS01/DC01 path identified as highest impact; WS-RECEPTION as pivot |
| IOC/IOA | O1, O2, O5, O8, O10 mainly IOC; O3, O4, O6, O7, O9 mainly IOA (justified) |
| Attribution | WEB02 → LAB-CRANE (moderate), FS01 → LAB-OSPREY (low, behaviour only), merged case explained |

## 10. Expected Output

As run here:

```text
$ python3 scripts/custody.py verify      # after the edit in Task 2
OK       E001     E001.log                     intake=9c6a27fe2f68388f... now=9c6a27fe2f68388f...
MISMATCH E002     E002.jsonl                   intake=7d75b5a704325c19... now=9e9eaee600a8ebcf...

$ python3 scripts/custody.py show
2026-12-29T13:53:20Z acquire  E001     analyst-a                    scp from /var/log/auth.log (read-only account)
2026-12-29T13:53:20Z acquire  E002     analyst-a                    wevtutil epl Security + JSON export
2026-12-29T13:53:20Z transfer E001     analyst-a -> analyst-b       timeline analysis

$ python3 scripts/attribution_score.py data/case-ttps.json data/actor-profiles.json
LAB-CRANE  TTP overlap 4/9 (Jaccard 0.36) ['T1070.003', 'T1105', 'T1110.001', 'T1136.001']
           infrastructure ['203.0.113.50', 'upd-sync.example']  tool marks ['LabCrane/2.1']  -> score 0.86 confidence moderate
LAB-OSPREY TTP overlap 5/9 (Jaccard 0.50) ['T1047', 'T1070.001', 'T1087.002', 'T1136.002', 'T1547.001']
           infrastructure -  tool marks -  -> score 0.50 confidence low
TTPs matching no profile: -
```

The original hashes match lab 03-03's files only if those files are unchanged.

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| `already exists - evidence items are never overwritten` | Re-running acquire with the same id | Use a new id (E003) and note why in the case file |
| `PermissionError` when re-acquiring | Store files are read-only by design | Leave them; acquire into a new id |
| `verify` prints nothing | Wrong `--store` or no acquisitions yet | `python3 scripts/custody.py --store evidence show` |

## 12. Final Solution

Chain of custody: intake with hashes, read-only storage, every hand-over logged; a hash mismatch breaks the chain for that copy.
Assets: FS01 (payroll/HR data, Backup Operators privileges) and the path to DC01 carry the highest impact; WEB02 holds customer PII;
WS-RECEPTION is the pivot (shared kiosk login). IOCs: O1, O2, O5, O8, O10 (O8 also implies persistence behaviour). IOAs: O3, O4, O6, O7, O9.
Attribution: the merged case mixes two intrusions. WEB02 matches LAB-CRANE on TTPs, infrastructure and a tool mark — moderate confidence
(a user agent is trivial to fake). FS01 matches LAB-OSPREY on behaviour only — low confidence; an insider using the reception kiosk is an
equally valid hypothesis given the badge evidence.

## 13. Lessons Learned

- Attribution starts with assets and behaviour; actor names come last and always with a confidence level.
- IOCs expire quickly; IOAs survive tool changes.
- Evidence you cannot prove unchanged is evidence you cannot use.
- Mixing intrusions in one case file corrupts attribution — cluster first.

## 14. Cleanup and Reset

1. `chmod -R u+w evidence && rm -rf evidence/`.
2. Delete any per-intrusion case files you created in Task 5.
