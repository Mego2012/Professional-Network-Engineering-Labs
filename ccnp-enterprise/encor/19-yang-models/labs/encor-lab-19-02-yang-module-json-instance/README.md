# Lab 19-02 — YANG Fundamentals: Read a Module, Interpret the Tree, Write and Validate JSON

| Item | Value |
|---|---|
| Lab ID | `encor-lab-19-02-yang-module-json-instance` |
| Track / Module | CCNP ENCOR — [19 YANG Models](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Any host with Python 3.10+ and pyang (offline); optional CML, EVE-NG or GNS3 for Task 7 step 4 |
| Requirements | Python 3.10+, pyang 2.6+, pytest — all free; optional Catalyst 9000V 17.12+ (CML reference image or own licence) — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.3 Principles and benefits of a data modeling language (YANG); 6.2 Construct valid JSON-encoded files |
| Validation status | Static review — module passes `pyang --lint`; checker, renderer and 9 pytest tests run offline and pass `ruff`; optional switch step not run |

## 1. Objective

- Explain what a YANG module defines (structure, types, constraints, defaults) and why that makes configuration data
  machine-checkable and tool-independent.
- Read the statements `module`, `namespace`, `prefix`, `import`, `revision`, `typedef`, `container`, `presence`,
  `list` + `key`, `leaf`, `leaf-list`, `type` with `range`/`length`/`pattern`/`enumeration`, `mandatory`, `default`.
- Interpret a `pyang -f tree` diagram symbol by symbol.
- Write an RFC 7951 JSON instance document by hand and validate it against the model; fix invalid instances.
- Derive RESTCONF data-resource paths from the model and see the same data rendered as IOS XE CLI.

## 2. Scenario

The campus team keeps VLAN plans in spreadsheets, and every engineer types them differently. The architect proposes a
small YANG model as the single contract: plans are written as JSON that must validate against the model before any
tool (a renderer, RESTCONF or a controller) may use them. You will learn to read that model, write a plan that
passes, and explain to the team which errors the model now catches automatically.

## 3. Required Devices

| Device | Role | Software | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Workstation | Python 3.10+, pyang 2.6+ (ships the IETF modules such as `ietf-inet-types`), pytest | 1 | Yes |
| SW1 | Optional target for the rendered configuration (Task 7 step 4) | Catalyst 9000V 17.12+ | 1 | CML reference image or own licence; not on CML-Free |

Tasks 1–8 need no network device. Lab [19-01](../encor-lab-19-01-yang-pyang-models-xpath/README.md) and Lab 19-03 work with the
models an IOS XE device actually implements.

```bash
cd ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-02-yang-module-json-instance
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
```

## 4. Topology

```mermaid
flowchart LR
    Y["models/campus-vlans.yang"] -- "pyang --lint / -f tree" --> T["tree diagram"]
    J["instances/*.json<br/>(RFC 7951)"] --> V["scripts/yang_json_check.py<br/>(pyang schema tree)"]
    Y --> V
    V -- "VALID" --> R["scripts/render_ios.py"] --> C["IOS XE VLAN / SVI config"]
    V -- "INVALID" --> E["path + reason per error"]
```

## 5. IP Addressing Table

Not applicable to a network — the addresses below are **data** inside the reference instance:

| VLAN | Gateway | Prefix length |
|---|---|---|
| 10 USERS | 10.0.10.1 | 24 |
| 20 VOICE | 10.0.20.1 | 24 |
| 99 MGMT | 10.0.99.1 | 24 |
| 666 BLACKHOLE | — (suspended) | — |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports (in the instance) |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | GigabitEthernet1/0/5, GigabitEthernet1/0/6 |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | — |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | — |
| 666 | BLACKHOLE | — | — | — (state suspend) |

These VLANs are model data; Task 7 renders them as configuration, and the optional step 4 applies it to SW1.
SW1 management (optional): GigabitEthernet0/0 in `Mgmt-vrf`, 192.168.255.11/24, link to AUTOMATION eth0.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [models/campus-vlans.yang](models/campus-vlans.yang) | Teaching module (passes `pyang --lint`) |
| [instances/hq-campus.json](instances/hq-campus.json) | Reference instance (solution for Task 4) |
| `instances/broken/01…05-*.json` | Five syntactically valid JSON files that violate the model |
| [scripts/yang_json_check.py](scripts/yang_json_check.py) | Instance checker built on pyang's schema tree and type checker |
| [scripts/render_ios.py](scripts/render_ios.py) | Validates, then renders IOS XE configuration |
| [tests/test_19_02_yang_json.py](tests/test_19_02_yang_json.py) | 9 offline tests |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | Optional: SW1 with the rendered configuration (Task 7 step 4) |

## 8. Implementation Steps

**Task 1 — Read the module.** Open `models/campus-vlans.yang` and answer:

1. What are the module name, namespace and prefix, and where would each appear (file name, XML `xmlns`, JSON member
   name, XPath)?
2. Which module is imported and which of its types is used?
3. What does `typedef vlan-id` add compared with writing `type uint16 { range "1..4094"; }` in place?
4. Which leaves are `mandatory`, which have a `default`, and what is the difference for someone writing data?
5. Why does `campus` have a `presence` statement? (Hint: read its text, then remove it temporarily and run Task 2.)

**Task 2 — Lint and draw the tree.**

```bash
pyang --lint models/campus-vlans.yang && echo LINT-OK
pyang -f tree models/campus-vlans.yang
pyang -f tree --tree-path /campus/vlan models/campus-vlans.yang
pyang -f sample-xml-skeleton --sample-xml-skeleton-doctype=config models/campus-vlans.yang
```

Fill in the meaning of every symbol you see: `+--rw`, `!` after `campus`, `*` after `vlan` and `member-ports`,
`[id]`, `?` after a leaf name, a type shown as `vlan-id` or `inet:ipv4-address` instead of a built-in type.

**Task 3 — Model vs encoding.** Compare the XML skeleton with the JSON instance in
`instances/hq-campus.json`. Note: where the namespace appears in XML (`xmlns` on `campus`) vs JSON
(`"campus-vlans:campus"`), that a list is repeated elements in XML but a JSON array, and that a leaf-list is a JSON
array of scalars.

**Task 4 — Write your own instance.** Without copying the reference, create `/tmp/br1-campus.json` for site `BR1`:
STP mode `mst` with priority `28672`; VLAN 10 `USERS` with gateway `10.1.10.1/24`, DHCP snooping on, ports
`GigabitEthernet1/0/1` and `GigabitEthernet1/0/2`; VLAN 99 `MGMT` with gateway `10.1.99.1/24`. Validate:

```bash
python3 scripts/yang_json_check.py -m models/campus-vlans.yang /tmp/br1-campus.json
```

Repeat until it prints `VALID`. Then check that you did not invent members: every member name must appear in the
Task 2 tree.

**Task 5 — Diagnose five invalid instances.** For each file predict the errors from the model, then run:

```bash
python3 scripts/yang_json_check.py -m models/campus-vlans.yang instances/broken/*.json
```

Record each error class: unqualified top-level member; JSON types (`"10"` vs `10`, `"yes"` vs `true`, scalar vs
array for a leaf-list); range, length/pattern and enumeration violations (including the `ietf-inet-types` pattern
for `10.0.30.256`); duplicate or missing list keys and missing mandatory leaves; unknown and wrongly qualified
members. Copy each to `/tmp/fixed/` and correct it until it validates.

**Task 6 — Derive RESTCONF paths.** Using the tree, write the RESTCONF URI (RFC 8040) that would read:
(a) the whole campus container, (b) VLAN 20 only, (c) the name of VLAN 20, (d) the member ports of VLAN 10.
Remember list keys go after `=` and the top level is module-qualified. Check yourself in section 10.

**Task 7 — See the benefit: one model, many consumers.**

```bash
python3 scripts/render_ios.py instances/hq-campus.json
python3 scripts/render_ios.py instances/broken/03-ranges-patterns-enums.json; echo "exit=$?"
python3 scripts/render_ios.py /tmp/br1-campus.json
```

The renderer refuses invalid data before generating anything. Write three sentences for your team on the benefits
of YANG you have just observed (validation before deployment, one contract for many tools, vendor-neutral
encodings XML/JSON) and one limitation (the checker does not evaluate `must`/`when`; see Lab 19-03).

Step 4 (optional, Catalyst 9000V): paste the rendered output into SW1 in configuration mode (or load
[configs/final/SW1.cfg](configs/final/SW1.cfg), replacing `CHANGE_ME_LAB_ONLY`) and verify that the device agrees with
the model data: `show vlan brief` (10, 20, 99 active; 666 `suspended`), `show ip interface brief | include Vlan`,
`show ip dhcp snooping | include VLANs`, `show spanning-tree summary | include mode`.

**Task 8 — Tests.** `python3 -m pytest -q tests` and `ruff check scripts tests` must pass.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Module is well formed | `pyang --lint models/campus-vlans.yang` | No output, exit 0 |
| Tree interpreted | Task 2 notes vs section 10 | All symbols correct |
| Own instance valid | `yang_json_check.py ... /tmp/br1-campus.json` | `VALID` |
| Broken instances diagnosed and fixed | `yang_json_check.py ... /tmp/fixed/*.json` | Every file `VALID` |
| RESTCONF paths | Task 6 vs section 10 | Four correct URIs |
| Renderer guards the device | Task 7 | Config for valid data; `exit=1` for invalid data |
| Tests | `python3 -m pytest -q tests` | `9 passed` |

## 10. Expected Output

`pyang -f tree models/campus-vlans.yang`:

```text
module: campus-vlans
  +--rw campus!
     +--rw site    string
     +--rw stp
     |  +--rw mode?       enumeration
     |  +--rw priority?   uint16
     +--rw vlan* [id]
        +--rw id               vlan-id
        +--rw name             vlan-name
        +--rw status?          enumeration
        +--rw gateway?         inet:ipv4-address
        +--rw prefix-length?   uint8
        +--rw dhcp-snooping?   boolean
        +--rw member-ports*    string
```

Checker on broken file 03 (representative):

```text
../instances/broken/03-ranges-patterns-enums.json: INVALID
  /campus-vlans:campus/stp/mode: value "pvst": enum not defined
  /campus-vlans:campus/vlan[id=4095]/id: value 4095: range error for range defined at campus-vlans.yang:27
  /campus-vlans:campus/vlan[id=30]/name: value "GUEST WIFI": pattern mismatch for pattern defined at campus-vlans.yang:36
  /campus-vlans:campus/vlan[id=30]/gateway: value "10.0.30.256": pattern mismatch for pattern defined at ietf-inet-types.yang:198
  /campus-vlans:campus/vlan[id=30]/prefix-length: value 31: range error for range defined at campus-vlans.yang:120
```

<details><summary>Task 1, 2 and 6 answers</summary>

- Module `campus-vlans`, namespace `urn:example:yang:campus-vlans`, prefix `cv`. File name `campus-vlans.yang`; XML
  `xmlns="urn:example:yang:campus-vlans"`; JSON uses the **module name** (`campus-vlans:campus`), XPath uses the prefix
  (`/cv:campus/cv:vlan`).
- `ietf-inet-types`, type `inet:ipv4-address`.
- A typedef names a constrained type once and reuses it; documentation and tree show the meaningful name.
- Mandatory: `site`, `name` (and the key `id`, which is always required). Defaults: `stp/mode` (rapid-pvst),
  `stp/priority` (32768), `status` (active), `dhcp-snooping` (false) — a default applies when the leaf is absent, so
  the writer may omit it; a mandatory leaf must always be written.
- Without `presence`, the mandatory `site` makes the top-level container itself mandatory, which RFC 8407 forbids
  for top-level nodes (pyang --lint reports it). With presence, the container's existence carries meaning and `!`
  appears in the tree.
- Symbols: `rw` configuration data; `!` presence container; `*` list or leaf-list; `[id]` list key; `?` optional leaf;
  typedef names are shown instead of the base type.
- RESTCONF: (a) `/restconf/data/campus-vlans:campus` (b) `/restconf/data/campus-vlans:campus/vlan=20`
  (c) `/restconf/data/campus-vlans:campus/vlan=20/name` (d) `/restconf/data/campus-vlans:campus/vlan=10/member-ports`.

</details>

## 11. Troubleshooting Scenarios

**Fault A — `pyang` cannot find an imported module.**
*Break it:* change `import ietf-inet-types` to `import ietf-inet-type` and run `pyang --lint`.
*Symptom:* `campus-vlans.yang:6: error: module "ietf-inet-type" not found in search path`.
*Diagnose:* `pyang --verbose` lists the search path; `ls /usr/local/share/yang/modules/ietf` (location varies with the
installation) shows which IETF modules are available.
*Fix:* correct the module name or add the directory with `-p`.

**Fault B — A valid-looking JSON file is rejected with `unknown member`.**
*Break it:* qualify a nested member that is in the same module: `"campus-vlans:stp"` inside `campus`.
*Symptom:* `unknown member (did you mean 'stp'?)`.
*Diagnose:* RFC 7951 section 4 — qualify only top-level members and members whose module differs from the parent's.
*Fix:* use the simple name `"stp"`. (In Lab 19-03 an augmenting module's members **must** be qualified.)

**Fault C — Range error that "should" be legal.**
*Break it:* set a VLAN `prefix-length` to `31` for a point-to-point SVI.
*Symptom:* `range error for range defined at campus-vlans.yang:...`.
*Diagnose:* the model, not the engineer, decides what is legal; read the `range "8..30"` statement.
*Fix:* either use /30, or change the model — which is a **model change** that needs a new revision (Lab 19-03 checks
such changes with `pyang --check-update-from`).

## 12. Final Solution

Reference instance: [instances/hq-campus.json](instances/hq-campus.json). The fixed broken files contain: (01) the
top-level member `"campus-vlans:campus"`; (02) numbers `24576` and `10`, `true`, and `["GigabitEthernet1/0/5"]`;
(03) `mst` or `rapid-pvst`, a VLAN id ≤ 4094, `GUEST_WIFI`, a gateway such as `10.0.30.1` and a prefix length ≤ 30;
(04) a `site`, unique ids, an `id` for PRINTERS (for example 40 → change the existing 40 entry or use 41) and a `name`
for VLAN 40; (05) `name` only, no `ip-address`, and `"stp"` unqualified.

## 13. Lessons Learned

- YANG describes data, not a protocol: the same model is encoded as XML (NETCONF) or JSON (RESTCONF, RFC 7951).
- The tree diagram is the fastest way to read a model; learn its symbols.
- A model moves error detection from the device (or the outage) to the moment data is written.
- JSON encoding rules are part of the contract: numbers vs strings, module-qualified names, arrays for lists.
- Model constraints (`range`, `pattern`, `mandatory`, keys) are policy; changing them is a versioned model change.

## 14. Cleanup and Reset

```bash
rm -rf /tmp/br1-campus.json /tmp/fixed
git checkout -- models/ instances/        # if you edited the module (Task 1 question 5) or instances
deactivate && rm -rf .venv
```

No device or emulator project was used.
