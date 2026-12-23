# Lab 05-01 — SIEM Monitoring with Wazuh, Alert Triage and Escalation

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-05-01-siem-monitoring-and-escalation` |
| Track / Module | Security — CCST Cybersecurity — [05 Incident Handling](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (GNS3 optional) |
| Requirements | Ubuntu Server 24.04 for Wazuh (4 vCPU/8 GB/50 GB), Windows 11 Enterprise evaluation, 2 × Ubuntu 24.04, temporary Internet for packages; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 5.1 |
| Validation status | Static review — Wazuh deployment and scripts not executed in a live lab |

> **Ethics:** ATT01 only sends failed log-ins to lab VMs in 10.0.110.0/24 (the script refuses
> other targets). Do not point it at any other system.

## 1. Objective

- Explain what a SIEM does by building one: collect Windows and Linux events in Wazuh, see them normalised and correlated into alerts.
- Generate realistic suspicious events (password guessing over SSH and SMB, a new local administrator, a file change in a monitored folder) and identify them *as they occur*.
- Confirm a log-based alert with network data (tcpdump capture of the same activity).
- Triage each alert on a standard form (true/false positive, severity, context) and decide escalation with a matrix.

## 2. Scenario

You are the first Tier 1 analyst of a new two-person security operations centre (SOC) for a
small healthcare organisation. Before going live, the team lead asks you to prove that the SIEM
receives events from a Windows and a Linux system, that alerts fire for the classic early signs
of an attack, and that you can triage and escalate them correctly.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| SIEM01 | Wazuh manager + indexer + dashboard | Ubuntu Server 24.04 LTS | 4 / 8 GB, 50 GB disk | 1 |
| CL01 | Windows endpoint with Wazuh agent | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LNX01 | Linux server with Wazuh agent, SSH | Ubuntu Server 24.04 LTS | 1 / 2 GB | 1 |
| ATT01 | Lab "attacker" (sshpass, smbclient, tcpdump) | Ubuntu 24.04 LTS | 1 / 2 GB | 1 |
| SOC-NET | Isolated segment | Internal network / private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    ATT01["ATT01 lab attacker<br/>10.0.110.66"] --- N(("SOC-NET<br/>10.0.110.0/24"))
    CL01["CL01 Windows 11<br/>10.0.110.21<br/>Wazuh agent"] --- N
    LNX01["LNX01 Ubuntu<br/>10.0.110.31<br/>Wazuh agent, sshd"] --- N
    SIEM01["SIEM01 Wazuh<br/>10.0.110.10<br/>1514/1515 agents, 443 dashboard"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SIEM01 | ens3 | 10.0.110.10/24 | SIEM |
| CL01 | Ethernet | 10.0.110.21/24 | Windows endpoint |
| LNX01 | ens3 | 10.0.110.31/24 | Linux server |
| ATT01 | ens3 | 10.0.110.66/24 | Test-activity generator |

## 6. VLAN Table

Not applicable — a single isolated SOC lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/generate-auth-failures.sh](scripts/generate-auth-failures.sh) | Failed SSH/SMB log-ins to lab hosts only |
| [data/escalation-matrix.md](data/escalation-matrix.md) | Severity S1–S4 and who to escalate to |
| [data/triage-form.md](data/triage-form.md) | One form per alert |

## 8. Implementation Steps

**Task 1 — Install the SIEM (SIEM01)**

1. With temporary Internet, follow the Wazuh *Quickstart* for your version: `curl -sO https://packages.wazuh.com/4.x/wazuh-install.sh && sudo bash ./wazuh-install.sh -a`. The installer prints the `admin` password at the end — store it in your password manager; never in a file in the repository.
2. Browse from CL01 to `https://10.0.110.10` (accept the self-signed certificate in the lab) and log in.
3. Open ports for agents if ufw is active: `sudo ufw allow from 10.0.110.0/24 to any port 1514,1515 proto tcp` and `sudo ufw allow from 10.0.110.0/24 to any port 443 proto tcp`.

**Task 2 — Enrol agents (CL01, LNX01)**

1. In the dashboard use *Agents → Deploy new agent*: choose the OS, server address `10.0.110.10`, an agent name, and copy the generated install command. It pins the correct package version for your manager.
2. Run it on LNX01 (sudo) and on CL01 (elevated PowerShell), then start the agent service as the wizard shows.
3. Verify on SIEM01: `sudo /var/ossec/bin/agent_control -l` → both agents *Active*.
4. Real-time FIM on LNX01: create `/srv/patient-exports` and add inside `<syscheck>` of `/var/ossec/etc/ossec.conf` on LNX01: `<directories realtime="yes" check_all="yes">/srv/patient-exports</directories>`; `sudo systemctl restart wazuh-agent`.
5. CL01 audit policy (needed for 4625/4720/4732): `auditpol /set /subcategory:"Logon" /success:enable /failure:enable` and `auditpol /set /subcategory:"User Account Management" /success:enable` and `auditpol /set /subcategory:"Security Group Management" /success:enable`.

**Task 3 — Watch live and generate activity (5.1)**

Open *Threat Hunting / Security events* (name varies by version) filtered on the last 15 minutes and keep it visible. Then generate, one at a time, noting the UTC time of each:

1. ATT01: `sudo apt install -y sshpass smbclient tcpdump`; start a capture in a second terminal: `sudo tcpdump -i ens3 -nn -w /tmp/auth.pcap 'host 10.0.110.31 and tcp port 22'`.
2. ATT01: `bash scripts/generate-auth-failures.sh ssh 10.0.110.31 10`.
3. ATT01: `bash scripts/generate-auth-failures.sh smb 10.0.110.21 6`.
4. CL01 (elevated): `net user tempadmin * /add` (type a lab password) and `net localgroup Administrators tempadmin /add`.
5. LNX01: `echo "export $(date)" | sudo tee /srv/patient-exports/export-001.csv`.
6. LNX01: one *legitimate* event for comparison: `ssh` from CL01 to LNX01 with the correct password.

For each, record the time the alert appeared on the dashboard (detection latency) and the alert's rule ID, level and description.

**Task 4 — Confirm with network data (5.1)**

1. Stop the capture; `tcpdump -nn -r /tmp/auth.pcap 'tcp[tcpflags] & tcp-syn != 0 and dst port 22' | wc -l` — number of SSH connection attempts.
2. Compare with the count of SSH authentication-failure alerts and with LNX01's `/var/log/auth.log` (`grep -c "Failed password" /var/log/auth.log`). Explain any difference (one SSH connection can carry several password attempts; the SIEM may group repeated failures into one higher-level alert).
3. Open one alert's full document (JSON) and find: agent name, `data.srcip`, `full_log`, `rule.mitre` fields — the SIEM already maps some rules to ATT&CK.

**Task 5 — Triage and escalate (5.1)**

1. Fill one [triage form](data/triage-form.md) per alert from task 3 (five forms).
2. Classify: SSH failures — true positive, S3 (no success; but check if any `Accepted password` from 10.0.110.66 follows → S2); SMB failures — S4/S3; new admin `tempadmin` with no change ticket — S2, escalate to IR lead within 1 hour; FIM change in `patient-exports` — needs context (who? scheduled export?) — escalate as S2 if unexplained because PHI may be involved; the legitimate SSH log-in — no alert or informational.
3. Write the escalation message for the S2 items (who, what, when, evidence, actions taken, what you need) using the [matrix](data/escalation-matrix.md).
4. Tuning: propose one change that reduces false positives without hiding attacks (e.g. alert level threshold for the export folder only outside the scheduled export window).

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| SIEM collecting | `agent_control -l` both Active; events visible per agent | Role of SIEM (5.1) |
| Suspicious events detected as they occur | Alert times vs your activity times (latency < 1 min typical) | Real-time identification (5.1) |
| Log entries | Matching `auth.log` / Event 4625, 4720, 4732 lines | Monitoring log file entries (5.1) |
| Packet capture | `/tmp/auth.pcap` SYN count | Monitoring network data (5.1) |
| Escalation | Five triage forms, two escalation messages | Knowing when to escalate (5.1) |

## 10. Expected Output

Representative (rule IDs and descriptions depend on the Wazuh version — record yours):

```text
siem01$ sudo /var/ossec/bin/agent_control -l
Wazuh agent_control. List of available agents:
   ID: 000, Name: siem01 (server), IP: 127.0.0.1, Active/Local
   ID: 001, Name: CL01, IP: any, Active
   ID: 002, Name: LNX01, IP: any, Active

Dashboard (examples of alert descriptions you should see):
  sshd: authentication failed.                         level 5   agent LNX01  srcip 10.0.110.66
  sshd: brute force trying to get access to the system  level 10  agent LNX01
  Logon failure - Unknown user or bad password.        level 5   agent CL01
  User account enabled or created.                      level 8   agent CL01
  Administrators group changed.                         level 12  agent CL01
  File added to the system.                             level 5   agent LNX01  /srv/patient-exports/export-001.csv

att01$ bash scripts/generate-auth-failures.sh ssh 10.0.110.31 10
2026-12-20T09:14:52Z sent 10 failed ssh log-ins to 10.0.110.31
```

## 11. Troubleshooting Scenarios

**Fault A — agent shows *Never connected* / *Disconnected*** — wrong manager address, or 1514/1515 blocked. Agent log: `/var/ossec/logs/ossec.log` (Linux) or `C:\Program Files (x86)\ossec-agent\ossec.log` (Windows). Fix address/firewall, restart the agent.

**Fault B — no Windows logon-failure alerts** — audit policy for Logon failure not enabled (task 2.5), or SMB attempts never reached authentication (SMB1 only / firewall). Check Event Viewer for 4625 first: no event → no alert.

**Fault C — FIM alert appears only hours later** — `realtime="yes"` missing, so the change waits for the scheduled scan. Fix the `<directories>` line.

**Fault D — dashboard unreachable after a reboot** — indexer still starting (needs RAM). `sudo systemctl status wazuh-indexer wazuh-manager wazuh-dashboard`; give the VM 8 GB.

## 12. Final Solution

A working Wazuh SIEM with two active agents, alerts for SSH/SMB password guessing, new
administrator and FIM changes with measured detection latency, a pcap confirming the SSH
activity, five completed triage forms and two escalation messages following the matrix, and one
documented tuning proposal.

## 13. Lessons Learned

- A SIEM is only as good as its sources: no audit policy, no event, no alert.
- Correlate: the same activity in logs and packets increases confidence.
- Severity depends on outcome and data, not on the alert level alone.
- Escalation is a skill: clear facts, times, evidence and a request — early rather than late.
- Tuning is continuous; every suppression needs a reason and a review date.

## 14. Cleanup and Reset

1. CL01: `net user tempadmin /delete`.
2. LNX01: `sudo rm -rf /srv/patient-exports` and remove the extra `<directories>` line.
3. ATT01: `rm /tmp/auth.pcap`. Keep SIEM01 and agents for labs 05-04 and 05-07, or revert snapshots.
