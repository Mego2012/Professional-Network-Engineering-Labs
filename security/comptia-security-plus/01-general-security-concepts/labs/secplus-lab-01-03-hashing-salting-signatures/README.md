# Lab 01-03 — Cryptographic Primitives: Hashing Algorithms, Salting, Symmetric vs Asymmetric, Digital Signatures and Obfuscation

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-03-hashing-salting-signatures` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation), WSL or macOS |
| Requirements | OpenSSL 3.0+, coreutils, Python 3.10+ (all free) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.3 (1.3.c, 1.3.d, 1.3.e, 1.3.f, 1.3.g, 1.3.h) |
| Validation status | `crypto_primitives.sh` (OpenSSL 3.0.13) and `salted_hashes.py` (Python 3.13) were executed while writing the lab; the output in section 10 is real. Timings and random values differ per run |

## 1. Objective

- Compare **hashing algorithms** (MD5, SHA-1, SHA-2, SHA-3, BLAKE2) by digest length and status, and observe the
  avalanche effect (1.3.h).
- Show why passwords need **salting** and key stretching, and what salting does **not** fix (1.3.e).
- Encrypt with a **symmetric** algorithm, then with **asymmetric** hybrid encryption, and explain key distribution
  and **key length** differences (1.3.c).
- Create and verify a **digital signature** and prove that it detects tampering and binds the signer (1.3.d).
- Demonstrate that **obfuscation** (Base64, ROT13) hides data from casual view but gives no confidentiality (1.3.g).
- Use OpenSSL, `sha256sum` and Python `hashlib` as everyday crypto **tools** (1.3.f).

## 2. Scenario

The finance team e-mails invoices as attachments. An auditor asks three questions: *Can you prove an invoice was
not altered?* (hash), *Can you prove who issued it?* (signature), *Can someone on the network read it?*
(encryption). A developer also proposes "encrypting" stored passwords with Base64 and storing invoice-portal
passwords as plain SHA-256. You prepare a short demonstration for each answer.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| CRYPTO01 | Ubuntu 24.04 VM or any host with OpenSSL 3 and Python 3 | Runs every step | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["Alice (finance)<br/>alice-sign.key"] -- "invoice.txt + invoice.sig" --> B["Bob (customer)<br/>alice-sign.pub, bob.key"]
    A -- "invoice.hyb + session.key.wrapped<br/>(encrypted to bob.pub)" --> B
    M["Attacker on the path"] -. "modifies 1,250 -> 9,250" .-> B
```

## 5. IP Addressing Table

Not applicable — single-host lab; the "network" is the file system.

## 6. VLAN Table

Not applicable — single-host lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/crypto_primitives.sh](scripts/crypto_primitives.sh) | Hashes, avalanche, symmetric, hybrid, signature and obfuscation steps |
| [scripts/salted_hashes.py](scripts/salted_hashes.py) | Unsalted vs salted PBKDF2 hashes, dictionary attack, interactive hashing with `getpass` |
| [data/wordlist-lab.txt](data/wordlist-lab.txt) | Twelve synthetic weak passwords for the dictionary attack |

## 8. Implementation Steps

**Task 1 — Prepare.** Read both scripts first. Set the symmetric passphrase in the environment (it is not echoed
and never written in the script):

```bash
read -rsp 'Lab passphrase: ' LAB_PASSPHRASE; export LAB_PASSPHRASE; echo
bash scripts/crypto_primitives.sh ~/crypto-work
```

**Task 2 — Hashing algorithms (step 1–2 of the script).** Fill this table from the output and your notes:

| Algorithm | Digest bits | Status for integrity/signatures |
|---|---|---|
| MD5 | 128 | Broken (practical collisions) — only for non-security checksums |
| SHA-1 | 160 | Deprecated (collisions demonstrated) |
| SHA-256 / SHA-512 | 256 / 512 | Current (SHA-2 family) |
| SHA3-256 | 256 | Current; different internal design (Keccak sponge) |
| BLAKE2b | 512 | Current, fast; common in software tools |

