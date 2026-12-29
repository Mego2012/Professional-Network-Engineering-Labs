# Lab 04-02 — Event Sources and Alert Verdicts

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-02-event-sources-and-alert-verdicts` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 1 Fundamentals — know where an event came from, what it contains and whether it is real |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (one VM, offline) |
| Requirements | Ubuntu 24.04 with `suricata` 7, `tshark`, `softflowd`, `nfdump`, `clamav`, `jq`; Python 3 + scapy — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.1 (a–f), 4.2 (a–e), 4.9 (a–f), 4.10 |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_events_pcap.py` (scapy 2.8.0), Suricata 7.0.3 offline on the PCAP with `configs/local.rules`, softflowd + nfcapd/nfdump 1.7.3, tshark 4.2.2 export, ClamAV 1.x with a local hash signature, `identify_source.py` — the quoted output comes from those runs. The firewall, proxy, endpoint-AV and Sysmon files in `samples/` are hand-written synthetic logs in the vendors' documented formats. |

> **Safety:** the only "malware" is the EICAR anti-virus test string, assembled at run time so the script file
> itself does not trigger scanners. Attack requests exist only inside a generated PCAP; nothing is sent anywhere.
> The PowerShell command line in the Sysmon sample is an inert text string.

## 1. Objective

- Identify the **source technology** of a raw event — IDS/IPS, firewall, network application control, proxy,
  antivirus, NetFlow — from its format and fields, and state what that source could not see (4.1.a–f).
- Pull the **artefacts** out of each event: source/destination IP, client/server port, process with file or registry
  path, API call, hash, URL (4.9.a–f).
- Classify every event as **true positive, false positive, true negative, false negative or benign**, and state
  **impact / no impact** using asset, schedule and change context (4.2.a–e).
- Use **basic regular expressions** to fingerprint log sources and to hunt for an attack that produced no alert
  (4.10).

## 2. Scenario

It is Tuesday 12 January 2027, 09:30 UTC, at *Corp Example*. The overnight analyst left a queue of alerts and the
raw logs of the first half hour: the DMZ IDS sensor, the ASA firewall, the transparent web proxy, endpoint anti-virus
and Sysmon from three PCs. Your lead wants every event mapped to its source, every alert closed with a verdict and a
one-line justification, and an answer to the question every SOC must ask: *is there anything we did not get an alert
for?*

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ANALYST1 | Analysis VM — generates the PCAP and runs every tool offline | Ubuntu 24.04 LTS, 2 vCPU / 4 GB; `sudo apt install suricata tshark softflowd nfdump clamav jq python3-venv`; scapy via pip | 1 |
| LAB-NET | Hypervisor internal network (not used by the offline tasks) | Internal network `labnet` | 1 |

## 4. Topology

The analysis is offline. The diagram shows the network the evidence comes from and where each source sits.

```mermaid
flowchart LR
    ATT["Attacker 203.0.113.66"] --> FW1
    subgraph CORP["Corp Example"]
        FW1["FW1 ASA<br/>firewall log<br/>transparent proxy (Squid)"]
        FW1 --- DMZ["DMZ 172.16.50.0/24<br/>WEB1 172.16.50.10"]
        FW1 --- USERS["Users 10.0.10.0/24<br/>PC-21 .21 · PC-23 .23 · PC-24 .24 · PC-31 .31<br/>Sysmon + endpoint AV"]
        FW1 --- MGMT["Mgmt 10.0.99.0/24<br/>VSCAN1 10.0.99.50"]
        FW1 --- SRV["Servers 10.0.100.0/24<br/>DNS 10.0.100.53"]
        DMZ -. "SPAN" .-> IDS["IDS sensor<br/>Suricata + app-layer detection<br/>softflowd NetFlow"]
        USERS -. "SPAN" .-> IDS
    end
    FW1 --> NET["Internet<br/>files.example.net 198.51.100.77<br/>198.51.100.99 · cdn-update.example.org 198.51.100.120"]
```

## 5. IP Addressing Table

