# Lab 04-05 — Multi-Source Alert Triage: One Timeline from Six Sources

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-05-multi-source-alert-triage` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 2 Intermediate — real SOC triage across sources that disagree on time, address and detail |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (one Ubuntu VM, offline) |
| Requirements | Ubuntu 24.04 with suricata 7, softflowd, nfdump, jq, Python 3 + PyYAML + scapy — all free; optional Security Onion / Elastic / Wazuh |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.1 (a–f), 4.2 (a–e), 4.9 (a–f), 4.10 |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_case.py` (reproducible: two runs give identical files), Suricata 7.0.3 with `configs/case.rules` and with the repaired rule, softflowd + nfdump 1.7.3, `normalize.py` with both parser sets, and every `grep`/`awk` hunt in section 8. Quoted output comes from those runs. The proxy, firewall, AV and Sysmon logs are synthetic, written by the generator in each product's documented format. |

> **Safety:** offline lab with generated data only. The "credentials" are the lab placeholder, the "malware" is a
> set of log lines and the only file payload is the EICAR test string.

## 1. Objective

- Map every record to its technology — IDS/IPS, firewall, application control, proxy, antivirus, NetFlow, endpoint
  telemetry — and use each source for what only it can see (4.1).
- Normalise six formats into one **UTC** timeline with regex parsers; repair a greedy pattern and a missing
  time-zone offset (4.10).
- Pivot on **artefacts** — client/server IP and port, host, process, registry key, API access, hash, URL — to turn
  thirteen alerts into four incidents (4.9).
- Close each alert as **TP, FP, benign**, record **TN**, and find the **FN** that no rule raised, with impact (4.2).

## 2. Scenario

Thursday 21 January 2027, 10:15 UTC. *Corp Example*'s SOC queue shows thirteen new Suricata alerts from the user
VLAN sensor. The proxy, firewall, endpoint-AV and Sysmon logs of the same period are available, and NetFlow is
exported from the sensor. Your shift lead wants the queue closed in an hour with a short incident list — and wants
to know whether anything left the company without raising an alert.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| SIEM1 | Analysis VM acting as a minimal SIEM | Ubuntu 24.04 LTS, 2 vCPU / 4 GB; `sudo apt install suricata softflowd nfdump jq python3-yaml python3-venv`; scapy via pip | 1 |
| LAB-NET | Hypervisor internal network (offline lab) | Internal network | 1 |

Optional: import `eve.json`, the logs and `flows.txt` into Security Onion 2.4 or an Elastic/Wazuh test stack and repeat
Tasks 3–5 there; the reasoning is identical.

## 4. Topology

```mermaid
flowchart LR
    subgraph USERS["User VLAN 10.0.20.0/24 (SPAN → Suricata + softflowd)"]
        P15["PC-15 .15 nora"]
        P22["PC-22 .22 ahmed"]
        P30["PC-30 .30 lena"]
        P40["PC-40 .40 kim<br/>Sysmon"]
        P50["PC-50 .50 tom"]
    end
    USERS --> FW1["FW1 nftables<br/>kernel log in CET"]
    USERS -- "TCP 3128" --> PRX["PRX1 10.0.100.31<br/>Squid access.log"]
    PRX --> FW1
    USERS --> DNS["DNS 10.0.100.53"]
    FW1 --> NET["Internet<br/>c0rp-example.example 203.0.113.25<br/>files.example.net 198.51.100.77<br/>cdn-sync.example.org 198.51.100.120<br/>peer 203.0.113.80:6881"]
```

## 5. IP Addressing Table

| Host | Address | Note |
|---|---|---|
| PC-15 / PC-22 / PC-30 / PC-40 / PC-50 | 10.0.20.15 / .22 / .30 / .40 / .50 | Users nora, ahmed (IT security), lena, kim, tom |
| PRX1 | 10.0.100.31:3128 | Explicit proxy: upstream connections leave **from this address** |
| DNS | 10.0.100.53 | Internal resolver |
| intranet / docs | 10.0.100.80 / 10.0.100.81 | Internal web servers |
| c0rp-example.example | 203.0.113.25 | Look-alike of corp.example.com |
| files.example.net | 198.51.100.77 | Public download site |
| cdn-sync.example.org | 198.51.100.120 | Unknown "CDN" |
| BitTorrent peer | 203.0.113.80:6881 | External peer |

