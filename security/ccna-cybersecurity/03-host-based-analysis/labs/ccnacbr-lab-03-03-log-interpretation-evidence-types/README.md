# Lab 03-03 — Log Interpretation and Evidence Types

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-03-03-log-interpretation-evidence-types` |
| Track / Module | Security — CCNA Cybersecurity — [03 Host-Based Analysis](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04 with Python 3 and jq (free); optional Windows 11 evaluation |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 3.4.a, 3.4.b, 3.4.c, 3.5 |
| Validation status | Static review — `log_reader.py`, the jq queries and `sha256sum` were run here; section 10 is real output. Windows event generation was not run |

## 1. Objective

- Interpret operating-system logs (Linux `auth.log`, Windows Security events), command-line history, a SIEM alert, a SOAR playbook
  log, a host-firewall log and a physical-access log, and say what event each line records.
- Normalise them into one UTC timeline and identify the incidents.
- Classify evidence as **best**, **corroborative** or **indirect**, and preserve originals so they stay usable as best evidence.

**Success criteria (measurable):** both incidents described in one sentence each with time, host, account and action; every
Windows event ID and logon type in the data explained; the evidence table (Task 6) filled for all eight sources; hashes recorded
for the original files before analysis.

## 2. Scenario

Overnight, the Linux web server WEB02 and the file server FS01 produced alerts. The SOAR playbook closed the FS01 alert as **low**.
You have the raw logs, the alert, the playbook run, a host-firewall log from the reception PC and the building's badge records.
Management asks: what happened, who did it, and which of these records would hold up in a disciplinary hearing?

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYST | Python 3, jq, sha256sum | Ubuntu 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    W2["WEB02 auth.log<br/>bash_history"] --> A["ANALYST<br/>log_reader.py, jq"]
    FS["FS01 Security log"] --> A
    SIEM["SIEM alert"] --> A
    SOAR["SOAR playbook log"] --> A
    REC["WS-RECEPTION host firewall"] --> A
    BADGE["Badge system"] --> A
```

## 5. IP Addressing Table

| Host / actor | Address |
|---|---|
| WEB02 | (logs only) |
| FS01 | 10.20.100.15 |
| WS-RECEPTION | 10.20.10.77 |
| Admin workstation | 10.20.99.15 |
| External source | 198.51.100.23 |
| Download host in history | 203.0.113.50 |

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Source type |
|---|---|
| [data/auth.log](data/auth.log) | Linux OS log (sshd, sudo, PAM) |
| [data/ops.bash_history](data/ops.bash_history) | Command-line history |
| [data/win-security.jsonl](data/win-security.jsonl) | Windows Security events exported as JSON |
| [data/siem-alert.json](data/siem-alert.json) | SIEM correlation alert |
| [data/soar-playbook.log](data/soar-playbook.log) | SOAR playbook run |
| [data/fw-ws-reception.log](data/fw-ws-reception.log) | Host-firewall (application) log |
| [data/badge-access.csv](data/badge-access.csv) | Physical access records |
| [scripts/log_reader.py](scripts/log_reader.py) | Normaliser and explainer |

## 8. Implementation Steps

**Task 1 — Preserve first (3.4.a).** Before opening anything: `mkdir -p case && cp -a data case/original && (cd case/original && sha256sum * > ../SHA256SUMS)`.
Work only on copies. Why does this matter for "best evidence"?

**Task 2 — Linux OS and command-line logs (3.5).** Read `data/auth.log` line by line: invalid user, failed password, accepted password,
PAM session, sudo with the full command. Then read `data/ops.bash_history`. What does `useradd -o -u 0 -g 0` create? What does
`history -c` try to do, and why is the history file still useful? What does bash history lack that auth.log has?

**Task 3 — Windows Security events (3.5).** With jq:

```bash
jq -r '[.TimeCreated,.EventID,.TargetUserName // .SubjectUserName,.LogonType // "",.IpAddress // "",.SubStatus // ""] | @tsv' data/win-security.jsonl
jq -r 'select(.EventID==4625) | [.TimeCreated,.TargetUserName,.IpAddress,.SubStatus] | @tsv' data/win-security.jsonl
```

Explain 4625 sub-status `0xC000006A` vs `0xC0000064`, logon type 3, why 4672 follows 4624, what 4688 with parent `WmiPrvSE.exe` means,
and what 4720 + 4732 + 1102 together mean.

**Task 4 — SIEM and SOAR (3.5).** Read `data/siem-alert.json` and `data/soar-playbook.log`. Which events did the SIEM correlate? Walk
through each playbook step: which enrichment fact should have raised, not lowered, severity?

**Task 5 — One timeline.** `python3 scripts/log_reader.py data` and `python3 scripts/log_reader.py data --host FS01`. Write the two
incidents in one sentence each.

**Task 6 — Evidence types (3.4).** Fill the table: for each source, is it **best** evidence (original, unaltered record of the event
itself), **corroborative** (independent evidence that supports another piece), or **indirect/circumstantial** (an inference is needed
to connect it to the fact)? A source can serve different roles for different facts — state the fact each time.

| Source | Fact it supports | Type | Why |
|---|---|---|---|
| auth.log (original, hashed) | ... | ... | ... |
| win-security.jsonl export | ... | ... | ... |
| bash_history | ... | ... | ... |
| SIEM alert | ... | ... | ... |
| SOAR log | ... | ... | ... |
| WS-RECEPTION firewall log | ... | ... | ... |
| badge-access.csv | ... | ... | ... |
| your timeline output | ... | ... | ... |

**Task 7 — Optional live events.** On a Windows VM: two wrong passwords to `\\localhost\c$` with `net use`, one correct; then
`Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4624,4625} -MaxEvents 5 | Format-List TimeCreated, Id, Message`.

