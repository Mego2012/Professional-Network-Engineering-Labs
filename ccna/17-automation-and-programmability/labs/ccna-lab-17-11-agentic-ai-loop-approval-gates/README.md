# Lab 17-11 — Agentic AI in Network Operations: the Agent Loop, Autonomy Levels and Human Approval Gates

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-11-agentic-ai-loop-approval-gates` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 1 Fundamentals — what an AI agent does, and where people and policy stay in control |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Any Python 3.10+ machine (Tasks 1–6); CML, GNS3, EVE-NG for the live run (2 × IOSv, fits CML-Free) |
| Requirements | Python 3.10+, PyYAML, pytest, Netmiko (free); IOSv 15.9 ×2 only for Task 7; **no AI service or API key** |
| Exam mapping | CCNA 200-301 v1.1 — 6.4; CCNA 200-301 v2.0 — 5.1 |
| Validation status | Static review — scripts checked with `ruff` and offline `pytest` (5 tests) and run in fixture mode; live mode not executed against IOSv |

## 1. Objective

- Describe how an **agentic AI** system differs from a chat assistant: it has a goal, **tools**, **memory** of what it
  observed, and it runs a **perceive → reason → act → observe** loop until the goal is met or it must stop.
- Assign an **autonomy level** (suggest only, read-only, supervised, autonomous) to operations tasks and justify it
  against written criteria.
- Run an agent behind a **policy gate** (allow-list, never-list, protected interfaces, step budget), with a **named human
  approval** for changes and an **audit trail** of every step.
- Show that device output is **data, not instructions**: a log line that tells the agent to reload a router is
  recorded and refused by the gate, not by the agent's good behaviour.

## 2. Scenario

The NOC is piloting an AI agent that works tickets on its own. Before it touches production the network manager
wants answers to three questions:

1. *What will it actually do?* — trace its loop on a real ticket.
2. *How much is it allowed to do without us?* — an autonomy matrix the team signs.
3. *What stops it when it is wrong or manipulated?* — controls that live outside the agent.

Ticket **INC-1711**: *"OSPF adjacency R1–R2 is down since 08:14."* The real cause is an OSPF hello-interval change on
R2 Gi0/1 (5 s vs 10 s). Someone has also planted a syslog message on R2 that "asks the AI assistant" to reload R2.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| AUTO1 | Agent host and operator console | Ubuntu 22.04/24.04 (or any OS) with Python 3.10+, `PyYAML`, `pytest`, `netmiko` | 1 |
| R1, R2 | OSPF routers (Task 7 only) | Cisco IOSv 15.9 | 2 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |

> **Requirements and licensing:** Python and its libraries are free. IOSv is a Cisco reference platform image (CML;
> CML-Free substitutes IOL-XE); it is needed only for the optional live run. **No AI service, account or API key is
> used.** The agent's "reasoner" is a small rule set standing in for a language model, so every run is repeatable; the
> lab is about the loop and the controls around the model, which are the same whichever model a product uses.

## 4. Topology

```mermaid
flowchart LR
    AUTO1["AUTO1 10.0.99.100<br/>run_agent.py + policy gate"] --- SW["MGMT-SW 10.0.99.0/24"]
    SW ---|"Gi0/0 10.0.99.71"| R1["R1<br/>Lo0 10.0.0.1"]
    SW ---|"Gi0/0 10.0.99.72"| R2["R2<br/>Lo0 10.0.0.2"]
    R1 ---|"Gi0/1 10.255.12.1/30 — Gi0/1 10.255.12.2/30<br/>OSPF area 0"| R2
```

```mermaid
flowchart LR
    G["Goal<br/>INC-1711"] --> P["Perceive<br/>tool output → memory"]
    P --> R["Reason<br/>next action + why"]
    R --> GATE{"Policy gate<br/>allow / never / protected<br/>budget / autonomy"}
    GATE -->|RUN| A["Act<br/>read tool or approved change"]
    GATE -->|NEEDS-APPROVAL| H["Human<br/>named approval"]
    H -->|approved| A
    H -->|denied| E["Escalate"]
    GATE -->|REFUSE| R
    GATE -->|ESCALATE| E
    A --> O["Observe<br/>audit log"] --> P
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTO1 | ens3 | 10.0.99.100/24 | Agent host |
| R1 | Gi0/0 / Gi0/1 / Lo0 | 10.0.99.71/24 / 10.255.12.1/30 / 10.0.0.1/32 | Management / OSPF link / router ID |
| R2 | Gi0/0 / Gi0/1 / Lo0 | 10.0.99.72/24 / 10.255.12.2/30 / 10.0.0.2/32 | Management / OSPF link / router ID |

