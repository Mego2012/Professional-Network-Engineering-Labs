# Lab 04-01 — Protocol Headers on the Wire and File Extraction from TCP Streams

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-01-protocol-headers-and-file-extraction` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 1 Fundamentals — read every header that matters and pull files out of a capture |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (2 VMs on an internal network); GNS3 optional |
| Requirements | Ubuntu Desktop 24.04 with Wireshark/tshark 4.x and Python 3 + scapy (all free); Ubuntu Server 24.04 for the optional live task |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.6, 4.7 (a–f), 4.8 (a–j) |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_baseline_pcap.py` (scapy 2.8.0), every `tshark` command in sections 8–10 (tshark 4.2.2), `carve_tcp_payload.py` and `extract_eml_attachments.py`; the quoted output is from those runs. The optional live capture against SRV1 was not run (representative). |

> **Safety:** the capture is synthetic and benign. Every address is RFC 1918, RFC 5737 or 2001:db8::/32, the
> "credentials" are the lab placeholder `CHANGE_ME_LAB_ONLY`, and the files inside are plain text written by the
> script. Analyse captures from real networks only when you are authorised to — packet data contains personal data.

## 1. Objective

- Generate a reproducible PCAP and read the analyst-relevant fields of **Ethernet, ARP, IPv4, IPv6, ICMP/ICMPv6,
  TCP, UDP, DNS, SMTP, POP3, IMAP, HTTP/1.1, HTTP/2 and TLS (HTTPS)** headers (4.8.a–j).
- For each conversation, state the **source and destination address, source and destination port, protocol and
  payload** (4.7.a–f), and say which side is the client.
- **Extract files from TCP streams** with Wireshark/tshark *Export Objects*, by **manual TCP reassembly**, and by
  **decoding a MIME attachment**, and prove the three copies are identical with SHA-256 (4.6).
- Recognise when a capture cannot give you the file (snap length, reassembly disabled, encryption).

## 2. Scenario

You have just joined the SOC of *Corp Example*. Before you are trusted with real incidents, the team lead hands you
a "known-good" capture from a user VLAN and asks for a one-page protocol report: who talked to whom, over what, and
what was transferred. Two files crossed the wire — a ZIP from a web server and an invoice attached to an email — and
the lead wants both carved out with hashes so they can be compared with the copies the user still has.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ANALYST1 | Analyst workstation, PCAP generator, Wireshark | Ubuntu Desktop 24.04 LTS, 2 vCPU / 4 GB, `wireshark`, `tshark`, `python3-venv`, scapy (pip) | 1 |
| SRV1 | Optional live-capture file server | Ubuntu Server 24.04 LTS, 1 vCPU / 1 GB | 1 |
| LAB-NET | Isolated segment | Hypervisor internal network `labnet` | 1 |

All software is free. No Internet access is needed after the packages are installed.

## 4. Topology

The lab network is only used for the optional live capture. The synthetic PCAP *describes* a larger network,
shown on the right.

```mermaid
flowchart LR
    subgraph LAB["Lab network 10.0.10.0/24 (labnet)"]
        A1["ANALYST1<br/>10.0.10.21<br/>Wireshark / tshark / scapy"] --- SW["LAB-NET"]
        SW --- S1["SRV1<br/>10.0.10.80<br/>http.server :8000"]
    end
    subgraph PCAP["Network described by baseline.pcap"]
        PC1["PC1 10.0.10.21<br/>2001:db8:0:10::21<br/>02:00:00:00:10:21"] --- GW["GW 10.0.10.1<br/>2001:db8:0:10::1"]
        GW --- DNS["DNS 10.0.100.53"]
        GW --- MAIL["MAIL 10.0.100.25<br/>SMTP/POP3/IMAP"]
        GW --- NET["Simulated Internet<br/>198.51.100.80 www / .82 h2c<br/>203.0.113.10 portal (TLS)"]
    end
```

## 5. IP Addressing Table

