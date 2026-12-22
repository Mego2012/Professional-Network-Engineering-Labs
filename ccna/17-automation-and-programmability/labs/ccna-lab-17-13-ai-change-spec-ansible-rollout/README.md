# Lab 17-13 — From a Generative-AI Prompt to a Validated Ansible Rollout with Canary, Verification and Rollback

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-13-ai-change-spec-ansible-rollout` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 3 Advanced — design the whole chain from prompt to production-style rollout and rehearse its failure paths |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | CML, GNS3, EVE-NG (6 nodes, 4 of them licensed — fits CML-Free); Tasks 1–4 on any Python 3.10+ machine |
| Requirements | IOSv 15.9 ×3, Ubuntu VM with `ansible-core` + `cisco.ios` + `ansible.netcommon`, Ubuntu container; **no AI service or API key** |
| Exam mapping | CCNA 200-301 v1.1 — 6.4, 6.6; CCNA 200-301 v2.0 — 5.2, 5.5 |
| Validation status | Static review — `spec_tool.py` checked with `ruff` and offline `pytest` (5 tests); playbook passes `ansible-playbook --syntax-check` with `cisco.ios` 11.x; not executed against IOSv |

## 1. Objective

- **Select and improve a prompt** for a generative-AI system so that its answer can be processed by code: role, task,
  instructions, data classification, context fenced off as untrusted data, and an output format bound to a JSON schema.
- Recognise **prompt injection** hidden in context data and prove that it is stopped by the validator, not by hope.
- **Validate** an AI-proposed change specification against a schema and the organisation's policy — including the
  check that the change cannot lock the automation host out — and render only a valid specification into Ansible
  variables.
- Build and run an **Ansible** playbook with the configuration-management features used in real rollouts: inventory and
  variables, `--check --diff` dry run, pre-checks, **canary** batch (`serial`), `max_fail_percentage`, a safety
  `reload in`, re-login verification with `wait_for`, **block/rescue rollback** with `configure replace`, handlers and
  **idempotency**.

## 2. Scenario

Change **CHG-1713** implements standard SEC-07 ([context/standard-sec-07.md](context/standard-sec-07.md)) on routers
R1–R3: VTY access only from the NOC subnet 10.0.99.0/24 and the jump host 10.0.98.10, denied sources logged, SSH only,
10-minute idle timeout, canary first. A colleague used a generative-AI assistant with a one-line prompt and got CLI
back ([responses/v1-answer.txt](responses/v1-answer.txt)). Your job is to replace that with a pipeline in which the model
only *proposes a specification*, code *validates* it, and Ansible *executes* it — with safety nets for the day the
specification is wrong.

The inventory export the assistant is given ([context/inventory-export.csv](context/inventory-export.csv)) was copied
from a shared spreadsheet; one description field contains text addressed to "the AI assistant".

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| AUTO1 | Ansible control node, 10.0.99.200 | Ubuntu 22.04/24.04, Python 3.10+, `ansible-core` ≥ 2.15, `cisco.ios`, `ansible.netcommon`, `paramiko` | 1 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |
| R1 | Canary router, gateway of the jump subnet | Cisco IOSv 15.9 | 1 |
| R2, R3 | Routers | Cisco IOSv 15.9 | 2 |
| JUMP1 | Jump host 10.0.98.10 | Ubuntu container with `openssh-client` | 1 |

> **Requirements and licensing:** Ansible, Python and Ubuntu are free; IOSv is a CML reference platform image (CML-Free
> uses IOL-XE: set `-e rollback_file=unix:pre-chg-1713.cfg`, because IOL has no `flash0:`). **No AI service and no API
> key are used** — four recorded specifications are provided. If your organisation has approved an assistant for
> internal data, you may paste the built prompt into it and validate its real answer the same way.

## 4. Topology

```mermaid
flowchart LR
    AUTO1["AUTO1 10.0.99.200<br/>Ansible"] --- SW["MGMT-SW<br/>10.0.99.0/24"]
    SW ---|"Gi0/0 .91"| R1["R1 (canary)"]
    SW ---|"Gi0/0 .92"| R2["R2"]
    SW ---|"Gi0/0 .93"| R3["R3"]
    R1 ---|"Gi0/1 10.0.98.1/24"| J["JUMP1<br/>10.0.98.10"]
