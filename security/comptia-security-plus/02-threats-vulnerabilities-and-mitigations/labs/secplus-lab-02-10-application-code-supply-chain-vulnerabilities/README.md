# Lab 02-10 — Application, Code, Identity-Provider and Supply-Chain Vulnerabilities

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-10-application-code-supply-chain-vulnerabilities` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 + Python 3 + git (free); MinIO and Keycloak optional (free) |
| Exam mapping | CompTIA Security+ SY0-801 — 2.3.i, 2.4.f, 2.4.g, 2.4.q, 2.4.t, 2.4.u, 2.5.f |
| Validation status | Static review — the vulnerable app, the reference fix, `attack_suite.py` and `supply_audit.py` were **run here** (Python 3.13, SQLite 3.55, git 2.43); section 10 is real output. MinIO/Keycloak were not run |

> **Ethics and safety.** The service binds to **127.0.0.1** only and the attack suite starts it inside its own
> process. Run the tests only against this lab app. Never test web applications you do not own or are not authorised
> in writing to assess.

## 1. Objective

- Exploit and then fix the application attacks of objective 2.5.f — **injection, replay, privilege escalation,
  forgery, directory traversal** — plus a **TOC/TOU race**, **unsafe exception handling** and a **hardcoded secret**.
  (Buffer overflows need a memory-unsafe language; the Python app shows the same lesson — validate input size and
  type — and lab 02-05 shows an overflow attempt in logs.)
- Show how a weak token validator turns the **identity provider** trust chain into a vulnerability (alg=none, no
  expiry/audience check) and audit an OIDC client configuration.
- Audit **supply-chain** risks (unpinned dependencies, typosquatting, dependency confusion, a **malicious update**),
  secrets left in a **public repository's** history, and **public object storage** policies.

**Success criteria (measurable):** the attack suite against your patched copy prints `0 of 9 attacks succeeded` while
the original still prints `9 of 9`; your patch keeps the legitimate behaviour (a valid product id still returns the
product; the first webhook delivery still succeeds); your remediation table has one action for each of the 21
`supply_audit.py` lines.

## 2. Scenario

`corp.example.com` bought a small orders service from a contractor and is about to put it on the Internet. A
pre-production review found the code in a public repository, an unreviewed dependency list, an update manifest for its
agent, the storage bucket policies and the OIDC client registration. You must prove each weakness, fix the code, and
write the remediation list for everything else.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| DEVBOX | Runs the app, the attack suite and the audit | Ubuntu 24.04, Python 3.10+, git | Yes | 1 |
| SW1 | Host-only network (the app listens on 127.0.0.1 anyway) | Hypervisor host-only network | Yes | 1 |
| (optional) MinIO / Keycloak containers | Reproduce bucket policies / OIDC client settings | Docker | Yes | 0–2 |

## 4. Topology

```mermaid
flowchart LR
    subgraph DEV["DEVBOX 10.2.10.80"]
        AS["attack_suite.py"] -->|"HTTP 127.0.0.1:random"| APP["orders service<br/>app_vuln.py / your fix"]
        APP --> DB[("SQLite orders.db<br/>temp dir")]
        AU["supply_audit.py"] --> D1[("requirements.txt<br/>package-index.json")]
        AU --> D2[("update-manifest.json")]
        AU --> D3[("bucket-policies.json")]
        AU --> D4[("oidc-client.json")]
        AU --> G[("temporary git repo")]
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DEVBOX | eth0 | 10.2.10.80/24 | Host-only |
| orders service | lo | 127.0.0.1 (random port in the suite, 8088 when run directly) | Never bound to a routable address |

## 6. VLAN Table

