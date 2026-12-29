# Lab 02-13 — PKI Incident: TLS Inspection, Malicious MITM and a Mis-Issued Certificate

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-13-pki-incident-tls-interception` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (one Ubuntu VM) |
| Requirements | Ubuntu 24.04, OpenSSL 3, Python 3 `cryptography`, tcpdump, tshark — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.5 (MITM), 2.10, 2.11.a–e |
| Validation status | Static review — both scripts, the loopback capture and the tshark/openssl commands were run here (OpenSSL 3.0.13, tshark 4.2.2); output in section 10 is real, key ids and pins change on every build |

> Everything runs on 127.0.0.1 with throw-away lab keys. Never install the lab's CAs in a real trust store, and never intercept TLS
> on a network you do not own and have not been authorised to inspect.

## 1. Objective

- Explain what a certificate proves and what it does not: a name is not an identity — the key is.
- Distinguish an **approved TLS inspection** proxy, a **malicious MITM** with look-alike CA names, and a **mis-issued** certificate from the real CA.
- Use chain validation, revocation (CRL), Authority/Subject Key Identifiers and SPKI pins, from the client and from a packet capture.
- Investigate a tampered client trust store and write a PKI incident report with containment and detection.

**Success criteria (measurable):** four identities classified with evidence (answer key table); the rogue root in
`evidence/pc-fin07-trust.pem` identified by its SKI and Not Before; the revoked serial and CRL number quoted; four planted faults (F1–F4) named with fixes.

## 2. Scenario

Finance users report that `web1.corp.example.com` "sometimes shows a different padlock". The network team says only the approved
TLS inspection proxy touches that traffic. The PKI team admits that a certificate request for web1 was approved last week by a
new operator. Your job: identify every certificate being served for web1, decide which are legitimate, and contain the rest.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| PKI-LAB | Generates the material, runs four `openssl s_server` instances and the analyst tools | Ubuntu 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    CL["Managed client<br/>(trusts Corp Example Root CA)"] -->|":9551"| D["direct: real web1<br/>Issuing CA 1"]
    CL -->|":9552"| I["inspection proxy<br/>TLS Inspection CA"]
    CL -->|":9553"| R["rogue MITM<br/>look-alike CA names"]
    CL -->|":9554"| M["mis-issued web1<br/>real Issuing CA 1, revoked"]
    SEN["tcpdump on lo<br/>(sensor view)"] -.-> CL
```

## 5. IP Addressing Table

| Identity | Listener | Chain served |
|---|---|---|
| direct | 127.0.0.1:9551 | web1 ← Corp Example Issuing CA 1 |
| inspect | 127.0.0.1:9552 | web1 ← Corp Example TLS Inspection CA |
| rogue | 127.0.0.1:9553 | web1 ← "Corp Example Issuing CA 1" (attacker key) |
| misissued | 127.0.0.1:9554 | web1 (+ login) ← Corp Example Issuing CA 1 |

## 6. VLAN Table

Not applicable — single VM, loopback only.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/build_pki_incident.py](scripts/build_pki_incident.py) | Corporate root, issuing CA, inspection CA, attacker look-alike CAs, four web1 identities, two CRLs, the tampered trust store and `inventory.csv` |
| [scripts/observe_endpoints.sh](scripts/observe_endpoints.sh) | Serves the four identities (TLS 1.2) and prints issuer, AKI, SPKI pin and verification with/without CRL |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

**Task 1 — Build and inventory (2.11.b).** `python3 scripts/build_pki_incident.py incident` and read `incident/inventory.csv`: the
known-good SPKI pin of web1 and the key ids of the corporate CAs. Why record pins and key ids, not just names?

**Task 2 — Observe from a client (2.10).** In terminal A start a capture: `sudo tcpdump -i lo -w lo.pcap 'tcp portrange 9551-9554'`.
In terminal B: `bash scripts/observe_endpoints.sh incident`. Stop the capture. For each port, compare issuer name, AKI and pin with the
inventory, and the two verification columns.

**Task 3 — Look inside the chains (2.11.a, 2.11.c).** For the rogue and the direct chain:
`openssl storeutl -noout -text -certs incident/rogue-chain.pem | grep -E 'Issuer:|Subject:|Not Before|Key Identifier' -A1`.
Which fields are identical and which differ? Explain how a client builds the chain (AKI → SKI) and why the rogue fails.

**Task 4 — Sensor view (2.10).** `tshark -r lo.pcap -Y 'tls.handshake.type==11' -T fields -e tcp.srcport -e x509ce.keyIdentifier -e x509sat.uTF8String`.
The certificate is readable because the servers use TLS 1.2. Write a detection idea for the SIEM: certificate for an internal name whose
issuer key id is not in the inventory. What changes with TLS 1.3?

**Task 5 — Revocation (2.10).** `openssl crl -in incident/trust/issuing1.crl -noout -text` — find the CRL number, the revoked serial and
the reason; match it with `openssl x509 -in incident/misissued-chain.pem -noout -serial -ext subjectAltName`. Why did the misissued
certificate pass the managed-client check?

**Task 6 — The tampered client (F1).** `openssl storeutl -noout -text -certs incident/evidence/pc-fin07-trust.pem | grep -E 'Subject:|Not Before|Key Identifier' -A1`.
Then `cd incident && openssl verify -CAfile evidence/pc-fin07-trust.pem -untrusted rogue-chain.pem -verify_hostname web1.corp.example.com rogue-chain.pem`.
Explain the result and how the extra root could have been installed. Which host telemetry would have recorded it?

