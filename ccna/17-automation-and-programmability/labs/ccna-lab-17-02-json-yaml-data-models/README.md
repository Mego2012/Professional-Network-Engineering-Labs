# Lab 17-02 — JSON, YAML and YANG-Modelled Data with Python (Offline)

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-02-json-yaml-data-models` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 1 Fundamentals — data formats and reading device data in Python, no device required |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Any PC or VM with Python 3.10+ (optional: CML, GNS3, EVE-NG for the live mode) |
| Requirements | Python 3.10+ and PyYAML (free); optional Catalyst 8000V with RESTCONF or a free DevNet sandbox — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 6.7, 6.5, 6.1; prepares for v2.0 data-format and Python tasks |
| Validation status | Static review — scripts checked with `ruff` and run against the sample files; not executed against a device |

## 1. Objective

- Recognise JSON components (objects, arrays, strings, numbers, booleans, `null`) and the equivalent YAML syntax.
- Read a YANG-modelled RESTCONF response (`ietf-interfaces`) and explain how the model shapes the JSON keys
  (`module:container`, lists keyed by `name`).
- Distinguish **configuration** data (`interfaces`) from **operational** data (`interfaces-state`) and join them.
- Load JSON and YAML in Python (`json`, `yaml.safe_load`), navigate nested dictionaries and lists, and produce a report.
- Validate structured data before using it (types, uniqueness, address ranges) and use exit codes so scripts can act as gates.
- Run the same parser against a live router (optional) with credentials from environment variables, TLS verification and timeouts.

## 2. Scenario

The team will automate configuration in Lab 17-01 and 17-03, but nobody is comfortable with JSON and YAML yet.
Before anyone touches a router, the team lead exported sample RESTCONF responses from R1 and a draft device inventory into
`data/`. Your tasks: understand the formats, write down where every value lives, run the two helper scripts, extend them,
and find the data problems before they reach production.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| AUTO1 | Workstation running the scripts | Any OS with Python 3.10+ and PyYAML (Ubuntu 22.04 VM suggested) | 1 |
| R1 (optional) | Live RESTCONF source for Task 7 | Catalyst 8000V 17.9+ | 0–1 |

> **Requirements and licensing:** Tasks 1–6 need only Python and PyYAML (both free) — no emulator and no Cisco image.
> The optional live mode needs an IOS XE router with RESTCONF: a Catalyst 8000V (CML reference platform image, or a Cisco
> account download for GNS3/EVE-NG; 4 GB RAM) or a free Cisco DevNet always-on IOS XE sandbox. CML-Free's IOL-XE substitute
> does not offer RESTCONF. Packet Tracer is not needed.

## 4. Topology

```mermaid
flowchart LR
    DATA["data/<br/>interfaces.json<br/>interfaces-state.json<br/>inventory.yaml"] -- "offline (Tasks 1-6)" --> AUTO1["AUTO1<br/>Python 3.10+<br/>scripts/*.py"]
    AUTO1 -. "optional live mode (Task 7)<br/>HTTPS 443 RESTCONF<br/>10.0.99.0/24" .- R1["R1 Cat8000V<br/>GigabitEthernet1 10.0.99.1"]
```

## 5. IP Addressing Table

Only relevant for the optional live mode; the sample data describes the same router.

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet1 | 10.0.99.1/24 | MGMT, RESTCONF |
| R1 | GigabitEthernet2 | 10.0.10.1/24 | LAN (oper down in the sample data) |
| R1 | GigabitEthernet3 | — | Shut down |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| AUTO1 | ens3 | 10.0.99.100/24 | Automation workstation |

## 6. VLAN Table

Not applicable — no switching; the lab works on data files (and optionally one routed link).

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/interfaces.json](data/interfaces.json) | Sample `GET /restconf/data/ietf-interfaces:interfaces` (configuration) |
| [data/interfaces-state.json](data/interfaces-state.json) | Sample `GET /restconf/data/ietf-interfaces:interfaces-state` (operational) |
| [data/inventory.yaml](data/inventory.yaml) | Draft device inventory with one deliberate data problem |
| [scripts/parse_interfaces.py](scripts/parse_interfaces.py) | Joins config + state, flags anomalies; `--format json`, `--live` |
| [scripts/inventory_report.py](scripts/inventory_report.py) | Validates the inventory, groups by site, converts YAML → JSON |
| [scripts/requirements.txt](scripts/requirements.txt) | PyYAML (+ requests for the live mode) |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Router configuration that the sample data represents (live mode) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare the workstation.**

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r scripts/requirements.txt
python3 -m json.tool data/interfaces.json > /dev/null && echo "valid JSON"
```

`json.tool` is a quick validity check — a missing comma or a trailing comma makes it fail with a line number.

**Task 2 — Read JSON by hand.** Open `data/interfaces.json` and answer on paper:

| Question | Answer to find |
|---|---|
| What is the top-level key and why does it contain a colon? | `ietf-interfaces:interfaces` = YANG module + container |
| Which JSON type holds the interfaces? | An **array** (`[...]`) — a YANG *list* keyed by `name` |
| What type is `"enabled"`? `"speed"` in the state file? | Boolean `true/false`; a **string** — YANG 64-bit integers are encoded as JSON strings |
| What does `"ietf-ip:ipv6": {}` mean? | An empty object: the container exists but has no data |
| How do you reach the first IPv4 address of GigabitEthernet2? | `data["ietf-interfaces:interfaces"]["interface"][1]["ietf-ip:ipv4"]["address"][0]["ip"]` |

The same information in YAML (compare the syntax — indentation instead of braces, `-` for list items):

```yaml
ietf-interfaces:interfaces:
  interface:
    - name: GigabitEthernet2
      enabled: true
      ietf-ip:ipv4:
        address:
          - ip: 10.0.10.1
            netmask: 255.255.255.0
```

**Task 3 — Explore in the Python REPL.**

```python
import json
data = json.load(open("data/interfaces.json"))
ifaces = data["ietf-interfaces:interfaces"]["interface"]
[i["name"] for i in ifaces]                       # list comprehension over a JSON array
{i["name"]: i["enabled"] for i in ifaces}         # dict keyed by the YANG list key
ifaces[2].get("description", "")                  # .get() avoids KeyError for optional leaves
```

**Task 4 — Run the interface report.** `python3 scripts/parse_interfaces.py`. Read the code: `join()` uses the interface
**name** (the YANG list key) to match configuration and state records; `find_issues()` turns raw values into findings. The
script exits with code 1 when it finds an issue (`echo $?`), so a scheduler or pipeline can alert on it.
Then run `--format json` and pipe the result to `python3 -m json.tool` — the script now *produces* structured data.

**Task 5 — Validate the YAML inventory.** `python3 scripts/inventory_report.py`. It reports a data problem (exit code 1).
Fix `data/inventory.yaml` so that the report is clean — decide which value is wrong using the addressing standard
(management VLAN 99, `10.<site>.99.0/24`). Then convert: `python3 scripts/inventory_report.py --json > /tmp/inventory.json`.
Always load YAML with `yaml.safe_load` — `yaml.load` without a safe loader can construct arbitrary Python objects.

**Task 6 — Extend a script (exercise).** Add one check to `find_issues()`: flag an interface whose `description` is empty,
and one to `validate()`: flag a device without any `interfaces`. Re-run `ruff check scripts/` to keep the code clean.

**Task 7 — Optional: live data.** Build R1 from `configs/final/R1.cfg` (or use a DevNet sandbox), then:

```bash
export RESTCONF_HOST=10.0.99.1 RESTCONF_USER=netadmin
read -rs RESTCONF_PASSWORD && export RESTCONF_PASSWORD      # typed, not stored in history
export RESTCONF_VERIFY=false                                # lab only: self-signed router certificate
python3 scripts/parse_interfaces.py --live
```

Compare the live output with the sample — the parser does not change, only the data source does. That separation is the
core idea of model-driven automation.

## 9. Verification

| Check | Expected |
|---|---|
| `python3 -m json.tool data/interfaces-state.json` | Pretty-printed output, exit code 0 |
| `python3 scripts/parse_interfaces.py; echo $?` | 4 rows, GigabitEthernet2 flagged, exit code 1 |
| `python3 scripts/parse_interfaces.py --format json \| python3 -m json.tool` | Valid JSON list of 4 objects |
| `python3 scripts/inventory_report.py; echo $?` (before fix) | 2 problems for BR1-SW1, exit code 1 |
| Same after your fix | `5 devices, 0 problem(s)`, exit code 0 |
| `ruff check scripts/` | `All checks passed!` |

## 10. Expected Output

Representative output from the sample data:

```text
$ python3 scripts/parse_interfaces.py
Interface          IPv4               Admin  Oper   Issues
----------------------------------------------------------
GigabitEthernet1   10.0.99.1/24       up     up     ok
GigabitEthernet2   10.0.10.1/24       up     down   enabled but operationally down (cable, far end, speed/duplex); errors in=37 out=0
GigabitEthernet3   -                  down   down   ok
Loopback0          10.0.0.1/32        up     up     ok
```

```text
$ python3 scripts/inventory_report.py
Site BR1:
  BR1-R1     10.1.99.1      iosv      branch-edge  2 interfaces
  BR1-SW1    10.0.99.11     iosvl2    access       2 interfaces
Site HQ:
  R1         10.0.99.1      cat8000v  wan-edge     3 interfaces
  R2         10.0.99.2      iosv      wan-edge     2 interfaces
  SW1        10.0.99.11     iosvl2    access       3 interfaces
INVALID: BR1-SW1: mgmt_ip 10.0.99.11 already used by SW1
INVALID: BR1-SW1: mgmt_ip 10.0.99.11 is outside site BR1 subnet 10.1.99.0/24
5 devices, 2 problem(s)
```

