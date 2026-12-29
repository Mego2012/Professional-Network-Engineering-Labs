# Lab 01-11 — Crypto Implementation Review: Finding and Fixing Eight Cryptographic Mistakes in an Invoice Portal

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-11-crypto-implementation-review` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation), WSL or macOS |
| Requirements | Python 3.10+ with the `cryptography` package; Bandit (free static analyser, `pip install bandit`) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.3 (1.3.c, 1.3.d, 1.3.e, 1.3.f, 1.3.g, 1.3.h) |
| Validation status | `attack_demo.py`, `crypto_tests.py v1/v2` and Bandit 1.9.4 were executed (Python 3.13, cryptography 50) while writing the lab; section 10 is real output. Hash values, tokens and seeds differ per run |

> Legal and ethics: the attack demonstrations run only against the lab's own deliberately vulnerable module and
> synthetic data. Do not test other people's systems.

## 1. Objective

- Review a real-looking crypto module and find eight flaws in **encryption** (mode, nonce, key handling),
  **hashing algorithms** (MD5/SHA-1), **salting**, **digital signature**/MAC verification, randomness and
  **obfuscation** posing as encryption (1.3.c, 1.3.d, 1.3.e, 1.3.g, 1.3.h).
- Demonstrate the impact of each flaw with a short, safe proof on lab data.
- Use a static-analysis **tool** (Bandit), learn what it misses, and write security regression tests (1.3.f).
- Re-implement the module with authenticated encryption, salted slow hashing, HMAC-SHA256 with constant-time
  comparison, a CSPRNG and externally supplied keys — and prove it with the same tests.

## 2. Scenario

The invoice portal stores customer IBANs, internal notes, API tokens for partners and user passwords, sends
password-reset links, and receives "invoice paid" webhooks from a payment partner. A partner's security
questionnaire asks for a crypto review before go-live. You receive `app/portal_crypto_v1.py`. The developer says:
"It's all encrypted with AES and hashed — we're fine."

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| REVIEW01 | Linux VM / WSL / macOS with Python 3 | Code review, demos, tests | Yes |

## 4. Topology

```mermaid
flowchart LR
    U["Users"] -- "login, reset link" --> P["Invoice portal<br/>portal_crypto_v1.py"]
    PP["Payment partner"] -- "webhook + signature" --> P
    P -- "IBAN, notes, API tokens" --> DB[("Portal DB")]
    R["Reviewer (you)<br/>Bandit + manual review + tests"] -. "review" .-> P
