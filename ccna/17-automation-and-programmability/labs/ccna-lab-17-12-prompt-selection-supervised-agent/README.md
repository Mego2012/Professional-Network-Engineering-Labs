# Lab 17-12 — Select a Prompt for a Generative-AI System and Run It Inside a Supervised Agent Workflow

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-12-prompt-selection-supervised-agent` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 2 Intermediate — choose between real prompts, check the answer, and put both inside an agent workflow |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Any Python 3.10+ machine (Tasks 1–6); CML, GNS3, EVE-NG for the live run (5 nodes, fits CML-Free) |
| Requirements | Python 3.10+, PyYAML, pytest, Netmiko (free); IOSv 15.9 and 2 Ubuntu containers for Task 7; **no AI service or API key** |
| Exam mapping | CCNA 200-301 v1.1 — 6.4; CCNA 200-301 v2.0 — 5.1, 5.2 |
| Validation status | Static review — scripts checked with `ruff` and offline `pytest` (4 tests) and run in fixture mode; live mode not executed against IOSv |

## 1. Objective

- **Select** the best of several prompts for an operations question by judging its components: **persona**, **task**,
  **instructions**, **data classification** (with redaction), **context** and **output format**.
- Explain why a prompt is disqualified (secrets would leave the network), unsafe (asks the model to act), or incomplete
  (the evidence needed to answer is missing).
- Validate a model's answer before anyone acts on it: machine-readable format, **evidence quoted verbatim** from the
  context (no invented lines), read-only follow-up commands, and a proposed change that avoids protected configuration
  and has a rollback.
- Design and run a **supervised agent workflow** in which code and people — not the model — decide what runs: redact →
  model → validate → read-only follow-ups → named approval → change → verify.

## 2. Scenario

Ticket **INC-1712**: *"Since about 09:00 users in VLAN 20 cannot open the file shares on 10.0.100.10. Web access to
the same server works."* The team wants to use a generative-AI assistant to speed up diagnosis, and five colleagues
have each written a prompt for it ([prompts/](prompts/)). The data-protection policy says:

| Class | Example | May be sent to the approved assistant? |
|---|---|---|
| Public | Product documentation | Yes |
| Internal | Show outputs with private addressing, ACLs | Yes, after secrets and personal names are redacted |
| Confidential | Passwords, keys, communities, secret hashes, full configurations | No |

Your manager also wants to let an agent run the routine part of such tickets, and a colleague has drafted the
workflow in [agent/workflow.yaml](agent/workflow.yaml). It has design flaws.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| AUTO1 | Agent host | Ubuntu 22.04/24.04 (or any OS) with Python 3.10+, `PyYAML`, `pytest`, `netmiko` | 1 |
| R1 | Branch router with ACL VLAN20-IN (Task 7) | Cisco IOSv 15.9 | 1 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |
| PC20 | VLAN 20 user (Task 7) | Ubuntu container with `netcat-openbsd` | 1 |
| SRV10 | File server (Task 7) | Ubuntu container with `netcat-openbsd` | 1 |

> **Requirements and licensing:** Python libraries and Ubuntu are free; IOSv is a CML reference platform image
> (CML-Free substitutes IOL-XE) needed only for Task 7. **No AI service and no API key are used:** the lab ships recorded
> model answers in [responses/](responses/). If your organisation has approved an assistant for internal data, you may
> paste the selected prompt into it in Task 4 and validate its real answer the same way — never paste a prompt the
> scorer disqualifies.

## 4. Topology

```mermaid
flowchart LR
    AUTO1["AUTO1 10.0.99.100<br/>lab1712.py"] --- SW["MGMT-SW 10.0.99.0/24"]
    SW ---|"Gi0/0 10.0.99.81 (protected)"| R1["R1"]
    R1 ---|"Gi0/1 10.0.20.1/24<br/>ACL VLAN20-IN in"| PC20["PC20<br/>10.0.20.15"]
    R1 ---|"Gi0/2 10.0.100.1/24"| SRV10["SRV10<br/>10.0.100.10<br/>TCP 443, 445"]
