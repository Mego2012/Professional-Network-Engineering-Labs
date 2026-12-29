# Lab 04-04 — Identity Basics: Accounts, SSO, MFA, Access Models and 802.1X

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-04-identity-sso-mfa-nac` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 210 minutes |
| Platforms | GNS3, CML, VirtualBox |
| Requirements | Keycloak 26 + OpenJDK 21, OpenLDAP, FreeRADIUS 3.2 + eapol_test on Ubuntu 24.04 (free); Cisco IOSvL2 15.2 optional (licensed CML image); a TOTP authenticator app; Python 3 with PyJWT and cryptography |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.m, 4.5.a, 4.5.b, 4.5.c, 4.5.d, 4.5.e, 4.5.f, 4.5.g, 4.5.h, 4.5.i, 4.5.j, 4.5.k |
| Validation status | Static review of the VM and switch procedure. `totp_tool.py` (RFC 6238 test vectors), `password_policy_check.py`, `account_audit.py` and `oidc_token_check.py --demo` (PyJWT 2.15, cryptography 50) were executed while writing the lab; that output is real. Keycloak, LDAP, FreeRADIUS and IOS output is representative |

## 1. Objective

- Run a **joiner** through identity proofing, provisioning, temporary password and **MFA enrolment** (4.5.a, 4.5.c, 4.5.g).
- Connect an IdP to an **LDAP** directory and sign in to one **OIDC/OAuth** and one **SAML** application with
  **SSO**; explain the trust (federation) between IdP and applications (4.5.d, 4.5.e).
- Validate ID tokens exactly like a relying party must (signature, issuer, audience, expiry) (4.5.e).
- Apply a **password policy** based on length, block-lists and breach checks, and explain passkeys/passwordless
  (4.5.k).
- Classify **account types** and produce an **account audit / access review** report (4.5.f, 4.5.j, 4.5.k).
- Apply **RBAC, DAC, rule- and time-based** controls and separate logical from administrative **policies**
  (4.5.b, 4.5.h, 4.5.i).
- Authenticate a client with **802.1X (PEAP)**, a printer with **MAB**, and send failures to a **guest/quarantine**
  VLAN (4.1.m).

## 2. Scenario

Corp is replacing "one password per application" with a central identity provider. HR sends a new hire, J. Doe
(Sales), for Monday. You must create the identity properly, make sure J. Doe signs in once for the shop and the wiki
with MFA, clean up the existing directory export that auditors flagged, and make the office switch admit only
authenticated devices.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| IDP01 | Keycloak IdP (OIDC + SAML) | Ubuntu Server 24.04 + Keycloak 26 | 2 / 4 GB | Yes |
| LDAP01 | OpenLDAP directory | Ubuntu Server 24.04 + slapd | 1 / 1 GB | Yes |
| RAD01 | FreeRADIUS 3.2 | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| ASW1 | 802.1X authenticator | Cisco IOSvL2 15.2 | 1 / 768 MB | Licensed CML image; skip and use `eapol_test` |
| CL01 | Supplicant and browser | Windows 11 Enterprise evaluation or Ubuntu Desktop 24.04 | 2 / 4 GB | Evaluation / yes |
| PRN01 | MAB test device (printer stand-in) | Ubuntu Server 24.04 | 1 / 512 MB | Yes |
| FW01 | Inter-VLAN routing | Ubuntu Server 24.04 (nftables) | 1 / 1 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 (supplicant)<br/>VLAN 10 or 30"] ---|"Gi0/1"| ASW1["ASW1 IOSvL2<br/>mgmt 10.0.99.11"]
    PRN01["PRN01 MAB<br/>VLAN 30"] ---|"Gi0/2"| ASW1
    ASW1 ===|"Gi0/0 trunk 10,30,99"| FW01["FW01<br/>10.0.10.1 · 10.0.30.1 · 10.0.99.1 · 10.0.110.1"]
    FW01 --- SSW(("SERVERS 10.0.110.0/24"))
    SSW --- IDP01["IDP01 10.0.110.30<br/>Keycloak realm corp"]
    SSW --- LDAP01["LDAP01 10.0.110.15<br/>dc=corp,dc=example,dc=com"]
    SSW --- RAD01["RAD01 10.0.110.20<br/>FreeRADIUS"]
    ASW1 -. "RADIUS 1812/1813" .-> RAD01
    IDP01 -. "LDAPS 636" .-> LDAP01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | ens4.10 / ens4.30 / ens4.99 / ens5 | 10.0.10.1 / 10.0.30.1 / 10.0.99.1 / 10.0.110.1 (/24) | — |
| ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 |
| CL01 | Ethernet0 | DHCP from FW01 (10.0.10.0/24 or 10.0.30.0/24) | .1 |
| PRN01 | ens3 | DHCP (10.0.30.0/24) | 10.0.30.1 |
| IDP01 | ens3 | 10.0.110.30/24 | 10.0.110.1 |
| LDAP01 | ens3 | 10.0.110.15/24 | 10.0.110.1 |
| RAD01 | ens3 | 10.0.110.20/24 | 10.0.110.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Assigned by |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | RADIUS `Tunnel-Private-Group-Id = 10` after successful 802.1X |
| 30 | GUEST-QUARANTINE | 10.0.30.0/24 | 10.0.30.1 | Auth failure / no supplicant / MAB devices |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Switch management |
| 110 | SERVERS | 10.0.110.0/24 | 10.0.110.1 | Hypervisor network |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [scripts/keycloak-setup.sh](scripts/keycloak-setup.sh) | IDP01 | Realm, password policy, brute-force protection, TOTP, OIDC + SAML clients, joiner |
| [scripts/totp_tool.py](scripts/totp_tool.py) | Any | RFC 6238 TOTP self-test, enrolment URI, verification window, backup codes |
| [scripts/password_policy_check.py](scripts/password_policy_check.py), [data/candidates.txt](data/candidates.txt), [data/blocklist.txt](data/blocklist.txt) | Any | Length/block-list/breach policy check |
| [scripts/oidc_token_check.py](scripts/oidc_token_check.py) | Any | Relying-party ID-token validation (demo and real Keycloak token) |
| [scripts/account_audit.py](scripts/account_audit.py), [data/accounts.csv](data/accounts.csv) | Any | Account-type audit and access-review report |
| [configs/final/ASW1.cfg](configs/final/ASW1.cfg) | ASW1 | 802.1X + MAB, guest/quarantine VLAN |
| [configs/final/freeradius-clients.conf](configs/final/freeradius-clients.conf), [configs/final/freeradius-users](configs/final/freeradius-users), [configs/final/eapol_test-peap.conf](configs/final/eapol_test-peap.conf) | RAD01 | RADIUS client, users with VLAN attributes, supplicant test |

## 8. Implementation Steps

**Task 1 — Identity proofing and the joiner (4.5.a, 4.5.c)**

1. Write the joiner checklist: the HR record (employee ID, manager, start date, department) is the source of truth;
   the manager confirms the role; on day one J. Doe shows government ID to the office manager (in-person proofing)
   before receiving the first-login instructions through a channel already verified (HR-registered phone).
2. On LDAP01 create `ou=people` and `ou=groups` under `dc=corp,dc=example,dc=com` (with `ldapadd`) and the `sales` group.
3. On IDP01 start Keycloak (`bin/kc.sh start-dev --http-port 8080` for the lab only) and run
   `bash scripts/keycloak-setup.sh`. Then in the admin console add **User federation → LDAP** with
   `ldaps://10.0.110.15:636`, bind DN `cn=kc-bind,ou=service,dc=corp,dc=example,dc=com` (a low-privilege
   **service account**), *Edit mode: READ_ONLY*, and *Test authentication*.

