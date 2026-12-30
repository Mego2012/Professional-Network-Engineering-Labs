# Lab 01-06 — Phishing Incident to Controls: E-mail, Intel Pipeline, Re-Triage and Zero Trust Gaps

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-06-phishing-incident-intel-pipeline` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | One VM or PC with Python 3.10+ |
| Requirements | Python 3.10+, `requests`; sibling labs 01-01, 01-03, 01-04 in the same checkout; optional FMCv evaluation |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.1, 1.2, 1.3, 1.4, 1.7, 1.8, 1.9, 1.10 |
| Validation status | Static review of the procedure. All scripts and the push to the mock FMC were executed on Python 3.13 while writing the lab; section 10 is real output |

## 1. Objective

- Explain from evidence why a spoofed mail was delivered, and stage DMARC enforcement without losing legitimate mail.
- Find and fix consumption-policy faults in an intel pipeline before it blocks your own services.
- Re-score mis-scored vulnerabilities (including one in an LLM application) and re-prioritise them.
- Map the incident to the zero trust and SAFE gaps that let it happen, and write measurable fixes.

## 2. Scenario

*"Accounts"* asked finance to change the bank details of a supplier. The mail looked internal. The SOC also received
an ISAC bundle and wants it enforced automatically, and the vulnerability team's weekly triage sheet must be signed
off. You are the engineer on call. Three deliverables: e-mail fix, safe intel push, corrected triage — and a one-page
gap list.

## 3. Required Devices

| Device | Platform | Role |
|---|---|---|
| ANALYST01 | Python 3.10+ with `requests` | Runs this lab's and the sibling labs' scripts |
| FMC-MOCK | `../scor-lab-01-04-threat-intel-zero-trust-api/scripts/mock_fmc.py` | FMC REST API stand-in |

## 4. Topology

```mermaid
flowchart LR
    subgraph Evidence
      M["messages-incident.json"]; D["dns-asfound.json"]; B["partner-bundle.json"]; T["triage-asfound.csv"]
    end
    M & D --> MA["mail_auth_check.py (lab 01-03)"]
    B --> P["intel_pipeline.py<br/>pipeline-asfound.json"] -->|"--push"| F["FMC (mock)<br/>TI-BLOCK"]
    P --> DNS["DNS-layer list"]
    T --> C["cvss31.py (lab 01-01)"]
