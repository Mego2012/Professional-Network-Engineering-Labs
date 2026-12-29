# Lab 02-01 — Security Monitoring Data Types: tcpdump, NetFlow, Firewalls, AVC, Web and Email Filtering

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-01-monitoring-data-types` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, CML, EVE-NG (routers/switch) + VirtualBox or containers (Linux hosts) |
| Requirements | IOSv 15.9, IOSvL2 15.2, Ubuntu 24.04 (free) — see lab.yaml `requirements` |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.2.a–g, 2.4.a–f |
| Validation status | Static review — `gen_sample_pcap.py` and `pcap_views.py` were run here and their output is quoted in section 10; the IOS configurations were not loaded on an emulator |

> **Ethics.** The only "attack" in this lab is a six-port SYN probe from the lab's own INET node
> to the lab's own SRV1. Never scan systems you do not own or have written permission to test.

## 1. Objective

- Capture traffic with `tcpdump` from a SPAN port and read it with capture filters and display options.
- Export Flexible NetFlow v9 from R1 and read the flow records with `nfdump`.
- Collect stateful-firewall audit-trail and drop messages from an IOS zone-based firewall.
- Read representative next-generation firewall (application, user, risk, file verdict), web content filter and email content filter records and say what each adds.
- Present one capture as **full packet capture, session, transaction, statistical, metadata and alert data** and explain which question each data type answers best.

## 2. Scenario

A small accounting firm (corp.example.com) is setting up its first SOC sensor. The SOC lead wants every
analyst to know exactly what each data source can and cannot tell them before alerts start arriving.
You build the sensor, generate a few minutes of normal and suspicious traffic, and write a one-page
"what each source shows" sheet for the team.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1 | Edge router: Flexible NetFlow, zone-based firewall, syslog | IOSv 15.9 | CML-Free includes IOSv | 1 |
| SW1 | Access switch with local SPAN | IOSvL2 15.2 | CML-Free includes IOSvL2 | 1 |
| SENSOR | NetFlow collector (`nfcapd`), syslog (`rsyslog`), capture (`tcpdump`, `tshark`), Python 3 + scapy | Ubuntu Server 24.04 | Yes | 1 |
| CL1, CL2 | Users jo (10.20.10.21) and alex (10.20.10.22): `curl`, `dig`, `swaks` | Ubuntu 24.04 / Alpine container | Yes | 2 |
| SRV1 | nginx (10.20.100.10), unbound DNS (.53), Postfix (.25) as alias addresses | Ubuntu Server 24.04 | Yes | 1 |
| INET | Simulated Internet web server 203.0.113.80 and scanner alias 198.51.100.77 (`nginx`, `nmap`) | Ubuntu Server 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    INET["INET<br/>203.0.113.80<br/>alias 198.51.100.77"] -- "Gi0/0 203.0.113.1/24<br/>zone OUTSIDE" --- R1["R1<br/>FNF exporter + ZBF"]
    R1 -- "Gi0/1 trunk 10,99,100<br/>zone INSIDE" --- SW1["SW1<br/>SPAN VLAN 10,100"]
    SW1 -- "Gi0/1 VLAN 10" --- CL1["CL1 10.20.10.21"]
    SW1 -- "Gi0/2 VLAN 10" --- CL2["CL2 10.20.10.22"]
    SW1 -- "Gi1/0 VLAN 100" --- SRV1["SRV1 10.20.100.10/.25/.53"]
    SW1 -- "Gi1/1 VLAN 99" --- SENSOR["SENSOR eth0 10.20.99.50<br/>nfcapd :2055 / rsyslog :514"]
    SW1 -. "Gi1/2 SPAN dest" .-> SENSOR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 203.0.113.1/24 | Outside (simulated Internet) |
| R1 | Gi0/1.10 / .99 / .100 | 10.20.10.1 / 10.20.99.1 / 10.20.100.1 /24 | Users / management / servers gateways |
| INET | eth0 | 203.0.113.80/24, alias 198.51.100.77/32 | Web server and scanner; route 10.20.0.0/16 via 203.0.113.1 |
| CL1 / CL2 | eth0 | 10.20.10.21 / 10.20.10.22 /24 | Users |
| SRV1 | eth0 | 10.20.100.10, .25, .53 /24 | Web, mail, DNS |
| SENSOR | eth0 / eth1 | 10.20.99.50/24 / no IP | Collector / SPAN capture |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports (SW1) |
|---|---|---|---|---|
| 10 | USERS | 10.20.10.0/24 | 10.20.10.1 | Gi0/1, Gi0/2 |
| 99 | MGMT | 10.20.99.0/24 | 10.20.99.1 | Gi1/1 |
| 100 | SERVERS | 10.20.100.0/24 | 10.20.100.1 | Gi1/0 |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | Addressing and VLANs only |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Flexible NetFlow to SENSOR, zone-based firewall with `audit-trail on` and `drop log`, syslog |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | Local SPAN of VLAN 10 and 100 to Gi1/2 |
| [scripts/gen_sample_pcap.py](scripts/gen_sample_pcap.py) | Builds a synthetic reference capture (`soc-sample.pcap`) so the analysis tasks work even without the emulator |
| [scripts/pcap_views.py](scripts/pcap_views.py) | Shows one capture as packets, sessions, transactions, stats or metadata |
| [data/stateful-fw.log](data/stateful-fw.log) | Representative ZBF audit-trail and drop messages |
| [data/ngfw-events.csv](data/ngfw-events.csv) | Representative NGFW records with application, user, risk, URL category and file verdict |
| [data/proxy-access.log](data/proxy-access.log) | Representative Squid access log with web-filter categories |
| [data/email-gateway.log](data/email-gateway.log) | Representative email-gateway verdicts (SPF/DKIM/DMARC, URL, AV, action) |

## 8. Implementation Steps

**Task 1 — Build the base network.** Load the `configs/initial` files. On SENSOR:
`sudo apt install -y tcpdump tshark nfdump rsyslog python3-scapy`; give eth0 10.20.99.50/24 (gateway
10.20.99.1) and bring eth1 up with no address (`sudo ip link set eth1 up promisc on`). On INET add the
alias and the return route: `sudo ip addr add 198.51.100.77/32 dev eth0`,
`sudo ip route add 10.20.0.0/16 via 203.0.113.1`. Ping SRV1 and INET from CL1.

**Task 2 — Full packet capture with tcpdump (2.2.a, 2.4.a).** Apply the SW1 SPAN lines from
`configs/final/SW1.cfg`. On SENSOR:

```bash
sudo tcpdump -i eth1 -nn -s 0 -w /var/tmp/span-%H%M.pcap -G 600 -W 6   # rotate every 10 min, keep 6 files
sudo tcpdump -i eth1 -nn 'tcp[tcpflags] & tcp-syn != 0 and not tcp[tcpflags] & tcp-ack != 0'   # live: only SYNs
```

`-s 0` keeps whole packets, `-nn` stops name and port lookups (faster, and it does not create DNS
traffic of its own), `-G/-W` rotate files so the disk never fills. From CL1 run
`curl http://www.example.com/` (point the name at 203.0.113.80 in `/etc/hosts` or SRV1's unbound) and
`curl -k https://www.example.com/`; from CL2 send a mail with `swaks --to finance@corp.example.com --server 10.20.100.25`.

