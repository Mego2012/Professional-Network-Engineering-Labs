# Lab 01-06 — Two-Tier PKI Operations: Offline Root, Issuing CA, CRL, OCSP and Key Escrow for Encryption Keys

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-06-two-tier-pki-crl-ocsp` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation or physical lab hosts |
| Requirements | Two Ubuntu Server 24.04 LTS VMs (free) with OpenSSL 3; optional nginx on the web VM; the root CA VM stays powered off except for signing |
| Exam mapping | CompTIA Security+ SY0-801 — 1.3 (1.3.a, 1.3.b, 1.3.f) |
| Validation status | `scripts/build_pki.sh` was executed end to end with OpenSSL 3.0.13 while writing the lab (single host); section 10 is that real output. The split over two VMs, nginx OCSP stapling and the fault symptoms are static review with representative output |

## 1. Objective

- Build a **two-tier PKI**: an offline self-signed root (the **root of trust**) and an online issuing CA
  constrained with `pathlen:0` (1.3.b).
- Issue server, S/MIME-encryption and **delegated OCSP-signing** certificates from **CSRs** and embed CRL
  distribution points and Authority Information Access (AIA) URLs.
- Revoke a certificate for key compromise, publish **certificate revocation lists (CRLs)** for both tiers, and
  answer status queries with an **Online Certificate Status Protocol (OCSP)** responder (1.3.b).
- Escrow the **private key** of an encryption certificate to two key recovery agents, and explain why signing
  keys are never escrowed (1.3.a).
- Operate everything with OpenSSL's `ca`, `crl`, `ocsp`, `pkcs12` and `cms` **tools** (1.3.f).
- Diagnose four PKI operations faults (expired CRL, missing intermediate, wrong OCSP signer, path length).

## 2. Scenario

Corp Example outgrows the single lab root from lab 01-02. The PKI policy requires: a 20-year root kept offline and
used only to sign the issuing CA and its CRL every six months; an issuing CA that signs server and user
certificates with a maximum validity of 397 days; revocation status by CRL (weekly) **and** OCSP; and recovery of
users' encryption keys (but not signing keys) by two designated key recovery agents. A web server key was found
in a public code repository this morning — revoke its certificate and prove that clients notice.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| ROOTCA | Ubuntu Server 24.04 VM, no network adapter (USB/shared-folder transfers only) | Offline root CA | Yes |
| PKI01 | Ubuntu Server 24.04 VM | Issuing CA, CRL publication (HTTP), OCSP responder | Yes |
| WEB01 (optional) | Ubuntu Server 24.04 VM with nginx | Uses `www.crt`, OCSP stapling | Yes |

## 4. Topology

```mermaid
flowchart TB
    R["ROOTCA (offline)<br/>Corp Example Root CA R1<br/>RSA 4096, 20 years"] -- "signs issuing CA + root.crl<br/>(sneakernet)" --> I["PKI01 10.0.100.40<br/>Issuing CA 1 (P-256, pathlen:0)<br/>CRL http://pki.corp.example.com<br/>OCSP :8888"]
    I -- "www.crt, app1.crt (revoked), amira-enc.crt, ocsp.crt" --> W["WEB01 10.0.100.41<br/>www.corp.example.com"]
    C["Client 10.0.10.50<br/>trusts Root CA R1"] -- "TLS + CRL/OCSP check" --> W
    C -- "OCSP request" --> I
    I -- "escrow envelope (CMS)" --> K["Key recovery agents RA1, RA2"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS name |
|---|---|---|---|
| ROOTCA | — | none (offline) | — |
| PKI01 | eth0 | 10.0.100.40/24 | pki.corp.example.com, ocsp.corp.example.com |
| WEB01 | eth0 | 10.0.100.41/24 | www.corp.example.com |
| Client | eth0 | 10.0.10.50/24 | — |

Add the names to `/etc/hosts` on each VM (or a lab DNS server).

## 6. VLAN Table

Not applicable — one server network and one client network on host-only adapters are enough.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/ca.cnf](configs/ca.cnf) | `openssl ca` configuration: `root_ca` and `issuing_ca` sections, policies, extension profiles (`v3_root`, `v3_issuing`, `v3_server`, `v3_smime_enc`, `v3_ocsp`) |
| [scripts/build_pki.sh](scripts/build_pki.sh) | Reference build in one work directory: CAs, certificates, revocation, CRLs, OCSP, escrow |

## 8. Implementation Steps

Run the reference script once on a single VM to see the whole flow, then rebuild it split across ROOTCA and PKI01.

```bash
bash scripts/build_pki.sh ~/pki2
```

**Task 1 — Root CA on ROOTCA (offline).** Create `root/{private,newcerts}`, `index.txt`, `serial`, `crlnumber`,
a 4096-bit RSA key and the self-signed certificate with `-extensions v3_root`. Copy only `root/ca.crt` out.
*Why offline?* If the issuing CA is compromised you revoke it with the root; if the root is compromised you must
rebuild trust on every client.

