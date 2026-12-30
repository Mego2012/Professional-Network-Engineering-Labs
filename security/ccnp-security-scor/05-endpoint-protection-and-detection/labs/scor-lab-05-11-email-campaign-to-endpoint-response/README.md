# Lab 05-11 — Email Campaign to Endpoint Response (ETD × Secure Endpoint)

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-11-email-campaign-to-endpoint-response` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Any analyst workstation |
| Requirements | Python 3.10+, pytest (free); optional ETD / Secure Endpoint / XDR evaluations |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.7, 5.6 |
| Validation status | Static review — `campaign.py` and its 4 tests were run here on synthetic exports (section 10 is real output) |

## 1. Objective

- Treat e-mail detections as **campaigns**, not single messages: cluster by sender domain, attachment hash, URL host.
- Measure **remediation coverage**: removed, failed, never attempted, and why (consent, journal scope, verdict).
- **Join mail to endpoint**: received → file created → quarantined / executed → network connection, using Secure
  Endpoint event types.
- Produce a per-recipient response and the configuration fixes in ETD and Secure Endpoint.

**Success criteria (measurable):** `pytest -q` prints `4 passed`; you identify the 3 mailboxes where the campaign is
still present (lina, ap-shared, sami) and the 1 host that executed it (WS-HR-05); your fix list covers all five
defects in section 11.

## 2. Scenario

At 08:01 on 30 December an "overdue invoice" campaign with a macro document reached Finance and HR, followed at 08:20
by a credential-harvesting reply. ETD shows most messages remediated, so the mail team closed the ticket. The endpoint
team sees an *Executed Malware* event at 08:06. You reopen the case.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| SOC-WS | Analyst workstation | Ubuntu 24.04 + Python 3 | Yes | 1 |

## 4. Topology

```mermaid
sequenceDiagram
    participant A as Sender partner-example.net
    participant M as Microsoft 365 mailboxes
    participant E as Email Threat Defense
    participant P as Endpoints (Secure Endpoint)
    A->>M: 5 x invoice .docm (same SHA-256) + 1 x login URL
    M->>E: journal copies (shared mailbox not in scope)
    E->>M: auto-remediate Malicious/Phishing (lina: failed - read-only consent)
    M->>P: users open attachments before / despite remediation
    P-->>P: nora quarantined, omar file only, lina EXECUTED + C2, sami file only
```

## 5. IP Addressing Table

Not applicable — analysis of exports.

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/etd-messages.csv](data/etd-messages.csv) | Synthetic ETD message export (7 messages) |
| [data/endpoint-events.csv](data/endpoint-events.csv) | Synthetic Secure Endpoint events for recipients |
| [scripts/campaign.py](scripts/campaign.py), [scripts/test_campaign.py](scripts/test_campaign.py) | Clustering, coverage, join, response; tests |

## 8. Implementation Steps

**Task 1 — Read the ETD export.** Which messages belong together? Which copy has verdict *Neutral* although it carries
the same attachment hash? (Verdicts are per message; a copy delivered before the verdict engine had seen the file,
or sent to a different recipient, can be scored differently. The campaign view fixes that.)

**Task 2 — Run.** `cd scripts && python3 campaign.py ../data/etd-messages.csv ../data/endpoint-events.csv` then
`python3 -m pytest -q`.

**Task 3 — Close the mail gaps (ETD, optional tenant).** In **Messages**, filter on the sender domain or the attachment
SHA-256, select every copy (including the Neutral one) and **Move to Quarantine**; reclassify the Neutral copy as
Malicious so the engine learns; check **Settings / Microsoft 365 permissions** (the failed remediation shows the app
lacks read/write consent for lina's mailbox group); add the shared mailbox to the journal rule scope.

**Task 4 — Endpoint actions (Secure Endpoint).** Isolate WS-HR-05; remove the file on WS-FIN-31 and WS-AP-01; add the
SHA-256 to the simple custom detection list (lab 05-05) so the next copy is quarantined on creation; run Orbital/osquery
on all Finance/HR hosts for the C2 destination; reset lina's credentials; for rana check proxy/DNS logs (Secure Access
activity search, module 04) for clicks to `partner-example.net`.

**Task 5 — Block upstream.** Block `partner-example.net` in a Secure Access destination list (module 04) and on the
mail gateway; submit the attachment to Secure Malware Analytics (lab 05-07) for indicators.

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 4 passed |
| CAMPAIGNS | file campaign: 5 messages, remediation success 2 / failed 1 / none 2 |
| RESPONSE | 3 lines with `MAIL STILL IN MAILBOX`; 1 `EXECUTED` (WS-HR-05) |

## 10. Expected Output

Real output captured here:

```text
$ python3 campaign.py ../data/etd-messages.csv ../data/endpoint-events.csv
CAMPAIGNS
  partner-example.net|file:333333333333         msgs=5 verdicts={'Malicious': 4, 'Neutral': 1} remediation={'success': 2, 'failed': 1, 'none': 2}
  partner-example.net|url:partner-example.net   msgs=1 verdicts={'Phishing': 1} remediation={'success': 1}
  shop.example.org|other                        msgs=1 verdicts={'Graymail': 1} remediation={'none': 1}
