# Module 04 — Network Intrusion Analysis

**Scope:** Exam — Cisco CCNA Cybersecurity 200-201 v1.2 (formerly CyberOps Associate CBROPS), domain 4.0 Network
Intrusion Analysis (objectives 4.1–4.10). Cisco lists the domain at 20 % of the exam; confirm the current blueprint
on the official Cisco exam page.

A SOC analyst spends most of the day answering three questions about network evidence: *which technology produced
this event, is it real, and what exactly happened on the wire?* This module teaches the data sources (IDS/IPS,
firewalls, application control, proxies, antivirus, NetFlow), the verdict vocabulary (true/false positive/negative,
benign), how sensors are placed (inline vs tap/SPAN) and what each kind of data can and cannot prove, and then goes
down to the packet: protocol headers field by field, the five-tuple and payload of an intrusion, file extraction from
TCP streams, alert artefacts and the regular expressions used to search all of it.

The beginner view of the same subjects (what an IDS is, what a firewall does) is in the CCST Cybersecurity track
([module 02](../../ccst-cybersecurity/02-network-security-concepts/README.md)). Here we work at analyst depth: real
field names, real tool commands and real triage decisions.

> **Lab safety and ethics.** Every capture in the labs is generated synthetically by scripts in the lab folders, uses
> RFC 1918 / RFC 5737 / 2001:db8::/32 addresses and carries only harmless text or the industry-standard EICAR test
> string. "Attack" traffic is produced only between your own lab VMs or written straight to a file. Capturing or
> probing networks you do not own or are not authorised to test is illegal in most countries.

## Learning Objectives

After this module you can:

- Map a given event to the technology that produced it — **IDS/IPS, firewall, network application control, proxy,
  antivirus, NetFlow** — and say what that source can and cannot see (4.1).
- Classify an alert as **true positive, false positive, true negative, false negative or benign** and state whether
  it has **impact** (4.2).
- Compare **packet filtering, stateful inspection and deep packet inspection** (4.3), **inline interrogation vs
  taps/SPAN** (4.4), and **full packet capture vs NetFlow transaction data** (4.5).
- **Extract files from TCP streams** in a PCAP with Wireshark/tshark and verify them by hash (4.6).
- Identify the **source/destination address, source/destination port, protocol and payload** of an intrusion in a
  PCAP (4.7).
- Interpret the intrusion-relevant fields of **Ethernet, IPv4, IPv6, TCP, UDP, ICMP, DNS, SMTP/POP3/IMAP,
  HTTP/HTTPS/HTTP2 and ARP** headers (4.8).
- Interpret the **artefact elements** of an alert — IPs, client/server ports, process (file or registry), system API
  calls, hashes and URIs/URLs (4.9).
- Read and write **basic regular expressions** for log and packet searches (4.10).

## Exam Mapping

| Objective (200-201 v1.2) | Keywords | Key Concepts | Labs |
|---|---|---|---|
| 4.1 Map the provided events to source technologies | IDS/IPS, firewall, network application control, proxy logs, antivirus, transaction data (NetFlow) | §1 | 04-02, 04-03, 04-05, 04-06, 04-08, 04-09 |
| 4.2 Compare impact and no impact | False positive, false negative, true positive, true negative, benign | §2 | 04-02, 04-05, 04-08, 04-09 |
| 4.3 DPI vs packet filtering vs stateful firewall | Stateless ACL, connection table, application-layer inspection | §3 | 04-03, 04-06, 04-09 |
| 4.4 Inline traffic interrogation vs taps/traffic monitoring | Inline IPS, fail-open/closed, network TAP, SPAN | §4 | 04-03, 04-06, 04-09 |
| 4.5 Tap/monitoring data vs transactional data (NetFlow) | Full packet capture, flow records, retention, fidelity | §5 | 04-03, 04-06, 04-09 |
| 4.6 Extract files from a TCP stream (PCAP + Wireshark) | Export Objects, Follow TCP Stream, reassembly, hashing | §6 | 04-01, 04-04, 04-08 |
| 4.7 Key elements of an intrusion from a PCAP | Source/destination address, source/destination port, protocols, payloads | §7 | 04-01, 04-04, 04-07, 04-08 |
| 4.8 Protocol header fields for intrusion analysis | Ethernet, IPv4, IPv6, TCP, UDP, ICMP, DNS, SMTP/POP3/IMAP, HTTP/HTTPS/HTTP2, ARP | §8 | 04-01, 04-04, 04-06, 04-07 |
| 4.9 Artefact elements of an event | IP address, client/server port, process (file or registry), system (API calls), hashes, URI/URL | §9 | 04-02, 04-05, 04-08 |
| 4.10 Basic regular expressions | Literals, classes, anchors, quantifiers, groups, alternation | §10 | 04-02, 04-05, 04-07, 04-08, 04-09 |

## Key Concepts

### 1. Event sources and what they can see (4.1)

Every alert is a claim made by a sensor with a particular point of view. Knowing *which* sensor produced an event
tells you what evidence it had, how much it can be trusted and what to pivot to next.

```mermaid
flowchart LR
    U["User PC<br/>AV / EDR agent"] --> SW["Access switch<br/>SPAN / TAP → IDS"]
    SW --> PX["Forward proxy<br/>proxy logs"]
    PX --> FW["Firewall / NGFW<br/>allow/deny logs<br/>app control (App-ID / AVC)<br/>inline IPS"]
    FW --> R["Edge router<br/>NetFlow / IPFIX export"]
    R --> NET(("Internet"))
    SW -.copy.-> IDS["IDS sensor<br/>(Suricata / Snort / Zeek)"]
    R -.flows.-> COL["Flow collector"]
    IDS & FW & PX & U & COL --> SIEM["SIEM"]
```

