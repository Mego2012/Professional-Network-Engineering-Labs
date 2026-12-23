# Lab 16-01 — Python SSH Automation with Netmiko and Paramiko

| Item | Value |
|---|---|
| Lab ID | `encor-lab-16-01-netmiko-paramiko-automation` |
| Track / Module | CCNP ENCOR — [16 Python for Network Engineers](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 (IOSv, IOSvL2, Ubuntu VM/container) |
| Requirements | IOSv 15.9 ×2 + IOSvL2 15.2 (CML reference images or own licences; IOL on CML-Free), Ubuntu with free Python packages |
| Exam mapping | ENCOR 350-401 v1.2 — Automation: interpret Python components and scripts; JSON |
| Validation status | Static review — scripts pass `ruff` (E,F,W,B,S) and their `--dry-run`/offline modes were executed; not run against devices |

## 1. Objective

- Set up a reproducible Python environment (venv + `requirements.txt`).
- Read a YAML inventory into Python data classes and filter it by name or group.
- Collect show-command output from several devices in parallel with Netmiko, with timeouts and per-device error handling, and store it as JSON.
- Turn CLI text into structured data with TextFSM and with your own regular expression.
- Push configuration safely: dry run by default, mandatory `--limit`, backup, diff, optional save.
- Use raw Paramiko to understand SSH channels and host-key policies.

## 2. Scenario

The operations team spends an hour every morning logging into devices to copy `show`
outputs into tickets, and NTP/syslog settings are inconsistent. You are asked to deliver
small, safe, reviewable Python tools: a collector the NOC can run read-only, and a change
tool that cannot accidentally touch the whole fleet. Security requires that no password
is ever written to disk and that SSH host keys are verified.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1, R2 | Managed routers | IOSv 15.9 | 2 |
| SW1 | Management switch (and managed device) | IOSvL2 15.2 | 1 |
| AUTOMATION | Script host, NTP (chrony) and syslog (rsyslog) | Ubuntu 22.04/24.04, Python 3.10+ | 1 |

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION<br/>10.0.99.50"] -- "Gi0/2" --- SW1["SW1<br/>Vlan99 10.0.99.21"]
    SW1 -- "Gi0/0 — Gi0/0 10.0.99.11" --- R1["R1<br/>Lo0 10.0.0.1"]
    SW1 -- "Gi0/1 — Gi0/0 10.0.99.12" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi0/1 10.255.0.1 — 10.255.0.0/30 — Gi0/1 10.255.0.2" --- R2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 10.0.99.11/24 | Management |
| R1 | Gi0/1 | 10.255.0.1/30 | Link to R2 |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R2 | Gi0/0 | 10.0.99.12/24 | Management |
| R2 | Gi0/1 | 10.255.0.2/30 | Link to R1 |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| SW1 | Vlan99 | 10.0.99.21/24 | Management SVI |
| AUTOMATION | eth0 | 10.0.99.50/24 | Scripts, NTP, syslog |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports (SW1) |
|---|---|---|---|
| 99 | MGMT | 10.0.99.0/24 | Gi0/0, Gi0/1, Gi0/2, SVI |

## 7. Configuration Files

| Item | File |
|---|---|
| Python dependencies | [scripts/requirements.txt](scripts/requirements.txt) |
| Inventory (no secrets) | [scripts/inventory.yaml](scripts/inventory.yaml) |
| Shared helpers | [scripts/netlab_common.py](scripts/netlab_common.py) |
| Collector (Netmiko, concurrent, read-only) | [scripts/collect_show.py](scripts/collect_show.py) |
| Config pusher (Netmiko, dry-run default) | [scripts/push_config.py](scripts/push_config.py) |
| Raw SSH client (Paramiko) | [scripts/paramiko_exec.py](scripts/paramiko_exec.py) |
| Offline regex parser | [scripts/parse_ip_brief.py](scripts/parse_ip_brief.py) |
| Sample input / snippet | [samples/show_ip_int_brief.txt](scripts/samples/show_ip_int_brief.txt) · [samples/ntp_logging.txt](scripts/samples/ntp_logging.txt) |
| Device configs (final) | [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg) |

## 8. Implementation Steps

**Task 1 — Devices.** Apply the final configs *without* the `ntp`/`logging` lines (those
are pushed by the script in Task 6). Run `crypto key generate rsa modulus 2048` on each.

**Task 2 — Python environment.**

```bash
cd scripts
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
export LAB_NET_USER=netadmin
read -rs LAB_NET_PASSWORD && export LAB_NET_PASSWORD
```

**Task 3 — Host keys.** SSH once to each device (`ssh netadmin@10.0.99.11`), compare
the fingerprint with `show crypto key mypubkey rsa` on the console, and accept it. All
scripts verify keys against `~/.ssh/known_hosts` by default; the `--no-strict-host-key` /
`--accept-unknown-host` options exist only for throwaway labs and print a warning.

**Task 4 — Read the code before running it.** Answer in your notes:

1. In `netlab_common.load_inventory`, what does `wanted.intersection(d.groups)` achieve?
2. Why are `password` and `secret` declared with `field(repr=False)`?
3. In `collect_show.py`, why is `netmiko` imported inside `collect()` rather than at the top?
4. What exit code does `collect_show.py` return if one of three devices fails, and why does that matter for cron/CI?

**Task 5 — Collect.**

```bash
python3 collect_show.py --dry-run
python3 collect_show.py --limit routers -c "show ip interface brief" -c "show version" --textfsm
python3 -m json.tool output/R1_*.json | head -40
```

`ThreadPoolExecutor(max_workers=5)` opens at most five sessions at once; each session has
`conn_timeout`, `auth_timeout` and a per-command `read_timeout`, so a dead device fails in
seconds instead of hanging the run. With `--textfsm`, Netmiko returns `list[dict]` from
the ntc-templates library; if no template exists it returns text and the script stores
`parsed: null`.

**Task 6 — Change safely.**

```bash
python3 push_config.py -f samples/ntp_logging.txt --limit R1            # dry run + backup
python3 push_config.py -f samples/ntp_logging.txt --limit R1 --commit   # apply, show diff
python3 push_config.py -f samples/ntp_logging.txt --limit R1 --commit   # again: "no change"
python3 push_config.py -f samples/ntp_logging.txt --limit routers --limit switches --commit --save
```

The script refuses to run without `--limit`, refuses destructive commands, backs up the
running configuration first, detects `% Invalid` responses, and saves only when the diff
is non-empty.

**Task 7 — Raw Paramiko.**

```bash
python3 paramiko_exec.py 10.0.99.12 "show clock" "show ip route summary"
```

Note how each command uses its own exec channel, and that there is no prompt handling —
which is why interactive or config-mode work is easier with Netmiko.

**Task 8 — Parse offline.** `python3 parse_ip_brief.py samples/show_ip_int_brief.txt
--only-down` prints the two unhealthy interfaces as JSON. Save live output from Task 5 to
a file and parse it the same way; compare the keys with the TextFSM result.

## 9. Verification

| Check | What it proves |
|---|---|
| `ruff check .` and `python3 -m compileall -q .` | Code is lint-clean and compiles |
| `collect_show.py` prints `3/3 devices collected` and exits 0 | Connectivity, credentials, host keys and timeouts OK |
| `output/*.json` contain `"ok": true` and `parsed` lists | Structured collection works |
| Second `push_config.py --commit` prints "no change" | Idempotent change |
| Device: `show running-config \| include ntp\|logging host` | Pushed lines present |
| Device: `show logging \| include CONFIG_I` | Change logged as `Configured from ... by netadmin on vty0 (10.0.99.50)` |
| AUTOMATION: `journalctl -u rsyslog` / `/var/log/syslog` | Devices send syslog after the change |

## 10. Expected Output

Representative output:

```text
$ python3 collect_show.py --limit routers --textfsm
[OK ] R2     -> R2_20261128T101502Z.json
[OK ] R1     -> R1_20261128T101502Z.json
2/2 devices collected
```

```json
{
  "device": "R1",
  "host": "10.0.99.11",
  "ok": true,
  "commands": {
    "show ip interface brief": {
      "raw": "Interface  IP-Address  OK? Method Status  Protocol\nGigabitEthernet0/0 10.0.99.11 YES NVRAM up up\n...",
      "parsed": [
        {"interface": "GigabitEthernet0/0", "ip_address": "10.0.99.11", "status": "up", "proto": "up"},
        {"interface": "GigabitEthernet0/1", "ip_address": "10.255.0.1", "status": "up", "proto": "up"}
      ]
    }
  },
  "prompt": "R1#"
}
```

```text
$ python3 push_config.py -f samples/ntp_logging.txt --limit R1 --commit
COMMIT: 4 line(s) to R1
[R1] backup saved: backups/R1_20261128T102010Z.txt
[R1] diff:
@@ -40,2 +40,4 @@
+ntp server 10.0.99.50
+logging host 10.0.99.50
```

```text
$ python3 collect_show.py --limit R9
no devices matched the inventory/limit
```

## 11. Troubleshooting Scenarios

**Fault A — Unknown host key**

- *Break it:* `ssh-keygen -R 10.0.99.12`, then run the collector.
- *Symptoms:* `[ERR] R2 ... (SSHException: Server '10.0.99.12' not found in known_hosts)`; exit code 1; R1 still collected.
- *Root cause:* strict host-key checking (`ssh_strict=True`, `RejectPolicy`) — the intended behaviour.
- *Fix:* verify the fingerprint on the console and add the key; do not make `--no-strict-host-key` a habit.

**Fault B — Collector hangs on an unreachable device (timeouts removed)**

- *Break it:* shut R2 Gi0/0 and run with `--timeout 120`.
- *Symptoms:* the run waits two minutes before reporting R2; with the default 10 s it fails quickly with `timeout: TCP connection to device failed`.
- *Diagnose:* `ping 10.0.99.12` from AUTOMATION; `show interfaces Gi0/0` on R2.
- *Fix:* `no shutdown`; keep timeouts short and explicit.

**Fault C — Device rejects a pushed line**

- *Break it:* add `ntp server 10.0.99.500` to a copy of the snippet and commit to R1.
- *Symptoms:* `[R1] device rejected a command:` with `% Invalid input detected at '^' marker.`; exit code 1; the backup exists.
- *Root cause:* invalid IPv4 address; the script checks Netmiko's output for IOS error markers instead of assuming success.
- *Fix:* correct the snippet; restore from `backups/` if needed (`configure replace` on IOS-XE, or reapply lines on IOSv).

**Fault D — Credentials missing in a cron job**

- *Break it:* run `env -i python3 collect_show.py < /dev/null`.
- *Symptoms:* `error: LAB_NET_USER is not set and no terminal is available to prompt`, exit code 2.
- *Root cause:* non-interactive environment without the variables; the script refuses to prompt or guess.
- *Fix:* supply credentials through the scheduler's secret store (systemd `LoadCredential=`, CI secrets), never in the crontab line.

## 12. Final Solution

The scripts in [scripts/](scripts/requirements.txt) are the solution. After Task 6 the
devices match [R1.cfg](configs/final/R1.cfg), [R2.cfg](configs/final/R2.cfg) and
[SW1.cfg](configs/final/SW1.cfg): NTP and syslog to 10.0.99.50 and `logging trap
informational`. Collection output is JSON per device; backups are timestamped text files.

## 13. Lessons Learned

- Netmiko removes prompt/paging boilerplate; Paramiko shows what happens underneath.
- Every network call needs a timeout; every device needs its own error handling.
- Make the safe path the default: read-only tools, dry runs, explicit `--commit`, mandatory scope.
- Parse into structured data (TextFSM, regex) — or better, use APIs that return JSON (Module 17).
- Keep secrets out of code and files; keep host-key checking on.

> **ملاحظة:** الأدوات الآمنة تجعل التشغيل التجريبي هو الافتراضي، وتطلب تحديد الأجهزة صراحة قبل أي تغيير.

## 14. Cleanup and Reset

```bash
rm -rf output/ backups/                       # JSON collections and pre-change backups
unset LAB_NET_USER LAB_NET_PASSWORD
deactivate && rm -rf .venv
ssh-keygen -R 10.0.99.11; ssh-keygen -R 10.0.99.12   # forget lab host keys if the devices are rebuilt
```

Revert any change pushed with `push_config.py --commit` by restoring the backup it wrote
(`configure replace flash:<backup>` after copying it to the device) or by deleting and recreating the emulator project
from `configs/final/`.
