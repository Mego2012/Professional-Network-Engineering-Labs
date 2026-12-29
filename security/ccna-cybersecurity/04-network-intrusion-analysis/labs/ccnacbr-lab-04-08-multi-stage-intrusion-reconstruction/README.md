# Lab 04-08 — Multi-Stage Intrusion Reconstruction: From a Phishing ZIP to HTTP PUT Exfiltration

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 3 Advanced — full incident reconstruction with carving, decoding, YARA and verdicts |
| Difficulty | Expert |
| Estimated time | 300 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (offline) |
| Requirements | Ubuntu 24.04 with suricata 7, tshark 4.x, yara 4.x, jq, unzip; Python 3 + scapy; CyberChef (optional) |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.1 (a, b, e, f), 4.2 (a–e), 4.6, 4.7 (a–f), 4.9 (a–f), 4.10 |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_campaign.py` (two runs give byte-identical outputs), Suricata 7.0.3 with both rule sets (`--runmode single`, with and without `force-hash`), tshark 4.2.2 object export, `extract_eml_attachments.py`, the XOR decode, YARA 4.5.0 with both rule files, `timeline.py`. Quoted output and hashes come from those runs. The host logs are synthetic. |

> **Safety and ethics:** every "malicious" file is a short harmless text sample with `LAB` markers and no executable
> code. The YARA rules only match these samples. Do not run this analysis on real malware outside an isolated,
> authorised malware-analysis environment.

## 1. Objective

- Extract every transferred file from the capture — e-mail attachment, HTTP downloads, HTTP **request** bodies and
  a WinRM response — and prove each with SHA-256 (4.6).
- Decode a single-byte XOR stage, confirm it with YARA, and link the decoded hash to the Sysmon process hash.
- Record the 4.7 key elements (addresses, ports, protocols, payloads) for each stage and the 4.9 artefacts (hash,
  URI, host, process, registry, IPs/ports) that tie them together.
- Build one UTC timeline from IDS, firewall, endpoint and AV data (4.1) and close every alert (4.2).
- Repair a draft YARA rule, a draft beacon PCRE and a sensor setting that leaves file hashes empty (4.10).

## 2. Scenario

On 3 February 2027 at 09:05 UTC the DLP team asks why 20 KB left WS-07 (user *sara*) for 203.0.113.77 with an
HTTP PUT. You have the inside sensor capture 08:40–09:02, FW1's log, Sysmon from WS-07 and FS-01, and WS-07's
antivirus log. Reconstruct the intrusion end to end, decide what each alert was, and list what the defences
missed.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ANALYST1 | Generate and analyse the case | Ubuntu 24.04 LTS, 2 vCPU / 4 GB; `sudo apt install suricata tshark yara jq unzip python3-venv`; scapy via pip | 1 |
| LAB-NET | Hypervisor internal network (offline) | Internal network | 1 |

## 4. Topology

The case represents this network (the sensor sits inside FW1 and sees private addresses):

```mermaid
flowchart LR
    subgraph INET["Internet (lab)"]
        SND["mail.example.org 198.51.100.25"]
        STG["cdn-update.example.net 198.51.100.66"]
        C2["203.0.113.77 :8080 / :4444"]
        VEN["downloads.example.com 198.51.100.90"]
    end
    INET --- FW1["FW1 (PAT 192.0.2.40, MX DNAT 192.0.2.25)<br/>RFC 5424 log"]
    FW1 --- SEG["10.0.40.0/24 — Suricata sensor (SPAN)"]
    SEG --- WS07["WS-07 10.0.40.17 sara<br/>Sysmon, AV"]
    SEG --- FS01["FS-01 10.0.40.20<br/>Sysmon"]
    SEG --- MX["MX1 10.0.40.25"]
    SEG --- JMP["JUMP 10.0.40.10 adm-jonas"]
    SEG --- PRN["PRN-MGMT 10.0.40.30"]
    SEG --- DNS["DNS 10.0.40.53"]
