# Lab 01-05 — AAA, Zero Trust and Non-Repudiation: Short-Lived SSH Certificates, Device Posture and a Tamper-Evident Log

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-05-aaa-zero-trust-ssh-ca` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation or physical lab hosts |
| Requirements | Ubuntu Server 24.04 LTS VMs (free) with OpenSSH 9.x and libpam-google-authenticator; Python 3.10+; OpenSSL 3; a TOTP app (any free authenticator) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.1 (1.1.a, 1.1.b, 1.1.c), 1.3.d |
| Validation status | `zt_cert_broker.py`, `hashchain_log.py`, `ssh-keygen` certificate signing/inspection, `sshd -t`/`sshd -T` on `configs/sshd/zt.conf` and the OpenSSL head signature were executed (OpenSSH 9.6p1, OpenSSL 3.0.13, Python 3.13) while writing the lab — that output is real. Interactive SSH logins with TOTP and the journal output are representative |

## 1. Objective

- Implement the three **A**s of **AAA** for administrative SSH: **authentication** (CA-signed certificate + TOTP
  = MFA), **authorization** (certificate principals mapped to accounts, **least privilege**), **accounting**
  (verbose sshd logs plus a decision log) (1.1.a).
- Apply **Zero Trust principles**: verify explicitly on every request (identity, MFA, device inventory and
  health), no standing credentials (8-hour or 4-hour certificates), assume breach (no forwarding, per-role
  principals) (1.1.a).
- Provide **non-repudiation** with a hash-chained log whose head is signed by the log server's private key (1.1.a,
  1.3.d).
- Classify every control you build by **category** and **type**, and find the gaps (1.1.b, 1.1.c).
- Diagnose five injected faults in the AAA chain.

## 2. Scenario

Corp Example's web and database administrators share long-lived SSH keys that were copied to every server years
ago. After a laptop theft, the CISO orders a Zero Trust model for administrative access: no static keys, MFA
everywhere, access only from managed, healthy, encrypted company laptops, the narrowest role and the shortest
lifetime, and a log that an administrator cannot quietly edit. You build the certificate broker, the server
configuration and the accounting chain.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| CA01 | Ubuntu Server 24.04 VM (1 GB) | SSH user CA + broker (policy decision point) + log signer | Yes |
| WEB01 | Ubuntu Server 24.04 VM (1 GB) | Target server (policy enforcement point), account `webadmin` | Yes |
| ADMIN-LT | Any Linux VM / WSL with OpenSSH client | Administrator laptop (LT-0142 in the inventory) | Yes |

## 4. Topology

```mermaid
flowchart LR
    U["ADMIN-LT (LT-0142)<br/>10.0.99.21"] -- "1. request: user, device, MFA, role" --> B["CA01 broker 10.0.99.5<br/>policy decision point<br/>user_ca, device inventory, role map"]
    B -- "2. 8h certificate (principal web-ops)" --> U
    B -- "decision record" --> L[("access.log<br/>hash chain + signed head")]
    U -- "3. ssh webadmin@ cert + TOTP" --> W["WEB01 10.0.100.21<br/>policy enforcement point<br/>TrustedUserCAKeys, principals, PAM TOTP"]
    W -- "VERBOSE auth log (key ID, serial)" --> L
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| CA01 | eth0 | 10.0.99.5/24 | Management network |
| ADMIN-LT | eth0 | 10.0.99.21/24 | Administrator laptop |
| WEB01 | eth0 | 10.0.100.21/24 | Server network (gateway 10.0.100.1) |

## 6. VLAN Table

Not applicable — use two host-only networks (management and servers) or one flat network with these addresses.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/zt_cert_broker.py](scripts/zt_cert_broker.py) | Decision point: MFA, inventory, posture, role → principals and lifetime; signs with `ssh-keygen` |
| [scripts/hashchain_log.py](scripts/hashchain_log.py) | Append / verify / head of the tamper-evident log |
| [data/device-inventory.json](data/device-inventory.json), [data/role-map.json](data/role-map.json) | Device inventory and health, users → roles → principals, posture policy |
| [data/requests.json](data/requests.json) | Seven access requests to evaluate |
| [configs/sshd/zt.conf](configs/sshd/zt.conf) | sshd drop-in for WEB01 |
| [configs/sshd/auth_principals-webadmin](configs/sshd/auth_principals-webadmin) | `/etc/ssh/auth_principals/webadmin` |
| [configs/sshd/pam-sshd-totp](configs/sshd/pam-sshd-totp) | PAM line for TOTP |

