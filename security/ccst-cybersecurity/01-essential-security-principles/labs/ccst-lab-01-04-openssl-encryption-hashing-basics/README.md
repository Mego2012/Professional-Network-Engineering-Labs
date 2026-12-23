# Lab 01-04 — Encryption and Hashing with OpenSSL

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-04-openssl-encryption-hashing-basics` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 1 Fundamentals — every basic cryptographic operation once, by hand |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | VirtualBox, Hyper-V, KVM, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu 24.04 with OpenSSL 3.x, netcat and tshark — all free |
| Exam mapping | CCST Cybersecurity 100-160 — 1.4 |
| Validation status | Static review — the script `scripts/crypto-basics.sh` was run by the author with OpenSSL 3.0.13 on Linux (outside a hypervisor); the two-VM TLS capture steps were not executed |

## 1. Objective

- Use **hashing** (SHA-256, MD5) to prove integrity and detect tampering.
- Encrypt and decrypt with **symmetric encryption** (AES-256) and explain why the key is derived with PBKDF2.
- Create **asymmetric** key pairs (RSA 3072, ECC P-256), encrypt to a public key and decrypt with the private key.
- **Sign** and **verify** a file and explain integrity, authenticity and non-repudiation.
- Create and read a **certificate** (subject, issuer, SAN, validity) and explain why a self-signed certificate is not
  trusted by default (the reason **PKI** exists).
- Compare **data in transit** with and without encryption in a packet capture; name the **protocol** used.

## 2. Scenario

The finance team emails invoices as plain files and asks: "How do we know an invoice was not changed? How do we send
one that only the bank can read? Why does the browser complain about our test server?" You will answer each
question with a short demonstration on two lab VMs and a one-page explanation for non-technical staff.

> **Legal and ethics:** all keys, files and captures are created in your lab. Capture traffic only on networks you
> own. Never put real private keys or real customer files into a lab.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| WS1 | Learner workstation, TLS client, capture point | Ubuntu Desktop 24.04 (`openssl`, `tshark`) | 1 |
| SRV1 | Test server for cleartext and TLS listeners | Ubuntu Server 24.04 (`openssl`, `netcat-openbsd`) | 1 |
| LAB-NET | Isolated segment | VirtualBox internal network | 1 |

## 4. Topology

```mermaid
flowchart LR
    WS1["WS1<br/>eth0 10.10.20.21/24<br/>openssl s_client, tshark"] -- port1 --- N["LAB-NET<br/>10.10.20.0/24"]
    N -- port2 --- SRV1["SRV1<br/>eth0 10.10.20.10/24<br/>nc :5000 (cleartext)<br/>openssl s_server :4433 (TLS)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| WS1 | eth0 | 10.10.20.21/24 | Client and capture |
| SRV1 | eth0 | 10.10.20.10/24 | `srv1.lab.example.com` (add to `/etc/hosts` on WS1) |

## 6. VLAN Table

Not applicable — single isolated segment.

## 7. Configuration Files

- [scripts/crypto-basics.sh](scripts/crypto-basics.sh) — runs Tasks 1–6 end to end in a working directory and
  prints each result. Read it before running it; each block matches a task below.

## 8. Implementation Steps

Run the commands by hand first; use the script afterwards to check your results.

### Task 1 — Hashing and integrity

```bash
mkdir -p ~/crypto-lab && cd ~/crypto-lab
printf 'Invoice 1001: pay EUR 1,000 to account A\n' > invoice.txt
cp invoice.txt invoice-tampered.txt && sed -i 's/1,000/9,000/' invoice-tampered.txt
sha256sum invoice.txt invoice-tampered.txt
md5sum invoice.txt
sha256sum invoice.txt > SHA256SUMS && sha256sum -c SHA256SUMS
```

Write down: digest length (64 hex = 256 bits; MD5 32 hex = 128 bits) and how much of the digest changed after
changing one character (avalanche effect).

### Task 2 — Symmetric encryption (AES-256)

```bash
openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -in invoice.txt -out invoice.enc   # prompts for a passphrase
xxd invoice.enc | head -2
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in invoice.enc -out invoice.dec
cmp invoice.txt invoice.dec && echo identical
base64 invoice.txt; base64 invoice.txt | base64 -d       # encoding is NOT encryption
```

Explain: one key encrypts and decrypts; PBKDF2 with many iterations turns a human passphrase into a 256-bit key
and slows down guessing; the salt makes the same passphrase produce a different key each time. (For authenticated
encryption in real protocols AES-GCM is preferred; the `openssl enc` command does not support GCM.)

### Task 3 — Asymmetric key pairs

```bash
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out bob-rsa.key
openssl pkey -in bob-rsa.key -pubout -out bob-rsa.pub
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out alice-ec.key
openssl pkey -in alice-ec.key -pubout -out alice-ec.pub
chmod 600 *.key; ls -l *.key *.pub
```

Compare file sizes: ECC P-256 gives similar strength to RSA 3072 with far smaller keys.

### Task 4 — Encrypt to a public key

```bash
printf 'AES session key placeholder 0123456789abcdef\n' > session-key.txt
openssl pkeyutl -encrypt -pubin -inkey bob-rsa.pub -pkeyopt rsa_padding_mode:oaep -in session-key.txt -out session-key.rsa
openssl pkeyutl -decrypt -inkey bob-rsa.key -pkeyopt rsa_padding_mode:oaep -in session-key.rsa
```

This is the idea behind hybrid encryption: RSA (slow) protects a small session key; AES (fast) protects the data.

### Task 5 — Digital signature

```bash
openssl dgst -sha256 -sign alice-ec.key -out invoice.sig invoice.txt
openssl dgst -sha256 -verify alice-ec.pub -signature invoice.sig invoice.txt
openssl dgst -sha256 -verify alice-ec.pub -signature invoice.sig invoice-tampered.txt
```

### Task 6 — Self-signed certificate

```bash
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 30 \
  -keyout srv1.key -out srv1.crt -subj "/CN=srv1.lab.example.com/O=Lab Example" \
  -addext "subjectAltName=DNS:srv1.lab.example.com,IP:10.10.20.10"
openssl x509 -in srv1.crt -noout -text | less
```

Find: Subject, Issuer (identical → self-signed), Validity, Public-Key size, Signature Algorithm, SAN. Copy `srv1.crt`
and `srv1.key` to SRV1 (`scp`).

### Task 7 — Data in transit: cleartext versus TLS

1. On WS1 start a capture: `sudo tshark -i eth0 -f "host 10.10.20.10" -w transit.pcapng`.
2. Cleartext: on SRV1 `nc -l 5000`; on WS1 `printf 'card=4111-LAB-ONLY\n' | nc -N 10.10.20.10 5000`.
3. TLS: on SRV1 `openssl s_server -accept 4433 -cert srv1.crt -key srv1.key -tls1_3`; on WS1
   `printf 'card=4111-LAB-ONLY\n' | openssl s_client -connect 10.10.20.10:4433 -servername srv1.lab.example.com -quiet`.
4. Stop the capture and search for the secret: `tshark -r transit.pcapng -Y 'frame contains "card="'`.

Then trust the certificate explicitly and verify again:
`openssl s_client -connect 10.10.20.10:4433 -CAfile srv1.crt -verify_return_error </dev/null`.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Integrity | `sha256sum -c SHA256SUMS` | `invoice.txt: OK`; tampered file has a different digest |
| Symmetric round trip | `cmp invoice.txt invoice.dec` | Same key decrypts what it encrypted |
| Public-key encryption | `pkeyutl -decrypt` output | Only the private key recovers the session key |
| Signature | `openssl dgst -verify` | `Verified OK` for the original, `Verification failure` for the tampered file |
| Certificate | `openssl x509 -noout -subject -issuer -ext subjectAltName` | Subject = issuer (self-signed); SAN lists the name and IP |
| Transit | `tshark -r transit.pcapng -Y 'frame contains "card="'` | Only the port-5000 (cleartext) frame matches; TLS payload is unreadable |
| Trust | `s_client … -CAfile srv1.crt` | `Verify return code: 0 (ok)` only when the certificate is explicitly trusted |

## 10. Expected Output

From the author's run of `scripts/crypto-basics.sh` (OpenSSL 3.0.13; digests of the fixed sample text are
reproducible, dates and key material are not):

