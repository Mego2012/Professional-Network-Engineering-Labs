# Lab 01-03 — CVSS v3.1 Scoring by Hand and by Script

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-03-cvss-scoring-basics` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Any Linux VM (VirtualBox, VMware Workstation, Hyper-V) or a physical workstation |
| Requirements | Python 3.10+ (standard library only); a browser for the FIRST calculator; no network devices |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.4.a–d, 1.7.a–g |
| Validation status | Static review of the lab procedure; `cvss31.py` was executed while writing the lab and cross-checked against an independent CVSS library on 20 000 random vectors (0 differences). Output below is real output of that script |

## 1. Objective

- Separate **vulnerability, threat, exploit and risk** in eight synthetic findings (1.4.a–d).
- Choose each CVSS v3.1 **base metric** — attack vector, attack complexity, privileges required, user interaction,
  scope, C/I/A impact — and justify the choice in one sentence (1.7.a–e).
- Calculate a base score by hand for one finding and confirm it with the calculator.
- Apply **temporal** metrics (exploit maturity, remediation level, report confidence) and **environmental** metrics
  (security requirements and modified base metrics) and explain how each moves the score (1.7.f, 1.7.g).
- Explain why a CVSS score is severity, not organisational risk.

## 2. Scenario

You have joined the SOC of a regional logistics company. The vulnerability-management team has eight new findings
from scans, a penetration test and vendor advisories. They are written in prose and have no scores. Your lead asks you
to write a CVSS v3.1 vector for each one so they can enter the ticketing system, and to explain to the IT manager why
the "9.8" finding on the admin portal changes once the portal is moved behind the VPN.

The finding IDs are synthetic (`LAB-2026-000x`); they are not real CVE entries.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST01 | Analyst workstation | Ubuntu Desktop 24.04 LTS (any OS with Python 3.10+ works) | Yes | 1 |

No network is needed. The FIRST web calculator is optional, for cross-checking.

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>Python 3 + cvss31.py<br/>data/register-exercise.csv"] -->|"optional cross-check (HTTPS)"| F["FIRST CVSS v3.1 calculator"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | any | DHCP or none | Offline analysis; no lab addressing used |

## 6. VLAN Table

Not applicable — single workstation, no lab network.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/cvss31.py](scripts/cvss31.py) | CVSS v3.1 calculator: base, temporal and environmental scores with every intermediate value (`--explain`), or a whole register (`--csv`) |
| [data/register-exercise.csv](data/register-exercise.csv) | Eight findings in prose; you fill the `vector` column |
| [data/answer-key.csv](data/answer-key.csv) | Instructor answer key (look only after Task 3) |
| [data/broken-vectors.csv](data/broken-vectors.csv) | Four malformed vectors for the troubleshooting section |

## 8. Implementation Steps

**Task 1 — Classify the vocabulary (1.4.a–d)**

1. Copy the lab folder to ANALYST01 and open `data/register-exercise.csv`.
2. For findings 0001, 0004 and 0008 write four lines: the **vulnerability** (the weakness), a plausible **threat**
   (actor or event), the **exploit** (the technique or code), and the **risk** (likelihood × impact in words).
   Example for 0001: vulnerability = command injection in the `host` parameter; threat = opportunistic criminals
   mass-scanning admin portals; exploit = an HTTP request with `;` followed by a shell command; risk = high
   likelihood (internet-facing, no login) × high impact (server takeover, pivot into the server VLAN).
3. Give each of the three findings a **qualitative risk score** = likelihood (1–5) × impact (1–5). Keep it; Task 6
   compares it with CVSS.

**Task 2 — Choose base metrics with a decision sequence (1.7.a–e)**

For every finding answer these questions in order and write the vector `CVSS:3.1/AV:_/AC:_/PR:_/UI:_/S:_/C:_/I:_/A:_`:

| Question | Metric |
|---|---|
| From where can the attacker launch the attack? Across routers → N; same local/logical network or radio range → A; needs a local session or a user to open a file locally → L; must touch the device → P | AV |
| Must conditions outside the attacker's control exist (race window, specific configuration, MITM position)? Yes → H, else L | AC |
| What privileges does the attacker need *before* the attack? None/Low/High | PR |
| Must another person do something (open, click, browse)? | UI |
| Does the impact reach a component under a *different security authority* (browser of another user, hypervisor, other tenants)? | S |
| What is the worst impact on confidentiality, integrity and availability of the impacted component? | C, I, A |

Hints: 0002 is cross-site scripting — think about whose browser runs the script. 0005 needs a cable in the device.
0006's timing window is outside the attacker's control. 0007 starts inside a guest and ends on the host.

**Task 3 — Calculate one score by hand, then check with the script**

1. Hand-calculate 0001 (`AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H`):
   - ISS = 1 − (1 − 0.56)³ = 1 − 0.085184 = 0.914816
   - Impact (scope unchanged) = 6.42 × 0.914816 = 5.8731
   - Exploitability = 8.22 × 0.85 × 0.77 × 0.85 × 0.85 = 3.8870
   - Base = Roundup(min(5.8731 + 3.8870, 10)) = Roundup(9.7601) = **9.8**
2. Run the calculator with `--explain` and compare every line with your numbers:

   ```bash
   cd ccnacbr-lab-01-03-cvss-scoring-basics
   python3 scripts/cvss31.py --explain 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H'
   ```

3. Put your vectors into the `vector` column and score the whole register:

   ```bash
   python3 scripts/cvss31.py --csv data/register-exercise.csv
   ```

4. Compare with `data/answer-key.csv`. For every difference, find the single metric that differs and decide who is
   right using the metric definitions in the [module](../../README.md#17-cvss-terms).

**Task 4 — Scope changed (1.7.e)**

1. Score 0002 twice: as the answer key (`S:C`) and with `S:U`:

   ```bash
   python3 scripts/cvss31.py --explain 'CVSS:3.1/AV:N/AC:L/PR:L/UI:R/S:C/C:L/I:L/A:N'
   python3 scripts/cvss31.py 'CVSS:3.1/AV:N/AC:L/PR:L/UI:R/S:U/C:L/I:L/A:N'
   ```

2. Note the difference (5.4 vs 4.6) and write why scope changed is correct: the vulnerable component is the help-desk
   web application, but the script executes in the agent's browser session (a different security authority).

**Task 5 — Temporal metrics (1.7.f)**

1. The vendor published an official fix for 0003 and a reliable exploit is public:

   ```bash
   python3 scripts/cvss31.py 'CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H/E:H/RL:O/RC:C'
   ```

2. For 0008, no exploit has been seen and the report is from a single researcher not yet confirmed by the vendor:
   `E:U/RL:U/RC:R`. Run it and note that the temporal score drops from High to Medium.
3. Write one sentence: why can a temporal score never be higher than the base score?

**Task 6 — Environmental metrics (1.7.g) and severity vs risk (1.4.a)**

1. The admin portal of 0001 is moved behind the VPN so it is reachable only from the management network (MAV:A). It
   stores customer data and controls shipments (CR:H, IR:H), availability matters moderately (AR:M). A functional
   exploit exists and a workaround (WAF rule) is in place (E:F/RL:W/RC:C):

   ```bash
   python3 scripts/cvss31.py 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H/E:F/RL:W/RC:C/CR:H/IR:H/AR:M/MAV:A'
   ```

2. The badge reader (0004) only affects availability and a spare reader exists (AR:L):
   `CVSS:3.1/AV:A/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H/AR:L`.
3. Write a short note for the IT manager: why did 0001 drop from 9.8 to 8.3 and 0004 from 6.5 to 4.7? Which of the
   two findings would you still fix first, and what information outside CVSS (exposure, known exploitation, asset
   value) did you use? Compare with your qualitative risk score from Task 1.

## 9. Verification

| Check | Expected |
|---|---|
| `python3 scripts/cvss31.py --csv data/register-exercise.csv` | Exit code 0 (no malformed vector) and all eight rows scored |
| Your scores vs `data/answer-key.csv` | At least 6 of 8 identical; differences explained by one metric each |
| Hand calculation of 0001 | Each intermediate value matches `--explain` to 4 decimal places |
| Temporal 0003 | 7.5 (High); temporal 0008 with `E:U/RL:U/RC:R` = 6.9 (Medium) |
| Environmental 0001 | 8.3 High; environmental 0004 = 4.7 Medium |
| FIRST calculator (optional) | Same base, temporal and environmental scores for the same vector |

## 10. Expected Output

Real output of `cvss31.py` (Python 3.13) while writing the lab:

```text
$ python3 scripts/cvss31.py --csv data/answer-key.csv
id              base  temp   env  severity(env)  vector
LAB-2026-0001    9.8   9.8   9.8  Critical       CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H
LAB-2026-0002    5.4   5.4   5.4  Medium         CVSS:3.1/AV:N/AC:L/PR:L/UI:R/S:C/C:L/I:L/A:N
LAB-2026-0003    7.8   7.8   7.8  High           CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H
LAB-2026-0004    6.5   6.5   6.5  Medium         CVSS:3.1/AV:A/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H
LAB-2026-0005    6.8   6.8   6.8  Medium         CVSS:3.1/AV:P/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H
LAB-2026-0006    5.9   5.9   5.9  Medium         CVSS:3.1/AV:N/AC:H/PR:N/UI:N/S:U/C:H/I:N/A:N
LAB-2026-0007    8.2   8.2   8.3  High           CVSS:3.1/AV:L/AC:L/PR:H/UI:N/S:C/C:H/I:H/A:H
LAB-2026-0008    7.8   7.8   7.8  High           CVSS:3.1/AV:L/AC:L/PR:N/UI:R/S:U/C:H/I:H/A:H