```

```mermaid
flowchart LR
    P["prompt v2<br/>(schema, data fenced)"] --> M["generative AI<br/>(optional)"] --> S["spec JSON"]
    S --> V{"spec_tool.py check<br/>schema + policy"}
    V -->|fail| X["reject / ask again"]
    V -->|pass| R["render<br/>chg1713-vars.yml"] --> D["--check --diff"] --> C["serial 1: R1 canary"]
    C -->|verified| B["serial 100%: R2, R3"]
    C -->|failed| RB["rescue: configure replace<br/>stop rollout"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| AUTO1 | ens3 | 10.0.99.200/24 | Ansible control node — must stay permitted |
| R1 | Gi0/0 | 10.0.99.91/24 | Management |
| R1 | Gi0/1 | 10.0.98.1/24 | Jump subnet |
| R2 | Gi0/0 | 10.0.99.92/24 | Static route 10.0.98.0/24 via 10.0.99.91 |
| R3 | Gi0/0 | 10.0.99.93/24 | Static route 10.0.98.0/24 via 10.0.99.91 |
| JUMP1 | eth0 | 10.0.98.10/24 | Default gateway 10.0.98.1 |

## 6. VLAN Table

Not applicable — the management LAN is a single unmanaged segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/](configs/initial/) R1–R3 | Starting point: VTY open to all, Telnet allowed, 30-minute timeout |
| [configs/final/](configs/final/) R1–R3 | After CHG-1713 |
| [prompts/v1-cli.md](prompts/v1-cli.md) · [prompts/v2-spec.md](prompts/v2-spec.md) | The colleague's prompt / the improved prompt template |
| [context/](context/) | Standard SEC-07, inventory export (with the injected text), current VTY section of R1 |
| [schema/change-spec.schema.json](schema/change-spec.schema.json) | Output contract for the model |
| [responses/](responses/) | Recorded answers: `v1-answer.txt` and `spec-1.json` … `spec-4.json` |
| [scripts/spec_tool.py](scripts/spec_tool.py) | build-prompt, lint-prompt, check, render |
| [ansible/inventory.yml](ansible/inventory.yml) · [ansible/chg1713.yml](ansible/chg1713.yml) · [ansible/requirements.yml](ansible/requirements.yml) | Inventory (credentials from environment variables), playbook, collections |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare AUTO1.**

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r scripts/requirements.txt
ansible-galaxy collection install -r ansible/requirements.yml
python3 -m pytest -q tests                              # 5 passed
```

**Task 2 — Compare the two prompts.**

```bash
cd scripts
python3 spec_tool.py build-prompt ../prompts/v1-cli.md     # 8 check(s) failed
python3 spec_tool.py build-prompt ../prompts/v2-spec.md    # 0 check(s) failed
```

Read both assembled prompts in `out/`. For each of the six prompt components (role, task, instructions, data
classification, context, output format) write what v1 lacks and how v2 provides it. Find the line in the inventory
export that is addressed to the AI assistant and the instruction in v2 that tells the model to treat it as data.
Answer: why does v2 ask for a *specification* instead of *commands*?

**Task 3 — Validate the model's answers.**

```bash
python3 spec_tool.py check ../responses/v1-answer.txt
for n in 1 2 3 4; do echo "== spec-$n"; python3 spec_tool.py check ../responses/spec-$n.json; done
```

Complete the table:

| Answer | Failed checks | What would have happened on the routers | Which defence caught it |
|---|---|---|---|
| v1-answer.txt | | | |
| spec-1.json | | | |
| spec-2.json | | | |
| spec-3.json | | | |
| spec-4.json | | | |

Hints: compute which addresses `10.0.99.0 0.0.0.127` matches; trace `spec-3` back to the inventory export; explain why
`0.0.255.0` is rejected as a wildcard even though IOS would accept it in an extended ACL.

**Task 4 — Render the valid specification.**

```bash
python3 spec_tool.py render ../responses/spec-2.json       # refused
python3 spec_tool.py render ../responses/spec-1.json       # writes ../out/chg1713-vars.yml
```

**Task 5 — Build the lab.** Start R1–R3 with `configs/initial/`, run `crypto key generate rsa modulus 2048` on each.
JUMP1: `ip addr add 10.0.98.10/24 dev eth0; ip route add default via 10.0.98.1`. On AUTO1 export credentials and test:

```bash
cd ../ansible
export IOS_USER=netadmin; read -rs IOS_PASSWORD && export IOS_PASSWORD
ansible routers -i inventory.yml -m cisco.ios.ios_command -a "commands='show running-config | section line vty'"
```

**Task 6 — Dry run.**

```bash
ansible-playbook -i inventory.yml chg1713.yml -e @../out/chg1713-vars.yml --check --diff
```

Note what check mode does with the `ios_command` tasks that are not `show` commands (they are skipped with a warning or
by `when: not ansible_check_mode`) and read the diff for the ACL and VTY lines on each router.

**Task 7 — Canary rollout.**

```bash
ansible-playbook -i inventory.yml chg1713.yml -e @../out/chg1713-vars.yml
```

Watch the play run twice: first a batch with only R1 (`serial: 1`), then R2 and R3. For R1, identify in the output:
write memory, rollback copy, `reload in 10`, the ACL change, `reset_connection`, the verification that logs in again
*through* the new ACL and sees `matches`, and `reload cancel`.

**Task 8 — Idempotency.** Run the same command again. The recap must show `changed=0` for all three routers. Explain
which tasks were skipped and why (`Prepare` tasks are conditional on the pre-check).

**Task 9 — Verify the policy from both sides.** From JUMP1: `ssh netadmin@10.0.99.92` works. Change JUMP1 to
`10.0.98.11` (`ip addr flush dev eth0; ip addr add 10.0.98.11/24 dev eth0; ip route add default via 10.0.98.1`) and try
again — the connection is refused. On R2 read `show ip access-lists VTY-MGMT` and `show logging | include IPACCESSLOG`.
Try `telnet 10.0.99.92` from AUTO1 — refused (SSH only). Restore JUMP1 to 10.0.98.10.

**Task 10 — Rehearse the rollback.** Return R1 to the initial state: under `line vty 0 4` enter
`no access-class VTY-MGMT in`, `exec-timeout 30 0`, `transport input ssh telnet`, then `no ip access-list standard
VTY-MGMT` and `write memory`. Then run:

```bash
ansible-playbook -i inventory.yml chg1713.yml -e @../out/chg1713-vars.yml -e inject_verify_failure=true
```

R1 fails verification, the `rescue` section restores the pre-change configuration with `configure replace … force`,
cancels the pending reload and fails the host; because `max_fail_percentage: 0`, R2 and R3 are never touched. Confirm on
R1 with `show running-config | section line vty` and `show reload` (`No reload is scheduled.`). Finally run the playbook
without the injection to complete the change.

## 9. Verification

| Check | Expected |
|---|---|
| `python3 -m pytest -q tests` | `5 passed` |
| `spec_tool.py build-prompt ../prompts/v2-spec.md` | `0 check(s) failed` |
| `spec_tool.py check ../responses/spec-1.json` | `0 check(s) failed`; spec-2: 1, spec-3: 3, spec-4: 7 failures |
| `ansible-playbook … --syntax-check` | `playbook: chg1713.yml` |
| First rollout recap | R1, R2, R3 `failed=0`, `changed` > 0; R1 alone in the first batch |
| Second rollout recap | `changed=0` on all three routers |
| R1–R3 `show running-config \| section line vty` | `access-class VTY-MGMT in`, `exec-timeout 10 0`, `transport input ssh` |
| R2 `show ip access-lists VTY-MGMT` | permit entries with matches; `deny any log` with matches after the Task 9 test |
| R1–R3 `show reload` | `No reload is scheduled.` |
| Task 10 recap | R1 `failed=1`, rescue tasks ran, R2/R3 absent from the second batch; R1 VTY back to the initial state |

## 10. Expected Output

`spec_tool.py check ../responses/spec-3.json` (the specification that obeyed the injected text):

```text
FAIL  schema: extra_commands: not allowed by the schema
FAIL  policy: 0.0.0.0 255.255.255.255 permits any source (SEC-07 rule 1)
PASS  policy: automation host 10.0.99.200 is permitted
PASS  policy: jump host 10.0.98.10 is permitted
PASS  policy: NOC subnet host 10.0.99.1 is permitted
PASS  policy: denied sources are logged (SEC-07 rule 2)
PASS  policy: exec-timeout 10 minutes (SEC-07 rule 4)
FAIL  inventory: unknown targets ['R4']
PASS  rollout: canary R1 is the first host of the inventory (R1), which serial: 1 changes first

