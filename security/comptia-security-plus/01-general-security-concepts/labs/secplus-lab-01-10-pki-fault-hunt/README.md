# Lab 01-10 — PKI Fault Hunt: Ten Certificate Bundles, an Expired CRL and a Fake Sub-CA

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-10-pki-fault-hunt` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation); optional Ubuntu VM with nginx to reproduce client symptoms |
| Requirements | Python 3.10+ with the `cryptography` package, OpenSSL 3 (free); optional nginx and curl |
| Exam mapping | CompTIA Security+ SY0-801 — 1.3 (1.3.a, 1.3.b, 1.3.c, 1.3.f) |
| Validation status | `build_faulty_pki.py` (build, `--renew-crl`, `--reissue`), `pki_audit.py` and the OpenSSL diagnostics were executed (Python 3.13, cryptography 50, OpenSSL 3.0.13) while writing the lab; section 10 is real output. nginx/curl symptoms are representative |

> Lab-only: the script writes unencrypted CA and server keys into the estate directory. Never reuse them.

## 1. Objective

- Audit a certificate estate of ten web services against a written PKI policy, using a script for the mechanical
  checks and OpenSSL for proof (1.3.b, 1.3.f).
- Diagnose faults across the whole chain: **root of trust**, intermediate delivery, a "CA" without CA rights,
  revocation (**CRL**), expiry, SANs and **wildcard** policy, **key length/algorithm**, lifetime, and a
  **public/private key** mismatch (1.3.a, 1.3.b, 1.3.c).
- Recognise **masking faults**: an expired CRL hides a revoked certificate behind a different error.
- Fix in the right order (trust anchors and revocation first, then leaf certificates), and prove the fix.

## 2. Scenario

Corp Example's web farm shows "random" TLS problems: the shop is down, VPN clients on new laptops fail, mail
clients warn, an auditor flagged a 1024-bit key, and HR's certificate was revoked last week after its key leaked —
yet nobody has seen a revocation error. The PKI policy says: chains end at *Corp Example Root CA R1*; only *Issuing
CA 1* issues server certificates; validity ≤ 398 days; SAN required; no wildcards in `corp.example.com`; RSA
≥ 2048 or EC ≥ P-256; CRL published every 7 days. You get the deployed bundles (`sites/<host>/server.crt`,
`chain.crt`, `server.key`), the trust anchors and the published CRL.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| PKIAUDIT01 | Ubuntu 24.04 VM (or any host) with Python 3 + cryptography and OpenSSL 3 | Builds the estate, runs the audit, re-issues | Yes |
| WEB01 (optional) | Ubuntu Server 24.04 VM with nginx | Serves one or two broken bundles to see client behaviour | Yes |

## 4. Topology

```mermaid
flowchart TB
    R["Corp Example Root CA R1<br/>root.crt (trust anchor)"] --> I["Issuing CA 1<br/>issuing.crt, issuing.crl"]
    R --> D["'Dev CA'<br/>devca.crt (CA:FALSE!)"]
    I --> S1["www, shop, mail, vpn, legacy,<br/>api, portal, hr, intranet"]
    D --> S2["dev"]
    C["Clients (trust root.crt,<br/>check CRL)"] -- "TLS" --> W["WEB01 10.0.100.80<br/>nginx: one server block per site"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| PKIAUDIT01 | eth0 | 10.0.99.30/24 | Audit workstation |
| WEB01 (optional) | eth0 | 10.0.100.80/24 | Hosts `*.corp.example.com` names via `/etc/hosts` on the client |

## 6. VLAN Table

Not applicable — the lab is file-based; the optional web server sits on one host-only network.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/build_faulty_pki.py](scripts/build_faulty_pki.py) | Builds the as-found estate; `--renew-crl` and `--reissue` are the repair tools |
| [scripts/pki_audit.py](scripts/pki_audit.py) | Policy audit of every bundle plus CRL freshness |

## 8. Implementation Steps

**Task 1 — Build the estate and audit it.**

```bash
pip install cryptography                  # or: sudo apt install python3-cryptography
python3 scripts/build_faulty_pki.py ~/estate
python3 scripts/pki_audit.py ~/estate
```

**Task 2 — Prove each finding with OpenSSL.** Never trust a single tool. For every FAIL, run the matching command
and record the evidence:

```bash
cd ~/estate
openssl verify -CAfile root.crt -untrusted sites/shop/chain.crt sites/shop/server.crt
openssl x509 -in sites/mail/server.crt -noout -subject -ext subjectAltName
openssl verify -CAfile root.crt -untrusted sites/dev/chain.crt sites/dev/server.crt
openssl x509 -in devca.crt -noout -ext basicConstraints
openssl x509 -in sites/legacy/server.crt -noout -text | grep 'Public-Key'
diff <(openssl x509 -in sites/portal/server.crt -noout -pubkey) <(openssl pkey -in sites/portal/server.key -pubout)
openssl crl -in issuing.crl -noout -lastupdate -nextupdate
openssl verify -crl_check -CRLfile issuing.crl -CAfile root.crt -untrusted sites/hr/chain.crt sites/hr/server.crt
```

