# Lab 02-01 — Threat Intelligence and Vulnerability Scoring Basics

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-01-threat-intel-cvss-basics` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 + Python 3 (free); optional MISP/OpenCTI (free) — see lab.yaml |
| Exam mapping | CompTIA Security+ SY0-801 — 2.1.a, 2.1.b, 2.2.a, 2.2.b, 2.2.c, 2.3.a |
| Validation status | Static review — both scripts were **run here** with Python 3.13 and the output in section 10 is real; MISP/OpenCTI import was not run |

## 1. Objective

- Read a threat feed and say for each object what it is: an actor profile, an indicator, or noise.
- Describe threat actors by type, motivation and attributes (internal/external, resources, sophistication) and
  recognise what makes an actor an **advanced persistent threat (APT)**.
- Apply the **indicator life cycle**: an indicator has a validity window and a confidence, and expired or
  private-address indicators must not be pushed to blocking controls.
- Estimate **likelihood × impact** for a threat and explain where each input comes from.
- Compute **CVSS v3.1 base scores** from vectors, map them to severity bands, and explain why CVSS severity is not
  the same as priority (exploitation and exposure change the order).

**Success criteria:** you reproduce the seven base scores of section 10 by hand for at least two vectors; your actor
table classifies all four actors on all six attributes; you remove the expired and the private-address indicator
before the block list is built; your priority list puts the exploited, Internet-facing finding first.

## 2. Scenario

A small company (`corp.example.com`) has just joined a sector ISAC and bought a vendor feed. The SOC lead asks you, the
new analyst, to turn the first delivery into something useful: who might target us and why, which indicators are safe
to block, and which of last week's scanner findings should be fixed first. All data is synthetic; every actor name is
fictional.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Runs the two Python scripts | Ubuntu 24.04 with Python 3.10+ | Yes | 1 |
| TIP | Optional threat intelligence platform to import the feed | Ubuntu 24.04 + Docker, MISP or OpenCTI | Yes (community editions) | 0–1 |
| SW1 | Lab segment | Hypervisor internal network | Yes | 1 |

The whole lab can be done on ANALYST alone; TIP only shows how a platform stores the same objects.

## 4. Topology

```mermaid
flowchart LR
    ANALYST["ANALYST<br/>10.2.10.50/24<br/>cvss31.py, feed_triage.py"] ---|"eth0 — 10.2.10.0/24"| SW1(("SW1"))
    TIP["TIP (optional)<br/>10.2.100.40/24<br/>MISP / OpenCTI"] ---|"eth0 — 10.2.100.0/24"| SW1
    FEED[("ISAC + vendor + OSINT feeds<br/>data/feed.json (synthetic)")] -.-> ANALYST
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST | eth0 | 10.2.10.50/24 | Analyst workstation (gateway 10.2.10.1) |
| TIP | eth0 | 10.2.100.40/24 | Optional MISP/OpenCTI |
| — | — | 203.0.113.45, 198.51.100.23 | Indicator values in the feed (RFC 5737, never real) |
| — | — | 10.2.10.15 | An internal address wrongly published as an indicator |

## 6. VLAN Table

Not applicable — the lab is an analysis exercise on one flat segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/cvss31.py](scripts/cvss31.py) | CVSS v3.1 base-score calculator and prioritiser (stdlib only) |
| [scripts/feed_triage.py](scripts/feed_triage.py) | Actor profiles, indicator life-cycle check, likelihood × impact |
| [data/feed.json](data/feed.json) | Synthetic STIX 2.1-style bundle: 4 actors, 5 indicators |
| [data/findings.csv](data/findings.csv) | Seven scanner findings with CVSS vectors, exposure and exploitation flags |

## 8. Implementation Steps

1. **Prepare the workstation.** Copy the lab folder to ANALYST and confirm `python3 --version` reports 3.10 or later.
   No packages are needed.
2. **Read the feed raw first.** `jq '.objects[] | {type, name, primary_motivation, sophistication, resource_level}' data/feed.json`
   (or open the file). Note the three sources: `isac` (sharing community), `vendor` (commercial feed) and `osint`
   (open source intelligence). Write down which you would trust most and why.
3. **Profile the actors.** Run `python3 scripts/feed_triage.py data/feed.json --date 2026-12-29` and fill this table for
   each actor: actor type (Security+ term), motivation (Security+ term), internal/external, resources/funding,
   sophistication, likely targets in our company. Map STIX vocabulary to exam vocabulary: `nation-state` →
   state-sponsored, `crime-syndicate` → organized crime, `activist` → hacktivist, `criminal` with `minimal` skill →
   unskilled attacker.
