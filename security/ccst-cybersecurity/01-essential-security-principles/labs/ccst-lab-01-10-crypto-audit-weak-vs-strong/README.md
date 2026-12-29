# Lab 01-10 — Cryptography Audit: Weak vs Strong Algorithms and Protocols

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-10-crypto-audit-weak-vs-strong` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 3 Advanced — audit a legacy server, measure weakness, remediate and prove it |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu Server 24.04 (TARGET1: nginx, openssh-server), Kali Linux (AUDITOR: nmap, testssl.sh, hashcat, tshark, python3) — all free |
| Exam mapping | CCST Cybersecurity 100-160 — 1.4, 1.1 |
| Validation status | Static review for the VM build. **Executed here:** `tls-probe.sh` against local `openssl s_server` instances configured like the weak and the modern nginx profiles (OpenSSL 3.0.13), and `hash_cost_compare.py` (Python 3.13). nmap, testssl.sh, hashcat and nginx steps not executed |

> **Legal and ethics:** cipher scans and password cracking are done **only** against TARGET1, which you built, and
> against hashes **you created** from a synthetic wordlist. Scanning or cracking anything you do not own or have
> written permission to test is illegal; possession of other people's password hashes is itself a serious incident.

## 1. Objective

- Audit the encryption of every network service on a server: protocol versions, key exchange, cipher mode, MAC,
  certificate key size and signature hash — with `nmap --script ssl-enum-ciphers`, `testssl.sh` and plain
  `openssl s_client`.
- Classify algorithms as **strong** or **weak** and explain *why* (key length, broken hash, no forward secrecy,
  deprecated protocol, cleartext protocol).
- Measure why **password-storage** algorithms matter: fast unsalted hashes (MD5, SHA-256) vs salted slow KDFs
  (sha512crypt/yescrypt, PBKDF2, scrypt) with `hashcat` and a timing script.
- Verify which **protocols actually encrypt** traffic (HTTP vs HTTPS, Telnet vs SSH, cleartext admin ports) with a
  packet capture.
- Remediate, re-scan, and write a findings report with before/after evidence and a risk rating (1.1).

## 2. Scenario

TARGET1 is a "legacy" internal web portal inherited from an acquisition. An insurer's questionnaire asks: "Do all your
services use strong encryption? How are passwords stored?" Nobody knows. You perform a cryptography audit: inventory
the services, test the algorithms, test the password-storage scheme of the portal's (synthetic) user table, fix what
you can, and report what remains with a risk rating.

## 3. Required Devices

| Device | Role | Image / packages | vCPU / RAM | Qty |
|---|---|---|---|---|
| TARGET1 | Legacy server to audit | Ubuntu Server 24.04 LTS, `nginx`, `openssh-server` | 1 / 1 GB | 1 |
| AUDITOR | Audit workstation | Kali Linux (`nmap`, `testssl.sh`, `hashcat`, `tshark`, `python3`) | 2 / 4 GB | 1 |
| LAB-NET | Isolated network | VirtualBox internal network `labnet` | — | 1 |

hashcat runs on CPU through OpenCL (Kali's `pocl` package) when there is no GPU; it is slower but enough for this
lab. If you completed Lab 01-07, reuse its issuing CA to sign TARGET1's new certificate.

## 4. Topology

```mermaid
flowchart LR
    AUD["AUDITOR (Kali)<br/>eth0 10.10.20.21/24<br/>nmap, testssl.sh, hashcat, tshark"] --- N(("LAB-NET<br/>10.10.20.0/24"))
    T["TARGET1 legacy portal<br/>eth0 10.10.20.10/24<br/>443 TLS, 8080 HTTP, 22 SSH"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS name (AUDITOR `/etc/hosts`) |
|---|---|---|---|
| TARGET1 | eth0 | 10.10.20.10/24 | `legacy.lab.example.com` |
| AUDITOR | eth0 | 10.10.20.21/24 | — |

## 6. VLAN Table

Not applicable — single isolated segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/nginx-legacy-weak.conf](configs/nginx-legacy-weak.conf) | Weak "before" TLS profile + cleartext admin port 8080 |
| [configs/nginx-modern.conf](configs/nginx-modern.conf) | Remediated TLS profile |
| [configs/sshd-crypto-legacy.conf](configs/sshd-crypto-legacy.conf) / [configs/sshd-crypto-modern.conf](configs/sshd-crypto-modern.conf) | SSH algorithms before / after |
| [scripts/tls-probe.sh](scripts/tls-probe.sh) | Protocol/cipher-family/certificate probe with `openssl s_client` only |
| [scripts/hash_cost_compare.py](scripts/hash_cost_compare.py) | Dictionary attack timing against five password-storage schemes (synthetic data) |
| [configs/crypto-audit-report-template.csv](configs/crypto-audit-report-template.csv) | Findings register with expected findings C-01 … C-06 |