$ python3 scripts/cvss31.py --explain 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H/E:P/RL:O/RC:C'
Vector                  CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H/E:P/RL:O/RC:C
ISS                     0.9148
Impact                  5.8731
Exploitability          3.8870
Base score              9.8 (Critical)
Temporal score          8.8 (High)
MISS                    0.9148
Modified impact         5.8731
Modified exploitability 3.8870
Environmental score     8.8 (High)

$ python3 scripts/cvss31.py 'CVSS:3.1/AV:N/AC:L/PR:L/UI:R/S:U/C:L/I:L/A:N'
base 4.6 Medium | temporal 4.6 | environmental 4.6 Medium

$ python3 scripts/cvss31.py 'CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H/E:H/RL:O/RC:C'
base 7.8 High | temporal 7.5 | environmental 7.5 High

$ python3 scripts/cvss31.py 'CVSS:3.1/AV:L/AC:L/PR:N/UI:R/S:U/C:H/I:H/A:H/E:U/RL:U/RC:R'
base 7.8 High | temporal 6.9 | environmental 6.9 Medium

$ python3 scripts/cvss31.py 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H/E:F/RL:W/RC:C/CR:H/IR:H/AR:M/MAV:A'
base 9.8 Critical | temporal 9.3 | environmental 8.3 High