```

## 5. IP Addressing Table

| Address / name | Role |
|---|---|
| 203.0.113.25 | HQ mail relay (in SPF) |
| 192.0.2.140 | New marketing e-mail provider `mailer.example.org` |
| 192.0.2.200 | Sender of the phishing mail |
| 10.0.10.25 | Internal workstation (the victim) — appears in the ISAC bundle |
| vpn.corp.example.com | Company VPN portal — appears in the ISAC bundle |

## 6. VLAN Table

Not applicable — analysis and API lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/messages-incident.json](data/messages-incident.json), [data/dns-asfound.json](data/dns-asfound.json) | E-mail evidence and DNS as found |
| [data/partner-bundle.json](data/partner-bundle.json) | ISAC STIX 2.1 bundle (7 indicators) |
| [data/pipeline-asfound.json](data/pipeline-asfound.json) | Consumption policy as found |
| [scripts/intel_pipeline.py](scripts/intel_pipeline.py) | Pipeline: policy → FMC group (`--push`) + DNS list |
| [data/triage-asfound.csv](data/triage-asfound.csv) | Analyst triage sheet with scores to check |
| [data/solution/](data/solution/) | Reference fixed DNS and pipeline policy — open only after your own fix |

## 8. Implementation Steps

**Task 1 — Why was I1 delivered?**

```bash
M=../scor-lab-01-03-phishing-controls-llm-risks/scripts/mail_auth_check.py
python3 $M data/dns-asfound.json data/messages-incident.json
```

Then decide the rollout: if you switch to `p=reject` today, what happens to I2? Compare I2 and I2b and write the
change request for the provider. Write your fixed `dns.json` and re-run.

**Task 2 — Dry-run the intel pipeline as found.**

```bash
python3 scripts/intel_pipeline.py data/pipeline-asfound.json data/partner-bundle.json --now 2026-12-10
```

Read `decide()` (objective 1.10): in which order are revocation, expiry, confidence and allow-lists evaluated? List
every indicator that must **not** be enforced and the config key that should have stopped it. Write your own fixed
config, dry-run it, then push it to the mock:

```bash
MOCK_FMC_PORT=8443 python3 ../scor-lab-01-04-threat-intel-zero-trust-api/scripts/mock_fmc.py &
export FMC_URL=http://127.0.0.1:8443 FMC_USER=apiuser; read -rs FMC_PASS && export FMC_PASS
python3 scripts/intel_pipeline.py my-pipeline.json data/partner-bundle.json --now 2026-12-10 --push
```

**Task 3 — Re-triage.** For each row of `data/triage-asfound.csv` recompute the score:

```bash
C=../scor-lab-01-01-threats-vulns-cvss-triage/scripts/cvss31.py
cut -d, -f4 data/triage-asfound.csv | tail -n +2 | xargs python3 $C
```

Mark each analyst score right or wrong, explain each error in metric terms, then order the five by risk using the
lab 01-01 rules (KEV, exposure, criticality). Note that a CVSS score for an LLM prompt-injection flaw depends heavily
on what the assistant can reach (scope change).

**Task 4 — Zero trust and SAFE gap list.** For the incident chain *lure → click → credential entry → mailbox rule →
payment request*, list one missing control per step, its SAFE secure domain and whether it is a PDP or PEP. Include
at least: phishing-resistant MFA, DNS-layer blocking, payment call-back process, impossible-travel / risky sign-in
policy, and outbound DLP.

## 9. Verification

| # | Success criterion (measurable) | Evidence |
|---|---|---|
| 1 | Fixed DNS: I1 → `reject`, I2b → `deliver`, I3 → `deliver`; I2 is listed as a known break that the provider change (I2b) removes | `mail_auth_check.py` |
| 2 | Fixed pipeline accepts exactly **2** IPs (203.0.113.66, 198.51.100.23) and **1** domain; 10.0.10.25, 192.0.2.50, 198.51.100.99 and vpn.corp.example.com are skipped with the right reason | dry run |
| 3 | No indicator is accepted with "never expires"; `verify_tls` is `true` | dry run |
| 4 | Mock push reports `pushed group TI-BLOCK with 2 member(s)` | `--push` |
| 5 | Two triage scores corrected (0601 → 8.2, 0603 → 5.9) with the metric explained | Task 3 |
| 6 | Gap list has ≥ 5 controls, each with SAFE domain and PDP/PEP role | Task 4 |

## 10. Expected Output

Real output (Python 3.13):

```text
$ python3 $M data/dns-asfound.json data/messages-incident.json
ID  SPF       DKIM  ALIGN     DMARC  ACTION     FLAGS
I1  softfail  none  none      fail   deliver    p=none: monitoring only; pressure/urgency wording
I2  pass      pass  none      fail   deliver    p=none: monitoring only
I3  pass      pass  spf+dkim  pass   deliver
I2b pass      pass  dkim      pass   deliver

$ python3 scripts/intel_pipeline.py data/pipeline-asfound.json data/partner-bundle.json --now 2026-12-10
ACCEPT                             ipv4-addr    203.0.113.66
ACCEPT (never expires!)            ipv4-addr    198.51.100.23
ACCEPT                             ipv4-addr    10.0.10.25
ACCEPT                             ipv4-addr    192.0.2.50
ACCEPT                             ipv4-addr    198.51.100.99
ACCEPT                             domain-name  login-corp-example.net
ACCEPT                             domain-name  vpn.corp.example.com
-> firewall group TI-BLOCK: ['203.0.113.66', '198.51.100.23', '10.0.10.25', '192.0.2.50', '198.51.100.99']
-> DNS-layer block list: ['login-corp-example.net', 'vpn.corp.example.com']
WARNING verify_tls=false: FMC certificate is not checked (acceptable only for a localhost mock)

$ cut -d, -f4 data/triage-asfound.csv | tail -n +2 | xargs python3 $C
 8.2 High     CVSS:3.1/AV:N/AC:L/PR:N/UI:R/S:C/C:H/I:L/A:N
 8.8 High     CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H
 5.9 Medium   CVSS:3.1/AV:N/AC:H/PR:N/UI:N/S:U/C:H/I:N/A:N
 7.5 High     CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H
 7.8 High     CVSS:3.1/AV:L/AC:L/PR:N/UI:R/S:U/C:H/I:H/A:H
