# Lab 01-07 — Building a Two-Tier PKI and Protecting Data in Transit, at Rest and in Use

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-07-two-tier-pki-data-states` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 2 Intermediate — a working PKI and the right encryption for each state of data |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu Server 24.04 (CA-ROOT, CA-ISSUE, WEB1 with nginx and cryptsetup) and Ubuntu Desktop/Kali (WS1 with openssl, gnupg, tshark) — all free |
| Exam mapping | CCST Cybersecurity 100-160 — 1.4 |
| Validation status | Static review for the VM topology; [scripts/build-two-tier-pki.sh](scripts/build-two-tier-pki.sh) **was executed** with OpenSSL 3.0.13 on Linux (chain verify, revocation and a TLS 1.3 handshake with `openssl s_server`/`s_client`); nginx, LUKS and GPG steps not executed |

## 1. Objective

- Build a **two-tier PKI**: an offline **root CA**, an online **issuing (intermediate) CA**, and a TLS server
  certificate with a correct **subjectAltName**.
- Explain the chain of trust: trust anchor, intermediate, leaf; why the root key stays offline.
- **Revoke** a certificate and publish a **CRL**; prove that a relying party rejects the revoked certificate.
- Protect the same business data in its three **states**: **in transit** (TLS 1.2/1.3 on nginx, SSH), **at rest**
  (LUKS2 disk encryption, GPG file encryption) and **in use** (what encryption cannot do, and the compensating
  controls).
- Read certificate errors (`unable to get local issuer certificate`, `hostname mismatch`, `certificate revoked`)
  and fix their cause.

## 2. Scenario

*Lab Example Ltd* publishes customer exports on an internal web server. Today the site uses a self-signed
certificate that every user clicks through, the exports sit unencrypted on disk, and copies are e-mailed to a
partner as plain CSV. You will build the company's own PKI, put a trusted certificate on the web server, encrypt
the export volume and the partner copy, and write a one-page matrix that says which control protects which state of
the data.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| CA-ROOT | Offline root CA — **no network adapter** | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| CA-ISSUE | Issuing CA, publishes CRLs | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| WEB1 | nginx web server, second 2 GB virtual disk for LUKS | Ubuntu Server 24.04 LTS (`nginx`, `cryptsetup`) | 1 / 1 GB | 1 |
| WS1 | Client: browser, `openssl`, `gpg`, `tshark` | Ubuntu Desktop 24.04 or Kali | 2 / 2 GB | 1 |
| LAB-NET | Isolated network | VirtualBox internal network `labnet` | — | 1 |

All software is free. File transfer to and from CA-ROOT is done with a virtual USB stick or a shared folder that you
attach only while copying — this models the "sneaker-net" of a real offline root.

## 4. Topology

```mermaid
flowchart LR
    ROOT["CA-ROOT (offline)<br/>no NIC<br/>root-ca.key P-384"] -. "CSR in / cert + CRL out<br/>(virtual USB)" .- ISS
    ISS["CA-ISSUE<br/>eth0 10.10.20.11/24<br/>issuing-ca.key P-256"] --- N(("LAB-NET<br/>10.10.20.0/24"))
    WEB1["WEB1 nginx<br/>eth0 10.10.20.10/24<br/>TLS 443, LUKS /srv/exports"] --- N
    WS1["WS1 client<br/>eth0 10.10.20.21/24<br/>trusts root-ca.crt"] --- N
```

```mermaid
flowchart TB
    R["Lab Example Root CA<br/>self-signed, CA:true, 10 years"] -->|signs| I["Lab Example Issuing CA 1<br/>CA:true pathlen:0, 5 years"]
    I -->|signs| L["web1.lab.example.com<br/>CA:false, serverAuth, SAN DNS + IP, 397 days"]
    I -->|signs, then revokes| X["old-web.lab.example.com<br/>listed in issuing-ca-1.crl"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS name (in `/etc/hosts` on WS1) |
|---|---|---|---|
| CA-ROOT | — | none (offline) | — |
| CA-ISSUE | eth0 | 10.10.20.11/24 | `pki.lab.example.com` |
| WEB1 | eth0 | 10.10.20.10/24 | `web1.lab.example.com` |
| WS1 | eth0 | 10.10.20.21/24 | — |

## 6. VLAN Table

Not applicable — a single isolated segment; no switching configuration in this lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/root-ca.cnf](configs/root-ca.cnf) | Root CA settings: policy, validity, extensions for the root and for the issuing CA (`pathlen:0`) |
| [configs/issuing-ca.cnf](configs/issuing-ca.cnf) | Issuing CA settings: server certificate profile, CRL validity 7 days |
| [scripts/build-two-tier-pki.sh](scripts/build-two-tier-pki.sh) | Builds both CAs, issues the WEB1 certificate, issues and revokes a second one, generates CRLs, verifies |
| [configs/nginx-web1-tls.conf](configs/nginx-web1-tls.conf) | nginx: HTTP→HTTPS redirect, TLS 1.2/1.3 only, AEAD ciphers, HSTS, full chain |
| [configs/data-states-matrix.csv](configs/data-states-matrix.csv) | Worked example of the data-states matrix you complete in task 7 |

