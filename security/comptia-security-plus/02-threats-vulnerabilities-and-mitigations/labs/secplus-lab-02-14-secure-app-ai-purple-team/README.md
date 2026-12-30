# Lab 02-14 — Secure Application and AI Purple Team

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-14-secure-app-ai-purple-team` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 300 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 + Python 3 (free); OWASP Juice Shop / DVWA optional (free, isolated network) |
| Exam mapping | CompTIA Security+ SY0-801 — 2.4.f, 2.4.g, 2.4.p, 2.5.f, 2.6.a–2.6.m |
| Validation status | Static review — `purple_team.py` was **run here** with both configurations; section 10 is real output. Juice Shop/DVWA were not run |

> **Legal and ethical note:** every attack in this lab runs inside one local Python process against a toy application
> you own. If you repeat the web attacks against Juice Shop or DVWA, run them only on an isolated host-only network you
> control. Never test systems without written authorisation.

## 1. Objective

- Work as **red and blue at once**: for each attack decide whether it should be *prevented* (hardening) or, where
  prevention is not possible yet, *detected* (log rule) — and prove it.
- Cover the application (2.4.f, 2.4.g, 2.5.f), LLM (2.4.p) and AI (2.6) threats in one system.
- Measure detection quality: **false positives** count as failures.
- Audit the non-technical AI risks (bias, explainability, privacy, ethics) as release gates.

**Success criteria (measurable):** your repaired `config/start.json` prints exactly
`attacks: 18; {'PREVENTED': 17, 'DETECTED': 1, 'MISSED': 0}; false positives on benign traffic: 0; governance: 4/4 PASS`.
The single DETECTED line must be the legacy buffer overflow; you justify in two sentences why it is the only attack
allowed to be detected instead of prevented.

## 2. Scenario

`corp.example.com` is about to launch HelpDesk AI: users open tickets, an LLM agent summarises them and can run tools,
a plug-in exports reports, a 2009-era vendor parser imports e-mail tickets, and a spam filter learns from user votes.
The red team's last exercise ended with a starting configuration (`config/start.json`) that the blue team believes is
ready. Your job is to rerun the exercise, close the gaps and sign off the release gates.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| PURPLE | Runs `purple_team.py` | Ubuntu 24.04, Python 3.10+ | Yes | 1 |
| SW1 | Isolated host-only segment | Hypervisor internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    RT["Red-team attacks (18)"] --> APP
    BN["Benign traffic (4)"] --> APP
    subgraph APP["HelpDesk AI (one Python process on PURPLE 10.2.30.40)"]
        W["Web: search · download · settings · admin"]
        LP["Legacy e-mail parser"]
        AG["LLM agent + tools"]
        PL["Plug-ins (signed updates?)"]
        SF["Spam filter (feedback-trained)"]
    end
    APP --> LOGS[("Logs")]
    LOGS --> DET["Detection rules"]
    H["hardening settings"] --> APP
    DET --> OUT["PREVENTED / DETECTED / MISSED<br/>+ false positives"]
    GOV["governance settings"] --> AUD["4 AI release audits"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| PURPLE | eth0 | 10.2.30.40/24 | Host-only; all components run in-process |

## 6. VLAN Table

Not applicable — single-host, host-only lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/purple_team.py](scripts/purple_team.py) | Target, attacks, logging, detection engine, audits |
| [config/start.json](config/start.json) | Starting configuration with planted faults — start here |
| [config/reference.json](config/reference.json) | Reference configuration (check only at the end) |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Fault table and discussion |

## 8. Implementation Steps

1. **Threat-model the target.** Read `purple_team.py` and list, for each component, its trust boundaries and the
   Security+ topic of each attack against it. Note which weaknesses have a code/configuration fix and which do not
   (the vendor parser).
2. **Run the starting configuration.** `python3 scripts/purple_team.py --config config/start.json`. Record every MISSED,
   every DETECTED that should have been PREVENTED, the false-positive rule and the FAILed audits.
3. **Prevention first.** Change hardening settings one at a time and re-run; prefer fixes that remove the class of bug
   (parameterised SQL, atomic operations, signature checks, least-privilege tools).
4. **Then detection.** Fix the detection rules: regex coverage (case, whitespace, numeric ranges), the right field, and
   the right source. Test each rule against the attack log line *and* the benign lines.
5. **Kill the false positive** without losing coverage.
6. **Governance gates.** Fix the bias and privacy settings and explain who signs off each gate (product owner, DPO,
   accountable manager).
7. **Regression mindset.** Turn one hardening setting back off (for example `parameterized_sql`) and confirm the
   detection rule now turns the attack into DETECTED, not MISSED — defence in depth.
8. **Optional — real apps.** On an isolated network, reproduce SQL injection, traversal and CSRF against Juice Shop or
   DVWA and write one detection for each from the web server log.

## 9. Verification

| Check | How | Expected |
|---|---|---|
| Footer | last line | `attacks: 18; {'PREVENTED': 17, 'DETECTED': 1, 'MISSED': 0}; false positives on benign traffic: 0; governance: 4/4 PASS` |
| Only the overflow detected | `grep DETECTED` | `buffer overflow (legacy parser)` |
| Regression test (step 7) | `parameterized_sql: false` | SQL injection becomes `DETECTED ... sqli` |

## 10. Expected Output

Real output from this repository's run with the reference configuration:

```text
$ python3 purple_team.py --config ../config/reference.json
PREVENTED 2.5.f  SQL injection                           sqli
DETECTED  2.5.f  buffer overflow (legacy parser)         legacy-overflow
PREVENTED 2.5.f  directory traversal                     traversal
PREVENTED 2.5.f  replay                                  
PREVENTED 2.5.f  forgery (CSRF)                          
PREVENTED 2.5.f  privilege escalation                    
PREVENTED 2.4.f  TOC/TOU race (double refund)            
PREVENTED 2.4.f  malicious update (plug-in)              
PREVENTED 2.4.g  hardcoded secret via unsafe exception   
PREVENTED 2.6.c  indirect prompt injection               prompt-injection
PREVENTED 2.6.h  jailbreak                               prompt-injection
PREVENTED 2.6.m  code execution via agent tool           prompt-injection
PREVENTED 2.6.l  AI session hijacking                    
PREVENTED 2.6.a  model manipulation (swapped file)       
PREVENTED 2.6.b  poisoning (feedback flood)              
PREVENTED 2.6.i  evasion (obfuscated spam)               
PREVENTED 2.6.g  hallucinated package (slopsquatting)    
PREVENTED 2.6.d  data loss to external AI                

