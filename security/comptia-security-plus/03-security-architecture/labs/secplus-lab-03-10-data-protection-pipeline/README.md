# Lab 03-10 — Data Protection Pipeline: De-identification, Transposition, DLP Filtering and Geofencing

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-10-data-protection-pipeline` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3.10+ and PyYAML, OpenSSL |
| Exam mapping | CompTIA Security+ SY0-801 — 3.3 (3.3.a–3.3.h) |
| Validation status | All scripts were executed on Ubuntu 24.04 (Python 3.13) with the faulty and the corrected configurations while writing the lab; outputs in section 10 are real |

## 1. Objective

- Prepare a **structured** health-data extract for research with **de-identification**, keyed **hashing**
  (pseudonyms), **masking**, generalisation and **data transpose**, and measure the result (k-anonymity,
  reversibility) (3.3.a, 3.3.d).
- Apply **filtering** (DLP) to **unstructured** outgoing mail: card numbers, classification markings, bulk
  personal data (3.3.a, 3.3.d, 3.3.f marking and labeling).
- Enforce **geofencing** and **data location/placement** for restricted data (3.3.f, 3.3.h).
- Protect data in its **states**: at rest (extract file), in transit (outgoing mail), in use (access by location)
  (3.3.b).
- Respect **classifications**, **roles** (owner approves the extract, steward checks quality, operator runs the
  job, subprocessor receives it), the **life cycle** (distribution, retention, disposal date in the marking) and
  **compliance** categories (health data, personal information, financial) (3.3.c, 3.3.e, 3.3.g, 3.3.h).
- Find seven injected faults in two configuration files (answer key in section 12).

## 2. Scenario

The analytics team wants to send a patient extract to an external research partner (a subprocessor under the
clinic's data processing agreement). The data owner (head of clinics) asks you to review the extract
configuration and the DLP and geofencing rules before anything leaves the company. Both files were written in a
hurry.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| DP01 | Ubuntu 24.04 VM or host | Runs the pipeline and checks | Yes |

## 4. Topology

```mermaid
flowchart LR
    DB["patients.csv<br/>(restricted, structured)"] --> X["research_extract.py<br/>+ extract config"]
    X --> E["extract.csv<br/>(marked CONFIDENTIAL)"]
    E --> PC["privacy_check.py<br/>direct IDs, k-anonymity, reversal"]
    OB["outbox/*.eml<br/>(unstructured)"] --> DLP["handling_check.py dlp"]
    AL["access-log.csv"] --> GEO["handling_check.py geo"]
    DLP & GEO --> H["handling config"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DP01 | eth0 | 10.0.100.40/24 | Data processing host (no network needed) |

## 6. VLAN Table

Not applicable — single host.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/extract-v1.yaml](configs/extract-v1.yaml) | Research extract configuration under review (faulty) |
| [configs/handling-v1.yaml](configs/handling-v1.yaml) | DLP and geofencing rules under review (faulty) |
| [scripts/make_patients.py](scripts/make_patients.py) | Deterministic synthetic patient table |
| [scripts/research_extract.py](scripts/research_extract.py) | Per-column actions, transposition, marking line |
| [scripts/privacy_check.py](scripts/privacy_check.py) | Direct identifiers, k-anonymity on quasi-identifiers, SHA-256 reversal test |
| [scripts/handling_check.py](scripts/handling_check.py) | `dlp` on `data/outbox`, `geo` on `data/access-log.csv` |
| [data/outbox/](data/outbox/) | Five outgoing messages |
| [data/access-log.csv](data/access-log.csv) | Five access attempts with device and VPN exit country |

## 8. Implementation Steps

**Task 1 — Baseline.**

```bash
sudo apt-get install -y python3-yaml
mkdir -p ~/dp && python3 scripts/make_patients.py ~/dp/patients.csv 200
python3 scripts/research_extract.py configs/extract-v1.yaml ~/dp/patients.csv ~/dp/extract-v1.csv
python3 scripts/privacy_check.py ~/dp/extract-v1.csv ~/dp/patients.csv --qi dob,sex,zip
python3 scripts/handling_check.py dlp configs/handling-v1.yaml data/outbox
python3 scripts/handling_check.py geo configs/handling-v1.yaml data/access-log.csv
```

**Task 2 — Understand the measures.** *Quasi-identifiers* (date of birth, sex, ZIP code) are not names, but their
combination often identifies a person. *k-anonymity* = every combination appears at least k times. *Reversal*:
unkeyed SHA-256 of a known, small ID space is recomputed by anyone — hashing alone is not pseudonymisation.

