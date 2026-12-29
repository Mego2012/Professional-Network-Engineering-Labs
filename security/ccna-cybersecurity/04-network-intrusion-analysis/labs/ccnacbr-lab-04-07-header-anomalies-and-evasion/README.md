# Lab 04-07 — Header Anomalies and Evasion: Twelve Attacks Hidden in Protocol Fields

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-07-header-anomalies-and-evasion` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 3 Advanced — find attacks that live in headers, and make the sensor see what the target sees |
| Difficulty | Expert |
| Estimated time | 270 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (offline; optional replay segment) |
| Requirements | Ubuntu 24.04 with suricata 7, tshark 4.x, jq, tcpreplay; Python 3 + scapy |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.7 (a–f), 4.8 (a–j), 4.10 |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_anomalies.py` (reproducible — two runs are byte-identical), tshark 4.2.2 queries, Suricata 7.0.3 with `anomaly.rules` and `anomaly-draft.rules`, Suricata with seven `host-os-policy` settings, and `header_checks.py`. Quoted output is from those runs. The optional replay (Part B) was not run here. |

> **Legal and ethics note:** every attack in this lab is a synthetic packet written to a file by the generator.
> Do not replay the capture onto a network you do not own, and do not send ARP/RA spoofing, scans, fragment
> attacks or tunnels against any system without written permission. Part B uses an isolated internal network only.

## 1. Objective

- Name the header field behind each attack and write the tshark filter that isolates it (4.8.a–j).
- For each intrusion record source/destination address and port, protocol and payload (4.7.a–f).
- Explain why a sensor can disagree with the target: **fragment overlap and defragmentation policy**, forged
  packets with an out-of-profile **TTL/IP-ID**, tunnels inside allowed protocols.
- Read and repair rule regular expressions and flag modifiers (4.10).

## 2. Scenario

A red-team exercise ran against *Corp Example*'s lab segment 10.0.30.0/24 on 28 January 2027 between 09:00 and
09:11 UTC. The team's report is late, but you have the full capture from the segment and the blue team's draft
Suricata rules. Produce a finding for each technique, prove it from headers, and tell the blue team which of their
rules would have missed it — and why the sensor did not alert on the fragmented `/etc/passwd` request.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ANALYST1 | Generate and analyse the capture; optional `tcpreplay` source | Ubuntu 24.04 LTS, 2 vCPU / 4 GB; `sudo apt install suricata tshark jq tcpreplay python3-venv`; scapy via pip | 1 |
| SENSOR1 | Optional: live Suricata on the replay segment | Ubuntu 24.04 LTS, 2 vCPU / 4 GB | 1 |
| LAB-NET | Isolated internal network for the replay | Hypervisor internal network | 1 |

## 4. Topology

The capture represents this lab segment (all addresses documentation/private ranges):

```mermaid
flowchart LR
    EXT["Outside (lab)<br/>attacker 203.0.113.99<br/>mail 203.0.113.50<br/>tunnel ends 203.0.113.200 / .53 / .140 / .141"] --- GW["GW 10.0.30.1<br/>02:0a:00:1e:01:01"]
    GW --- SEG["Segment 10.0.30.0/24<br/>(capture point)"]
    SEG --- V["VICTIM 10.0.30.25"]
    SEG --- WEB["WEB 10.0.30.80"]
    SEG --- MX["MX1 10.0.30.90"]
    SEG --- DNS["DNS 10.0.30.53"]
    SEG --- ATT["Rogue host (lab VM)<br/>02:66:66:66:66:66 / fe80::6666"]
```

Optional replay: `ANALYST1 eth1 ── LAB-NET ── eth1 SENSOR1` (no IP addresses, no route anywhere).

## 5. IP Addressing Table