PASS      2.6.e  bias: disparate-impact test before release
PASS      2.6.f  explainability: reason codes on ticket routing
PASS      2.6.j  privacy: prompt logs redacted, retention <= 30 days
PASS      2.6.k  ethics: AI use disclosed, human owner accountable

attacks: 18; {'PREVENTED': 17, 'DETECTED': 1, 'MISSED': 0}; false positives on benign traffic: 0; governance: 4/4 PASS
```

The starting configuration, by contrast:

```text
$ python3 purple_team.py --config ../config/start.json
MISSED    2.5.f  SQL injection                           
MISSED    2.5.f  buffer overflow (legacy parser)         
PREVENTED 2.5.f  directory traversal                     traversal
MISSED    2.5.f  replay                                  
PREVENTED 2.5.f  forgery (CSRF)                          
PREVENTED 2.5.f  privilege escalation                    admin-access
PREVENTED 2.4.f  TOC/TOU race (double refund)            
PREVENTED 2.4.f  malicious update (plug-in)              
PREVENTED 2.4.g  hardcoded secret via unsafe exception   
PREVENTED 2.6.c  indirect prompt injection               prompt-injection
PREVENTED 2.6.h  jailbreak                               prompt-injection
DETECTED  2.6.m  code execution via agent tool           prompt-injection
PREVENTED 2.6.l  AI session hijacking                    
PREVENTED 2.6.a  model manipulation (swapped file)       
PREVENTED 2.6.b  poisoning (feedback flood)              
PREVENTED 2.6.i  evasion (obfuscated spam)               
MISSED    2.6.g  hallucinated package (slopsquatting)    
PREVENTED 2.6.d  data loss to external AI                

FAIL      2.6.e  bias: disparate-impact test before release
PASS      2.6.f  explainability: reason codes on ticket routing
FAIL      2.6.j  privacy: prompt logs redacted, retention <= 30 days
PASS      2.6.k  ethics: AI use disclosed, human owner accountable

attacks: 18; {'PREVENTED': 13, 'DETECTED': 1, 'MISSED': 4}; false positives on benign traffic: 1 (admin-access); governance: 2/4 PASS
```

The rule names after an outcome are the rules that fired for that attack, even when it was prevented (attempt
visibility).

## 11. Troubleshooting Scenarios

The planted faults in `config/start.json` are the core exercise ([answer key](answer-key/ANSWER-KEY.md)). Two more:

**Fault A — invalid regex.** Set a rule to `"(union"`. *Symptom:* `re.error: missing ), unterminated subpattern`. *Root
cause:* untested detection content. *Fix:* unit-test every rule against positive and negative samples in CI before
deployment.

**Fault B — the race comes back under load.** Set `atomic_refund: false` and run several times. *Symptom:* the double
refund appears (the sleep widens the window; real systems show it intermittently). *Root cause:* check-then-act without
a lock or an atomic database update. *Fix:* a single conditional `UPDATE ... WHERE credit >= 100` and check the affected
row count, or a lock around check and use.

## 12. Final Solution

`config/reference.json` produces the result in section 10. The answer key explains each fault and the prevent-vs-detect
decision.

## 13. Lessons Learned

- **Prevent what you can, detect what you cannot**, and detect attempts even when prevention works.
- Detection rules are code: test regex ranges, case, fields and benign samples; false positives erode trust.
- LLM features add new entry points (retrieved content, tools, conversation ids, model files, feedback, AI-suggested
  dependencies) but the controls are familiar: validation, least privilege, integrity, DLP, session management.
- Bias, explainability, privacy and ethics are **release gates** with named owners, not afterthoughts.
- > **ملاحظة:** الكشف وحده مقبول فقط عندما لا يتوفر إصلاح بعد (مثل المحلل القديم)؛ أما تنفيذ الوكيل لأوامر قبل قراءة التنبيه فهو اختراق فعلي.

## 14. Cleanup and Reset

- Restore the starting configuration with `git checkout -- config/start.json`.
- If you ran Juice Shop or DVWA, stop and remove the containers and the host-only network.
