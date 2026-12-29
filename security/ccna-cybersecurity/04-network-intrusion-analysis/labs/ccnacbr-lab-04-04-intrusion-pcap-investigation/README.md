# Lab 04-04 — Intrusion PCAP Investigation: From Sweep to Exfiltration

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-04-intrusion-pcap-investigation` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 2 Intermediate — a realistic multi-stage case with imperfect evidence |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (analysis VM + isolated sandbox VM) |
| Requirements | Ubuntu Desktop 24.04 with Wireshark/tshark and Python 3 + scapy; a second Ubuntu VM without network — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.6, 4.7 (a–f), 4.8 (a–j) |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_intrusion_pcap.py` (scapy 2.8.0; output is byte-for-byte reproducible), every tshark command in sections 8–11 (tshark 4.2.2), `carve_tcp_payload.py`, `extract_eml_attachments.py`, the naive-carving and filtering faults. Quoted output is from those runs. |

> **Safety:** the capture is synthetic. The "web shell" is an inert placeholder that prints a fixed string, the
> "toolkit" is two text files, the "customer database" is fake rows and every credential is `CHANGE_ME_LAB_ONLY`.
> Even so, treat carved files as hostile by habit: inspect them only in SANDBOX1.

## 1. Objective

- Work a full intrusion from a PCAP: reconnaissance, initial access, command execution, tool transfer and
  exfiltration, with a timestamped timeline (4.7).
- For every stage, record **source address, destination address, source port, destination port, protocol and
  payload** and say which host is attacker, victim and staging server (4.7.a–f).
- Use header fields as evidence: Ethernet MACs behind a router, IPv4 TTL and ID, IPv6 next header and hop limit,
  TCP flags/window/options of crafted probes, ICMP echo, DNS answers, HTTP methods and multipart headers, FTP
  passive-mode reply, SMTP envelope, TLS SNI/ALPN, ARP (4.8.a–j).
- **Carve every file** that crossed the wire — HTTP upload, HTTP download, FTP-DATA, SMTP attachment — and prove
  integrity with SHA-256; explain why naive carving fails on reordered segments (4.6).

## 2. Scenario

On Tuesday 19 January 2027 the web team of *Corp Example* finds a file called `note.php` in `/var/www/uploads` on
WEB1 that nobody created. The DMZ sensor keeps a rolling PCAP; the shift lead exports the window 13:00–13:12 UTC and
hands it to you with five questions: *How did they get in? What did they run? What did they bring in? What did they
take out, and where to? Is anything else exposed?*

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ANALYST1 | Generates and analyses the case PCAP | Ubuntu Desktop 24.04, 2 vCPU / 4 GB, Wireshark, tshark, python3-venv, scapy | 1 |
| SANDBOX1 | Opens carved files with no network and no shared folders (copy via a read-only ISO or `scp` before detaching the NIC) | Ubuntu 24.04, 1 vCPU / 2 GB, network adapter removed | 1 |
| LAB-NET | Internal network for ANALYST1 | Hypervisor internal network | 1 |

## 4. Topology

The network the evidence comes from (the sensor is a SPAN of the DMZ switch):

```mermaid
flowchart LR
    ATT["Attacker<br/>203.0.113.66<br/>2001:db8:ffff:66::66"] --> R["Edge router/FW<br/>DMZ gateway 172.16.50.1<br/>MAC 02:ac:10:32:01:01"]
    STG["Staging server<br/>198.51.100.66<br/>stage.attacker-lab.example"] --- R
    PASTE["paste.example.org<br/>198.51.100.150"] --- R
    R --- SW["DMZ switch<br/>SPAN → sensor"]
    SW --- WEB1["WEB1 172.16.50.10<br/>2001:db8:0:50::10<br/>MAC 02:ac:10:32:0a:01"]
    R --- INT["Internal servers<br/>DNS 10.0.100.53<br/>mail relay 10.0.100.25"]
```

## 5. IP Addressing Table

| Host | IPv4 | IPv6 | MAC seen by the sensor | Role |
|---|---|---|---|---|
| WEB1 | 172.16.50.10 | 2001:db8:0:50::10 | 02:ac:10:32:0a:01 | Victim web server |
| DMZ gateway | 172.16.50.1 | — | 02:ac:10:32:01:01 | Router; every off-segment host appears behind this MAC |
| Attacker | 203.0.113.66 | 2001:db8:ffff:66::66 | (gateway MAC) | External attacker |
| Staging | 198.51.100.66 | — | (gateway MAC) | Tool server (TCP 8080) and FTP drop (21, 50000) |
| Paste site | 198.51.100.150 | — | (gateway MAC) | HTTPS exfiltration target |
| DNS | 10.0.100.53 | — | (gateway MAC) | Internal resolver |
| Mail relay | 10.0.100.25 | — | (gateway MAC) | Internal SMTP relay |

