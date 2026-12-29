# Lab 01-06 — SIEM, SOAR and Log Pipeline

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-06-siem-soar-log-pipeline` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (GNS3 with QEMU VMs optional) |
| Requirements | Wazuh 4.x (free), Ubuntu Server 24.04 × 4, Zeek LTS (OBS packages), nftables/conntrack, nginx; 16 GB RAM free; one-time Internet for packages |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.2.a, 1.2.b, 1.2.d, 1.3.b, 1.3.e, 1.3.g, 1.8, 1.9, 1.10, 1.11 |
| Validation status | Static review — the VM build, Wazuh rules and integration were not executed in a live lab. `custom-soar.py` and `correlate_5tuple.py` were executed against the sample alerts and logs in `data/`; that output is real. Wazuh output is representative |

## 1. Objective

- Build a **log management → SIEM → SOAR** pipeline and explain each stage's job (1.2.d).
- Compare **agent-based** collection (Wazuh agent on CL01 and GW01) with **agentless** collection (syslog from CL02)
  and show what each can and cannot do (1.2.b), across **network** (Zeek, NAT log), **endpoint** (agent, auditd) and
  **application** (nginx) telemetry (1.2.a).
- Write one **rule-based** detection (beacon URI) and **statistical/behavioural** detections (sliding-window beacon
  and brute-force rules, data-loss volume threshold) and compare them (1.3.g, 1.11).
- Detect **data loss from a traffic profile** in Zeek `conn.log` (1.9).
- Use **run book automation**: Wazuh active response and a SOAR-style integration that opens enriched cases with
  approval gates (1.3.e).
- Run a **threat hunt** in the collected data (1.3.b) and pivot an **outside 5-tuple** through the NAT log to the
  inside host (1.10), documenting the **visibility** limits you hit (1.8).
- Find and fix **five injected pipeline faults** using the answer key only to check yourself.

## 2. Scenario

A partner company e-mails your SOC: *"Between 02:10 and 02:15 UTC on 16 November one of your public addresses,
203.0.113.2, uploaded about 30 MB to our server 198.51.100.77 from source port 60001. Please investigate."* At the
same time, the night shift saw SSH errors on the finance laptop. Your SOC is a single Wazuh server that was never
fully set up. You will finish the pipeline, replay the night's activity in the lab, answer the partner, and leave
behind detections and a run book so the next case is handled automatically.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| WAZUH01 | SIEM (manager, indexer, dashboard), integration | Wazuh 4.x OVA or Ubuntu 24.04 + Wazuh installation assistant | 4 / 8 GB | Yes (open source) |
| GW01 | Router, PAT, conntrack NAT log, Zeek sensor, Wazuh agent | Ubuntu Server 24.04 LTS | 2 / 2 GB | Yes |
| CL01 | Finance laptop, Wazuh agent, auditd | Ubuntu Server 24.04 LTS | 1 / 1 GB | Yes |
| CL02 | Kiosk PC, **no agent**, rsyslog → WAZUH01 | Ubuntu Server 24.04 LTS | 1 / 1 GB | Yes |
| INET01 | Simulated Internet server (nginx 80/443) | Ubuntu Server 24.04 LTS | 1 / 1 GB | Yes |
| USR-SW | User segment | Internal network / GNS3 switch | — | Yes |

Take checkpoints of all VMs after the build (`built-01-06`) and before Task 9 (`pre-faults-01-06`).

## 4. Topology

```mermaid
flowchart LR
    subgraph USERS["Users 10.0.10.0/24"]
      CL01["CL01 10.0.10.23<br/>Wazuh agent + auditd"]
      CL02["CL02 10.0.10.24<br/>no agent, rsyslog UDP 514"]
    end
    USERS --- SW(("USR-SW"))
    SW ---|"ens3 10.0.10.1<br/>Zeek sniffs here"| GW01["GW01<br/>nftables PAT · conntrack log · Zeek · Wazuh agent"]
    GW01 ---|"ens4 10.0.50.1 / .10"| WAZUH01["WAZUH01 10.0.50.10<br/>manager · indexer · dashboard<br/>custom-soar integration"]
    GW01 ---|"ens5 203.0.113.2 / .80"| INET01["INET01 203.0.113.80<br/>+ 198.51.100.77/32<br/>nginx tuple log"]
    CL01 -. "agent 1514/tcp" .-> WAZUH01
    GW01 -. "agent 1514/tcp" .-> WAZUH01
    CL02 -. "syslog 514/udp" .-> WAZUH01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Notes |
