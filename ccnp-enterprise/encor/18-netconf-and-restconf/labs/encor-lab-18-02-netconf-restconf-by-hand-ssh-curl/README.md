# Lab 18-02 — NETCONF and RESTCONF by Hand: Raw SSH Sessions and curl CRUD on IOS XE

**Scope:** Exam — ENCOR 350-401 v1.2 (4.6 configure and verify NETCONF and RESTCONF; 6.5 interpret RESTCONF response codes and payloads)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-18-02-netconf-restconf-by-hand-ssh-curl` |
| Track / Module | CCNP ENCOR — [18 NETCONF and RESTCONF](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v + Ubuntu) |
| Requirements | Cat8000v 17.9+ (IOSv/IOL have no NETCONF/RESTCONF), Ubuntu with ssh/curl/jq/xmllint, one Linux container — 3 nodes, see lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.6, 6.5 |
| Validation status | Static review — config checked by `tools/lint_configs.py`, JSON request bodies parsed; not executed on an emulator |

## 1. Objective

- Enable NETCONF and RESTCONF on IOS XE with the AAA, user and HTTPS prerequisites, and verify the data-model processes.
- Open a raw NETCONF session over SSH (TCP 830), read the server `<hello>` and its capabilities, and send RPCs by hand.
- Use `<get-config>` (configuration) and `<get>` (operational state) with subtree filters, and change the running datastore with `<edit-config>`.
- Discover RESTCONF and perform the full CRUD cycle with curl: POST, PATCH, PUT, DELETE, GET.
- Interpret HTTP status codes (200, 201, 204, 400, 401, 404, 409) and RESTCONF error payloads.
- Verify every change in the CLI and in the `show netconf-yang` counters.

## 2. Scenario

Before the automation team writes Python, they want every engineer to understand what the
libraries actually send. You configure one router so it can be managed by NETCONF and RESTCONF,
then do every operation by hand — the way you would debug a script that "doesn't work".

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | NETCONF/RESTCONF server | Cat8000v 17.9+ | 1 |
| AUTOMATION | Client: `ssh`, `curl`, `jq`, `xmllint` | Ubuntu 22.04/24.04 | 1 |
| PC1 | Keeps Gi2 up (operational data) | Alpine/Ubuntu container | 1 |

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION 10.0.99.50<br/>ssh -s netconf · curl"] -- "eth0 — 10.0.99.0/24 — Gi1 .11<br/>TCP 830 NETCONF · TCP 443 RESTCONF" --- R1["R1 Cat8000v<br/>Lo0 10.0.0.1"]
    R1 -- "Gi2 10.0.10.1 — 10.0.10.0/24" --- PC1["PC1 10.0.10.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi1 | 10.0.99.11/24 | Management, NETCONF, RESTCONF |
| R1 | Gi2 | 10.0.10.1/24 | Description changed via NETCONF |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Loopback100 | 10.100.100.1/32 | Created and deleted via RESTCONF |
| R1 | Loopback101 | 10.101.101.1/32 | Created via RESTCONF PUT |
| AUTOMATION | eth0 | 10.0.99.50/24 | Client |
| PC1 | eth0 | 10.0.10.10/24 | Host |

## 6. VLAN Table

Not applicable — routed segments only.

## 7. Configuration Files

| Item | File |
|---|---|
| R1 final state | [configs/final/R1.cfg](configs/final/R1.cfg) |
| NETCONF messages (base 1.0 framing) | [01-hello.xml](requests/01-hello.xml) · [02-get-config-gi2.xml](requests/02-get-config-gi2.xml) · [03-edit-config-gi2-description.xml](requests/03-edit-config-gi2-description.xml) · [04-get-oper-gi2.xml](requests/04-get-oper-gi2.xml) · [05-close-session.xml](requests/05-close-session.xml) |
| RESTCONF bodies | [loopback100.json](requests/loopback100.json) · [loopback100-patch.json](requests/loopback100-patch.json) · [loopback101-put.json](requests/loopback101-put.json) |

## 8. Implementation Steps

**Task 1 — Prerequisites and enablement.** Apply R1.cfg **without** Loopback101 and with the
original Gi2 description (`USERS`). The essential lines are: `aaa new-model`, `aaa authentication
login default local`, `aaa authorization exec default local`, the privilege-15 user `netadmin`
(replace `CHANGE_ME_LAB_ONLY`), `netconf-yang`, `ip http secure-server`, `ip http authentication
local`, `restconf`. Then wait and verify:

```text
show platform software yang-management process
show netconf-yang status
show ip http server secure status | include status|port
```

All DMI processes (confd, nesd, syncfd, ncsshd, dmiauthd, nginx, ndbmand, pubd) must be *Running*.

**Task 2 — Raw NETCONF session.** From AUTOMATION:

```bash
ssh -p 830 netadmin@10.0.99.11 -s netconf
```

R1 sends its `<hello>` immediately. Count the capabilities (`base:1.0`, `base:1.1`,
`:writable-running`, `:xpath`, `:validate`, `:rollback-on-error` and hundreds of YANG modules). Note
that `:candidate` is **absent** because `netconf-yang feature candidate-datastore` is not
configured (Lab 18-01 uses it). Paste the content of `requests/01-hello.xml`: you announced only
base 1.0, so the session uses the `]]>]]>` end-of-message framing.

**Task 3 — Read configuration.** In the same session paste `requests/02-get-config-gi2.xml`. The
`<rpc-reply message-id="101">` contains Gi2 from the `ietf-interfaces` model (name, description,
type, enabled, ietf-ip address). The `<name>` element in the filter is a **content-match node**:
it selects one list entry. Run `show netconf-yang sessions` on R1 while the session is open.

**Task 4 — Change running.** Paste `requests/03-edit-config-gi2-description.xml` and expect
`<ok/>`. On R1: `show running-config interface GigabitEthernet2` now shows `description
set-by-netconf`. Re-send `02-get-config-gi2.xml` to read it back over NETCONF.

**Task 5 — Read operational state.** Paste `requests/04-get-oper-gi2.xml` (a `<get>` with the
`Cisco-IOS-XE-interfaces-oper` model) — `oper-status if-oper-state-ready` and octet counters. Then
send the same filter inside `<get-config>` (edit the file) and observe an empty `<data/>`: operational
models are not configuration. Close with `requests/05-close-session.xml`.

**Task 6 — RESTCONF discovery.** curl prompts for the password with `-u netadmin` (no password in the
shell history). Trust R1's certificate as in Lab 17-01 (`r1.pem`):

```bash
curl --cacert r1.pem -u netadmin https://10.0.99.11/.well-known/host-meta
curl --cacert r1.pem -u netadmin -H "Accept: application/yang-data+json" \
  "https://10.0.99.11/restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet2" | jq .