| Host | Interface | IPv4 | IPv6 | MAC | Description |
|---|---|---|---|---|---|
| ANALYST1 / PC1 | eth0 | 10.0.10.21/24 | 2001:db8:0:10::21/64 | 02:00:00:00:10:21 | Client in the capture; the analyst VM in the live task |
| GW | inside | 10.0.10.1/24 | 2001:db8:0:10::1/64 | 02:00:00:00:10:01 | Default gateway (capture only) |
| DNS | — | 10.0.100.53 | — | — | Internal resolver (capture only) |
| MAIL | — | 10.0.100.25 | — | — | mail.corp.example.com (capture only) |
| WWW | — | 198.51.100.80 | 2001:db8:5100::80 | — | www.example.com (capture only) |
| H2C | — | 198.51.100.82 | — | — | h2c.example.com, cleartext HTTP/2 (capture only) |
| PORTAL | — | 203.0.113.10 | — | — | portal.example.com, TLS (capture only) |
| SRV1 | eth0 | 10.0.10.80/24 | — | hypervisor-assigned | Live-capture file server |

## 6. VLAN Table

Not applicable — one flat isolated segment. 802.1Q tags in captures are covered in Lab 04-06.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_baseline_pcap.py](scripts/gen_baseline_pcap.py) | Builds `baseline.pcap` (122 frames) with scapy; deterministic timestamps from 2027-01-01 00:00 UTC |
| [scripts/carve_tcp_payload.py](scripts/carve_tcp_payload.py) | Lists TCP conversations, reassembles one direction by sequence number and carves the HTTP body |
| [scripts/extract_eml_attachments.py](scripts/extract_eml_attachments.py) | Prints the key mail headers of an `.eml` and decodes its MIME attachments with hashes |

## 8. Implementation Steps

**Task 1 — Prepare the workstation.**

```bash
sudo apt install -y wireshark tshark python3-venv     # answer "No" to non-root capture unless you need it
python3 -m venv ~/cbr-venv && ~/cbr-venv/bin/pip install scapy
mkdir -p ~/lab0401 && cd ~/lab0401
~/cbr-venv/bin/python gen_baseline_pcap.py -o baseline.pcap
capinfos -c -u -a -e baseline.pcap
```

Nothing is transmitted: scapy writes the frames straight to a file.

**Task 2 — Get the big picture first.** Before you open any packet, ask the capture what it contains.

```bash
tshark -r baseline.pcap -q -z io,phs          # protocol hierarchy
tshark -r baseline.pcap -q -z conv,tcp        # TCP conversations (five-tuples, bytes each way)
tshark -r baseline.pcap -q -z endpoints,ip
```

In Wireshark: *Statistics → Protocol Hierarchy* and *Statistics → Conversations*. Write a table: conversation,
client IP:port, server IP:port, transport, application protocol, bytes each way (4.7.a–e).

**Task 3 — Layer 2: Ethernet and ARP (4.8.a, 4.8.j).**

```bash
tshark -r baseline.pcap -Y arp -T fields -e frame.number -e eth.src -e eth.dst -e arp.opcode \
  -e arp.src.hw_mac -e arp.src.proto_ipv4 -e arp.dst.proto_ipv4
```

Check: the request goes to the broadcast MAC, opcode 1; the reply is unicast, opcode 2. The Ethernet source MAC and
the ARP *sender MAC* agree — in an ARP-spoofing capture (Lab 04-07) they often do not, or one IP suddenly maps to a
second MAC. Note the EtherType values: 0x0806 ARP, 0x0800 IPv4, 0x86dd IPv6.

**Task 4 — IPv4, ICMP, IPv6 and ICMPv6 (4.8.b, 4.8.c, 4.8.f).**

```bash
tshark -r baseline.pcap -Y icmp -T fields -e frame.number -e ip.src -e ip.dst -e icmp.type -e icmp.code \
  -e icmp.ident -e icmp.seq -e ip.ttl
tshark -r baseline.pcap -Y ipv6 -T fields -e frame.number -e eth.dst -e ipv6.src -e ipv6.dst -e ipv6.nxt \
  -e ipv6.hlim -e icmpv6.type
tshark -r baseline.pcap -Y "frame.number==16" -V | sed -n '/^Internet Protocol/,/^Transmission/p'
```