| Host | IPv4 | Role in the evidence |
|---|---|---|
| WEB1 | 172.16.50.10 (static NAT 192.0.2.10) | DMZ PHP web server www.corp.example.com |
| VSCAN1 | 10.0.99.50 | Authorised vulnerability scanner |
| PC-21 (ana) | 10.0.10.21 | Downloads `invoice-viewer.exe` |
| PC-23 (omar) | 10.0.10.23 | Browses the catalogue; CorpUpdate agent installed |
| PC-24 (li) | 10.0.10.24 | Opens a document; PowerShell starts |
| PC-31 (sam) | 10.0.10.31 (PAT 192.0.2.31) | SSH session on TCP 443 |
| DNS | 10.0.100.53 | Internal resolver |
| Attacker | 203.0.113.66 | External source of web attacks |
| files.example.net | 198.51.100.77 | Download site |
| SSH host | 198.51.100.99 | External SSH server listening on 443 |
| cdn-update.example.org | 198.51.100.120 | Domain from PC-24's PowerShell |

## 6. VLAN Table

Not applicable — the lab is an offline analysis; segments are shown only to explain where each event came from.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_events_pcap.py](scripts/gen_events_pcap.py) | Builds `sensor.pcap` (112 frames, 09:00–09:17 UTC) |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library (TCP sessions, HTTP, DNS, EICAR assembly) used by the generator |
| [configs/local.rules](configs/local.rules) | Five Suricata rules (sid 9002001–9002005); one is too broad, one attack has no rule |
| [scripts/identify_source.py](scripts/identify_source.py) | Regex-based source fingerprinting and artefact extraction |
| [samples/firewall-fw1.log](samples/firewall-fw1.log) | ASA syslog (106023 deny, 302013/302014 built/teardown) |
| [samples/proxy-access.log](samples/proxy-access.log) | Squid native `access.log` |
| [samples/endpoint-av.log](samples/endpoint-av.log) | Endpoint anti-virus detection |
| [samples/sysmon-events.jsonl](samples/sysmon-events.jsonl) | Sysmon events 1, 3, 8, 11, 13 from PC-21, PC-23, PC-24 |
| [samples/mixed-events.log](samples/mixed-events.log) | Ten raw lines from all sources, unlabelled |
| [samples/context.yaml](samples/context.yaml) | Asset list, scan schedule, change CHG-1042, policy, threat intel |

## 8. Implementation Steps

**Task 1 — Map raw events by eye first (4.1).** Open `samples/mixed-events.log`. For each of the ten lines write the
source technology and the one feature that gave it away (e.g. `%ASA-4-106023` = firewall syslog; `"event_type":"alert"`
= IDS; `TCP_MISS/200` = proxy; `FOUND` = ClamAV; a duration and packet/byte counts = NetFlow; `"EventID"` = Sysmon).
Then check yourself:

```bash
python3 scripts/identify_source.py --explain samples/mixed-events.log
```

Line 6 is an IDS event, but its *meaning* is application control: Suricata identified the SSH protocol on port 443
from the payload, not from the port number.

**Task 2 — Produce the network evidence yourself.**

```bash
python3 -m venv ~/cbr-venv && ~/cbr-venv/bin/pip install scapy
mkdir -p ~/lab0402 && cd ~/lab0402
~/cbr-venv/bin/python <lab>/scripts/gen_events_pcap.py -o sensor.pcap
# IDS: Suricata offline with only the lab rules
mkdir -p ids && suricata -r sensor.pcap -S <lab>/configs/local.rules -l ids -k none \
  --set vars.address-groups.HOME_NET="[10.0.0.0/8,172.16.0.0/12]"
jq -r 'select(.event_type=="alert") | [.timestamp[11:19],.src_ip,.src_port,.dest_ip,.dest_port,(.app_proto//"-"),
  .alert.signature_id,.alert.signature] | @tsv' ids/eve.json
# Transaction data: turn the same packets into NetFlow v9 records
mkdir -p flows && nfcapd -p 2055 -w ./flows -D -P $PWD/nfcapd.pid
softflowd -r sensor.pcap -n 127.0.0.1:2055 -v 9 && sleep 2 && kill "$(cat nfcapd.pid)"
nfdump -R flows -o "fmt:%ts %td %pr %sap -> %dap %flg %pkt %byt" -O tstart
# Antivirus: carve HTTP objects and scan them with a local, offline signature for EICAR
mkdir -p objs && tshark -r sensor.pcap -q --export-objects http,objs
echo "44d88612fea8a8f36de82e1278abb02f:68:Lab.Test.EICAR-HDB" > lab-eicar.hdb
clamscan --no-summary -d lab-eicar.hdb objs/
```