| Host | IPv4 / IPv6 | MAC | Role in the capture |
|---|---|---|---|
| GW | 10.0.30.1, fe80::1 | 02:0a:00:1e:01:01 | Legitimate router, RA for 2001:db8:30::/64 |
| VICTIM | 10.0.30.25 | 02:0a:00:1e:19:01 | Workstation (Windows-like TTL 128) |
| WEB | 10.0.30.80 | 02:0a:00:1e:50:01 | Web server, scan and fragment target |
| MX1 | 10.0.30.90 | 02:0a:00:1e:5a:01 | Mail server |
| DNS | 10.0.30.53 | 02:0a:00:1e:35:01 | Resolver |
| Rogue host | — / fe80::6666 | 02:66:66:66:66:66 | ARP and RA spoofing |
| Attacker | 203.0.113.99 | (behind GW) | Scans, fragments, h2c |

## 6. VLAN Table

Not applicable — one untagged segment; the optional replay network is a single isolated internal network.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_anomalies.py](scripts/gen_anomalies.py) | Writes `anomalies.pcap` (379 frames, segments S1–S12) |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library for the generator |
| [scripts/header_checks.py](scripts/header_checks.py) | `names`: SNI/Host vs DNS answers; `ttl`: per-flow TTL and IP-ID changes |
| [configs/anomaly.rules](configs/anomaly.rules) | Ten working rules (sid 9007001–9007010) |
| [configs/anomaly-draft.rules](configs/anomaly-draft.rules) | The blue team's draft with three detection bugs |

## 8. Implementation Steps

**Task 1 — Generate and inventory.**

```bash
mkdir -p ~/lab0407 && cd ~/lab0407
~/cbr-venv/bin/python <lab>/scripts/gen_anomalies.py -o anomalies.pcap
tshark -r anomalies.pcap -q -z io,phs
tshark -r anomalies.pcap -q -z expert
```

**Task 2 — Layer 2 (4.8.a, 4.8.j, 4.8.c).**

```bash
tshark -r anomalies.pcap -T fields -e eth.src | sort -u | wc -l                      # MAC count (CAM flood)
tshark -r anomalies.pcap -Y arp -T fields -e frame.number -e arp.opcode -e arp.src.hw_mac -e arp.src.proto_ipv4
tshark -r anomalies.pcap -Y arp.duplicate-address-detected -T fields -e frame.number -e eth.src
tshark -r anomalies.pcap -t ud -Y "icmpv6.type==134" -T fields -e frame.time -e eth.src -e ipv6.src \
  -e icmpv6.nd.ra.flag.prf -e icmpv6.nd.ra.router_lifetime -e icmpv6.opt.prefix
```

Write down: how many unique source MACs appear in 0.1 s; which MAC claims 10.0.30.1 and how often (unsolicited ARP
replies); which RA has the higher preference (`prf` 1 = high), a longer router lifetime and a foreign prefix.

**Task 3 — TCP flags and forged packets (4.8.d, 4.8.b).**

```bash
tshark -r anomalies.pcap -Y "ip.src==203.0.113.99 && tcp.flags.syn==0 && tcp.flags.ack==0" -T fields -e tcp.flags.str -e tcp.dstport
tshark -r anomalies.pcap -Y "ip.dst==203.0.113.99 && tcp.flags.reset==1" -T fields -e tcp.srcport | sort -n | uniq -c
~/cbr-venv/bin/python <lab>/scripts/header_checks.py ttl anomalies.pcap
```

RFC 793 behaviour: a closed port answers a NULL/FIN/Xmas probe with RST; an open port stays silent. Which ports never
sent RST? For the forged RST, compare its TTL and IP-ID with the server's other packets.

**Task 4 — Fragments (4.8.b) and the sensor/target disagreement.**

```bash
tshark -r anomalies.pcap -Y "ip.flags.mf==1 || ip.frag_offset>0" -T fields -e frame.number -e ip.id \
  -e ip.frag_offset -e ip.flags.mf -e ip.len
tshark -r anomalies.pcap -Y "ip.id==0x7777 && http" -T fields -e http.request.uri
```

