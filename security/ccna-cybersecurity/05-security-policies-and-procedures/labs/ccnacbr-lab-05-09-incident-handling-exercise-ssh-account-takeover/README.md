# Lab 05-09 — Live Incident Handling Exercise: SSH Account Takeover Through Every NIST SP 800-61 Phase

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-05-09-incident-handling-exercise-ssh-account-takeover` |
| Track / Module | Security — CCNA Cybersecurity — [05 Security Policies and Procedures](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Ubuntu VMs on VirtualBox, VMware Workstation, Hyper-V, GNS3 or CML |
| Requirements | 3 × Ubuntu 24.04 (nmap, hydra, sshpass / OpenSSH, auditd / Python 3), optional Wazuh — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 5.2, 5.3, 5.4.a–d, 5.5.a–d, 5.6.a–d, 5.10, 5.11 |
| Validation status | Static review — `case.py` and `demo-case.sh` were run on the bundled synthetic evidence (section 10); the red-team and SRV01 scripts were not executed in a live lab |

> **Legal and ethics note:** `run-scenario.sh` performs real scanning and password guessing and refuses any
> target outside 172.20.99.0/24. Run it only against SRV01, which you own, on an isolated segment. The "HR
> data" is two fictional rows. Using these techniques against systems without written permission is illegal.

## 1. Objective

- Handle one live incident end to end through preparation; detection and analysis; containment, eradication and recovery; and post-incident activity.
- Collect volatile evidence *before* containment, hash it on collection and keep it in an evidence register (SP 800-86).
- Notify the stakeholders that the plan requires for the data class involved (lab 05-04 RACI).
- Classify the attack in the Cyber Kill Chain and the Diamond Model while handling it.
- Measure time to detect, respond, contain and control, and run a quality review of the case.

## 2. Scenario

At Harbor Health Partners (fictional) a student intern account on the HR application server
`srv01` has a weak password and SSH password log-in is still enabled. A red-team colleague will
run a pre-agreed exercise at an unannounced time. The blue team (you) must detect it, run the
incident by the book and close it with a report that passes the case-quality checks. A recording of
a previous run by another analyst is also provided — it contains two process mistakes you must find.

## 3. Required Devices

| Device | Role | Suggested image | Licence | Qty |
|---|---|---|---|---|
| ATT01 | Lab adversary | Ubuntu 24.04 + `sudo apt install nmap hydra sshpass` | Free | 1 |
| SRV01 | Target server | Ubuntu Server 24.04 + `scripts/prepare-srv01.sh` | Free | 1 |
| SOC01 | Analyst | Ubuntu 24.04 desktop with Python 3; optional Wazuh all-in-one | Free | 1 |
| LAB-NET | Isolated segment | Internal network / private virtual switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    ATT01["ATT01 red team<br/>172.20.99.66<br/>nmap, hydra"] --- N(("LAB-NET<br/>172.20.99.0/24"))
    SRV01["SRV01 target<br/>172.20.99.20<br/>sshd, auditd<br/>/srv/hr (dummy PII)"] --- N
    SOC01["SOC01 analyst / jump<br/>172.20.99.5<br/>case.py, optional Wazuh"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ATT01 | ens3 | 172.20.99.66/24 | Adversary |
| SRV01 | ens3 | 172.20.99.20/24 | Target |
| SOC01 | ens3 | 172.20.99.5/24 | Analyst and administrative jump host |

## 6. VLAN Table

Not applicable — one isolated segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/prepare-srv01.sh](scripts/prepare-srv01.sh) | SRV01 | Weak `intern` account (password typed at the prompt), dummy HR data, auditd rules |
| [scripts/run-scenario.sh](scripts/run-scenario.sh) | ATT01 | Five-step lab attack; writes `scenario-steps.log` (answer key — red team keeps it) |
| [data/wordlist-lab.txt](data/wordlist-lab.txt) | ATT01 | Five-word list containing the lab placeholder password |
| [scripts/case.py](scripts/case.py) | SOC01 | Case journal: entries per phase, milestones, evidence hashes, notifications, classification, metrics, QA |
| [data/demo-case.sh](data/demo-case.sh) | SOC01 | Replays a recorded case with two process faults |
| [data/evidence/](data/evidence/auth-srv01.log) | SOC01 | Synthetic evidence used by the recorded case |

## 8. Implementation Steps

**Task 1 — Preparation (5.4.a, 5.5.a).**

1. SRV01: `sudo bash scripts/prepare-srv01.sh` (enter `CHANGE_ME_LAB_ONLY` when prompted). Enable NTP on all VMs: `sudo timedatectl set-ntp true`.
2. SOC01: re-read your IR plan and RACI from lab 05-04 and the order-of-volatility table from lab 05-05. Copy `collect_volatile.sh` from lab 05-05 to a USB/ISO "jump kit".
3. Open the case *before* anything happens, to record preparation: `python3 scripts/case.py --case IR-2026-040.json open "Exercise window srv01" --data-class pii` and `... log preparation "Playbook and jump kit verified"`.

**Task 2 — Red team runs the scenario.** At an unannounced time on ATT01:
`bash scripts/run-scenario.sh 172.20.99.20 data/wordlist-lab.txt`.

**Task 3 — Detection and analysis (5.3, 5.4.b, 5.5.b).**

1. On SRV01: `sudo journalctl -u ssh --since -30min | grep -E 'Failed|Accepted'` and `sudo ausearch -k ssh_keys -k hr_data -i | tail`.
2. Record the milestones with real times: `milestone first_malicious_activity --at <first connection>`, `milestone detected`, `milestone responded`.
3. Decide event vs incident and severity; log the decision with its reason (`log detection_and_analysis "..."`).
4. Classify as you learn: `classify E2 exploitation capability "hydra password guessing"` etc. for E1–E5 (5.10).

**Task 4 — Collect evidence before containment (5.6.a–d).** Volatile first, on the live host, onto external media:

```bash
sudo bash /media/jumpkit/collect_volatile.sh /media/evidence/IR-2026-040      # ss, who, ps, ... (lab 05-05)
sudo cp /var/log/auth.log /media/evidence/IR-2026-040/ && sudo ausearch -i -k ssh_keys -k hr_data > /media/evidence/IR-2026-040/audit.txt
python3 scripts/case.py --case IR-2026-040.json evidence /media/evidence/IR-2026-040/<host-dir>/02-network-connections.txt --volatile yes --collector <you>
python3 scripts/case.py --case IR-2026-040.json evidence /media/evidence/IR-2026-040/auth.log --volatile no --collector <you>
```

**Task 5 — Containment, eradication and recovery (5.4.c, 5.5.c).** Notify the system owner, then:

```bash
sudo usermod -L intern && sudo pkill -KILL -u intern                 # contain the account and its sessions
sudo nft add table inet lab0509 && sudo nft add chain inet lab0509 in '{ type filter hook input priority 0; }' \
  && sudo nft add rule inet lab0509 in ip saddr 172.20.99.66 drop      # block the source
