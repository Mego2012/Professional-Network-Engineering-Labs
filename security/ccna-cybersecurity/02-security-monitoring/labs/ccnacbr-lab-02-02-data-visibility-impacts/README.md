# Lab 02-02 — Data Visibility: ACLs, NAT/PAT, Tunnels, Encryption, Load Balancing, P2P and Tor

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-02-data-visibility-impacts` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, CML, EVE-NG |
| Requirements | IOSv 15.9 (×3), Linux containers/VMs (free), Wireshark, Python 3 + scapy — see lab.yaml |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.3.a–h, 2.9 (introduction) |
| Validation status | Static review — `visibility_lab.py` was run here and its output is quoted in section 10; IOS configurations were not loaded on an emulator |

## 1. Objective

- Capture one conversation at several points and explain why the captures differ.
- Show how an **ACL** removes evidence downstream while its `log` keyword creates evidence of its own.
- Show how **NAT/PAT** replaces inside addresses and ports, and which device log (translation table, syslog) restores attribution.
- Compare **GRE encapsulation** (inner packet readable) with **GRE + IPsec** (only ESP and the SPI readable), and **TLS** (handshake metadata readable, data not).
- Follow a request through a **load balancer**: source NAT on the back-end side, client address preserved only in `X-Forwarded-For`.
- Recognise **P2P** and **Tor-like** traffic from session shape and metadata when payload is not useful.
- See the same technologies from the attacker's side: **evasion** by tunnelling, encryption and proxies, and **obfuscation** by encoding (2.9).

## 2. Scenario

The SOC says it "has a sensor" — but on which link? Management asks what the sensor can still see after
the network team adds PAT, an encrypted branch tunnel and a load balancer. You capture at four points
(A inside, B outside, C back end, D transit) and write a visibility matrix.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1, R2, ISP | HQ edge (ACL, PAT, GRE/IPsec), branch edge, simulated Internet | IOSv 15.9 | CML-Free includes IOSv | 3 |
| SW1 | HQ LAN switch | GNS3 Ethernet switch / CML unmanaged switch | Yes | 1 |
| CL1, BR-PC | Clients (`curl`, `nc`); BR-PC also runs nginx | Ubuntu 24.04 / Alpine | Yes | 2 |
| LB1 | HAProxy load balancer, VIP 10.20.10.100 | Ubuntu 24.04 | Yes | 1 |
| WEB1, WEB2 | Back-end web servers on 8080 | Ubuntu 24.04 + nginx | Yes | 2 |
| WEB-EXT | Internet web server with HTTP and a self-signed HTTPS site | Ubuntu 24.04 + nginx | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    CL1["CL1 10.20.10.21"] -- "A" --- SW1["SW1 10.20.10.0/24"]
    LB1["LB1 VIP 10.20.10.100"] --- SW1
    WEB1["WEB1 .111:8080"] -- "C" --- SW1
    WEB2["WEB2 .112:8080"] --- SW1
    SW1 --- R1["R1 Gi0/1 10.20.10.1<br/>PAT, ACL, Tunnel0 172.16.0.1"]
    R1 -- "B: Gi0/0 203.0.113.1/24" --- ISP["ISP"]
    ISP -- "Gi0/2 192.0.2.1/24" --- WEXT["WEB-EXT 192.0.2.80"]
    ISP -- "D: 198.51.100.0/24" --- R2["R2 198.51.100.2<br/>Tunnel0 172.16.0.2"]
    R2 -- "Gi0/1 10.21.10.1/24" --- BR["BR-PC 10.21.10.21"]
    R1 -. "GRE/IPsec Tunnel0 172.16.0.0/30" .- R2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 / Tunnel0 | 203.0.113.1/24 / 10.20.10.1/24 / 172.16.0.1/30 | Outside / inside / tunnel |
| R2 | Gi0/0 / Gi0/1 / Tunnel0 | 198.51.100.2/24 / 10.21.10.1/24 / 172.16.0.2/30 | Outside / LAN / tunnel |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.2 / 198.51.100.1 / 192.0.2.1 (/24) | Simulated Internet |
| CL1 | eth0 | 10.20.10.21/24 | Client |
| LB1 | eth0 | 10.20.10.100/24 | VIP; static PAT 203.0.113.1:80 → 10.20.10.100:80 |
| WEB1 / WEB2 | eth0 | 10.20.10.111 / 10.20.10.112 /24 | Pool members |
| BR-PC | eth0 | 10.21.10.21/24 | Branch host |
| WEB-EXT | eth0 | 192.0.2.80/24 | External site |

## 6. VLAN Table

Not applicable — every LAN is a single flat segment; the lab is about Layer 3–7 visibility.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/](configs/initial/) R1, R2, ISP | Addressing and default routes only |
| [configs/final/R1.cfg](configs/final/R1.cfg), [R2.cfg](configs/final/R2.cfg), [ISP.cfg](configs/final/ISP.cfg) | ACL with `log`, PAT + static PAT, GRE over IPsec (pre-shared key placeholder `CHANGE_ME_LAB_ONLY`) |
| [configs/haproxy-lb1.conf](configs/haproxy-lb1.conf) | HAProxy round robin with `option forwardfor` |
| [configs/nginx-web-log.conf](configs/nginx-web-log.conf) | nginx log format with the TCP peer and `X-Forwarded-For` |
| [scripts/visibility_lab.py](scripts/visibility_lab.py) | Generates and compares synthetic captures, including P2P and Tor-like traffic |

## 8. Implementation Steps

Use the hypervisor's link capture (GNS3: right-click the link → *Start capture*; CML: link → *Packet capture*)
at points A, B, C and D. Save each capture as `<task>-<point>.pcapng`.

**Task 1 — ACL (2.3.a).** Load `configs/initial`, then add `ACL-OUTSIDE-IN` and apply it on R1 Gi0/0. From
WEB-EXT run `nc -zv -w1 203.0.113.1 22` and `nc -zv -w1 203.0.113.1 3389`. Capture B shows the SYNs; capture
A shows nothing. On R1, `show logging | include IPACCESSLOGP` and `show ip access-lists ACL-OUTSIDE-IN` (hit
counters) are now the **only** evidence. Note that `log` messages are rate-limited and summarised
(the first packet, then a count every 5 minutes) — they are not a packet capture.

**Task 2 — NAT/PAT (2.3.b).** Add the two `ip nat` lines and `ip nat inside/outside`. From CL1
`curl http://192.0.2.80/`. Capture A shows 10.20.10.21:<port>; capture B shows 203.0.113.1:<new port>.
On R1 run `show ip nat translations verbose` while the session is open. To attribute an outside event to an
inside host after the session closes you need **NAT logging with timestamps** (for example
`ip nat log translations syslog`) — write down the fields you would need (inside local, inside global, port, time).
From WEB-EXT run `curl http://203.0.113.1/`: the static PAT sends it to LB1.