Not applicable — single isolated host.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [app/app_vuln.py](app/app_vuln.py) | Vulnerable service — copy it to `app/app_mine.py` and fix the copy |
| [scripts/attack_suite.py](scripts/attack_suite.py) | Nine attacks, prints VULNERABLE/BLOCKED per test |
| [scripts/supply_audit.py](scripts/supply_audit.py) | Dependency, update, Git history, bucket and OIDC audit |
| [data/](data/) | `requirements.txt`, `package-index.json`, `update-manifest.json`, `bucket-policies.json`, `oidc-client.json` |
| [answer-key/app_fixed.py](answer-key/app_fixed.py), [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Reference fix and answer key |

## 8. Implementation Steps

1. **Baseline.** `python3 scripts/attack_suite.py app/app_vuln.py` — all nine tests VULNERABLE. Optionally run the app
   directly (`python3 app/app_vuln.py`) and repeat one attack with curl, e.g.
   `curl "http://127.0.0.1:8088/download?file=../secret.txt"`.
2. **Read the code.** Find each `BAD` comment in `app_vuln.py` and match it to a test.
3. **Copy and fix.** `cp app/app_vuln.py app/app_mine.py` and fix one vulnerability at a time, re-running
   `attack_suite.py app/app_mine.py` after each change:
   - injection → parameterised query + type validation;
   - traversal → canonicalise the path and check it stays inside the folder;
   - exception handling → generic error to the client, details to a server log; move secrets to environment variables;
   - race → make check-and-use one atomic database statement;
   - forgery → check `Origin` (and add a CSRF token);
   - privilege escalation → authorise on the server, never trust a client-supplied role;
   - replay → timestamp window and one-time nonce on top of the HMAC;
   - tokens → server-side algorithm allow list, check `exp` and `aud`.
4. **Regression check.** Confirm legitimate use still works: `curl "http://127.0.0.1:8088/product?id=1"` returns the
   router; the suite's first webhook delivery returns 200.
5. **Supply-chain and configuration audit.** `python3 scripts/supply_audit.py data`. For each finding decide: fix in
   code, fix in configuration, or process control. Explain dependency confusion (an internal package name published
   publicly with a higher version) and why a valid signature from a retired key is still a red flag.
6. **Public repository.** The audit builds a throw-away Git repo where a key was committed and then deleted. Show with
   `git log -p` that deletion does not remove it; the correct order is **rotate the key, then rewrite history**.
7. **Optional — MinIO/Keycloak.** Apply `bucket-policies.json` to MinIO buckets (`mc anonymous set download`) and test
   anonymous access with curl; register an OIDC client in Keycloak with the bad settings and then harden it.
8. **Write up** a remediation table (code / configuration / process) and compare with the answer key.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Original still vulnerable | `attack_suite.py app/app_vuln.py` | `9 of 9 attacks succeeded` |
| Your fix | `attack_suite.py app/app_mine.py` | `0 of 9 attacks succeeded` |
| No secret in your code | `grep -n "sk-example" app/app_mine.py` | no output |
| Audit | `supply_audit.py data \| wc -l` | 21 findings |

## 10. Expected Output

Real output from this repository's run (the `exp` value in the last line changes with the clock):

```text
$ python3 attack_suite.py ../app/app_vuln.py
VULNERABLE 2.5.f  SQL injection                      200 [["admin", "pbkdf2$lab$bbbb"], ["anna", "pbkdf2$lab$aaaa"]]
VULNERABLE 2.5.f  directory traversal                200 LAB-SECRET: payroll export location
VULNERABLE 2.4.g  unsafe exception handling          500 Internal error ... DB path and API key leaked
VULNERABLE 2.4.f  race condition (TOC/TOU coupon)    status codes [200, 200]
VULNERABLE 2.5.f  forgery (CSRF, foreign Origin)     200 email of anna changed
VULNERABLE 2.5.f  privilege escalation               200 anna set role of anna to admin
VULNERABLE 2.5.f  replay (captured webhook resent)   first=200 replay=200 payment applied
VULNERABLE 2.4.q  token alg=none accepted            200 {"sub": "admin", "exp": 4102444800, "aud": "orders"}
VULNERABLE 2.4.q  expired token accepted             200 {"sub": "anna", "exp": 1798511134, "aud": "orders"}

9 of 9 attacks succeeded

$ python3 attack_suite.py ../answer-key/app_fixed.py
BLOCKED    2.5.f  SQL injection                      400 invalid id
BLOCKED    2.5.f  directory traversal                403 forbidden
BLOCKED    2.4.g  unsafe exception handling          500 Internal error (reference 8353cba4)
BLOCKED    2.4.f  race condition (TOC/TOU coupon)    status codes [200, 409]
BLOCKED    2.5.f  forgery (CSRF, foreign Origin)     403 cross-site request refused
BLOCKED    2.5.f  privilege escalation               403 admin role required
BLOCKED    2.5.f  replay (captured webhook resent)   first=200 replay=403 bad signature
BLOCKED    2.4.q  token alg=none accepted            401 null
BLOCKED    2.4.q  expired token accepted             401 null

0 of 9 attacks succeeded

$ python3 supply_audit.py ../data
[2.3.i supply chain] flask: not pinned ('flask') - builds are not reproducible
[2.3.i supply chain] flask: no hash pinning - a tampered package would be installed
[2.3.i supply chain] reqeusts: no hash pinning - a tampered package would be installed
[2.3.i supply chain] reqeusts: probable TYPOSQUAT of 'requests' (published 2026-12-01, install script)
[2.3.i supply chain] pyyaml: not pinned ('pyyaml>=5.1') - builds are not reproducible
[2.3.i supply chain] pyyaml: no hash pinning - a tampered package would be installed
[2.3.i supply chain] internal-orders-utils: no hash pinning - a tampered package would be installed
[2.3.i supply chain] internal-orders-utils: internal name also on the PUBLIC index at 99.0.0 (dependency confusion - pin to the private index)
[2.4.f malicious update] orders-agent 4.2.1: downloaded hash differs from manifest - do NOT install
[2.4.f malicious update] signed with 'vendor-release-2025', trusted keys are ['vendor-release-2026'] (a 'valid' signature from an untrusted or retired key is not enough)
[2.4.t public repositories] current tree clean: True
[2.4.t public repositories] secret still in history: +API_KEY = "sk-example-hardcoded-lab-key-0001" -> rotate the key, then purge history
[2.4.u public object storage] orders-exports: anonymous ['s3:GetObject', 's3:ListBucket'] on a private bucket; block public access is off
[2.4.u public object storage] orders-backups: no versioning/object lock - deletion or ransomware is unrecoverable
[2.4.q identity providers] orders-web: implicit grant enabled (tokens in browser URL)
[2.4.q identity providers] orders-web: PKCE not required for the authorization-code flow
[2.4.q identity providers] orders-web: wildcard redirect URI (token theft via attacker domain)
[2.4.q identity providers] orders-web: alg 'none' accepted
[2.4.q identity providers] orders-web: audience not validated (tokens for other apps accepted)
[2.4.q identity providers] orders-web: token lifetime 1440 min
[2.4.q identity providers] orders-web: MFA not required for IdP administrators
```

## 11. Troubleshooting Scenarios

The nine vulnerabilities are the main exercise. Faults you will typically meet while fixing them:

**Fault 1 — "database is locked" after fixing the race.** *Symptom:* the second redeem or the webhook test hangs, then
fails. *Root cause:* a write transaction was left open (for example the losing `UPDATE` not committed while the
thread sleeps). *Fix:* commit or roll back on every path and close the connection in `finally` (the reference app does
this in `do_POST`).

**Fault 2 — the replay test now fails the first delivery too.** *Symptom:* `first=403`. *Root cause:* the timestamp
check compares local time with a sender time in another unit or zone, or the window is too small. *Fix:* UNIX seconds
in UTC on both sides, a window of a few minutes, NTP on both systems.

**Fault 3 — traversal still works with an absolute path.** *Inject:* check only for `..` in the string. *Symptom:*
`file=/etc/hostname` is read, because `os.path.join` discards the base when the second part is absolute. *Fix:*
canonicalise with `realpath` and compare prefixes, as in the reference.

## 12. Final Solution

[answer-key/app_fixed.py](answer-key/app_fixed.py) is the reference fix; its suite output is in section 10. The
[answer key](answer-key/ANSWER-KEY.md) maps each test and audit line to its root cause and remediation.

## 13. Lessons Learned

- Every web attack here exploits **trusting the client**: its SQL fragment, its path, its role, its Origin, its token's
  own `alg`, its old message.
- **Integrity is not freshness** (replay) and **authentication is not authorisation** (privilege escalation).
- **Atomicity** fixes races; timing tweaks do not.
- Supply-chain attacks arrive through trusted channels — pin, hash, verify signatures with current keys, use private
  indexes.
- Deleting a secret does not un-publish it: rotate, then purge.
- > **ملاحظة:** حذف المفتاح من آخر نسخة في Git لا يزيله من السجل؛ يجب تغيير المفتاح أولاً ثم تنظيف السجل.

## 14. Cleanup and Reset

- The attack suite creates its database in a temporary `lab0210-*` directory: remove leftovers with `rm -rf /tmp/lab0210-*`.
- Delete `server-errors.log`, `app/app_mine.py` and any MinIO/Keycloak containers (`docker rm -f minio keycloak`).
- Unset any `LAB_*` environment variables you exported.
