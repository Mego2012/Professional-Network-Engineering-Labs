# Lab 01-12 — Access Control Fault Hunt on a Finance File Server

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-12-access-control-fault-hunt` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V or a physical lab server |
| Requirements | Ubuntu Server 24.04 (acl, auditd, apparmor-utils, nftables, openssh-server); Python 3.10+; sibling lab [01-02](../ccnacbr-lab-01-02-access-control-models-linux/README.md) |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.1, 1.6.a–h |
| Validation status | Static review of the VM procedure. The users/groups/ACL/sudo part of `build-faulty.sh`, `collect-evidence.sh`, `access_audit.py`, `fix-all.sh`, the `finance-acl` wrapper, `sudo -l` checks, the nftables ruleset (loaded in an isolated network namespace) and lab 01-02's ABAC PDP were executed on Ubuntu 24.04 while writing the lab — that output is real. AppArmor, auditd and PAM/sshd output is representative |

> Lab-only: run `build-faulty.sh` only on a disposable VM. It creates users, weakens permissions on purpose and
> changes the host firewall. All data written is placeholder text.

## 1. Objective

- Audit one server against a written access policy and find faults in **every** model: DAC, MAC,
  nondiscretionary/RBAC, rule-based, time-based, ABAC, and the accounting part of **AAA** (1.6.a–h).
- Use a **rule-based audit script** for what can be checked mechanically, and manual review for what cannot.
- Relate each fault to the **CIA** property it endangers (1.1).
- Fix the faults with least privilege and prove the fix with negative tests.

## 2. Scenario

SRV-FILES01 holds the finance share `/srv/finance` (payroll and reports). Policy (abridged):

| Policy statement | Model |
|---|---|
| Only group finance-rw may write; finance-ro and auditors read; nobody else has any access | DAC within a nondiscretionary design |
| Access is granted by role from the HR roster (`data/hr-roster.csv`), not by file owners | RBAC / nondiscretionary |
| web-support may restart nginx and read nginx logs; finance-admin may grant finance-ro read inside the share — nothing else | RBAC, least privilege |
| SSH only from the management network 10.0.99.0/24; SMB only from finance users 10.0.20.0/24 | Rule-based |
| contractor1 may log in on weekdays 08:00–18:00 only | Time-based |
| The `report-export` tool is confined (AppArmor, **enforce**) to reading `/srv/finance/reports` | MAC |
| Every read/write/attribute change on the share is audited | AAA accounting |
| Payment approval: approver role, managed device, 08:00–18:00, never your own payment | ABAC (lab 01-02 policy) |

An internal audit is due next week. The app team also changed the ABAC policy (`data/abac-policy-v2.json`).
Find and fix everything that violates the policy.

## 3. Required Devices

| Device | Platform | Role |
|---|---|---|
| SRV-FILES01 | Ubuntu Server 24.04, 2 vCPU / 2 GB | File server in its as-found state, 10.0.100.60 |
| ANALYST01 | Any OS with Python 3.10+ | Runs the audit on the collected evidence, 10.0.99.10 |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.99.10 (management)"] -->|"SSH (allowed)"| S["SRV-FILES01<br/>10.0.100.60<br/>/srv/finance"]
    F["Finance users<br/>10.0.20.0/24"] -->|"SMB 445 (allowed)"| S
    X["Any other network"] -. "SSH should be dropped" .-> S
    S -->|"evidence/"| A
```

## 5. IP Addressing Table

| Host / network | Address | Notes |
|---|---|---|
| SRV-FILES01 | 10.0.100.60/24 | Default gateway 10.0.100.1 |
| Management network | 10.0.99.0/24 | ANALYST01 10.0.99.10 |
| Finance users | 10.0.20.0/24 | SMB clients |

## 6. VLAN Table

Not used in this lab — the networks above are only matched in the host firewall.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/build-faulty.sh](scripts/build-faulty.sh) | Builds the as-found (faulty) server |
| [configs/sudoers-roles](configs/sudoers-roles), [configs/nftables-srv-files01.conf](configs/nftables-srv-files01.conf), [configs/apparmor-usr.local.bin.report-export](configs/apparmor-usr.local.bin.report-export) | As-found sudo roles, host firewall, AppArmor profile |
| [scripts/collect-evidence.sh](scripts/collect-evidence.sh) | Read-only evidence collection into `evidence/` |
| [scripts/access_audit.py](scripts/access_audit.py) | Rule-based audit of the evidence against [data/policy.json](data/policy.json) and [data/hr-roster.csv](data/hr-roster.csv) |
| [data/abac-policy-v2.json](data/abac-policy-v2.json) | The app team's edited ABAC policy |
| [configs/sudoers-roles.fixed](configs/sudoers-roles.fixed), [scripts/finance-acl](scripts/finance-acl), [scripts/fix-all.sh](scripts/fix-all.sh) | Reference fixes (use after your own diagnosis) |

