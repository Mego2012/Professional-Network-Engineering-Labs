# Lab 01-09 — Obfuscation in Practice: Masking, Tokenization, Pseudonymization, Steganography and a Signed Data Release

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-09-obfuscation-tokenization-signed-release` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation), WSL or macOS |
| Requirements | Python 3.10+ (standard library only), OpenSSL 3, coreutils (all free) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.3 (1.3.d, 1.3.g, 1.3.h); also 3.3.d methods to secure data |
| Validation status | All three scripts and every command in section 10 were executed (Python 3.13, OpenSSL 3.0.13) while writing the lab; output is real. Tokens, salts and signatures are random and differ per run |

## 1. Objective

- Apply four **obfuscation** techniques to the same synthetic customer file and state, for each, who can reverse
  it and with what (1.3.g, 3.3.d):
  - **masking** for display, **tokenization** with a vault, **pseudonymization** with a keyed hash
    (HMAC-SHA256, a **hashing algorithm** with a secret key) and **de-identification** by generalisation.
- Hide data with **steganography** (LSB in a BMP image) and detect it statistically (1.3.g).
- Publish an extract as a **signed release**: SHA-256 hashes per file and an Ed25519 **digital signature** over
  the checksum list; detect tampering of the data and of the checksum file (1.3.d, 1.3.h).
- Diagnose four obfuscation and signing mistakes.

## 2. Scenario

Corp Example's customer file (`data/customers.csv`, synthetic) must be shared with four audiences: call-centre
agents (need to recognise the customer, not see full card numbers), a payment-analytics team (need a stable
card identifier, not the card number), a marketing data scientist (needs to join data sets per customer, never
the e-mail address), and the public open-data portal (aggregate characteristics only, proven authentic).
Separately, the DLP team found a suspicious image leaving the network and suspects hidden data.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| DATA01 | Linux VM / WSL / macOS with Python 3 and OpenSSL 3 | Data owner's workstation: runs every step | Yes |

## 4. Topology

```mermaid
flowchart LR
    S["customers.csv<br/>(source, Restricted)"] --> M["mask<br/>call centre"]
    S --> T["tokenize<br/>analytics"] --- V[("token vault<br/>vault.db")]
    S --> P["HMAC pseudonym<br/>data science"] --- K["LAB_PSEUDO_KEY"]
    S --> D["de-identify<br/>open data"] --> R["release/ + SHA256SUMS<br/>+ Ed25519 signature"]
    S -. "exfiltration test" .-> G["cover.bmp -> out.bmp<br/>LSB steganography"]