|---|---|---|---|---|
| CL01 | ens3 | 10.0.10.23/24 | 10.0.10.1 | Wazuh agent `CL01` |
| CL02 | ens3 | 10.0.10.24/24 | 10.0.10.1 | No agent |
| GW01 | ens3 | 10.0.10.1/24 | — | Inside; Zeek interface |
| GW01 | ens4 | 10.0.50.1/24 | — | SOC segment |
| GW01 | ens5 | 203.0.113.2/24 | — | Outside; PAT address; route 198.51.100.0/24 via 203.0.113.80 |
| WAZUH01 | eth0 | 10.0.50.10/24 | 10.0.50.1 | Ports 1514/1515 tcp (agents), 514 udp (syslog), 443 (dashboard) |
| INET01 | ens3 | 203.0.113.80/24, 198.51.100.77/32 | — | Answers on 198.51.100.77:80/443 |

## 6. VLAN Table

| Segment | Subnet | Purpose |
|---|---|---|
| Users | 10.0.10.0/24 | CL01, CL02 (VLAN 10 in production) |
| SOC | 10.0.50.0/24 | WAZUH01 |
| Outside | 203.0.113.0/24 | Simulated Internet edge |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [scripts/gw01-setup.sh](scripts/gw01-setup.sh) | GW01 | Routing, PAT, conntrack NAT log service, Zeek LTS in JSON mode |
| [scripts/inet01-setup.sh](scripts/inet01-setup.sh) | INET01 | Secondary address, nginx 80/443 with a client-port (tuple) access log |
| [scripts/simulate-activity.sh](scripts/simulate-activity.sh) | CL01, CL02 | Brute force (invalid users only), beacon, 30 MB upload |
| [configs/wazuh/local_rules.xml](configs/wazuh/local_rules.xml) | WAZUH01 | Rules 100200 (data loss), 100201 (beacon URI), 100202 (beacon window), 100203 (SSH window) |
| [configs/wazuh/manager-ossec-snippet.xml](configs/wazuh/manager-ossec-snippet.xml) | WAZUH01 | Syslog receiver, active response, integration |
| [configs/wazuh/gw01-agent-localfile.xml](configs/wazuh/gw01-agent-localfile.xml) | GW01 | Agent reads Zeek JSON and the conntrack log |
| [scripts/custom-soar](scripts/custom-soar), [scripts/custom-soar.py](scripts/custom-soar.py) | WAZUH01 `/var/ossec/integrations/` | SOAR-style case creation with approval gates |
| [scripts/correlate_5tuple.py](scripts/correlate_5tuple.py) | Analyst | Outside 5-tuple → NAT log → inside Zeek flow |
| [data/sample-logs/](data/sample-logs/) and `data/sample-alert-*.json` | Analyst | Offline copies of the night's logs and two alerts for practice before the build |

## 8. Implementation Steps

**Task 1 — SIEM and sensors**

1. Deploy WAZUH01 (OVA, or `curl -sO https://packages.wazuh.com/4.x/wazuh-install.sh && sudo bash wazuh-install.sh -a`
   on Ubuntu) with address 10.0.50.10. Log in to the dashboard at `https://10.0.50.10` (store the generated admin
   password in your password manager, not in notes).
2. GW01: configure the interfaces from section 5, then `sudo bash gw01-setup.sh`. Check `sudo nft list ruleset`,
   `sudo tail -2 /var/log/conntrack-nat.log` and `sudo /opt/zeek/bin/zeekctl status`.
3. INET01: `sudo bash inet01-setup.sh`.

**Task 2 — Agent-based collection (1.2.b)**