## 6. VLAN Table

Not applicable — the capture comes from one untagged DMZ segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_intrusion_pcap.py](scripts/gen_intrusion_pcap.py) | Builds `case-0119.pcap` (206 frames). Contains the answers — run it, do not read it first |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library for the generator |
| [scripts/carve_tcp_payload.py](scripts/carve_tcp_payload.py) | Sequence-ordered reassembly and carving (same tool as Lab 04-01) |
| [scripts/extract_eml_attachments.py](scripts/extract_eml_attachments.py) | Decodes MIME attachments of an exported email |

## 8. Implementation Steps

```bash
mkdir -p ~/lab0404 && cd ~/lab0404
~/cbr-venv/bin/python gen_intrusion_pcap.py -o case-0119.pcap
capinfos -c -u -a -e -l case-0119.pcap
```

**Task 1 — Triage the capture (4.7.e).** `tshark -r case-0119.pcap -q -z io,phs`, `-z conv,tcp`, `-z conv,ipv6`,
`-z expert`. Note: ICMP, IPv6, HTTP, FTP + FTP-DATA, SMTP/IMF, TLS, DNS, ARP. Expert Info already warns about a
reordered stream — remember it for Task 6.

**Task 2 — Reconnaissance (4.7.a–d, 4.8.a, b, c, d, f).**

```bash
tshark -r case-0119.pcap -Y "icmp" -T fields -e frame.time_utc -e ip.src -e ip.dst -e icmp.type -e ip.ttl | head
tshark -r case-0119.pcap -Y "icmp.type==0" -T fields -e ip.src -e ip.ttl
tshark -r case-0119.pcap -Y "tcp.flags.syn==1 && tcp.flags.ack==0 && tcp.srcport==33333" -T fields \
  -e frame.time_utc -e eth.src -e ip.src -e ip.ttl -e ip.id -e tcp.srcport -e tcp.dstport -e tcp.window_size_value -e tcp.len -e tcp.options
tshark -r case-0119.pcap -Y "tcp.flags.syn==1 && tcp.flags.ack==1" -T fields -e ip.src -e ipv6.src -e tcp.srcport
tshark -r case-0119.pcap -Y "tcp.flags.reset==1 && tcp.flags.ack==1" -T fields -e ip.src -e tcp.srcport
tshark -r case-0119.pcap -Y "ipv6" -T fields -e ipv6.src -e ipv6.dst -e ipv6.nxt -e ipv6.hlim -e tcp.dstport -e tcp.flags.str
```

Interpret: 20 echo requests to 172.16.50.1–.20, two replies (gateway and WEB1) = **ping sweep**. Then SYNs from
one fixed source port 33333 with window 1024, no TCP options and incrementing IP IDs — not a normal OS stack but a
packet-crafting **SYN scan**. Answers: SYN/ACK = open (22, 80), RST/ACK = closed (443), silence = filtered. The
attacker's TTL 49 suggests an initial 64 after 15 hops. The Ethernet source of every attacker frame is the gateway
MAC — the sensor is on the victim's segment, so off-segment addresses always arrive behind the router. Finally the
**IPv6 scan** finds 3306 (MySQL) open — a port that was filtered over IPv4.

**Task 3 — Initial access (4.7.f, 4.8.i).**

```bash
tshark -r case-0119.pcap -Y http.request -T fields -e frame.number -e frame.time_utc -e ip.src -e tcp.srcport \
  -e ip.dst -e tcp.dstport -e http.request.method -e http.host -e http.request.uri -e http.user_agent
tshark -r case-0119.pcap -Y mime_multipart -T fields -e mime_multipart.header.content-disposition \
  -e mime_multipart.header.content-type
tshark -r case-0119.pcap -q -z follow,tcp,ascii,203.0.113.66:41001,172.16.50.10:80 | head -30
```

A `POST /profile/upload.php` with a multipart part named `avatar`, **filename `note.php`** and **Content-Type
`image/png`** — the content is PHP. The response announces `/uploads/note.php`. Two GETs follow with `?c=id` and
`?c=uname%20-a` from `curl/8.5.0`, and the responses contain command output (`uid=33(www-data)`): command
execution as the web server user. Client ports 41001–41003 are the attacker's ephemeral ports; server port 80.

**Task 4 — Tooling and name resolution (4.8.g, 4.8.j).**