**Task 2 — Issuing CA.** On PKI01 create a P-256 key and a CSR; carry the CSR to ROOTCA and sign it:

```bash
CA_DIR=root openssl ca -config ca.cnf -name root_ca -extensions v3_issuing -days 1825 -in issuing.csr -out issuing.crt
```

`pathlen:0` means the issuing CA may sign end-entity certificates but no further CA. Check with
`openssl x509 -noout -ext basicConstraints`. Build `chain.pem` = issuing + root.

**Task 3 — End-entity certificates.** Issue `www`, `app1`, the OCSP responder (`v3_ocsp`: EKU `OCSPSigning`,
`noCheck`) and Amira's S/MIME encryption certificate (`v3_smime_enc`: keyUsage `keyEncipherment` only). Verify with
`openssl verify -CAfile root/ca.crt -untrusted issuing/ca.crt www.crt`. Read the CDP and AIA extensions — this is
how clients find the CRL, the OCSP responder and a missing intermediate.

**Task 4 — Revoke and publish CRLs.**

```bash
CA_DIR=issuing openssl ca -config ca.cnf -name issuing_ca -revoke app1.crt -crl_reason keyCompromise
CA_DIR=issuing openssl ca -config ca.cnf -name issuing_ca -gencrl -out issuing.crl      # valid 7 days
CA_DIR=root    openssl ca -config ca.cnf -name root_ca    -gencrl -out root.crl         # valid 180 days (on ROOTCA)
cat chain.pem issuing.crl root.crl > chain-crl.pem
openssl verify -crl_check_all -CAfile chain-crl.pem app1.crt
```

Publish `issuing.crl`, `root.crl` and `issuing.crt` under `http://pki.corp.example.com/` (any web server, e.g.
`python3 -m http.server 80` in a lab directory).

**Task 5 — OCSP.** Start the responder on PKI01 and query it from the client:

```bash
openssl ocsp -index issuing/index.txt -port 8888 -rsigner ocsp.crt -rkey ocsp.key -CA issuing/ca.crt -nmin 5 &
openssl ocsp -issuer issuing.crt -cert app1.crt -url http://ocsp.corp.example.com:8888 -CAfile chain.pem -resp_text
```

Compare CRL vs OCSP: size, freshness (CRL `nextUpdate` vs OCSP `nmin`), privacy (the responder learns which site
you visit — OCSP **stapling** on WEB01 fixes this: `ssl_stapling on; ssl_stapling_verify on;` in nginx).

**Task 6 — Key escrow.** Package Amira's encryption key and certificate as PKCS#12, encrypt the bundle with CMS
to **both** recovery agents' certificates, and recover it with RA2's key. Write the recovery procedure: who may
request recovery (HR + security), dual control, logging, and re-keying after recovery.

## 9. Verification

| # | Success criterion | Command |
|---|---|---|
| 1 | Chain www → Issuing CA 1 → Root CA R1 verifies; issuing CA has `CA:TRUE, pathlen:0` | `openssl verify`, `openssl x509 -ext basicConstraints` |
| 2 | `www.crt` contains CDP and AIA (OCSP + caIssuers) URLs | `openssl x509 -noout -ext authorityInfoAccess,crlDistributionPoints` |
| 3 | With `-crl_check_all`, www is OK and app1 fails with *error 23 certificate revoked* | Task 4 |
| 4 | OCSP returns `good` for www and `revoked` / `keyCompromise` for app1, and `Response verify OK` | Task 5 |
| 5 | The escrow envelope has two recipients and RA2 alone can recover the bundle | Task 6 |
| 6 | ROOTCA has no network adapter and its key never left it | VM settings, notes |

## 10. Expected Output

Real output of `scripts/build_pki.sh` (OpenSSL 3.0.13; dates differ):

