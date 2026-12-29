# Answer Key — Lab 02-12

## Planted faults

| # | Device | Fault (initial) | Symptom | Visibility topic | Fix (final) |
|---|---|---|---|---|---|
| F1 | SW1 | `monitor session 1 source vlan 10 rx` | Only one direction captured: 0 % complete handshakes; the 10 kB upload from 10.20.10.24 is invisible (only the server's small replies are seen) | 2.2.a, 2.4.a | `source vlan 10 , 100 , 110 both` |
| F2 | SW1 | VLAN 100/110 not in the SPAN source | Server and DMZ traffic missing; the SQL injection relayed by LB1 is never seen | 2.3.h, 2.4.f | Add VLANs; `encapsulation replicate` keeps the 802.1Q tag so analysts can tell segments apart |
| F3 | SENSOR | Suricata `af-packet` on `eth0` (management NIC) and HOME_NET 10.20.10.0/24 | Sensor sees its own management traffic; server addresses treated as external | 2.4.f | `eth1`, HOME_NET `[10.20.0.0/16]` |
| F4 | R1 | Flow exporter to UDP 9995; nfcapd listens on 2055 | No flow files; `show flow exporter statistics` shows packets sent, collector shows none | 2.2.b, 2.4.b | `transport udp 2055` |
| F5 | R1 | Flow monitor only on Gi0/0 (outside, after NAT) | Every user appears as 203.0.113.1; cannot tell which host uploaded | 2.3.b | Monitor inside sub-interfaces too; `ip nat log translations syslog` to map PAT ports to hosts |
| F6 | R1 | `service timestamps log uptime`, no NTP | Syslog shows `3d04h:` — impossible to correlate with pcap and flow times | 2.2.e, 2.4.e | `datetime msec show-timezone`, NTP to 10.20.99.50 |
| F7 | R1 | `logging trap warnings` | Informational (severity 6) messages such as NAT translation logs never reach the collector | 2.2.e | `logging trap informational` |
| F8 | LB1/WEB1 | No `option forwardfor`; nginx logs `$remote_addr` only | WEB1 logs show every request from 10.20.110.100 — the attacker 192.0.2.77 is hidden | 2.3.h | `option forwardfor` on LB1; `real_ip_header X-Forwarded-For` + log both addresses on WEB1 |

## Design questions

| Question | Expected answer |
|---|---|
| Where should the SOC see decrypted shop traffic? | Behind the TLS terminator (VLAN 100 LB1→WEB1), plus LB1 logs; on the Internet side only TLS metadata (SNI, certificate, JA3/JA4-style fingerprints) |
| What does the edge TAP still add? | True Internet-side view after NAT — useful for egress volume and threat-intel matching on public IPs |
| Which data type answers "which inside host uploaded?" | Flow data from inside interfaces, or NAT translation logs correlated by time and port |
| What about ACLs (2.3.a)? | An ACL that drops traffic before the sensor (or a SPAN that copies only permitted traffic on some platforms) removes evidence of blocked attempts — log the denies |
| Tunnelling/encapsulation/P2P/Tor (2.3.c,d,f,g)? | Covered in lab 02-09; the sensor must decapsulate and see both directions for fan-out/rhythm analytics |

## Success criteria

`sensor_health.py` on the final view: three VLANs, 100 % complete handshakes, 4 inside clients, 4 X-Forwarded-For values;
all eight faults named with the device line that causes them; architecture diagram with three capture points and their blind spots.