One changed character flipped about half the bits of the SHA-256 digest (avalanche). Also run
`sha256sum ~/crypto-work/invoice*.txt` — this is how download pages publish file checksums.

**Task 3 — Symmetric encryption (step 3).** `openssl enc -aes-256-cbc -pbkdf2 -iter 600000 -salt` turns the
passphrase into a 256-bit key with a random 8-byte salt (visible as `Salted__` in the file header). The same key
encrypts and decrypts: fast, but both sides must already share the key securely. A wrong passphrase gives
`bad decrypt`. Note that CBC gives confidentiality only; authenticated modes (AES-GCM, ChaCha20-Poly1305) also
detect modification — tools such as `age` (lab 01-07) use them.

**Task 4 — Hybrid encryption (step 4).** A random 256-bit session key encrypts the invoice; Bob's **public** RSA
key wraps only the session key (384 bytes for RSA-3072). This is how TLS, S/MIME and PGP work: asymmetric
crypto solves key distribution, symmetric crypto moves the data.

**Task 5 — Digital signature (step 5).** Alice signs with her **private** Ed25519 key; anyone verifies with her
public key. The tampered invoice fails verification. Explain in two sentences how this gives **integrity**,
**authentication of origin** and **non-repudiation**, and why a shared signing key would destroy non-repudiation.

**Task 6 — Obfuscation (step 6).** Base64 and ROT13 are reversed by anyone without a key. Write a one-paragraph
answer to the developer who wanted to "encrypt" passwords with Base64. Obfuscation is still legitimate for
*reducing exposure* (masking, code minification, steganography) — see lab 01-09.

**Task 7 — Salting and stretching.**

```bash
python3 scripts/salted_hashes.py demo
python3 scripts/salted_hashes.py crack data/wordlist-lab.txt
python3 scripts/salted_hashes.py hash        # type any lab password; output is a storable PBKDF2 record
```

Observe: unsalted, bob and carol have the **same** hash (one guess cracks both, and a precomputed/rainbow table
cracks everything at once). Salted, every user needs a separate attack and identical passwords are not visible.
But `letmein` is still found — salting does not make weak passwords strong; length/complexity rules and MFA do.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Table of six algorithms with correct digest sizes and status | Task 2 notes |
| 2 | `invoice.enc` decrypts with the right passphrase, fails with a wrong one | Step 3 output |
| 3 | Hybrid decryption recovers the invoice; you can explain why the wrapped key is 384 bytes | Step 4 output |
| 4 | Signature verifies on `invoice.txt` and fails on `invoice-tampered.txt` | Step 5 output |
| 5 | Unsalted table shows identical hashes for bob and carol; salted table does not | `salted_hashes.py demo` |
| 6 | You can state the cost factor between SHA-256 and PBKDF2 on your machine | `demo` last line |

## 10. Expected Output

Real output (`crypto_primitives.sh`, OpenSSL 3.0.13):

```text
=== 1. Hashing algorithms: fixed-length digest, any input size ===
md5          128 bits  e8cb8136fbdcbbaacc958ac73f81691d...
sha1         160 bits  ba5d542d73c5a6ca1f2f6df8d48c5f7273cb4129...
sha256       256 bits  1fdb6eb43ce45b47746880edbfd17a548dd7623d...
sha512       512 bits  9d44d61552185fd6a6bec62f52486ced4a83423e...
sha3-256     256 bits  e6bdab709e6fd200c4148cc987fadaf31e3f1180...
blake2b512   512 bits  c92a00ec10952bdcf100e9a104d9cc4880995bb3...

=== 2. Avalanche effect: one character changed ===
original  1fdb6eb43ce45b47746880edbfd17a548dd7623db6422d7629d75523c3f1185b
tampered  1741282fb748114d423cc8f2f7daa0ef19e19902ff59fa4937fcd12bd9fdab5a
bits that differ: 117 of 256

=== 3. Symmetric encryption: one shared key (AES-256-CBC, key derived with PBKDF2 + random salt) ===
 S a l t e d _ _ 253 K 333 271 D 370 247 251
Invoice 2026-118: pay 1,250.00 to account LAB-0001
bad decrypt

=== 4. Asymmetric + symmetric = hybrid: random AES key wrapped with the recipient's public key ===
Invoice 2026-118: pay 1,250.00 to account LAB-0001
wrapped key: 384 bytes (RSA-3072 output), payload: 80 bytes

=== 5. Digital signature: hash signed with the sender's PRIVATE key, verified with the PUBLIC key ===
signature: 64 bytes
Signature Verified Successfully
Signature Verification Failure

=== 6. Obfuscation is not encryption: no key needed to reverse it ===
base64: SW52b2ljZSAyMDI2LTExODogcGF5IDEsMjUwLjAwIHRv...
Invoice 2026-118: pay 1,250.00 to account LAB-0001
rot13 : Vaibvpr 2026-118: cnl 1,250.00 gb nppbhag YNO-0001
Invoice 2026-118: pay 1,250.00 to account LAB-0001
```

