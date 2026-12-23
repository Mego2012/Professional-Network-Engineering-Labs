# Module 16 — Python for Network Engineers

**Scope:** Exam — ENCOR 350-401 v1.2 (Automation domain: interpret basic Python components and scripts; construct valid JSON-encoded files)

## Learning Objectives

- Read and explain Python scripts that automate network tasks: variables, data types, control flow, functions, modules, exceptions.
- Use lists and dictionaries to model devices, interfaces and command output; convert between Python objects and JSON/YAML.
- Automate SSH sessions with **Netmiko** (multi-vendor CLI) and **Paramiko** (raw SSH), with timeouts and host-key verification.
- Parse unstructured CLI output with regular expressions and TextFSM (ntc-templates).
- Write safe automation: argparse interfaces, dry-run by default, credentials from environment variables/getpass, backups and diff before change, bounded concurrency.

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Automation | Interpret basic Python components and scripts | [Python essentials](#python-essentials-for-reading-scripts) |
| Automation | Construct valid JSON-encoded files | [JSON](#json-and-yaml) |
| Automation | (context) SSH-based automation vs APIs | [Netmiko and Paramiko](#ssh-automation-libraries) |

Objective numbering changed in v1.2; check the official
[ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics). The exam asks
you to *interpret* Python, not to write large programs — but the lab makes you do both.

## Key Concepts

### Python essentials for reading scripts

| Element | Example | Notes |
|---|---|---|
| Variables and types | `hostname = "R1"`, `vlan = 10`, `enabled = True`, `cpu = 7.5` | Dynamically typed; `type(vlan)` → `int` |
| List (ordered, mutable) | `vlans = [10, 20, 99]` → `vlans[0]` = 10, `vlans.append(30)` | Index from 0; `vlans[-1]` is last |
| Tuple (immutable) | `("10.0.0.1", 22)` | Often used for fixed records |
| Dictionary (key → value) | `dev = {"host": "10.0.99.11", "device_type": "cisco_ios"}` → `dev["host"]` | Maps directly to JSON objects |
| Set | `{"Gi0/1", "Gi0/2"}` | Unique members, fast membership tests |
| f-string | `f"interface {name}"` | String formatting |
| `if/elif/else` | `if status == "up": ...` | Indentation defines blocks (4 spaces) |
| `for` loop | `for intf in interfaces: print(intf["name"])` | Iterate lists, dict `.items()` |
| `while` | `while retries < 3:` | Loop on a condition |
| Function | `def get_uptime(conn) -> str:` | `return` a value; type hints are optional documentation |
| Module import | `import json`, `from netmiko import ConnectHandler` | Standard library vs third-party (`pip install`) |
| Exceptions | `try: ... except NetmikoTimeoutException as exc: ...` | Handle expected failures per device |
| `with` | `with open("out.json", "w") as f:` | Context manager closes resources |
| Main guard | `if __name__ == "__main__": main()` | Code runs only when executed directly |

```python
devices = [
    {"name": "R1", "host": "10.0.99.11", "role": "core"},
    {"name": "SW1", "host": "10.0.99.21", "role": "access"},
]
core = [d["name"] for d in devices if d["role"] == "core"]   # list comprehension -> ['R1']
for d in devices:
    print(f'{d["name"]:<5} {d["host"]}')
```

### JSON and YAML

| JSON | Python | YAML |
|---|---|---|
| object `{}` | `dict` | mapping `key: value` |
| array `[]` | `list` | sequence `- item` |
| string `"x"` (double quotes only) | `str` | `x` or `"x"` |
| number `10`, `1.5` | `int`, `float` | `10` |
| `true` / `false` | `True` / `False` | `true` / `false` |
| `null` | `None` | `null` or `~` |

Valid JSON rules that the exam tests: keys must be double-quoted strings, no trailing
commas, no comments, strings use double quotes, booleans lower-case.

```json
{
  "hostname": "R1",
  "interfaces": [
    {"name": "GigabitEthernet0/1", "ipv4": "10.255.0.1/30", "enabled": true},
    {"name": "Loopback0", "ipv4": "10.0.0.1/32", "enabled": true}
  ],
  "ospf": {"process": 1, "router_id": "10.0.0.1"},
  "snmp_location": null
}
```

```python
import json
data = json.loads(text)                        # str -> dict
data["interfaces"][0]["name"]                  # 'GigabitEthernet0/1'
print(json.dumps(data, indent=2))              # dict -> pretty str
```

### SSH automation libraries

| Library | Level | Strengths | Watch out for |
|---|---|---|---|
| **Paramiko** | Low-level SSHv2 implementation | Full control of channels, keys, SFTP | You handle prompts, paging, timing, enable mode yourself |
| **Netmiko** | Built on Paramiko | Knows 100+ platforms' prompts; `send_command`, `send_config_set`, `save_config`, TextFSM/Genie parsing | Still screen-scraping; output parsing is your job |
| **Scrapli** | SSH/Telnet with sync/async | Fast, typed, `scrapli-netconf` | Different API |
| **NAPALM** | Vendor-neutral getters and config replace/merge | `get_facts()`, `compare_config()` | Needs per-OS driver support |
| **ncclient / requests** | NETCONF / REST APIs | Structured data, transactions | Covered in Modules 17–18 |

```mermaid
sequenceDiagram
    participant S as Script
    participant N as Netmiko
    participant R as Router
    S->>N: ConnectHandler(device_type="cisco_ios", host, username, password, conn_timeout=10)
    N->>R: SSH (Paramiko) + auth
    N->>R: terminal length 0, terminal width 511
    S->>N: send_command("show ip interface brief", read_timeout=30)
    N->>R: command, wait for prompt pattern
    R-->>N: raw text
    N-->>S: str (or list[dict] with use_textfsm=True)
    S->>N: send_config_set([...]) → enters/leaves config mode
    S->>N: save_config(), disconnect()
```

### Parsing CLI output

1. **Regular expressions** (`re`) — quick, fragile if output changes.
2. **TextFSM + ntc-templates** — community templates per platform/command; `send_command(..., use_textfsm=True)` returns `list[dict]`.
3. **Genie/pyATS parsers** — very broad Cisco coverage, heavier dependency.
4. Best of all: avoid parsing by using **structured APIs** (RESTCONF/NETCONF, Module 18).

### Safe automation patterns

| Pattern | Why |
|---|---|
| Dry-run by default, explicit `--commit` | A typo in an inventory filter should not reconfigure 200 devices |
| Credentials from environment or `getpass` | Never in code, inventory or Git |
| Host-key verification on (`ssh_strict=True`, `RejectPolicy`) | Prevent man-in-the-middle; opt-out must be explicit and loud |
| Timeouts on connect, auth and every command | One hung device must not hang the run |
| Bounded concurrency (`ThreadPoolExecutor(max_workers=5)`) | Protect AAA servers and device CPUs |
| Backup + diff before/after | Fast rollback and auditability |
| Per-device error handling and non-zero exit codes | Partial failures are visible to CI/cron |
| Virtual environments and pinned `requirements.txt` | Reproducible runs |

## Configuration Reference

### Device side — minimum for SSH automation

```text
ip domain name lab.example.com
crypto key generate rsa modulus 2048        ! exec mode
ip ssh version 2
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
line vty 0 4
 login local
 transport input ssh
```

### Netmiko essentials

```python
import os
from netmiko import ConnectHandler

device = {
    "device_type": "cisco_ios",
    "host": "10.0.99.11",
    "username": os.environ["LAB_NET_USER"],
    "password": os.environ["LAB_NET_PASSWORD"],
    "conn_timeout": 10,
    "auth_timeout": 20,
    "ssh_strict": True,          # refuse unknown host keys
    "system_host_keys": True,    # use ~/.ssh/known_hosts
}
with ConnectHandler(**device) as conn:
    print(conn.send_command("show version", read_timeout=30))
    output = conn.send_config_set(["ntp server 10.0.99.50"], read_timeout=30)
    conn.save_config()
```

### Paramiko essentials

```python
import paramiko
client = paramiko.SSHClient()
client.load_system_host_keys()
client.set_missing_host_key_policy(paramiko.RejectPolicy())
client.connect("10.0.99.11", username=user, password=password, timeout=10,
               look_for_keys=False, allow_agent=False)
_stdin, stdout, _stderr = client.exec_command("show clock", timeout=15)
print(stdout.read().decode())
client.close()
```

## Verification Commands

| Command | Purpose |
|---|---|
| `python3 -m venv .venv && . .venv/bin/activate` | Isolated environment |
| `pip install -r requirements.txt` | Install pinned dependencies |
| `python3 collect_show.py --help` | Every lab script documents its options |
| `python3 collect_show.py --dry-run` | Shows what would be contacted without connecting |
| `ruff check .` | Lint (style, bugs, security rules) |
| `show users` / `show ssh` (device) | The script's SSH sessions |
| `show logging \| include SSH\|CONFIG_I` (device) | Logins and configuration changes made by scripts |

## Troubleshooting

| Symptom / exception | Likely cause |
|---|---|
| `NetmikoTimeoutException` | Host unreachable, SSH not enabled, wrong IP, ACL on VTY |
| `NetmikoAuthenticationException` | Wrong credentials/env vars, AAA server down |
| `SSHException: Server '10.0.99.11' not found in known_hosts` | Strict host-key checking working as designed — add the verified key |
| `ReadTimeout` / pattern not detected | Long-running command; increase `read_timeout`; unexpected prompt (e.g. `[confirm]`) |
| Output truncated with `--More--` | Paging not disabled (raw Paramiko: send `terminal length 0`) |
| TextFSM returns a string instead of list | No template for that platform/command; `NET_TEXTFSM` / ntc-templates not installed |
| Script hangs on one device | Missing timeouts; no per-future timeout in concurrent code |

## Knowledge Check

**Q1.** What does this print?

```python
intfs = {"Gi0/1": "up", "Gi0/2": "down", "Lo0": "up"}
print([k for k, v in intfs.items() if v == "up"])
```

<details><summary>Answer</summary>

`['Gi0/1', 'Lo0']` — a list comprehension over the dictionary's key/value pairs keeping keys whose value is "up" (dictionaries preserve insertion order).

</details>

**Q2.** Is this valid JSON? `{'hostname': 'R1', "vlans": [10, 20,],}`

<details><summary>Answer</summary>

No: keys and strings must use double quotes, and trailing commas are not allowed. Valid: `{"hostname": "R1", "vlans": [10, 20]}`.

</details>

**Q3.** Which Python data type corresponds to a JSON array, and which to a JSON object?

<details><summary>Answer</summary>

Array → `list`; object → `dict`.

</details>

**Q4.** What is the difference between Netmiko and Paramiko?

<details><summary>Answer</summary>

Paramiko is a low-level SSH implementation; Netmiko builds on it and adds platform-aware prompt handling, paging, config-mode handling, enable mode and output parsing helpers.

</details>

**Q5.** What does `json.dumps()` return and what does `json.loads()` take?

<details><summary>Answer</summary>

`json.dumps(obj)` serialises a Python object to a JSON **string**; `json.loads(text)` parses a JSON string into Python objects. (`dump`/`load` work with files.)

</details>

**Q6.** Why use `if __name__ == "__main__":`?

<details><summary>Answer</summary>

So the main code runs only when the file is executed directly, not when it is imported as a module (e.g. by tests or other scripts).

</details>

**Q7.** In the script below, what is `result[1]["status"]`?

```python
result = [{"intf": "Gi0/0", "status": "up"}, {"intf": "Gi0/1", "status": "administratively down"}]
```

<details><summary>Answer</summary>

`"administratively down"` — index 1 is the second dictionary.

</details>

**Q8.** Why is `paramiko.AutoAddPolicy()` discouraged?

<details><summary>Answer</summary>

It silently trusts any host key, so a man-in-the-middle could impersonate the device and capture credentials. Use known_hosts with `RejectPolicy`, and make any exception explicit.

</details>

**Q9.** What happens when an exception is raised inside a `try` block that has a matching `except`?

<details><summary>Answer</summary>

Execution jumps to the matching `except` block; the rest of the `try` block is skipped, and the program continues after the try/except (and runs any `finally` block).

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-16-01-netmiko-paramiko-automation](labs/encor-lab-16-01-netmiko-paramiko-automation/README.md) | Concurrent show-command collection with Netmiko (TextFSM, JSON output), a dry-run-by-default config pusher with backup and diff, a raw Paramiko client with strict host keys, and an offline regex parser. |
| [encor-lab-16-02-python-components-json-files](labs/encor-lab-16-02-python-components-json-files/README.md) | Fundamentals: Python data types, functions, exceptions and the standard library applied to RESTCONF JSON fixtures; build a schema-validated JSON VLAN plan from CSV and repair broken JSON files. |
| [encor-lab-16-03-python-audit-tool-package-tests](labs/encor-lab-16-03-python-audit-tool-package-tests/README.md) | Advanced: a packaged config-audit tool (dataclasses, enums, generators, rule registry, JSON-schema reports, threaded Netmiko collection) with pytest tests and four classic Python bugs to troubleshoot. |

## References

- Python tutorial — <https://docs.python.org/3/tutorial/>
- Netmiko — <https://github.com/ktbyers/netmiko>
- Paramiko documentation — <https://docs.paramiko.org/>
- ntc-templates — <https://github.com/networktocode/ntc-templates>
- RFC 8259 — The JSON Data Interchange Format — <https://www.rfc-editor.org/rfc/rfc8259>

## ملخص بالعربية

يحتاج مهندس الشبكات إلى قراءة سكربتات Python وفهمها: المتغيرات وأنواع البيانات (**list** و **dict** و tuple و set)،
والحلقات `for` والشروط `if`، والدوال، واستيراد الوحدات، ومعالجة الأخطاء بـ `try/except`.
الـ **JSON** يقابل الـ dict والـ list في Python، وله قواعد صارمة: علامات تنصيص مزدوجة، لا فواصل زائدة، ولا تعليقات.

لأتمتة SSH: **Paramiko** مكتبة منخفضة المستوى تمنحك تحكماً كاملاً، و **Netmiko** مبنية فوقها وتعرف أنماط موجّه الأوامر
لأكثر من مئة نظام وتوفّر `send_command` و `send_config_set` و `save_config`، ويمكنها تحويل المخرجات إلى بيانات منظمة بـ **TextFSM**.

الأتمتة الآمنة تعني: تشغيلاً تجريبياً (**dry-run**) افتراضياً، وقراءة كلمات المرور من متغيرات البيئة أو `getpass`،
والتحقق من مفاتيح المضيف، ومهلات زمنية (**timeouts**) لكل اتصال وأمر، وعدداً محدوداً من الاتصالات المتزامنة،
وأخذ نسخة احتياطية ومقارنة قبل التغيير وبعده.