**Task 3 — Flow data (2.2.b, 2.4.b, 2.4.d).** Apply the NetFlow part of `configs/final/R1.cfg`. On SENSOR:
`mkdir -p /var/tmp/flows && nfcapd -D -p 2055 -l /var/tmp/flows` (older nfdump: `-l`; nfdump 1.7 also accepts `-w`).
Wait one inactive timeout (15 s), then:

```bash
nfdump -R /var/tmp/flows -o extended                       # every flow record
nfdump -R /var/tmp/flows -s srcip/bytes -n 5               # statistical: top talkers by bytes
nfdump -R /var/tmp/flows 'proto tcp and flags S and not flags A' -o long   # SYN-only flows
```

**Task 4 — Stateful firewall data (2.2.d).** Apply the zone-based firewall part of R1's final config
and the syslog lines. On SENSOR enable UDP reception in `/etc/rsyslog.conf` (`module(load="imudp")`,
`input(type="imudp" port="514")`) and restart rsyslog. From INET run the probe
`sudo nmap -sS -Pn -S 198.51.100.77 -e eth0 -p 21-25,80 10.20.100.10`. Read
`show policy-map type inspect zone-pair sessions` on R1 and the `%FW-6-` lines on SENSOR. Compare
with [data/stateful-fw.log](data/stateful-fw.log): the firewall reports the **5-tuple, the zone-pair,
the class that matched, byte counts and the allow/drop decision** — no payload, no user, no application name beyond the inspected protocol.