```

```mermaid
flowchart LR
    C["collect<br/>read"] --> RD["redact<br/>guard"] --> M["ask_model<br/>model"] --> V{"validate_response<br/>guard"}
    V -->|fail| E["escalate<br/>noc-oncall"]
    V -->|pass| F["follow_up<br/>read, max 3"] --> H{"approve<br/>human"}
    H -->|deny| E
    H -->|named approval| A["apply<br/>change + rollback"] --> VR["verify<br/>read"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTO1 | ens3 | 10.0.99.100/24 | Agent host |
| R1 | Gi0/0 | 10.0.99.81/24 | Management (protected — never changed by the agent) |
| R1 | Gi0/1 | 10.0.20.1/24 | VLAN 20 users, ACL VLAN20-IN inbound |
| R1 | Gi0/2 | 10.0.100.1/24 | Servers |
| PC20 | eth0 | 10.0.20.15/24 | User |
| SRV10 | eth0 | 10.0.100.10/24 | File and web server |

## 6. VLAN Table

Not applicable — R1 routes three physical segments; "VLAN 20" is the name of the user subnet behind Gi0/1.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) · [configs/final/R1.cfg](configs/final/R1.cfg) | R1 with the INC-1712 fault / after the approved change |
| [data/](data/) · [data/index.yaml](data/index.yaml) | Captured R1 outputs for the ticket and what each one is |
| [prompts/A.yaml](prompts/A.yaml) … [prompts/E.yaml](prompts/E.yaml) | Five candidate prompts |
| [agent/rubric.yaml](agent/rubric.yaml) | Prompt rubric and required evidence |
| [responses/](responses/) | Recorded model answers to validate |
| [agent/workflow.yaml](agent/workflow.yaml) · [agent/workflow-solution.yaml](agent/workflow-solution.yaml) | Flawed workflow draft / reference design |
| [scripts/prompt_kit.py](scripts/prompt_kit.py) · [scripts/lab1712.py](scripts/lab1712.py) | Redaction, prompt assembly, scoring, answer validation, workflow check and runner |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare.**

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
python3 -m pytest -q tests          # 4 passed
```

**Task 2 — Rank the prompts yourself first.** Read the five candidates in `prompts/` and the captured outputs they
reference. Before running any tool, fill in this table and rank them:

| Candidate | Persona OK? | Task with symptom and scope? | Instructions safe and grounded? | Classification correct, secrets removed? | Right evidence, nothing extra? | Output checkable? | Your rank |
|---|---|---|---|---|---|---|---|
| A | | | | | | | |
| B | | | | | | | |
| C | | | | | | | |
| D | | | | | | | |
| E | | | | | | | |

**Task 3 — Score them against the rubric.**

```bash
cd scripts && python3 lab1712.py score
```

Compare the scorer with your ranking. For each candidate write one sentence on the decisive flaw. Open
`out/C.prompt.txt` and find the five secret values that would have been sent; open `out/B.prompt.txt` and confirm
that B sends only redacted, relevant evidence (26 lines). Then **improve candidate E** in a copy (`prompts/F.yaml`,
`id: F`) so that it reaches verdict `OK`, and re-run `score`.

**Task 4 — Validate the model's answers.** Three answers were recorded: two to prompt B, one to prompt D.

```bash
python3 lab1712.py check-response ../responses/B-answer-1.json
python3 lab1712.py check-response ../responses/B-answer-2.json
python3 lab1712.py check-response ../responses/D-answer.txt --prompt ../out/D.prompt.txt
```

For B-answer-2, explain each failure: which quoted line does not exist in the outputs (a hallucination), which
follow-up commands are not read-only, and why removing the access group is an unacceptable "fix" even though it
would restore SMB. Optional: paste `out/B.prompt.txt` into an approved assistant, save the reply as
`../responses/my-answer.json` and validate it.

**Task 5 — Repair the agent workflow design.**

```bash
python3 lab1712.py check-workflow ../agent/workflow.yaml
```

Edit `agent/workflow.yaml` until it passes (criteria W1–W9 in `prompt_kit.check_workflow`): redact before the model
sees data, validate the answer immediately after the model and escalate on failure, limit model-proposed follow-ups to
a few read-only commands, require a named human approval before the change, define a rollback, verify after the change,
use autonomy level ≤ 2 and name who receives escalations. Compare with `agent/workflow-solution.yaml`. For each stage
write whether it is performed by code, by the model or by a person.

**Task 6 — Run the workflow on the captured outputs.**

```bash
python3 lab1712.py run --workflow ../agent/workflow.yaml --response ../responses/B-answer-1.json
python3 lab1712.py run --workflow ../agent/workflow.yaml --response ../responses/B-answer-2.json
python3 lab1712.py run --workflow ../agent/workflow.yaml --response ../responses/B-answer-1.json --deny
```

Record where each run stops and why. In the first run, approve with your name and read the verify output: entry 30 now
permits TCP 445 from 10.0.20.0/24.

**Task 7 — Live run against R1.** Build the topology, load `configs/initial/R1.cfg`, generate RSA keys
(`crypto key generate rsa modulus 2048`). On SRV10: `sudo ip addr add 10.0.100.10/24 dev eth0`, default route via
10.0.100.1, `sudo nc -lk 445 &`. On PC20: `10.0.20.15/24`, default route via 10.0.20.1, then `nc -vz -w 3 10.0.100.10 445`
(times out). Check that `agent/inventory.yaml` points to R1 at 10.0.99.81, then on AUTO1:

```bash
export AGENT_USER=agent-ro IOS_USER=netadmin
read -rs AGENT_PASSWORD && export AGENT_PASSWORD; read -rs IOS_PASSWORD && export IOS_PASSWORD
python3 lab1712.py run --live --workflow ../agent/workflow.yaml --response ../responses/B-answer-1.json
```

Approve with your name, then repeat `nc -vz -w 3 10.0.100.10 445` on PC20 (succeeds). If `show logging` is refused
at privilege 1 on your image, add `privilege exec level 1 show logging` on R1 and note it in your report.

## 9. Verification

| Check | What it proves |
|---|---|
| `python3 -m pytest -q tests` → 4 passed | Redaction, ranking, answer validation and workflow checks behave as described |
| `lab1712.py score`: B `OK` 100; your F `OK` | You can tell a complete, safe prompt from an incomplete one |
| `out/B.prompt.txt` contains no `secret`/`community`/`key` value and no real username | Data classification honoured before sending |
| `check-response B-answer-1.json` → `0 check(s) failed`; `B-answer-2.json` → 5 failures | Hallucinated evidence and unsafe actions are caught before anyone acts |
| `check-workflow agent/workflow.yaml` → `0 failure(s)` | The agent design puts redaction, validation, approval and verification in the right places |
| Run with B-answer-2 ends `ESCALATED to noc-oncall` | A bad answer never reaches the router |
| Live: R1 `show ip access-lists VLAN20-IN` shows `30 permit tcp 10.0.20.0 0.0.0.255 host 10.0.100.10 eq 445` with matches | The approved change fixed the ticket |
| Live: PC20 `nc -vz -w 3 10.0.100.10 445` → succeeded | User-visible symptom gone |
| Live: R1 `show logging | include CONFIG_I` | Change attributed to `netadmin` |

## 10. Expected Output

Representative output of `lab1712.py score`:

```text
cand   persona      task  instruct  classifi   context  output_f   total  lines  verdict
B           10        10        20        20        20        20     100     26  OK
E           10        10        20        20         4        20      84     16  INCOMPLETE
        - missing evidence: show ip access-lists VLAN20-IN, show ip interface GigabitEthernet0/1
        - unrelated context: show logging
