# Lab 01-11 — Risk Prioritisation with CVSS, Weighting, Treatment and Defense-in-Depth Gaps

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-11-risk-prioritization-cvss-did` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any analyst workstation (VM or physical) with Python 3.10+ |
| Requirements | Python 3 standard library; sibling lab [01-03](../ccnacbr-lab-01-03-cvss-scoring-basics/README.md) present (its `cvss31.py` is imported) |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.1, 1.4.a–d, 1.5, 1.7.a–g |
| Validation status | Static review. `prioritize.py` was executed on the lab data while writing the lab; section 10 output is real. Findings and assets are fictional (no real CVE IDs) |

## 1. Objective

- Separate **threat, vulnerability, exploit and risk** for real-looking findings (1.4).
- Derive CVSS v3.1 **temporal** metrics (E, RL, RC) from exploit status and fix availability and **environmental**
  metrics (CR/IR/AR, MAV) from the asset's **CIA** requirements and exposure; explain each change of score
  (1.7.a–g, 1.1).
- Apply **risk scoring and weighting** (exposure, threat, criticality) plus a **policy override**, and place each
  finding in a remediation band (1.4 scoring, weighting).
- Choose a **risk treatment** (mitigate, transfer, avoid, accept) and justify it with **SLE/ALE** for the top risk
  (1.4 reduction, assessment).
- Map **defense-in-depth** coverage (layers × prevent/detect/respond) and find gaps (1.5).
- Audit a junior analyst's risk register and find five errors.

## 2. Scenario

The quarterly vulnerability scan produced ten findings on eight assets (`data/findings.csv`, `data/assets.csv`).
The CISO wants one ranked list with due dates for the risk committee tomorrow. A junior analyst already produced
`data/register-v0.csv`; it puts the isolated lab printer at the top and the VPN gateway — which the national CERT
says is being exploited — in the 30-day band. Produce the correct register, explain the differences, and show where
the layered controls are thin.

## 3. Required Devices

| Device | Role | Requirement |
|---|---|---|
| ANALYST01 | Analyst workstation | Python 3.10+, this lab and lab 01-03 side by side |

## 4. Topology

Logical view of the assets and the layered controls (from `data/controls.csv`):

```mermaid
flowchart LR
    I(("Internet")) --> VPN["VPN-GW 203.0.113.2<br/>high · internet"]
    I --> WAF["WAF"] --> PP["PAY-PORTAL 203.0.113.20<br/>crown jewel · DMZ"]
    I --> MG["MAIL-GW 203.0.113.25<br/>high · DMZ"]
    PP -->|"1433 only"| DB[("PAY-DB 10.0.100.21<br/>crown jewel")]
    VPN --> SRV["Servers 10.0.100.0/24<br/>HR-APP · BUILD-SRV"]
    U["Users 10.0.10.0/24<br/>KIOSK-01"] --> SRV
    LAB["Isolated lab VLAN<br/>LAB-PRN01"]
```

## 5. IP Addressing Table

| Asset | Address | Zone / exposure | Criticality | CR / IR / AR |
|---|---|---|---|---|
| PAY-PORTAL | 203.0.113.20 | DMZ / internet | crown jewel | H / H / H |
| PAY-DB | 10.0.100.21 | servers / internal | crown jewel | H / H / M |
| VPN-GW | 203.0.113.2 | edge / internet | high | M / H / H |
| HR-APP | 10.0.100.40 | servers / internal | high | H / M / L |
| BUILD-SRV | 10.0.100.30 | servers / internal | medium | M / H / L |
| KIOSK-01 | 10.0.10.57 | users / internal | low | L / L / M |
| LAB-PRN01 | 10.0.200.15 | isolated lab / isolated | low | L / L / L |
| MAIL-GW | 203.0.113.25 | DMZ / internet | high | H / M / H |

## 6. VLAN Table

Not applicable — paper/data exercise.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/assets.csv](data/assets.csv) | Asset inventory: exposure, criticality, CIA requirements, value, owner |
| [data/findings.csv](data/findings.csv) | Ten findings: base vector, exploit status, remediation availability |
| [data/controls.csv](data/controls.csv) | Controls per asset with layer and function |
| [data/weights.json](data/weights.json) | Weights, metric mappings, bands, policy override |
| [data/register-v0.csv](data/register-v0.csv) | The junior analyst's register (contains five errors) |
| [scripts/prioritize.py](scripts/prioritize.py) | Builds the vectors, scores them with `cvss31.py`, weights, bands, DiD matrix |

## 8. Implementation Steps

**Task 1 — Vocabulary (1.4)**

For LAB-VULN-03 (VPN path traversal) and LAB-VULN-01 (printer RCE) write: the vulnerability, a threat, the exploit,
the asset, and the risk in one sentence each. Why is the printer's risk low although its base score is 9.8?

**Task 2 — From base to environmental by hand (1.7)**

For LAB-VULN-04 (PAY-DB privilege escalation) build the full vector yourself:
base `AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H` + `E:F` (public exploit) + `RL:O` (official fix) + `RC:C` +
`CR:H/IR:H/AR:M` (from the asset). Score it with lab 01-03:

```bash
python3 ../ccnacbr-lab-01-03-cvss-scoring-basics/scripts/cvss31.py --explain \
  'CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H/E:F/RL:O/RC:C/CR:H/IR:H/AR:M'
