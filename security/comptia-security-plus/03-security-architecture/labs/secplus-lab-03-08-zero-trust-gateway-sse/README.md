# Lab 03-08 — Zero Trust Access Gateway: User, Device and Application Policy, Failure Modes and SSE Mapping

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-08-zero-trust-gateway-sse` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | One Ubuntu Server 24.04 VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3.10+ and PyYAML, OpenSSL 3, curl |
| Exam mapping | CompTIA Security+ SY0-801 — 3.2 (3.2.a, 3.2.b, 3.2.c, 3.2.e) |
| Validation status | All scripts were executed on Ubuntu 24.04 (Python 3.13, OpenSSL 3.0.13) while writing the lab, with both the correct and the faulty policy; outputs in section 10 are real (times differ) |

## 1. Objective

- Implement the **Zero Trust architecture** components on one host: a policy decision point (PDP) and a policy
  enforcement point (PEP) that decide each request from **user authentication**, **device management**
  (**inventory** and **health**) and **application access control** (3.2.b).
- Use mutual TLS as the **tunneling** layer for **remote access** and compare it with a network **VPN**; apply
  **user management** and **least privilege** per application (3.2.c).
- Map the gateway to **Security Service Edge (SSE)** functions (ZTNA, SWG, CASB, FWaaS) (3.2.c).
- Observe **failure modes**: what happens when the posture feed is stale — fail closed vs fail open (3.2.e).
- Reduce the **attack surface**: only the PEP is reachable; applications are not exposed to the network (3.2.a).
- Troubleshoot a policy with four injected faults using the decision log (answer key in section 12).

## 2. Scenario

Corp Example is retiring its "full-access" VPN, where any connected laptop could reach every internal server. You
pilot a Zero Trust gateway: each request to payroll, wiki or the admin console is checked for who the user is
(signed token, MFA), which device they use (certificate from the device CA, MDM health) and whether that
combination may use that application. A colleague prepared a second policy file that "works better" — it lets
everyone in. Find out why.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| ZT01 | Ubuntu Server 24.04 VM | Device CA, identity provider (idp.py), gateway (PEP + PDP), curl clients | Yes |

## 4. Topology

```mermaid
flowchart LR
    subgraph Client["Remote user"]
      U["User: amira / jonas / lena<br/>token from idp.py (MFA claim)"]
      D["Device cert CN=LT-0142…<br/>(device CA)"]
    end
    U & D -- "mTLS 1.3 + Bearer token" --> PEP["PEP zt_gateway.py<br/>127.0.0.1:8443"]
    PEP <--> PDP["PDP: policy.yaml<br/>roles, device level, MFA, fail_mode"]
    MDM["MDM feed devices.json<br/>(inventory + health + last_seen)"] --> PDP
    PEP --> APP1["payroll"] & APP2["wiki"] & APP3["admin"]
    PEP --> LOG["Decision log (JSON lines)"]
