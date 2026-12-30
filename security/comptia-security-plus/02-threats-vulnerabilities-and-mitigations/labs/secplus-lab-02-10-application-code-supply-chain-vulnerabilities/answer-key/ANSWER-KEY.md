# Answer Key — Lab 02-10

The reference fix is [app_fixed.py](app_fixed.py); every change is marked `FIX`. With it the attack suite reports
`0 of 9 attacks succeeded`.

| Test | Vulnerability (topic) | Root cause in `app_vuln.py` | Fix in `app_fixed.py` |
|---|---|---|---|
| SQL injection | Injection (2.5.f) | f-string builds the SQL from `id` | Validate `id` is an integer (400 otherwise) **and** use a `?` parameter |
| Directory traversal | Directory traversal (2.5.f) | `os.path.join(FILES, file)` with `../` | `realpath` and require the result to stay under `FILES` |
| Unsafe exception handling | Code: unsafe exception handling + hardcoded secret (2.4.g) | Traceback, DB path and `API_KEY` returned to the client; key in source | Generic message with a reference id, details logged server-side; secrets from environment variables |
| Coupon race | Race condition TOC/TOU (2.4.f) | `SELECT used` → sleep → `UPDATE` | One atomic `UPDATE ... WHERE used=0` and check `rowcount` |
| CSRF | Forgery (2.5.f) | State change trusts the cookie alone | Origin allow list (plus a CSRF token and `SameSite` cookies in production) |
| Privilege escalation | Privilege escalation (2.5.f) | Any session may set any role | Server-side check that the caller is admin |
| Webhook replay | Replay (2.5.f) | HMAC proves integrity, not freshness | 5-minute timestamp window + one-time nonce cache |
| alg=none token | Identity provider / token validation (2.4.q) | Validator believes the token's own `alg` | Server-side algorithm allow list (`HS256` only) |
| Expired token | Identity provider / token validation (2.4.q) | `exp` and `aud` never checked | Reject expired tokens and wrong audience |

The fixed app still sleeps 0.2 s in `/redeem`: the point is that the delay no longer matters once check and use are one
atomic statement.

## Audit findings (supply_audit.py) and remediation

| Finding | Topic | Remediation |
|---|---|---|
| `flask`, `pyyaml>=5.1` unpinned; no `--hash` anywhere | 2.3.i supply chain | Lock file with exact versions and hashes (`pip install --require-hashes`) |
| `reqeusts` | 2.3.i typosquatting | Replace with `requests`; block new/low-reputation packages in the proxy repository |
| `internal-orders-utils` 99.0.0 on the public index | 2.3.i dependency confusion | Install internal packages only from the private index; reserve the name publicly |
| Update hash mismatch, signed by retired key | 2.4.f malicious update | Refuse the update; verify hash *and* signature with a pinned, current key; staged rollout |
| Secret in Git history | 2.4.t public repositories | **Rotate first**, then purge history (`git filter-repo`), enable secrets scanning and push protection |
| `orders-exports` anonymous Get/List | 2.4.u public object storage | Enable block-public-access, remove `Principal: *`, use pre-signed URLs |
| `orders-backups` no versioning/lock | 2.4.u | Versioning + object lock (immutability) |
| OIDC client: implicit grant, no PKCE, wildcard redirect, alg none, no audience check, 24 h tokens, no admin MFA | 2.4.q identity providers | Authorization code + PKCE, exact redirect URIs, RS256/ES256 only, audience validation, short tokens, MFA for IdP admins |

**Success criteria check:** `attack_suite.py` on the learner's fixed copy prints `0 of 9 attacks succeeded`, and the
learner's remediation table covers all 22 audit lines.