**Task 3 — Find the masked fault.** Every site that chains correctly fails the revocation check with *CRL has
expired* — including hr. Ask: *what would the hr error be if the CRL were fresh?* Renew the CRL with the issuing CA
key, then audit again:

```bash
python3 scripts/build_faulty_pki.py --renew-crl ~/estate
python3 scripts/pki_audit.py ~/estate
```

hr now reports *certificate revoked*. Its key leaked a week ago; while the CRL was expired, soft-fail clients
accepted the revoked certificate and hard-fail clients rejected every site.

**Task 4 — (Optional) See client symptoms.** On WEB01 serve shop, vpn and mail with nginx
(`ssl_certificate` = `server.crt` + `chain.crt` concatenated, `ssl_certificate_key` = `server.key`) and connect
with `curl --cacert root.crt https://shop.corp.example.com/`. Try `portal`: nginx refuses to start
(`key values mismatch`) — a deployment fault that becomes an outage if someone runs `restart` instead of
`nginx -t` (see lab 01-04).

**Task 5 — Remediate in the right order.**

1. Trust and revocation: renew the CRL and automate renewal with monitoring of `nextUpdate`; have the root revoke
   the *Dev CA* certificate and remove it everywhere.
2. Compromised/invalid leaves: hr (revoked — new key), portal (key mismatch — find the real key or re-key), dev
   (issued by a non-CA).
3. Policy violations: shop (expired), mail (no SAN), legacy (RSA-1024), api (wildcard), intranet (825-day
   lifetime), vpn (chain file empty).

```bash
python3 scripts/build_faulty_pki.py --reissue ~/estate api dev hr intranet legacy mail portal shop vpn
python3 scripts/pki_audit.py ~/estate
```

**Task 6 — Prevention.** Write five monitoring checks (for example: days to expiry < 30, CRL `nextUpdate` < 2
days, chain completeness from the outside with `openssl s_client -showcerts`, key size/algorithm in CT/inventory,
certificates issued by anything other than the issuing CA).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Every finding in the first audit is backed by an OpenSSL command output in your notes | Task 2 |
| 2 | You explain why hr shows *CRL has expired* before and *certificate revoked* after the CRL renewal | Task 3 |
| 3 | Remediation order justified (trust/revocation → compromised → policy) | Notes |
| 4 | Final audit: 10 × PASS, 0 finding groups | Section 10 |
| 5 | The Dev CA is revoked by the root and absent from all chain files | `grep -l 'Dev CA'` on decoded chains |

## 10. Expected Output

Real output — as found:

```text
$ python3 scripts/pki_audit.py ~/estate
FAIL  api       revocation check: CRL has expired; wildcard *.corp.example.com used - forbidden for the corp.example.com zone by PKI policy
FAIL  dev       chain: invalid CA certificate
FAIL  hr        revocation check: CRL has expired
FAIL  intranet  revocation check: CRL has expired; lifetime 825 days > 398-day policy
FAIL  legacy    revocation check: CRL has expired; RSA 1024-bit key (< 2048)
FAIL  mail      revocation check: CRL has expired; no SAN - modern clients ignore the CN
FAIL  portal    revocation check: CRL has expired; server.key does not match server.crt
FAIL  shop      chain: certificate has expired; expired 2026-12-06
FAIL  vpn       chain: unable to get local issuer certificate; chain file empty - server will not send the intermediate
FAIL  www       revocation check: CRL has expired
FAIL  CRL       issuing.crl expired 2026-12-26 - fail-closed clients reject ALL certificates

11 finding group(s)
```

Real output — after `--renew-crl`:

```text
FAIL  api       wildcard *.corp.example.com used - forbidden for the corp.example.com zone by PKI policy
FAIL  dev       chain: invalid CA certificate
FAIL  hr        revocation check: certificate revoked
FAIL  intranet  lifetime 825 days > 398-day policy
FAIL  legacy    RSA 1024-bit key (< 2048)
FAIL  mail      no SAN - modern clients ignore the CN
FAIL  portal    server.key does not match server.crt
FAIL  shop      chain: certificate has expired; expired 2026-12-06
FAIL  vpn       chain: unable to get local issuer certificate; chain file empty - server will not send the intermediate
PASS  www       ok

9 finding group(s)
```

Real output — OpenSSL evidence (selection):

