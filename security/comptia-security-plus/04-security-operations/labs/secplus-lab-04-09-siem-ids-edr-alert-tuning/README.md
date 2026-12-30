# Lab 04-09 — SIEM, IDS and EDR Pipeline with Alert Tuning

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-09-siem-ids-edr-alert-tuning` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 270 minutes |
| Platforms | GNS3, VirtualBox, Hyper-V |
| Requirements | Wazuh 4.x all-in-one, Suricata 7, softflowd, nfdump, LibreNMS on Ubuntu 24.04 (free); Windows 11 Enterprise evaluation with Sysmon and Defender; Open vSwitch; Python 3 |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.e, 4.1.f, 4.1.i, 4.1.l, 4.4.a–h, 4.8.a, 4.8.b, 4.8.f |
| Validation status | Static review of the VM procedure. All Wazuh XML files were checked for well-formedness and `tune_eval.py` was executed while writing the lab; that output is real. Wazuh, Suricata, nfdump, Sysmon and LibreNMS output is representative |

> **Legal and ethics note.** Brute-force and scan traffic is generated only between your own lab VMs.

## 1. Objective

- Collect **systems, application and infrastructure** telemetry with **agents** (Wazuh, Sysmon) and **agentless**
  methods (syslog, SNMP traps, NetFlow) into a **SIEM** (4.4.a, 4.4.c, 4.4.d).
- Feed **NIDS** alerts from a **port mirror** and **EDR/antivirus** events from endpoints into the same pipeline
  (4.1.i, 4.1.l, 4.4.f).
- Write correlation rules, an **automated alert** with active response, and a **honeytoken** rule (4.1.e, 4.1.f, 4.4.e).
- **Tune** alerts and measure precision and missed incidents, then build a **dashboard** and connect the **NMS** (4.4.b, 4.4.g, 4.4.h).
- Identify **log types and data sources** and use **log-parsing** techniques in the SIEM and on the command line (4.8.a, 4.8.b, 4.8.f).
- Fix five injected pipeline faults.

## 2. Scenario

The SOC receives 600 "SSH failure" alerts a day and ignores them. Last month a real brute force followed by a
successful login sat unnoticed in that pile. Your task: build a pipeline that sees endpoints, servers, network devices
and traffic, then cut the noise without creating blind spots — and prove it with numbers.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| SIEM01 | Wazuh manager + indexer + dashboard, nfcapd | Ubuntu Server 24.04 | 4 / 8 GB | Yes |
| IDS01 | Suricata on mirror port, softflowd | Ubuntu Server 24.04 | 2 / 4 GB | Yes |
| NMS01 | LibreNMS | Ubuntu Server 24.04 | 2 / 2 GB | Yes |
| CL01 | Windows endpoint: Sysmon, Defender, Wazuh agent | Windows 11 Enterprise evaluation | 2 / 4 GB | Evaluation |
| SRV-APP01 | Linux server with Wazuh agent | Ubuntu Server 24.04 | 1 / 2 GB | Yes |
| FW01 | Firewall, rsyslog forwarder | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| OVS1 | Switch with mirror | Open vSwitch | — | Yes |

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 10.0.10.50<br/>Sysmon · Defender · agent"] --> OVS1["OVS1"]
    APP["SRV-APP01 10.0.110.40<br/>agent"] --> OVS1
    FW01["FW01 · rsyslog TCP 514"] ===|"trunk"| OVS1
    OVS1 -. "mirror VLAN 10,110" .-> IDSM["IDS01 ens4"]
    OVS1 --- IDS01["IDS01 10.0.160.20<br/>Suricata EVE · softflowd"]
    OVS1 --- NMS01["NMS01 10.0.99.20<br/>LibreNMS"]
    OVS1 --- SIEM01["SIEM01 10.0.160.10<br/>Wazuh :1514 agents · :514 syslog<br/>nfcapd :2055"]
    IDS01 -. "agent (EVE JSON) + NetFlow v9" .-> SIEM01
    NMS01 -. "syslog alerts" .-> SIEM01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | trunk .10 / .99 / .110 / .160 | 10.0.10.1 / 10.0.99.1 / 10.0.110.1 / 10.0.160.1 | — |
| SIEM01 | ens3 | 10.0.160.10/24 | 10.0.160.1 |
| IDS01 | ens3 / ens4 | 10.0.160.20/24 / none (mirror) | 10.0.160.1 |
| NMS01 | ens3 | 10.0.99.20/24 | 10.0.99.1 |
| CL01 | Ethernet0 | 10.0.10.50/24 | 10.0.10.1 |
| SRV-APP01 | ens3 | 10.0.110.40/24 | 10.0.110.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Hosts | Mirrored to IDS01 |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | CL01 | Yes |
| 99 | MGMT | 10.0.99.0/24 | NMS01, switch management | No |
| 110 | SERVERS | 10.0.110.0/24 | SRV-APP01 | Yes |
| 160 | SECOPS | 10.0.160.0/24 | SIEM01, IDS01 | No |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/initial/local_rules.xml](configs/initial/local_rules.xml) | SIEM01 | Noisy starting rule |
| [configs/final/local_rules.xml](configs/final/local_rules.xml) | SIEM01 | Tuned rules: frequency, scanner suppression, success-after-brute-force, honeytoken, Suricata P1 |
| [configs/final/ossec-manager-excerpt.conf](configs/final/ossec-manager-excerpt.conf) | SIEM01 | Syslog receiver, active response |
| [configs/final/ossec-agent-ids01.conf](configs/final/ossec-agent-ids01.conf), [configs/final/ossec-agent-cl01.conf](configs/final/ossec-agent-cl01.conf) | IDS01, CL01 | Suricata EVE, FIM, Sysmon/Defender/PowerShell channels |
| [configs/final/rsyslog-forward.conf](configs/final/rsyslog-forward.conf) | FW01 | Reliable syslog forwarding with disk queue |
| [scripts/tune_eval.py](scripts/tune_eval.py) | Any | Labelled day of SSH events, precision and detection per rule set |

## 8. Implementation Steps

**Task 1 — SIEM and agents (4.4.c, 4.1.l)**

1. Install Wazuh all-in-one on SIEM01 (`curl -sO https://packages.wazuh.com/4.x/wazuh-install.sh && sudo bash wazuh-install.sh -a`;
   pin the version you use). Save the generated admin password in your password manager.
