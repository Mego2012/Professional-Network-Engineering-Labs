# Lab 02-05 — PKI and TLS Basics: X.509, PKCS, Cipher Suites, Key Exchange and Protocol Versions

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-05-pki-tls-certificate-components` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (GNS3 optional) |
| Requirements | Ubuntu 24.04 with OpenSSL 3, nginx, Wireshark — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.10, 2.11.a–e |
| Validation status | Static review — `build_lab_pki.sh` and `inspect_tls.sh` were run here with OpenSSL 3.0.13 on 127.0.0.1 (section 10); nginx and Wireshark steps not executed |

## 1. Objective

- Explain PKI roles (root CA, issuing CA, end entity, relying party, CRL/OCSP) and why trust flows from a trust anchor.
- Build a two-tier CA and issue a server certificate from a **PKCS#10** request; export **PKCS#12** (key + chain, password-protected) and **PKCS#7** (certificates only) bundles; recognise PEM and DER encodings.
- Read every **X.509 v3** field: version, serial, signature algorithm, issuer, validity, subject, public key, extensions (SAN, key usage, EKU, basic constraints, AKI/SKI, AIA, CDP).
- Identify **protocol version**, **cipher suite** and **key exchange** in a TLS 1.2 and a TLS 1.3 handshake, and explain forward secrecy.
- Show which material crosses the network (certificate and public keys, never private keys) and where **asymmetric** and **symmetric** cryptography are each used.

## 2. Scenario

Corp Example wants an internal CA for intranet servers. Before the security team signs off, every analyst must be
able to read a certificate and a handshake and say whether the server is configured well — and what a sensor can
still see once everything is encrypted.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| PKI1 | Root + issuing CA (in production the root is offline; here it is one VM, disconnected after Task 2) | Ubuntu Server 24.04, OpenSSL 3 | Yes | 1 |
| WEB1 | nginx HTTPS server | Ubuntu Server 24.04 | Yes | 1 |
| CL1 | Client: curl, OpenSSL, Wireshark | Ubuntu 24.04 Desktop | Yes | 1 |
| SW1 | Lab segment | Hypervisor internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    PKI1["PKI1 10.20.100.5<br/>Root CA (offline) + Issuing CA 1"] --- SW1(("SW1<br/>10.20.100.0/24"))
    WEB1["WEB1 10.20.100.10<br/>nginx :443<br/>web1.corp.example.com"] --- SW1
    CL1["CL1 10.20.100.21<br/>curl, openssl, Wireshark"] --- SW1
    PKI1 -. "web1.crt + chain (public)" .-> WEB1
    PKI1 -. "root.crt (trust anchor)" .-> CL1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS name (`/etc/hosts`) |
|---|---|---|---|
| PKI1 | eth0 | 10.20.100.5/24 | pki.corp.example.com |
| WEB1 | eth0 | 10.20.100.10/24 | web1.corp.example.com, www.corp.example.com |
| CL1 | eth0 | 10.20.100.21/24 | — |

## 6. VLAN Table

Not applicable — single flat lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/build_lab_pki.sh](scripts/build_lab_pki.sh) | Root CA, issuing CA, CSR, server certificate, PKCS#12, PKCS#7, DER |
| [scripts/inspect_tls.sh](scripts/inspect_tls.sh) | Field inspection, chain validation, local TLS 1.3 / 1.2 / static-RSA handshakes |
| [configs/nginx-web1-tls.conf](configs/nginx-web1-tls.conf) | nginx server block: TLS 1.2+1.3, ECDHE + AEAD suites only |

The PKCS#12 password is read from `P12_PASS` or prompted for — it is never written into a file.

## 8. Implementation Steps

**Task 1 — Asymmetric vs symmetric (2.10).** On CL1:

```bash
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out demo.key && openssl pkey -in demo.key -pubout -out demo.pub
echo "lab secret" > msg.txt
openssl pkeyutl -encrypt -pubin -inkey demo.pub -in msg.txt -out msg.rsa      # anyone with the PUBLIC key can encrypt
openssl pkeyutl -decrypt -inkey demo.key -in msg.rsa                          # only the PRIVATE key decrypts
head -c 50M /dev/urandom > big.bin
read -r -s -p "Lab passphrase: " LAB_PASS; export LAB_PASS; echo
time openssl enc -aes-256-cbc -pbkdf2 -pass env:LAB_PASS -in big.bin -out big.enc   # symmetric: fast, any size
openssl pkeyutl -encrypt -pubin -inkey demo.pub -in big.bin -out /dev/null    # fails: RSA encrypts only < key size
```

Conclusion: asymmetric keys solve **key distribution and identity** (sign, exchange a secret), symmetric ciphers do the **bulk encryption**. TLS uses both.

**Task 2 — Build the PKI (2.10, 2.11.b, 2.11.e).** On PKI1: `bash scripts/build_lab_pki.sh ~/pki` (it prompts for the PKCS#12 password).
Look at the outputs and name the format of each:

| File | Standard / format | Contains | Secret? |
|---|---|---|---|
| `root.key`, `issuing.key`, `web1.key` | PKCS#8 private keys (PEM) | Private key | **Yes** |
| `web1.csr` | PKCS#10 certificate signing request | Subject, public key, requested extensions, self-signature | No |
| `web1.crt` / `web1.der` | X.509 v3 in PEM (Base64) / DER (binary) | Signed certificate | No |
| `web1.p12` | PKCS#12 | Private key + certificate + chain, password-encrypted | **Yes** |
| `web1-chain.p7b` | PKCS#7 / CMS | Certificates only (no key) | No |

Copy `web1-chain.pem` and `web1.key` to WEB1 (`/etc/ssl/lab/`, key mode 600) and `root.crt` to CL1. Then disconnect PKI1 — an offline root cannot be stolen over the network.

**Task 3 — Read the certificate (2.11.b).** `bash scripts/inspect_tls.sh ~/pki` (local handshakes on 127.0.0.1) and
`openssl x509 -in web1.crt -noout -text`. Fill in: version, serial number, signature algorithm (the *issuer's* key type —
ECDSA here, although the subject key is RSA), issuer, validity, subject, SAN entries, key usage, EKU, basic constraints,
AKI/SKI, AIA (OCSP + CA issuers), CDP. Explain why `openssl verify -CAfile root.crt web1.crt` **fails** without the intermediate (error 20).

**Task 4 — Publish and capture (2.11.a, c, d).** On WEB1 install nginx and enable `configs/nginx-web1-tls.conf`.
On CL1 start Wireshark on eth0 with display filter `tls.handshake`, then:

```bash
export SSLKEYLOGFILE=$HOME/tls-keys.log
curl --cacert root.crt --tlsv1.2 --tls-max 1.2 https://web1.corp.example.com/ -o /dev/null -w '%{http_code}\n'
curl --cacert root.crt https://web1.corp.example.com/ -o /dev/null -w '%{http_code}\n'
openssl s_client -connect web1.corp.example.com:443 -CAfile root.crt -tls1_2 -brief </dev/null
```

In the TLS 1.2 handshake identify: ClientHello offered versions and suites → ServerHello chosen suite
(`ECDHE-RSA-AES128-GCM-SHA256` = key exchange **ECDHE**, authentication **RSA**, bulk cipher **AES-128-GCM**, PRF/hash **SHA-256**) →
**Certificate** message in clear text → ServerKeyExchange (ephemeral public key, signed with the server's private key).
In TLS 1.3: the suite name holds only cipher + hash (`TLS_AES_256_GCM_SHA384`); key exchange is in the `key_share`
extension; the version is in `supported_versions` (the record header still says 1.2); and the certificate is **encrypted** —
a passive sensor no longer sees it.

**Task 5 — Decrypt with the key log (2.10).** In Wireshark: *Preferences → Protocols → TLS → (Pre)-Master-Secret log filename* = `tls-keys.log`.
The HTTP request now appears. The private key of the server was never needed (ECDHE) — this is **forward secrecy**: stealing
`web1.key` later does not decrypt recorded sessions. Discuss: where should a SOC get visibility instead (endpoint logs, TLS
inspection proxies with an enterprise CA, metadata such as SNI and JA3/JA4 fingerprints)?

**Task 6 — Weak configuration (2.11.a, c, d).** The local test in `inspect_tls.sh` shows that a client offering only `AES128-SHA`
still gets a session from a default server — static RSA key exchange, no forward secrecy, CBC + SHA-1 MAC. Against WEB1 (hardened)
run `openssl s_client -connect web1.corp.example.com:443 -tls1_2 -cipher AES128-SHA` → handshake failure (alert 40).

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Asymmetric vs symmetric demo | RSA decrypts only with the private key; RSA cannot encrypt 50 MB; AES can | 2.10 |
| Chain validates only with intermediate | `web1.crt: OK` vs `error 20` | 2.10 PKI, 2.11.b |
| Object table complete | PKCS#8/#10/#12/#7, PEM/DER identified | 2.11.e |
| Handshake fields | Screenshot/notes: versions, suites, key share / ServerKeyExchange, certificate visible (1.2) or not (1.3) | 2.11.a, c, d |
| Hardened server rejects static RSA | Alert 40 against WEB1 | 2.11.a, c |

## 10. Expected Output

From `inspect_tls.sh` as run here (OpenSSL 3.0.13, local `s_server`; serial, dates and fingerprint differ per run):

```text
== X.509 fields of web1.crt
subject=C = US, O = Corp Example Lab, CN = web1.corp.example.com
issuer=C = US, O = Corp Example Lab, CN = Corp Example Lab Issuing CA 1
serial=5B4C5C2B80497AA0E02B0184227EC86FFF948253
notBefore=Dec 29 13:16:08 2026 GMT
notAfter=Jan 30 13:16:08 2028 GMT
X509v3 Basic Constraints: critical
    CA:FALSE
