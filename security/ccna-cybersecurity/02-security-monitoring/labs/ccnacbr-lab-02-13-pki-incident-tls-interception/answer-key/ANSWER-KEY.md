# Answer Key — Lab 02-13

Key identifiers and pins are random per build; compare **relations** (same/different), not the literal values.

## The four identities of web1.corp.example.com

| Port | Identity | Managed client (corp trust, no CRL) | With CRL | Analyst evidence | Verdict |
|---|---|---|---|---|---|
| 9551 | direct | OK | OK | Leaf pin = inventory pin; AKI = real Issuing CA 1 key id | Legitimate |
| 9552 | inspect | OK | OK | Issuer "Corp Example TLS Inspection CA" (subordinate of the corporate root, listed in inventory); different leaf key, short validity | **Approved interception** — a policy-authorised MITM. Check that excluded categories (health, banking, HR self-service) bypass it |
| 9553 | rogue | error 20 | error 20 | Issuer and root **names identical** to the corporate CAs, but the AKI and the root's key id differ; root created two days ago | **Malicious MITM** (2.5). Managed clients warn — unless the rogue root was installed (PC-FIN07) |
| 9554 | misissued | **OK** | error 23 revoked | Signed by the real Issuing CA 1 (same AKI as direct) but a different leaf key; SAN adds login.corp.example.com; issued 3 days ago | **Mis-issuance / CA process compromise** — only revocation checking stops it |

## Planted faults

| # | Fault | Effect | Fix |
|---|---|---|---|
| F1 | PC-FIN07 store contains a second "Corp Example Root CA" (`evidence/pc-fin07-trust.pem`, newer Not Before, different SKI) | Rogue MITM verifies OK on that host — users see no warning | Remove the root; investigate how it was installed (admin rights, script); enforce trust store by policy; alert on root store changes (Windows event 4657/registry, Sysmon 12/13) |
| F2 | Clients do not check revocation (soft-fail / disabled) | Misissued certificate accepted | Enable revocation checking; OCSP stapling on servers; short-lived certificates |
| F3 | Analyst compares issuer **names** | Rogue chain "looks" corporate | Compare AKI/SKI and SPKI pins against the inventory; names are not identities |
| F4 | The CA approved a CSR for web1 + login without owner verification | Misissued certificate exists | Revoke (done: CRL number 7, reason keyCompromise); require owner approval and CAA-style restrictions; CT-style issuance monitoring |

## Impact on monitoring (2.10)

- The inspection proxy gives the SOC decrypted visibility, but breaks certificate pinning and moves trust to the proxy (protect its CA key like a root).
- A malicious MITM on TLS 1.2 is visible to a sensor through the certificate fields (issuer key id, validity, pin); in TLS 1.3 the
  certificate is encrypted — use endpoint telemetry, proxy logs or active scanning instead.
- Certificates protect only if clients validate chain, name, validity and revocation.

## Success criteria

Four identities classified with evidence; F1–F4 found; incident report lists the rogue root SKI and the misissued serial,
containment (remove root, revoke, block MITM host), and two detection rules.