**Task 3 — Encapsulation and tunnelling (2.3.c, 2.3.g).** Configure Tunnel0 on R1 and R2 **without** the
`tunnel protection` line. Because the ACL from Task 1 does not allow plain GRE, add it for this task only:
`ip access-list extended ACL-OUTSIDE-IN` → `5 permit gre host 198.51.100.2 host 203.0.113.1` (remove it again in Task 4). From CL1 `curl http://10.21.10.21/`. Capture D: outer IP 203.0.113.1 → 198.51.100.2,
protocol 47 (GRE), and the full inner HTTP request — Wireshark decodes it. Many sensors and flow exporters
record only the outer header unless told to decapsulate: run `tshark -r task3-D.pcapng -q -z conv,ip`
and note it lists **two** IP conversations (outer and inner), while a NetFlow exporter on ISP would see one GRE flow.

**Task 4 — Encryption (2.3.e).** Add the ISAKMP/IPsec lines and `tunnel protection ipsec profile IPSEC-GRE`.
Repeat the curl. Capture D now shows UDP/500 (IKE) and ESP with an SPI and sequence number only. Then from CL1
`curl -k https://192.0.2.80/` and capture at B: TCP handshake, TLS ClientHello (SNI, offered versions
and cipher suites) and certificate (TLS 1.2) are visible; application data is not. Check `show crypto ipsec sa`
(encaps/decaps counters).

**Task 5 — Load balancing (2.3.h).** Install HAProxy on LB1 with `configs/haproxy-lb1.conf` and nginx on WEB1/WEB2
with `configs/nginx-web-log.conf`. Run `for i in 1 2 3 4; do curl -s http://10.20.10.100/ >/dev/null; done` from CL1.
Capture C: source is 10.20.10.100 (the LB), not CL1. The nginx log on WEB1 shows
`10.20.10.100 xff="10.20.10.21"`. Remove `option forwardfor`, reload HAProxy and repeat: the client is gone
from the back-end evidence. Requests alternate between WEB1 and WEB2 — a single back-end sensor sees only half the sessions.

