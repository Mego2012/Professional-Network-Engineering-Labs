# Lab 02-09 — Evasion and Obfuscation Hunt: Tunnels, Encryption, Proxies, Tor, P2P and Encapsulation

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-09-evasion-tunneling-obfuscation` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V, GNS3 |
| Requirements | Ubuntu 24.04 + Suricata 7 + tshark + scapy (free); optional iodine / ptunnel-ng (free) |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.3.c, 2.3.d, 2.3.f, 2.3.g, 2.8, 2.9 |
| Validation status | Static review — the generator, `evasion_hunt.py`, the tshark filters and `rules/evasion.rules` (Suricata 7.0.3) were run here on the synthetic capture (section 10); the optional live tunnels were not |

> **Ethics.** Tunnelling tools are dual-use. Run iodine or ptunnel-ng only between two lab VMs you own, never to
> bypass a real network's policy. The "exfiltrated" data in the capture is placeholder text.

## 1. Objective

- Explain how attackers hide traffic with **tunnelling** (DNS, ICMP, HTTP CONNECT), **encryption** (TLS C2), **proxies** and anonymisers (Tor), and **obfuscation** (encoding).
- Detect each one without reading content: query length and entropy, payload size, connection rhythm, port/peer fan-out, protocol on an unexpected port.
- Decapsulate VXLAN/GRE to see the inner conversation, and show what happens when the sensor does not.
- Find and fix sensor faults that make evasion succeed (capture filter, decoder settings, sensor placement).

**Success criteria (measurable):** eight techniques identified with source host and evidence (see answer key); all six
SIDs of `rules/evasion.rules` fire on `evasion.pcap`; faults F1 and F2 reproduced (zero ICMP/VXLAN results, SID 9009001 missing)
and fixed; the encrypted C2 identified by timing (cv < 0.1) although no signature matches.

## 2. Scenario

Threat intelligence warns that a group targeting accounting firms exfiltrates data over DNS and ICMP and talks to its
implants over HTTPS. The SOC lead hands you 3 minutes of capture from a sensor and the sensor's capture script, and asks two
questions: is any of this in our network, and would our sensor even have seen it?

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| SENSOR | Suricata, tshark, tcpdump, Python 3 + scapy | Ubuntu Server 24.04 | Yes | 1 |
| TUN-CLIENT / TUN-SERVER | Optional live tunnels (`iodine`/`iodined`, `ptunnel-ng`) between lab VMs | Ubuntu 24.04 | Yes | 2 |
| SW1 | Lab segment with a mirror port to SENSOR | GNS3 switch / internal network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    C["TUN-CLIENT 10.20.10.58<br/>(optional live tunnels)"] --- SW1(("SW1<br/>mirror → SENSOR"))
    S["TUN-SERVER 10.20.100.140<br/>iodined / ptunnel-ng"] --- SW1
    SW1 --- SEN["SENSOR 10.20.99.50<br/>Suricata, tshark, scapy"]
```

## 5. IP Addressing Table

| Host (capture) | Address | Role |
|---|---|---|
| Users | 10.20.10.20–.25 | Normal DNS and ping |
| Suspect hosts | 10.20.10.58–.62 | One technique each |
| Resolver | 10.20.100.53 | Internal DNS |
| ICMP peer / C2 | 203.0.113.140 / 203.0.113.141 | External |
| Rogue proxy | 198.51.100.200:3128 | External open proxy |
| Tor-like relay | 203.0.113.201:9001 | External |
| VXLAN VTEPs | 172.16.50.1 ↔ 172.16.50.2 (inner 192.168.50.0/24) | Overlay |
| Approved proxy | 10.20.99.80 | Corporate proxy (not in the capture) |

## 6. VLAN Table

Not applicable for the analysis; the VXLAN VNI 5010 in the capture is the object of study, not lab configuration.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_evasion_pcap.py](scripts/gen_evasion_pcap.py) | Builds `evasion.pcap` (309 packets) |
| [scripts/evasion_hunt.py](scripts/evasion_hunt.py) | `dns`, `icmp`, `tls`, `proxy`, `encap`, `p2p` hunting views |
| [rules/evasion.rules](rules/evasion.rules) | Six Suricata rules (SIDs 9009001–9009006) |
| [scripts/sensor_capture.sh](scripts/sensor_capture.sh) | The sensor's capture job as handed over (planted fault) |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

**Task 1 — Generate and orient.** `python3 scripts/gen_evasion_pcap.py && tshark -r evasion.pcap -q -z io,phs` (protocol hierarchy).
Note the protocols present before hunting.

