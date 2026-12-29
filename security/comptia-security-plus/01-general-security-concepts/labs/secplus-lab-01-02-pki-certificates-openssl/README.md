# Lab 01-02 — PKI and Certificates with OpenSSL: Key Pairs, CSR, Self-Signed vs CA-Signed, Wildcard and Key Escrow

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-02-pki-certificates-openssl` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 60 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or WSL / macOS with OpenSSL 3 |
| Requirements | OpenSSL 3.0+ (free, preinstalled on Ubuntu 22.04/24.04) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.3 (1.3.a, 1.3.b, 1.3.f) |
| Validation status | `scripts/pki_basics.sh` and the `s_server`/`s_client` test were executed with OpenSSL 3.0.13 while writing the lab; the output in section 10 is real (serials and dates will differ) |

## 1. Objective

- Generate an asymmetric **key pair** and explain which half is shared (public key) and which never leaves the
  owner (private key) (1.3.a).
- Create a **self-signed** certificate and see why nobody trusts it automatically (1.3.b).
- Build a lab **certificate authority** whose self-signed root becomes the **root of trust**.
- Perform **CSR generation**, sign the CSR, and inspect the result, including a **wildcard** Subject Alternative
  Name and the limits of a wildcard (1.3.b).
- Encrypt with a public key and decrypt with the matching private key.
- Store a private key in **key escrow**, encrypted to an escrow officer, and recover it (1.3.a).
- Use OpenSSL as the Swiss-army **tool** of PKI work (1.3.f).

## 2. Scenario

Corp Example needs HTTPS for `intranet.corp.example.com` and for several internal apps under
`*.apps.corp.example.com`. Until the internal two-tier PKI (lab 01-06) is ready, the security team runs a single
lab root CA. Policy also says that keys for business-critical services are escrowed so that the business can
recover encrypted data if the service owner leaves.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| PKI01 | Ubuntu 24.04 VM (or any host with OpenSSL 3) | Acts as CA, server owner and escrow officer | Yes |

In production these three roles are separate people and separate machines; one VM keeps the lab short.

## 4. Topology

```mermaid
flowchart LR
    O["Server owner<br/>server.key + server.csr"] -- "CSR (public key + names)" --> CA["Lab root CA<br/>rootca.key / rootca.crt"]
    CA -- "server.crt (signed)" --> O
    O -- "server.key encrypted (CMS)" --> E["Escrow officer<br/>escrow-officer.key"]
    C["Client<br/>trusts rootca.crt"] -- "TLS 127.0.0.1:8443" --> O
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| PKI01 | lo | 127.0.0.1 | `openssl s_server` listens on tcp/8443 |

## 6. VLAN Table

Not applicable — single host lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/root-ca.cnf](configs/root-ca.cnf) | Root CA subject, `v3_root` and `v3_server` extension profiles |
| [configs/server-csr.cnf](configs/server-csr.cnf) | CSR subject and requested SANs |
| [scripts/pki_basics.sh](scripts/pki_basics.sh) | All steps of the lab, in order, in a work directory |

## 8. Implementation Steps

Run the whole script once to see the flow, then repeat each step by hand and answer the questions.

```bash
bash scripts/pki_basics.sh ~/pki-work      # creates ~/pki-work with umask 077
cd ~/pki-work
```

**Task 1 — Key pair.** `openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out server.key` and
`openssl pkey -in server.key -pubout -out server.pub`. Compare file permissions and sizes. *Question:* why is a
256-bit EC key considered roughly as strong as a 3072-bit RSA key?

**Task 2 — Self-signed certificate.** `openssl req -x509 -new -key server.key ... -out selfsigned.crt`, then
`openssl verify selfsigned.crt`. The verify fails with *error 18 self-signed certificate*: the issuer is the
subject itself, so trust must be configured manually on every client (certificate pinning or import).

**Task 3 — Root of trust.** Create `rootca.key` (RSA 3072) and the self-signed `rootca.crt` with
`basicConstraints=critical,CA:true` and `keyUsage=keyCertSign,cRLSign`. A root is self-signed too — the difference
is that clients *chose* to trust it (trust store, GPO, MDM). Explain why the root key should live offline.

