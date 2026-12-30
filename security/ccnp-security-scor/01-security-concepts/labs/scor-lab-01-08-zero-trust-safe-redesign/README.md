# Lab 01-08 — Zero Trust and SAFE Redesign, AI Threat Model and an API Code Review

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-08-zero-trust-safe-redesign` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 300 minutes |
| Platforms | One VM or PC with Python 3.10+ |
| Requirements | Python 3.10+, PyYAML, requests, pytest; lab 01-04 mock FMC |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.1, 1.2, 1.3, 1.4, 1.7, 1.8, 1.9, 1.10 |
| Validation status | Static review of the procedure. `zt_assess.py` (as found and target) and the pytest review suite (as-found and reviewed `auto_block.py`) were executed on Python 3.13 while writing the lab; section 10 is real output |

## 1. Objective

- Express a security architecture as data and evaluate it automatically against **zero trust** (every access to a
  crown jewel has a PEP, identity, posture, no trust by location) and **SAFE** (each place in the network covers the
  threat-defense, security-intelligence and segmentation domains).
- Redesign the architecture to pass every rule, choosing Cisco controls per place and justifying each.
- Threat-model an AI assistant against OWASP LLM risks and map guardrails to it.
- Review a Python FMC automation script, find five security and correctness defects, prove them with tests and fix
  them (objective 1.10).

## 2. Scenario

After the phishing incident (labs 01-03, 01-06) the CISO wants an architecture review before the budget meeting:
*"Show me where we rely on implicit trust, where SAFE says we are blind, and whether the contractor's blocking
script is safe to run every five minutes."* The deliverable must be repeatable — the same check will gate every
future design change.

## 3. Required Devices

| Device | Platform | Role |
|---|---|---|
| ANALYST01 | Python 3.10+ with PyYAML, requests, pytest | Runs the assessment and the tests |
| FMC-MOCK | `../scor-lab-01-04-threat-intel-zero-trust-api/scripts/mock_fmc.py` (started by the tests) | API target |

## 4. Topology

SAFE view of *corp.example.com* (target state — fill in the controls you choose):

```mermaid
flowchart LR
    subgraph Edge["Internet edge"]
      E1["NGFW/IPS · DDoS · VPN · DNS security · intel"]
    end
    subgraph Campus
      C1["802.1X/SGT · DNS · EDR"]
    end
    subgraph Branch
      B1["SD-WAN FW · NGFW · DNS · EDR"]
    end
    subgraph WAN
      W1["GETVPN · NetFlow analytics · NGFW at aggregation"]
    end
    subgraph DC["Data centre"]
      D1["SGT · micro-segmentation · NetFlow · NGFW"]
    end
    subgraph Cloud
      K1["CSPM · CASB · workload micro-seg · DNS"]
    end
    Campus --> WAN --> DC
    Branch --> WAN
    Edge --> DC
    Edge --> Cloud
    PDP["PDP: ISE · Duo · Secure Access policy"] -. "decisions" .-> E1 & C1 & B1 & D1 & K1
```

## 5. IP Addressing Table

Not applicable — design and code-review lab (the mock FMC listens on a random 127.0.0.1 port during tests).

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/control-catalog.yaml](data/control-catalog.yaml) | Control → SAFE secure domain(s) |
| [data/architecture-asfound.yaml](data/architecture-asfound.yaml) | Architecture as documented today |
| [scripts/zt_assess.py](scripts/zt_assess.py) | Rule engine; exit code = number of failed rules |
| [scripts/auto_block.py](scripts/auto_block.py) | Contractor's FMC script (as found, defective) |
| [tests/test_auto_block.py](tests/test_auto_block.py) | Review tests (`AUTO_BLOCK_IMPL=scripts` or `solution`) |
| [solution/](solution/) | Reference target architecture and reviewed script — use after your own attempt |

## 8. Implementation Steps

**Task 1 — Baseline.**

```bash
pip install pyyaml requests pytest
python3 scripts/zt_assess.py data/control-catalog.yaml data/architecture-asfound.yaml
```

For each FAIL write the exam objective, the real-world risk and one Cisco control that fixes it (for example:
campus lacks threat defense → Secure Endpoint/EDR and DNS-layer security; developers reach source code with no PEP →
ZTNA through Secure Access with Duo device health).

**Task 2 — Redesign.** Copy the as-found file to `architecture-target.yaml` and change it until the tool reports
16/16. Rules for yourself: add only controls you can justify, keep a change log (what, why, which SAFE domain), and
prefer controls that serve several places (DNS-layer security, EDR, intel feed).

**Task 3 — AI assistant threat model.** For the support assistant from lab 01-03 fill the table:

| Asset / interaction | Threat (OWASP LLM) | Control | Where enforced (PEP) |
|---|---|---|---|
| User prompt | LLM01 direct injection | input classification, least privilege | Gateway in front of the model |
| Retrieved documents | LLM01 indirect injection, LLM08 embedding leakage | source trust + tenant filter at retrieval | Vector store query layer |
| System prompt | LLM07 leakage | no secrets in prompts; output filter | App + output gateway |
| Tools | LLM06 excessive agency | allow-list + human approval | Tool broker |
| Model artefacts | LLM03 supply chain | pinned hashes, signed artefacts, SBOM | Build/deploy pipeline |

Add two rows of your own (for example LLM10 unbounded consumption → rate limits and quotas; LLM05 improper output
handling → encode output before rendering it in the web UI).

**Task 4 — Code review of `auto_block.py` (objective 1.10).** Read the script and predict, without running it, five
defects. Then run the review suite against the as-found script:

```bash
(cd tests && python3 -m pytest -q)
```

Fix a **copy** of the script (or edit it in place) until all five tests pass, then compare with
`solution/auto_block.py`:

```bash
(cd tests && AUTO_BLOCK_IMPL=solution python3 -m pytest -q)
```

**Task 5 — Present.** One slide: before/after rule count, top five changes with SAFE domain, the AI threat model
and the code-review findings with CVSS-style severity.

## 9. Verification

| # | Success criterion (measurable) | Evidence |
|---|---|---|
| 1 | `zt_assess.py` on your target file prints `16/16 rules pass` and exits 0 | Section 10 |
| 2 | Every place lists ≥ 1 control per required domain, and every change has a written justification | Change log |
| 3 | All three crown-jewel flows: PEP named, identity + posture, `trust_by_location: false` | YAML |
| 4 | Review suite: 5 failed as found, **5 passed** after your fix | pytest |
| 5 | AI threat model covers at least LLM01, 03, 06, 07, 08 plus two more | Task 3 table |

## 10. Expected Output

Real output (Python 3.13):

```text
$ python3 scripts/zt_assess.py data/control-catalog.yaml data/architecture-asfound.yaml
PASS  1.9  SAFE place internet-edge               ok
FAIL  1.9  SAFE place campus                      missing domains: security-intelligence, threat-defense
FAIL  1.9  SAFE place branch                      missing domains: security-intelligence, threat-defense
FAIL  1.9  SAFE place datacenter                  missing domains: threat-defense
FAIL  1.9  SAFE place cloud                       missing domains: security-intelligence, segmentation, threat-defense
FAIL  1.9  SAFE place wan                         missing domains: security-intelligence, segmentation, threat-defense
FAIL  1.8  flow finance-users-to-payroll          no posture; trusts network location
PASS  1.8  flow vpn-users-to-hr-app               ok
FAIL  1.8  flow developers-to-source-code         no PEP; no posture; trusts network location
FAIL  1.8  privileged access                      missing: jump_host, mfa, session_recording
FAIL  1.4  phishing controls                      dmarc=none url_rewriting=False
FAIL  1.3  AI assistant guardrails                missing: artifact_pinning, output_filter, tenant_filter, tool_approval
FAIL  1.7  intel consumption                      points=['ngfw'] expiry=False
FAIL  1.2  vulnerability prioritisation           uses ['cvss']
FAIL  1.1  crypto inventory / PQC plan            required for HNDL risk
FAIL  1.10 API automation hygiene                 tests=False tls_verify=False
2/16 rules pass

