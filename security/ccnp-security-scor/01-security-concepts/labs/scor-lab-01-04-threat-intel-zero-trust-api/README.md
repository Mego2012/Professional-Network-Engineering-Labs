# Lab 01-04 — Threat Intelligence to Enforcement, Zero Trust and SAFE

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-04-threat-intel-zero-trust-api` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | One VM or PC with Python 3.10+ (VirtualBox, VMware Workstation, Hyper-V, physical) |
| Requirements | Python 3.10+, `requests`, `pytest`. Optional FMCv in evaluation mode or a Cisco-hosted lab for a real FMC |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.7, 1.8, 1.9, 1.10 |
| Validation status | Static review of the procedure. `stix_author.py`, `stix_consume.py`, `mock_fmc.py`, `fmc_client.py` and the pytest suite were executed on Python 3.13 while writing the lab; section 10 is real output. The mock is not the real FMC |

## 1. Objective

- **Author** threat intelligence in STIX 2.1 (identity, campaign, indicators with patterns, validity, confidence,
  TLP marking, relationships), **share** it (TAXII collection model) and **consume** it with a policy (1.7).
- **Read and predict** a Python script that calls the FMC REST API: token authentication, domain UUID, pagination,
  idempotent object creation, 401 refresh and 429 back-off (1.10).
- Place each control in a **zero trust** model (subject, PDP/PEP, continuous verification) and in Cisco **SAFE**
  places in the network and secure domains (1.8, 1.9).

## 2. Scenario

The SOC confirmed the phishing campaign from lab 01-03. You must share the indicators with a partner ISAC (TLP:AMBER)
and block them on your own controls within the hour, automatically, without opening the firewall GUI.

## 3. Required Devices

| Device | Platform | Role | Licence |
|---|---|---|---|
| ANALYST01 | Python 3.10+ with `requests`, `pytest` | Runs the scripts | Free |
| FMC-MOCK | `scripts/mock_fmc.py` on 127.0.0.1 | Stands in for Secure Firewall Management Center | Free |
| (optional) FMCv | Evaluation mode or Cisco-hosted lab | Real API target (same client, real CA bundle) | Evaluation |

## 4. Topology

```mermaid
flowchart LR
    O["observations.csv<br/>(analyst)"] --> A["stix_author.py"] --> B["bundle.json<br/>STIX 2.1, TLP:AMBER"]
    B -->|"share: TAXII 2.1 collection<br/>(partner ISAC)"| P["Partner"]
    B --> C["stix_consume.py<br/>expiry + confidence policy"]
    C -->|"ipv4.txt"| F["fmc_client.py → FMC REST<br/>network group TI-BLOCK"]
    C -->|"domains.txt"| D["DNS-layer block list<br/>(Secure Access / RPZ)"]
    C -->|"sha256.txt"| E["Endpoint custom detection list"]
```

## 5. IP Addressing Table

| Item | Value |
|---|---|
| Mock FMC | `http://127.0.0.1:8443` (`MOCK_FMC_PORT` changes it). A real FMC is always HTTPS with a verified certificate |
| Indicators | 203.0.113.66, 198.51.100.77, 192.0.2.10 (RFC 5737), `login-corp-example.net`, EICAR SHA-256 |

## 6. VLAN Table

Not applicable — API and data lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/observations.csv](data/observations.csv) | Analyst observations (type, value, confidence, validity) |
| [scripts/stix_author.py](scripts/stix_author.py) / [scripts/stix_consume.py](scripts/stix_consume.py) | Produce and consume the STIX bundle |
| [scripts/mock_fmc.py](scripts/mock_fmc.py) | Local mock of the FMC REST API (token, paging, objects) |
| [scripts/fmc_client.py](scripts/fmc_client.py) | FMC client — credentials only from environment variables |
| [tests/test_fmc_client.py](tests/test_fmc_client.py) | pytest suite for the client against the mock |

## 8. Implementation Steps

**Task 1 — Author.**