## 8. Implementation Steps

**Task 1 — Create the user CA on CA01.** The CA key is the root of trust for admin access; protect it like a PKI
root (in production: HSM or an offline/encrypted key, never on an admin laptop).

```bash
ssh-keygen -t ed25519 -C 'Corp Example user CA' -f ~/zt/user_ca     # set a passphrase when prompted
```

**Task 2 — Run the broker in dry-run mode and predict.** Before running, predict the decision for R1–R7 from
`data/requests.json`, then:

```bash
cd ~/zt && python3 /path/to/lab/scripts/zt_cert_broker.py /path/to/lab/data/requests.json
```

Explain each DENY by the Zero Trust principle it enforces (verify explicitly: MFA, device health; least privilege:
dropped role, capped lifetime; device binding: a borrowed laptop is not trusted).

**Task 3 — Issue certificates.** Run again with `--ca user_ca` (enter the CA passphrase). Inspect the result:

```bash
ssh-keygen -L -f certs/amira-R1-cert.pub
```

Check: principal `web-ops` only, validity 8 hours, extensions limited to `permit-pty` (no agent, port or X11
forwarding).

**Task 4 — Configure WEB01 (enforcement point).**

```bash
sudo adduser --disabled-password --gecos '' webadmin
sudo install -m 644 user_ca.pub /etc/ssh/user_ca.pub                     # public half only
sudo install -d /etc/ssh/auth_principals
sudo install -m 644 configs/sshd/auth_principals-webadmin /etc/ssh/auth_principals/webadmin
sudo install -m 644 configs/sshd/zt.conf /etc/ssh/sshd_config.d/zt.conf
sudo apt install -y libpam-google-authenticator
sudo -u webadmin google-authenticator -t -d -f -r 3 -R 30 -w 3            # enrol the TOTP app
# /etc/pam.d/sshd: comment out "@include common-auth", add the line from configs/sshd/pam-sshd-totp
sudo sshd -t && sudo systemctl reload ssh
```

**Task 5 — Log in.** Copy `certs/amira-R1` and `certs/amira-R1-cert.pub` to ADMIN-LT, then
`ssh -i amira-R1 webadmin@10.0.100.21`. You are asked for the TOTP code after the certificate is accepted.
Try `ssh -L 8080:localhost:80 ...` (refused: no forwarding) and the R7 certificate (`db-ops`, refused: principal
not authorised for `webadmin`).

**Task 6 — Accounting and non-repudiation.**

```bash
sudo journalctl -u ssh -n 20 | grep -E 'Accepted|ID'        # WEB01: key ID and serial per login
python3 scripts/hashchain_log.py verify access.log           # CA01
python3 scripts/hashchain_log.py head access.log | tr -d '\n' > head.txt
openssl pkeyutl -sign -inkey logsrv.key -rawin -in head.txt -out head.sig      # Ed25519 key of the log server
openssl pkeyutl -verify -pubin -inkey logsrv.pub -rawin -in head.txt -sigfile head.sig
cp access.log tampered.log && sed -i '3s/"decision": "DENY"/"decision": "ALLOW"/' tampered.log
python3 scripts/hashchain_log.py verify tampered.log
```

Ship the signed head to a second system (or print it in a ticket) every hour: anyone can now prove the log was not
rewritten after that time, and the signature proves *which* system sealed it.

**Task 7 — Classify your controls.** Fill a table: control → category (technical/managerial/operational/physical)
→ type(s) → AAA function → CIA property. Include at least: user CA, TOTP, device posture check, principals file,
no-forwarding extensions, short lifetime, verbose logging, hash chain, signed head, the written access policy, the
quarterly role review. Which control is *compensating* for the fact that WEB01 cannot run EDR? (Hint: none yet —
propose one.)