$ python3 scripts/zt_assess.py data/control-catalog.yaml solution/architecture-target.yaml | tail -1
16/16 rules pass

$ (cd tests && python3 -m pytest -q)
FAILED test_auto_block.py::test_tls_verification_enabled - assert False is no...
FAILED test_auto_block.py::test_token_not_printed - AssertionError: assert 'e...
FAILED test_auto_block.py::test_sees_all_pages - AssertionError: assert 25 == 30
FAILED test_auto_block.py::test_purge_only_owned_objects - AssertionError: as...
FAILED test_auto_block.py::test_refuses_protected_address - Failed: DID NOT R...
5 failed in 2.62s

$ (cd tests && AUTO_BLOCK_IMPL=solution python3 -m pytest -q)
.....                                                                    [100%]
5 passed in 2.11s
```

## 11. Troubleshooting Scenarios

The as-found state contains 14 architecture gaps (section 10) and five code defects. Code defects first:

| # | Symptom |
|---|---|
| C1 | Works against an FMC with a self-signed certificate "without problems" |
| C2 | The SIEM that collects the script's stdout contains reusable credentials |
| C3 | Objects beyond the first 25 are never purged |
| C4 | A backup job's object `BACKUP-TI-SYNC` disappeared |
| C5 | A partner feed containing 10.0.10.25 isolated an internal workstation |

<details><summary>Answer key</summary>

| # | Root cause in `auto_block.py` | Fix | Exam angle (1.10) |
|---|---|---|---|
| C1 | `self.s.verify = False` | Verify against the FMC CA (`FMC_CA_BUNDLE`) | Read `verify=` in every `requests` call |
| C2 | `print(f"... token={self.token}")` — the access token is a bearer credential | Log identity and domain only | Tokens and passwords never in logs |
| C3 | `objects()` reads one page (default limit 25), ignores `paging.next` | Loop over `offset`/`limit` | FMC paginates every collection |
| C4 | `"TI-" in o["name"]` matches anywhere in the name | `startswith("TI-")` — own only what you created | Scope destructive calls narrowly |
| C5 | No validation or allow-list before `add()`; errors ignored | `ipaddress` validation, protected prefixes, `raise_for_status()` | Defensive automation; idempotent and safe |

Architecture gaps: see `solution/architecture-target.yaml` — every FAIL line maps to one or more added controls or
changed flags. Different valid answers exist; the check only proves coverage, your change log proves judgement.

</details>

## 12. Final Solution

[`solution/architecture-target.yaml`](solution/architecture-target.yaml) passes 16/16;
[`solution/auto_block.py`](solution/auto_block.py) passes the review suite. Run the assessment in CI on every change
to the architecture file — it is now a control in its own right (governance as code).

## 13. Lessons Learned

- Zero trust is measurable: list the crown-jewel flows and check PEP, identity, posture and location trust for each.
- SAFE is a coverage map: per place in the network, are threat defense, segmentation and intelligence present?
- Automation is part of the attack surface; review it like any other privileged code — TLS, secrets, scope,
  pagination, validation.
- AI features need the same treatment: threat-model the data paths and give the model the least privilege possible.

## 14. Cleanup and Reset

```bash
rm -f architecture-target.yaml; rm -rf tests/__pycache__ tests/.pytest_cache scripts/__pycache__ solution/__pycache__
```

The mock FMC runs only inside the pytest process; nothing else was installed beyond the pip packages.