```

## 5. IP Addressing Table

Not applicable — code review lab on one workstation.

## 6. VLAN Table

Not applicable — code review lab on one workstation.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [app/portal_crypto_v1.py](app/portal_crypto_v1.py) | As-found module (deliberately vulnerable; linting disabled in the file) |
| [app/portal_crypto_v2.py](app/portal_crypto_v2.py) | Reference fix — open only after your own review |
| [scripts/attack_demo.py](scripts/attack_demo.py) | Five impact demonstrations against v1 |
| [scripts/crypto_tests.py](scripts/crypto_tests.py) | Eight security regression tests for v1 or v2 |

## 8. Implementation Steps

**Task 1 — Manual review first.** Read `app/portal_crypto_v1.py` and fill in a findings table *before* running any
tool: line, flaw, CIA property at risk, how an attacker would use it, fix. Use this checklist:

| Question | Look for |
|---|---|
| Where do keys come from? | Literals in code, keys shared across purposes |
| Which cipher mode and nonce/IV? | ECB; fixed or reused IV/nonce; no authentication (no GCM/Poly1305/HMAC) |
| How are passwords stored? | Fast hash (MD5/SHA-x) without salt and work factor |
| Is "encryption" really encryption? | Base64/hex/XOR without a key |
| How are tokens generated? | `random`, time seeds, short tokens |
| How are signatures/MACs verified? | Missing signature accepted, `==` instead of constant-time compare, `hash(secret + body)` |

**Task 2 — Run a tool.**

```bash
pip install bandit cryptography
bandit -q -f custom --msg-template "{relpath}:{line} {test_id} {severity} {msg}" app/portal_crypto_v1.py
```

Compare with your table: Bandit flags MD5, ECB, `random` and SHA-1 (4 issues). It does **not** see the hard-coded
keys used as keys, the fixed CTR nonce, Base64 "encryption", the fail-open webhook, the non-constant-time
comparison, or that `sha1(secret + body)` is not a proper MAC (length-extension). Tools support reviews; they do
not replace them.

**Task 3 — Prove the impact (lab data only).**

```bash
python3 scripts/attack_demo.py
```

| Demo | What it shows |
|---|---|
| 1 ECB | Two IBANs sharing a prefix produce identical first ciphertext blocks — patterns leak |
| 2 CTR nonce reuse | Knowing one plaintext reveals another note encrypted with the same key and nonce |
| 3 Unsalted MD5 | A tiny wordlist cracks the password instantly |
| 4 Time-seeded `random` | The reset token is predicted by trying the last few seconds as seeds |
| 5 Fail-open webhook | An unsigned "invoice paid" message is accepted |

**Task 4 — Write the tests before the fix.** Run `python3 scripts/crypto_tests.py v1` (1/8 pass). Add one test of
your own (for example: webhook with a wrong signature of the right length is rejected).

**Task 5 — Fix.** Write your own `portal_crypto_v2.py` meeting these requirements, then compare with the reference:

| Area | Requirement |
|---|---|
| Passwords | PBKDF2-HMAC-SHA256 ≥ 600 000 iterations (or Argon2id/bcrypt/scrypt), 16-byte random salt per password, constant-time compare |
| Field encryption | AES-256-GCM (AEAD), fresh 96-bit random nonce per message, context as associated data |
| Keys | Passed in from a KMS/secret store/environment; one key per purpose; rotation possible |
| API tokens | Encrypted (AEAD) or, if only verification is needed, stored as a keyed hash |
| Reset tokens | `secrets.token_urlsafe(32)` |
| Webhooks | HMAC-SHA256 over the body with a shared secret, `hmac.compare_digest`, reject missing signatures; ideally an asymmetric signature (Ed25519) so the partner cannot be impersonated by your own staff |

```bash
python3 scripts/crypto_tests.py v2
ruff check app/portal_crypto_v2.py && bandit -q app/portal_crypto_v2.py
```

**Task 6 — Migration plan.** Existing MD5 hashes cannot be "converted". Describe the rehash-on-next-login strategy
(wrap: `pbkdf2(md5(pw))` immediately, then replace with plain PBKDF2 at login), re-encryption of ECB/CTR data with
new keys, and rotation of the leaked hard-coded keys and webhook secret.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Your manual findings table lists all eight flaws with line numbers | Notes |
| 2 | You can name the four flaws Bandit found and the four it missed | Task 2 |
| 3 | All five demos reproduce on v1 | `attack_demo.py` |
| 4 | `crypto_tests.py v1` → 1/8; your v2 → 8/8 (plus your own test) | Section 10 |
| 5 | Migration plan covers passwords, stored ciphertexts, keys and partner secret rotation | Notes |

## 10. Expected Output

Real output (Python 3.13, cryptography 50, Bandit 1.9.4):

```text
$ bandit -q -f custom --msg-template "{relpath}:{line} {test_id} {severity} {msg}" app/portal_crypto_v1.py
app/portal_crypto_v1.py:18 B324 HIGH Use of weak MD5 hash for security. Consider usedforsecurity=False
app/portal_crypto_v1.py:27 B305 MEDIUM Use of insecure cipher mode cryptography.hazmat.primitives.ciphers.modes.ECB.
app/portal_crypto_v1.py:42 B311 LOW Standard pseudo-random generators are not suitable for security/cryptographic purposes.
app/portal_crypto_v1.py:48 B324 HIGH Use of weak SHA1 hash for security. Consider usedforsecurity=False