```text

=== 1. Offline root CA (self-signed, 20 years, root of trust) ===
subject=C = US, O = Corp Example Lab, CN = Corp Example Root CA R1
notAfter=Dec 24 22:43:32 2046 GMT

=== 2. Issuing CA: CSR signed by the root (pathlen:0) ===
subject=C = US, O = Corp Example Lab, CN = Corp Example Issuing CA 1
issuer=C = US, O = Corp Example Lab, CN = Corp Example Root CA R1
X509v3 Basic Constraints: critical
    CA:TRUE, pathlen:0

=== 3. End-entity certificates from the issuing CA ===
www.crt: OK
app1.crt: OK
X509v3 CRL Distribution Points:
Full Name:
URI:http://pki.corp.example.com/issuing.crl
Authority Information Access:
OCSP - URI:http://ocsp.corp.example.com:8888
CA Issuers - URI:http://pki.corp.example.com/issuing.crt

=== 4. Revoke app1 (key compromise) and publish a CRL ===
Database updated
lastUpdate=Dec 29 22:43:33 2026 GMT
nextUpdate=Jan  5 22:43:33 2027 GMT
Serial Number: 1001
Revocation Date: Dec 29 22:43:33 2026 GMT
CRL entry extensions:
X509v3 CRL Reason Code:
Key Compromise
www.crt: OK
error 23 at 0 depth lookup: certificate revoked
error app1.crt: verification failed

=== 5. OCSP responder (signed by the delegated OCSP certificate) ===
Response verify OK
Responder Id: CN = Corp Example OCSP Responder
Cert Status: good
www.crt: good
Response verify OK
Responder Id: CN = Corp Example OCSP Responder
Cert Status: revoked
Revocation Reason: keyCompromise (0x1)
app1.crt: revoked

=== 6. Key escrow of the S/MIME encryption key to two recovery agents ===
recipients in escrow envelope: 2
subject=CN = Amira Haddad, emailAddress = amira@corp.example.com
Signing keys are NOT escrowed - escrowing them would break non-repudiation.
```

Representative nginx stapling check on WEB01:

```text
$ openssl s_client -connect www.corp.example.com:443 -status -CAfile root.crt </dev/null 2>/dev/null | grep -A3 'OCSP Response Status'
OCSP Response Status: successful (0x0)
    Response Type: Basic OCSP Response
    Version: 1 (0x0)
    Responder Id: CN = Corp Example OCSP Responder
```

## 11. Troubleshooting Scenarios

| # | Inject | Symptom |
|---|---|---|
| F1 | Generate `issuing.crl` with `-crldays 0 -crlhours 1`, wait an hour, verify `www.crt` with `-crl_check` | Every certificate fails although none is revoked |
| F2 | Configure nginx with `www.crt` only (no intermediate in the file) | Browsers on some clients fail with *unable to get local issuer certificate*; others work |
| F3 | Start the OCSP responder with `-rsigner www.crt -rkey www.key` | Client: *Response verify failure* |
| F4 | Use the issuing CA to sign a CSR with `-extensions v3_issuing` (a sub-CA) and issue a server certificate from it | Verification fails with *path length constraint exceeded* |

<details><summary>Answer key</summary>

| # | Root cause | Diagnose | Fix |
|---|---|---|---|
| F1 | CRL expired (`nextUpdate` in the past) — fail-closed clients reject everything | `openssl crl -noout -nextupdate`; verify error *CRL has expired* (12) | Publish CRLs before expiry (cron/systemd timer with monitoring of `nextUpdate`); root CRL needs a calendar reminder because the root is offline |
| F2 | Server does not send the intermediate; clients that cached it or fetch via AIA succeed, others fail | `openssl s_client -showcerts` shows depth 0 only | `ssl_certificate` file = leaf + intermediate (not the root) |
| F3 | OCSP responses signed by a certificate without EKU `OCSPSigning` from the issuer | `openssl ocsp ... -resp_text` → *missing ocspsigning usage* | Use the delegated `ocsp.crt` (`v3_ocsp`) or the CA itself |
| F4 | `pathlen:0` forbids a CA below the issuing CA | `openssl verify` error 25 | Do not create sub-CAs under the issuing CA; design tiers at the root |

</details>

## 12. Final Solution

The reference build is [scripts/build_pki.sh](scripts/build_pki.sh) with [configs/ca.cnf](configs/ca.cnf). In the
split build, ROOTCA holds `root/private/ca.key` only; PKI01 holds the issuing CA, publishes `issuing.crl`,
`root.crl` and `issuing.crt` over HTTP and runs OCSP on tcp/8888; WEB01 serves the leaf + intermediate with OCSP
stapling. `app1` is revoked for key compromise, visible by CRL and OCSP; Amira's encryption key is recoverable by
either recovery agent under the written dual-control procedure.

## 13. Lessons Learned

- Tiers limit blast radius: the root signs rarely and stays offline; the issuing CA is constrained.
- Revocation works only if clients can fetch fresh status — CRL expiry and OCSP availability are operational
  risks; decide soft-fail vs hard-fail consciously.
- Escrow encryption keys (data recovery), never signing keys (non-repudiation).
- Most PKI outages are operations faults: expired CRLs, missing intermediates, wrong signer certificates.

## 14. Cleanup and Reset

```bash
pkill -f 'openssl ocsp -index' 2>/dev/null
shred -u ~/pki2/*.key ~/pki2/*/private/*.key 2>/dev/null; rm -rf ~/pki2
```

On WEB01 remove the nginx TLS server block and `systemctl reload nginx`. Delete or revert the ROOTCA and PKI01 VMs,
and remove `Corp Example Root CA R1` from any client trust store you imported it into.