1. On CL01 and GW01 install the agent from the Wazuh repository (see the Wazuh documentation for the repository
   line), passing the manager address: `sudo WAZUH_MANAGER="10.0.50.10" WAZUH_AGENT_NAME="CL01" apt-get install -y wazuh-agent`
   (GW01: `WAZUH_AGENT_NAME="GW01"`), then `sudo systemctl enable --now wazuh-agent`.
2. On GW01 add the blocks from `gw01-agent-localfile.xml` to `/var/ossec/etc/ossec.conf` and restart the agent.
3. On WAZUH01: `sudo /var/ossec/bin/agent_control -l` → both agents *Active*.

**Task 3 — Agentless collection (1.2.b)**

1. On WAZUH01 add the `<remote>` block from `manager-ossec-snippet.xml`.
2. On CL02: `echo '*.* @10.0.50.10:514' | sudo tee /etc/rsyslog.d/90-wazuh.conf && sudo systemctl restart rsyslog`.
3. Verify: `logger -p auth.notice "lab0106 agentless test"` on CL02, then search the dashboard (or
   `sudo grep lab0106 /var/ossec/logs/archives/archives.json` if archives are enabled) for the message.

**Task 4 — Detections (1.3.g, 1.11)**

1. Copy `local_rules.xml` to `/var/ossec/etc/rules/local_rules.xml` on WAZUH01.
2. Test before restarting: run `sudo /var/ossec/bin/wazuh-logtest` and paste one Zeek JSON line from
   `data/sample-logs/zeek-conn.log` (the 31 457 280-byte record). Phase 3 must show rule `100200`. Paste an sshd
   line such as `Nov 16 01:58:31 cl01 sshd[2211]: Invalid user labscan3 from 10.0.10.24 port 40122` → rule `5710`.
3. `sudo systemctl restart wazuh-manager`. For each rule write one sentence: is it rule-based (known pattern) or
   behavioural/statistical (threshold, frequency, profile)?

**Task 5 — Run book automation and SOAR (1.3.e)**

1. Add the `<active-response>` and `<integration>` blocks from `manager-ossec-snippet.xml`.
2. Install the integration: copy `custom-soar` and `custom-soar.py` to `/var/ossec/integrations/`, then
   `sudo chown root:wazuh /var/ossec/integrations/custom-soar*` and `sudo chmod 750 /var/ossec/integrations/custom-soar*`.
3. Practise offline first (any host with Python 3):
   `python3 custom-soar.py ../data/sample-alert-100200.json --case-log /tmp/cases.log`.
4. `sudo systemctl restart wazuh-manager`.

**Task 6 — Replay the night**

1. CL02: `./simulate-activity.sh cl02-bruteforce` (12 invalid-user SSH attempts, 2 s apart).
2. CL02: `./simulate-activity.sh cl02-beacon` (leave it running 8 minutes).
3. CL01: `./simulate-activity.sh cl01-exfil`.
4. Expected: alert 100203 (and active response on CL01 blocking 10.0.10.24 for 600 s), alerts 100201 ×8 and
   100202, alert 100200, and new lines in `/var/ossec/logs/soar-cases.log`.

**Task 7 — Hunt (1.3.b) and visibility (1.8)**

Hypothesis: *"A host without an agent is talking to an external server on a schedule."*

1. On GW01: `jq -r '[."id.orig_h", .host, .uri, .user_agent] | @tsv' /opt/zeek/logs/current/http.log | sort | uniq -c | sort -n`.
2. In the dashboard filter `rule.id:100201` and group by `data.id.orig_h`. Which host is it, does it have an agent,
   and what can you **not** find out about it (process, user)? Compare with CL01, where the agent and auditd give the
   process (`ausearch -i -x curl`).
3. List the visibility gaps in this pipeline: TLS payload of the upload (Zeek sees size and SNI only), CL02 has no
   endpoint telemetry, INET01 is outside your control, UDP syslog can be lost silently, clocks must agree.

**Task 8 — Answer the partner: outside 5-tuple → inside host (1.10, 1.9)**

1. Collect: GW01 `/var/log/conntrack-nat.log` and `/opt/zeek/logs/current/conn.log`, INET01 `/var/log/nginx/lab-tuple.log`
   (in a real case the partner sends their log line; here you own INET01).
