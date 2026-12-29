# Module 01 — Essential Security Principles

**Scope:** Exam — Cisco CCST Cybersecurity 100-160, domain 1.0 Essential Security Principles.

This is the first module of the security track and assumes **no previous security knowledge**. It builds the
vocabulary used everywhere else: what a vulnerability, threat, exploit and risk are; how attackers get in (attack
vectors) and why they attack; how defenders reduce risk (hardening, defense-in-depth, the CIA triad); which
threats a support technician meets every week (malware, ransomware, phishing, DoS, insiders, APTs); how access is
controlled (AAA, RADIUS, MFA, password policies); and how encryption, hashing, certificates and PKI protect data
in transit, at rest and in use.

## Learning Objectives

After this module you can:

- Define **vulnerability, threat, exploit and risk**, and tell them apart in a real scenario.
- List common **attack vectors** and match each to a control; explain **hardening** and **defense-in-depth**.
- Explain **confidentiality, integrity and availability (CIA)** with an attack and a control for each.
- Describe the **types of attackers**, their **reasons for attacks**, and the **code of ethics** a security
  professional follows.
- Explain **malware, ransomware, denial of service, botnets, social engineering** (tailgating, phishing, spear
  phishing, vishing, smishing and others), **physical attacks, man-in-the-middle, IoT vulnerabilities, insider
  threats** and **Advanced Persistent Threats (APT)**.
- Explain **authentication, authorization and accounting (AAA)**, **RADIUS**, **multifactor authentication (MFA)**
  and **password policies**, and configure them on Linux and Cisco IOS in a lab.
- Explain the **types of encryption** (symmetric, asymmetric), **hashing**, **certificates** and **PKI**; tell
  **strong from weak algorithms**; choose encryption for **data in transit, at rest and in use**; and name the
  **protocols that use encryption**.

## Exam Mapping

