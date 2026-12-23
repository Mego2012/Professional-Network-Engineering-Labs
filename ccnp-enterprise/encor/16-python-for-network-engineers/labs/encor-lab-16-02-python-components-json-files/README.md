# Lab 16-02 — Python Components and Valid JSON Files

| Item | Value |
|---|---|
| Lab ID | `encor-lab-16-02-python-components-json-files` |
| Track / Module | CCNP ENCOR — [16 Python for Network Engineers](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Any Python 3.10+ host (offline); CML, EVE-NG, GNS3 for the optional Catalyst 8000V task |
| Requirements | Python 3.10+ with jsonschema, requests, pytest (free); optional Catalyst 8000V 17.9+ (CML reference image, own licence, or free DevNet sandbox) — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.1 Interpret basic Python components and scripts; 6.2 Construct valid JSON-encoded files |
| Validation status | Static review — `pytest` (17 tests) and `ruff` pass offline; the live RESTCONF task was not run against a device |

## 1. Objective

- Read a working network script and name each Python component it uses: import, constant, function, parameter and
  return value, dict and list access, loop, condition, comprehension, f-string, exception handler, `argparse` and the
  `__main__` guard.
- Predict a script's output from its source and a JSON fixture **before** running it, then confirm the prediction.
- Change a script safely (new field, new filter, new exception path) and prove the change with the provided tests.
- Construct a valid, typed JSON file from spreadsheet data and validate it with JSON Schema (draft 2020-12).
- Find and fix JSON syntax errors (trailing comma, single quotes, unquoted key, comment, Python literals) and
  type errors that are syntactically valid but wrong for the consumer.

## 2. Scenario

A colleague in the NOC left two scripts behind: one summarises router interfaces from RESTCONF data, the other
turns the site VLAN sheet into JSON for the provisioning pipeline. The pipeline rejected last week's file and nobody
knows why. Before trusting either script you will read it, predict what it does, run it against saved data, extend
it, and rebuild the VLAN file so that it passes schema validation.

## 3. Required Devices

| Device | Role | Suggested image / model | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Runs the scripts and tests | Ubuntu 22.04/24.04 (or any OS with Python 3.10+) | 1 | Yes |
| R1 | Optional live RESTCONF target for Task 8 | Catalyst 8000V 17.9+ (CSR1000v 17.3 also works) | 1 | CML-Free has no Catalyst 8000V; use your own image or a free Cisco DevNet IOS XE sandbox |

Tasks 1–7 and the troubleshooting scenarios need **only Python** — no emulator. Install the packages once:

```bash
cd ccnp-enterprise/encor/16-python-for-network-engineers/labs/encor-lab-16-02-python-components-json-files
python3 -m venv .venv && . .venv/bin/activate
pip install -r scripts/requirements.txt
```

## 4. Topology

```mermaid
flowchart LR
    A["AUTOMATION<br/>eth0 10.0.99.50/24"] -- "10.0.99.0/24 (optional, Task 8)" --- R1["R1 Catalyst 8000V<br/>Gi1 10.0.99.11/24<br/>RESTCONF over HTTPS"]
    F[("scripts/fixtures/*.json<br/>saved RESTCONF data")] -. "offline input (Tasks 1-7)" .-> A
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTOMATION | eth0 | 10.0.99.50/24 | Automation host |
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management, RESTCONF |
| R1 | GigabitEthernet2 | 10.255.1.1/30 | Reserved P2P, not cabled in this lab |
| R1 | GigabitEthernet3 | — | Spare, shut down |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |

## 6. VLAN Table

Not applicable — the lab has no Layer 2 segmentation. The VLAN rows in `scripts/fixtures/vlan_plan.csv`
(10 USERS, 20 VOICE, 40 PRINTERS, 99 MGMT) are planning data that Task 5 converts to JSON.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/intf_inventory.py](scripts/intf_inventory.py) | Script to interpret: RESTCONF `ietf-interfaces` JSON → table and JSON report |
| [scripts/vlan_plan_builder.py](scripts/vlan_plan_builder.py) | CSV → typed JSON, JSON Schema + `ipaddress` validation |
| [scripts/json_doctor.py](scripts/json_doctor.py) | Explains JSON syntax errors with line, column and caret |
| [scripts/schemas/vlan-plan.schema.json](scripts/schemas/vlan-plan.schema.json), [scripts/schemas/intf-report.schema.json](scripts/schemas/intf-report.schema.json) | JSON Schemas the outputs must satisfy |
| [scripts/fixtures/R1_ietf_interfaces.json](scripts/fixtures/R1_ietf_interfaces.json), [scripts/fixtures/vlan_plan.csv](scripts/fixtures/vlan_plan.csv) | Offline inputs |
| `scripts/broken/` | Five files with JSON syntax errors (`*.json.broken`) and one with type errors |
| [scripts/solutions/vlan_plan.json](scripts/solutions/vlan_plan.json) | Reference JSON for Task 5 |
| [tests/test_16_02_components_json.py](tests/test_16_02_components_json.py) | Offline pytest suite |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Optional Catalyst 8000V with RESTCONF, matching the fixture |

## 8. Implementation Steps

**Task 1 — Baseline.** From the lab directory run the tests and the linter; both must be clean before you change
anything.

```bash
python3 -m pytest -q tests
ruff check scripts tests
```

**Task 2 — Read the script and label its components.** Open `scripts/intf_inventory.py` and fill in this table in
your notes (line numbers from your editor). Do not run the script yet.

| Component | Where | What it does here |
|---|---|---|
| `import` / `from … import` | top | which modules are standard library, which is third-party, and why `requests` is imported inside `load_live()` |
| Module constant | `MODULE_KEY` | the RFC 7951 module-qualified top-level member name |
| Function with type hints and docstring | `mask_to_prefix()` | parameter type, return type |
| Dict access with `[]` vs `.get()` | `build_report()`, `classify()` | which keys may be missing and what `.get("enabled", True)` returns when absent |
| `for` loop | `build_report()` | what is iterated |
| `if` / `elif` / `else` | `classify()` | the three possible return values |
| List comprehension | `down = [...]` | the filter condition |
| Generator expression | `mask_to_prefix()` | what `bin(int(octet)).count("1")` counts |
| `try` / `except` | `first_ipv4()` and `main()` | which exceptions are caught and what the caller sees |
| f-string with format spec | `main()` | what `{row['name']:<22}` does |
| `argparse` | `main()` | options and defaults |
| `if __name__ == "__main__":` | bottom | why the tests can import the file without running it |

**Task 3 — Predict, then run.** Read `scripts/fixtures/R1_ietf_interfaces.json` and write down, for each
interface, the `ipv4` and `state` values the script will print, plus the final summary line. Then run it:

```bash
python3 scripts/intf_inventory.py
python3 scripts/intf_inventory.py -o /tmp/r1-report.json && python3 -m json.tool /tmp/r1-report.json
```

Compare with your prediction. Explain why GigabitEthernet3 prints `-` even though its `"ietf-ip:ipv4"` object
exists (hint: which key is missing, and which `except` catches it).

**Task 4 — Change the script three ways.** Make each change, rerun the script, then rerun `pytest`:

1. Add an `"enabled"` boolean to every row in `build_report()` and add it to
   `scripts/schemas/intf-report.schema.json` (`"enabled": {"type": "boolean"}` and in `required`). Validate the new
   report with:
   ```bash
   python3 -c "import json,jsonschema;jsonschema.validate(json.load(open('/tmp/r1-report.json')),json.load(open('scripts/schemas/intf-report.schema.json')))" && echo VALID
   ```
2. Add a `--only-up` option that prints only rows whose `state` is `up` (one extra `argparse` argument and a list
   comprehension).
3. Feed a file without the top-level module key (`echo '{"wrong": 1}' > /tmp/bad.json`) and confirm the script
   exits with code 2 (`echo $?`) and prints `error: KeyError: 'ietf-interfaces:interfaces'` instead of a traceback.

**Task 5 — Construct a JSON file by hand.** Without running any script, write `/tmp/vlan_plan_hand.json` for the four
rows of `scripts/fixtures/vlan_plan.csv`, following `scripts/schemas/vlan-plan.schema.json`: an object with `site`
(`"HQ"`), `schema_version` (`1`) and a `vlans` array of objects with `id` (integer), `name`, `subnet`, `gateway`
(strings) and `dhcp` (boolean). Validate it:

```bash
python3 scripts/json_doctor.py /tmp/vlan_plan_hand.json
python3 scripts/vlan_plan_builder.py --check /tmp/vlan_plan_hand.json
```

Fix every finding until both report valid.

**Task 6 — Build the same file with Python and compare.** Generate the plan and diff it with yours, ignoring
whitespace:

```bash
python3 scripts/vlan_plan_builder.py -o /tmp/vlan_plan_built.json
python3 -c "import json;a=json.load(open('/tmp/vlan_plan_hand.json'));b=json.load(open('/tmp/vlan_plan_built.json'));print('IDENTICAL' if a==b else 'DIFFERENT')"
```

Read `row_to_vlan()` and explain which CSV columns change type (text → integer, text → boolean) and why
`json.dumps()` writes `true` for Python `True`.

**Task 7 — Repair broken JSON.** Diagnose all six files in `scripts/broken/`:

```bash
python3 scripts/json_doctor.py scripts/broken/*.json.broken
python3 scripts/vlan_plan_builder.py --check scripts/broken/06-valid-syntax-wrong-types.json
```

Copy each file to `/tmp/fixed/<name>.json`, fix it, and rerun both commands until every file is valid JSON and the
sixth file passes schema and address checks. Record each error class (trailing comma, single quotes, unquoted key,
comment, `False` instead of `false`, string `"10"` instead of `10`, `"yes"` instead of `true`, unexpected
`vrf` member, gateway outside the subnet, overlapping subnets).

**Task 8 (optional, live) — Same script against a Catalyst 8000V.** Paste [configs/final/R1.cfg](configs/final/R1.cfg)
into R1 (replace `CHANGE_ME_LAB_ONLY`), export the self-signed certificate to `r1-ca.pem`, then:

```bash
export LAB_API_USER=netadmin
read -rsp "RESTCONF password: " LAB_API_PASSWORD && export LAB_API_PASSWORD
python3 scripts/intf_inventory.py --live https://10.0.99.11 --ca-bundle r1-ca.pem
```

The output must match Task 3. If it does not, compare the live JSON
(`curl --cacert r1-ca.pem -u netadmin -H "Accept: application/yang-data+json" https://10.0.99.11/restconf/data/ietf-interfaces:interfaces`)
with the fixture.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Python components identified | Task 2 table complete, reviewed against section 10 | 6.1 interpretation |
| Prediction correct | Task 3 notes vs script output | You can trace the script's data flow |
| Tests still pass after changes | `python3 -m pytest -q tests` | Changes did not break behaviour |
| Report matches its schema | `jsonschema.validate(...)` one-liner in Task 4 prints `VALID` | Output JSON has the declared types |
| Hand-written JSON valid | `json_doctor.py` → `valid JSON`; `vlan_plan_builder.py --check` → `valid (4 VLANs)` | 6.2 construction |
| Hand-written equals generated | Task 6 one-liner prints `IDENTICAL` | Types (int, bool) are correct, not only syntax |
| All broken files repaired | `json_doctor.py /tmp/fixed/*.json` → all `valid JSON` | Syntax rules understood |
| Code style | `ruff check scripts tests` → `All checks passed!` | Readable, lint-clean code |

## 10. Expected Output

Task 3 (representative — matches the fixture):

```text
GigabitEthernet1      10.0.99.11/24       up          MGMT to AUTOMATION host
GigabitEthernet2      10.255.1.1/30       up          Reserved P2P - not cabled in this lab
GigabitEthernet3      -                   admin-down  Spare
Loopback0             10.0.0.1/32         up          Router ID
4 interfaces, admin-down: GigabitEthernet3
```

Task 7, first two files (the exact message text depends on the Python version — 3.13 reports
`Illegal trailing comma before end of array`, older versions `Expecting value`):

```text
scripts/broken/01-trailing-comma.json.broken: line 6, column 96: Illegal trailing comma before end of array
    ...
    hint: remove the comma after the last array element
scripts/broken/02-single-quotes.json.broken: line 5, column 6: Expecting property name enclosed in double quotes
        {'id': 10, 'name': 'USERS', ...
         ^
```

Task 7, sixth file:

```text
INVALID vlans/0/dhcp: 'yes' is not of type 'boolean'
INVALID vlans/0/id: '10' is not of type 'integer'
INVALID vlans/2: Additional properties are not allowed ('vrf' was unexpected)
INVALID VLAN 20: gateway 10.0.21.1 is not inside 10.0.20.0/24
INVALID VLAN 30: 10.0.10.0/23 overlaps VLAN 10 10.0.10.0/24
```

Answers for the Task 2 table (check yourself after filling it in):

<details><summary>Answer key</summary>

- `json`, `sys`, `os`, `argparse`, `getpass`, `pathlib` are standard library; `requests` is third-party and is imported
  inside `load_live()` so offline runs do not need it.
- `.get("enabled", True)` returns `True` when the key is absent (RFC 8343 default for `enabled` is true).
- `classify()` returns `admin-down`, `up-no-ip` or `up`.
- The comprehension keeps names whose `state == "admin-down"`.
- `bin(255)` is `'0b11111111'`; counting `"1"` characters per octet and summing gives the prefix length.
- `first_ipv4()` catches `KeyError` (no `address` list) and `IndexError` (empty list) and returns `-`; `main()` catches
  `OSError`, `ValueError` (includes `json.JSONDecodeError`) and `KeyError` and returns exit code 2.
- `{value:<22}` left-aligns the value in a 22-character field.
- The guard runs `main()` only when the file is executed, not when `import intf_inventory` runs in the tests.

</details>

## 11. Troubleshooting Scenarios

**Fault A — `TypeError: string indices must be integers`.**
*Break it:* in `build_report()` change `for intf in document[MODULE_KEY]["interface"]:` to
`for intf in document[MODULE_KEY]:`.
*Symptom:* traceback from `intf["name"]`.
*Diagnose:* `python3 -c "import json;d=json.load(open('scripts/fixtures/R1_ietf_interfaces.json'));print(type(d['ietf-interfaces:interfaces']))"`
shows a `dict`; iterating a dict yields its **keys** (strings), so `intf` is `"interface"`.
*Fix:* index the `interface` list. Lesson: check `type()` at each level of nested JSON.

**Fault B — Report JSON rejected by the schema.**
*Break it:* in `build_report()` write `"interface_count": str(len(rows))`.
*Symptom:* the Task 4 validation prints `'4' is not of type 'integer'`; the console output looks identical.
*Diagnose:* `python3 -m json.tool /tmp/r1-report.json | grep interface_count` shows `"4"` in quotes.
*Fix:* keep numbers as `int`. Lesson: printing hides type errors; validate the JSON.

**Fault C — `json.decoder.JSONDecodeError: Expecting value: line 1 column 1 (char 0)`.**
*Break it:* `: > /tmp/empty.json` then `python3 scripts/intf_inventory.py --fixture /tmp/empty.json`.
*Symptom:* `error: JSONDecodeError: Expecting value: line 1 column 1 (char 0)`, exit 2.
*Diagnose:* `wc -c /tmp/empty.json` → 0 bytes; in live mode the same appears when the server returns an empty body
(for example a `204` from RESTCONF).
*Fix:* check the file or `resp.status_code` and `resp.text` before calling `json.loads()`.

## 12. Final Solution

The unchanged scripts are the reference solution; your Task 4 edits are additions. The reference VLAN plan is
[scripts/solutions/vlan_plan.json](scripts/solutions/vlan_plan.json). Fixed versions of the broken files contain
the same data as the solution with valid syntax; for file 06 the corrected values are `"id": 10`, `"dhcp": true`,
gateway `10.0.20.1`, VLAN 30 subnet `10.0.30.0/24` with gateway `10.0.30.1`, and no `vrf` member.
The optional live target is [configs/final/R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- Reading code is a skill: label components, trace one input through the data flow, predict, then run.
- RESTCONF JSON is nested dicts and lists; module-qualified names such as `ietf-interfaces:interfaces` and
  `ietf-ip:ipv4` are ordinary dictionary keys.
- `json.load()` turns `true`/`false`/`null` into `True`/`False`/`None`; `json.dumps()` does the reverse. Writing JSON by
  hand with Python literals is the most common error.
- Valid JSON syntax is not enough. A schema states the types and members a consumer expects; validate before sending.
- Comments and trailing commas are not allowed in JSON (RFC 8259). Use YAML or JSON5 if you need them, and convert.

## 14. Cleanup and Reset

```bash
rm -rf /tmp/r1-report.json /tmp/vlan_plan_hand.json /tmp/vlan_plan_built.json /tmp/fixed /tmp/bad.json /tmp/empty.json
git checkout -- scripts/                      # undo the Task 4 edits if you work in a clone
unset LAB_API_USER LAB_API_PASSWORD
deactivate && rm -rf .venv                    # optional: remove the virtual environment
```

For the optional live task, delete the CML/GNS3/EVE-NG project or restore R1 with `configure replace` from a saved
baseline.