## 9. Verification

| # | Success criterion | Test |
|---|---|---|
| 1 | Broker decisions match section 10 (2 ALLOW with full scope, 1 ALLOW capped, 4 DENY) | `zt_cert_broker.py` |
| 2 | Certificates carry only the granted principal, the capped lifetime and `permit-pty` | `ssh-keygen -L` |
| 3 | Login needs both certificate and TOTP; a plain key or a password is refused | `ssh -v` shows `Authenticated using "publickey" with partial success` then keyboard-interactive |
| 4 | A `db-ops` certificate cannot log in as `webadmin`; port forwarding is refused | Task 5 |
| 5 | `verify` reports OK on the real log and BROKEN at line 3 on the tampered copy; the head signature verifies | Task 6 |
| 6 | An expired certificate (issue one with `-V +1m`, wait) is refused | `journalctl -u ssh` |

## 10. Expected Output

Real output (Python 3.13, OpenSSH 9.6p1, OpenSSL 3.0.13):

```text
$ python3 zt_cert_broker.py requests.json --ca user_ca --log access.log
R1  ALLOW amira   LT-0142  web-ops  8h
R2  ALLOW amira   LT-0142  web-ops  8h   least privilege: dropped db-ops
R3  DENY  amira   BYOD-77  -        -    device unmanaged; device health: EDR not running
R4  DENY  ben     LT-0177  -        -    device health: patches 41 days old
R5  DENY  chen    LT-0190  -        -    device health: disk not encrypted
R6  DENY  dmitri  LT-0142  -        -    authentication: MFA not satisfied; device assigned to amira
R7  ALLOW ben     LT-0201  db-ops   4h   lifetime capped to 4h

$ ssh-keygen -L -f certs/amira-R1-cert.pub
        Type: ssh-ed25519-cert-v01@openssh.com user certificate
        Public key: ED25519-CERT SHA256:Juk+8trxsMTmg2KKkAU0kdenT3ioNYNZsrtYgpbxF1U
        Signing CA: ED25519 SHA256:toI/+yGfPdoZ66Vyd3wxQD6Vj0WSgqHz0F1LPZV0bqU (using ssh-ed25519)
        Key ID: "amira-R1"
        Serial: 0
        Valid: from 2026-12-29T22:40:00 to 2026-12-30T06:41:01
        Principals:
                web-ops
        Critical Options: (none)
        Extensions:
                permit-pty

$ sshd -T -f zt-test.conf -C user=webadmin,host=x,addr=10.0.99.21 | grep -Ei '^(authenticationmethods|authorizedprincipalsfile|allowtcpforwarding|loglevel)'
allowtcpforwarding no
authorizedprincipalsfile /etc/ssh/auth_principals/%u
loglevel VERBOSE
authenticationmethods publickey,keyboard-interactive

$ python3 hashchain_log.py verify access.log
OK: 7 records, head 7070ec67dfed7c51...
$ openssl pkeyutl -verify -pubin -inkey logsrv.pub -rawin -in head.txt -sigfile head.sig
Signature Verified Successfully
$ python3 hashchain_log.py verify tampered.log
BROKEN at line 3 (seq 3): record or chain was modified
```

Representative WEB01 journal after a successful login:

```text
sshd[2211]: Accepted publickey for webadmin from 10.0.99.21 port 51522 ssh2: ED25519-CERT SHA256:Juk+8t... ID amira-R1 (serial 0) CA ED25519 SHA256:toI/+y...
sshd[2211]: Accepted keyboard-interactive/pam for webadmin from 10.0.99.21 port 51522 ssh2
```

## 11. Troubleshooting Scenarios

Inject each fault on WEB01 or CA01, reproduce the symptom, then diagnose before reading the key.

