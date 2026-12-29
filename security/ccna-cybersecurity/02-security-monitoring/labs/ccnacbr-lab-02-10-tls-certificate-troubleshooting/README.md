# Lab 02-10 — TLS and Certificate Troubleshooting

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-10-tls-certificate-troubleshooting` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (one Ubuntu VM) |
| Requirements | Ubuntu 24.04, OpenSSL 3, Python 3 `cryptography`, optional Wireshark — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.3.e, 2.10, 2.11.a–e |
| Validation status | Static review — all three scripts were run here with OpenSSL 3.0.13 and cryptography 50 on 127.0.0.1; output in section 10 is real |

## 1. Objective

- Diagnose certificate failures from the exact OpenSSL error and the X.509 field behind it: validity, SAN/CN, issuer chain, basic constraints, key usage / EKU, key size, revocation (CRL).
- Diagnose TLS handshake failures caused by **protocol version** and **cipher suite / key exchange** mismatches.
- Explain the security impact of each failure and why "click through the warning" defeats PKI.
- State what a passive sensor sees for each case in TLS 1.2 vs TLS 1.3.

**Success criteria (measurable):** all ten certificate cases and five tickets classified with the exact error number/text,
the field or setting that proves it, the risk, and the fix (answer key tables); case10 explained as a tool difference.

## 2. Scenario

After a weekend of changes the helpdesk has five TLS tickets and the PKI team has a folder of certificates "that might
be wrong". You are the SOC analyst on rotation: triage every item, tell operations what to fix, and tell the SOC lead
which of these failures could also be an attack.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| TLS-LAB | Runs the CA script, five `openssl s_server` instances and the clients on 127.0.0.1 | Ubuntu 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph TLSLAB["TLS-LAB (127.0.0.1)"]
      C["openssl s_client<br/>curl"] -->|":9441 baseline"| S1["s_server good chain"]
      C -->|":9442"| S2["leaf only"]
      C -->|":9443 client max TLS 1.2"| S3["TLS 1.3 only"]
      C -->|":9444 client ECDHE only"| S4["static-RSA suite only"]
      C -->|":9445"| S5["wrong-name certificate"]
    end
```

## 5. IP Addressing Table

| Service | Address | Ticket |
|---|---|---|
| s_server baseline | 127.0.0.1:9441 | T1 |
| s_server leaf only | 127.0.0.1:9442 | T2 |
| s_server TLS 1.3 only | 127.0.0.1:9443 | T3 |
| s_server AES256-GCM-SHA384 only | 127.0.0.1:9444 | T4 |
| s_server wrong name | 127.0.0.1:9445 | T5 |

## 6. VLAN Table

Not applicable — everything runs on the loopback interface of one VM.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/make_cert_cases.py](scripts/make_cert_cases.py) | Root + issuing CA, CRL and ten certificate cases (with keys and chain files) |
| [scripts/diagnose_certs.sh](scripts/diagnose_certs.sh) | Verifies every case like a TLS client: chain, CRL, purpose, hostname, security level 2 |
| [scripts/tls_tickets.sh](scripts/tls_tickets.sh) | Starts five misconfigured servers and probes each |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

**Task 1 — Build.** `sudo apt install -y python3-cryptography openssl` (or `pip install cryptography`), then
`python3 scripts/make_cert_cases.py cases`. List the files: which are secret (`*.key`), which are public?

**Task 2 — Read before you verify (2.11.b).** For each case run
`openssl x509 -in cases/caseNN-*.pem -noout -subject -issuer -dates -ext subjectAltName,extendedKeyUsage,basicConstraints` and
`openssl x509 -in ... -noout -text | grep -E 'Public-Key|Signature Algorithm'`. Predict the failure **before** Task 3.

**Task 3 — Verify like a client (2.10).** `bash scripts/diagnose_certs.sh cases`. Read the `openssl verify` options in the
script: `-CAfile` (trust anchor + CRL), `-untrusted` (what the server sends), `-crl_check`, `-purpose sslserver`,
`-verify_hostname`, `-auth_level 2` (minimum key strength). Fill in the case table: error, field, risk, fix.
Explain case10: OpenSSL falls back to the CN when no SAN exists, browsers do not.

**Task 4 — Revocation (2.10).** `openssl crl -in cases/issuing.crl -noout -text`: find the revoked serial and reason.
Compare with `openssl x509 -in cases/case09-revoked.pem -noout -serial`. Discuss CRL vs OCSP and what happens when the
CRL cannot be fetched (soft-fail vs hard-fail).