**Task 2 — MFA (4.5.g)**

1. Check the algorithm first: `python3 scripts/totp_tool.py selftest` reproduces the RFC 6238 test vectors.
2. Sign in as `jdoe` at `http://10.0.110.30:8080/realms/corp/account`: change the temporary password and scan the
   QR code with an authenticator app (**soft token**, **OTP**). Use `python3 scripts/totp_tool.py new` to see what is
   inside such a QR code (`otpauth://` URI with the shared secret — protect it like a password).
3. Generate **backup codes** (`totp_tool.py backup 10`) and explain why only salted hashes are stored.
4. Compare with a **hard token** (FIDO2 key registered as a WebAuthn/passkey credential in Keycloak: *Authentication
   → Required actions → Webauthn Register Passwordless*) and **biometrics** (unlock of a platform passkey).

**Task 3 — SSO with OIDC and SAML (4.5.d, 4.5.e)**

1. Open the realm's OIDC discovery document `http://10.0.110.30:8080/realms/corp/.well-known/openid-configuration`
   and the SAML IdP metadata `.../realms/corp/protocol/saml/descriptor`; identify the issuer, endpoints and signing
   certificate — this metadata exchange **is** the federation trust.
2. Request a token for the `shop` client with the browser (authorization code flow) — or, for a quick look in the
   lab, decode one at the command line — and run the relying-party checks:
   `python3 scripts/oidc_token_check.py --demo`, then against your real token with the JWKS from
   `.../protocol/openid-connect/certs`.