Read: version, header length, total length, identification, flags (DF/MF), fragment offset, **TTL**, protocol,
checksum, source and destination. Compare the echo request TTL (64, a Linux client) with the reply TTL (255,
a network device) — TTL is a rough OS/hop-count fingerprint. For IPv6 there is no checksum and no in-path
fragmentation; *Next Header* 58 means ICMPv6, and neighbour discovery (types 135/136) replaces ARP using the
solicited-node multicast address `ff02::1:ff00:1` and MAC `33:33:ff:00:00:01`. ND messages must carry hop limit
255; anything else was forwarded by a router and is a red flag.

**Task 5 — TCP and UDP (4.8.d, 4.8.e).**

```bash
tshark -r baseline.pcap -Y "tcp.flags.syn==1" -T fields -e frame.number -e ip.src -e tcp.srcport -e ip.dst \
  -e tcp.dstport -e tcp.flags.str -e ip.ttl -e tcp.window_size_value -e tcp.options.mss_val
tshark -r baseline.pcap -Y udp -T fields -e frame.number -e ip.src -e udp.srcport -e ip.dst -e udp.dstport \
  -e udp.length
```

The host sending the **SYN** is the client; its source port is ephemeral (49152–65535), the destination port is
the service. Follow one stream (*right-click → Follow → TCP Stream*) and watch relative sequence and
acknowledgment numbers grow by the payload length; the FIN/ACK exchange closes it. UDP has only ports, length and
checksum — no handshake, so the first packet already carries data.

**Task 6 — DNS (4.8.g).**

```bash
tshark -r baseline.pcap -Y dns -T fields -e frame.number -e udp.srcport -e udp.dstport -e dns.id \
  -e dns.flags.response -e dns.qry.name -e dns.qry.type -e dns.a -e dns.aaaa -e dns.resp.ttl
```

Match query and answer by **transaction ID**, check the QR flag, the query type (1 = A, 28 = AAAA), the answer and
its TTL. The client asked for both A and AAAA — normal for a dual-stack host.

**Task 7 — Web: HTTP/1.1, HTTP/2 and HTTPS (4.8.i).**

```bash
tshark -r baseline.pcap -Y "http.request || http.response" -T fields -e frame.number -e ip.src -e tcp.srcport \
  -e http.request.method -e http.host -e http.request.uri -e http.user_agent -e http.response.code \
  -e http.content_type -e http.content_length
tshark -r baseline.pcap -Y "http2.type==1" -T fields -e frame.number -e http2.header.name -e http2.header.value
tshark -r baseline.pcap -Y "tls.handshake.type==1" -V | grep -E "Server Name:|ALPN Next Protocol|Supported Version:"
```

HTTP/1.1 is text: method, URI, `Host`, `User-Agent`, status code, `Content-Type`, `Content-Length`. HTTP/2 is
binary framing (SETTINGS, HEADERS, DATA) with HPACK-compressed pseudo-headers `:method`, `:path`, `:authority`,
`:status`; this capture uses cleartext **h2c** so you can read it. Over **HTTPS** you see only the TLS handshake:
the **SNI** (`portal.example.com`), the offered **ALPN** values (`h2`, `http/1.1` — HTTP/2 will run inside TLS),
supported versions, and afterwards opaque *Application Data* records. URI, headers and bodies are invisible without
the session keys.

**Task 8 — Mail: SMTP, POP3 and IMAP (4.8.h).**

```bash
tshark -r baseline.pcap -Y "smtp.req.command || imf" -T fields -e frame.number -e smtp.req.command \
  -e smtp.req.parameter -e imf.from -e imf.subject
tshark -r baseline.pcap -Y "pop.request || imap.request" -T fields -e frame.number -e pop.request.command \
  -e pop.request.parameter -e imap.request
```

SMTP (TCP 25) shows the **envelope** (`MAIL FROM`, `RCPT TO`) separately from the **message headers** (`From:`,
`Subject:`) — they can differ, which is the basis of spoofing. POP3 (110) and IMAP (143) without STARTTLS expose the
login in cleartext; in the capture it is the placeholder, in real life it would be a password.