## 8. Implementation Steps

**Task 1 — Build and collect**

```bash
# SRV-FILES01 (copy of this lab directory)
sudo ./scripts/build-faulty.sh
sudo ./scripts/collect-evidence.sh          # creates ./evidence
# copy ./evidence to ANALYST01
```

**Task 2 — Rule-based audit (what a script can check)**

```bash
python3 scripts/access_audit.py evidence
```

For every FAIL, write: the policy statement violated, the model, the CIA property at risk, and how an attacker or
an insider would use it. Prove two of them on the server:

```bash
sudo -U webops1 -l /usr/bin/less /var/log/nginx/../../../etc/shadow     # allowed?
sudo -U erin -l /usr/bin/setfacl -m g:finance-ro:rX /srv/finance/x /etc/shadow
sudo su - webops1 -c 'sudo less /var/log/nginx/access.log'   # in less type !id, read the output, quit - go no further
```

**Task 3 — Manual review (what the script lists as MANUAL)**

1. **MAC:** `sudo aa-status | grep -A3 complain`. What does complain mode do? Run
   `sudo -u carl /usr/local/bin/report-export /srv/finance/payroll/payroll-2026-11.csv` and look for
   `apparmor="ALLOWED"` in `journalctl -k`.
2. **Time-based:** `evidence/time.conf.txt` has the right rule — is `pam_time.so` in `/etc/pam.d/sshd`?
   A rule that no PAM stack calls is never evaluated.
3. **Accounting:** `evidence/auditctl.txt` — is there a watch on `/srv/finance`? Without it, who read the payroll
   file last week?
4. **ABAC:** run lab 01-02's decision point on the edited policy:

   ```bash
   python3 ../ccnacbr-lab-01-02-access-control-models-linux/scripts/abac_pdp.py data/abac-policy-v2.json \
           ../ccnacbr-lab-01-02-access-control-models-linux/data/abac-requests.json
   diff <(python3 -m json.tool ../ccnacbr-lab-01-02-access-control-models-linux/data/abac-policy.json) \
        <(python3 -m json.tool data/abac-policy-v2.json)
   ```

**Task 4 — Fix**

Fix each fault yourself (least privilege, no new exceptions). Compare with `scripts/fix-all.sh` afterwards. Points to
think about: why `chmod 0640` on a file with ACLs changes the **mask** (and can remove write from finance-rw); why a
wrapper with `realpath` is safer than a sudo wildcard; why `journalctl --no-pager` instead of `less`.

**Task 5 — Prove it**

Re-run `collect-evidence.sh` and `access_audit.py` (all PASS), then the negative tests in section 9.

## 9. Verification

| # | Success criterion | Test |
|---|---|---|
| 1 | `access_audit.py` shows 5 × PASS | Section 10 |
| 2 | bob cannot read payroll; carl can read but not write; ana can write | `su -s /bin/sh bob -c 'cat …'` etc. |
| 3 | `sudo -U webops1 -l /usr/bin/less …` and `sudo -U erin -l /usr/bin/setfacl …` are refused; `finance-acl` refuses paths outside the share | `sudo -l`, `sudo finance-acl grant-read /srv/finance/../../etc/shadow` |
| 4 | SSH from a host outside 10.0.99.0/24 times out; from ANALYST01 it works | `ssh`, `nft list ruleset` counters |
| 5 | `aa-status` lists report-export in enforce mode; reading payroll with it is **denied** | `journalctl -k | grep DENIED` |
| 6 | contractor1 SSH on Saturday (or after 18:00) is refused by `pam_time` | `journalctl -u ssh` |
| 7 | `ausearch -k finance_share` shows reads of the share with the user's `auid` | `ausearch` |
| 8 | ABAC: all seven requests `ok` with the corrected policy | `abac_pdp.py` |

## 10. Expected Output

Real output from Ubuntu 24.04 (the as-found server, evidence collected with the script; nftables loaded in a
separate network namespace):

