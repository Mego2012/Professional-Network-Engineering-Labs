# Module 15 — Infrastructure Automation and Configuration Management

**Scope:** Exam — ENCOR 350-401 v1.2 (Automation domain: orchestration/configuration management tools — Ansible, Puppet, Chef, SaltStack; Embedded Event Manager)

## Learning Objectives

- Explain why networks move from box-by-box CLI to declarative, version-controlled automation (infrastructure as code).
- Compare Ansible, Puppet, Chef and SaltStack: agent vs agentless, push vs pull, language, transport.
- Build an Ansible project for Cisco IOS: inventory, group/host variables, `ansible.cfg`, collections, playbooks, Jinja2 templates.
- Use `cisco.ios` modules correctly: `ios_facts`, `ios_command`, `ios_config`, and resource modules (`ios_interfaces`, `ios_l3_interfaces`, `ios_ospf_interfaces`) with their *states*.
- Run playbooks safely: `--check`, `--diff`, `--limit`, idempotency, backups, Ansible Vault/environment variables for secrets.
- Write Embedded Event Manager (EEM) applets that react to syslog, track and timer events.

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Automation | Orchestration tools: Chef, Puppet, Ansible, SaltStack | [Tool comparison](#configuration-management-tools) |
| Automation | Construct an EEM applet to automate configuration, troubleshooting or data collection | [EEM](#embedded-event-manager-eem) |
| Automation | Interpret JSON/YAML data | [YAML for Ansible](#yaml-essentials) |

Objective numbers moved in v1.2; check the official
[ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics). Python
scripting is in [Module 16](../16-python-for-network-engineers/README.md), APIs in
[Module 17](../17-rest-apis/README.md).

## Key Concepts

### From CLI to infrastructure as code

| Manual operations | Infrastructure as code |
|---|---|
| Configuration lives on devices; the "source of truth" is whatever is running | Desired state lives in Git (variables + templates); devices are rendered from it |
| Changes typed by hand, peer review rare | Pull requests, review, CI checks (lint, syntax-check, dry run) |
| Drift discovered during outages | Drift detected by scheduled `--check --diff` runs |
| Hard to repeat for 300 branches | Same playbook, different inventory |

### Configuration management tools

| Tool | Architecture | Agent | Model | Language / files | Transport to network devices |
|---|---|---|---|---|---|
| **Ansible** | Control node only | **Agentless** | **Push** | YAML playbooks, Jinja2, Python modules | SSH (`network_cli`), NETCONF, HTTP(S) APIs |
| **Puppet** | Puppet server + agents | Agent (or proxy/"device" mode for network gear) | **Pull** (agent polls every 30 min) | Puppet DSL manifests, modules (Ruby) | Agent on device or proxy agent with Puppet Device |
| **Chef** | Chef Infra Server, workstation, clients | Agent (chef-client) | **Pull** | Ruby DSL: recipes, cookbooks | Agent; limited network device support |
| **SaltStack** | Salt master + minions (or salt-ssh) | Agent (minion) or agentless (salt-ssh, proxy minion) | Push and pull, event-driven (ZeroMQ bus) | YAML state files (SLS) + Jinja, Python | Proxy minions using NAPALM/Netmiko/NETCONF |

Ansible dominates network automation because routers and switches cannot run agents
and SSH/APIs already exist on them.

### Ansible building blocks

```mermaid
flowchart LR
    subgraph CN["Control node (Linux)"]
        CFG["ansible.cfg"]
        INV["inventory/hosts.yml<br/>group_vars / host_vars"]
        PB["playbooks/*.yml"]
        TPL["templates/*.j2"]
        COL["collections:<br/>cisco.ios, ansible.netcommon"]
    end
    PB --> ENG["Ansible engine"]
    INV --> ENG
    TPL --> ENG
    COL --> ENG
    ENG -- "SSH network_cli<br/>(modules run on control node)" --> R1["R1"]
    ENG -- SSH --> R2["R2"]
    ENG -- SSH --> R3["R3"]
```

| Element | Purpose |
|---|---|
| Inventory | Hosts and groups (INI or YAML); connection variables |
| `group_vars/`, `host_vars/` | Data per group/host — the source of truth |
| Playbook | YAML list of **plays**; a play maps hosts to **tasks** |
| Task / module | One action (`cisco.ios.ios_config`); modules return JSON with `changed`, `failed` |
| Handler | Task triggered by `notify` when something changed |
| Template | Jinja2 file rendered with variables (`{{ var }}`, `{% for %}`) |
| Role | Reusable directory structure (tasks, templates, defaults, handlers) |
| Collection | Packaged modules/plugins (`cisco.ios`, `ansible.netcommon`) |
| Facts | Data gathered from devices (`ansible_net_version`, network resources) |

For network devices, modules execute **on the control node** and talk to the device
over a persistent connection plugin: `ansible.netcommon.network_cli` (SSH CLI),
`ansible.netcommon.netconf` or `ansible.netcommon.httpapi`.

### Resource modules and states

Resource modules model one configuration area as structured data and support:

| State | Effect |
|---|---|
| `merged` | Add/update the given config, leave everything else (default) |
| `replaced` | Make the listed resources exactly match, per resource (e.g. per interface) |
| `overridden` | Make the whole resource type exactly match — removes unlisted config |
| `deleted` | Remove the listed (or all) resource config |
| `gathered` | Read current config as structured data |
| `rendered` | Produce the CLI offline without touching a device |
| `parsed` | Convert a saved `show running-config` into structured data |

`overridden` is powerful and dangerous: on `ios_interfaces` it can shut or strip
interfaces you forgot to list, including the management interface.

### YAML essentials

```yaml
---
ntp_servers:            # list of scalars
  - 10.0.99.1
interfaces:             # list of dictionaries
  - name: GigabitEthernet0/1
    ipv4: 10.255.0.1/30
    enabled: true       # boolean
banner: |               # literal block keeps newlines
  Authorized access only.
```

Indentation is spaces only; `key: value` needs a space after the colon; quote strings
that look like numbers or booleans (`area: "0"`, `vlan: "010"`).

### Idempotency and safe execution

- `ios_config` compares the requested lines with the running configuration (parents + lines) and only sends what is missing → `changed: false` on the second run.
- `--check` runs without changing devices (supported by `ios_config` and resource modules); `--diff` shows what would change.
- `backup: true` on `ios_config` saves the running config before changes.
- `save_when: modified` writes memory only when something changed.
- `serial: 1` or `--limit` for canary rollouts; `any_errors_fatal: true` to stop on first failure.
- Secrets: Ansible Vault (`ansible-vault encrypt_string`) or environment lookups; never commit passwords in inventory.

### Embedded Event Manager (EEM)

EEM runs on the device itself: an **event detector** (syslog, track, timer, CLI,
interface counter, SNMP, routing) triggers an **applet** (sequence of actions) or a
Tcl script.

```mermaid
flowchart LR
    ED["Event detector<br/>syslog pattern / track / timer / cli"] --> EEM["EEM server"]
    EEM --> AP["Applet actions:<br/>cli command, syslog msg,<br/>mail, set variables, if/else"]
```

## Configuration Reference

### Bootstrap a device for Ansible (once, by console)

```text
hostname R1
ip domain name lab.example.com
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
crypto key generate rsa modulus 2048      ! exec mode
ip ssh version 2
interface GigabitEthernet0/0
 ip address 10.0.99.11 255.255.255.0
 no shutdown
line vty 0 4
 login local
 transport input ssh
```

### Minimal inventory and group variables

```yaml
# inventory/hosts.yml
all:
  children:
    ios_routers:
      hosts:
        R1: {ansible_host: 10.0.99.11}
        R2: {ansible_host: 10.0.99.12}
```

```yaml
# inventory/group_vars/ios_routers.yml
ansible_connection: ansible.netcommon.network_cli
ansible_network_os: cisco.ios.ios
ansible_user: "{{ lookup('ansible.builtin.env', 'LAB_NET_USER') }}"
ansible_password: "{{ lookup('ansible.builtin.env', 'LAB_NET_PASSWORD') }}"
```

### Typical tasks

```yaml
- name: Apply NTP and logging lines idempotently
  cisco.ios.ios_config:
    lines:
      - ntp server 10.0.99.1
      - logging host 10.0.99.50
    backup: true
    save_when: modified

- name: Configure L3 interfaces from host_vars
  cisco.ios.ios_l3_interfaces:
    config: "{{ l3_interfaces }}"
    state: merged
```

### EEM applets

```text
! Collect evidence automatically when an OSPF neighbour goes down
event manager applet OSPF-DOWN-EVIDENCE
 event syslog pattern "%OSPF-5-ADJCHG:.*to DOWN"
 action 1.0 cli command "enable"
 action 2.0 cli command "show ip ospf neighbor | append flash:ospf-down.txt"
 action 3.0 cli command "show ip route ospf | append flash:ospf-down.txt"
 action 4.0 syslog priority warnings msg "EEM: OSPF evidence saved to flash:ospf-down.txt"
!
! Shut a backup interface when tracked object 10 comes back up
event manager applet PRIMARY-UP
 event track 10 state up
 action 1.0 cli command "enable"
 action 2.0 cli command "configure terminal"
 action 3.0 cli command "interface GigabitEthernet0/3"
 action 4.0 cli command "shutdown"
 action 5.0 syslog msg "EEM: primary restored, backup link shut"
!
! Save the configuration every night at 23:30
event manager applet NIGHTLY-SAVE
 event timer cron cron-entry "30 23 * * *"
 action 1.0 cli command "enable"
 action 2.0 cli command "write memory"
```

## Verification Commands

| Command | Purpose |
|---|---|
| `ansible-inventory -i inventory/hosts.yml --graph` | Inventory structure and group membership |
| `ansible-playbook playbooks/01_facts.yml --syntax-check` | YAML and module resolution without contacting devices |
| `ansible-playbook ... --check --diff` | Dry run showing would-be changes |
| `ansible-playbook ... -vvv` | Connection debugging (SSH, prompts, privilege) |
| `ansible-doc cisco.ios.ios_l3_interfaces` | Module arguments and examples |
| `show event manager policy registered` | EEM applets registered on the device |
| `show event manager history events` | Which events triggered which policies |
| `debug event manager action cli` | Trace EEM CLI actions (lab only) |

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| `unable to open shell` / `Authentication failed` | Wrong credentials or env vars not exported; SSH not enabled; try `ssh netadmin@10.0.99.11` from the control node |
| `paramiko`/`libssh` host-key error | Host not in `known_hosts`; add the key (`ssh-keyscan`) rather than disabling checking |
| Task always reports `changed` | Lines differ from how IOS stores them (abbreviations, `ip domain-name` vs `ip domain name`), or missing `parents:` |
| `Invalid input detected` | Command not valid for the platform/version, or a template rendered incorrectly — use `state: rendered` / `--check --diff` |
| Privilege errors on config commands | User not privilege 15 and no `become: true` with `become_method: enable` |
| EEM applet never fires | Regex does not match the actual syslog text; check `show logging`, escape special characters; `event manager session cli username` needed with AAA command authorization |

## Knowledge Check

**Q1.** Which of Ansible, Puppet, Chef and SaltStack is agentless by default, and which use a pull model?

<details><summary>Answer</summary>

Ansible is agentless and push-based. Puppet and Chef use agents that pull configuration from a server. SaltStack normally uses minions (agents) with a push/event-driven bus, but also offers salt-ssh and proxy minions.

</details>

**Q2.** Where does an Ansible `cisco.ios` module execute when using `network_cli`?

<details><summary>Answer</summary>

On the control node. The connection plugin opens a persistent SSH session to the device and the module sends CLI commands through it.

</details>

**Q3.** What is the difference between `replaced` and `overridden` in a resource module?

<details><summary>Answer</summary>

`replaced` makes each listed resource (e.g. each listed interface) match exactly but leaves unlisted resources alone; `overridden` makes the entire resource type match the provided list, removing config from anything not listed.

</details>

**Q4.** How do you preview the changes a playbook would make without applying them?

<details><summary>Answer</summary>

Run `ansible-playbook <playbook> --check --diff` (modules that support check mode report what would change).

</details>

**Q5.** Why might `ios_config` report `changed: true` every run even though the device is correct?

<details><summary>Answer</summary>

The lines in the task are not written exactly as IOS displays them in the running configuration (abbreviations, different keyword forms, missing parents), so the comparison never matches.

</details>

**Q6.** Write the EEM event line that triggers an applet when an interface goes down.

<details><summary>Answer</summary>

`event syslog pattern "%LINK-3-UPDOWN: Interface GigabitEthernet0/1, changed state to down"` (or a regex such as `"UPDOWN.*GigabitEthernet0/1.*down"`).

</details>

**Q7.** In YAML, why should an OSPF area be written as `"0"` rather than `0` in some modules?

<details><summary>Answer</summary>

Because the module's argument type is a string; quoting avoids type conversion surprises (and preserves forms like `"0.0.0.0"` or leading zeros).

</details>

**Q8.** Name two safe ways to provide device passwords to Ansible.

<details><summary>Answer</summary>

Ansible Vault-encrypted variables (`ansible-vault encrypt_string`) or environment-variable lookups / `--ask-pass` at runtime. Never plain text in inventory.

</details>

**Q9.** What does `save_when: modified` do?

<details><summary>Answer</summary>

It copies running-config to startup-config only if the running configuration changed compared with startup.

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-15-01-ansible-config-management](labs/encor-lab-15-01-ansible-config-management/README.md) | Ansible project for three IOSv routers: facts report, backups, templated baseline with check/diff, resource modules for interfaces and OSPF, verification with assertions, plus an EEM applet. |
| [encor-lab-15-02-eem-applets-syslog-cli-timer](labs/encor-lab-15-02-eem-applets-syslog-cli-timer/README.md) | Fundamentals: five EEM applets on IOS XE, one per event detector (syslog, synchronous CLI, timer watchdog with regexp, cron, manual), each triggered and verified with `show event manager`. |
| [encor-lab-15-03-eem-troubleshooting-automation](labs/encor-lab-15-03-eem-troubleshooting-automation/README.md) | Advanced: dual-WAN IP SLA and tracking drive EEM evidence capture, ping verdicts, correlated double-failure alarms and counter/audit applets; then a fault ticket with five broken applets. |
| [encor-lab-15-04-agentless-ansible-vs-agent-pull](labs/encor-lab-15-04-agentless-ansible-vs-agent-pull/README.md) | Fundamentals: one baseline pushed by Ansible to IOS XE and Linux, then enforced on Linux by Puppet as a periodic agent (Chef/Cinc optional); evidence-based agent vs agentless matrix. |
| [encor-lab-15-05-ansible-terraform-puppet-same-intent](labs/encor-lab-15-05-ansible-terraform-puppet-same-intent/README.md) | Intermediate: the same YAML intent rendered by Ansible, Terraform (local provider) and Puppet; compare preview, idempotency, state, drift and removal; optional push to IOS XE. |
| [encor-lab-15-06-orchestration-drift-and-failure-modes](labs/encor-lab-15-06-orchestration-drift-and-failure-modes/README.md) | Advanced: offline drift audit with resource-module `parsed`, merged/replaced/overridden blast radius in check mode, serial rollout with checkpoint and rollback, failure modes, optional Terraform on the same router. |

## References

- Ansible network automation documentation — <https://docs.ansible.com/ansible/latest/network/index.html>
- `cisco.ios` collection — <https://docs.ansible.com/ansible/latest/collections/cisco/ios/index.html>
- Cisco IOS Embedded Event Manager configuration guide — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/eem/configuration/xe-16/eem-xe-16-book.html>
- Puppet — <https://www.puppet.com/docs>, Chef — <https://docs.chef.io/>, Salt — <https://docs.saltproject.io/>

## ملخص بالعربية

الأتمتة تنقل إدارة الشبكة من كتابة الأوامر يدوياً على كل جهاز إلى **Infrastructure as Code**: الحالة المطلوبة محفوظة في Git
كمتغيرات وقوالب، وتُطبَّق بأدوات إدارة الإعدادات. **Ansible** لا يحتاج وكيلاً (agentless) ويعمل بنموذج **push** عبر SSH،
بينما **Puppet** و **Chef** يعتمدان على وكيل يسحب الإعدادات (**pull**)، و **SaltStack** يستخدم minions مع ناقل أحداث.

مكوّنات Ansible: الـ **inventory** والمتغيرات في group_vars/host_vars، والـ **playbook** المكوّن من plays و tasks،
والـ **modules** مثل `ios_config` و `ios_facts`، و **resource modules** ذات الحالات merged و replaced و overridden و deleted،
وقوالب **Jinja2**. التشغيل الآمن يعني استخدام `--check --diff` والنسخ الاحتياطي و `save_when: modified`
وعدم وضع كلمات المرور في الملفات (Vault أو متغيرات البيئة).

أما **EEM** فيعمل داخل الجهاز نفسه: حدث (syslog أو track أو timer) يشغّل applet تنفّذ أوامر CLI أو ترسل رسائل،
وهو مفيد لجمع الأدلة تلقائياً عند حدوث عطل.
