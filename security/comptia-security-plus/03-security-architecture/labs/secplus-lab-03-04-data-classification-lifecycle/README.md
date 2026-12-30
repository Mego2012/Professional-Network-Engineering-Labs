# Lab 03-04 — Data Protection Basics: Discover, Classify, Label, Protect and Dispose

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-04-data-classification-lifecycle` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3 + PyYAML, age, coreutils (`shred`, `sha256sum`) |
| Exam mapping | CompTIA Security+ SY0-801 — 3.3 (3.3.a–3.3.h) |
| Validation status | All scripts were executed on Ubuntu 24.04 with Python 3.13 and age 1.1 while writing the lab; outputs in section 10 are real (dates and times will differ) |

## 1. Objective

- Distinguish **data types**: regulated, trade secret, intellectual property, legal, financial, personal,
  health, children's data; structured vs unstructured (3.3.a).
- Describe **data states** — at rest, in transit, in use — and choose a protection for each (3.3.b).
- Apply **data classifications** (public, internal, confidential, restricted) and **labels** (3.3.c, 3.3.f).
- Use **methods to secure data**: encryption, hashing, masking, tokenization, geographic restrictions,
  segmentation, permission restrictions (3.3.d).
- Name **data roles**: owner, controller, processor, custodian, steward — and who decides what (3.3.e).
- Apply **handling** rules: labelling, storage location, encryption, logging (3.3.f).
- Walk the **data life cycle**: create, store, use, share, archive, destroy — with retention and secure disposal
  (3.3.g).
- Recognise **compliance** drivers: data sovereignty, geolocation, retention requirements, privacy and sector
  regulation (3.3.h).

## 2. Scenario

Corp Example runs clinics and an online shop (synthetic). Its file share has grown for years without rules. The
data protection officer asks you to find out what is on it, classify and label it, move regulated data to an
encrypted location, dispose of records past retention, and document who is responsible for what.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| FS01 | Ubuntu Server 24.04 VM or any Linux host | File share and tooling | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["Create<br/>make_share.py"] --> B["Discover & classify<br/>classify_share.py"]
    B --> C["Label & handle<br/>handle_share.sh"]
    C --> D["share/ (public..confidential)"]
    C --> E["share-encrypted/ (restricted, age)"]
    C --> F["Destroy<br/>shred + disposal log"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| FS01 | eth0 | 10.0.100.30/24 | File server (no network access needed for the lab) |

## 6. VLAN Table

Not applicable — single host.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/policy.yaml](data/policy.yaml) | Levels, detectors → level and compliance tag, retention years, allowed locations |
| [scripts/make_share.py](scripts/make_share.py) | Creates ten synthetic files with backdated timestamps |
| [scripts/classify_share.py](scripts/classify_share.py) | Discovery, data type, classification, label, location and retention check |
| [scripts/handle_share.sh](scripts/handle_share.sh) | Encrypt restricted files, dispose of expired files, write a handling log |

## 8. Implementation Steps

**Task 1 — Create the share and read the policy.**

```bash
pip install pyyaml; sudo apt-get install -y age
python3 scripts/make_share.py ~/share
less data/policy.yaml
```

**Task 2 — Discover and classify.**

```bash
python3 scripts/classify_share.py data/policy.yaml ~/share
```

For each file, name the data type (personal, health, children's, financial, legal, trade secret/IP) and whether it
is structured (CSV) or unstructured (text, documents). Note that the card check uses the Luhn algorithm to reduce
false positives — real DLP tools combine patterns, checksums, keywords and context.

**Task 3 — Data roles.** Fill this table for the clinic records: **owner** (business head of the clinics, decides
classification and access), **controller** (Corp Example as the legal entity that decides why and how personal
data is processed), **processor** (the cloud backup provider processing on the controller's instructions),
**custodian** (IT operations: storage, backups, encryption, applies the rules), **steward** (data quality and
metadata: correct labels, accurate records).

**Task 4 — Protect and dispose.**

```bash
mkdir -p ~/keys && age-keygen -o ~/keys/dpo.key && age-keygen -y ~/keys/dpo.key > ~/keys/dpo.pub
bash scripts/handle_share.sh data/policy.yaml ~/share ~/keys/dpo.pub
python3 scripts/classify_share.py data/policy.yaml ~/share          # 0 file(s) need action
```

`shred -u` overwrites before unlinking; on SSDs and copy-on-write file systems overwriting is not reliable, so
crypto-erase (destroy the key of an encrypted volume) or physical destruction with a certificate is used for
media. Keep the handling log as evidence of disposal.

**Task 5 — Data states and methods.** For the payment record write one protection per state: **at rest**
(age/field encryption, tokenization of the card number — lab 01-09), **in transit** (TLS 1.3 to the payment
processor), **in use** (masking on screen, least-privilege access, confidential computing where available). Then
name where each 3.3.d method fits: hashing (integrity of the disposal log, pseudonymous IDs), geographic
restrictions (clinic data only in in-country storage — `locations` in the policy), segmentation (restricted share
on a separate encrypted volume and network segment), permission restrictions (`chmod 750`, group `dpo`).

**Task 6 — Compliance.** Explain which policy entries come from **retention requirements** (invoices 7 y), from
**data sovereignty/geolocation** (where restricted data may be stored), and from **privacy regulation** (minimise
and delete personal data you no longer need — the newsletter list). Note: retention periods in `policy.yaml` are
lab values, not legal advice for any jurisdiction.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Classification output matches section 10; you can justify each class and tag | `classify_share.py` |
| 2 | Data-role table completed for the clinic data | Notes |
| 3 | Three restricted files exist only as `.age` files; two expired files are disposed; re-scan shows 0 actions | `find`, re-scan |
| 4 | An encrypted file decrypts only with the DPO key | `age -d -i ~/keys/dpo.key …` |
| 5 | Handling log has one line per action with UTC time, user, action, file and hash | `cat ~/share-handling.log` |
| 6 | One protection per data state and one example per 3.3.d method | Notes |

## 10. Expected Output

Real output (synthetic files):

```text
$ python3 scripts/classify_share.py data/policy.yaml share
file                             type         class        tags                                         findings
clinic/kids-club-signup.csv      structured   restricted   child/minor data, personal information       not allowed in 'share'  [label: RESTRICTED]
clinic/visit-notes-1003.txt      unstructured restricted   health data                                  not allowed in 'share'  [label: RESTRICTED]
hr/review-jonas.docx.txt         unstructured confidential personal information                         ok  [label: CONFIDENTIAL]
invoices/2018/inv-0412.csv       structured   confidential financial                                    retention 7y passed (8y) -> dispose  [label: CONFIDENTIAL]
invoices/2025/inv-1180.csv       structured   restricted   financial (PCI DSS)                          not allowed in 'share'  [label: RESTRICTED]
legal/settlement-draft.txt       unstructured confidential legal data                                   ok  [label: CONFIDENTIAL]
marketing/brochure-2026.txt      unstructured internal     -                                            ok  [label: INTERNAL]
marketing/newsletter-list.csv    structured   confidential personal information                         retention 2y passed (3y) -> dispose  [label: CONFIDENTIAL]
public/press-release.txt         unstructured public       -                                            ok  [label: PUBLIC]
rnd/formula-x.txt                unstructured confidential intellectual property                        ok  [label: CONFIDENTIAL]