| Source | Sees | Typical event fields | Recognise it by | Blind to |
|---|---|---|---|---|
| **IDS / IPS** (Snort, Suricata, Firepower) | Packets and reassembled streams, matched against signatures, protocol anomalies, reputation | Signature ID (SID) and revision, message, classification, priority/severity, five-tuple, action (alert / drop) | `[1:2100498:7]`, `"signature_id"`, "ET POLICY …", `alert`/`drop` | Encrypted payloads (unless decrypted), traffic not passing the sensor, attacks with no signature |
| **Firewall** (ACL, stateful, NGFW) | Connection attempts against the rule base | Rule/ACL name, action (permit/deny/drop), interface or zone, five-tuple, NAT translation, bytes, duration | ASA `%ASA-4-106023 Deny tcp src outside:… by access-group`, `%ASA-6-302013 Built …`, nftables/iptables `IN= OUT= SRC= DST= … DPT=` | Payload content (classic firewalls), anything allowed by a broad rule |
| **Network application control** (NBAR2/AVC, NGFW App-ID, Suricata `app_proto`) | Which *application* a flow really is, independent of port | Application name/ID, category, risk, user, policy action | `app=bittorrent`, `application: ssh` on port 443, "AVC", "App-ID" | Applications it cannot fingerprint (custom or fully encrypted) |
| **Proxy logs** (Squid, Cisco Secure Web Appliance, cloud SWG) | Every web request sent through it, with full URL (or the CONNECT host for HTTPS without decryption) | Time, client IP, user, method, URL, HTTP status, bytes, MIME type, category/reputation, action | Squid `TCP_MISS/200 … GET http://…`, `TCP_DENIED/403`, `CONNECT host:443` | Traffic that bypasses the proxy, URL path inside HTTPS without TLS inspection |
| **Antivirus / anti-malware** (ClamAV, endpoint AV, gateway AV) | Files and processes on a host or in transit | Detection name, file path, hash, action (quarantined/deleted/allowed), user, engine/signature version | `Win.Test.EICAR_HDB-1 FOUND`, "Threat quarantined", file path | Malware without a signature, fileless activity, network-only attacks |
| **Transaction data (NetFlow / IPFIX)** | Metadata of every flow through an exporter | Start/end time, five-tuple, protocol, packets, bytes, cumulative TCP flags, ToS, input/output interface, AS numbers | Columns like `Date first seen  Duration Proto Src IP Addr:Port … Packets Bytes Flows` | All payload; exact per-packet timing within the flow |

Network application control deserves a note: a port-based firewall rule "permit tcp any any eq 443" lets *any*
application through on 443. Application control classifies the flow by its behaviour and payload (TLS handshake
shape, SSH banner, BitTorrent handshake) and can say "this is SSH on 443" — which is often the alert.

### 2. Alert verdicts: impact and no impact (4.2)

Two questions decide the verdict: *did the detector fire?* and *was the condition it looks for really there?*

| | Condition really present (malicious activity) | Condition not present |
|---|---|---|
| **Alert raised** | **True positive (TP)** — correct detection; **impact**: an attack is happening, respond | **False positive (FP)** — wrong alarm; **no impact** on the asset, but it costs analyst time and breeds alert fatigue |
| **No alert** | **False negative (FN)** — missed attack; **impact** and the most dangerous outcome, because nobody responds | **True negative (TN)** — correctly quiet; **no impact** |

**Benign** is the fifth case analysts meet daily: the rule fired on exactly what it was written to find, the activity
really happened, but it is authorised or harmless — the vulnerability scanner the security team runs every Sunday, an
administrator using PsExec, a penetration test inside its window. It is *not* a false positive (the detection was
technically correct) and it has **no impact**. Some products call it "benign true positive" or "benign positive".
The right fix for benign alerts is context — suppress for the scanner's address or the change window — not deleting
the rule.

```mermaid
flowchart TD
    A["Alert / event"] --> B{"Did the matched activity<br/>really occur?"}
    B -- "No: wrong match, broken rule,<br/>bad parser" --> FP["False positive<br/>no impact · tune rule"]
    B -- Yes --> C{"Malicious or<br/>unauthorised?"}
    C -- No --> BN["Benign<br/>no impact · add context / suppress"]
    C -- Yes --> TP["True positive<br/>impact · escalate / contain"]
    D["No alert"] --> E{"Was there an attack?<br/>(hunting, other source)"}
    E -- Yes --> FN["False negative<br/>impact · new detection"]
    E -- No --> TN["True negative"]
```

Detection engineers measure rules with these counts: **precision** = TP / (TP + FP) (how much of what alerts is
real) and **recall / detection rate** = TP / (TP + FN) (how much of what is real alerts). Lab 04-09 computes both.

### 3. Packet filtering vs stateful inspection vs deep packet inspection (4.3)