$ python3 scripts/cvss31.py 'CVSS:3.1/AV:A/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H/AR:L'
base 6.5 Medium | temporal 6.5 | environmental 4.7 Medium
```

Note 0007: the environmental score (8.3) is 0.1 higher than the base (8.2) although no environmental metric was set.
This is a known property of the v3.1 equations: the *modified* impact formula for scope changed uses slightly
different constants (`MISS × 0.9731`, exponent 13) than the base formula. It is not a calculator bug — the FIRST
calculator gives the same result.

## 11. Troubleshooting Scenarios

Score the broken vectors:

```bash
python3 scripts/cvss31.py --csv data/broken-vectors.csv; echo "exit=$?"
```

```text
id              base  temp   env  severity(env)  vector
FAULT-1        ERROR invalid metric 'A:X'
FAULT-2        ERROR missing base metric(s): S
FAULT-3        ERROR vector must start with CVSS:3.1/ (got 'CVSS:4.0')
FAULT-4        ERROR metric E given twice
exit=1
```

| Fault | Symptom | Root cause | Fix |
|---|---|---|---|
| FAULT-1 | `invalid metric 'A:X'` | `X` (Not Defined) exists only for temporal/environmental metrics; every base metric must have a real value | Decide the availability impact (H/L/N) |
| FAULT-2 | `missing base metric(s): S` | Scope omitted; v3.x requires all eight base metrics | Add `S:U` or `S:C` after deciding scope |
| FAULT-3 | Version error | The scanner exported a **CVSS v4.0** vector (`AT`, `VC/VI/VA`, `SC/SI/SA` metrics). v4.0 scores use a different method and must not be fed to a v3.1 calculator | Score it with the FIRST v4.0 calculator, or ask for the v3.1 vector; record the version with the score |
| FAULT-4 | `metric E given twice` | Copy-paste merged two temporal assessments | Keep one value; the specification forbids repeated metrics |
| Human fault: base 9.8 vs your 8.8 on 0001 | You chose `PR:L` because "an attacker needs an account somewhere" | PR is about privileges on the *vulnerable component* before the attack; the portal needs no login | Re-read PR definition; use `PR:N` |
| Human fault: 0005 scored `AV:L` | Confusing local (needs a local session/user) with physical (must touch the device) | A USB cable in the kiosk = physical access | `AV:P` |

## 12. Final Solution

The answer key is [data/answer-key.csv](data/answer-key.csv). Key decisions:

- 0001 N/L/N/N/U/H/H/H — remote, no login, full compromise → 9.8 Critical.
- 0002 S:C and UI:R — script runs in another user's browser after they open the ticket → 5.4.
- 0003 AV:L/PR:L — needs a local low-privileged account; the hourly restart means no user interaction → 7.8.
- 0004 AV:A — Bluetooth radio range is adjacent; availability only → 6.5.
- 0005 AV:P — physical cable → 6.8 even with full impact.
- 0006 AC:H — the race window is outside the attacker's control → 5.9.
- 0007 PR:H/S:C — guest administrator escapes to the host (different authority) → 8.2.
- 0008 AV:L/UI:R — the user opens a local file → 7.8.

Temporal and environmental results: 0001 → temporal 9.3 / environmental 8.3 after moving behind the VPN; 0003 → 7.5;
0004 → 4.7 with AR:L.

## 13. Lessons Learned

- The vector is the evidence; the number is only derived. Always store and review vectors.
- AV, PR and UI are the metrics most often mis-scored; ask "where is the attacker, what do they already have, and
  who else must act?".
- Temporal metrics only lower (or keep) the score; environmental metrics can lower *or raise* it (CR/IR/AR = High).
- CVSS is severity. Risk needs exposure, threat activity and asset value — the subject of lab 01-11.
- Record the CVSS version. A v4.0 vector and a v3.1 vector for the same bug can give different numbers.

> **ملاحظة:** درجة CVSS تقيس **خطورة** الثغرة تقنياً، ولا تقيس **الخطر** على مؤسستك. الخطر يحتاج إلى معرفة مدى
> تعرض الأصل وقيمته ووجود استغلال فعلي.

## 14. Cleanup and Reset

1. Restore the exercise file: `git checkout -- data/register-exercise.csv` (or delete your copy of the lab folder).
2. Nothing else is installed or changed; the calculator uses only the Python standard library.
