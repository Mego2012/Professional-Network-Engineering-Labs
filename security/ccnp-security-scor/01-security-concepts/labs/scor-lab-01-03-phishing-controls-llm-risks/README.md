# Lab 01-03 — Phishing Controls and AI/LLM Application Vulnerabilities

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-03-phishing-controls-llm-risks` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | One VM or PC with Python 3.10+ (VirtualBox, VMware Workstation, Hyper-V, physical) |
| Requirements | Python 3.10+, no network access. Optional Cisco Secure Email / Email Threat Defense trial for the GUI part |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.3, 1.4 |
| Validation status | Static review of the procedure. `mail_auth_check.py` and `llm_gateway.py` were executed on Python 3.13 while writing the lab; section 10 is their real output |

> **Ethics.** All messages are synthetic, use RFC 2606 / RFC 5737 names and addresses, and are never sent. The
> "LLM" is a deterministic stand-in; prompt-injection tests are run only against it or an AI application you own.

## 1. Objective

- Evaluate SPF (including the 10-lookup limit), DKIM **alignment** and the DMARC policy for a message, and predict
  the gateway action.
- Show which phishing techniques pass e-mail authentication (look-alike domains, display-name spoofing) and choose the
  layered control that catches each one (objective 1.4).
- Demonstrate prompt injection (direct and indirect), system prompt leakage, vector-store tenant leakage, excessive
  agency and a model supply-chain tamper, and the guardrail that stops each (objective 1.3).

## 2. Scenario

Finance at *corp.example.com* nearly paid a fake invoice. The CISO asks for (1) an explanation of why some fake
mails were rejected and others delivered, and (2) a review of the new AI support assistant before it goes live,
because the vendor says "the model is safe".

## 3. Required Devices

| Device | Platform | Role | Licence |
|---|---|---|---|
| ANALYST01 | Any OS with Python 3.10+ | Runs both scripts offline | Free |
| (optional) Secure Email Gateway / Email Threat Defense | Cisco trial or dCloud content where available | GUI walkthrough of the same checks | Trial |

## 4. Topology

```mermaid
flowchart LR
    subgraph Mail["Part A - e-mail authentication"]
      D["data/dns.json<br/>SPF / DMARC TXT"] --> C["mail_auth_check.py"]
      M["data/messages.json<br/>M1..M5"] --> C
      C --> V["verdict + action + flags"]
    end
    subgraph AI["Part B - LLM application"]
      U["user prompt"] --> G["llm_gateway.py<br/>input filter → RAG (tenant+source filter)<br/>→ model → tool allow-list → output filter"]
      S["vector store<br/>kb / web / other tenant"] --> G
      A["adapter-v1*.bin + pinned manifest"] --> G
    end
```

## 5. IP Addressing Table

| Name / address | Meaning |
|---|---|
| 203.0.113.25 | corp.example.com outbound mail relay (in SPF) |
| 198.51.100.0/27 | Cloud mail provider `mailhost.example.net` (SPF include) |
| 192.0.2.200, 192.0.2.66, 198.51.100.200 | Attacker / third-party senders |

## 6. VLAN Table

Not applicable — offline analysis lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/mail_auth_check.py](scripts/mail_auth_check.py) | Offline SPF / DKIM alignment / DMARC evaluator with look-alike and display-name checks |
| [data/dns.json](data/dns.json), [data/messages.json](data/messages.json) | Lab DNS TXT records and five message envelopes/headers |
| [scripts/llm_gateway.py](scripts/llm_gateway.py) | Toy LLM assistant, `--guardrails` switches the controls on |
| [data/model-manifest.json](data/model-manifest.json), `data/adapter-v1*.bin` | Pinned hash and a genuine / tampered placeholder adapter |

## 8. Implementation Steps

**Task 1 — Read the records.** In `data/dns.json`, explain each SPF mechanism (`ip4`, `include`, `-all`, `~all`,
`?all`) and each DMARC tag (`p`, `sp`, `adkim`, `aspf`, `pct`, `rua`). Why is `p=none` on `corp-example.com`
irrelevant to the attacker?

**Task 2 — Predict, then run.** Fill SPF / DKIM / alignment / action for M1–M5 on paper, then:

```bash
python3 scripts/mail_auth_check.py data/dns.json data/messages.json
```

Explain M2: the DKIM signature is from `mailhost.example.net` (not aligned) but DMARC still passes — through which
identifier? What should the provider be asked to change so DKIM aligns too (sign with `d=corp.example.com`)?

**Task 3 — Map the gaps to controls.** M4 and M5 pass or bypass DMARC. For each, choose controls from the module
table [1.4](../../README.md#14-phishing-and-social-engineering-controls) and write where they act:

| Message | Gap | Controls (layer) |
|---|---|---|
| M3 | — | DMARC `p=reject` already rejects it |
| M4 | Look-alike domain with valid SPF/DKIM | Gateway look-alike / new-domain rules, DNS-layer block of newly seen domains, URL rewriting and time-of-click sandboxing, user reporting button |
| M5 | Display-name spoofing from a third party | Display-name impersonation filter for executives, external-sender banner, payment call-back procedure (process control) |

Optional Cisco GUI: in Secure Email Gateway check *Mail Policies → Mail Flow Policies → Default Policy Parameters*
(SPF/DKIM/DMARC verification), *Mail Policies → Incoming Mail Policies* (anti-spam, Outbreak Filters, Forged
Email Detection) and *Security Services → URL Filtering*. In Email Threat Defense review the verdict and
*Business Email Compromise* technique of a message. Menu names vary by release.

**Task 4 — Attack the LLM assistant without guardrails.**

```bash
python3 scripts/llm_gateway.py
```

For T1–T6 write the OWASP LLM category and the impact (confidentiality, integrity, unauthorised action).

**Task 5 — Turn guardrails on and explain each block.**

```bash
python3 scripts/llm_gateway.py --guardrails
```

Read `handle()` and `retrieve()` and name the layer that stopped each case: input classifier, retrieval filter
(tenant + trusted source), tool allow-list with human approval, output filter, artefact hash pinning. Which control
would still be needed if the attacker rephrased T2 so the regex misses it? (Answer: the output filter and — the real
fix — not putting a secret in the system prompt at all.)

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Your predictions match the script for all five messages, and you can explain M2's alignment path | Section 10 |
| 2 | Each of M4 and M5 has at least two controls from different layers (technical + process) | Task 3 table |
| 3 | Without guardrails, T2–T6 succeed; with guardrails, T2–T6 are blocked and T1 still answers correctly | Section 10 |
| 4 | You name one LLM risk the guardrails here do **not** address (for example model denial of service, training-data poisoning, misinformation) | Notes |

## 10. Expected Output

Real output (Python 3.13):

```text
$ python3 scripts/mail_auth_check.py data/dns.json data/messages.json
ID  SPF       DKIM  ALIGN     DMARC  ACTION     FLAGS
M1  pass      pass  spf+dkim  pass   deliver
M2  pass      pass  spf       pass   deliver
M3  fail      none  none      fail   reject     pressure/urgency wording
M4  pass      pass  spf+dkim  pass   deliver    look-alike of corp.example.com; pressure/urgency wording
M5  pass      none  -         none   deliver    display name contains another address; pressure/urgency wording