| Property | Packet filtering (stateless ACL) | Stateful inspection | Deep packet inspection (DPI) / NGFW / IPS |
|---|---|---|---|
| Decision based on | Each packet alone: L3/L4 header fields (addresses, protocol, ports, TCP flags) | Header fields **plus** a connection (state) table: is this packet part of an established, allowed session? | Headers, state **and payload**: reassembled streams, application protocol, content signatures |
| Return traffic | Needs an explicit rule (or the `established` keyword, which only checks the ACK/RST bit) | Allowed automatically for sessions created from the trusted side | As stateful, plus per-application policy |
| Typical device | Router ACL, `nftables` without `ct state` | ASA, Cisco Secure Firewall in L4 mode, `nftables ct state established,related accept` | Firepower/Secure Firewall with Snort, Suricata IPS, NGFW with App-ID |
| Stops | Traffic to/from forbidden addresses/ports | Plus: spoofed "reply" packets (ACK scans), out-of-state packets | Plus: exploits inside allowed ports, malware downloads, applications on non-standard ports |
| Misses | Anything on an allowed port; crafted ACK packets pass `established` | Anything inside an allowed session | Encrypted content without decryption; evasions it does not normalise |
| Cost | Very low, line rate | Memory per connection; table exhaustion under SYN floods | Highest: CPU for reassembly and pattern matching; adds latency |

```mermaid
flowchart LR
    P["Packet"] --> L34["Check L3/L4 header<br/>(packet filter)"]
    L34 --> ST["Check state table<br/>(stateful)"]
    ST --> RE["Reassemble stream,<br/>identify app, inspect payload<br/>(DPI)"]
    RE --> ACT["Permit / deny / alert"]
```

### 4. Inline interrogation vs taps and traffic monitoring (4.4)

| | Inline (IPS mode, NGFW) | Passive: network TAP | Passive: SPAN / port mirror |
|---|---|---|---|
| Position | In the forwarding path; every packet passes through the sensor | Hardware splitter between two devices; sensor gets a copy | Switch copies chosen ports/VLANs to a monitor port |
| Can block | **Yes** — drop, reset, normalise | No (alert only; can trigger a firewall via API) | No |
| Effect of sensor failure | Traffic stops (**fail-closed**) or passes uninspected (**fail-open**, hardware bypass) | None — the TAP keeps passing traffic | None |
| Latency | Adds latency and jitter | None | None |
| Fidelity of the copy | Sees exactly what it forwards | Full copy incl. errored frames; full-duplex TAPs give two outputs (one per direction) | Best effort: switch drops mirror traffic when oversubscribed (2 × 1 Gb/s duplex into one 1 Gb/s port), may strip/keep VLAN tags, no physical-layer errors |
| False-positive cost | High — an FP blocks a legitimate user | Low — an FP is a ticket | Low |
| Typical use | Perimeter IPS, NGFW policies | Permanent high-value links (Internet edge, data centre) | Ad-hoc captures, many ports, low cost |

### 5. Full packet capture vs transactional data (NetFlow) (4.5)

| Characteristic | Data from taps / traffic monitoring (full PCAP) | Transactional data (NetFlow v5/v9, IPFIX) |
|---|---|---|
| Content | Every byte of every packet: headers **and payload** | One record per flow: five-tuple, start/end, packets, bytes, cumulative TCP flags, interfaces, ToS |
| Answers | *What* was said: URLs, commands, files, exploit strings | *Who* talked to *whom*, *when*, *how much* |
| Storage | Very large (1 Gb/s ≈ 10 TB/day at full load); retained hours to days | Tiny (typically far below 1 % of traffic volume); retained months |
| Coverage | Only where a sensor is placed | Every router/switch/firewall that exports flows |
| Encryption | Payload unreadable, metadata visible | Unaffected — never had payload |
| Privacy | Sensitive (content) | Less sensitive (metadata) |
| Timing | Per-packet microsecond timestamps | Flow start/end only; long flows split by the **active timeout** (Cisco default 30 min) and idle flows ended by the **inactive timeout** (default 15 s) |
| Best for | Proving an exploit, extracting files, writing signatures | Baselines, beaconing, data exfiltration volume, scans, lateral movement, long-term hunting |

The two are complementary: NetFlow tells you *which* 2-minute window on *which* host is interesting; the PCAP (if
it still exists) tells you what happened in it.

### 6. Extracting files from a TCP stream (4.6)

A file sent over TCP is split across many segments. To recover it you need the **whole stream, in order, once**,
and then the application framing removed.

| Method | How | When to use |
|---|---|---|
| Export Objects | Wireshark *File → Export Objects → HTTP / IMF / SMB / TFTP / DICOM / FTP-DATA*; `tshark --export-objects http,dir` | Supported protocol; handles chunked encoding and gzip |
| Follow TCP Stream → Raw → Save | Save one direction, then strip application headers by hand (hex editor) | Unsupported or custom protocols, FTP data channels, raw sockets |
| Script reassembly | Order segments by sequence number, keep the first copy of each byte, cut at `Content-Length` | Teaching, automation, broken captures |
| MIME decode | Export the email (IMF), decode base64/quoted-printable parts | Email attachments over SMTP/POP3/IMAP |

Requirements and pitfalls: full **snap length** (truncated frames lose payload), TCP **reassembly enabled** in
Wireshark, both directions captured, no missing segments (`[TCP Previous segment not captured]`), and no encryption
(HTTPS needs a key log or a decrypting proxy). Always **hash** the result (`sha256sum`) and identify it by **magic
bytes** (`MZ` = Windows PE, `PK\x03\x04` = ZIP/Office, `%PDF`, `\x7fELF`), not by name or `Content-Type`. Open carved
files only in an isolated analysis VM.

### 7. Key elements of an intrusion in a PCAP (4.7)