```text
== 1. Hashing (integrity)
64b338b97083609f021d3ee5ee8c1c4e9e45a8d6301017d2ce41e946233a0a18  invoice.txt
e689a3306da772d7c6fe28df0ea5fb13ee63178c8e10b256cb71d51a9abf5933  invoice-tampered.txt
e478dc03affabf8c4be9cd31f705f790  invoice.txt
invoice.txt: OK
== 2. Symmetric encryption (AES-256, key derived from the passphrase with PBKDF2)
0000000   S   a   l   t   e   d   _   _   ! 274 263 214 215   ? 313 265
decrypted copy is identical
== 5. Alice SIGNS with her PRIVATE key; anyone verifies with her PUBLIC key (integrity, authenticity, non-repudiation)
Verified OK
Verification failure
tampered file: signature check failed (expected)
== 6. Self-signed certificate for srv1.lab.example.com
subject=CN = srv1.lab.example.com, O = Lab Example
issuer=CN = srv1.lab.example.com, O = Lab Example
X509v3 Subject Alternative Name:
    DNS:srv1.lab.example.com, IP Address:10.10.20.10
```

Representative `s_client` result without `-CAfile`:

```text
Verify return code: 18 (self-signed certificate)
```

## 11. Troubleshooting Scenarios

**Fault 1 — "bad decrypt".** Break it: decrypt with a different passphrase or without `-pbkdf2 -iter 200000`.
Root cause: a different key is derived. Fix: identical algorithm, KDF options and passphrase on both sides. Lesson:
symmetric encryption is only as available as the key — lose it and the data is gone.