Real output (`salted_hashes.py`, Python 3.13):

```text
Unsalted SHA-256 (identical passwords -> identical hashes):
  alice  a5c95e887dbf1c0a49fd01bced847d64...
  bob    1c8bfe8f801d79745c4631d09fff36c8...
  carol  1c8bfe8f801d79745c4631d09fff36c8...
  dave   48486e1514e842346ff405b1e45f4405...

PBKDF2-SHA256, 16-byte salt, 600000 iterations:
  alice  salt=348520b7d96a... hash=34a5f57b72a7ab78bd81c1a95fd2c334...
  bob    salt=ef225fd32edc... hash=47b532f2665a157fcf64f9dc12cf3a61...
  carol  salt=941110730395... hash=43752eeddd39f6e4be41ec6bfd5bbc18...
  dave   salt=181f6d0eeffc... hash=9df51c064f5192c4b7fbb81c8ca2e3d8...

Cost per guess: SHA-256 0.41 us, PBKDF2 99 ms -> 244,075x slower
Precomputed table: 12 hashes
  unsalted alice  -> Summer2026!
  unsalted bob    -> letmein
  unsalted carol  -> letmein
  unsalted dave   -> not found
  salted   alice  -> Summer2026!
  salted   bob    -> letmein
  salted   carol  -> letmein
  salted   dave   -> not found
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Decrypt `invoice.enc` without `-pbkdf2 -iter 600000` | `bad decrypt` although the passphrase is right | Compare encrypt and decrypt options | Key-derivation parameters must match on both sides; store them with the ciphertext (as `age`/GPG do) |
| T2 | Verify with `bob.pub` instead of `alice-sign.pub` | Verification failure on an untampered file | `openssl pkey -pubin -in <key> -noout -text` | Wrong public key — the verifier must obtain the signer's key from a trusted source (certificate, fingerprint) |
| T3 | Use `-rawin` on sign but not on verify | Verification failure | Re-run with identical options | Ed25519 signs the raw message; options must match |
| T4 | Store the same salt for every user | `demo` shows identical hashes again for bob and carol | Compare salt columns | A salt must be unique (random) per password, not a global value |

## 12. Final Solution

The scripts in `scripts/` are the reference solution. A complete submission contains the algorithm table, the
four verification outputs, the answer to the Base64 proposal, and a short recommendation: *sign invoices (Ed25519
or RSA-PSS with a certificate), send them over TLS or encrypt them to the customer's public key, and store portal
passwords with a salted, slow KDF (PBKDF2 with a high iteration count, bcrypt, scrypt or Argon2id).*

## 13. Lessons Learned

- Hashing gives integrity, not confidentiality; MD5 and SHA-1 must not be used for signatures or certificates.
- Symmetric crypto is fast but needs a shared key; asymmetric crypto solves distribution; real protocols combine both.
- A signature binds data to a private key — non-repudiation is only as strong as the protection of that key.
- Salting stops precomputation and hides reused passwords; stretching slows each guess; neither fixes `letmein`.
- Encoding and obfuscation are not encryption.

## 14. Cleanup and Reset

```bash
unset LAB_PASSPHRASE
shred -u ~/crypto-work/*.key 2>/dev/null; rm -rf ~/crypto-work
```

Nothing was installed and no system file was changed.
