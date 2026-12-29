# Lab 02-12 — Visibility Architecture and Sensor Troubleshooting

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-12-visibility-architecture-sensor-troubleshooting` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 300 minutes |
| Platforms | GNS3, EVE-NG, CML (CML Free fits: 7 nodes) |
| Requirements | IOSv 15.9, IOSvL2 15.2, Ubuntu Server 24.04 with Suricata, nfdump, HAProxy, nginx (free) |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.2.a–g, 2.3.a–h, 2.4.a–f |
| Validation status | Static review — `gen_sensor_views.py`, `sensor_health.py` and the tshark commands were run here (section 10 is real output); IOS, HAProxy, nginx and Suricata configs were not run on devices — device output is representative |

## 1. Objective

- Design where a SOC captures packets, flows and logs, and predict each capture point's blind spots: NAT, TLS termination, load balancing, one-way SPAN, missing VLANs.
- Measure a sensor's real visibility (direction, segments, inside identities, encryption share, client identity behind a proxy) instead of trusting it.
- Troubleshoot eight planted faults across SW1, R1, LB1, WEB1 and SENSOR.
- Restore the data types the SOC relies on: full packet capture, session/flow data, transaction logs, and consistent timestamps.

**Success criteria (measurable):** on the final design `sensor_health.py` reports VLANs 10/100/110, 100 % complete handshakes,
4 inside clients and 4 X-Forwarded-For values; nfdump shows flows with 10.20.10.x sources; R1 syslog lines carry UTC dates and
NAT translations; WEB1 logs show 192.0.2.77 for the injection request; all eight faults documented (answer key).

## 2. Scenario

The previous SOC lead built a sensor and called it "full visibility". During an incident last week the SOC could not tell which
user uploaded a file, could not find a SQL injection that WEB1's developers saw in the database, and could not line up router
syslog with packet times. You have been asked to measure what the sensor really sees and fix the architecture.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| R1 | Edge router: PAT + static NAT, Flexible NetFlow, syslog | IOSv 15.9 | CML Free | 1 |
| SW1 | Access switch, local SPAN | IOSvL2 15.2 | CML Free | 1 |
| SENSOR | Suricata, nfcapd/nfdump, rsyslog, chrony (NTP server) | Ubuntu Server 24.04 | Yes | 1 |
| LB1 | HAProxy TLS termination | Ubuntu Server 24.04 | Yes | 1 |
| WEB1 | nginx (and unbound DNS) | Ubuntu Server 24.04 | Yes | 1 |
| CL1 | User | Ubuntu / Alpine | Yes | 1 |
| INET | Simulated Internet site and external client | Ubuntu Server 24.04 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    INET["INET 203.0.113.80<br/>client 192.0.2.77"] --- |"Gi0/0 203.0.113.1<br/>PAT + static NAT .10→LB1"| R1["R1"]
    TAP(["edge TAP<br/>(view-edge)"]) -.- INET
    R1 ---|"trunk 10,99,100,110"| SW1["SW1"]
    SW1 --- CL1["CL1 10.20.10.21<br/>VLAN 10"]
    SW1 --- LB1["LB1 10.20.110.100<br/>VLAN 110, TLS ends here"]
    SW1 --- WEB1["WEB1 10.20.100.10<br/>VLAN 100, HTTP"]
    SW1 ---|"Gi1/1 VLAN 99"| SEN["SENSOR 10.20.99.50"]
    SW1 -.->|"Gi1/2 SPAN"| SEN
```

## 5. IP Addressing Table

| Device | Interface | Address | Notes |
|---|---|---|---|
| R1 | Gi0/0 | 203.0.113.1/24 | PAT address; static NAT 203.0.113.10:443 → 10.20.110.100:443 |
| R1 | Gi0/1.10 / .99 / .100 / .110 | 10.20.10.1 / 10.20.99.1 / 10.20.100.1 / 10.20.110.1 | Gateways |
| SENSOR | eth0 / eth1 | 10.20.99.50 / no IP | Management + collectors / capture |
| LB1 | eth0 | 10.20.110.100 | TLS front end |
| WEB1 | eth0 | 10.20.100.10 (+ .53 DNS) | Back end |
| CL1 | eth0 | 10.20.10.21 | User |
| INET | eth0 | 203.0.113.80 (+ 192.0.2.77 secondary) | Internet |

## 6. VLAN Table

