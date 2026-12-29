# Answer key — change management audit and assessment results (condensed)

## Sample test (random, seed 2026, 10 of 120 — "weekly" frequency row of the team's table)

| Result | Changes |
|---|---|
| Exceptions in the sample | CHG0014 normal change with no approval; CHG0066 standard change with no back-out plan |
| Sample exception rate | 2 / 10 = 20% — too high to rely on the control |

## Full-population analytics (`audit_tool.py test`)

6 exceptions of 120 (5.0%): CHG0014 no approval, CHG0037 not tested, CHG0052 self-approved, CHG0066 no back-out,
CHG0081 emergency approved four days after implementation, CHG0099 not tested and no back-out. The sample
estimate (20%) overstated the rate — small samples are imprecise, which is why analytics over 100% of the
population is preferred whenever the data is available.

## Findings (management assertions vs evidence)

| # | Assertion tested | Evidence | Rating | Recommendation |
|---|---|---|---|---|
| F1 | "Every normal/emergency change is approved before implementation" | CHG0014 (none), CHG0081 (after) | High | Block implementation status until approval exists; review emergency changes at next CAB within 2 days |
| F2 | "Requesters cannot approve their own changes" | CHG0052 self-approved | High | Enforce segregation of duties in the tool; ask for tool configuration evidence |
| F3 | "We always test" | CHG0037, CHG0099 | Medium | Make test evidence mandatory for all change types |
| F4 | Back-out plans | CHG0066, CHG0099 | Medium | Mandatory field, including for standard change templates |
| O1 | Detection of unticketed changes | Interview: no tool | Observation | File-integrity / configuration monitoring and monthly reconciliation |

## Gap analysis (top priorities)

Seven HIGH gaps, led by risk register ownership (GV-02), third-party risk (GV-03), vulnerability scanning
coverage (ID-02), MFA (PR-01), central logging (DE-01), IR exercises (RS-01) and restore testing (RC-01).
Detect, Respond and Recover average a gap of 2.0; Protect is the most mature function (1.20).

## Reconnaissance and functional test (TARGET01, partially known environment)

- Passive: OSINT packet → three host names; `dev-portal` is out of scope although discovered — record it, do
  not touch it, and tell the client (scope decisions belong to the client).
- Active: `nmap -sS -sV` on 10.0.150.20 → 22/tcp OpenSSH, 80/tcp nginx (representative).
- Functional test of STD-003 LNX-01: `ssh root@10.0.150.20` → `Permission denied (publickey)` — the control
  works as designed.
- Behavioural test: report aggregated results (for example "3 of 25 desks had confidential paper after hours;
  2 tailgating events in 30 minutes") and feed them into awareness training.
