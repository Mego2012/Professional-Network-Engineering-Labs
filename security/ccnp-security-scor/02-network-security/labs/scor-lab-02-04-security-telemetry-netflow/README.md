# Lab 02-04 — Security Monitoring and Telemetry with Flexible NetFlow, IPFIX and Flow Analytics

| Item | Value |
|---|---|
| Lab ID | `scor-lab-02-04-security-telemetry-netflow` |
| Track / Module | Security — CCNP Security SCOR — [02 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | One Linux VM (offline pipeline), or GNS3 / CML (4 nodes) / EVE-NG with a Catalyst 8000V exporter |
| Requirements | softflowd, nfdump/nfcapd, python3-scapy; optional Catalyst 8000V 17.x |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 2.2 |
| Validation status | Offline pipeline **executed** while writing the lab (softflowd 1.1.0 → nfcapd → nfdump → `flow_detect.py`); section 10 quotes the real output. Router configuration and IOS output are static review / representative |

## 1. Objective

- Explain the telemetry sources a security team uses — flow (NetFlow v5/v9, IPFIX, NSEL), packet capture, syslog,
  SNMP traps, model-driven streaming telemetry, endpoint telemetry (NVM), firewall/IPS events — and what each can
  and cannot show.
- Configure Flexible NetFlow (record, exporter, monitor) on IOS XE and verify the cache and export.
- Collect and query flows with open-source tools, and detect scanning, beaconing and exfiltration from flows only.
- Place Cisco Secure Network Analytics (on-premises flow analytics), Secure Cloud Analytics (SaaS, also for cloud
  flow logs) and FMC/SIEM in a monitoring architecture.

## 2. Scenario

The branch has no packet capture budget, but the routers can export flows. The SOC asks you to prove that flow
telemetry alone would have revealed three incidents from last quarter: an internal port scan, a host beaconing to a
command-and-control address every minute, and a large upload to an unknown external server.

## 3. Required Devices

| Device | Image | Role |
|---|---|---|
| R1 | Catalyst 8000V 17.x | Flexible NetFlow exporter (v9 to UDP 2055, IPFIX to UDP 4739) |
| USERS | Ubuntu 24.04 | Replays `traffic.pcap` with `tcpreplay` (router path) |
| INET | Ubuntu 24.04 | Upstream stand-in |
| COLLECTOR | Ubuntu 24.04 | `nfcapd`, `nfdump`, rsyslog, snmptrapd, `flow_detect.py` |

## 4. Topology

```mermaid
flowchart LR
    U["USERS 10.0.10.0/24<br/>tcpreplay"] ---|"G2 (flow monitor input)"| R1["R1<br/>Flexible NetFlow"]
    R1 ---|"G1 (flow monitor input)"| I["INET 203.0.113.1"]
    R1 ---|"G3 10.0.99.10"| C["COLLECTOR 10.0.99.60<br/>nfcapd :2055 / :4739, syslog, SNMP traps"]
    R1 -. "NetFlow v9 / IPFIX (UDP)" .-> C
```

Offline equivalent on one VM: `make_flows_pcap.py` → `softflowd -r` (exporter) → `nfcapd` on 127.0.0.1 → `nfdump`
→ `flow_detect.py`, all wrapped in `scripts/run-pipeline.sh`.

## 5. IP Addressing Table

| Device | Interface | IPv4 |
|---|---|---|
| R1 | G1 / G2 / G3 | 203.0.113.2/30, 10.0.10.1/24, 10.0.99.10/24 |
| COLLECTOR | eth0 | 10.0.99.60/24 |
| Synthetic hosts | in the pcap | users 10.0.10.100–140, scanner 10.0.10.66, beacon 10.0.10.23, uploader 10.0.10.31, server 10.0.20.5, external 203.0.113.x, 198.51.100.77 |

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | Flexible NetFlow record/exporters/monitor, syslog, SNMPv3 traps |
| [scripts/make_flows_pcap.py](scripts/make_flows_pcap.py) | Deterministic 1-hour synthetic capture (13 089 packets): normal web/DNS, scan, beacon, exfiltration |
| [scripts/run-pipeline.sh](scripts/run-pipeline.sh) | Offline exporter → collector → query → detection pipeline |
| [scripts/flow_detect.py](scripts/flow_detect.py) | SCAN / BEACON / EXFIL detections on nfdump output |

## 8. Implementation Steps

**Task 1 — Telemetry comparison.** Before touching a device, complete this table (answers in section 12):

| Source | Granularity | Sees payload? | Volume | Good for |
|---|---|---|---|---|
| NetFlow v9 / IPFIX | per flow (tuple, counters, flags, times) | ? | ? | ? |
| Full packet capture | per packet | ? | ? | ? |
| Syslog / FTD connection events | per event | ? | ? | ? |
| SNMP polling / traps | per counter / state change | ? | ? | ? |
| Model-driven telemetry (gNMI/NETCONF dial-out) | per YANG path, periodic or on change | ? | ? | ? |
| Endpoint (Secure Client NVM) | per process flow | ? | ? | ? |

**Task 2 — Run the offline pipeline.**

```bash
sudo apt install -y softflowd nfdump python3-scapy
bash scripts/run-pipeline.sh /tmp/flowlab 10      # IPFIX
nfdump -R /tmp/flowlab/nf -s dstport/flows -n 5     # top destination ports
nfdump -R /tmp/flowlab/nf 'src ip 10.0.10.23' -o "fmt:%ts %sap -> %dap %flg %pkt %byt" -c 5
```

Read the three detections and change the thresholds in `flow_detect.py` (e.g. beacon `cv <= 0.1`) to see how
sensitivity and false positives trade off.

**Task 3 — Flexible NetFlow on R1.** Apply `configs/final/R1.cfg`. The three building blocks:

| Block | Purpose | Key commands |
|---|---|---|
| `flow record` | Key fields (`match` — define a flow) and non-key fields (`collect` — counters, flags, timestamps) | `match ipv4 source address`, `collect transport tcp flags` |
| `flow exporter` | Where and how to send: destination, source, transport, protocol, template timeouts, options | `export-protocol ipfix`, `option interface-table` |
| `flow monitor` | Ties record and exporters together with cache settings, applied to interfaces | `cache timeout active 60`, `ip flow monitor FM-SEC-V4 input` |

On COLLECTOR run `nfcapd -l /var/lib/nfcapd/r1 -p 2055 -D` (and a second instance on 4739). From USERS replay the
capture through R1: `sudo tcpreplay -i eth0 --mbps 10 traffic.pcap` (rewrite MAC addresses with `tcprewrite` first so
R1 accepts the frames), then run `nfdump` and `flow_detect.py` on the collector data.

**Task 4 — Where the commercial tools fit.** Draw the monitoring architecture: exporters (routers, switches, FTD
NSEL, cloud VPC/VNet flow logs) → Secure Network Analytics Flow Collector / Secure Cloud Analytics → Manager →
SIEM/XDR; FTD events → FMC (and syslog/eStreamer to SIEM); endpoint NVM → collector. Mark which component builds
host baselines and raises behaviour alarms (e.g. *Recon*, *C&C*, *Data Exfiltration*-style categories in Secure
Network Analytics).

## 9. Verification

| # | Success criterion (measurable) | Command |
|---|---|---|
| 1 | Collector received 1412 flows, 13 089 packets, 73 967 508 bytes from the offline exporter | `run-pipeline.sh` output |
| 2 | `flow_detect.py` reports exactly 3 alerts: SCAN 10.0.10.66, BEACON 10.0.10.23 (≈60 s, cv < 0.1), EXFIL 10.0.10.31 (≈60 MB) | Script |
| 3 | (Router) `show flow monitor FM-SEC-V4 cache` shows entries with TCP flags; `show flow exporter statistics` shows packets sent to both exporters with no errors | IOS |
| 4 | (Router) nfcapd on COLLECTOR writes files every 5 minutes and `nfdump -R` lists R1's flows | COLLECTOR |
| 5 | Telemetry table completed with a justified "good for" column | Review |

## 10. Expected Output

Real output (Ubuntu 24.04, softflowd 1.1.0, nfdump 1.7):

```text
$ bash scripts/run-pipeline.sh /tmp/flowlab 10
Per-protocol statistics:     Octets      Packets   Avg Life    Max Life
            tcp (6):       73949208        12789       0.04s       1.03s
           udp (17):          18300          300       0.00s       0.00s
Flows: 1412, Packets: 13089, Bytes: 73967508
Top 3 Src IP Addr ordered by bytes:
Date first seen                 Duration Proto       Src IP Addr    Flows(%)     Packets(%)       Bytes(%)         pps      bps   bpp
2027-02-02 17:02:18.367     00:00:01.031 any          10.0.10.31        1( 0.1)     1002( 7.7)   60.0 M(81.2)      971  465.9 M 59920
2027-02-02 16:27:16.238     00:48:41.977 any        203.0.113.30       15( 1.1)      582( 4.4)   788613( 1.1)        0     2159  1355
2027-02-02 16:30:51.526     00:46:16.535 any        203.0.113.10       14( 1.0)      521( 4.0)   700134( 0.9)        0     2017  1343
1412 flows analysed, 3 alert(s)
SCAN    10.0.10.66 -> 10.0.20.5: 200 ports, SYN-only
BEACON  10.0.10.23 -> 198.51.100.77:443: 55 flows, mean interval 60.0s, cv 0.012
EXFIL   10.0.10.31 -> 203.0.113.200: 60.0 MB sent
```

The absolute dates are wrong (the capture starts 2026-01-01): softflowd in pcap-read mode computes flow times
relative to its own uptime, so only the **intervals** are meaningful here. A real router exports correct absolute
times when its clock is NTP-synchronised — one more reason telemetry needs authenticated NTP (lab 02-02).

Before adding the `mean >= 5` condition, the detector also flagged the scanned server's RST replies
(200 flows, mean interval 0.0 s) as a beacon — a false positive observed while writing the lab.

Representative IOS XE output:

```text
R1# show flow monitor FM-SEC-V4 cache format table
  Cache type:                               Normal (Platform cache)
  Cache size:                                10000
  Current entries:                              42
IPV4 SRC ADDR    IPV4 DST ADDR    TRNS SRC PORT  TRNS DST PORT  IP PROT  tcp flags  bytes long  pkts long
===============  ===============  =============  =============  =======  =========  ==========  =========
10.0.10.66       10.0.20.5                45000             22        6  0x02               40          1
10.0.10.23       198.51.100.77            50007            443        6  0x1B              320          3

R1# show flow exporter FE-IPFIX statistics
Flow Exporter FE-IPFIX:
  Packet send statistics (last cleared 00:12:31 ago):
    Successfully sent:         318                   (412044 bytes)
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | Add `ip flow monitor FM-SEC-V4 output` on G1 | Every Internet flow appears twice; byte totals double | `nfdump -s srcip/bytes` vs interface counters | Ingress + egress on the transit path double-counts — monitor ingress on all interfaces (or egress on all) |
| 2 | Start nfcapd after the exporter and set `template data timeout 600` | Collector logs "no template" and drops data for minutes | `nfcapd` log, `show flow exporter templates` | v9/IPFIX data is useless without the template — lower the template timeout |
| 3 | Remove `source GigabitEthernet3` from the exporter | Collector ACL/firewall drops exports | `show flow exporter statistics` (sent) vs collector | Exports leave from the outgoing interface address — pin the source |
| 4 | Set `cache timeout active 1800` | Long flows (the 60 MB upload) only appear 30 min later | Flow start vs export time | Active timeout controls reporting delay for long flows — 60 s is typical for security use |

## 12. Final Solution

`configs/final/R1.cfg` and the pipeline scripts. Task 1 answers: flows — no payload, low volume, good for behaviour
analytics, scans, beacons, exfiltration and forensics over months; packet capture — full payload, very high volume,
good for deep forensics and IPS; syslog/firewall events — policy decisions and security events, medium volume;
SNMP — health and counters, low volume, not per conversation; model-driven telemetry — high-frequency operational
state; NVM — flows with process, user and device context, good for endpoint attribution.

## 13. Lessons Learned

- Flow telemetry answers "who talked to whom, when, how much" everywhere at low cost; it is the backbone of network
  behaviour analytics and of cloud flow logs.
- Detection quality depends on baselines and thresholds — expect to tune false positives (observed here).
- Accurate time (authenticated NTP) and complete templates are prerequisites for usable telemetry.
- Encrypted traffic hides payload but not flow behaviour — beacons and large uploads remain visible.

## 14. Cleanup and Reset

`rm -rf /tmp/flowlab`; on COLLECTOR `pkill nfcapd` and remove `/var/lib/nfcapd/r1`. On R1: `no ip flow monitor
FM-SEC-V4 input` on G1 and G2, then `no flow monitor FM-SEC-V4`, `no flow exporter FE-NFCAPD-V9`,
`no flow exporter FE-IPFIX`, `no flow record FR-SEC-V4`.
