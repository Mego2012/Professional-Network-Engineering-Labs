# Module 18 — NETCONF and RESTCONF

**Scope:** Exam — ENCOR 350-401 v1.2 (Network Assurance / Automation: configure and verify NETCONF and RESTCONF; model-driven programmability)

## Learning Objectives

- Describe the NETCONF protocol layers, sessions, capabilities exchange and message framing.
- Use NETCONF operations (`get`, `get-config`, `edit-config`, `lock`, `commit`, `validate`, `discard-changes`) and datastores (running, candidate, startup).
- Apply subtree and XPath filters and the `edit-config` `operation` attribute (merge, replace, create, delete, remove).
- Explain RESTCONF (RFC 8040): URI structure, media types and the mapping of HTTP methods to NETCONF operations.
- Enable and verify NETCONF and RESTCONF on IOS-XE.
- Automate both protocols from Python with `ncclient` and `requests`, safely (host-key and TLS verification, timeouts, confirmed commit).

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Network Assurance / Automation | Configure and verify NETCONF and RESTCONF | [Configuration Reference](#configuration-reference) |
| Automation | Model-driven programmability, YANG data modelled payloads | [NETCONF](#netconf), [RESTCONF](#restconf) |
| Automation | REST API response codes (RESTCONF) | [Module 17](../17-rest-apis/README.md) |

NETCONF/RESTCONF configuration was objective 4.6 in v1.1; numbering changed in v1.2 — check the
official [ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics). YANG itself:
[Module 19](../19-yang-models/README.md).

## Key Concepts

### Why model-driven programmability

CLI is designed for humans: unstructured output, order-dependent commands, no transactions.
Model-driven interfaces exchange **structured data defined by YANG models**, support
**transactions** (all-or-nothing), **validation** before commit and **separate
configuration from operational state**.

```mermaid
flowchart TB
    APP["Applications / scripts / controllers"] --> P1["NETCONF<br/>SSH 830, XML"]
    APP --> P2["RESTCONF<br/>HTTPS, JSON or XML"]
    APP --> P3["gNMI<br/>gRPC, protobuf/JSON"]
    P1 --> DM["YANG data models<br/>(IETF, OpenConfig, Cisco native)"]
    P2 --> DM
    P3 --> DM
    DM --> DS["Datastores: running / candidate / startup<br/>+ operational state"]
    DS --> DEV["Device configuration and state (IOS-XE: confd/DMI)"]
```

### NETCONF

NETCONF (RFC 6241) is layered:

| Layer | Content | Example |
|---|---|---|
| Content | Configuration/state data modelled in YANG | `<interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces">` |
| Operations | Protocol operations | `<get-config>`, `<edit-config>` |
| Messages | RPC framing | `<rpc message-id="101">`, `<rpc-reply>`, `<notification>` |
| Secure transport | SSH subsystem `netconf` on **TCP 830** (TLS possible) | `ssh -s netadmin@10.0.99.11 -p 830 netconf` |

Session start: both sides send `<hello>` with their **capabilities** (base:1.0/1.1,
`:candidate`, `:confirmed-commit`, `:validate`, `:xpath`, `:writable-running`,
`:startup`, plus every supported YANG module). Base 1.1 uses chunked framing; 1.0 uses
the `]]>]]>` end-of-message marker.

#### Operations

| Operation | Purpose |
|---|---|
| `<get>` | Running configuration **and** operational state (filtered) |
| `<get-config>` | Configuration only, from a named datastore |
| `<edit-config>` | Change a datastore (`target` running or candidate), `default-operation`, `test-option`, `error-option` |
| `<copy-config>` | Replace a whole datastore (e.g. candidate → startup) |
| `<delete-config>` | Delete a datastore (not running) |
| `<lock>` / `<unlock>` | Exclusive access to a datastore for the session |
| `<commit>` | Candidate → running (optionally `<confirmed/>` with `<confirm-timeout>`) |
| `<cancel-commit>` | Abort a pending confirmed commit (base 1.1) |
| `<discard-changes>` | Reset candidate to running |
| `<validate>` | Check a datastore for errors without applying |
| `<close-session>` / `<kill-session>` | End own / another session |

#### edit-config `operation` attribute

| Value | Effect |
|---|---|
| `merge` (default) | Merge into existing configuration |
| `replace` | Replace the target node and its children |
| `create` | Create; error `data-exists` if already present |
| `delete` | Delete; error `data-missing` if absent |
| `remove` | Delete if present, silently succeed if absent |

#### Datastores and the safe-change workflow

```mermaid
sequenceDiagram
    participant C as Client (ncclient)
    participant D as Device
    C->>D: <lock target=candidate>
    C->>D: <edit-config target=candidate> ...
    C->>D: <validate source=candidate>
    C->>D: <commit><confirmed/><confirm-timeout>120</confirm-timeout></commit>
    Note over C,D: Change is live; device rolls back automatically<br/>unless a confirming commit arrives within 120 s
    C->>D: verification (get / ping / show)
    C->>D: <commit/> (confirm)
    C->>D: <unlock target=candidate>
```

IOS-XE supports `writable-running` by default; the candidate datastore is enabled with
`netconf-yang feature candidate-datastore`. With candidate enabled, running becomes
read-only for NETCONF and changes must be committed.

#### Filters

```xml
<!-- Subtree filter: only GigabitEthernet1's name, description and IPv4 -->
<filter type="subtree">
  <interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces">
    <interface>
      <name>GigabitEthernet1</name>
      <description/>
      <ipv4 xmlns="urn:ietf:params:xml:ns:yang:ietf-ip"/>
    </interface>
  </interfaces>
</filter>
```

```xml
<!-- XPath filter (requires the :xpath capability) -->
<filter type="xpath" xmlns:if="urn:ietf:params:xml:ns:yang:ietf-interfaces"
        select="/if:interfaces/if:interface[if:name='GigabitEthernet1']/if:description"/>
```

Subtree rules: a **containment node** selects a branch, a **content-match node** (element
with text) filters list entries, an **empty selection node** returns that leaf/subtree.

### RESTCONF

RESTCONF (RFC 8040) exposes the same YANG datastores over HTTPS.

```text
https://10.0.99.11/restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet1/description
        └ host ┘   └root┘ └res┘ └─ module:top-node ────┘ └list=key──────────┘ └ leaf ┘
```

| Element | Value |
|---|---|
| Root discovery | `GET /.well-known/host-meta` → `/restconf` |
| Resources | `/restconf/data` (datastore), `/restconf/operations` (RPCs), `/restconf/yang-library-version` |
| Media types | `application/yang-data+json`, `application/yang-data+xml` |
| Query parameters | `depth=`, `content=config\|nonconfig\|all`, `fields=`, `with-defaults=` |

| RESTCONF | NETCONF equivalent |
|---|---|
| GET | `<get>` / `<get-config>` |
| POST | `<edit-config>` operation=create (or invoke RPC) |
| PUT | `<edit-config>` operation=replace (create if missing) |
| PATCH | `<edit-config>` operation=merge |
| DELETE | `<edit-config>` operation=delete |

### NETCONF vs RESTCONF vs CLI

| Aspect | CLI/SSH | NETCONF | RESTCONF |
|---|---|---|---|
| Encoding | Free text | XML | JSON or XML |
| Transport | SSH 22 | SSH 830 | HTTPS 443 |
| Transactions | No | Yes (candidate, commit, confirmed-commit, lock) | Per request (each request is atomic) |
| Datastores | running/startup | running, candidate, startup | Unified view (`/data`); NMDA variants on newer releases |
| Validation | After the fact | `<validate>` | Server-side per request |
| Typical client | Netmiko, Ansible `network_cli` | ncclient, Ansible `netconf`, NSO | requests/curl, Postman, web apps |

## Configuration Reference

### IOS-XE: enable NETCONF and RESTCONF

```text
aaa new-model
aaa authentication login default local
aaa authorization exec default local          ! NETCONF/RESTCONF users need privilege 15
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
!
netconf-yang                                   ! starts the DMI/confd processes, SSH port 830
netconf-yang feature candidate-datastore       ! optional: candidate + commit workflow
netconf-yang ssh ipv4 access-list name API-CLIENTS   ! restrict port 830 (IOS-XE 17.x; verify on your release)
!
ip http secure-server
ip http authentication local
no ip http server
restconf
!
ip access-list standard API-CLIENTS
 permit 10.0.99.0 0.0.0.255
```

The first `netconf-yang` takes 1–2 minutes to bring the data-model interface up.

### Raw NETCONF session (for learning)

```bash
ssh -p 830 netadmin@10.0.99.11 -s netconf
```

Paste a client hello and an RPC (base 1.0 framing, `]]>]]>` after each message):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<hello xmlns="urn:ietf:params:xml:ns:netconf:base:1.0">
  <capabilities><capability>urn:ietf:params:netconf:base:1.0</capability></capabilities>
</hello>]]>]]>
<rpc message-id="1" xmlns="urn:ietf:params:xml:ns:netconf:base:1.0">
  <get-config><source><running/></source>
    <filter><native xmlns="http://cisco.com/ns/yang/Cisco-IOS-XE-native"><hostname/></native></filter>
  </get-config>
