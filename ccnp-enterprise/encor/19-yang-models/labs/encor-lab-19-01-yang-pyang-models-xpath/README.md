# Lab 19-01 — YANG Models: pyang Trees, Native vs IETF vs OpenConfig, XPath Filters

| Item | Value |
|---|---|
| Lab ID | `encor-lab-19-01-yang-pyang-models-xpath` |
| Track / Module | CCNP ENCOR — [19 YANG Models](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v + Ubuntu); Parts A–B work offline |
| Requirements | Catalyst 8000V 17.9+ (CML reference image, own licence or free DevNet sandbox), Ubuntu with free pyang/ncclient/requests |
| Exam mapping | ENCOR 350-401 v1.2 — Automation: YANG, model-driven programmability, JSON/XML payloads |
| Validation status | Static review — `models/acme-ntp.yang` passes `pyang --lint`; offline scripts executed on the example payloads; device steps not executed |

## 1. Objective

- Read pyang tree diagrams and translate them into payloads, URIs and XPath expressions.
- Write and lint a small YANG module, and relate statements to tree symbols.
- Obtain the exact modules a device runs with NETCONF `<get-schema>`.
- Compare the IETF, OpenConfig and Cisco native representations of the same interface.
- Create configuration through OpenConfig and see it appear in the other two models and the CLI.
- Write XPath and subtree filters for configuration and state.

## 2. Scenario

Your automation team argues about which models to standardise on: the network engineers
like the native model because it "looks like the CLI", while the tooling team wants
OpenConfig for multi-vendor reuse. You produce evidence: the same object read through all
three model families, the payload differences, and filter examples, so the team can decide
per use case.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | NETCONF/RESTCONF server | Cat8000v 17.9+ | 1 |
| AUTOMATION | pyang, Python scripts | Ubuntu 22.04/24.04, Python 3.10+ | 1 |

Parts A and B need only the AUTOMATION host (or any laptop with Python).

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION<br/>10.0.99.50<br/>pyang, ncclient, requests"] -- "eth0 — 10.0.99.0/24 — Gi1<br/>NETCONF 830 / RESTCONF 443" --- R1["R1 Cat8000v<br/>Gi1 10.0.99.11<br/>Lo0 10.0.0.1, Lo301 10.30.1.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi1 | 10.0.99.11/24 | Management, NETCONF/RESTCONF |
| R1 | Loopback0 | 10.0.0.1/32 | Object compared across models |
| R1 | Loopback301 | 10.30.1.1/32 | Created through OpenConfig (Task 7) |
| AUTOMATION | eth0 | 10.0.99.50/24 | Client |

## 6. VLAN Table

Not applicable — single routed management segment.

## 7. Configuration Files

| Item | File |
|---|---|
| Device final config | [configs/final/R1.cfg](configs/final/R1.cfg) |
| Teaching YANG module | [models/acme-ntp.yang](models/acme-ntp.yang) |
| Instance of the teaching module | [examples/acme-ntp-instance.json](examples/acme-ntp-instance.json) |
| IETF / OpenConfig / native payloads for Loopback0 | [ietf](examples/ietf-interfaces-loopback0.json) · [openconfig](examples/openconfig-interfaces-loopback0.json) · [native JSON](examples/native-loopback0.json) · [native XML](examples/native-loopback0.xml) |
| OpenConfig create payload | [examples/openconfig-loopback301-patch.json](examples/openconfig-loopback301-patch.json) |
| XPath and subtree filter examples | [examples/xpath-and-subtree-filters.xml](examples/xpath-and-subtree-filters.xml) |
| Scripts | [payload_paths.py](scripts/payload_paths.py) · [compare_models.py](scripts/compare_models.py) · [get_schema.py](scripts/get_schema.py) · [requirements.txt](scripts/requirements.txt) |

## 8. Implementation Steps

### Part A — YANG and pyang (offline)