| VLAN | Name | Subnet | In SPAN (initial → final) |
|---|---|---|---|
| 10 | USERS | 10.20.10.0/24 | rx only → both |
| 99 | MGMT | 10.20.99.0/24 | no → no (sensor's own traffic) |
| 100 | SERVERS | 10.20.100.0/24 | no → both |
| 110 | DMZ | 10.20.110.0/24 | no → both |

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SENSOR | [configs/initial/suricata-sensor-overrides.yaml](configs/initial/suricata-sensor-overrides.yaml) | [configs/final/suricata-sensor-overrides.yaml](configs/final/suricata-sensor-overrides.yaml) |
| LB1 | [configs/initial/haproxy-lb1.conf](configs/initial/haproxy-lb1.conf) | [configs/final/haproxy-lb1.conf](configs/final/haproxy-lb1.conf) |
| WEB1 | [configs/initial/nginx-web1-log.conf](configs/initial/nginx-web1-log.conf) | [configs/final/nginx-web1-log.conf](configs/final/nginx-web1-log.conf) |

Scripts: [scripts/gen_sensor_views.py](scripts/gen_sensor_views.py) (three capture-point views of the same traffic) and
[scripts/sensor_health.py](scripts/sensor_health.py) (visibility metrics). Answer key: [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md).

## 8. Implementation Steps

**Task 1 — Predict.** Before touching anything, draw the three capture points (SW1 SPAN, edge TAP, LB1/WEB1 logs) and fill a table:
for each of NAT, TLS, load balancer, one-way SPAN, ACL drops, tunnelling/encapsulation, P2P and Tor (2.3.a–h), what is lost at that point?

**Task 2 — Measure offline.** `python3 scripts/gen_sensor_views.py views` then
`python3 scripts/sensor_health.py views/view-span-initial.pcap views/view-span-final.pcap views/view-edge.pcap`.
Explain every WARN line. Then find the injection in each view:
`tshark -r views/<file>.pcap -Y 'http.request.uri contains "OR"' -T fields -e vlan.id -e ip.src -e http.x_forwarded_for -e http.request.uri`.

**Task 3 — Build the lab with the initial configs** and generate traffic: on CL1 `curl -s http://203.0.113.80/` in a loop and
`dd if=/dev/zero bs=1M count=20 | curl -s -T - http://203.0.113.80/upload`; on INET (source 192.0.2.77)
`curl -sk "https://203.0.113.10/search?q=%27%20OR%201%3D1--"`.

**Task 4 — Packets (F1–F3).** On SENSOR: `sudo tcpdump -ni eth1 -c 200 -w live.pcap` and run `sensor_health.py live.pcap`. On SW1:
`show monitor session 1 detail`. Fix SW1, the Suricata interface and HOME_NET; repeat until the health report matches the final view.

**Task 5 — Flows (F4, F5).** SENSOR: `nfcapd -D -w /var/tmp/nf -p 2055` then `nfdump -R /var/tmp/nf -s srcip/bytes -n 5`. R1:
`show flow exporter statistics`, `show flow monitor FM-SOC cache`. Fix the port, then add the monitor to inside sub-interfaces and
answer: which inside host uploaded 20 MB?

**Task 6 — Logs and time (F6, F7).** SENSOR: `sudo tail -f /var/log/syslog | grep 10.20.99.1`. R1: `show logging | include Trap`,
`show ntp associations`. Fix timestamps, NTP (`chrony` on SENSOR with `allow 10.20.99.0/24` and `local stratum 8`) and trap level;
confirm NAT translation messages arrive with UTC dates.

**Task 7 — Client identity behind the load balancer (F8).** WEB1: `tail /var/log/nginx/access.log` after the INET request. Fix LB1
and WEB1 so the log shows `192.0.2.77 lb=10.20.110.100`. Explain why X-Forwarded-For must be trusted only from LB1.

**Task 8 — Architecture memo.** One page: capture points, which data type each produces, retention, and remaining blind spots
(TLS 1.3 to the Internet, DoH, encrypted tunnels, P2P).

## 9. Verification

| Check | Command | Pass condition |
|---|---|---|
| SPAN | `show monitor session 1 detail` | Source VLANs 10,100,110 Both; destination Gi1/2 with encapsulation replicate |
| Packets | `sensor_health.py live.pcap` | ≥ 2 VLANs tagged, ≥ 95 % complete handshakes, inside clients visible |
| Flows | `nfdump -R /var/tmp/nf -s srcip/bytes -n 5` | 10.20.10.21 listed with the upload volume |
| Syslog | SENSOR `/var/log/syslog` | R1 messages with `UTC` timestamps and NAT translation entries |
| NTP | `show ntp associations` | `*~10.20.99.50` synchronised |
| Web identity | WEB1 access.log | `192.0.2.77 lb=10.20.110.100 ... "GET /search?q=%27%20OR%201%3D1-- ..."` |

## 10. Expected Output

Offline measurement as run here:

```text
$ python3 sensor_health.py views/view-span-initial.pcap views/view-span-final.pcap views/view-edge.pcap
== views/view-span-initial.pcap
  frames=123  VLANs seen: untagged(123)
  TCP sessions=41  both directions=0 (0%)  SYN only=0  SYN-ACK only=41
  inside clients visible=4 ['10.20.10.21', '10.20.10.22', '10.20.10.23', '10.20.10.24']
  TCP payload=1725 B  TLS application data=3%
  cleartext HTTP requests=0  with X-Forwarded-For=0 []
  WARN one-way capture: check SPAN 'both' / TAP direction
  WARN no VLAN tags: cannot tell segments apart (SPAN 'encapsulation replicate' or per-VLAN sessions)
== views/view-span-final.pcap
  frames=472  VLANs seen: 10(368), 100(72), 110(32)
  TCP sessions=49  both directions=49 (100%)  SYN only=0  SYN-ACK only=0
  inside clients visible=4 ['10.20.10.21', '10.20.10.22', '10.20.10.23', '10.20.10.24']
  TCP payload=18566 B  TLS application data=78%
  cleartext HTTP requests=44  with X-Forwarded-For=4 ['192.0.2.77', '198.51.100.31', '198.51.100.32', '198.51.100.33']
== views/view-edge.pcap
  frames=360  VLANs seen: untagged(360)
  TCP sessions=45  both directions=45 (100%)  SYN only=0  SYN-ACK only=0
  inside clients visible=0 (none - NAT or wrong segment)
  TCP payload=18045 B  TLS application data=80%
  cleartext HTTP requests=40  with X-Forwarded-For=0 []
  WARN no inside client addresses: capture point is after NAT
  WARN mostly encrypted: add a capture point behind the TLS terminator or use TLS metadata/logs

$ tshark -r views/view-span-final.pcap -Y 'http.request.uri contains "OR"' -T fields -e vlan.id -e ip.src -e http.x_forwarded_for -e http.request.uri
100	10.20.110.100	192.0.2.77	/search?q=%27%20OR%201%3D1--
```

The same filter returns nothing on the initial and edge views. On the edge view, `tshark -q -z conv,ip` shows every user as
`203.0.113.1` and the injection only as a TLS conversation `192.0.2.77 <-> 203.0.113.10`.

Representative device output after the fix (not captured from a device):

```text
SW1#show monitor session 1
Session 1
---------
Type                     : Local Session
Source VLANs             :
    Both                 : 10,100,110
Destination Ports        : Gi1/2
    Encapsulation        : Replicate
```

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| F1 | SPAN `rx` only | 0 % complete handshakes | `sensor_health.py`, `show monitor session 1` | `both` |
| F2 | VLANs 100/110 missing | No server/DMZ traffic | VLAN list in health report | Add VLANs, `encapsulation replicate` |
| F3 | Suricata on eth0, narrow HOME_NET | Alerts on management traffic, servers "external" | `suricata --dump-config \| grep -A2 af-packet` | eth1, 10.20.0.0/16 |
| F4 | Exporter port 9995 | No nfcapd files | `show flow exporter statistics`; `ss -uln` on SENSOR | UDP 2055 |
| F5 | Flow monitor only outside | All flows from 203.0.113.1 | `nfdump -s srcip` | Inside monitors + NAT logging |
| F6 | Uptime timestamps, no NTP | Syslog cannot be correlated | `show clock detail`, `show ntp associations` | datetime msec show-timezone, NTP |
| F7 | `logging trap warnings` | NAT logs never arrive | `show logging \| include Trap` | `informational` |
| F8 | No X-Forwarded-For | WEB1 logs only LB1's IP | WEB1 access.log | `option forwardfor`, `real_ip_header` |

## 12. Final Solution

Apply the five `configs/final/` files. Summary of changes: SW1 SPAN `source vlan 10 , 100 , 110 both` + `encapsulation replicate`;
R1 exporter UDP 2055, flow monitor on Gi0/1.10/.100/.110, `ip nat log translations syslog`, `logging trap informational`,
`service timestamps log datetime msec show-timezone`, `ntp server 10.20.99.50`; SENSOR Suricata on eth1 with HOME_NET 10.20.0.0/16;
LB1 `option forwardfor`; WEB1 `real_ip_header X-Forwarded-For` trusted from 10.20.110.100 only. Details: [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md).

## 13. Lessons Learned

- A sensor's coverage is a claim to measure, not assume: direction, segments, identities and encryption share are quick checks.
- NAT and load balancers move identity into logs (translation logs, X-Forwarded-For) — collect them or lose attribution.
- TLS termination points are the natural place for decrypted visibility; elsewhere, rely on metadata.
- Time synchronisation is part of visibility: data that cannot be correlated is nearly as bad as missing data.

## 14. Cleanup and Reset

1. Reload R1 and SW1 with `configs/initial/` (or `configure replace`) for the next learner; or revert the topology snapshot.
2. SENSOR: `sudo pkill nfcapd`, `rm -rf /var/tmp/nf live.pcap views/`, restore the initial Suricata override file.
3. LB1/WEB1: restore the initial `haproxy.cfg` and nginx include, `sudo systemctl reload haproxy nginx`.