**Task 5 — NGFW / AVC, web and email filtering (2.2.c, 2.2.e, 2.2.f, 2.2.g).** Open the three
representative files and fill in the table in section 9 ("which fields exist only here?"). Look for:
the user name and application name in [ngfw-events.csv](data/ngfw-events.csv) (AVC identifies
`bittorrent` on port 6881 and a `remote-access-tool` on 443 — a port-based ACL would only see TCP/443);
the category and `TCP_DENIED/403` decisions in [proxy-access.log](data/proxy-access.log); the
SPF/DKIM/DMARC results, URL category and attachment verdicts in [email-gateway.log](data/email-gateway.log).
Note how the EICAR test download appears in **three** sources (NGFW file verdict, proxy, email AV) — the
same event seen through different technologies.

**Task 6 — One capture, six data types (2.4.a–f).** Copy the `scripts/` folder to SENSOR and run:

```bash
python3 gen_sample_pcap.py -o soc-sample.pcap      # or use your own span-*.pcap
for v in packets sessions transactions stats metadata; do python3 pcap_views.py soc-sample.pcap $v; done
```

For **alert data**, run Suricata or simply note which records in the firewall, NGFW and email files are
alerts (a rule decided something was interesting) rather than records of normal activity.

## 9. Verification

| Check | Command / evidence | Proves |
|---|---|---|
| SPAN works | `show monitor session 1` (SW1); `tcpdump -i eth1 -c 20` shows CL1↔INET packets | Full packet capture source (2.2.a) |
| NetFlow export | `show flow exporter statistics`; `show flow monitor FM-SOC cache`; `nfdump` lists records | Session/flow data (2.2.b) |
| ZBF state | `show policy-map type inspect zone-pair sessions`; `%FW-6-SESS_AUDIT_TRAIL` lines on SENSOR | Stateful firewall data (2.2.d) |
| Data-type sheet | Table: source → fields only it has (payload; 5-tuple+counters; zone/class/decision; app/user/risk/file; URL category; sender auth/attachment verdict) | 2.2.c, e, f, g |
| Six views | Output of `pcap_views.py` for all five views + identified alert records | 2.4.a–f |

## 10. Expected Output

Output of the scripts as run here on the synthetic capture (not on the emulator):

```text
$ python3 gen_sample_pcap.py -o soc-sample.pcap
wrote 60 packets to soc-sample.pcap

$ python3 pcap_views.py soc-sample.pcap sessions
start         dur(s) proto initiator              responder              pkts  bytes flags
09:00:00.000   0.004 UDP   10.20.10.21:53001      10.20.100.53:53           2    153 -
09:00:00.100   0.083 TCP   10.20.10.21:49152      203.0.113.80:80           8    557 AFPS
09:00:01.000   0.143 TCP   10.20.10.21:49153      203.0.113.80:443         11  10267 AFPS
09:00:03.000   0.303 TCP   10.20.10.22:50210      10.20.100.25:25          19   1163 AFPS
09:00:05.000   0.002 TCP   198.51.100.77:40000    10.20.100.10:21           2     80 ARS
09:00:05.012   0.004 TCP   198.51.100.77:40001    10.20.100.10:22           3    120 ARS
...
09:00:06.000   2.001 ICMP  10.20.10.21:0          10.20.100.10:0            6    336 -

$ python3 pcap_views.py soc-sample.pcap transactions
09:00:00.000 DNS  query  10.20.10.21 -> www.example.com
09:00:00.004 DNS  answer www.example.com = 203.0.113.80
09:00:00.141 HTTP request  10.20.10.21 GET /index.html HTTP/1.1 host=www.example.com
09:00:00.161 HTTP response HTTP/1.1 200 OK
09:00:03.101 SMTP 10.20.10.22 MAIL FROM:<alex@corp.example.com>
09:00:03.141 SMTP 10.20.10.22 RCPT TO:<finance@corp.example.com>
09:00:03.241 SMTP 10.20.100.25 250 2.0.0 Ok: queued as 4F2A1

$ python3 pcap_views.py soc-sample.pcap stats
packets=60 duration=8.00s avg_pps=7.5
packets per protocol: TCP=52, ICMP=6, UDP=2
top talkers (bytes sent):
  203.0.113.80       9840
  10.20.10.21        1213
...
distinct destination ports in SYNs per source (scan indicator):
  198.51.100.77    6
  10.20.10.21      2
  10.20.10.22      1

$ python3 pcap_views.py soc-sample.pcap metadata
09:00:00.141 HTTP client=10.20.10.21 user_agent="Mozilla/5.0 (X11; Linux x86_64) LabBrowser/1.0"
09:00:01.041 TLS  client=10.20.10.21 server=203.0.113.80:443 sni=www.example.com
09:00:03.221 SMTP client=10.20.10.22 subject="Q4 invoice run"

$ tcpdump -nn -r soc-sample.pcap -c 2 udp
09:00:00.000000 IP 10.20.10.21.53001 > 10.20.100.53.53: 6699+ A? www.example.com. (33)
09:00:00.004000 IP 10.20.100.53.53 > 10.20.10.21.53001: 6699 1/0/0 A 203.0.113.80 (64)
```

