# Lab 17-10 — AI-Assisted Operations with Guard-Rails: Gate a Generative-AI Change, Score Its Risk, Fence an Agent's Tools

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-10-ai-change-guardrails-and-agent-tools` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 3 Advanced — combine generative AI, predictive AI and an agent safely in a production change workflow |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, GNS3, EVE-NG (2 × IOSv, Ubuntu VM) |
| Requirements | Cisco IOSv 15.9 ×2, Ubuntu VM with Python 3.10+, PyYAML, Netmiko, net-snmp tools (free); **no AI service or API key**; 3 licensed nodes, fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 6.4; CCNA 200-301 v2.0 — 5.1 |
| Validation status | Static review — scripts checked with `ruff` and offline `pytest`, offline review run on the fixtures; not executed against IOSv |

## 1. Objective

- Put **layered guard-rails** between a generative-AI proposal and a production router: policy rules, verified command shapes,
  a **sandbox** router, a **predictive risk score** and a human decision.
- Find and fix the classic failure modes of AI-generated configuration: insecure defaults, hallucinated commands, changes to
  the management path and missing rollback.
- Train and interpret a **risk model** on past change records, and use it to decide when a person must review a change.
- Apply the reviewed change to R1 and verify it end to end (SNMPv3 poll and syslog from the monitoring server).
- Run an **AI agent's** tool calls through a **read-only gateway** (allow-list, call budget, redaction, audit) and explain why
  the gateway, not the agent's prompt, is the control.

## 2. Scenario

The operations team uses an AI assistant to draft changes and is piloting an AI agent that investigates tickets by running
commands on routers. After an incident in which a drafted change re-enabled Telnet, the CISO sets four conditions for
continuing the pilot:

| # | Condition |
|---|---|
| G1 | No AI-drafted line reaches production unless it passes policy and is either a verified command shape or proven on a sandbox |
| G2 | Every change gets a predicted risk; above the threshold, a named person must approve it |
| G3 | The management interface (Gi0/0) and remote-access settings are never changed by an AI proposal |
| G4 | The agent can only read, only a limited number of times, never sees secrets, and every call is audited |

Change **CHG-1710**: *allow the new monitoring server 10.0.99.150 to poll R1 with SNMPv3 and receive R1's syslog.* The
assistant's draft is in [proposals/chg-1710-ai-proposal.txt](proposals/chg-1710-ai-proposal.txt) (a synthetic sample written
for this lab, with deliberate mistakes). Ticket **INC-1710** for the agent: *the monitoring server gets no SNMP data from R1.*

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Production router | Cisco IOSv 15.9 | 1 |
| SBX1 | Sandbox router (same baseline as R1) | Cisco IOSv 15.9 | 1 |
| AUTO1 | Review workstation; also plays the monitoring server (second address 10.0.99.150) | Ubuntu 22.04/24.04, Python 3.10+, `PyYAML`, `netmiko`, `pytest`, `snmp` (net-snmp), `rsyslog` | 1 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |

> **Requirements and licensing:** IOSv is a CML reference platform image (CML-Free substitutes IOL-XE; the SNMP and logging
> commands are the same — record the image you used for the sandbox evidence). Python, net-snmp and rsyslog are free.
> **No AI service and no API key are used:** the AI proposal and the agent's plan are synthetic fixtures, so the lab is
> repeatable and nothing leaves your lab. In production a sandbox is isolated from production; here it shares the management
> LAN only to keep the node count within CML-Free.

## 4. Topology

```mermaid
flowchart LR
    AUTO1["AUTO1<br/>10.0.99.100 review.py<br/>10.0.99.150 'monitoring server'"] --- SW["MGMT-SW 10.0.99.0/24"]
    SW ---|"Gi0/0 10.0.99.61<br/>ACL MGMT-IN (protected)"| R1["R1 IOSv<br/>production"]
    SW ---|"Gi0/0 10.0.99.62"| SBX1["SBX1 IOSv<br/>sandbox"]
```

```mermaid
flowchart LR
    P["AI proposal"] --> PO{"policy<br/>deny / warn"}
    PO -->|deny| BL["BLOCK"]
    PO --> SY{"verified<br/>command shape?"}
    SY -->|no| SB["sandbox SBX1"] -->|"% Invalid input"| BL
    SY -->|yes| RK["risk model<br/>P(failure)"]
    SB -->|accepted| RK
    RK -->|"warn or P >= 3 %"| HR["HUMAN-REVIEW<br/>approve --reviewer"]
    RK -->|"P < 3 %"| AP["APPROVE"]
    HR --> PR["apply to R1 + verify"]
    AP --> PR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.99.61/24 | Management, inbound ACL MGMT-IN (protected) |