| Objective (CCST Cybersecurity 100-160) | Covered in | Labs |
|---|---|---|
| 1.1 Define essential security principles: vulnerabilities, threats, exploits, and risks; attack vectors; hardening; defense-in-depth; CIA; types of attackers; reasons for attacks; code of ethics | [Security vocabulary](#security-vocabulary-vulnerability-threat-exploit-risk), [Attack vectors](#attack-vectors), [Hardening and defense-in-depth](#hardening-and-defense-in-depth), [CIA](#the-cia-triad), [Attackers](#types-of-attackers-and-reasons-for-attacks), [Ethics](#code-of-ethics) | 01-01, 01-05, 01-08, 01-10 |
| 1.2 Explain common threats and vulnerabilities: malware, ransomware, DoS, botnets, social engineering (tailgating, spear phishing, phishing, vishing, smishing, etc.), physical attacks, MITM, IoT vulnerabilities, insider threats, APT | [Common threats](#common-threats-and-vulnerabilities) | 01-02, 01-05, 01-08 |
| 1.3 Explain access management principles: AAA; RADIUS; MFA; password policies | [Access management](#access-management-aaa-radius-mfa-password-policies) | 01-03, 01-06, 01-09 |
| 1.4 Explain encryption methods and applications: types of encryption, hashing, certificates, PKI; strong vs. weak algorithms; states of data (in transit, at rest, in use); protocols that use encryption | [Encryption](#encryption-hashing-certificates-and-pki) | 01-04, 01-07, 01-10 |

## Key Concepts

### Security vocabulary: vulnerability, threat, exploit, risk

| Term | Definition | Example (a small office file server) |
|---|---|---|
| **Asset** | Anything of value: data, systems, people, reputation | Customer contract files |
| **Vulnerability** | A weakness that could be used to cause harm | SMB service unpatched; admin password `admin` |
| **Threat** | Any potential cause of harm (a person, event or code) | A ransomware gang; a flood; a careless employee |
| **Threat actor** | The person or group behind a threat | Financially motivated criminals |
| **Exploit** | The code or technique that actually uses a vulnerability | A public exploit for the SMB bug; a guessed password |
| **Risk** | The likelihood that a threat exploits a vulnerability, combined with the impact | "High: likely and would stop billing for a week" |
| **Control / countermeasure** | Anything that reduces risk | Patch, MFA, backups, firewall rule, training |

A simple qualitative formula you can reuse in every lab: **Risk = Likelihood × Impact**, each scored 1–5.
A vulnerability with no matching threat, or an asset with no value, carries little risk. A **zero-day** is a
vulnerability that has no patch yet (the vendor has had "zero days" to fix it).

```mermaid
flowchart LR
    TA["Threat actor"] -->|uses| EX["Exploit"]
    EX -->|targets| V["Vulnerability"]
    V -->|in| AS["Asset"]
    AS --> R["Risk = likelihood x impact"]
    C["Controls<br/>(patch, MFA, backup, firewall)"] -.->|reduce| R
```

### Attack vectors

An **attack vector** is the path or method an attacker uses to reach a target. The **attack surface** is the sum of
all vectors an organisation exposes.

| Vector | Example | Typical control |
|---|---|---|
| Email | Phishing link, malicious attachment | Mail filtering, awareness training, MFA |
| Web | Drive-by download, vulnerable web app | Patching, web filtering, WAF |
| Remote access | Exposed RDP/SSH with weak passwords | VPN + MFA, no direct exposure |
| Unpatched software | Known CVE in a service | Patch management |
| Weak or default credentials | `admin/admin` on a camera | Password policy, change defaults |
| Removable media | Infected USB stick | Device control, autorun disabled |
| Wireless | Open or WEP Wi-Fi, rogue AP | WPA3/WPA2-AES, WIDS |
| Supply chain | Compromised software update or vendor | Vendor assessment, code signing |
| Physical | Tailgating into the wiring closet | Badges, locks, CCTV |
| Insider | Employee copies data before leaving | Least privilege, DLP, logging |
| Misconfiguration | Public cloud storage bucket | Configuration baselines, audits |

### Hardening and defense-in-depth

**Hardening** reduces the attack surface of a single system:

- Remove or disable unused services, ports, accounts and software.
- Change default passwords and default settings; rename or disable default admin accounts where possible.
- Patch the OS, applications and firmware.
- Apply **least privilege** to users and services.
- Turn on host firewalls, logging and secure protocols (SSH instead of Telnet, HTTPS instead of HTTP).
- Follow a published baseline (for example the CIS Benchmarks or vendor hardening guides) and verify it.

**Defense-in-depth** (layered security) assumes any single control can fail, so several independent layers protect
the asset. An attacker must defeat all of them.

```mermaid
flowchart TB
    P["Policies, procedures, awareness"] --> PH["Physical: locks, badges, CCTV"]
    PH --> PE["Perimeter: firewall, email/web filtering"]
    PE --> N["Network: segmentation, ACLs, IDS/IPS, NAC"]
    N --> H["Host: hardening, patching, EDR/antivirus, host firewall"]
    H --> A["Application: secure coding, authentication, input validation"]
    A --> D["Data: encryption, backups, access control"]
```

Controls are often grouped by **type** — administrative (policies, training), technical (firewalls, encryption),
physical (locks) — and by **function** — preventive, detective, corrective, deterrent, compensating.

### The CIA triad

| Principle | Meaning | Attack against it | Controls |
|---|---|---|---|
| **Confidentiality** | Only authorised people can read the data | Eavesdropping, data theft, shoulder surfing | Encryption, access control, MFA |
| **Integrity** | Data is accurate and has not been changed without authorisation | Tampering, MITM modification, unauthorised edits | Hashing, digital signatures, change control, file integrity monitoring |
| **Availability** | Systems and data are usable when needed | DoS/DDoS, ransomware, hardware failure | Redundancy, backups, DDoS protection, patching |

Related ideas you will meet: **authenticity** (data really comes from the claimed source) and **non-repudiation**
(a sender cannot deny sending — provided by digital signatures).

### Types of attackers and reasons for attacks

| Attacker type | Skill / resources | Typical reason |
|---|---|---|
| **Script kiddie** (unskilled attacker) | Low; uses others' tools | Curiosity, notoriety, fun |
| **Hacktivist** | Low–medium | Political or social cause; defacement, leaks, DDoS |
| **Organised cybercriminals** | Medium–high; run as a business | Money: ransomware, fraud, data sale |
| **Nation-state / state-sponsored** | Very high; long-term funding | Espionage, sabotage, strategic advantage (often APTs) |
| **Insider** (malicious or negligent) | Has legitimate access | Revenge, money, mistakes |
| **Competitors** | Varies | Industrial espionage |
| **Cyberterrorists** | Varies | Fear, disruption of critical infrastructure |

Hat colours describe authorisation, not skill: **white hat** (authorised, ethical), **black hat** (unauthorised,
malicious), **gray hat** (unauthorised but claims good intent — still illegal).

Reasons (motivations) to remember: **financial gain, espionage, political/ideological beliefs, revenge, disruption
or chaos, notoriety/thrill, and war/military advantage**.

### Code of ethics

Security professionals have powerful skills and privileged access, so they follow a code of ethics. Professional
bodies publish codes (for example the ISC2 Code of Ethics, whose canons are to protect society, act honorably,
provide diligent and competent service, and advance the profession). Practical rules every lab in this track
follows:

1. **Written authorisation first** — never test, scan or access a system without explicit permission and a defined
   scope.
2. **Do no harm** — avoid actions that damage availability or data; stop if you go out of scope.
3. **Confidentiality** — protect data you see during your work; report it only to the people entitled to it.
4. **Honesty** — report findings accurately, including your own mistakes.
5. **Responsible disclosure** — report vulnerabilities to the owner/vendor and give them time to fix them.
6. **Obey the law** and the organisation's policies.

### Common threats and vulnerabilities

#### Malware

**Malware** is any software written to harm or abuse a system.

| Type | Behaviour |
|---|---|
| **Virus** | Attaches to a host file and needs a user action to run and spread |
| **Worm** | Spreads by itself across the network using a vulnerability |
| **Trojan** | Pretends to be useful software but carries a hidden payload |
| **Remote access trojan (RAT) / backdoor** | Gives the attacker remote control |
| **Spyware / keylogger** | Secretly collects activity, keystrokes, passwords |
| **Adware** | Shows unwanted ads; often bundled |
| **Rootkit** | Hides itself and other malware deep in the OS or firmware |
| **Logic bomb** | Runs when a condition is met (a date, an account deleted) |
| **Fileless malware** | Lives in memory and abuses built-in tools such as PowerShell |

#### Ransomware

**Ransomware** encrypts files (and often first steals them — "double extortion") and demands payment for the key.
It attacks **availability** (and confidentiality if data is leaked). Best defenses: offline/immutable backups that
are **tested by restoring**, patching, MFA on remote access, least privilege, email filtering and EDR.

#### Denial of service and botnets

- **Denial of service (DoS)** — makes a service unavailable, from one source.
- **Distributed DoS (DDoS)** — the same from many sources at once, usually a botnet.
- Categories: **volumetric** (fill the bandwidth, e.g. UDP floods, amplification), **protocol** (exhaust state
  tables, e.g. TCP SYN flood), **application layer** (many expensive HTTP requests).
- A **botnet** is a network of compromised devices ("bots" or "zombies") controlled by an attacker through
  **command and control (C2)** servers. Botnets send spam, run DDoS, steal credentials and mine cryptocurrency.

#### Social engineering

Social engineering manipulates **people** instead of technology.

| Attack | How it works |
|---|---|
| **Phishing** | Mass email that imitates a trusted sender to steal credentials or deliver malware |
| **Spear phishing** | Phishing aimed at a specific person or group, using personal details |
| **Whaling** | Spear phishing of executives |
| **Vishing** | Voice phishing — a phone call ("this is IT support, read me the code") |
| **Smishing** | SMS/text-message phishing |
| **Pretexting** | Inventing a believable story (pretext) to obtain information |
| **Baiting** | Leaving an infected USB stick labelled "Salaries 2026" |
| **Quid pro quo** | Offering a service ("free tech support") in exchange for access |
| **Tailgating / piggybacking** | Following an authorised person through a secure door (piggybacking: with their consent) |
| **Shoulder surfing** | Watching someone type a password or PIN |
| **Dumpster diving** | Searching rubbish for documents and devices |
| **Business email compromise (BEC)** | Impersonating a manager or supplier to redirect payments |

Defenses: awareness training and simulated exercises, a simple reporting button/process, call-back verification
for payment changes, MFA, badges and mantraps for physical entry, shredding.

#### Physical attacks

Theft of laptops and drives, hardware keyloggers, malicious USB devices, tampering with network jacks or wiring
closets, card cloning, and destruction. Controls: locks, badges, CCTV, cable locks, full-disk encryption, port
security/NAC on wall jacks, visitor logs.

#### Man-in-the-middle (MITM)

The attacker secretly relays — and can read or modify — traffic between two parties. Methods: **ARP spoofing**,
rogue DHCP or Wi-Fi access points ("evil twin"), DNS spoofing, malicious proxies. Defenses: encryption with
certificate validation (TLS, SSH, IPsec, WPA3), DHCP snooping and Dynamic ARP Inspection on switches, HSTS.

#### IoT vulnerabilities

Internet of Things devices (cameras, printers, smart TVs, sensors) often have **default or hard-coded passwords**,
rarely-patched firmware, insecure protocols (Telnet, HTTP, unauthenticated MQTT) and no logging. The 2016 Mirai
botnet built large DDoS capacity mainly from IoT devices with default credentials. Controls: inventory, change
defaults, update firmware, put IoT on its own VLAN with restrictive ACLs, disable UPnP.

#### Insider threats

A threat from people with legitimate access: **malicious** (sabotage, theft), **negligent** (mistakes, clicking
phishing) or **compromised** (an attacker uses their account). Controls: least privilege, separation of duties,
logging and review, DLP, prompt account removal at off-boarding.

#### Advanced Persistent Threat (APT)

A well-funded, skilled (often state-sponsored) group that gains access and **stays hidden for a long time** to
steal data or prepare sabotage. APTs move slowly and quietly: initial access (often spear phishing) →
persistence → privilege escalation → lateral movement → collection → exfiltration. Detection relies on
monitoring, anomaly detection and threat intelligence rather than signatures alone.

### Access management: AAA, RADIUS, MFA, password policies

#### AAA

| Component | Question | Example |
|---|---|---|
| **Authentication** | Who are you? | Username + password + one-time code |
| **Authorization** | What are you allowed to do? | Help-desk group may reset passwords but not change firewall rules |
| **Accounting** | What did you do, and when? | Log: `alice logged in 09:02, ran 'reload', logged out 09:15` |

Authentication factors:

| Factor | Examples |
|---|---|
| Something you **know** | Password, PIN, security question |
| Something you **have** | Phone authenticator app, hardware token, smart card, FIDO2 security key |
| Something you **are** | Fingerprint, face, iris (biometrics) |
| Somewhere you are / something you do (contextual) | Location, typing pattern |

Authorization principles: **least privilege**, **need to know**, **separation of duties** and **role-based access
control (RBAC)** — permissions are given to roles, users join roles.

#### RADIUS (and TACACS+ for comparison)

**RADIUS** (Remote Authentication Dial-In User Service, RFC 2865/2866) is the standard protocol between a
**network access server** (switch, wireless controller, VPN gateway, router — the RADIUS *client*) and a central
**RADIUS server** (FreeRADIUS, Cisco ISE, Microsoft NPS) that checks the user against a database or directory.

```mermaid
sequenceDiagram
    participant U as User
    participant NAS as Switch / VPN / Router (RADIUS client)
    participant RS as RADIUS server
    U->>NAS: username + password
    NAS->>RS: Access-Request (UDP 1812, password hidden with shared secret)
    RS-->>NAS: Access-Accept (+ attributes, e.g. privilege) or Access-Reject
    NAS-->>U: login allowed or denied
    NAS->>RS: Accounting-Request Start/Stop (UDP 1813)
```

| | RADIUS | TACACS+ |
|---|---|---|
| Transport | UDP 1812 (auth), 1813 (accounting); old ports 1645/1646 | TCP 49 |
| Encryption | Only the password attribute is obscured | Entire payload encrypted |
| AAA separation | Authentication and authorization combined | Separate authentication, authorization, accounting |
| Typical use | Network access: Wi-Fi 802.1X, VPN, NAC | Device administration (command authorization) |
| Standard | Open IETF standard | Cisco-originated, documented in RFC 8907 |

The RADIUS client and server share a **shared secret**; a wrong secret is the most common RADIUS fault.

#### Multifactor authentication (MFA)

MFA requires factors from **two or more different categories**. A password plus a security question is still single
factor (both are "know"). Common second factors: TOTP authenticator apps (RFC 6238, 30-second codes), push
notifications, SMS codes (weaker: SIM swapping and smishing), hardware tokens and FIDO2/WebAuthn keys
(phishing-resistant). Watch for **MFA fatigue** attacks (spamming push requests until the user accepts) — number
matching mitigates them.

#### Password policies

| Setting | Purpose | Typical modern guidance |
|---|---|---|
| Minimum length | Resist guessing and cracking | Long passphrases; NIST SP 800-63B rev. 4 sets 15 characters when the password is the only factor and 8 when it is part of MFA |
| Complexity rules | Mix of character classes | Modern NIST guidance says do **not** force composition rules; length matters more |
| Blocklist | Reject known-breached and common passwords | Check against a list of compromised passwords |
| History | Prevent re-use of recent passwords | Remember the last N passwords |
| Maximum age / expiration | Force periodic change | NIST: change only on evidence of compromise; many organisations still set 90 days |
| Lockout threshold | Slow online guessing | Lock or delay after N failures (e.g. 5–10) |
| Storage | Protect stored passwords | Salted, slow hashes (bcrypt, scrypt, Argon2, PBKDF2) |
| Password managers | Allow unique long passwords | Encourage them |

Exams sometimes still expect the "classic" policy (complexity + expiration + history + lockout); know both and
recognise which one the question describes.

### Encryption, hashing, certificates and PKI

#### Types of encryption

| | Symmetric | Asymmetric (public key) |
|---|---|---|
| Keys | One shared secret key | Key pair: public key (shared) + private key (kept secret) |
| Speed | Fast — used for bulk data | Slow — used for key exchange and signatures |
| Problem | Securely sharing the key | Trusting that a public key really belongs to someone (→ PKI) |
| Strong examples | AES-128/256 (GCM mode), ChaCha20-Poly1305 | RSA ≥ 2048 bits, ECC (ECDSA/ECDH P-256, Ed25519/X25519) |
| Weak / obsolete | DES, 3DES, RC4, Blowfish | RSA ≤ 1024 bits, DH groups 1/2/5 |

Real protocols are **hybrid**: asymmetric cryptography (e.g. ECDHE) agrees a session key, then symmetric encryption
(e.g. AES-GCM) protects the data. **Encryption** is reversible with the key; **encoding** (Base64) is not security at
all — anyone can decode it.

Asymmetric uses to remember:

- Encrypt **to** someone with **their public key**; only their private key decrypts (confidentiality).
- **Sign** with **your private key**; anyone verifies with your public key (integrity, authenticity,
  non-repudiation).

#### Hashing

A **hash function** turns any input into a fixed-length digest. It is **one-way** (cannot be reversed) and a tiny
change in input changes the whole digest (avalanche effect). Uses: integrity checks of downloads, digital
signatures, password storage, HMAC message authentication.

| Algorithm | Digest | Status |
|---|---|---|
| MD5 | 128 bits | **Broken** (practical collisions) — not for security |
| SHA-1 | 160 bits | **Broken** (collisions demonstrated 2017) — deprecated |
| SHA-256 / SHA-384 / SHA-512 (SHA-2) | 256/384/512 bits | Strong |
| SHA-3 | variable | Strong |
| bcrypt, scrypt, Argon2, PBKDF2 | — | Deliberately slow, **salted** password hashing |

A **salt** is a random value stored with each password hash so that identical passwords get different hashes and
pre-computed (rainbow) tables are useless.

#### Certificates and PKI

A **digital certificate** (X.509) binds a **public key** to an **identity** and is signed by a **Certificate
Authority (CA)**. It contains: subject, Subject Alternative Names (SAN — the DNS names it is valid for), issuer,
validity dates, serial number, public key, key usage, and the CA's signature.

**Public Key Infrastructure (PKI)** is the set of roles, policies and systems that issue, manage and revoke
certificates:

```mermaid
flowchart TB
    ROOT["Root CA<br/>(self-signed, offline, in trust stores)"] -->|signs| INT["Intermediate / issuing CA"]
    INT -->|signs| LEAF["Server certificate<br/>CN/SAN: www.example.com"]
    CL["Client / browser"] -->|"validates chain, dates, name, revocation (CRL/OCSP)"| LEAF
    CL -.->|trusts| ROOT
```

| PKI term | Meaning |
|---|---|
| CSR (Certificate Signing Request) | Request with the public key and identity, sent to a CA |
| Registration Authority (RA) | Verifies the requester's identity for the CA |
| Chain of trust | Leaf → intermediate → root that the client already trusts |
| CRL / OCSP | Ways to check whether a certificate was **revoked** before it expired |
| Self-signed certificate | Signed by its own key — encrypts but proves no identity unless explicitly trusted |
| Wildcard certificate | `*.example.com` — one level of subdomains |

#### Strong versus weak algorithms

| Purpose | Use (strong) | Avoid (weak) |
|---|---|---|
| Symmetric encryption | AES-GCM 128/256, ChaCha20-Poly1305 | DES, 3DES, RC4, AES-ECB mode |
| Key exchange | ECDHE, DHE ≥ 2048 bits | Static RSA key exchange, DH ≤ 1024 bits |
| Signatures / public keys | RSA ≥ 2048 (3072+ for long life), ECDSA P-256+, Ed25519 | RSA 1024, DSA 1024 |
| Hash / integrity | SHA-256+, SHA-3, HMAC-SHA-256 | MD5, SHA-1 |
| Password storage | Argon2id, scrypt, bcrypt, PBKDF2 (high iteration count) | Unsalted MD5/SHA-1, plaintext, reversible encryption |
| Protocol versions | TLS 1.2 (good ciphers), TLS 1.3, SSHv2, WPA3/WPA2-AES, SNMPv3 authPriv | SSL 2/3, TLS 1.0/1.1, SSHv1, WEP, WPA-TKIP, Telnet, SNMPv1/v2c |

Strength depends on algorithm **and** key length **and** mode **and** correct implementation and key management.

#### States of data and appropriate encryption

| State | Where the data is | Threats | Appropriate protection |
|---|---|---|---|
| **Data in transit** (in motion) | Crossing a network | Sniffing, MITM | TLS (HTTPS), SSH/SFTP, IPsec/WireGuard VPN, WPA3/WPA2 |
| **Data at rest** | Stored on disk, USB, backup, database, cloud | Theft of device or media | Full-disk encryption (BitLocker, LUKS, FileVault), file/database encryption, encrypted backups |
| **Data in use** | Being processed in RAM/CPU | Memory scraping, malicious admins | Access control, memory protection, trusted execution environments / confidential computing, (homomorphic encryption — emerging) |

#### Protocols that use encryption

| Protocol | Port | Replaces / protects | Encryption |
|---|---|---|---|
| HTTPS (HTTP over TLS) | TCP 443 | HTTP (80) | TLS |
| SSH / SCP / SFTP | TCP 22 | Telnet (23), FTP (21), rcp | SSH |
| FTPS | TCP 990 (implicit) / 21 + AUTH TLS | FTP | TLS |
| SMTP submission with STARTTLS / SMTPS | TCP 587 / 465 | SMTP | TLS |
| IMAPS / POP3S | TCP 993 / 995 | IMAP (143) / POP3 (110) | TLS |
| LDAPS | TCP 636 | LDAP (389) | TLS |
| DNS over TLS / DNS over HTTPS | TCP 853 / 443 | DNS (53) | TLS |
| IPsec (IKE + ESP) | UDP 500/4500, IP protocol 50 | Any IP traffic (VPN) | AES, SHA-2, DH |
| WireGuard | UDP (commonly 51820) | VPN | ChaCha20-Poly1305, Curve25519 |
| RDP with TLS/NLA | TCP 3389 | Remote desktop | TLS |
| SNMPv3 (authPriv) | UDP 161/162 | SNMPv1/v2c | AES + HMAC-SHA |
| WPA2 / WPA3 | — (Wi-Fi) | WEP, open Wi-Fi | AES-CCMP / GCMP, SAE |

## Configuration Reference

These snippets are used in the labs. Run them only on lab VMs.

### Hardening a Linux server (Ubuntu)

```bash
# List listening sockets and the processes behind them (attack surface)
sudo ss -tulpn
# Disable a service you do not need
sudo systemctl disable --now cups.service
# Host firewall: deny inbound by default, allow SSH from the management subnet only
sudo ufw default deny incoming
sudo ufw allow from 10.10.99.0/24 to any port 22 proto tcp
sudo ufw enable
# Automatic security updates
sudo apt install unattended-upgrades && sudo dpkg-reconfigure -plow unattended-upgrades
```

### Password policy on Linux (PAM)

```bash
sudo apt install libpam-pwquality
# /etc/security/pwquality.conf
#   minlen = 15
#   dictcheck = 1
#   usercheck = 1
# /etc/security/faillock.conf
#   deny = 5
#   unlock_time = 900
sudo chage -M 90 -m 1 -W 14 alice   # max age, min age, warning days
sudo chage -l alice
```

### RADIUS (FreeRADIUS) and Cisco IOS AAA

```text
# /etc/freeradius/3.0/clients.conf
client lab-r1 {
    ipaddr = 10.10.99.1
    secret = CHANGE_ME_LAB_ONLY
}
```

```text
aaa new-model
radius server FREERADIUS
 address ipv4 10.10.99.10 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
aaa group server radius RAD-GROUP
 server name FREERADIUS
aaa authentication login VTY-AUTH group RAD-GROUP local
aaa authorization exec VTY-AUTH group RAD-GROUP local
aaa accounting exec default start-stop group RAD-GROUP
```

### MFA with TOTP for SSH (Linux)

```bash
sudo apt install libpam-google-authenticator
google-authenticator -t -d -f -r 3 -R 30 -w 3      # run as the user, scan the QR code
# /etc/pam.d/sshd:   auth required pam_google_authenticator.so
# /etc/ssh/sshd_config.d/50-mfa.conf:
#   KbdInteractiveAuthentication yes
#   AuthenticationMethods publickey,keyboard-interactive
```

### Encryption and hashing with OpenSSL

```bash
sha256sum report.pdf                                   # integrity digest
openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -in secret.txt -out secret.enc   # symmetric (prompts for passphrase)
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out alice.key       # asymmetric key pair
openssl pkey -in alice.key -pubout -out alice.pub
openssl dgst -sha256 -sign alice.key -out report.sig report.pdf                   # sign
openssl dgst -sha256 -verify alice.pub -signature report.sig report.pdf           # verify
openssl x509 -in server.crt -noout -subject -issuer -dates -ext subjectAltName    # inspect a certificate
openssl s_client -connect www.example.com:443 -tls1_3 </dev/null                  # test TLS (lab server)
```

## Verification Commands

| Command | What it proves |
|---|---|
| `ss -tulpn` | Which services listen on which ports — compare with the hardening baseline |
| `sudo ufw status verbose` / `sudo nft list ruleset` | The host firewall default policy and allowed ports |
| `nmap -sV <lab-host>` (from the lab tester VM) | The attack surface as an attacker sees it |
| `radtest <user> <password> 127.0.0.1 0 <secret>` | FreeRADIUS answers Access-Accept / Access-Reject |
| `sudo freeradius -X` | Debug mode: shows each request, which module matched and why it was rejected |
| `show aaa servers` / `debug radius authentication` (IOS) | Router reaches the RADIUS server; request/response flow |
| `faillock --user <name>` | Failed-login counter and lockout state |
| `chage -l <user>` | Password ageing values in force |
| `openssl x509 -noout -text -in <cert>` | Certificate fields, key size, signature algorithm, validity |
| `openssl verify -CAfile ca-chain.pem server.crt` | The chain of trust is complete and valid |
| `openssl s_client -connect host:443 -servername host` | Negotiated TLS version, cipher and certificate chain |
| `sha256sum -c SHA256SUMS` | Files match their published digests (integrity) |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| RADIUS login fails for everyone, server log shows nothing | Wrong IP/port or firewall blocks UDP 1812 | `tcpdump -ni any udp port 1812`; open the port; match `auth-port` |
| FreeRADIUS logs "Ignoring request from unknown client" | NAS IP not in `clients.conf` | Add the client with the source IP the NAS actually uses |
| Access-Reject with "Message-Authenticator invalid" / bad password for all users | Shared secret mismatch | Re-type the secret on both sides |
| TOTP codes always rejected | Clock skew between phone and server | `timedatectl` — enable NTP; allow a small window |
| User locked out after password change | Old password cached on a phone or mapped drive | `faillock --user <u> --reset`; find the source of failures in logs |
| Browser shows certificate warning | Name not in SAN, expired, or chain incomplete / CA not trusted | `openssl s_client -showcerts`; fix SAN, renew, send the intermediate |
| `openssl verify` says "unable to get local issuer certificate" | Intermediate CA missing from the chain file | Concatenate leaf + intermediate; trust the root |
| Hash of downloaded file does not match | File corrupted or tampered | Download again over HTTPS; compare with vendor's signed hash list |
| EICAR test not detected | Real-time protection off, or file stored inside an excluded path/archive | Check AV status and exclusions; re-test |

## Knowledge Check

**Q1.** A file server runs an unpatched SMB service. A criminal group publishes code that uses the flaw. Name the
vulnerability, the threat and the exploit.

<details><summary>Answer</summary>

Vulnerability: the unpatched SMB flaw. Threat: the criminal group (threat actor). Exploit: the published code that
uses the flaw. The risk is the likelihood that they use it against this server times the business impact.

</details>

**Q2.** Which CIA principle does a DDoS attack target, and which does a hash check protect?

<details><summary>Answer</summary>

DDoS targets **availability**. A hash check protects **integrity** by detecting changes.

</details>

**Q3.** What is the difference between phishing, spear phishing, vishing and smishing?

<details><summary>Answer</summary>

Phishing: mass fraudulent messages. Spear phishing: targeted at a specific person/group using personal details.
Vishing: by voice call. Smishing: by SMS/text message.

</details>

**Q4.** A user logs in with a password and then answers "What is your pet's name?". Is this MFA?

<details><summary>Answer</summary>

No. Both are "something you know" — one factor category. MFA needs factors from different categories, such as a
password plus a TOTP code from a phone (something you have).

</details>

**Q5.** Which protocol and ports does RADIUS use, and what does it encrypt?

<details><summary>Answer</summary>

UDP 1812 for authentication/authorization and 1813 for accounting (legacy 1645/1646). Only the user password
attribute is obscured using the shared secret; TACACS+ (TCP 49) encrypts the whole payload.

</details>

**Q6.** Why are MD5 and SHA-1 called weak, and what should replace them?

<details><summary>Answer</summary>

Practical collision attacks exist for both, so an attacker can create two different inputs with the same digest.
Use SHA-256 or stronger (SHA-2 family, SHA-3). For passwords use a slow salted function such as Argon2, scrypt,
bcrypt or PBKDF2.

</details>

**Q7.** Alice wants Bob to be sure a file came from her and was not modified. Which key does she use?

<details><summary>Answer</summary>

She signs the file's hash with **her private key**; Bob verifies with **Alice's public key**. This gives
integrity, authenticity and non-repudiation (not confidentiality).

</details>

**Q8.** Match each to a state of data: a laptop's SSD, a VPN tunnel, a spreadsheet open in RAM.

<details><summary>Answer</summary>

SSD: data at rest (full-disk encryption). VPN tunnel: data in transit (IPsec/WireGuard/TLS). Spreadsheet in RAM:
data in use (access control, memory protection, confidential computing).

</details>

**Q9.** An employee holds the badge door open for a stranger carrying boxes. What is the attack and the control?

<details><summary>Answer</summary>

Tailgating (piggybacking when the employee knowingly lets them in). Controls: awareness training, mantraps/turnstiles,
security guards, and a policy that every person badges in.

</details>

**Q10.** What makes an APT different from a typical ransomware attack?

<details><summary>Answer</summary>

An APT is persistent and stealthy: a skilled, well-funded (often state-sponsored) actor stays inside for months to
spy or prepare sabotage. Ransomware usually aims for quick, visible impact to get paid.

</details>

**Q11.** A penetration tester finds an open admin panel on a server outside the agreed scope. What does the code of
ethics require?

<details><summary>Answer</summary>

Do not test it. Stop, document what was seen without exploiting it, and report it to the client contact. Testing
outside written authorisation is unethical and may be illegal.

</details>

**Q12.** Why does a CA hierarchy keep the root CA offline?

<details><summary>Answer</summary>

If the root private key is stolen, every certificate below it becomes untrustworthy. Keeping it offline and using
an intermediate CA for day-to-day issuance limits exposure; a compromised intermediate can be revoked by the root.

</details>

## Labs

| Lab | Level | Objectives | Purpose |
|---|---|---|---|
| [Lab 01-01 — Security vocabulary, CIA and a first hardening baseline](labs/ccst-lab-01-01-cia-risk-hardening-baseline/README.md) | Fundamentals | 1.1 | Asset/risk register with vulnerabilities, threats, exploits and attack vectors; CIA mapping; measure and reduce the attack surface of an Ubuntu server; ethics agreement |
| [Lab 01-02 — Recognising malware and social engineering safely](labs/ccst-lab-01-02-malware-social-engineering-recognition/README.md) | Fundamentals | 1.2 | EICAR detection with ClamAV and Defender, analysing synthetic phishing/smishing/vishing samples and email headers, physical-attack walk-through |
| [Lab 01-03 — AAA basics: FreeRADIUS, password policy and TOTP MFA](labs/ccst-lab-01-03-aaa-radius-password-mfa-basics/README.md) | Fundamentals | 1.3 | First RADIUS server with radtest, PAM password policy and lockout, TOTP MFA for SSH, accounting log |
| [Lab 01-04 — Encryption and hashing with OpenSSL](labs/ccst-lab-01-04-openssl-encryption-hashing-basics/README.md) | Fundamentals | 1.4 | Hash, symmetric and asymmetric encryption, digital signatures, a self-signed certificate and TLS in transit |
| [Lab 01-05 — Defense-in-depth for a small web server](labs/ccst-lab-01-05-defense-in-depth-web-server/README.md) | Intermediate | 1.1, 1.2 | Threat model per attack vector, layered controls (firewall, SSH hardening, fail2ban, TLS, backups), before/after scans, DoS and brute-force resilience tests |
| [Lab 01-06 — Centralised AAA for network devices with RADIUS and MFA jump host](labs/ccst-lab-01-06-radius-aaa-network-devices-mfa/README.md) | Intermediate | 1.3 | IOSv router authenticates SSH admins against FreeRADIUS with group-based privilege, accounting and local fallback; MFA on the jump host |
| [Lab 01-07 — Building a two-tier PKI and protecting data in transit and at rest](labs/ccst-lab-01-07-two-tier-pki-data-states/README.md) | Intermediate | 1.4 | Offline root + issuing CA, server certificate with SAN, nginx TLS 1.2/1.3, CRL revocation, LUKS and GPG for data at rest |
| [Lab 01-08 — Threat simulation drill: ransomware, botnet beacon, IoT and insider](labs/ccst-lab-01-08-threat-simulation-drill/README.md) | Advanced | 1.1, 1.2 | Harmless simulations detected with auditd, tshark and logs; ransomware recovery from backup; attacker profiling and APT kill-chain report |
| [Lab 01-09 — AAA troubleshooting: six layered faults across RADIUS, MFA and password policy](labs/ccst-lab-01-09-aaa-troubleshooting/README.md) | Advanced | 1.3 | Multi-fault hunt: legacy ports, unknown client, shared-secret drift, accounting not applied, TOTP clock skew, lockout loop from a stale credential |
| [Lab 01-10 — Cryptography audit: weak vs strong algorithms and protocols](labs/ccst-lab-01-10-crypto-audit-weak-vs-strong/README.md) | Advanced | 1.4, 1.1 | TLS configuration audit with nmap/testssl, password-hash strength test with hashcat on self-created hashes, protocol encryption verification and remediation report |

### References

- Cisco CCST Cybersecurity exam page: <https://www.cisco.com/site/us/en/learn/training-certifications/exams/ccst-cybersecurity.html>
- NIST SP 800-63B — Digital Identity Guidelines (authentication): <https://pages.nist.gov/800-63-4/sp800-63b.html>
- NIST SP 800-57 Part 1 — Recommendation for Key Management: <https://csrc.nist.gov/pubs/sp/800/57/pt1/r5/final>
- NIST SP 800-131A — Transitioning the Use of Cryptographic Algorithms and Key Lengths: <https://csrc.nist.gov/pubs/sp/800/131/a/r2/final>
- RFC 2865 RADIUS, RFC 2866 RADIUS Accounting: <https://www.rfc-editor.org/rfc/rfc2865>, <https://www.rfc-editor.org/rfc/rfc2866>
- RFC 6238 TOTP: <https://www.rfc-editor.org/rfc/rfc6238>
- RFC 8446 TLS 1.3: <https://www.rfc-editor.org/rfc/rfc8446>
- ISC2 Code of Ethics: <https://www.isc2.org/ethics>
- EICAR test file: <https://www.eicar.org/download-anti-malware-testfile/>

## ملخص بالعربية

هذه الوحدة هي نقطة البداية في مسار الأمن السيبراني ولا تفترض أي معرفة سابقة. نتعلم أولاً المفردات الأساسية:
**الثغرة (Vulnerability)** هي نقطة ضعف، و**التهديد (Threat)** هو أي مصدر محتمل للضرر، و**الاستغلال (Exploit)**
هو الأداة أو الطريقة التي تستخدم الثغرة فعلياً، و**الخطر (Risk)** هو احتمال حدوث الضرر مضروباً في حجم أثره.
ثم نتعرف على **نواقل الهجوم (Attack vectors)** مثل البريد الإلكتروني والويب وكلمات المرور الضعيفة والوسائط
القابلة للإزالة، وعلى **تقوية الأنظمة (Hardening)** بإزالة الخدمات غير الضرورية وتغيير الإعدادات الافتراضية
والتحديث المستمر، وعلى مبدأ **الدفاع المتعدد الطبقات (Defense-in-depth)** حيث لا نعتمد على وسيلة حماية واحدة.
مثلث **CIA** يعني السرية (Confidentiality) والسلامة (Integrity) والإتاحة (Availability). ندرس أنواع المهاجمين
(الهواة، الناشطون السياسيون، العصابات الإجرامية، الجهات المدعومة من دول، المطلعون من الداخل) ودوافعهم (المال،
التجسس، الأيديولوجيا، الانتقام)، و**أخلاقيات المهنة**: لا اختبار بدون إذن مكتوب، وعدم الإضرار، والحفاظ على
السرية، والإفصاح المسؤول. في التهديدات الشائعة نشرح البرمجيات الخبيثة (Malware) وبرامج الفدية (Ransomware)
وهجمات حجب الخدمة (DoS/DDoS) وشبكات البوت (Botnets) والهندسة الاجتماعية بأنواعها (Phishing وSpear phishing
وVishing وSmishing وTailgating)، والهجمات المادية، وهجوم الرجل في المنتصف (MITM)، وثغرات أجهزة إنترنت الأشياء
(IoT)، والتهديد الداخلي، والتهديدات المتقدمة المستمرة (APT). في إدارة الوصول نشرح **AAA** (التحقق من الهوية،
والتفويض، والمحاسبة)، وبروتوكول **RADIUS** على المنافذ UDP 1812/1813، والمصادقة متعددة العوامل (MFA)، وسياسات
كلمات المرور الحديثة التي تركز على الطول وقوائم الحظر. وأخيراً التشفير: المتماثل (AES) وغير المتماثل (RSA وECC)،
ودوال التجزئة (SHA-256، مع تجنب MD5 وSHA-1)، والشهادات الرقمية والبنية التحتية للمفاتيح العامة (PKI)، والفرق
بين الخوارزميات القوية والضعيفة، وحماية البيانات في حالاتها الثلاث: أثناء النقل (TLS وIPsec وSSH) وأثناء التخزين
(BitLocker وLUKS) وأثناء الاستخدام، والبروتوكولات التي تستخدم التشفير مثل HTTPS وSSH وSFTP وWPA3. جميع المعامل
تُنفَّذ في بيئة معزولة يملكها المتعلم فقط.
