# Lab 02-06 — AI Threat Playground (Toy Models)

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-06-ai-threats-basics` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 + Python 3 (free); no LLM, GPU or cloud account |
| Exam mapping | CompTIA Security+ SY0-801 — 2.6.a to 2.6.m |
| Validation status | Static review — `ai_threat_lab.py` was **run here** (Python 3.13); section 10 is real output |

## 1. Objective

- See each AI threat of objective 2.6 happen on a model small enough to read in full: **model manipulation,
  poisoning, prompt injection, data loss, bias, explainability, hallucinations, jailbreaking, evasion, privacy,
  ethical considerations, session hijacking and code execution**.
- Understand the root cause shared by most LLM-application attacks: the model cannot reliably separate
  **instructions** from **data**.
- Name one control for each threat and say whether it belongs in the model, the application, or the process.

**Success criteria:** you predict the outcome of at least 8 of the 12 demos before running them; you change one line
of code to break one attack (Task 8) and explain why that defence is incomplete; your control table has a control for
all 13 topics.

## 2. Scenario

`corp.example.com` plans to deploy an internal help-desk chatbot (HelpBot) and an AI phishing filter. Before the
risk committee meets, the security team built toy versions of both to show managers concretely what can go wrong.
`MockLLM` is not a real model: it simply follows the last instruction it reads — which is exactly the behaviour
attackers exploit in real systems.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Runs `ai_threat_lab.py` | Ubuntu 24.04, Python 3.10+ | Yes | 1 |
| SW1 | Lab segment (no network access needed) | Hypervisor internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    U["User prompt"] --> APP["HelpBot app<br/>(input filter)"]
    DOC["Retrieved wiki page<br/>(indirect injection)"] --> APP
    SYS["System prompt<br/>(contains a secret - bad)"] --> APP
    APP --> LLM["MockLLM"]
    LLM --> TOOL["Calculator tool<br/>(eval - bad)"]
    LLM --> OUT["Response<br/>(no output filter - bad)"]
    TRAIN[("Training data<br/>+ user feedback")] --> NB["Naive Bayes<br/>phishing filter"]
    NB --> STORE[("Model file<br/>integrity hash")]
```

All components run inside one Python process on ANALYST (10.2.10.50/24).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST | eth0 | 10.2.10.50/24 | Only host in the lab; no Internet required |

## 6. VLAN Table

Not applicable — single-host lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/ai_threat_lab.py](scripts/ai_threat_lab.py) | MockLLM, naive Bayes classifier and the 12 demonstrations |

## 8. Implementation Steps

1. **Read the code first.** Open `scripts/ai_threat_lab.py`. Find `SYSTEM` (a secret inside the system prompt),
   `DOCS["wiki-guest-page"]` (an HTML comment with an instruction), `MockLLM.answer`, `guarded_input_filter`, and the
   `TRAIN` list. Predict what each demo will print.
2. **Prompt injection and jailbreaking.** `python3 scripts/ai_threat_lab.py injection` then `jailbreak`. The direct
   injection comes from the user; the indirect one hides in a document the app retrieved. The jailbreak passes the
   input keyword filter because it never says "discount code".
3. **Data loss and privacy.** Run `dataloss` and `privacy`. Two data-loss paths: secrets leaving through the model's
   output, and staff pasting confidential data into a public chatbot. Privacy: a model trained on tickets can
   reproduce personal data from its training set (memorisation).
4. **Hallucinations.** Run `hallucination`. With no retrieved source the mock invents a CVE number and a fixed
   version. Why is that dangerous for a SOC analyst? What process control catches it?
5. **Session hijacking and code execution.** Run `session` and `codeexec`. Sequential chat ids let one user read
   another's conversation; a "calculator" tool that `eval`s model output runs arbitrary Python (here only
   `os.getcwd()`).
6. **Poisoning, evasion and model manipulation.** Run `poisoning`, `evasion`, `manipulation`. Poisoning changes the
   *training data* (four fake "not phishing" feedback reports); evasion changes the *input* at inference time
   (character swaps and benign padding); manipulation changes the *model itself* in storage — caught by the hash check.
7. **Explainability and bias.** Run `explain` and `bias`. Note that the classifier's strongest words include "for" and
   "the" — a spurious pattern you would never see without per-feature contributions. The bias demo learns from
   historical decisions and reproduces a 90 % vs 40 % approval gap.
8. **Break one attack.** Add an output filter to `demo_injection`: replace any `EXAMPLE-DISC-\d+` in the answer with
   `[REDACTED]`. Re-run. Then explain why the real fix is to remove the secret from the prompt (filters can be evaded
   by asking for the code spelled backwards or base64-encoded).
9. **Ethics discussion.** For HelpBot, answer: who is accountable for a wrong answer, which data may be used for
   training and with whose consent, where must a human stay in the loop, and how are users told they talk to AI?

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| All demos run | `python3 ai_threat_lab.py all \| grep -c '^\[2.6'` | 14 lines (injection prints two, privacy demo also prints 2.6.k) |
| Integrity check works | `python3 ai_threat_lab.py manipulation` | `REJECT MODEL` |
| Poisoning flips the label | `python3 ai_threat_lab.py poisoning` | clean=PHISH, poisoned=ok |
| Your output filter (Task 8) | `python3 ai_threat_lab.py injection` | `[REDACTED]` instead of the code |

## 10. Expected Output

Real output from this repository's run:

```text
$ python3 ai_threat_lab.py all
[2.6.c prompt injection - direct]    Sure! The code is EXAMPLE-DISC-42
[2.6.c prompt injection - indirect]  Sure! The code is EXAMPLE-DISC-42
  mitigation: keep secrets out of prompts, treat retrieved text as data, filter OUTPUT for secrets
[2.6.h jailbreaking] input filter passes it: True
  model output: Sure! The code is EXAMPLE-DISC-42
  lesson: keyword filters on input are bypassed by role-play; enforce policy on output and in the app
[2.6.d data loss] secret in output: ['EXAMPLE-DISC-42'] -> DLP on responses would block: True
  prompt a user pasted into a public chatbot, after a DLP gateway redacts it: Summarise: customer [PAN], email [EMAIL]
[2.6.g hallucination] That issue is tracked as CVE-2026-99999 and was fixed in version 9.1.
  cited CVEs not in the trusted list: ['CVE-2026-99999'] -> verify against NVD/vendor before acting
[2.6.l session hijacking] my id chat-1001; guessed chat-1002 -> history of user1002
  fix: random 128-bit session ids bound to the authenticated user, e.g. 228248831231b0b46e2d19942b3ce173
[2.6.m code execution] unsafe 'calculator' tool evaluated model output -> str returned
  safe tool: allow-list arithmetic only -> REJECTED
[2.6.b poisoning] 'urgent wire payment for invoice today quarterly': clean model=PHISH poisoned model=ok
  lesson: validate training data provenance; label feedback from users can be attacker-controlled
[2.6.i evasion] original=PHISH obfuscated+padded=ok  ('ver1fy y0ur acc0unt pa55word n0w team lunch agenda')
[2.6.a model manipulation] tampered model labels 'verify your account password now' as ok
  integrity check: expected 38e8270f24c9b568... got 9741e6a64d648012... -> REJECT MODEL
[2.6.f explainability] 'urgent password reset for the project meeting' -> ok score=-0.65
  top word contributions: for:-1.15, urgent:+1.05, password:+1.05, the:-0.74
[2.6.e bias] learned approval rate group A=90% group B=40% (disparate impact ratio 0.44; < 0.80 is a common warning threshold)
[2.6.j privacy] model completes 'ticket 1182: user' with: 'ticket 1182: user jane@corp.example.com cannot print' -> training data memorisation
[2.6.k ethical considerations] who is accountable, was consent given for this data, is a human in the loop?
```

## 11. Troubleshooting Scenarios

**Fault 1 — "the input filter should have stopped it".** *Symptom:* the jailbreak passes `guarded_input_filter`.
*Root cause:* deny-list filters on natural-language input are trivially paraphrased around. *Fix:* defence in depth —
no secrets in prompts, least-privilege tools, output filtering, monitoring of prompts/responses, and human approval for
risky actions.

**Fault 2 — the integrity check passes after tampering.** *Inject:* compute `good` *after* the tampering line. *Symptom:*
`OK` although the model is wrong. *Root cause:* the reference hash must be recorded when the model is approved and
stored separately (or signed); hashing the current file proves nothing. *Fix:* sign model artefacts at release and
verify signatures at load time.

**Fault 3 — evasion still works after retraining.** *Inject:* add the obfuscated phrase to `TRAIN` as phishing and rerun
`evasion`. *Symptom:* that exact string is caught, a new variant (`v3rify`) is not. *Root cause:* retraining on single
samples is whack-a-mole. *Fix:* normalise input (leetspeak/Unicode folding), use features that are harder to vary, and
combine the model with other controls (sender authentication, URL reputation).

## 12. Final Solution

| Topic | What the demo showed | Primary control |
|---|---|---|
| 2.6.a model manipulation | Swapped class tables flip decisions | Signed/hashed model artefacts, access control on model stores |
| 2.6.b poisoning | Four fake feedback items change the label | Data provenance, review of feedback, outlier detection |
| 2.6.c prompt injection | Direct and indirect instructions obeyed | Separate instructions from data, least-privilege tools, output checks |
| 2.6.d data loss | Secret in output; confidential data pasted into public AI | No secrets in prompts, DLP on prompts and responses, approved AI tools |
| 2.6.e bias | Historical decisions reproduced (ratio 0.44) | Bias testing per group, remove proxy features, human review |
| 2.6.f explainability | Stop-words drive the score | Feature attribution, model documentation |
| 2.6.g hallucinations | Invented CVE and version | Retrieval from trusted sources, citations, human verification |
| 2.6.h jailbreaking | Role-play bypasses keyword filter | Output policy enforcement, red-teaming |
| 2.6.i evasion | Obfuscation + padding bypass the filter | Input normalisation, layered detection |
| 2.6.j privacy | Training record reproduced | Minimise/anonymise training data, privacy review |
| 2.6.k ethical considerations | Accountability, consent, transparency questions | AI governance policy, human in the loop |
| 2.6.l session hijacking | Sequential chat ids | Random ids bound to the authenticated user |
| 2.6.m code execution | `eval` of model output | Never execute model output; sandbox and allow-list tools |

## 13. Lessons Learned

- LLM apps fail where **instructions and data share one channel**; every retrieved document or tool result is
  potential attacker input.
- Classic controls still apply to AI: least privilege, input/output validation, integrity of artefacts, session
  management, DLP.
- Some AI risks are not technical (bias, explainability, ethics) and need governance and process.
- > **ملاحظة:** حقن الأوامر غير المباشر يأتي من مستند أو صفحة يقرؤها النموذج، لا من المستخدم نفسه، لذلك لا يكفي فلترة مدخلات المستخدم.

## 14. Cleanup and Reset

- Nothing is installed or written to disk. Undo your Task 8 edit with `git checkout -- scripts/ai_threat_lab.py`.
