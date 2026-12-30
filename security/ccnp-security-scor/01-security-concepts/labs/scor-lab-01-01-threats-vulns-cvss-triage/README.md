# Lab 01-01 — Threats, Exploits and CVE/CVSS Triage

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-01-threats-vulns-cvss-triage` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | One Linux (or any OS) VM, VirtualBox / VMware Workstation / Hyper-V, or a physical PC |
| Requirements | Python 3.10+ and curl; the lab scripts. Nothing to license |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.1, 1.2 |
| Validation status | Static review of the procedure. `vuln_app.py`, `probe.py`, `cvss31.py` and `prioritise.py` were executed on Python 3.13 while writing the lab; the outputs in section 10 are real |

> **Legal and ethics.** The portal is vulnerable on purpose and listens on `127.0.0.1` only. Run the exploit tests
> against it and nothing else. Sending the same requests to a system you do not own is illegal in most countries.

## 1. Objective

- Name the threat categories of objective 1.1 (malware, DoS/DDoS, phishing, MITM, data breach, insecure API,
  compromised credentials, PQC "harvest now, decrypt later", AI-assisted attacks) and place each on-premises,
  hybrid or cloud.
- Exploit and then fix SQL injection, path traversal, reflected XSS, CSRF and a hard-coded credential (1.2).
- Read a CVSS v3.1 vector, compute its base score by formula, and explain every metric.
- Rank findings by **risk**, not by score alone: known exploitation (CISA KEV), exposure and asset criticality.

## 2. Scenario

The security team of *corp.example.com* received a pen-test report and an external advisory list. Management asks
two questions: *"How bad is it really?"* and *"What do we patch first?"*. You will reproduce the web findings on a
lab copy of the customer portal, prove the fixes, and turn the findings list into a prioritised plan with SLAs.

## 3. Required Devices

| Device | Platform | Role | Licence |
|---|---|---|---|
| ANALYST01 | Ubuntu 24.04 LTS VM (2 vCPU, 2 GB) or any PC with Python 3.10+ | Runs `vuln_app.py` on 127.0.0.1 and the analysis scripts | Free |

## 4. Topology

```mermaid
flowchart LR
    P["probe.py / curl<br/>(attacker role)"] -->|"HTTP 127.0.0.1:8081"| A["vuln_app.py<br/>--mode vulnerable | secure"]
    F["data/findings.csv<br/>8 findings"] --> S["prioritise.py<br/>(uses cvss31.py)"]
    S --> R["Ranked plan<br/>P1..P4 + SLA"]
```

## 5. IP Addressing Table

| Host | Address | Notes |
|---|---|---|
| ANALYST01 | 127.0.0.1:8081 (portal), loopback only | No network exposure; change the port with `--port` or `LAB_PORT` |

## 6. VLAN Table

Not applicable — single-host lab, loopback only.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/vuln_app.py](scripts/vuln_app.py) | Lab portal with `--mode vulnerable` and `--mode secure` |
| [scripts/probe.py](scripts/probe.py) | Six exploit test cases, prints VULNERABLE / BLOCKED |
| [scripts/cvss31.py](scripts/cvss31.py) | CVSS v3.1 base-score calculator (`--explain` prints sub-scores) |
| [scripts/prioritise.py](scripts/prioritise.py) | Risk-based ranking with SLA days |
| [data/findings.csv](data/findings.csv) | Eight lab findings (`LAB-2026-01xx` ids stand in for CVE ids) |

## 8. Implementation Steps

**Task 1 — Map the threats (objective 1.1).** Before touching the keyboard, fill this table for *corp.example.com*
(HQ data centre, Azure tenant, SaaS e-mail, remote users). Compare with the module's
[threat table](../../README.md#11-attack-threats).

| Threat | Where it lands (on-prem / hybrid / cloud) | One control that breaks it |
|---|---|---|
| Ransomware (malware + trojan dropper) | | |
| Volumetric DDoS on the VPN head-end | | |
| MITM on a hotel Wi-Fi | | |
| Insecure API with no object-level authorisation | | |
| Compromised credentials (password spray on SSO) | | |
| Harvest now, decrypt later (PQC) | | |
| AI-generated voice phishing of the help desk | | |

**Task 2 — Start the vulnerable portal and exploit it (1.2).**

```bash
cd scor-lab-01-01-threats-vulns-cvss-triage
python3 scripts/vuln_app.py --mode vulnerable &          # listens on 127.0.0.1:8081
python3 scripts/probe.py
```

Repeat two cases by hand so you see the raw evidence:

```bash
curl -s "http://127.0.0.1:8081/search?q=%27"                       # verbose SQL error = information leak
curl -s "http://127.0.0.1:8081/search?q=%27%20UNION%20SELECT%20name%7C%7Cchar(58)%7C%7Crole%20FROM%20users%20--"
curl -s "http://127.0.0.1:8081/file?name=../config.ini"            # path traversal
```

For each result, write the CWE, the OWASP Top 10 2021 category and the CIA property lost.

**Task 3 — Read the fixes.** Open `vuln_app.py` and find, for every weakness, the line that changes in
`--mode secure`: parameterised query (`?` placeholder), `resolve()` + parent check, `html.escape()` plus a
Content-Security-Policy header, per-session anti-CSRF token, no default credential. Then:

```bash
kill %1
python3 scripts/vuln_app.py --mode secure &
python3 scripts/probe.py
kill %1
```

**Task 4 — Score by formula.** Compute the base score of the SQL injection vector by hand
(`AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:N`) using the formulas in the module, then check:

```bash
python3 scripts/cvss31.py --explain "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:N"
```

Change one metric at a time (`S:U`→`S:C`, `PR:N`→`PR:L`, `UI:N`→`UI:R`) and note how the score moves.

**Task 5 — Prioritise by risk.**

```bash
python3 scripts/prioritise.py data/findings.csv
```

Answer: why is a 7.5 ranked above a 10.0? Why does a KEV-listed buffer overflow on a workstation land in P3, and
would you overrule that? Write the overrule as a documented exception.

## 9. Verification

| # | Success criterion | How to check |
|---|---|---|
| 1 | Vulnerable mode: `probe.py` reports **6/6** succeeded | Section 10 |
| 2 | Secure mode: `probe.py` reports **0/6** and each case shows 200 (empty result) or 401/403 | Section 10 |
| 3 | Your hand calculation of the SQLi vector equals 9.1 | `cvss31.py --explain` |
| 4 | `prioritise.py` ranks LAB-2026-0101 first (P1, 2-day SLA) and you can justify it in one sentence | Section 10 |
| 5 | The threat table of Task 1 has one control per row that maps to a module 01–06 topic | Peer review |

## 10. Expected Output

Real output (Python 3.13):

```text
$ python3 scripts/probe.py          # --mode vulnerable
VULNERABLE 200 A03 SQL injection (tautology)
VULNERABLE 200 A03 SQL injection (UNION)
VULNERABLE 200 A01 path traversal
VULNERABLE 200 A03 reflected XSS
VULNERABLE 200 A01 CSRF state change
VULNERABLE 200 A07 hard-coded credential
6/6 test(s) succeeded against the app