`-k none` disables checksum validation (generated packets have no NIC offload, but real captures often do). The
`.hdb` file is ClamAV's hash-signature format `md5:size:name`; with only that database loaded ClamAV needs no
Internet updates.

**Task 3 — Compare what each source saw for the same event.** Take E4 (the download): IDS alert 9002004 with
five-tuple; NetFlow `10.0.10.21:51102 -> 198.51.100.77:80` with 4 packets / 417 bytes from the server; Squid
`TCP_MISS/200 … GET http://files.example.net/dl/invoice-viewer.exe`; ClamAV `FOUND`; endpoint AV `quarantined` with
SHA-256; Sysmon event 11 showing the browser writing the file. Fill a table: *source — fields it gives — what it
cannot tell you* (NetFlow: no URL or content; proxy: no client port, query strings stripped by default; IDS: no host
process; AV: no network origin; Sysmon: no verdict).

**Task 4 — Extract artefacts (4.9).**

```bash
python3 scripts/identify_source.py --artefacts samples/mixed-events.log
jq -r '[.EventID, .Computer, (.Image // .SourceImage), (.TargetFilename // .TargetObject // .TargetImage // .DestinationIp // "-"),
  (.StartFunction // .Hashes // .CommandLine // "-")] | @tsv' samples/sysmon-events.jsonl
```

For PC-24 build the chain: `WINWORD.EXE` → `powershell.exe -nop -w hidden -enc …` (decode it:
`echo <b64> | base64 -d | iconv -f UTF-16LE -t UTF-8`) → network connection to `198.51.100.120:443`
(`cdn-update.example.org`) → file `C:\Users\li\AppData\Roaming\upd.exe` (SHA-256 `0144cf10…011f`) →
**CreateRemoteThread** into `explorer.exe` with start function `LoadLibraryW` (API-call artefact) → registry
**Run** value `Updater` (persistence). Note how the client port (51544) and server port (443) identify direction.

**Task 5 — Classify verdicts (4.2).** Use `samples/context.yaml`. For E1–E10 and the quiet background traffic write
*verdict, impact, evidence, action*. Rules of thumb: did the detected activity really happen? Was it authorised?
Did it succeed (HTTP 200 with data, file executed) or was it blocked/quarantined?

**Task 6 — Hunt for what did not alert (4.10).** The IDS logged every HTTP transaction, alert or not. Search the
URLs for shell metacharacters followed by a command:

```bash
jq -r 'select(.event_type=="http") | [.timestamp[11:19],.src_ip,.http.url,(.http.status|tostring)] | @tsv' ids/eve.json \
  | grep -Ei '(%3b|;|%7c|\||%26%26|&&)[^&]*\b(cat|id|whoami|wget|curl|uname)\b'
```

Read the regex aloud: a `;`, `|` or `&&` (raw or URL-encoded) followed by any run of characters except `&` and then
one of six command words as whole words. Then search proxy and firewall logs with anchored patterns:

```bash
grep -E 'TCP_DENIED/[0-9]{3}' samples/proxy-access.log
grep -E '%ASA-4-106023: Deny tcp src outside:203\.0\.113\.66/' samples/firewall-fw1.log
grep -cE 'CONNECT cdn-update\.example\.org:443' samples/proxy-access.log
```

## 9. Verification

| Check | Expected |
|---|---|
| Suricata alerts | 6 alerts: 9002001 ×1, 9002002 ×1, 9002003 ×2, 9002004 ×1, 9002005 ×1 |
| NetFlow records | 58 flows in total; 20 from the scanner, each 1–2 packets |
| AV | `objs/invoice-viewer.exe: Lab.Test.EICAR-HDB.UNOFFICIAL FOUND`; the other four carved objects `OK` |
| Source mapping | `identify_source.py` labels all ten lines; your manual answers agree |
| Hunt | The regex in Task 6 returns exactly one URL (`/tools/ping.php?host=127.0.0.1%3Bcat%20/etc/passwd`) |
| Verdict table | Matches the answer key in section 12 |

## 10. Expected Output

Produced while writing the lab:

```text
$ jq ... ids/eve.json   (alerts)
09:01:00  10.0.99.50     40000  172.16.50.10   21     -     9002001  LAB SCAN possible TCP SYN port sweep
09:08:45  198.51.100.77  80     10.0.10.21     51102  http  9002004  LAB MALWARE EICAR test file download
09:05:00  203.0.113.66   55123  172.16.50.10   80     http  9002002  LAB WEB SQLi UNION SELECT in URI
09:05:00  203.0.113.66   55123  172.16.50.10   80     http  9002003  LAB WEB possible SQL keyword select in URI
09:06:35  10.0.10.23     51077  172.16.50.10   80     http  9002003  LAB WEB possible SQL keyword select in URI
09:17:15  10.0.10.31     51333  198.51.100.99  443    ssh   9002005  LAB POLICY SSH protocol on non-standard port

$ nfdump -R flows -o "fmt:..." -O tstart 'not host 10.0.99.50'   (abridged)
Date first seen             Duration     Proto      Src IP Addr:Port          Dst IP Addr:Port     Flags  Packets    Bytes
2027-01-12 09:04:59.955     00:00:00.070 TCP       203.0.113.66:55123 ->     172.16.50.10:80    ...AP.SF        6      458
2027-01-12 09:08:45.105     00:00:00.070 TCP      198.51.100.77:80    ->       10.0.10.21:51102 ...AP.SF        4      417
2027-01-12 09:13:55.177     00:00:00.070 TCP      203.0.113.66:55190 ->     172.16.50.10:80    ...AP.SF        6      403
2027-01-12 09:17:15.249     00:00:00.104 TCP         10.0.10.31:51333 ->    198.51.100.99:443   ...AP.SF        8      884
$ nfdump ... 'src ip 10.0.99.50'   (abridged)
2027-01-12 09:00:59.912     00:00:00.001 TCP         10.0.99.50:40000 ->     172.16.50.10:21    ......S.        1       40
2027-01-12 09:00:59.922     00:00:00.002 TCP         10.0.99.50:40000 ->     172.16.50.10:80    .....RS.        2       80

$ clamscan --no-summary -d lab-eicar.hdb objs/
objs/invoice-viewer.exe: Lab.Test.EICAR-HDB.UNOFFICIAL FOUND

$ python3 scripts/identify_source.py samples/mixed-events.log
L01  Firewall (Cisco ASA syslog)
L02  IDS/IPS (Suricata eve.json alert)
L03  Proxy (Squid access.log)
L04  Antivirus (endpoint AV)
L05  Transaction data (NetFlow via nfdump)
L06  Network application control (protocol identified on a port it does not own)
L07  Proxy (Squid access.log)
L08  Antivirus (ClamAV)
L09  Firewall (Cisco ASA syslog)
L10  Endpoint telemetry (Sysmon)

$ ... | grep -Ei '(%3b|;|%7c|\||%26%26|&&)[^&]*\b(cat|id|whoami|wget|curl|uname)\b'
09:13:55  203.0.113.66  /tools/ping.php?host=127.0.0.1%3Bcat%20/etc/passwd  200
```

Flow start times can differ from the PCAP by a fraction of a second: softflowd derives them from exporter uptime.
Note the scanner flows — only `S` from the scanner and `A.R` (RST/ACK) back for closed ports: NetFlow alone already
shows the scan shape.

## 11. Troubleshooting Scenarios

**Fault 1 — "Suricata ran but produced no alerts."**

- *Break it:* run Suricata with `--set vars.address-groups.HOME_NET="[192.168.0.0/16]"` (a sensor copied from a
  home-lab template).
- *Symptoms:* `eve.json` contains 29 `flow`, 5 `http`, 6 `dns` and 5 `fileinfo` events but zero `alert` events
  (verified while writing the lab).
- *Diagnose:* `grep -n HOME_NET /etc/suricata/suricata.yaml`; every lab rule uses `-> $HOME_NET` or `$HOME_NET ->`.
- *Root cause:* the protected networks are not inside `HOME_NET`, so no rule's address part matches — an
  infrastructure-caused **false negative** for every event.
- *Fix:* set `HOME_NET` to the real internal ranges (10.0.0.0/8, 172.16.0.0/12); re-run and compare counts.

**Fault 2 — "The source mapper labels firewall lines as NetFlow."**

- *Break it:* in `identify_source.py` move the NetFlow entry to the top of `PATTERNS` and shorten it to
  `r"(TCP|UDP|ICMP)\s"`.
- *Symptoms:* L01 and L09 (`… Built outbound TCP connection …`) are reported as NetFlow.
- *Diagnose:* `--explain` shows the pattern matched just `'TCP '`.
- *Root cause:* an unanchored, too-general regex; and first-match-wins ordering.
- *Fix:* restore the anchored pattern (`^` + date + duration + protocol) and keep specific patterns before general
  ones. Test every regex change against all ten lines.