**Task 6 — P2P and Tor (2.3.d, 2.3.f).** These cannot be generated safely in the lab, so use synthetic captures:

```bash
python3 scripts/visibility_lab.py generate vis
python3 scripts/visibility_lab.py compare vis
```

Answer: which host is running P2P and how do you know without reading files? What identifies the Tor-like
session when its content is encrypted (destination on a published relay list, ORPort 9001, fixed 512-byte
cells, random-looking server name)? What would you lose if the user ran Tor over port 443 through a bridge with
an obfuscating transport?

**Task 7 — The attacker's view: evasion and obfuscation (2.9).** Every technology above is also an evasion tool. Fill the
table below from your captures, then try one obfuscation by hand:

| Evasion technique | Which capture in this lab shows it | What the defender loses | One detection that still works |
|---|---|---|---|
| Tunnelling (attacker hides a protocol inside another) | D before IPsec (GRE) | Inner protocol at sensors that do not decapsulate | Decapsulating sensor; unexpected tunnel endpoints in flow data |
| Encryption (C2 or exfiltration inside TLS/ESP) | D after IPsec, TLS to WEB-EXT | Payload signatures | Metadata: SNI, certificate, rhythm, volume |
| Proxies / anonymisers (Tor, open proxies, the LB effect) | C (LB) and the Tor-like session | True source or destination | Proxy/LB logs, relay lists, policy that forces the approved proxy |
| Encoding (obfuscation) | — (by hand) | String matches on the raw command | Decode before matching; flag long base64 arguments |

```bash
printf 'cat /etc/passwd' | base64             # Y2F0IC9ldGMvcGFzc3dk
printf 'Y2F0IC9ldGMvcGFzc3dk' | base64 -d     # back to the original
printf 'cat /etc/passwd' | od -An -tx1        # the same command as hex bytes
```

A rule that looks for `/etc/passwd` misses the base64 and hex forms. Lab 02-09 hunts all of these techniques in one capture.

**Task 8 — Visibility matrix.** For each technology write: what is hidden, from which capture point, and what
compensating data source restores it (see section 12).

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| ACL removes downstream evidence | Capture B has the SYNs, A has none; `%SEC-6-IPACCESSLOGP` and ACL counters on R1 | 2.3.a |
| PAT changes identity | A vs B 5-tuples differ; `show ip nat translations` links them | 2.3.b |
| GRE vs IPsec | Capture D before (inner HTTP readable) and after (ESP only); `show crypto ipsec sa` counters increase | 2.3.c, 2.3.e, 2.3.g |
| LB hides the client | Capture C source = LB1; nginx log `xff=` shows CL1 only with `option forwardfor` | 2.3.h |
| P2P / Tor recognised | `compare` output and your reasoning | 2.3.d, 2.3.f |
| Evasion table | Four rows filled with a capture reference and a detection; encoded command decoded | 2.9 |

## 10. Expected Output

Output of `visibility_lab.py compare vis` as run here (abridged):

```text
== acl-inside
   (no packets: traffic never reached this capture point)
== acl-outside
   198.51.100.77:41022 > 203.0.113.1:22 | flags S, no payload
   198.51.100.77:44389 > 203.0.113.1:3389 | flags S, no payload
== gre-transit
   outer 203.0.113.1 > 198.51.100.2 GRE | inner 10.20.10.21 > 10.21.10.21 TCP:80 | payload readable: 'GET /payroll/report.pdf HTTP/1.1'
== ipsec-transit
   203.0.113.1 > 198.51.100.2 ESP spi=0x1a2b3c4d seq=1 | inner header and payload: ENCRYPTED
== lb-backend
   10.20.10.100:33001 > 10.20.10.111:8080 | HTTP 'GET / HTTP/1.1' X-Forwarded-For: 10.20.10.21
   10.20.10.100:33002 > 10.20.10.112:8080 | HTTP 'GET / HTTP/1.1' X-Forwarded-For: 10.20.10.21
== lb-frontend
   10.20.10.21:49400 > 10.20.10.100:80 | HTTP 'GET / HTTP/1.1'
== p2p
   10.20.10.23:6881 > 198.51.100.109:63423 | BitTorrent handshake
   ...
   -> 12 distinct remote peers from one host
== pat-inside
   10.20.10.21:49152 > 192.0.2.80:80 | flags S, no payload
   10.20.10.22:49152 > 192.0.2.80:80 | flags S, no payload
== pat-outside
   203.0.113.1:1024 > 192.0.2.80:80 | flags S, no payload
   203.0.113.1:1025 > 192.0.2.80:80 | flags S, no payload
== tls-session
   10.20.10.21:49300 > 192.0.2.80:443 | TLS application data: ENCRYPTED
== tor-like
   10.20.10.24:49500 > 203.0.113.201:9001 | TLS handshake: server name 'www.uiflcqvudap6do.example'
   10.20.10.24:49500 > 203.0.113.201:9001 | TLS application data: ENCRYPTED
```

