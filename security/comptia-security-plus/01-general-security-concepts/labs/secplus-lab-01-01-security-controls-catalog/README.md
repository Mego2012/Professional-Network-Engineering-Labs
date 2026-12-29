# Lab 01-01 — Security Controls Catalogue: Categories, Types, CIA, AAA and Least Privilege

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-01-security-controls-catalog` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation or a physical lab PC |
| Requirements | Python 3.10+ (any OS); one Ubuntu Server 24.04 LTS VM (free) with nftables, auditd and sudo |
| Exam mapping | CompTIA Security+ SY0-801 — 1.1 (1.1.a, 1.1.b, 1.1.c) |
| Validation status | Static review of the VM part. `control_matrix.py` was executed with Python 3.13 while writing the lab and its output in section 10 is real; the Ubuntu output is representative |

## 1. Objective

- Classify 24 real-world controls by **category** (technical, managerial, operational, physical) and by **type**
  (preventive, deterring, detective, corrective, compensating, directive), and justify each choice (1.1.b, 1.1.c).
- Map each control to the **CIA** property it protects and to the **AAA** function it serves (1.1.a).
- Build a **defense-in-depth** view: which layers (policy, people, physical, network, host, identity, data) are
  covered and which are empty.
- Implement four controls on a Linux server — a directive/deterring banner, a preventive default-drop firewall, a
  detective audit rule and a **least-privilege** sudo role — and observe what each one does and does not stop.

## 2. Scenario

A small accounting firm (corp.example.com) must answer a client questionnaire: "List your security controls by
category and type and show that you use defense in depth." The office manager collected 24 controls in
`data/controls.csv` without classification. You classify them, find the weak spots, and implement four of them on
the new file server SRV01 so that the answer is true and demonstrable.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| ANALYST01 | Any OS with Python 3.10+ | Runs `control_matrix.py` | Yes |
| SRV01 | Ubuntu Server 24.04 LTS VM, 1 vCPU / 1 GB | File server where the four controls are implemented | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.99.10/24"] -- "SSH tcp/22 (allowed)" --> S["SRV01<br/>10.0.100.20/24<br/>banner, nftables, auditd, sudo role"]
    U["USER-PC<br/>10.0.10.50/24"] -. "SSH (dropped by default-drop policy)" .-> S
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | eth0 | 10.0.99.10/24 | Management network |
| SRV01 | eth0 | 10.0.100.20/24 | Server network, gateway 10.0.100.1 |
| USER-PC (optional) | eth0 | 10.0.10.50/24 | Used only to prove the drop |

## 6. VLAN Table

Not applicable — the networks are only referenced in the host firewall; a single host-only network in the
hypervisor is enough if you give SRV01 a second address instead of routing.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/controls.csv](data/controls.csv) | Reference catalogue (answer key — open it only after Task 2) |
| [data/sample-answers.csv](data/sample-answers.csv) | A first attempt with typical mistakes, used to learn the grader |
| [scripts/control_matrix.py](scripts/control_matrix.py) | `blank`, `grade` and `matrix` sub-commands |
| [scripts/srv01-controls.sh](scripts/srv01-controls.sh) | Implements the four controls on SRV01 |

## 8. Implementation Steps

**Task 1 — Produce a blank worksheet**

```bash
python3 scripts/control_matrix.py blank data/controls.csv > my-answers.csv
```

**Task 2 — Classify every control**

Fill `category` and `types` (separate several types with `|`). Use these questions:

| Question | If yes |
|---|---|
| Is it enforced by technology (software, firmware, configuration)? | technical |
| Is it a decision, plan, policy or risk process made by management? | managerial |
| Is it carried out by people day to day (procedures, guards, reviews, training)? | operational |
| Is it a barrier or device in the physical world? | physical |
| Does it stop the event from happening? | preventive |
| Does it discourage the attacker without stopping them? | deterring |
| Does it find or record the event? | detective |
| Does it restore or limit damage after the event? | corrective |
| Does it replace a control that cannot be used? | compensating |
| Does it tell people what to do (policy, banner, standard)? | directive |

Grade yourself, read every line of feedback, correct and re-grade until you reach 90 %:

```bash
python3 scripts/control_matrix.py grade data/controls.csv my-answers.csv
```

First run the grader on `data/sample-answers.csv` to see the most common mistakes (section 10).

**Task 3 — Defense in depth, CIA and AAA**

```bash
python3 scripts/control_matrix.py matrix data/controls.csv
```

Answer in your notes: which control is the only **compensating** control, and what does it compensate for? Which
CIA property has the fewest controls? Which controls give **non-repudiation** (C18 write-once logs, C21 signed
approvals) and why does a shared admin account destroy it? Add two controls of your own (one for the weakest
property) to the catalogue and re-run `matrix`.

**Task 4 — Zero Trust and least privilege on paper**

For C08, C12 and C16, write one sentence each on how it supports a **Zero Trust** principle: *verify explicitly*
(C12), *assume breach / segment* (C08), *least privilege / continuous review* (C16).

**Task 5 — Implement four controls on SRV01**

Copy the lab directory to SRV01, read the script, then run it:

```bash
sudo bash scripts/srv01-controls.sh
```

| Control | What the script does | Category / type | AAA / CIA |
|---|---|---|---|
| Login banner | `/etc/issue.net` + `Banner /etc/issue.net` in sshd | Technical — directive, deterring | Supports accountability (users were told) |
| Host firewall | nftables `policy drop`, SSH only from 10.0.99.0/24 | Technical — preventive | Authorization at the network layer; C, I, A |
| Audit rule | `auditctl -w /srv/share -p wa -k share_change` | Technical — detective | Accounting; I |
| Least-privilege role | group `helpdesk` may run only `systemctl restart smbd` | Technical — preventive | Authorization, least privilege |

**Task 6 — Observe what each control does not do**

```bash
ssh -o ConnectTimeout=5 admin@10.0.100.20               # from USER-PC: times out (preventive)
sudo -u hd1 sudo -n systemctl restart smbd               # allowed
sudo -u hd1 sudo -n systemctl stop ssh                   # refused (least privilege)
sudo touch /srv/share/report.txt && sudo ausearch -k share_change -i | tail -4   # detective: recorded, not blocked
```

## 9. Verification

| # | Success criterion | How |
|---|---|---|
| 1 | Your worksheet scores at least 90 % | `control_matrix.py grade` returns 0 |
| 2 | You can explain each correction the grader gave on `sample-answers.csv` | Notes |
| 3 | SSH banner appears before authentication | `ssh admin@10.0.100.20` from ANALYST01 |
| 4 | SSH from 10.0.10.50 is dropped; from 10.0.99.10 it works | `nft list ruleset` counters |
| 5 | hd1 can restart smbd and nothing else as root | `sudo -l -U hd1` |
| 6 | A write in /srv/share appears in the audit log with the user's login UID | `ausearch -k share_change -i` |

## 10. Expected Output

Real output (Python 3.13):

```text
$ python3 scripts/control_matrix.py matrix data/controls.csv
category    preventive    deterring     detective     corrective    compensating  directive
technical   5             1             3             1             1             1
managerial  -             1             2             1             -             2
operational 3             1             2             2             -             1
physical    2             1             1             2             -             -