2. Pivot:

   ```bash
   python3 correlate_5tuple.py --nat conntrack-nat.log --zeek conn.log --ext lab-tuple.log \
       --find '203.0.113.2:<port from the partner>>198.51.100.77:443'
   python3 correlate_5tuple.py --zeek conn.log --group 10.0.10.23
   ```

   Practise first with the sample logs in `data/sample-logs/` and port **60001**.
3. Run the same search with `--naive` and explain why matching on the outside source port alone gives a wrong or
   ambiguous answer behind PAT.
4. Write the answer: inside host, user (from CL01's agent data), 5-tuple inside and outside, bytes sent, time, and
   the evidence chain (partner log → NAT log → Zeek → agent).

**Task 9 — Fault hunt**

Revert to `pre-faults-01-06`, then let a partner (or yourself, without looking at the list) apply the five faults in
section 11. Re-run Task 6 and find each fault with the symptoms and diagnostic commands. Success criteria are in
section 9.

## 9. Verification

| # | Success criterion (measurable) | How to check |
|---|---|---|
| 1 | Both agents Active; CL02 syslog visible | `agent_control -l`; dashboard search `location:10.0.10.24` or the agentless test message |
| 2 | Rule 100203 fires once per brute-force run and CL01 drops 10.0.10.24 for 600 s | Dashboard `rule.id:100203`; on CL01 `sudo iptables -S | grep 10.0.10.24` (or `nft list ruleset`) |
| 3 | Rule 100201 fires 8 times and 100202 at least once for 10.0.10.24 | Dashboard filter on rule ids |
| 4 | Rule 100200 fires for 10.0.10.23 with `orig_bytes` ≥ 31 000 000 | `data.orig_bytes` field in the alert |
| 5 | `soar-cases.log` contains cases with playbooks `brute-force`, `c2-beacon` and `data-loss`; containment steps marked APPROVAL | `sudo tail -3 /var/ossec/logs/soar-cases.log | jq .playbook` |
| 6 | The partner's 5-tuple resolves to exactly one inside flow `10.0.10.23:<p> → 198.51.100.77:443` | `correlate_5tuple.py --find` (not `--naive`) |
| 7 | All five faults found and fixed within 90 minutes, each with symptom → evidence → root cause | Your notes vs the answer key |

## 10. Expected Output

Real output of the offline tools on the sample data:

```text
$ python3 correlate_5tuple.py --nat conntrack-nat.log --zeek zeek-conn.log --ext inet01-lab-tuple.log --find '203.0.113.2:60001>198.51.100.77:443'
[1] external log: 1 record(s) for 203.0.113.2:60001 -> 198.51.100.77:443
    2026-11-16T02:14:10+00:00 "POST /upload HTTP/1.1" 200 req_bytes=31457460
[2] NAT log: reply tuple 198.51.100.77:443 -> 203.0.113.2:60001 within +/-10 s: 1
    02:14:07Z inside 10.0.10.23:51544 -> 198.51.100.77:443/tcp  (translated to 203.0.113.2:60001)
[3] Zeek (inside): uid=C0007lab 10.0.10.23:51544 -> 198.51.100.77:443/tcp service=ssl orig_bytes=31457280 resp_bytes=4120 duration=3.91s

$ python3 correlate_5tuple.py ... --find '203.0.113.2:51544>198.51.100.77:443' --naive
[1] external log: 1 record(s) for 203.0.113.2:51544 -> 198.51.100.77:443
    2026-11-16T02:14:38+00:00 "GET /status HTTP/1.1" 200 req_bytes=697
[2] NAIVE: inside flows with the same source port 51544 (ignores the translation): 2
    02:13:58Z inside 10.0.10.24:51544 -> 198.51.100.77:443/tcp  (translated to 203.0.113.2:51544)
    02:14:07Z inside 10.0.10.23:51544 -> 198.51.100.77:443/tcp  (translated to 203.0.113.2:60001)
[3] Zeek (inside): uid=C0005lab 10.0.10.24:51544 -> 198.51.100.77:443/tcp service=ssl orig_bytes=517 resp_bytes=3900 duration=40.0s
[3] Zeek (inside): uid=C0007lab 10.0.10.23:51544 -> 198.51.100.77:443/tcp service=ssl orig_bytes=31457280 resp_bytes=4120 duration=3.91s

$ python3 correlate_5tuple.py ... --find '203.0.113.2:51544>198.51.100.77:443'
[1] external log: 1 record(s) for 203.0.113.2:51544 -> 198.51.100.77:443
    2026-11-16T02:14:38+00:00 "GET /status HTTP/1.1" 200 req_bytes=697
[2] NAT log: reply tuple 198.51.100.77:443 -> 203.0.113.2:51544 within +/-10 s: 0

$ python3 correlate_5tuple.py --zeek zeek-conn.log --group 10.0.10.23
all flows from 10.0.10.23: 2 flows, 31459380 bytes sent
  02:12:40Z 10.0.10.23:49880 -> 203.0.113.80:443/tcp ssl out=2100
  02:14:07Z 10.0.10.23:51544 -> 198.51.100.77:443/tcp ssl out=31457280

$ python3 custom-soar.py ../data/sample-alert-100200.json --case-log /tmp/cases.log   (excerpt)
  "five_tuple": {"src": "10.0.10.23", "sport": "51544", "dst": "198.51.100.77", "dport": "443", "proto": "tcp"},
  "source_asset": {"name": "CL01", "role": "finance laptop (agent)", "criticality": "high"},
  "ti": "listed in sector feed as exfiltration drop / C2 (fictional)",
  "playbook": "data-loss",
  "proposed_steps": ["confirm volume with NetFlow/Zeek history", "identify process on host",
                     "APPROVAL: isolate host", "APPROVAL: block destination at edge"],
```

The `--find ... 51544` search without `--naive` returns nothing because nginx logs a request when it *completes*
(02:14:38) while conntrack logs the connection when it *starts* (02:13:58, 40 s session). Re-run with
`--tolerance 60` and it resolves to CL02 only. Time semantics differ between log sources.

Representative Wazuh output (your ids and timestamps differ):

```text
$ sudo /var/ossec/bin/agent_control -l
Wazuh agent_control. List of available agents:
   ID: 000, Name: wazuh01 (server), IP: 127.0.0.1, Active/Local
   ID: 001, Name: CL01, IP: any, Active
   ID: 002, Name: GW01, IP: any, Active

$ sudo /var/ossec/bin/wazuh-logtest      (pasted Zeek conn.log line, excerpt)
**Phase 2: Completed decoding.
        name: 'json'
        id.orig_h: '10.0.10.23'
        orig_bytes: '31457280'
**Phase 3: Completed filtering (rules).
        id: '100200'
        level: '10'
        description: 'Lab: possible data loss - 10.0.10.23:51544 sent 31457280 bytes to 198.51.100.77:443/tcp'
**Alert to be generated.
```

## 11. Troubleshooting Scenarios

Apply one fault at a time (instructor or partner). Diagnose from symptoms before reading the answer key.

| # | Fault injected | Symptom |
|---|---|---|
| F1 | CL01 agent installed with `WAZUH_MANAGER="10.0.50.100"` | No CL01 events; brute force on CL01 never alerts |
| F2 | WAZUH01 `<allowed-ips>10.0.20.0/24</allowed-ips>` | Nothing from CL02 although rsyslog runs |
| F3 | GW01: remove `@load policy/tuning/json-logs.zeek` and `zeekctl deploy` | No 100200/100201/100202 alerts; GW01 agent is Active |
| F4 | Rule 100203 `timeframe="12"` | 12 invalid-user attempts, only rule 5710 alerts, no 100203, no active response |
| F5 | GW01: `sudo systemctl stop chrony && sudo date -s '-5 min'` before Task 6 | `correlate_5tuple.py --find` returns 0 NAT matches; dashboard timeline shows GW01 events 5 min earlier than CL01's |

<details><summary>Answer key</summary>

| # | Diagnostic evidence | Root cause | Fix |
|---|---|---|---|
| F1 | `agent_control -l` on WAZUH01 lacks CL01 (or shows *Never connected*); on CL01 `sudo tail /var/ossec/logs/ossec.log` shows connection errors to 10.0.50.100 | Agent points to a non-existent manager — a **silent agent coverage gap** | Set `<address>10.0.50.10</address>` in CL01 `/var/ossec/etc/ossec.conf`, restart agent; add an alert for agents that stop reporting |
| F2 | `sudo tcpdump -ni eth0 udp port 514` on WAZUH01 shows packets from 10.0.10.24 arriving; nothing indexed | `wazuh-remoted` drops syslog from sources outside `allowed-ips` | Correct the subnet to 10.0.10.0/24, restart manager. Agentless pipelines fail silently: monitor per-source event rates |
| F3 | `head -1 /opt/zeek/logs/current/conn.log` starts with `#separator` (TSV), not `{`; `wazuh-logtest` shows no `json` decoder | Zeek writes TSV; the agent's `json` log format and the rules expect JSON | Re-add the `@load`, `zeekctl deploy`; test again with `wazuh-logtest` |
| F4 | Timestamps of 5710 alerts are 2 s apart; at most 6–7 fall in any 12-s window | Sliding window too short for the behaviour (8 events need ≥ 14 s at this rate) | `timeframe="120"`; size windows from observed attacker rates, then tune for noise |
| F5 | `timedatectl` on GW01: *System clock synchronized: no*, offset −300 s | Clock skew breaks cross-source correlation and 5-tuple pivots | Start chrony (point GW01 and the VMs to one NTP source), store UTC; as a workaround widen `--tolerance` by the measured skew |

</details>

## 12. Final Solution

- **Pipeline:** CL01 and GW01 agents (TCP 1514) and CL02 syslog (UDP 514) into WAZUH01; Zeek JSON + conntrack log on
  GW01; rules 100200–100203; active response `firewall-drop` for 100203; `custom-soar` for level ≥ 10.
- **Answer to the partner:** outside `203.0.113.2:60001 → 198.51.100.77:443/TCP` = inside
  `10.0.10.23:51544 → 198.51.100.77:443/TCP` (CL01, finance laptop) at 02:14:07 UTC, 31 457 280 bytes sent in 3.9 s.
  Evidence chain: partner log → conntrack NAT entry (reply tuple) → Zeek conn uid → CL01 agent data (user, process).
- **Beacon:** CL02 (no agent) every 60 s to `198.51.100.77/sync/check-in`: rule-based 100201, sliding window 100202;
  process unknown because there is no endpoint telemetry → recommend agent or reimage.
- **Brute force:** CL02 → CL01 SSH invalid users, 100203 + automatic block on CL01 (possible only because CL01 has an
  agent).
- **Detection comparison:** 100201 is rule-based (needs cleartext URI); 100202/100203 are frequency (sliding-window)
  rules; 100200 is a profile threshold on bytes — works on encrypted traffic but needs tuning per host role.

## 13. Lessons Learned

- Log management, SIEM and SOAR are separate stages; a failure in the first silently blinds the others.
- Agents give depth and response; agentless collection gives breadth with less context and no local action.
- Every sliding-window rule needs a window sized to the behaviour and a test with `wazuh-logtest`.
- Behind PAT, the outside source port is not the inside source port; pivot with the NAT log's full reply tuple.
- Different log sources timestamp different moments (connection start vs request end); correlate with tolerance and
  synchronised clocks.
- Automate enrichment and reversible blocks; put disruptive actions behind an approval gate.

## 14. Cleanup and Reset

1. Stop the simulations (Ctrl+C). The active-response block on CL01 is removed automatically after 600 s; to remove
   it earlier, delete the DROP rules for 10.0.10.24 that `sudo iptables -S` lists (INPUT and FORWARD).
2. Revert all VMs to `built-01-06` (or `pre-faults-01-06` to repeat the fault hunt).
3. To remove the lab from a reused Wazuh server: restore the original `local_rules.xml` and `ossec.conf`, delete
   `/var/ossec/integrations/custom-soar*` and `/var/ossec/logs/soar-cases.log`, remove agents 001/002 with
   `sudo /var/ossec/bin/manage_agents -r <id>`, restart the manager.
4. On INET01 remove `/etc/nginx/conf.d/lab0106.conf` and reload nginx.