5 file(s) need action

$ bash scripts/handle_share.sh data/policy.yaml share keys/dpo.pub
ENCRYPTED clinic/kids-club-signup.csv -> share-encrypted/clinic/kids-club-signup.csv.age sha256:72601d20225afada
ENCRYPTED clinic/visit-notes-1003.txt -> share-encrypted/clinic/visit-notes-1003.txt.age sha256:e3e766f6d9c1e370
DISPOSED invoices/2018/inv-0412.csv sha256:078e86c68ef6b65e
ENCRYPTED invoices/2025/inv-1180.csv -> share-encrypted/invoices/2025/inv-1180.csv.age sha256:e09e81a417ee52f6
DISPOSED marketing/newsletter-list.csv sha256:51fc95737214a62e

$ find share share-encrypted -type f | sort
share-encrypted/clinic/kids-club-signup.csv.age
share-encrypted/clinic/visit-notes-1003.txt.age
share-encrypted/invoices/2025/inv-1180.csv.age
share/hr/review-jonas.docx.txt
share/legal/settlement-draft.txt
share/marketing/brochure-2026.txt
share/public/press-release.txt
share/rnd/formula-x.txt

$ python3 scripts/classify_share.py data/policy.yaml share | tail -1
0 file(s) need action
$ age -d -i keys/dpo.key share-encrypted/clinic/visit-notes-1003.txt.age
Patient 1003: diagnosis asthma, prescription inhaler.
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| T1 | Remove the Luhn check | Random digit strings become "card numbers" (false positives) | Add a file with `order 1234 5678 9012 3456` | Validate checksums and context to cut false positives |
| T2 | Run `handle_share.sh` with `--location cloud-us` logic (edit the script) | Confidential files flagged as not allowed | Policy `locations` | Geographic restriction from data sovereignty |
| T3 | Lose `dpo.key` | Restricted data unrecoverable | `age -d` fails | Key escrow / second recipient (`age -R a.pub -R b.pub`) — see lab 01-06 |
| T4 | Touch an old invoice (`touch inv-0412.csv`) before scanning | Retention check says ok | `stat` | mtime is a weak proxy; use a record date from the content or metadata system |

## 12. Final Solution

After handling: restricted (health, children's, card) data only exists encrypted to the DPO key in
`share-encrypted/`; expired invoices and the stale newsletter list are disposed of with a logged hash; remaining
files carry labels PUBLIC/INTERNAL/CONFIDENTIAL; data roles are documented; one protection per state is chosen.

## 13. Lessons Learned

- You cannot protect data you have not discovered and classified.
- Classification drives handling: label, location, encryption, access, retention.
- Disposal is a security control: data you no longer hold cannot leak.
- Roles separate decisions (owner/controller) from execution (custodian/processor).

## 14. Cleanup and Reset

```bash
rm -rf ~/share ~/share-encrypted ~/share-handling.log ~/keys
```