**Task 9 — Extract the ZIP three ways (4.6).**

```bash
# (a) Export Objects — GUI: File > Export Objects > HTTP
mkdir -p objs/http objs/imf
tshark -r baseline.pcap -q --export-objects http,objs/http --export-objects imf,objs/imf
sha256sum objs/http/q3-summary.zip && file objs/http/q3-summary.zip
# (b) manual reassembly of the server->client byte stream, headers stripped using Content-Length
~/cbr-venv/bin/python carve_tcp_payload.py baseline.pcap --list
~/cbr-venv/bin/python carve_tcp_payload.py baseline.pcap --client-port 49812 --direction s2c --http-body -o carved.zip
# (c) GUI alternative: Follow TCP Stream > "Show data as: Raw" > select the server side > Save as,
#     then delete everything up to and including the blank line after the HTTP headers in a hex editor
unzip -l carved.zip
```

The response body starts with the ZIP magic bytes `50 4b 03 04` ("PK\x03\x04"). Trust magic bytes, not the
file name or `Content-Type`.

**Task 10 — Extract the email attachment (4.6).**

```bash
python3 extract_eml_attachments.py "objs/imf/Invoice 4471.eml" -d attachments
```

The attachment travelled base64-encoded inside the SMTP `DATA` phase; Export Objects → IMF saves the whole
message, and the script decodes the MIME part. Hash the result.

**Task 11 (optional) — Live capture.** On SRV1: `mkdir -p ~/pub && cd ~/pub && head -c 20000 /dev/urandom > sample.bin
&& sha256sum sample.bin && python3 -m http.server 8000`. On ANALYST1 start
`sudo tshark -i eth0 -f "host 10.0.10.80 and tcp port 8000" -w live.pcap`, run `curl -O http://10.0.10.80:8000/sample.bin`,
stop the capture and repeat Task 9 on `live.pcap`. Wireshark finds HTTP on port 8000 by heuristics; if a tool does
not, use *Decode As* (`tshark -d tcp.port==8000,http`).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Capture complete | `capinfos -c baseline.pcap` → 122 packets | Generator ran fully |
| Six TCP conversations | `tshark -r baseline.pcap -q -z conv,tcp` | 4.7 five-tuples identified |
| Hashes agree | `sha256sum objs/http/q3-summary.zip carved.zip` | Export Objects and manual reassembly carved the same bytes (4.6) |
| ZIP intact | `unzip -t carved.zip` → `No errors detected` | Payload complete, not truncated |
| Attachment decoded | `extract_eml_attachments.py` prints `invoice-4471.txt 318 bytes` | MIME/base64 extraction works |
| Report done | Your protocol report lists every header in 4.8.a–j with one analyst-relevant field each | Objective met |

## 10. Expected Output

Output produced while writing the lab (tshark 4.2.2; hashes depend on the zlib version, but the two methods must
always agree with each other):

