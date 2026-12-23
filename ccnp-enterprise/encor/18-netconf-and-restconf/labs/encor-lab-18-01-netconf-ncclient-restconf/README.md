# Lab 18-01 — NETCONF with ncclient and RESTCONF on IOS-XE

| Item | Value |
|---|---|
| Lab ID | `encor-lab-18-01-netconf-ncclient-restconf` |
| Track / Module | CCNP ENCOR — [18 NETCONF and RESTCONF](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v + Ubuntu) |
| Requirements | Cat8000v 17.9+ and an Ubuntu client with Python 3.10+ — 2 nodes, see lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — configure and verify NETCONF and RESTCONF; model-driven programmability |
| Validation status | Static review — scripts pass `ruff`; dry-run XML rendering executed; not run against a device |

## 1. Objective

- Enable NETCONF (with the candidate datastore) and RESTCONF on IOS-XE and verify the data-model interface.
- Observe the `<hello>` capability exchange and identify protocol features and YANG modules.
- Retrieve configuration with `<get-config>` and operational data with `<get>`, using subtree and XPath filters.
- Change configuration safely: lock, edit-config on candidate, validate, confirmed commit, verify, confirm, unlock.
- Use the `operation="remove"` attribute and both IETF and Cisco native models.
- Read the same YANG data over RESTCONF and compare encodings.

## 2. Scenario

A managed-services provider is replacing CLI scripts with model-driven automation. Before
a fleet roll-out, the team must prove that changes are transactional and roll back
automatically if the automation loses contact with the device. You build the proof on one
Cat8000v: capability discovery, filtered reads, a confirmed-commit change workflow and
RESTCONF parity checks.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | NETCONF/RESTCONF server | Cat8000v 17.9+ (IOSv does not support NETCONF/RESTCONF) | 1 |
| AUTOMATION | Client, NTP server (chrony) | Ubuntu 22.04/24.04, Python 3.10+ | 1 |

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION<br/>10.0.99.50<br/>ncclient / requests"] -- "eth0 — 10.0.99.0/24 — Gi1<br/>SSH 830 (NETCONF), HTTPS 443 (RESTCONF)" --- R1["R1 Cat8000v<br/>Gi1 10.0.99.11<br/>Lo0 10.0.0.1, Lo200 10.200.200.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi1 | 10.0.99.11/24 | Management, NETCONF, RESTCONF |
| R1 | Loopback0 | 10.0.0.1/32 | Pre-configured |
| R1 | Loopback200 | 10.200.200.1/32 | Created through NETCONF (Task 6) |
| AUTOMATION | eth0 | 10.0.99.50/24 | Client, NTP server |

## 6. VLAN Table

Not applicable — single routed management segment.

## 7. Configuration Files

| Item | File |
|---|---|
| Device final config | [configs/final/R1.cfg](configs/final/R1.cfg) |
| Dependencies | [scripts/requirements.txt](scripts/requirements.txt) |
| Connection helper (host-key verification, timeouts, env credentials) | [scripts/nc_common.py](scripts/nc_common.py) |
| Capabilities | [scripts/nc_capabilities.py](scripts/nc_capabilities.py) |
| Filtered get / get-config | [scripts/nc_get.py](scripts/nc_get.py) |
| Candidate + confirmed commit changes | [scripts/nc_edit_config.py](scripts/nc_edit_config.py) |
| RESTCONF reader | [scripts/restconf_read.py](scripts/restconf_read.py) |
| Subtree filters | [ietf_interface_gi1.xml](scripts/filters/ietf_interface_gi1.xml) · [native_hostname_ntp.xml](scripts/filters/native_hostname_ntp.xml) · [oper_interface_stats.xml](scripts/filters/oper_interface_stats.xml) |
| edit-config templates | [loopback_merge.xml](scripts/templates/loopback_merge.xml) · [loopback_remove.xml](scripts/templates/loopback_remove.xml) · [ntp_server_merge.xml](scripts/templates/ntp_server_merge.xml) |

## 8. Implementation Steps

**Task 1 — Enable the data-model interface.** Apply R1.cfg without Loopback200 and the
`ntp server` line. Key lines: `aaa new-model`, `aaa authorization exec default local`,
privilege-15 user, `netconf-yang`, `netconf-yang feature candidate-datastore`,
`ip http secure-server`, `ip http authentication local`, `restconf`. Wait until
`show platform software yang-management process` lists every process as Running.

**Task 2 — Host key for port 830.** NETCONF uses SSH, so ncclient checks
`~/.ssh/known_hosts`. Record the key once and verify its fingerprint on the console:

```bash
ssh -p 830 netadmin@10.0.99.11 -s netconf    # accept after checking the fingerprint, then Ctrl-C
```

The known_hosts entry is stored as `[10.0.99.11]:830`.

**Task 3 — Raw session (optional but instructive).** In the same `ssh -s netconf`
session, read the server `<hello>`, paste the client hello and the `get-config` RPC from
the module README, and see the `]]>]]>` framing.

**Task 4 — Capabilities.**

