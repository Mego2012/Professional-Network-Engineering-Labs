# Module 17 — Automation and Programmability

**Scope:** Exam — CCNA 200-301 v1.1 (Automation and Programmability domain, 10 %). Notes on
CCNA v2.0 (live from 2027-02-03) are included where it changes the emphasis.

Networks are too large and change too often to be configured one CLI session at a time.
This module explains why automation matters, how controller-based and software-defined
networks separate the control and data planes, how REST APIs work, how to read JSON and
YAML, what configuration-management tools such as Ansible and Terraform do, and how AI/ML
is used in network operations. The lab turns this into practice with RESTCONF on IOS-XE,
Python `requests` and Ansible.

Prerequisites: [Module 15 — Device Management](../15-device-management/README.md) (SSH, AAA, HTTPS management).

## Learning Objectives

- Explain how automation impacts network management (consistency, speed, scale, fewer errors, auditability).
- Compare traditional (device-by-device) networks with controller-based networking.
- Describe controller-based/SDN architecture: overlay, underlay, fabric; control/data/management planes; northbound and southbound APIs.
- Explain how AI (generative and predictive) and machine learning are used in network operations.
- Describe REST API characteristics: HTTP verbs and CRUD, status codes, authentication types, data encoding.
- Recognize JSON components and read/write JSON and YAML.
- Recognize the capabilities of Ansible and Terraform (agentless/agent-based, push/pull, declarative/procedural, idempotency).
- Enable RESTCONF on IOS-XE and use it from Python; run Ansible `ios_facts` and `ios_config` playbooks.

## Exam Mapping