| # | Inject | Symptom |
|---|---|---|
| F1 | Copy `user_ca` (private key) instead of `user_ca.pub` to `/etc/ssh/user_ca.pub` | `sshd -t` errors or every certificate is refused |
| F2 | Write `webops` in `/etc/ssh/auth_principals/webadmin` | Valid certificate, MFA never prompted, login refused |
| F3 | Change `AuthenticationMethods` to `publickey keyboard-interactive` (space instead of comma) | Users log in with the certificate alone — no TOTP |
| F4 | Set WEB01's clock 10 hours ahead (`timedatectl set-time`) | Freshly issued certificates are refused |
| F5 | In `role-map.json` set `"max_patch_age_days": 60` | R4 is now allowed; nobody notices |

<details><summary>Answer key</summary>

| # | Root cause | Diagnose | Fix | Lesson |
|---|---|---|---|---|
| F1 | Private CA key distributed to a server (and wrong format) | `ssh-keygen -l -f /etc/ssh/user_ca.pub`; `head -1` shows a private-key header | Install the `.pub`; treat the CA key as compromised — rotate CA, re-issue certificates | Only public keys go to relying parties |
| F2 | Principal name mismatch | `journalctl -u ssh`: *Certificate does not contain an authorized principal* | Correct the principals file | Authorization is a separate step after authentication |
| F3 | Space = alternatives (either method), comma = both in sequence | `sshd -T \| grep authenticationmethods` | Use `publickey,keyboard-interactive` | One character turns MFA into single-factor |
| F4 | Certificate validity is checked against the server clock | `journalctl`: *Certificate invalid: not yet valid*; `timedatectl` | NTP (chrony) on all hosts | Time is a dependency of AAA and of log integrity |
| F5 | Policy weakened without change control; posture rule no longer enforced | `git diff` of the policy, or the decision log shows R4 ALLOW | Revert; put the policy under version control with review (lab 01-04) | Zero Trust policies are code — review and log them |

</details>

## 12. Final Solution

- CA01 issues certificates only through the broker; decisions match section 10; every decision is in the hash
  chain and the head is signed hourly.
- WEB01 trusts only the CA public key, maps `webadmin` to principal `web-ops`, requires certificate **and** TOTP,
  denies forwarding and logs key IDs (`configs/sshd/zt.conf`).
- Control classification table, for example:

| Control | Category | Type | AAA | CIA |
|---|---|---|---|---|
| User CA + short-lived certificates | Technical | Preventive | Authentication | C, I |
| TOTP | Technical | Preventive | Authentication | C, I |
| Device posture check in the broker | Technical | Preventive | Authorization input | C, I |
| Principals file, no forwarding | Technical | Preventive | Authorization | C, I |
| Verbose sshd log, decision log | Technical | Detective | Accounting | I |
| Hash chain + signed head | Technical | Detective (tamper evidence) | Accounting, non-repudiation | I |
| Admin access policy | Managerial | Directive | — | C, I, A |
| Quarterly role review | Operational | Detective, corrective | Authorization | C, I |

## 13. Lessons Learned

- Zero Trust is a set of decisions made per request with fresh evidence, not a product.
- Short-lived certificates remove the revocation problem of static keys; the CA key becomes the crown jewel.
- MFA configuration is fragile: verify the effective configuration (`sshd -T`), not the file you think you wrote.
- Accounting without integrity protection can be rewritten by the people it is meant to hold accountable; hash
  chains plus signatures give tamper evidence and non-repudiation.

## 14. Cleanup and Reset

```bash
# WEB01
sudo rm -f /etc/ssh/sshd_config.d/zt.conf /etc/ssh/user_ca.pub; sudo rm -rf /etc/ssh/auth_principals
sudo sed -i '/pam_google_authenticator.so/d; s/^#@include common-auth/@include common-auth/' /etc/pam.d/sshd
sudo systemctl reload ssh; sudo deluser --remove-home webadmin
sudo timedatectl set-ntp true
# CA01 and ADMIN-LT
shred -u ~/zt/user_ca ~/zt/logsrv.key ~/zt/certs/* 2>/dev/null; rm -rf ~/zt
```

Or revert all three VMs to their pre-lab snapshots.
