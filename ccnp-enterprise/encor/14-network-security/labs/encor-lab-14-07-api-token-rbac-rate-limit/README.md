# Lab 14-07 — API Token Lifecycle, Role-Based Authorization and Rate Limiting with a Mock Controller API

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-07-api-token-rbac-rate-limit` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 (the Python part also runs on one laptop over 127.0.0.1) |
| Requirements | Catalyst 8000V 17.x or any IOS router image (CML reference; IOL-XE on CML-Free), 2–3 × Ubuntu with Python 3.10+, openssl, curl, jq (free). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.3 Describe REST API security |
| Validation status | Static review — router config checked by `tools/lint_configs.py`; the Python scripts were lint-checked; nothing was run on an emulator |

## 1. Objective

- Explain and observe the token pattern used by controller northbound APIs: authenticate once with HTTP Basic, then send a short-lived token in a header.
- Show that a token is a bearer credential: anyone who captures it can use it until it expires or is revoked.
- Test role-based access control: an observer can read but receives `403` on write operations.
- Observe rate limiting (`429` + `Retry-After`) and write a client that backs off instead of hammering the API.
- Handle token expiry (`401`) by re-authenticating once, revoke tokens at logout, and keep tokens out of logs.
- Reduce exposure with a network ACL so only the automation host can reach the API port.

## 2. Scenario

The automation team builds scripts against the campus controller's northbound REST API. An audit found
three problems: a cron job logs the full token on every run, a runaway loop was throttled by the controller
and then retried in a tight loop, and help-desk scripts use the administrator account. Because the production
controller cannot be used for experiments, you use a small mock controller that behaves the same way to
develop and prove the corrected client and the access model.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | Router, API exposure ACL | Catalyst 8000V 17.x (CML reference); CML-Free: IOL-XE | 1 |
| AUTOMATION | API client | Ubuntu 22.04/24.04 with `python3`, `curl`, `jq`, `openssl`, `tcpdump` (free) | 1 |
| CONTROLLER | Runs `scripts/mock_controller.py` on TCP 8443 | Ubuntu 22.04/24.04 with `python3`, `openssl` (free) | 1 |
| PC1 | Unauthorised client | Ubuntu 22.04/24.04 with `curl` (free) | 1 |

The mock controller imitates the *pattern* of controller APIs (token endpoint, `X-Auth-Token` header). It is not a
reproduction of any product's API. To practise against real Catalyst Center or SD-WAN Manager APIs, use the
DevNet sandboxes in Module 17.

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION<br/>10.0.99.50<br/>api_client.py / curl"] -- "Gi1 — 10.0.99.0/24" --- R1["R1<br/>Gi1 10.0.99.1<br/>Gi2 10.0.100.1 (API-EXPOSURE out)<br/>Gi3 10.0.10.1"]
    R1 -- "Gi2 — 10.0.100.0/24" --- CTRL["CONTROLLER<br/>10.0.100.30:8443<br/>mock_controller.py"]
    PC1["PC1<br/>10.0.10.10"] -- "Gi3 — 10.0.10.0/24" --- R1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Lo0 / Gi1 / Gi2 / Gi3 | 10.0.0.1/32, 10.0.99.1/24, 10.0.100.1/24, 10.0.10.1/24 | — |
| AUTOMATION | eth0 | 10.0.99.50/24 | `/etc/hosts`: `10.0.100.30 controller.lab.example.com` |
| CONTROLLER | eth0 | 10.0.100.30/24 | API on TCP 8443 |
| PC1 | eth0 | 10.0.10.10/24 | — |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Item | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| Mock controller | [scripts/mock_controller.py](scripts/mock_controller.py) |
| Reference client | [scripts/api_client.py](scripts/api_client.py) |

Copy `scripts/` to both Linux hosts (`scp -r scripts ubuntu@10.0.100.30:`).

## 8. Implementation Steps

**Task 1 — Network and exposure control.** Apply R1.cfg. API-EXPOSURE (outbound towards the controller LAN)
permits TCP 8443 only from 10.0.99.50. From PC1, `curl -m5 -k https://10.0.100.30:8443/` must time out later in
Task 3; check the line 20 counter then.

**Task 2 — The bearer-token problem in clear text.** On CONTROLLER:

```bash
read -rs MOCK_ADMIN_PASS; export MOCK_ADMIN_PASS
read -rs MOCK_OBSERVER_PASS; export MOCK_OBSERVER_PASS
python3 mock_controller.py --plain-http --port 8443
```

On AUTOMATION capture (`sudo tcpdump -i eth0 -A port 8443`) while you log in and call the API:

```bash
read -rs API_PASS; export API_PASS
TOKEN=$(curl -s -u "noc:$API_PASS" -X POST http://10.0.100.30:8443/api/system/v1/auth/token | jq -r .Token)
curl -s -H "X-Auth-Token: $TOKEN" http://10.0.100.30:8443/api/v1/network-device | jq .
```

The capture shows the Basic header *and* the token. Copy the token from the capture into a second shell and use it:
it works — the server cannot tell the thief from the owner. Stop the server (Ctrl+C).

**Task 3 — TLS with a certificate the client verifies.** On CONTROLLER create a certificate with the right SAN
(a lab-only self-signed one; Lab 14-08 builds a CA):

```bash
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout ctrl.key -out ctrl.pem \
  -subj "/CN=controller.lab.example.com" -addext "subjectAltName=DNS:controller.lab.example.com"
chmod 600 ctrl.key
export MOCK_CERT=ctrl.pem MOCK_KEY=ctrl.key MOCK_TOKEN_TTL=120 MOCK_RATE=10 MOCK_WINDOW=10
python3 mock_controller.py --port 8443
```

Copy `ctrl.pem` (never the key) to AUTOMATION as `~/ctrl.pem`, add the hosts entry, and repeat Task 2 over
`https://controller.lab.example.com:8443` with `--cacert ~/ctrl.pem`. The capture now shows only the TLS handshake.
From PC1, the same request times out (R1 API-EXPOSURE line 20).

**Task 4 — Status codes of the token lifecycle.** With curl on AUTOMATION, produce and record each code:

| Step | Command (add `--cacert ~/ctrl.pem -s -o /dev/null -w '%{http_code}\n'`) | Expected |
|---|---|---|
| Login with wrong password | `-u noc:wrong -X POST .../api/system/v1/auth/token` | 401 |
| Read without a token | `.../api/v1/network-device` | 401 |
| Read with a token | `-H "X-Auth-Token: $TOKEN" .../api/v1/network-device` | 200 |
| Observer writes | `-H "X-Auth-Token: $TOKEN" -H 'Content-Type: application/json' -d '{"hostname":"SW9"}' -X POST .../api/v1/network-device` | 403 |
| Admin writes | same as netadmin's token | 201 |
| Malformed JSON as admin | `-d '{hostname:'` | 400 |
| 11 reads in 10 s | `for i in $(seq 11); do curl ...; done` | ten 200, then 429 |
| After 120 s | read again with the old token | 401 (expired) |
| Revoke | `-X DELETE -H "X-Auth-Token: $TOKEN" .../api/system/v1/auth/token`, then read | 200, then 401 |

Print the `Retry-After` header of the 429 with `curl -i`.

**Task 5 — Read the audit log.** The controller terminal prints one line per request with client address, user,
method, path, status and a 10-character token *fingerprint* (SHA-256 prefix). Identify the throttled requests, the
RBAC denial and the revocation. Confirm that no line contains a token or a password.

**Task 6 — The reference client.** On AUTOMATION:

```bash
export API_BASE=https://controller.lab.example.com:8443 API_CA=~/ctrl.pem API_USER=noc
python3 api_client.py --count 15 --create SW9
```

Expected behaviour: ten reads succeed, the client receives 429, waits the advertised seconds, continues; if the
token expires meanwhile it logs in again once; the POST returns 403 for `noc`; the token is revoked at the end. Run
it again with `API_USER=netadmin` and the POST returns 201. Read the code and mark the lines responsible for each
behaviour.

**Task 7 — Least privilege review.** Write a short table for the team: which scripts need the admin role (inventory
changes) and which need only the observer role (reports, monitoring), the token lifetime you recommend and why, and
where the API passwords are stored (environment injected by the scheduler, or a vault — never in Git).

## 9. Verification

| Check | What it proves |
|---|---|
| `tcpdump -A port 8443` during Task 2 vs Task 3 | Clear-text Basic header and token vs encrypted session |
| `curl -w '%{http_code}'` table from Task 4 | 401 / 403 / 429 / 400 / 201 semantics |
| `curl -i` on a throttled call | `Retry-After` header present |
| Controller audit log | Per-request user and status; token only as fingerprint |
| `python3 api_client.py --count 15` | Back-off, single re-login, logout |
| `show ip access-lists API-EXPOSURE` on R1 | 8443 permitted from 10.0.99.50 only; PC1 attempts denied |

## 10. Expected Output

Representative output (fingerprints and times differ):

```text
$ python3 api_client.py --count 12 --create SW9
login ok, token fp=370a6f33bd ttl=120s
GET #1: HTTP 200, 2 device(s)
...
GET #10: HTTP 200, 2 device(s)
429 - rate limited, waiting 10s (attempt 1/3)
GET #11: HTTP 200, 2 device(s)
GET #12: HTTP 200, 2 device(s)
POST: HTTP 403 role observer may not modify inventory
logout: HTTP 200
```