```text
$ python3 access_audit.py evidence
FAIL  DAC other-read on share            2755 /srv/finance; 2775 /srv/finance/payroll; 644 /srv/finance/payroll/payroll-2026-11.csv
FAIL  DAC named-user ACL entries         /srv/finance/payroll user:contractor1:rwx
FAIL  RBAC membership vs HR roster       bob in finance-rw (roster role: none)
FAIL  RBAC sudo commands                 %web-support -> /usr/bin/less /var/log/nginx/* [shell escape]; %finance-admin -> /usr/bin/setfacl -m g\:finance-ro\:rX /srv/finance/* [wildcard]; %finance-admin -> /usr/bin/getfacl /srv/finance/* [wildcard]
FAIL  Rule-based first SSH rule          tcp dport 22 accept comment "temporary - vendor support 2026-09"

MANUAL - verify by reading the evidence (a script cannot judge these reliably):
  MAC        aa-status: are report-export in ENFORCE mode?            -> aa-status.txt
  Time-based is pam_time.so active for sshd, and does time.conf match policy? -> pam_time.txt, time.conf.txt
  AAA        is every path in ['/srv/finance'] watched by auditd?                -> auditctl.txt
  ABAC       does the PDP policy still give the expected decisions?          -> lab 01-02 abac_pdp.py

5 automated check(s) failed

$ grep -A11 'file: /srv/finance/payroll$' evidence/getfacl.txt
# file: /srv/finance/payroll
# owner: root
# group: finance-rw
# flags: -s-
user::rwx
user:contractor1:rwx
group::rwx
group:finance-ro:r-x
group:auditors:r-x
mask::rwx
other::r-x

$ sudo -U erin -l /usr/bin/setfacl -m g:finance-ro:rX /srv/finance/x /etc/shadow
/usr/bin/setfacl -m g:finance-ro:rX /srv/finance/x /etc/shadow          <- allowed: '*' matched " /etc/shadow"
$ sudo -U webops1 -l /usr/bin/less /var/log/nginx/../../../etc/shadow
/usr/bin/less /var/log/nginx/../../../etc/shadow                        <- allowed: '*' matched "../../../etc/shadow"

$ python3 abac_pdp.py data/abac-policy-v2.json abac-requests.json
Q1   PERMIT by P1-finance-read-invoices,P3-clearance-read alice (finance) reads an invoice from the office ok
Q2   DENY   by default-deny                 alice reads the same invoice from a cafe (internet) ok
Q3   PERMIT by P2-approve-payment           frank (approver) approves a payment at 14:00 on a managed laptop ok
Q4   PERMIT by P2-approve-payment           frank approves a payment at 22:00 UNEXPECTED
Q5   PERMIT by P2-approve-payment,D1-no-self-approval frank approves a payment he created himself UNEXPECTED
Q6   PERMIT by P3-clearance-read            dave (auditor, clearance 3) reads a level-3 board report ok
Q7   DENY   by default-deny                 bob (helpdesk) with no clearance attribute reads the board report ok
```

After `fix-all.sh` (real output):

```text
$ python3 access_audit.py evidence | head -5
PASS  DAC other-read on share            none
PASS  DAC named-user ACL entries         none
PASS  RBAC membership vs HR roster       none
PASS  RBAC sudo commands                 none
PASS  Rule-based first SSH rule          ip saddr 10.0.99.0/24 tcp dport 22 accept comment "management SSH"

$ getfacl -p /srv/finance/payroll/payroll-2026-11.csv
user::rw-
group::rwx	#effective:rw-
group:finance-rw:rwx	#effective:rw-
group:finance-ro:r-x	#effective:r--
group:auditors:r-x	#effective:r--
mask::rw-
other::---

$ sudo finance-acl grant-read /srv/finance/reports /etc/shadow ; echo rc=$?
usage: finance-acl grant-read|show <path>
rc=1
$ sudo finance-acl grant-read /srv/finance/../../etc/shadow ; echo rc=$?
refused: /etc/shadow is outside /srv/finance
rc=2
$ su -s /bin/sh bob -c 'cat /srv/finance/payroll/payroll-2026-11.csv'
cat: /srv/finance/payroll/payroll-2026-11.csv: Permission denied
```

Representative output for the manual checks (as found):

```text
$ sudo aa-status | sed -n '/complain/,+1p'
1 profiles are in complain mode.
   report-export
$ grep -c pam_time /etc/pam.d/sshd
0
$ sudo auditctl -l
No rules
```

## 11. Troubleshooting Scenarios

Nine faults are planted by `build-faulty.sh` and `abac-policy-v2.json`:

| # | Symptom |
|---|---|
| T1 | Any local user can read the payroll file |
| T2 | contractor1 can create and delete files in the payroll directory |
| T3 | bob (marketing) still opens finance files |
| T4 | web-support members can get a root shell |
| T5 | finance-admin can change ACLs on any file on the system |
| T6 | SSH answers from any network |
| T7 | report-export reads payroll although its profile only allows reports |
| T8 | contractor1 logs in on Saturday |
| T9 | Nobody can say who read the payroll file; payments approved at night and by their own creator |

<details><summary>Answer key</summary>

| # | Model | Root cause | Fix | CIA |
|---|---|---|---|---|
| T1 | DAC | `chmod 0644` on the file and `0755` on the directories ("temporary" fix) | Directories 2770, files 0660 with ACLs (mask rw-), `other::---` | C |
| T2 | DAC (owner discretion) | Owner added `user:contractor1:rwx` — mask became rwx | `setfacl -x u:contractor1`; access only through the role group | C, I |
| T3 | RBAC / nondiscretionary | Mover not removed from finance-rw | `gpasswd -d bob finance-rw`; mover/leaver process with HR feed and periodic access review | C, I |
| T4 | RBAC least privilege | `sudo less` → `!sh` gives root (pager shell escape; same for vi, find, awk …) | `journalctl -u nginx --no-pager -n 200` or the `adm` group; never pagers/editors via sudo | C, I, A |
| T5 | RBAC least privilege | `*` in sudoers arguments matches spaces, `/` and `..` | Wrapper `/usr/local/sbin/finance-acl` with exact arguments and `realpath` check | I, C |
| T6 | Rule-based | Broad `tcp dport 22 accept` above the restricted rule (first match wins) | Delete it; time-limit vendor exceptions and review them | C, I, A |
| T7 | MAC | Profile in **complain** mode: violations logged, not blocked | Remove `flags=(complain)` / `aa-enforce`; reload | C |
| T8 | Time-based | `time.conf` rule exists but no `account required pam_time.so` in `/etc/pam.d/sshd` | Add the PAM line; test with a denied time | C, I |
| T9 | AAA accounting + ABAC | No `auditctl -w /srv/finance -p rwa`; ABAC v2 removed `device_compliant`, widened hours to `[8, 24]`, changed `D1` effect to `permit` | Audit rule in `/etc/audit/rules.d/finance.rules`; restore the policy and add the seven requests as a regression test in the change pipeline | C, I (and accountability) |

</details>

## 12. Final Solution

Apply your fixes or `sudo ./scripts/fix-all.sh`, restore `abac-policy-v2.json` to the lab 01-02 policy, enable
`pam_time` and the audit rule, put the AppArmor profile in enforce mode, reload nftables, then re-collect evidence:
five PASS lines, all negative tests in section 9 refused, `abac_pdp.py` returns `ok` for Q1–Q7.

| Model | Control after the fix |
|---|---|
| DAC | Mode bits and ACLs set by the administrator following policy, not by owners |
| MAC | AppArmor profile enforced for report-export |
| Nondiscretionary / RBAC | Group membership driven by HR roster; sudo roles with exact commands |
| Rule-based | nftables SSH only from 10.0.99.0/24 |
| Time-based | pam_time for contractor1, weekdays 08:00–18:00 |
| ABAC | Approver + managed device + hours + not own payment |
| AAA | Accounting with auditd key `finance_share` (and the `finance-acl` log line) |

## 13. Lessons Learned

- "Temporary" exceptions (world-read, any-source SSH, complain mode) are the most common long-lived faults.
- A rule written is not a rule enforced: check the enforcement point (PAM stack, AppArmor mode, ACL mask, rule order).
- Least privilege in sudo means exact commands; pagers, editors and wildcards hand out root.
- Automate the checks that are mechanical; keep a manual checklist for the rest — and test policies with negative cases.

## 14. Cleanup and Reset

On SRV-FILES01 (or simply revert the VM snapshot):

```bash
for u in ana carl erin bob dina contractor1 webops1; do sudo userdel -r "$u"; done
for g in finance-rw finance-ro finance-admin auditors web-support contractors; do sudo groupdel "$g"; done
sudo rm -rf /srv/finance /usr/local/bin/report-export /usr/local/sbin/finance-acl /etc/sudoers.d/roles \
            /etc/audit/rules.d/finance.rules
sudo apparmor_parser -R /etc/apparmor.d/usr.local.bin.report-export; sudo rm /etc/apparmor.d/usr.local.bin.report-export
sudo sed -i '/^sshd;\*;contractor1/d' /etc/security/time.conf; sudo sed -i '/pam_time.so/d' /etc/pam.d/sshd
sudo nft flush ruleset; sudo systemctl disable --now nftables
```

Delete `evidence/` from ANALYST01.