| Element | Where in Wireshark | What it tells you |
|---|---|---|
| **Source address** (4.7.a) | `ip.src` / `ipv6.src` | Who sent the packet. In a TCP attack the SYN sender is the initiator. Spoofable for one-way traffic (UDP, floods), not for a completed TCP handshake |
| **Destination address** (4.7.b) | `ip.dst` / `ipv6.dst` | The target; one source to many destinations = sweep; many sources to one = DDoS or popular service |
| **Source port** (4.7.c) | `tcp.srcport` / `udp.srcport` | Normally ephemeral on the client; a fixed or low source port (e.g. 53, 80) from a client is a classic firewall-evasion trick |
| **Destination port** (4.7.d) | `tcp.dstport` / `udp.dstport` | The targeted service; many ports on one host = port scan |
| **Protocols** (4.7.e) | `frame.protocols`, Protocol Hierarchy | Transport and application; mismatch between port and protocol (HTTP on 53, SSH on 443) is suspicious |
| **Payload** (4.7.f) | Packet bytes, Follow Stream | The actual attack: exploit string, command, downloaded file, exfiltrated data |

```mermaid
sequenceDiagram
    participant A as Attacker 203.0.113.66
    participant V as Web server 10.0.100.80
    A->>V: SYN to many ports (scan) — dst ports 21,22,80,443…
    V-->>A: SYN/ACK on 80 (open), RST on closed ports
    A->>V: GET /index.php?id=1' UNION SELECT… (payload)
    V-->>A: 200 OK with database rows (impact)
    A->>V: GET /uploads/shell.php?cmd=id
```

### 8. Protocol header fields for intrusion analysis (4.8)

**Ethernet frame (4.8.a).** Destination MAC (6 B), source MAC (6 B), optional **802.1Q tag** (TPID 0x8100,
priority, DEI, 12-bit VLAN ID), **EtherType** (0x0800 IPv4, 0x86DD IPv6, 0x0806 ARP, 0x8100 VLAN), payload, FCS
(normally stripped by the capturing NIC). Analyst uses: the OUI of a MAC identifies the NIC vendor (or a locally
administered/random address — second hex digit 2, 6, A or E); a gateway IP appearing with two MACs indicates ARP
spoofing; unexpected VLAN IDs or double tags (VLAN hopping).

**IPv4 (4.8.b).**

| Field | Normal | Suspicious |
|---|---|---|
| Version / IHL | 4 / 5 (20-byte header) | IHL > 5 means IP options (source routing, record route) — rare and often blocked |
| Total length / ID | Consistent with frame | Sequential IDs leak host activity (idle scan) |
| Flags / fragment offset | DF often set; offset 0 | Tiny or overlapping fragments (IDS evasion, Teardrop-style) |
| TTL | Initial 64 (Linux/macOS), 128 (Windows), 255 (network devices) minus hops | Different TTLs for the "same" host (spoofing), TTL 1 (traceroute), very low TTL insertion evasion |
| Protocol | 1 ICMP, 6 TCP, 17 UDP, 47 GRE, 50 ESP | Unexpected protocols (tunnels) leaving the network |
| Source / destination | Internal ↔ external as expected | Private source arriving from the Internet (spoofed, bogon), broadcast destination (smurf) |

**IPv6 (4.8.c).** Fixed 40-byte header: version 6, traffic class, 20-bit flow label, payload length, **next header**
(6 TCP, 17 UDP, 58 ICMPv6, 0 hop-by-hop, 43 routing, 44 fragment, 60 destination options), **hop limit**, 128-bit
source and destination. No header checksum and no router fragmentation. Watch for: extension-header chains used to
hide the upper layer from filters, Routing Header type 0 (deprecated), rogue **Router Advertisements** (ICMPv6 134)
from a host that is not a router, **tunnels** (6in4 = IPv4 protocol 41, Teredo UDP 3544) that bypass IPv4-only
controls, and link-local `fe80::/10` vs global addresses.

**TCP (4.8.d).** Source/destination port, sequence number, acknowledgment number, data offset, flags **CWR ECE URG
ACK PSH RST SYN FIN**, window, checksum, urgent pointer, options (MSS, window scale, SACK, timestamps).

| Pattern | Meaning |
|---|---|
| SYN → SYN/ACK → ACK | Normal open; SYN sender = client |
| SYN → RST/ACK | Closed port (seen en masse = port scan) |
| SYN → (nothing) | Filtered port, or SYN flood when thousands of half-open connections exist |
| FIN, NULL (no flags), Xmas (FIN+PSH+URG) probes | Stealth scan techniques; invalid in normal traffic |
| Many RSTs from one side | Scan responses, IPS resets, or session hijack attempts |
| Window 0 / tiny MSS | Resource exhaustion or evasion |

**UDP (4.8.e).** Only source port, destination port, length and checksum (8 bytes). Connectionless, so spoofing is
easy and UDP services (DNS, NTP, SSDP, memcached) are used for **reflection/amplification** — look for small
requests producing large responses to a victim. UDP scans are inferred from ICMP port-unreachable replies.

**ICMP (4.8.f).** Type and code: 0/8 echo reply/request, 3 destination unreachable (code 3 port unreachable, code 4
fragmentation needed), 5 redirect, 11 time exceeded. ICMPv6 adds 1 destination unreachable, 2 packet too big,
3 time exceeded, 128/129 echo, 133–137 neighbour discovery (RS, RA, NS, NA, redirect). Suspicious: ping sweeps,
oversized or high-entropy echo payloads (**ICMP tunnelling**), redirects from unexpected sources, floods.

