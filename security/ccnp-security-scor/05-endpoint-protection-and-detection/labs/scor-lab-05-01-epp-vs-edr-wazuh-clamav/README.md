# Lab 05-01 — EPP versus EDR on One Endpoint

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-01-epp-vs-edr-wazuh-clamav` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VMware Workstation, VirtualBox or GNS3 (3 Linux VMs + IOSv) |
| Requirements | Ubuntu 24.04, Wazuh 4.x all-in-one and agent, ClamAV, auditd, nginx (all free); optional Cisco Secure Endpoint evaluation |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.1, 5.4 |
| Validation status | Static review — configs, rules (XML well-formedness) and `simulate_activity.sh` (shellcheck) were checked, not run; output is representative |

## 1. Objective

- Explain what an **Endpoint Protection Platform** does (prevent: signatures, machine-learning file verdicts,
  exploit and behaviour blocking) and what **EDR** adds (record, detect, investigate, respond: telemetry, timelines,
  hunting, isolation).
- Run benign test activity and show, with evidence, which part each layer catches.
- Map the open-source pieces to **Cisco Secure Endpoint** (protection engines + EDR) and to **Cisco Secure Client**
  modules, and place **Secure Malware Analytics** in the flow.

> **Legal/ethics:** only the EICAR test string and harmless shell actions are used, on lab VMs you own. Never run real
> malware outside an isolated analysis environment you are authorised to use.

**Success criteria (measurable):** ClamAV logs `Eicar-Test-Signature FOUND` for `invoice-eicar.com` and the file is moved
to quarantine; the Wazuh dashboard shows alerts for rules 100110 (crontab, MITRE T1053.003) and 100120 (downloader from
/tmp, T1105) on agent EP1, and **no** ClamAV event for those two; your comparison table (task 6) is complete.

## 2. Scenario

Corp runs only "antivirus" on Linux jump hosts. An auditor asks whether Corp would notice an intruder who uses
legitimate tools (cron, curl) instead of malware. You build a small proof: same activity, two kinds of tooling, and a
written answer for the auditor.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| EP1 | Endpoint: ClamAV (EPP), Wazuh agent + auditd (EDR telemetry) | Ubuntu 24.04 | Yes | 1 |
| WAZUH-MGR | EDR/SIEM console | Ubuntu Server 24.04, Wazuh all-in-one | Yes | 1 |
| WEB-EXT | Serves a harmless `/lab/update.sh` | Ubuntu Server 24.04 + nginx | Yes | 1 |
| R1 | Gateway | IOSv 15.9 | CML Free reference image | 1 |
| Secure Endpoint | Optional comparison | Evaluation / dCloud, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    EP1["EP1 10.0.10.31<br/>ClamAV + Wazuh agent + auditd"] ---|"Gi0/1 10.0.10.1/24"| R1["R1"]
    R1 ---|"Gi0/2 10.0.100.1/24"| MGR["WAZUH-MGR 10.0.100.40<br/>manager + indexer + dashboard"]
    R1 ---|"Gi0/0 192.0.2.1/24"| WEB["WEB-EXT 192.0.2.80"]
    EP1 -. "agent events TCP 1514" .-> MGR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 / Gi0/2 | 192.0.2.1/24, 10.0.10.1/24, 10.0.100.1/24 | gateway |
| EP1 | eth0 | 10.0.10.31/24 | endpoint |
| WAZUH-MGR | eth0 | 10.0.100.40/24 | manager (1514/1515 TCP), dashboard 443 |
| WEB-EXT | eth0 | 192.0.2.80/24 | lab web |

## 6. VLAN Table

Not applicable — routed point-to-point segments without 802.1Q.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/R1.cfg](configs/R1.cfg) | Gateway |
| [configs/wazuh-agent-ossec-snippet.xml](configs/wazuh-agent-ossec-snippet.xml) | FIM of persistence paths, audit and ClamAV log collection |
| [configs/auditd-lab.rules](configs/auditd-lab.rules) | Process execution telemetry |
| [configs/wazuh-manager-local_rules.xml](configs/wazuh-manager-local_rules.xml) | Three MITRE-tagged lab detections |
| [scripts/simulate_activity.sh](scripts/simulate_activity.sh) | Benign activity generator |

## 8. Implementation Steps

**Task 1 — Console.** On WAZUH-MGR run the Wazuh all-in-one installer from the official documentation (it prints the
generated admin credential once — store it in your password manager, not in a file). Copy `local_rules.xml` and restart
`wazuh-manager`.

**Task 2 — EPP on EP1.** `apt install clamav clamav-daemon`, `freshclam`, and enable on-access scanning for the
Downloads folder (`OnAccessIncludePath /home/labuser/Downloads`, `OnAccessPrevention yes`, `OnAccessExcludeUname
clamav` in `clamd.conf`; start `clamonacc`). Set `--move=/var/quarantine` for the on-access client.

**Task 3 — EDR telemetry on EP1.** Install the Wazuh agent pointing at 10.0.100.40, merge the agent snippet, load the
audit rules (`augenrules --load`), restart the agent. Check the agent is *Active* in the dashboard.

**Task 4 — Run the activity** as `labuser`: `./simulate_activity.sh`.

**Task 5 — Collect evidence.** ClamAV: `journalctl -u clamav-clamonacc`, `/var/log/clamav/clamav.log`. Wazuh: *Threat
Hunting* (or *Security events*) filtered on `agent.name:EP1` and `rule.id:(100110 OR 100120 OR 100130)`; open one alert
and read the FIM diff (`report_changes`) and the audit fields (exe, cwd, auid).

**Task 6 — Compare.** Fill the table:

| Activity | EPP (ClamAV) | EDR (Wazuh + auditd) | Cisco Secure Endpoint feature that covers it |
|---|---|---|---|
| EICAR file written | ? | ? | ? |
| Crontab persistence | ? | ? | ? |
| curl from /tmp | ? | ? | ? |
| "What happened before and after?" | ? | ? | ? |

**Task 7 — Cisco mapping (reading + optional console).** Secure Endpoint protection engines: file reputation lookups
(SHA-256 disposition from the cloud), TETRA (offline signature engine on Windows), ClamAV (macOS/Linux), Exploit
Prevention, Malicious Activity Protection (ransomware-style behaviour), Script Protection, System Process Protection,
Behavioral Protection, Device Flow Correlation (network connections to known-bad destinations). EDR side: device and
file **trajectory**, indications of compromise, retrospective detection, **Orbital** advanced search (osquery-based
live queries), endpoint isolation, and Cisco XDR for cross-product investigation. Unknown files can be sent to **Secure
Malware Analytics** (sandbox) for a behavioural verdict. On the endpoint, **Cisco Secure Client** packages modules:
VPN, ISE Posture, Network Visibility Module (flow telemetry), Secure Access/Umbrella roaming security, Zero Trust Access,
Network Access Manager, and the Secure Endpoint connector deployment (enabler), with DART for diagnostics.

## 9. Verification

| Command (where) | What it proves |
|---|---|
| `clamdscan --fdpass ~/Downloads/` (EP1) | signature detection works (`Eicar-Test-Signature FOUND`) |
| `ls /var/quarantine` (EP1) | prevention action taken |
| `/var/ossec/bin/agent_control -l` (MGR) | EP1 agent active |
| `ausearch -k lab_exec -i \| tail` (EP1) | process telemetry recorded |
| Dashboard: rule.id 100110/100120/100130 | EDR detections with MITRE IDs |
| `crontab -l` (EP1) | persistence still present: detection ≠ remediation |

## 10. Expected Output

Representative:

```text
EP1$ sudo tail -2 /var/log/clamav/clamav.log
Tue Dec 30 10:12:03 2026 -> /home/labuser/Downloads/invoice-eicar.com: Eicar-Test-Signature(44d88612fea8a8f36de82e1278abb02f:68) FOUND
Tue Dec 30 10:12:03 2026 -> /home/labuser/Downloads/invoice-eicar.com: moved to '/var/quarantine/invoice-eicar.com'

