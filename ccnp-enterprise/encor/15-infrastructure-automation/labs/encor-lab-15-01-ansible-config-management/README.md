# Lab 15-01 — Ansible Configuration Management for Cisco IOS Routers

| Item | Value |
|---|---|
| Lab ID | `encor-lab-15-01-ansible-config-management` |
| Track / Module | CCNP ENCOR — [15 Infrastructure Automation](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 (IOSv + Ubuntu VM/container) |
| Requirements | IOSv 15.9 ×3 (CML reference image or own licence; IOL on CML-Free), Ubuntu with ansible-core 2.16+ and free collections |
| Exam mapping | ENCOR 350-401 v1.2 — Automation: configuration management tools (Ansible), EEM |
| Validation status | Static review — playbooks pass `ansible-playbook --syntax-check`, configs checked by `tools/lint_configs.py`; not executed against devices |

## 1. Objective

- Structure an Ansible project: config file, inventory, group/host variables, playbooks, templates, collection requirements.
- Keep credentials out of the repository (environment variables, optionally Ansible Vault).
- Gather facts and produce per-device documentation automatically.
- Back up configurations before change.
- Apply an idempotent, templated baseline with `--check --diff` previews and `serial: 1` canary rollout.
- Configure interfaces, addressing and OSPF from structured data using `cisco.ios` resource modules.
- Verify the result automatically (adjacency counts, reachability) and deploy an EEM applet with Ansible.

## 2. Scenario

A regional ISP-style transport network of three routers is managed by hand, and every
engineer configures NTP, logging and OSPF slightly differently. The team adopts Ansible
with Git as the source of truth: routers receive only a minimal bootstrap by console;
everything else comes from playbooks. You build and run the project, prove idempotency
and practise the safe-change workflow.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1, R2, R3 | Managed routers | IOSv 15.9 (Cat8000v works; adjust interface names in host_vars) | 3 |
| SW-MGMT | Out-of-band management segment | Unmanaged emulator switch/bridge | 1 |
| ANSIBLE | Control node | Ubuntu 22.04/24.04, Python 3.10+, `ansible-core` 2.16+, `ansible-pylibssh` or `paramiko`, `chrony` | 1 |

## 4. Topology

```mermaid
flowchart TB
    ANS["ANSIBLE control node<br/>10.0.99.50 (also NTP + syslog)"] --- MG["SW-MGMT<br/>10.0.99.0/24 OOB"]
    MG -- "Gi0/0 10.0.99.11" --- R1["R1<br/>Lo0 10.0.0.1"]
    MG -- "Gi0/0 10.0.99.12" --- R2["R2<br/>Lo0 10.0.0.2"]
    MG -- "Gi0/0 10.0.99.13" --- R3["R3<br/>Lo0 10.0.0.3"]
    R1 -- "Gi0/1 10.255.0.1 — 10.255.0.0/30 — Gi0/1 .2" --- R2
    R2 -- "Gi0/2 10.255.0.5 — 10.255.0.4/30 — Gi0/1 .6" --- R3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Managed by |
|---|---|---|---|
| R1 | Gi0/0 | 10.0.99.11/24 | Bootstrap (console) |
| R1 | Loopback0 | 10.0.0.1/32 | Playbook 04 |
| R1 | Gi0/1 | 10.255.0.1/30 | Playbook 04 |
| R2 | Gi0/0 | 10.0.99.12/24 | Bootstrap |
| R2 | Loopback0 | 10.0.0.2/32 | Playbook 04 |
| R2 | Gi0/1 / Gi0/2 | 10.255.0.2/30 / 10.255.0.5/30 | Playbook 04 |
| R3 | Gi0/0 | 10.0.99.13/24 | Bootstrap |
| R3 | Loopback0 | 10.0.0.3/32 | Playbook 04 |
| R3 | Gi0/1 | 10.255.0.6/30 | Playbook 04 |
| ANSIBLE | eth0 | 10.0.99.50/24 | — |

The management network is not advertised into OSPF; Ansible never depends on the
routing it is configuring.

## 6. VLAN Table

Not applicable — routed links and a flat, unmanaged out-of-band management segment.

## 7. Configuration Files

| Item | File |
|---|---|
| Ansible config (use `export ANSIBLE_CONFIG=$PWD/ansible.ini`) | [ansible.ini](ansible.ini) |
| Collections | [requirements.yml](requirements.yml) |
| Inventory | [inventory/hosts.yml](inventory/hosts.yml) |
| Group variables (connection + baseline data) | [inventory/group_vars/ios_routers.yml](inventory/group_vars/ios_routers.yml) |
| Host variables | [R1](inventory/host_vars/R1.yml) · [R2](inventory/host_vars/R2.yml) · [R3](inventory/host_vars/R3.yml) |
| Playbooks | [01_facts](playbooks/01_facts.yml) · [02_backup](playbooks/02_backup.yml) · [03_baseline](playbooks/03_baseline.yml) · [04_routing](playbooks/04_routing.yml) · [05_verify](playbooks/05_verify.yml) |
| Templates | [baseline.j2](templates/baseline.j2) · [facts_report.j2](templates/facts_report.j2) |
| Bootstrap (initial) configs | [R1](configs/initial/R1.cfg) · [R2](configs/initial/R2.cfg) · [R3](configs/initial/R3.cfg) |
| Expected final configs | [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) |

The Ansible configuration file is named `ansible.ini` rather than `ansible.cfg`
because this repository's linter treats every `*.cfg` file as a Cisco device
configuration. Ansible accepts any file name through `ANSIBLE_CONFIG`.

## 8. Implementation Steps

**Task 1 — Bootstrap the routers by console.** Paste `configs/initial/<R>.cfg`, replace
the placeholder secret with your own lab secret, then run `crypto key generate rsa
modulus 2048`. From the control node, `ssh netadmin@10.0.99.11` once per router — this
verifies credentials and adds the host keys to `~/.ssh/known_hosts` (the project keeps
`host_key_checking = True`).

**Task 2 — Prepare the control node.**

```bash
python3 -m venv ~/venv-ansible && . ~/venv-ansible/bin/activate
pip install "ansible-core>=2.16" ansible-pylibssh
cd encor-lab-15-01-ansible-config-management
ansible-galaxy collection install -r requirements.yml
export ANSIBLE_CONFIG="$PWD/ansible.ini"
export LAB_NET_USER=netadmin
read -rs LAB_NET_PASSWORD && export LAB_NET_PASSWORD
ansible-inventory --graph
```

`read -rs` prompts without echoing, so the secret never appears on screen or in shell
history. For shared projects, use `ansible-vault encrypt_string` instead.

**Task 3 — Syntax-check everything (no device contact).**

```bash
for p in playbooks/*.yml; do ansible-playbook --syntax-check "$p"; done
```

**Task 4 — Facts and documentation.** `ansible-playbook playbooks/01_facts.yml`
creates `reports/R1.md`, etc., from `ios_facts` (model, version, serial) and the
`l3_interfaces` network resource. Run it before and after Task 7 to see the documentation
update itself.

**Task 5 — Backups.** `ansible-playbook playbooks/02_backup.yml` stores
`backups/<host>_<timestamp>.txt`. Backups contain hashed secrets — keep `backups/` out
of Git (add it to `.gitignore` in your own repository).

**Task 6 — Baseline with a dry run first.**

```bash
ansible-playbook playbooks/03_baseline.yml --check --diff     # preview
ansible-playbook playbooks/03_baseline.yml                    # apply, one router at a time
ansible-playbook playbooks/03_baseline.yml                    # run again: expect changed=0
```

The template lines are written exactly as IOS displays them, which is what makes the
second run report `changed=0`. `serial: 1` + `any_errors_fatal: true` stops the rollout
after the first failing router.

**Task 7 — Routing from structured data.** `ansible-playbook playbooks/04_routing.yml
--diff`. The resource modules translate host_vars into CLI:
`ios_interfaces` → descriptions/`no shutdown`, `ios_l3_interfaces` → `ip address`,
`ios_ospf_interfaces` → `ip ospf 1 area 0` and `ip ospf network point-to-point`. All use
`state: merged`, so nothing outside the data is removed.

**Task 8 — Verify.** `ansible-playbook playbooks/05_verify.yml` waits (up to 60 s) for
the expected number of FULL neighbours per router, asserts the count and pings every
loopback from every router.

**Task 9 — Test the EEM applet.** On R2: `interface Gi0/1` → `shutdown`, wait for the
adjacency to drop, then `more flash:ospf-down.txt` and `show event manager history
events`. Restore with `no shutdown`.

**Task 10 — Drift detection.** Manually run `no logging host 10.0.99.50` on R3, then
`ansible-playbook playbooks/03_baseline.yml --check --diff --limit R3`. The diff shows
the missing line; running without `--check` restores it.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `ansible-inventory --graph` | Control node | Three hosts in `ios_routers` |
| `ansible-playbook --syntax-check playbooks/*.yml` | Control node | YAML and module names valid |
| Second run of 03/04 | Control node | `changed=0` → idempotent |
| `05_verify.yml` PLAY RECAP | Control node | `failed=0` on all hosts |
| `show ip ospf neighbor` | R2 | Two FULL neighbours (R1, R3) |
| `show running-config \| section event manager` | Any router | EEM applet present |
| `show archive log config all` (optional) | Any router | Who changed what (if archive logging enabled) |

## 10. Expected Output

Representative output:

```text
$ ansible-playbook playbooks/03_baseline.yml --check --diff --limit R1
PLAY [Apply the site baseline] *************************************************
TASK [Apply templated global baseline lines] ***********************************
--- before
+++ after
@@ ...
+ntp server 10.0.99.50
+logging host 10.0.99.50
changed: [R1]
...
PLAY RECAP *********************************************************************
R1    : ok=4    changed=3    unreachable=0    failed=0    skipped=0
```

```text
$ ansible-playbook playbooks/03_baseline.yml          # second real run
PLAY RECAP *********************************************************************
R1    : ok=4    changed=0    unreachable=0    failed=0
R2    : ok=4    changed=0    unreachable=0    failed=0
R3    : ok=4    changed=0    unreachable=0    failed=0
```

```text
$ ansible-playbook playbooks/05_verify.yml
TASK [Assert adjacency count] **************************************************
ok: [R1] => { "msg": "R1: 1 OSPF neighbour(s) FULL" }
ok: [R2] => { "msg": "R2: 2 OSPF neighbour(s) FULL" }
ok: [R3] => { "msg": "R3: 1 OSPF neighbour(s) FULL" }
```

```text
R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.3          0   FULL/  -        00:00:36    10.255.0.6      GigabitEthernet0/2
10.0.0.1          0   FULL/  -        00:00:31    10.255.0.1      GigabitEthernet0/1
```

## 11. Troubleshooting Scenarios

**Fault A — Credentials not exported**

- *Break it:* open a new shell and run a playbook without exporting `LAB_NET_PASSWORD`.
- *Symptoms:* `fatal: [R1]: FAILED! => ... Authentication failed` or `unable to open shell`.
- *Diagnose:* `echo ${LAB_NET_USER:-unset}`; `ansible-playbook ... -vvv` shows the user Ansible tried; manual `ssh netadmin@10.0.99.11`.
- *Root cause:* the env lookup returns an empty string.
- *Fix:* export the variables again (or use Vault / `--ask-pass`).

**Fault B — Host key unknown**

- *Break it:* remove the router's entry: `ssh-keygen -R 10.0.99.12`.
- *Symptoms:* `paramiko: BadHostKeyException`/`libssh: host key verification failed` for R2.
- *Root cause:* `host_key_checking = True` refuses unknown keys — by design.
- *Fix:* verify and add the key (`ssh netadmin@10.0.99.12` once, or `ssh-keyscan` after checking the fingerprint on the console with `show crypto key mypubkey rsa`). Do not disable host key checking globally.

**Fault C — Baseline never idempotent**

- *Break it:* in `templates/baseline.j2` change `ip domain name` to the abbreviated `ip domain-n {{ domain_name }}`.
- *Symptoms:* every run reports `changed` for the baseline task although the device is correct.
- *Diagnose:* `--diff` shows the same line added each run; compare with `show running-config | include domain`.
- *Root cause:* `ios_config` compares text; the device stores the full keyword form.
- *Fix:* write lines exactly as `show running-config` displays them.

**Fault D — Wrong data in host_vars breaks OSPF**

- *Break it:* in `host_vars/R3.yml` set the Gi0/1 address to `10.255.0.10/30` and run 04 then 05.
- *Symptoms:* 05_verify fails on R2 and R3 after six retries: adjacency count 1 instead of 2 on R2.
- *Diagnose:* `show ip ospf interface brief` on R3 (different subnet), `show ip interface brief`.
- *Root cause:* the source of truth was wrong; automation applied the error consistently and the verification playbook caught it.
- *Fix:* correct the YAML (`10.255.0.6/30`) and re-run 04. A new primary `ip address` replaces the old one on IOS, so `merged` is enough here; a stale *secondary* address would need `replaced`.

## 12. Final Solution

The project in this directory is the solution: run the playbooks in order 01 → 05 after
the console bootstrap. The resulting router configurations are in
[configs/final/R1.cfg](configs/final/R1.cfg), [R2.cfg](configs/final/R2.cfg) and
[R3.cfg](configs/final/R3.cfg): baseline timestamps, domain, NTP and syslog to
10.0.99.50, banner, EEM applet `OSPF-DOWN-EVIDENCE`, point-to-point links and OSPF area 0
with interface-level `ip ospf 1 area 0`.

## 13. Lessons Learned

- Separate data (inventory, vars) from logic (playbooks) and presentation (templates).
- Always preview with `--check --diff`, back up first and roll out serially.
- Idempotency depends on writing configuration the way the device displays it.
- Resource modules with `merged` are safe defaults; use `overridden` only with complete data.
- Automate verification as well as configuration — the verify playbook is your regression test.
- Credentials belong in environment variables or Vault, and host key checking stays on.

> **ملاحظة:** Ansible لا يحتاج إلى وكيل على الموجّه؛ الوحدات تعمل على جهاز التحكم وترسل أوامر CLI عبر SSH.

## 14. Cleanup and Reset

Remove what the playbooks created and return the routers to their starting state:

```bash
rm -rf reports/ backups/                      # generated by playbooks 01 and 02
unset LAB_NET_USER LAB_NET_PASSWORD ANSIBLE_CONFIG
```

On each router remove the applet and the evidence file, or reload the initial configuration:

```text
R1(config)# no event manager applet OSPF-DOWN-EVIDENCE
R1# delete /force flash:ospf-down.txt
R1# configure replace flash:initial.cfg force     ! if you saved configs/initial/R1.cfg there
```

Or delete the CML/GNS3/EVE-NG project and rebuild it from `configs/initial/` to repeat the lab.
