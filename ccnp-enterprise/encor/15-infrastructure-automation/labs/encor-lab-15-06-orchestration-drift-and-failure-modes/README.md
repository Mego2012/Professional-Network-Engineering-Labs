# Lab 15-06 — Configuration Drift and Failure Modes: Resource Modules, Safe Rollouts and a Second Tool

| Item | Value |
|---|---|
| Lab ID | `encor-lab-15-06-orchestration-drift-and-failure-modes` |
| Track / Module | CCNP ENCOR — [15 Infrastructure Automation](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (Task 1–2 run offline on any Linux host) |
| Requirements | ansible-core 2.15+ with `cisco.ios`, `ansible.netcommon`, `ansible.utils`; 2× Catalyst 8000V 17.9+ (CML reference image or own licence); optional Terraform/OpenTofu with CiscoDevNet/iosxe — see section 3 |
| Exam mapping | ENCOR 350-401 v1.2 — 6.7 Compare agent vs. agentless configuration management tools (Chef, Puppet, Ansible, Terraform) |
| Validation status | Static review — the offline audit (Task 1) was run locally against the fixtures; all playbooks pass `--syntax-check`; device and Terraform tasks not run |

## 1. Objective

- Detect configuration drift **offline** by parsing saved running configurations with resource modules
  (`state: parsed`) and comparing them with the intent (`ansible.utils.fact_diff`), producing reports and a gate.
- Predict the blast radius of `merged`, `replaced` and `overridden` with check mode before touching a device, and
  explain why `overridden` is dangerous for interfaces that the intent does not list.
- Build a safe rollout: `serial`, `max_fail_percentage`, an on-device checkpoint, post-change verification, save only
  on success, and `configure replace` rollback in `rescue`.
- Analyse failure modes: failed verification, unreachable host, authentication failure, check-mode limitations.
- Optionally manage part of the same router with Terraform (RESTCONF) and compare Terraform's state-based drift with
  Ansible's stateless comparison, including the conflict when both tools claim the same object.

## 2. Scenario

An engineer made "temporary" changes on R1 during incident INC0042 and never reverted them. The network team must
re-establish the intended configuration on all routers without causing an outage, and the change advisory board wants
proof that a failed change stops the rollout and restores the previous configuration automatically. A colleague also
started using Terraform on R1 for service loopbacks — find out how that interacts with your Ansible pipeline.

## 3. Required Devices

| Device | Role | Image / software | Qty | Free option |
|---|---|---|---|---|
| AUTOMATION | Ansible (and Terraform) control node, NTP/syslog 10.0.99.50 | Ubuntu 22.04/24.04, `pip install ansible-core paramiko`, `ansible-galaxy collection install -r requirements.yml` | 1 | Yes |
| R1, R2 | Managed routers | Catalyst 8000V 17.9+ | 2 | CML reference image or own licence; IOL-XE on CML-Free works for Tasks 3–6 (Ethernet0/x names; adapt host_vars; no RESTCONF for Task 7) |
| SW-MGMT | Management segment | Unmanaged switch / bridge | 1 | Built in |

Task 7 needs Terraform 1.5+ (BSL licence) or OpenTofu 1.6+ (MPL) and downloads the `CiscoDevNet/iosxe` provider from
the public registry once.

## 4. Topology

```mermaid
flowchart LR
    A["AUTOMATION 10.0.99.50<br/>Ansible + Terraform"] --- SW["SW-MGMT 10.0.99.0/24"]
    SW -- "Gi1 10.0.99.11" --- R1["R1<br/>Lo0 10.0.0.1<br/>(drifted)"]
    SW -- "Gi1 10.0.99.12" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi2 10.255.12.1/30 — Gi2 10.255.12.2/30" --- R2
```

```mermaid
flowchart TD
    F["fixtures/running/*.txt or live show run"] --> P["state: parsed"]
    I["host_vars / group_vars intent"] --> D{"fact_diff"}
    P --> D --> RPT["reports/drift-*.json + gate"]
    RPT --> PLAN["02: --check merged / replaced / overridden"]
    PLAN --> SAFE["03: serial 1 → checkpoint → change → verify → save<br/>rescue: configure replace → stop"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AUTOMATION | eth0 | 10.0.99.50/24 | Control node |
| R1 | GigabitEthernet1 | 10.0.99.11/24 | Management (not in the Ansible intent) |
| R1 | GigabitEthernet2 | 10.255.12.1/30 | P2P to R2 |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Loopback200 | 10.0.0.200/32 | Created by Terraform (Task 7) |
| R2 | GigabitEthernet1 | 10.0.99.12/24 | Management |
| R2 | GigabitEthernet2 | 10.255.12.2/30 | P2P to R1 |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |

## 6. VLAN Table

Not applicable — routed point-to-point and a flat management segment; no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [configs/initial/R2.cfg](configs/initial/R2.cfg) | Start state (R1 drifted: description, MTU 1400, extra NTP and syslog servers) |
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/R2.cfg](configs/final/R2.cfg) | Intended state after Task 5 |
| [inventory/group_vars/ios_routers.yml](inventory/group_vars/ios_routers.yml), [inventory/host_vars/](inventory/host_vars/R1.yml) | Intent and connection settings (credentials from environment variables) |
| [fixtures/running/](fixtures/running/R1.txt) | Saved running configurations for the offline audit |
| [playbooks/01_offline_drift_audit.yml](playbooks/01_offline_drift_audit.yml) | Parse, compare, report, gate |
| [playbooks/02_plan_remediation.yml](playbooks/02_plan_remediation.yml) | Commands per state, with an `overridden` guard |
| [playbooks/03_safe_change.yml](playbooks/03_safe_change.yml) | Serial rollout with checkpoint, verification and rollback |
| [terraform/main.tf](terraform/main.tf) | Optional second tool on R1 |

## 8. Implementation Steps

Work from the lab directory with `export ANSIBLE_CONFIG="$PWD/ansible.ini"`.

**Task 1 — Offline drift audit.**

```bash
ansible-playbook playbooks/01_offline_drift_audit.yml
cat reports/drift-R1.json reports/drift-R2.json
ansible-playbook playbooks/01_offline_drift_audit.yml -e fail_on_drift=true; echo "exit=$?"
```

No device is contacted: `state: parsed` uses the module's parser on the text in `fixtures/running/`. Read the diffs and
list R1's four drifts. Explain why the playbook converts both sides with `to_json(sort_keys=true) | from_json` before
`fact_diff` (remove it for the interfaces task and run again: R2 now shows false drift because dictionary key order
differs), and why interfaces that are not in the intent are reported separately as `unmanaged_interfaces`.

**Task 2 — What would each state send?** Answer on paper first, using the fixtures, then check in Task 4:
for R1 Gi2 (`mtu 1400` present, not in the intent) — which state removes the MTU: `merged`, `replaced`, `overridden`?
For Gi1 and Gi3 (not in the intent) — which state touches them? For NTP server 10.0.99.51 — which state removes it?

**Task 3 — Connect and audit the live devices.** Load the initial configurations (replace `CHANGE_ME_LAB_ONLY`), then:

```bash
export LAB_NET_USER=netadmin; read -rsp "Router password: " LAB_NET_PASSWORD && export LAB_NET_PASSWORD
ssh-keyscan 10.0.99.11 10.0.99.12 >> ~/.ssh/known_hosts
ansible-playbook playbooks/01_offline_drift_audit.yml -e source=live
```

Compare `reports/drift-*.json` with the offline result. Any extra differences come from the live configuration
containing lines the fixtures do not (for example additional `logging` defaults on your release) — decide whether to
add them to the intent or to the fixtures.

**Task 4 — Plan in check mode.**

```bash
ansible-playbook playbooks/02_plan_remediation.yml --check -e remediation_state=merged
ansible-playbook playbooks/02_plan_remediation.yml --check -e remediation_state=replaced
ansible-playbook playbooks/02_plan_remediation.yml --check -e remediation_state=overridden
ansible-playbook playbooks/02_plan_remediation.yml -e remediation_state=overridden     # guard must stop it
```

Record the commands for R1 under each state. `merged` changes the description but keeps `mtu 1400`; `replaced`
also negates `mtu` on the listed interfaces; `overridden` additionally acts on Gi1 and Gi3 — for `ios_l3_interfaces`
look for `no ip address` under `interface GigabitEthernet1`: running that would cut Ansible's own management session.
Write down the rule you will use (here: `replaced` for interfaces, `replaced` for the global NTP/logging resources whose
whole content is owned by the intent).

**Task 5 — Safe rollout.**

```bash
ansible-playbook playbooks/03_safe_change.yml
ansible-playbook playbooks/01_offline_drift_audit.yml -e source=live -e fail_on_drift=true
ansible-playbook playbooks/03_safe_change.yml          # second run: changed=0 except checkpoint/verify tasks
```

On R1 check `dir bootflash: | include pre-ansible` and `show running-config interface GigabitEthernet2`.

**Task 6 — Failure modes.** Run each, record what happened to R1 and R2, then restore.

1. *Failed verification:* edit `inventory/host_vars/R1.yml`, change Gi2 to `10.255.12.5/30`, run playbook 03. R1 is
   changed, the ping to 10.255.12.2 fails, `rescue` runs `configure replace bootflash:pre-ansible.cfg force`, the play
   fails and — because of `serial: 1` and `max_fail_percentage: 0` — **R2 is never touched**. Confirm R1 is back to the
   pre-change state and nothing was saved (`show startup-config | include 10.255.12`). Restore the file.
2. *Unreachable host:* shut R2's Gi1 from the console and run playbook 01 with `-e source=live`: R1 is audited, R2
   is `UNREACHABLE` and the play continues. Then add `any_errors_fatal: true` at play level in a copy of the playbook
   and compare. Decide which behaviour you want for audits and which for changes.
3. *Authentication failure:* `export LAB_NET_PASSWORD=wrong` and run playbook 01 live — note the error text. Restore.
4. *Check mode limits:* run playbook 03 with `--check`. Note the warnings: `ios_command` skips non-`show` commands
   in check mode, so the checkpoint and ping are not executed and the "plan" says nothing about verification.

**Task 7 (optional) — A second tool on the same router.**

```bash
cd terraform
export IOSXE_URL=https://10.0.99.11 IOSXE_USERNAME=netadmin
read -rsp "Router password: " IOSXE_PASSWORD && export IOSXE_PASSWORD
terraform init && terraform plan && terraform apply
```

1. On R1 change `description` of Loopback200. `terraform plan` shows an **in-place update** of one attribute
   (state + refresh); `ansible-playbook ../playbooks/01_offline_drift_audit.yml -e source=live` only lists
   Loopback200 as unmanaged.
2. On R1 `no interface Loopback200`: `terraform plan` shows the resource must be **created**.
3. Run `terraform apply`, then `ansible-playbook ../playbooks/02_plan_remediation.yml --check -e remediation_state=overridden`:
   Ansible would remove Terraform's loopback. Two tools, one object — decide the ownership boundary (for example
   Ansible never uses `overridden`; Terraform owns `Loopback2xx`).

If `terraform plan` reports an unknown attribute, your provider version uses different names: inspect them with
`terraform providers schema -json | python3 -m json.tool | grep -A30 '"iosxe_interface_loopback"'`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Offline audit | Task 1 | R1 `interfaces`, `ntp`, `logging` true; `l3_interfaces` false; R2 all false |
| Gate | Task 1 with `fail_on_drift=true` | R1 fails with the drift message, R2 passes, exit code ≠ 0 |
| Overridden guard | Task 4 last command | `overridden is only allowed with --check ...` |
| Remediation | Task 5 then live audit with `fail_on_drift=true` | Both routers pass the gate |
| Checkpoint | R1 `dir bootflash: \| include pre-ansible` | `pre-ansible.cfg` present |
| Rollback | Task 6.1 | R1 `rescued=1 failed=1`; R2 not in the recap; R1 Gi2 back to 10.255.12.1 |
| Unreachable | Task 6.2 | R2 `unreachable=1`, R1 audited |
| Terraform drift (optional) | Task 7.1 | `~ description = "..." -> "Managed by Terraform - service address"`, `1 to change` |

## 10. Expected Output

Offline audit (this output was produced from the fixtures; on your system paths differ):

```text
TASK [Diff - interfaces (managed only)] ****************************************
ok: [R2]
--- before
+++ after
@@ -1,9 +1,8 @@
 {
     "interfaces": [
         {
-            "description": "temp change INC0042 - revert later",
+            "description": "P2P to R2 GigabitEthernet2",
             "enabled": true,
-            "mtu": 1400,
             "name": "GigabitEthernet2"
         },
changed: [R1]
...
fatal: [R1]: FAILED! => {
    "assertion": "not (fail_on_drift | bool) or not (drift.interfaces or drift.l3_interfaces or drift.ntp or drift.logging)",
    "msg": "R1 has drifted from the intent - see reports/drift-R1.json"
}
```

```json
{
    "host": "R1",
    "interfaces": true,
    "l3_interfaces": false,
    "logging": true,
    "ntp": true,
    "source": "fixtures",
    "unmanaged_interfaces": ["GigabitEthernet1", "GigabitEthernet3"]
}
```

Check-mode plan for R1 (representative; exact command order depends on the collection version):

```text
"state": "overridden",
"interfaces": ["interface GigabitEthernet1", "no description", "interface GigabitEthernet2",
               "description P2P to R2 GigabitEthernet2", "no mtu", ...],
"l3_interfaces": ["interface GigabitEthernet1", "no ip address", ...],
"ntp": ["no ntp server 10.0.99.51"],
"logging": ["no logging host 192.0.2.99"]
```

## 11. Troubleshooting Scenarios

**Fault A — False drift on every run.**
*Break it:* in playbook 01 remove `| to_json(sort_keys=true) | from_json` from the interfaces diff.
*Symptom:* R2 reports `interfaces: true` although its configuration matches.
*Diagnose:* the diff shows identical values in a different key order — the comparison was textual.
*Fix:* normalise both sides (sorted keys, sorted lists) before comparing.

**Fault B — `replaced` on logging wipes the buffer setting.**
*Break it:* remove `buffered` from `intended_logging` and run playbook 02 with `--check -e remediation_state=replaced`.
*Symptom:* the plan contains `no logging buffered ...`.
*Diagnose:* for global resources, `replaced` means "the device should contain exactly this"; anything not in the
intent is removed.
*Fix:* put the whole resource in the intent, or use `merged` for resources you only partly own.

**Fault C — Rollback does nothing.**
*Break it:* remove `file prompt quiet` from R1, then repeat Task 6.1.
*Symptom:* the checkpoint task hangs or times out (`command_timeout`), or `configure replace` fails because the file
is missing.
*Diagnose:* `copy running-config bootflash:...` asks for the destination file name; `ios_command` waits for a prompt.
*Fix:* `file prompt quiet` on the device, or use `ios_command` with a `prompt`/`answer` dictionary.

**Fault D — Rollout continues after a failure.**
*Break it:* remove `serial: 1` and `max_fail_percentage: 0`, repeat Task 6.1 with the wrong address on R1.
*Symptom:* R1 rolls back, but R2 is changed in parallel.
*Diagnose:* without `serial`, all hosts run each task together; one host's failure does not stop the others.
*Fix:* restore `serial` (or `any_errors_fatal: true`) for changes; batch sizes such as `serial: [1, "50%"]` for canary
rollouts.

## 12. Final Solution

Applying playbook 03 produces [configs/final/R1.cfg](configs/final/R1.cfg) and [configs/final/R2.cfg](configs/final/R2.cfg)
(plus Loopback200 on R1 if Task 7 was done). Answers to Task 2: `merged` never removes; `replaced` removes
unlisted attributes **of listed interfaces** (R1 `mtu 1400`) and replaces the content of global resources (NTP
10.0.99.51, syslog 192.0.2.99); `overridden` also resets every interface **not listed** (Gi1, Gi3), which removes the
management address. Tool comparison from this lab:

| Aspect | Ansible (resource modules) | Terraform (iosxe provider) |
|---|---|---|
| Knows what it created | No — compares intent with the device every run | Yes — state file |
| Drift seen as | Diff between parsed device data and intent | Planned update/create after refresh |
| Removes undeclared objects | Only with `replaced`/`overridden`/`deleted`, scoped per module | Only objects in its state |
| Rollback | Designed by you (checkpoint + `configure replace`) | Apply previous configuration; no device-native rollback |
| Transport | SSH CLI (network_cli), NETCONF or RESTCONF | RESTCONF (this provider) |

## 13. Lessons Learned

- Drift detection does not need device access: parse saved configurations and compare structured data, normalised.
- The state keyword is the blast radius: `merged` adds, `replaced` owns listed objects, `overridden` owns everything
  of that type. Always read check-mode commands first, and guard dangerous states.
- Safe automation is a pipeline: one batch at a time, checkpoint, change, verify, save — or roll back and stop.
- Check mode is a preview of configuration commands, not of verification.
- Two tools can share a device only with explicit ownership boundaries; stateless and stateful tools see each other's
  objects as drift.

## 14. Cleanup and Reset

```bash
terraform -chdir=terraform destroy        # if Task 7 was done (removes Loopback200)
rm -rf reports terraform/.terraform terraform/.terraform.lock.hcl terraform/terraform.tfstate*
git checkout -- inventory/ playbooks/
unset LAB_NET_USER LAB_NET_PASSWORD IOSXE_URL IOSXE_USERNAME IOSXE_PASSWORD ANSIBLE_CONFIG
```

```text
R1# delete /force bootflash:pre-ansible.cfg
R2# delete /force bootflash:pre-ansible.cfg
```

To repeat the lab, reload [configs/initial/](configs/initial/R1.cfg) on both routers (R1 starts drifted again).
