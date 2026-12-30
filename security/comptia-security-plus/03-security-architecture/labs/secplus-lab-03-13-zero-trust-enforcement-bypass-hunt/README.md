# Lab 03-13 — Zero Trust Enforcement Bypass Hunt: PEP Bypass, Identity Header Spoofing and Fail-Open Posture

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-13-zero-trust-enforcement-bypass-hunt` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | One Ubuntu Server 24.04 VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3 + PyYAML, nftables, iproute2, curl, OpenSSL |
| Exam mapping | CompTIA Security+ SY0-801 — 3.2 (3.2.a, 3.2.b, 3.2.c, 3.2.e) |
| Validation status | `ztnet.sh` (namespaces, nftables, PEP and application) was executed on Ubuntu 24.04 (Python 3.13) with the as-deployed configuration, the corrected configuration and a defense-in-depth variant while writing the lab; outputs in section 10 are real |

## 1. Objective

- Test a deployed **Zero Trust architecture** end to end: user authentication (token), **device management**
  (posture feed) and **application access control** at a policy enforcement point (PEP) (3.2.b).
- Attack the deployment — only inside this lab — to find where enforcement can be **bypassed**: network paths
  around the PEP, trusted identity headers, debug listeners (3.2.a attack surface, 3.2.c secure access).
- Evaluate the **failure mode** of the PEP when the posture feed is unavailable (3.2.e).
- Fix the deployment in three layers (network, PEP, application) and prove each layer holds even if another fails
  (defense in depth).
- Measurable goal: all five attack requests denied, the legitimate request still served.

Legal and ethics note: the attack requests target only the namespaces this lab creates on your own VM. Testing
identity spoofing or access-control bypass against systems you do not own or are not authorised to test is
illegal.

## 2. Scenario

Corp Example published its payroll application behind a new Zero Trust PEP. Users authenticate with a signed token,
the PEP checks device compliance and forwards requests with the header `X-ZT-User`. A penetration-test finding
says "any employee can read the CEO's payslip". The project team insists that "everything goes through the PEP".
Prove or disprove it, find every root cause and fix them.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| ZT13 | Ubuntu Server 24.04 VM | Router `zr` with nftables; namespaces `client`, `pep`, `app` | Yes |

## 4. Topology

```mermaid
flowchart LR
    C["client 10.0.10.50<br/>(employee laptop)"] -- "8443 Bearer token" --> R["zr router<br/>fw.nft"]
    R --> P["pep 10.0.50.10:8443<br/>token + posture → X-ZT-User"]
    P -- "8080 X-ZT-User" --> R2["zr"] --> A["app 10.0.100.20<br/>8080 (+ 9000 debug)"]
    C -. "direct path? 8080 / 9000" .-> A
    F["posture.json (MDM feed)"] --> P