**Task 2 — DNS tunnelling (2.9).**

```bash
python3 scripts/evasion_hunt.py evasion.pcap dns
tshark -r evasion.pcap -Y 'dns.flags.response==0 && dns.qry.name.len > 50' -T fields -e ip.src -e dns.qry.type -e dns.qry.name | head
```

Explain each indicator: many **unique** subdomains under one parent, long labels, high entropy, TXT queries, a sequence number in
the name. Decode one label: `echo <label> | tr a-z A-Z | base32 -d` (add `=` padding if needed). Name the limits: DNS-over-HTTPS
moves the same tunnel into TLS on 443.

**Task 3 — ICMP tunnelling and encapsulation (2.9, 2.3.c, 2.3.g).** `python3 scripts/evasion_hunt.py evasion.pcap icmp` and `... encap`;
`tshark -r evasion.pcap -Y vxlan -T fields -e ip.src -e ip.dst -e vxlan.vni -e http.request.uri`. Compare the 1000-byte echo payloads
with the 32-byte Windows ping. For VXLAN: which addresses would a flow exporter that reads only outer headers record?

**Task 4 — Encryption, proxies, Tor and P2P (2.9, 2.3.d, 2.3.f, 2.8).** Run the `tls`, `proxy` and `p2p` views and
`tshark -r evasion.pcap -Y 'tls.handshake.type==1' -T fields -e ip.src -e tcp.dstport -e tls.handshake.extensions_server_name`.
The C2 to `cdn-sync.example` matches no signature: the evidence is a 30-second rhythm and a rare destination. Why does tshark miss the
ClientHello inside the CONNECT tunnel (port 3128), and how does *Decode As* fix it? Decode the base64 URL parameter.

**Task 5 — Rules (2.9).** `mkdir -p out && suricata -r evasion.pcap -S rules/evasion.rules -l out -k none && cut -c29- out/fast.log | sort`.
All six SIDs should fire. Rerun with `--set decoder.vxlan.enabled=false` and explain why SID 9009001 disappears (fault F2).

**Task 6 — The sensor's own capture job (fault F1).** Read `scripts/sensor_capture.sh`. Apply its filter to the capture and hunt again:
`tcpdump -nn -r evasion.pcap -w filtered.pcap 'tcp or (udp and not port 4789)'`, then
`python3 scripts/evasion_hunt.py filtered.pcap icmp` and `... encap`. Explain what the attacker gains and rewrite the script.

**Task 7 — Placement (fault F3).** If the only sensor sat outside the internal resolver, which address would the DNS tunnel queries
show? Write the resolver setting or sensor placement that restores the client identity.

**Task 8 — Optional live tunnels.** Between TUN-CLIENT and TUN-SERVER only: `sudo iodined -f -c -P "$TUN_PASS" 172.30.0.1 t.lab.example`
(the password is read from an environment variable you set with `read -rs TUN_PASS; export TUN_PASS`) and
`sudo iodine -f -P "$TUN_PASS" 10.20.100.140 t.lab.example` on the client; or `ptunnel-ng`. Capture on SENSOR and run the same views.

## 9. Verification

| Check | Pass condition |
|---|---|
| DNS tunnel | `t.exfil-lab.example` flagged TUNNEL-LIKE; one label decoded |
| ICMP tunnel | 1000-byte requests flagged; normal 32-byte ping not flagged |
| C2 / proxy / Tor / P2P | Rhythm cv < 0.1; CONNECT to non-approved proxy; port 9001 + random SNI; 14 peers with BitTorrent handshakes |
| Encapsulation | Inner `GET /admin/export?all=1` shown; SID 9009001 present with decoding on, absent with it off |
| Faults | F1–F4 explained and fixed in writing; rewritten capture job |

## 10. Expected Output

As run here:

```text
$ python3 evasion_hunt.py evasion.pcap dns
parent domain                queries unique mean_len entropy  TXT% clients
t.exfil-lab.example               84     84     60.6    5.04   100 10.20.10.58  <-- TUNNEL-LIKE
example.com                        5      1      3.0    0.00     0 10.20.10.20,10.20.10.22,10.20.10.24
corp.example.com                   5      1      8.0    2.50     0 10.20.10.21,10.20.10.23,10.20.10.25

$ python3 evasion_hunt.py evasion.pcap icmp
10.20.10.21     -> 10.20.100.10    request n=  4 sizes={32: 4} printable=100% first=b'abcdefghijklmnopqrstuvwa'
10.20.10.58     -> 203.0.113.140   request n= 30 sizes={1000: 30} printable=100% first=b'LAB DATA ONLY - quarterl'  <-- DATA IN ICMP

$ python3 evasion_hunt.py evasion.pcap tls
10.20.10.58     sni=cdn-sync.example               port=443 hellos=10 every ~30s (cv 0.01)
10.20.10.59     sni=files.example.net              port=3128 non-standard port hellos=1
10.20.10.60     sni=www.q7vb3kd2mz5xla.example     port=9001 non-standard port hellos=1

$ python3 evasion_hunt.py evasion.pcap proxy
10.20.10.59     -> 198.51.100.200:3128 'CONNECT files.example.net:443 HTTP/1.1' (NOT an approved proxy)
10.20.10.62     -> 203.0.113.141 base64 parameter decodes to: user=noor;host=PC-ACC07;files=ledger_*.xlsx

$ python3 evasion_hunt.py evasion.pcap encap
outer 172.16.50.1 -> 172.16.50.2 VXLAN vni=5010 | inner 192.168.50.10 -> 192.168.50.20 'GET /admin/export?all=1 HTTP/1.1'

$ tshark -r evasion.pcap -Y 'tls.handshake.type==1' -T fields -e ip.src -e tcp.dstport -e tls.handshake.extensions_server_name | sort | uniq -c
     10 10.20.10.58	443	cdn-sync.example
      1 10.20.10.60	9001	www.q7vb3kd2mz5xla.example

$ cut -c29- out/fast.log | sort        (Suricata 7.0.3, abridged)
[**] [1:9009001:1] LAB inner admin export request (seen after decapsulation) ... {TCP} 192.168.50.10:40404 -> 192.168.50.20:80
[**] [1:9009002:1] LAB DNS query to tunnel domain (possible DNS tunnelling) ... {UDP} 10.20.10.58:40002 -> 10.20.100.53:53
[**] [1:9009003:1] LAB ICMP echo with large payload (possible ICMP tunnel) ... {ICMP} 10.20.10.58:8 -> 203.0.113.140:0
[**] [1:9009004:1] LAB HTTP CONNECT to a non-approved proxy ... {TCP} 10.20.10.59:52000 -> 198.51.100.200:3128
[**] [1:9009005:1] LAB TLS to port 9001 (possible Tor relay) ... {TCP} 10.20.10.60:52100 -> 203.0.113.201:9001
[**] [1:9009006:1] LAB BitTorrent handshake (P2P) ... {TCP} 10.20.10.61:6881 -> 198.51.100.164:40083
```

With the handed-over capture filter applied, `icmp` and `encap` print nothing; with `decoder.vxlan.enabled=false`, SID 9009001 is absent.

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| F1 | Capture filter drops ICMP and VXLAN | Tunnel and overlay invisible in stored pcaps | Read the BPF; compare protocol hierarchy before/after | Remove the filter or exclude only proven-benign flows |
| F2 | VXLAN decoding disabled | No alert on inner traffic | `suricata --dump-config | grep vxlan` | `decoder.vxlan.enabled: true`, correct ports |
| F3 | Sensor outside the resolver | DNS tunnel appears to come from 10.20.100.53 | Compare client vs resolver view | Resolver query logging or inside sensor |
| F4 | Dissector misses TLS on 3128 | ClientHello shown as data | `tshark -d tcp.port==3128,tls` (for direct TLS) / *Decode As* | Tell the tool the protocol, or parse the handshake |

## 12. Final Solution

The full list of techniques and fixes is in [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md). The corrected capture job runs
`tcpdump -i "$IFACE" -nn -s 0 -G 900 -W 8 -w "$OUT/sensor-%H%M.pcap"` with no filter (or a filter reviewed by the SOC), Suricata keeps
VXLAN/GRE decoding on, and the resolver logs client queries.

## 13. Lessons Learned

- Evasion targets the analyst's assumptions: "DNS is just names", "ICMP is just ping", "443 is just web", "the sensor sees everything".
- Statistics beat signatures for tunnels and encrypted C2: length, entropy, size, rhythm and fan-out.
- Encapsulation is transparent only to tools that decapsulate.
- Capture filters and decoder settings are security controls — review them.

## 14. Cleanup and Reset

1. `rm -rf evasion.pcap filtered.pcap out/` on SENSOR.
2. Optional live tunnels: stop `iodined`/`iodine`/`ptunnel-ng` (`Ctrl+C`), `unset TUN_PASS`, revert TUN-CLIENT/TUN-SERVER snapshots.
3. Keep `scripts/sensor_capture.sh` as shipped (it carries the planted fault for the next learner): `git checkout -- scripts/sensor_capture.sh`.