| Blueprint (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 6.1 Explain how automation impacts network management | Why automate, Labs 17-04, 17-06 |
| 6.2 Compare traditional networks with controller-based networking | Traditional vs controller-based, Labs 17-05, 17-06, 17-07 |
| 6.3 Describe controller-based, software defined architecture (overlay, underlay, and fabric) — 6.3.a separation of control and data plane, 6.3.b northbound and southbound APIs | SDN architecture, Labs 17-05, 17-06, 17-07 |
| 6.4 Explain AI (generative and predictive) and machine learning in network operations | AI and ML in operations, Labs 17-08, 17-09, 17-10 |
| 6.5 Describe characteristics of REST-based APIs (authentication types, CRUD, HTTP verbs, and data encoding) | REST APIs, Labs 17-01, 17-03 |
| 6.6 Recognize the capabilities of configuration management mechanisms such as Ansible and Terraform | Configuration management, Labs 17-01, 17-03, 17-04 |
| 6.7 Recognize components of JSON-encoded data | Data formats, Labs 17-02, 17-03 |

Objective wording above reflects the v1.1 blueprint as published by Cisco; confirm the exact
text on the official exam topics page.

### What changes with CCNA v2.0

Cisco has announced CCNA 200-301 **v2.0**, effective **2027-02-03**. Based on Cisco's
announcement the automation domain moves from mostly *recognizing* tools toward *using* them:
expect hands-on interpretation and editing of Ansible playbooks and inventories, more
emphasis on reading and writing structured data (JSON/YAML) and API calls, and AI-assisted
operations. The lab in this module already exercises those skills (playbooks you run and
modify, RESTCONF calls from Python). Verify the final v2.0 topic list on the official Cisco
exam page before you study for a specific version.

## Key Concepts

### Why automate

| Manual CLI | Automated |
|---|---|
| One device at a time; slow at scale | Hundreds of devices in parallel |
| Typos and drift between devices | Same template everywhere; drift detected |
| Knowledge lives in engineers' heads | Intent stored as code in Git (reviewed, versioned, rolled back) |
| Reactive monitoring (SNMP polling) | Streaming telemetry, closed-loop remediation |
| Change windows long and risky | Pre-checks, post-checks, automatic rollback |

### Planes

| Plane | Function | Examples |
|---|---|---|
| Data (forwarding) | Forward frames/packets using tables | Switching, routing lookups, ACL/NAT enforcement in hardware |
| Control | Build the tables | OSPF, STP, ARP, BGP, LACP |
| Management | Configure and monitor the device | SSH, SNMP, syslog, NETCONF/RESTCONF |

In a traditional network every device runs its own control plane and is managed individually.
In SDN the control (or at least policy/management) function is **centralized in a controller**,
while devices keep forwarding.

### Traditional vs controller-based networking

```mermaid
flowchart TB
    subgraph TRAD["Traditional"]
        E1["Engineer"] -->|"SSH/CLI each device"| D1["Switch"]
        E1 --> D2["Router"]
        E1 --> D3["Switch"]
    end
    subgraph SDN["Controller-based"]
        APP["Apps / scripts / ITSM<br/>(Ansible, Python, ServiceNow)"] -->|"Northbound REST API (JSON)"| CTRL["Controller<br/>Catalyst Center, SD-WAN Manager, APIC, WLC"]
        CTRL -->|"Southbound: NETCONF, RESTCONF, gNMI, OpenFlow, CLI/SSH, SNMP"| S1["Device"]
        CTRL --> S2["Device"]
        CTRL --> S3["Device"]
    end
```

| Aspect | Traditional | Controller-based |
|---|---|---|
| Configuration | Per device | Centralized intent/policy pushed by controller |
| Visibility | Per device show commands | Network-wide view, assurance, analytics |
| Consistency | Depends on engineer discipline | Templates enforce it |
| Scale | Linear effort | Mostly constant effort |
| Examples | CLI + SNMP | Cisco Catalyst Center (formerly DNA Center), Catalyst SD-WAN Manager, ACI/APIC, Meraki dashboard |

### SDN architecture: underlay, overlay, fabric

- **Underlay** — the physical network and its routing protocol that provides IP reachability
  between devices (e.g. IS-IS or OSPF in SD-Access; the Internet/MPLS transports in SD-WAN).
- **Overlay** — virtual networks built on top with tunnels (VXLAN in SD-Access, IPsec in SD-WAN);
  endpoints see logical segments independent of physical location.
- **Fabric** — underlay + overlay + control/policy plane managed as one system (e.g. Cisco SD-Access
  uses LISP for control, VXLAN for data, Cisco TrustSec SGTs for policy).
- **Northbound API (NBI)** — controller ↔ applications, usually REST/JSON.
- **Southbound API (SBI)** — controller ↔ devices: NETCONF, RESTCONF, gNMI, OpenFlow, SSH/CLI, SNMP.

### AI and machine learning in network operations

| Type | What it does | Network examples |
|---|---|---|
| Machine learning | Learns patterns from data | Baselines for "normal" traffic/latency, anomaly detection, client onboarding failure clustering |
| Predictive AI | Forecasts future states | Predicting link congestion, hardware failure, capacity exhaustion; proactive path changes in SD-WAN |
| Generative AI | Produces new content from prompts | Natural-language queries ("why is AP-3 slow?"), drafting configs and change plans, summarizing logs and tickets |

Benefits: faster root-cause analysis, fewer false alarms, proactive fixes. Risks: hallucinated
or unsafe configurations, data privacy, over-reliance — keep human review, testing and change
control for anything an AI tool generates.

### REST APIs

REST (Representational State Transfer) APIs use HTTP(S) to operate on **resources** identified
by URIs. Properties: client/server, **stateless** (each request carries everything needed,
including authentication), cacheable, uniform interface.

| CRUD | HTTP verb | RESTCONF semantics | Typical success code |
|---|---|---|---|
| Create | POST | Create a child resource (fails if it exists) | 201 Created |
| Read | GET | Retrieve resource | 200 OK |
| Update | PUT | Create or **replace** the resource | 201 Created / 204 No Content |
| Update | PATCH | **Merge** changes into the resource | 204 No Content |
| Delete | DELETE | Remove resource | 204 No Content |

| Status code | Meaning |
|---|---|
| 200 OK, 201 Created, 204 No Content | Success |
| 400 Bad Request | Malformed body/URI |
| 401 Unauthorized | Missing/invalid credentials |
| 403 Forbidden | Authenticated but not permitted |
| 404 Not Found | Resource does not exist |
| 409 Conflict | e.g. POST of an existing resource |
| 500 Internal Server Error | Server-side failure |

Authentication types: **HTTP Basic** (Base64 user:password — only over HTTPS), **API key**
(static token in a header), **bearer token** (obtained from an auth endpoint, e.g. Catalyst Center
`/dna/system/api/v1/auth/token` returns a token sent as `X-Auth-Token`), **OAuth 2.0**.

Data encoding is negotiated with headers: `Accept` (what the client wants back) and
`Content-Type` (what the client sends). RESTCONF uses `application/yang-data+json` or
`application/yang-data+xml`.

### NETCONF and RESTCONF (awareness)

| | NETCONF (RFC 6241) | RESTCONF (RFC 8040) |
|---|---|---|
| Transport | SSH, TCP 830 | HTTPS, TCP 443 |
| Encoding | XML | JSON or XML |
| Operations | `<get>`, `<get-config>`, `<edit-config>`, `<commit>` | HTTP verbs |
| Data model | YANG | YANG |
| Datastores | running, candidate, startup | Unified datastore view |

**YANG** (RFC 7950) models define the structure of configuration and state data, e.g.
`ietf-interfaces`, `Cisco-IOS-XE-native`. A RESTCONF URI is built from the model:
`https://<host>/restconf/data/ietf-interfaces:interfaces/interface=GigabitEthernet2`.

### Data formats: JSON and YAML

```json
{
  "ietf-interfaces:interface": {
    "name": "Loopback100",
    "description": "Created by RESTCONF",
    "type": "iana-if-type:softwareLoopback",
    "enabled": true,
    "ietf-ip:ipv4": {
      "address": [
        {"ip": "10.0.0.100", "netmask": "255.255.255.255"}
      ]
    }
  }
}
```

| JSON component | Example above |
|---|---|
| Object `{ }` — unordered key/value pairs | the whole document, `"ietf-ip:ipv4"` |
| Key (always a double-quoted string) | `"name"` |
| Value types: string, number, boolean, null, object, array | `"Loopback100"`, `true` |
| Array `[ ]` — ordered list | `"address"` |
| Separators | `:` between key and value, `,` between pairs/elements |

The same data in YAML (indentation-based, used by Ansible):

```yaml
ietf-interfaces:interface:
  name: Loopback100
  description: Created by RESTCONF
  type: iana-if-type:softwareLoopback
  enabled: true
  ietf-ip:ipv4:
    address:
      - ip: 10.0.0.100
        netmask: 255.255.255.255
```

XML is the third common encoding (tags, used by NETCONF).

### Configuration management tools

| | Ansible | Terraform | Puppet | Chef |
|---|---|---|---|---|
| Language | YAML playbooks (+ Jinja2) | HCL | Puppet DSL | Ruby |
| Agent | **Agentless** (SSH, NETCONF, HTTPS APIs) | Agentless (provider APIs) | Agent (or proxy for network devices) | Agent |
| Model | Push | Push (plan/apply) | Pull | Pull |
| Style | Procedural tasks, mostly idempotent modules | **Declarative** desired state with a **state file** | Declarative | Procedural |
| Typical network use | Device configuration, compliance, backups | Provisioning infrastructure via controllers/cloud (e.g. Catalyst Center, Meraki, ACI providers) | Server config | Server config |

Ansible terms: **inventory** (hosts and groups, variables), **playbook** (plays → tasks), **module**
(e.g. `cisco.ios.ios_config`, `cisco.ios.ios_facts`, `cisco.ios.ios_command`), **collection**
(packaged modules), **idempotency** (running twice changes nothing the second time), `--check` and
`--diff` for dry runs. Terraform terms: **provider**, **resource**, `terraform plan` (preview) and
`terraform apply`, **state** (what Terraform believes exists).

## Configuration Reference

### Enable RESTCONF and NETCONF on IOS-XE (CSR1000v / Catalyst 8000V)

```text
aaa new-model
aaa authentication login default local
aaa authorization exec default local        ! RESTCONF/NETCONF require exec authorization
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
!
ip http secure-server                       ! HTTPS (self-signed trustpoint generated automatically)
ip http authentication local
no ip http server                           ! no clear-text HTTP
!
restconf                                    ! RESTCONF on https://<ip>/restconf
netconf-yang                                ! NETCONF on TCP 830
```

### RESTCONF with curl

```bash
# Read interfaces (credentials read from the environment, never typed into the command)
curl -s -u "$RESTCONF_USER:$RESTCONF_PASSWORD" \
  -H "Accept: application/yang-data+json" \
  --cacert router-ca.pem \
  https://10.0.99.1/restconf/data/ietf-interfaces:interfaces
# Discover the RESTCONF root and supported modules
curl -s -u "$RESTCONF_USER:$RESTCONF_PASSWORD" -H "Accept: application/yang-data+json" \
  --cacert router-ca.pem https://10.0.99.1/restconf/data/ietf-yang-library:modules-state
```

### Ansible playbook snippet

```yaml
- name: Set NTP and banner on IOS devices
  hosts: iosxe
  gather_facts: false
  tasks:
    - name: Configure NTP server
      cisco.ios.ios_config:
        lines:
          - ntp server 10.0.99.100
        save_when: modified
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show platform software yang-management process` | `confd`, `nesd`, `syncfd`, `nginx` … **Running** (RESTCONF/NETCONF processes on IOS-XE) |
| `show running-config \| include restconf\|netconf\|http` | `restconf`, `netconf-yang`, `ip http secure-server` |
| `show ip http server secure status` | HTTP secure server status enabled, port 443, trustpoint |
| `show netconf-yang sessions` | Active NETCONF sessions |
| `debug restconf` (lab only) | Request handling |
| Python script output / HTTP status | 200 for GET, 201/204 for PUT, 204 for DELETE |
| `ansible-inventory -i inventory.yml --graph` | Hosts and groups parsed correctly |
| `ansible-playbook ... --check --diff` | What would change, without changing it |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `Connection refused` on 443 | `ip http secure-server` missing | Enable it |
| HTTP 401 | Wrong credentials, `ip http authentication local` missing, AAA not configured | Check user and AAA |
| HTTP 403 / empty data | User privilege below 15 or `aaa authorization exec` missing | `privilege 15`, `aaa authorization exec default local` |
| HTTP 404 | URI typo, wrong module prefix (`ietf-interfaces:` missing) or resource absent | Check model path; GET the parent |
| HTTP 400 on PUT | JSON key does not match URI key, missing module prefix in body, wrong type | Validate JSON; name in body must equal `interface=<name>` |
| HTTP 415 / 406 | Wrong `Content-Type` / `Accept` | Use `application/yang-data+json` |
| TLS verification error | Self-signed router certificate | Export the router certificate and point `RESTCONF_VERIFY` at it (lab-only alternative: disable verification) |
| RESTCONF processes not running | Just enabled (takes ~1–2 min) or low memory | `show platform software yang-management process` |
| Ansible "unable to open shell" | SSH reachability, `ansible_network_os` wrong, credentials | `-vvv`, check inventory vars |
| Ansible always reports "changed" | Lines differ in format from running-config (abbreviations) | Write lines exactly as `show running-config` displays them |

## Knowledge Check

**Q1.** Which plane runs OSPF, and which plane forwards packets using the resulting table?

<details><summary>Answer</summary>

The control plane runs OSPF and builds the routing table; the data (forwarding) plane forwards packets using the FIB derived from it.

</details>

**Q2.** What is the difference between a northbound and a southbound API?

<details><summary>Answer</summary>

Northbound APIs connect applications/scripts to the controller (typically REST/JSON). Southbound APIs connect the controller to network devices (NETCONF, RESTCONF, OpenFlow, CLI/SSH, SNMP).

</details>

**Q3.** Map the CRUD operations to HTTP verbs.

<details><summary>Answer</summary>

Create = POST (or PUT), Read = GET, Update = PUT (replace) or PATCH (merge), Delete = DELETE.

</details>

**Q4.** In the JSON `{"vlans": [{"id": 10, "name": "USERS"}]}`, what type is the value of `"vlans"` and what type is `10`?

<details><summary>Answer</summary>

`"vlans"` holds an array (containing one object); `10` is a number.

</details>

**Q5.** Name two characteristics that distinguish Ansible from Puppet.

<details><summary>Answer</summary>

Ansible is agentless and push-based (uses SSH/APIs, YAML playbooks); Puppet traditionally uses an agent and a pull model with its own declarative DSL.

</details>

**Q6.** What does Terraform's state file record, and why does it matter?

<details><summary>Answer</summary>

It records the resources Terraform manages and their last known attributes. `terraform plan` compares desired configuration with state (and reality) to compute the changes needed.

</details>

**Q7.** Which IOS-XE commands are required for RESTCONF to work?

<details><summary>Answer</summary>

`restconf`, `ip http secure-server`, plus AAA with local (or server) authentication and exec authorization, and a privilege-15 user (`ip http authentication local` for local users).

</details>

**Q8.** What HTTP status code indicates the request was authenticated but the user is not allowed to perform it?

<details><summary>Answer</summary>

403 Forbidden (401 means authentication failed or was missing).

</details>

**Q9.** Give one example each of predictive AI and generative AI in network operations.

<details><summary>Answer</summary>

Predictive: forecasting congestion on a WAN link and steering traffic before users notice. Generative: answering a natural-language question about an outage or drafting a configuration change for human review.

</details>

**Q10.** What is the difference between PUT and PATCH in RESTCONF?

<details><summary>Answer</summary>

PUT creates or replaces the target resource entirely; PATCH merges the supplied data into the existing resource.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [Lab 17-02 — JSON, YAML and YANG-modelled data with Python (offline)](labs/ccna-lab-17-02-json-yaml-data-models/README.md) | Fundamentals | Read RESTCONF-style JSON and a YAML inventory in Python, join config with state, validate data; no device needed |
| [Lab 17-01 — RESTCONF with Python and Ansible on IOS-XE](labs/ccna-lab-17-01-restconf-python-ansible/README.md) | Intermediate | Enable RESTCONF, read and create interfaces with Python `requests`, gather facts and push config with Ansible |
| [Lab 17-03 — Intent-based configuration pipeline with rollback](labs/ccna-lab-17-03-config-pipeline-rollback/README.md) | Advanced | Validate → backup → plan → apply → verify → idempotency check over RESTCONF, drift detection and automatic rollback |
| [Lab 17-04 — Manual vs automated change: timing, errors and idempotency](labs/ccna-lab-17-04-manual-vs-automated-change/README.md) | Fundamentals | Apply one standard by CLI and then with Netmiko, Ansible and a Terraform plan; measure time, error rate and drift, and prove idempotency |
| [Lab 17-05 — Controller basics: northbound API, southbound SSH and the planes](labs/ccna-lab-17-05-controller-nbi-sbi-planes/README.md) | Fundamentals | Drive two routers through a mock REST controller, trace NBI to SBI calls, compare routing table, CEF and forwarding while the controller is down |
| [Lab 17-06 — Model-driven controller with RESTCONF and NETCONF southbound](labs/ccna-lab-17-06-model-driven-controller-restconf-netconf/README.md) | Intermediate | Validate northbound requests, push intent over RESTCONF and NETCONF, read operational state and contrast it with manual change |
| [Lab 17-07 — SDN failure modes: CoPP, headless operation and reconciliation](labs/ccna-lab-17-07-sdn-failure-modes-copp-reconcile/README.md) | Advanced | Protect the control plane with CoPP, run headless, troubleshoot unreachable and auth-failed devices and stop a controller/CLI fight |
| [Lab 17-08 — AI/ML anomaly detection and generative-AI usage review](labs/ccna-lab-17-08-ai-ml-anomaly-and-genai-review/README.md) | Fundamentals | Baseline synthetic telemetry, compare static thresholds with a learned baseline, and prepare redacted, well-structured prompts |
| [Lab 17-09 — Predictive failure and capacity models](labs/ccna-lab-17-09-predictive-failure-and-capacity-model/README.md) | Intermediate | Train and evaluate a plain-Python failure predictor and capacity forecast on synthetic link history, then act on a prediction in the lab |
| [Lab 17-10 — Guard-rails for AI-proposed changes and agent tools](labs/ccna-lab-17-10-ai-change-guardrails-and-agent-tools/README.md) | Advanced | Score an AI-drafted change against policy, verify it in a sandbox, and restrict an agent to an allow-listed, redacted tool gateway |

Recommended order: 17-02 → 17-04 → 17-01 → 17-03 for APIs and configuration management; 17-05 → 17-06 → 17-07 for
controller-based networking; 17-08 → 17-09 → 17-10 for AI and ML.

Next steps: [ENCOR 16 — Python for Network Engineers](../../ccnp-enterprise/encor/16-python-for-network-engineers/README.md),
[ENCOR 18 — NETCONF and RESTCONF](../../ccnp-enterprise/encor/18-netconf-and-restconf/README.md) and the
[automation projects](../../automation/README.md).

### References

- RFC 8040 — RESTCONF Protocol: <https://www.rfc-editor.org/rfc/rfc8040>
- RFC 6241 — NETCONF: <https://www.rfc-editor.org/rfc/rfc6241>
- RFC 7950 — YANG 1.1: <https://www.rfc-editor.org/rfc/rfc7950>
- RFC 8259 — JSON: <https://www.rfc-editor.org/rfc/rfc8259>
- Cisco IOS XE Programmability Configuration Guide: <https://www.cisco.com/c/en/us/support/ios-nx-os-software/ios-xe-17/products-installation-and-configuration-guides-list.html>
- Ansible `cisco.ios` collection: <https://docs.ansible.com/ansible/latest/collections/cisco/ios/index.html>
- Cisco DevNet: <https://developer.cisco.com/>

## ملخص بالعربية

- **لماذا الأتمتة؟** السرعة، والاتساق بين الأجهزة، وتقليل الأخطاء البشرية، وحفظ الإعدادات كرمز في Git قابل للمراجعة والتراجع.
- **المستويات (Planes):** مستوى البيانات يمرر الحزم، ومستوى التحكم يبني الجداول (OSPF وSTP)، ومستوى الإدارة لإعداد الأجهزة ومراقبتها.
- **الشبكات المعتمدة على Controller:** يتم تجميع السياسات والإدارة في وحدة تحكم مركزية مثل Catalyst Center. الواجهة الشمالية (Northbound) بين التطبيقات والـ Controller وغالباً REST، والواجهة الجنوبية (Southbound) بين الـ Controller والأجهزة مثل NETCONF وRESTCONF.
- **Underlay وOverlay وFabric:** الـ Underlay هو الشبكة الفيزيائية والتوجيه، والـ Overlay شبكات افتراضية عبر أنفاق مثل VXLAN، والـ Fabric هو النظام الكامل.
- **الذكاء الاصطناعي:** التعلم الآلي لاكتشاف الحالات غير الطبيعية، والذكاء التنبؤي لتوقع الازدحام والأعطال، والذكاء التوليدي للإجابة عن الأسئلة باللغة الطبيعية واقتراح الإعدادات مع ضرورة المراجعة البشرية.
- **REST API:** عمليات CRUD عبر HTTP: إنشاء POST، قراءة GET، تحديث PUT أو PATCH، حذف DELETE. رموز الحالة مثل 200 و201 و204 و401 و403 و404. المصادقة عبر Basic أو Token أو OAuth.
- **JSON وYAML:** في JSON الكائن بين `{}` والمصفوفة بين `[]` والمفاتيح نصوص بين علامتي تنصيص. YAML يعتمد على المسافات البادئة ويستخدمه Ansible.
- **أدوات الإعداد:** Ansible بدون وكيل (Agentless) ويعمل بأسلوب Push عبر SSH، وTerraform تصريحي (Declarative) ويحتفظ بملف State. الإصدار v2.0 من CCNA يركز أكثر على الاستخدام العملي لـ Ansible.