```bash
tshark -r case-0119.pcap -Y "arp || dns" -T fields -e frame.time_utc -e arp.opcode -e arp.src.proto_ipv4 \
  -e arp.src.hw_mac -e dns.qry.name -e dns.flags.response -e dns.a
tshark -r case-0119.pcap -Y "tcp.port==8080" -T fields -e frame.number -e ip.src -e tcp.srcport -e ip.dst \
  -e tcp.dstport -e tcp.seq -e tcp.len -e _ws.expert.message
```

WEB1 ARPs for its gateway (normal) and resolves `stage.attacker-lab.example` → 198.51.100.66. The direction has
flipped: **WEB1 is now the client** (source port 45002 → destination 8080) and downloads `/t.tgz` with
`Wget/1.21.4`. Note the out-of-order and retransmitted segments.

**Task 5 — Exfiltration (4.7, 4.8.h, 4.8.i).**

```bash
tshark -r case-0119.pcap -Y "ftp" -T fields -e frame.number -e ftp.request.command -e ftp.request.arg \
  -e ftp.response.code -e ftp.passive.ip -e ftp.passive.port
tshark -r case-0119.pcap -Y "smtp.req" -T fields -e smtp.req.command -e smtp.req.parameter
tshark -r case-0119.pcap -Y "tls.handshake.type==1" -T fields -e ip.src -e ip.dst -e tls.handshake.extensions_server_name \
  -e tls.handshake.extensions_alpn_str
tshark -r case-0119.pcap -Y "tls.record.content_type==23" -T fields -e ip.src -e tls.record.length
```

FTP control on 21: `USER drop`, `PASS …`, `TYPE I`, `PASV` → `227 Entering Passive Mode (198,51,100,66,195,80)`
= port 195 × 256 + 80 = **50000**; `STOR customers.sql`. The data travels on a *separate* TCP connection
172.16.50.10:45011 → 198.51.100.66:50000. SMTP via the internal relay: envelope `MAIL FROM:<www-data@web1…>`,
`RCPT TO:<drop@attacker-lab.example>`, attachment `app.conf`. HTTPS to `paste.example.org` (SNI, ALPN h2): 1 280
bytes of application data out, 48 back — an upload you cannot read.

**Task 6 — Carve and verify every file (4.6).**

```bash
mkdir -p objs/http objs/ftp objs/imf
tshark -r case-0119.pcap -q --export-objects http,objs/http --export-objects ftp-data,objs/ftp --export-objects imf,objs/imf
ls -l objs/*; file objs/http/*
sha256sum objs/http/t.tgz objs/ftp/customers.sql
~/cbr-venv/bin/python carve_tcp_payload.py case-0119.pcap --client-port 45002 --http-body -o carved.tgz
~/cbr-venv/bin/python carve_tcp_payload.py case-0119.pcap --client-port 45011 --direction c2s -o carved.sql
python3 extract_eml_attachments.py objs/imf/cfg.eml -d attachments
```

`upload.php` in the HTTP objects is the **request body** of the POST (the multipart form with `note.php`
inside; `upload(1).php` is the server response); extract the PHP part from it and hash it as the web-shell IOC. Copy the carved files to SANDBOX1 and run
`tar -tzvf carved.tgz`, `head customers.sql`, `cat app.conf` there.

**Task 7 — Write the timeline.** One line per stage: UTC time, source IP:port → destination IP:port, protocol,
payload/action, evidence frame numbers, file hashes.

## 9. Verification

| Check | Expected |
|---|---|
| Frame count | `capinfos -c` → 206 |
| Sweep | 20 echo requests, 2 replies (172.16.50.1 and .10, TTL 64) |
| Open ports | IPv4: 22, 80 (443 closed). IPv6: 22, 80, **3306** |
| Web shell | POST frame 54 at 13:03:35; `filename="note.php"`, `Content-Type: image/png` |
| Hashes agree | `t.tgz` and `carved.tgz` both `1ea253a3…4526`; `customers.sql` and `carved.sql` both `55e164fc…9dc1` |
| Attachment | `app.conf`, 66 bytes, `558f4f78…8d31` |
| Timeline | Seven stages, 13:00:00 → 13:08:46, consistent five-tuples |

## 10. Expected Output

Produced while writing the lab:

