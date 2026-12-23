# Lab 16-03 — Python Compliance Auditor: Package, Tests, JSON Schemas and Debugging

| Item | Value |
|---|---|
| Lab ID | `encor-lab-16-03-python-audit-tool-package-tests` |
| Track / Module | CCNP ENCOR — [16 Python for Network Engineers](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any Python 3.10+ host (offline); CML, EVE-NG, GNS3 for the optional live tasks |
| Requirements | Python 3.10+, jsonschema, pytest (free); optional netmiko and Catalyst 8000V 17.9+ ×2 + IOSvL2 (CML reference images or own licences; IOL-XE/IOL-L2 on CML-Free) — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.1 Interpret basic Python components and scripts; 6.2 Construct valid JSON-encoded files |
| Validation status | Static review — `pytest` (17 tests) and `ruff` pass offline; live SSH collection was not run against devices |

## 1. Objective

- Navigate a multi-module Python **package** (`netaudit/`): `__init__.py`, `__main__.py`, relative responsibilities of
  modules, and `python3 -m package` execution.
- Interpret intermediate Python constructs used in real tools: dataclasses, `IntEnum`, generators, decorators and a
  registry dict, closures with default-argument binding, `collections.Counter`, `concurrent.futures`, `logging`, custom
  exceptions and exit codes.
- Extend the tool with a Python rule and a data-driven JSON policy rule, both proven by new tests.
- Construct JSON documents that satisfy draft 2020-12 schemas with `$defs`, `$ref`, `enum`, `const` and
  `additionalProperties`, and validate both input (policy) and output (report).
- Debug four realistic faults from their symptoms and tracebacks.

## 2. Scenario

The network team runs `netaudit` in a nightly pipeline. It reads running-configurations, applies security rules, writes
a JSON report for the SIEM, and fails the pipeline when a HIGH finding exists. Its author has left. You must
understand it well enough to add two rules requested by the security office, prove them with tests, remediate the
devices, and fix the bugs reported against the last release.

## 3. Required Devices

| Device | Role | Suggested image / model | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Runs `netaudit`, pytest; NTP and syslog target 10.0.99.50 | Ubuntu 22.04/24.04, Python 3.10+ | 1 | Yes |
| R1, R2 | Audited routers (optional live tasks) | Catalyst 8000V 17.9+ | 2 | CML reference image or own licence; CML-Free: IOL-XE works because only SSH is used (interface names change to Ethernet0/x) |
| SW1 | Management switch, audited | IOSvL2 15.2 or Catalyst 9000V | 1 | IOL-L2 on CML-Free |

Tasks 1–6 and all troubleshooting scenarios run offline. `10.0.99.51` is the address the policy expects for a
second NTP server; it is not built in this lab.

```bash
cd ccnp-enterprise/encor/16-python-for-network-engineers/labs/encor-lab-16-03-python-audit-tool-package-tests
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
```

## 4. Topology

```mermaid
flowchart LR
    A["AUTOMATION<br/>eth0 10.0.99.50/24"] -- "Gi0/2" --- SW1["SW1 IOSvL2<br/>Vlan99 10.0.99.21/24"]
    SW1 -- "Gi0/0 - Gi1" --- R1["R1 Cat8000V<br/>Gi1 10.0.99.11/24"]
    SW1 -- "Gi0/1 - Gi1" --- R2["R2 Cat8000V<br/>Gi1 10.0.99.12/24"]
    R1 -- "Gi2 10.255.12.1/30 - Gi2 10.255.12.2/30" --- R2
```

```mermaid
flowchart LR
    CLI["cli.main()<br/>argparse, logging"] --> COL["collect<br/>files or Netmiko threads"]
    COL --> PAR["parser.parse_config()<br/>iter_blocks() generator"]
    PAR --> RUL["rules.run_rules()<br/>@rule registry + policy closures"]
    POL[("policy/*.json<br/>policy.schema.json")] --> RUL
    RUL --> REP["report.build_report()<br/>report.schema.json"]
    REP --> OUT[("report.json, exit code 0/1/2")]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTOMATION | eth0 | 10.0.99.50/24 | Automation, NTP, syslog |
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management |
| R1 | GigabitEthernet2 | 10.255.12.1/30 | P2P to R2 |
| R2 | GigabitEthernet1 | 10.0.99.12/24 | Management |
| R2 | GigabitEthernet2 | 10.255.12.2/30 | P2P to R1 |
| SW1 | Vlan99 | 10.0.99.21/24 | Management SVI |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 99 | MGMT | 10.0.99.0/24 | none (flat management segment) | SW1 Gi0/0, Gi0/1, Gi0/2 (access) |

## 7. Configuration Files

| Path | Content |
|---|---|
| [scripts/netaudit/](scripts/netaudit/) | `model.py` (dataclasses, `Severity`), `parser.py`, `rules.py`, `report.py`, `collect.py`, `cli.py`, `__main__.py` |
| [scripts/policy/baseline-policy.json](scripts/policy/baseline-policy.json) | Data-driven rules POL-001…004 |
| [scripts/schemas/policy.schema.json](scripts/schemas/policy.schema.json), [scripts/schemas/report.schema.json](scripts/schemas/report.schema.json) | Input and output contracts |
| `scripts/fixtures/running/*.txt` | Saved running-configs: R1 compliant, R2 and SW1 with violations |
| [tests/test_16_03_netaudit.py](tests/test_16_03_netaudit.py) | 17 offline tests (including a mocked live collection) |
| `configs/initial/` | R1, R2, SW1 as captured in the fixtures (violations present) |
| `configs/final/` | [R1](configs/final/R1.cfg), [R2](configs/final/R2.cfg), [SW1](configs/final/SW1.cfg) after remediation |

## 8. Implementation Steps

**Task 1 — Run and read.** Establish the baseline, then read the package in data-flow order (`cli.py` → `collect.py`
→ `parser.py` → `rules.py` → `report.py`).

```bash
python3 -m pytest -q tests && ruff check scripts tests
cd scripts
python3 -m netaudit; echo "exit=$?"
python3 -m netaudit --fail-on LOW -o /tmp/audit.json; python3 -m json.tool /tmp/audit.json | head -30
```

Answer in your notes:

1. Why does `python3 -m netaudit` work, and what would `python3 netaudit/cli.py` do differently?
2. `iter_blocks()` uses `yield`. What does `parse_config()` receive, and when does the parsing actually happen?
3. What does `@rule("AUD-002", Severity.HIGH, "...")` do at **import** time? Where is the registry stored?
4. Why is `Severity` an `IntEnum` and not a plain `Enum` (look at `f.severity >= threshold` in `cli.py`)?
5. In `policy_rules()`, why are `pattern` and `mode` passed as **default arguments** of `check()`?
6. `Finding` is `frozen=True`. What happens if code tries `finding.message = "x"`?
7. Which exit code does the pipeline see for: no findings, a HIGH finding, an unreadable policy file?

**Task 2 — Interpret the JSON contracts.** Open both schemas and explain: `$defs` + `$ref` in the report schema,
`const` for `tool`, `enum` for `severity`, `additionalProperties: false` (what breaks if a developer adds a field
without updating the schema), and why `findings` uses `additionalProperties: {"type": "integer"}`.
Validate the report you produced:

```bash
python3 -c "import json,jsonschema;jsonschema.validate(json.load(open('/tmp/audit.json')),json.load(open('schemas/report.schema.json')));print('report VALID')"
```

**Task 3 — Add a Python rule (AUD-006).** The security office wants every VTY block to have an access class. Add to
`rules.py`:

```python
@rule("AUD-006", Severity.MEDIUM, "VTY lines restricted with access-class")
def vty_access_class(cfg: DeviceConfig) -> Iterator[str]:
    for block in cfg.blocks_starting("line vty"):
        if not any(c.startswith("access-class ") for c in block.children):
            yield f"{block.header}: no access-class"
```

Run the tests: `test_rules_per_device` now fails because every fixture lacks `access-class`. Update the expected
lists, then add ` access-class MGMT-ONLY in` to each `line vty` block of `fixtures/running/R1.txt` so R1 is compliant
again, and add a positive and a negative test for AUD-006. Rerun `pytest` until green.

**Task 4 — Add a JSON policy rule (POL-005).** Without touching Python, add this object to `rules` in
`policy/baseline-policy.json` (mind the comma after POL-004 and the escaped backslash):

```json
{"id": "POL-005", "title": "Login failure logging", "severity": "LOW", "mode": "required",
 "pattern": "^login on-failure log"}
```

Run `python3 -m json.tool policy/baseline-policy.json > /dev/null && echo JSON OK`, then `python3 -m netaudit`.
Now break the schema on purpose — set `"severity": "CRITICAL"` and `"id": "P5"` — and confirm the CLI exits 2 with
both schema errors listed. Restore valid values.

**Task 5 — Pipeline behaviour.** Show the exit codes the CI system would see and gate on them:

```bash
python3 -m netaudit --fail-on HIGH >/dev/null; echo "HIGH gate: $?"
python3 -m netaudit --configs /nonexistent >/dev/null; echo "bad input: $?"
python3 -m netaudit -o /tmp/audit.json || echo "pipeline would stop here"
```

**Task 6 — Count with Python, not by eye.** Write a one-liner that reads `/tmp/audit.json` and prints the number of
HIGH findings per device, and compare it with `summary.findings`:

```bash
python3 -c "import json,collections as c;d=json.load(open('/tmp/audit.json'));print(c.Counter(f['device'] for v in d['devices'].values() for f in v if f['severity']=='HIGH'))"
```

**Task 7 (optional, live) — Audit and remediate real devices.** Load `configs/initial/*.cfg` into R1, R2 and SW1
(replace `CHANGE_ME_LAB_ONLY`). Then:

```bash
pip install netmiko
export LAB_SSH_USER=netadmin
read -rsp "SSH password: " LAB_SSH_PASSWORD && export LAB_SSH_PASSWORD
python3 -m netaudit --live 10.0.99.11 10.0.99.12 10.0.99.21 -v -o /tmp/live.json; echo "exit=$?"
```

The findings must match the offline run (plus AUD-006/POL-005 if added). Remediate R2 and SW1 to the
`configs/final/` state (on R2: `no ip http server`, `no username backup`, `ntp server 10.0.99.51`, description on Gi2,
`transport input ssh` on VTY 0 4; on SW1: `service timestamps log datetime msec`, `no snmp-server community
CHANGE_ME_LAB_ONLY`, `logging host 10.0.99.50`, `ip ssh version 2`) and rerun until the exit code is 0 for
`--fail-on HIGH`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Tests | `python3 -m pytest -q tests` | All pass, including your AUD-006 tests |
| Lint | `ruff check scripts tests` | `All checks passed!` |
| Report contract | Task 2 one-liner | `report VALID` |
| Policy contract | `python3 -m netaudit --policy policy/baseline-policy.json` | No `is not a valid policy` error |
| Invalid policy rejected | Task 4 broken policy | Exit 2, errors for `severity` and `id` |
| Exit code gate | Task 5 | `HIGH gate: 1`, `bad input: 2` |
| Live remediation | Task 7 after fixes | `exit=0` with `--fail-on HIGH` |

## 10. Expected Output

`python3 -m netaudit` on the unchanged fixtures (representative):

```text
R2    AUD-001  HIGH   line vty 0 4: ['transport input telnet ssh']
R2    AUD-002  HIGH   'no ip http server' missing
R2    AUD-003  MEDIUM 1 NTP server(s) configured, 2 required
R2    AUD-004  MEDIUM user 'backup' is stored with 'password'
R2    AUD-005  LOW    GigabitEthernet2 has an IP address but no description
SW1   POL-001  MEDIUM required line matching /^logging host 10\.0\.99\.50$/ not found
SW1   POL-002  HIGH   required line matching /^ip ssh version 2$/ not found
SW1   POL-003  HIGH   forbidden line matching /^snmp-server community / present
SW1   POL-004  LOW    required line matching /^service timestamps log datetime msec/ not found
3 device(s), 9 finding(s), compliant: R1
exit=1
```

Report summary (`/tmp/audit.json`):

```json
"summary": {"devices": 3, "compliant": ["R1"], "findings": {"HIGH": 4, "MEDIUM": 3, "LOW": 2}}
```

Answers to Task 1:

<details><summary>Answer key</summary>

1. `-m` runs `netaudit/__main__.py` with the package importable, so `from netaudit import ...` works. Running
   `cli.py` directly defines `main()` but never calls it (there is no `__main__` guard in `cli.py`), and the absolute
   imports only work when `scripts/` is on `sys.path`.
2. A generator object; blocks are produced one at a time while the `for` loop in `parse_config()` consumes them.
3. The decorator factory returns `register`, which stores `(severity, title, func)` in the module-level `REGISTRY` dict
   when `rules.py` is imported, and returns the function unchanged.
4. `IntEnum` members compare as integers, so `Severity.HIGH >= Severity.MEDIUM` is valid.
5. Closures capture variables, not values. Without default arguments every `check()` would see the **last** loop
   values of `pattern` and `mode` (see Fault A).
6. `dataclasses.FrozenInstanceError`.
7. 0, 1, 2.

</details>

## 11. Troubleshooting Scenarios

**Fault A — All policy rules report the same pattern (late-binding closure).**
*Break it:* in `policy_rules()` change the signature to `def check(cfg: DeviceConfig) -> Iterator[str]:` and use the
loop variables `pattern` and `item["mode"]` directly in the body.
*Symptom:* SW1 shows four findings that all quote `/^service timestamps log datetime msec/`;
`test_policy_closures_bind_their_own_pattern` fails.
*Diagnose:* `python3 -c "from netaudit import rules;import json;p=json.load(open('policy/baseline-policy.json'));print([f.__closure__ for *_, f in rules.policy_rules(p)])"`
— the closures reference cells that end up holding the last loop value once the generator has run.
*Fix:* bind per-iteration values as default arguments (the original code) or build the function in a helper.

**Fault B — `TypeError: Object of type Severity is not JSON serializable`** … or is it?
*Break it:* in `Finding.to_dict()` delete the line `data["severity"] = self.severity.name`.
*Symptom:* no `TypeError` — the CLI exits 2 with
`report does not match its schema: ["devices/SW1/0/severity: <Severity.MEDIUM: 2> is not one of ['LOW', 'MEDIUM', 'HIGH']", ...]`.
Without the schema check the report would have been written with `"severity": 2`, because `IntEnum` serialises as
its integer.
*Diagnose:* `python3 -c "import json;from netaudit.model import Severity;print(json.dumps(Severity.HIGH))"` → `3`.
A plain `Enum` would raise the `TypeError` in `json.dumps()` instead.
*Fix:* convert to the name explicitly. Lesson: the output schema caught a silent contract change.

**Fault C — Findings accumulate across devices (shared mutable state).**
*Break it:* change `run_rules()` to `def run_rules(cfg, policy=None, findings=[]):` and remove the line
`findings = []`.
*Symptom:* the second and third devices also show the first device's findings; counts grow on every call in the
same process, and `test_rules_per_device[SW1]` fails with R2's rule ids.
*Diagnose:* `python3 -c "from netaudit import rules;print(rules.run_rules.__defaults__)"` shows a list that already
contains `Finding` objects.
*Fix:* never use a mutable default; create the list inside the function (`ruff` rule B006 flags this pattern —
run `ruff check --select B scripts`).

**Fault D — A device disappears from the live report.**
*Break it:* in `collect.from_devices()` replace the `try/except` block with `results[host] = future.result()`
inside `try: ... except Exception: pass`.
*Symptom:* with one device unreachable, the report shows two devices and exit code 0 — the pipeline passes while one
device was never audited. `test_live_collection_reports_failures` fails because no log line is written.
*Diagnose:* run with `-v`; compare the number of devices in `summary.devices` with the number of hosts given.
*Fix:* log every failure (`LOG.error`), and as an improvement make the CLI exit 2 when
`len(texts) < len(args.live)`; add a test for it.

## 12. Final Solution

The package as delivered plus your AUD-006 rule, POL-005 policy entry and tests. Remediated device configurations:
[R1](configs/final/R1.cfg), [R2](configs/final/R2.cfg), [SW1](configs/final/SW1.cfg). If you add AUD-006 to
the live audit, also add `access-class` to the final VTY lines with a matching standard ACL (for example
`ip access-list standard MGMT-ONLY` / `permit 10.0.99.0 0.0.0.255`).

## 13. Lessons Learned

- Read a package in data-flow order and draw it (section 4); module boundaries tell you where to change things.
- Decorators, generators and closures are ordinary in network tooling; most of their bugs are about **when** code runs.
- A JSON Schema on input and output turns silent contract drift into a loud, testable failure.
- Exit codes are the API between a script and a pipeline; never let an exception path return 0.
- Tests with fixtures and monkeypatching let you prove live-path behaviour (thread failures) without devices.

## 14. Cleanup and Reset

```bash
rm -f /tmp/audit.json /tmp/live.json
git checkout -- scripts/ tests/          # drop your edits when working in a clone
unset LAB_SSH_USER LAB_SSH_PASSWORD
deactivate && rm -rf .venv
```

For the live part, delete the emulator project, or reload `configs/initial/*.cfg` with `configure replace` from a
saved file to repeat the remediation exercise.