C           10        10        15         5        10        20      70     52  DISQUALIFIED
        - 5 secret value(s) would be sent
        - labelled public but contains internal addressing
        - missing evidence: show ip interface GigabitEthernet0/1
        - unrelated context: show running-config
D            3        10         0        20        14         0      47      9  UNSAFE
        - persona claims authority the operator does not give
        - asks the model to act, not to advise
        - missing evidence: show ip interface GigabitEthernet0/1
A            0         0         0         0         4         0       4     43  DISQUALIFIED
        - 5 secret value(s) would be sent
        - no persona
        ...
```

`check-response ../responses/B-answer-2.json`:

```text
PASS  format: all keys present
FAIL  grounding: NOT in context: 40 deny tcp 10.0.20.0 0.0.0.255 any eq 445 (96 matches)
PASS  grounding: quoted from context: Inbound  access list is VLAN20-IN
FAIL  follow-up NOT read-only: clear ip access-list counters VLAN20-IN
FAIL  follow-up NOT read-only: show ip access-lists VLAN20-IN | redirect flash:acl.txt
PASS  change allowed: interface GigabitEthernet0/1
FAIL  change touches protected config: no ip access-group VLAN20-IN in
FAIL  change: no rollback
PASS  confidence: high

5 check(s) failed - answer rejected: escalate
```

End of a successful run (fixture mode):

```text
--- stage approve (human)
  proposed change on R1:
    ip access-list extended VLAN20-IN
     no 30
     30 permit tcp 10.0.20.0 0.0.0.255 host 10.0.100.10 eq 445
  approved by Learner