```bash
python3 scripts/stix_author.py data/observations.csv > bundle.json
python3 -m json.tool bundle.json | less
```

Find in the bundle: the `pattern` of each indicator, `valid_from`/`valid_until`, `confidence`, the TLP:AMBER
`object_marking_refs`, and the `indicates` relationships to the campaign. Why are the ids UUIDv5 (deterministic)?
What may the partner do with TLP:AMBER information?

**Task 2 — Consume with a policy.**

```bash
python3 scripts/stix_consume.py bundle.json --now 2026-12-10 --min-confidence 50 --out out
```

Which indicator was skipped and why? Re-run with `--now 2026-12-20`: what happens to the phishing domain, and why
is expiry essential for an IP that may be reassigned to an innocent customer?

**Task 3 — Read the API client before running it (objective 1.10).** Answer from the code only:

1. Which URL and HTTP method obtain the token, and which **three response headers** does the script store?
2. Where does the domain UUID appear in later URLs?
3. What does `list_objects()` do when the response contains `paging.next`?
4. What happens on HTTP 401? On HTTP 429? On HTTP 400 *already exists*?
5. Where do the credentials come from, and how is TLS verification controlled?

**Task 4 — Run it against the mock.**

```bash
pip install requests pytest
(cd tests && python3 -m pytest -v)
MOCK_FMC_PORT=8443 python3 scripts/mock_fmc.py &
export FMC_URL=http://127.0.0.1:8443 FMC_USER=apiuser
read -rs FMC_PASS && export FMC_PASS        # type CHANGE_ME_LAB_ONLY (the mock's default)
python3 scripts/fmc_client.py block-group TI-BLOCK out/ipv4.txt
python3 scripts/fmc_client.py list | tail -4
```

On a real FMC (optional): create a dedicated API user (*System → Users*), set `FMC_URL=https://<fmc>` and
`FMC_CA_BUNDLE`, then reference `TI-BLOCK` as the destination of a **Block** rule above the general rules in the
access control policy and deploy. Explore the API interactively in the FMC **API Explorer** (`https://<fmc>/api/api-explorer`).

**Task 5 — Zero trust and SAFE mapping.** Complete both tables for this incident.

| Zero trust element (NIST SP 800-207) | In this lab / at corp.example.com |
|---|---|
| Subject and asset | User + device opening the phishing link |
| Policy decision point (PDP) | e.g. ISE / Duo / Secure Access policy engine |
| Policy enforcement point (PEP) | e.g. FTD rule with TI-BLOCK, DNS-layer resolver, Duo-protected app |
| Signals (continuous verification) | Threat intel, device posture, user risk, location |
| "Never trust, always verify" result | ? |

| SAFE place in the network | Control fed by this intel | SAFE secure domain |
|---|---|---|
| Internet edge | FTD network group TI-BLOCK | Threat defense |
| Branch / campus | DNS-layer block of `login-corp-example.net` | Secure services |
| Data centre | ? | Segmentation |
| Cloud | ? | Security intelligence |
| Endpoints (all places) | SHA-256 custom detection | Threat defense |
| Management | API user with least privilege, audit of API changes | Management / Compliance |

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | The bundle has 12 objects: 1 identity, 1 campaign, 5 indicators, 5 relationships | `python3 -c` count, section 10 |
| 2 | Consumption accepts 4 and skips the expired low-confidence indicator | Section 10 |
| 3 | `pytest` shows 6 passed | Section 10 |
| 4 | `TI-BLOCK` has 2 members and re-running the command does not duplicate objects | `fmc_client.py list` |
| 5 | Your answers to Task 3 match the code (peer check) and every row of Task 5 has a PDP or PEP named | Notes |

## 10. Expected Output

Real output (Python 3.13, mock FMC):