RESPONSE
  nora@corp.example.com        WS-FIN-22  mail removed; endpoint quarantined
  omar@corp.example.com        WS-FIN-31  mail removed; file on disk, not executed -> remove + block hash
  lina@corp.example.com        WS-HR-05   MAIL STILL IN MAILBOX (verdict Malicious, remediation quarantine/failed); EXECUTED -> isolate host, reset credentials, forensic triage
  ap-shared@corp.example.com   -          MAIL STILL IN MAILBOX (verdict Malicious, remediation none); no endpoint activity seen
  sami@corp.example.com        WS-AP-01   MAIL STILL IN MAILBOX (verdict Neutral, remediation none); file on disk, not executed -> remove + block hash
  rana@corp.example.com        -          mail removed; URL lure -> check proxy/DNS logs for clicks, reset password if clicked

$ python3 -m pytest -q -p no:cacheprovider
4 passed in 0.02s
```

## 11. Troubleshooting Scenarios

| # | Defect | Evidence | Fix |
|---|---|---|---|
| 1 | Remediation **failed** for lina | `remediation_status=failed` | grant read/write Graph consent covering all mailbox groups; retry remediation |
| 2 | Shared mailbox never remediated | `ap-shared` Malicious with remediation `none` | include shared mailboxes in the journal scope / remediation policy |
| 3 | Neutral copy of a malicious file | sami's message | campaign-wide search by hash; reclassify; endpoint SCD list blocks it on disk |
| 4 | Endpoint quarantine only on one host | nora quarantined, omar/sami "Created file" | omar's and sami's endpoints did not convict at the time — add hash to SCD so detection does not wait for the cloud verdict |
| 5 | Ticket closed on mail metrics | executed on WS-HR-05 at 08:06 | always join mail to endpoint before closing |

## 12. Final Solution

Per recipient: nora — done (mail removed, file quarantined); omar — remove file, block hash; **lina — isolate WS-HR-05,
remove mail, reset credentials, triage**; ap-shared — remove mail, fix scope; sami — remove mail and file, reclassify;
rana — check clicks, reset password if clicked. Configuration: read/write consent, journal scope including shared
mailboxes, campaign-level reclassification, SCD list with the hash on all policies, domain block in Secure Access.

## 13. Lessons Learned

- Remediation coverage below 100 % is the norm; measure it per campaign.
- Verdicts are per message; campaigns join them. Search by hash and sender, not by subject.
- Mail and endpoint telemetry together tell you who is actually compromised.
- Close incidents on evidence of containment, not on a dashboard percentage.

## 14. Cleanup and Reset

1. Delete `scripts/__pycache__` and any edited copies of the CSV files.
2. Optional tenant: release or delete lab messages, remove lab hashes and domains from block lists, stop isolation.