## 11. Troubleshooting Scenarios

**Fault A — Invalid JSON**

- *Break it:* in a copy of `data/interfaces.json`, add a comma after the last element of the `interface` array.
- *Symptoms:* `json.decoder.JSONDecodeError: Expecting value: line N column M` pointing just after the comma.
- *Root cause:* JSON forbids trailing commas, comments and single quotes (all common when editing by hand).
- *Fix:* remove the comma; validate files with `python3 -m json.tool` before using them.

**Fault B — YAML indentation and types**

- *Break it:* indent `mgmt_ip` of one device by one extra space, or write `mgmt_ip: 10.0.99.011`.
- *Symptoms:* a `yaml.scanner.ScannerError` or `yaml.parser.ParserError` naming the line for the indentation error; for the second, the
  validator reports `invalid mgmt_ip` because the leading zero makes it an invalid address string.
- *Root cause:* YAML structure is defined by indentation (spaces only, never tabs); values are typed by their appearance.
- *Fix:* consistent 2-space indentation; quote values that must stay strings; run `yamllint` on data files.

**Fault C — KeyError on optional data**

- *Break it:* change `cfg.get("description", "")` in `join()` to `cfg["description"]` and remove the `description` of
  GigabitEthernet3 from a copy of the data.
- *Symptoms:* `KeyError: 'description'`.
- *Root cause:* YANG leaves that are not configured are **omitted** from the JSON, not sent as empty strings.
- *Fix:* use `.get()` with a default for optional leaves; index directly only for mandatory keys such as the list key `name`.

**Fault D — Live mode authentication or TLS failure**

- *Symptoms:* `HTTP 401 Unauthorized`, or `SSLError: certificate verify failed`.
- *Fix:* check `RESTCONF_USER`/`RESTCONF_PASSWORD` and `ip http authentication local`; for the self-signed lab certificate either
  export the router certificate and set `RESTCONF_VERIFY=/path/router.pem`, or use `RESTCONF_VERIFY=false` in the lab only.

## 12. Final Solution

- Corrected inventory: BR1-SW1 `mgmt_ip: 10.1.99.11` (unique and inside 10.1.99.0/24).
- `parse_interfaces.py` reports GigabitEthernet2 as *enabled but operationally down* with input errors — a physical-layer
  finding produced entirely from structured data.
- Exercise solution sketch (Task 6): in `find_issues()` add `if not row["description"]: issues.append("no description")`;
  in `validate()` add `if not dev.get("interfaces"): errors.append(f"{label}: no interfaces listed")`.

Files: [parse_interfaces.py](scripts/parse_interfaces.py) · [inventory_report.py](scripts/inventory_report.py) ·
[R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- JSON: objects `{}`, arrays `[]`, strings in double quotes, numbers, `true/false/null`. YAML: the same data model with
  indentation, `key: value` and `- item`; YAML is a superset of JSON.
- YANG defines the structure; JSON/XML are only encodings of it. Module prefixes (`ietf-interfaces:`) tell you which model a key belongs to.
- Configuration and operational state are separate trees — join them by the list key.
- Validate data before you act on it, and return meaningful exit codes; that is what makes a script usable in a pipeline.
- Credentials come from the environment or a prompt, never from the code or the repository.

### References

- RFC 8259 — The JavaScript Object Notation (JSON) Data Interchange Format: <https://www.rfc-editor.org/rfc/rfc8259>
- RFC 8343 — A YANG Data Model for Interface Management (ietf-interfaces): <https://www.rfc-editor.org/rfc/rfc8343>
- RFC 7951 — JSON Encoding of Data Modeled with YANG: <https://www.rfc-editor.org/rfc/rfc7951>
- YAML 1.2 specification: <https://yaml.org/spec/1.2.2/>
- Python `json` module: <https://docs.python.org/3/library/json.html>

## 14. Cleanup and Reset

1. **Restore the sample data** if you edited it for the exercises: keep your changes in a copy, or restore the originals from
   version control (`git checkout -- data/`).
2. **Remove generated files:** `rm -f /tmp/inventory.json` and any copies made for the fault exercises.
3. **Environment:** `unset RESTCONF_HOST RESTCONF_USER RESTCONF_PASSWORD RESTCONF_VERIFY`; `deactivate` and `rm -rf .venv`
   if the virtual environment is no longer needed.
4. **Optional router:** stop, wipe and delete the CML lab or delete the GNS3/EVE-NG project (GNS3: GUI or the **Delete**
   button of `python3 tools/gns3_launcher.py`); for a DevNet sandbox, release the reservation.