```

Then do the same for LAB-VULN-01 with `MAV:A` (the printer is only reachable from the isolated lab VLAN). Explain
which metric group each change belongs to and who is allowed to set it (vendor/NVD vs your organisation).

**Task 3 — Weighting and bands (1.4)**

```bash
python3 scripts/prioritize.py --csv my-register.csv
```

Read `data/weights.json`. For the top three findings, write the multiplication out
(`env × w_exposure × w_threat × w_criticality`). Explain why LAB-VULN-03 is P1 although its risk number (19.4) is
below LAB-VULN-02 (19.6): the **policy override** for known-exploited, internet-facing flaws.

**Task 4 — Treatment and ALE (1.4)**

1. Choose a treatment for every finding (mitigate, transfer, avoid, accept) with owner and review date.
   Rules: crown-jewel and P1/P2 → mitigate; acceptance needs an owner, a reason and a review date; transfer
   (insurance) never replaces a control that is cheap to apply.
2. For LAB-VULN-02 (SQL injection, exposure of the payment database): asset value USD 4,000,000, exposure factor 0.25,
   ARO 0.3 without the fix and 0.03 with it; the fix (code change + WAF rule + test) costs USD 40,000 per year.
   Compute SLE, ALE before and after, and the annual net benefit.
3. LAB-VULN-10 (default banner on the VPN admin portal): argue for **avoid** (remove internet exposure of the admin
   portal) versus **accept**.

**Task 5 — Defense-in-depth gaps (1.5)**

Read the matrix printed by `prioritize.py`. For VPN-GW and BUILD-SRV, propose one control per missing function
(detect, respond, prevent) and the layer it sits in. Explain why VPN-GW's P1 finding is more urgent *because* of the
missing detect/respond layers.

**Task 6 — Audit the junior register**

Compare `data/register-v0.csv` with your `my-register.csv` row by row (vector used, score used, asset, band,
treatment). List the errors.

## 9. Verification

| # | Success criterion |
|---|---|
| 1 | LAB-VULN-04 environmental 7.2 by hand matches `prioritize.py`; LAB-VULN-01 environmental 6.7 with `MAV:A` |
| 2 | Ranked register: VPN-03 P1; PAY-PORTAL 02 and 09, PAY-DB 04 in P2; printer last (risk 2.1) |
| 3 | ALE: SLE 1,000,000; ALE before 300,000, after 30,000; net benefit 230,000 per year — mitigate |
| 4 | Every accepted risk has owner, reason and review date |
| 5 | DiD gaps named: VPN-GW (detect, respond), BUILD-SRV (prevent, respond), HR-APP (respond), KIOSK-01 and LAB-PRN01 (detect, respond) |
| 6 | All five errors in `register-v0.csv` found (section 11) |

## 10. Expected Output

Real output of `python3 scripts/prioritize.py`:

```text
 # finding      asset      base temp  env wExp wThr wCrit  risk  band
 1 LAB-VULN-03  VPN-GW      7.5  7.2  7.2  1.5  1.5   1.2  19.4  P1 - fix within 7 days (known exploited, internet-facing)
 2 LAB-VULN-02  PAY-PORTAL  8.1  7.3  7.9  1.5  1.1   1.5  19.6  P2 - fix within 30 days
 3 LAB-VULN-09  PAY-PORTAL  5.3  5.0  5.8  1.5  1.3   1.5  17.0  P2 - fix within 30 days
 4 LAB-VULN-04  PAY-DB      7.8  7.2  7.2  1.0  1.3   1.5  14.0  P2 - fix within 30 days
 5 LAB-VULN-06  BUILD-SRV   8.8  8.2  8.2  1.0  1.3   1.0  10.7  P3 - fix within 90 days
 6 LAB-VULN-05  HR-APP      5.4  5.0  5.6  1.0  1.1   1.2   7.4  P3 - fix within 90 days
 7 LAB-VULN-10  VPN-GW      5.3  4.6  4.6  1.5  0.8   1.2   6.6  P3 - fix within 90 days
 8 LAB-VULN-08  MAIL-GW     3.7  3.2  3.9  1.5  0.8   1.2   5.6  P4 - next cycle / accept
 9 LAB-VULN-07  KIOSK-01    8.8  7.9  7.0  1.0  1.1   0.6   4.6  P4 - next cycle / accept
