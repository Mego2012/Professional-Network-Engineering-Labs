# Lab 01-02 — Access Control Models on Linux

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-02-access-control-models-linux` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (GNS3 with QEMU VMs optional) |
| Requirements | Ubuntu Server 24.04 LTS × 2 + one small Linux client (free); nftables, auditd, apparmor-utils, acl; Python 3 |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.1, 1.6.a–h |
| Validation status | Static review — `setup-access-models.sh` not executed in a live lab. `abac_pdp.py` was executed while writing the lab; its output below is real |

## 1. Objective

- Show **discretionary access control (DAC)**: the owner sets mode bits and an ACL entry (1.6.a).
- Show **mandatory access control (MAC)** with AppArmor: a policy the owner — and even root — cannot override (1.6.b).
- Show **nondiscretionary / role-based access control (RBAC)**: an administrator assigns rights to a role (group) via
  sudo, users get rights only through the role (1.6.c, 1.6.g).
- Show **rule-based access control**: an nftables rule that applies to every subject by source address (1.6.e).
- Show **time-based access control** with `pam_time` (1.6.f).
- Express a finance policy in **attribute-based access control (ABAC)** and evaluate requests (1.6.h).
- Trace the three **AAA** functions on the server: authentication (PAM/SSH), authorization (the models above),
  accounting (auditd, `auth.log`) (1.6.d), and relate each model to the CIA property it protects (1.1).

## 2. Scenario

The finance team keeps quarterly reports and payroll on a Linux file server, SRV-AC01. Audit found three problems:
help-desk staff use the root password, a contractor logs in at night, and an export tool once copied payroll data
by mistake. The security architect wants each problem fixed with the *right* access control model, and wants you to
show the auditors one working example of every model on the exam list.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| SRV-AC01 | Server with all access control models | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| ADMIN01 | Administrator workstation (allowed by the SSH rule), runs the ABAC PDP | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| CL01 | Ordinary client (not allowed by the SSH rule) | Alpine Linux 3.20 or any small Linux | 1 / 512 MB | 1 |
| LAB-SW | Isolated management segment | Internal network / GNS3 Ethernet switch | — | 1 |

All images are free. Take a checkpoint `pre-01-02` of SRV-AC01 after OS installation.

## 4. Topology

```mermaid
flowchart LR
    ADMIN["ADMIN01<br/>10.0.99.10/24<br/>allowed by nftables rule"] --- SW(("LAB-SW<br/>10.0.99.0/24"))
    CL["CL01<br/>10.0.99.30/24<br/>dropped by nftables rule"] --- SW
    SRV["SRV-AC01<br/>10.0.99.20/24<br/>DAC · AppArmor · sudo roles<br/>pam_time · nftables · auditd"] --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SRV-AC01 | ens3 | 10.0.99.20/24 | Protected server |
| ADMIN01 | ens3 | 10.0.99.10/24 | Allowed administration source |
| CL01 | eth0 | 10.0.99.30/24 | Not an administration source |

## 6. VLAN Table

Not applicable — one isolated management segment (VLAN 99 in the addressing standard; untagged in the lab).

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/setup-access-models.sh](scripts/setup-access-models.sh) | SRV-AC01 (root) | Users, groups, DAC permissions, sudo role, pam_time, nftables, AppArmor profile, audit rules |
| [scripts/abac_pdp.py](scripts/abac_pdp.py) | ADMIN01 | ABAC policy decision point (deny-overrides, default deny) |
| [data/abac-policy.json](data/abac-policy.json) | — | Four ABAC rules for finance documents and payments |
| [data/abac-requests.json](data/abac-requests.json) | — | Seven access requests with the expected decision |

## 8. Implementation Steps

**Task 1 — Build the server**

1. Configure the addresses from section 5. On SRV-AC01 copy the script and run `sudo bash setup-access-models.sh`.
   Read each block first; the comments name the model it implements.
2. `id alice bob carol dave` — note the group (role) of each account.

**Task 2 — DAC: the owner decides (1.6.a)**

1. `ls -l /srv/finance/reports/q4.csv` → `-rw-r----- alice finance`. Only alice and the finance group can read it.
2. As dave (auditor): `sudo -u dave cat /srv/finance/reports/q4.csv` → *Permission denied*.
3. alice, as the owner, grants dave read access — no administrator involved:
   `sudo -u alice setfacl -m u:dave:r /srv/finance/reports/q4.csv` (dave also needs to traverse the directory:
   `sudo -u alice setfacl -m u:dave:x /srv/finance /srv/finance/reports`). Repeat step 2 → works.
4. `getfacl /srv/finance/reports/q4.csv` shows the `user:dave:r--` entry and the `mask`. Write down the weakness of DAC
   this demonstrates (an owner can pass data on at will; malware running as alice could do the same).

**Task 3 — MAC: the policy decides, even for root (1.6.b)**