WAZUH alert (JSON excerpt)
{"rule":{"id":"100110","level":10,"description":"LAB EDR: user crontab created or modified (possible persistence)",
 "mitre":{"id":["T1053.003"]}},"agent":{"name":"EP1"},"syscheck":{"path":"/var/spool/cron/crontabs/labuser","event":"added"}}
{"rule":{"id":"100120","level":12,"description":"LAB EDR: downloader executed from a temporary directory",
 "mitre":{"id":["T1105"]}},"data":{"audit":{"exe":"/usr/bin/curl","cwd":"/tmp","auid":"1000"}}}
```

## 11. Troubleshooting Scenarios

**Fault 1 — No FIM alert for the crontab.** Break: remove `realtime="yes"` from the crontab directory. Symptom: the
alert appears only after the next scheduled scan (default 12 h) — or never during the lab. Diagnose: `ossec.log` on the
agent shows the syscheck scan schedule. Fix: real-time (inotify) monitoring for persistence paths.

**Fault 2 — Rule 100120 never fires.** Break: do not load the audit rules (`auditctl -l` empty). Symptom: no audit events
reach Wazuh. Fix: `augenrules --load`; confirm with `ausearch -k lab_exec`. EDR is only as good as its telemetry.

**Fault 3 — EICAR not detected.** Break: run without `freshclam` (no signature database) or without `clamonacc`.
Symptom: file stays in Downloads. Diagnose: `clamdscan --version` shows database date; `systemctl status
clamav-clamonacc`. Fix: update signatures, start on-access scanning.

## 12. Final Solution

| Activity | EPP | EDR | Secure Endpoint |
|---|---|---|---|
| EICAR file | Detected + quarantined | Sees the ClamAV event (100130) and the file creation | File reputation / engine detection, quarantine, *Threat Quarantined* event |
| Crontab | Nothing (no malicious file) | Alert 100110 with diff, user, time | Behavioural/IOC detections, device trajectory shows the command and file change |
| curl from /tmp | Nothing | Alert 100120 with process, cwd, user | Device trajectory + Device Flow Correlation; Orbital query to hunt other hosts |
| Before/after | No context | Timeline across events | Device trajectory, retrospective detection, XDR investigation |

Configs: [rules](configs/wazuh-manager-local_rules.xml), [agent snippet](configs/wazuh-agent-ossec-snippet.xml).

## 13. Lessons Learned

- EPP **prevents known-bad files**; EDR **records behaviour** so you can detect what has no file signature and
  reconstruct what happened.
- Detection is not remediation: the crontab is still there until someone responds.
- Telemetry sources (FIM, process audit) must be configured deliberately; defaults miss persistence.
- Modern products (Secure Endpoint) combine both, plus cloud reputation and sandboxing (Secure Malware Analytics).

## 14. Cleanup and Reset

1. On EP1: `crontab -r`, `rm -f /tmp/update.sh ~/.cache/lab-heartbeat.log`, empty `/var/quarantine`.
2. Remove `/etc/audit/rules.d/lab.rules` and `augenrules --load`; revert `ossec.conf`.
3. On WAZUH-MGR remove `local_rules.xml` entries and restart; delete the EP1 agent (`manage_agents -r <id>`), or revert
   VM snapshots.