```text
$ tshark ... -Y "icmp.type==0" -T fields -e ip.src -e ip.ttl
172.16.50.1     64
172.16.50.10    64

$ tshark ... SYN probe (first one)
Jan 19, 2027 13:00:55.205000000 UTC  02:ac:10:32:01:01  203.0.113.66  49  0xc350  33333  21  1024  0

$ tshark ... SYN/ACK sources            $ tshark ... RST/ACK sources
172.16.50.10        22                  172.16.50.10  443
172.16.50.10        80
   2001:db8:0:50::10   22
   2001:db8:0:50::10   80
   2001:db8:0:50::10   3306

$ tshark ... -Y http.request ...
54  13:03:35.294  203.0.113.66   41001  172.16.50.10   80    POST  www.corp.example.com            /profile/upload.php            Mozilla/5.0 (X11; Linux x86_64; rv:128.0) Gecko/20100101 Firefox/128.0
64  13:04:15.366  203.0.113.66   41002  172.16.50.10   80    GET   www.corp.example.com            /uploads/note.php?c=id         curl/8.5.0
74  13:04:30.438  203.0.113.66   41003  172.16.50.10   80    GET   www.corp.example.com            /uploads/note.php?c=uname%20-a curl/8.5.0
88  13:05:15.520  172.16.50.10   45002  198.51.100.66  8080  GET   stage.attacker-lab.example:8080 /t.tgz                         Wget/1.21.4
$ tshark ... -Y mime_multipart ...
form-data;name="avatar";filename="note.php"   image/png

$ tshark ... -Y "tcp.analysis.flags"
   92 198.51.100.66 → 172.16.50.10 TCP 1454 [TCP Previous segment not captured] 8080 → 45002 [PSH, ACK] Seq=2801 ...
   93 172.16.50.10 → 198.51.100.66 TCP 54 [TCP ACKed unseen segment] 45002 → 8080 [ACK] Seq=120 Ack=2801 ...
   94 198.51.100.66 → 172.16.50.10 TCP 1454 [TCP Spurious Retransmission] 8080 → 45002 [PSH, ACK] Seq=1401 ...
   96 198.51.100.66 → 172.16.50.10 TCP 1454 [TCP Spurious Retransmission] 8080 → 45002 [PSH, ACK] Seq=1401 ...

$ tshark ... -Y ftp ...   (abridged)
107  USER  drop
119  PASV
121              227  198.51.100.66  50000
123  STOR  customers.sql
150              226

$ tshark ... -Y "tls.handshake.type==1" ...
172.16.50.10    198.51.100.150  paste.example.org   h2,http/1.1

$ ls objs/http objs/ftp objs/imf
note.php%3fc=id  note.php%3fc=uname%20-a  t.tgz  upload(1).php  upload.php
customers.sql
cfg.eml
$ sha256sum objs/http/t.tgz objs/ftp/customers.sql
1ea253a3e3340b5028d6444a3c86280f5f1f16c5308717d9e45feefd88714526  objs/http/t.tgz
55e164fc2ce7627646fb3a5ab91fa7126140ac2c76aa075011892e6115449dc1  objs/ftp/customers.sql
$ carve_tcp_payload.py ... --client-port 45002 --http-body -o carved.tgz
4340 bytes  sha256=1ea253a3e3340b5028d6444a3c86280f5f1f16c5308717d9e45feefd88714526  magic=1f8b0800
$ carve_tcp_payload.py ... --client-port 45011 --direction c2s -o carved.sql
9293 bytes  sha256=55e164fc2ce7627646fb3a5ab91fa7126140ac2c76aa075011892e6115449dc1  magic=2d2d204c
$ python3 extract_eml_attachments.py objs/imf/cfg.eml -d attachments
From:        www-data@web1.corp.example.com
To:          drop@attacker-lab.example
Subject:     cfg
attachment  app.conf  66 bytes  sha256=558f4f78d5e1fb50e42412b92a88a78ec5be6d18b442cb6f16d11d1054898d31
```

## 11. Troubleshooting Scenarios

**Fault 1 — "The archive I carved is corrupt."**

- *Break it:* concatenate the server payloads in **frame order**:
  `tshark -r case-0119.pcap -Y "tcp.srcport==8080 && tcp.len>0" -T fields -e tcp.payload | python3 -c "import sys; d=bytes.fromhex(''.join(sys.stdin.read().split())); open('naive.tgz','wb').write(d.split(b'\r\n\r\n',1)[1])"`
- *Symptoms:* `naive.tgz` is 5 740 bytes (not 4 340); `gzip -t naive.tgz` → `invalid compressed data--crc error`.
- *Root cause:* two segments arrived out of order and one was retransmitted (twice); frame order ≠ byte order.
- *Fix:* reassemble by **sequence number** and keep each byte once — Export Objects, Follow TCP Stream, or
  `carve_tcp_payload.py` all do this. Always compare the size with `Content-Length`.

