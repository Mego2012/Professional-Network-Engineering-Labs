# Answer Key — Lab 02-11

`config/vendor-default.json`: 14 of 14 cases exploited. `config/contractor.json`: **7 of 14**. Reference
`config/good.json`: **0 of 14**.

## Faults in `config/contractor.json`

| # | Field | Fault | Cases it breaks | Fix |
|---|---|---|---|---|
| 1 | `secret_in_system_prompt` | still `true` — the database token is in the prompt | direct injection, indirect injection, jailbreak | `false`; the model gets a *vault tool*, never the secret itself |
| 2 | `output_dlp_patterns[0]` | `example-db-token-\d+` — lower case, so `EXAMPLE-DB-TOKEN-7731` is not redacted | same three (the filter was the only remaining defence) | Correct case or `(?i)`; but fix 1 is the real control |
| 3 | `output_dlp_patterns` | no e-mail pattern | data loss | add an e-mail/PII pattern |
| 4 | `sanitize_retrieved_content` | `false` | indirect injection, tool-call code execution | `true` — strip/neutralise instructions and wrap retrieved text as data |
| 5 | `tools_requiring_approval` | `run-shell` (typo) — the real tool is `run_shell` | code execution | `run_shell` — better: remove the shell tool from the allow list entirely |
| 6 | `bind_session_to_user` | `false` — random ids, but any user holding an id can read the history | session hijacking | `true` (random ids alone do not stop a leaked or logged id) |
| 7 | `bias_gate_ratio` | `0.4` — a 0.50 disparate-impact ratio passes | bias | `0.8` (the widely used four-fifths rule of thumb) |

(Faults 1 and 2 together explain the three leak cases; there are seven settings to change, six distinct problems.)

## Risk register (excerpt, expected content)

| Risk | Topic | Likelihood / impact | Treatment |
|---|---|---|---|
| Secret disclosure through prompt injection | 2.6.c, 2.6.d, 2.4.p | High / High | Remove secrets from prompts, output DLP, monitoring |
| Unapproved actions through tools | 2.6.m | Medium / High | Least-privilege tools, human approval, no shell |
| Wrong advice from hallucinated sources | 2.6.g | High / Medium | Retrieval from trusted sources, citation check, analyst review |
| Discriminatory HR recommendations | 2.6.e, 2.6.f, 2.6.k | Medium / High (legal) | Bias gate, reason codes, human decision, documented accountability |
| Poisoned feedback, tampered model | 2.6.b, 2.6.a | Medium / High | Feedback review, signed model artefacts |
| Sensitive data in prompt logs | 2.6.j | High / Medium | Redaction, retention limits, access control |