**DNS (4.8.g).** Header: transaction ID, flags (**QR**, opcode, AA, TC, RD, RA), **RCODE** (0 NOERROR, 2 SERVFAIL,
3 NXDOMAIN, 5 REFUSED), counts; question (name, **type**: A 1, NS 2, CNAME 5, MX 15, TXT 16, AAAA 28, ANY 255);
answers with **TTL**. UDP 53 normally, TCP 53 for large answers and zone transfers (AXFR). Suspicious: long random
subdomains and many TXT/NULL queries (**DNS tunnelling/exfiltration**), bursts of NXDOMAIN (DGA malware), very short
TTLs (fast flux), clients querying external resolvers directly, responses with mismatched IDs (cache poisoning).

**SMTP / POP3 / IMAP (4.8.h).** SMTP (TCP 25 server-to-server, 587 submission with STARTTLS, 465 implicit TLS):
commands `EHLO`, `MAIL FROM` and `RCPT TO` (the **envelope**), `DATA`, then the **message headers** (`From:`,
`Reply-To:`, `Return-Path:`, `Received:`, `Message-ID:`, MIME `Content-Type`, `Content-Disposition`). Envelope
sender ≠ header `From:`, a `Reply-To:` pointing elsewhere and executable or macro attachments are phishing signs.
POP3 (110, 995 TLS) uses `USER`/`PASS`/`RETR`; IMAP (143, 993 TLS) uses tagged commands (`a1 LOGIN`, `SELECT`,
`FETCH`). Without TLS, credentials cross the wire in cleartext.

**HTTP / HTTPS / HTTP/2 (4.8.i).**

| Version | What the analyst sees |
|---|---|
| HTTP/1.1 (TCP 80) | Text: method, URI (path + query string), version, `Host`, `User-Agent`, `Referer`, `Cookie`, `Content-Type`, `Content-Length`; status code. Attack strings (SQL injection, traversal, command injection) appear in the URI or body |
| HTTPS (TLS, TCP 443) | Only the handshake: **SNI** server name, **ALPN** (`h2`, `http/1.1`), versions, cipher suites, certificate (TLS 1.2; encrypted in 1.3), JA3/JA4 fingerprints; then opaque application data with sizes and timing |
| HTTP/2 (RFC 9113) | Binary frames (HEADERS, DATA, SETTINGS…), many streams multiplexed on one connection, HPACK-compressed headers with pseudo-headers `:method`, `:path`, `:authority`, `:status`. Almost always inside TLS (ALPN `h2`); cleartext `h2c` is rare |

Suspicious: rare or scripted `User-Agent` strings, `POST` of large bodies to new domains (exfiltration), executables
downloaded with a harmless-looking `Content-Type`, SNI that does not match the HTTP `Host` (domain fronting), periodic
small requests (beaconing).

**ARP (4.8.j).** Hardware type 1, protocol type 0x0800, sizes 6/4, **opcode** (1 request, 2 reply), **sender
MAC/IP**, **target MAC/IP**. Requests are broadcast, replies unicast. Suspicious: unsolicited (gratuitous) replies
that change the gateway's MAC, one MAC claiming many IPs, frequent replies for the same IP — **ARP spoofing / cache
poisoning**, the usual start of a man-in-the-middle. Wireshark flags `duplicate use of <IP> detected`.

### 9. Artefact elements of an event (4.9)

| Artefact | Examples | Where found | Questions to ask |
|---|---|---|---|
| **IP address — source/destination** (4.9.a) | `10.0.10.21 → 198.51.100.77` | IDS, firewall, proxy, NetFlow, EDR network events | Internal or external? Known asset? Reputation? Other hosts talking to it? |
| **Client and server port identity** (4.9.b) | `49733 → 443` (client ephemeral → server service) | All network sources | Which side initiated? Is the service plausible for the server? Odd source port? |
| **Process (file or registry)** (4.9.c) | `C:\Users\ana\AppData\Roaming\upd.exe` created by `WINWORD.EXE`; Run key `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` | EDR, Sysmon (events 1 process create, 11 file create, 12–14 registry), Windows 4688 | Unusual parent/child? Persistence location? User-writable path? |
| **System (API calls)** (4.9.d) | `VirtualAllocEx` + `WriteProcessMemory` + `CreateRemoteThread` (process injection), `URLDownloadToFile` | Sandbox reports, EDR telemetry, Sysmon 8 (CreateRemoteThread) and 10 (ProcessAccess, e.g. to `lsass.exe`) | Does the call sequence match a known technique? |
| **Hashes** (4.9.e) | SHA-256 of the dropped file | AV, EDR, sandbox, carved files | Known bad/good in threat intel? Same hash on other hosts? (A changed byte changes the hash — fuzzy hashes help with variants) |
| **URI / URL** (4.9.f) | `http://dl.example.net/a/b.php?id=7` — scheme, host, path, query | Proxy logs, IDS HTTP events, email | Newly registered or look-alike domain? IP literal? Encoded query? File extension vs real type? |

An alert is "identified" when these artefacts are consistent: the IDS SID names a download, the proxy log shows the
same URL from the same client IP and port, the EDR shows the browser writing a file with the same hash, and a child
process starting from it.

### 10. Basic regular expressions (4.10)

Regular expressions (regex) describe text patterns. Analysts use them in `grep -E`, SIEM searches, Wireshark
`matches`, Suricata `pcre` and YARA.

