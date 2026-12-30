# Lab 05-08 — Email Threat Defense Policy and Automated Remediation

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-08-email-threat-defense-policy-remediation` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Any Linux host or container; optional live mailbox from lab 05-04 |
| Requirements | Python 3.10+, PyYAML, pytest (free); optional ETD trial + Microsoft 365 trial tenant |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.7 |
| Validation status | Static review — `remediate.py` and its 3 tests were run here on a temporary Maildir (section 10 is real output) |

## 1. Objective

- Configure the ETD operating choices: **visibility** vs **remediation** mode (and the Microsoft Graph permissions each
  needs), **scan directions** (inbound, outbound, internal), **automated remediation per verdict**, **safe senders**.
- Explain why internal mail scanning matters (compromised internal accounts) and why "safe sender" must never bypass
  BEC, phishing or malicious verdicts.
- Run an automated-remediation engine on a real Maildir and compare a good and a broken policy.
- Triage remediated messages and handle a false positive.

**Success criteria (measurable):** `pytest -q` prints `3 passed`; with `etd-policy.yaml` exactly three messages move to
`.Quarantine` (spoofed login, CEO BEC, internal phishing) and two stay in INBOX; with the broken policy zero messages
move; your fault table names all six defects in `etd-policy-broken.yaml`.

## 2. Scenario

Corp's ETD tenant was set up by a project team that has left. A compromised account inside Corp just sent a phishing
message to a whole team and it was not touched; a CEO-impersonation message reached finance; staff complain that
newsletters disappear. You review the policy, fix it and prove the result.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| MAILHOST | Maildir + remediation engine | Ubuntu Server 24.04 (Dovecot optional) + Python 3 | Yes | 1 |
| ETD + Microsoft 365 | Optional real configuration | Trials, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    M365["Mailboxes (Microsoft 365)"] -->|"journal copy of messages"| ETD["Secure Email Threat Defense<br/>verdict engine"]
    ETD -->|"Graph API (read/write) remediation:<br/>move to Quarantine / Junk / Trash"| M365
    LAB["Lab: Maildir INBOX"] --> ENG["remediate.py + etd-policy.yaml"] --> FOLD[".Quarantine / .Junk / .Trash"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| MAILHOST | eth0 | 10.0.100.25/24 | only needed if you use the live mailbox from lab 05-04 |

## 6. VLAN Table

Not applicable — single host lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/etd-policy.yaml](configs/etd-policy.yaml) | Corrected policy (lab representation, not a Cisco export) |
| [configs/etd-policy-broken.yaml](configs/etd-policy-broken.yaml) | Inherited policy with six defects |
| [scripts/remediate.py](scripts/remediate.py), [scripts/verdict_from_headers.py](scripts/verdict_from_headers.py), [scripts/test_remediate.py](scripts/test_remediate.py) | Engine, verdict model, tests |
| [data/](data/06-internal-phish.eml) | Five messages incl. an internal phishing message |

## 8. Implementation Steps

**Task 1 — Build a Maildir with the lab messages.**

```bash
python3 -c "import mailbox,glob; md=mailbox.Maildir('/tmp/lab-md', create=True); [md.add(open(f,'rb').read()) for f in sorted(glob.glob('../data/*.eml'))]"
```

**Task 2 — Run the inherited policy and observe.** `python3 remediate.py /tmp/lab-md ../configs/etd-policy-broken.yaml`.

**Task 3 — Fault table.** Compare the two YAML files and the output; list each defect with its effect.

**Task 4 — Run the corrected policy**, then `pytest -q`. Inspect folders: `ls /tmp/lab-md/.Quarantine/new`.

**Task 5 — ETD configuration (optional tenant; check the ETD user guide for current labels).**

1. **Mode and permissions** — visibility-only needs read permissions; automated or manual remediation needs the
   read/write Microsoft Graph consent. Switching to remediation without re-consent leaves remediation failing.
2. **Message source / directions** — the journal rule decides what ETD sees: scope it to all messages (not only
   external) so internal and outbound mail are analysed.
3. **Policy > automated remediation** — BEC, Scam, Phishing, Malicious → move to Quarantine (Trash is not
   recoverable by users in the same way; Junk lets the user rescue it). Spam → Junk. Graymail → no action.
4. **Safe senders** — decide whether Microsoft safe-sender lists are honoured; never for BEC/Phishing/Malicious.
5. **Messages** — filter by verdict and remediation status; open the internal phishing message; use **Move to
   Quarantine** on a whole conversation if users already replied.
6. **False positive** — release a message from quarantine, and report the verdict so it improves.

**Task 6 — False-positive drill.** Pretend the partner invoice was quarantined. Write the steps you would take (release,
report misclassification, check whether a rule or safe-sender entry is needed, document) — do **not** add a broad
safe-sender entry.

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 3 passed |
| Corrected policy output | three `moved=Quarantine`, newsletter `safe-sender`, invoice `none` |
| Broken policy output | no message moved |
| `ls /tmp/lab-md/.Quarantine/{new,cur}` | three files |

## 10. Expected Output

Real output captured here (broken policy, then corrected policy on a fresh Maildir):

```text
$ python3 remediate.py /tmp/lab-md ../configs/etd-policy-broken.yaml
Invoice 2026-118                           Neutral   action=none              moved=-
Quick favour before my flight              BEC       action=safe-sender       moved=-
Shared file - password needed              Phishing  action=skipped-direction moved=-
Action required: confirm your portal login Phishing  action=safe-sender       moved=-
Winter sale - 30% off                      Graymail  action=trash             moved=-