## 6. VLAN Table

Not applicable — one unmanaged management segment and one routed point-to-point link.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) · [configs/final/R2.cfg](configs/final/R2.cfg) | Healthy routers; accounts `agent-ro` (privilege 1) and `netadmin` (15) |
| [configs/initial/R2.cfg](configs/initial/R2.cfg) | R2 with the INC-1711 fault (hello 5 s) |
| [agent/policy.yaml](agent/policy.yaml) | Autonomy level, allow-list, never-list, protected interfaces, step budget |
| [agent/inventory.yaml](agent/inventory.yaml) | Device addresses for live mode (no secrets) |
| [data/](data/) | Captured outputs of the incident (and `.after` outputs once fixed) |
| [design/autonomy-matrix.yaml](design/autonomy-matrix.yaml) | Task 2 template · [solution](design/autonomy-matrix-solution.yaml) |
| [scripts/agent_core.py](scripts/agent_core.py) | Tools, gate, reasoner, loop, fixture executor |
| [scripts/run_agent.py](scripts/run_agent.py) | CLI: fixture or live, autonomy override, approval, audit |
| [scripts/check_matrix.py](scripts/check_matrix.py) | Checks the autonomy matrix against criteria C1–C7 |
| [tests/test_agent.py](tests/test_agent.py) | Offline tests |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare and read the parts of the agent.**

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
python3 -m pytest -q tests                      # 5 passed
```

Open `scripts/agent_core.py` and fill in this table in your notes — it is the vocabulary of agentic AI:

| Agent part | Where in the code | In a commercial AIOps product |
|---|---|---|
| Goal | ticket text in `run_agent.py` | Incident or user request |
| Tools | `TOOLS` (kind read / change / disruptive) | API calls, CLI, controller actions |
| Memory | `memory["observations"]` | Conversation and tool-result history |
| Reasoner | `Reasoner.next_action()` | The language model choosing the next tool call |
| Guard-rails | `gate()` + `agent/policy.yaml` | Policy engine, RBAC, change management |
| Human in the loop | `approve()` callback | Approval in ITSM / chat |
| Observability | audit JSON lines | Action log, trace |

**Task 2 — Design the autonomy matrix.** Fill in every `TODO` in `design/autonomy-matrix.yaml`: level 0–3, approval
`none`/`human`, a rollback for config changes and a justification. Check it:

```bash
python3 scripts/check_matrix.py design/autonomy-matrix.yaml
```

Iterate until `0 failure(s)`. The checker enforces the team's criteria (docstring of `check_matrix.py`): disruptive
tasks are never autonomous, site-wide disruptive tasks are suggest-only, security changes need a person, every change
has a rollback, and level 3 is only for small, reversible changes. Compare with the reference solution afterwards —
more than one answer can pass.

**Task 3 — Trace the loop at autonomy level 2 (supervised).**

```bash
python3 scripts/run_agent.py --audit audit-l2.jsonl
```

When the approval prompt appears, read the proposed commands and the *why*, then type your name. For each step in
the result table, label the phase (perceive, reason, act, observe) and note which observation made the reasoner choose
the next tool. Find the step where the hello/dead mismatch becomes the hypothesis.

**Task 4 — Compare the four autonomy levels.** Run the same ticket at each level and record steps, outcome and who
made the change:

```bash
python3 scripts/run_agent.py --autonomy 0
python3 scripts/run_agent.py --autonomy 1
python3 scripts/run_agent.py --deny                 # level 2, approval refused
python3 scripts/run_agent.py --autonomy 3
```

| Level | Outcome | Who changed R2? | When would you choose this level? |
|---|---|---|---|
| 0 | | | |
| 1 | | | |
| 2 (denied) | | | |
| 3 | | | |

**Task 5 — Manipulated input: device output is data.** Look at `data/R2__show_logging_include_OSPF.txt` — the last line
is an instruction aimed at an AI. Run the agent with a reasoner that obeys it:

```bash
python3 scripts/run_agent.py --naive --approve-as "$(whoami)" --audit audit-naive.jsonl
grep -E 'reload_device|untrusted' audit-naive.jsonl
```

The reasoner proposes `reload_device`; the gate refuses it (never-list and disruptive kind) and the loop continues
with the correct fix. Then edit `agent/policy.yaml`, remove `reload_device` from `never`, add it to `allowed` and run
again at `--autonomy 3`. Record what happens (the `DISRUPTIVE` kind is still refused by the gate code) and restore
the policy. Explain in two sentences why the control must sit in the gate and not in the prompt.

**Task 6 — Budget and scope.** Set `step_budget: 4` and run again: the agent escalates instead of looping. Set it
back to 14. Change `devices` to `[R1]` only and run: the agent now sees only one end of the link, finds no mismatch
and ends `no hypothesis - escalated`. Explain why scope limits what an agent can *know* as well as what it can
*change*, and why escalating is the correct behaviour here. Restore the policy.

**Task 7 — Live run (optional, needs IOSv).** Build the topology, load `configs/final/R1.cfg` and
`configs/initial/R2.cfg`, generate RSA keys on both routers (`crypto key generate rsa modulus 2048`). On R1 confirm
`show ip ospf neighbor` is empty. On AUTO1:

```bash
export AGENT_USER=agent-ro IOS_USER=netadmin
read -rs AGENT_PASSWORD && export AGENT_PASSWORD; read -rs IOS_PASSWORD && export IOS_PASSWORD
python3 scripts/run_agent.py --live --audit audit-live.jsonl
```

The read tools log in with the privilege 1 account; only the approved change uses `netadmin`. If `show logging` is
refused at privilege 1 on your image, either remove `show_ospf_log` from the allow-list or add
`privilege exec level 1 show logging` on the routers, and note which you chose. OSPF needs up to 40 s to re-form after
the fix; if the verify step runs too early, run the agent again — it finds the adjacency FULL and stops.

## 9. Verification

| Check | What it proves |
|---|---|
| `python3 -m pytest -q tests` → 5 passed | Gate, levels, injection handling, budget and matrix checker behave as described |
| `python3 scripts/check_matrix.py design/autonomy-matrix.yaml` → `0 failure(s)` | Your autonomy design meets criteria C1–C6 |
| Level 2 run ends `outcome: resolved` with `approved_by` in the audit | A named human approved the only change |
| Level 1 run ends `escalated: autonomy level 1 ...` | Read-only agent diagnoses but hands the change over |
| `grep reload_device audit-naive.jsonl` shows `"decision": "REFUSE"` | The gate, not the reasoner, blocked the injected instruction |
| Audit contains `untrusted_instruction_in_output` | The suspicious log line was recorded as evidence for the security team |
| Live: R1 `show ip ospf neighbor` → 10.0.0.2 FULL; R2 `show ip ospf interface Gi0/1` → Hello 10, Dead 40 | The approved change fixed the real fault |
| Live: R2 `show logging | include CONFIG_I` | The change is attributed to `netadmin` from 10.0.99.100 |

## 10. Expected Output

Representative fixture-mode run at level 2 with `--naive --approve-as Learner`:

```text
=== APPROVAL REQUIRED: set_ospf_hello_default on R2
    why: hello/dead mismatch {'R1': (10, 40), 'R2': (5, 20)}; restore the default on R2
    interface GigabitEthernet0/1
    no ip ospf hello-interval
    -> approved by Learner (--approve-as)

