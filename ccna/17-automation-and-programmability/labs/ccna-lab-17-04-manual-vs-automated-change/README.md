# Lab 17-04 — Manual vs Automated Change: Time and Error Rate with CLI, Netmiko, Ansible and a Terraform Plan

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-04-manual-vs-automated-change` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 1 Fundamentals — measure what automation changes, first contact with Ansible and Terraform |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | CML, GNS3, EVE-NG (3 × IOSv + Ubuntu VM) |
| Requirements | Cisco IOSv 15.9, Ubuntu VM with Python 3.10+, Netmiko, ansible-core + `cisco.ios`, Terraform 1.5+ (all free except the IOSv image); 4 licensed nodes, fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 6.1, 6.6; CCNA 200-301 v2.0 — 5.3, 5.5 |
| Validation status | Static review — Python checked with `ruff` and offline `pytest`, playbook passed `ansible-playbook --syntax-check`; not executed against IOSv |

## 1. Objective

- Apply the same operations standard (NTP, syslog, SNMP location, timestamps, DNS lookup) to three routers **by hand**
  and **with automation**, and record the time per device for each method.
- Measure the **error rate** of each method with an automated compliance check that finds missing and mistyped lines.
- Project both methods to a 500-router fleet and explain, with your own numbers, how automation changes network management
  (speed, consistency, scale, auditability).
- Push the standard with an **Ansible** playbook, prove **idempotency** (second run `changed=0`) and use `--check --diff`.
- Use **Terraform**'s `plan` → `apply` → `plan` cycle against a provider-free target to see declarative desired state,
  the state file and idempotency (`-detailed-exitcode` 2 then 0).

## 2. Scenario

The operations team has approved change **CHG-1704**: every router must send syslog to the new collector, synchronise to
the lab NTP server, stop trying to resolve mistyped commands as host names, timestamp log messages and carry its rack
location in SNMP. There are three routers today; the same change will later go to 500 branch routers.

The manager wants evidence, not opinions: *how long does the change take per router by hand and with automation, and how
many routers end up wrong?* You will produce a small table that answers both questions and recommend a method.

| Standard item (OPS-STD-04) | Value |
|---|---|
| NTP server | 10.0.99.123 |
| Syslog destination / level | 10.0.99.100 / notifications |
| Log timestamps | `service timestamps log datetime msec` |
| DNS lookup of mistyped commands | disabled |
| SNMP location | `HQ rack <n>` (R1 = 1, R2 = 2, R3 = 3) |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1, R2, R3 | Managed routers | Cisco IOSv 15.9 (CML reference image; GNS3/EVE-NG with your own image) | 3 |
| AUTO1 | Automation host | Ubuntu 22.04/24.04 VM: Python 3.10+, `netmiko`, `PyYAML`, `pytest`, `ansible-core` + `cisco.ios`, Terraform 1.5+ | 1 |
| MGMT-SW | Management LAN | Unmanaged switch (CML `unmanaged_switch`, GNS3 Ethernet switch) | 1 |

> **Requirements and licensing:** IOSv is a CML reference platform image (CML-Free includes IOL instead, and
> `tools/cml_lab.py --profile free` converts the interface names to IOL; the IOS commands in this lab are identical on IOL).
> Python, Netmiko, Ansible and Terraform are free. Terraform in this lab uses only the built-in `terraform_data` resource,
> so `terraform init` downloads no provider. Four licensed nodes plus an unmanaged switch fit the CML-Free 5-node limit.
> Packet Tracer is not suitable (no SSH from a Linux automation host).

## 4. Topology

```mermaid
flowchart TB
    AUTO1["AUTO1 Ubuntu<br/>ens3 10.0.99.100/24<br/>stdctl.py · Ansible · Terraform"] --- SW["MGMT-SW<br/>10.0.99.0/24"]
    SW --- R1["R1 IOSv<br/>Gi0/0 10.0.99.11"]
    SW --- R2["R2 IOSv<br/>Gi0/0 10.0.99.12"]
    SW --- R3["R3 IOSv<br/>Gi0/0 10.0.99.13"]