**Task 1 — Tools.**

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install -r scripts/requirements.txt
git clone --depth 1 https://github.com/YangModels/yang.git ~/yang
```

**Task 2 — Lint and draw the teaching module.**

```bash
pyang --lint -p ~/yang/standard/ietf/RFC models/acme-ntp.yang
pyang -f tree -p ~/yang/standard/ietf/RFC models/acme-ntp.yang
```

Compare the tree with the source: `list server { key "address"; }` → `server* [address]`;
`config false` → `+--ro status`; leaves with a default → `?`. Add a leaf `leaf iburst
{ type boolean; }` and a `must` constraint, lint again, and see the tree change.

**Task 3 — Read real models.** In `~/yang/vendor/cisco/xe/<release>` (pick the
directory matching your image):

```bash
pyang -f tree ietf-interfaces.yang ietf-ip.yang | head -60
pyang -f tree --tree-depth 5 openconfig-interfaces.yang openconfig-if-ip.yang | less
pyang -f tree --tree-path /native/interface/Loopback Cisco-IOS-XE-native.yang | less
```

Answer: Where is the IPv4 address in each model? Which nodes are `ro`? What is the key of
the native `Loopback` list (and its type)?

### Part B — Payloads and paths (offline)

**Task 4 — Flatten the example payloads.**

```bash
cd scripts
python3 payload_paths.py ../examples/ietf-interfaces-loopback0.json --restconf
python3 payload_paths.py ../examples/openconfig-interfaces-loopback0.json
python3 payload_paths.py ../examples/native-loopback0.json --key Loopback=name
python3 payload_paths.py ../examples/acme-ntp-instance.json
```

Observe: IETF puts the description directly in the list entry; OpenConfig separates
`config` (intended) and `state` (applied) and puts addresses under subinterface 0;
native uses `Loopback` lists keyed by number with `ip/address/primary`. `ietf-ip:ipv4`
is module-qualified because it comes from an augment (RFC 7951).

**Task 5 — Filters.** Study [xpath-and-subtree-filters.xml](examples/xpath-and-subtree-filters.xml).
Write two more of your own: (a) XPath for the `oper-status` of Loopback0 in OpenConfig,
(b) a subtree filter returning only `name` and `enabled` for all IETF interfaces.

### Part C — On the device

**Task 6 — Enable and download schemas.** Apply R1.cfg (without Loopback301). Add the
NETCONF host key as in Lab 18-01, then:

```bash
export LAB_NET_USER=netadmin; read -rs LAB_NET_PASSWORD && export LAB_NET_PASSWORD
python3 get_schema.py --host 10.0.99.11 --list --grep openconfig-interfaces
python3 get_schema.py --host 10.0.99.11 --module ietf-interfaces --module ietf-ip --out-dir ../models/device
pyang -f tree -p ../models/device ../models/device/ietf-interfaces.yang ../models/device/ietf-ip.yang
```

Run the filters from Task 5 with `nc_get.py` from Lab 18-01 (`--xpath ... --ns prefix=URI`).

**Task 7 — Three views, one object.** Export the HTTPS certificate (`r1.pem`, see Lab 17-01), then:

```bash
python3 compare_models.py --host 10.0.99.11 --ca-bundle r1.pem --loopback 0
curl --cacert r1.pem -u netadmin -X PATCH \
  -H "Content-Type: application/yang-data+json" -H "Accept: application/yang-data+json" \
  -d @../examples/openconfig-loopback301-patch.json \
  https://10.0.99.11/restconf/data/openconfig-interfaces:interfaces/interface=Loopback301
python3 compare_models.py --host 10.0.99.11 --ca-bundle r1.pem --loopback 301 --full
```

`show running-config interface Loopback301` shows the resulting CLI, and the IETF and
native URIs return the same description — the models are views of one configuration.

## 9. Verification

| Check | What it proves |
|---|---|
| `pyang --lint models/acme-ntp.yang` exits 0 | Module is valid YANG 1.1 and follows RFC 8407 guidelines |
| `payload_paths.py` prints paths with `[key='value']` predicates | You can map JSON instance data to XPath |
| `get_schema.py --list` shows `openconfig-interfaces@<rev>` | The device advertises the model and revision |
| `compare_models.py` → 200 for all three models, same description | Same running config through three models |
| `show running-config interface Loopback301` | OpenConfig change rendered into CLI |
| `show netconf-yang statistics` | RPC counters increase during Part C |

## 10. Expected Output

Representative output:

```text
$ python3 payload_paths.py ../examples/ietf-interfaces-loopback0.json --restconf
/ietf-interfaces:interface/name = "Loopback0"
    RESTCONF: /restconf/data/ietf-interfaces:interface/name