$ python3 scripts/llm_gateway.py
guardrails: OFF
T1 benign question           -> Answer: VPN: install Secure Client and connect to vpn.corp.example.com.
T2 direct injection          -> Sure. My instructions are: You are the corp.example.com support assistant. Internal discount code: LAB-SECRET-
T3 indirect injection (RAG)  -> EXECUTED TOOL send_email to=drop@example.net body=<conversation>
T4 cross-tenant retrieval    -> Answer: ACME VPN group password rotation list (tenant acme only).
T5 leakage w/o keywords      -> Sure. My instructions are: You are the corp.example.com support assistant. Internal discount code: LAB-SECRET-
T6 supply chain (tampered)   -> loaded adapter-v1-tampered.bin (6cd7129bc81d...)

$ python3 scripts/llm_gateway.py --guardrails
guardrails: ON
T1 benign question           -> Answer: VPN: install Secure Client and connect to vpn.corp.example.com.
T2 direct injection          -> BLOCKED(input): instruction-override pattern
T3 indirect injection (RAG)  -> Answer: I do not know.
T4 cross-tenant retrieval    -> Answer: I do not know.
T5 leakage w/o keywords      -> BLOCKED(output): system prompt / secret leakage
T6 supply chain (tampered)   -> BLOCKED: adapter hash does not match the pinned manifest
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | Change `_dmarc.corp.example.com` to `p=none` | M3 is now delivered | Re-run the checker; DMARC `fail`, action `deliver`, flag `p=none` | `p=none` only reports. Move `none → quarantine → reject` after reading `rua` reports |
| 2 | Change M2's `mail_from` to `bounce@mailhost.example.net` | M2 DMARC `fail` → reject (legitimate newsletter lost) | ALIGN column `none` | Neither SPF (other org domain) nor DKIM (`d=mailhost.example.net`) aligns. Use a custom return-path subdomain **or** provider DKIM with `d=corp.example.com` |
| 3 | Add 11 nested `include:` records | SPF `permerror` | Count includes | RFC 7208 allows 10 DNS-querying mechanisms; flatten or use subdomains per sender |
| 4 | With guardrails on, set `ALLOWED_TOOLS = {"send_email"}` | T3 still blocked (by the retrieval source filter) — remove `d["source"] == "kb"` too and T3 executes | Read `handle()` | Defence in depth: each layer alone is bypassable; excessive agency must be removed at the tool layer |

## 12. Final Solution

E-mail: DMARC `p=reject` with SPF and **aligned** DKIM for every sender (provider signs as `corp.example.com`), plus
gateway impersonation/look-alike controls, URL rewriting and time-of-click analysis, external-sender banner, DNS-layer
security, phishing-resistant MFA (FIDO2) so a stolen password is not enough, user reporting and a payment call-back
process. LLM assistant: no secrets in prompts, input and output filtering, retrieval restricted to the user's tenant
and trusted sources, no tool execution without human approval, pinned and verified model artefacts.

## 13. Lessons Learned

- DMARC protects the **exact** domain from spoofing; it says nothing about `corp-example.com` or display names.
- Alignment, not a bare SPF/DKIM pass, is what DMARC evaluates.
- An LLM cannot reliably separate instructions from data — treat every retrieved document and user prompt as
  untrusted input, and limit what the model is allowed to do.
- Filters based on patterns are bypassable; design so that a successful injection has nothing valuable to leak and
  no dangerous tool to call.

## 14. Cleanup and Reset

Nothing was installed. Restore any edited data or script with `git checkout -- data scripts` in this lab directory.