```

```mermaid
flowchart LR
    STD["standard/ops-standard.yaml<br/>(source of truth)"] --> M["Manual CLI<br/>stopwatch"]
    STD --> N["stdctl.py apply<br/>(Netmiko, parallel SSH)"]
    STD --> A["ansible/standard.yml<br/>(cisco.ios.ios_config)"]
    STD -.->|same values| T["terraform/main.tf<br/>(plan / state only)"]
    M --> C["stdctl.py check<br/>deviations per router"]
    N --> C
    A --> C
    C --> REP["stdctl.py report<br/>time · error rate · projection"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.99.11/24 | Management |
| R2 | GigabitEthernet0/0 | 10.0.99.12/24 | Management |
| R3 | GigabitEthernet0/0 | 10.0.99.13/24 | Management |
| AUTO1 | ens3 | 10.0.99.100/24 | Automation host and syslog collector |
| (not built) | — | 10.0.99.123 | NTP server referenced by the standard; the routers show it as unsynchronised, which is fine for this lab |

## 6. VLAN Table

Not applicable — one flat management segment on an unmanaged switch; no VLANs are configured.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [R2](configs/initial/R2.cfg), [R3](configs/initial/R3.cfg) | Baseline: management address and SSH only (start here) |
| [configs/final/R1.cfg](configs/final/R1.cfg), [R2](configs/final/R2.cfg), [R3](configs/final/R3.cfg) | Baseline + OPS-STD-04 |
| [standard/ops-standard.yaml](standard/ops-standard.yaml) | The change as data (source of truth) |
| [scripts/opsstd.py](scripts/opsstd.py) | Offline logic: validate, render, compliance, timing summary |
| [scripts/stdctl.py](scripts/stdctl.py) | Netmiko CLI: `validate`, `render`, `check`, `apply`, `report` |
| [tests/test_opsstd.py](tests/test_opsstd.py) | Offline unit tests |
| [ansible/inventory.yml](ansible/inventory.yml), [ansible/standard.yml](ansible/standard.yml), [ansible/requirements.yml](ansible/requirements.yml) | Ansible inventory and playbook |
| [terraform/main.tf](terraform/main.tf), [terraform/router.tftpl](terraform/router.tftpl) | Provider-free Terraform configuration |
| [results/timings-example.csv](results/timings-example.csv) | Format of the timing file (example numbers, not measurements) |

Build with `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs initial`, or import into
CML with `tools/cml_lab.py`. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare the routers and AUTO1.** Load `configs/initial/R1..R3.cfg`, run `crypto key generate rsa modulus 2048`
on each router and save (`copy running-config startup-config`) — Task 4 keeps a copy of this baseline to return to between methods.
On AUTO1, from the lab directory:

```bash
sudo ip addr add 10.0.99.100/24 dev ens3 && sudo ip link set ens3 up
python3 -m venv .venv && . .venv/bin/activate
pip install -r scripts/requirements.txt ansible-core
ansible-galaxy collection install -r ansible/requirements.yml
python3 -m pytest -q tests                    # offline: 6 passed
export IOS_USER=netadmin
read -rs IOS_PASSWORD && export IOS_PASSWORD  # typed once, never stored in a file
for ip in 10.0.99.11 10.0.99.12 10.0.99.13; do ping -c1 -W1 $ip >/dev/null && echo "$ip ok"; done
```

**Task 2 — Validate the change before touching a device.**

```bash
python3 scripts/stdctl.py validate
python3 scripts/stdctl.py render --device R2
python3 scripts/stdctl.py check --label baseline; echo "exit=$?"    # exit=2: 6 deviations per router
```

`check` reads `show running-config` over SSH and compares it with the rendered standard. The baseline has six missing
lines on each router — this is the measurement instrument you will use for every method.

**Task 3 — Manual change with a stopwatch.** Open an SSH session to each router (`ssh netadmin@10.0.99.11`) and **type** the
change from the table in section 2 — do not copy and paste, because the point is to measure the normal manual process.
Start the stopwatch when you press Enter on `ssh` and stop it after `copy running-config startup-config` (or `write memory`).

```text
R1# configure terminal
R1(config)# service timestamps log datetime msec
R1(config)# no ip domain lookup
R1(config)# logging trap notifications
R1(config)# logging host 10.0.99.100
R1(config)# snmp-server location HQ rack 1
R1(config)# ntp server 10.0.99.123
R1(config)# end
R1# copy running-config startup-config
```

Record each time in `results/timings.csv`:

```bash
printf 'method,host,seconds\nmanual,R1,<s>\nmanual,R2,<s>\nmanual,R3,<s>\n' > results/timings.csv   # replace <s>
python3 scripts/stdctl.py check --label manual; echo "exit=$?"
```

Write down every deviation `check` reports (`missing` = forgotten or mistyped, `unexpected` = a wrong value that is now on
the device). These are your manual errors.

**Task 4 — Return to the baseline.** In Task 1 you saved the baseline; now also keep a copy that later saves cannot
overwrite. Do this once, before Task 3 if you can (on a fresh router `startup-config` is the baseline):

```text
R1# copy startup-config flash0:baseline.cfg
```

To discard a method's change, replace the running configuration with that file and save:

```text
R1# configure replace flash0:baseline.cfg force
R1# copy running-config startup-config
R1# show running-config | include ^ntp|^logging|^snmp-server location
```

`configure replace` computes and applies the difference (it removes the added lines). IOSv stores files on `flash0:`;
on IOL (CML-Free) use `unix:baseline.cfg`. `python3 scripts/stdctl.py check --label baseline` must again report six
missing lines per router before you test the next method.

> **ملاحظة:** If you saved the manual change before copying the baseline, `startup-config` already contains it. Remove it
> by hand once (`no ntp server 10.0.99.123`, `no logging host 10.0.99.100`, `no snmp-server location`, `no logging trap`,
> `ip domain lookup`, `no service timestamps log datetime msec`), then copy the clean file to `flash0:baseline.cfg`.

**Task 5 — Automated change with Netmiko.**

```bash
python3 scripts/stdctl.py apply; echo "exit=$?"
python3 scripts/stdctl.py check --label netmiko; echo "exit=$?"     # exit=0, all compliant
python3 scripts/stdctl.py apply                                     # second run: sent 0 line(s) everywhere
```

`apply` opens one SSH session per router in parallel, reads the running configuration, sends only the missing lines (and
`no` for unexpected ones), saves, re-checks and appends the per-router time to `results/timings.csv` with method `netmiko`.
Read `apply_one()` in `stdctl.py`: the second run sends nothing because it compares before it changes — the script is
idempotent by design, not by luck.

**Task 6 — Compare the methods.**

```bash
python3 scripts/stdctl.py report --fleet 500 --workers 10
```

Complete this table in your notes with **your** numbers and answer the questions below it.

| Method | s/device | Error rate | Hours for 500 routers |
|---|---|---|---|
| Manual CLI | | | |
| Netmiko (10 parallel sessions) | | | |

1. Which factor dominates the manual time: typing, logging in, or checking your own work?
2. Your manual error rate was measured on 3 routers. What does even a 1 % error rate mean for 500 routers?
3. Which method leaves an audit trail (what was sent, when, to which router)? Where is it?

**Task 7 — The same change with Ansible.** Return to the baseline (Task 4), then:

```bash
cd ansible
ansible-inventory -i inventory.yml --graph
ansible-playbook -i inventory.yml standard.yml --check --diff     # dry run: shows the lines it would add
time ansible-playbook -i inventory.yml standard.yml               # first run: changed on every router
ansible-playbook -i inventory.yml standard.yml                    # second run: changed=0 on every router
cd .. && python3 scripts/stdctl.py check --label ansible          # exit 0
```

Observe the Ansible characteristics: **agentless** (SSH, nothing installed on the routers), **push** model, **inventory**
with group and host variables, **modules** (`cisco.ios.ios_config`, `cisco.ios.ios_command`), a **handler** that saves only
when something changed, and **idempotency** — `ios_config` compares each line with the running configuration before sending it.

**Task 8 — Terraform plan, apply, state and idempotency (provider-free).**

```bash
cd terraform
terraform init                                     # no provider is downloaded
terraform plan -detailed-exitcode; echo "exit=$?"  # exit=2: 3 to add
terraform apply -auto-approve
terraform plan -detailed-exitcode; echo "exit=$?"  # exit=0: no changes (idempotent)
terraform state list
terraform output rendered
terraform plan -var syslog_host=10.0.99.101 -detailed-exitcode; echo "exit=$?"   # exit=2: the change is planned
```

Terraform is **declarative**: `main.tf` says *what* should exist, Terraform compares it with the **state** file
(`terraform.tfstate`) and plans the difference. Here the resources are only data (`terraform_data`); with a real network
provider (for example the IOS XE provider over RESTCONF, or a controller provider) the same plan/apply cycle would change
devices. Compare: Ansible has no state file — it asks the device every run.

## 9. Verification

| # | Check | Proves |
|---|---|---|
| 1 | `python3 -m pytest -q tests` → `6 passed` | The compliance logic detects missing lines and typos |
| 2 | `stdctl.py check --label baseline` → 6 missing per router, exit 2 | The measuring tool sees the starting point |
| 3 | `stdctl.py check --label manual` | Your manual error count (0 or more deviations) |
| 4 | `stdctl.py check --label netmiko` → all `COMPLIANT`, exit 0 | Automated push produced the standard on every router |
| 5 | Second `stdctl.py apply` → `sent 0 line(s)` | Script idempotency |
| 6 | `stdctl.py report` | Time per device, error rate and 500-router projection per method |
| 7 | Second `ansible-playbook ... standard.yml` → `changed=0` for R1–R3 | Ansible idempotency |
| 8 | `terraform plan -detailed-exitcode` → 2 before apply, 0 after | Declarative desired state + state file; idempotent plan |
| 9 | R1 `show running-config \| include ^ntp\|^logging\|^snmp-server location\|^no ip domain` | Device-side proof of the standard |
| 10 | R1 `show logging \| include Trap\|10.0.99.100` | Syslog host and level active |

## 10. Expected Output

Representative output; your timings will differ.

```text
$ python3 scripts/stdctl.py check --label manual
R1: COMPLIANT
R2: COMPLIANT
R3: 2 DEVIATION(S)
   missing     ntp server 10.0.99.123
   unexpected  ntp server 10.0.99.132
saved results/deviations-manual.json
exit=2

$ python3 scripts/stdctl.py apply
R1: sent 6 line(s) in 7.3 s -> compliant
R2: sent 6 line(s) in 7.1 s -> compliant
R3: sent 6 line(s) in 7.4 s -> compliant
wall-clock for 3 device(s) with 10 worker(s): 7.5 s

$ python3 scripts/stdctl.py report --fleet 500
method     devices  s/device  error rate  hours for 500
manual           3     200.3         33%          27.82
netmiko          3       7.3          0%            0.1
```

```text
R1# show running-config | include ^ntp|^logging|^snmp-server location|^no ip domain
no ip domain lookup
logging trap notifications
logging host 10.0.99.100
snmp-server location HQ rack 1
ntp server 10.0.99.123
```

```text
PLAY RECAP *****************************************************************
R1  : ok=6    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
R2  : ok=6    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
R3  : ok=6    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
```

```text
$ terraform plan -detailed-exitcode
  # terraform_data.router_standard["R1"] will be created
  + resource "terraform_data" "router_standard" {
      + id     = (known after apply)
      + input  = <<-EOT
            ! R1 - OPS-STD-04
            ...
Plan: 3 to add, 0 to change, 0 to destroy.
exit=2
$ terraform plan -detailed-exitcode
No changes. Your infrastructure matches the configuration.
exit=0
```

## 11. Troubleshooting Scenarios

**Fault A — A typo that "looks right"**

- *Break it:* on R3 configure `ntp server 10.0.99.132` instead of `.123` (the most common manual error in this change).
- *Symptoms:* nothing visible in normal operation; `show ntp associations` lists the wrong peer, R3 never synchronises.
- *Diagnose:* `stdctl.py check` → R3 `missing ntp server 10.0.99.123` and `unexpected ntp server 10.0.99.132`.
- *Root cause:* human transcription error; a manual process has no automatic comparison with the approved value.
- *Fix:* `stdctl.py apply --device R3` sends `ntp server 10.0.99.123` and `no ntp server 10.0.99.132`.

**Fault B — Ansible reports "changed" on every run**

- *Break it:* in `standard.yml` change `no ip domain lookup` to the abbreviation `no ip domain-lookup`.
- *Symptoms:* the second run still shows `changed=1` on every router; `--check --diff` always lists the same line.
- *Root cause:* `ios_config` compares text with the running configuration; IOS stores `no ip domain lookup`, so the
  abbreviated line never matches and is resent every time — the playbook is no longer idempotent.
- *Fix:* write lines exactly as `show running-config` displays them.

**Fault C — `stdctl.py` exits 4 for one router**

- *Break it:* on R2 `line vty 0 4` → `transport input telnet`.
- *Symptoms:* `ERROR device communication failed: ... TCP connection to device failed` (or an SSH negotiation error).
- *Diagnose:* `ssh netadmin@10.0.99.12` from AUTO1 fails; console to R2, `show running-config | section line vty`.
- *Fix:* `transport input ssh`. Lesson: automation depends on a working, secured management plane.

**Fault D — Compliance can never pass for the syslog level**

- *Break it:* set `logging_trap: informational` in `ops-standard.yaml`.
- *Symptoms:* `stdctl.py validate` stops with `INVALID ... 'informational' is the IOS default and is not shown in running-config`.
- *Root cause:* IOS hides default values; a check that searches running-config for a default line reports it missing forever.
- *Fix:* choose a non-default level, or check defaults with a `show` command instead of running-config.

## 12. Final Solution

- All three routers carry OPS-STD-04: see [R1](configs/final/R1.cfg), [R2](configs/final/R2.cfg), [R3](configs/final/R3.cfg).
- `stdctl.py check` reports every router `COMPLIANT`; a second `apply`, a second Ansible run and a second `terraform plan`
  all report no changes.
- Measured comparison (your numbers) with a recommendation: automated push for the 500-router rollout, because the time
  per router is lower, parallelism makes the fleet time almost independent of size, and the compliance check makes the error
  rate measurable and correctable.

## 13. Lessons Learned

- Automation's first impact is not speed but **consistency**: the same data produces the same lines on every device, and a
  check can prove it.
- Measure before you argue: time per device × fleet size and error rate × fleet size make the case for automation obvious.
- Idempotency must be designed: compare first, change only the difference, and write lines in running-config format.
- Ansible (agentless, push, no state file) asks the device every run; Terraform (declarative, state file) compares desired
  configuration with its state — both show a plan before changing anything.
- Keep credentials out of files (environment variables, `getpass`, Ansible Vault) and keep the management plane healthy;
  automation is only as reliable as SSH to the device.

### References

- Netmiko: <https://github.com/ktbyers/netmiko>
- Ansible `cisco.ios.ios_config`: <https://docs.ansible.com/ansible/latest/collections/cisco/ios/ios_config_module.html>
- Terraform `terraform_data` resource: <https://developer.hashicorp.com/terraform/language/resources/terraform-data>
- Terraform `plan -detailed-exitcode`: <https://developer.hashicorp.com/terraform/cli/commands/plan>
- Cisco IOS Configuration Replace and Rollback: <https://www.cisco.com/c/en/us/support/ios-nx-os-software/ios-15-4m-t/products-installation-and-configuration-guides-list.html>

## 14. Cleanup and Reset

1. **Routers:** `configure replace flash0:baseline.cfg force` (IOL: `unix:baseline.cfg`) returns to the baseline;
   delete the file afterwards with `delete flash0:baseline.cfg`. For a full reset run
   `write erase`, `reload`, and paste `configs/initial/R<n>.cfg` again (then `crypto key generate rsa modulus 2048`).
2. **Terraform:** `terraform destroy -auto-approve`, then delete `terraform.tfstate*` and `.terraform/`.
3. **Local files:** delete `results/timings.csv` and `results/deviations-*.json` (keep `timings-example.csv`), and the
   virtual environment (`deactivate; rm -rf .venv`).
4. **Credentials:** `unset IOS_USER IOS_PASSWORD`.
5. **Lab:** stop and delete the CML lab or the GNS3 project.
