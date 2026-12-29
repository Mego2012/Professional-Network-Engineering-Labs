# Answer Key — Lab 02-09

## Findings in evasion.pcap

| Host | Technique | Evidence | Topic |
|---|---|---|---|
| 10.20.10.58 | DNS tunnelling (exfiltration) | 84 unique TXT queries under `t.exfil-lab.example`, mean label length ≈ 61, entropy ≈ 5.0 bits/char, sequence numbers `.0000.`–`.0083.`; decoding the base32 labels gives the "LAB DATA ONLY" text | 2.9 tunnelling |
| 10.20.10.58 | ICMP tunnelling | 30 echo requests of 1000 bytes with readable data; replies start with `CMD:` | 2.9 tunnelling, 2.3.c |
| 10.20.10.58 | Encrypted C2 | TLS ClientHello to `cdn-sync.example` every ~30 s (cv 0.01); no signature matches | 2.9 encryption, 2.3.e, 2.8 C2 |
| 10.20.10.59 | Unapproved proxy | `CONNECT files.example.net:443` to 198.51.100.200:3128; TLS inside the tunnel still shows the SNI | 2.9 proxies |
| 10.20.10.60 | Tor-like | TLS to 203.0.113.201:9001, random-looking server name, 512-byte records | 2.3.d, 2.9 |
| 10.20.10.61 | P2P | 15 BitTorrent handshakes to 14 peers from port 6881 | 2.3.f |
| 172.16.50.1 → .2 | Encapsulation | VXLAN VNI 5010 hides `GET /admin/export?all=1` between 192.168.50.10 and .20 | 2.3.g |
| 10.20.10.62 | Obfuscation | Base64 URL parameter decodes to `user=noor;host=PC-ACC07;files=ledger_*.xlsx` | 2.9 obfuscation |

## Planted faults

| # | Fault | Effect | Fix |
|---|---|---|---|
| F1 | `sensor_capture.sh` filter `tcp or (udp and not port 4789)` | ICMP tunnel and VXLAN traffic never written to disk — `evasion_hunt.py icmp/encap` on the filtered capture print nothing | Capture everything (`-s 0`, no filter) or exclude only proven-benign bulk flows; review capture filters like detection rules |
| F2 | Suricata run with `--set decoder.vxlan.enabled=false` (Task 5) | SID 9009001 never fires: the inner HTTP request is not inspected | Keep VXLAN/GRE decoding on and list the encapsulation ports in use |
| F3 | Sensor placed only at the Internet edge (Task 7 discussion) | DNS queries appear to come from the resolver 10.20.100.53, not from 10.20.10.58 | Enable resolver query logging (e.g. unbound `log-queries: yes`) or place a sensor between clients and the resolver |
| F4 | Wireshark/tshark does not dissect TLS on port 3128 | ClientHello in the CONNECT tunnel shows as raw TCP data | *Decode As* → TLS for that port, or use a script that parses the handshake |

## Success criteria

Eight techniques identified with the host and evidence above; all six SIDs in `rules/evasion.rules` fire on the full capture;
F1 and F2 reproduced and fixed; the encrypted C2 found without a signature (timing).
