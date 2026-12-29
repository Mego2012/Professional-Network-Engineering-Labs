# Answer Key — Lab 02-10

## Part A — certificate cases (`diagnose_certs.sh`)

| Case | OpenSSL result | X.509 field that proves it | Risk if a user clicks through | Fix |
|---|---|---|---|---|
| case01-good | OK | — | — | — |
| case02-expired | error 10 *certificate has expired* | `notAfter` in the past | Key may be retired or compromised; revocation info no longer maintained | Renew; monitor expiry (alert at 30 days) |
| case03-notyet | error 9 *not yet valid* | `notBefore` in the future | Often a wrong clock on server or client | Fix NTP; re-issue if the date is wrong |
| case04-wrongname | error 62 *hostname mismatch* | SAN = intranet.corp.example.com | Classic sign of MITM or wrong server | Re-issue with the correct SAN |
| case05-selfsigned | error 18 *self-signed certificate* | Issuer = Subject, no chain | Anyone can make one — no identity assurance | Issue from the enterprise CA |
| case06-clientauth | error 26 *unsuitable certificate purpose* | EKU = clientAuth only | Certificate misuse | Re-issue with EKU serverAuth |
| case07-weakkey | error 66 *EE certificate key too weak* (with `-auth_level 2`) | RSA 1024-bit | Factorable within reach of well-funded attackers; rejected by policy | ≥ RSA 2048 or ECDSA P-256 |
| case08-nochain | error 20 *unable to get local issuer certificate* | Server sends the leaf only | Some clients fetch the intermediate (AIA), others fail — inconsistent outages | Serve leaf + intermediate |
| case09-revoked | error 23 *certificate revoked* | Serial listed in issuing.crl, reason keyCompromise | Private key known to be compromised | Replace key and certificate; investigate |
| case10-cnonly | **OK in OpenSSL** | No SAN; name only in CN | Modern browsers reject CN-only certificates (RFC 6125/RFC 9525 rely on SAN) — a tool may pass what a browser refuses | Always include SAN |

## Part B — TLS server tickets (`tls_tickets.sh`)

| Ticket | Observed | Root cause | Fix |
|---|---|---|---|
| T1 | TLS 1.3, TLS_AES_256_GCM_SHA384 | Baseline | — |
| T2 | verify error 20 | Server configured with leaf only (case08) | Add the issuing CA to the served chain |
| T3 | `tlsv1 alert protocol version` | Server TLS 1.3 only; legacy client max TLS 1.2 | Enable TLS 1.2 with ECDHE+AEAD suites, or upgrade the client — never re-enable TLS 1.0/1.1 |
| T4 | `sslv3 alert handshake failure` | Server offers only `AES256-GCM-SHA384` (static RSA key exchange); client offers only ECDHE suites → no shared cipher suite | Server: ECDHE suites (forward secrecy) |
| T5 | verify error 62 | Server presents intranet.corp.example.com certificate | Correct certificate or add SAN |

## Part C — monitoring view (2.10, 2.3.e)

A sensor sees: TLS version offered/negotiated, cipher suites, SNI, and in TLS 1.2 the certificate chain (subject, issuer,
validity, key size). In TLS 1.3 the certificate is encrypted. Detections to propose: self-signed or unknown-issuer server
certificates on outbound sessions, expired certificates, certificates issued days before use, TLS < 1.2, static-RSA suites.

Success criteria: ten cases and five tickets classified with the exact error, field, risk and fix.