3. Sign in to the SAML wiki client (any SAML SP test app, e.g. a lab SimpleSAMLphp) and capture the assertion with the
   browser's SAML tracer; find `Issuer`, `Audience`, `NotOnOrAfter` and the signature.
4. Explain: **SAML/OIDC authenticate**; **OAuth access tokens authorise** API calls; **LDAP** is the directory both
   rely on here.

**Task 4 — Passwords (4.5.k)**

1. `python3 scripts/password_policy_check.py --user jdoe < data/candidates.txt` and again with `--mfa`.
2. Compare with the realm policy set by the script (`length(15) ... passwordHistory(5)`) and explain why there is
   no forced expiration and no composition rule.
3. Discuss passkeys, password managers and passwordless as the path away from passwords.

**Task 5 — Account types, permissions and access review (4.5.b, 4.5.f, 4.5.j)**

1. `python3 scripts/account_audit.py data/accounts.csv` and, for each finding, write the action and the owner who
   must approve it (access review). Example: `asmith` — remove `payments-approve` (separation of duties).
2. Explain how the **emergency access** account should be stored (sealed, split knowledge), monitored (every use
   alerts) and tested.

**Task 6 — Access control models and access management (4.5.h, 4.5.i)**

1. **RBAC**: in Keycloak create client roles `shop:viewer` and `shop:admin`, map `shop:viewer` to group `sales`.
2. **DAC**: on LNX01 J. Doe shares a folder with a colleague: `setfacl -m u:asmith:rx ~/proposals` — the owner decides.
3. **Rule-based / time-based**: in Keycloak add a *Conditional OTP* or an authentication-flow condition (or, on Linux,
   `pam_time` with `/etc/security/time.conf`: `sshd;*;ext-vendor1;Wk0800-1800`) so the vendor can sign in only on
   weekdays in office hours.
4. **MAC**: point to lab 04-01 (SELinux) — users cannot change the policy.
5. Write one **administrative policy** sentence ("access to finance data requires the data owner's approval") and the
   **technical policy** that enforces it (group membership granted only through an approval workflow).

**Task 7 — 802.1X and MAB (4.1.m)**

1. RAD01: install FreeRADIUS, merge `freeradius-clients.conf` and `freeradius-users`, run in debug mode `sudo freeradius -X`.
2. Test without a switch: `eapol_test -c configs/final/eapol_test-peap.conf -a 10.0.110.20 -s CHANGE_ME_LAB_ONLY`
   (replace the placeholder with your lab secret).
