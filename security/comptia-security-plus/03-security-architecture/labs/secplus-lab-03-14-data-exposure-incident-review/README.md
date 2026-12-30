# Lab 03-14 — Data Exposure Incident Review: Scoping, Failed Data Controls and Corrective Design

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-14-data-exposure-incident-review` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3.10+ |
| Exam mapping | CompTIA Security+ SY0-801 — 3.3 (3.3.a–3.3.h) |
| Validation status | `make_incident.py` and `incident_triage.py` were executed on Ubuntu 24.04 (Python 3.13) while writing the lab; outputs in section 10 are real. The timeline, root causes and notification assessment are the author's model answer |

## 1. Objective

- Scope a data exposure from evidence: which **data types** (structured/unstructured), **classifications** and
  **compliance categories** (personal information, financial, health data, child/minor data, intellectual
  property, legal data) were exposed, and how many data subjects (3.3.a, 3.3.c, 3.3.h).
- Reconstruct the timeline across storage, DLP, endpoint and IAM logs and identify which **data states** were
  unprotected (3.3.b).
- Identify every failed data control: marking/labeling, filtering, masking, tokenization, data location and
  placement, endpoint handling, retention/disposal, and the **data roles** involved (3.3.d, 3.3.e, 3.3.f, 3.3.g).
- Write a corrective design and a notification decision memo (standards and regulators named generically).

## 2. Scenario

On 2 December 2026 a security researcher reports that a storage bucket `exports-tmp` of Corp Example (synthetic) is
publicly readable. SecOps made it private within hours and preserved the contents and logs. You lead the data
protection part of the incident review: what was exposed, how it happened, which controls failed, and whether
notification thresholds are met.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| IR01 | Ubuntu 24.04 VM or host | Evidence analysis | Yes |

## 4. Topology

```mermaid
flowchart LR
    CRM["CRM (masks cards in UI)"] -- "export, no label" --> LT["LT-7731 r.novak<br/>(marketing analyst)"]
    LT -- "USB copy (allowed)" --> USB["USB stick"]
    LT -- "PUT + set public-read" --> BK["bucket exports-tmp<br/>region us-east"]
    VB["svc-vault-backup"] -- "PUT vault backup" --> BK
    BK -- "anonymous LIST/GET 2026-11-29 02:15" --> X["198.51.100.77"]
    SO["secops"] -- "private 2026-12-02" --> BK