```

If the certificate's name does not match the IP address, add `--resolve r1.lab.example.com:443:10.0.99.11`
and use that name instead of `-k`.

**Task 7 — CRUD cycle with status codes.** Set `H='-H Content-Type:application/yang-data+json -H
Accept:application/yang-data+json'` and `U=https://10.0.99.11/restconf/data`. Run each request
with `-s -o /dev/null -w "%{http_code}\n"` first, then without it to read bodies, and fill in the
table:

| # | Request | Expected code | CLI check on R1 |
|---|---|---|---|
| 1 | `curl ... -X POST $H -d @requests/loopback100.json $U/ietf-interfaces:interfaces` | 201 Created | `show run int Loopback100` |
| 2 | Repeat request 1 | 409 Conflict (`data-exists`) | unchanged |
| 3 | `curl ... -X PATCH $H -d @requests/loopback100-patch.json $U/ietf-interfaces:interfaces/interface=Loopback100` | 204 No Content | description changed, IP kept (merge) |
| 4 | `curl ... -X PUT $H -d @requests/loopback101-put.json $U/ietf-interfaces:interfaces/interface=Loopback101` | 201 (created) or 204 (replaced) | `show run int Loopback101` |
| 5 | `curl ... -X DELETE $U/ietf-interfaces:interfaces/interface=Loopback100` | 204 No Content | Loopback100 gone |
| 6 | `curl ... -X GET $U/ietf-interfaces:interfaces/interface=Loopback100` | 404 Not Found | — |
| 7 | `curl ... -X PATCH $H -d '{"ietf-interfaces:interface":{"name":"Loopback101","enabled":"yes"}}' $U/ietf-interfaces:interfaces/interface=Loopback101` | 400 Bad Request (`invalid-value`) | unchanged |

Read the JSON error body of requests 2 and 7 (`ietf-restconf:errors` → `error-type`, `error-tag`,
`error-message`) and map each to the NETCONF operation that RESTCONF used underneath (POST=create,
PATCH=merge, PUT=replace, DELETE=delete).

**Task 8 — Counters.** On R1 compare `show netconf-yang statistics` before and after Tasks 2–5
(`in-rpcs`, `in-bad-rpcs`, `out-rpc-errors`, `out-notifications`) and check the RESTCONF requests in
`show logging` if `ip http` logging is enabled. Save the configuration (`write memory`) — RESTCONF
and NETCONF change the running configuration only.

## 9. Verification

| Command | What it proves |
|---|---|
| `show platform software yang-management process` | Data-model processes running |
| `show netconf-yang status` | NETCONF enabled on SSH port 830, candidate disabled |
| `show netconf-yang sessions` | Your raw session (user netadmin, netconf-ssh) |
| `show netconf-yang statistics` | RPCs counted; `out-rpc-errors` increments only for your deliberate errors |
| `show running-config interface GigabitEthernet2` | `description set-by-netconf` from edit-config |
| `show running-config interface Loopback101` | Created by PUT |
| `show ip interface brief \| include Loopback10` | Loopback100 absent, Loopback101 present |
| curl status table (Task 7) | You can predict and interpret every status code |