```

## 5. IP Addressing Table

| Component | Address | Notes |
|---|---|---|
| PEP (correct policy) | 127.0.0.1:8443/tcp | TLS 1.3, client certificate optional (missing = unknown device) |
| PEP (faulty policy) | 127.0.0.1:8444/tcp | Same code, `policy-faulty.yaml` |
| Gateway name | zt.corp.example.com | SAN in the gateway certificate |

## 6. VLAN Table

Not applicable — single host. In production the PEP sits in a DMZ or is delivered from the cloud (SSE), and the
applications accept connections only from the PEP.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/policy.yaml](data/policy.yaml) | Correct policy: apps → roles, device level, MFA; users → roles; fail mode; maximum ages |
| [data/policy-faulty.yaml](data/policy-faulty.yaml) | Same policy with four injected faults |
| [data/devices.json](data/devices.json) | MDM inventory and health (managed, patched, disk encryption, EDR, last seen) |
| [scripts/make_device_pki.sh](scripts/make_device_pki.sh) | Device CA, gateway certificate, device certificates, a rogue certificate |
| [scripts/idp.py](scripts/idp.py) | Issues HMAC-signed short-lived user tokens (key from `ZT_SIGNING_KEY`) |
| [scripts/zt_gateway.py](scripts/zt_gateway.py) | PEP + PDP with JSON decision log |
| [scripts/zt_test.sh](scripts/zt_test.sh) | Eleven-request test matrix |

## 8. Implementation Steps

**Task 1 — PKI and signing key.**

```bash
sudo apt-get install -y python3-yaml curl
bash scripts/make_device_pki.sh ~/zt-pki
export ZT_SIGNING_KEY=$(openssl rand -hex 32)     # never write the key into a file in the repository
```

Device certificates are the inventory's proof of identity: the CN must match an MDM record. A certificate alone is
not enough — health is checked on every request.

**Task 2 — Start the gateway with the correct policy and run the matrix.**

```bash
python3 scripts/zt_gateway.py data/policy.yaml data/devices.json ~/zt-pki > ~/zt-decisions.log &
bash scripts/zt_test.sh ~/zt-pki
cat ~/zt-decisions.log
```

For each of the eleven rows say which pillar decided it: user (2, 4, 9, 11), device (5, 6, 7, 8, 10) or
application rule (3 vs 4).

**Task 3 — Failure mode.** Row 6 (LT-0160 last reported 10 h ago) is denied with `fail closed`. Discuss with the
service owner: for the admin console, fail closed is right (better no access than unverified admin access); for a
safety system or a public status page, fail open may be justified. Write the decision into the policy, not into
code defaults.

**Task 4 — VPN vs Zero Trust remote access and SSE.** Complete the comparison:

| Aspect | Full-tunnel VPN | Zero Trust gateway (this lab) |
|---|---|---|
| What the user reaches | A network (all reachable IPs and ports) | One application per decision |
| Trust decision | Once, at connect time | Every request (user + device + app + context) |
| Device health | Often checked once, if at all | Per request, with a maximum age |
| Attack surface | VPN concentrator + every internal service | Only the PEP; apps hidden behind it |
| Lateral movement after compromise | Easy | Limited to permitted apps |

**SSE** delivers these functions from the cloud close to users: **ZTNA** (this gateway's role), **secure web
gateway (SWG)** for Internet traffic filtering, **cloud access security broker (CASB)** for SaaS visibility and
data control, and often **firewall as a service (FWaaS)**. SASE adds SD-WAN networking to SSE. Note which of these
your organisation would still need after this pilot.

**Task 5 — Troubleshoot the faulty policy.** Stop the first gateway (`kill %1`), start the faulty one and run the
same matrix:

```bash
python3 scripts/zt_gateway.py data/policy-faulty.yaml data/devices.json ~/zt-pki --port 8444 > ~/zt-faulty.log &
bash scripts/zt_test.sh ~/zt-pki 8444
```

Find the four faults using only the matrix and `~/zt-faulty.log`, then `diff` the policy files to confirm. Write
for each: symptom (row), root cause, risk, fix.

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | Correct policy: exactly rows 1 and 3 return 200; row 10 is rejected in the TLS handshake | `zt_test.sh` output |
| 2 | Every decision has a log line with user, device, app, decision and reason | Decision log (10 lines; row 10 never reaches HTTP) |
| 3 | Faulty policy: you identify all four faults from rows 2, 5, 6 and 9 before reading the answer key | Notes |
| 4 | After fixing `policy-faulty.yaml`, its matrix is identical to the correct one | `diff` of both outputs |
| 5 | VPN vs ZT table and SSE mapping completed | Notes |

## 10. Expected Output

Real output — correct policy (port 8443) and faulty policy (port 8444) side by side:

```text
$ bash scripts/zt_test.sh ~/zt-pki          |  bash scripts/zt_test.sh ~/zt-pki 8444
1 amira+MFA  LT-0142 compliant  payroll      200 |  200
2 amira no MFA LT-0142          payroll      403 |  200
3 jonas      LT-0199 unmanaged  wiki         200 |  200
4 jonas      LT-0199            payroll      403 |  403
5 lena+MFA   LT-0150 unpatched  admin        403 |  200
6 lena+MFA   LT-0160 stale posture admin     403 |  200
7 amira+MFA  PHONE-07 not in inventory wiki  403 |  403
8 amira+MFA  no client certificate wiki      403 |  403
9 amira+MFA  token 2 h old      payroll      403 |  200
10 amira+MFA rogue cert (untrusted CA)       000 (TLS handshake rejected) |  000 (TLS handshake rejected)
11 forged token (signature changed)          403 |  403
```

Decision log excerpt (correct policy):

```text
{"t": "02:45:19", "user": "amira", "device": "LT-0142", "app": "payroll", "decision": "DENY", "reason": "MFA required"}
{"t": "02:45:19", "user": "lena", "device": "LT-0150", "app": "admin", "decision": "DENY", "reason": "device LT-0150 is registered, needs compliant"}
{"t": "02:45:19", "user": "lena", "device": "LT-0160", "app": "admin", "decision": "DENY", "reason": "device posture stale - fail closed"}
{"t": "02:45:19", "user": "amira", "device": "LT-0142", "app": "payroll", "decision": "DENY", "reason": "token expired"}
```

Faulty policy log lines for the changed rows:

```text
{"t": "02:45:20", "user": "lena", "device": "LT-0150", "app": "admin", "decision": "ALLOW", "reason": "allow (device registered)"}
{"t": "02:45:20", "user": "lena", "device": "LT-0160", "app": "admin", "decision": "ALLOW", "reason": "device posture stale - FAIL OPEN"}
```

## 11. Troubleshooting Scenarios

| # | Symptom | Where to look | Hint |
|---|---|---|---|
| F1 | Row 2: payroll opens without MFA | Decision log reason `allow (device compliant)` | Which app attribute should have denied it? |
| F2 | Row 5: admin console opens from an unpatched laptop | Device level in the reason | Compare the required device level for admin with payroll |
| F3 | Row 6: stale device allowed with `FAIL OPEN` | `fail_mode` | Is availability more important than verification for an admin console? |
| F4 | Row 9: a two-hour-old token is accepted | Token age | What limits the damage of a stolen token? |
| T5 | All requests return `000` | `curl -v` | Gateway not running, wrong port, or client does not trust `gateway.crt` |
| T6 | Every request denied with `no valid user token` | Gateway vs shell environment | Gateway and idp.py started with different `ZT_SIGNING_KEY` values |
| T7 | Device always `unknown` although a certificate is sent | `openssl x509 -subject` | CN does not match the inventory key exactly (case, dash) |

## 12. Final Solution

Answer key for the faulty policy:

| Fault | Faulty value | Correct value | Risk |
|---|---|---|---|
| F1 | `payroll.mfa: false` | `true` | A phished password alone opens payroll data |
| F2 | `admin.device: registered` | `compliant` | Admin access from unpatched/unprotected devices — the most valuable target on the weakest endpoint |
| F3 | `fail_mode: open` | `closed` | Any outage of the MDM feed silently disables device checks (attackers can cause the outage) |
| F4 | `token_max_age_minutes: 600` | `60` | Stolen tokens stay valid for ten hours; short lifetimes plus re-evaluation limit replay |

After the fix `diff data/policy.yaml data/policy-faulty.yaml` shows only the header comment, and both matrices match.

## 13. Lessons Learned

- Zero Trust is a decision per request built from user, device and application context — not a product name.
- Device identity (certificate) and device health (MDM) are different checks; both are needed.
- Fail-open defaults in access control are vulnerabilities; decide failure modes per application and document them.
- SSE packages ZTNA with web, SaaS and firewall controls delivered from the cloud.

## 14. Cleanup and Reset

```bash
kill %1 %2 2>/dev/null; pkill -f zt_gateway.py
rm -rf ~/zt-pki ~/zt-decisions.log ~/zt-faulty.log
unset ZT_SIGNING_KEY
```