sudo crontab -r -u intern && sudo sed -i '/lab_ed25519\|ssh-ed25519/d' /home/intern/.ssh/authorized_keys   # eradicate persistence
sudo rm /etc/ssh/sshd_config.d/50-lab0509.conf && sudo systemctl reload ssh   # recovery: password auth off
```

Record `milestone contained` right after the first block and `milestone controlled` once a check shows no
persistence remains (`sudo crontab -l -u intern`, `cat /home/intern/.ssh/authorized_keys`, no new log-ins for 30 min).
Notify the stakeholders required for **PII**: `ir-lead`, `system-owner`, `privacy-officer`, `legal`.

**Task 6 — Post-incident activity (5.4.d, 5.5.d, 5.11).** Compare your timeline with the red team's
`scenario-steps.log`; log lessons learned; record `milestone closed`; run `report` and fix every QA finding.

**Task 7 — Audit the recorded case.** `bash data/demo-case.sh /tmp/IR-2026-040-demo.json` replays another
analyst's case. Explain both QA findings and what each cost the investigation (see section 11).

### Success criteria (measurable)

| # | Criterion |
|---|---|
| 1 | Your `report` ends with `none - case complete` |
| 2 | Every volatile evidence item is timestamped before `contained` and hashed in the register |
| 3 | Time to detect under 15 minutes from the red team's first step |
| 4 | E1–E5 classified; your timeline matches `scenario-steps.log` within the clock tolerance you documented |
| 5 | Both faults in the recorded case explained with their consequence |

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Plan and phases | Entries in all four phases, plan/playbook referenced in preparation | 5.2, 5.3, 5.4.a–d |
| Stakeholders | Four required notifications with times | 5.5.a–d |
| Evidence | Register with hashes, volatile before containment, originals on external media | 5.6.a–d |
| Models | Five classifications in the report | 5.10 |
| Metrics | Four times computed, no `UNKNOWN` | 5.11 |

## 10. Expected Output

Actual output of `bash data/demo-case.sh /tmp/IR-2026-040-demo.json` (the recorded case; hash lines and the
first sections shortened):

```text
opened IR-2026-040-demo
auth-srv01.log sha256 ae49a0d7dcf7b0d181992462da1a35d012bc152bccbaf4da40b52b499500c2d3
...
## evidence register
  2026-12-28T09:16:00Z  static    auth-srv01.log             ae49a0d7dcf7b0d1...  by analyst-1
  2026-12-28T09:17:00Z  VOLATILE  ss-srv01.txt               5fd5978366b84f57...  by analyst-1
  2026-12-28T09:18:00Z  static    audit-srv01.txt            c2976e15390e5a71...  by analyst-1