2. Enrol agents on SRV-APP01, IDS01 and CL01. On CL01 install Sysmon with a community configuration
   (`sysmon64 -accepteula -i sysmonconfig.xml`) and merge `ossec-agent-cl01.conf`.
3. `sudo /var/ossec/bin/agent_control -l` lists three active agents. Drop the EICAR test file on CL01: Defender
   detection appears in the SIEM (antivirus → SIEM integration).

**Task 2 — Agentless sources and protocols (4.4.d, 4.4.h)**

1. FW01: install `rsyslog-forward.conf`; SIEM01: merge the `<remote>` block. `logger -p authpriv.warning lab-test` on
   FW01 must appear in *Threat Hunting / Discover*.
2. NetFlow: on IDS01 `sudo softflowd -i ens4 -n 10.0.160.10:2055 -v 9`; on SIEM01 `nfcapd -w -D -p 2055 -l /var/cache/nfdump`;
   later `nfdump -R /var/cache/nfdump -s srcip/bytes -n 5`.
3. SNMP: point LibreNMS (lab 04-05) traps and alert transport (syslog) at SIEM01; confirm SNMPv3 only.
4. SCAP/benchmarks: enable Wazuh **SCA** (CIS policies) on the agents and read the score per host.

**Task 3 — NIDS from a mirror (4.1.i, 4.4.f)**

1. Re-use the OVS mirror and Suricata from lab 04-02 (mirror VLAN 10 and 110 to IDS01 ens4); the IDS01 agent ships
   `eve.json` (`ossec-agent-ids01.conf`).