**Task 4 — CSR generation.** `openssl req -new -key server.key -config configs/server-csr.cnf -out server.csr`.
Inspect it with `openssl req -in server.csr -noout -text`. The CSR contains the public key, the requested names and
a signature made with the private key (proof of possession) — never the private key.

**Task 5 — Sign the CSR.** `openssl x509 -req -in server.csr -CA rootca.crt -CAkey rootca.key -CAcreateserial
-days 397 -sha256 -extfile configs/root-ca.cnf -extensions v3_server -out server.crt`. Note that the CA decides the
extensions: `CA:false`, `extendedKeyUsage=serverAuth`, SANs.

**Task 6 — Validate the chain and the names.**

```bash
openssl verify -CAfile rootca.crt -verify_hostname intranet.corp.example.com server.crt
openssl verify -CAfile rootca.crt -verify_hostname hr.apps.corp.example.com server.crt     # wildcard match
openssl verify -CAfile rootca.crt -verify_hostname a.b.apps.corp.example.com server.crt   # fails: one label only
```

**Task 7 — Serve and test TLS.**

```bash
openssl s_server -accept 8443 -cert server.crt -key server.key -www &
openssl s_client -connect 127.0.0.1:8443 -servername intranet.corp.example.com \
  -CAfile rootca.crt -verify_hostname intranet.corp.example.com </dev/null | grep -E 'Verify return|Cipher is'
openssl s_client -connect 127.0.0.1:8443 </dev/null | grep 'Verify return'    # no trust anchor -> code 21
kill %1
```

**Task 8 — Public/private key encryption.** Encrypt `secret.txt` with `alice.pub` (`pkeyutl -encrypt`, OAEP) and
decrypt with `alice.key`. Try to decrypt with `server.key`: it fails. In practice asymmetric encryption protects
only a small symmetric key (hybrid encryption, see lab 01-03).

**Task 9 — Key escrow.** `openssl cms -encrypt -aes-256-cbc ... escrow-officer.crt` wraps `server.key` for the
escrow officer; `openssl cms -decrypt -inkey escrow-officer.key` recovers it. Discuss: escrow helps recovery and
lawful access, but the escrow store becomes a high-value target — protect it with split knowledge / M-of-N
control and logging.

## 9. Verification

| # | Success criterion | Command |
|---|---|---|
| 1 | `server.csr` self-signature verifies and shows two SANs | `openssl req -in server.csr -noout -verify -text` |
| 2 | `server.crt` issuer is the lab root, `CA:FALSE`, EKU serverAuth | `openssl x509 -in server.crt -noout -issuer -ext basicConstraints,extendedKeyUsage` |
| 3 | Chain verifies for `intranet` and `hr.apps`, fails for `a.b.apps` | Task 6 |
| 4 | `s_client` with the root shows `Verify return code: 0 (ok)`; without it code 21 | Task 7 |
| 5 | Escrowed key decrypts to a byte-identical `server.key` | `Recovered key matches: yes` |
| 6 | You can state for each file whether it is public or secret | Notes |

## 10. Expected Output

Real output (OpenSSL 3.0.13; serial numbers and dates differ on every run):