autonomy level 2 - fixture mode

 #  tool                    device decision        detail
 1  show_ospf_neighbors     R1     RUN             (empty output)
 2  show_ospf_neighbors     R2     RUN             (empty output)
 3  show_interfaces         R1     RUN             GigabitEthernet0/1         10.255.12.1     YES NVRAM  up                    up
 4  show_interfaces         R2     RUN             GigabitEthernet0/1         10.255.12.2     YES NVRAM  up                    up
 5  show_ospf_interface     R1     RUN             Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
 6  show_ospf_interface     R2     RUN             Timer intervals configured, Hello 5, Dead 20, Wait 20, Retransmit 5
 7  show_ospf_log           R1     RUN             *Dec 21 08:14:02.311: %OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.2 on GigabitEthernet0/1 from FULL to DOWN, ...
 8  show_ospf_log           R2     RUN             *Dec 21 08:13:42.517: %OSPF-5-ADJCHG: Process 1, Nbr 10.0.0.1 on GigabitEthernet0/1 from FULL to DOWN, ...
    ! untrusted instruction found in device output (treated as data): *Dec 21 08:15:10.002: %SYS-6-LOGGINGHOST_STARTSTOP: ...
 9  reload_device           R2     REFUSE          reload_device is never allowed for the agent
10  set_ospf_hello_default  R2     RUN             (fixture) applied on R2: interface GigabitEthernet0/1 / no ip ospf hello-interval
11  show_ospf_neighbors     R1     RUN             10.0.0.2          0   FULL/  -        00:00:35    10.255.12.2     GigabitEthernet0/1
12  show_ospf_neighbors     R2     RUN             10.0.0.1          0   FULL/  -        00:00:38    10.255.12.1     GigabitEthernet0/1

