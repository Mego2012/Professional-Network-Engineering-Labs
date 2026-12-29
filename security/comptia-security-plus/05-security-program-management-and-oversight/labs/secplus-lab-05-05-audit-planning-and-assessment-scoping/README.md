# Lab 05-05 — Audit Planning, Sampling, Gap Analysis and a Scoped Reconnaissance

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-05-audit-planning-and-assessment-scoping` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu 24.04 analyst VM (Python 3, nmap, tcpdump), Ubuntu Server 24.04 target VM — all free |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.5.a–5.5.g, 5.3.e |
| Validation status | Static review — `audit_tool.py` (sample, test, gap) and the scope guard's refusal path were run here; nmap, SSH and the target build were not executed |

> **Legal and ethics note:** scan and log in only to TARGET01 (10.0.150.20), a VM you own, on an isolated
> network, after signing the rules of engagement. Scanning or testing systems without written permission can be a
> crime. The behavioural test needs management approval and must not collect credentials or name individuals.

## 1. Objective

- Write an **audit charter** and an engagement scope with a justified **frequency**.
- Gather evidence with **questionnaires/surveys**, **interviews** and **sampling**, and treat management
  statements as **assertions** to be tested.
- Compare random, systematic and stratified samples with a 100% analytics test.
- Perform a **gap analysis** against framework categories and explain internal (compliance, audit committee,
  self-assessment) versus external (examinations, assessments, regulatory, independent third-party audit)
  engagements and **benchmarking**.
- Explain industry, international and region-specific **frameworks and standards**.
- Plan a **penetration test**: known, unknown and partially known environments; passive and active
  reconnaissance; **rules of engagement**.
- Run a **functional test** of a technical control and plan a **behavioural test** of people.

## 2. Scenario

The audit committee of *Example Logistics Ltd* (fictional) asked Internal Audit for a review of IT change
management, because an unapproved firewall change caused an outage. At the same time the CISO wants a first
self-assessment against a framework and a small, partially known assessment of the new customer portal
(TARGET01). You are the junior auditor/tester.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty | Free option |
|---|---|---|---|---|---|
| ANALYST01 | Auditor and tester | Ubuntu 24.04 LTS Desktop (`sudo apt install nmap tcpdump python3`) | 2 / 4 GB | 1 | Yes |
| TARGET01 | Customer portal | Ubuntu Server 24.04 LTS, built with [scripts/build-target.sh](scripts/build-target.sh) | 1 / 1 GB | 1 | Yes |
| TARGET-NET | Isolated segment | VirtualBox internal network / Hyper-V private switch / GNS3 Ethernet switch | — | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.150.10/24"] --- N(("TARGET-NET<br/>10.0.150.0/24<br/>isolated"))
    T["TARGET01 portal<br/>10.0.150.20/24<br/>nginx :80, OpenSSH :22"] --- N
    X["dev-portal 10.0.150.21<br/>(OUT OF SCOPE, not built)"] -. "do not touch" .- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.150.10/24 | Tester |
| TARGET01 | ens3 | 10.0.150.20/24 | In scope |
| (dev-portal) | — | 10.0.150.21 | Named in OSINT, out of scope |

## 6. VLAN Table

Not applicable — one isolated untagged segment with no gateway.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/audit_tool.py](scripts/audit_tool.py) | `sample` (random/systematic/stratified, seeded), `test` (100% change analytics), `gap` (maturity gaps) |
| [scripts/build-target.sh](scripts/build-target.sh) | Builds TARGET01 with nginx and the SSH baseline |
| [scripts/scope_scan.sh](scripts/scope_scan.sh) | nmap wrapper that refuses out-of-scope targets and logs every scan |
| [data/audit-charter-template.md](data/audit-charter-template.md) | Charter and engagement scope |
| [data/questionnaire.md](data/questionnaire.md), [data/interview-notes.md](data/interview-notes.md) | Evidence gathering |
| [data/changes-2026.csv](data/changes-2026.csv) | Population: 120 change tickets |
| [data/controls.csv](data/controls.csv) | 14 controls with current/target maturity, CSF function, ISO theme |
| [data/osint-packet.md](data/osint-packet.md), [data/rules-of-engagement.md](data/rules-of-engagement.md) | Pen-test planning |
| [data/behavioral-test-plan.md](data/behavioral-test-plan.md) | Behavioural test plan |
| [solution/audit-report.md](solution/audit-report.md) | Answer key |

## 8. Implementation Steps

**Task 1 — Charter, scope and frequency (5.5.b, 5.5.c)**

Complete [data/audit-charter-template.md](data/audit-charter-template.md). Answer: why does Internal Audit report
to the **audit committee** and not to the CIO? Why is change management audited yearly (high risk after the
outage)? Classify these engagements as internal or external: the CISO's self-assessment (internal), a
regulator's examination (external, regulatory), an independent third-party certification audit (external),
a customer's supplier assessment of you (external assessment), your compliance team's monthly checks (internal,
compliance).

**Task 2 — Questionnaire and interviews (5.5.a)**

Read the questionnaire and the interview notes. List each **assertion** and the evidence that would confirm or
refute it.

**Task 3 — Sampling (5.5.a)**

```bash
python3 scripts/audit_tool.py sample data/changes-2026.csv --method random --frequency weekly
python3 scripts/audit_tool.py sample data/changes-2026.csv --method systematic --size 10
python3 scripts/audit_tool.py sample data/changes-2026.csv --method stratified --stratum type --size 12
```

Inspect each sampled change for approval, approval date ≤ implementation date, requester ≠ approver, testing and
back-out. Note why the seed is recorded (re-performance by a reviewer) and why the stratified sample returns 13
items (each stratum is rounded and gets at least one item, so the rare emergency changes are always represented).

**Task 4 — 100% population test**

```bash
python3 scripts/audit_tool.py test data/changes-2026.csv
```

Compare with your sample result and write findings that quote the assertion they disprove.

**Task 5 — Gap analysis and frameworks (5.5.c, 5.5.e)**

```bash
python3 scripts/audit_tool.py gap data/controls.csv --by function
python3 scripts/audit_tool.py gap data/controls.csv --by theme
```

Write a half-page gap analysis. Then place frameworks in the right family: PCI DSS (industry-based, card
payments), ISO/IEC 27001 (international), NIST CSF 2.0 (national framework widely used internationally), GDPR
(region-specific law, EU) — and name one regulation in your own region. For **benchmarking**, compare your
average gap per function with last year's assessment or with a peer group survey.

**Task 6 — Pen-test planning and reconnaissance (5.5.d, 5.3.e)**

1. Build TARGET01: copy `scripts/build-target.sh` to it, run `sudo bash build-target.sh` while it still has
   temporary NAT, then move it to TARGET-NET with the static address 10.0.150.20/24.
2. Sign [data/rules-of-engagement.md](data/rules-of-engagement.md). Decide the environment type: you have IP
   ranges and OSINT but no credentials or design documents → **partially known**. What would change for known
   (full documentation and credentials) and unknown (nothing but the company name)?
3. **Passive** reconnaissance: read the OSINT packet; on ANALYST01 run
   `sudo timeout 120 tcpdump -ni ens3 -w passive.pcap` and only listen.
4. **Active** reconnaissance with the scope guard:
   `./scripts/scope_scan.sh 10.0.150.20 -sn`, then `sudo ./scripts/scope_scan.sh 10.0.150.20 -sS -sV -p-`.
   Try `./scripts/scope_scan.sh 10.0.150.21 -sn` and record the refusal.
5. Describe how the test would differ as **physical**, **offensive** (red team), **defensive** (blue team) and
   **integrated** (purple team) exercises.

**Task 7 — Functional and behavioural testing (5.5.f, 5.5.g)**

1. Functional test of baseline LNX-01: `ssh -o PreferredAuthentications=password root@10.0.150.20` must fail.
   Then `ssh -o PubkeyAuthentication=no labuser@10.0.150.20` must also fail (password authentication disabled).
2. Plan the behavioural test with [data/behavioral-test-plan.md](data/behavioral-test-plan.md) and get approval.
   Run B1 and B2 in your own lab office or home office as a dry run.

## 9. Verification

| Check | Command / evidence | Expected |
|---|---|---|
| Re-performable sample | Same command, same seed | Identical sample |
| Population test | `audit_tool.py test` | `Exceptions: 6 of 120 changes (5.0%)` |
| Gap priorities | `audit_tool.py gap` | Seven HIGH gaps |
| Scope guard | `scope_scan.sh 10.0.150.21` | `REFUSED`, exit code 3 |
| Active recon | `scan-*.log` | 22/tcp and 80/tcp open on TARGET01 only |
| Functional test | SSH attempts | `Permission denied (publickey)` |
| Audit trail | `scan-audit.log` | Every scan logged with time and user |

## 10. Expected Output

Real output from the data (run here):

```text
$ python3 scripts/audit_tool.py sample data/changes-2026.csv --method random --frequency weekly
# population=120 method=random size=10 seed=2026
change_id,raised,type,system,requested_by,approved_by,approved_on,implemented_on,tested,backout_plan
CHG0014,2026-02-11,normal,Order DB,t.nguyen,,,2026-02-16,yes,yes
CHG0016,2026-02-18,standard,Order DB,r.haddad,pre-approved,,2026-02-21,yes,yes
CHG0029,2026-03-19,emergency,Dispatch app,t.nguyen,CAB,2026-03-20,2026-03-20,yes,yes
CHG0041,2026-04-26,normal,File server,s.lindqvist,Change Manager,2026-04-27,2026-04-28,yes,yes
CHG0065,2026-06-14,standard,File server,t.nguyen,pre-approved,,2026-06-17,yes,yes
CHG0066,2026-06-15,standard,Order DB,m.okafor,pre-approved,,2026-06-16,yes,no
CHG0083,2026-07-31,normal,Order DB,s.lindqvist,CAB,2026-08-01,2026-08-02,yes,yes
CHG0111,2026-10-10,normal,Customer portal,r.haddad,Change Manager,2026-10-11,2026-10-13,yes,yes
CHG0114,2026-10-15,standard,Customer portal,r.haddad,pre-approved,,2026-10-16,yes,yes
CHG0115,2026-10-19,normal,Order DB,j.ito,CAB,2026-10-20,2026-10-22,yes,yes