$ python3 scripts/attack_demo.py
1 ECB: block 1 of two different IBANs: b2c169ed16d51953 b2c169ed16d51953 -> identical
2 CTR nonce reuse: recovered second note -> Customer 1002 disputes invoice 118
3 unsalted MD5: stored ae2bbb7152dd... -> cracked: invoice2026
4 reset token 16773eb3 predicted from seed 1798584847 (time-based seed, 32-bit token)
5 webhook without signature accepted: True

$ python3 scripts/crypto_tests.py v1
FAIL  password hashes are salted (same password -> different hash)
PASS  password check still works
FAIL  no hard-coded keys or secrets in source
FAIL  same plaintext encrypts differently (no ECB / fixed nonce)
FAIL  ciphertext is authenticated and bound to its context
FAIL  API token not recoverable without a key
FAIL  reset tokens are long and unpredictable
FAIL  unsigned webhooks are rejected

1/8 passed

$ python3 scripts/crypto_tests.py v2
PASS  password hashes are salted (same password -> different hash)
PASS  password check still works
PASS  no hard-coded keys or secrets in source
PASS  same plaintext encrypts differently (no ECB / fixed nonce)
PASS  ciphertext is authenticated and bound to its context
PASS  API token not recoverable without a key
PASS  reset tokens are long and unpredictable
PASS  unsigned webhooks are rejected

8/8 passed
```

## 11. Troubleshooting Scenarios

The eight planted flaws are the troubleshooting scenarios. Diagnose them yourself before opening the key.

| # | Function in v1 | Symptom / risk reported |
|---|---|---|
| F1 | module constants | Keys visible to everyone with repository access |
| F2 | `hash_password` | Breached hash table cracked in minutes |
| F3 | `encrypt_iban` | Customers with the same bank have similar ciphertexts |
| F4 | `encrypt_note` | One known note exposes all notes |
| F5 | `protect_api_token` | DB dump reveals partner tokens |
| F6 | `reset_token` | Account takeover by predicting reset links |
| F7 | `verify_webhook` (missing signature) | Fake "paid" status for unpaid invoices |
| F8 | `verify_webhook` (construction/compare) | Forgery by length extension; timing side channel |

<details><summary>Answer key</summary>

| # | Flaw | Category | Fix |
|---|---|---|---|
| F1 | Hard-coded 128-bit key reused for every purpose; webhook secret in code | Key management | Keys from KMS/secret store, one per purpose, rotate the leaked ones |
| F2 | Unsalted MD5 (fast, broken) | Hashing, salting | Salted PBKDF2/Argon2id with work factor |
| F3 | AES-ECB: equal plaintext blocks → equal ciphertext blocks; no integrity | Encryption mode | AES-GCM with random nonce |
| F4 | AES-CTR with a fixed all-zero nonce: keystream reuse (XOR of plaintexts) | Nonce reuse | Unique nonce per message, AEAD |
| F5 | Base64 is encoding, not encryption | Obfuscation | AEAD encryption or keyed hash |
| F6 | `random` seeded with the time, 32-bit output | Weak randomness | `secrets` module, ≥ 128 bits |
| F7 | Missing signature → accepted (fail open) | Signature verification | Reject unsigned requests |
| F8 | `sha1(secret‖body)` is length-extendable; `==` leaks timing | MAC construction | HMAC-SHA256 + `hmac.compare_digest`, or Ed25519 signatures |

</details>

## 12. Final Solution

[app/portal_crypto_v2.py](app/portal_crypto_v2.py) passes all regression tests; Bandit and Ruff report nothing; the
findings table, the attack evidence and the migration plan (rehash-on-login, re-encryption, key and secret
rotation) form the review report for the partner.

## 13. Lessons Learned

- "We use AES" says nothing: mode, nonce, key management and authentication decide security.
- Hashing passwords needs salt and cost; hashing guessable data needs a key.
- Verification code must fail closed and compare in constant time.
- Static analysers catch API misuse patterns, not design flaws — combine tools, manual review and tests.

## 14. Cleanup and Reset

```bash
pip uninstall -y bandit          # optional
rm -rf app/__pycache__ scripts/__pycache__
```

If you edited `portal_crypto_v1.py` during the exercise, restore it with `git checkout -- app/portal_crypto_v1.py`.