4. **Decide which actor is an APT.** Use the four tests in the module README (advanced capability, persistence,
   specific target, long dwell time with stealth). Only GREY HERON fits all four; LOCKSMITH CREW is capable but
   opportunistic and noisy (ransomware wants to be noticed eventually).
5. **Apply the indicator life cycle.** In the indicator list, explain each status: `active`, `EXPIRED`
   (outside `valid_until`) and `REVIEW-private-address` (10.2.10.15 is one of *our* addresses — blocking it would
   cut off a staff PC). Look up indicator i4: its SHA-256 is the hash of the **EICAR test string** (check with
   `printf '%s' 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' | sha256sum`). An OSINT
   feed attributing EICAR to an activist group is low-quality intelligence — keep the confidence low.
6. **Likelihood × impact.** The script multiplies a likelihood estimate (confidence × source reliability, 0–3) by an
   impact estimate (actor capability, 1–4). Rank the active indicators and say which inputs are judgment calls.
7. **Score vulnerabilities by hand, then with the tool.** Compute `CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H` by hand
   using the weights in the module README (ISS = 1 − 0.44³ = 0.9148; impact = 6.42 × ISS = 5.87; exploitability =
   8.22 × 0.85 × 0.77 × 0.85 × 0.85 = 3.89; base = roundup(9.76) = 9.8). Then run
   `python3 scripts/cvss31.py "<vector>"` for each of the four example vectors in section 10.
8. **Prioritise the findings.** Run `python3 scripts/cvss31.py --csv data/findings.csv`. CVE-2021-44228 (Log4Shell, a
   real, widely exploited CVE) is the only real identifier; the `LAB-2026-*` ids are fictional stand-ins for CVE ids.
   Explain why LAB-2026-0003 (7.8, exploited) outranks LAB-2026-0002 (8.8, not exploited).
9. **Optional — import into a platform.** On TIP, import `feed.json` into MISP/OpenCTI as a STIX 2.1 bundle (the file is
   simplified, so you may need to create the objects by hand) and see the same actors and indicators with
   their validity dates.

## 9. Verification

| Check | Command | What it proves |
|---|---|---|
| Calculator matches the spec | `python3 scripts/cvss31.py "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H"` | Must print 9.8 Critical — the well-known value for that vector |
| Scope changed raises the score | same vector with `S:C` | Must print 10.0 |
| Life cycle applied | `feed_triage.py ... --date 2026-12-29` | i3 is `EXPIRED`, i5 is `REVIEW-private-address`, 3 indicators remain |
| Priority order | `cvss31.py --csv data/findings.csv` | CVE-2021-44228 rank 1; LAB-2026-0003 above LAB-2026-0002 |
| EICAR check | `sha256sum` of the EICAR string | Equals the hash in indicator i4 |

## 10. Expected Output

Real output from this repository's run (Python 3.13; the vector echo line is trimmed after the first command):

```text
$ python3 cvss31.py "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H"
CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H
  base=9.8 severity=Critical impact=5.9 exploitability=3.9
$ python3 cvss31.py "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:C/C:H/I:H/A:H"
  base=10.0 severity=Critical impact=6.0 exploitability=3.9
$ python3 cvss31.py "CVSS:3.1/AV:N/AC:L/PR:N/UI:R/S:C/C:L/I:L/A:N"
  base=6.1 severity=Medium impact=2.7 exploitability=2.8
$ python3 cvss31.py "CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H"
  base=7.8 severity=High impact=5.9 exploitability=1.8

$ python3 cvss31.py --csv ../data/findings.csv
rank id              asset      base sev      expl exposure  priority
1    CVE-2021-44228  APP1       10.0 Critical yes  internet  13.0
2    LAB-2026-0003   CL1         7.8 High     yes  internal  9.8
3    LAB-2026-0002   FS1         8.8 High     no   internal  8.8
4    LAB-2026-0001   WEB1        6.1 Medium   no   internet  7.1
5    LAB-2026-0004   PRN1        7.1 High     no   internal  7.1
6    LAB-2026-0006   CAM1        4.6 Medium   no   internal  4.6
7    LAB-2026-0005   DC1         2.2 Low      no   internal  2.2

$ python3 feed_triage.py ../data/feed.json --date 2026-12-29
== Threat actor profiles ==
GREY HERON (fictional)                 type=nation-state     motive=espionage       skill=expert        resources=government
LOCKSMITH CREW (fictional)             type=crime-syndicate  motive=financial-gain  skill=advanced      resources=organization
free-the-data (fictional)              type=activist         motive=ideology        skill=intermediate  resources=club
script kiddie cluster 7 (fictional)    type=criminal         motive=notoriety       skill=minimal       resources=individual

== Indicators on 2026-12-29 ==
indicator--i1  203.0.113.45                     active                  L=2.5  I=3 risk=7.5
indicator--i2  update-check.example.net         active                  L=2.1  I=4 risk=8.4
indicator--i3  198.51.100.23                    EXPIRED                 L=0.9  I=1 risk=0.9
indicator--i4  275a021bbfb6...51fd0f            active                  L=0.4  I=2 risk=0.8
indicator--i5  10.2.10.15                       REVIEW-private-address  L=0.6  I=2 risk=1.2

3 indicator(s) are safe to push to the block list / SIEM watch list
```