```text
=== 1. Asymmetric key pair: private key stays here, public key is shared ===
Public-Key: (256 bit)
NIST CURVE: P-256

=== 2. Self-signed certificate (issuer = subject, nobody vouches for it) ===
subject=CN = intranet.corp.example.com
issuer=CN = intranet.corp.example.com
CN = intranet.corp.example.com
error 18 at 0 depth lookup: self-signed certificate
error selfsigned.crt: verification failed

=== 3. Private root CA (the root of trust for this lab) ===
subject=C = US, O = Corp Example Lab, CN = Corp Example Lab Root CA
issuer=C = US, O = Corp Example Lab, CN = Corp Example Lab Root CA
X509v3 Basic Constraints: critical
    CA:TRUE
X509v3 Key Usage: critical
    Certificate Sign, CRL Sign

=== 4. Certificate signing request (CSR) generated by the server owner ===
Certificate request self-signature verify OK
subject=C = US, O = Corp Example Lab, CN = intranet.corp.example.com
                X509v3 Subject Alternative Name:
                    DNS:intranet.corp.example.com, DNS:*.apps.corp.example.com

=== 5. CA signs the CSR -> certificate with a wildcard SAN ===
subject=C = US, O = Corp Example Lab, CN = intranet.corp.example.com
issuer=C = US, O = Corp Example Lab, CN = Corp Example Lab Root CA
serial=1305BEC99F6FCAB29F1E4ABE9C1A243E8610422A
notBefore=Dec 29 22:34:19 2026 GMT
notAfter=Jan 30 22:34:19 2028 GMT
X509v3 Extended Key Usage:
    TLS Web Server Authentication
X509v3 Subject Alternative Name:
    DNS:intranet.corp.example.com, DNS:*.apps.corp.example.com

=== 6. Chain validation against the root of trust ===
server.crt: OK
server.crt: OK
server.crt: OK
error 62 at 0 depth lookup: hostname mismatch
error server.crt: verification failed

=== 7. Public key encrypts, only the private key decrypts (RSA example) ===
quarterly-figures-v3
pkeyutl: Error initializing context

=== 8. Key escrow: the server key is stored encrypted to the escrow officer's public key ===
-rw------- 801 server.key.escrow.p7m
Key is valid
Recovered key matches: yes
```

`s_client` (Task 7), real output:

```text
subject=C = US, O = Corp Example Lab, CN = intranet.corp.example.com
issuer=C = US, O = Corp Example Lab, CN = Corp Example Lab Root CA
New, TLSv1.3, Cipher is TLS_AES_256_GCM_SHA384
Server public key is 256 bit
Verify return code: 0 (ok)
---  (same server, client without -CAfile)
Verify return code: 21 (unable to verify the first certificate)
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Sign without `-extfile ... -extensions v3_server` | Browsers report `NET::ERR_CERT_COMMON_NAME_INVALID` although CN is right | `openssl x509 -noout -ext subjectAltName` shows nothing | Modern clients match SANs only, not the CN. Re-sign with the SAN extension |
| T2 | Sign `server.csr` with `alice.key` as `-CAkey` | `openssl verify` → *certificate signature failure* | Compare `openssl x509 -noout -pubkey -in rootca.crt` with `openssl pkey -pubout -in alice.key` | The CA key does not match the CA certificate. Use the key that belongs to the issuer |
| T3 | Put `server.crt` together with the wrong key into `s_server` | `s_server` refuses: *key values mismatch* | `openssl x509 -noout -pubkey -in server.crt \| sha256sum` vs `openssl pkey -pubout -in server.key \| sha256sum` | Certificate and key are not a pair |
| T4 | Ask for `*.corp.example.com` and test `a.b.apps.corp.example.com` | Hostname mismatch | Task 6 | A wildcard covers exactly one label; request a more specific SAN |

## 12. Final Solution

`~/pki-work` contains: `rootca.crt` (trust anchor, public), `rootca.key` (offline in real life), `server.key`
(secret, 0600), `server.csr`, `server.crt` (issued by the root, SANs for intranet and `*.apps`), `selfsigned.crt`
(for comparison), and `server.key.escrow.p7m` (escrow copy). All verification checks in section 9 pass. The script
[scripts/pki_basics.sh](scripts/pki_basics.sh) is the reference solution.

## 13. Lessons Learned

- Trust is a decision: a root CA is just a self-signed certificate that clients were told to trust.
- The CSR proves possession of the private key; the private key never leaves its owner.
- Wildcards reduce certificate count but increase blast radius — one stolen key impersonates every matching host.
- Escrow is a recovery control and a target at the same time; protect it like the root key.
- Third-party (public) CAs are needed for names the public must trust; a private CA is right for internal names.

## 14. Cleanup and Reset

```bash
kill %1 2>/dev/null; shred -u ~/pki-work/*.key 2>/dev/null; rm -rf ~/pki-work
```

Nothing was installed or added to the system trust store. If you imported `rootca.crt` into a browser or
`/usr/local/share/ca-certificates`, remove it and run `sudo update-ca-certificates --fresh`.