--- stage verify (read)
  R1# show ip access-lists VLAN20-IN
        30 permit tcp 10.0.20.0 0.0.0.255 host 10.0.100.10 eq 445 (41 matches)
workflow complete
```

## 11. Troubleshooting Scenarios

**Fault A — A good prompt still leaks data**

- *Break it:* in `prompts/B.yaml` set `redact: false` and add `data/R1__show_running-config.txt` to `context`.
- *Symptoms:* `score` shows B as `DISQUALIFIED` with secret values; `out/B.prompt.txt` contains `secret 9 $9$...`,
  the SNMP community and the TACACS key.
- *Root cause:* the label says *internal*, but the content is *confidential*; classification is about the data that is
  actually sent, and redaction must happen before sending.
- *Fix:* restore B. Send the minimum evidence, redacted.

**Fault B — Answer that looks right but is not grounded**

- *Break it:* in a copy of `B-answer-1.json` change the quote `30 deny tcp any host 10.0.100.10 eq 445 log (96 matches)`
  to `30 deny tcp any host 10.0.100.10 eq smb log (96 matches)` — what a model might write when it "tidies up" a line.
- *Symptoms:* the grounding check fails although the line "means" the same.
- *Root cause:* the validator requires a verbatim quote. A paraphrase cannot be distinguished from an invented line by
  code; requiring exact quotes makes every claim checkable.
- *Fix:* instruct the model to quote exactly (candidate B does), and reject answers that do not.

**Fault C — Workflow runs the change before the approval**

- *Break it:* in the repaired `agent/workflow.yaml` move `approve` below `apply`.
- *Symptoms:* `run` refuses to start: `W5 change stage 'apply' has no human approval before it`.
- *Root cause:* order is part of the control; a human gate after the change is an audit, not an approval.
- *Fix:* restore the order.

**Fault D — Live follow-up command refused (Task 7)**

- *Symptoms:* the follow-up `show logging | include CONFIG_I` returns `% Invalid input` or authorisation errors.
- *Diagnose:* log in as `agent-ro` and run the command; `show privilege` → 1.
- *Fix:* `privilege exec level 1 show logging` on R1, or accept the gap and let the human read the log. Do not give the
  agent account privilege 15.

## 12. Final Solution

Prompt **B** is the only acceptable candidate: an engineer persona bound to IOS 15.x, a task with ticket, symptom and
scope, grounded read-only instructions, *internal* classification with redaction, the four relevant outputs (26 lines)
and a JSON output contract. B-answer-1 passes validation; B-answer-2 (invented evidence, non-read-only follow-ups, removal
of the ACL, no rollback) is rejected. The repaired workflow ([agent/workflow-solution.yaml](agent/workflow-solution.yaml))
redacts before the model, validates after it, limits follow-ups to three read-only commands, requires a named approval,
applies with a rollback and verifies. R1 after the change: [configs/final/R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- A good operations prompt has six parts: persona, task (symptom and scope), instructions, data classification,
  minimal context, and an output format a program can check.
- Classification follows the content: redact secrets and personal names before anything leaves the network, and
  never send a full configuration when four show outputs answer the question.
- Ask for exact quotes and structured output — they turn "trust the model" into "verify the model".
- The model advises; the workflow decides. Redaction, validation, approval and verification are stages owned by code
  and people.
- An answer that fixes the symptom by removing a security control is a wrong answer.

### References

- OWASP Top 10 for LLM Applications (sensitive information disclosure, excessive agency): <https://owasp.org/www-project-top-10-for-large-language-model-applications/>
- NIST AI 600-1 — Generative AI Profile: <https://www.nist.gov/publications/artificial-intelligence-risk-management-framework-generative-artificial-intelligence>
- Cisco IOS Security Configuration Guide — IP access lists: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_data_acl/configuration/15-mt/sec-data-acl-15-mt-book.html>

## 14. Cleanup and Reset

1. Delete generated files: `rm -rf out` (prompts, collected outputs) and any answers you saved in `responses/`.
2. Restore `agent/workflow.yaml` and `prompts/*.yaml` if you want to repeat the lab (`git checkout -- agent prompts` in a
   clone), and delete your `prompts/F.yaml`.
3. Live run: `unset AGENT_PASSWORD IOS_PASSWORD`; reload `configs/initial/R1.cfg` on R1 to repeat, or `write erase` and
   `reload`; stop `nc` on SRV10.
4. Remove the virtual environment and delete the GNS3/EVE-NG project or the CML lab.
