# Lab 04-03 — Reading Investigate Scores and Indicators

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-03-investigate-scores-and-indicators` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Any workstation (VMware Workstation, VirtualBox or a container) |
| Requirements | Python 3.10+ and pytest (free); optional Investigate access in a Secure Access trial or dCloud demo |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.5 |
| Validation status | Static review — `investigate_triage.py` and its tests were run here on the synthetic data (section 10 is real output); no live Investigate data was used |

## 1. Objective

- Read every field an analyst sees for a domain in Investigate and say what it measures, its range and which direction
  is bad.
- Separate **known-bad** evidence (categorisation status −1, security categories) from **predictive** evidence (risk
  score and its indicators, DGA, perplexity, SecureRank2, IP-space scores, WHOIS age).
- Avoid the two classic mistakes: blocking on a single weak signal (fast-flux CDN) and allowing an unclassified domain
  that is new, rare and lexically suspicious.
- Turn the reasoning into a small, testable decision script.

**Success criteria (measurable):** your worksheet (task 2) matches the answer key for all five domains;
`python3 -m pytest -q` in `scripts/` reports `5 passed`; you can name the top two risk-score indicators for each
domain above 70.

## 2. Scenario

The SOC receives a DNS activity export from Secure Access with five domains queried from the finance VLAN in the last
24 hours. Two are blocked already; three are not. The shift lead asks for a written verdict on each — allow,
investigate or add to the block destination list — with the evidence, before the morning change window.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Runs the script and holds the worksheet | Ubuntu 24.04 / any OS with Python 3 | Yes | 1 |
| Secure Access tenant | Optional: compare with live Investigate pages | Trial / dCloud demo, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    DATA["data/investigate-samples.json<br/>5 synthetic records"] --> SCRIPT["scripts/investigate_triage.py"]
    SCRIPT --> OUT["verdict + reasons per domain"]
    INV["Investigate UI / API (optional)"] -.-> DATA
```

## 5. IP Addressing Table

Not applicable — an analysis lab with no network devices. The sample records contain no IP addresses.

## 6. VLAN Table

Not applicable — no switching in this lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/investigate-samples.json](data/investigate-samples.json) | Synthetic records shaped like Investigate categorisation, security, risk-score and WHOIS answers |
| [scripts/investigate_triage.py](scripts/investigate_triage.py) | Explains each record and proposes an action (lab thresholds) |
| [scripts/test_investigate_triage.py](scripts/test_investigate_triage.py) | pytest cases that pin the expected verdicts |

## 8. Implementation Steps

**Task 1 — Field reference.** Study this table (meaning and ranges as documented for Investigate; thresholds are not
published by Cisco, so the lab chooses its own).

| Field | What it measures | Range / direction |
|---|---|---|
| Categorisation `status` | Cisco's verdict | −1 malicious, 0 unclassified, 1 benign |
| Security categories | Why it is malicious (Malware, Phishing, Command and Control, Cryptomining, Newly Seen Domains, DNS Tunneling VPN, …) | list |
| Content categories | What the site is about (used by acceptable-use policy) | list |
| Risk score | Predicted likelihood the domain is or will be malicious | 0–100, higher = riskier |
| Risk indicators | What drives the risk score: lexical, keyword, popularity over 1/7/30/90 days, geo popularity, TLD rank, existing block status | each normalised 0–100, higher = contributes more risk |
| `dga_score` | How algorithm-generated the name looks | −100 (very DGA-like) … 0 |
| `perplexity`, `entropy` | Randomness of the characters | higher = more random |
| `securerank2` | Query-pattern reputation (who asks, like PageRank for DNS) | about −100…+100, negative = suspicious |
| `asn_score`, `prefix_score`, `rip_score` | Reputation of the hosting AS, prefix and IPs | more negative = worse neighbourhood |
| `fastflux` | Many short-lived A records | true can be botnet **or** a CDN |
| `geodiversity`, `ks_test` | Where queries come from; how unusual that spread is | ks_test near 0 = normal spread |
| `popularity` | Relative number of unique querying clients | higher = more widely used |
| WHOIS created | Domain age | days |

**Task 2 — Worksheet.** Without the script, write for each domain in the JSON: status, top evidence, your action.

**Task 3 — Run the script and compare.**

```bash
cd scripts
python3 investigate_triage.py ../data/investigate-samples.json --today 2026-12-30
python3 -m pytest -q
```

**Task 4 — Change one threshold and predict.** Set `THRESHOLDS["risk_high"] = 90`, predict which verdict changes, run
again, then restore it. (`secure-login-example.org` drops from block to investigate: its 84 is no longer "high", but it
is still above the medium threshold.)