**Task 5 — Server tickets (2.11.a, 2.11.c, 2.11.d).** `bash scripts/tls_tickets.sh cases`. For T3 and T4, rerun the probe by
hand with `-msg` to see the ClientHello offer and the alert:
`echo | openssl s_client -connect 127.0.0.1:9444 -tls1_2 -cipher 'ECDHE+AESGCM' -msg 2>&1 | grep -E 'ClientHello|Alert'`
(start the servers again in another terminal by copying the `start` lines from the script). Decode the suite names:
`AES256-GCM-SHA384` = RSA key exchange (no forward secrecy), AES-256-GCM, SHA-384; `ECDHE-RSA-AES256-GCM-SHA384` = ECDHE key
exchange, RSA authentication.

**Task 6 — Monitoring view (2.3.e).** Optional: `sudo tcpdump -i lo -w tickets.pcap 'tcp portrange 9441-9445'` while running
Task 5, open it in Wireshark with filter `tls.handshake.type == 1 || tls.alert_message`. For each ticket: which fields can a
sensor read? Then write three detection ideas for the SOC (see answer key part C).

**Task 7 — Attack or accident?** For each failure say whether it could indicate an attack (e.g. hostname mismatch or self-signed
on a known site = possible MITM; revoked = key compromise) and what extra evidence you would look for.

## 9. Verification

| Check | Pass condition |
|---|---|
| Case table | 10 rows: error text, X.509 field, risk, fix |
| Tickets | 5 rows: observed alert/error, root cause, fix |
| Revocation | Revoked serial matched; reason keyCompromise noted |
| Cipher suite decoding | Key exchange, authentication, bulk cipher and hash named for two suites |
| Sensor view | Visible fields per ticket listed for TLS 1.2 and 1.3 |

## 10. Expected Output

`diagnose_certs.sh` as run here (OpenSSL 3.0.13):

```text
case                   openssl verify result                                        key / signature
case01-good            case01-good.pem: OK                                           Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
case02-expired         certificate has expired                                       Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
case03-notyet          certificate is not yet valid                                  Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
case04-wrongname       hostname mismatch                                             Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
case05-selfsigned      self-signed certificate                                       Signature Algorithm: sha256WithRSAEncryption  Public-Key: (2048 bit)
case06-clientauth      unsuitable certificate purpose                                Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
case07-weakkey         EE certificate key too weak                                   Signature Algorithm: ecdsa-with-SHA256  Public-Key: (1024 bit)
case08-nochain         unable to get local issuer certificate                        Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
case09-revoked         certificate revoked                                           Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
case10-cnonly          case10-cnonly.pem: OK                                         Signature Algorithm: ecdsa-with-SHA256  Public-Key: (2048 bit)
```

`tls_tickets.sh` as run here:

```text
T1 baseline (default client)                 Ciphersuite: TLS_AES_256_GCM_SHA384;Protocol version: TLSv1.3;
T2 users report 'untrusted' errors           verify error:num=20:unable to get local issuer certificate;
T3 legacy app limited to TLS 1.2             tlsv1 alert protocol version;
T4 hardened client: ECDHE suites only        sslv3 alert handshake failure;
T5 new server, old name                      verify error:num=62:hostname mismatch;
```

## 11. Troubleshooting Scenarios

The ten certificate cases and five tickets **are** the injected faults. Additional lab-environment issues:

| Symptom | Cause | Fix |
|---|---|---|
| `ModuleNotFoundError: cryptography` | Package missing | `sudo apt install python3-cryptography` |
| `unable to get certificate CRL` for every case | `issuing.crl` missing from the bundle (generator interrupted) | Re-run `make_cert_cases.py` into an empty folder |
| case07 shows OK | `-auth_level 2` removed, or a system policy lowered the security level | Keep `-auth_level 2`; check `/etc/ssl/openssl.cnf` `CipherString` |
| `bind: Address already in use` | Servers from a previous run still listening | `pkill -f 'openssl s_server -accept 127.0.0.1:94'` |

## 12. Final Solution

See [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md). Operations fixes: renew/repair cases 02–09, add SAN to case10,
serve the full chain (T2), enable TLS 1.2 with ECDHE + AEAD alongside 1.3 (T3), replace static-RSA suites (T4), deploy the
right certificate (T5).

## 13. Lessons Learned

- Every certificate error maps to one field; learn the field and the fix is obvious.
- Several failures (name mismatch, self-signed, revoked) are exactly what an attacker in the middle produces — users must not click through.
- Different clients validate differently (CN fallback, AIA fetching, revocation soft-fail): test with the client that matters.
- Forward secrecy comes from the key exchange (ECDHE), not from the certificate.

## 14. Cleanup and Reset

1. `pkill -f 'openssl s_server -accept 127.0.0.1:94'` (the script also stops its servers on exit).
2. `rm -rf cases/ tickets.pcap` — the keys are throw-away lab keys; delete them.
