# Lab 05-01 — Build and Lint a Governance Document Library

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-01-governance-document-library` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (any PC with Python 3 is enough) |
| Requirements | Python 3.10+ and Git (free); optional Ubuntu Server + Gitea (free) for pull-request approvals |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.1 (5.1.a guidelines, 5.1.b standards, 5.1.c procedures, 5.1.d plans, 5.1.e policies) |
| Validation status | Static review — `doc_register.py` was run here against the supplied library (before and after the fixes); Gitea steps not executed |

## 1. Objective

- Tell apart the five governance artefact types — **policy, standard, procedure, guideline, plan** — by the
  question each answers, who approves it and whether it is mandatory.
- Recognise the required policy set: BYOD, AUP, clean desk, information security, incident response, data
  classification and retention, access control, data disposal, vulnerability disclosure and privacy.
- Read standards that turn policy into measurable requirements (baselines, passwords, physical security,
  encryption that cites RFCs) and guidelines that point to benchmarks, advisories, implementation guides and
  reference architectures.
- Tell an SOP from a runbook, and a business continuity plan from a disaster recovery plan.
- Build a document register automatically and fix the library until the linter reports no errors.

## 2. Scenario

*Example Logistics Ltd* (fictional, 400 staff) is preparing for its first external security assessment. Its
documents are scattered and nobody knows which ones are in force. The CISO asks you to put every governance
document into one Git repository with machine-readable metadata, produce a register, and close the gaps
before the assessors arrive. The governance charter ([data/templates/governance-charter.md](data/templates/governance-charter.md))
defines the hierarchy and who may approve what.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty | Free option |
|---|---|---|---|---|---|
| ANALYST01 | Author workstation | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 and Git | 2 / 4 GB | 1 | Yes |
| DOCS01 (optional) | Policy repository | Ubuntu Server 24.04 LTS + Gitea | 1 / 2 GB | 1 | Yes (Gitea is MIT-licensed) |
| GRC-NET | Lab segment | VirtualBox internal network / Hyper-V private switch | — | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>Python, Git"] --- N(("GRC-NET<br/>10.0.105.0/24"))
    D["DOCS01 (optional)<br/>10.0.105.20/24<br/>Gitea :3000"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Author workstation |
| DOCS01 | ens3 | 10.0.105.20/24 | Gitea web UI on TCP 3000 (optional) |

## 6. VLAN Table

Not applicable — one untagged lab segment; the lab is about documents, not network segmentation.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/doc_register.py](scripts/doc_register.py) | Parses front matter, prints the hierarchy, writes a CSV register and lints the library |
| [data/library/](data/library/) | The starting library: 15 documents with four deliberate faults and four gaps |
| [data/templates/governance-charter.md](data/templates/governance-charter.md) | Hierarchy, approval authority, review cycles, required policy set |
| [data/templates/policy-template.md](data/templates/policy-template.md) | Template for new policies |
| [solution/](solution/) | Answer key: corrected and new documents (use only after Task 6) |

## 8. Implementation Steps

**Task 1 — Prepare the repository**

```bash
mkdir -p ~/grc && cp -r data/library ~/grc/library && cd ~/grc
git init -q && git add library && git commit -qm "Import existing governance documents"
```

Optional (DOCS01): install Gitea from the official binary, create the repository `governance`, protect the
`main` branch and require one approval. From now on every change is a branch + pull request, and the reviewer
must be the approver named in the charter — Git history then *is* your approval evidence.

**Task 2 — Classify the artefacts (5.1.a–5.1.e)**

Open each file and fill this table in your notes *before* running any tool:

| File | Type | Answers what / how / which / recommend / who-when? | Mandatory? | Correct approver |
|---|---|---|---|---|

Check yourself: `GDL-001` is a guideline (benchmarks, advisories, implementation guides, reference
architecture — recommendations), `STD-003` is a baseline standard, `STD-002` is an encryption standard that
cites RFCs as the technical source, `PRC-001` is an SOP (a human follows numbered steps), `RBK-001` is a
runbook (an operator executes an event-driven sequence with tools and done-criteria), `PLN-001` is a plan.

**Task 3 — Build the register and read the findings**

```bash
python3 ~/path/to/lab/scripts/doc_register.py library --tree --register register.csv
```

Open `register.csv` in a spreadsheet. Then read every finding and write *why* it matters for an assessor
(for example: a policy signed by someone without authority is not management intent and may be unenforceable).

**Task 4 — Fix the four faults**

1. `POL-002` — approver must be the Executive Committee: raise the version, set a new effective date.
2. `POL-007` — the review is 15 months overdue: review it, add opt-in/opt-out and controller/processor
   statements, set the next review 12 months out.
3. `STD-001` — a standard approved by the help desk: re-approve by the CISO.
4. `STD-004` — the parent `POL-009` does not exist: point it to the policies it really implements.

**Task 5 — Close the four gaps using the template**

Write `POL-010` BYOD, `POL-011` clean desk, `POL-012` vulnerability disclosure (scope, reporting channel,
`security.txt` per RFC 9116, response times, safe harbour) and `PLN-002` disaster recovery plan (systems in
priority order with RTO/RPO, activation, roles, test schedule). Keep policies free of product names and
settings — those go in standards.

**Task 6 — Re-lint and commit**

Re-run the script until it returns `Result: 0 error(s)` and exit code 0, then commit (or merge the pull request
after approval). Compare your documents with [solution/](solution/).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Library clean | `python3 scripts/doc_register.py library; echo $?` | `0 error(s)` and exit code 0 |
| Required set | Output has no `required policy area` lines | All ten policy areas and both plans exist and are approved |
| Hierarchy | `--tree` shows every standard, procedure, guideline and plan under a policy | No orphan documents |
| Register | `register.csv` has 19 rows | Every document is inventoried with owner, approver and review date |
| Evidence | `git log --oneline library/` (or the merged pull requests) | Changes are traceable and approved |

## 10. Expected Output

Real output from the supplied library, run here with `--today 2026-12-29`:

```text
$ python3 scripts/doc_register.py data/library --today 2026-12-29 --tree
Documents: 15 (guideline 1, plan 1, policy 7, procedure 2, standard 4)
- POL-001 [policy] Information Security Policy
  - PLN-001 [plan] Business Continuity Plan
  - STD-003 [standard] Linux Server Security Baseline
    - GDL-001 [guideline] Server Hardening Guideline