## 6. VLAN Table

Not applicable — the sensor watches one untagged user VLAN; the lab is offline.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_case.py](scripts/gen_case.py) | Writes `user-vlan.pcap` (253 frames) and `proxy-access.log`, `fw1-kern.log`, `endpoint-av.log`, `sysmon.jsonl` from one event model |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library for the generator |
| [configs/case.rules](configs/case.rules) | Six Suricata rules (9005001–9005006); 9005004 is deliberately too loose |
| [configs/parsers.yaml](configs/parsers.yaml) | Correct regex parsers for proxy, firewall, AV and NetFlow text |
| [configs/parsers-broken.yaml](configs/parsers-broken.yaml) | The colleague's parser set with two bugs |
| [configs/context.yaml](configs/context.yaml) | Assets, change CHG-2077, policies, logging quirks |
| [scripts/normalize.py](scripts/normalize.py) | Parses all sources into one UTC timeline; `--ip`, `--host`, `--grep`, `--stats` |

## 8. Implementation Steps

**Task 1 — Build the case and run the network sensors.**

```bash
mkdir -p ~/lab0405 && cd ~/lab0405
~/cbr-venv/bin/python <lab>/scripts/gen_case.py -d case
suricata -r case/user-vlan.pcap -S <lab>/configs/case.rules -l case -k none --set vars.address-groups.HOME_NET="[10.0.0.0/8]"
mkdir -p flows && nfcapd -p 2055 -w ./flows -D -P $PWD/nfcapd.pid
softflowd -r case/user-vlan.pcap -n 127.0.0.1:2055 -v 9 && sleep 2 && kill "$(cat nfcapd.pid)"
nfdump -R flows -q -o "fmt:%ts|%pr|%sa|%sp|%da|%dp|%pkt|%byt" > case/flows.txt
jq -r 'select(.event_type=="alert") | [.timestamp[11:19],.src_ip,.src_port,.dest_ip,.dest_port,(.app_proto//"-"),
  .alert.signature_id,.alert.signature] | @tsv' case/eve.json | sort
```

Notice that every HTTP alert has destination **10.0.100.31:3128** — the sensor sees users talking to the proxy, not
to the Internet. The real destination is in the HTTP `Host`/absolute URL and in the proxy log.

**Task 2 — Read the parsers before trusting them (4.10).** Open `configs/parsers.yaml`. For each regex, name the
named groups, the anchors (`^`, `$`), the classes (`[0-9]{1,3}`, `\S+`, `[^"]+`) and the lazy `.*?` in the firewall
pattern. Then:

```bash
python3 <lab>/scripts/normalize.py -d case -p <lab>/configs/parsers.yaml --stats
```

Every source must show `unparsed= 0`. A parser that silently drops lines creates false negatives.

**Task 3 — Pivot (4.9).**

```bash
N="python3 <lab>/scripts/normalize.py -d case -p <lab>/configs/parsers.yaml"
$N --ip 10.0.20.15                 # phishing chain: DNS → GET /login → POST /login
$N --host PC-40                    # endpoint chain from Sysmon
$N --ip 10.0.20.40 | grep -v 'ping?id'
$N --grep 'cmdb|BitTorrent|6881|eicar'
```

For PC-40 write down: parent → child process (`WINWORD.EXE` → `rundll32.exe …\sync.dll,DllRegisterServer`), the
unsigned DLL and its hash (Sysmon 7), persistence (`…\Run\SyncHelper`, Sysmon 13), the blocked direct connection
(FW1 DROP to 198.51.100.120:443), the proxy beacons every 60 s with `MSIE 6.0`, the **process access to
lsass.exe with GrantedAccess 0x1010** (Sysmon 10 — an API-level artefact of credential theft: `OpenProcess` with
`PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_VM_READ`), the staging file `stage.7z` (Sysmon 11) and the upload.

