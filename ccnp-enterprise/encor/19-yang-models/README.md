# Module 19 — YANG Data Models

**Scope:** Exam — ENCOR 350-401 v1.2 (Automation domain: describe the role of YANG and model-driven programmability; interpret YANG-modelled payloads)

## Learning Objectives

- Explain what YANG is, how it relates to NETCONF/RESTCONF/gNMI, and why data models matter for automation.
- Read YANG statements: module, namespace, prefix, import, container, list/key, leaf, leaf-list, typedef, grouping/uses, augment, deviation, choice, config true/false, rpc and notification.
- Read `pyang -f tree` output fluently, including symbols (`rw`, `ro`, `*`, `?`, `!`, `[key]`, `-x`, `-n`, `x--`).
- Compare IETF, OpenConfig and Cisco native (and operational) models on IOS-XE and choose one for a task.
- Map a YANG path to an XML payload, a JSON (RFC 7951) payload, a RESTCONF URI and an XPath filter.
- Obtain models from a device (`<get-schema>`) or the YangModels repository and explore them with pyang.

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Automation | YANG data modelling, model-driven programmability | [Key Concepts](#key-concepts) |
| Automation | Interpret JSON/XML payloads defined by YANG | [Encodings](#from-model-to-payload) |
| Network Assurance / Automation | NETCONF/RESTCONF (uses YANG) | [Module 18](../18-netconf-and-restconf/README.md) |

Check the official [ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics) for
the v1.2 objective numbers.

## Key Concepts

### What YANG is

YANG (RFC 7950, version 1.1) is a **data modelling language**. It does not move data; it
defines the structure, types and constraints of configuration and state data, RPCs and
notifications. Protocols (NETCONF, RESTCONF, gNMI) carry instances of that data encoded
as XML, JSON or protobuf.

```mermaid
flowchart LR
    Y["YANG module<br/>(schema: tree, types, constraints)"] --> X["XML instance<br/>(NETCONF)"]
    Y --> J["JSON instance RFC 7951<br/>(RESTCONF, gNMI JSON_IETF)"]
    Y --> P["Protobuf / KV-GPB<br/>(gNMI, telemetry)"]
    Y --> T["Tools: pyang, YANG Suite,<br/>code generators (ydk, pyangbind)"]
```

### Core statements

| Statement | Meaning | Example |
|---|---|---|
| `module` / `submodule` | Unit of definition | `module ietf-interfaces { ... }` |
| `namespace`, `prefix` | Globally unique URI and short prefix | `namespace "urn:ietf:params:xml:ns:yang:ietf-interfaces"; prefix if;` |
| `import` / `include` | Reuse another module's definitions | `import ietf-yang-types { prefix yang; }` |
| `revision` | Version date | `revision 2018-02-20` |
| `container` | Groups nodes (one instance) | `container interfaces` |
| `list` + `key` | Multiple entries identified by key leaf(s) | `list interface { key "name"; }` |
| `leaf` | Single typed value | `leaf enabled { type boolean; default true; }` |
| `leaf-list` | Array of values | `leaf-list dns-server { type inet:ip-address; }` |
| `typedef` / `type` | Data types (`string`, `uint16`, `enumeration`, `identityref`, `union`, `leafref`…) with `range`, `length`, `pattern` | `type uint16 { range "68..max"; }` |
| `grouping` / `uses` | Reusable node set | OpenConfig `config`/`state` groupings |
| `augment` | Add nodes into another module's tree | `ietf-ip` augments `/if:interfaces/if:interface` with `ipv4` |
| `deviation` | Vendor declares how it differs from a standard model | `deviate not-supported` |
| `choice` / `case` | Mutually exclusive alternatives | prefix-length vs netmask |
| `config false` | Operational state (read-only) | counters, oper-status |
| `mandatory`, `must`, `when`, `presence` | Constraints | `presence` container (`!` in tree) means "exists = enabled" |
| `feature` / `if-feature` | Optional parts | `{if-mib}?` in tree |
| `rpc` / `action` | Operations | `rpc cisco-ia:save-config` |
| `notification` | Event definitions | link up/down |

### A small module

```yang
module acme-ntp {
  yang-version 1.1;
  namespace "urn:example:acme-ntp";
  prefix ntp;

  import ietf-inet-types { prefix inet; }

  revision 2026-11-28 { description "Initial revision."; }

  container ntp {
    leaf enabled { type boolean; default true; }
    list server {
      key "address";
      leaf address { type inet:ip-address; }
      leaf prefer  { type boolean; default false; }
      leaf version { type uint8 { range "3..4"; } default 4; }
    }
    container status {
      config false;
      leaf synchronized { type boolean; }
      leaf stratum      { type uint8; }
    }
  }
}
```

`pyang -f tree acme-ntp.yang`:

```text
module: acme-ntp
  +--rw ntp
     +--rw enabled?   boolean
     +--rw server* [address]
     |  +--rw address    inet:ip-address
     |  +--rw prefer?    boolean
     |  +--rw version?   uint8
     +--ro status
        +--ro synchronized?   boolean
        +--ro stratum?        uint8
```

### Reading pyang trees

| Symbol | Meaning |
|---|---|
| `+--rw` | Configuration data (read-write) |
| `+--ro` | State data (`config false`) |
| `x--` / `o--` | Deprecated / obsolete node |
| `-x` / `-n` | RPC or action / notification |
| `*` after a name | list or leaf-list |
| `[name]` | List key(s) |
| `?` | Optional leaf (not mandatory) |
| `!` | Presence container |
| `(choice)` / `:(case)` | Choice and case |
| `{feature}?` | Exists only if the feature is supported |
| `-> ../path` | leafref |

Representative excerpt of `pyang -f tree ietf-interfaces.yang ietf-ip.yang`:

```text
module: ietf-interfaces
  +--rw interfaces
  |  +--rw interface* [name]
  |     +--rw name                        string
  |     +--rw description?                string
  |     +--rw type                        identityref
  |     +--rw enabled?                    boolean
  |     +--ro oper-status                 enumeration
  |     +--ro phys-address?               yang:phys-address
  |     +--ro speed?                      yang:gauge64
  |     +--ro statistics
  |     |  +--ro in-octets?            yang:counter64
  |     |  +--ro out-octets?           yang:counter64
  |     +--rw ip:ipv4!
  |        +--rw ip:enabled?   boolean
  |        +--rw ip:mtu?       uint16
  |        +--rw ip:address* [ip]
  |           +--rw ip:ip                 inet:ipv4-address-no-zone
  |           +--rw (ip:subnet)
  |              +--:(ip:prefix-length)
  |              |  +--rw ip:prefix-length?   uint8
  |              +--:(ip:netmask)
  |                 +--rw ip:netmask?         yang:dotted-quad {ipv4-non-contiguous-netmasks}?
  x--ro interfaces-state
     ...
```

The `ip:` nodes come from the `ietf-ip` augment — which is why the JSON key is
`"ietf-ip:ipv4"` and the XML element carries the `ietf-ip` namespace.

### Model families on IOS-XE

| Family | Example modules | Pros | Cons |
|---|---|---|---|
| **IETF** | `ietf-interfaces`, `ietf-ip`, `ietf-routing` | Standard, vendor-neutral, stable | Covers only common features |
| **OpenConfig** | `openconfig-interfaces`, `openconfig-network-instance`, `openconfig-bgp` | Operator-driven, multi-vendor, `config`/`state` containers side by side, favoured for streaming telemetry | Vendor support varies (check deviations) |
| **Cisco native** | `Cisco-IOS-XE-native` (+ feature submodules such as `Cisco-IOS-XE-ospf`, `Cisco-IOS-XE-ntp`) | Mirrors the CLI, covers nearly everything | Platform-specific, changes between releases |
| **Cisco operational** | `Cisco-IOS-XE-interfaces-oper`, `Cisco-IOS-XE-process-cpu-oper`, `Cisco-IOS-XE-bgp-oper` | Rich state data, telemetry sources | Read-only |

All three configuration families map to the same running configuration: an interface
description written through OpenConfig appears in `show running-config` and is readable
through IETF and native models.

### From model to payload

| Representation | Example for "description of Loopback0" |
|---|---|
| Schema path | `/if:interfaces/if:interface/if:description` |
| XPath (instance) | `/if:interfaces/if:interface[if:name='Loopback0']/if:description` |
| RESTCONF URI | `/restconf/data/ietf-interfaces:interfaces/interface=Loopback0/description` |
| XML (NETCONF) | `<interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces"><interface><name>Loopback0</name><description>Router ID</description></interface></interfaces>` |
| JSON (RFC 7951) | `{"ietf-interfaces:interfaces": {"interface": [{"name": "Loopback0", "description": "Router ID"}]}}` |

JSON encoding rules (RFC 7951): the top-level member and any member from a *different*
module than its parent are qualified `module-name:node`; lists become JSON arrays;
64-bit integers and decimals are strings; `empty` type is `[null]`; identityrefs are
`module:identity`.

## Configuration Reference

### Getting models

```bash
pip install pyang
git clone --depth 1 https://github.com/YangModels/yang.git
ls yang/vendor/cisco/xe/            # one directory per IOS-XE release, e.g. 1791/
cd yang/vendor/cisco/xe/1791
pyang -f tree ietf-interfaces.yang ietf-ip.yang | less
pyang -f tree --tree-depth 3 Cisco-IOS-XE-native.yang | less
pyang -f tree --tree-path /native/interface/Loopback Cisco-IOS-XE-native.yang Cisco-IOS-XE-interface-common.yang
pyang -f tree openconfig-interfaces.yang openconfig-if-ip.yang --tree-depth 6
pyang --lint acme-ntp.yang          # validate your own module
```

From the device itself (NETCONF `<get-schema>`, RFC 6022): `ietf-netconf-monitoring`
lists supported schemas; the lab script downloads any of them.

### Enable the data-model interface

```text
netconf-yang
ip http secure-server
ip http authentication local
restconf
```

### Same object through three models (RESTCONF URIs)

```text
GET /restconf/data/ietf-interfaces:interfaces/interface=Loopback0
GET /restconf/data/openconfig-interfaces:interfaces/interface=Loopback0
GET /restconf/data/Cisco-IOS-XE-native:native/interface/Loopback=0
```

## Verification Commands

| Command | Purpose |
|---|---|
| `pyang -f tree <module>.yang` | Browse the schema |
| `pyang --lint <module>.yang` | Validate a module |
| `show netconf-yang capabilities`-style output via `nc_capabilities.py` (Lab 18-01) | Which modules/revisions/deviations the device supports |
| `python3 get_schema.py --list` (lab) | Schemas advertised in `ietf-netconf-monitoring` |
| `show platform software yang-management process` | Data-model interface running |
| Cisco YANG Suite (container) | GUI to explore models, build RPCs, test telemetry |

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| RESTCONF 400 `unknown-element` | JSON key not module-qualified where required, or wrong node name for this revision |
| Leaf accepted but no effect | Platform deviation (`deviate not-supported`) — check deviation modules |
| `invalid-value` on a number | 64-bit values must be strings in JSON; range/pattern violated |
| Same path works on one release, fails on another | Native model changed between releases — pin the YangModels directory to your release |
| pyang `error: module not found` | Pass `-p <dir>` with imported modules (e.g. `ietf-inet-types`) |
| Native interface URI 404 | Native lists use type and number separately: `interface/GigabitEthernet=1`, `Loopback=0` |

## Knowledge Check

**Q1.** In a pyang tree, what does `+--rw server* [address]` mean?

<details><summary>Answer</summary>

A configurable list named `server`, with one or more entries, keyed by the leaf `address`.

</details>

**Q2.** What is the difference between a container and a list?

<details><summary>Answer</summary>

A container has a single instance grouping child nodes; a list has zero or more entries, each uniquely identified by its key leaf(s).

</details>

**Q3.** Why does the IPv4 address of an interface appear under the key `ietf-ip:ipv4` in JSON?

<details><summary>Answer</summary>

Because `ipv4` is added to `ietf-interfaces` by an `augment` in the `ietf-ip` module; RFC 7951 qualifies members whose module differs from their parent's.

</details>

**Q4.** What does `+--ro` indicate and how is it defined in YANG?

<details><summary>Answer</summary>

Read-only operational state, defined with `config false`.

</details>

**Q5.** Name one advantage of OpenConfig and one of the Cisco native model.

<details><summary>Answer</summary>

OpenConfig: vendor-neutral, operator-defined, consistent config/state structure. Native: covers almost every IOS-XE feature, mirroring the CLI.

</details>

**Q6.** What does `!` after a container name in a tree mean?

<details><summary>Answer</summary>

A presence container: its existence carries meaning (for example, enabling a feature) even with no children.

</details>

**Q7.** Write the RESTCONF URI for the description of interface GigabitEthernet1 in ietf-interfaces.

<details><summary>Answer</summary>

`/restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet1/description`

</details>

**Q8.** What is a YANG deviation?

<details><summary>Answer</summary>

A statement (often in a separate vendor module) declaring how an implementation differs from a published model — not supported, different type/range, added/removed constraints.

</details>

**Q9.** Which YANG statement makes a group of nodes reusable in several places?

<details><summary>Answer</summary>

`grouping`, instantiated with `uses`.

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-19-01-yang-pyang-models-xpath](labs/encor-lab-19-01-yang-pyang-models-xpath/README.md) | Read pyang trees, download schemas with `<get-schema>`, explore example XML/JSON payloads offline, compare native vs IETF vs OpenConfig views of the same interface over RESTCONF, and write XPath/subtree filters. |
| [encor-lab-19-02-yang-module-json-instance](labs/encor-lab-19-02-yang-module-json-instance/README.md) | Fundamentals: write a small YANG module, lint it with pyang, construct RFC 7951 JSON instances and validate them, fix five broken instances, and render IOS configuration from valid data. |
| [encor-lab-19-03-yang-custom-module-validation](labs/encor-lab-19-03-yang-custom-module-validation/README.md) | Advanced: augment, deviation, features and `must`; validate JSON under different device capabilities, prove revision compatibility with `--check-update-from`, and read live NETCONF capabilities. |

## References

- RFC 7950 — The YANG 1.1 Data Modeling Language — <https://www.rfc-editor.org/rfc/rfc7950>
- RFC 7951 — JSON Encoding of Data Modeled with YANG — <https://www.rfc-editor.org/rfc/rfc7951>
- RFC 8340 — YANG Tree Diagrams — <https://www.rfc-editor.org/rfc/rfc8340>
- RFC 8343 — A YANG Data Model for Interface Management — <https://www.rfc-editor.org/rfc/rfc8343>
- YangModels repository — <https://github.com/YangModels/yang>
- OpenConfig — <https://www.openconfig.net/>
- Cisco YANG Suite — <https://developer.cisco.com/yangsuite/>

## ملخص بالعربية

**YANG** لغة لنمذجة البيانات (RFC 7950)، لا تنقل البيانات بل تعرّف بنيتها وأنواعها وقيودها، بينما تنقلها بروتوكولات NETCONF و RESTCONF و gNMI
بصيغ XML أو JSON أو protobuf. العناصر الأساسية: **container** (نسخة واحدة)، و **list** مع **key**، و **leaf** و **leaf-list**،
و typedef و grouping/uses، و **augment** لإضافة عقد إلى نموذج آخر، و **deviation** لتوضيح اختلاف تطبيق الشركة عن المعيار، و `config false` للحالة التشغيلية.

أداة **pyang** تعرض النموذج كشجرة: `rw` للإعدادات، و `ro` للحالة، و `*` للقوائم، و `[key]` للمفتاح، و `?` للعقد الاختيارية، و `!` لحاوية presence.
على IOS-XE توجد ثلاث عائلات: نماذج **IETF** المعيارية، و **OpenConfig** المشتركة بين الشركات، و **Cisco native** التي تغطي كل ميزات الـ CLI،
إضافة إلى نماذج **oper** للقراءة. المسار نفسه يُكتب كـ XPath وكـ URI في RESTCONF وكحمولة XML أو JSON،
وفي JSON تُسبق العقد باسم الوحدة عند تغيّر الوحدة مثل `ietf-ip:ipv4`.
