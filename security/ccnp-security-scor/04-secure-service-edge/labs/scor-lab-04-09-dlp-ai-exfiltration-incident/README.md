# Lab 04-09 — Incident: Data to an Unsanctioned AI Wrapper and a C2 Beacon

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-09-dlp-ai-exfiltration-incident` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Any workstation (VMware Workstation, VirtualBox or a container) |
| Requirements | Python 3.10+, pytest (free); optional Cisco Secure Access trial to rebuild the policy |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.4, 4.5, 4.2 |
| Validation status | Static review — `incident_timeline.py` and its tests were run here on the synthetic data (section 10 is real output) |

## 1. Objective

- Correlate DNS, web (SWG) and DLP events by identity and time into one timeline.
- Use Investigate data (status, categories, risk score, age, SecureRank2, DGA) to explain **why** each domain matters
  and what a policy would have needed to stop it.
- Find policy defects that let data out: DLP in monitor mode, DLP scoped to a category the destination is not in, an
  over-broad do-not-decrypt exception, and an "allow all AI" rule; and a categorisation that arrived after the event.
- Produce a remediated policy (Internet rules, decryption, DLP, AI guardrails) with a justification per change.

**Success criteria (measurable):** `pytest -q` prints `4 passed`; your report names erin@corp.example.com as the only
user with a bulk upload (1 482 113 bytes to `api.summarize-pro.example.net` at 10:03:02Z) and the C2 POST at
10:31:25Z; it lists all **six** defects in section 12; your remediated policy matches `configs/policy-after.yaml` in
intent (wording may differ).

## 2. Scenario

On 29 December a finance analyst complained that "the AI summariser was slow". The next day a card-issuer fraud alert
lists three card numbers that Corp processed. The CISO asks the SOC: did card data leave through the SSE, where to,
how did our controls miss it, and what do we change today? You have the SSE exports for the morning and Investigate
answers for every domain involved.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Runs the correlation script, writes the report | Ubuntu 24.04 / any OS with Python 3 | Yes | 1 |
| Secure Access tenant | Optional: rebuild the remediated policy | Trial / dCloud demo, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    DNS["data/dns.csv"] --> T["incident_timeline.py"]
    WEB["data/web.csv"] --> T
    DLP["data/dlp.csv"] --> T
    INV["data/investigate.json"] --> T
    POL["configs/policy-before.yaml"] -.-> R["Analyst report + policy-after"]
    T --> R
```

## 5. IP Addressing Table

| Identity | Internal IP | Notes |
|---|---|---|
| erin@corp.example.com | 10.0.10.25 | finance analyst |
| frank@corp.example.com | 10.0.10.26 | HR |
| alice@corp.example.com | 10.0.10.21 | control user |

## 6. VLAN Table

Not applicable — log analysis lab; all users are on USERS 10.0.10.0/24 behind the SSE.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/dns.csv](data/dns.csv), [data/web.csv](data/web.csv), [data/dlp.csv](data/dlp.csv) | Synthetic SSE exports (UTC) |
| [data/investigate.json](data/investigate.json) | Synthetic Investigate answers |
| [configs/policy-before.yaml](configs/policy-before.yaml) | Policy at incident time (simplified representation) |
| [configs/policy-after.yaml](configs/policy-after.yaml) | Reference remediation |
| [scripts/incident_timeline.py](scripts/incident_timeline.py), [scripts/test_incident_timeline.py](scripts/test_incident_timeline.py) | Correlation and tests |

## 8. Implementation Steps

**Task 1 — Scope.** `python3 incident_timeline.py ../data` (all users), then `--user erin@corp.example.com`. Write the
timeline in five lines: what, when, where, how much, which rule allowed it.

**Task 2 — Interpret Investigate for each domain** (use the field table of lab 04-03):

| Domain | Status / categories | Risk / age / SecureRank2 | Your reading |
|---|---|---|---|
| chat.ai.example.net | ? | ? | ? |
| summarize-pro.example.net / api.… | ? | ? | ? |
| q9zk2v7x1m.example.net | ? | ? | ? |
| files.example.org | ? | ? | ? |

**Task 3 — Explain each miss** against `policy-before.yaml`. For every event that should have been stopped, name the
control that should have acted and why it did not (no decryption, wrong DLP destination, monitor action, rule order,
categorisation timing).

**Task 4 — Remediate.** Write `policy-after` yourself before opening the reference. Rules: keep business working
(sanctioned AI stays available), every exception has an owner and expiry, DLP moves to block only where the monitor
period showed few false positives.

**Task 5 — Rebuild in Secure Access (optional).** Labels may differ by release.

1. Security profile: replace the wildcard **Do Not Decrypt** entry with the exact partner FQDN.
2. Internet access rules: add *Newly Seen Domains* to the security block rule; block destination list
   `SOC-AUTO-BLOCK`; allow the sanctioned AI app for staff; block the rest of Generative AI and uncategorised
   destinations (or *Warn* while users adapt).
3. DLP: real-time rules for Generative AI **and** uncategorised destinations, action Block; AI guardrails on the
   sanctioned AI app.
4. Retro-hunt: **Monitor > Activity Search** for any identity that queried the C2 or summariser domains in the last
   30 days; add both to `SOC-AUTO-BLOCK`; open an endpoint investigation for erin's laptop (module 05, lab 05-09).

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 4 passed |
| Findings for erin | 1 uninspected bulk upload, 1 allowed known-bad, 1 monitor-only DLP |
| Your defect list | six items, each mapped to a change in policy-after |
| Policy review | every do-not-decrypt and allow exception is an exact FQDN or category with owner + expiry |