$ curl -s "http://127.0.0.1:8081/search?q=%27"
database error: unrecognized token: "'"
$ curl -s "http://127.0.0.1:8081/search?q=%27%20UNION%20SELECT%20name%7C%7Cchar(58)%7C%7Crole%20FROM%20users%20--"
alice:admin
bob:user
router
switch

$ python3 scripts/probe.py          # --mode secure
BLOCKED    200 A03 SQL injection (tautology)
BLOCKED    200 A03 SQL injection (UNION)
BLOCKED    403 A01 path traversal
BLOCKED    200 A03 reflected XSS
BLOCKED    403 A01 CSRF state change
BLOCKED    401 A07 hard-coded credential
0/6 test(s) succeeded against the app

$ python3 scripts/cvss31.py --explain "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:C/C:H/I:H/A:H"
10.0 Critical CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:C/C:H/I:H/A:H  (ISS=0.9148 impact=6.0477 exploitability=3.8870)

$ python3 scripts/prioritise.py data/findings.csv
PRI  SLA CVSS  ADJ SEVERITY ID            ASSET      WEAKNESS
P1    2d  7.5  7.5 High     LAB-2026-0101 edge-vpn01 CWE-22 path traversal
P2    7d 10.0 10.0 Critical LAB-2026-0108 build01    CWE-798 token in repository
P2    7d  9.1  9.1 Critical LAB-2026-0102 web01      CWE-89 SQL injection
P3   30d  8.8  7.0 High     LAB-2026-0104 core-sw01  CWE-798 hard-coded credentials
P3   30d  6.1  6.1 Medium   LAB-2026-0103 web01      CWE-79 reflected XSS
P3   30d  7.8  5.6 High     LAB-2026-0105 ws-fin-17  CWE-787 out-of-bounds write (buffer overflow)
P4   90d  6.5  4.7 Medium   LAB-2026-0106 hr-app02   CWE-352 CSRF
P4   90d  3.7  2.1 Low      LAB-2026-0107 lab-srv09  CWE-327 weak cipher (3DES/RC4 enabled)
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | In secure mode, change the parameterised query back to an f-string but keep `html.escape` on output | XSS blocked, SQLi tautology returns `prototype-firewall` | `probe.py`, read the SQL line | Output encoding does not stop injection; only parameterisation (or a strict allow-list) does |
| 2 | In secure mode, replace `resolve()` with `os.path.normpath` on the name only | `../config.ini` blocked, but `name=/etc/hostname` (absolute) is read | `curl ".../file?name=/etc/hostname"` | `Path(PUBLIC) / "/etc/hostname"` discards PUBLIC; resolve the joined path and check `parents` |
| 3 | Run `cvss31.py "CVSS:3.1/AV:N/AC:L/PR:N/UI:N"` | `ERROR ... missing base metric(s): S, C, I, A` | Read the vector | A CVSS base vector must carry all eight base metrics; NVD and vendor advisories always publish the full vector |

## 12. Final Solution

The secure mode of [`vuln_app.py`](scripts/vuln_app.py) is the reference fix. The agreed patch plan is the output of
`prioritise.py` plus one documented exception: LAB-2026-0105 is raised to P2 because it is KEV-listed and on a
finance workstation that opens external PDFs (phishing path). Every fix is verified by re-running `probe.py`.

## 13. Lessons Learned

- Severity (CVSS) is a property of the flaw; **risk** adds threat (is it exploited?) and context (exposure, asset).
- One control per weakness: parameterised queries for injection, canonicalised paths for traversal, output encoding
  plus CSP for XSS, anti-CSRF tokens plus SameSite cookies, no default or hard-coded secrets.
- Verbose errors are a vulnerability on their own: they hand the attacker the SQL dialect and the query shape.
- A fix is only real when a test proves it — keep `probe.py`-style regression tests in the pipeline.

## 14. Cleanup and Reset

```bash
kill %1 2>/dev/null; pkill -f "scripts/vuln_app.py" || true
rm -rf /tmp/vulnapp-*            # the portal's temporary public/ directory and config.ini
```

Nothing else was installed or changed.