## 8. Implementation Steps

### Task 1 — Understand the design before you type

Answer in your notes: (a) Why is the root key on a VM without a network card? (b) Why does the issuing CA have
`pathlen:0`? (c) Why does WEB1 generate its own key instead of receiving one from the CA? (d) Why is the leaf valid
for 397 days but the root for 10 years? Compare with the answers in section 13.

### Task 2 — Build the PKI

Read the script first: every `openssl` call is commented with the machine it belongs to.

```bash
# Quick path (all steps on one VM, to learn the commands):
./scripts/build-two-tier-pki.sh ~/pki ./configs
# Real path: run the [CA-ROOT] blocks on CA-ROOT, the [CA-ISSUE] blocks on CA-ISSUE and the [WEB1] blocks on WEB1,
# moving only *.csr, *.crt and *.crl files between them.
```

The CA private keys are encrypted with AES-256 and a passphrase you type (or pass in `ROOT_CA_PASS` /
`ISSUING_CA_PASS` for one session). The WEB1 key is not encrypted because nginx must start unattended — it is
protected by file permissions and, in task 5, by disk encryption.

### Task 3 — Inspect the chain

```bash
cd ~/pki
openssl x509 -in root/root-ca.crt -noout -subject -issuer -ext basicConstraints,keyUsage
openssl x509 -in issuing/issuing-ca.crt -noout -subject -issuer -ext basicConstraints,crlDistributionPoints
openssl x509 -in web1/web1.crt -noout -text | less
openssl verify -CAfile root/root-ca.crt -untrusted issuing/issuing-ca.crt web1/web1.crt
cat issuing/index.txt          # V = valid, R = revoked, with serial numbers
```

### Task 4 — Data in transit: TLS on WEB1

```bash
# WEB1
sudo apt install -y nginx
sudo install -d -m 755 /etc/ssl/lab && sudo install -d -m 700 /etc/ssl/lab/private
sudo install -m 644 web1-chain.crt /etc/ssl/lab/ && sudo install -m 600 web1.key /etc/ssl/lab/private/
sudo cp nginx-web1-tls.conf /etc/nginx/sites-available/web1-tls
sudo ln -s /etc/nginx/sites-available/web1-tls /etc/nginx/sites-enabled/ && sudo rm /etc/nginx/sites-enabled/default
sudo nginx -t && sudo systemctl reload nginx
# WS1: trust ONLY the root, then test
sudo cp root-ca.crt /usr/local/share/ca-certificates/lab-example-root.crt && sudo update-ca-certificates
echo | openssl s_client -connect web1.lab.example.com:443 -servername web1.lab.example.com -verify_hostname web1.lab.example.com
curl -I https://web1.lab.example.com/
```

Then capture: `sudo tshark -i eth0 -f "tcp port 80 or tcp port 443" -Y "http.request or tls.handshake.type == 1"`
while you run `curl http://web1.lab.example.com/` and `curl https://…/`. The HTTP request is readable; the HTTPS
session shows only the Client Hello with the SNI name.

Prove weak protocols are refused: `openssl s_client -connect web1.lab.example.com:443 -tls1_1` must fail.

### Task 5 — Data at rest: LUKS volume on WEB1

```bash
lsblk                                         # identify the empty 2 GB disk, e.g. /dev/sdb — CHECK twice
sudo cryptsetup luksFormat --type luks2 /dev/sdb       # type a lab passphrase
sudo cryptsetup luksDump /dev/sdb | head -20            # cipher aes-xts-plain64, PBKDF argon2id
sudo cryptsetup open /dev/sdb exports && sudo mkfs.ext4 -q /dev/mapper/exports
sudo mkdir -p /srv/exports && sudo mount /dev/mapper/exports /srv/exports
printf 'id,name,email\n1,Test Customer,test@example.com\n' | sudo tee /srv/exports/customer_db_export.csv
sudo umount /srv/exports && sudo cryptsetup close exports
sudo strings /dev/sdb | grep -c "Test Customer"         # 0: only ciphertext on the disk
```