```bash
cd scripts && python3 -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt
export LAB_NET_USER=netadmin; read -rs LAB_NET_PASSWORD && export LAB_NET_PASSWORD
python3 nc_capabilities.py --host 10.0.99.11 --protocol-only
python3 nc_capabilities.py --host 10.0.99.11 --grep openconfig-interfaces
```

Confirm that `:candidate`, `:confirmed-commit`, `:validate` and `:xpath` are reported.

**Task 5 — Filtered reads.**

```bash
python3 nc_get.py --host 10.0.99.11 --subtree filters/ietf_interface_gi1.xml
python3 nc_get.py --host 10.0.99.11 --subtree filters/native_hostname_ntp.xml
python3 nc_get.py --host 10.0.99.11 --oper --subtree filters/oper_interface_stats.xml
python3 nc_get.py --host 10.0.99.11 \
  --xpath "/if:interfaces/if:interface[if:name='Loopback0']" \
  --ns if=urn:ietf:params:xml:ns:yang:ietf-interfaces
```

In `ietf_interface_gi1.xml`, `<name>GigabitEthernet1</name>` is a content-match node (it
selects one list entry) and `<description/>` is a selection node. The operational filter
uses a different model (`Cisco-IOS-XE-interfaces-oper`) and therefore requires `<get>`.

**Task 6 — Transactional change.**

```bash
python3 nc_edit_config.py --host 10.0.99.11 loopback --number 200 --ip 10.200.200.1 --description "via NETCONF"
python3 nc_edit_config.py --host 10.0.99.11 --commit loopback --number 200 --ip 10.200.200.1 --description "via NETCONF"
python3 nc_edit_config.py --host 10.0.99.11 --commit ntp --ip 10.0.99.50
```

The first command is a dry run that prints the rendered XML (values are XML-escaped). With
`--commit` the script locks the candidate, discards stale changes, edits, validates, sends
a confirmed commit (120 s), reads back the result from running and sends the confirming
commit.

**Task 7 — Prove automatic rollback.** Start a change and interrupt the script after the
"confirmed commit sent" message (Ctrl-C, or block the client with an ACL). Watch
`show running-config interface Loopback201` on the console: it exists for up to 120 s,
then disappears when the confirm timeout expires.

```bash
python3 nc_edit_config.py --host 10.0.99.11 --commit --confirm-timeout 60 loopback --number 201 --ip 10.201.201.1
```

**Task 8 — RESTCONF parity.** Export the HTTPS certificate as in Lab 17-01 (`r1.pem`), then:

```bash
python3 restconf_read.py --host 10.0.99.11 --ca-bundle r1.pem --path "ietf-interfaces:interfaces/interface=Loopback200"
python3 restconf_read.py --host 10.0.99.11 --ca-bundle r1.pem --path "Cisco-IOS-XE-native:native/ntp" --xml
```

The JSON keys (`ietf-interfaces:interface`, `ietf-ip:ipv4`) map one-to-one to the XML
namespaces used over NETCONF — one YANG model, two encodings.

## 9. Verification

| Command | What it proves |
|---|---|
| `show netconf-yang status` | NETCONF enabled, candidate datastore enabled, SSH port 830 |
| `show netconf-yang sessions` | The script's session (user netadmin, transport netconf-ssh) |
| `show netconf-yang datastores` | Lock holder on candidate during Task 6 |
| `show netconf-yang statistics` | `in-rpcs` increments; `rpc-errors` stays 0 on success |
| `show running-config interface Loopback200` | Change applied after the confirming commit |
| `show running-config \| include ntp server` | Native-model change applied |
| `nc_capabilities.py` output | Capability exchange works with host-key verification |
| `restconf_read.py` → `200 OK` | RESTCONF returns the same data |

## 10. Expected Output

Representative output:

```text
$ python3 nc_capabilities.py --host 10.0.99.11 --protocol-only
session-id 27, 412 capabilities
  urn:ietf:params:netconf:base:1.0
  urn:ietf:params:netconf:base:1.1
  urn:ietf:params:netconf:capability:candidate:1.0
  urn:ietf:params:netconf:capability:confirmed-commit:1.0
  urn:ietf:params:netconf:capability:rollback-on-error:1.0
  urn:ietf:params:netconf:capability:validate:1.0
  urn:ietf:params:netconf:capability:xpath:1.0
  ...
:candidate           yes
:confirmed-commit    yes
:validate            yes
:xpath               yes
:writable-running    no
```

```xml
<data xmlns="urn:ietf:params:xml:ns:netconf:base:1.0">
  <interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces">
    <interface>
      <name>GigabitEthernet1</name>
      <description>MGMT to AUTOMATION host</description>
      <enabled>true</enabled>
      <ipv4 xmlns="urn:ietf:params:xml:ns:yang:ietf-ip">
        <address>
          <ip>10.0.99.11</ip>
          <netmask>255.255.255.0</netmask>
        </address>
      </ipv4>
    </interface>
  </interfaces>
</data>
```

