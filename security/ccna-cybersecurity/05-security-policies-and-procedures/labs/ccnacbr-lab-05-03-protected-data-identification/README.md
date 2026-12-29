# Lab 05-03 — Identifying Protected Data: PII, PSI, PHI and Intellectual Property

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-05-03-protected-data-identification` |
| Track / Module | Security — CCNA Cybersecurity — [05 Security Policies and Procedures](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Python 3 anywhere; optional Samba VM on VirtualBox, VMware Workstation, Hyper-V, GNS3 or CML |
| Requirements | Python 3 (standard library); optional Ubuntu Server 24.04 with Samba — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 5.9.a, 5.9.b, 5.9.c, 5.9.d |
| Validation status | Static review — `data_discovery.py` was run on the bundled synthetic share (section 10); the optional Samba steps were not executed |

> **Data note:** every file in `data/share` is synthetic. Names are fictional, SSN-format values use the
> 9xx area that has never been issued, and card numbers are the public payment-network test numbers.
> Never copy real customer or patient data into a lab.

## 1. Objective

- Define PII, PSI, PHI and intellectual property and recognise each in real documents.
- Explain why the *same* value can be protected in one file and harmless in another (context).
- Use detectors, validators and context rules to find protected data at scale, and measure false positives and false negatives.
- Assign a handling label (Public / Internal / Confidential / Restricted) to each file and to the share.

## 2. Scenario

During an incident at Harbor Health Partners (fictional) the attacker had read access to the
`\\fs01\common` share for two days. Legal must decide within hours whether breach-notification
rules apply, and that depends entirely on *what kind of data* the share held. You receive a copy
of the share (`data/share`, seven files) and must classify it — first by hand, then with a scanner
you can re-use on the real 40 000-file share.

## 3. Required Devices

| Device | Role | Suggested image | Licence | Qty |
|---|---|---|---|---|
| SOC01 | Analyst workstation | Any OS with Python 3.10+ | Free | 1 |
| FS01 (optional) | SMB server publishing the share | Ubuntu Server 24.04 + Samba | Free | 0–1 |
| LAB-NET | Isolated segment | Hypervisor internal network | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    SOC01["SOC01 analyst<br/>172.20.99.10<br/>data_discovery.py"] --- N(("LAB-NET<br/>172.20.99.0/24"))
    FS01["FS01 optional Samba<br/>172.20.99.30<br/>share: common"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SOC01 | ens3 | 172.20.99.10/24 | Analyst |
| FS01 | ens3 | 172.20.99.30/24 | Optional SMB server |

## 6. VLAN Table

Not applicable — one isolated segment.

## 7. Configuration Files

| File | Content (all synthetic) |
|---|---|
| [data/share/hr/employee-roster.csv](data/share/hr/employee-roster.csv) | Names, dates of birth, SSN-format numbers, personal e-mail |
| [data/share/clinic/visit-notes-2026-12.txt](data/share/clinic/visit-notes-2026-12.txt) | Patients, medical record numbers, diagnoses with ICD-10 codes |
| [data/share/clinic/staff-rota.txt](data/share/clinic/staff-rota.txt) | Staff names and shifts |
| [data/share/finance/card-batch-1203.csv](data/share/finance/card-batch-1203.csv) | Cardholder names and test card numbers |
| [data/share/it/helpdesk-export.csv](data/share/it/helpdesk-export.csv) | Usernames, security questions and answers, temporary PINs |
| [data/share/rnd/wound-gel-formulation.md](data/share/rnd/wound-gel-formulation.md) | Fictional trade-secret formulation |
| [data/share/marketing/newsletter-winter.txt](data/share/marketing/newsletter-winter.txt) | Public newsletter with a contact number and a contract reference |
| [scripts/data_discovery.py](scripts/data_discovery.py) | Scanner: detectors, validators, context rules, labels |

## 8. Implementation Steps

**Task 1 — Classify by hand first.** Read the seven files and fill this table *before* running anything:

| File | PII? | PSI? | PHI? | IP? | Label |
|---|---|---|---|---|---|

Use the module definitions: **PII** identifies a person (alone or combined); **PSI** is personal security
information — data that lets someone act *as* the person or reach their accounts or money (credentials,
recovery answers, PINs, card numbers); **PHI** is health information linked to an identifiable individual;
**IP** is information the organisation owns because of its creative or commercial value (trade secrets,
designs, source code, unpublished patents).

**Task 2 — Run the scanner.** `python3 scripts/data_discovery.py data/share` and compare its labels with
yours. Discuss each disagreement.

**Task 3 — Validators against false positives (5.9.b).** In `card-batch-1203.csv` the third number and the
newsletter's contract reference look like card numbers but fail the Luhn check, so the scanner reports them
as `noise:`. Prove it by hand for `4111 1111 1111 1112` (the check digit would have to be 1). Explain why a
DLP rule without a validator floods the SOC with false positives.

**Task 4 — Context rules for PHI (5.9.c).** Copy the visit notes into an empty folder without the `Patient:`
and `MRN-` lines, then scan that folder:

```bash
mkdir -p /tmp/deid && grep -v -e Patient -e MRN data/share/clinic/visit-notes-2026-12.txt > /tmp/deid/deid.txt
python3 scripts/data_discovery.py /tmp/deid
```

The scanner now reports `health-info-without-identifier` and labels the file Internal: diagnoses without a
link to a person are not PHI. Discuss what
else re-identifies a person (DOB + date of service + small clinic).

**Task 5 — Find the false negative (5.9.a).** The roster has three dates of birth, but the scanner found none:
the DOB rule looks for "DOB"/"date_of_birth" on the *same line*, and in a CSV the keyword is only in the
header. Extend `scan_text()` so that a CSV column whose header is `date_of_birth` marks every date in that
column. Re-run and confirm `PII:date-of-birth x3` for the roster.

**Task 6 — Intellectual property (5.9.d).** The formulation file is labelled Confidential from its markings
alone. Argue whether a trade secret should be Restricted. Then note the limit of keyword detection: an
unmarked copy of the same recipe would not be found — IP protection relies on marking at creation,
access control and fingerprinting rather than on regular expressions.

**Task 7 — Optional: scan over SMB.** On FS01 publish the folder with Samba (`[common] path = /srv/common,
read only = yes`), mount it on SOC01 (`sudo mount -t cifs //172.20.99.30/common /mnt/common -o
username=labuser`; enter the password at the prompt) and run the scanner on `/mnt/common`.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Manual table | Seven rows with categories and labels | Definitions applied (5.9.a–d) |
| Scanner run | Output matches section 10 | Automated discovery |
| Validator | Luhn explanation for the two `noise:` items | False-positive control (PSI/PCI) |
| Context | `health-info-without-identifier` after de-identification | PHI definition (5.9.c) |
| Fixed rule | Roster now shows `PII:date-of-birth x3` | False-negative tuning (5.9.a) |
| IP decision | Written label decision for the formulation file | 5.9.d |

## 10. Expected Output

Actual output of `python3 scripts/data_discovery.py data/share` before Task 5:

```text
clinic/staff-rota.txt  ->  Internal
clinic/visit-notes-2026-12.txt  ->  Restricted
    PHI:diagnosis-linked-to-patient    x3  e.g. E11.9, I10, J45.30
    PHI:medical-record-number          x2  e.g. *******0023, *******0057
    PII:date-of-birth                  x2  e.g. ****-02-14, ****-09-30