2. From CL01 run `curl "http://10.0.110.40/item?id=1%20UNION%20SELECT%201"` → Suricata alert → Wazuh rule 100920.

**Task 4 — Correlation, honeytoken and automated response (4.1.e, 4.1.f, 4.4.e)**

1. Install `configs/initial/local_rules.xml`, generate 20 SSH failures from CL01 (`for i in $(seq 1 20); do ssh -o BatchMode=yes nobody@10.0.110.40; done`):
   20 level-10 alerts.
2. Install `configs/final/local_rules.xml`; test with `sudo /var/ossec/bin/wazuh-logtest` by pasting an `sshd`
   failure line, then repeat the 20 failures: one brute-force alert; a following successful login raises 100903, and
   active response drops the source for an hour.
3. Honeytoken: place a script on a file share containing the fake credential `svc-backup-admin` (the account exists in
   AD/LDAP with a long random password and no rights, or does not exist at all). Any logon attempt with it raises 100910.

**Task 5 — Measure tuning (4.4.b)**

1. `python3 scripts/tune_eval.py` and read the three lines.
2. Why does INITIAL "detect" both incidents yet fail in practice? (18.8 % precision and 596 alerts — the analyst never
   gets to them.) Why does TUNED miss incident B? (Low-and-slow spray stays under 8 per 120 s.)
3. Why does TUNED+SPRAY create one false positive? (The new rule does not inherit the scanner suppression.) Fix it in
   both the script and `local_rules.xml` (add a Wazuh rule for distinct users per source with the same scanner exception).
4. Record each suppression with owner, reason and review date — exactly like rule 100902.

**Task 6 — Dashboard and log parsing (4.4.g, 4.8.a, 4.8.b, 4.8.f)**

1. In the Wazuh dashboard build one view for the SOC shift: alerts by level over time, top `srcip` for rule 100901,
   agent status (disconnected agents = silent sources), SCA score per host, Suricata P1 signatures.
2. Parse by hand on SIEM01:
   `sudo jq -r 'select(.rule.id=="100901") | [.timestamp,.data.srcip] | @tsv' /var/ossec/logs/alerts/alerts.json`
   and `nfdump -R /var/cache/nfdump 'src ip 10.0.10.50' -o "fmt:%ts %sa %da %dp %byt"`.
3. List each data source you used with its log type: authentication (sshd), endpoint (Sysmon, Defender), network
   (Suricata, NetFlow, firewall), device (switch syslog/SNMP), application (web logs), audit (FIM).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Three active agents; EICAR detection from Defender visible in the SIEM | `agent_control -l`, Discover |
| 2 | FW01 syslog, NetFlow records and an NMS alert arrive | Discover, `nfdump` |
| 3 | Suricata SQLi alert becomes Wazuh rule 100920 | Alert detail |
| 4 | 20 failures → 1 alert with the tuned rules; success after brute force → level 13 + active response | Alerts, `nft list ruleset`/iptables on SRV-APP01 |
| 5 | Honeytoken logon attempt → rule 100910 | Alert |
| 6 | `tune_eval.py` numbers explained; TUNED+SPRAY false positive removed | Script output after your fix: 3 alerts, 100 % precision, A,B |
| 7 | Dashboard with the five panels; two parsing commands produce the expected rows | Screenshot, output |
| 8 | Five faults in section 11 fixed | Answer key |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/tune_eval.py
737 events; incidents: A=bruteforce+success, B=password spray
ruleset      alerts true pos false pos precision  incidents detected
INITIAL         596      112       484     18.8%  A,B  (ssh failure)
TUNED             2        2         0    100.0%  A  (brute force; success after brute force)
TUNED+SPRAY       4        3         1     75.0%  A,B  (brute force; password spray; success after brute force)