Representative R1 output (not captured from a device):

```text
R1# show flow exporter statistics
Flow Exporter FE-SENSOR:
  Packet send statistics (last cleared 00:10:12 ago):
    Successfully sent:         42                    (5120 bytes)
R1# show policy-map type inspect zone-pair ZP-IN-OUT sessions
  Zone-pair: ZP-IN-OUT
    Class-map: CM-IN-OUT (match-any)
      Established Sessions
        Session 0F3A2B40 (10.20.10.21:49153)=>(203.0.113.80:443) tcp SIS_OPEN
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause / fix |
|---|---|---|---|---|
| A | On R1 remove `ip flow monitor FM-SOC input` from Gi0/1.10 | `nfdump` shows inbound Internet flows only; user-initiated flows missing | `show flow interface`; `show flow monitor FM-SOC cache` | Monitor applied on one direction/interface only; re-apply on every interface where traffic enters |
| B | On SW1 change the SPAN source to `vlan 10 rx` | Only one direction of each conversation in tcpdump; TCP looks like retransmissions | `show monitor session 1`; tcpdump shows no SYN/ACKs | Mirror `both` directions (or both ingress ports) |
| C | Change the exporter to `transport udp 9995` while nfcapd listens on 2055 | `show flow exporter statistics` counts sends, nfcapd files stay empty | `sudo tcpdump -i eth0 -nn udp port 9995` on SENSOR | Port mismatch between exporter and collector |
| D | Remove `audit-trail on` from PM-AUDIT | Drops still logged, allowed sessions no longer appear in syslog | `show parameter-map type inspect PM-AUDIT` | Allowed sessions are only logged when the audit trail is on |

## 12. Final Solution

R1 and SW1 run the files in `configs/final`. SENSOR holds rotating SPAN captures, nfcapd files and the
firewall syslog. Your data-type sheet maps each source to its unique fields:

| Source | Unique value for the SOC | Blind spot |
|---|---|---|
| tcpdump / full packet capture | Exact bytes: payload, headers, reassembly, file carving | Storage cost; encrypted payload unreadable |
| NetFlow / session data | Who talked to whom, when, how long, how much — cheap to keep for months | No payload; sampled or aged-out flows; NAT hides inside addresses |
| Stateful firewall | Allow/drop decision per connection, zone-pair and rule | No application or user identity |
| NGFW + AVC | Application (regardless of port), user, risk, URL category, IPS signature, file verdict | Needs decryption to see inside TLS; vendor-specific fields |
| Web content filter (proxy) | Full URL, category, method, user, block decision | Only traffic that uses the proxy |
| Email content filter | Sender authentication results, attachment and URL verdicts, quarantine actions | Only mail that passes the gateway (not personal webmail) |

## 13. Lessons Learned

- Choose the data type for the question: "did it happen?" (session), "what exactly was sent?" (full packet), "what did the user ask for?" (transaction), "is this unusual?" (statistical), "which name/agent?" (metadata), "what needs attention now?" (alert).
- Every source has a vantage point; a sensor sees only what passes it.
- A port number is not an application — AVC is what tells `bittorrent` or a remote-access tool apart from web browsing.
- The same event in three logs is corroboration, not three incidents.

## 14. Cleanup and Reset

1. SENSOR: `sudo pkill nfcapd tcpdump`; `rm -rf /var/tmp/flows /var/tmp/span-*.pcap soc-sample.pcap`; remove the imudp lines from rsyslog.conf and restart it.
2. SW1: `no monitor session 1`. R1: remove the flow monitor, ZBF and logging lines, or reload `configs/initial/R1.cfg`.
3. INET: `sudo ip addr del 198.51.100.77/32 dev eth0`. Or simply delete the GNS3/CML project.