**Fault 3 — "ClamAV reports the download as OK."**

- *Break it:* scan without `-d lab-eicar.hdb` on a VM whose `freshclam` never ran (`clamscan objs/`).
- *Symptoms:* `LibClamAV Error: cli_loaddbdir: No supported database files found in /var/lib/clamav` (output seen
  while writing the lab); on other set-ups an outdated database simply reports every file `OK`.
- *Root cause:* no signatures loaded — an antivirus **false negative** caused by operations, not by the malware.
- *Fix:* load signatures (`freshclam` on a connected VM, or the local `.hdb` here) and verify with the EICAR file
  before trusting any "clean" result.

## 12. Final Solution

| # | Event (source) | Verdict | Impact | Evidence and action |
|---|---|---|---|---|
| E1 | SYN sweep from 10.0.99.50 (IDS 9002001, NetFlow, FW 302013) | **Benign** | No | VSCAN1, Tuesday 09:00–09:30 window. Suppress 9002001 for 10.0.99.50 in that window; keep the rule |
| E2 | `UNION SELECT` from 203.0.113.66 (IDS 9002002 + 9002003, FW built/teardown) | **True positive** | **Yes** | HTTP 200 with user rows; sqlmap User-Agent; TI match. Escalate: WEB1 compromise investigation, block source |
| E3 | `/catalog?view=select-items` from PC-23 (IDS 9002003) | **False positive** | No | Normal application parameter. Tune 9002003 (require `union`/`from` context or retire it in favour of 9002002) |
| E4 | `invoice-viewer.exe` = EICAR (IDS 9002004, proxy, ClamAV, endpoint AV, Sysmon 11) | **True positive** | Contained | File quarantined before execution (no Sysmon 1 for it). Confirm, block URL, notify user |
| E5 | `ping.php?host=127.0.0.1;cat /etc/passwd` (only in IDS HTTP log, NetFlow, FW) | **False negative** | **Yes** | No rule existed; response contains passwd lines. Escalate with E2; write a command-injection rule (Lab 04-09) |
| E6 | SSH on 443 from PC-31 (IDS app-layer 9002005, NetFlow, FW 302013) | **True positive** (policy) | Policy breach | Outbound SSH prohibited. Contact user/manager; block by application, not by port |
| E7 | `TCP_DENIED/403` free-vpn.example.org (proxy) | True positive, blocked | No | Policy enforcement worked; awareness note to PC-31 user (same user as E6) |
| E8 | ASA 106023 denies RDP/SSH from 203.0.113.66 | True positive, blocked | No | Same attacker probing; adds to E2 case |
| E9 | Run value `CorpUpdate` on PC-23 (Sysmon 13) | **Benign** | No | Signed IT agent under CHG-1042. Close with change reference |
| E10 | PC-24: Word → encoded PowerShell → `upd.exe` → CreateRemoteThread → Run key → periodic CONNECT to cdn-update.example.org | **True positive** | **Yes** | Malicious document; isolate PC-24, collect `upd.exe` (SHA-256 `0144cf10…011f`), block domain, hunt for the hash elsewhere |
| — | DNS lookups, `index.html`, intranet query (no alerts) | **True negative** | No | Normal traffic correctly ignored |

## 13. Lessons Learned

- The format of an event identifies its source; the source defines what the event *can* prove.
- One incident leaves traces in several sources; correlate by time, IP and port before deciding.
- A benign alert is a correct detection of allowed activity — fix it with context, not by deleting the rule.
- The absence of an alert proves nothing: hunt in transaction logs (HTTP, DNS, NetFlow) for what rules miss.
- A regex is only as good as its anchors and escapes — test it against positive *and* negative samples.

## 14. Cleanup and Reset

```bash
pkill -F ~/lab0402/nfcapd.pid 2>/dev/null || true   # only if nfcapd is still running from Task 2
rm -rf ~/lab0402                     # PCAP, eve.json, flows, carved objects (includes the EICAR file)
```

Restore any edits to `identify_source.py` (`git checkout -- scripts/identify_source.py`) and to `suricata.yaml`
if you changed `HOME_NET` for Fault 1. Revert the VM snapshot if you installed packages only for this lab.