```

## 5. IP Addressing Table

| Host | Address | Note |
|---|---|---|
| WS-07 | 10.0.40.17 | Victim workstation |
| FS-01 | 10.0.40.20 | File server (WinRM 5985) |
| MX1 | 10.0.40.25 (public 192.0.2.25) | Mail server |
| JUMP | 10.0.40.10 | Admin jump host |
| PRN-MGMT | 10.0.40.30 | Printer management station |
| DNS | 10.0.40.53 | Resolver |
| FW1 PAT | 192.0.2.40 | Outbound translation |
| External | 198.51.100.25 / .66 / .80 / .90, 203.0.113.77 | Sender, stage server, news, vendor, C2 |

## 6. VLAN Table

Not applicable — single segment, offline lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_campaign.py](scripts/gen_campaign.py) | Writes `case/campaign.pcap` (510 frames), `fw1.log` (38), `sysmon.jsonl` (14), `av.log` (1) |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library for the generator |
| [scripts/extract_eml_attachments.py](scripts/extract_eml_attachments.py) | Decodes MIME attachments from an exported `.eml` and prints SHA-256 |
| [scripts/timeline.py](scripts/timeline.py) | Merges eve.json, Sysmon, FW1 and AV into one UTC timeline (`--grep`, `--from`, `--to`, `--no-flows`) |
| [configs/campaign.rules](configs/campaign.rules) | Five Suricata rules (9008001–9008005) |
| [configs/campaign-draft.rules](configs/campaign-draft.rules) | Draft rules; the beacon PCRE is wrong |
| [configs/lab-campaign.yar](configs/lab-campaign.yar) | Three YARA rules for the lab samples (one uses `xor(0x00-0xff)`) |
| [configs/lab-campaign-draft.yar](configs/lab-campaign-draft.yar) | Draft implant rule without the `xor` modifier |

## 8. Implementation Steps

**Task 1 — Generate and run the sensor offline.**

```bash
mkdir -p ~/lab0408 && cd ~/lab0408
~/cbr-venv/bin/python <lab>/scripts/gen_campaign.py -d case
sed 's/^            #force-hash: \[md5\]/            force-hash: [sha256]/' /etc/suricata/suricata.yaml > suricata-lab.yaml
mkdir ids && suricata -c suricata-lab.yaml --runmode single -r case/campaign.pcap -S <lab>/configs/campaign.rules \
  -l ids -k none --set vars.address-groups.HOME_NET="[10.0.40.0/24]"
