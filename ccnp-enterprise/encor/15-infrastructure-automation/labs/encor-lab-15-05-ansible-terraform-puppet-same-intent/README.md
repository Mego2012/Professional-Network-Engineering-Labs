# Lab 15-05 — One Intent, Three Tools: Ansible, Terraform and Puppet Compared

| Item | Value |
|---|---|
| Lab ID | `encor-lab-15-05-ansible-terraform-puppet-same-intent` |
| Track / Module | CCNP ENCOR — [15 Infrastructure Automation](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Any Ubuntu host (Tasks 1–7); CML, EVE-NG or GNS3 for optional Task 8 |
| Requirements | ansible-core 2.15+, Terraform 1.5+ or OpenTofu 1.6+, Puppet 7+ (all free to use); optional Catalyst 8000V 17.9+ (CML reference image or own licence) — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.7 Compare agent vs. agentless configuration management tools (Chef, Puppet, Ansible, Terraform) |
| Validation status | Static review — the Ansible render was run locally and produced [expected/](expected/R1.cfg); Terraform and Puppet code reviewed but not executed; Task 8 not run |

## 1. Objective

- Implement the same intent — render one intended configuration per router from a shared YAML data model — in an
  Ansible playbook (Jinja2), a Terraform configuration (HCL, `hashicorp/local` provider) and a Puppet manifest
  (Hiera + EPP), and prove the outputs are identical.
- Compare the tools on concrete behaviour: preview (`--check --diff`, `terraform plan`, `--noop`), idempotency,
  state, drift detection and removal of an object from the intent.
- Explain where state lives in each tool and why Terraform removes what is no longer declared while Ansible and Puppet
  leave orphans unless told otherwise.
- Optionally chain tools: Terraform renders, Ansible pushes to an IOS XE router.

## 2. Scenario

Lab 15-04 compared execution models. Now the architecture board wants to know which tool should own the "intended
configuration" pipeline. To compare fairly, you will implement exactly the same job in three tools, run them side by
side without touching production devices, and break them in the same ways.

## 3. Required Devices

| Device | Role | Software | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Runs all three tools | Ubuntu 22.04/24.04; `pip install ansible-core`; Terraform 1.5+ (HashiCorp binary, BSL licence) **or** OpenTofu 1.6+ (`tofu`, same commands, MPL licence); Puppet (`apt install puppet-agent` on 24.04, `puppet` on 22.04) | 1 | Yes |
| R1 | Optional push target (Task 8) | Catalyst 8000V 17.9+ | 1 | CML reference image or own licence; IOL-XE on CML-Free |

`terraform init` downloads the `hashicorp/local` provider from the public registry once; everything else runs offline.
If you use OpenTofu, replace `terraform` with `tofu` in every command.

## 4. Topology

```mermaid
flowchart LR
    D["data/routers.yml<br/>site, NTP, syslog, 3 routers"] --> A["Ansible<br/>render.yml + Jinja2"]
    D --> T["Terraform<br/>local_file + templatefile"]
    D --> P["Puppet<br/>Hiera + EPP, puppet apply"]
    A --> BA["build/ansible/R*.cfg"]
    T --> BT["build/terraform/R*.cfg<br/>+ terraform.tfstate"]
    P --> BP["build/puppet/R*.cfg"]
    BT -. "optional push (Ansible ios_config)" .-> R1["R1 10.0.99.11"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTOMATION | eth0 | 10.0.99.50/24 | Tools; NTP/syslog address used in the data |
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management (Task 8) |
| R1/R2/R3 (data) | Loopback0 | 10.0.0.1–3/32 | Router IDs in the data model |
| R1, R3 (data) | Loopback100 | 10.0.0.100/32 | Anycast DNS service address |
| R3 (data) | Loopback110 | 10.0.0.110/32 | Anycast NTP service address |

## 6. VLAN Table

Not applicable — the lab renders routed loopback, NTP and syslog configuration only.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/routers.yml](data/routers.yml) | The intent, shared by all three tools |
| [ansible/render.yml](ansible/render.yml), [ansible/templates/router.cfg.j2](ansible/templates/router.cfg.j2) | Ansible implementation |
| [terraform/versions.tf](terraform/versions.tf), [terraform/main.tf](terraform/main.tf), [terraform/templates/router.cfg.tftpl](terraform/templates/router.cfg.tftpl) | Terraform implementation |
| [puppet/hiera.yaml](puppet/hiera.yaml), [puppet/manifests/render.pp](puppet/manifests/render.pp), [puppet/templates/router.cfg.epp](puppet/templates/router.cfg.epp) | Puppet implementation |
| [expected/](expected/R1.cfg) | Reference output (identical after line 1 for every tool) |
| [ansible/inventory.yml](ansible/inventory.yml), [ansible/push.yml](ansible/push.yml) | Optional push to R1 |
| [configs/initial/R1.cfg](configs/initial/R1.cfg) / [configs/final/R1.cfg](configs/final/R1.cfg) | R1 before and after Task 8 |

## 8. Implementation Steps

Work from the lab directory:
`cd ccnp-enterprise/encor/15-infrastructure-automation/labs/encor-lab-15-05-ansible-terraform-puppet-same-intent`.

**Task 1 — Read the three implementations.** For each tool find: how the data file is loaded (`vars_files`,
`yamldecode(file())`, Hiera `lookup()`), how the loop over routers is written (`loop:`, `for_each`, `.each`), how the
loop over services inside the template is written (`{% for %}`, `%{ for ~}`, `<% each %>`), and whether the code is
declarative or procedural. Record it in the matrix of Task 7.

**Task 2 — Render with each tool.**

```bash
ansible-playbook ansible/render.yml --check --diff        # preview
ansible-playbook ansible/render.yml

terraform -chdir=terraform init
terraform -chdir=terraform plan -out=tfplan               # preview: 3 to add
terraform -chdir=terraform apply tfplan

FACTER_lab_dir="$PWD" puppet apply --noop --hiera_config=puppet/hiera.yaml puppet/manifests/render.pp
FACTER_lab_dir="$PWD" puppet apply --hiera_config=puppet/hiera.yaml puppet/manifests/render.pp
```

**Task 3 — Prove the outputs are identical.**

```bash
for t in ansible terraform puppet; do for r in R1 R2 R3; do
  diff <(tail -n +2 build/$t/$r.cfg) <(tail -n +2 expected/$r.cfg) > /dev/null && echo "$t $r same" || echo "$t $r DIFFERENT"
done; done
```

All nine lines must say `same`. If one differs, look at blank lines around the services loop — whitespace control
(`~` in Terraform, `-%>` in EPP, `trim_blocks` in Ansible) is the usual cause.

**Task 4 — Idempotency.** Run each apply command again. Record: Ansible `changed=0`; Terraform
`No changes. Your infrastructure matches the configuration.`; Puppet no `content changed` notice. Then inspect where
each tool keeps state:

```bash
terraform -chdir=terraform state list
terraform -chdir=terraform state show 'local_file.router["R1"]'
ls -l terraform/terraform.tfstate
ls ~/.puppetlabs/opt/puppet/cache/state/ 2>/dev/null || sudo ls /opt/puppetlabs/puppet/cache/state/
```

Ansible has no state: every run compares the target with the template.

**Task 5 — Drift.** Edit `build/<tool>/R2.cfg` for each tool (`echo "ip http server" >> build/terraform/R2.cfg`, etc.)
and detect the change **without fixing it**:

```bash
ansible-playbook ansible/render.yml --check --diff
terraform -chdir=terraform plan
FACTER_lab_dir="$PWD" puppet apply --noop --hiera_config=puppet/hiera.yaml puppet/manifests/render.pp
```

Note how each reports it. Terraform's `local` provider treats a modified file as missing, so the plan shows the file
must be **created** again; a device provider would instead show an in-place update of the changed attribute. Then run
the three apply commands and confirm the drift is gone.

**Task 6 — Change the intent.** Add `- {id: 120, ip: 10.0.0.120, description: SYSLOG-ANYCAST}` to R2's `services` in
`data/routers.yml` (replace `services: []` with a list). Preview with all three tools and compare the previews: which
one tells you exactly which file changes and how (diff), and which one only that it changes (hash)?

**Task 7 — Remove a router from the intent.** Delete the R3 entry from `data/routers.yml` and run the three apply
commands. Then `ls build/*/`. Explain the result:
Terraform plans `local_file.router["R3"] will be destroyed` and deletes the file because R3 is in its **state** but no
longer in the configuration; Ansible and Puppet have no record of what they created before, so `R3.cfg` stays as an
orphan. Make Ansible and Puppet clean up too (section 12 gives one solution each) and re-run. Finally fill the matrix:

| Question | Ansible | Terraform | Puppet |
|---|---|---|---|
| How the data is loaded | | | |
| Loop syntax (routers / services) | | | |
| Preview command and what it shows | | | |
| State kept, where | | | |
| Drift detection reports | | | |
| Removed object handled automatically? | | | |
| Agent on target? Who triggers runs? | | | |

**Task 8 (optional) — Chain tools: Terraform renders, Ansible pushes.** Load [configs/initial/R1.cfg](configs/initial/R1.cfg)
on R1 (replace `CHANGE_ME_LAB_ONLY`), then:

```bash
pip install paramiko && ansible-galaxy collection install cisco.ios ansible.netcommon
export LAB_NET_USER=netadmin; read -rsp "Router password: " LAB_NET_PASSWORD && export LAB_NET_PASSWORD
ssh-keyscan 10.0.99.11 >> ~/.ssh/known_hosts
ansible-playbook -i ansible/inventory.yml ansible/push.yml -e src_tool=terraform --check --diff
ansible-playbook -i ansible/inventory.yml ansible/push.yml -e src_tool=terraform
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Outputs identical | Task 3 loop | Nine `same` lines |
| Ansible idempotent | `ansible-playbook ansible/render.yml` (second run) | `changed=0` |
| Terraform idempotent | `terraform -chdir=terraform plan` | `No changes.` |
| Puppet idempotent | Second `puppet apply` | No `content changed` notice |
| Terraform state | `terraform -chdir=terraform state list` | Three `local_file.router["R…"]` entries (two after Task 7) |
| Drift reported by all three | Task 5 | Ansible diff, Terraform `will be created`, Puppet `(noop)` notice for R2 |
| Removal | Task 7 `ls build/*/` | No `R3.cfg` in `build/terraform/`; also none for Ansible and Puppet after your clean-up |
| Optional push | R1 `show running-config interface Loopback100` | `description DNS-ANYCAST`, `10.0.0.100` |

## 10. Expected Output

Representative output; hashes and timings differ.

```text
$ terraform -chdir=terraform plan
local_file.router["R1"]: Refreshing state... [id=6b1d...]
local_file.router["R2"]: Refreshing state... [id=0c94...]
local_file.router["R3"]: Refreshing state... [id=a37e...]

Terraform will perform the following actions:

  # local_file.router["R3"] will be destroyed
  # (because key ["R3"] is not in for_each map)
  - resource "local_file" "router" {
      - filename = "./../build/terraform/R3.cfg" -> null
      ...
    }

Plan: 0 to add, 0 to change, 1 to destroy.
```

```text
$ FACTER_lab_dir="$PWD" puppet apply --noop --hiera_config=puppet/hiera.yaml puppet/manifests/render.pp
Notice: Compiled catalog for automation.lab.example.com in environment production in 0.05 seconds
Notice: /Stage[main]/Main/File[/home/labadmin/.../build/puppet/R2.cfg]/content: current_value '{sha256}5e2c...', should be '{sha256}91af...' (noop)
Notice: Applied catalog in 0.02 seconds
```

```text
$ ansible-playbook ansible/render.yml --check --diff
TASK [One file per router] ****************************************************
--- before: .../build/ansible/R2.cfg
+++ after: .../ansible/templates/router.cfg.j2
@@ -9,4 +9,3 @@
 ip address 10.0.0.2 255.255.255.255
 !
 end
-ip http server
changed: [localhost] => (item=R2)
```

## 11. Troubleshooting Scenarios

**Fault A — Terraform: `Invalid function argument` / unknown variable in template.**
*Break it:* in `main.tf` remove `syslog_server = local.intent.syslog_server` from the `templatefile` map.
*Symptom:* `terraform plan` fails: `vars map does not contain key "syslog_server"`.
*Diagnose:* `templatefile` only sees the variables passed in its map — not locals or resources.
*Fix:* pass every variable the template uses.

**Fault B — Puppet: `Set FACTER_lab_dir ...` or `Could not find data item routers`.**
*Break it:* run `puppet apply` without `FACTER_lab_dir`, then without `--hiera_config`.
*Symptom:* the `fail()` message, then `Function lookup() did not find a value for the name 'routers'`.
*Diagnose:* `facter lab_dir` (with the variable set) and `puppet lookup --hiera_config=puppet/hiera.yaml --explain routers`.
*Fix:* set both; Hiera's `datadir` is relative to `hiera.yaml`.

**Fault C — Outputs differ only by blank lines.**
*Break it:* in `router.cfg.tftpl` remove the `~` from `%{ for svc in r.services ~}`.
*Symptom:* Task 3 reports `terraform R1 DIFFERENT` and `R3 DIFFERENT`, but not R2 (no services).
*Diagnose:* `diff build/terraform/R3.cfg expected/R3.cfg` shows an empty line before each `interface Loopback1x0`:
the newline after the `for` directive is now part of the loop body.
*Fix:* restore the strip marker — whitespace control is part of every template language.

**Fault D — Terraform state lost.**
*Break it:* `mv terraform/terraform.tfstate /tmp/` and run `terraform -chdir=terraform plan`.
*Symptom:* the plan wants to create all files again although they exist; deletion of removed routers no longer works.
*Diagnose:* without state Terraform does not know it owns those objects.
*Fix:* restore the file (in teams: a remote backend with locking and versioning; never commit state — it can contain
secrets). For real devices, `terraform import` re-adopts existing objects.

## 12. Final Solution

The supplied code is the solution for Tasks 1–6 ([expected/](expected/R1.cfg) shows the result). Clean-up of removed
routers for Task 7:

Ansible — append to `ansible/render.yml`:

```yaml
    - name: Find rendered files
      ansible.builtin.find:
        paths: "{{ build_dir }}"
        patterns: "*.cfg"
      register: rendered

    - name: Remove files for routers no longer in the intent
      ansible.builtin.file:
        path: "{{ item.path }}"
        state: absent
      loop: "{{ rendered.files }}"
      loop_control:
        label: "{{ item.path | basename }}"
      when: (item.path | basename | regex_replace('\.cfg$', '')) not in (routers | map(attribute='name') | list)
```

Puppet — manage the output directory recursively and purge unmanaged files:

```puppet
file { "${lab_dir}/build":
  ensure => directory,
  mode   => '0755',
}
file { $build:
  ensure  => directory,
  mode    => '0755',
  recurse => true,
  purge   => true,
}
```

Reference matrix:

| Question | Ansible | Terraform | Puppet |
|---|---|---|---|
| Data loaded by | `vars_files` | `yamldecode(file())` | Hiera `lookup()` |
| Loops | `loop:` / `{% for %}` | `for_each` / `%{ for ~}` | `.each` / `<% each -%>` |
| Preview | `--check --diff`: full text diff | `plan`: actions and attributes | `--noop`: hash change per resource |
| State | None | `terraform.tfstate` (local or remote backend) | None for what was created; last-run reports and cache |
| Drift | Diff on next run | Refresh, then planned action | Noop notice / correction on next run |
| Removal | Manual (find + absent) | Automatic (state vs config) | `purge` on the managed directory |
| Agent / trigger | Agentless push, run by a person or pipeline | Agentless, API/provider driven, run by a person or pipeline | Agent pull in production (here `puppet apply` locally) |

## 13. Lessons Learned

- The tools are more alike than their marketing: all three declare a desired result and are idempotent when the
  modules/resources are.
- State is the real difference. Terraform's state lets it delete what you stopped declaring — and makes the state
  file something to protect, lock and back up.
- Without state, removal must be designed explicitly (find-and-delete, `purge`).
- Previews differ in usefulness: text diffs (Ansible), attribute plans (Terraform), hashes (Puppet `file`).
- Tools can be chained: a stateful renderer and an agentless pusher are a common network pipeline.

## 14. Cleanup and Reset

```bash
terraform -chdir=terraform destroy -auto-approve        # removes Terraform's files using state
rm -rf build terraform/.terraform terraform/.terraform.lock.hcl terraform/terraform.tfstate* terraform/tfplan
git checkout -- data/routers.yml ansible/ puppet/ terraform/   # undo Task 6, Task 7 and fault edits
unset LAB_NET_USER LAB_NET_PASSWORD
```

```text
R1(config)# no interface Loopback100
R1(config)# no ntp server 10.0.99.50
R1(config)# no logging host 10.0.99.50
R1(config)# end
R1# write memory
```