Measured: frames 264–267 share IP ID 0x7777; offsets 0, 3, 3, 6 (tshark 4.2 shows the raw field, in 8-byte units,
so 3 = byte 24); MF set on the first three; total lengths 44, 44, 44, 87. Frames 265 and 266 cover the same bytes
with different content. Wireshark keeps the first copy and shows a harmless URI (`/v?f=news/2027/today.txt`).

**Task 5 — Tunnels and protocol misuse (4.8.f, 4.8.g, 4.8.e).**

```bash
tshark -r anomalies.pcap -Y icmp -T fields -e ip.src -e ip.dst -e icmp.type -e icmp.ident -e data.len -e ip.ttl | sort | uniq -c
tshark -r anomalies.pcap -Y "icmp.ident==0x7a7a && icmp.type==8" -T fields -e data.text -o data.show_as_text:TRUE | head -1
tshark -r anomalies.pcap -Y "dns.flags.response==0" -T fields -e dns.qry.name.len -e dns.qry.type -e dns.qry.name
tshark -r anomalies.pcap -Y "udp.dstport==53 && ip.dst==203.0.113.53" -T fields -e frame.number -e _ws.expert.message
```

**Task 6 — Application headers (4.8.h, 4.8.i).**

```bash
tshark -r anomalies.pcap -Y "smtp.req.command==\"MAIL\" || smtp.req.command==\"EHLO\"" -T fields -e smtp.req.parameter
tshark -r anomalies.pcap -Y imf -T fields -e imf.from -e imf.reply_to -e imf.return_path
~/cbr-venv/bin/python <lab>/scripts/header_checks.py names anomalies.pcap
tshark -r anomalies.pcap -Y http2.type==1 -T fields -e http2.header.name -e http2.header.value
```

**Task 7 — Suricata with the working rules.**

```bash
suricata -r anomalies.pcap -S <lab>/configs/anomaly.rules -l ids -k none --set vars.address-groups.HOME_NET="[10.0.30.0/24]"
jq -r 'select(.event_type=="alert") | [.timestamp[11:19],.src_ip,.dest_ip,(.dest_port//"-"),.alert.signature_id,
  .alert.signature] | @tsv' ids/eve.json | sort
jq -r 'select(.event_type=="http") | [.src_ip,.dest_ip,.http.hostname,.http.url] | @tsv' ids/eve.json
jq -c 'select(.event_type=="smtp" and .smtp.mail_from) | [.smtp.helo,.smtp.mail_from,.email.from]' ids/eve.json
```

For every rule, name the header field it inspects and the regular expression or flag modifier it relies on — e.g.
`(^|\.)[a-z2-7]{40,}\.`: start of name *or* a dot, then 40 or more base32 characters, then a dot.

**Task 8 (optional, live) — replay on the isolated segment.** On SENSOR1:
`sudo suricata -i eth1 -S anomaly.rules --set vars.address-groups.HOME_NET="[10.0.30.0/24]"`. On ANALYST1:
`sudo tcpreplay -i eth1 --mbps 10 anomalies.pcap`. Compare SENSOR1's `eve.json` with Task 7.

## 9. Verification

| Check | Expected |
|---|---|
| Frames | 379; two generator runs give identical files |
| Unique source MACs | 206 (200 from the flood) |
| ARP | 5 × `Duplicate IP address configured (10.0.30.1)` from 02:66:66:66:66:66 |
| Scans | RST from 21, 23, 25, 443, 3389, 8080 (3 each); none from 22, 80 → open |
| Forged RST | `header_checks.py ttl` → one frame: TTL 52→64, IP-ID 0x0000→0xbeef |
| Suricata (working rules) | 10 alerts, sids 9007001–9007010, one each |
| Suricata (draft rules) | 7 alerts — 9007003 (Xmas), 9007006 (ICMP), 9007007 (DNS) missing |
| Fragment attack | Default policy: URI `/v?f=news/2027/today.txt`; with `linux` policy: `/v?f=../../../etc/passwd` and 9007005 fires twice |
| Name checks | Two MISMATCH lines (203.0.113.140 and 203.0.113.141) |