1. `sudo aa-status | grep report-export` → the profile is in **enforce** mode.
2. Run the export tool as root: `sudo /usr/local/bin/report-export`. The report export succeeds, the payroll read
   fails with *Permission denied* although root normally bypasses DAC.
3. Find the evidence: `sudo journalctl -k | grep -i 'apparmor="DENIED"' | tail -2` (or `/var/log/syslog`).
4. alice owns the reports directory but cannot change the profile — only an administrator can load policies. That is
   the defining property of MAC.

**Task 4 — Nondiscretionary and RBAC (1.6.c, 1.6.g)**

1. `sudo -l -U bob` → bob may run only `systemctl restart cron` and `systemctl status cron` as root, because he is
   in the `helpdesk` role.
2. `sudo -u bob sudo -n systemctl restart cron` (works, if you give bob a password for the prompt or use `-n` after
   adding `NOPASSWD:` temporarily) and `sudo -u bob sudo -n systemctl restart ssh` → *not allowed*.
3. Move a user between roles: `sudo gpasswd -a carol helpdesk`, re-check `sudo -l -U carol`, then
   `sudo gpasswd -d carol helpdesk`. Note: rights changed without touching any file permission — permissions follow
   the role, and the role is assigned centrally (nondiscretionary).

**Task 5 — Rule-based (1.6.e) and time-based (1.6.f)**

1. From ADMIN01: `ssh <any-user>@10.0.99.20` reaches the login prompt. From CL01: `nc -zv -w3 10.0.99.20 22` times out.
   On SRV-AC01: `sudo nft list ruleset` and `sudo journalctl -k | grep nft-rule-deny | tail -2`. The rule applies to
   everyone from that source — it knows nothing about identities.
2. Give carol a password for the test (`sudo passwd carol`, choose your own). From ADMIN01 `ssh carol@10.0.99.20`
   inside the window works.
3. Make the window exclude "now": edit `/etc/security/time.conf` to `sshd;*;carol;Wk0000-0001` and retry → login
   refused after the password; `sudo grep pam_time /var/log/auth.log | tail -2` shows the denial. Restore
   `Wk0800-1800`. Discuss: what happens if the server clock is wrong?

**Task 6 — Accounting (1.6.d)**

1. `sudo ausearch -k finance_access -i | grep -E 'dave|alice' | tail -5` — who read or changed finance files.
2. `sudo grep -E 'sudo|sshd' /var/log/auth.log | tail -10` — authentications, sudo authorisations, and the
   commands run. Map each line to Authentication, Authorization or Accounting.

**Task 7 — ABAC (1.6.h)**

1. On ADMIN01 read `data/abac-policy.json`. Each rule uses attributes of the **subject** (department, role,
   clearance), **resource** (type, level, creator), **action** and **environment** (network, hour, device compliance).
2. Run `python3 scripts/abac_pdp.py data/abac-policy.json data/abac-requests.json --trace`.
3. Explain Q4 (time-of-day attribute), Q5 (separation of duties: deny-overrides) and Q7 (missing attribute → no match →
   default deny). Which of these decisions could plain RBAC *not* express?
4. Add a request Q8 of your own (for example a finance clerk on a non-compliant laptop) with an `expect` value and
   re-run.

**Task 8 — Model comparison and CIA (1.1)**

Write a table: model → who sets the rule → what the decision is based on → which problem from the scenario it
solves → CIA property protected (for example time-based SSH for the contractor protects confidentiality and
integrity of finance data outside supervised hours).

## 9. Verification

| Check | Expected |
|---|---|
| `getfacl /srv/finance/reports/q4.csv` | `user:dave:r--` after Task 2 |
| `sudo /usr/local/bin/report-export` | `exported to /tmp/report-export-<n>.csv` then `cat: /srv/finance/payroll/2026-12.csv: Permission denied` |
| `sudo aa-status` | `report-export` listed under profiles in enforce mode |
| `sudo -l -U bob` | Only the two `systemctl ... cron` commands |
| `nc -zv -w3 10.0.99.20 22` from CL01 | Timeout; `nft-rule-deny` log line on SRV-AC01 |
| carol SSH with `Wk0000-0001` | Refused; `pam_time` message in `auth.log` |
| `ausearch -k finance_access` | Records for dave's read after the ACL change |
| `abac_pdp.py` | All seven requests `ok`, exit code 0 |

## 10. Expected Output

Real output of the ABAC decision point:

```text
$ python3 scripts/abac_pdp.py data/abac-policy.json data/abac-requests.json
Q1   PERMIT by P1-finance-read-invoices,P3-clearance-read alice (finance) reads an invoice from the office ok
Q2   DENY   by default-deny                 alice reads the same invoice from a cafe (internet) ok
Q3   PERMIT by P2-approve-payment           frank (approver) approves a payment at 14:00 on a managed laptop ok
Q4   DENY   by default-deny                 frank approves a payment at 22:00 ok
Q5   DENY   by D1-no-self-approval          frank approves a payment he created himself ok
Q6   PERMIT by P3-clearance-read            dave (auditor, clearance 3) reads a level-3 board report ok
Q7   DENY   by default-deny                 bob (helpdesk) with no clearance attribute reads the board report ok
```