```text
2026-12-15T10:20:01 client=10.0.99.50 user=noc POST /api/system/v1/auth/token -> 200 token 370a6f33bd issued
2026-12-15T10:20:02 client=10.0.99.50 user=noc GET /api/v1/network-device -> 429 throttled
2026-12-15T10:20:12 client=10.0.99.50 user=noc POST /api/v1/network-device -> 403 RBAC deny
2026-12-15T10:20:12 client=10.0.99.50 user=noc DELETE /api/system/v1/auth/token -> 200 token 370a6f33bd revoked
```

```text
R1# show ip access-lists API-EXPOSURE
Extended IP access list API-EXPOSURE
    10 permit tcp host 10.0.99.50 host 10.0.100.30 eq 8443 (412 matches)
    20 deny tcp any host 10.0.100.30 eq 8443 log (6 matches)
    30 permit icmp any 10.0.100.0 0.0.0.255 (8 matches)
    40 deny ip any any log
```

## 11. Troubleshooting Scenarios

**Fault A — Client loops on 429**

- *Break it:* in `api_client.py` replace the 429 branch's `time.sleep(wait)` with `pass` and set `MAX_RETRIES = 50`.
- *Symptoms:* dozens of 429 lines in the audit log within one second; the job never finishes faster.
- *Root cause:* retrying without honouring `Retry-After` keeps the token over its budget.
- *Fix:* restore the sleep and the bounded retry count; add jitter for many parallel clients.

**Fault B — Token leaked in logs**

- *Break it:* add `print(self.token)` after login.
- *Symptoms:* the job's log (and any log shipper) now contains a valid bearer credential.
- *Diagnose:* `grep -E '[A-Za-z0-9_-]{40,}' job.log`.
- *Fix:* log only a fingerprint; revoke any token that was logged; shorten the TTL.

**Fault C — `CERTIFICATE_VERIFY_FAILED` after a server rebuild**

- *Break it:* regenerate `ctrl.pem`/`ctrl.key` on CONTROLLER and restart it, but keep the old `~/ctrl.pem` on AUTOMATION.
- *Symptoms:* curl error 60 and `ssl.SSLCertVerificationError` in the client.
- *Diagnose:* compare `openssl x509 -noout -fingerprint -sha256` of both files.
- *Fix:* distribute the new certificate through a trusted channel (or use a CA, Lab 14-08). Do not add `-k`.

**Fault D — API reachable from the user LAN**

- *Break it:* `no ip access-group API-EXPOSURE out` on R1 Gi2.
- *Symptoms:* PC1 can attempt logins; failed logins from 10.0.10.10 appear in the audit log.
- *Fix:* restore the ACL; exposure control is a separate layer from authentication.

## 12. Final Solution

The controller API is served only over TLS with a certificate the clients verify, issues 120-second tokens after
Basic login, enforces admin/observer roles (403), throttles each token to 10 requests per 10 s (429 + Retry-After),
supports revocation and logs fingerprints instead of tokens. The reference client re-authenticates once on 401,
honours Retry-After with bounded retries, never prints secrets and revokes its token. R1 allows TCP 8443 to the
controller from 10.0.99.50 only. Files: [R1](configs/final/R1.cfg) · [mock_controller.py](scripts/mock_controller.py) · [api_client.py](scripts/api_client.py).

## 13. Lessons Learned

- Tokens reduce how often passwords cross the network, but a token is still a bearer secret: protect it with TLS, short lifetimes and revocation.
- `401` = who are you (authenticate again), `403` = I know you and the answer is no (do not retry), `429` = slow down (wait `Retry-After`).
- Give scripts the least privileged role that works; separate read-only and change accounts.
- Logs and shell history are the most common leak; fingerprint tokens, read secrets from the environment or a vault.
- Network exposure control (ACLs, management networks) limits who can even try.

> **ملاحظة:** الرمز (Token) يعمل مثل كلمة المرور لمن يحمله، لذلك يجب حمايته بـ TLS وعمر قصير وإمكانية الإلغاء وعدم كتابته في السجلات.

## 14. Cleanup and Reset

1. Stop the mock controller (Ctrl+C); it keeps tokens only in memory, so all tokens are gone.
2. Delete `ctrl.key`, `ctrl.pem` on CONTROLLER and `~/ctrl.pem` on AUTOMATION; `unset API_PASS MOCK_ADMIN_PASS MOCK_OBSERVER_PASS TOKEN`.
3. Remove the `/etc/hosts` entry on AUTOMATION.
4. R1: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-07-api-token-rbac-rate-limit --replace`. CML: Stop → Wipe → Delete.