```text
$ python3 scripts/stix_consume.py bundle.json --now 2026-12-10 --min-confidence 50 --out out
ACCEPT [ipv4-addr:value = '203.0.113.66']                           conf=85 until=2026-12-31
ACCEPT [ipv4-addr:value = '198.51.100.77']                          conf=60 until=2026-12-31
ACCEPT [domain-name:value = 'login-corp-example.net']               conf=90 until=2026-12-15
ACCEPT [file:hashes.'SHA-256' = '275a021bbfb6489e54d471899f7db9d166 conf=95 until=2027-03-01
SKIP   [ipv4-addr:value = '192.0.2.10']                             expired
wrote out/ipv4.txt (2)
wrote out/domains.txt (1)
wrote out/sha256.txt (1)

$ (cd tests && python3 -m pytest -v)
test_fmc_client.py::test_login_sets_domain_and_token PASSED              [ 16%]
test_fmc_client.py::test_wrong_password_is_rejected PASSED               [ 33%]
test_fmc_client.py::test_pagination_returns_all_objects PASSED           [ 50%]
test_fmc_client.py::test_add_is_idempotent PASSED                        [ 66%]
test_fmc_client.py::test_expired_token_is_refreshed PASSED               [ 83%]
test_fmc_client.py::test_block_group PASSED                              [100%]
============================== 6 passed in 1.12s ===============================

$ python3 scripts/fmc_client.py block-group TI-BLOCK out/ipv4.txt
group TI-BLOCK id=92c98d55-3104-4f63-b15d-773496fd5ba8 members=2
$ python3 scripts/fmc_client.py list | tail -4
NET-SITE-30          10.30.0.0/16
TI-203.0.113.66      203.0.113.66
TI-198.51.100.77     198.51.100.77
32 network object(s)
$ FMC_PASS=wrong python3 scripts/fmc_client.py list
FMCError: login failed: HTTP 401
```

The 192.0.2.10 indicator is skipped as *expired* (valid one day) before the confidence check is reached; with a
later `--now` the domain is skipped too. Object ids are random per run.

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | In `list_objects()` remove the `offset += limit` line | The script never ends (same page forever) | Add a print of `paging` | Pagination must advance the offset (or follow `paging.next`) |
| 2 | Call `list_objects(limit=25)` with `expanded=False` and print `o['value']` | `KeyError: 'value'` | Inspect one item | Without `expanded=true` FMC returns only id, name, type, links |
| 3 | Start the mock with `MOCK_FMC_TOKEN_TTL=3` and remove the 401 branch in `request()` | `HTTP 401 ... Access token invalid` after a few calls | Status code | Access tokens expire (on FMC after 30 minutes, refreshable up to 3 times) — refresh, then log in again |
| 4 | Set `verify=False` "to make it work" with a real FMC | Works, but a MITM can steal the token | Code review | Install the FMC CA and pass `FMC_CA_BUNDLE`; never disable verification |

## 12. Final Solution

The working pipeline is `stix_author.py → stix_consume.py → fmc_client.py block-group` plus DNS-layer and endpoint
lists, all with expiry. The zero trust answer: every request is evaluated by a PDP using identity, device and threat
signals, and enforced at the PEP closest to the resource; SAFE places the same intel at the edge, branch, campus,
data centre, cloud and endpoint, inside the threat-defense, segmentation and security-intelligence domains.

## 13. Lessons Learned

- Intelligence is only as useful as its consumption policy: confidence, expiry, marking and the right enforcement
  point per indicator type.
- API scripts must be idempotent, paginate, refresh tokens, back off on rate limits and verify TLS.
- Zero trust is not a product: it is PDP + PEP + continuous signals, and threat intelligence is one of those signals.

## 14. Cleanup and Reset

```bash
kill %1 2>/dev/null; pkill -f scripts/mock_fmc.py || true
rm -rf bundle.json out/ .pytest_cache tests/__pycache__ scripts/__pycache__
unset FMC_URL FMC_USER FMC_PASS
```

On a real FMC delete the `TI-BLOCK` group and the `TI-*` objects (and the rule that references them), then deploy.