```

With the reference fixes (`data/solution/`):

```text
ID  SPF       DKIM  ALIGN     DMARC  ACTION     FLAGS
I1  fail      none  none      fail   reject     pressure/urgency wording
I2  pass      pass  none      fail   reject
I3  pass      pass  spf+dkim  pass   deliver
I2b pass      pass  dkim      pass   deliver

ACCEPT                             ipv4-addr    203.0.113.66
ACCEPT                             ipv4-addr    198.51.100.23
SKIP allow-listed network          ipv4-addr    10.0.10.25
SKIP revoked                       ipv4-addr    192.0.2.50
SKIP confidence 15                 ipv4-addr    198.51.100.99
ACCEPT                             domain-name  login-corp-example.net
SKIP allow-listed domain           domain-name  vpn.corp.example.com
-> firewall group TI-BLOCK: ['203.0.113.66', '198.51.100.23']
-> DNS-layer block list: ['login-corp-example.net']
pushed group TI-BLOCK with 2 member(s)
```

## 11. Troubleshooting Scenarios

Faults planted in the evidence and configs:

| # | Symptom |
|---|---|
| F1 | Spoofed internal mail delivered although SPF does not pass |
| F2 | Planned move to `p=reject` would drop legitimate marketing mail |
| F3 | Pipeline would block an internal workstation and the company VPN portal |
| F4 | Pipeline enforces a revoked and a 15 %-confidence indicator |
| F5 | One indicator would stay blocked forever |
| F6 | API client runs with certificate verification off |
| F7 | Two triage scores are wrong |

<details><summary>Answer key</summary>

| # | Root cause | Fix |
|---|---|---|
| F1 | `_dmarc` is `p=none` (monitor only) and SPF ends `~all`, so a failing message is still delivered | Read `rua` reports, fix senders, then `p=quarantine` → `p=reject`; SPF `-all` |
| F2 | Provider sends with its own return-path **and** its own DKIM `d=` — neither aligns with `corp.example.com` | Provider signs with a `corp.example.com` selector (custom DKIM, I2b) or uses a custom return-path subdomain in your SPF |
| F3 | `allowlist_prefixes` / `allowlist_domains` empty. ISAC shared the *victim* address and a URL that contained the company domain | Allow-list own RFC 1918 space, own public edge and own domains; never auto-block your own assets |
| F4 | `honour_revoked: false`, `min_confidence: 0` | `true` and a threshold (50 here) agreed with the SOC |
| F5 | `default_ttl_days: null` and the indicator has no `valid_until` | Default TTL (30 days); review long-lived blocks |
| F6 | `verify_tls: false` | `true` + `FMC_CA_BUNDLE`; tokens sent over an unverified channel can be stolen |
| F7 | 0601 scored as if `S:U`/`C:L` (6.1) — the assistant reads data outside its own security scope (`S:C`, `C:H`) = **8.2**. 0603 scored 7.5 but attack complexity is High (DH group 2 needs a strong attacker) = **5.9** | Recompute from the vector; argue environmental context separately |

</details>

## 12. Final Solution

Reference artefacts: [`data/solution/dns-fixed.json`](data/solution/dns-fixed.json) and
[`data/solution/pipeline-fixed.json`](data/solution/pipeline-fixed.json). Risk order after re-triage:
0602 (KEV, high-criticality firewall) → 0601 (internet-facing assistant, 8.2) → 0604 → 0605 (KEV, workstation —
raise if users open external PDFs) → 0603 (disable DH group 2 in the next change window). Gap list: FIDO2/Duo
Verified Push (PDP/PEP at the IdP), DNS-layer security (PEP), DMARC reject (PEP at the gateway), payment call-back
(process), risky sign-in policy (PDP), outbound DLP (PEP), mailbox-rule alerting (detection).

## 13. Lessons Learned

- DMARC enforcement is a project: inventory senders from aggregate reports, align them, then enforce.
- Automated intel consumption needs guard rails: allow-lists, revocation, confidence, expiry and TLS verification.
- Scores written by hand drift; compute them from the vector and keep the vector in the ticket.
- Every incident step maps to a missing PDP/PEP or process control — that is how zero trust turns into a backlog.

## 14. Cleanup and Reset

```bash
pkill -f scripts/mock_fmc.py || true
rm -f my-pipeline.json dns.json; rm -rf scripts/__pycache__
unset FMC_URL FMC_USER FMC_PASS
```