```text
$ python3 nc_edit_config.py --host 10.0.99.11 --commit loopback --number 200 --ip 10.200.200.1 --description "via NETCONF"
confirmed commit sent - device rolls back in 120s unless confirmed
<data xmlns="urn:ietf:params:xml:ns:netconf:base:1.0">
  <interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces">
    <interface>
      <name>Loopback200</name>
      <description>via NETCONF</description>
      ...
change confirmed
```

```text
R1# show netconf-yang status
netconf-yang: enabled
netconf-yang candidate-datastore: enabled
netconf-yang side-effect-sync: enabled
netconf-yang ssh port: 830
```

`:writable-running` shows *no* because enabling the candidate datastore makes running
read-only for NETCONF.

## 11. Troubleshooting Scenarios

**Fault A — `access-denied` after successful SSH authentication**

- *Break it:* remove `aaa authorization exec default local` (keep `aaa new-model`).
- *Symptoms:* `nc_capabilities.py` connects, then RPCs fail with `access-denied`, or the session closes immediately.
- *Diagnose:* `show netconf-yang sessions`, `show logging | include DMI`, `show running-config | section aaa`.
- *Root cause:* with AAA enabled, the NETCONF user must receive privilege 15 from an exec authorization method.
- *Fix:* restore `aaa authorization exec default local`.

**Fault B — `data-exists` / `data-missing` errors**

- *Break it:* edit `templates/loopback_merge.xml` to add `nc:operation="create"` (declare `xmlns:nc`) on `<interface>` and commit Loopback200 again; separately change `remove` to `delete` in `loopback_remove.xml` and remove an absent loopback.
- *Symptoms:* `RPCError: ... data-exists` / `data-missing`; the candidate is not committed.
- *Root cause:* `create` requires absence and `delete` requires presence; `merge` and `remove` are the idempotent choices.
- *Fix:* use merge/remove for idempotent automation; use create/delete only when you need those guarantees.

**Fault C — `lock-denied`**

- *Break it:* in a second terminal keep a raw `ssh -s netconf` session holding `<lock><target><candidate/></target></lock>`, then run Task 6.
- *Symptoms:* `RPCError: lock-denied` with the session-id of the lock holder.
- *Diagnose:* `show netconf-yang datastores` / `show netconf-yang sessions detail`.
- *Fix:* close the other session or `clear netconf-yang session <id>` on the device.

**Fault D — Change silently reverted**

- *Break it:* comment out the confirming `m.commit()` line in `nc_edit_config.py` and run a change.
- *Symptoms:* the script reports success; two minutes later the loopback is gone and a syslog message reports the rollback.
- *Root cause:* a confirmed commit not followed by a confirming commit is rolled back — the safety feature working as designed.
- *Fix:* always confirm after verification; treat the timeout as your "dead-man switch".

**Fault E — Unknown element in payload**

- *Break it:* change `<netmask>` to `<mask>` in `loopback_merge.xml`.
- *Symptoms:* `RPCError: ... unknown-element` or `invalid-value` during `edit-config`.
- *Fix:* check the model with `pyang -f tree ietf-ip.yang` (Module 19) and correct the element name.

## 12. Final Solution

R1 runs NETCONF with the candidate datastore and RESTCONF over HTTPS
([R1.cfg](configs/final/R1.cfg)). Loopback200 (IETF model) and `ntp server 10.0.99.50`
(Cisco native model) were added through lock → edit-config → validate → confirmed commit
→ verify → confirm → unlock. The scripts in [scripts/](scripts/requirements.txt) provide
capability discovery, filtered reads, transactional changes and RESTCONF parity checks.

## 13. Lessons Learned

- Capabilities tell you what a device can do — check them before choosing a workflow.
- Filters keep replies small; operational data needs `<get>` and often a different model.
- Candidate + validate + confirmed commit is the safest change pattern available on network devices.
- Choose idempotent operations (merge/remove) for automation.
- RESTCONF and NETCONF share the YANG models; pick the transport that fits the client.
- Host-key and certificate verification apply to APIs exactly as to interactive SSH/HTTPS.

> **ملاحظة:** الـ confirmed commit يطبّق التغيير مؤقتاً؛ إن لم يصل تأكيد قبل انتهاء المهلة يعيد الجهاز الإعدادات السابقة تلقائياً.

## 14. Cleanup and Reset

1. R1: remove what the lab created — `python3 nc_edit_config.py --host 10.0.99.11 --commit remove-loopback --number 200` (and 201 if a test left it), or `no interface Loopback200` and `no ntp server 10.0.99.50` in the CLI.
2. Check that no confirmed commit is pending and no lock is held: `show netconf-yang datastores` and `show netconf-yang sessions`; clear a stuck session with `clear netconf-yang session <id>`.
3. To disable the APIs: `no netconf-yang feature candidate-datastore`, `no restconf`, `no netconf-yang`.
4. AUTOMATION: `unset LAB_NET_PASSWORD`, delete `scripts/.venv`, `__pycache__` and `r1.pem`; `ssh-keygen -R "[10.0.99.11]:830"` if R1 is rebuilt.
5. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf --replace`. CML: Stop → Wipe → Delete.