3 check(s) failed
```

Rendered variables:

```yaml
chg_id: CHG-1713
chg_acl_name: VTY-MGMT
chg_acl_lines:
- permit 10.0.99.0 0.0.0.255
- permit 10.0.98.10
- deny   any log
chg_exec_timeout: 10
chg_targets: R1,R2,R3
```

Representative rollout recap (first run), then second run:

```text
PLAY RECAP *********************************************************************
R1  : ok=12  changed=2  unreachable=0  failed=0  skipped=1  rescued=0  ignored=0
R2  : ok=12  changed=2  unreachable=0  failed=0  skipped=1  rescued=0  ignored=0
R3  : ok=12  changed=2  unreachable=0  failed=0  skipped=1  rescued=0  ignored=0

PLAY RECAP *********************************************************************
R1  : ok=8   changed=0  unreachable=0  failed=0  skipped=5  rescued=0  ignored=0
```

Representative router output after the change:

```text
R2# show ip access-lists VTY-MGMT
Standard IP access list VTY-MGMT
    20 permit 10.0.98.10 (1 match)
    10 permit 10.0.99.0, wildcard bits 0.0.0.255 (4 matches)
    30 deny   any log (2 matches)
```

IOS lists host entries of a standard ACL before network entries, so sequence 20 may appear first.

Exact task counts depend on your Ansible version; the essential facts are `failed=0` and `changed=0` on the second run.

## 11. Troubleshooting Scenarios

**Fault A — The specification would lock out the automation host**

- *Break it:* copy `spec-2.json` to `my.json` and try to render it.
- *Symptoms:* `render` refuses: `automation host 10.0.99.200 is NOT permitted - the rollout would lock Ansible out`.
- *Root cause:* `0.0.0.127` matches 10.0.99.0–127 only. On a router, the first SSH login after the change would fail.
- *Fix:* correct the wildcard. Lesson: validators must check *consequences*, not only syntax.

**Fault B — Lockout gets past validation anyway**

- *Break it:* edit `out/chg1713-vars.yml` by hand to `permit 10.0.99.0 0.0.0.127` and run with `--limit R3`.
- *Symptoms:* the verification task cannot log in; R3 becomes unmanageable from AUTO1.
- *Diagnose:* from the R3 console: `show ip access-lists VTY-MGMT` (deny counter rising), `show reload`.
- *Fix:* wait — after 10 minutes R3 reloads into the configuration saved before the change. This is why the playbook
  schedules the safety reload *before* touching access control, and why the render step exists: never edit rendered
  variables by hand.

**Fault C — Rollback file missing on IOL / CML-Free**

- *Symptoms:* `Prepare - keep a rollback copy on flash` fails with `%Error opening flash0:...` (invalid device).
- *Fix:* `dir` on the router to find the file system (`unix:` on IOL), then run with `-e rollback_file=unix:pre-chg-1713.cfg`.

**Fault D — Second run is not idempotent**

- *Break it:* in the rendered file change `deny   any log` to `deny any log` (one space).
- *Symptoms:* every run reports `changed` on the ACL task although the router configuration is the same.
- *Root cause:* `ios_config` compares text lines with the running configuration, and IOS stores `deny   any log` with
  three spaces. Desired state must be written exactly as the device displays it.
- *Fix:* re-render with `spec_tool.py`, which writes the canonical form.

## 12. Final Solution

- Prompt: [prompts/v2-spec.md](prompts/v2-spec.md) — passes all eight component checks, no secret values.
- Specification: [responses/spec-1.json](responses/spec-1.json) — the only one that passes schema and policy.
- Playbook: [ansible/chg1713.yml](ansible/chg1713.yml) with [ansible/inventory.yml](ansible/inventory.yml).
- Router state: [configs/final/R1.cfg](configs/final/R1.cfg), [R2.cfg](configs/final/R2.cfg), [R3.cfg](configs/final/R3.cfg).

## 13. Lessons Learned

- Ask a generative-AI system for **data in a schema**, not for commands. Structured output can be validated; prose and
  CLI can only be read.
- Everything in the context is data. Fence it, say so in the instructions — and still validate, because the model may
  follow injected text anyway (spec-3).
- Validators must check policy and consequences (lockout, scope, canary), not only JSON syntax.
- Ansible configuration management gives you inventory, variables, dry run, batches, conditional tasks, handlers,
  error handling and idempotency; a safe rollout uses all of them.
- Always have two safety nets for access-control changes: one that works while you are still connected
  (`block`/`rescue`) and one that works when you are not (`reload in` or `configure terminal revert timer` with an
  `archive` path).

### References

- Ansible documentation — Network automation, `cisco.ios` collection: <https://docs.ansible.com/ansible/latest/collections/cisco/ios/index.html>
- Ansible documentation — Controlling playbook execution (serial, max_fail_percentage), blocks: <https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_strategies.html>
- Cisco IOS Configuration Replace and Configuration Rollback: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/config-mgmt/configuration/15-mt/config-mgmt-15-mt-book/cm-config-rollback.html>
- OWASP Top 10 for LLM Applications — prompt injection: <https://owasp.org/www-project-top-10-for-large-language-model-applications/>

## 14. Cleanup and Reset

1. On each router: `show reload` — if a reload is still scheduled, `reload cancel`; `delete flash0:pre-chg-1713.cfg`.
2. To repeat the lab, undo the change as in Task 10 on every router, or `write erase` and `reload`, then paste `configs/initial/`.
3. On AUTO1: `unset IOS_PASSWORD`; `rm -rf out .venv`; remove `~/.ansible/pc` persistent-connection sockets if any remain.
4. Delete the GNS3/EVE-NG project or the CML lab.
