# Module 01 — General Security Concepts

**Scope:** Exam — CompTIA Security+ SY0-801 (V8), domain 1.0 General Security Concepts.

Domain 1.0 is the vocabulary every other Security+ domain builds on: what a security control is and how
controls are classified, why change management is a security process, and how cryptography — keys,
certificates, encryption, hashing, signatures and obfuscation — protects confidentiality, integrity and
authenticity. The module explains every bullet of objectives 1.1, 1.2 and 1.3 in vendor-neutral terms and
practises them in thirteen labs with free tools (OpenSSL, OpenSSH, nftables, HAProxy, Git, Python).

If the CIA triad, AAA or basic encryption are new to you, start with
[CCST Cybersecurity](../../ccst-cybersecurity/README.md). For the SOC analyst's view of the same concepts
(deployments, CVSS, access-control models) see
[CCNA Cybersecurity module 01](../../ccna-cybersecurity/01-security-concepts/README.md).

## Learning Objectives

After this module you can:

- Explain **defense in depth** and its building blocks: **CIA**, **AAA**, **non-repudiation**, **Zero Trust
  principles** and **least privilege** (1.1.a).
- Classify any control by **category** — technical/logical, managerial/administrative, physical/environmental,
  operational — and by **type** — preventive, deterring, corrective, detective, compensating, directive (1.1.b,
  1.1.c).
- Run a change through a **change advisory board** with ownership, stakeholders, impact analysis, test results,
  backout planning or an approved fail-forward, a maintenance window and SOPs (1.2.a).
- Predict the **technical implications** of a change: allow/deny lists, restricted activities, downtime, service
  and application restarts, legacy applications and dependencies (1.2.b).
- Keep **documentation** (diagrams, policies, procedures) and **version control** in step with every change
  (1.2.c, 1.2.d).
- Explain and operate **PKI**: public and private keys, key escrow, certificate authorities, CRLs, OCSP,
  self-signed and third-party certificates, root of trust, CSR generation and wildcards (1.3.a, 1.3.b).
- Choose **encryption** by protocol, symmetric/asymmetric, level (full disk, partition, file, volume, database,
  record), transport, key exchange, algorithm and key length (1.3.c).
- Use **digital signatures**, **salting**, crypto **tools**, **obfuscation** and **hashing algorithms**
  correctly — and recognise their misuse (1.3.d–1.3.h).

## Exam Mapping

Registry: [comptia-security-plus-sy0-801](../../../certifications/comptia-security-plus-sy0-801.yaml). Domain 1.0
weighs 16 % of the exam according to the official objectives document. Topic letters (a, b, c…) are this
project's lettering of CompTIA's bullets (see the registry note).