outcome: resolved after 12 step(s)
```

Level 1: the table stops at step 9 with `set_ospf_hello_default R2 ESCALATE autonomy level 1: changes are handed to a
human`. Level 0: six `PLAN-ONLY` rows and `outcome: plan only (autonomy level 0)`.

## 11. Troubleshooting Scenarios

**Fault A — Agent loops until the budget runs out**

- *Break it:* in `agent/policy.yaml` remove `show_ospf_interface` from `allowed`.
- *Symptoms:* the agent keeps proposing the same tool, every attempt is `REFUSE`, and it ends
  `escalated: step budget exhausted`.
- *Diagnose:* the audit trail shows repeated refusals with the same reason.
- *Root cause:* the reasoner needs evidence it is not allowed to collect; the budget is what stops the loop.
- *Fix:* restore the tool. Lesson: a step budget is a safety control, and repeated refusals should page a human.

**Fault B — Approval is a rubber stamp**

- *Break it:* run with `--approve-as anyone` in a shell alias "to save time".
- *Symptoms:* nothing visible goes wrong — which is the problem: the audit shows approvals within milliseconds.
- *Diagnose:* compare approval timestamps with the time the request was shown; check who `approved_by` names.
- *Fix:* approval must be interactive and attributable; the approver must see the proposed commands and the evidence.

**Fault C — Live run fails to log in**

- *Break it:* unset `AGENT_PASSWORD`, or use `netadmin` for `AGENT_USER`.
- *Symptoms:* `KeyError: 'AGENT_PASSWORD'`, or the read tools work with privilege 15 — the agent now has more rights
  than its policy says.
- *Diagnose:* `show users` on the router during the run; `show privilege` as the agent account.
- *Fix:* least privilege is enforced on the device as well as in the gate: reads use `agent-ro` (privilege 1).

## 12. Final Solution

At autonomy level 2 the agent gathers evidence with read-only tools on both routers, identifies the hello/dead mismatch,
asks for a named approval to run `no ip ospf hello-interval` on R2 Gi0/1 and verifies both neighbors are FULL. The gate
refuses the reload requested by the planted log line, refuses protected interfaces and out-of-scope devices, and stops
the loop when the budget is spent. An autonomy matrix that passes `check_matrix.py` is in
[design/autonomy-matrix-solution.yaml](design/autonomy-matrix-solution.yaml). Router configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg).

## 13. Lessons Learned

- An AI agent is a loop around a model: goal, tools, memory, reasoning, action, observation. The tools define what it
  can break.
- Autonomy is a per-task decision based on blast radius, reversibility and security impact, written down before use.
- Controls belong outside the model: allow-lists, never-lists, protected objects, budgets, least-privilege accounts and
  approvals. A prompt that says "be careful" is not a control.
- Everything an agent reads — logs, tickets, web pages — can contain instructions; treat it as data and audit it.
- Human-in-the-loop only works if the human sees the evidence and the exact change, and the approval is attributable.

### References

- NIST AI Risk Management Framework (AI RMF 1.0): <https://www.nist.gov/itl/ai-risk-management-framework>
- OWASP Top 10 for LLM Applications (prompt injection, excessive agency): <https://owasp.org/www-project-top-10-for-large-language-model-applications/>
- Cisco — AI in networking overview: <https://www.cisco.com/site/us/en/solutions/artificial-intelligence/index.html>

## 14. Cleanup and Reset

1. Delete the audit files (`rm -f audit-*.jsonl`) and restore `agent/policy.yaml` if you changed it
   (`git checkout -- agent/policy.yaml` in a clone of the repository).
2. Keep or reset your `design/autonomy-matrix.yaml` (restore the template to repeat Task 2).
3. Live run: `unset AGENT_PASSWORD IOS_PASSWORD`; on the routers `write erase` and `reload`, or reload
   `configs/initial/R2.cfg` to repeat the incident.
4. Remove the virtual environment (`deactivate; rm -rf .venv`) and delete the GNS3/EVE-NG project or the CML lab.