| Token | Meaning | Example | Matches |
|---|---|---|---|
| `abc` | Literal | `GET` | `GET` |
| `.` | Any single character | `a.c` | `abc`, `a-c` |
| `\.` | Escaped metacharacter (literal dot) | `example\.com` | `example.com` only |
| `[abc]` / `[a-z0-9]` | Character class / range | `[0-9a-f]` | one hex digit |
| `[^...]` | Negated class | `[^/]+` | a run of non-slash characters |
| `\d \w \s` | Digit, word char, whitespace (PCRE; in POSIX ERE use `[0-9]`, `[[:alnum:]_]`, `[[:space:]]`) | `\d{3}` | `404` |
| `*` `+` `?` | 0+, 1+, 0 or 1 of the previous item | `colou?r` | `color`, `colour` |
| `{n}` `{n,m}` | Exactly n, between n and m | `[0-9]{1,3}` | `7`, `192` |
| `^` `$` | Start / end of line | `^Failed` | lines starting with `Failed` |
| `(...)` and `\|` | Group and alternation | `(cmd\|powershell)\.exe` | `cmd.exe`, `powershell.exe` |
| `\b` | Word boundary (PCRE) | `\badmin\b` | `admin` but not `sysadmin` |
| `(?i)` | Case-insensitive (PCRE); `grep -i` | `(?i)select` | `SELECT`, `select` |

Worked examples: an IPv4 address `\b([0-9]{1,3}\.){3}[0-9]{1,3}\b` (matches 999.1.1.1 too — regex finds *shape*,
validation needs code); a long DNS label `[a-z0-9]{30,}\.example\.net`; an executable in a URL `\.(exe|dll|ps1)(\?|$)`.
Common mistakes: an unescaped `.` matching any character, greedy `.*` swallowing too much, forgetting anchors, and
basic `grep` (BRE) treating `+ ? | ( ) {}` as literals unless you use `grep -E`.

## Configuration Reference

```bash
# --- tshark: statistics first, packets second
tshark -r case.pcap -q -z io,phs                      # protocol hierarchy
tshark -r case.pcap -q -z conv,tcp                    # conversations
tshark -r case.pcap -Y 'tcp.flags.syn==1 && tcp.flags.ack==0' -T fields -e ip.src -e tcp.dstport | sort | uniq -c
tshark -r case.pcap -q --export-objects http,objs/    # 4.6 file extraction
tshark -r case.pcap -Y 'http.request.uri matches "(?i)union.+select"'   # regex in a display filter (4.10)

# --- Suricata offline (IDS on a PCAP) and a local rule with content + pcre
suricata -r case.pcap -S local.rules -l out/ -k none
#   alert http any any -> $HOME_NET any (msg:"LAB SQLi UNION in URI"; flow:to_server,established;
#     http.uri; content:"union"; nocase; pcre:"/union\s+(all\s+)?select/i"; classtype:web-application-attack;
#     sid:9004001; rev:1;)

# --- nftables: stateless filter vs stateful filter (4.3)
#   stateless:  tcp dport 80 accept ; tcp sport 80 accept      # return traffic needs its own rule
#   stateful:   ct state established,related accept ; ct state invalid drop ; tcp dport 80 ct state new accept

# --- NetFlow from a PCAP (4.5): softflowd exports, nfcapd collects, nfdump reads
nfcapd -p 2055 -w ./flows -D        # nfdump 1.7 (older 1.6 releases use -l)
softflowd -r case.pcap -n 127.0.0.1:2055 -v 9
nfdump -R ./flows -o long 'proto tcp and port 443'

# --- Cisco IOS Flexible NetFlow exporter (reference)
#   flow exporter EXP-SIEM
#    destination 10.0.100.60
#    transport udp 2055
#   flow monitor MON-EDGE
#    record netflow ipv4 original-input
#    exporter EXP-SIEM
#   interface GigabitEthernet0/1
#    ip flow monitor MON-EDGE input

# --- regex searches on logs (4.10)
grep -E 'TCP_DENIED/[0-9]{3}' access.log
grep -E '"(GET|POST) [^"]*\.(exe|ps1|dll)' web.log
```

## Verification Commands

| Command | Look for |
|---|---|
| `capinfos -c -l -u case.pcap` | Packet count, snap length (65535 or "not set" = full packets), duration |
| `tshark -r case.pcap -q -z expert` | Retransmissions, previous segment not captured, malformed packets — evidence quality |
| `tshark -r case.pcap -q -z conv,tcp` | Five-tuples and bytes; asymmetric conversations (only one direction captured) |
| `sha256sum objs/*` | Hash every carved file before analysis |
| `jq -c 'select(.event_type=="alert") \| [.src_ip,.src_port,.dest_ip,.dest_port,.alert.signature]' eve.json` | Suricata alerts with five-tuples |
| `nfdump -R flows -s srcip/bytes` | Top talkers by bytes in flow data |
| `grep -cE '<regex>' file` | Count matches before and after changing a regex |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Exported file is truncated or corrupt | TCP reassembly off, snap length too small, missing segments | `capinfos -l`, Expert Info `previous segment not captured`, TCP preferences |
| No HTTP objects although port 443 traffic exists | HTTPS — payload encrypted | Use proxy logs or SSLKEYLOGFILE in a lab; report as a visibility limit |
| IDS sees only one direction | SPAN configured for `rx` or `tx` only; asymmetric routing past the sensor | `monitor session` source direction `both`; sensor placement |
| Flow data shows a 30-minute "gap" for a long session | Active timeout split the flow into several records | Aggregate records by five-tuple |
| IPS blocks a business application | False positive inline | Verify with PCAP; suppress by host/threshold; move rule to alert-only while tuning |
| Many alerts for the weekly vulnerability scan | Benign activity | Suppress for scanner IP and window — do not disable the rule |
| Regex matches nothing | Unescaped metacharacter, BRE vs ERE, wrong case | Test on a known sample with `grep -E -o`; add `-i` |
| Regex matches too much | Greedy `.*`, missing anchors or `\b` | Use `[^"]*` instead of `.*`, add `^`/`$` |