Representative R1 output (not captured from a device):

```text
R1# show ip nat translations
Pro Inside global         Inside local          Outside local         Outside global
tcp 203.0.113.1:80        10.20.10.100:80       ---                   ---
tcp 203.0.113.1:1024      10.20.10.21:49152     192.0.2.80:80         192.0.2.80:80
R1# show logging | include IPACCESSLOGP
*Dec  1 10:02:11.311: %SEC-6-IPACCESSLOGP: list ACL-OUTSIDE-IN denied tcp 192.0.2.80(51544) -> 203.0.113.1(22), 1 packet
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause / fix |
|---|---|---|---|---|
| A | Remove `permit esp ...` from ACL-OUTSIDE-IN | IKE comes up (`show crypto isakmp sa` QM_IDLE) but no traffic passes; `%SEC-6-IPACCESSLOGP ... denied 50` lines | ACL counters, `show crypto ipsec sa` decaps = 0 on R1 | ESP (IP protocol 50) is not TCP/UDP — permit it explicitly |
| B | Use a different key on R2 (`crypto isakmp key OTHER_LAB_ONLY ...`) | Tunnel down; capture D shows repeated IKE main-mode packets only | `debug crypto isakmp` | Pre-shared key mismatch; correct the key |
| C | Swap `ip nat inside`/`outside` on R1 | CL1 cannot reach WEB-EXT; `show ip nat translations` empty | `debug ip nat` | Wrong NAT direction |
| D | Remove `option forwardfor` | Back-end log shows only 10.20.10.100 | nginx log | Client identity lost; restore the header or log on the LB |

## 12. Final Solution

| Technology | What disappears | Where | Compensating source |
|---|---|---|---|
| ACL (2.3.a) | Denied packets never reach downstream sensors | Inside the filter | ACL `log`, hit counters, firewall logs, sensor outside the filter |
| NAT/PAT (2.3.b) | Inside address and port | Outside the translator | NAT translation logs with time; sensor inside |
| Tunnelling (2.3.c) | Real endpoints hidden behind tunnel endpoints | Transit | Sensor where the tunnel terminates; tunnel endpoint logs |
| Tor (2.3.d) | Final destination and content; source as seen by the destination | Everywhere after the client | Endpoint/proxy logs, relay lists, policy blocking |
| Encryption (2.3.e) | Payload (and with ESP even inner headers) | Transit | TLS metadata (SNI, JA3/JA4-style fingerprints, certificates), endpoint logs, TLS inspection where lawful |
| P2P (2.3.f) | Central server to watch; traffic spread over many peers and ports | Everywhere | Flow statistics (fan-out), AVC application ID |
| Encapsulation (2.3.g) | Inner headers ignored by tools that read only the outer header | Transit | Decapsulating sensors (Zeek/Suricata understand GRE, VXLAN), inner-header flow export |
| Load balancing (2.3.h) | Client address at the back end; session split across servers | Behind the LB | `X-Forwarded-For`/PROXY protocol logging, LB logs, sensor at the VIP |

## 13. Lessons Learned

- Sensor placement decides what you can prove: put one where addresses are still real (inside NAT, in front of the LB) and one where the attack arrives.
- Encapsulation is not encryption: GRE hides nothing from a decoding sensor; IPsec and TLS do.
- Every technology that removes visibility usually has a log that gives part of it back — collect it.
- P2P and Tor are often found from **shape** (fan-out, ports, cell sizes, relay lists), not content.

## 14. Cleanup and Reset

1. Stop all link captures and delete the saved `.pcapng` files you do not need.
2. Reload `configs/initial` on R1, R2 and ISP (or `configure replace`), stop HAProxy and nginx on the Linux nodes.
3. `rm -rf vis/` on your workstation, or delete the whole GNS3/CML project.