```

## 5. IP Addressing Table

Not applicable — single-host data lab.

## 6. VLAN Table

Not applicable — single-host data lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/customers.csv](data/customers.csv) | Five synthetic customers (test card numbers, example.com addresses) |
| [scripts/data_obfuscation.py](scripts/data_obfuscation.py) | `mask`, `tokenize`, `detokenize`, `pseudonymize`, `deidentify` |
| [scripts/stego_lsb.py](scripts/stego_lsb.py) | `cover`, `hide`, `reveal`, `lsbstats` on 24-bit BMP |
| [scripts/sign_release.sh](scripts/sign_release.sh) | Hash, sign, verify a release directory |

## 8. Implementation Steps

Work in an empty directory; `L` is the lab path.

**Task 1 — Masking (call centre).** `python3 $L/scripts/data_obfuscation.py mask $L/data/customers.csv`.
Masking changes only what is *displayed*; the source system still holds the full value. Who can "reverse" it?
Anyone with access to the source — so masking protects against shoulder-surfing and over-exposure, not against
a database breach.

**Task 2 — Tokenization (analytics).**

```bash
python3 $L/scripts/data_obfuscation.py tokenize $L/data/customers.csv vault.db > analytics.csv
python3 $L/scripts/data_obfuscation.py tokenize $L/data/customers.csv vault.db | sed -n 2p   # same token again
python3 $L/scripts/data_obfuscation.py detokenize "$(sed -n 2p analytics.csv | cut -d, -f2)" vault.db
```

Tokens are random, not computed from the card number: without the vault there is nothing to crack. The token
keeps the last four digits and the length so that downstream systems keep working. The vault is now the
sensitive asset — restrict and log `detokenize`.

**Task 3 — Pseudonymization (data science).**

```bash
read -rsp 'HMAC key: ' LAB_PSEUDO_KEY; export LAB_PSEUDO_KEY; echo
python3 $L/scripts/data_obfuscation.py pseudonymize $L/data/customers.csv
```

Run it twice with the same key (stable pseudonyms → joins work) and once with another key (different
pseudonyms). Why not plain SHA-256 of the e-mail? Because anyone can hash a list of known e-mail addresses and
match them — a dictionary attack, just like unsalted password hashes in lab 01-03. The secret key prevents that.

**Task 4 — De-identification (open data).** `python3 $L/scripts/data_obfuscation.py deidentify
$L/data/customers.csv > open-data.csv`. Names, e-mails and card numbers are removed; birth date becomes an age
band, the postcode is truncated, the balance becomes a band. Check re-identification risk: is any combination of
(age_band, postcode3) unique in the file? With five rows every row is unique — explain why a real release needs
a minimum group size (k-anonymity) before publication.

**Task 5 — Signed release.**

```bash
bash $L/scripts/sign_release.sh ~/release-work open-data.csv
cd ~/release-work && echo "50-59,100**,>=500" >> release/open-data.csv && (cd release && sha256sum -c ../SHA256SUMS)
sed -i 's/^[0-9a-f]\{4\}/0000/' SHA256SUMS
openssl pkeyutl -verify -pubin -inkey release.pub -rawin -in SHA256SUMS -sigfile SHA256SUMS.sig
```

The first tamper (data) is caught by the hash; the second (an attacker also edits the checksum file) is caught
only by the signature. Publish the public-key fingerprint through a separate channel.

**Task 6 — Steganography.**

```bash
python3 $L/scripts/stego_lsb.py cover cover.bmp
python3 $L/scripts/stego_lsb.py hide cover.bmp out.bmp "$(cat $L/data/customers.csv)"
python3 $L/scripts/stego_lsb.py lsbstats cover.bmp; python3 $L/scripts/stego_lsb.py lsbstats out.bmp
python3 $L/scripts/stego_lsb.py reveal out.bmp | head -2
```

Both images have the same size and look identical; the first eighth of the stego image has a skewed LSB ratio
(ASCII text has many 0 bits). Discuss what a DLP system could detect (statistics, file anomalies) and why an
attacker would encrypt the payload first (the ratio then looks random again).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Masked output shows only the last 4 card digits and a masked e-mail | Task 1 |
| 2 | Tokenizing twice returns the same token; detokenize returns the original only with the vault | Task 2 |
| 3 | Same key → same pseudonyms; different key → different pseudonyms | Task 3 |
| 4 | Open-data extract has no direct identifiers; you identified the k-anonymity problem | Task 4 |
| 5 | Hash check fails on modified data; signature fails on a modified checksum file | Task 5 |
| 6 | Hidden text is revealed exactly; `lsbstats` shows the deviation | Task 6 |

## 10. Expected Output

Real output (Python 3.13, OpenSSL 3.0.13; tokens, pseudonyms and fingerprints are random):

```text
$ python3 data_obfuscation.py mask customers.csv
customer_id,name,email,card_number,birth_date
1001,Lena Ortiz,l***@example.com,************7899,****-**-12
1002,Sam Okafor,s***@example.com,************3210,****-**-02
1003,Mei Tanaka,m***@example.com,************5551,****-**-23
1004,Jonas Berg,j***@example.com,************0009,****-**-30
1005,Aisha Rahman,a***@example.com,************9424,****-**-15

$ python3 data_obfuscation.py tokenize customers.csv vault.db
customer_id,card_number,city,balance
1001,9557413112287899,Springfield,1520.40
1002,9418102656613210,Riverton,88.00
1003,9650679487965551,Lakeside,2210.75
1004,9865213524030009,Hillview,0.00
1005,9204074253849424,Bayport,410.10
$ python3 data_obfuscation.py tokenize customers.csv vault.db | sed -n 2p
1001,9557413112287899,Springfield,1520.40
$ python3 data_obfuscation.py detokenize 9557413112287899 vault.db
4000001234567899