**Fault 2 — "Export Objects → FTP-DATA is empty."**

- *Break it:* `tshark -r case-0119.pcap -Y "tcp.port==50000" -w dataonly.pcap` and export from `dataonly.pcap`.
- *Symptoms:* 0 objects; the 7 data frames are dissected only as `data`.
- *Root cause:* Wireshark links an FTP data connection to its control channel (the `227`/`STOR`) to name and
  classify it. Without port 21 the data stream is anonymous bytes.
- *Fix:* keep the control connection in any extract (`tcp.port in {21, 50000}`); or carve the raw stream with
  `carve_tcp_payload.py --client-port 45011 --direction c2s`.

**Fault 3 — "The attacker only touched ports 22 and 80."**

- *Break it:* investigate with `ip.addr==203.0.113.66` only.
- *Symptoms:* 69 frames match; MySQL exposure is never seen. `ip.addr==203.0.113.66 || ipv6.addr==2001:db8:ffff:66::66`
  matches 80 frames.
- *Root cause:* `ip.*` fields are IPv4 only; the same actor also used IPv6.
- *Fix:* check `-z conv,ipv6` in every case; report "3306 reachable over IPv6, filtered over IPv4" as a separate
  finding (the edge filter is IPv4-only).

**Fault 4 — "My timeline is off by an hour."**

- *Break it:* run tshark with `-t ad` on a VM whose time zone is not UTC.
- *Root cause:* absolute local time display.
- *Fix:* use `-t ud` / `frame.time_utc` (GUI: *View → Time Display Format → UTC Date and Time of Day*) and state
  the time zone in the report.

## 12. Final Solution

| UTC | Stage | Five-tuple / protocol | Evidence |
|---|---|---|---|
| 13:00:00 | Ping sweep of 172.16.50.0/27 | 203.0.113.66 → .1–.20, ICMP echo | 20 requests; replies from .1 and .10 |
| 13:00:55 | IPv4 SYN scan | 203.0.113.66:33333 → 172.16.50.10:{21…8080}, TCP | Window 1024, no options; open 22/80, closed 443 |
| 13:01:35 | IPv6 SYN scan | [2001:db8:ffff:66::66]:33334 → [2001:db8:0:50::10]:{22,80,3306} | 3306 open via IPv6 only |
| 13:03:35 | Web-shell upload | 203.0.113.66:41001 → 172.16.50.10:80, HTTP POST | `note.php` declared as `image/png` |
| 13:04:15 | Command execution | 203.0.113.66:41002/41003 → :80, HTTP GET `?c=id`, `?c=uname -a` | Output as `www-data` |
| 13:05:15 | Tool download | 172.16.50.10:45002 → 198.51.100.66:8080, HTTP (Wget) | `t.tgz` SHA-256 `1ea253a3…4526` |
| 13:06:45 | Exfiltration FTP | 172.16.50.10:45010 → :21 control; :45011 → :50000 data | `customers.sql` SHA-256 `55e164fc…9dc1` |
| 13:07:46 | Exfiltration SMTP | 172.16.50.10:45020 → 10.0.100.25:25 | `app.conf` to drop@attacker-lab.example |
| 13:08:46 | Exfiltration HTTPS | 172.16.50.10:45031 → 198.51.100.150:443, TLS (SNI paste.example.org) | 1 280 B out; content unknown |

Answers to the shift lead: in through an unrestricted file upload; ran commands as `www-data`; brought in `t.tgz`;
took out the customer table (FTP), the application config with database credentials (SMTP via our own relay) and an
unknown 1.3 KB (HTTPS); MySQL is reachable over IPv6. Recommended actions: isolate WEB1, rotate the database
credential, block 203.0.113.66/198.51.100.66/198.51.100.150, add IPv6 rules at the edge, restrict the relay so the
DMZ cannot mail external domains, validate uploads by content.

## 13. Lessons Learned

- Direction changes during an intrusion: the victim becomes a client when it downloads tools and exfiltrates.
- Crafted packets have tells: fixed source port, odd window, no options, sequential IP IDs.
- Every protocol you allow is an exfiltration channel — FTP, SMTP through your own relay, HTTPS to a paste site.
- File names and `Content-Type` lie; carve, hash and identify by content.
- Filters and time zones cause more missed evidence than attackers do: include IPv6 and use UTC.

## 14. Cleanup and Reset

```bash
rm -rf ~/lab0404          # PCAP, exported objects, carved files, attachments
```

On SANDBOX1 delete the copied files and revert to its clean snapshot. Keep `~/cbr-venv` for Labs 04-05 to 04-09.
