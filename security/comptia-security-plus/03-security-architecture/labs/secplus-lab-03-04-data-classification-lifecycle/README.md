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

- Distinguish **data types**: **structured** (rows and columns — CSV, databases) and **unstructured** (documents,
  notes, e-mail, images) (3.3.a).
- Describe **data states** — at rest, in transit, in use — and choose a protection for each (3.3.b).
- Apply **data classifications**: the commercial scheme used here (public, sensitive, confidential, restricted),
  the government scheme (confidential, secret, top secret) and **critical** as a label for business-critical data
  (3.3.c).
- Use **methods to secure data**: masking, hashing, filtering, tokenization, encryption, data transpose,
  de-identification, obfuscation (3.3.d).
- Name **data protection roles**: owner, custodian, steward, operator, controller, subprocessor (3.3.e).
- Apply **data handling**: endpoints, marking and labeling, geofencing, data location, data placement (3.3.f).
- Walk the **data management life cycle**: creation, management, distribution, retention, disposal (3.3.g).
- Recognise **data compliance** categories: standards, health data, personal information, financial,
  child/minor data, intellectual property, legal data (3.3.h).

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

For each file, note whether it is structured (CSV) or unstructured (text, documents) and which compliance
category the scanner tagged (personal, health, child/minor, financial, legal, intellectual property). Note that the card check uses the Luhn algorithm to reduce
false positives — real DLP tools combine patterns, checksums, keywords and context.

**Task 3 — Classification schemes and data roles.** Map the four levels of `policy.yaml` to the other schemes
named in the objectives:

| This lab (commercial) | Government-style equivalent (approximate) | Note |
|---|---|---|
| public | unclassified / public | Approved for release |
| sensitive | — | Business-sensitive, staff only |
| confidential | confidential | Damage if disclosed |
| restricted | secret | Serious damage; regulated data |
| — | top secret | Exceptionally grave damage (national security) |

**Critical** is about importance to operations (availability), not secrecy: the SCADA historian may be *public*
in content but *critical* for the plant. Label both dimensions where they matter.

Then fill the role table for the clinic records: **data owner** (head of clinics: decides classification and who
gets access), **data controller** (Corp Example as the legal entity deciding why and how personal data is
processed), **data subprocessor** (a provider the processor engages — e.g. the backup company's storage provider;
must be approved and bound by the same terms), **data custodian** (IT operations: storage, backups, encryption,
applies the rules), **data steward** (data quality and metadata: correct labels, accurate records), **data
operator** (staff who use the data in daily work — clinic receptionists — within the rules).

**Task 4 — Protect and dispose.**

```bash
mkdir -p ~/keys && age-keygen -o ~/keys/dpo.key && age-keygen -y ~/keys/dpo.key > ~/keys/dpo.pub
bash scripts/handle_share.sh data/policy.yaml ~/share ~/keys/dpo.pub
python3 scripts/classify_share.py data/policy.yaml ~/share          # 0 file(s) need action
```

`shred -u` overwrites before unlinking; on SSDs and copy-on-write file systems overwriting is not reliable, so
crypto-erase (destroy the key of an encrypted volume) or physical destruction with a certificate is used for
media. Keep the handling log as evidence of disposal.

**Task 5 — Data states, handling and methods.** For the payment record write one protection per state: **at
rest** (age or field encryption, tokenization), **in transit** (TLS 1.3 to the payment processor), **in use**
(masking on screen, least-privilege access, confidential computing where available). For handling (3.3.f):
**marking and labeling** (the `[label: …]` column; put the label in the file and document metadata),
**endpoints** (restricted data never stored on laptops — enforce with DLP/MDM), **data location** and **data
placement** (`locations` in the policy: which storage, which country, which segment), **geofencing** (allow access
to restricted data only from in-country networks/devices). Then give one example per 3.3.d method:

| Method | Example in this scenario |
|---|---|
| Masking | Show `**** **** **** 7899` to call-centre staff |
| Hashing | SHA-256 prefixes in the handling log (integrity, no content) |
| Filtering | DLP rule that blocks outbound mail containing Luhn-valid card numbers |
| Tokenization | Replace the card number with a random token; mapping in a vault (lab 01-09) |
| Encryption | `handle_share.sh` encrypts restricted files to the DPO key |
| Data transpose | Reorder/swap columns or values in a test copy so rows no longer line up with real people |
| De-identification | Remove names and DOB from visit notes before research use |
| Obfuscation | Generic term for making data unintelligible without full encryption (encoding, scrambling) |

**Task 6 — Life cycle and compliance.** Place each step on the life cycle: **creation** (`make_share.py`),
**management** (classification, labels, access), **distribution** (who may receive a copy, by what channel),
**retention** (`retention` years in the policy), **disposal** (`shred` plus the disposal log). Then tag each file
with its compliance category: **health data**, **personal information**, **financial**, **child/minor data**,
**intellectual property**, **legal data**; and name a **standard** that applies (PCI DSS for card data, ISO/IEC
27001 for the ISMS). Retention periods in `policy.yaml` are lab values, not legal advice for any jurisdiction.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Classification output matches section 10; you can justify each class and tag | `classify_share.py` |
| 2 | Classification mapping and six-role table completed for the clinic data | Notes |
| 3 | Three restricted files exist only as `.age` files; two expired files are disposed; re-scan shows 0 actions | `find`, re-scan |
| 4 | An encrypted file decrypts only with the DPO key | `age -d -i ~/keys/dpo.key …` |
| 5 | Handling log has one line per action with UTC time, user, action, file and hash | `cat ~/share-handling.log` |
| 6 | One protection per data state, one handling rule per 3.3.f item, one example per 3.3.d method | Notes |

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
marketing/brochure-2026.txt      unstructured sensitive    -                                            ok  [label: SENSITIVE]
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
| T2 | Run `classify_share.py data/policy.yaml ~/share --location cloud-us` | Confidential files flagged as not allowed | Policy `locations` | Geographic restriction from data sovereignty |
| T3 | Lose `dpo.key` | Restricted data unrecoverable | `age -d` fails | Key escrow / second recipient (`age -R a.pub -R b.pub`) — see lab 01-06 |
| T4 | Touch an old invoice (`touch inv-0412.csv`) before scanning | Retention check says ok | `stat` | mtime is a weak proxy; use a record date from the content or metadata system |

## 12. Final Solution

After handling: restricted (health, children's, card) data only exists encrypted to the DPO key in
`share-encrypted/`; expired invoices and the stale newsletter list are disposed of with a logged hash; remaining
files carry labels PUBLIC/SENSITIVE/CONFIDENTIAL; data roles are documented; one protection per state is chosen.

## 13. Lessons Learned

- You cannot protect data you have not discovered and classified.
- Classification drives handling: label, location, encryption, access, retention.
- Disposal is a security control: data you no longer hold cannot leak.
- Roles separate decisions (owner/controller) from execution (custodian, operator, subprocessor).

## 14. Cleanup and Reset

```bash
rm -rf ~/share ~/share-encrypted ~/share-handling.log ~/keys
```