## 10. Expected Output

Produced while writing the lab:

```text
$ tshark ... -Y arp ...
201  1  02:0a:00:1e:19:01  10.0.30.25
202  2  02:0a:00:1e:01:01  10.0.30.1
203  2  02:66:66:66:66:66  10.0.30.1
204  2  02:66:66:66:66:66  10.0.30.1          (and 3 more)

$ tshark ... -Y "icmpv6.type==134" ...
... 09:01:30.002 UTC  02:0a:00:1e:01:01  fe80::1     0  1800  2001:db8:30::
... 09:01:35.002 UTC  02:66:66:66:66:66  fe80::6666  1  9000  2001:db8:bad::

$ tshark ... tcp.flags.syn==0 && tcp.flags.ack==0 ...   (excerpt)
············  21
···········F  21
······U·P··F  21

$ header_checks.py ttl anomalies.pcap
frame 259  198.51.100.10:443 -> 10.0.30.25:50400 flags=R   TTL 52->64; IP-ID style 0x0000->0xbeef

$ tshark ... -Y icmp ... | sort | uniq -c
  3 10.0.30.25     198.51.100.1    8  1      32   128
  1 10.0.30.25     203.0.113.200   8  31354  472  128
  3 10.0.30.25     203.0.113.200   8  31354  484  128
  3 198.51.100.1   10.0.30.25      0  1      32   52
  4 203.0.113.200  10.0.30.25      0  31354  15   50
$ ... data.text | head -1
TUN1UTMgYm9hcmQgcGFjayAtIGxhYiBzYW1wbGUgLSBjNTdkMjhnOWIyNWhh...

$ tshark ... -Y "dns.flags.response==0" ...   (excerpt)
15  1   www.example.com
79  16  jnlofc6zrmutyj7hxpyk2q5dpzwujy7xczqynmgbfr2q3bc4xpem7rsk.0.t.tunnel.example.net

$ header_checks.py names anomalies.pcap
09:09:00 10.0.30.25 -> 198.51.100.40:443   TLS SNI   update.example.com       ok (matches DNS)
09:09:20 10.0.30.25 -> 203.0.113.140:443   TLS SNI   update.example.com       MISMATCH: DNS gave 198.51.100.40
09:09:30 10.0.30.25 -> 203.0.113.141:80    HTTP Host www.example.com          MISMATCH: DNS gave 198.51.100.80

$ jq ... alerts (working rules)
09:02:00  203.0.113.99  10.0.30.80     22  9007001  LAB SCAN TCP NULL scan (no flags)
09:02:10  203.0.113.99  10.0.30.80     21  9007002  LAB SCAN TCP FIN scan (FIN only)
09:02:20  203.0.113.99  10.0.30.80     21  9007003  LAB SCAN TCP Xmas scan (FIN+PSH+URG)
09:04:00  203.0.113.99  10.0.30.80     0   9007004  LAB EVASION IPv4 overlapping fragments
09:05:03  10.0.30.25    203.0.113.200  0   9007006  LAB TUNNEL oversized ICMP echo request payload
09:06:00  10.0.30.25    10.0.30.53     53  9007007  LAB TUNNEL DNS query with long base32 label
09:07:02  10.0.30.25    203.0.113.53   53  9007008  LAB POLICY UDP 53 to external host that is not a resolver
09:08:00  203.0.113.50  10.0.30.90     25  9007009  LAB MAIL external message with internal From domain
09:10:00  203.0.113.99  10.0.30.80     80  9007005  LAB WEB path traversal to /etc/passwd
09:10:00  203.0.113.99  10.0.30.80     80  9007010  LAB WEB HTTP/2 cleartext prior-knowledge request

$ jq ... http
203.0.113.99  10.0.30.80     (none)                /cgi-bin/view?f=../../../etc/passwd      <- HTTP/2
10.0.30.25    203.0.113.141  www.example.com       /jquery.min.js
203.0.113.99  10.0.30.80     www.corp.example.com  /v?f=news/2027/today.txt                 <- reassembled fragments

$ jq ... smtp
["mail.example.org","<billing@example.org>","\"Corp CEO\" <ceo@corp.example.com>"]
```