- POL-002 [policy] Acceptable Use Policy
- POL-003 [policy] Access Control Policy
  - PRC-001 [procedure] SOP — New User Onboarding
  - STD-001 [standard] Password and Authenticator Standard
    - PRC-001 [procedure] SOP — New User Onboarding
- POL-004 [policy] Data Classification and Retention Policy
  - STD-002 [standard] Encryption Standard
- POL-005 [policy] Incident Response Policy
  - RBK-001 [procedure] Runbook — Suspected Ransomware on a Workstation
- POL-006 [policy] Data Disposal Policy
- POL-007 [policy] Privacy Policy
ERROR LIBRARY  required policy area not covered by an approved document: byod
ERROR LIBRARY  required policy area not covered by an approved document: clean-desk
ERROR LIBRARY  required policy area not covered by an approved document: vulnerability-disclosure
ERROR LIBRARY  required plan missing: disaster-recovery
ERROR POL-002  approver 'IT Manager' lacks authority for a policy (allowed: Board, Executive Committee)
ERROR POL-007  review overdue since 2025-09-01 (484 days)
ERROR STD-001  approver 'IT Helpdesk' lacks authority for a standard (allowed: CISO, Executive Committee)
ERROR STD-004  parent POL-009 does not exist in the library
Result: 8 error(s), 0 warning(s)
```

Note that `STD-004` is missing from the tree: an orphan document is invisible when you navigate from policy.
After copying [solution/](solution/) over the library:

```text
Documents: 19 (guideline 1, plan 2, policy 10, procedure 2, standard 4)
Result: 0 error(s), 0 warning(s)
```

## 11. Troubleshooting Scenarios

**Fault A — a document disappears from the register.** *Break:* delete the first `---` line of
`STD-002`. *Symptom:* `Documents: 14`, and no error for STD-002. *Diagnosis:* `head -3 library/STD-002*`.
*Root cause:* without front matter the file is not a governance record at all — the same happens in real
libraries when documents live outside the controlled repository. *Fix:* restore the block; consider a CI job
that fails on any `.md` without front matter.

**Fault B — a procedure points at a guideline.** *Break:* set `parent: GDL-001` in `PRC-001`. *Symptom:*
`ERROR PRC-001 parent GDL-001 is a guideline; a procedure may only implement: policy, standard`.
*Root cause:* mandatory steps cannot derive authority from a non-mandatory recommendation. *Fix:* link the
procedure to the standard or policy that makes it mandatory.

**Fault C — wrong date format.** *Break:* `next_review: 01/07/2027`. *Symptom:* `dates must be ISO 8601`.
*Root cause:* ambiguous day/month order — 1 July or 7 January? *Fix:* `2027-07-01`.

**Fault D — 3-year review cycle on a standard.** *Break:* `next_review: 2029-07-01` in `STD-003`.
*Symptom:* `WARN STD-003 review cycle ... exceeds 366`. *Fix:* standards change with technology; review yearly.

## 12. Final Solution

The fixed library contains 19 approved documents: ten policies covering the whole required set, four standards
(passwords, encryption, Linux baseline, physical security), an SOP and a runbook, a hardening guideline, and
both continuity plans. Every non-policy document has a valid parent, every approver has authority, and no review
is overdue. See [solution/](solution/) for the corrected and new documents; your wording may differ, but the
linter must report zero errors.

## 13. Lessons Learned

- Policies say *what and why*, standards *which exact requirement*, procedures *how*, guidelines *what we
  recommend*, plans *who does what when an event happens*. Mixing them makes documents impossible to maintain.
- Approval authority and review dates are what turn a text into a governance artefact; auditors check both.
- Orphan documents (no parent) and missing policy areas are invisible until you build a register.
- Treat documents like code: version control, review before merge and an automated linter give you evidence
  for free.

## 14. Cleanup and Reset

1. Delete the working copy: `rm -rf ~/grc` (the supplied `data/library` is never modified by the script).
2. Optional DOCS01: delete the `governance` repository in Gitea or revert the VM to its clean snapshot.
3. To repeat the lab, copy `data/library` again; do not copy `solution/` until Task 6.