jq -r 'select(.event_type=="alert") | [.timestamp[11:19],.src_ip,.dest_ip,.dest_port,.alert.signature_id] | @tsv' ids/eve.json | sort
```

`--runmode single` makes thresholded alerts reproducible: with several worker threads the first beacon to reach
the threshold depends on which thread handles which flow (measured: 08:46:00 in one run, 08:47:35 in another).

**Task 2 — Carve every file (4.6).**

```bash
tshark -r case/campaign.pcap -q --export-objects http,obj/http --export-objects imf,obj/imf
ls -l obj/http | grep -v status ; sha256sum obj/http/update.bin obj/http/hr-2027.zip obj/http/p4500-v2.31.bin
python3 <lab>/scripts/extract_eml_attachments.py obj/imf/*.eml -d att
unzip -o att/Remittance_0203.zip -d att && cat att/Remittance_0203.js
jq -r 'select(.event_type=="fileinfo" and .fileinfo.size>300) | [.fileinfo.filename,.fileinfo.size,.fileinfo.sha256] | @tsv' ids/eve.json
```

Note: Wireshark exports HTTP **request** bodies too — `hr-2027.zip` is the uploaded body of the PUT and
`hr-2027(1).zip` (7 bytes) is the server's `stored` reply. The tshark and Suricata hashes must agree.

**Task 3 — Decode the second stage and scan with YARA.**

```bash
python3 -c "d=open('obj/http/update.bin','rb').read(); open('update.dec','wb').write(bytes(b^0x5a for b in d))"
head -c 120 update.dec; echo; sha256sum update.dec; grep -o 'SHA256=[0-9A-F]*' case/sysmon.jsonl
mkdir -p files && cp obj/http/update.bin obj/http/hr-2027.zip obj/http/p4500-v2.31.bin att/Remittance_0203.* files/
yara -s -w <lab>/configs/lab-campaign.yar files/
```

The key `0x5A` is written in the dropper's comment; in real cases try a single-byte XOR brute force (CyberChef
*XOR Brute Force*, crib `LAB`) or let YARA's `xor` modifier find it. The decoded SHA-256 equals the Sysmon event 1
hash of `svchost.exe` — the network download and the running process are the same object.

**Task 4 — Timeline and beacon analysis (4.1, 4.9).**

```bash
python3 <lab>/scripts/timeline.py -d case --no-flows | grep -v 'api/v2/status\|:8080 .*ALLOW'
python3 <lab>/scripts/timeline.py -d case --grep 'Sysmon|FW1.*DROP|Antivirus'
jq -r 'select(.event_type=="http" and .http.url=="/api/v2/status") | .timestamp' ids/eve.json | sort | python3 -c '
import sys, datetime, statistics
t=[datetime.datetime.fromisoformat(l.strip()[:26]).timestamp() for l in sys.stdin]; d=[b-a for a,b in zip(t,t[1:])]
print(len(t), "beacons; interval min %.1f max %.1f mean %.1f stdev %.1f s" % (min(d), max(d), statistics.mean(d), statistics.stdev(d)))'
jq -r 'select(.event_type=="flow" and (.dest_ip=="203.0.113.77" or .dest_port==5985)) |
  [.src_ip,.dest_ip,.dest_port,.flow.bytes_toserver,.flow.bytes_toclient] | @tsv' ids/eve.json | sort -k4 -n | tail -3
```

For each stage write the 4.7 elements and the 4.9 artefacts (hash, URI, domain, process, registry key, IP:port).

**Task 5 — Verdicts (4.2).** Use the context: PRN-MGMT 10.0.40.30 runs the vendor's printer firmware tool (it uses an
old embedded browser engine); JUMP 10.0.40.10 / adm-jonas had change CHG-3101 "service checks on FS-01" 08:45–09:15.
Classify every alert, the silent events and normal traffic.

**Task 6 — Repair the drafts (Fault 1–3 in section 11).**

## 9. Verification

| Check | Expected |
|---|---|
| Generator | 510 frames, fw1.log 38 lines, sysmon.jsonl 14 events, av.log 1 line; identical on re-run |
| Alerts | 8: 9008001 ×1, 9008002 ×2, 9008003 ×1 (limit), 9008004 ×3, 9008005 ×1 |
| Hashes | `update.bin` 6b138367…664b, decoded be1ca80b…92e0 (= Sysmon), `hr-2027.zip` 3cf6c7e9…b236, ZIP attachment 2ed46233…2c7a |
| YARA | 4 matches: `LAB_Implant_Config_Any_XOR` on update.bin, `LAB_Stage1_JS_Downloader` on .zip and .js, `LAB_Staged_Archive_HR` on hr-2027.zip |
| Beacons | 32; interval 25.0–35.9 s, mean 30.4 s, stdev 3.5 s (30 s ± 20 % jitter) |
| Volume | PUT flow 22 234 B to server; WinRM pull 29 326 B to client |
| Verdict table | Matches section 12 |

## 10. Expected Output

Produced while writing the lab:

```text
$ jq ... alerts | sort
08:41:10  198.51.100.25  10.0.40.25     25    9008001   LAB MAIL inbound ZIP attachment
08:43:00  10.0.40.30     198.51.100.90  80    9008002   LAB TROJAN .bin download with legacy MSIE 7.0 User-Agent
08:44:31  10.0.40.17     198.51.100.66  80    9008002   LAB TROJAN .bin download with legacy MSIE 7.0 User-Agent
08:46:00  10.0.40.17     203.0.113.77   8080  9008003   LAB C2 status beacon with base64 session cookie
08:50:00  10.0.40.10     10.0.40.20     5985  9008004   LAB LATERAL WinRM shell command to internal server
08:56:12  10.0.40.17     10.0.40.20     5985  9008004   LAB LATERAL WinRM shell command to internal server
08:56:51  10.0.40.17     10.0.40.20     5985  9008004   LAB LATERAL WinRM shell command to internal server
08:59:40  10.0.40.17     203.0.113.77   8080  9008005   LAB EXFIL HTTP PUT of an archive to an external host

$ jq ... fileinfo
/fw/p4500-v2.31.bin   3000   779fe864b24407fe8a11d3f7dece2dfae9b8d262ad116ea01a310e64582edac0
/update.bin           6157   6b1383671ad4b80174364298eb060658e9b4fecf694e5179ff7723e565fb664b
/upload/hr-2027.zip   20890  3cf6c7e97332dc72e8bfddf04706e0117cf6631a9c06e1c6c4d4f26c44c3b236
/wsman                27906  98ce576f5d4a63c15590f04c46e11ac414aac7724cbba92b9de1033c3adad38d
Remittance_0203.zip   383    2ed462331778cec91a4bdbfd9f3f312f2a0f9e7ff2c73a031139658f56bf2c7a

$ extract_eml_attachments.py ...
From:        Accounts Payable <ap@example.org>
To:          sara@corp.example.com
Subject:     Remittance advice 0203
attachment  Remittance_0203.zip  383 bytes  sha256=2ed462331778cec91a4bdbfd9f3f312f2a0f9e7ff2c73a031139658f56bf2c7a

$ head -c 120 update.dec ; sha256sum update.dec ; grep -o 'SHA256=...' case/sysmon.jsonl
LABIMPLANT/1.0
# training sample - harmless text, no executable code
c2=http://203.0.113.77:8080/api/v2/status
sleep=30
be1ca80b88b0ffea92349ce8742c12cea8caba9c14cf0ea57bc4b737b35392e0  update.dec
SHA256=BE1CA80B88B0FFEA92349CE8742C12CEA8CABA9C14CF0EA57BC4B737B35392E0

$ yara -s -w lab-campaign.yar files/        (strings trimmed)
LAB_Stage1_JS_Downloader files//Remittance_0203.zip
LAB_Implant_Config_Any_XOR files//update.bin
0x0:$magic: \x16\x1B\x18\x13\x17\x0A\x16\x1B\x14\x0Eu
LAB_Stage1_JS_Downloader files//Remittance_0203.js
LAB_Staged_Archive_HR files//hr-2027.zip

$ beacon statistics
32 beacons; interval min 25.0 max 35.9 mean 30.4 stdev 3.5 s

$ timeline.py ... (excerpt)
08:44:30.000  Endpoint Sysmon 1 process create  WS-07   "C:\Windows\System32\WScript.exe" "C:\Users\sara\AppData\Local\Temp\Remittance_0203.js" parent=OUTLOOK.EXE user=CORP\sara
08:44:31.059  IDS alert (Suricata)   10.0.40.17:50030 -> 198.51.100.66:80   [9008002] LAB TROJAN .bin download with legacy MSIE 7.0 User-Agent
08:44:34.146  Endpoint Sysmon 1 process create  WS-07   svchost.exe -k netsvcs parent=wscript.exe user=CORP\sara SHA256=BE1CA80B88B0FFEA...
08:44:35.146  Endpoint Sysmon 13 registry set   WS-07   HKU\S-1-5-21-1001-2002-3003-1117\Software\Microsoft\Windows\CurrentVersion\Run\WinSvcHost
08:44:36.146  Antivirus                         WS-07   RealTimeScan file=C:\Users\sara\AppData\Roaming\upd\svchost.exe result=clean ...
08:45:59.500  Firewall FW1   10.0.40.17:50039 -> 203.0.113.77:4444   DROP tcp rule=egress-default-deny
08:56:11.855  Endpoint Sysmon 1 process create  WS-07   winrs -r:FS-01 "powershell Compress-Archive D:\HR\* C:\Windows\Temp\hr.zip" ...
08:56:52.265  IDS file log   10.0.40.20:5985 -> 10.0.40.17:50301   /wsman 27906 B sha256=98ce576f5d4a63c1
08:59:40.308  IDS file log   10.0.40.17:50400 -> 203.0.113.77:8080  /upload/hr-2027.zip 20890 B sha256=3cf6c7e97332dc72
```

The tshark export of the PUT body (`hr-2027.zip`, 20 890 B) and Suricata's `fileinfo` record have the same size
and SHA-256 (3cf6c7e9…b236): two independent tools agree, which is what makes a file hash usable as evidence.

## 11. Troubleshooting Scenarios

**Fault 1 — "YARA finds nothing in the downloaded stage."**

- *Break it:* `yara -w <lab>/configs/lab-campaign-draft.yar files/` → no output (exit 0).
- *Diagnose:* `yara -w <lab>/configs/lab-campaign-draft.yar update.dec` → `LAB_Implant_Config_Draft update.dec`.
  The rule is right for the plain text, but the file on the wire is XOR-encoded.
- *Fix:* add the `xor(0x00-0xff)` modifier to the strings (as in `lab-campaign.yar`) or scan the decoded file too.
  Keep a `filesize` limit — `xor` multiplies the work per string.

**Fault 2 — "No beacon alert in 32 beacons."**

- *Break it:* run Task 1 with `configs/campaign-draft.rules` (measured: 7 alerts, no 9008003).
- *Diagnose:* the draft URI pattern is `^\/api\/v[0-9]+\/status\?id=` — it requires a query string that the implant
  never sends (`/api/v2/status`). Check with `jq -r 'select(.event_type=="http") | .http.url' ids/eve.json | sort | uniq -c`.
- *Fix:* `^\/api\/v[0-9]+\/status$`; then the cookie PCRE `^sid=[A-Za-z0-9+\/]{20,}={0,2}$` (base64 alphabet, at
  least 20 characters, up to two `=` of padding) narrows it further.

**Fault 3 — "fileinfo has no hashes."**

- *Break it:* run Suricata with the stock `/etc/suricata/suricata.yaml` (no `-c`).
- *Symptom:* `fileinfo` records have `filename` and `size` but `.fileinfo.sha256` is absent (`-` in the jq output).
- *Fix:* enable `force-hash: [sha256]` under `outputs: eve-log: types: files:` (Task 1 does this in a copy), or
  `file-store` with hashing. Without it, file artefacts (4.9) cannot be matched to endpoint or threat-intel hashes.

**Fault 4 — "The firewall shows 192.0.2.40 exfiltrating, which host was it?"** FW1 logs both the inside address
and the `xlate=192.0.2.40:<port>` PAT mapping; an upstream ISP or partner only sees 192.0.2.40. Pivot from the
translated port to the inside socket (`grep 'xlate=192.0.2.40:30036' case/fw1.log`).

## 12. Final Solution

| # | Event (UTC) | Sources | Verdict | Impact | Key artefacts (4.9) |
|---|---|---|---|---|---|
| 1 | 9008001 ZIP attachment 08:41:10 | IDS alert + smtp + file log, FW1 | **True positive** | Yes (stage 1 delivered) | `ap@example.org`, 198.51.100.25, `Remittance_0203.zip` sha256 2ed46233… |
| 2 | 9008002 PRN-MGMT firmware 08:43:00 | IDS, FW1 | **False positive** | No | Vendor domain, signed firmware workflow, old embedded UA — tune with a host exception |
| 3 | 9008002 WS-07 `/update.bin` 08:44:31 | IDS, FW1, Sysmon 11/1/13 | **True positive** | **Yes** | cdn-update.example.net 198.51.100.66, sha256 6b138367… (wire) / be1ca80b… (decoded = process), Run key `WinSvcHost` |
| 4 | AV `result=clean` 08:44:36 | Antivirus | **False negative** | Yes | Signature-based AV missed the new implant |
| 5 | FW1 DROP to :4444 08:45:59 | Firewall | True positive, blocked | No (attempt) | Fallback channel from the implant config |
| 6 | 9008003 beacons 08:46–09:01 | IDS (32 http events), FW1, Sysmon 3 | **True positive** | **Yes** | 203.0.113.77:8080, `/api/v2/status`, cookie `sid=…`, 30 s ± 20 % |
| 7 | Recon `whoami /all`, `net view` | Sysmon only | **False negative** (no network alert) | Yes | Parent `svchost.exe` in `%APPDATA%\upd` |
| 8 | 9008004 JUMP → FS-01 08:50:00 | IDS, Sysmon FS-01 | **Benign** | No | adm-jonas, CHG-3101, `Get-Service` |
| 9 | 9008004 WS-07 → FS-01 08:56:12 / 08:56:51 | IDS, Sysmon both hosts | **True positive** | **Yes** | WinRM from a workstation, user sara, `Compress-Archive D:\HR`, 29 326 B pulled |
| 10 | 9008005 PUT 08:59:40 | IDS, file log, FW1, Sysmon 3 | **True positive** | **Yes (exfiltration)** | `/upload/hr-2027.zip`, 22 234 B up, xlate 192.0.2.40:30036 |
| — | news.example.com browsing | IDS http/dns, FW1 | **True negative** | No | Normal |

Kill chain: delivery (1) → execution (Sysmon wscript) → install/persistence (3) → C2 (5, 6) → discovery (7) →
lateral movement (9) → collection (FS-01 `hr.zip`) → exfiltration (10). Contain WS-07, reset sara's credentials,
block 203.0.113.77 and cdn-update.example.net, hunt for hash be1ca80b… and the Run key across the fleet.

## 13. Lessons Learned

- Hash what was on the wire **and** what ran — encoding makes them different, Sysmon proves the link.
- YARA's `xor` modifier and `filesize` limits turn a decoding step into a detection.
- An HTTP request body is a file too; exfiltration is found in request bodies and in flow byte counts.
- Benign and FP alerts are closed with evidence (change records, asset roles), not by silencing the rule.
- Threaded IDS runs can reorder thresholded alerts — use single run mode when exact reproduction matters.

## 14. Cleanup and Reset

```bash
rm -rf ~/lab0408                 # case, ids, obj, att, files, update.dec, suricata-lab.yaml
```

The generated samples are harmless, but delete the carved files anyway as a habit: carved files from real cases
belong in an access-controlled evidence store, never in a home directory. Revert ANALYST1 to its snapshot if you
installed extra tools.