### Task 6 — Data at rest (shared copy): GPG to the partner

```bash
# WS1 plays the partner: create a key pair and export the PUBLIC key
gpg --quick-generate-key "Partner Lab <partner@example.com>" ed25519 default 1y
gpg --export --armor partner@example.com > partner.pub
# WEB1 (sender): import the public key, verify its fingerprint by phone/other channel, encrypt
gpg --import partner.pub && gpg --fingerprint partner@example.com
gpg --encrypt --recipient partner@example.com --output export.csv.gpg customer_db_export.csv
gpg --list-packets export.csv.gpg | head -5             # "pubkey enc packet" = hybrid encryption
```

### Task 7 — Data in use and the matrix

With the LUKS volume **open and mounted**, log in as another admin and `cat` the export: it is plaintext. Disk
encryption protects a powered-off or stolen disk, not a running, compromised system. Complete your own version of
[configs/data-states-matrix.csv](configs/data-states-matrix.csv) for three data items, and for "in use" write the
compensating controls (least privilege, patching, memory protections, short-lived sessions, and — where the
hardware supports it — confidential-computing enclaves).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Chain valid | `openssl verify -CAfile root-ca.crt -untrusted issuing-ca.crt web1.crt` | `web1.crt: OK` |
| CA constraints | `openssl x509 -in issuing-ca.crt -noout -ext basicConstraints` | `CA:TRUE, pathlen:0` |
| Revocation | `openssl verify -crl_check_all -CAfile ca-chain.crt -CRLfile crl-chain.pem old-web.crt` | `certificate revoked` |
| TLS trusted | `openssl s_client … -verify_hostname web1.lab.example.com` | `Verify return code: 0 (ok)`, `TLSv1.3` |
| Old TLS refused | `openssl s_client … -tls1_1` | Handshake failure |
| LUKS | `sudo cryptsetup luksDump /dev/sdb` | LUKS2, `aes-xts-plain64` |
| Ciphertext on disk | `sudo strings /dev/sdb \| grep -c "Test Customer"` | `0` |
| GPG | `gpg --list-packets export.csv.gpg` | Public-key encrypted session key packet |

### Success criteria (measurable)

- [ ] `openssl verify` returns `OK` for web1.crt and `certificate revoked` (error 23) for old-web.crt.
- [ ] WS1 reaches `https://web1.lab.example.com` with **no** certificate warning after trusting only the root.
- [ ] TLS 1.0/1.1 handshakes fail; TLS 1.2 and 1.3 succeed.
- [ ] The root CA private key exists only on CA-ROOT (or removable media) — `find / -name root-ca.key` on the other
      VMs returns nothing.
- [ ] The data-states matrix lists at least three items with state, threat, control and evidence.
- [ ] All four certificate faults in section 11 reproduced and fixed.

## 10. Expected Output

From the run of `build-two-tier-pki.sh` with OpenSSL 3.0.13 (dates and serials will differ):

```text
== Verify the chain (trust anchor = root only; the issuing CA is an untrusted intermediate)
web1/web1.crt: OK
...
Revoking Certificate 1001.
Database updated
== Check both certificates against the CRLs
web1/web1.crt: OK
O = Lab Example, CN = old-web.lab.example.com
error 23 at 0 depth lookup: certificate revoked
error web1/old-web.crt: verification failed
old-web.crt is rejected as revoked (expected)
== Inspect what was built
subject=O = Lab Example, CN = web1.lab.example.com
issuer=O = Lab Example, CN = Lab Example Issuing CA 1
X509v3 Extended Key Usage:
    TLS Web Server Authentication
X509v3 Subject Alternative Name:
    DNS:web1.lab.example.com, IP Address:10.10.20.10
```

TLS check against the leaf + intermediate (also executed, with `openssl s_server` in place of nginx):

```text
depth=2 O = Lab Example, CN = Lab Example Root CA
depth=1 O = Lab Example, CN = Lab Example Issuing CA 1
depth=0 O = Lab Example, CN = web1.lab.example.com
New, TLSv1.3, Cipher is TLS_AES_256_GCM_SHA384
Verify return code: 0 (ok)
```

## 11. Troubleshooting Scenarios