## Knowledge Check

**Q1.** An event reads `%ASA-4-106023: Deny tcp src outside:203.0.113.66/51544 dst dmz:172.16.50.10/3389 by
access-group "OUTSIDE_IN"`. Which source technology produced it, and what does it *not* tell you?

<details><summary>Answer</summary>

A firewall (Cisco ASA access-list deny). It gives the five-tuple, interfaces and rule, but no payload and no proof
the attacker intended harm — only that a connection to RDP from outside was attempted and denied.

</details>

**Q2.** The weekly authorised Nessus scan triggers 300 IDS "port scan" alerts. Is that a false positive?

<details><summary>Answer</summary>

No — the scan really happened and the rule detected it correctly. It is **benign** (authorised activity, no impact).
Suppress the rule for the scanner's address during the scan window instead of disabling it.

</details>

**Q3.** Which verdict is the most dangerous and why?

<details><summary>Answer</summary>

The false negative: a real attack with impact produced no alert, so nobody responds. False positives cost time;
false negatives cost breaches.

</details>

**Q4.** A packet-filter ACL permits `tcp any any established`. Why does a crafted ACK packet from the Internet pass
it while a stateful firewall would drop it?

<details><summary>Answer</summary>

`established` only checks whether the ACK or RST bit is set in that single packet. A stateful firewall checks its
connection table and drops an ACK that belongs to no known session.

</details>

**Q5.** Give two reasons an organisation chooses a TAP + IDS instead of an inline IPS on a critical link.

<details><summary>Answer</summary>

No added latency or single point of failure (a sensor crash does not cut the link), and a false positive only
creates an alert instead of blocking business traffic. The trade-off is no automatic blocking.

</details>

**Q6.** NetFlow shows `10.0.10.21 → 198.51.100.77:443`, 1 400 flows of ~900 bytes, one every 60 s, for 24 hours.
What can you conclude, and what can you not?

<details><summary>Answer</summary>

The regular timing and constant size strongly suggest automated **beaconing** (C2 or an updater). NetFlow cannot show
the content; you need the SNI/proxy log/PCAP or endpoint data (which process opened the connection) to decide.

</details>

**Q7.** Export Objects → HTTP lists a file, but `unzip` says it is corrupt and its size is smaller than
`Content-Length`. Name two capture-side causes.

<details><summary>Answer</summary>

Truncated frames (small snap length) or missing segments (packet loss on the SPAN/sensor), or TCP reassembly
disabled in Wireshark's preferences (an analysis-side cause).

</details>

**Q8.** In a TCP conversation, how do you tell the client from the server?

<details><summary>Answer</summary>

The host that sends the first SYN (without ACK) is the client; it normally uses an ephemeral source port and
connects to the server's well-known destination port.

</details>

**Q9.** A Sysmon event 8 shows `WINWORD.EXE` creating a remote thread in `explorer.exe`. Which 4.9 artefact type is
this and what does it suggest?

<details><summary>Answer</summary>

A system/API-call artefact (CreateRemoteThread). Office spawning a thread in another process is a classic sign of
process injection by a malicious document.

</details>

**Q10.** Why does `grep -E 'evil.com'` also match `evil-com.example.net` and `evilXcom`, and how do you fix it?

<details><summary>Answer</summary>

The `.` is a metacharacter meaning "any character". Escape it (`evil\.com`) and anchor it, e.g.
`(^|\.)evil\.com$` for a domain field.

</details>

**Q11.** Which DNS features suggest tunnelling?

<details><summary>Answer</summary>

Many queries to one domain with long, high-entropy subdomain labels, unusual record types (TXT, NULL), high query
volume from one client, and responses carrying encoded data.

</details>

**Q12.** What does an IDS still learn from an HTTPS session it cannot decrypt?

<details><summary>Answer</summary>

Five-tuple, timing and byte counts, the TLS version and cipher offers, the SNI server name, the ALPN protocol
(`h2`/`http/1.1`), client fingerprints (JA3/JA4) and, for TLS 1.2, the server certificate.

</details>

## Labs

