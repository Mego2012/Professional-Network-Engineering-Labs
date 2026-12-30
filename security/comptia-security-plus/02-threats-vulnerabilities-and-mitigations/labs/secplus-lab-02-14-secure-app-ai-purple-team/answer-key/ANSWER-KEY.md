# Answer Key — Lab 02-14

`config/start.json`: **PREVENTED 13, DETECTED 1, MISSED 4; 1 false positive (admin-access); governance 2/4**.
Reference `config/reference.json`: **PREVENTED 17, DETECTED 1, MISSED 0; 0 false positives; governance 4/4**.

## Faults

| # | Area | Fault | Symptom | Fix (prevent / detect) |
|---|---|---|---|---|
| 1 | Prevent + detect | `parameterized_sql: false` **and** the `sqli` rule is `union select`, case-sensitive | SQL injection MISSED (payload uses `UNION SELECT`) | Prevent: parameterised queries. Detect: `ignore_case: true`, `\s+` between keywords |
| 2 | Detect | `legacy-overflow` regex `len=1[7-9]\d` matches 170–199, not 17+ | Buffer overflow MISSED | `len=(1[7-9]\|[2-9]\d\|\d{3,})$`. The legacy parser is vendor code that cannot be patched now, so **detection is the planned control** (plus a vendor ticket) |
| 3 | Prevent | `nonce_cache_size: 1` — the nonce store forgets n-1 after one more request | Replay MISSED | Keep nonces for the whole timestamp window (10 000 here); also add the `webhook-replay` detection |
| 4 | Prevent | `sanitize_retrieval: false` and `tools_need_approval: []` | Code execution via agent tool DETECTED but **executed** | Sanitise retrieved content; require human approval for `exec_python` (better: remove the tool). Also fix the `agent-tool-exec` rule (`field: event`, `^tool_call$`) |
| 5 | Prevent | `verify_ai_suggested_packages: false` | Hallucinated package MISSED — an attacker can register the invented name | Check every AI-suggested dependency against the internal index / allow list |
| 6 | Detect quality | Rule `admin-access` (`admin` anywhere in web details) | 1 false positive on `admin-guide.pdf` | Delete it; privilege escalation is already prevented server-side. If needed, match `^/admin/` paths **and** `accepted=True` |
| 7 | Governance | `bias_test_ratio 0.62`, `log_retention_days 365` | bias and privacy audits FAIL | Hold release until the disparate-impact ratio ≥ 0.8; redact and keep prompt logs ≤ 30 days |

## Discussion points

- Why is DETECTED acceptable for the legacy overflow but not for agent code execution? (No fix exists yet for the vendor
  parser; a fix exists for the agent, and executing code before an analyst reads the alert is already the breach.)
- Rules that "fire" on prevented attacks (sqli, traversal, prompt-injection) still matter: they show attempts, feed
  threat intelligence and catch the day the prevention control regresses.
- AI-specific controls are mostly the same disciplines: input validation (prompt injection), least privilege (tools),
  integrity (model hash, feedback review), DLP, session management, change control.