$ python3 -c "import xml.dom.minidom; xml.dom.minidom.parse('configs/final/local_rules.xml'); print('well-formed')"
well-formed
```

Representative output:

```text
$ sudo /var/ossec/bin/wazuh-logtest
Dec 29 03:10:01 srv-app01 sshd[2001]: Failed password for backup from 198.51.100.66 port 40001 ssh2
**Phase 3: Completed filtering (rules).
	id: '100900'
	level: '3'
	description: 'LAB: SSH authentication failure (logged, not alerted)'

$ nfdump -R /var/cache/nfdump -s srcip/bytes -n 3
Top 3 Src IP Addr ordered by bytes:
Date first seen          Duration Proto  Src IP Addr  Flows(%)  Packets(%)  Bytes(%)
2026-12-29 10:02:11.120  3600.2   any    10.0.10.50   412(38.1)  90122(41.2)  61.2 M(52.4)
```

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | FW01 forwards with UDP while SIEM01 listens on TCP 514 | No firewall events in the SIEM; FW01 shows no error |
| T2 | CL01 agent configured with manager 10.0.160.11 | Agent "Never connected"/"Disconnected"; no Sysmon data |
| T3 | Mirror selects VLAN 160 instead of 110 | Suricata quiet for server attacks; only SIEM traffic seen |
| T4 | Rule 100901 placed **before** 100900 in the file and with `<if_matched_sid>5760</if_matched_sid>` removed | Wazuh fails to start or the rule never matches (`wazuh-logtest` shows only 5760) |
| T5 | IDS01 clock 2 hours behind (no NTP) | Suricata alerts appear in the past in the dashboard; correlation with logon events fails |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | `ss -lntup | grep 514` on SIEM01, `tcpdump -ni ens3 port 514` | Protocol mismatch | Same transport on both sides; prefer TCP/TLS with a disk queue; alert on silent sources |
| T2 | `agent_control -l`, CL01 `ossec.log` | Wrong manager address | Fix address, restart agent; compare agent list with the asset inventory |
| T3 | `ovs-vsctl list mirror`, `tshark -i ens4` | Wrong mirror source | Mirror the protected segments; verify visibility after every network change |
| T4 | `/var/ossec/bin/wazuh-analysisd -t`, `wazuh-logtest` | Rule dependency broken | Parents before children; test rules with logtest before reloading |
| T5 | `timedatectl` on IDS01 | No time synchronisation | NTP on every source; store and compare timestamps in UTC |

</details>

## 12. Final Solution

Endpoints and servers send agent telemetry (Sysmon, Defender, auth logs, FIM, SCA) to Wazuh; FW01 forwards syslog over
TCP with a disk queue; IDS01 ships Suricata EVE alerts from the mirror and exports NetFlow; LibreNMS alerts arrive by
syslog. Single SSH failures are logged but not alerted; bursts per source alert once; success after a burst is
critical and triggers active response; the scanner is suppressed with an owner and review date; a honeytoken credential
gives a near-certain intrusion alert; a spray rule (with the same suppression) closes the low-and-slow gap. The SOC
dashboard shows trends, top sources, silent agents and compliance. Files: [configs/final](configs/final), [scripts](scripts).

## 13. Lessons Learned

- Collect broadly, alert narrowly: keep raw events searchable, alert only on patterns that need a human.
- Measure precision **and** missed incidents; tuning that only reduces volume can hide attacks.
- Every suppression needs an owner, a reason and an expiry — and must cover new rules too.
- A source that stops sending is an incident for the monitoring team.
- Time synchronisation is a prerequisite for correlation.

## 14. Cleanup and Reset

1. SIEM01: restore the default `local_rules.xml`, remove the `<remote>` and active-response blocks, restart the manager;
   remove the lab agents (`manage_agents -r <id>`); stop `nfcapd` and delete `/var/cache/nfdump`.
2. IDS01: stop `softflowd`; remove the agent `localfile` block.
3. CL01: uninstall Sysmon (`sysmon64 -u`) and the Wazuh agent if not reused.
4. FW01: delete `/etc/rsyslog.d/60-siem.conf` and restart rsyslog.
5. Remove the honeytoken script from the file share and the decoy account. Or revert all VMs to clean checkpoints.
