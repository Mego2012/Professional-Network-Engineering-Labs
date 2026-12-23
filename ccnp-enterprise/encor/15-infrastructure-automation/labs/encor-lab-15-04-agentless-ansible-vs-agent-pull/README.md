# Lab 15-04 — Agentless Push vs Agent-Based Pull: Ansible, Puppet and Chef on a Router and a Server

| Item | Value |
|---|---|
| Lab ID | `encor-lab-15-04-agentless-ansible-vs-agent-pull` |
| Track / Module | CCNP ENCOR — [15 Infrastructure Automation](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Ubuntu control node with ansible-core 2.15+ and `cisco.ios`/`ansible.netcommon`; Ubuntu 24.04 server VM with Puppet from the Ubuntu archive; Catalyst 8000V 17.9+ (CML reference image or own licence; IOL-XE on CML-Free); optional Cinc Client — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.7 Compare agent vs. agentless configuration management tools (Chef, Puppet, Ansible, Terraform) |
| Validation status | Static review — playbooks pass `ansible-playbook --syntax-check` and `yamllint`; the Jinja2 template was rendered locally; Puppet, Chef and device runs not executed |

## 1. Objective

- Apply one configuration intent to a router and a server with **Ansible** and observe what "agentless" means:
  where the module code runs, what each target must have installed, and which transport is used.
- Apply the same intent to the server with **Puppet** run periodically on the node, and observe what "agent-based
  pull" means: who starts the run, how often, and what happens to manual changes between runs.
- Read the equivalent **Chef** recipe (optionally run it with Cinc Client) and map its resources to Puppet and Ansible.
- Measure and record evidence (install footprint, open ports, run trigger, drift correction time, idempotency) in a
  comparison matrix, and place **Terraform** in the same matrix (agentless, API-driven, stateful — practised in
  Lab 15-05).

## 2. Scenario

The network team uses Ansible for routers. The server team wants to reuse it for Linux, but the security team asks
why the server team's old Puppet setup "fixed changes by itself" and Ansible does not. Before a decision meeting you
must show, with evidence from a lab, how agentless push and agent-based pull really differ — on a device that can run
agents (Linux) and on one that cannot (IOS XE).

## 3. Required Devices

| Device | Role | Image / software | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Ansible control node, NTP/syslog 10.0.99.50 | Ubuntu 22.04/24.04, ansible-core 2.15+, `ansible-galaxy collection install -r requirements.yml` | 1 | Yes |
| R1 | Agentless network node | Catalyst 8000V 17.9+ | 1 | CML reference image or own licence; IOL-XE on CML-Free (use `Ethernet0/0`) |
| LINUX1 | Managed server | Ubuntu 24.04 cloud image; Puppet (`apt install puppet-agent` on 24.04, `apt install puppet` on 22.04); optional Cinc Client | 1 | Yes (package download once through EXT) |
| SW-MGMT | Management segment | Unmanaged switch / bridge | 1 | Built in |
| EXT | Internet access for package installs | Emulator NAT/external connector | 1 | Built in |

Puppet from the Ubuntu archive installs `/usr/bin/puppet`; Puppet's own packages use `/opt/puppetlabs/bin/puppet`.
Both work with this lab. Chef Infra Client needs licence acceptance; the lab uses **Cinc Client**, the free
community build of the same code, which accepts the same recipe.

## 4. Topology

```mermaid
flowchart LR
    A["AUTOMATION 10.0.99.50<br/>ansible-core"] --- SW["SW-MGMT<br/>10.0.99.0/24"]
    SW -- "Gi1 10.0.99.11" --- R1["R1 Cat8000V<br/>no agent possible"]
    SW -- "eth0 10.0.99.21" --- L1["LINUX1 Ubuntu<br/>Python, Puppet, Cinc"]
    L1 -- "eth1 DHCP" --- EXT["EXT (packages)"]
```

```mermaid
sequenceDiagram
    participant C as Control node (Ansible)
    participant R as R1 / LINUX1
    C->>R: SSH (push, when a person or pipeline runs it)
    Note over C,R: Router: module runs on C, sends CLI.<br/>Linux: Python module copied to R and run there.
    participant P as Puppet on LINUX1
    loop every run interval (timer)
        P->>P: compile catalog / apply, correct drift
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTOMATION | eth0 | 10.0.99.50/24 | Ansible, NTP, syslog |
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| LINUX1 | eth0 | 10.0.99.21/24 | Management |
| LINUX1 | eth1 | DHCP | Package downloads only |

## 6. VLAN Table

Not applicable — a flat management segment; no VLANs are configured.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) / [configs/final/R1.cfg](configs/final/R1.cfg) | R1 before and after the Ansible push |
| [ansible.ini](ansible.ini), [inventory/hosts.yml](inventory/hosts.yml), [inventory/group_vars/](inventory/group_vars/all.yml) | Inventory, intent (`all.yml`) and connection settings (credentials from environment variables) |
| [playbooks/01_reachability.yml](playbooks/01_reachability.yml) | What each target needs (Task 2) |
| [playbooks/02_push_baseline.yml](playbooks/02_push_baseline.yml) | Push the intent (Task 3) |
| [playbooks/03_drift_check.yml](playbooks/03_drift_check.yml) | Detect drift without changing it (Task 5) |
| [templates/lab-baseline.conf.j2](templates/lab-baseline.conf.j2) | Server baseline file template |
| [puppet/manifests/site.pp](puppet/manifests/site.pp), [puppet/systemd/](puppet/systemd/lab-puppet-pull.timer) | Same intent in Puppet; timer that runs it periodically |
| [chef/cookbooks/baseline/recipes/default.rb](chef/cookbooks/baseline/recipes/default.rb) | Same intent in Chef |

## 8. Implementation Steps

**Task 1 — Prepare access.** Load [configs/initial/R1.cfg](configs/initial/R1.cfg) (replace `CHANGE_ME_LAB_ONLY`).
On LINUX1 create user `labadmin` with sudo. On AUTOMATION:

```bash
cd ccnp-enterprise/encor/15-infrastructure-automation/labs/encor-lab-15-04-agentless-ansible-vs-agent-pull
python3 -m venv ~/venv-ansible && . ~/venv-ansible/bin/activate && pip install ansible-core paramiko
ansible-galaxy collection install -r requirements.yml
export ANSIBLE_CONFIG="$PWD/ansible.ini" LAB_NET_USER=netadmin LAB_LINUX_USER=labadmin
read -rsp "Router password: " LAB_NET_PASSWORD && export LAB_NET_PASSWORD
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N "" -q || true
ssh-copy-id labadmin@10.0.99.21
ssh-keyscan 10.0.99.11 10.0.99.21 >> ~/.ssh/known_hosts
```

**Task 2 — What does each target need?** Record the evidence in the matrix (Task 7).

1. On LINUX1: `which python3; dpkg -l | grep -Ei 'puppet|cinc|ansible' || echo none; sudo ss -tlnp`. Note that only
   `sshd` listens and no configuration-management software is installed.
2. Run `ansible-playbook playbooks/01_reachability.yml -K -vvv | tee /tmp/run-vvv.txt`.
3. In the output find, for LINUX1, the `PUT ... AnsiballZ_ping.py` (module copied over SFTP/SCP), the remote
   `python3` execution and the `rm -f -r ... ansible-tmp-...` cleanup. For R1 find `network_cli` and
   `ansible-connection` — there is no file transfer to the router; the module runs on the control node and sends CLI
   commands over the SSH session.
4. Simulate a server without Python: `ansible LINUX1 -K -m ansible.builtin.ping -e ansible_python_interpreter=/usr/bin/python9`.
   The module fails (`/usr/bin/python9: not found`). For R1 the interpreter that matters is the **control node's**,
   because network modules run there. Conclusion: "agentless" still has prerequisites — SSH plus Python on servers;
   SSH (or an API) on network devices.

**Task 3 — Push the intent with Ansible.**

```bash
ansible-playbook playbooks/02_push_baseline.yml -K --check --diff     # preview
ansible-playbook playbooks/02_push_baseline.yml -K                    # apply
ansible-playbook playbooks/02_push_baseline.yml -K                    # second run
```

The second run must report `changed=0` on both hosts (idempotency). Verify on R1
`show running-config | include ntp server|logging host|banner` and on LINUX1 `cat /etc/motd /etc/lab-baseline.conf`.

**Task 4 — Same intent with Puppet, as a periodic local agent.**

```bash
# on LINUX1
sudo apt-get update && sudo apt-get install -y puppet-agent      # Ubuntu 24.04 (22.04: puppet)
sudo mkdir -p /opt/lab-puppet && sudo cp -r ~/puppet/manifests /opt/lab-puppet/   # copy puppet/ from AUTOMATION first (scp -r)
sudo puppet apply --noop /opt/lab-puppet/manifests/site.pp        # preview: shows content changes (Ansible header vs Puppet header)
sudo puppet apply /opt/lab-puppet/manifests/site.pp
sudo puppet apply /opt/lab-puppet/manifests/site.pp               # second run: no "changed" notices
sudo cp ~/puppet/systemd/lab-puppet-pull.* /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now lab-puppet-pull.timer
systemctl list-timers lab-puppet-pull.timer
```

Now **both** tools claim `/etc/lab-baseline.conf` and they disagree on the header line. Run playbook 02 again and wait
two minutes: watch the file flip (`watch -n 10 head -1 /etc/lab-baseline.conf`). This is the classic problem of two
tools owning the same resource. Decide an owner: for the rest of the lab Puppet owns LINUX1; Ansible keeps R1.

In production the Puppet agent (`puppet agent`, default interval 30 minutes) pulls a catalog that a Puppet server
compiles for it over HTTPS port 8140 with certificate-based identity; the timer here reproduces the **behaviour**
(periodic, node-initiated enforcement) without a server.

**Task 5 — Drift: who notices, and when?**

1. On LINUX1: `echo "hacked" | sudo tee /etc/motd`. Note the time. Run `journalctl -t puppet-apply -f` (or
   `journalctl -u lab-puppet-pull.service -f`) and record when Puppet corrects it (≤ 2 minutes + run time).
2. On R1: `configure terminal` → `no ntp server 10.0.99.50` → `end`. Wait five minutes: nothing changes it back.
   Run `ansible-playbook playbooks/02_push_baseline.yml -K --check --diff -l R1`: Ansible reports the drift only when it
   is run, and fixes it only when run without `--check`.
3. Stop the timer (`sudo systemctl stop lab-puppet-pull.timer`), change `/etc/motd` again and run
   `ansible-playbook playbooks/03_drift_check.yml -K -l LINUX1` to see Ansible's drift report for the server.
   Start the timer again.

**Task 6 (optional) — Chef.** Read [chef/cookbooks/baseline/recipes/default.rb](chef/cookbooks/baseline/recipes/default.rb)
and write the mapping `file` (Chef) = `file` (Puppet) = `ansible.builtin.copy`/`template` (Ansible). Optionally install
Cinc Client on LINUX1 following the Cinc project's install instructions, stop the Puppet timer, then:

```bash
cd ~/chef && sudo cinc-client --local-mode --override-runlist 'recipe[baseline]'
```

Chef in production also uses an agent (`chef-client`, typically every 30 minutes) pulling cookbooks from a Chef Infra
Server; the recipe is imperative Ruby DSL evaluated in order, while the Puppet manifest is a declarative catalog.

**Task 7 — Fill the comparison matrix with your evidence.**

| Question | Ansible (R1) | Ansible (LINUX1) | Puppet (LINUX1) | Chef (LINUX1) | Terraform (Lab 15-05) |
|---|---|---|---|---|---|
| Software required on the target | | | | | |
| Listening ports / outbound connections on the target | | | | | |
| Who starts a run, how often | | | | | |
| Where the logic executes | | | | | |
| Language / style (declarative, procedural) | | | | | |
| Drift corrected automatically? Time measured | | | | | |
| Keeps a state file / catalog? | | | | | |
| Fit for network devices without an agent | | | | | |

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Linux module transfer | `grep -E "PUT .*AnsiballZ_ping" /tmp/run-vvv.txt` | One line for LINUX1, none for R1 |
| Router path | `grep -c network_cli /tmp/run-vvv.txt` | > 0 |
| Push applied | R1 `show running-config \| include ntp server\|logging host` | `ntp server 10.0.99.50`, `logging host 10.0.99.50` |
| Idempotent push | Third command of Task 3 | `changed=0` for R1 and LINUX1 |
| Puppet idempotent | Second `puppet apply` | No `content changed` notice |
| Puppet timer | `systemctl list-timers lab-puppet-pull.timer` | Next run within 2 minutes |
| Drift self-heals with Puppet | Task 5 step 1 | `/etc/motd` restored within ~2 minutes, journal shows `content changed` |
| Drift persists with Ansible | Task 5 step 2 | `--check --diff` shows `ntp server 10.0.99.50` to be added; R1 unchanged until a real run |

## 10. Expected Output

Representative excerpts.

```text
<10.0.99.21> SSH: EXEC ssh -C -o ControlMaster=auto ... labadmin@10.0.99.21 '/bin/sh -c '"'"'echo ~labadmin && sleep 0'"'"''
<10.0.99.21> PUT /home/user/.ansible/tmp/ansible-local-.../tmpab12cd TO /home/labadmin/.ansible/tmp/ansible-tmp-.../AnsiballZ_ping.py
<10.0.99.21> SSH: EXEC ... '/usr/bin/python3 /home/labadmin/.ansible/tmp/ansible-tmp-.../AnsiballZ_ping.py && sleep 0'
...
<10.0.99.11> attempting to start connection
<10.0.99.11> using connection plugin ansible.netcommon.network_cli

PLAY RECAP *********************************************************************
LINUX1                     : ok=2    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
R1                         : ok=3    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
```

```text
Dec 23 14:02:11 linux1 puppet-apply[2210]: (/Stage[main]/Main/Node[default]/File[/etc/motd]/content) content changed '{sha256}1f0e...' to '{sha256}9a7c...'
Dec 23 14:02:11 linux1 puppet-apply[2210]: Applied catalog in 0.04 seconds
```

## 11. Troubleshooting Scenarios

**Fault A — Linux play: `Missing sudo password`.**
*Break it:* run playbook 02 without `-K`.
*Symptom:* `fatal: [LINUX1]: FAILED! => {"msg": "Missing sudo password"}`; R1 still succeeds.
*Diagnose:* `become` on Linux uses sudo on the target; on R1 it is `enable` with the password from the environment.
*Fix:* add `-K` (or a sudoers rule for the lab user). Do not put the password in group_vars.

**Fault B — R1 unreachable: `ssh connection failed: ... host key`.**
*Break it:* rebuild R1 (new host key) without updating `known_hosts`.
*Symptom:* `network_cli` reports a host-key mismatch.
*Diagnose:* `ssh-keygen -F 10.0.99.11`; `host_key_checking = True` in `ansible.ini` is intentional.
*Fix:* `ssh-keygen -R 10.0.99.11 && ssh-keyscan 10.0.99.11 >> ~/.ssh/known_hosts` after verifying the new key.

**Fault C — Puppet never corrects drift.**
*Break it:* `sudo systemctl disable --now lab-puppet-pull.timer`.
*Symptom:* `/etc/motd` stays modified.
*Diagnose:* `systemctl list-timers --all | grep lab-puppet`; `journalctl -u lab-puppet-pull.service`. An agent-based
tool is only self-healing while the agent runs; a stopped or failing agent is its own monitoring problem.
*Fix:* re-enable the timer; in production monitor last-run reports.

**Fault D — Two tools fighting.**
*Break it:* Task 4 with the timer enabled and the Ansible push in a loop.
*Symptom:* `/etc/lab-baseline.conf` header alternates; both tools always report `changed`.
*Diagnose:* both tools report a change on every run for the same resource — a sure sign of shared ownership.
*Fix:* one owner per resource (exclude it from one tool, or let Ansible install and configure the agent only).

## 12. Final Solution

R1 after the push: [configs/final/R1.cfg](configs/final/R1.cfg). LINUX1: `/etc/motd` and `/etc/lab-baseline.conf` as
written by Puppet, `lab-puppet-pull.timer` enabled. Reference matrix:

| Question | Ansible (R1) | Ansible (LINUX1) | Puppet (LINUX1) | Chef (LINUX1) | Terraform |
|---|---|---|---|---|---|
| Software on target | None beyond SSH server | SSH + Python 3 | Puppet agent (Ruby runtime) | Chef/Cinc client (Ruby runtime) | None (uses the device or cloud API) |
| Ports / connections | Inbound SSH 22 | Inbound SSH 22 | Agent → server HTTPS 8140 (outbound) | Client → server HTTPS 443 (outbound) | Control host → API (e.g. RESTCONF 443) |
| Run trigger | Person/pipeline (push) | Person/pipeline (push) | Agent timer, default 30 min (pull) | Client interval, typically 30 min (pull) | Person/pipeline (`terraform apply`) |
| Logic executes | Control node | Target (Python) | Target (agent) | Target (client) | Control host (provider plugin) |
| Language / style | YAML playbooks, procedural order with declarative modules | Same | Puppet DSL, declarative | Ruby DSL, procedural order | HCL, declarative |
| Drift auto-corrected | No — only on next run | No — only on next run | Yes, next agent run (~2 min here) | Yes, next client run | No — `plan` shows it, `apply` fixes it |
| State | None (reads device each run) | None | Catalog per run, reports | Node object on server | State file (`terraform.tfstate`) |
| Fit for agentless network devices | Native (network_cli, NETCONF, httpapi) | — | Limited (proxy/device modules) | Limited | Good where an API provider exists (e.g. IOS XE RESTCONF) |

## 13. Lessons Learned

- "Agentless" means no long-running software installed for the tool — not "no prerequisites": servers still need
  SSH and Python, network devices need SSH or an API.
- Push tools act when someone runs them; pull agents act on a schedule and therefore self-heal drift, at the cost of
  an agent to install, secure, upgrade and monitor.
- Network operating systems usually cannot host a third-party agent, which is why agentless push (Ansible) and
  API-driven tools (Terraform) dominate network automation.
- One owner per resource: two tools managing the same object produce endless "changed" runs.

## 14. Cleanup and Reset

```bash
# LINUX1
sudo systemctl disable --now lab-puppet-pull.timer
sudo rm -f /etc/systemd/system/lab-puppet-pull.service /etc/systemd/system/lab-puppet-pull.timer
sudo systemctl daemon-reload
sudo rm -rf /opt/lab-puppet /etc/lab-baseline.conf && sudo truncate -s 0 /etc/motd
sudo apt-get purge -y puppet-agent puppet cinc 2>/dev/null; sudo apt-get autoremove -y
# AUTOMATION
rm -f /tmp/run-vvv.txt
unset LAB_NET_USER LAB_NET_PASSWORD LAB_LINUX_USER ANSIBLE_CONFIG
```

```text
R1(config)# no ntp server 10.0.99.50
R1(config)# no logging host 10.0.99.50
R1(config)# no banner login
```

Or delete the emulator project and rebuild from `configs/initial/`.