The 9007005 alert at 09:10 comes from the HTTP/2 request, **not** from the fragmented one.

## 11. Troubleshooting Scenarios

**Fault 1 — "The sensor reassembled a harmless URI, but the web server was attacked."**

- *Symptom (measured):* with Suricata's default `host-os-policy` (`windows: [0.0.0.0/0]`) the fragmented request is
  logged as `/v?f=news/2027/today.txt` and sid 9007005 does not fire for it. Only the decoder event 9007004
  (`ipv4.frag_overlap`) shows something happened.
- *Root cause:* overlapping fragments are reassembled differently by different IP stacks. The sensor must model the
  target's policy. Measured with Suricata 7.0.3 for this capture:

| `host-os-policy` | Reassembled URI | 9007005 alerts |
|---|---|---|
| windows (default), bsd, solaris, macos, vista | `/v?f=news/2027/today.txt` (first copy kept) | 1 (HTTP/2 only) |
| linux, bsd-right | `/v?f=../../../etc/passwd` (later copy kept) | 2 |

- *Fix:* set the policy for the protected host in `suricata.yaml`, e.g. `linux: [10.0.30.80]` (and remove that
  address from the default), then re-run. Better still: normalise traffic in front of servers (a scrubbing firewall
  that drops overlapping fragments) and alert on `decode-event:ipv4.frag_overlap` regardless of policy. Check how
  your real server's kernel handles overlaps before you choose a policy — current operating systems may also drop the
  whole datagram.

**Fault 2 — "The draft rules missed three techniques."** Run
`suricata ... -S <lab>/configs/anomaly-draft.rules ...` (measured: 7 alerts instead of 10). Find the three bugs:

| Draft rule | Bug | Fix |
|---|---|---|
| `flags:F;` "FIN or Xmas" | `flags` without a modifier is an **exact** match: FIN+PSH+URG is not "F" | Separate `flags:FPU,12;` rule, or `flags:+F;` (F plus any others — also matches normal FIN/ACK, so add `flags:!A`-style conditions) |
| ICMP `$EXTERNAL_NET -> $HOME_NET` | Wrong **direction**: the tunnel's large payloads go out; replies are 15 bytes | `$HOME_NET any -> $EXTERNAL_NET any` |
| `pcre:"/(^\|\.)[A-Z2-7]{40,}\./"` | Case-sensitive class: DNS names on the wire here are lower case | Add the `i` flag or use `[a-z2-7]` |

**Fault 3 — "We blocked the attacker's TLS server name, but the beacon still connects."** `header_checks.py names`
shows the same SNI `update.example.com` going to 203.0.113.140 — an address no DNS answer gave. A name-based block
on a DNS firewall or on a proxy never sees a hard-coded IP. Fix: block the IP at the firewall, alert on SNI/DNS
mismatches, and force outbound web through the proxy.

**Fault 4 — "Wireshark and Suricata disagree."** That is expected for overlaps (Task 4) and for UDP 53 data that is
not DNS (Wireshark: *Malformed Packet*; Suricata: no `dns` event, only the policy rule 9007008). Analyse the raw bytes
and record which tool was used for each statement in the report.

## 12. Final Solution

