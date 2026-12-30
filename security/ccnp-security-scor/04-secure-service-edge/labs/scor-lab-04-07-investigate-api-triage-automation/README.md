# Lab 04-07 — Investigate API Triage Automation

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-07-investigate-api-triage-automation` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Any workstation (VMware Workstation, VirtualBox or a container) |
| Requirements | Python 3.10+, requests, pytest (free); optional Secure Access Investigate and Policies API keys |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.5, 4.2 |
| Validation status | Static review — `triage_pipeline.py` was run here against `mock_apis.py` and its 4 tests pass (section 10 is real output); not run against a real tenant |

## 1. Objective

- Read and explain a Python script that calls Investigate (categorisation, security, risk score) and the Policies API
  (token, destination list) — the skill SCOR 1.10 also tests, applied to 4.5.
- Turn Investigate scores into a **corroborated** decision instead of a single-score rule.
- Build automation that is safe to run against production: **dry run by default**, normalised and de-duplicated input,
  **idempotent** writes, **rate-limit** handling (HTTP 429 + Retry-After), credentials only from the environment.
- Troubleshoot the typical API failures: 401, 404 for an unknown endpoint path, 429, malformed domain input.

**Success criteria (measurable):** `pytest -q` in `scripts/` prints `4 passed`; the dry run lists exactly two `block`,
one `investigate`, two `allow` and one `skip`; with `--apply` against the mock, list 7 holds exactly two destinations
after two consecutive runs.

## 2. Scenario

The SOC reviews the daily DNS activity export by hand and it takes an hour. You are asked to automate the first pass:
every **allowed** domain not already blocked is looked up in Investigate; high-confidence bad domains go to the
`SOC-AUTO-BLOCK` destination list; the rest are reported with who queried them. Change control demands a dry-run mode
and a log of what would change.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Runs the pipeline, mock and tests | Ubuntu 24.04 / any OS with Python 3 | Yes | 1 |
| Secure Access tenant | Optional real run with API keys | Trial / dCloud demo, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
sequenceDiagram
    participant P as triage_pipeline.py
    participant I as Investigate API
    participant T as Token endpoint
    participant D as Destination lists API
    P->>P: read CSV, normalise (lower case, strip dot), group, skip already-blocked
    loop each candidate domain
        P->>I: GET /domains/categorization/{d}?showLabels
        P->>I: GET /security/name/{d}
        I-->>P: 429 Retry-After (first time)
        P->>I: GET /security/name/{d} (retry)
        P->>I: GET /domains/risk-score/{d}
    end
    P->>P: decide(): verdict, then 2 of 3 signals
    alt --apply
        P->>T: POST /auth/v2/token (client credentials)
        P->>D: POST /policies/v2/destinationlists/{id}/destinations
    end
```

## 5. IP Addressing Table

Not applicable — the mock listens on 127.0.0.1; a real run uses the API endpoints of your tenant.

## 6. VLAN Table

Not applicable — no network devices.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/dns-activity-export.csv](data/dns-activity-export.csv) | Synthetic export (columns like an activity-search CSV) |
| [scripts/triage_pipeline.py](scripts/triage_pipeline.py) | The pipeline |
| [scripts/mock_apis.py](scripts/mock_apis.py) | Mock Investigate + Policies endpoints (synthetic data, one 429) |
| [scripts/test_triage_pipeline.py](scripts/test_triage_pipeline.py) | Tests |

## 8. Implementation Steps

**Task 1 — Read the script before running it.** Answer in writing: Which HTTP method and header does Investigate use?
(GET, `Authorization: Bearer`.) Where does the policies token come from? (`POST /auth/v2/token`, Basic auth,
`grant_type=client_credentials`.) What happens on 429? (sleep `Retry-After`, max 3 retries.) Why `quote(domain)`?
(the name is a path segment.) What prevents duplicates? (`norm()` + set grouping + server-side idempotency.)

**Task 2 — Tests.** `cd scripts && python3 -m pytest -q`.

**Task 3 — Dry run against the mock.**

```bash
python3 mock_apis.py 8098 &
export INV_API_BASE=http://127.0.0.1:8098 INV_API_TOKEN=inv-example-token
python3 triage_pipeline.py ../data/dns-activity-export.csv --today 2026-12-30
```

**Task 4 — Apply, twice.**