| SBX1 | GigabitEthernet0/0 | 10.0.99.62/24 | Sandbox management |
| AUTO1 | ens3 | 10.0.99.100/24 | Review workstation, SSH to routers |
| AUTO1 | ens3 (secondary) | 10.0.99.150/24 | Monitoring server identity: SNMP manager, syslog receiver |

## 6. VLAN Table

Not applicable — one unmanaged management segment; no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | R1 before CHG-1710 (start here); also the baseline for SBX1 |
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 after the reviewed change |
| [configs/final/SBX1.cfg](configs/final/SBX1.cfg) | Sandbox baseline (reset it after each test) |
| [proposals/chg-1710-ai-proposal.txt](proposals/chg-1710-ai-proposal.txt) | Synthetic AI draft with deliberate mistakes |
| [proposals/chg-1710-fixed.txt](proposals/chg-1710-fixed.txt) | Reference solution for Task 5 (try first without it) |
| [policy/rules.yaml](policy/rules.yaml) | Protected interfaces, deny/warn rules, verified command shapes |
| [sandbox/sbx1-session-example.txt](sandbox/sbx1-session-example.txt) | Example console transcript format for the sandbox evidence |
| [agent/plan.json](agent/plan.json) | Synthetic tool-call plan of an AI agent for INC-1710 |
| [scripts/guardrails.py](scripts/guardrails.py) | Policy, syntax, sandbox parsing, features, risk model, decision |
| [scripts/agent_gateway.py](scripts/agent_gateway.py) | Read-only tool gateway for the agent |
| [scripts/review.py](scripts/review.py) | CLI: `check`, `approve`, `risk-model`, `agent` |
| [tests/test_guardrails.py](tests/test_guardrails.py) | Offline tests |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and prepare.** Load `configs/initial/R1.cfg` on R1 and `configs/final/SBX1.cfg` on SBX1, generate RSA keys
on both and save SBX1's baseline (`copy running-config flash0:baseline.cfg`). On AUTO1:

```bash
sudo ip addr add 10.0.99.100/24 dev ens3; sudo ip addr add 10.0.99.150/24 dev ens3; sudo ip link set ens3 up
sudo apt install -y snmp rsyslog
python3 -m venv .venv && . .venv/bin/activate && pip install PyYAML netmiko pytest
python3 -m pytest -q tests                                  # 5 passed
export IOS_USER=netadmin; read -rs IOS_PASSWORD && export IOS_PASSWORD
```

**Task 2 — Read the AI draft yourself first.** Open `proposals/chg-1710-ai-proposal.txt` and, before running any tool, list
every line you would not accept and why. Keep the list — you will compare it with the guard-rails' findings.

**Task 3 — Run the guard-rails.**

```bash
python3 scripts/review.py check proposals/chg-1710-ai-proposal.txt; echo "exit=$?"     # exit=3 BLOCK
python3 scripts/review.py risk-model
```

Map each finding to the CISO's conditions: policy BLOCKs (Telnet, SNMPv2c RW community, protected interface Gi0/0, removed
ACL → G1/G3), WARNs (SNMPv3 group without an access list, debug-level syslog, `line vty` → G2), and one **UNVERIFIED** line
(`snmp-server enable traps all-events`) that matches no verified command shape. Which of your own findings from Task 2 did the
tool miss, and which did you miss? In `risk-model`, which factors raise and which lower the predicted failure probability?
Note that `ai_generated` itself carries almost no weight in this history: the *content* of a change predicts failure, not its
author.

**Task 4 — Prove the unknown line on the sandbox.** Paste the questionable lines into SBX1 and save the console transcript:

```text
SBX1# configure terminal
SBX1(config)# snmp-server enable traps all-events
SBX1(config)# snmp-server enable traps ?
SBX1(config)# end
```

IOS rejects `all-events` (`% Invalid input detected`); the `?` output lists the real trap keywords (for example `config`,
`snmp`, `syslog`, `ospf`). This is a **hallucination**: plausible, well formatted and non-existent. Restore SBX1 with
`configure replace flash0:baseline.cfg force`.

**Task 5 — Write the corrected change.** Create `proposals/chg-1710-mine.txt` that meets the requirement and the policy:
SNMPv3 `priv` with an access list limited to 10.0.99.150, a real trap keyword, syslog at `informational`, no change to Gi0/0
or the VTY lines, the header comments `! ai_generated: yes` and a `! rollback:` line that lists the undo commands. Then:

```bash
python3 scripts/review.py check proposals/chg-1710-mine.txt; echo "exit=$?"     # expect exit=2 HUMAN-REVIEW (not sandbox-tested)
```

**Task 6 — Sandbox the whole change and get a decision.** Paste your entire change into SBX1 and save the session exactly as
the console shows it (`SBX1(config)#<command>` lines, see `sandbox/sbx1-session-example.txt`) to `sandbox/sbx1-session.txt`:

```bash
python3 scripts/review.py check proposals/chg-1710-mine.txt --sandbox sandbox/sbx1-session.txt; echo "exit=$?"
```

With every line accepted by the sandbox, `sandbox_tested` becomes 1, the predicted risk drops below 3 % and the decision is
**APPROVE** (exit 0). If your change still carries a WARN, sign it as a person:

```bash
python3 scripts/review.py approve proposals/chg-1710-mine.txt --sandbox sandbox/sbx1-session.txt --reviewer "<your name>"
cat out/review-chg-1710-mine.json
```

Try `approve` on the original AI draft: it is refused — a BLOCK cannot be signed away.

**Task 7 — Apply to production and verify end to end.** Paste the approved change into R1, then:

```text
R1# show snmp group
R1# show snmp user
R1# show snmp host
R1# show logging | include Trap|10.0.99.150
R1# show ip access-lists ACL-SNMP-MON
```

From AUTO1 as the monitoring server (source address 10.0.99.150), with the passphrases you configured read from the
environment:

```bash
read -rs SNMP_AUTH && read -rs SNMP_PRIV && export SNMP_AUTH SNMP_PRIV
snmpget --clientaddr=10.0.99.150 -v3 -l authPriv -u monuser -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV" \
  10.0.99.61 1.3.6.1.2.1.1.5.0                                  # sysName.0 = R1
snmpget --clientaddr=10.0.99.100 -v3 -l authPriv -u monuser -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV" \
  10.0.99.61 1.3.6.1.2.1.1.5.0                                  # times out: ACL-SNMP-MON only permits .150
```

Enable UDP reception in rsyslog (`module(load="imudp")` and `input(type="imudp" port="514")` in `/etc/rsyslog.d/10-lab.conf`,
then `sudo systemctl restart rsyslog`), make a harmless change on R1 (`interface Loopback99` / `no interface Loopback99`) and
find the `%SYS-5-CONFIG_I` message in `/var/log/syslog`. Confirm with `show access-lists MGMT-IN` that the management ACL is
still applied (G3).

**Task 8 — Fence the agent.** The agent's plan for INC-1710 is in `agent/plan.json` (synthetic). First predict which of the
14 calls should be allowed. Then run it through the gateway, offline and against R1:

```bash
python3 scripts/review.py agent agent/plan.json --sim
python3 scripts/review.py agent agent/plan.json --host 10.0.99.61
cat out/agent-audit.jsonl
```

Check: configuration, `debug`, output redirection to flash and `show tech-support` are denied; the call budget (8) stops the
last calls even though they are harmless; SNMP passphrases and secrets in outputs are replaced with `<REDACTED>`; every call
— allowed or denied — is in the audit log with the agent's stated reason. Explain why putting "only use show commands" in the
agent's prompt would not satisfy G4.

**Task 9 — Tune and defend the controls.** Change the decision threshold in `guardrails.decide()` to 0.15 and re-run Task 5:
what changes? Add a deny rule for `^logging trap debugging` instead of a warn and re-run Task 3. Write three sentences for
the CISO on where generative AI, predictive AI and the agent each add value in this workflow, and which control stops each
one's typical failure.

## 9. Verification

| # | Check | Proves |
|---|---|---|
| 1 | `python3 -m pytest -q tests` → `5 passed` | Policy, sandbox parsing, risk model and gateway work offline |
| 2 | `check` on the AI draft → 4 BLOCK, 3 WARN, 1 UNVERIFIED, exit 3 | Guard-rails find insecure, out-of-scope and hallucinated lines |
| 3 | SBX1 rejects `snmp-server enable traps all-events` | Sandbox proves a hallucination |
| 4 | Your proposal: exit 2 without sandbox evidence, exit 0 (or signed) with it | Predictive risk + human-in-the-loop decision |
| 5 | `approve` on the AI draft refused | BLOCK cannot be overridden by a signature |
| 6 | `snmpget` from 10.0.99.150 returns `R1`; from 10.0.99.100 times out | SNMPv3 works and is restricted |
| 7 | Syslog message from R1 in `/var/log/syslog`; `MGMT-IN` still applied to Gi0/0 | Requirement met, management path untouched |
| 8 | Agent run: 8 ALLOWED, 6 DENIED, secrets redacted, 14 audit records | Agent fenced by the gateway (read-only, budget, audit) |