Expected actor table (answer):

| Actor | Security+ actor type | Motivation | Internal/external | Resources | Sophistication | APT? |
|---|---|---|---|---|---|---|
| GREY HERON | State-sponsored | Espionage (also political) | External | Government funding | Expert | Yes |
| LOCKSMITH CREW | Crime syndicate / organized crime | Financial, extortion | External | Organization | Advanced | No — capable but opportunistic |
| free-the-data | Hacktivist | Ideological, political, influence | External | Small group | Intermediate | No |
| script kiddie cluster 7 | Unskilled attacker | Notoriety, general curiosity | External | Individual | Minimal | No |

## 11. Troubleshooting Scenarios

**Fault 1 — malformed vector.** Edit `data/findings.csv` and change one vector to `CVSS:3.1/AV:N/AC:L/PR:N/UI:N/C:H/I:H/A:H`
(scope removed). *Symptom:* `ERROR LAB-2026-000x: missing base metric(s): S` on stderr, the row is missing from the
table and the exit code is 1. *Root cause:* every base metric is mandatory; without Scope the PR weight and impact
formula are undefined. *Fix:* restore `S:U` or `S:C` from the vendor advisory — never guess, because S:C can add more
than a whole point.

**Fault 2 — stale life-cycle date.** Run `feed_triage.py data/feed.json --date 2026-03-01`. *Symptom:* i3 becomes
`active`, i1/i2/i4 become `not-yet-valid`, and the count changes. *Root cause:* life-cycle decisions depend on the
evaluation date; a TIP whose clock or "as-of" date is wrong pushes expired indicators to firewalls (false positives on
reassigned IPs) and holds back new ones. *Fix:* evaluate with the current UTC date and keep NTP healthy on the TIP.

**Fault 3 — trusting a private indicator.** Imagine the SIEM team imported i5 directly into the perimeter block list.
*Symptom:* user CL1 (10.2.10.15) reports that "the Internet is down" while everybody else is fine. *Root cause:* an
OSINT feed published an RFC 1918 address (probably copied from a sandbox report). *Fix:* add an allow list of internal
ranges to the feed ingestion step and route private-address indicators to manual review.

## 12. Final Solution

The finished deliverable is a one-page note containing: the actor table of section 10, the statement that GREY HERON is
the only APT candidate, a block/watch list holding only i1, i2 and i4 (i4 marked low confidence and EICAR), and the
priority list from `cvss31.py --csv` with one sentence per finding explaining why its rank differs from its CVSS order
where it does. The scripts in [scripts/](scripts/) are the reference implementation.

## 13. Lessons Learned

- A feed is only as good as its **source reliability, confidence and timeliness**; ISAC/vendor data usually beats raw
  OSINT, but every feed needs an ingestion filter.
- Indicators **expire**: IP addresses are reassigned, domains are re-registered. Use `valid_until`.
- **Actor attributes predict behaviour**: resources and sophistication drive impact; motivation drives which assets are
  targeted (espionage → intellectual property, financial → payment systems and data to extort).
- **CVSS measures severity, not risk.** Priority must add exploitation in the wild, exposure and asset value
  (the intermediate lab 02-07 builds this into a pipeline).
- > **ملاحظة:** درجة CVSS تقيس خطورة الثغرة التقنية فقط، أما الأولوية فتعتمد أيضاً على استغلالها الفعلي وتعرّض الأصل للإنترنت.

## 14. Cleanup and Reset

- Delete the lab folder from ANALYST or revert the VM to its pre-lab checkpoint.
- If you used TIP, delete the imported event/bundle (MISP: *Events → Delete*; OpenCTI: delete the imported report and
  its observables) and stop the containers with `docker compose down`.
- Undo any edits to `data/findings.csv` with `git checkout -- data/findings.csv` before repeating the lab.