```

## 5. IP Addressing Table

| Address | Identity | Evidence |
|---|---|---|
| 10.40.10.23 | LT-7731 (r.novak) | storage-access.log, dlp.log |
| 10.40.100.31 | svc-vault-backup | storage-access.log |
| 10.40.99.8 | secops | storage-access.log |
| 198.51.100.77 | Anonymous external client | storage-access.log |

## 6. VLAN Table

Not applicable — evidence analysis on one host.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/make_incident.py](scripts/make_incident.py) | Generates the evidence bundle: `bucket/`, `logs/`, `policy.yaml` |
| [scripts/incident_triage.py](scripts/incident_triage.py) | Inventories the bucket and computes the exposure scope |

Evidence produced by the generator: `logs/storage-access.log`, `logs/dlp.log`, `logs/iam.csv`, `logs/geo.txt`,
`policy.yaml`, and six files in `bucket/`.

## 8. Implementation Steps

**Task 1 — Generate and preserve.**

```bash
python3 scripts/make_incident.py ~/ev
sha256sum ~/ev/bucket/* ~/ev/logs/* > ~/ev/evidence.sha256      # integrity of the evidence you analyse
```

**Task 2 — Scope.**

```bash
python3 scripts/incident_triage.py ~/ev
```

Then verify by hand at least two numbers (for example `grep -c ',20[01][0-9]-' ~/ev/bucket/customers-export-2026-11.csv`
is *not* the minor count — explain why and compute it correctly with the export date).

**Task 3 — Timeline.** Read all files in `~/ev/logs/` and build a minute-level timeline from export to closure:
who, what, from where, which control should have acted. Mark the exposure window (public-read set → set private)
and the confirmed access window (anonymous downloads).

**Task 4 — Failed controls and roles.** For each file in the bucket decide: classification it should have had,
label present?, where it should have been placed, which method should have protected it, and which role failed
(owner, custodian, steward, operator, controller, subprocessor). Then list the data states: the export was
unprotected *at rest* in the bucket and on USB, *in transit* to the anonymous client (TLS protects the channel, not
against an authorised-looking anonymous read), and *in use* in the CRM (masking only in the UI).

**Task 5 — Notification and corrective design.** Write a one-page memo: affected categories and counts; whether
card data triggers payment-card industry obligations (PCI DSS); whether personal, health and minors' data trigger
privacy-regulator and data-subject notification under applicable law (name the decision criteria, not legal
advice); IP and legal-hold implications. Then a corrective design with at least eight controls mapped to 3.3
bullets.

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | Scope numbers match: 120 subjects, 120 card numbers, 8 minors, 40 health records, 30 reversible tokens | `incident_triage.py` + manual check |
| 2 | Timeline with exposure window ≈ 3 days 17 h and confirmed access at 02:14–02:15 on 29 Nov | Notes |
| 3 | At least 9 of the 11 failed controls in section 12 identified, each mapped to a 3.3 bullet | Notes |
| 4 | Memo covers categories, counts, notification criteria, IP/legal hold, and owner sign-off | Memo |
| 5 | Corrective design with ≥ 8 controls; each closes at least one failed control | Memo |

## 10. Expected Output

Real output (Ubuntu 24.04, Python 3.13):

```text
$ python3 scripts/make_incident.py ~/ev
evidence bundle written to ~/ev
$ python3 scripts/incident_triage.py ~/ev
claims-2019.csv                  structured   label=NONE         rows=40   personal information, financial, health data
customers-export-2026-11.csv     structured   label=NONE         rows=120  personal information, financial, child/minor data
litigation-hold-22-114.txt       unstructured label=NONE         rows=0    legal data
loyalty-tokens.csv               structured   label=NONE         rows=30   personal information, financial
roadmap-2027.txt                 unstructured label=INTERNAL     rows=0    intellectual property
token-vault-backup.json          structured   label=NONE         rows=0    key material (tokenization vault)

SCOPE
  unique data subjects (customer_id): 120
  full card numbers (Luhn-valid):     120
  minors (< 18 at 2026-11-29):        8
  health records:                     40
  reversible tokens:                  30
FINDINGS
  - retention: claims-2019.csv closed 2019-06-30, 6-year retention ended 2025-06-30 - should have been disposed
  - tokenization defeated: 30 IBAN tokens reversible with the vault backup in the same bucket

$ cat ~/ev/logs/dlp.log
2026-11-28T15:58:30Z endpoint=LT-7731 user=r.novak action=export file=customers-export-2026-11.csv label=NONE verdict=ALLOW reason="no label; content inspection disabled for .csv exports (performance exception 2025-14)"
2026-11-28T16:01:12Z endpoint=LT-7731 user=r.novak action=copy dest=USB(Kingston-8GB) file=customers-export-2026-11.csv label=NONE verdict=ALLOW reason="USB allowed for marketing group"
```

## 11. Troubleshooting Scenarios

| # | Problem | Approach |
|---|---|---|
| T1 | Counting minors by birth year only | Age depends on the exposure date; compute days between DOB and 2026-11-29 |
| T2 | "Tokens are safe, they are random" | Tokens are only safe while the vault/key is separate; check what else was in the bucket |
| T3 | "Cards were masked" | Masking was a UI control; the export bypassed the UI |
| T4 | Hash mismatch on evidence | You modified evidence; regenerate and work on copies |
| T5 | Timeline gaps | Combine sources: DLP (endpoint), storage (cloud), IAM (permissions), geo (placement) |

## 12. Final Solution

Model timeline (UTC):

| Time | Event | Control that should have acted |
|---|---|---|
| 11-28 15:58 | r.novak exports 120 customers with full card numbers, no label | Masking at the data layer; labeling at export; DLP content inspection (disabled for CSV) |
| 11-28 16:01 | Copy to USB allowed | Endpoint DLP / device control for restricted data |
| 11-28 16:02 | Upload to `exports-tmp` (us-east) | Data location/placement and geofencing (EU only) |
| 11-28 16:03 | r.novak sets bucket public-read | Least privilege (operator should not hold set-acl); public-access block |
| 11-28 16:05 | Vault backup written into the same bucket | Separation of tokens and vault (custodian failure) |
| 11-29 02:14–02:15 | Anonymous listing and download of four files | Monitoring/alerting on anonymous access |
| 12-02 09:30 | Bucket set private | Exposure window ≈ 3 d 17 h |

Failed controls (11):

| # | Failed control | 3.3 bullet | Role |
|---|---|---|---|
| 1 | Full card numbers in export; masking only in the UI | Masking (3.3.d) | Owner/custodian |
| 2 | No classification label on export and claims files | Marking and labeling (3.3.f), classifications (3.3.c) | Steward/operator |
| 3 | DLP content inspection disabled for CSV | Filtering (3.3.d) | Custodian |
| 4 | USB copy of restricted data permitted | Endpoints (3.3.f) | Custodian/owner |
| 5 | Bucket in us-east, policy says eu-central | Data location, geofencing (3.3.f); data sovereignty | Custodian/controller |
| 6 | Customer data placed in a temp bucket used for other data | Data placement (3.3.f) | Operator |
| 7 | Operator could change ACLs (public-read) | Roles and least privilege (3.3.e) | Owner (access approval) |
| 8 | Vault key and map stored with tokens | Tokenization (3.3.d) | Custodian (automated service) |
| 9 | 2019 claims retained after 6-year period | Retention/disposal (3.3.g) | Owner/steward |
| 10 | Roadmap (IP) and legal-hold notice in an export bucket | Classification and handling of IP and legal data (3.3.h) | Operator |
| 11 | Export allowed without owner approval or expiry (temp data never deleted) | Life cycle: distribution and disposal (3.3.g) | Owner |

Notification assessment (model): personal data of 120 people including 8 minors, full card numbers and 40 health
records were accessed by an unknown party → high risk; notify the privacy regulator and affected individuals
within the deadlines of the applicable law, inform the card brands/acquirer per PCI DSS obligations, rotate
affected IBAN tokens after reissuing the vault key, involve legal for the litigation hold and IP exposure.

Corrective design: data-layer masking/tokenization for exports; mandatory labels with export blocked if unlabeled;
DLP inspection for CSV; USB block for restricted data; organisation-wide public-access block and EU-only storage
policy; operators without ACL rights; vault in an HSM/KMS separate from token stores; automated retention
disposal; export requests approved by the owner with automatic expiry; alerting on anonymous access.

## 13. Lessons Learned

- Scope first: categories × counts × access evidence decide notification, not the number of files.
- Most breaches combine several small handling failures; each 3.3 control is one layer.
- Masking and tokenization protect only where they are enforced — exports and backups bypass UI controls.
- Retention is a security control: data that should have been disposed cannot leak.

## 14. Cleanup and Reset

```bash
rm -rf ~/ev
```