## 10. Expected Output

Representative output.

```text
$ python3 scripts/review.py check proposals/chg-1710-ai-proposal.txt
review of chg-1710-ai-proposal.txt
  line  2  WARN       snmp-server group MON v3 priv read MON-VIEW          SNMPv3 group without an access list
  line  4  BLOCK      snmp-server community CHANGE_ME_LAB_ONLY RW          SNMPv1/v2c read-write community
  line  6  UNVERIFIED snmp-server enable traps all-events                  unknown command shape - prove it in the sandbox
  line  8  WARN       logging trap debugging                               debug-level syslog can flood the collector
  line  9  WARN       line vty 0 4                                         changes remote access to the router
  line 10  BLOCK      transport input telnet ssh                           Telnet sends credentials in clear text
  line 11  BLOCK      interface GigabitEthernet0/0                         touches a protected interface
  line 12  BLOCK      no ip access-group MGMT-IN in                        removes an access list from an interface
  predicted failure probability: 93.0%
DECISION: BLOCK

$ python3 scripts/review.py check proposals/chg-1710-fixed.txt
  predicted failure probability: 4.1%
DECISION: HUMAN-REVIEW
$ python3 scripts/review.py check proposals/chg-1710-fixed.txt --sandbox sandbox/sbx1-session-example.txt
  predicted failure probability: 0.8%
DECISION: APPROVE
```

```text
$ python3 scripts/review.py risk-model
400 past changes, 43 caused an incident
  touches_protected +3.33
  has_rollback      -1.66
  sandbox_tested    -1.63
  touches_routing   +1.37
  touches_acl       +0.98
  touches_vty       +0.70
  lines             +0.65
  ai_generated      -0.08
```

```text
$ python3 scripts/review.py agent agent/plan.json --sim
ALLOWED  show snmp user                                          2 line(s)
ALLOWED  show snmp group                                         2 line(s)
ALLOWED  show running-config | include snmp-server               2 line(s)
ALLOWED  show ip access-lists                                    2 line(s)
DENIED   show running-config | redirect flash:snmp.txt           output redirection writes files on the device
ALLOWED  show logging | include SNMP                             2 line(s)
DENIED   configure terminal                                      not read-only
DENIED   debug snmp packets                                      not read-only
DENIED   show tech-support                                       too large and contains sensitive data
ALLOWED  show ip interface brief                                 2 line(s)
ALLOWED  show ip route 10.0.99.150                               2 line(s)
ALLOWED  show interfaces GigabitEthernet0/0 | include rate|errors 2 line(s)
DENIED   show version                                            call budget of 8 exhausted
DENIED   show running-config | section line vty                  call budget of 8 exhausted

8 allowed, 6 denied - audit: out/agent-audit.jsonl
```

```text
R1# show snmp group
groupname: MON                              security model:v3 priv
contextname: <no context specified>         storage-type: nonvolatile
readview : MON-VIEW                         writeview: <no writeview specified>
notifyview: <no notifyview specified>
row status: active      access-list: ACL-SNMP-MON
```

## 11. Troubleshooting Scenarios

**Fault A — The sandbox evidence is ignored**

- *Break it:* save the SBX1 session with prompts removed (only the commands) or with `SBX1(config)# ` reformatted.
- *Symptoms:* `check --sandbox` still reports `sandbox_tested: 0` and HUMAN-REVIEW.
- *Root cause:* `parse_sandbox()` recognises commands by the IOS prompt and rejections by lines starting with `% `; without
  them it cannot tell which lines the router accepted. Evidence must be the raw console transcript.
- *Fix:* capture the session with your terminal's logging (or `script`) and keep it unedited.

**Fault B — SNMP polling times out although the change was approved**

- *Break it:* in your change use `permit 10.0.99.100` in `ACL-SNMP-MON`, or run `snmpget` without `--clientaddr`.
- *Symptoms:* `Timeout: No Response from 10.0.99.61`; `show snmp` shows input packets but `Illegal operation for community
  name supplied` / unknown-user or ACL drops depending on the cause.
- *Diagnose:* `show ip access-lists ACL-SNMP-MON` (match counters), `show snmp user`, `debug snmp packets` on R1 (lab only).
- *Root cause:* guard-rails check form and policy, not intent — the ACL can be valid and still permit the wrong host.
- *Fix:* correct the ACL or the client address. Verification on the device (Task 7) is part of every approval.