$ python3 data_obfuscation.py pseudonymize customers.csv | head -3      # key 1
pseudonym,city,balance
f3332b9e1cf559fd,Springfield,1520.40
372a8d6cf0d51421,Riverton,88.00
$ python3 data_obfuscation.py pseudonymize customers.csv | sed -n 2p    # key 2
bb815dc587cf70c7,Springfield,1520.40

$ python3 data_obfuscation.py deidentify customers.csv
age_band,postcode3,balance_band
30-39,902**,>=500
50-59,100**,<500
20-29,303**,>=500
50-59,606**,0
30-39,941**,<500

$ bash sign_release.sh ~/release-work open-data.csv
== consumer side: verify signature, then hashes
Signature Verified Successfully
open-data.csv: OK
public key fingerprint (publish out of band): 51eb9810fa7bfe68a767d61aa535930c
$ (cd release && sha256sum -c ../SHA256SUMS)          # after appending a row
open-data.csv: FAILED
$ openssl pkeyutl -verify ...                         # after editing SHA256SUMS
Signature Verification Failure

$ python3 stego_lsb.py lsbstats cover.bmp
0.50 0.50 0.50 0.50 0.50 0.50 0.50 0.50
$ python3 stego_lsb.py hide cover.bmp out.bmp "$(cat customers.csv)"
hid 521 bytes in 4168 pixels (12.7% of the image)
$ python3 stego_lsb.py lsbstats out.bmp
0.44 0.50 0.50 0.50 0.50 0.50 0.50 0.50
$ python3 stego_lsb.py reveal out.bmp | head -2
customer_id,name,email,card_number,birth_date,postcode,city,balance
1001,Lena Ortiz,lena.ortiz@example.com,4000001234567899,1988-04-12,90210,Springfield,1520.40
$ ls -l cover.bmp out.bmp
98358 cover.bmp
98358 out.bmp
```

## 11. Troubleshooting Scenarios

| # | Inject | Symptom |
|---|---|---|
| F1 | Replace the HMAC in `pseudonymize` with `hashlib.sha256(email)` | A colleague "re-identifies" every customer from a list of e-mail addresses |
| F2 | Generate tokens as `sha256(card_number)[:16]` instead of random digits | Analytics team brute-forces card numbers (only ~10^9 candidates per BIN) |
| F3 | Publish `release.pub` next to the release on the same web server | An attacker who changes the files also replaces the key; verification "succeeds" |
| F4 | Keep `vault.db` on the analytics share | The analytics team can detokenize everything |

<details><summary>Answer key</summary>

| # | Root cause | Fix |
|---|---|---|
| F1 | Unkeyed hash of a guessable value is reversible by dictionary | Keyed hash (HMAC) with a protected key, or tokenization |
| F2 | Token derived from the secret; card numbers have little entropy (fixed BIN, Luhn digit) | Random tokens from a vault (or format-preserving encryption with a managed key) |
| F3 | Trust anchor delivered over the same channel as the data | Publish the fingerprint out of band, or sign with a certificate from a trusted CA |
| F4 | Vault (the reversal secret) stored with the consumers | Vault in the payment zone, detokenize as an authorised, logged service |

</details>

## 12. Final Solution

| Audience | Technique | Reversible by | Residual risk |
|---|---|---|---|
| Call centre | Masking (last 4) | Anyone with source access | Screen only; source still sensitive |
| Payment analytics | Random tokens + vault | Vault service only | Vault is a high-value target |
| Data science | HMAC-SHA256 pseudonyms | Nobody (one-way); linkable by key holder | Key compromise enables dictionary attacks |
| Open data | Generalisation + signed release | Not reversible; re-identification possible on small groups | Needs k-anonymity check |
| Exfiltration test | LSB steganography | Anyone who knows the scheme | Detection only statistical |

## 13. Lessons Learned

- Obfuscation reduces exposure; its strength depends on who holds the reversal secret (none, a key, a vault).
- Hashing guessable data without a key is not anonymisation.
- Hashes prove integrity only if the hash list itself is authentic — sign it.
- Steganography hides existence, not content; combine with encryption and expect statistical detection.

## 14. Cleanup and Reset

```bash
unset LAB_PSEUDO_KEY
rm -f vault.db analytics.csv open-data.csv cover.bmp out.bmp
shred -u ~/release-work/release.key 2>/dev/null; rm -rf ~/release-work
```

No system files were changed.