## 9. Verification

| Check | Pass condition |
|---|---|
| Preservation | `case/SHA256SUMS` exists and `sha256sum -c` passes before and after analysis |
| WEB02 | Password guessing from 198.51.100.23, success as `ops` at 02:11:13, UID 0 backdoor `sysbackup`, download of `/tmp/k` |
| FS01 | Guessing from WS-RECEPTION, success as `j.khan` (Backup Operators privileges), WMI-launched recon, new admin `helpdesk2`, log cleared |
| SOAR | `decide` step lowered severity because the source was internal — wrong for a privileged account |
| Evidence table | All eight rows with a fact and a justified type |

## 10. Expected Output

As run here (abridged):

```text
$ python3 scripts/log_reader.py data --host FS01
11-18 09:40:02 Security 4625   FS01         j.khan           logon failure                                 type 3 network; from 10.20.10.77; bad password
11-18 09:40:04 Security 4625   FS01         j.khan           logon failure                                 type 3 network; from 10.20.10.77; bad password
11-18 09:40:06 Security 4625   FS01         svc-backup       logon failure                                 type 3 network; from 10.20.10.77; no such user
11-18 09:40:09 Security 4624   FS01         j.khan           logon success                                 type 3 network; from 10.20.10.77
11-18 09:40:09 Security 4672   FS01         j.khan           special privileges assigned to new logon      PrivilegeList=SeBackupPrivilege SeRestorePrivilege SeDebugPrivilege
11-18 09:40:09 SIEM            FS01         j.khan           alert high: Multiple failed logons followed by success (same source) SIEM-2026-11-18-0042 src=10.20.10.77
11-18 09:40:21 SOAR            FS01         -                playbook step=enrich_ip                       ip=10.20.10.77 result=internal asset=WS-RECEPTION owner=front-desk criticality=low
11-18 09:40:22 SOAR            FS01         -                playbook step=enrich_user                     user=j.khan result=member_of="Backup Operators" last_password_change=2026-03-02
11-18 09:40:23 SOAR            FS01         -                playbook step=check_ti                        ip=10.20.10.77 result=not_listed
11-18 09:40:24 SOAR            FS01         -                playbook step=decide                          rule="internal source and not in TI" action=set_severity value=low
11-18 09:40:25 SOAR            FS01         -                playbook step=notify                          channel=soc-queue status=sent
11-18 09:40:25 SOAR            FS01         -                playbook run=7781                             status=completed verdict=low
11-18 09:41:30 Security 4688   FS01         j.khan           process created                               CommandLine=cmd.exe /c net group "Domain Admins" /domain; parent=WmiPrvSE.exe
11-18 09:43:11 Security 4720   FS01         j.khan           user account created                          new account helpdesk2
11-18 09:43:15 Security 4732   FS01         j.khan           member added to security-enabled local group  MemberName=helpdesk2
11-18 09:45:00 Security 1102   FS01         j.khan           security audit log cleared

$ jq -r 'select(.EventID==4625) | [.TimeCreated,.TargetUserName,.IpAddress,.SubStatus] | @tsv' data/win-security.jsonl
2026-11-18T09:40:02Z	j.khan	10.20.10.77	0xC000006A
2026-11-18T09:40:04Z	j.khan	10.20.10.77	0xC000006A
2026-11-18T09:40:06Z	svc-backup	10.20.10.77	0xC0000064
```

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| auth.log times seem 1–3 h off from Windows | Syslog has no year or zone; the host may log local time | Confirm the host's timezone (`timedatectl`) and convert; record the assumption |
| `jq: error ... Cannot index string` | File is a JSON array, not JSON lines | Use `jq '.[]'` first, or `-s` |
| Event 1102 with no earlier events | The export was taken after the clear | Collect from the SIEM copy (forwarded before the clear) |
| bash history empty | `history -c` + no write, or `HISTFILE` unset | Use auditd `execve` records or EDR process events instead |

## 12. Final Solution

WEB02 (02:11–02:14 UTC): password guessing from 198.51.100.23 succeeded for `ops`; via sudo the attacker created UID 0 account `sysbackup`,
set its password, downloaded `/tmp/k` from 203.0.113.50 and tried to clear history. The 08:02 public-key login from 10.20.99.15 is the
normal admin pattern. FS01 (09:40–09:45 UTC): from WS-RECEPTION (10.20.10.77) someone guessed j.khan's password, logged on over the network
with Backup Operators privileges, ran domain-admin recon through WMI (with `wmic-lite.exe` on the reception PC), created `helpdesk2`,
added it to Administrators and cleared the Security log. j.khan had badged out at 09:31 — someone else used the credentials.

Evidence: original `auth.log` and Security events (hashed, unaltered) are **best evidence** of the logons, sudo commands and account
changes. The reception firewall log is **corroborative** (independently shows SMB/RPC from .77 to FS01 at the same seconds) and the bash
history corroborates the sudo lines. The badge record is **indirect** — it supports, by inference, that j.khan was not the person at the
keyboard. The SIEM alert, SOAR log and your timeline are derived records: useful, but they point to the best evidence rather than replace it.

## 13. Lessons Learned

- Each log answers different questions; the event ID, logon type and status codes carry most of the meaning.
- Automation is only as good as its decision logic — "internal" is not "safe".
- Preserve and hash originals first; derived data (alerts, timelines) is never best evidence.
- Indirect evidence (badges, timing) is often what turns "the account did it" into "the person did not".

## 14. Cleanup and Reset

1. `rm -rf case/` (keep it if you will reuse it in lab 03-04).
2. Optional Windows VM: revert the snapshot (the test logons remain in its Security log otherwise).