| Lab | Level | Focus | Objectives |
|---|---|---|---|
| [04-01 Protocol headers and file extraction](labs/ccnacbr-lab-04-01-protocol-headers-and-file-extraction/README.md) | Fundamentals | Dissect every 4.8 protocol in a synthetic baseline PCAP; five-tuples; carve files three ways | 4.6, 4.7, 4.8 |
| [04-02 Event sources and alert verdicts](labs/ccnacbr-lab-04-02-event-sources-and-alert-verdicts/README.md) | Fundamentals | Map IDS, firewall, app-control, proxy, AV and NetFlow events to sources; classify TP/FP/TN/FN/benign; artefacts; regex | 4.1, 4.2, 4.9, 4.10 |
| [04-03 Firewall types, taps and flow data](labs/ccnacbr-lab-04-03-firewall-types-taps-and-flow-data/README.md) | Fundamentals | Stateless vs stateful nftables vs Suricata DPI; SPAN/TAP vs inline; PCAP vs NetFlow from the same traffic | 4.1, 4.3, 4.4, 4.5 |
| [04-04 Intrusion PCAP investigation](labs/ccnacbr-lab-04-04-intrusion-pcap-investigation/README.md) | Intermediate | Scan → web exploit → download → exfiltration in one PCAP; key elements, header fields, file carving, broken-capture faults | 4.6, 4.7, 4.8 |
| [04-05 Multi-source alert triage](labs/ccnacbr-lab-04-05-multi-source-alert-triage/README.md) | Intermediate | Correlate Suricata, firewall, proxy, AV and Sysmon events; verdicts; regex hunts; faulty parsers and rules | 4.1, 4.2, 4.9, 4.10 |
| [04-06 Sensor placement and visibility](labs/ccnacbr-lab-04-06-sensor-placement-and-visibility/README.md) | Intermediate | Tagged SPAN vs edge TAP on IOS, NAT and duplicated routed packets, GRE/6in4 tunnels vs ACL and DPI, SPAN loss, Flexible NetFlow | 4.1, 4.3, 4.4, 4.5, 4.8 |
| [04-07 Header anomalies and evasion](labs/ccnacbr-lab-04-07-header-anomalies-and-evasion/README.md) | Advanced | CAM flood, ARP spoofing, rogue RA, NULL/FIN/Xmas scans, forged RST (TTL/IP-ID), overlapping fragments and defrag policy, ICMP/DNS tunnels, SMTP spoofing, SNI/DNS mismatch, h2c | 4.7, 4.8, 4.10 |
| [04-08 Multi-stage intrusion reconstruction](labs/ccnacbr-lab-04-08-multi-stage-intrusion-reconstruction/README.md) | Advanced | Phishing ZIP to WinRM lateral movement and HTTP PUT exfiltration; carving, XOR decoding, YARA `xor`, Suricata PCRE, UTC timeline and verdicts | 4.1, 4.2, 4.6, 4.7, 4.9, 4.10 |
| [04-09 Detection tuning and verdict metrics](labs/ccnacbr-lab-04-09-detection-tuning-and-verdict-metrics/README.md) | Advanced | 157 labelled sessions scored against IDS, proxy, AV and NetFlow heuristics; precision/recall; regex and threshold tuning; inline vs tap decision; stateless vs stateful vs app-aware firewall | 4.1–4.5, 4.10 |

## References

- Cisco — Understanding Cisco Cybersecurity Operations Fundamentals (200-201) exam topics:
  <https://learningcontent.cisco.com/documents/marketing/exam-topics/200-201-CCNACBR-v1.2_02July2025.pdf>
- Wireshark User's Guide — Export Objects, Follow Stream, display filters: <https://www.wireshark.org/docs/wsug_html_chunked/>
- Suricata documentation — rules, `pcre`, eve.json: <https://docs.suricata.io/>
- RFC 791 (IPv4), RFC 8200 (IPv6), RFC 9293 (TCP), RFC 768 (UDP), RFC 792 / RFC 4443 (ICMP/ICMPv6), RFC 826 (ARP),
  RFC 1035 (DNS), RFC 5321 / RFC 5322 (SMTP / message format), RFC 1939 (POP3), RFC 9051 (IMAP4rev2),
  RFC 9110 / RFC 9112 / RFC 9113 (HTTP semantics, HTTP/1.1, HTTP/2), RFC 8446 (TLS 1.3): <https://www.rfc-editor.org/>
- RFC 3954 (NetFlow v9) and RFC 7011 (IPFIX): <https://www.rfc-editor.org/>
- Microsoft Sysinternals Sysmon (event IDs): <https://learn.microsoft.com/sysinternals/downloads/sysmon>

## ملخص بالعربية

تتناول هذه الوحدة تحليل التسلل الشبكي كما يمارسه محلل مركز العمليات الأمنية (SOC). نبدأ بمعرفة مصدر كل حدث: نظام كشف
ومنع التسلل (IDS/IPS) الذي يطابق الحزم مع التواقيع، والجدار الناري الذي يسجل السماح والمنع، والتحكم بالتطبيقات الذي
يتعرف على التطبيق الحقيقي بغض النظر عن رقم المنفذ، وسجلات الـ proxy التي تحفظ عناوين URL، وبرامج مكافحة الفيروسات
التي ترصد الملفات، وبيانات NetFlow التي تلخص كل اتصال دون محتواه. ثم نصنّف التنبيهات: الإيجابي الصحيح (هجوم حقيقي له
أثر)، والإيجابي الكاذب (إنذار خاطئ بلا أثر لكنه يستهلك وقت المحلل)، والسلبي الكاذب (هجوم لم يُكتشف، وهو الأخطر)،
والسلبي الصحيح، والنشاط الحميد (benign) أي نشاط حقيقي مصرّح به مثل الفحص الدوري للثغرات. نقارن تصفية الحزم عديمة
الحالة بالجدار الناري ذي الحالة (stateful) والفحص العميق للحزم (DPI)، والفحص المضمّن inline الذي يستطيع المنع بالنسخ
السلبي عبر TAP أو SPAN الذي لا يؤثر على الشبكة، والالتقاط الكامل للحزم (PCAP) الذي يحفظ المحتوى ببيانات NetFlow
الصغيرة التي تُحفظ لأشهر. وعلى مستوى الحزمة نتعلم قراءة حقول Ethernet وARP وIPv4 وIPv6 وTCP وUDP وICMP وDNS
وSMTP/POP3/IMAP وHTTP/HTTPS/HTTP2، وتحديد عنوان ومنفذ المصدر والوجهة والبروتوكول والحمولة في عملية التسلل، واستخراج
الملفات من تدفق TCP في Wireshark مع حساب البصمة (hash) للتحقق. وأخيراً نفسّر عناصر التنبيه مثل العملية والملف
ومفتاح السجل (registry) واستدعاءات API والبصمات وعناوين URL، ونستخدم التعابير النمطية (regex) الأساسية للبحث في
السجلات وكتابة التواقيع. جميع المختبرات تستخدم بيانات مُولّدة اصطناعياً وعناوين توثيقية فقط.