**Task 7 — Inspection policy (2.10).** The approved proxy is also a MITM. List what it gives the SOC, what it costs (pinning breaks,
proxy CA becomes a crown jewel, privacy), and which categories must bypass it.

**Task 8 — Incident report.** Timeline, four identities with verdicts, containment (remove root from PC-FIN07 and hunt for it elsewhere,
block the MITM host, confirm revocation is published and checked), root cause (F2–F4), and two detections.

## 9. Verification

| Check | Pass condition |
|---|---|
| Classification | direct legit; inspect approved; rogue malicious; misissued revoked |
| Rogue evidence | AKI ≠ Issuing CA 1 key id; root SKI ≠ corporate root; rogue root Not Before ≈ build date − 2 days |
| Misissued evidence | AKI = Issuing CA 1; pin ≠ inventory; serial in CRL number 7 with reason keyCompromise |
| Tampered store | Rogue chain verifies `OK` with `pc-fin07-trust.pem` only |
| Report | F1–F4 with fixes and two detections |

## 10. Expected Output

As run here (values differ per build):

```text
$ bash scripts/observe_endpoints.sh incident
port   id         issuer CN of leaf               leaf AKI    leaf SPKI sha256 pin                          verify    verify+CRL
9551   direct     Corp Example Issuing CA 1       83d69ac6... 1OwiADOipGy3HypfTfodZmfwQdNRSvMxC7TO0uccoVk=  OK        OK
9552   inspect    Corp Example TLS Inspection CA  01f2b498... Y4T7mh/jz/b55lyxFh4pM6aAmYOKpqSulnRy0VPXW68=  OK        OK
9553   rogue      Corp Example Issuing CA 1       9a41f21a... /UfUm0pzNFAbiotcQg55uLAEP3nq2TUP1qkIallFTqQ=  error 20  error 20 at 1 depth lookup: unable to get local issuer certificate
9554   misissued  Corp Example Issuing CA 1       83d69ac6... l3vfTs28qR5TP9SAkiR6bILTANOEhmhBcM8/it7EXVw=  OK        error 23 at 0 depth lookup: certificate revoked

$ tshark -r lo.pcap -Y 'tls.handshake.type==11' -T fields -e tcp.srcport -e x509ce.keyIdentifier
9551	83d69ac6a1d8479e1937dcfc996e5e48840c9ee4,5cb61752f7110dc7e54ba5210a04d62ba31b1e0b
9552	01f2b4984855822383c2366f22afc93e6772d3a0,5cb61752f7110dc7e54ba5210a04d62ba31b1e0b
9553	9a41f21a6bc2a84ca62e2a6d3476a3e040106f79,0b187ea36d79dcd534b32c6222d7fc52545451bd
9554	83d69ac6a1d8479e1937dcfc996e5e48840c9ee4,5cb61752f7110dc7e54ba5210a04d62ba31b1e0b
```

The second key id in each row is the intermediate's AKI, i.e. the root key: the same for 9551, 9552 and 9554 (corporate root), different
for 9553. On the tampered store, the rogue chain verifies:

```text
$ openssl verify -CAfile evidence/pc-fin07-trust.pem -untrusted rogue-chain.pem -verify_hostname web1.corp.example.com rogue-chain.pem
rogue-chain.pem: OK
```

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| F1 | Extra root in PC-FIN07's store | No warning for the rogue MITM on one host | Compare the host's store with the corporate baseline (SKI list) | Remove; restrict who can add roots; alert on store changes |
| F2 | Revocation not checked | Misissued certificate accepted | Verify with and without `-crl_check` | Enable CRL/OCSP checking; OCSP stapling |
| F3 | Trust decisions by issuer name | Rogue chain "looks right" | AKI/SKI and pins vs inventory | Pin or inventory keys, not names |
| F4 | CA approved a CSR without owner check | Valid certificate in the wrong hands | Issuance log, SAN list | Revoke; issuance approval workflow; monitor issuance |

Lab environment issues: `bind: Address already in use` → `pkill -f 'openssl s_server -accept 127.0.0.1:955'`;
tshark shows no certificates → the capture started after the handshakes, or a server negotiated TLS 1.3 (check the `-tls1_2` option).

## 12. Final Solution

See [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md). Containment: remove the rogue root from PC-FIN07 and sweep all endpoints for its
SKI; block the MITM listener; confirm the CRL (number 7) is published and that clients enforce revocation; keep the inspection proxy
with documented bypass categories.

## 13. Lessons Learned

- A certificate binds a **key** to a name; identical names with a different key are a different identity.
- MITM is defeated by validation, not by encryption alone — one extra root or one disabled revocation check is enough to lose.
- Approved interception is still interception: protect its CA and limit its scope.
- On TLS 1.2 a sensor can read certificates; on TLS 1.3 move this detection to endpoints, proxies and active scans.

## 14. Cleanup and Reset

1. `pkill -f 'openssl s_server -accept 127.0.0.1:955'` (the script stops its servers on exit).
2. `rm -rf incident/ lo.pcap` — all keys are throw-away lab keys.
3. Confirm no lab CA was added to the VM's own store: `ls /usr/local/share/ca-certificates/` should not list any lab file.
