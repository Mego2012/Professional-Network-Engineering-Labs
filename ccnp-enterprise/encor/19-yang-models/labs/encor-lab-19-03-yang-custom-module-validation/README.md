# Lab 19-03 — YANG Advanced: Augment, Deviation, Features, must and Safe Model Revisions

| Item | Value |
|---|---|
| Lab ID | `encor-lab-19-03-yang-custom-module-validation` |
| Track / Module | CCNP ENCOR — [19 YANG Models](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Any Python 3.10+ host with pyang (Tasks 1–7); CML, EVE-NG, GNS3 or a DevNet sandbox for optional Task 8 |
| Requirements | Python 3.10+, pyang 2.6+, pytest (free); optional Catalyst 8000V 17.9+ (CML reference image, own licence or free DevNet sandbox) with ncclient — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.3 Principles and benefits of YANG; 6.2 Construct valid JSON-encoded files |
| Validation status | Static review — all modules pass `pyang --lint`; checker and 10 pytest tests run offline and pass `ruff`; Task 8 not run against a device |

## 1. Objective

- Explain how YANG stays **extensible without editing other people's modules**: `augment`, `grouping`/`uses`,
  `feature`/`if-feature` and `deviation`, and why each exists.
- Write an augmenting module and a deviation module, lint them, and read the combined tree.
- Construct JSON instances for a base + augment schema, with correct namespace qualification of augmented members,
  and validate them under different feature and deviation sets.
- Evaluate a `must` constraint and recognise which constraints a given validator does not check.
- Decide whether a model change is backward compatible (RFC 7950 section 11) and prove it with
  `pyang --check-update-from`.
- Read the features and deviations a real IOS XE device announces, and explain their effect on automation.

## 2. Scenario

The campus VLAN model from Lab 19-02 is now used by three teams. The QoS team needs per-VLAN trust settings, an
old access-switch platform cannot support every leaf, private VLANs exist only on some hardware, and the data team
wants to tidy the model in a new revision. Your job as model owner is to let each team extend or restrict the model
without breaking existing data and tools — and to reject the revision that would.

## 3. Required Devices

| Device | Role | Image / software | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | YANG workstation, NETCONF client | Ubuntu 22.04/24.04, Python 3.10+, pyang 2.6+, pytest; ncclient for Task 8 | 1 | Yes |
| R1 | Optional NETCONF server (Task 8) | Catalyst 8000V 17.9+ | 1 | CML reference image or own licence; free Cisco DevNet IOS XE sandbox; not available on CML-Free |

```bash
cd ccnp-enterprise/encor/19-yang-models/labs/encor-lab-19-03-yang-custom-module-validation
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
IETF=$(python3 -c "import pyang,pathlib;p=pathlib.Path(pyang.__file__).parents[4]/'share/yang/modules/ietf';print(p if p.is_dir() else '/usr/share/yang/modules/ietf')")
ls "$IETF/ietf-inet-types.yang"     # pyang ships the IETF modules; adjust IETF if your install differs
```

## 4. Topology

```mermaid
flowchart TB
    B["campus-vlans@2027-03-01<br/>feature private-vlan"] -- "augment /cv:campus/cv:vlan" --- Q["campus-vlans-qos<br/>grouping trust-settings + must"]
    B -- "deviation (replace range, not-supported)" --- D["campus-vlans-legacy-sw-deviations"]
    P["previous/campus-vlans@2026-12-01"] -- "pyang --check-update-from" --> B
    P -- "pyang --check-update-from" --> X["candidates/breaking/campus-vlans.yang"]
    A["AUTOMATION 10.0.99.50"] -- "NETCONF 830 (optional)" --> R1["R1 Cat8000V Gi1 10.0.99.11"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTOMATION | eth0 | 10.0.99.50/24 | NETCONF client (Task 8) |
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management, NETCONF over SSH port 830 |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |

## 6. VLAN Table

Not applicable to the topology. The VLANs in `instances/*.json` (10 USERS, 20 VOICE, 300 PVLAN-PRIMARY,
2000 LAB-EXTENDED, 30 GUEST, 40 PRINTERS) are model data used to test the schema combinations.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [models/campus-vlans.yang](models/campus-vlans.yang) | Revision 2027-03-01: adds `feature private-vlan` and `description` (compatible) |
| [models/previous/campus-vlans@2026-12-01.yang](models/previous/campus-vlans@2026-12-01.yang) | Previous revision (as in Lab 19-02) |
| [models/candidates/breaking/campus-vlans.yang](models/candidates/breaking/campus-vlans.yang) | A rejected candidate with three illegal changes |
| [models/campus-vlans-qos.yang](models/campus-vlans-qos.yang) | Augment + grouping + `must` |
| [models/campus-vlans-legacy-sw-deviations.yang](models/campus-vlans-legacy-sw-deviations.yang) | Platform deviations |
| [instances/hq-qos.json](instances/hq-qos.json), [instances/qos-problems.json](instances/qos-problems.json) | Instances for Tasks 3–5 |
| [scripts/yang_instance_check.py](scripts/yang_instance_check.py) | Lab 19-02 checker extended with deviations, features and simple `must` evaluation |
| [scripts/capabilities_report.py](scripts/capabilities_report.py), [scripts/fixtures/hello-capabilities-sample.txt](scripts/fixtures/hello-capabilities-sample.txt) | NETCONF hello analysis (offline sample or live) |
| [tests/test_19_03_yang_advanced.py](tests/test_19_03_yang_advanced.py) | 10 offline tests |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Optional Catalyst 8000V with `netconf-yang` |

## 8. Implementation Steps

**Task 1 — Diff the revisions.** `diff models/previous/campus-vlans@2026-12-01.yang models/campus-vlans.yang`.
List every change and classify it with RFC 7950 section 11 (allowed: new optional nodes, new features, new revision
statement, new enum values, relaxed ranges; not allowed: removed nodes, narrowed ranges or patterns, new mandatory
nodes, changed types or keys). Then prove your verdict:

```bash
pyang --check-update-from models/previous/campus-vlans@2026-12-01.yang -P "$IETF" models/campus-vlans.yang && echo COMPATIBLE
pyang --check-update-from models/previous/campus-vlans@2026-12-01.yang -P "$IETF" models/candidates/breaking/campus-vlans.yang
```

Explain each error the second command reports and how the data team could reach its goal compatibly (deprecate
instead of remove — `status deprecated`; add `owner` as optional with a default; keep the wider range and validate the
narrower one in tooling, or publish a new module).

**Task 2 — Read the augment and the deviation.** Lint both modules and draw the combined trees:

```bash
pyang --lint -p models models/campus-vlans-qos.yang models/campus-vlans-legacy-sw-deviations.yang && echo LINT-OK
pyang -f tree -p models models/campus-vlans.yang models/campus-vlans-qos.yang
pyang -f tree -p models --deviation-module models/campus-vlans-legacy-sw-deviations.yang -F campus-vlans: models/campus-vlans.yang
```

In the first tree identify the `cvq:` prefix on augmented nodes and the `{private-vlan}?` marker. In the second,
note what disappeared (`member-ports` by deviation, `private-vlan` because `-F campus-vlans:` enables no features) and
how the `id` type changed from `vlan-id` to `uint16` (deviate replace).

**Task 3 — Construct instances for the extended schema.** Write `/tmp/br1-qos.json` for site `BR1` with VLAN 10
`USERS` (QoS trust `dscp`, policy `ACCESS-IN`), VLAN 20 `VOICE` (trust `cos`, no policy) and VLAN 300 as private-VLAN
`primary`. Augmented members are qualified with the **augmenting module's** name (`"campus-vlans-qos:qos"`); members
inside it are not. Validate:

```bash
cd scripts
python3 yang_instance_check.py -m ../models/campus-vlans.yang -m ../models/campus-vlans-qos.yang /tmp/br1-qos.json ../instances/hq-qos.json
```

**Task 4 — must and its limits.** Validate `../instances/qos-problems.json` with the same command. Explain the three
errors: an unqualified augmented member, a `must` that is false because `trust` takes its **default** `untrusted`,
and a pattern violation in the grouping. Then read the checker's docstring and list which constraints it does not
evaluate (other `must`/`when` forms, leafref targets, identityref bases, min/max-elements, `unique`). For full
validation in production you would use libyang's `yanglint` or let the device validate with NETCONF
`<validate>` on the candidate datastore.

**Task 5 — Same data, different devices.** Validate `../instances/hq-qos.json` three ways and explain each result:

```bash
M="-m ../models/campus-vlans.yang -m ../models/campus-vlans-qos.yang"
python3 yang_instance_check.py $M ../instances/hq-qos.json                                   # full-featured platform
python3 yang_instance_check.py $M --exclude-feature campus-vlans:private-vlan ../instances/hq-qos.json
python3 yang_instance_check.py $M --deviation ../models/campus-vlans-legacy-sw-deviations.yang \
        --exclude-feature campus-vlans:private-vlan ../instances/hq-qos.json                 # legacy switch
```

Produce `/tmp/legacy-sw.json`: the largest subset of `hq-qos.json` that is valid for the legacy switch, and validate it
with the third command.

**Task 6 — Extend the augment.** Add a leaf `queue-limit` (`uint32`, `range "64..8192"`, `units "packets"`) to the
grouping and a `must "../trust = 'dscp'"` with an `error-message` on it. Lint, re-run Task 3, add
`"queue-limit": 512` to VLAN 10 and VLAN 20 in `/tmp/br1-qos.json`, and confirm that VLAN 20 now fails the new `must`.
Run `pyang --check-update-from` for the QoS module against a copy you saved before the change: adding an optional leaf
is compatible.

**Task 7 — Tests.** `python3 -m pytest -q tests` and `ruff check scripts tests` must pass (restore Task 6 changes
first, or update the tests to match them).

**Task 8 (optional, live) — What does the device implement?** Apply [configs/final/R1.cfg](configs/final/R1.cfg)
(replace `CHANGE_ME_LAB_ONLY`), then:

```bash
ssh-keyscan -p 830 10.0.99.11 >> ~/.ssh/known_hosts
export LAB_NET_USER=netadmin
read -rsp "NETCONF password: " LAB_NET_PASSWORD && export LAB_NET_PASSWORD
pip install ncclient
python3 scripts/capabilities_report.py --live 10.0.99.11 --module ietf > /tmp/r1-caps.json
python3 -c "import json;d=json.load(open('/tmp/r1-caps.json'));print(json.dumps(d['modules_with_deviations'],indent=2))"
```

Pick one deviation module the device lists for `ietf-ip` or `openconfig-interfaces`, download it with
`get_schema.py` from Lab 19-01 (or from the YangModels repository for your release), and run
`pyang -f tree --deviation-module <file> <base-module>` to see which nodes the device does not support. Offline, run
the same report on the representative sample: `python3 scripts/capabilities_report.py --module ietf`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Revision is compatible | Task 1 first command | `COMPATIBLE` |
| Breaking candidate rejected | Task 1 second command | `illegally removed`, `illegally restricted`, `mandatory node owner is illegally added` |
| Modules lint clean | Task 2 | `LINT-OK` |
| Extended-schema instance | Task 3 | `/tmp/br1-qos.json: VALID` |
| must evaluated with default | Task 4 | VLAN 30 error `must "../trust != 'untrusted'" is false - A policy needs ...` |
| Device-dependent validity | Task 5 | Full: `VALID`; no feature: `private-vlan: unknown member`; legacy: plus `member-ports` and `2000 ... range error`; `/tmp/legacy-sw.json: VALID` |
| Extension works | Task 6 | VLAN 20 fails the new `must`; QoS module update compatible |
| Tests | `python3 -m pytest -q tests` | `10 passed` |
| Device capabilities (optional) | Task 8 | JSON listing features and `deviations=` modules |

## 10. Expected Output

Task 1, breaking candidate (representative):

```text
models/candidates/breaking/campus-vlans.yang:95: error: the leaf 'gateway', defined at models/previous/campus-vlans@2026-12-01.yang:113 is illegally removed
models/candidates/breaking/campus-vlans.yang:156: error: the range has been illegally restricted (RFC 7950: sec. 11, p5, bullet 3)
models/candidates/breaking/campus-vlans.yang:162: error: the mandatory node owner is illegally added
```

Task 4 and Task 5:

```text
../instances/qos-problems.json: INVALID
  /campus-vlans:campus/vlan[id=10]/qos: unknown member (did you mean 'campus-vlans-qos:qos'?)
  /campus-vlans:campus/vlan[id=30]/campus-vlans-qos:qos/policy-name: must "../trust != 'untrusted'" is false - A policy needs a trusted marking (cos or dscp).
  /campus-vlans:campus/vlan[id=40]/campus-vlans-qos:qos/policy-name: value "printers": pattern mismatch for pattern defined at campus-vlans-qos.yang:50

../instances/hq-qos.json: INVALID            (legacy switch, no private-vlan feature)
  /campus-vlans:campus/vlan[id=10]/member-ports: unknown member
  /campus-vlans:campus/vlan[id=300]/private-vlan: unknown member
  /campus-vlans:campus/vlan[id=2000]/id: value 2000: range error for range defined at campus-vlans-legacy-sw-deviations.yang:31
```

Offline capability report (excerpt from the representative sample):

```json
"modules_with_deviations": {
  "ietf-interfaces": ["cisco-xe-ietf-interfaces-deviation"],
  "ietf-ip": ["cisco-xe-ietf-ip-deviation"],
  "openconfig-interfaces": ["cisco-xe-openconfig-interfaces-deviation"]
}
```

## 11. Troubleshooting Scenarios

**Fault A — The augment does not load.**
*Break it:* lint the QoS module without the search path: `pyang --lint models/campus-vlans-qos.yang`.
*Symptom:* `models/campus-vlans-qos.yang:6: error: module "campus-vlans" not found in search path`.
*Diagnose:* pyang searches the current directory, every `-p` directory (recursively), `$YANG_MODPATH` and its
bundled IETF modules. Because the search is recursive, `-p models` also sees `models/previous/` — which is why the
import pins `revision-date 2027-03-01`: without it an old revision could satisfy the import.
*Fix:* `pyang --lint -p models models/campus-vlans-qos.yang`; keep `revision-date` on imports of modules you version.

**Fault B — Deviation target not found.**
*Break it:* change the first deviation target to `/cv:campus/cv:vlans/cv:id`.
*Symptom:* pyang reports that the node `vlans` is not found in module `campus-vlans`.
*Diagnose:* `pyang -f tree --tree-path /campus/vlan models/campus-vlans.yang` shows the correct schema path.
*Fix:* use the exact schema node path with prefixes from the deviation module's own `import`.

**Fault C — An "innocent" edit breaks compatibility.**
*Break it:* in `models/campus-vlans.yang` insert `enum unknown { description "Not yet decided."; }` **between**
`rapid-pvst` and `mst`, and change the `default` of `stp/priority` to `"4096"`.
*Symptom:* `pyang --check-update-from ...` reports
`the value for enum 'mst', has changed from 1 to 2 (RFC 7950: sec. 11, p5, bullet 1)` and
`the default '4096' is illegally changed from '32768'`.
*Diagnose:* enums without explicit `value` are numbered in order, so inserting one renumbers the rest; a changed
default silently changes the behaviour of every instance that omitted the leaf.
*Fix:* append new enums at the end (or give explicit `value` statements) and never change a default in place.

**Fault D — Feature mismatch between model and device.**
*Break it:* run Task 5's second command but send the instance to a device that does not announce the feature.
*Symptom:* the device rejects `private-vlan` (on NETCONF an `<rpc-error>` with `unknown-element`), while validation
against the full model passed.
*Diagnose:* compare `features=` in the device's hello (Task 8) with the features you validate against.
*Fix:* validate with the device's real feature and deviation set (`--exclude-feature`, `--deviation`).

## 12. Final Solution

The supplied modules are the reference solution for Tasks 1–5. `/tmp/legacy-sw.json` for Task 5 keeps VLAN 10
(without `member-ports`), VLAN 20, and drops VLAN 300's `private-vlan` and VLAN 2000 (or renumbers it ≤ 1001). For
Task 6 the grouping gains:

```yang
leaf queue-limit {
  type uint32 {
    range "64..8192";
  }
  units "packets";
  must "../trust = 'dscp'" {
    error-message
      "queue-limit applies to DSCP-trusted VLANs only.";
  }
  description
    "Queue depth for the VLAN's access-port policy.";
}
```

## 13. Lessons Learned

- YANG is extended by composition: augment adds, deviation restricts, features make parts optional; nobody edits
  another owner's module.
- JSON qualification follows module boundaries: augmented members carry the augmenting module's name.
- A model is only as good as its validator; know which statements your tool enforces and test the rest elsewhere.
- Compatibility is a rule set (RFC 7950 section 11), not an opinion; automate the check in the model's CI.
- Before automating a device, read its hello: features and deviations tell you which part of a standard model it
  really implements.

## 14. Cleanup and Reset

```bash
rm -f /tmp/br1-qos.json /tmp/legacy-sw.json /tmp/r1-caps.json
git checkout -- models/ tests/             # undo Task 6 and any fault you introduced
unset LAB_NET_USER LAB_NET_PASSWORD IETF
deactivate && rm -rf .venv
```

For Task 8, remove the R1 host key if the device is rebuilt (`ssh-keygen -R "[10.0.99.11]:830"`), and delete or reset
the emulator project.
