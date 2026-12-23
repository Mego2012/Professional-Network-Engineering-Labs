# Lab 05-04 — Packet and Log Correlation of a Lab Attack Chain with Attack-Model Mapping

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-05-04-packet-and-log-correlation-attack-mapping` |
| Track / Module | Security — CCST Cybersecurity — [05 Incident Handling](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V, GNS3, CML (Ubuntu images) |
| Requirements | 2 × Ubuntu 24.04 (nmap, hydra, curl, sshpass / nginx, OpenSSH, tcpdump, tshark), optional Wazuh from lab 05-01; all free |
| Exam mapping | CCST Cybersecurity 100-160 — 5.1, 5.2 |
| Validation status | Static review — attack and capture scripts not executed in a live lab |

> **Legal and ethics note:** `run-attack-chain.sh` performs real scanning and password guessing
> — **only** against WEB01 in 10.0.110.0/24, which you own; the script refuses other targets.
> The "exfiltrated" file is dummy data created by the setup script. Using these tools against
> systems without written permission is illegal.

## 1. Objective

- Capture an attack as it happens and find each step in the packets with tshark display filters and statistics.
- Correlate packets with log entries (auth.log, nginx access log, journal, SIEM alerts) using time and IP.
- Map every step to the Cyber Kill Chain and MITRE ATT&CK, describe the attacker's TTPs and fill a Diamond Model.
- Preserve the pcap and logs as evidence with hashes and a custody entry.

## 2. Scenario

A red-team colleague runs a short, pre-agreed exercise against the clinic's test web server.
The blue team (you) is told only "something will happen this afternoon". Your job: notice it,
reconstruct exactly what happened from packets and logs, describe it in the language the
security community uses (Kill Chain, ATT&CK, Diamond Model) and keep the evidence admissible.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| ATT01 | Lab adversary | Ubuntu 24.04 (`sudo apt install nmap hydra curl sshpass`) | 1 / 2 GB | 1 |
| WEB01 | Victim + sensor | Ubuntu Server 24.04 + `scripts/prepare-web01.sh` | 1 / 2 GB | 1 |
| SIEM01 (optional) | Wazuh from lab 05-01 with an agent on WEB01 | Ubuntu Server 24.04 | 4 / 8 GB | 0–1 |
| SOC-NET | Isolated segment | Internal network / private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    ATT01["ATT01 red team<br/>10.0.110.66<br/>web :8000 (tool), :8443 (drop)"] --- N(("SOC-NET<br/>10.0.110.0/24"))
    WEB01["WEB01 victim<br/>10.0.110.30<br/>nginx :80, sshd :22<br/>tcpdump sensor"] --- N
    SIEM01["SIEM01 (optional)<br/>10.0.110.10"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ATT01 | ens3 | 10.0.110.66/24 | Adversary |
| WEB01 | ens3 | 10.0.110.30/24 | Victim/sensor |
| SIEM01 | ens3 | 10.0.110.10/24 | Optional SIEM |

## 6. VLAN Table

Not applicable — one isolated segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/prepare-web01.sh](scripts/prepare-web01.sh) | WEB01 | Victim setup, dummy data, capture command |
| [scripts/run-attack-chain.sh](scripts/run-attack-chain.sh) | ATT01 | Six-step lab attack chain with its own timeline (`attack-steps.log`) |
| [data/wordlist-lab.txt](data/wordlist-lab.txt) | ATT01 | Six-word list (one is WEB01's lab password) |
| [data/mapping-worksheet.md](data/mapping-worksheet.md) | Blue team | Kill Chain / ATT&CK / Diamond worksheet |

## 8. Implementation Steps

**Task 1 — Prepare (both teams)**

1. WEB01: `sudo bash scripts/prepare-web01.sh` (set webadmin's lab password to the placeholder `CHANGE_ME_LAB_ONLY`, which is in the six-word list). Install the Wazuh agent if SIEM01 is used.
2. Sync clocks or note offsets: `timedatectl` on both VMs.
3. WEB01, blue team starts the sensor: `sudo tcpdump -i ens3 -nn -s 0 -w /var/capture/web01-%Y%m%d%H%M.pcap -G 3600 'host 10.0.110.66'` (in production the sensor would capture everything; the filter keeps the lab file small).

**Task 2 — Attack (red team, at an unannounced time)**

`bash scripts/run-attack-chain.sh 10.0.110.30 data/wordlist-lab.txt`. Keep `attack-steps.log`
secret until task 5 — it is the answer key.

**Task 3 — Notice it as it happens (5.1)**

1. While the attack runs, watch live: `sudo tail -f /var/log/auth.log | grep --line-buffered -E "Failed|Accepted"` and `sudo tail -f /var/log/nginx/access.log` on WEB01 (and the SIEM dashboard if used).
2. Write the time you first noticed something and what made it suspicious. Decide severity and escalation (lab 05-01 matrix): password guessing followed by `Accepted password` = **S2 High**.

**Task 4 — Analyse the packets (5.1, 5.2)**

On WEB01 (or copy the pcap to an analyst VM):
```bash
P=/var/capture/web01-*.pcap
tshark -r $P -q -z conv,tcp | head -20                                  # who talked, how much
tshark -r $P -Y 'tcp.flags.syn==1 && tcp.flags.ack==0' -T fields -e frame.time_epoch -e tcp.dstport | awk '{print $2}' | sort -n | uniq | wc -l   # ports probed
tshark -r $P -Y 'http.request' -T fields -e frame.time -e ip.src -e ip.dst -e http.request.method -e http.host -e http.request.uri -e http.user_agent
tshark -r $P -Y 'tcp.dstport==22 && tcp.flags.syn==1 && tcp.flags.ack==0' | wc -l    # SSH connection attempts
tshark -r $P -Y 'http.request.method=="POST"' -T fields -e http.file_data | head      # what was sent out
tshark -r $P -q -z io,stat,60                                         # activity per minute
```
Identify: the scan (many SYNs to different ports in seconds), web probing (404s for `/admin`, `/.git/HEAD`), SSH bursts, the outbound `GET /sysinfo.sh` **from WEB01 to ATT01:8000** (direction matters: the victim downloads), and the `POST` to `:8443` carrying the CSV body.

**Task 5 — Correlate with logs (5.1, 5.2)**

1. `sudo grep -E "10.0.110.66" /var/log/auth.log | grep -cE "Failed password"`; then the `Accepted password for webadmin` line and the session open/close times (`journalctl -u ssh --since ...`).
2. `sudo awk '$1=="10.0.110.66"' /var/log/nginx/access.log` — status codes and user agent `lab-scanner`.
3. `last -F webadmin` and `sudo cat /home/webadmin/.bash_history` (non-interactive commands are not stored there — note this limitation; process auditing such as auditd would have recorded them).
4. Build one correlated timeline (UTC) mixing pcap and log events. Then compare with the red team's `attack-steps.log`. Note anything you missed and why (encrypted SSH session content is invisible in the pcap — only its size and timing).

**Task 6 — Map and model (5.2)**

1. Fill [mapping-worksheet.md](data/mapping-worksheet.md): each step → Kill Chain phase, ATT&CK tactic and technique ID (T1595 Active Scanning / T1595.003 Wordlist Scanning, T1110.001 Password Guessing, T1078 Valid Accounts, T1105 Ingress Tool Transfer, T1048 Exfiltration Over Alternative Protocol — discuss whether T1041 fits better).
2. Write the attacker's **TTPs** in two sentences (e.g. "uses opportunistic scanning and small password lists against SSH, then living-off-the-land tools (curl) for tool transfer and HTTP POST exfiltration").
3. Diamond Model: adversary (lab red team / unknown external actor), capability (nmap, hydra, curl, wordlist), infrastructure (10.0.110.66 with ports 8000/8443), victim (WEB01, webadmin, dummy patient data). Pivot question: "What other hosts did 10.0.110.66 touch?" — answer from `-z conv,ip`.

**Task 7 — Preserve the evidence (5.2)**

```bash
sudo mkdir -p /cases/2026-002 && sudo cp /var/capture/*.pcap /var/log/auth.log /var/log/nginx/access.log /cases/2026-002/
cd /cases/2026-002 && sudo sha256sum * | sudo tee SHA256SUMS
```
Record a chain-of-custody entry for each file (paper form or `coc_log.py` from lab 05-03). Recommend
containment: disable `webadmin`, block 10.0.110.66, disable SSH password authentication, check for
persistence, rotate credentials.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Live identification | Your noticed-at time and reason vs `attack-steps.log` | Identifying suspicious events as they occur (5.1) |
| Packet analysis | tshark outputs for scan, HTTP, SSH, POST | Monitoring network data (5.1) |
| Log correlation | Merged UTC timeline with source per line | Log file entries (5.1) |
| Models | Completed worksheet (6 rows) + Diamond + TTP sentences | Kill Chain, ATT&CK, Diamond, TTP (5.2) |
| Evidence | `SHA256SUMS`, custody entries | Evidence handling (5.2) |

## 10. Expected Output

Representative excerpts:

```text
web01$ sudo grep "10.0.110.66" /var/log/auth.log | tail -3
2026-12-20T14:12:41.220+00:00 web01 sshd[3120]: Failed password for webadmin from 10.0.110.66 port 51402 ssh2
2026-12-20T14:12:43.871+00:00 web01 sshd[3122]: Accepted password for webadmin from 10.0.110.66 port 51408 ssh2
2026-12-20T14:12:43.902+00:00 web01 sshd[3122]: pam_unix(sshd:session): session opened for user webadmin(uid=1001) by webadmin(uid=0)

$ tshark -r web01.pcap -Y 'http.request' -T fields -e ip.src -e ip.dst -e http.request.method -e http.request.uri
10.0.110.66   10.0.110.30   GET    /admin
10.0.110.66   10.0.110.30   GET    /.git/HEAD
10.0.110.30   10.0.110.66   GET    /sysinfo.sh
10.0.110.30   10.0.110.66   POST   /upload
```

## 11. Troubleshooting Scenarios

**Fault A — hydra finds no password** — webadmin's password is not in the list, or `PasswordAuthentication` is off (cloud images). Check `/etc/ssh/sshd_config.d/`; the script stops at step 3 with a clear message.

**Fault B — tshark shows no `http` fields for port 8000/8443** — tshark decodes HTTP on well-known ports only. Add `-d tcp.port==8000,http -d tcp.port==8443,http`.

**Fault C — times in the pcap and auth.log differ by hours** — tshark prints local time; logs use the system zone. Use `-t ud` (UTC date) in tshark and convert logs to UTC.

**Fault D — capture file is empty** — wrong interface name; `ip -br a`, restart tcpdump with the right one before re-running the attack.

## 12. Final Solution

A correlated UTC timeline of six steps from pcap and logs, the completed Kill Chain/ATT&CK
worksheet, a Diamond Model with a pivot, TTP description, severity and escalation decision,
containment recommendations, and hashed evidence with custody entries in `/cases/2026-002`.

## 13. Lessons Learned

- Packets show *what crossed the wire*; logs show *what the system decided*. You need both.
- Encrypted protocols hide content but not timing, volume and direction — still valuable evidence.
- ATT&CK gives precise shared vocabulary; the Kill Chain shows where you could have stopped the attack earlier.
- Detection gaps (no command auditing) become recommendations for preparation.
- Hash and log evidence as soon as you copy it — your analysis depends on it.

## 14. Cleanup and Reset

1. WEB01: stop tcpdump; `sudo userdel -r webadmin`; `sudo rm /etc/ssh/sshd_config.d/50-lab0504.conf && sudo systemctl restart ssh`; `sudo rm -rf /srv/dummy /var/capture`; keep or delete `/cases/2026-002`.
2. ATT01: `rm -rf tools step*.txt attack-steps.log received-exfil.bin`.