$ python3 remediate.py /tmp/lab-md ../configs/etd-policy.yaml
Invoice 2026-118                           Neutral   action=none              moved=-
Quick favour before my flight              BEC       action=quarantine        moved=Quarantine
Shared file - password needed              Phishing  action=quarantine        moved=Quarantine
Action required: confirm your portal login Phishing  action=quarantine        moved=Quarantine
Winter sale - 30% off                      Graymail  action=safe-sender       moved=-

$ python3 -m pytest -q -p no:cacheprovider
3 passed in 0.08s
```

## 11. Troubleshooting Scenarios

The six defects of the inherited policy (try first, then check section 12):

| # | Symptom |
|---|---|
| 1 | Nothing is ever moved although verdicts are correct |
| 2 | Internal phishing from a compromised account untouched |
| 3 | CEO impersonation delivered |
| 4 | Spoofed partner phishing delivered |
| 5 | Newsletters vanish (users cannot find them) |
| 6 | Scam messages only in Junk |

Extra (real tenant): remediation shows *failed* for every message — the application was consented read-only; re-run
the consent with read/write permissions.

## 12. Final Solution

| # | Defect in `etd-policy-broken.yaml` | Fix |
|---|---|---|
| 1 | `mode: visibility` | `mode: remediate` (with read/write consent) |
| 2 | `scan_directions: [inbound]` | add `outbound`, `internal` (journal rule scope: all mail) |
| 3 | `BEC: none` | `BEC: quarantine` |
| 4 | Safe-sender bypass includes `Phishing`, `BEC`; spoofable partner and freemail "CEO" listed as safe | bypass only `Spam`, `Graymail`; remove those senders |
| 5 | `Graymail: trash`, `Spam: trash` | `Graymail: none`, `Spam: junk` |
| 6 | `Scam: junk` | `Scam: quarantine` |

Corrected policy: [etd-policy.yaml](configs/etd-policy.yaml).

## 13. Lessons Learned

- Visibility mode is a pilot, not protection; remediation needs write permissions.
- Scan internal mail: compromised accounts pass every authentication check.
- Safe-sender lists are an attacker's best friend if they bypass threat verdicts.
- Match the action to the verdict: quarantine threats, Junk for spam, leave graymail to users.

## 14. Cleanup and Reset

1. `rm -rf /tmp/lab-md`; delete `scripts/__pycache__`.
2. Real tenant: return the policy to your baseline, release or delete lab messages, revoke unused consents.