**Fault 2 — Signature fails on an unchanged file.** Break it: verify with `bob-rsa.pub`. Root cause: wrong public
key. Fix: use the signer's public key. Lesson: knowing *whose* key is genuine is the trust problem PKI solves.

**Fault 3 — Browser/`s_client` name mismatch.** Break it: connect to `10.10.20.10` with a certificate whose SAN has
only the DNS name. Diagnose: `openssl x509 -noout -ext subjectAltName`. Fix: include every name/IP clients use in
the SAN.

## 12. Final Solution

All artefacts are produced by [scripts/crypto-basics.sh](scripts/crypto-basics.sh) plus the TLS capture in Task 7.
The answers for the finance team: integrity → compare SHA-256 digests or, better, verify a digital signature;
confidentiality to the bank → encrypt with the bank's public key (in practice a hybrid scheme or TLS); browser
warning → the test certificate is self-signed, so no trusted CA vouches for it.

## 13. Lessons Learned

- Hashing is one-way and gives integrity; encryption is two-way and gives confidentiality; signatures add
  authenticity and non-repudiation.
- Symmetric = one shared key, fast; asymmetric = key pair, slow, solves key exchange and signatures.
- A certificate binds a public key to a name; trust comes from the CA that signed it.
- Cleartext protocols expose data in transit; TLS makes the same payload unreadable.

## 14. Cleanup and Reset

- `rm -rf ~/crypto-lab transit.pcapng` on WS1 and remove `srv1.key`/`srv1.crt` from SRV1 (`shred -u srv1.key`).
- Stop `nc` and `openssl s_server` with Ctrl+C.
- Remove the `/etc/hosts` entry if you added one, or revert both VMs to their snapshots.