10 LAB-VULN-01  LAB-PRN01   9.8  9.6  6.7  0.4  1.3   0.6   2.1  P4 - next cycle / accept

Defense in depth - layers with at least one control (P=prevent D=detect R=respond)
asset      perim  netwo  host   appli  data   missing functions
PAY-PORTAL P      P      D      P      R      none
PAY-DB     -      P      D      -      PR     none
VPN-GW     P      -      -      P      -      detect, respond
HR-APP     -      P      D      -      -      respond
BUILD-SRV  -      -      D      -      -      prevent, respond
KIOSK-01   -      P      -      -      -      detect, respond
LAB-PRN01  -      P      -      -      -      detect, respond
MAIL-GW    P      -      D      -      R      none
```

Notice how the environmental score moves in both directions: LAB-VULN-09 rises from 5.3 to 5.8 because PAY-PORTAL's
confidentiality requirement is High; LAB-VULN-07 falls from 8.8 to 7.0 because the kiosk's requirements are Low.

## 11. Troubleshooting Scenarios

Errors planted in `data/register-v0.csv` (find them before opening the key):

| # | Symptom in the junior register |
|---|---|
| T1 | The isolated lab printer is rank 1, P1 |
| T2 | A kiosk browser flaw appears as a PAY-PORTAL finding with risk 19.6 |
| T3 | PAY-DB privilege escalation scores only 6.3 |
| T4 | The known-exploited VPN flaw is P2 with `E:U` in its vector |
| T5 | Treatments for LAB-VULN-09 and LAB-VULN-10 |

<details><summary>Answer key</summary>

| # | Error | Correct |
|---|---|---|
| T1 | Ranked by **base** score only (9.8); no temporal, environmental (`MAV:A`, CR/IR/AR L) or weighting | env 6.7, risk 2.1, P4 — base scores describe the flaw, not *your* risk |
| T2 | Wrong asset join: LAB-VULN-07 is on A06 KIOSK-01, but A01's CIA requirements and weights were used | env 7.0 (CR/IR L), risk 4.6, P4. Check joins and inventory data quality — a bad CMDB produces bad priorities |
| T3 | CR and IR entered as L for a crown-jewel database (inverted requirements) | CR:H/IR:H/AR:M → env 7.2, risk 14.0, P2 |
| T4 | Exploit status "known-exploited" mapped to `E:U` (unproven) and the policy override ignored | `E:H`, env 7.2, P1 within 7 days by policy |
| T5 | LAB-VULN-09: "transfer to insurance" for a missing rate limit — a cheap control exists, so **mitigate** (rate limiting, CAPTCHA, account lockout alerts); insurance may also exclude known, unfixed weaknesses. LAB-VULN-10: "accept" with no owner, reason or review date — invalid acceptance; better **avoid** (remove admin portal from the internet) | Every treatment has an owner; acceptance is documented, signed and time-limited |

</details>

## 12. Final Solution

- **Order of work:** VPN-03 (P1, 7 days, plus add detect/respond on VPN-GW), then PAY-PORTAL 02 and 09, PAY-DB 04
  (P2), then BUILD-SRV 06, HR-APP 05, VPN-10 (P3), the rest P4.
- **ALE (LAB-VULN-02):** SLE = 4,000,000 × 0.25 = 1,000,000; ALE before = 1,000,000 × 0.3 = 300,000; after =
  1,000,000 × 0.03 = 30,000; reduction 270,000 − cost 40,000 = **230,000 per year** → mitigate.
- **Treatments:** mitigate for P1–P3; VPN-10 avoid (admin portal off the internet); MAIL-GW 08 accept with owner
  it-ops and review 2027-06-30 *or* fix in the next change window (cheap); printer 01 accept with compensating
  isolation, owner facilities, re-assess if the VLAN is ever connected; kiosk 07 mitigate by normal patching.
- **CIA link:** CR/IR/AR are the CIA triad expressed per asset; they are why the same flaw gets different scores
  on different assets.
- **DiD:** VPN-GW needs logging to the SIEM (detect) and an isolation/rollback runbook (respond); BUILD-SRV needs
  network segmentation or allow-listing (prevent) and backup/rebuild (respond).

## 13. Lessons Learned

- Base score = severity of the flaw; temporal = state of the world; environmental + weights = risk to *this*
  organisation. Never prioritise on base alone.
- Policy overrides (known exploitation on exposed systems) express threat intelligence that a formula smooths away.
- Data quality (asset joins, CIA requirements) decides the ranking as much as the formula does.
- Risk acceptance is a decision by an owner with a date, not an empty cell.
- Thin defense in depth raises urgency: one bypassed layer should not be the whole defence.

## 14. Cleanup and Reset

1. Delete `my-register.csv` and any spreadsheet copies.
2. `find .. -name __pycache__ -path '*01-03*' -exec rm -rf {} +` removes the bytecode cache created when
   `cvss31.py` was imported.