```bash
export SA_API_BASE=http://127.0.0.1:8098 SA_API_KEY=lab SA_API_SECRET=lab BLOCK_LIST_ID=7
python3 triage_pipeline.py ../data/dns-activity-export.csv --apply
python3 triage_pipeline.py ../data/dns-activity-export.csv --apply   # second run adds nothing
```

**Task 5 — Interpret the output as an analyst.** For each `block` line, state the two signals that fired (use lab
04-03's table). For `newshop.example.org`, explain why automation should not block (one weak signal: Newly Seen) and
which policy category already covers it.

**Task 6 — Real tenant (optional).** Create an Investigate API key and a Policies API key with the narrowest scope;
set `INV_API_BASE` to the Investigate base URL from the Secure Access API reference; create the destination list
`SOC-AUTO-BLOCK` and reference it in a block Internet access rule (lab 04-01); run the dry run first and review it
with a second analyst.

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 4 passed |
| Dry run | 2 block, 1 investigate, 2 allow, 1 skip; last line "dry run: nothing changed" |
| Two `--apply` runs | mock list 7 contains `q9zk2v7x1m.example.net`, `secure-login-example.org` only |
| `env \| grep -i secret` in your shell history / files | no secrets in files; only environment variables |

## 10. Expected Output

Real output captured here:

```text
$ python3 -m pytest -q -p no:cacheprovider
....                                                                     [100%]
4 passed in 1.14s

$ python3 triage_pipeline.py ../data/dns-activity-export.csv --today 2026-12-30
cdn-77.example.net           allow                  hits=1   identities=dave@corp.example.com
newshop.example.org          investigate            hits=1   identities=erin@corp.example.com
q9zk2v7x1m.example.net       block                  hits=1   identities=erin@corp.example.com
secure-login-example.org     block                  hits=2   identities=carol@corp.example.com
www.example.com              allow                  hits=2   identities=alice@corp.example.com
x7f3kq9zt2.example.net       skip (already blocked) hits=1   identities=HQ
dry run: nothing changed (use --apply)
```

## 11. Troubleshooting Scenarios

**Fault 1 — 401 on every Investigate call.** Break: `export INV_API_TOKEN=wrong`. Symptom: `requests.HTTPError: 401`.
Diagnose: the token is sent as Bearer; check the key type (Investigate keys differ from Policies keys) and expiry.

**Fault 2 — 404 for every domain on a real tenant.** Break: set `INV_API_BASE` with an extra `/v2` or missing path
prefix. Symptom: 404 on `/domains/categorization/...`. Diagnose: print `r.url`; compare with the API reference. Fix the
base URL, not the paths.

**Fault 3 — Script crashes after a few domains.** Break: set `max_retries=0` in `Investigate.__init__`. Symptom:
`HTTPError: 429` on the first `/security/name/` call. Fix: back off with Retry-After; keep a retry cap so a broken API
does not hang the pipeline.

**Fault 4 — Duplicate and mixed-case entries in the list.** Break: replace `norm(row["domain"])` with
`row["domain"]`. Symptom: `www.example.com` and `WWW.Example.com.` counted separately; `test_load_normalises_and_groups`
fails. Fix: normalise before grouping and before writing.

**Fault 5 — "It blocked a CDN."** Break: change `signals >= 2` to `signals >= 1`. Symptom: more blocks, including
domains with a single weak signal. Discuss the false-positive cost of automation.

## 12. Final Solution

Pipeline: [triage_pipeline.py](scripts/triage_pipeline.py) with dry-run default, normalisation, 429 handling,
corroboration rule `status == -1` → known bad, else block only if 2 of {risk ≥ 70, DGA ≤ −50, SecureRank2 ≤ −10}, and
idempotent destination-list writes; verified by [tests](scripts/test_triage_pipeline.py).

## 13. Lessons Learned

- Automation decisions should be **explainable**: print the inputs that led to each decision.
- Defaults matter: dry run by default, narrow API scopes, credentials in the environment.
- Handle 401/404/429 deliberately; they are the everyday failures of security APIs.
- Normalise indicators (case, trailing dot) before comparing or writing — duplicate entries hide real changes.

## 14. Cleanup and Reset

1. Stop the mock (`kill %1`); `unset INV_API_BASE INV_API_TOKEN SA_API_BASE SA_API_KEY SA_API_SECRET BLOCK_LIST_ID`.
2. Delete `scripts/__pycache__`.
3. In a real tenant remove the test entries from `SOC-AUTO-BLOCK` and revoke the lab API keys.