## notifications
  2026-12-28T09:11:30Z  ir-lead          Incident declared, severity High
  2026-12-28T09:12:00Z  system-owner     srv01 owner informed; approve isolation
  2026-12-28T09:40:00Z  legal            PII roster read and copied; breach assessment requested

## kill chain / diamond
  E1   reconnaissance         infrastructure  172.20.99.66 nmap -sV
  E2   exploitation           capability      hydra password guessing (valid account obtained)
  E3   installation           capability      SSH key in authorized_keys + cron beacon
  E4   actions-on-objectives  victim          intern account, /srv/hr/dummy-roster.csv (PII)
  E5   actions-on-objectives  infrastructure  scp to 172.20.99.66

## metrics
  time to detect   3 min
  time to respond  1 min
  time to contain  9 min
  time to control  1.42 h

## QA findings
  - volatile evidence ss-srv01.txt collected after containment (2026-12-28T09:17:00Z > 2026-12-28T09:14:00Z)
  - required stakeholder not notified: privacy-officer
```

Representative red-team timeline (`scenario-steps.log` on ATT01):

```text
2026-12-28T09:02:09Z E1 recon: nmap -sV -p 22,80 172.20.99.20
2026-12-28T09:02:29Z E2 credential access: hydra ssh password guessing for user intern
2026-12-28T09:02:40Z E3 initial access + persistence: log in, add SSH key and cron beacon
2026-12-28T09:02:43Z E4 discovery and collection: read /srv/hr/dummy-roster.csv
2026-12-28T09:02:45Z E5 exfiltration: copy roster to ATT01 over SSH
```

## 11. Troubleshooting Scenarios

**Fault A (in the recording) — volatile evidence after containment.** The analyst locked the account and killed
sessions at 09:14, then ran `ss` at 09:17. The file shows only the analyst's own session from 172.20.99.5: the
attacker's connection — the one volatile proof of the live session and its source port — is gone. *Fix:* follow the
800-86 order; collection of volatile data is a containment *prerequisite* unless the damage in progress is worse.

**Fault B (in the recording) — privacy officer not notified.** The data class is PII, so the plan requires the
privacy officer; legal was told 29 minutes after declaration but the privacy officer never. *Consequence:* the
breach-notification assessment clock may already be running without its owner. *Fix:* notification checklist per
data class in the playbook.

**Fault C — clock skew.** *Inject:* on SRV01 `sudo timedatectl set-ntp false && sudo date -s '+7 min'` before Task 2.
*Symptom:* your log times are 7 minutes ahead of ATT01's `scenario-steps.log`; if milestones are entered from SRV01
logs and SOC01 clock mixed, `report` warns `milestones out of chronological order`. *Fix:* record the offset found in
`01-system-time.txt`, normalise, re-enable NTP.

**Fault D — `UNKNOWN (missing first_malicious_activity)`.** The analyst recorded detection but never established
when the attack started. *Fix:* the first connection from 172.20.99.66 in `auth.log`/pcap is the start; record it.

**Fault E — hydra finds nothing.** `PasswordAuthentication` disabled by a cloud-init drop-in on SRV01. Check
`sudo sshd -T | grep passwordauth` and the files in `/etc/ssh/sshd_config.d/`.

## 12. Final Solution

A case file whose `report` lists entries in all four phases, a register with volatile evidence hashed before the
`contained` milestone, notifications to ir-lead, system-owner, privacy-officer and legal, five Kill Chain/Diamond
classifications (E1 reconnaissance/infrastructure, E2 exploitation/capability, E3 installation/capability,
E4 and E5 actions on objectives), four metrics, lessons learned (weak password, password SSH enabled, no MFA, alert
latency) and `QA findings: none - case complete`.

## 13. Lessons Learned

- The order of actions is part of the evidence: containment first silently destroys volatile proof.
- Notification duties depend on the data involved; checklists beat memory under pressure.
- Recording milestones *during* the incident is the only way to get honest metrics afterwards.
- Classifying with the Kill Chain while handling the case shows which control would have stopped the next step.
- A short, controlled red-team exercise is the cheapest way to test the plan, the people and the tooling together.

## 14. Cleanup and Reset

1. SRV01: `sudo nft delete table inet lab0509`; `sudo userdel -r intern`; `sudo rm -rf /srv/hr /etc/audit/rules.d/lab0509.rules && sudo augenrules --load`; `sudo rm -f /etc/ssh/sshd_config.d/50-lab0509.conf && sudo systemctl reload ssh`; `sudo timedatectl set-ntp true`.
2. ATT01: `rm -f step*.txt exfil-roster.csv scenario-steps.log lab_ed25519 lab_ed25519.pub`.
3. SOC01: archive or delete the case JSON files and the evidence volume; revert VM checkpoints if used.