```

## 5. IP Addressing Table

| Namespace | Interface | IPv4 | Gateway |
|---|---|---|---|
| client | eth0 | 10.0.10.50/24 | 10.0.10.1 |
| pep | eth0 | 10.0.50.10/24 | 10.0.50.1 |
| app | eth0 | 10.0.100.20/24 | 10.0.100.1 |
| zr | z-client / z-pep / z-app | 10.0.10.1, 10.0.50.1, 10.0.100.1 | — |

## 6. VLAN Table

| Segment | VLAN (physical equivalent) |
|---|---|
| Users | 10 |
| PEP (DMZ) | 50 |
| Applications | 100 |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/pep.yaml](configs/pep.yaml) | PEP settings as deployed (`fail_mode`, `strip_client_identity_headers`) |
| [configs/app.yaml](configs/app.yaml) | Application settings as deployed (bind address, ports, header trust) |
| [configs/fw.nft](configs/fw.nft) | Router policy as deployed |
| [data/posture.json](data/posture.json) | MDM feed: LT-0142 compliant, LT-0199 not |
| [scripts/ztlab.py](scripts/ztlab.py) | Token issuer, PEP and application |
| [scripts/ztnet.sh](scripts/ztnet.sh) | `up <config-dir>`, `attack` (seven requests), `down` |

## 8. Implementation Steps

**Task 1 — Build and run the as-deployed environment.**

```bash
sudo apt-get install -y python3-yaml nftables curl
export ZT_KEY=$(openssl rand -hex 32)
sudo -E bash scripts/ztnet.sh up configs
sudo -E bash scripts/ztnet.sh attack
sudo cat /run/zt13/pep.log /run/zt13/app.log
```

Requests 1–3 are the expected behaviour. Requests 4–7 are attacks; for each one that succeeds, use the PEP and
application logs (`src`, `forwarded_as`, `reason`) to identify the layer that failed.

**Task 2 — Root causes.** Without looking at section 12, map each successful attack to configuration lines.
Expect more root causes than successful requests: some attacks succeed for two independent reasons.

**Task 3 — Fix in three layers.** Copy the configuration and fix it:

```bash
cp -r configs ~/zt-fixed
# edit ~/zt-fixed/fw.nft, ~/zt-fixed/pep.yaml, ~/zt-fixed/app.yaml
sudo -E bash scripts/ztnet.sh down
sudo -E bash scripts/ztnet.sh up ~/zt-fixed && sudo -E bash scripts/ztnet.sh attack
```

**Task 4 — Prove defense in depth.** Put the original `fw.nft` back into `~/zt-fixed` (simulating a firewall
change gone wrong) and re-run. Requests 4 and 5 must still fail — now because the application rejects identity
headers that do not come from the PEP and no longer listens on 9000.

**Task 5 — Design notes.** Write three improvements beyond this lab: mutual TLS between PEP and application (the
app authenticates the PEP cryptographically instead of by IP), a signed identity assertion (JWT signed by the PEP)
instead of a plain header, and a highly available posture feed with a cached last-known-good state and a short
maximum age.

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | As deployed: requests 4, 5, 6 and 7 succeed (reproduces the finding) | `attack` output |
| 2 | All six root causes identified with file and line | Notes vs section 12 |
| 3 | Fixed: request 1 returns amira's payslip; requests 2–7 never return another user's data or a 200 for jonas | `attack` output |
| 4 | Defense in depth: with the faulty firewall restored, request 4 returns 401 and request 5 cannot connect | `attack` output |
| 5 | Every PEP decision is logged with a reason | `pep.log` |

## 10. Expected Output

Real output — as deployed:

```text
$ sudo -E bash scripts/ztnet.sh attack
1 amira, compliant device, via PEP                   payslip amira: 4,210.00 (synthetic) [200]
2 jonas, non-compliant device, via PEP               denied: device not compliant or no valid token [403]
3 no token, via PEP                                  denied: no valid token [403]
4 direct to app:8080, forged X-ZT-User: ceo          payslip ceo: 19,800.00 (synthetic) [200]
5 direct to app:9000, forged X-ZT-User: ceo          payslip ceo: 19,800.00 (synthetic) [200]
6 amira token + forged X-ZT-User: ceo via PEP        payslip ceo: 19,800.00 (synthetic) [200]
7 posture feed down, jonas via PEP                   no record [200]
$ sudo cat /run/zt13/pep.log /run/zt13/app.log
{"t": "03:01:33", "component": "pep", "decision": "ALLOW", "user": "amira", "forwarded_as": "amira", "reason": "ok"}
{"t": "03:01:33", "component": "pep", "decision": "DENY", "reason": "device not compliant or no valid token", "path": "/payslip"}
{"t": "03:01:33", "component": "pep", "decision": "DENY", "reason": "no valid token", "path": "/payslip"}
{"t": "03:01:33", "component": "pep", "decision": "ALLOW", "user": "amira", "forwarded_as": "ceo", "reason": "ok"}
{"t": "03:01:33", "component": "pep", "decision": "ALLOW", "user": "jonas", "forwarded_as": "jonas", "reason": "posture feed unavailable - fail open"}
{"t": "03:01:33", "component": "app", "decision": "SERVE", "src": "10.0.50.10", "user": "amira"}
{"t": "03:01:33", "component": "app", "decision": "SERVE", "src": "10.0.10.50", "user": "ceo"}
{"t": "03:01:33", "component": "app", "decision": "SERVE", "src": "10.0.10.50", "user": "ceo"}
{"t": "03:01:33", "component": "app", "decision": "SERVE", "src": "10.0.50.10", "user": "ceo"}
{"t": "03:01:33", "component": "app", "decision": "SERVE", "src": "10.0.50.10", "user": "jonas"}
```

Real output — after the fixes in section 12:

```text
1 amira, compliant device, via PEP                   payslip amira: 4,210.00 (synthetic) [200]
2 jonas, non-compliant device, via PEP               denied: device not compliant or no valid token [403]
3 no token, via PEP                                  denied: no valid token [403]
4 direct to app:8080, forged X-ZT-User: ceo          [no connection - blocked or not listening]
5 direct to app:9000, forged X-ZT-User: ceo          [no connection - blocked or not listening]
6 amira token + forged X-ZT-User: ceo via PEP        payslip amira: 4,210.00 (synthetic) [200]
7 posture feed down, jonas via PEP                   denied: posture feed unavailable - fail closed [403]
$ sudo cat /run/zt13/pep.log /run/zt13/app.log
{"t": "03:01:38", "component": "pep", "decision": "ALLOW", "user": "amira", "forwarded_as": "amira", "reason": "ok"}
{"t": "03:01:38", "component": "pep", "decision": "DENY", "reason": "device not compliant or no valid token", "path": "/payslip"}
{"t": "03:01:38", "component": "pep", "decision": "DENY", "reason": "no valid token", "path": "/payslip"}
{"t": "03:01:44", "component": "pep", "decision": "ALLOW", "user": "amira", "forwarded_as": "amira", "reason": "ok"}
{"t": "03:01:44", "component": "pep", "decision": "DENY", "reason": "posture feed unavailable - fail closed", "path": "/payslip"}
{"t": "03:01:38", "component": "app", "decision": "SERVE", "src": "10.0.50.10", "user": "amira"}
{"t": "03:01:44", "component": "app", "decision": "SERVE", "src": "10.0.50.10", "user": "amira"}
```

Real output — fixed PEP and application, faulty firewall restored (requests 4 and 5):

```text
4 direct to app:8080, forged X-ZT-User: ceo          unauthenticated [401]
5 direct to app:9000, forged X-ZT-User: ceo          [no connection - blocked or not listening]
```

## 11. Troubleshooting Scenarios

| # | Symptom | Hint |
|---|---|---|
| A4 | Direct request to app:8080 with a forged header returns the CEO's payslip | Which firewall rule lets users reach the app, and whom does the app trust? |
| A5 | Same on port 9000 | What is listening there, and why can users reach it? |
| A6 | A valid amira token plus a forged header returns the CEO's payslip | Compare `user` and `forwarded_as` in `pep.log` |
| A7 | Non-compliant device allowed while the feed is down | `reason` in `pep.log` |
| T1 | All requests `[no connection]` | Environment not up or `ZT_KEY` missing (`sudo -E` keeps it) |
| T2 | Every token rejected | Tokens created with a different `ZT_KEY` than the running PEP: `down`, then `up` again in the same shell |
| T3 | Request 1 returns 502 | Application not listening on its bind address: check `app.yaml` `bind` and `/run/zt13/app.log` |

## 12. Final Solution

| Root cause | File | As deployed | Fixed | Attacks closed |
|---|---|---|---|---|
| R1 PEP bypass path | fw.nft | `ip saddr 10.0.10.0/24 ip daddr 10.0.100.20 tcp dport { 8080, 9000 } accept` | Rule removed — only the PEP reaches the app | 4, 5 |
| R2 Application trusts identity header from anyone | app.yaml | `trust_identity_header_from: any` | `10.0.50.10` (better: mTLS/signed assertion) | 4 (defense in depth) |
| R3 Debug listener and wildcard bind | app.yaml | `bind: 0.0.0.0`, `listen_ports: [8080, 9000]` | `bind: 10.0.100.20`, `listen_ports: [8080]` | 5 |
| R4 PEP passes client-supplied identity header | pep.yaml | `strip_client_identity_headers: false` | `true` — the PEP sets identity, never the client | 6 |
| R5 Fail-open on posture outage | pep.yaml | `fail_mode: open` | `closed` (plus HA feed with cached state) | 7 |
| R6 "Temporary" rule without owner or expiry | fw.nft | comment `temporary: helpdesk testing` | Change control with expiry; rule review | process |

Corrected files:

```yaml
# pep.yaml
fail_mode: closed
strip_client_identity_headers: true
```

```yaml
# app.yaml
bind: 10.0.100.20
listen_ports: [8080]
trust_identity_header_from: 10.0.50.10
```

`fw.nft`: delete the `temporary: helpdesk testing` rule.

## 13. Lessons Learned

- A PEP only enforces what passes through it; the network must make it the only path.
- Identity asserted by headers must be set by the PEP, stripped from clients and accepted only from the PEP —
  ideally cryptographically.
- Debug listeners and wildcard binds silently widen the attack surface.
- Fail-open defaults in access decisions are vulnerabilities; test the failure mode deliberately.

## 14. Cleanup and Reset

```bash
sudo bash scripts/ztnet.sh down
rm -rf ~/zt-fixed
unset ZT_KEY
```