X509v3 Key Usage: critical
    Digital Signature, Key Encipherment
X509v3 Extended Key Usage:
    TLS Web Server Authentication
X509v3 Subject Alternative Name:
    DNS:web1.corp.example.com, DNS:www.corp.example.com, IP Address:10.20.100.10
                Public-Key: (2048 bit)
            Public Key Algorithm: rsaEncryption
        Signature Algorithm: ecdsa-with-SHA256
        Version: 3 (0x2)
== PKCS#10 request
Certificate request self-signature verify OK
== Chain validation (root as trust anchor, issuing CA as untrusted intermediate)
web1.crt: OK
error 20 at 0 depth lookup: unable to get local issuer certificate
error web1.crt: verification failed
== PKCS#12 and PKCS#7 contents
subject=C = US, O = Corp Example Lab, CN = web1.corp.example.com
MAC: sha256, Iteration 2048
PKCS7 Encrypted data: PBES2, PBKDF2, AES-256-CBC, Iteration 2048, PRF hmacWithSHA256
subject=C = US, O = Corp Example Lab, CN = Corp Example Lab Issuing CA 1
== TLS handshakes
Protocol version: TLSv1.3
Ciphersuite: TLS_AES_256_GCM_SHA384
Peer certificate: C = US, O = Corp Example Lab, CN = web1.corp.example.com
Verification: OK
Server Temp Key: X25519, 253 bits
Protocol version: TLSv1.2
Ciphersuite: ECDHE-RSA-AES256-GCM-SHA384
Verification: OK
Server Temp Key: X25519, 253 bits
== Client offers only a static-RSA suite (no ephemeral key exchange, no forward secrecy)
Protocol version: TLSv1.2
Ciphersuite: AES128-SHA
```

Against a hardened server (`-cipher 'ECDHE+AESGCM:ECDHE+CHACHA20' -no_tls1 -no_tls1_1`, also run here):

```text
$ openssl s_client -connect 127.0.0.1:8444 -tls1_2 -cipher AES128-SHA -brief
...:error:0A000410:SSL routines:ssl3_read_bytes:sslv3 alert handshake failure:...:SSL alert number 40
$ openssl s_client -connect 127.0.0.1:8444 -servername wrong.corp.example.com -verify_hostname wrong.corp.example.com -brief
verify error:num=62:hostname mismatch
```

## 11. Troubleshooting Scenarios

| # | Symptom | Cause | Fix |
|---|---|---|---|
| A | `curl: (60) SSL certificate problem: unable to get local issuer certificate` | nginx serves `web1.crt` instead of `web1-chain.pem` (intermediate missing) | Point `ssl_certificate` to the chain file |
| B | `nginx: [emerg] ... key values mismatch` | Certificate and key from different runs | Compare `openssl x509 -noout -pubkey -in web1.crt` with `openssl pkey -pubout -in web1.key` |
| C | Browser/curl: name mismatch | Accessed by a name or IP not in the SAN (CN alone is ignored by modern clients) | Re-issue with the right SAN, or use a listed name |
| D | `openssl pkcs12 ... mac verify failure` | Wrong `P12_PASS` | Use the password chosen at build time |
| E | Wireshark shows no decrypted HTTP | `SSLKEYLOGFILE` not exported in the same shell as curl, or wrong file in preferences | Export, rerun, reload the capture |

## 12. Final Solution

| Component | In this lab | What to check in an investigation |
|---|---|---|
| Cipher suite (2.11.a) | `TLS_AES_256_GCM_SHA384` (1.3), `ECDHE-RSA-AES128-GCM-SHA256` (1.2) | AEAD (GCM/ChaCha20), no RC4/3DES/CBC-SHA1, no NULL/EXPORT |
| X.509 (2.11.b) | v3, SAN, EKU serverAuth, CA:FALSE, 397-day validity | Issuer trusted? SAN matches? Validity? Key usage fits? Revoked? Self-signed? |
| Key exchange (2.11.c) | ECDHE with X25519 | Ephemeral (forward secrecy) vs static RSA |
| Protocol version (2.11.d) | TLS 1.2 and 1.3 only | SSL 3.0 / TLS 1.0 / 1.1 are deprecated (RFC 8996) |
| PKCS (2.11.e) | #8 keys, #10 CSR, #12 bundle, #7 chain | Where private keys live (PKCS#12/#8 files must be protected) |

## 13. Lessons Learned

- The certificate is public; the private key never leaves the server. Anyone can copy a certificate — only the key proves identity.
- Validation is a chain: subject name, validity, signature up to a trusted root, key usage and revocation must all pass.
- Forward secrecy (ECDHE) means a stolen server key does not unlock recorded traffic.
- TLS 1.3 hides the certificate from passive sensors; SNI and fingerprints remain (until Encrypted Client Hello is deployed).

## 14. Cleanup and Reset

1. CL1: `rm -f demo.key demo.pub msg.* big.bin big.enc tls-keys.log root.crt`; `unset SSLKEYLOGFILE P12_PASS LAB_PASS`.
2. WEB1: disable the site (`sudo rm /etc/nginx/sites-enabled/web1-tls && sudo systemctl reload nginx`), `sudo rm -rf /etc/ssl/lab`.
3. PKI1: `rm -rf ~/pki` (lab keys only — never reuse them), or revert all three VMs to their snapshots.