3. With ASW1: paste `configs/final/ASW1.cfg`, enable 802.1X on CL01 (Windows: *Wired AutoConfig* service + PEAP in
   the adapter's Authentication tab; Ubuntu: NetworkManager 802.1X security), connect, then
   `show authentication sessions interface Gi0/1 details`.
4. Remove the credentials from CL01 → the port falls back to VLAN 30. Plug in PRN01 → MAB puts it in VLAN 30.
5. Discuss a **captive portal** for guests (pfSense CE has one) and **posture** checks (lab 04-07).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | `jdoe` exists in realm `corp`, from LDAP, in group `sales`, with TOTP configured | Admin console, `kcadm.sh get users -r corp -q username=jdoe` |
| 2 | TOTP self-test passes all six RFC vectors | Script output |
| 3 | SSO: after one login (password + OTP), the SAML wiki opens without another prompt | Browser, Keycloak *Sessions* tab |
| 4 | The relying-party checker accepts the valid token and rejects wrong audience, expired, wrong issuer and `alg=none` | Script output |
| 5 | Policy check rejects 6 of 8 candidates without MFA | Script output |
| 6 | Account audit lists 8 accounts with actions and approvers | Report |
| 7 | `eapol_test` ends with `SUCCESS`; CL01 lands in VLAN 10; failed auth and PRN01 land in VLAN 30 | `eapol_test`, `show authentication sessions` |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/totp_tool.py selftest
T=59           expected 94287082 got 94287082 OK
T=1111111109   expected 07081804 got 07081804 OK
T=1111111111   expected 14050471 got 14050471 OK
T=1234567890   expected 89005924 got 89005924 OK
T=2000000000   expected 69279037 got 69279037 OK
T=20000000000  expected 65353130 got 65353130 OK
$ python3 scripts/totp_tool.py verify <secret> <code from app>
valid (time step drift +0)

$ python3 scripts/oidc_token_check.py --demo
valid token                  -> ACCEPT sub=8f0c-jdoe acr=mfa amr=['pwd', 'otp']
token for another app        -> REJECT InvalidAudienceError: Audience doesn't match
expired token                -> REJECT ExpiredSignatureError: Signature has expired
token from another issuer    -> REJECT InvalidIssuerError: Invalid issuer
unsigned alg=none forgery    -> REJECT InvalidAlgorithmError: The specified alg value is not allowed

$ python3 scripts/password_policy_check.py --user jdoe < data/candidates.txt
REJECT  len=9   pa*******                          shorter than 15, block-listed, found in breach corpus
REJECT  len=11  Wi*********                        shorter than 15, block-listed, found in breach corpus
REJECT  len=11  Tr*********                        shorter than 15
REJECT  len=11  Co*********                        shorter than 15, block-listed, contains company word
REJECT  len=16  aa**************                   repeated character run
REJECT  len=16  jd**************                   contains user name
ACCEPT  len=32  co******************************
ACCEPT  len=27  pl*************************
policy: min length 15 (password only); 6 rejected

$ python3 scripts/account_audit.py data/accounts.csv
asmith        user               user without MFA; separation of duties: payments-create + payments-approve
mlee          user               dormant 91 days - disable/deprovision; owner has left - leaver not deprovisioned; possible privilege creep: finance group outside Finance
adm-helpdesk  privileged-global  privileged without MFA; shared account - no individual accountability; human account with password-never-expires
lnx01-root    privileged-local   privileged without MFA
svc-backup    service            service account allows interactive logon
ext-vendor1   third-party        third-party account without expiry date
ext-vendor2   third-party        dormant 210 days - disable/deprovision; user without MFA; third-party account past expiry but enabled
breakglass01  emergency          emergency account used recently - confirm incident ticket and rotate

policy report: 8/11 accounts need action
```

Representative RADIUS and switch output:

```text
$ eapol_test -c eapol_test-peap.conf -a 10.0.110.20 -s <lab secret> | tail -3
MPPE keys OK: 1  mismatch: 0
SUCCESS

ASW1# show authentication sessions interface Gi0/1 details
            Interface:  GigabitEthernet0/1
          MAC Address:  5254.0012.3456
            User-Name:  jdoe
               Status:  Authorized
               Domain:  DATA
       Vlan Group:  Vlan: 10
      Method status list:
       Method           State
       dot1x            Authc Success
```

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | Different RADIUS secret on ASW1 and in `clients.conf` | `freeradius -X` logs "Received packet from 10.0.99.11 with invalid Message-Authenticator"; port goes to VLAN 30 |
| T2 | CL01 clock 10 minutes fast | TOTP codes rejected intermittently; OIDC tokens "not yet valid" |
| T3 | SAML client in Keycloak with the wrong *Valid redirect URIs* | IdP error "Invalid redirect uri" after login |
| T4 | LDAP federation uses `ldap://` (no TLS) with the directory admin DN as bind DN | Works, but the bind password crosses the network in clear text with full rights |
| T5 | Relying party decodes the token with `options={"verify_signature": False}` | Forged `alg=none` token accepted as `admin` |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | `freeradius -X`, `test aaa group radius jdoe <pw> new-code` on ASW1 | Shared secret mismatch | Same secret on both sides (from a vault, not a wiki page); verify with `eapol_test` |
| T2 | `timedatectl`, `w32tm /query /status` | TOTP and token lifetimes depend on synchronised clocks | NTP everywhere; small verification window (±1 step) only |
| T3 | Keycloak event log, browser SAML tracer | Redirect allow list does not contain the SP URL | Exact redirect URIs (avoid `*` wildcards beyond the app path) |
| T4 | Packet capture on LDAP01 port 389 | Weak transport and over-privileged service account | LDAPS/StartTLS and a dedicated read-only bind account |
| T5 | Run `oidc_token_check.py --demo` with the broken option | Signature not verified | Always verify signature, `iss`, `aud`, `exp`; fix the allowed algorithm list |

</details>

## 12. Final Solution

Realm `corp` federates users from OpenLDAP over LDAPS with a read-only service account, enforces a 15-character,
block-listed password policy with history and brute-force protection, and requires TOTP (or a passkey) for everyone.
The shop (OIDC) and wiki (SAML) trust the realm's signing keys, giving SSO; relying parties validate signature,
issuer, audience and expiry. The account audit lists eight accounts with owners and actions. ASW1 admits 802.1X users
into VLAN 10 using RADIUS-assigned VLANs, and sends failures, clients without a supplicant and MAB devices to VLAN 30.
Files: [scripts](scripts), [configs/final](configs/final), [data](data).

## 13. Lessons Learned

- Identity proofing happens before the first credential — and again at every reset.
- Central identity gives one place to enforce MFA and to disable access, which is why the IdP must be protected.
- Relying parties must validate tokens completely; most SSO breaches are validation mistakes.
- Length and breach checks beat composition rules and forced expiry.
- Every account type needs a different control set; shared and never-expiring accounts break accountability.
- MAB is a convenience fallback, not authentication: give MAB devices a restricted VLAN.

## 14. Cleanup and Reset

1. IDP01: delete realm `corp` (`kcadm.sh delete realms/corp`) and stop Keycloak.
2. LDAP01: delete the lab entries (`ldapdelete -r "ou=people,dc=corp,dc=example,dc=com"`, groups, service account).
3. RAD01: remove the lab client and users from FreeRADIUS and restart it.
4. ASW1: `write erase` and reload, or delete the node from the GNS3/CML project.
5. Remove the TOTP entry from your authenticator app and destroy printed backup codes.
6. Or revert all VMs to their clean checkpoints.