```text
$ tshark -r baseline.pcap -q -z io,phs   (abridged)
eth                                      frames:122
  arp                                    frames:2
  ip                                     frames:116
    icmp                                 frames:2
    udp                                  frames:4
      dns                                frames:4
    tcp                                  frames:110
      http                               frames:2
      http2                              frames:2
      tls                                frames:2
      smtp                               frames:13
        imf                              frames:1
      pop                                frames:9
      imap                               frames:7
  ipv6                                   frames:4
    icmpv6                               frames:4

$ tshark -r baseline.pcap -q -z conv,tcp   (columns trimmed)
10.0.10.21:49820  <-> 10.0.100.25:25     32 frames  3017 bytes
10.0.10.21:49822  <-> 10.0.100.25:110    24 frames  1433 bytes
10.0.10.21:49824  <-> 10.0.100.25:143    20 frames  1329 bytes
10.0.10.21:49812  <-> 198.51.100.80:80   14 frames  5106 bytes
10.0.10.21:49814  <-> 198.51.100.82:80   10 frames   691 bytes
10.0.10.21:49816  <-> 203.0.113.10:443   10 frames   779 bytes

$ tshark ... -Y arp -T fields ...
1   02:00:00:00:10:21   ff:ff:ff:ff:ff:ff   1   02:00:00:00:10:21   10.0.10.21   10.0.10.1
2   02:00:00:00:10:01   02:00:00:00:10:21   2   02:00:00:00:10:01   10.0.10.1    10.0.10.21

$ tshark ... -Y ipv6 -T fields ...
5   33:33:ff:00:00:01   2001:db8:0:10::21   ff02::1:ff00:1      58   255   135
6   02:00:00:00:10:21   2001:db8:0:10::1    2001:db8:0:10::21   58   255   136
7   02:00:00:00:10:01   2001:db8:0:10::21   2001:db8:0:10::1    58   64    128
8   02:00:00:00:10:21   2001:db8:0:10::1    2001:db8:0:10::21   58   64    129

$ tshark ... -Y "tcp.flags.syn==1" -T fields ...   (first two rows)
13   10.0.10.21      49812   198.51.100.80   80      ··········S·   64   64240   1460
14   198.51.100.80   80      10.0.10.21      49812   ·······A··S·   52   65160   1460

$ tshark ... -Y dns -T fields ...
9    53065   53      0x3a11   False   www.example.com   1
10   53      53065   0x3a11   True    www.example.com   1    198.51.100.80          300
11   53066   53      0x3a12   False   www.example.com   28
12   53      53066   0x3a12   True    www.example.com   28   2001:db8:5100::80      300

$ tshark ... -Y "http.request || http.response" -T fields ...
16   10.0.10.21      49812   GET   www.example.com   /files/q3-summary.zip   Mozilla/5.0 (X11; Linux x86_64) LabBrowser/1.0
22   198.51.100.80   80                                                                    200   application/zip   4045

$ tshark ... -Y "http2.type==1" ...
30   :method,:scheme,:path,:authority   GET,http,/,h2c.example.com
32   :status                            200

$ tshark ... -Y "tls.handshake.type==1" -V | grep ...
                    Server Name: portal.example.com
                    ALPN Next Protocol: h2
                    ALPN Next Protocol: http/1.1
                Supported Version: TLS 1.3 (0x0304)
                Supported Version: TLS 1.2 (0x0303)

$ tshark -r baseline.pcap -Y "pop.request || imap.request"
   88   10.0.10.21 → 10.0.100.25  POP 79 C: PASS CHANGE_ME_LAB_ONLY
  108   10.0.10.21 → 10.0.100.25  IMAP 87 Request: a1 LOGIN ana CHANGE_ME_LAB_ONLY

$ sha256sum objs/http/q3-summary.zip ; carve_tcp_payload.py ... --client-port 49812 --http-body -o carved.zip
8fe85ecd493ca9136c6c54d78fec5d631c9ae2b22eae2cd01a04fa37adb6a683  objs/http/q3-summary.zip
4045 bytes  sha256=8fe85ecd493ca9136c6c54d78fec5d631c9ae2b22eae2cd01a04fa37adb6a683  magic=504b0304

$ python3 extract_eml_attachments.py "objs/imf/Invoice 4471.eml" -d attachments
From:        Payroll <payroll@corp.example.com>
To:          Ana <ana@corp.example.com>
Subject:     Invoice 4471
Date:        Fri, 01 Jan 2027 00:00:05 +0000
Message-ID:  <4471.lab@corp.example.com>
attachment  invoice-4471.txt  318 bytes  sha256=f619892b006bfe16a08971a12e2ccf42a0f9b8e078f5fd2fdcd01e463d96bed7
```

Export Objects → HTTP also lists two small objects from the h2c stream (`%2f` and `objectNN`): Wireshark treats
HTTP/2 DATA as an object too.

## 11. Troubleshooting Scenarios

**Fault 1 — "Export Objects shows the file but it will not open."**