Representative output from SRV-AC01 (your PIDs, times and profile details differ):

```text
$ sudo /usr/local/bin/report-export
exported to /tmp/report-export-1798530215.csv
cat: /srv/finance/payroll/2026-12.csv: Permission denied

$ sudo journalctl -k | grep 'apparmor="DENIED"' | tail -1
... audit: type=1400 audit(...): apparmor="DENIED" operation="open" class="file" profile="report-export"
    name="/srv/finance/payroll/2026-12.csv" pid=2214 comm="cat" requested_mask="r" denied_mask="r" fsuid=0 ouid=0

$ sudo -l -U bob
User bob may run the following commands on srv-ac01:
    (root) /usr/bin/systemctl restart cron, /usr/bin/systemctl status cron
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | `sudo aa-complain report-export` | Root's export now prints payroll data | `aa-status` lists the profile under *complain*; log shows `ALLOWED` instead of `DENIED` | Complain mode only logs. MAC protects only in enforce mode: `sudo aa-enforce /etc/apparmor.d/usr.local.bin.report-export` |
| 2 | ACL granted to dave on the file but not `x` on the directories | `cat: ... Permission denied` for dave although `getfacl` shows `user:dave:r--` | `namei -l /srv/finance/reports/q4.csv` shows no search permission for dave on a parent | DAC is evaluated on every path component; add `u:dave:x` on parents |
| 3 | Write `%helpdesk ALL=(ALL) ALL` in the sudoers file | bob can do anything as root | `sudo -l -U bob` shows `(ALL) ALL` | Role too broad — RBAC is only as good as the permission set per role; list exact commands |
| 4 | Remove the `env.network` condition from rule P3 in `abac-policy.json` | Q2 becomes `PERMIT ... UNEXPECTED`, exit 1 | `--trace` shows P3 matched from the internet | A permit rule without the environment attribute widens access; with deny-overrides and default deny, every permit must carry all required conditions |
| 5 | Set SRV-AC01's clock two hours ahead (`sudo timedatectl set-ntp false; sudo date -s '+2 hours'`) | carol is refused at 17:00 real time | `date`, `timedatectl` | Time-based controls depend on correct, synchronised time; restore NTP (`set-ntp true`) |

## 12. Final Solution

| Model | Implementation in this lab | Scenario problem solved | CIA |
|---|---|---|---|
| DAC | Owner alice: mode 0640 + ACL for dave | Auditor read access without admin ticket | C |
| MAC | AppArmor profile `report-export` (enforce) | Export tool can never read payroll, even as root | C |
| Nondiscretionary / RBAC | `%helpdesk` sudo role limited to cron commands | Help desk no longer needs the root password | C, I, A |
| Rule-based | nftables: SSH only from 10.0.99.10 | Administration only from the admin host | C, I |
| Time-based | `pam_time`: carol Mon–Fri 08:00–18:00 | No contractor logins at night | C, I |
| ABAC | `abac_pdp.py` policy P1–P3, D1 | Context-aware finance decisions, separation of duties | C, I |
| AAA | PAM/SSH (authN), the models above (authZ), auditd + auth.log (accounting) | Evidence of who did what | Accountability |

## 13. Lessons Learned

- DAC is flexible but trusts owners; MAC adds a policy layer that owners and even root cannot bypass.
- RBAC and rule-based both abbreviate to "RBAC" — role-based is about *who you are*, rule-based is about *conditions
  that apply to everyone*.
- Time-based rules are only as reliable as the clock (NTP is a security control).
- ABAC can express context (network, device, time, ownership) that RBAC cannot, at the cost of policies that must be
  tested like code — keep a set of requests with expected decisions.
- Without accounting there is no evidence; AAA is incomplete without the third A.

## 14. Cleanup and Reset

1. Revert SRV-AC01 to checkpoint `pre-01-02` (simplest), or:
   `sudo userdel -r alice; sudo userdel -r bob; sudo userdel -r carol; sudo userdel -r dave`,
   `sudo groupdel finance helpdesk contractors auditors` (one at a time), `sudo rm -rf /srv/finance /usr/local/bin/report-export`,
   `sudo apparmor_parser -R /etc/apparmor.d/usr.local.bin.report-export && sudo rm /etc/apparmor.d/usr.local.bin.report-export`,
   `sudo rm /etc/sudoers.d/40-helpdesk /etc/audit/rules.d/lab0102.rules && sudo augenrules --load`,
   remove the `carol` line from `/etc/security/time.conf` and the `pam_time.so` line from `/etc/pam.d/sshd`,
   `sudo nft flush ruleset`.
2. On ADMIN01 restore the data files: `git checkout -- data/`.