## 10. Expected Output

Real output captured here (`--user erin@corp.example.com`):

```text
2026-12-29T09:58:10Z  DNS  erin@corp.example.com    chat.ai.example.net Allowed
2026-12-29T09:58:30Z  DLP  erin@corp.example.com    chat.ai.example.net credit_card=3 Monitored (RT-GenAI-PCI)
2026-12-29T09:58:30Z  WEB  erin@corp.example.com    POST chat.ai.example.net out=812 decrypted=yes rule=AI-allowed-for-all
2026-12-29T10:02:44Z  DNS  erin@corp.example.com    summarize-pro.example.net Allowed
2026-12-29T10:02:45Z  DNS  erin@corp.example.com    api.summarize-pro.example.net Allowed
2026-12-29T10:03:02Z  WEB  erin@corp.example.com    POST api.summarize-pro.example.net out=1482113 decrypted=no rule=Default-Internet
2026-12-29T10:31:19Z  DNS  erin@corp.example.com    q9zk2v7x1m.example.net Allowed
2026-12-29T10:31:20Z  DNS  erin@corp.example.com    q9zk2v7x1m.example.net Allowed
2026-12-29T10:31:25Z  WEB  erin@corp.example.com    POST q9zk2v7x1m.example.net out=2048 decrypted=no rule=Default-Internet

FINDINGS
- UNINSPECTED BULK UPLOAD: erin@corp.example.com sent 1482113 bytes to api.summarize-pro.example.net (not decrypted); Investigate: status=0 risk=77 categories=['Newly Seen Domains'] created=2026-12-22
- ALLOWED TO KNOWN-BAD: erin@corp.example.com reached q9zk2v7x1m.example.net (Command and Control) via rule Default-Internet; DNS was allowed too -> check rule order / identity / policy timing
- DLP MONITOR ONLY: RT-GenAI-PCI matched credit_card=3 for erin@corp.example.com -> data left
```

## 11. Troubleshooting Scenarios

**Fault 1 — "The timeline is out of order."** Break: change one `web.csv` timestamp to local time (`2026-12-29T13:03:02+03:00`).
Symptom: the upload appears after the C2 beacon. Lesson: normalise every source to UTC before correlating; string sort
works only for one consistent format.

**Fault 2 — "DLP did not fire, so nothing left."** Discussion: the summariser upload produced **no** DLP event at all.
Absence of an alert is not absence of exfiltration: the traffic was not decrypted and the destination was not in the
DLP rule's scope. Always check *could* the control see it.

**Fault 3 — "The C2 domain is in the block category, the policy must be broken."** Compare Investigate `created`
(26 Dec) with the event (29 Dec) and the fact that DNS was **Allowed** with no category in `dns.csv`. The category was
assigned after the event. The control worked as configured; the gap was predictive (risk score/DGA would have flagged
it — see lab 04-07's automation) and the remediation is a retro-hunt plus Newly Seen Domains blocking.

## 12. Final Solution

Defects found and fixes (reference: [policy-after.yaml](configs/policy-after.yaml)):

| # | Defect | Evidence | Fix |
|---|---|---|---|
| 1 | Do-not-decrypt `*.example.net` (temporary partner fix) covered the AI wrapper | `decrypted=no` on the 1.48 MB upload | Exact FQDN exception with owner/expiry |
| 2 | DLP only scoped to *Generative AI*; the wrapper was uncategorised/newly seen | no DLP event for summarize-pro | Add Uncategorized to DLP destinations; block unsanctioned AI |
| 3 | DLP rules in Monitor | `Monitored` actions with matches | Block (monitor period is over) |
| 4 | `AI-allowed-for-all` allowed every AI app | rule name on the chat POST | Sanctioned AI only; block the rest |
| 5 | AI guardrails disabled | policy-before | Enable guardrails on the sanctioned AI app |
| 6 | Newly Seen Domains not blocked; categorisation of the C2 arrived later | DNS Allowed, created 26 Dec, risk 100 now | Block Newly Seen Domains; retro-hunt; destination list; endpoint IR |

Investigate reading: chat.ai — benign, sanctioned, low risk; summarize-pro — unclassified but Newly Seen, 7 days old,
risk 77, negative SecureRank2: high-risk unsanctioned service; q9zk2v7x1m — now malicious C2, DGA −88, 3 days old at
event time; files.example.org — benign storage, the HR keyword match is a separate (monitor-only) DLP issue.

## 13. Lessons Learned

- Exfiltration hides where inspection is off: review decryption exceptions as security-critical configuration.
- DLP scope must include where data actually goes (uncategorised and newly seen destinations), not only named
  categories.
- Monitor mode is a phase with an end date.
- Intelligence changes after the fact; retro-hunt when a domain becomes malicious.
- Generative-AI policy = sanctioned app + DLP + AI guardrails + block the rest.

## 14. Cleanup and Reset

1. Delete `scripts/__pycache__`; revert any edits to `data/*.csv` (`git checkout -- data`).
2. Keep your report out of the repository if it contains real data from a tenant.
3. In a real tenant remove the lab rules and test destination-list entries created in task 5.