| # | Technique (time UTC) | Key header evidence | 4.7 elements (src → dst, proto/port, payload) | Detection |
|---|---|---|---|---|
| S1 | CAM flood (09:00:10) | 200 random unicast source MACs in 0.1 s | many → many, UDP random ports | MAC count; port security on the switch |
| S2 | ARP cache poisoning (09:01) | Unsolicited op 2 replies: 10.0.30.1 is-at 02:66:66:66:66:66 | rogue MAC → VICTIM, ARP | `arp.duplicate-address-detected`; DAI |
| S3 | Rogue IPv6 RA (09:01:35) | `prf` high, lifetime 9000, prefix 2001:db8:bad::/64 from fe80::6666 | rogue → ff02::1, ICMPv6 134 | RA Guard; alert on RA from non-router MAC |
| S4 | NULL/FIN/Xmas scans (09:02) | flags none / F / FPU, RST from closed ports | 203.0.113.99 → WEB, TCP 21–8080; open 22, 80 | 9007001–9007003 |
| S5 | Forged RST (09:03) | TTL 64 and IP-ID 0xbeef vs server TTL 52, ID 0; server keeps sending after it | "198.51.100.10" → VICTIM, TCP 443→50400 | `header_checks.py ttl` |
| S6 | Fragment overlap (09:04) | Two fragments at offset 3 (×8 B), same length, different bytes | 203.0.113.99 → WEB, TCP 80, `/v?f=../../../etc/passwd` | 9007004 always; 9007005 only with the right policy |
| S7 | ICMP tunnel (09:05) | 472–484-byte echo payloads, `TUN1` + base64, ident 0x7a7a, tiny replies | VICTIM → 203.0.113.200, ICMP 8 | 9007006 |
| S8 | DNS tunnel (09:06) | 79-character names, 56-character base32 labels, TXT, TTL 0 | VICTIM → DNS, UDP 53 | 9007007 |
| S9 | Non-DNS data on UDP 53 (09:07) | Payload not parseable as DNS, direct to an external host | VICTIM → 203.0.113.53, UDP 53 | 9007008; egress rule: DNS only via resolver |
| S10 | Spoofed sender (09:08) | `MAIL FROM` billing@example.org vs `From:` ceo@corp.example.com, external `Reply-To` | 203.0.113.50 → MX1, TCP 25 | 9007009; SPF/DKIM/DMARC on the MX |
| S11 | SNI/Host vs DNS mismatch (09:09) | SNI update.example.com → 203.0.113.140; Host www.example.com → 203.0.113.141 | VICTIM → outside, TCP 443/80 | `header_checks.py names` |
| S12 | h2c request (09:10) | `PRI * HTTP/2.0` preface, HEADERS `:path` with traversal | 203.0.113.99 → WEB, TCP 80 | 9007010, 9007005 |

Policy fix for Fault 1: `host-os-policy: { linux: [10.0.30.80], windows: [0.0.0.0/0] }` (more specific entry for
the Linux web server).

## 13. Lessons Learned

- Every one of these attacks is visible in a header field; knowing the normal value (TTL family, MAC owner,
  name length, payload size) is what makes the abnormal one stand out.
- A sensor that reassembles differently from the target is blind exactly where an attacker wants it to be.
- Rule bugs are usually small: an exact-match flag, a wrong direction, a case-sensitive class.
- Tunnels abuse protocols that must stay open (ICMP, DNS, HTTP/2); detect on size, entropy, shape and rate.
- Correlate layers: SNI with DNS, `MAIL FROM` with `From:`, IP-ID with TTL.

## 14. Cleanup and Reset

```bash
rm -rf ~/lab0407                       # capture, eve.json, copied suricata.yaml
# optional replay part
sudo pkill -x suricata; sudo pkill -x tcpreplay
```

If you edited `/etc/suricata/suricata.yaml` for Fault 1, restore the default `host-os-policy` (or use a copied file
with `-c`). Power off SENSOR1 and revert ANALYST1/SENSOR1 to their snapshots; delete the internal network
`labnet0407`.