Defense-in-depth layers: policy=3, people=2, physical=6, network=3, host=4, identity=3, data=3
Layers with no control: none
CIA coverage: C=15, I=18, A=13
AAA coverage: authentication=3, authorization=3, accounting=4
Control types never used: none

$ python3 scripts/control_matrix.py grade data/controls.csv data/sample-answers.csv
C03  CCTV cameras recorded for 30 days                     extra type deterring
C04  Acceptable use policy signed by every employee        missing type directive; extra type preventive
C06  Security awareness training with a quarterly phishin  category managerial -> operational; missing type directive
C07  Guards check visitor badges at reception              category physical -> operational
C13  Legacy SCADA HMI cannot run EDR, so it sits in an is  missing type compensating
C15  Incident response playbook for ransomware             category operational -> managerial; missing type directive
C20  Job rotation for payment clerks (fraud surfaces when  category operational -> managerial
C23  Re-imaging a compromised laptop from a gold image     category technical -> operational

Score: 38/48 (79%) - target 90%
```

The reference catalogue is one defensible answer, not the only one: a camera with a visible housing also deters.
If you disagree with the key, write your argument — the exam rewards the *primary* purpose of a control.

Representative SRV01 output:

```text
$ sudo -l -U hd1
User hd1 may run the following commands on srv01:
    (root) NOPASSWD: /usr/bin/systemctl restart smbd
$ sudo ausearch -k share_change -i | tail -2
type=PATH msg=audit(12/29/2026 10:14:02.311:412) : item=1 name=/srv/share/report.txt nametype=CREATE ...
type=SYSCALL msg=audit(12/29/2026 10:14:02.311:412) : ... auid=admin uid=root comm=touch exe=/usr/bin/touch key=share_change
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Change the nftables rule to `ip saddr 10.0.10.0/24 tcp dport 22 accept` | You are locked out from ANALYST01 | Hypervisor console: `nft list ruleset` | Wrong source network in the allow rule. Fix the prefix; always keep console access before changing a default-drop policy |
| T2 | Edit the sudoers file to `systemctl restart *` | hd1 can restart (and, with crafted arguments, stop) any unit | `sudo -l -U hd1` | Wildcards break least privilege. Name the exact unit |
| T3 | Remove `Banner` from sshd_config | No warning shown | `sshd -T \| grep banner` | Directive/deterring control silently missing — add a check to your build baseline |
| T4 | `auditctl -D` | Writes are no longer recorded | `auditctl -l` shows `No rules` | Runtime rules were deleted; persist rules in `/etc/audit/rules.d/` and alert on rule deletion |

## 12. Final Solution

- A worksheet at ≥ 90 % agreeing with `data/controls.csv`, with written justifications for disputed rows.
- The matrix shows every category and type used, every defense-in-depth layer populated, and the weakest CIA
  property strengthened by your two added controls.
- SRV01 runs the four controls from [scripts/srv01-controls.sh](scripts/srv01-controls.sh); the verification
  table passes.

## 13. Lessons Learned

- Category answers *who/what implements* the control; type answers *when it acts* relative to the incident. One
  control can have several types.
- A compensating control exists because the preferred control cannot be used (legacy, cost, vendor support) —
  document the gap it covers.
- Detective controls only help if someone looks: audit records without review are not accounting.
- Least privilege is enforced by exact rules (sudo commands, firewall sources), not by intent.

## 14. Cleanup and Reset

On SRV01 (or revert the VM snapshot):

```bash
sudo userdel -r hd1; sudo groupdel helpdesk; sudo rm -f /etc/sudoers.d/helpdesk
sudo rm -f /etc/audit/rules.d/share.rules; sudo auditctl -D
sudo sed -i '/^Banner \/etc\/issue.net/d' /etc/ssh/sshd_config && sudo systemctl reload ssh
sudo nft flush ruleset; sudo rm -f /etc/nftables.d/lab0101.nft
```

Delete `my-answers.csv` from ANALYST01.