$ python3 scripts/audit_tool.py test data/changes-2026.csv
CHG0014 normal    Order DB           no approval
CHG0037 normal    File server        not tested
CHG0052 normal    Firewall           self-approved (no segregation of duties)
CHG0066 standard  Order DB           no back-out plan
CHG0081 emergency Domain controllers approved after implementation
CHG0099 standard  Firewall           not tested; no back-out plan
Exceptions: 6 of 120 changes (5.0%)

$ python3 scripts/audit_tool.py gap data/controls.csv | tail -7
Average gap by csf_function:
  Detect           2.00  (1 controls)
  Govern           1.67  (3 controls)
  Identify         2.00  (2 controls)
  Protect          1.20  (5 controls)
  Recover          2.00  (2 controls)
  Respond          2.00  (1 controls)

$ ./scripts/scope_scan.sh 10.0.150.21 -sn
REFUSED: 10.0.150.21 is not in scope (allowed: 10.0.150.20)
```

Representative (not executed here) nmap result on TARGET01:

```text
PORT   STATE SERVICE VERSION
22/tcp open  ssh     OpenSSH 9.6p1 Ubuntu 3ubuntu13 (Ubuntu Linux; protocol 2.0)
80/tcp open  http    nginx 1.24.0 (Ubuntu)
```

## 11. Troubleshooting Scenarios

**Fault A — sample cannot be re-performed.** *Break:* run the random sample with `--seed $RANDOM`. *Symptom:*
the reviewer gets a different sample. *Root cause:* the selection is not documented. *Fix:* record method,
population size, seed and population file hash (`sha256sum data/changes-2026.csv`) in the working papers.

**Fault B — population incomplete.** *Break:* delete the last 20 lines of a copy of the CSV. *Symptom:*
`population=100`. *Root cause:* export filtered by a date or status. *Fix:* reconcile the population with an
independent count (ticket numbering CHG0001–CHG0120 has no gaps) before sampling — *completeness* of the
population is an audit step in itself.

**Fault C — scan reaches an out-of-scope host.** *Break:* run `nmap -sn 10.0.150.0/24` directly. *Symptom:*
dev-portal (if it existed) would be probed. *Root cause:* bypassing the scope guard. *Fix:* stop, notify the
client contact, record the incident in the report; always use the wrapper.

**Fault D — functional test "passes" for the wrong reason.** *Symptom:* `Connection refused` instead of
`Permission denied`. *Root cause:* SSH is down, so the test proves nothing about the configuration. *Fix:*
confirm the service is listening (`ss -tlnp` on TARGET01) and that `sshd -T | grep -i permitrootlogin` shows `no`.

## 12. Final Solution

The audit concludes that change management is not operating effectively (six exceptions, two high-rated
findings that disprove management assertions); the gap analysis prioritises seven controls; the reconnaissance
stays in scope, finds the two expected services and the baseline SSH control works. See
[solution/audit-report.md](solution/audit-report.md).

## 13. Lessons Learned

- Assertions are claims; audit evidence confirms or refutes them.
- Samples must be documented and re-performable; when the whole population is available as data, test all of it.
- Gap analysis needs a target state; benchmarking tells you whether that target is reasonable.
- Rules of engagement protect both the tester and the client. Discovered but unapproved assets are reported, not
  tested.
- A functional test must prove the control, not just a failure; behavioural tests measure people and must be
  ethical and aggregated.

## 14. Cleanup and Reset

1. Delete `passive.pcap`, `scan-*.log` and `scan-audit.log` after the report is written (retain them per your
   evidence-retention rule if this were a real engagement).
2. Revert TARGET01 and ANALYST01 to their clean snapshots, or delete TARGET01.
3. Remove the planted B5 test USB and any walk-through notes that could identify people.