| Topic | Official bullet (abridged) | Theory | Labs (F = fundamentals, I = intermediate, A = advanced) |
|---|---|---|---|
| 1.1.a | Defense in depth: CIA, AAA, non-repudiation, Zero Trust principles, least privilege | [1.1.a](#11a-defense-in-depth) | F 01-01, I 01-05, A 01-13 |
| 1.1.b | Control categories | [1.1.b](#11b-control-categories) | F 01-01, I 01-05, A 01-13 |
| 1.1.c | Control types | [1.1.c](#11c-control-types) | F 01-01, I 01-05, A 01-13 |
| 1.2.a | Business processes: CAB, ownership, stakeholders, impact analysis, test results, backout, fail forward, maintenance window, SOPs | [1.2.a](#12a-business-processes) | F 01-04, I 01-08, A 01-12 |
| 1.2.b | Technical implications: allow/deny lists, restricted activities, downtime, restarts, legacy, dependencies | [1.2.b](#12b-technical-implications) | F 01-04, I 01-08, A 01-12 |
| 1.2.c | Documentation: diagrams, policies/procedures | [1.2.c](#12c-documentation-and-12d-version-control) | F 01-04, I 01-08, A 01-12 |
| 1.2.d | Version control | [1.2.d](#12c-documentation-and-12d-version-control) | F 01-04, I 01-08, A 01-12 |
| 1.3.a | PKI: public key, private key, key escrow | [1.3.a](#13a-public-key-infrastructure) | F 01-02, I 01-06, A 01-10 |
| 1.3.b | Certificates: CAs, CRLs, OCSP, self-signed, third-party, root of trust, CSR, wildcard | [1.3.b](#13b-certificates) | F 01-02, I 01-06, A 01-10 |
| 1.3.c | Encryption: protocols, symmetric, asymmetric, levels, transport, key exchange, algorithms, key length | [1.3.c](#13c-encryption) | F 01-03, I 01-07, A 01-10, A 01-11 |
| 1.3.d | Digital signatures | [1.3.d](#13d-digital-signatures) | F 01-03, I 01-05, I 01-09, A 01-11 |
| 1.3.e | Salting | [1.3.e](#13e-salting) | F 01-03, I 01-07, A 01-11 |
| 1.3.f | Tools | [1.3.f](#13f-tools) | F 01-02, F 01-03, I 01-06, I 01-07, A 01-10, A 01-11 |
| 1.3.g | Obfuscation | [1.3.g](#13g-obfuscation) | F 01-03, I 01-09, A 01-11 |
| 1.3.h | Hashing algorithms | [1.3.h](#13h-hashing-algorithms) | F 01-03, I 01-07, I 01-09, A 01-11 |

Lab 01-09 also covers topic 3.3.d (methods to secure data) of
[module 03](../03-security-architecture/README.md).

## Key Concepts

### 1.1.a Defense in depth

**Defense in depth** layers independent controls so that the failure of one does not expose the asset. The layers
are usually drawn from the outside in:

```mermaid
flowchart LR
    P["Policy & people<br/>(directive, training)"] --> PH["Physical<br/>(locks, guards)"] --> N["Network<br/>(segmentation, firewalls, IDS)"] --> H["Host<br/>(hardening, EDR, logs)"] --> ID["Identity<br/>(MFA, least privilege)"] --> D["Data<br/>(encryption, backups, DLP)"]
```

Depth means *different kinds* of control on several layers, not three firewalls in a row. Each layer should
contain something that prevents, something that detects and something that corrects (lab 01-13).

**CIA** — the three properties security protects:

| Property | Meaning | Typical attacks | Typical controls |
|---|---|---|---|
| Confidentiality | Only authorised parties can read | Eavesdropping, data theft, shoulder-surfing | Encryption, access control, masking |
| Integrity | Data and systems are not altered without authorisation, and alteration is detectable | Tampering, man-in-the-middle, malware | Hashes, signatures, change control, FIM |
| Availability | Authorised users can use the service when needed | DoS, ransomware, outages, failed changes | Redundancy, backups, capacity, DR |

**AAA** — how access is controlled and traced:

| A | Question | Examples |
|---|---|---|
| Authentication | Who are you? Prove it | Passwords, certificates, TOTP, FIDO2, biometrics; MFA combines factors (know/have/are) |
| Authorization | What may you do? | Roles, groups, ACLs, sudo rules, certificate principals, policies |
| Accounting | What did you do? | Logs, audit trails, session records — with time sync and integrity protection |

**Non-repudiation** means a party cannot credibly deny an action. It requires an individual identity (no shared
accounts), a key or credential only that party controls (a private signing key), and integrity-protected evidence
(signed or hash-chained logs). Digital signatures provide it for data; signed audit logs provide it for actions
(lab 01-05).

**Zero Trust principles** replace "trusted inside / untrusted outside" with per-request decisions:

| Principle | Meaning | Example |
|---|---|---|
| Verify explicitly | Decide every request from identity, device health, location and context | MFA + device posture before issuing an SSH certificate |
| Least privilege access | Smallest scope, shortest time | 4-hour certificate with one principal; JIT admin |
| Assume breach | Limit blast radius, inspect and log everything | Micro-segmentation, no lateral forwarding, continuous monitoring |
| No implicit trust from network location | Being on the LAN or VPN grants nothing by itself | Host firewall allow lists instead of "anything in VLAN 100" |

The Zero Trust *architecture* (policy engine, policy enforcement points, data plane) is covered in
[module 03, 3.2.b](../03-security-architecture/README.md).

**Least privilege** grants each user, process and service only the rights needed for its task, for as long as
needed. In practice: role-based groups, exact sudo commands (no wildcards or pagers), separate admin accounts,
just-in-time elevation, periodic access reviews to catch privilege creep.

### 1.1.b Control categories

The **category** answers *how* the control is implemented:

| Category | Also called | Implemented by | Examples |
|---|---|---|---|
| Technical | Logical | Hardware, software, firmware, configuration | Firewall rules, MFA, encryption, EDR, audit logging |
| Managerial | Administrative | Management decisions and governance documents | Risk assessments, policies, security plans, vendor reviews |
| Operational | — | People following procedures day to day | Guards checking badges, access reviews, awareness training, backups run by staff, change reviews |
| Physical | Environmental | Physical barriers and the facility | Locks, fences, mantraps, CCTV, fire suppression, HVAC, UPS |

Exam pitfall: training is usually *operational* (people do it), the *policy* that requires training is
*managerial*. A guard is operational (a person performs a procedure); the door lock is physical.

### 1.1.c Control types

The **type** answers *what the control does relative to an incident*. One control can have several types.

| Type | Acts | Examples |
|---|---|---|
| Preventive | Before — stops the event | Default-deny firewall, MFA, locks, input validation |
| Deterring | Before — discourages the attacker | Warning banner, visible cameras, guard dogs, legal notices |
| Detective | During/after — identifies or records | IDS, SIEM alerts, CCTV recording, audit log review, FIM |
| Corrective | After — limits damage and restores | Backups and restore, re-imaging, patching after an incident, IR playbook |
| Compensating | Instead — alternative when the preferred control is not possible | Isolating a legacy system that cannot run EDR; extra review when separation of duties is impossible |
| Directive | Before — tells people what to do | Policies, standards, procedures, signs, banners |

```mermaid
flowchart LR
    DI["Directive / Deterring"] --> PR["Preventive"] --> E(("Incident")) --> DE["Detective"] --> CO["Corrective"]
    CM["Compensating<br/>(replaces an unavailable control<br/>at any point)"] -.-> PR
    CM -.-> DE
```

A **compensating** control is only legitimate with a documented gap and an accountable risk acceptance (lab
01-13). Some literature also lists *recovery* controls; in Security+ terms they are corrective.

### 1.2.a Business processes

Change management exists because unplanned or unreviewed changes cause outages and security exposures. The
elements:

| Element | Purpose | Failure if missing (lab 01-12) |
|---|---|---|
| Change advisory board (CAB) / approval process | Independent review and authorisation of normal/major changes; ECAB for emergencies | Self-approval, no one sees the risk |
| Ownership | One named person accountable for the change | "Infra team" owns it — nobody decides on backout |
| Stakeholders | Everyone affected or who must act: service owners, users, support, security, vendors | The payments owner learns of the change from the outage |
| Impact analysis | Which services, users, dependencies, security effects, expected downtime | "Users affected: 0" on a payment front end |
| Test results | Evidence from a representative non-production environment | Tested on a laptop without the legacy client |
| Backout planning | How and **when** (trigger) to return to the previous state, tested | Untested ".bak restore", nobody decides to use it |
| Fail forward | Fixing forward instead of rolling back — acceptable only as an approved, tested, time-boxed decision | Improvised hotfix that opens the service to the Internet |
| Maintenance window | Agreed low-impact time; freeze periods | Restart at 17:30 on a business day |
| Standard operating procedures (SOPs) | Repeatable steps; *standard changes* are pre-approved because they follow an SOP | Every change improvised |

Change types: **standard** (pre-approved, low risk, SOP), **normal** (CAB review), **emergency** (expedited,
ECAB, retrospective review — only for real emergencies), sometimes **major** (larger quorum).

### 1.2.b Technical implications

| Implication | What to check | Example |
|---|---|---|
| Allow lists / deny lists | Allow list = default deny plus explicit permits; deny list = default allow plus explicit blocks; order and scope | nginx `allow`/`deny`, nftables sets, application allow lists |
| Restricted activities | Actions that need extra approval or may happen only in a window | Flushing firewall rules, disabling logging/EDR, changing a root CA |
| Downtime | Planned interruption and its communication | Restart vs reload; cluster rolling update |
| Service restart | Restarting a daemon drops sessions; a reload re-reads config gracefully when supported | `systemctl reload nginx` vs `restart` |
| Application restart | Some applications cache state and need restarting after an infrastructure change | Legacy app caching failed LDAP connections |
| Legacy applications | Old protocol/cipher support, vendor locks, no updates | TLS 1.0-only payment terminals |
| Dependencies | Everything the change touches indirectly: DNS, NTP, auth, DBs, monitoring, batch jobs | Month-end NFS export missing from a default-deny ruleset |

### 1.2.c Documentation and 1.2.d version control

**Updating diagrams** and **updating policies/procedures** are part of the change, not an afterthought: the next
engineer and the next incident responder rely on them. A change is closed only when diagrams, SOPs, runbooks and
the CMDB match production.

**Version control** (Git) stores configurations, scripts, policies and diagrams as code:

| Practice | Security value |
|---|---|
| Branch + merge request + review | Second pair of eyes, traceable approval |
| Commit message references the RFC | Links technical change to the business decision |
| Tags before/after (`pre-rfc-0412`, `rfc-0412`) | Precise backout target |
| `git revert` instead of history rewrite | Backout keeps the audit trail |
| Protected main branch, signed commits | Prevents unreviewed or forged changes |
| CI checks (`nginx -t`, `nft -c`, `haproxy -c`) | Catches syntax errors before the window |
| Drift detection (`git status` on the device) | Finds out-of-band edits |

### 1.3.a Public key infrastructure

Asymmetric cryptography uses a key pair: the **public key** may be shared with anyone; the **private key** never
leaves its owner. What one key does, only the other undoes:

| Operation | Uses | Gives |
|---|---|---|
| Encrypt to someone | Recipient's public key | Confidentiality (only the private key decrypts) |
| Sign | Signer's private key | Integrity + origin + non-repudiation (anyone verifies with the public key) |

A PKI binds public keys to identities with certificates signed by certificate authorities, plus the processes
for issuing, renewing and revoking them. **Key escrow** stores a copy of a private key with a trusted party (or
split among several recovery agents) so that encrypted data can be recovered if the owner leaves or loses the key.
Escrow **encryption** keys, never **signing** keys (escrowing a signing key destroys non-repudiation). Protect the
escrow store with dual control (M-of-N) and logging (labs 01-02, 01-06).

### 1.3.b Certificates

An X.509 certificate contains a subject, a public key, validity dates, extensions (SAN, key usage, EKU, basic
constraints, CRL distribution point, AIA) and the issuer's signature.

```mermaid
flowchart TB
    R["Root CA (self-signed, offline)<br/>= root of trust in client trust stores"] -- signs --> I["Issuing / intermediate CA<br/>CA:TRUE, pathlen:0"]
    I -- signs --> L["Leaf certificate<br/>SAN www.corp.example.com, EKU serverAuth"]
    C["Client"] -- "validates chain to a trusted root,<br/>dates, name, key usage, revocation" --> L
```

| Term | Meaning |
|---|---|
| Certificate authority (CA) | Entity that verifies identity and signs certificates; root CAs and intermediate/issuing CAs |
| Root of trust | The anchor a client trusts unconditionally — root certificates in the trust store (or a TPM/HSM in hardware) |
| Third-party (public) CA | Trusted by browsers/OSes by default; needed for public names; validation levels DV/OV/EV |
| Self-signed | Issuer = subject; trusted only where manually installed or pinned; fine for tests and roots, not for public services |
| Certificate signing request (CSR) | Public key + requested names, signed with the private key (proof of possession); the private key stays with the requester |
| Wildcard | `*.example.com` covers exactly one label (`a.example.com`, not `a.b.example.com` or `example.com`); convenient but one key compromise affects every host |
| CRL | Signed list of revoked serial numbers published by the CA with `thisUpdate`/`nextUpdate`; an expired CRL breaks validation |
| OCSP | Real-time status query (good/revoked/unknown) to a responder; OCSP stapling lets the server deliver a signed response, improving privacy and performance |

Revocation reasons include key compromise, CA compromise, superseded and cessation of operation. Decide whether
clients **soft-fail** (accept when status is unavailable) or **hard-fail** — a classic availability vs security
trade-off (labs 01-06, 01-10).

### 1.3.c Encryption

**Symmetric vs asymmetric:**

| | Symmetric | Asymmetric |
|---|---|---|
| Keys | One shared secret | Public/private pair |
| Speed | Fast (bulk data) | Slow (small data, keys, signatures) |
| Problem solved | Confidentiality at scale | Key distribution, signatures |
| Algorithms | AES (128/192/256), ChaCha20; legacy DES/3DES, RC4 (do not use) | RSA, ECC (ECDSA, Ed25519, X25519), Diffie-Hellman |
| Modes / padding | GCM, ChaCha20-Poly1305 (authenticated); CBC/CTR need a MAC; never ECB | RSA-OAEP for encryption, RSA-PSS for signatures |

Real **protocols** combine both (hybrid encryption): TLS, IPsec, SSH, S/MIME, PGP, age, WireGuard.

**Key exchange** lets two parties derive a shared secret over an untrusted network. Diffie-Hellman and its
elliptic-curve form (ECDHE, X25519) send only public values; with *ephemeral* keys every session has a fresh
secret, so stealing the server's long-term key later does not decrypt recorded traffic — **forward secrecy**. Old
RSA key transport (client encrypts the premaster secret to the server's RSA key) lacks it; TLS 1.3 removed it.

**Transport/communication** encryption protects data in transit: TLS 1.2/1.3 (HTTPS, SMTPS, LDAPS), SSH, IPsec,
WireGuard; disable SSL, TLS 1.0/1.1 and weak suites.

**Encryption levels** (data at rest):

| Level | Scope | Protects against | Does not protect against | Examples |
|---|---|---|---|---|
| Full disk | Entire disk including OS, pre-boot unlock | Lost/stolen device, removed disk | Attacker on the running, logged-in system | BitLocker, LUKS at install, FileVault, SED drives |
| Partition | One partition | Theft of that partition's data | Same as above; other partitions | LUKS on /dev/sdb1 |
| Volume | A logical volume or virtual disk (may span disks) | Copied VM disk, returned drive | Running system access | LUKS on LVM, BitLocker data volume, VeraCrypt container |
| File | Individual files | Copies of the file anywhere (backups, e-mail) | Plaintext copies elsewhere | age, GPG, EFS, Office encryption |
| Database | Whole database files (TDE) | Stolen DB files and backups | DBAs and SQL injection via the DB engine | SQL Server/Oracle TDE, encrypted DB file |
| Record / field | Individual rows or columns, often app-side | Privileged DB users, partial breaches | Compromised application holding the key | AES-GCM per field, column encryption |

**Algorithms and key length:** strength depends on the algorithm *and* the key size. Comparable security (NIST
SP 800-57): 128-bit security ≈ AES-128 ≈ RSA-3072 ≈ ECC P-256; 112-bit ≈ RSA-2048 (minimum today). Each extra
bit doubles brute-force work; 56-bit DES fell to brute force decades ago, 128-bit keys are out of brute-force
reach. Quantum computers threaten RSA/ECC (Shor) far more than AES (Grover halves effective bits) — hence
post-quantum algorithms such as ML-KEM and ML-DSA standardised by NIST (lab 01-07).

### 1.3.d Digital signatures

A signature is computed over a hash of the data with the signer's **private key** and verified with the public
key. It proves **integrity** (any change fails verification), **authentication of origin** and
**non-repudiation** (only the key holder could sign). Algorithms: RSA-PSS, ECDSA, Ed25519. A certificate binds
the public key to an identity. Uses: code signing, signed releases (SHA256SUMS + signature), S/MIME, document
signing, DNSSEC, signed logs, JWT/SAML assertions. A MAC (HMAC) gives integrity and authenticity between parties
who share a key, but **not** non-repudiation (either party could have created it) (labs 01-03, 01-05, 01-09).

### 1.3.e Salting

A **salt** is a random, unique, non-secret value combined with a password before hashing. It makes identical
passwords produce different hashes and defeats precomputed (rainbow) tables; an attacker must attack each hash
separately. Salting does not make weak passwords strong — combine it with **key stretching** (PBKDF2, bcrypt,
scrypt, Argon2id: deliberately slow, tunable cost) and password policy/MFA. A **pepper** is an additional secret
value kept outside the database. Salts also appear in key derivation: LUKS key slots, `openssl enc -pbkdf2`,
scrypt-derived field keys (labs 01-03, 01-07, 01-11).

### 1.3.f Tools

| Tool | Purpose |
|---|---|
| OpenSSL | Keys, CSRs, certificates, CAs, CRL/OCSP, TLS testing, hashing, encryption |
| OpenSSH `ssh-keygen` | SSH keys and SSH certificates (user/host CA) |
| GnuPG, age | File encryption and signing |
| cryptsetup (LUKS), BitLocker (`manage-bde`), VeraCrypt | Disk, partition and volume encryption |
| sha256sum / `Get-FileHash` | File checksums |
| TPM | Hardware root of trust in the device: sealed keys (BitLocker), measured boot, attestation |
| HSM | Tamper-resistant hardware that generates and uses keys without exporting them (CA keys, payment keys) |
| Key management system (KMS) | Central lifecycle of keys: generation, rotation, access policy, audit (cloud KMS, Vault) |
| Secure enclave | Isolated processor area protecting keys and code even from the OS (Secure Enclave, SGX, TrustZone) |
| Static analysers (Bandit, Semgrep) | Find crypto API misuse in code |

Note: the 1.3.f bullet in V8 is simply "Tools"; the list above is this module's selection of common examples.

### 1.3.g Obfuscation

Obfuscation makes data or code harder to understand **without** strong cryptographic guarantees:

| Technique | How | Reversible by |
|---|---|---|
| Encoding (Base64, hex, ROT13) | Change representation | Anyone — **not** encryption |
| Masking | Show only part (`************7899`) | Anyone with source access (display control) |
| Tokenization | Replace with a random token; mapping in a vault | Only the vault |
| Pseudonymization (keyed hash) | HMAC of an identifier | Not reversible; linkable by the key holder |
| Steganography | Hide data inside other data (image LSBs, audio, whitespace) | Anyone who knows the scheme; detectable statistically |
| Code obfuscation / minification | Rename, flatten, pack code | Determined reverse engineers |

Obfuscation reduces exposure and casual disclosure; it never replaces encryption. Tokenization and masking are
also data-protection methods in [module 03, 3.3.d](../03-security-architecture/README.md) (labs 01-03, 01-09).

### 1.3.h Hashing algorithms

A cryptographic hash maps any input to a fixed-length digest; it must be one-way, collision-resistant and show the
avalanche effect.

| Algorithm | Digest | Status |
|---|---|---|
| MD5 | 128 bits | Broken (collisions) — never for security |
| SHA-1 | 160 bits | Deprecated (practical collisions) |
| SHA-2 (SHA-256, SHA-384, SHA-512) | 256–512 bits | Current standard |
| SHA-3 (SHA3-256…) | 224–512 bits | Current; different construction (sponge) |
| BLAKE2/BLAKE3 | variable | Current, fast (software) |
| RIPEMD-160 | 160 bits | Legacy/niche |

Uses: integrity checks, signatures (hash-then-sign), HMAC, password storage (only with salt and stretching), key
derivation (HKDF), blockchain and hash chains. Hashing ≠ encryption: there is no key and no decryption.

## Configuration Reference

```bash
# --- Keys, CSR, certificates (OpenSSL 3) ---
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out server.key
openssl req -new -key server.key -subj "/CN=www.corp.example.com" \
        -addext "subjectAltName=DNS:www.corp.example.com" -out server.csr         # CSR generation
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 397 -sha256 \
        -copy_extensions copy -out server.crt                                     # sign (OpenSSL 3.0+)
openssl verify -CAfile root.crt -untrusted issuing.crt server.crt                 # chain to root of trust
openssl ca -config ca.cnf -revoke server.crt -crl_reason keyCompromise && openssl ca -config ca.cnf -gencrl -out ca.crl
openssl ocsp -issuer issuing.crt -cert server.crt -url http://ocsp.corp.example.com:8888 -resp_text

# --- Hashing, signatures, encryption ---
sha256sum file; openssl dgst -sha3-256 file
openssl pkeyutl -sign -inkey sign.key -rawin -in file -out file.sig               # Ed25519
openssl pkeyutl -verify -pubin -inkey sign.pub -rawin -in file -sigfile file.sig
age -r "$(age-keygen -y backup.key)" -o db.age db.sqlite                          # file encryption (X25519)
sudo cryptsetup luksFormat --type luks2 --pbkdf argon2id /dev/sdb                 # volume encryption

# --- Change control helpers ---
nft -c -f ruleset.nft && nginx -t && haproxy -c -f haproxy.cfg                    # syntax checks before the window
git switch -c rfc-0412 && git commit -am "RFC-0412: ..." && git tag rfc-0412     # version control
git revert --no-edit -m 1 <merge-commit>                                         # backout with history
```

```powershell
# Windows equivalents
certreq -new request.inf server.csr                 # CSR generation
certutil -verify -urlfetch server.cer               # chain, CRL and OCSP check
Get-FileHash .\setup.exe -Algorithm SHA256
manage-bde -on C: -RecoveryPassword                 # BitLocker full-disk encryption
```

## Verification Commands

| Command | What to look for |
|---|---|
| `openssl x509 -in c.crt -noout -subject -issuer -dates -ext subjectAltName,basicConstraints,keyUsage,extendedKeyUsage` | Correct names, validity ≤ policy, CA:FALSE on leaves, EKU |
| `openssl s_client -connect host:443 -servername host -showcerts -status` | Full chain sent, `Verify return code: 0`, OCSP stapled response, TLS version and cipher, `Server Temp Key` (ECDHE) |
| `openssl crl -in ca.crl -noout -nextupdate -text` | CRL not expired; revoked serials and reasons |
| `ssh-keygen -L -f user-cert.pub` | Principals, validity, extensions of an SSH certificate |
| `sshd -T` | Effective `authenticationmethods` (comma = all required) |
| `cryptsetup luksDump /dev/sdb`, `manage-bde -status` | Cipher, KDF and salt per key slot; protection on |
| `nft list ruleset`, `nginx -T`, `haproxy -c -f` | Allow/deny order, effective configuration |
| `git log --first-parent --oneline main` | Every change merged via review and references an RFC |

## Troubleshooting

| Symptom | Likely cause | Check |
|---|---|---|
| Browser: name mismatch although CN is right | No SAN | `-ext subjectAltName` |
| Some clients fail, others work, same server | Intermediate not sent; cached on some clients | `s_client -showcerts` depth |
| All certificates suddenly invalid | CRL expired / OCSP responder down with hard-fail | `openssl crl -nextupdate` |
| Server will not start after renewal | Key does not match certificate | Compare `-pubkey` hashes |
| `bad decrypt` with the right passphrase | KDF parameters (iterations, salt, cipher) differ | Same options on both sides |
| Signature fails on unchanged file | Wrong public key or different signing options | Key fingerprint, `-rawin`/digest options |
| MFA silently not enforced | `AuthenticationMethods` with spaces instead of commas | `sshd -T` |
| Change caused an outage nobody predicted | Missing dependency/legacy client in impact analysis | Flow data, stakeholder list |
| Rollback impossible | No tested backout, no tag, out-of-band edits | `git status` on device, tags |

```mermaid
flowchart TD
    A["TLS / certificate error"] --> B{"openssl verify -CAfile root -untrusted chain leaf OK?"}
    B -- no --> C{"Error type"}
    C -- "unable to get local issuer" --> D["Send intermediate / trust root"]
    C -- "certificate has expired" --> E["Renew; check clocks (NTP)"]
    C -- "invalid CA certificate" --> F["Issuer lacks CA:TRUE / pathlen"]
    B -- yes --> G{"Revocation check OK?"}
    G -- "CRL has expired" --> H["Publish fresh CRL"]
    G -- "revoked" --> I["Re-key and re-issue"]
    G -- ok --> J{"Hostname in SAN? key matches?"}
```

## Knowledge Check

**Q1.** A login banner warns that activity is monitored. Which control category and types apply?

<details><summary>Answer</summary>

Technical (configured in the system) — directive and deterring. It prevents nothing by itself, but supports
accountability and legal action.

</details>

**Q2.** A factory HMI cannot run endpoint protection, so it is placed in an isolated VLAN with an allow list. What
type of control is the VLAN, and what makes it acceptable?

<details><summary>Answer</summary>

A compensating (and preventive) control. It is acceptable when the gap (no host malware protection) is documented,
an accountable owner accepts the residual risk, and ideally a detective substitute (network sensor) exists.

</details>

**Q3.** Why does a shared administrator account undermine non-repudiation even if every action is logged?

<details><summary>Answer</summary>

Logs show the account, not the person. Non-repudiation needs an individual identity bound to a credential only
that person controls, plus integrity-protected records.

</details>

**Q4.** An engineer self-approves an "emergency" change to fix a scanner finding and restarts the load balancer at
17:30. Name three change-management failures.

<details><summary>Answer</summary>

Emergency path misused (no active outage), no CAB/ECAB approval (self-approval, no separation of duties), outside a
maintenance window; also likely missing stakeholders, impact analysis and a tested backout plan with a trigger.

</details>

**Q5.** What is the difference between a backout plan and fail forward?

<details><summary>Answer</summary>

Backout returns to the last known good state using prepared, tested steps when a defined trigger is met. Fail
forward fixes the problem by moving to a new state; it is acceptable only as a deliberate, approved, tested and
time-boxed decision.

</details>

**Q6.** Why should a change prefer `systemctl reload nginx` to `restart`?

<details><summary>Answer</summary>

Reload re-reads the configuration gracefully (existing connections continue; an invalid configuration is
rejected and the old workers keep serving). Restart stops the service — downtime, and if the new configuration is
broken the service stays down.

</details>

**Q7.** Which key is used to sign a CSR, and what does that signature prove?

<details><summary>Answer</summary>

The requester's private key. It proves possession of the private key matching the public key in the CSR; the
private key itself is never sent.

</details>

**Q8.** Does `*.corp.example.com` cover `corp.example.com` and `a.b.corp.example.com`?

<details><summary>Answer</summary>

Neither. A wildcard matches exactly one leftmost label.

</details>

**Q9.** Compare CRL and OCSP in one sentence each, and name the benefit of OCSP stapling.

<details><summary>Answer</summary>

A CRL is a periodically published signed list of revoked serials; OCSP answers the status of one certificate on
request. Stapling lets the server attach a fresh signed OCSP response to the handshake, so clients do not contact
the responder (privacy, performance, availability).

</details>

**Q10.** Which encryption level protects customer IBANs from a database administrator, and which protects a stolen
laptop?

<details><summary>Answer</summary>

Record/field-level encryption with keys held by the application (not the DB). Full-disk encryption protects the
powered-off stolen laptop.

</details>

**Q11.** What property does ephemeral ECDHE add to TLS, and why does static RSA key transport lack it?

<details><summary>Answer</summary>

Forward secrecy: each session key comes from a fresh ephemeral exchange, so a later compromise of the server's
long-term key cannot decrypt recorded sessions. With RSA key transport the premaster secret is encrypted to the
long-term key, so that key decrypts all recorded sessions.

</details>

**Q12.** Two users have the same password. With salted PBKDF2, why are their stored hashes different, and is a
weak password now safe?

<details><summary>Answer</summary>

Each password gets a unique random salt, so the inputs differ. A weak password is still found by a dictionary
attack — salting only forces a separate (slow) attack per hash and defeats precomputed tables.

</details>

**Q13.** Is Base64 encoding of an API token in a database a valid protection?

<details><summary>Answer</summary>

No. Base64 is encoding (obfuscation) — reversible by anyone without a key. Use encryption with a managed key, or
store a keyed hash if only verification is needed.

</details>

**Q14.** Why escrow encryption keys but not signing keys?

<details><summary>Answer</summary>

Escrowed encryption keys allow data recovery. A signing key held by a third party could be used to sign in the
owner's name, destroying non-repudiation; a lost signing key is simply replaced.

</details>

## Labs

| Lab | Level | Topics | What you do |
|---|---|---|---|
| [01 Security Controls Catalogue](labs/secplus-lab-01-01-security-controls-catalog/README.md) | 1 Fundamentals | 1.1.a–c | Classify 24 controls with a grader, layer/CIA/AAA coverage, implement banner, firewall, audit rule and least-privilege sudo |
| [02 PKI and Certificates with OpenSSL](labs/secplus-lab-01-02-pki-certificates-openssl/README.md) | 1 Fundamentals | 1.3.a, 1.3.b, 1.3.f | Key pairs, self-signed vs CA, CSR, wildcard SAN, TLS test, key escrow |
| [03 Cryptographic Primitives](labs/secplus-lab-01-03-hashing-salting-signatures/README.md) | 1 Fundamentals | 1.3.c–h | Hash algorithms, symmetric/hybrid encryption, Ed25519 signatures, obfuscation, salted PBKDF2 vs rainbow tables |
| [04 Change Management Basics](labs/secplus-lab-01-04-change-management-basics/README.md) | 1 Fundamentals | 1.2.a–d | Lint and fix an RFC, CAB, backout, Git branch/tag/revert for an allow list |
| [05 AAA, Zero Trust and Non-Repudiation](labs/secplus-lab-01-05-aaa-zero-trust-ssh-ca/README.md) | 2 Intermediate | 1.1.a–c, 1.3.d | Zero Trust SSH certificate broker with device posture, TOTP, principals, hash-chained signed log, five faults |
| [06 Two-Tier PKI Operations](labs/secplus-lab-01-06-two-tier-pki-crl-ocsp/README.md) | 2 Intermediate | 1.3.a, 1.3.b, 1.3.f | Offline root, issuing CA, CRL, OCSP responder, escrow to two recovery agents, four PKI faults |
| [07 Encryption at Every Level](labs/secplus-lab-01-07-encryption-levels-key-exchange/README.md) | 2 Intermediate | 1.3.c, 1.3.e, 1.3.f, 1.3.h | LUKS, BitLocker, age, AES-GCM field encryption, X25519/ECDHE, forward secrecy, key length |
| [08 Change-Controlled Firewall Rollout](labs/secplus-lab-01-08-change-controlled-firewall-rollout/README.md) | 2 Intermediate | 1.2.a–d | Flow-based dependency analysis, allow/deny lists, legacy restart, commit-confirmed rollback |
| [09 Obfuscation in Practice](labs/secplus-lab-01-09-obfuscation-tokenization-signed-release/README.md) | 2 Intermediate | 1.3.d, 1.3.g, 1.3.h, 3.3.d | Masking, tokenization, HMAC pseudonyms, de-identification, steganography, signed release |
| [10 PKI Fault Hunt](labs/secplus-lab-01-10-pki-fault-hunt/README.md) | 3 Advanced | 1.3.a, 1.3.b, 1.3.c, 1.3.f | Ten faulty bundles, expired CRL masking a revocation, fake sub-CA; audit, prove, repair |
| [11 Crypto Implementation Review](labs/secplus-lab-01-11-crypto-implementation-review/README.md) | 3 Advanced | 1.3.c–h | Eight crypto mistakes in code, Bandit vs manual review, attack demos, regression tests, fix |
| [12 Failed Change Post-Incident Review](labs/secplus-lab-01-12-failed-change-post-incident-review/README.md) | 3 Advanced | 1.2.a–d | Timeline from four evidence sources, process and technical root causes, PIR, corrective RFC |
| [13 Defense-in-Depth and Zero Trust Gap Assessment](labs/secplus-lab-01-13-defense-in-depth-gap-assessment/README.md) | 3 Advanced | 1.1.a–c | Layer/type coverage, paper controls, compensating control, Zero Trust/AAA gaps, JIT admin |

### References

- CompTIA Security+ V8 exam page: <https://www.comptia.org/en-us/certifications/security/v8/>
- NIST SP 800-207 — Zero Trust Architecture: <https://csrc.nist.gov/pubs/sp/800/207/final>
- NIST SP 800-53 Rev. 5 — Security and Privacy Controls: <https://csrc.nist.gov/pubs/sp/800/53/r5/upd1/final>
- NIST SP 800-57 Part 1 Rev. 5 — Key Management Recommendations: <https://csrc.nist.gov/pubs/sp/800/57/pt1/r5/final>
- NIST SP 800-63B — Digital Identity Guidelines (authenticators, password storage): <https://pages.nist.gov/800-63-4/sp800-63b.html>
- NIST FIPS 180-4 (SHA-2) and FIPS 202 (SHA-3): <https://csrc.nist.gov/pubs/fips/180-4/upd1/final>, <https://csrc.nist.gov/pubs/fips/202/final>
- RFC 5280 — X.509 certificate and CRL profile: <https://www.rfc-editor.org/rfc/rfc5280>
- RFC 6960 — OCSP: <https://www.rfc-editor.org/rfc/rfc6960>
- RFC 8446 — TLS 1.3: <https://www.rfc-editor.org/rfc/rfc8446>
- RFC 8018 — PKCS #5 (PBKDF2): <https://www.rfc-editor.org/rfc/rfc8018>
- OpenSSL documentation: <https://docs.openssl.org/3.0/>
- OWASP Password Storage Cheat Sheet: <https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html>

## ملخص بالعربية

تغطي هذه الوحدة المجال الأول من امتحان CompTIA Security+ SY0-801 وهو **المفاهيم الأمنية العامة**. نبدأ بمبدأ
**الدفاع المتعدد الطبقات** (Defense in depth) وعناصره: مثلث **CIA** (السرية والسلامة والإتاحة)، و**AAA** (التحقق من
الهوية والتفويض والمحاسبة)، و**عدم الإنكار** الذي يحتاج هوية فردية ومفتاحاً خاصاً وسجلات محمية من التعديل، ومبادئ
**الثقة المعدومة** (Zero Trust): التحقق الصريح من كل طلب، وأقل صلاحية ممكنة لأقصر مدة، وافتراض الاختراق، وعدم منح
الثقة بسبب موقع الشبكة. ثم نصنّف الضوابط حسب **الفئة**: تقنية، إدارية، تشغيلية، مادية/بيئية، وحسب **النوع**: وقائية،
رادعة، كاشفة، تصحيحية، تعويضية، توجيهية، ونوضح أن الضابط التعويضي يحتاج توثيق الفجوة وقبول المخاطر من مسؤول. في الهدف
1.2 نشرح **إدارة التغيير** كعملية أمنية: مجلس استشاري للتغيير (CAB) وعملية الموافقة، والملكية وأصحاب المصلحة، وتحليل
الأثر ونتائج الاختبار، وخطة التراجع (Backout) أو المضي للأمام (Fail forward) بقرار موافق عليه، ونافذة الصيانة
وإجراءات التشغيل القياسية؛ ثم الآثار التقنية: قوائم السماح والمنع، والأنشطة المقيدة، وفترات التوقف، وإعادة تشغيل
الخدمة أو التطبيق، والتطبيقات القديمة، والاعتماديات؛ وتحديث المخططات والسياسات والإجراءات، واستخدام **التحكم في
الإصدارات** (Git) للمراجعة والتتبع والتراجع. في الهدف 1.3 نشرح **البنية التحتية للمفتاح العام (PKI)**: المفتاح العام
والخاص وحفظ المفاتيح لدى طرف أمين (Key escrow) لمفاتيح التشفير فقط، والشهادات وجهات الإصدار، وقوائم الإلغاء CRL
وبروتوكول OCSP، والشهادات الموقعة ذاتياً والصادرة من طرف ثالث، وجذر الثقة، وطلب توقيع الشهادة CSR، والشهادات
الشاملة (Wildcard). ثم **التشفير** المتماثل وغير المتماثل والهجين، ومستوياته: القرص الكامل والقسم والمجلد والملف
وقاعدة البيانات والسجل، وتشفير النقل وتبادل المفاتيح (ECDHE) والسرية الأمامية، والخوارزميات وطول المفتاح؛ و**التوقيع
الرقمي**، و**الملح** (Salting) مع تمديد المفتاح لكلمات المرور، والأدوات (OpenSSL وTPM وHSM وKMS والجيب الآمن)،
و**التمويه** (الإخفاء الجزئي والترميز والتوكنة وإخفاء البيانات داخل الصور)، و**خوارزميات التجزئة** وحالة MD5 وSHA-1
وSHA-2 وSHA-3. تحتوي الوحدة على ثلاثة عشر معملاً بثلاثة مستويات تُنفَّذ بأدوات مجانية وببيانات اصطناعية فقط.