| # | Injected fault | Symptom |
|---|---|---|
| F1 | nginx `ssl_certificate` points to `web1.crt` (leaf only) instead of `web1-chain.crt` | `curl`: `unable to get local issuer certificate`; some browsers still work |
| F2 | Re-issue the WEB1 certificate with only `DNS:web1.lab.example.com` in SAN, then browse to `https://10.10.20.10/` | `hostname mismatch` / `ERR_CERT_COMMON_NAME_INVALID` |
| F3 | Remove the lab root from WS1 (`sudo rm /usr/local/share/ca-certificates/lab-example-root.crt && sudo update-ca-certificates --fresh`) | `self-signed certificate in certificate chain` (error 19) |
| F4 | Serve `old-web.crt` on WEB1 and check with the CRL | `certificate revoked` (error 23) |
| F5 | `sudo chmod 644 /etc/ssl/lab/private/web1.key` | No error at all — a silent risk; found only by audit |

<details><summary>Answer key</summary>

**F1** — Diagnose with `openssl s_client -connect web1.lab.example.com:443 -showcerts`: only one certificate
(depth 0) is sent. Root cause: the client has the root but not the intermediate; the server must send the chain
(leaf + intermediate, never the root). Browsers that cached the intermediate hide the problem. Fix: use
`web1-chain.crt`.

**F2** — `openssl x509 -in web1.crt -noout -ext subjectAltName` shows no entry for the name or IP the client used.
Clients check the SAN, not the CN. Fix: re-issue with the correct SAN; never "fix" it by telling users to click
through.

**F3** — The chain is complete but ends in a root the client does not trust. Fix: distribute the root certificate
through a trusted channel (configuration management, GPO), and verify its SHA-256 fingerprint
(`openssl x509 -noout -fingerprint -sha256`) against the value recorded at the key ceremony.

**F4** — Working as designed: the certificate is on the CRL. Fix: issue a new key and certificate. Lesson: revocation
only works if relying parties can fetch a current CRL (or OCSP); the issuing CRL here is valid for 7 days, so CA-ISSUE
must republish it before then.

**F5** — `stat -c '%a %U %n' /etc/ssl/lab/private/web1.key` shows `644`. Any local user can copy the key and
impersonate the server; TLS keeps working, so nobody notices. Fix: `chmod 600`, owner root; if the key may have
been copied, revoke and re-issue. Lesson: confidentiality of a private key is an access-control problem.

</details>

## 12. Final Solution

CA-ROOT (offline) holds the P-384 root key and signs only the issuing CA (`pathlen:0`) and its own CRL. CA-ISSUE
issues `web1.lab.example.com` (P-256, serverAuth, SAN DNS + IP, 397 days) and publishes a 7-day CRL that lists the
revoked `old-web` certificate. WEB1 serves the leaf + intermediate over TLS 1.2/1.3 only with HSTS, keeps exports on a
LUKS2 volume and sends partner copies encrypted with GPG. WS1 trusts only the root. The data-states matrix records
each control and its evidence.

## 13. Lessons Learned

- (a) The root is the single point of trust; offline storage removes it from the network attack surface.
  (b) `pathlen:0` stops the issuing CA from creating further CAs. (c) The private key should never leave the machine
  that uses it — the CA only needs the CSR. (d) Short leaf lifetimes limit the damage of an undetected key theft;
  the root lifetime is long because replacing it on every client is expensive.
- Asymmetric cryptography distributes and signs; symmetric (AES) encrypts the bulk data — TLS, GPG and LUKS keyslots
  all combine them.
- Encryption choice depends on the state of the data; no single control covers transit, rest and use.
- Certificate errors are information: each error string names a broken link in the chain of trust.

## 14. Cleanup and Reset

1. WEB1: `sudo rm /etc/nginx/sites-enabled/web1-tls && sudo ln -s /etc/nginx/sites-available/default /etc/nginx/sites-enabled/ && sudo systemctl reload nginx`;
   `sudo umount /srv/exports; sudo cryptsetup close exports; sudo wipefs -a /dev/sdb` (check the device name!).
2. WS1: `sudo rm /usr/local/share/ca-certificates/lab-example-root.crt && sudo update-ca-certificates --fresh`;
   `gpg --delete-secret-and-public-key partner@example.com`.
3. Keep `~/pki` if you continue with Lab 01-10 (it audits this server); otherwise `rm -rf ~/pki` on every VM and
   destroy the virtual USB image that carried the root key.
4. Or revert all four VMs to their pre-lab snapshots.