**Task 3 — Fix the extract.** Copy `configs/extract-v1.yaml` to `~/dp/extract-v2.yaml` and change it until
`privacy_check.py` passes all checks with k = 5. Tools available: `pseudonymize_hmac` (needs
`export RESEARCH_PEPPER=$(openssl rand -hex 16)`, kept by the data custodian, never sent to the partner),
`generalize_year`, `generalize_zip` with `zip_digits`, `drop`, and `transpose` for columns whose link to the row is
not needed. Every column you keep must be justified by the research question (data minimisation). Ask the owner
whether `sex` is needed — utility versus privacy is a business decision.

**Task 4 — Fix DLP and geofencing.** Copy `configs/handling-v1.yaml` to `~/dp/handling-v2.yaml`. Expected
outcome: messages 02, 03 and 04 blocked; 01 (card ending only) and 05 (internal) allowed; lena (device in the US)
and the 22:47 login from RU are denied even though both came through the German VPN.

**Task 5 — Roles, life cycle, compliance.** Write who does what: **owner** approves the extract and its marking;
**steward** checks that generalisation does not break the research value; **operator** runs the job;
**custodian** holds the pepper and the original; **controller** (Corp Example) remains accountable;
**subprocessor** (research partner) may process only as contracted and must destroy the data on the date in the
marking. Name the compliance categories touched (health data, personal information, financial) and one standard
that applies (for example ISO/IEC 27701 for privacy management, PCI DSS for message 02).

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | Baseline shows three privacy failures and only one blocked message, five allowed accesses | Section 10 |
| 2 | `extract-v2.yaml`: no direct identifiers, smallest group ≥ 5, 0 reversed pseudonyms | `privacy_check.py` exit 0 |
| 3 | `handling-v2.yaml`: exactly messages 02, 03, 04 blocked | `handling_check.py dlp` |
| 4 | Accesses 2 and 5 denied, others allowed | `handling_check.py geo` |
| 5 | All seven faults listed with root cause before reading section 12 | Notes |

## 10. Expected Output

Real output — baseline with the v1 files:

```text
$ python3 scripts/make_patients.py ~/dp/patients.csv 200
wrote 200 rows to ~/dp/patients.csv
$ python3 scripts/research_extract.py configs/extract-v1.yaml ~/dp/patients.csv ~/dp/extract-v1.csv
200 rows, columns ['patient_id', 'email', 'dob', 'sex', 'zip', 'diagnosis', 'visit_date'] -> ~/dp/extract-v1.csv
$ head -3 ~/dp/extract-v1.csv
# MARKING: CONFIDENTIAL - research use only - project HX-22 - destroy after 2027-06-30
patient_id,email,dob,sex,zip,diagnosis,visit_date
R-031a60e86398,s***@example.com,2002-09-14,F,10117,influenza,2026-03-08
$ python3 scripts/privacy_check.py ~/dp/extract-v1.csv ~/dp/patients.csv --qi dob,sex,zip
FAIL DIRECT  column 'email' contains direct identifiers (masked or not) - drop if not needed
FAIL K-ANON   quasi-identifiers ['dob', 'sex', 'zip']: smallest group 1 (k=5), 200 group(s) below k
FAIL REVERSE  200 pseudonym(s) recomputed from known patient IDs

$ python3 scripts/handling_check.py dlp configs/handling-v1.yaml data/outbox
ALLOW 01-invoice-to-customer.eml     to lena.ortiz@example.org         external  
ALLOW 02-card-to-partner.eml         to orders@partner.example.net     external  
ALLOW 03-research-export.eml         to research@evil-example.com      internal  
BLOCK 04-mailing-list.eml            to agency@ads.example.org         external  bulk personal data
ALLOW 05-internal-hr.eml             to amira@corp.example.com         internal  
1 message(s) blocked
$ python3 scripts/handling_check.py geo configs/handling-v1.yaml data/access-log.csv
ALLOW 2026-12-01T08:02 amira  device DE vpn DE patients (restricted) decided on DE
ALLOW 2026-12-01T09:15 lena   device US vpn DE patients (restricted) decided on DE
ALLOW 2026-12-01T10:40 jonas  device FR vpn -  wiki (sensitive) decided on FR
ALLOW 2026-12-01T11:05 mei    device CH vpn -  patients (restricted) decided on CH
ALLOW 2026-12-01T22:47 amira  device RU vpn DE patients (restricted) decided on DE
```

Real output — after the fixes in section 12:

```text
$ export RESEARCH_PEPPER=$(openssl rand -hex 16)
$ python3 scripts/research_extract.py ~/dp/extract-v2.yaml ~/dp/patients.csv ~/dp/extract-v2.csv
200 rows, columns ['patient_id', 'dob', 'zip', 'diagnosis', 'visit_date'] -> ~/dp/extract-v2.csv
$ head -3 ~/dp/extract-v2.csv
# MARKING: CONFIDENTIAL - research use only - project HX-22 - destroy after 2027-06-30
patient_id,dob,zip,diagnosis,visit_date
R-<12 hex, differs per pepper>,2000s,10***,influenza,2026-04-04
$ python3 scripts/privacy_check.py ~/dp/extract-v2.csv ~/dp/patients.csv --qi dob,sex,zip
PASS K-ANON   quasi-identifiers ['dob', 'zip']: smallest group 9 (k=5), 0 group(s) below k
PASS REVERSE  0 pseudonym(s) recomputed from known patient IDs
$ python3 scripts/handling_check.py dlp ~/dp/handling-v2.yaml data/outbox
ALLOW 01-invoice-to-customer.eml     to lena.ortiz@example.org         external  
BLOCK 02-card-to-partner.eml         to orders@partner.example.net     external  card number
BLOCK 03-research-export.eml         to research@evil-example.com      external  classification marking
BLOCK 04-mailing-list.eml            to agency@ads.example.org         external  bulk personal data
ALLOW 05-internal-hr.eml             to amira@corp.example.com         internal  
3 message(s) blocked
$ python3 scripts/handling_check.py geo ~/dp/handling-v2.yaml data/access-log.csv
ALLOW 2026-12-01T08:02 amira  device DE vpn DE patients (restricted) decided on DE
DENY  2026-12-01T09:15 lena   device US vpn DE patients (restricted) decided on US
ALLOW 2026-12-01T10:40 jonas  device FR vpn -  wiki (sensitive) decided on FR
ALLOW 2026-12-01T11:05 mei    device CH vpn -  patients (restricted) decided on CH
DENY  2026-12-01T22:47 amira  device RU vpn DE patients (restricted) decided on RU
```

## 11. Troubleshooting Scenarios

| # | Symptom | Hint |
|---|---|---|
| F1 | 200 pseudonyms recomputed | What does an attacker need to recompute an unkeyed hash of `P1000`…`P1199`? |
| F2 | `email` column flagged although masked | Does the study need e-mail addresses at all? |
| F3 | Smallest group 1 | Which columns are quasi-identifiers and how coarse must they be? |
| F4 | Message 02 allowed | Test the card pattern against `4000 0012 3456 7899` |
| F5 | Message 03 treated as internal | Which domains does `*example.com` match? |
| F6 | Message 03 also passes the marking rule when it is external | The body says `Confidential` |
| F7 | Logins from US and RU devices allowed to restricted data | Whose location does the geofence evaluate? |
| T8 | `set RESEARCH_PEPPER` error | Export the variable in the same shell |

## 12. Final Solution

| Fault | File | Faulty | Fixed | Why |
|---|---|---|---|---|
| F1 | extract | `patient_id: pseudonymize_sha256` | `pseudonymize_hmac` with a custodian-held pepper | Unkeyed hashes of a small ID space are reversible |
| F2 | extract | `email: mask_email` | `drop` | Not needed; masked addresses still identify (minimisation) |
| F3 | extract | `dob`, `sex`, `zip` kept | `dob: generalize_year`, `zip_digits: 2`, `sex: drop` (owner confirmed), `transpose: [visit_date]` | k-anonymity 1 → 9 |
| F4 | handling | `card_pattern: '\b\d{16}\b'` | `'\b(?:\d[ -]?){13,19}\b'` (Luhn still applied) | Spaced and dashed card numbers were missed |
| F5 | handling | `"*example.com"` | `"*.corp.example.com"` | The wildcard matched `evil-example.com` |
| F6 | handling | `marking_case_sensitive: true` | `false` | Markings are written in many cases |
| F7 | handling | `trust_vpn_exit_country: true` | `false` | Geofence must use the device location, not the VPN exit |

Corrected extract and handling files (as used for the "after" output):

```yaml
# ~/dp/extract-v2.yaml
marking: "CONFIDENTIAL - research use only - project HX-22 - destroy after 2027-06-30"
zip_digits: 2
columns: {patient_id: pseudonymize_hmac, name: drop, email: drop, dob: generalize_year,
          sex: drop, zip: generalize_zip, diagnosis: keep, visit_date: keep}
transpose: [visit_date]
transpose_seed: 7
```

```yaml
# ~/dp/handling-v2.yaml
internal_domains: [corp.example.com, "*.corp.example.com"]
dlp:
  card_pattern: '\b(?:\d[ -]?){13,19}\b'
  marking_pattern: 'CONFIDENTIAL|RESTRICTED'
  marking_case_sensitive: false
  max_emails_external: 10
geofence:
  restricted_data_countries: [DE, AT, CH]
  trust_vpn_exit_country: false
```

## 13. Lessons Learned

- Removing names is not de-identification; quasi-identifiers re-identify people. Measure (k-anonymity) instead of
  assuming.
- Hashing becomes pseudonymisation only with a secret key; keep the key with the custodian.
- DLP rules fail quietly: test them with known samples (card formats, markings, look-alike domains).
- Geofencing must evaluate the user's real location; a VPN moves the apparent location, not the person.

## 14. Cleanup and Reset

```bash
rm -rf ~/dp
unset RESEARCH_PEPPER
```