**Task 4 — Hunt with regular expressions (4.10).**

```bash
# POST requests to hosts outside corp.example.com
grep -E ' POST http://' case/proxy-access.log | grep -Ev 'http://[^/ ]*corp\.example\.com/'
# beacon parameter pattern and count
grep -oE 'ping\?id=[0-9a-f]+&n=[0-9]+' case/proxy-access.log | sort | uniq -c | wc -l
# NetFlow: large uploads from clients to the proxy (field 8 = bytes)
awk -F'|' '$6+0==3128 && $8+0>10000' case/flows.txt
```

The proxy log shows the upload's **reply** size (188 bytes) — only NetFlow shows the 62 277 bytes that went *up*.

**Task 5 — Verdicts (4.2).** Using `configs/context.yaml`, fill a table: alert or event, sources that confirm it,
verdict, impact, action. Then group the alerts into incidents.

**Task 6 — Fix the noisy rule (4.10).** Rule 9005004 uses `pcre:"/cmd/i"`. Replace it with
`pcre:"/\/cmd\.exe(\?|$)/i"` (a slash, the literal `cmd.exe`, then `?` or end of URI), re-run Suricata and confirm the
alert on `/docs/cmdb-report.pdf` disappears while the other twelve remain.

## 9. Verification

| Check | Expected |
|---|---|
| Alerts | 13: 9005001 ×1, 9005002 ×1, 9005003 ×7, 9005004 ×1, 9005005 ×1, 9005006 ×1 |
| Parsers | `--stats`: proxy 15, firewall 13, AV 1, NetFlow 39 parsed; 0 unparsed |
| Time alignment | FW1 DROP at 10:04:58 UTC appears just before the first beacon at 10:05:00 |
| Upload found | `awk` returns the 49-packet / 62 277-byte flow 10.0.20.40:50114 → 10.0.100.31:3128 |
| Rule fix | After Task 6: 12 alerts, no 9005004 |
| Verdict table | Matches section 12 |

## 10. Expected Output

Produced while writing the lab:

```text
$ jq ... case/eve.json | sort
10:02:10  10.0.20.15    53201  10.0.100.53   53     dns   9005001  LAB DNS lookup of corp look-alike domain
10:02:40  10.0.20.15    50104  10.0.100.31   3128   http  9005002  LAB POLICY credential form posted to non-corporate host
10:03:30  10.0.100.31   3128   10.0.20.22    50105  http  9005006  LAB MALWARE EICAR test file download
10:04:00  10.0.20.30    50106  10.0.100.31   3128   http  9005004  LAB WEB cmd.exe requested in URI
10:05:00  10.0.20.40    50107  10.0.100.31   3128   http  9005003  LAB TROJAN outdated MSIE 6.0 User-Agent
   ... (9005003 again at 10:06, 10:07, 10:08, 10:09, 10:10, 10:11)
10:09:00  10.0.20.50    51800  203.0.113.80  6881   -     9005005  LAB APP-CONTROL BitTorrent peer handshake

$ normalize.py ... --stats
Proxy (Squid access.log)           parsed= 15 unparsed=  0
Firewall (nftables kernel log)     parsed= 13 unparsed=  0
Antivirus (endpoint)               parsed=  1 unparsed=  0
Transaction data (NetFlow v9)      parsed= 39 unparsed=  0

$ normalize.py ... --host PC-40      (columns trimmed)
10:04:50.000  Endpoint (Sysmon 1 process create)      PC-40  rundll32.exe: C:\Windows\System32\rundll32.exe C:\ProgramData\sync\sync.dll,DllRegisterServer
10:04:51.000  Endpoint (Sysmon 7 image loaded)        PC-40  rundll32.exe: C:\ProgramData\sync\sync.dll
10:04:52.000  Endpoint (Sysmon 13 registry value      PC-40  rundll32.exe: HKU\S-1-5-21-...-1107\Software\Microsoft\Windows\CurrentVersion\Run\SyncHelper
10:05:00.000  Endpoint (Sysmon 3 network connect      10.0.20.40 -> 10.0.100.31:3128  PC-40  rundll32.exe: 10.0.100.31:3128
10:07:40.000  Endpoint (Sysmon 10 process access      PC-40  rundll32.exe: C:\Windows\system32\lsass.exe access=0x1010
10:08:20.000  Endpoint (Sysmon 11 file create)        PC-40  rundll32.exe: C:\ProgramData\sync\stage.7z

$ normalize.py ... --ip 10.0.20.40 | grep -v 'ping?id'    (excerpt)
10:04:58.000  Firewall (nftables kernel log)   10.0.20.40:50211 -> 198.51.100.120:443   fw1  FW1-DROP
10:08:29.216  Transaction data (NetFlow v9)    10.0.20.40:50114 -> 10.0.100.31:3128          TCP 49 pkts 62277 B
10:08:30.784  IDS/IPS (Suricata http log)      10.0.20.40:50114 -> 10.0.100.31:3128          POST http://cdn-sync.example.org/api/v1/upload UA=Mozilla/5.0 (Windows NT 10.0; ...
10:08:30.803  Proxy (Squid access.log)         10.0.20.40 -> 198.51.100.120                  POST http://cdn-sync.example.org/api/v1/upload -> TCP_MISS/200 188 B

$ grep -E ' POST http://' case/proxy-access.log | grep -Ev 'http://[^/ ]*corp\.example\.com/'
1800525760.072     72 10.0.20.15 TCP_MISS/302 180 POST http://c0rp-example.example/login - HIER_DIRECT/203.0.113.25 text/html
1800526110.803    803 10.0.20.40 TCP_MISS/200 188 POST http://cdn-sync.example.org/api/v1/upload - HIER_DIRECT/198.51.100.120 application/json

$ awk -F'|' '$6+0==3128 && $8+0>10000' case/flows.txt
2027-01-21 10:08:29.588|TCP  |      10.0.20.40| 50114|     10.0.100.31|  3128|      49|   62277
```

NetFlow start times sit about 0.4 s before the packet times — softflowd derives them from exporter uptime. Allow a
few seconds of tolerance when correlating flow records.

## 11. Troubleshooting Scenarios

**Fault 1 — "The proxy says the intranet server phished our users."**

- *Break it:* `normalize.py -d case -p configs/parsers-broken.yaml --grep Proxy`
- *Symptoms (measured):* proxy events show source `10.0.100.80` and `203.0.113.25` with an empty destination; the
  `--ip 10.0.20.15` pivot no longer finds the phishing POST.
- *Diagnose:* compare the two `proxy:` regexes. The broken one uses `.*(?P<src_ip>\b[0-9]{1,3}(?:\.[0-9]{1,3}){3})`:
  the greedy `.*` runs to the end of the line and backtracks only as far as the **last** IP-shaped text — the
  server address in `HIER_DIRECT/…`.
- *Fix:* anchor fields by position (`^epoch\s+elapsed\s+(?P<src_ip>…)\s+`) or make the quantifier lazy and
  anchored; re-check `--stats` and the pivot.

**Fault 2 — "The firewall blocked PC-40 an hour after the beacons started."**

- *Break it:* same broken file, `--grep Firewall`.
- *Symptoms (measured):* firewall events at `11:02:10`, `11:04:58` … — one hour late; correlation windows of a few
  minutes no longer join FW1 with the proxy or IDS.
- *Root cause:* `utc_offset_hours: 0`. FW1 writes local CET time (UTC+1) and syslog's `Jan 21 11:04:58` carries no
  zone or year.
- *Fix:* `utc_offset_hours: 1` (and in production: configure devices for UTC or RFC 5424 timestamps with offset).

**Fault 3 — "The firewall shows the proxy talking to the C2 server, so the proxy is infected."**