**Task 5 — Optional live comparison.** In Secure Access open **Investigate**, search a well-known domain and a domain that
appears in your blocked activity, and fill the same table. Note extra panels the API sample does not have: DNS query
volume graph, co-occurring domains, related domains, passive DNS (IPs and name servers), AS information and malware
samples linked from Secure Malware Analytics.

## 9. Verification

| Check | Expected |
|---|---|
| Script output | 2 BLOCK, 1 INVESTIGATE, 2 ALLOW |
| `pytest -q` | `5 passed` |
| Worksheet vs section 12 | Same action and at least two matching reasons per domain |

## 10. Expected Output

Real output, captured here:

```text
$ python3 investigate_triage.py ../data/investigate-samples.json --today 2026-12-30
www.example.com            benign        risk=  2  age=11461d  -> ALLOW
x7f3kq9zt2.example.net     malicious     risk=100  age=    3d  -> BLOCK
                            - security categories: Command and Control, Malware
                            - risk score 100 driven by Umbrella Block Status=100, Popularity 90 Day=99
                            - DGA-like name (dga_score -94.3)
                            - random-looking label (perplexity 0.97)
                            - suspicious query pattern (securerank2 -61.8)
                            - hosted in bad IP space (rip_score -52.0)
                            - registered 3 day(s) ago
                            - associated attack/threat: LabRAT (C2)
secure-login-example.org   unclassified  risk= 84  age=   10d  -> BLOCK
                            - risk score 84 driven by Popularity 30 Day=95, Keyword Score=92
                            - suspicious query pattern (securerank2 -12.4)
                            - registered 10 day(s) ago
cdn-77.example.net         unclassified  risk= 38  age= 4686d  -> ALLOW
                            - fast-flux answers (check whether it is a legitimate CDN)
newshop.example.org        unclassified  risk= 55  age=    1d  -> INVESTIGATE
                            - security categories: Newly Seen Domains
                            - registered 1 day(s) ago

$ python3 -m pytest -q -p no:cacheprovider
.....                                                                    [100%]
5 passed in 0.01s
```

## 11. Troubleshooting Scenarios

**Fault 1 — "The script blocks the CDN."** Break: change the block rule to
`status == "malicious" or len(reasons) >= 1`. Symptom: `cdn-77.example.net` becomes BLOCK and the test
`test_fast_flux_cdn_is_not_blocked_on_one_signal` fails. Root cause: one ambiguous indicator treated as proof. Fix:
require corroboration (status, several indicators, or a security category).

**Fault 2 — Reading the DGA score backwards.** Break: change the rule to `sec["dga_score"] >= THRESHOLDS["dga"]`. Symptom:
benign names are flagged "DGA-like" and the C2 name is not. Root cause: DGA score runs −100 (bad) to 0 (good). Fix:
`<=`.

**Fault 3 — Stale age.** Run without `--today`. Symptom: on a later date the new domains are no longer "young" and
`newshop.example.org` becomes ALLOW. Lesson: domain age and "Newly Seen" are time-relative; record the analysis date
in every verdict.

## 12. Final Solution

| Domain | Status | Decisive evidence | Action |
|---|---|---|---|
| www.example.com | benign | status 1, risk 2, decades old, very popular | Allow |
| x7f3kq9zt2.example.net | malicious | C2 + Malware categories, DGA −94.3, perplexity 0.97, rip −52, 3 days old | Block (already) |
| secure-login-example.org | unclassified | risk 84 (keyword + low popularity), lookalike login name, 10 days old, negative SecureRank2 | Block (destination list) and hunt for who visited |
| cdn-77.example.net | unclassified | only fast-flux, old domain, CDN content category, normal geo spread | Allow, monitor |
| newshop.example.org | unclassified | Newly Seen Domains, 1 day old, no other evidence | Investigate (or let the Newly Seen Domains category handle it) |

Script: [investigate_triage.py](scripts/investigate_triage.py).

## 13. Lessons Learned

- Status and security categories are **verdicts**; risk score and the numeric scores are **predictions** — act on a
  prediction only with corroboration.
- Know each score's direction: DGA and IP-space scores are negative when bad; risk score is high when bad.
- Low popularity alone is normal for small legitimate sites; combined with a login-themed lexical pattern and young age
  it is the classic phishing profile.
- Write the evidence, the date and the threshold you used; the next analyst can then reproduce the decision.

## 14. Cleanup and Reset

1. Revert any threshold edits: `git checkout -- scripts/investigate_triage.py` (or re-download the file).
2. Delete `scripts/__pycache__` and your worksheet if it contains real domains from a live tenant.
3. In a real tenant, remove any test domains you added to destination lists during task 5.