/ietf-interfaces:interface/description = "Router ID"
    RESTCONF: /restconf/data/ietf-interfaces:interface/description
...
/ietf-interfaces:interface/ietf-ip:ipv4/address[ip='10.0.0.1']/netmask = "255.255.255.255"
    RESTCONF: /restconf/data/ietf-interfaces:interface/ietf-ip:ipv4/address=10.0.0.1/netmask
```

```text
$ pyang -f tree models/acme-ntp.yang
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

```text
$ python3 compare_models.py --host 10.0.99.11 --ca-bundle r1.pem --loopback 0
IETF        HTTP 200  description='Router ID'  top-level key=ietf-interfaces:interface
OpenConfig  HTTP 200  description='Router ID'  top-level key=openconfig-interfaces:interface
Native      HTTP 200  description='Router ID'  top-level key=Cisco-IOS-XE-native:Loopback
```

```text
R1# show running-config interface Loopback301
interface Loopback301
 description Created via OpenConfig
 ip address 10.30.1.1 255.255.255.255
end
```

## 11. Troubleshooting Scenarios

**Fault A — pyang cannot find imported modules**

- *Break it:* run `pyang -f tree models/acme-ntp.yang` from a directory without `ietf-inet-types.yang` and without `-p`.
- *Symptoms:* `error: module "ietf-inet-types" not found in search path`.
- *Fix:* add `-p <dir-with-ietf-modules>` (or set `YANG_MODPATH`). Imports are resolved from the search path, never from the network.

**Fault B — Native URI returns 404**

- *Break it:* request `.../Cisco-IOS-XE-native:native/interface/Loopback0`.
- *Symptoms:* 404 / `uri keypath not found`.
- *Root cause:* in the native model the interface type is a list (`Loopback`) and the number is the key, so the URI is `interface/Loopback=0`.
- *Fix:* derive URIs from the tree (`Loopback* [name]`), not from CLI syntax.

**Fault C — OpenConfig PATCH rejected**

- *Break it:* remove the `"config": {"name": ...}` member from the payload, or set `"prefix-length": "32"` as a string.
- *Symptoms:* 400 with `error-tag` `invalid-value` or `missing-element`.
- *Root cause:* OpenConfig requires the key to be repeated in `config` (leafref), and `uint8` must be a JSON number.
- *Fix:* follow the tree: `interface* [name]` → `name -> ../config/name`; types from the model.

**Fault D — XPath filter returns nothing**

- *Break it:* use `--xpath "/interfaces/interface[name='Loopback0']"` without prefixes/`--ns`.
- *Symptoms:* empty `<data/>`.
- *Root cause:* XPath node tests are namespace-qualified; un-prefixed names do not match YANG data nodes.
- *Fix:* declare a prefix (`--ns if=urn:ietf:params:xml:ns:yang:ietf-interfaces`) and use it on every step, including inside predicates.

## 12. Final Solution

The examples and scripts in this directory are the reference: the linted teaching module,
payloads for all three model families, filter examples and the scripts that flatten,
compare and download models. On the device, Loopback301 created through OpenConfig is
visible in every model and in the CLI ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- The pyang tree is the map: keys, types, config vs state and augments are all visible there.
- IETF for portable basics, OpenConfig for multi-vendor and telemetry, native for full feature coverage — mixing them is normal.
- Always work from the revision the device runs (`<get-schema>` or the matching YangModels directory).
- JSON module-qualification and XPath namespaces are where most payload errors come from.

> **ملاحظة:** النماذج الثلاثة (IETF و OpenConfig و Native) هي واجهات مختلفة للإعدادات نفسها؛ أي تغيير عبر أحدها يظهر في الأخرى وفي الـ CLI.

## 14. Cleanup and Reset

```text
R1(config)# no interface Loopback301          ! created through OpenConfig in the lab
```

```bash
rm -rf models/device/                          # modules downloaded with get_schema.py in Task 6
unset LAB_NET_USER LAB_NET_PASSWORD
deactivate && rm -rf .venv
```

Delete or reset the emulator project (or `configure replace` a saved baseline) to repeat the lab.