- *Break it:* `mkdir o3 && tshark -r baseline.pcap -o tcp.desegment_tcp_streams:FALSE -q --export-objects http,o3`
  (GUI: *Preferences → Protocols → TCP → Allow subdissector to reassemble TCP streams* unticked).
- *Symptoms:* the response row reads `TCP 1454 HTTP/1.1 200 OK [TCP segment of a reassembled PDU]`; the exported
  `q3-summary.zip` is 1 253 bytes instead of 4 045 and `unzip` says *cannot find zipfile directory*.
- *Diagnose:* compare the exported size with `http.content_length`; check the TCP reassembly preference.
- *Root cause:* without reassembly the HTTP dissector sees only the first segment of the body.
- *Fix:* re-enable reassembly (it is on by default) and export again; the hash matches the carved copy.

**Fault 2 — "The capture has the conversation but no object at all."**

- *Break it:* `editcap -s 128 baseline.pcap snap.pcap` (simulates a sensor that stored only the first 128 bytes of
  each frame, a common setting on busy taps).
- *Symptoms:* the HTTP list in Export Objects has no `q3-summary.zip`; frames are marked
  `[Packet size limited during capture]`; `carve_tcp_payload.py` prints `warning: gap of 1326 bytes before seq …`.
- *Diagnose:* `capinfos -l snap.pcap` → `Packet size limit: inferred: 128 bytes`.
- *Root cause:* the payload was never stored. No tool can recover it from this file.
- *Fix:* recapture with full snap length (`tcpdump -s 0`, `tshark -s 0`, sensor PCAP settings). Record the gap in
  the case notes — "not captured" is not "not present".

**Fault 3 — "My hash does not match the one in the ticket."**

- *Break it:* save the server side of *Follow TCP Stream* as Raw **without** removing the HTTP response header.
- *Symptoms:* `file` reports `data`, the SHA-256 differs, the size is 4 045 + header length.
- *Root cause:* the hash covers the HTTP header bytes too.
- *Fix:* carve from the first byte after `\r\n\r\n`, stop after `Content-Length` bytes (what `--http-body` does);
  for chunked or compressed responses prefer Export Objects, which de-chunks and decompresses.

**Fault 4 — "I cannot find the URL of the portal session."** Not a fault in the capture: the session is TLS.
Only SNI, certificates (TLS 1.2) and sizes/timing are visible. Decryption needs a key log
(`SSLKEYLOGFILE`) from the client or a decrypting proxy — note it as a visibility limit.

## 12. Final Solution

The completed protocol report contains: the six TCP conversations plus ARP, ICMP, ICMPv6 and DNS exchanges with
their five-tuples and roles; one analyst-relevant field per header (EtherType and MACs, ARP opcode/sender pair,
IPv4 TTL/flags/protocol, IPv6 next header/hop limit, TCP flags/ports/sequence, UDP ports/length, ICMP type/code,
DNS ID/QR/type/answer, SMTP envelope vs headers, POP3/IMAP cleartext login, HTTP method/URI/Host/status,
HTTP/2 pseudo-headers, TLS SNI/ALPN); and the carved files `q3-summary.zip` (4 045 bytes) and `invoice-4471.txt`
(318 bytes) with SHA-256 values that agree across methods.

## 13. Lessons Learned

- Start every PCAP with protocol hierarchy and conversations; then drill into packets.
- The SYN sender is the client. Ephemeral source port + well-known destination port is the normal shape.
- A file in a capture is only as good as the capture: full snap length and TCP reassembly are prerequisites.
- Always hash what you carve and identify it by magic bytes; names and MIME types are attacker-controlled.
- Encryption hides payloads, not metadata: SNI, ALPN, sizes and timing still tell a story.

## 14. Cleanup and Reset

```bash
rm -rf ~/lab0401            # PCAPs, exported objects, carved files, attachments
rm -rf ~/cbr-venv           # only if no later lab needs scapy (Labs 04-04 to 04-09 reuse it)
```

On SRV1 stop `http.server` (Ctrl+C) and delete `~/pub`. Revert both VMs to their clean snapshots if you took
them, or delete the `labnet` internal network if no other lab uses it.