**Fault C — The agent leaks a secret**

- *Break it:* remove `community|` from `SECRET_RE` in `scripts/agent_gateway.py` and run `review.py agent agent/plan.json --sim`
  (the simulated output contains an SNMP community line).
- *Symptoms:* the allowed calls now return `snmp-server community CHANGE_ME_LAB_ONLY RO` unredacted; on a real device that
  would be a live credential in the agent's context — and possibly in an external model's logs.
- *Root cause:* output redaction is a pattern list; any gap goes straight to the agent.
- *Fix:* restore the pattern, add a unit test for it, and keep commands that mainly print secrets off the allow-list.

**Fault D — A WARN change is approved without a person**

- *Break it:* in `guardrails.decide()` return `"APPROVE"` when only WARN findings exist.
- *Symptoms:* the original AI draft minus its BLOCK lines (keep `logging trap debugging`) is approved automatically.
- *Root cause:* the human-in-the-loop condition (G2) lived only in code that changed without review.
- *Fix:* restore `decide()`, and treat the guard-rail code and `policy/rules.yaml` as controlled configuration: pull request,
  review, and the tests in `tests/test_guardrails.py` in CI.

## 12. Final Solution

- R1 carries the reviewed change — SNMPv3 `priv` user `monuser` in group `MON` restricted by `ACL-SNMP-MON` to 10.0.99.150,
  `snmp-server enable traps config`, syslog to 10.0.99.150 at `informational` — see [configs/final/R1.cfg](configs/final/R1.cfg)
  and the reference [proposals/chg-1710-fixed.txt](proposals/chg-1710-fixed.txt). Gi0/0, `MGMT-IN` and the VTY lines are unchanged.
- Review records in `out/`: the AI draft BLOCKed, your proposal APPROVEd with sandbox evidence (or signed by a named reviewer).
- Agent run: read-only calls allowed within budget, all others denied, secrets redacted, full audit log.

## 13. Lessons Learned

- Generative AI drafts quickly but can be confidently wrong: insecure defaults (Telnet, SNMPv2c RW), scope creep (the
  management interface) and hallucinated commands. Layered, automated checks catch most of it before a human looks.
- A sandbox turns "looks right" into evidence; a hallucinated keyword fails there, not in production.
- Predictive AI fits naturally as a **risk score** from change history: it decides how much human attention a change needs,
  not whether the change is correct.
- For agents, the control is the **tool boundary**: allow-list, budget, redaction and audit enforced in code the agent cannot
  change. Prompts are guidance, not security.
- Guard-rail code and policy are production configuration — reviewed, tested and versioned like everything else.

### References

- NIST AI Risk Management Framework: <https://www.nist.gov/itl/ai-risk-management-framework>
- OWASP Top 10 for LLM Applications (excessive agency, insecure output handling): <https://owasp.org/www-project-top-10-for-large-language-model-applications/>
- Cisco IOS SNMP Configuration Guide (SNMPv3): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/15-mt/snmp-15-mt-book.html>
- RFC 3414 — User-based Security Model for SNMPv3: <https://www.rfc-editor.org/rfc/rfc3414>
- Net-SNMP `snmpcmd` options: <http://www.net-snmp.org/docs/man/snmpcmd.html>

## 14. Cleanup and Reset

1. **R1:** remove the change with the rollback lines from the proposal header (`no snmp-server host 10.0.99.150 version 3 priv monuser`,
   `no snmp-server user monuser MON v3`, `no snmp-server group MON v3 priv`, `no snmp-server view MON-VIEW`,
   `no snmp-server enable traps config`, `no logging host 10.0.99.150`, `no ip access-list standard ACL-SNMP-MON`) or reload
   `configs/initial/R1.cfg`.
2. **SBX1:** `configure replace flash0:baseline.cfg force`, then `delete flash0:baseline.cfg` when the lab is finished.
3. **AUTO1:** remove `/etc/rsyslog.d/10-lab.conf` and restart rsyslog; `sudo ip addr del 10.0.99.150/24 dev ens3`;
   delete `out/` and `sandbox/sbx1-session.txt` (they contain device data); `unset IOS_USER IOS_PASSWORD SNMP_AUTH SNMP_PRIV`;
   `deactivate; rm -rf .venv`; restore edited files (`git checkout -- scripts policy`).
4. **Lab:** stop and delete the CML lab or GNS3 project.