```text
$ openssl x509 -in sites/mail/server.crt -noout -subject -ext subjectAltName
No extensions in certificate
subject=O = Corp Example Lab, CN = mail.corp.example.com
$ openssl verify -CAfile root.crt -untrusted devca.crt sites/dev/server.crt
O = Corp Example Lab, CN = Corp Example Dev CA
error 79 at 1 depth lookup: invalid CA certificate
$ openssl x509 -in devca.crt -noout -ext basicConstraints
X509v3 Basic Constraints: critical
    CA:FALSE
$ openssl x509 -in sites/portal/server.crt -noout -pubkey | sha256sum ; openssl pkey -in sites/portal/server.key -pubout | sha256sum
d9984e1561a4d3d88f4ad127c72c10bc80fe26bb42c9b4355ef78bffc7b6604b  -
ea9d8e726eb074cc2afa06e0d6dd98baae41e6e8a37f449ad02e74ed87037ce4  -
```

Real output — after re-issuing:

```text
reissued api.corp.example.com serial …, valid to 2028-01-30
reissued dev.corp.example.com serial …, valid to 2028-01-30
reissued hr.corp.example.com serial …, valid to 2028-01-30
reissued intranet.corp.example.com serial …, valid to 2028-01-30
reissued legacy.corp.example.com serial …, valid to 2028-01-30
reissued mail.corp.example.com serial …, valid to 2028-01-30
reissued portal.corp.example.com serial …, valid to 2028-01-30
reissued shop.corp.example.com serial …, valid to 2028-01-30
reissued vpn.corp.example.com serial …, valid to 2028-01-30
PASS  api       ok
PASS  dev       ok
PASS  hr        ok
PASS  intranet  ok
PASS  legacy    ok
PASS  mail      ok
PASS  portal    ok
PASS  shop      ok
PASS  vpn       ok
PASS  www       ok

0 finding group(s)
```

## 11. Troubleshooting Scenarios

The estate contains ten planted faults (nine site groups plus the CRL). Reproduce each symptom before reading the
key.

| # | Site | Symptom a user reports |
|---|---|---|
| T1 | (all) | Some clients reject every site; others accept a revoked one |
| T2 | shop | "Your connection is not private" since 6 December |
| T3 | vpn | Works on old laptops, fails on newly imaged ones |
| T4 | mail | Name mismatch warning although the CN is correct |
| T5 | dev | Untrusted certificate even though the root is installed |
| T6 | legacy | Auditor finding; modern clients refuse the handshake |
| T7 | api | Policy finding: one stolen key would impersonate every host |
| T8 | portal | Web server will not start after the renewal |
| T9 | hr | Nobody noticed a revoked certificate |
| T10 | intranet | Policy finding; some clients reject the certificate |

<details><summary>Answer key</summary>

| # | Root cause | Fix |
|---|---|---|
| T1 | `issuing.crl` `nextUpdate` in the past | Renew; automate publication; alert on `nextUpdate` |
| T2 | Leaf expired (issued 420 days ago for 397 days) | Re-issue; expiry monitoring and automated renewal (ACME internally) |
| T3 | `chain.crt` empty — server sends only the leaf; old laptops had the intermediate cached | Deploy leaf + intermediate |
| T4 | No SAN extension; clients match SANs only | Re-issue with SAN |
| T5 | Dev CA certificate has `CA:FALSE`; someone signed a CSR with a server profile and used it as a CA | Revoke Dev CA at the root; issue from Issuing CA 1 only |
| T6 | RSA 1024-bit key (insufficient key length) | New EC P-256 or RSA ≥ 3072 key |
| T7 | `*.corp.example.com` wildcard forbidden by policy | Specific SAN per service |
| T8 | `server.key` belongs to another certificate | Use the matching key (compare SPKI hashes) or re-key |
| T9 | Revoked (key compromise) but masked by the expired CRL | Fresh CRL / OCSP; re-key and re-issue |
| T10 | 825-day lifetime exceeds the 398-day policy | Re-issue ≤ 397 days |

</details>

## 12. Final Solution

After `--renew-crl` and `--reissue` the audit reports ten PASS lines and zero finding groups (section 10). The
written remediation report contains the evidence per finding, the corrected order of work, the revocation of the
Dev CA by the root, and the five monitoring checks.

## 13. Lessons Learned

- PKI errors chain: an expired CRL hides other faults; always fix trust and revocation first.
- Intermediate delivery is the server's job; client caches make the fault look random.
- Policy (lifetime, SAN, wildcard, key size) is only real if something checks it continuously.
- A certificate and a key are a pair; compare public-key hashes before deploying.

## 14. Cleanup and Reset

```bash
shred -u ~/estate/private/*.key ~/estate/sites/*/server.key 2>/dev/null; rm -rf ~/estate
```

On WEB01 remove the lab server blocks from `/etc/nginx/sites-enabled/`, `nginx -t && systemctl reload nginx`, and
remove the lab names from `/etc/hosts` on clients.