## 8. Implementation Steps

### Task 1 — Build the legacy target (TARGET1)

```bash
sudo apt install -y nginx
sudo install -d -m 700 /etc/ssl/lab/private
sudo openssl req -x509 -sha1 -newkey rsa:1024 -nodes -days 365 -subj "/CN=legacy.lab.example.com" \
  -keyout /etc/ssl/lab/private/legacy-weak.key -out /etc/ssl/lab/legacy-weak.crt
sudo cp nginx-legacy-weak.conf /etc/nginx/sites-available/legacy
sudo ln -s /etc/nginx/sites-available/legacy /etc/nginx/sites-enabled/ && sudo nginx -t && sudo systemctl reload nginx
sudo cp sshd-crypto-legacy.conf /etc/ssh/sshd_config.d/50-legacy.conf && sudo sshd -t && sudo systemctl reload ssh
```

Snapshot TARGET1 as `legacy`.

### Task 2 — Service and protocol inventory (AUDITOR)

```bash
sudo nmap -sV -p- 10.10.20.10 -oN inventory.txt
```

Classify each open port: **encrypting** (443 TLS, 22 SSH) or **cleartext** (8080 HTTP). Prove it on the wire:
`sudo tshark -i eth0 -f "host 10.10.20.10" -Y "http.request or tls.handshake.type==1 or ssh.protocol"` while you
`curl -u labuser:anything http://legacy.lab.example.com:8080/` — the `Authorization: Basic` header is visible and
`echo <value> | base64 -d` reveals the credentials. Base64 is encoding, not encryption.

### Task 3 — TLS audit with three tools

```bash
nmap --script ssl-enum-ciphers -p 443 10.10.20.10
testssl.sh --protocols --cipher-per-proto --server-defaults https://legacy.lab.example.com/
./tls-probe.sh 10.10.20.10 443 legacy.lab.example.com
```

For each finding write *what* (e.g. "TLS 1.0 accepted"), *why it is weak*, and *what attack it enables*. Use the
table in section 13 to check yourself. nmap's grades (A–F) and testssl.sh's ratings are hints, not the answer:
you must be able to explain each one.

### Task 4 — SSH algorithm audit

```bash
nmap --script ssh2-enum-algos -p 22 10.10.20.10
ssh -Q cipher; ssh -Q mac; ssh -Q kex             # what YOUR client supports
ssh -v -o Ciphers=aes128-cbc -o MACs=hmac-sha1 user@10.10.20.10 2>&1 | grep -E "kex: |cipher:"
```

The legacy server agrees to CBC ciphers, `hmac-sha1` and SHA-1 `ssh-rsa` signatures.

### Task 5 — Password storage: fast hashes vs slow KDFs

1. On AUDITOR run `python3 hash_cost_compare.py`. Read the guesses-per-second column: the slow, salted KDFs are
   orders of magnitude slower per guess — that is the point. Note the warning that unsalted hashes reveal that two
   users share a password.
2. Reproduce with hashcat on hashes **you** create from a synthetic wordlist:

```bash
printf '%s\n' summer2026 welcome123 dragon! company2025 > words.txt      # the attacker's wordlist
printf '%s' welcome123 | md5sum | cut -d' ' -f1 > md5.txt                  # how the legacy portal stores it
printf 'dragon!\n' | openssl passwd -1 -stdin > md5crypt.txt               # salted MD5-crypt
printf 'company2025\n' | openssl passwd -6 -stdin > sha512crypt.txt        # salted SHA-512-crypt, 5000 rounds
hashcat -b -m 0 ; hashcat -b -m 1800                                       # benchmark: hashes per second
hashcat -m 0    -a 0 md5.txt words.txt
hashcat -m 500  -a 0 md5crypt.txt words.txt
hashcat -m 1800 -a 0 sha512crypt.txt words.txt
hashcat -m 0 md5.txt --show
```

Compare the benchmark speeds of `-m 0` and `-m 1800`. Then look at TARGET1's own `/etc/shadow` prefix
(`sudo awk -F: '$2 ~ /^\$/ {print $1, substr($2,1,3)}' /etc/shadow`): `$y$` = yescrypt, Ubuntu's default.

### Task 6 — Remediate