</rpc>]]>]]>
```

### ncclient essentials

```python
from ncclient import manager

with manager.connect(host="10.0.99.11", port=830, username=user, password=password,
                     hostkey_verify=True, look_for_keys=False, allow_agent=False,
                     device_params={"name": "iosxe"}, timeout=30) as m:
    print([c for c in m.server_capabilities if "candidate" in c])
    reply = m.get_config(source="running", filter=("subtree", SUBTREE_XML))
    with m.locked("candidate"):
        m.edit_config(target="candidate", config=CONFIG_XML)
        m.validate(source="candidate")
        m.commit(confirmed=True, timeout="120")
        m.commit()
```

## Verification Commands

| Command | Purpose |
|---|---|
| `show netconf-yang status` | NETCONF enabled, SSH port 830, candidate datastore state |
| `show netconf-yang sessions [detail]` | Active NETCONF sessions, transport, user, locks |
| `show netconf-yang datastores` | Datastores and lock holders |
| `show netconf-yang statistics` | RPC counters (in-rpcs, in-bad-rpcs, rpc-errors) |
| `show platform software yang-management process` | confd, nesd, syncfd, ncsshd, dmiauthd, nginx, pubd running |
| `show restconf` / `show running-config \| include restconf` | RESTCONF enabled (output varies by release) |
| `show logging \| include DMI\|NETCONF` | Configuration changes made through the data-model interface |

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| Connection refused on 830 | `netconf-yang` not configured or still starting; ACL on `netconf-yang ssh`; check `show platform software yang-management process` |
| Authentication OK, then `access-denied` | User not privilege 15 / no `aaa authorization exec` returning priv 15 |
| `<rpc-error>` `invalid-value` / `unknown-element` | Wrong namespace or element name — compare with the YANG model (`pyang -f tree`) |
| `data-exists` / `data-missing` | `operation="create"` on existing data / `operation="delete"` on absent data — use merge/remove |
| `lock-denied` | Another session (or the CLI with candidate enabled) holds the lock; `show netconf-yang sessions`, `kill-session` |
| Edits to running rejected | Candidate datastore enabled → edit candidate and commit |
| Change disappeared after ~2 minutes | Confirmed commit was never confirmed — automatic rollback (by design) |
| ncclient `SSHUnknownHostError` | Host key for `[10.0.99.11]:830` not in known_hosts — verify and add it |

## Knowledge Check

**Q1.** Which TCP port and SSH subsystem does NETCONF use?

<details><summary>Answer</summary>

TCP 830, SSH subsystem `netconf`.

</details>

**Q2.** What is the difference between `<get>` and `<get-config>`?

<details><summary>Answer</summary>

`<get-config>` returns configuration data from a specified datastore; `<get>` returns running configuration plus operational state data.

</details>

**Q3.** An `edit-config` uses `operation="create"` on an interface that already exists. What happens?

<details><summary>Answer</summary>

The server returns an `<rpc-error>` with `error-tag` `data-exists`; nothing is changed.

</details>

**Q4.** What does a confirmed commit protect against?

<details><summary>Answer</summary>

Losing access through a bad change: the commit is applied but automatically rolled back unless a confirming `<commit>` is received before the timeout.

</details>

**Q5.** Which IOS-XE command enables the candidate datastore?

<details><summary>Answer</summary>

`netconf-yang feature candidate-datastore`.

</details>

**Q6.** Which RESTCONF method corresponds to NETCONF `edit-config` with `merge`?

<details><summary>Answer</summary>

PATCH.

</details>

**Q7.** In the URI `/restconf/data/ietf-interfaces:interfaces/interface=Loopback0`, what is `Loopback0`?

<details><summary>Answer</summary>

The key value of the `interface` list (key leaf `name`), selecting one list entry.

</details>

**Q8.** What are the four layers of NETCONF?

<details><summary>Answer</summary>

Content (YANG-modelled data), Operations, Messages (RPC/notification framing) and Secure Transport (SSH/TLS).

</details>

**Q9.** In a subtree filter, what does an element containing text (for example `<name>GigabitEthernet1</name>`) do?

<details><summary>Answer</summary>

It is a content-match node: only list entries whose `name` equals that value are returned.

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-18-01-netconf-ncclient-restconf](labs/encor-lab-18-01-netconf-ncclient-restconf/README.md) | Intermediate — enable NETCONF/RESTCONF on a Cat8000v; list capabilities, retrieve data with subtree and XPath filters, change configuration through the candidate datastore with lock/validate/confirmed commit using ncclient, and read the same data via RESTCONF. |
| [encor-lab-18-02-netconf-restconf-by-hand-ssh-curl](labs/encor-lab-18-02-netconf-restconf-by-hand-ssh-curl/README.md) | Fundamentals — enable the APIs, hand-written NETCONF hello/get-config/edit-config/get over a raw SSH session, and the full RESTCONF CRUD cycle with curl and its status codes (201, 409, 204, 404, 400). |
| [encor-lab-18-03-multi-device-restconf-netconf-provisioning](labs/encor-lab-18-03-multi-device-restconf-netconf-provisioning/README.md) | Advanced — one YAML intent provisions two routers (RESTCONF PUT/PATCH/DELETE and NETCONF replace/delete with rollback-on-error), idempotent re-runs, drift pruning, read-back verification and API fault tickets. |

## References

- RFC 6241 — NETCONF — <https://www.rfc-editor.org/rfc/rfc6241>
- RFC 6242 — NETCONF over SSH — <https://www.rfc-editor.org/rfc/rfc6242>
- RFC 8040 — RESTCONF — <https://www.rfc-editor.org/rfc/rfc8040>
- RFC 8342 — Network Management Datastore Architecture (NMDA) — <https://www.rfc-editor.org/rfc/rfc8342>
- Cisco IOS XE Programmability Configuration Guide — <https://www.cisco.com/c/en/us/support/ios-nx-os-software/ios-xe-17/products-installation-and-configuration-guides-list.html>
- ncclient — <https://ncclient.readthedocs.io/>

## ملخص بالعربية

**NETCONF** و **RESTCONF** بروتوكولا برمجة قائمة على نماذج **YANG** بدل الـ CLI. يعمل NETCONF فوق SSH على المنفذ **830**
ويستخدم XML، ويتكوّن من أربع طبقات: المحتوى والعمليات والرسائل والنقل الآمن. تبدأ الجلسة بتبادل رسائل **hello** والقدرات (capabilities).
أهم العمليات: `get` (إعدادات + حالة تشغيلية)، و `get-config` (إعدادات فقط)، و `edit-config` مع السمات merge و replace و create و delete و remove،
و `lock` و `validate` و `commit`. مخزن **candidate** يسمح بتحضير التغيير والتحقق منه ثم تطبيقه دفعة واحدة،
و **confirmed commit** يعيد الإعدادات تلقائياً إن لم يؤكَّد التغيير خلال المهلة.

**RESTCONF** يقدّم البيانات نفسها عبر HTTPS بصيغة JSON أو XML بنوع الوسائط `application/yang-data+json`،
وتقابل طرقه عمليات NETCONF: GET للقراءة، و PATCH للدمج (merge)، و PUT للاستبدال، و POST للإنشاء، و DELETE للحذف.
على IOS-XE يُفعَّل NETCONF بالأمر `netconf-yang` و RESTCONF بالأمرين `ip http secure-server` و `restconf`،
ويُشترط مستخدم بصلاحية 15.