finance/card-batch-1203.csv  ->  Restricted
    PSI:payment-card(PCI)              x2  e.g. ************1111, ************4444
    noise:pan-like-fails-luhn          x1  e.g. ************1112
hr/employee-roster.csv  ->  Confidential
    PII:email                          x3  e.g. ai***@example.org, ma***@example.com, t.***@example.net
    PII:ssn-test-range                 x3  e.g. *******0001, *******0002, *******0003
it/helpdesk-export.csv  ->  Restricted
    PSI:credential-or-recovery-data    x4  e.g. password, security_answer, security_question
marketing/newsletter-winter.txt  ->  Public
    PII:email                          x1  e.g. cl***@example.com
    PII:phone                          x1  e.g. 555-0142
    noise:pan-like-fails-luhn          x1  e.g. ************9010
rnd/wound-gel-formulation.md  ->  Confidential
    IP:marking-or-keyword              x4  e.g. confidential, formulation, patent
share classification (highest label found): Restricted
```

## 11. Troubleshooting Scenarios

**Fault A — every 16-digit number is reported as a card.** *Inject:* change `luhn_ok()` to `return True`.
*Symptom:* the newsletter becomes Restricted. *Root cause:* no validator. *Fix:* restore the Luhn check; in
production add BIN ranges and proximity keywords ("card", "expiry").

**Fault B — `UnicodeDecodeError` on a binary file.** *Inject:* copy a PNG into the share. *Root cause:* text
decoding of binary data. The script uses `errors="replace"`, so it continues; real DLP extracts text from
Office/PDF formats first — plain-text scanning misses data inside `.docx` or `.xlsx` (a false negative to report).

**Fault C — the scanner prints raw SSNs into a ticket.** *Inject:* remove `mask()` calls. *Root cause:* the
analysis output itself becomes a new copy of protected data. *Fix:* always mask evidence; store full
findings only in the access-controlled case folder.

## 12. Final Solution

| File | Categories | Label |
|---|---|---|
| hr/employee-roster.csv | PII (name, DOB, SSN-format, e-mail) | Confidential (Restricted if SSNs were real — combined with DOB it enables identity theft) |
| clinic/visit-notes-2026-12.txt | PHI (+PII) | Restricted |
| clinic/staff-rota.txt | Names only (business contact) | Internal |
| finance/card-batch-1203.csv | PSI / PCI cardholder data (+PII) | Restricted |
| it/helpdesk-export.csv | PSI (recovery answers, PINs) | Restricted |
| rnd/wound-gel-formulation.md | IP (trade secret) | Confidential or Restricted — documented decision |
| marketing/newsletter-winter.txt | Public contact data | Public |

The share is Restricted; legal must evaluate HIPAA (PHI) and PCI DSS (card data) duties.

## 13. Lessons Learned

- Classification depends on context: a diagnosis is PHI only when linked to a person; a phone number in a newsletter is not sensitive.
- Validators and context rules decide whether a DLP programme is usable; raw regular expressions are not.
- Measure both errors: false positives waste analyst time, false negatives hide breaches.
- PSI is often the most urgent category after a breach because it enables immediate account takeover — reset first, analyse later.
- IP is the hardest to detect automatically; marking and access control at creation matter more than scanning.

## 14. Cleanup and Reset

1. Delete `/tmp/deid` and any JSON findings you saved; they contain (synthetic) protected data.
2. `git checkout -- scripts/data_discovery.py` if you want to repeat Task 5 from the original rule.
3. FS01: `sudo umount /mnt/common` on SOC01, remove the `[common]` section from `/etc/samba/smb.conf`, `sudo systemctl restart smbd`, or revert the VM checkpoint.