## 10. Expected Output

Representative output; session IDs, counters and capabilities depend on the release.

```xml
<rpc-reply xmlns="urn:ietf:params:xml:ns:netconf:base:1.0" message-id="101">
  <data>
    <interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces">
      <interface>
        <name>GigabitEthernet2</name>
        <description>USERS</description>
        <type xmlns:ianaift="urn:ietf:params:xml:ns:yang:iana-if-type">ianaift:ethernetCsmacd</type>
        <enabled>true</enabled>
        <ipv4 xmlns="urn:ietf:params:xml:ns:yang:ietf-ip">
          <address><ip>10.0.10.1</ip><netmask>255.255.255.0</netmask></address>
        </ipv4>
        <ipv6 xmlns="urn:ietf:params:xml:ns:yang:ietf-ip"/>
      </interface>
    </interfaces>
  </data>
</rpc-reply>]]>]]>
```

```text
R1# show netconf-yang sessions
R: Global-lock on running datastore
C: Global-lock on candidate datastore
S: Global-lock on startup datastore

Number of sessions : 1

session-id  transport     username  source-host   global-lock
-------------------------------------------------------------
24          netconf-ssh   netadmin  10.0.99.50    None
```

```json
{
  "ietf-restconf:errors": {
    "error": [
      {
        "error-type": "application",
        "error-tag": "data-exists",
        "error-path": "/ietf-interfaces:interfaces/interface[name='Loopback100']",
        "error-message": "object already exists: /if:interfaces/if:interface[if:name='Loopback100']"
      }
    ]
  }
}
```

## 11. Troubleshooting Scenarios

**Fault A — `ssh -p 830 ... -s netconf` is refused or closes immediately**

- *Break it:* `no aaa authorization exec default local` and change `netadmin` to privilege 1.
- *Symptoms:* the SSH session authenticates but closes, or RESTCONF returns 401/403.
- *Diagnose:* `show netconf-yang status`, `show platform software yang-management process` (dmiauthd), `debug netconf-yang level debug` briefly.
- *Fix:* NETCONF and RESTCONF require a privilege-15 user (directly or through exec authorisation).

**Fault B — RESTCONF returns 401 although the password is right**

- *Break it:* `no ip http authentication local`.
- *Symptoms:* every curl request returns 401 Unauthorized.
- *Fix:* `ip http authentication local` (or AAA for HTTP); the web server must use the same user database.

**Fault C — RESTCONF 404 for an object that exists**

- *Break it:* request `interface=Loopback 100` (space) or `interface=GigabitEthernet0/0/1` without URL-encoding the slash.
- *Symptoms:* 404 Not Found or 400 Bad Request.
- *Fix:* list keys exactly as the model names them and URL-encode reserved characters (`GigabitEthernet0%2F0%2F1`).

**Fault D — `<rpc-error>` `unknown-element` on edit-config**

- *Break it:* change `<description>` to `<descr>` in `03-edit-config-gi2-description.xml`.
- *Symptoms:* `<rpc-error>` with `error-tag` `unknown-element` and the bad path.
- *Fix:* element names must match the YANG model exactly (`pyang -f tree ietf-interfaces.yang`, Module 19).

## 12. Final Solution

R1 runs NETCONF on SSH 830 and RESTCONF on HTTPS 443 for privilege-15 users from the management
subnet. Gi2's description was changed with a hand-written `<edit-config>` and verified with
`<get-config>`; operational counters were read with `<get>`. Over RESTCONF, Loopback100 was created
(201), refused on re-create (409), merged (204), deleted (204) and confirmed absent (404), and
Loopback101 was created with PUT. Config: [R1](configs/final/R1.cfg).

## 13. Lessons Learned

- NETCONF is just XML RPCs over an SSH subsystem; the hello exchange decides framing and features.
- `<get-config>` returns configuration from a datastore; operational models need `<get>`.
- RESTCONF verbs map to NETCONF operations: POST=create, PATCH=merge, PUT=replace, DELETE=delete.
- Status codes and the `ietf-restconf:errors` body tell you exactly what went wrong — read them before retrying.
- Both interfaces change the running configuration only; save it if it must survive a reload.

## 14. Cleanup and Reset

1. R1: `no interface Loopback100` (if left), `no interface Loopback101`, `interface GigabitEthernet2` / `description USERS`.
2. To remove the API entirely: `no restconf`, `no netconf-yang`, `no ip http secure-server`.
3. AUTOMATION: delete `r1.pem` if it is not used by other labs; clear the `[10.0.99.11]:830` entry with `ssh-keygen -R "[10.0.99.11]:830"` if you rebuild R1.
4. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-02-netconf-restconf-by-hand-ssh-curl --replace`. CML: Stop → Wipe → Delete.