1. Issue a new ECDSA P-256 certificate for `legacy.lab.example.com` from the Lab 01-07 issuing CA (or a new
   self-signed P-256/SHA-256 certificate if you skipped 01-07), install it as `legacy-chain.crt` / `legacy.key`.
2. Replace the site with [configs/nginx-modern.conf](configs/nginx-modern.conf) (8080 disappears, 80 redirects).
3. Replace `50-legacy.conf` with [configs/sshd-crypto-modern.conf](configs/sshd-crypto-modern.conf); `sudo sshd -t`
   **before** reload; keep a second session open.
4. Password storage recommendation for the portal: migrate to a salted slow KDF at next login (rehash on
   successful authentication); force reset for accounts whose hash was cracked.

### Task 7 — Re-scan and report

Repeat tasks 2–4, fill the `evidence_after` and `status` columns of the findings register, and give each remaining
item a risk rating (likelihood × impact) — e.g. "C-06 accepted until migration completes, compensating control: MFA".

## 9. Verification

| Check | Command | Expected after remediation |
|---|---|---|
| No old TLS | `./tls-probe.sh 10.10.20.10 443 legacy.lab.example.com` | TLS 1.0/1.1 `refused`, 1.2/1.3 `ACCEPTED` |
| Forward secrecy | same, "RSA key exchange" line | `refused` |
| Certificate | same, certificate section | `ecdsa-with-SHA256`, `Public-Key: (256 bit)` |
| No cleartext admin | `nmap -p 8080 10.10.20.10` | `closed` |
| SSH | `nmap --script ssh2-enum-algos -p 22` | No `cbc`, no `hmac-sha1`, no `ssh-rsa` host-key algorithm |
| SSH config valid | `sudo sshd -T \| grep -E "^(ciphers\|macs\|kexalgorithms)"` | Only the modern lists |
| Password storage | `hash_cost_compare.py` | KDF rows: very low guesses/s; passphrase never cracked |

### Success criteria (measurable)

- [ ] Before: at least 6 findings recorded (C-01…C-06 or equivalent) with tool evidence.
- [ ] After: 0 findings rated medium or high remain open on TARGET1 network services.
- [ ] TLS: exactly two protocol versions accepted (1.2, 1.3); 0 non-forward-secret suites.
- [ ] hashcat cracks the MD5 hash in seconds and you record the benchmark ratio `-m 0` / `-m 1800`.
- [ ] Each finding has a one-sentence "why weak" written in your own words.
- [ ] All four faults in section 11 diagnosed.

## 10. Expected Output

Executed here: `tls-probe.sh` against `openssl s_server` set up like the weak profile (TLS 1.0–1.2, `ALL:@SECLEVEL=0`,
RSA-1024/SHA-1 certificate):

```text
== Protocol versions (127.0.0.1:9443)
  TLS 1.0                            ACCEPTED  Cipher is ECDHE-RSA-AES256-SHA
  TLS 1.1                            ACCEPTED  Cipher is ECDHE-RSA-AES256-SHA
  TLS 1.2                            ACCEPTED  Cipher is ECDHE-RSA-AES256-GCM-SHA384
  TLS 1.3                            refused
== TLS 1.2 cipher families
  RSA key exchange (no PFS)          ACCEPTED  Cipher is AES256-GCM-SHA384
  CBC mode with SHA-1 MAC            ACCEPTED  Cipher is ECDHE-RSA-AES256-SHA
  ECDHE + AES-GCM (recommended)      ACCEPTED  Cipher is ECDHE-RSA-AES256-GCM-SHA384
  ECDHE + ChaCha20 (recommended)     ACCEPTED  Cipher is ECDHE-RSA-CHACHA20-POLY1305
== Certificate
  Public-Key: (1024 bit)
  Signature Algorithm: sha1WithRSAEncryption
```

Same script against the modern profile:

```text
  TLS 1.0                            refused
  TLS 1.1                            refused
  TLS 1.2                            ACCEPTED  Cipher is ECDHE-ECDSA-AES256-GCM-SHA384
  TLS 1.3                            ACCEPTED  Cipher is TLS_AES_256_GCM_SHA384
  RSA key exchange (no PFS)          refused
  CBC mode with SHA-1 MAC            refused
  Public-Key: (256 bit)
  Signature Algorithm: ecdsa-with-SHA256
```

Executed here: `hash_cost_compare.py --budget 5` (Python 3.13 on a cloud VM; your numbers will differ):

```text
scheme                          guesses/s  guesses  cracked
  ! md5 (unsalted): identical hashes reveal shared password: alice, bob
md5 (unsalted)                    833,710       96     5/6
sha256 + salt                   3,446,605      576     5/6
pbkdf2-sha256 600000 it                13       72     2/6
scrypt n=16384 r=8 p=1                 44      228     3/6
```