- *Reproduce:* `normalize.py ... --grep 'Firewall'` — every allowed web connection has `SRC=10.0.100.31`.
- *Root cause:* an analysis error, not a log error. An explicit proxy originates all upstream connections; the
  firewall (and any NetFlow exported at the edge) cannot see the user.
- *Fix:* join on **time + destination**: the FW1 entry `10:05:00 10.0.100.31 → 198.51.100.120:80` matches the proxy
  line `10:05:00 10.0.20.40 GET http://cdn-sync.example.org/…` and the IDS alert from 10.0.20.40:50107.

**Fault 4 — "Rule 9005004 keeps firing on IT staff."** See Task 6: an unanchored `pcre:"/cmd/i"` matches *cmd*b,
*cmd*let and every URI containing those letters. Precision comes from literal dots and anchors.

## 12. Final Solution

| # | Alert / event (sources) | Verdict | Impact | Key artefacts and action |
|---|---|---|---|---|
| 1 | 9005001 look-alike DNS (IDS dns) | **True positive** | Yes (with #2) | PC-15, `c0rp-example.example` → 203.0.113.25. Block domain |
| 2 | 9005002 credential POST (IDS, proxy `POST … 302`) | **True positive** | **Yes** | nora's password submitted to 203.0.113.25. Reset password, revoke sessions, check sign-in logs |
| 3 | 9005006 EICAR (IDS, proxy, endpoint AV quarantined) | **Benign** | No | PC-22, user ahmed, CHG-2077 AV test. Close with change reference |
| 4 | 9005004 "cmd.exe" (IDS) | **False positive** | No | `/docs/cmdb-report.pdf` from PC-30. Fix the regex (Task 6) |
| 5 | 9005003 ×7 MSIE 6.0 beacons (IDS, proxy, NetFlow, FW via proxy) | **True positive** | **Yes** | PC-40; 60-s interval to cdn-sync.example.org; process rundll32 + unsigned `sync.dll` (SHA-256 `4b1d0c0f…`); Run key `SyncHelper`; lsass access 0x1010. Isolate PC-40, reset kim's credentials |
| 6 | FW1 DROP 10.0.20.40 → 198.51.100.120:443 | True positive, blocked | No (attempt) | Malware tried a direct route first; corroborates #5 |
| 7 | Upload `POST /api/v1/upload`, 62 277 B (NetFlow, proxy, IDS http log, Sysmon 11 `stage.7z`) | **False negative** | **Yes** | No rule fired; data left via the proxy. Scope the data, write a detection for large POSTs to rare domains |
| 8 | 9005005 BitTorrent (IDS app-layer; FW1 ACCEPT on 6881) | **True positive** (policy) | Policy breach | PC-50, tom. Port-based firewall allowed it; application control caught it. Block P2P by application |
| — | Intranet DNS/HTTP for PC-15 and PC-30 | **True negative** | No | Normal |

Incidents: (A) credential phishing of nora — #1, #2; (B) PC-40 compromise with exfiltration — #5, #6, #7;
(C) P2P policy violation — #8; plus one benign test and one rule to tune.

## 13. Lessons Learned

- Normalise to UTC first; a one-hour offset breaks every correlation silently.
- Proxies and NAT move the user out of downstream logs — pivot on time + destination, not on IP alone.
- Each source answers a different question: IDS *what pattern*, proxy *which URL*, firewall *allowed or not*,
  NetFlow *how much*, Sysmon *which process*, AV *which file*.
- Greedy `.*` is the most common parser bug; anchor fields and test against every line (`unparsed= 0`).
- The worst event of the day (the upload) had no alert — hunting is part of triage.

## 14. Cleanup and Reset

```bash
pkill -F ~/lab0405/nfcapd.pid 2>/dev/null || true
rm -rf ~/lab0405
```

Restore `configs/case.rules` if you edited it in Task 6 (`git checkout -- configs/case.rules`). If you imported the
data into Security Onion/Elastic/Wazuh, delete the test index or revert that VM's snapshot.