With a 96-word list the fast-hash rates are limited by Python overhead, not by the hash; `hashcat -b` on a GPU shows
how much higher real fast-hash rates are. The ratio between fast and slow rows is the lesson.

## 11. Troubleshooting Scenarios

| # | Problem | Symptom |
|---|---|---|
| F1 | Your client cannot test old protocols | `tls-probe.sh` reports TLS 1.0 `refused` even on the weak profile; `openssl s_client -tls1` prints `no protocols available` |
| F2 | After remediation, an old monitoring client breaks | `curl` from an old system fails with `alert protocol version` |
| F3 | Locked out of SSH after the crypto change | `ssh: no matching host key type found` / `no matching cipher found` |
| F4 | hashcat refuses to run in the VM | `No devices found/left` or `clCreateContext` errors |

<details><summary>Answer key</summary>

**F1** — Modern OpenSSL builds disable TLS 1.0/1.1 at the default security level on the **client** too. The probe
passes `-cipher 'ALL:@SECLEVEL=0'` for exactly this reason; if your OpenSSL was built without TLS 1.0 support, use
nmap/testssl.sh (which bring their own implementation). Lesson: a "refused" result must be checked against your
own tool's capabilities — false negatives hide weak servers.

**F2** — Expected side effect: the client only speaks TLS 1.0. Fix the client (update), or document a time-limited
exception with compensating controls; do not re-enable TLS 1.0 for everyone. Record it as a residual risk (1.1).

**F3** — `sshd -t` checks syntax but not compatibility. Your client offers only the algorithms you forced or an old
version. Use the second session you kept open, compare `ssh -Q` lists with `sshd -T`, and adjust. Lesson: change
crypto with a back-out path.

**F4** — No OpenCL device in the VM. Install `pocl-opencl-icd` on Kali, or run with `--force` for a CPU backend
if available, or use `john` (`john --format=raw-md5 --wordlist=words.txt md5.txt`) — the concept is the same.

</details>

## 12. Final Solution

TARGET1 accepts only TLS 1.2/1.3 with ECDHE + AEAD suites, presents an ECDSA P-256 certificate signed with SHA-256
from the internal CA, redirects HTTP and no longer exposes the cleartext admin port. SSH accepts only modern key
exchange, AEAD/CTR ciphers and SHA-2 ETM MACs. The findings register shows C-01…C-05 closed with evidence and C-06
(password storage) with a migration plan, compensating control and risk rating.

## 13. Lessons Learned

| Weak | Why | Strong replacement |
|---|---|---|
| SSL 3.0, TLS 1.0, TLS 1.1 | Deprecated (RFC 8996); known attacks on their constructions | TLS 1.2 (AEAD suites), TLS 1.3 |
| RSA key exchange | No forward secrecy: one stolen key decrypts all recorded traffic | ECDHE |
| CBC + HMAC-SHA1 suites | Padding-oracle history; SHA-1 retired | AES-GCM, ChaCha20-Poly1305 |
| RSA 1024, SHA-1 signatures | Too short / collision attacks demonstrated | ECDSA P-256, RSA ≥ 2048 (3072 preferred), SHA-256+ |
| DES, 3DES, RC4 | Small block or key, biased keystream | AES-128/256, ChaCha20 |
| MD5, SHA-1 for integrity | Collisions | SHA-256, SHA-3 |
| Unsalted fast hash for passwords | Billions of guesses per second on GPUs; shared passwords visible | yescrypt, bcrypt, scrypt, Argon2, PBKDF2 (high iterations) |
| HTTP, Telnet, FTP, SNMPv1/v2c | No encryption at all | HTTPS, SSH, SFTP, SNMPv3 authPriv |

- Algorithm strength is only half of the story; configuration (which algorithms are *allowed*) decides security.
- Always prove a finding with two tools and explain it yourself; ratings are not explanations.
- Crypto changes break old clients — plan exceptions and back-out paths (risk management, 1.1).

## 14. Cleanup and Reset

1. TARGET1: revert to the `legacy` snapshot to repeat the audit, or keep the remediated state; delete
   `/etc/ssl/lab/private/legacy-weak.key` and `legacy-weak.crt`.
2. AUDITOR: delete `words.txt`, `*.txt` hash files, `~/.local/share/hashcat/hashcat.potfile` (cracked results) and
   scan outputs once the report is written.
3. Remove `/etc/hosts` entries for `legacy.lab.example.com`, or revert both VMs to their pre-lab snapshots.
