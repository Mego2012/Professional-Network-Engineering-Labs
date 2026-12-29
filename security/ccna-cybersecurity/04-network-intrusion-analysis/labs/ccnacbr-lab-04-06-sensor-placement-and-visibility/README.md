# Lab 04-06 — Sensor Placement and Visibility: Tagged SPAN, Edge TAP, NAT, Tunnels and NetFlow

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-06-sensor-placement-and-visibility` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 2 Intermediate — design and verify where sensors go and what each position can prove |
| Difficulty | Advanced |
| Estimated time | 240 minutes (offline part 90, live part 150) |
| Platforms | GNS3, EVE-NG or CML (7 nodes — above the CML-Free limit) |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images or your own), Ubuntu Server 24.04 with suricata/nfdump/tshark, Python 3 + scapy |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.1 (a, b, c, f), 4.3, 4.4, 4.5, 4.8 (a, b, c) |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_visibility.py`, Suricata 7.0.3 with `configs/visibility.rules` on all three captures, softflowd + nfdump 1.7.3 on `edge.pcap`, tshark 4.2.2 queries, `lint_configs.py` on `R1.cfg`/`SW1.cfg`. The IOS configurations were **not** run on IOSv/IOSvL2 (SPAN support differs between IOSvL2 releases — see Task 4); live outputs are representative. |

> **Ethics:** tunnels and the command-injection request are generated offline or between your own lab nodes. Never
> build tunnels out of a production network to test a sensor.

## 1. Objective

- Explain what a sensor sees at an **access-layer SPAN** versus an **edge TAP** — addresses before/after NAT, 802.1Q
  tags, duplicated routed packets, internal-only traffic (4.4).
- Read **802.1Q** (TPID, VLAN ID), **IPv4 protocol** (47 GRE, 41 IPv6-in-IPv4) and **inner IPv4/IPv6** headers of
  tunnelled traffic (4.8.a–c).
- Use **header rules** (stateless view) and **DPI inside tunnels** and compare them with a stateless edge ACL (4.3);
  identify the source technology of each event (4.1).
- Compare full packets with **NetFlow** for tunnels and NAT; configure **Flexible NetFlow** and **SPAN** on IOS (4.5).
- Measure what an **oversubscribed SPAN** loses (4.4).

## 2. Scenario

*Corp Example* has one Suricata sensor and budget for one more. The network team offers a SPAN on the access switch
SW1; the security architect wants a TAP outside the edge router R1. Developers were recently allowed GRE and 6in4
"for testing" through static NAT entries. Before buying anything you produce evidence: the same four minutes of
traffic captured at both points, and a list of findings only one of them could produce.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Edge router: PAT, static NAT for .66/.67, stateless ACL `EDGE-IN`, Flexible NetFlow v9 | IOSv 15.9 | 1 |
| SW1 | L3 switch: VLAN 10/99 SVIs, SPAN of both VLANs with `encapsulation replicate` | IOSvL2 15.2 | 1 |
| SENSOR1 | Suricata on the SPAN port (eth1), nfcapd on 10.0.99.10 (eth0) | Ubuntu Server 24.04, 2 vCPU / 4 GB | 1 |
| PC1 | User 10.0.10.21 | Ubuntu or Alpine | 1 |
| DEV66 | Developer host building GRE (10.0.10.66) and 6in4 (10.0.10.67) tunnels | Ubuntu Server 24.04 | 1 |
| MGMT1 | Management jump server 10.0.99.2 (SSH) | Ubuntu Server 24.04 | 1 |
| OUT1 | Internet emulation: 192.0.2.254, loopbacks 198.51.100.80/.81, 203.0.113.5/.6 | Ubuntu Server 24.04 | 1 |

## 4. Topology

```mermaid
flowchart LR
    OUT1["OUT1 192.0.2.254<br/>lo: 198.51.100.80/.81, 203.0.113.5/.6"] -- "192.0.2.0/24<br/>TAP point" --- R1["R1 IOSv<br/>Gi0/0 192.0.2.1 (NAT outside)<br/>Gi0/1 10.255.0.1"]
    R1 -- "Gi0/1 — Gi0/0<br/>10.255.0.0/30" --- SW1["SW1 IOSvL2<br/>Vlan10 10.0.10.1<br/>Vlan99 10.0.99.1"]
    SW1 -- "Gi0/1 VLAN 10" --- PC1["PC1 10.0.10.21"]
    SW1 -- "Gi0/2 VLAN 10" --- DEV66["DEV66 10.0.10.66 / .67"]
    SW1 -- "Gi0/3 VLAN 99" --- MGMT1["MGMT1 10.0.99.2"]
    SW1 -- "Gi1/1 VLAN 99" --- S0["SENSOR1 eth0 10.0.99.10<br/>nfcapd UDP 2055"]
    SW1 -. "Gi1/0 SPAN dst (VLAN 10+99, tags kept)" .-> S1["SENSOR1 eth1<br/>Suricata"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 / IPv6 | Notes |
|---|---|---|---|
| R1 | Gi0/0 | 192.0.2.1/24 | NAT outside; PAT address; static NAT 192.0.2.66 ↔ 10.0.10.66, 192.0.2.67 ↔ 10.0.10.67 |
| R1 | Gi0/1 | 10.255.0.1/30 | NAT inside; NetFlow export source |
| SW1 | Gi0/0 | 10.255.0.2/30 | Routed uplink |
| SW1 | Vlan10 / Vlan99 | 10.0.10.1/24 / 10.0.99.1/24 | Gateways |
| PC1 | eth0 | 10.0.10.21/24 | |
| DEV66 | eth0 | 10.0.10.66/24, secondary 10.0.10.67/24 | Tunnel inner: 172.31.0.2/30 (GRE), 2001:db8:66::2/64 (6in4) |
| MGMT1 | eth0 | 10.0.99.2/24 | |
| SENSOR1 | eth0 / eth1 | 10.0.99.10/24 / none | |
| OUT1 | eth0, lo | 192.0.2.254/24; 198.51.100.80, .81, 203.0.113.5, .6 /32 | Tunnel far ends 172.31.0.1, 2001:db8:66::1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports | Monitored |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (SW1) | Gi0/1, Gi0/2 | SPAN session 1, both directions |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 (SW1) | Gi0/3, Gi1/1 | SPAN session 1, both directions |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | NAT, stateless `EDGE-IN` ACL, Flexible NetFlow record/exporter/monitor |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | VLANs, SVIs, `monitor session 1` with `encapsulation replicate` |
| [configs/visibility.rules](configs/visibility.rules) | Suricata: GRE and 6in4 policy (header), command injection (DPI), user→management SSH |
| [scripts/gen_visibility.py](scripts/gen_visibility.py) | Writes `span-access.pcap` (78 frames), `edge.pcap` (50), `span-lossy.pcap` (62) |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library for the generator |

## 8. Implementation Steps

### Part A — offline: two sensor positions, one traffic set

**Task 1 — Generate and compare the inventories.**

```bash
~/cbr-venv/bin/python gen_visibility.py -d out
for f in span-access edge; do echo "== $f"; tshark -r out/$f.pcap -q -z conv,tcp; tshark -r out/$f.pcap -q -z conv,ip; done
tshark -r out/span-access.pcap -T fields -e vlan.id | sort | uniq -c
```

List for each capture: which hosts appear (private vs NAT addresses), which conversations are missing (the
VLAN 10 → 99 SSH never reaches the edge), and why the edge shows **192.0.2.1:1024** and **:1025** for two different
users (PAT).

**Task 2 — 802.1Q and duplicated routed packets (4.8.a, 4.8.b).**

```bash
tshark -r out/span-access.pcap -Y "tcp.port==22" -T fields -e frame.number -e vlan.id -e eth.src -e eth.dst \
  -e ip.src -e ip.dst -e ip.ttl | head -4
```

Each SSH packet appears **twice**: once on VLAN 10 (from PC's MAC to the SVI MAC, TTL 64) and once on VLAN 99 (from
the SVI MAC, TTL 63) — the switch routed it between two monitored VLANs. Count conversations, bytes and alerts with
that in mind; with `encapsulation replicate` the tag tells you which copy is which.

**Task 3 — Tunnels: header vs payload (4.8.b, 4.8.c, 4.3, 4.1).**

```bash
tshark -r out/edge.pcap -Y "gre || ipv6" -T fields -e frame.number -e ip.src -e ip.dst -e ip.proto -e gre.proto \
  -e ipv6.src -e ipv6.dst -e tcp.dstport | head -4
for f in span-access edge span-lossy; do mkdir -p ids-$f
  suricata -r out/$f.pcap -S visibility.rules -l ids-$f -k none --set vars.address-groups.HOME_NET="[10.0.0.0/8,192.0.2.0/24]"
  echo "== $f"; jq -r 'select(.event_type=="alert") | [.src_ip,.dest_ip,(.dest_port//"-"),(.vlan//[]|tostring),.alert.signature_id] | @tsv' ids-$f/eve.json
done
```

`ip.src` shows two values for one frame (outer and inner header). Rules 9006001/9006002 match only the outer IPv4
**protocol field** — the same information R1's stateless ACL uses to *permit* the tunnels (`permit gre`,
`permit 41`). Rule 9006003 matches the **inner** HTTP request: Suricata decapsulated GRE and found
`/panel.php?cmd=whoami`. That alert's addresses are the inner ones (172.31.0.2 → 172.31.0.1) — link it to the outer
pair by time.

**Task 4 — NetFlow of NAT and tunnels (4.5).**

```bash
mkdir -p flows && nfcapd -p 2055 -w ./flows -D -P $PWD/nfcapd.pid
softflowd -r out/edge.pcap -n 127.0.0.1:2055 -v 9 && sleep 2 && kill "$(cat nfcapd.pid)"
nfdump -R flows -o "fmt:%ts %pr %sap -> %dap %pkt %byt" -O tstart
```

The GRE and 6in4 records show protocol, outer addresses and volume — nothing about `cmd=whoami`. PAT records show
192.0.2.1 for every user; mapping a flow to a user needs R1's NAT translation log or an inside flow exporter.

### Part B — live (GNS3 / EVE-NG / CML)

**Task 5 — Build the network.** Paste [SW1.cfg](configs/final/SW1.cfg) and [R1.cfg](configs/final/R1.cfg). On OUT1
add the loopback addresses and a route to 192.0.2.0/24; enable `net.ipv4.ip_forward`. On DEV66 build the tunnels:

```bash
sudo ip tunnel add gre1 mode gre local 10.0.10.66 remote 203.0.113.5 ttl 64
sudo ip addr add 172.31.0.2/30 dev gre1 && sudo ip link set gre1 up
sudo ip addr add 10.0.10.67/24 dev eth0
sudo ip tunnel add sit1 mode sit local 10.0.10.67 remote 203.0.113.6 ttl 64
sudo ip -6 addr add 2001:db8:66::2/64 dev sit1 && sudo ip link set sit1 up
```

(mirror image on OUT1 with `local 203.0.113.5 remote 192.0.2.66` and `local 203.0.113.6 remote 192.0.2.67`).

**Task 6 — Verify SPAN and NetFlow on IOS.**

```text
SW1# show monitor session 1
R1#  show flow monitor MON-EDGE cache format table
R1#  show flow exporter EXP-SENSOR1 statistics
R1#  show ip nat translations
R1#  show access-lists EDGE-IN
```

On SENSOR1: `sudo ip link set eth1 up promisc on`, `sudo tcpdump -eni eth1 -c 20 vlan` (tags present?), start
Suricata on eth1 and `nfcapd -p 2055 -w /var/cache/nfdump -D`. Generate traffic: PC1 `curl http://198.51.100.80/`,
PC1 `ssh 10.0.99.2`, DEV66 `curl "http://172.31.0.1/panel.php?cmd=whoami"` through the tunnel. Capture on the
R1–OUT1 link in the GUI (the emulator's link capture behaves like a passive TAP).

If your IOSvL2 image rejects `encapsulation replicate` or `monitor session`, use the emulator's link capture on
SW1 Gi0/1 and Gi0/3 instead and note that a real Catalyst would provide the SPAN.

## 9. Verification

| Check | Expected |
|---|---|
| Frame counts | span-access 78, edge 50, span-lossy 62 |
| VLAN tags | 64 frames VLAN 10, 14 frames VLAN 99 |
| SSH duplicates | Same TCP segment on VLAN 10 (TTL 64) and VLAN 99 (TTL 63) |
| Alerts span-access | 9006001, 9006002, 9006003, 9006004 ×2 (one per VLAN copy) |
| Alerts edge | 9006001, 9006002, 9006003 — no 9006004 (internal traffic never reaches the edge) |
| Lossy SPAN | Same alerts, but the HTTP log loses `/sync?host=pc67`; Expert Info shows 4 × "previous segment not captured" |
| NetFlow | 10 flows; GRE and IPv6 (6in4) flows with outer addresses only; users hidden behind 192.0.2.1 |
| IOS | `show monitor session 1` lists VLANs 10,99 both / Gi1/0 replicate; flow cache non-empty |

## 10. Expected Output

Produced while writing the lab (Part A):

```text
$ tshark -r out/span-access.pcap -T fields -e vlan.id | sort | uniq -c
     64 10
     14 99

$ tshark ... -Y "tcp.port==22" ... | head -4
21  10  02:0a:00:0a:17:01  02:0a:00:0a:01:01  10.0.10.23  10.0.99.2   64
22  99  02:0a:00:0a:01:01  02:0a:00:63:02:01  10.0.10.23  10.0.99.2   63
23  99  02:0a:00:63:02:01  02:0a:00:0a:01:01  10.0.99.2   10.0.10.23  64
24  10  02:0a:00:0a:01:01  02:0a:00:0a:17:01  10.0.99.2   10.0.10.23  63

$ tshark -r out/edge.pcap -Y "gre || ipv6" ... | head -2
21  192.0.2.66,172.31.0.2   203.0.113.5,172.31.0.1  47,6  0x0800  80
22  203.0.113.5,172.31.0.1  192.0.2.66,172.31.0.2   47,6  0x0800  40100

$ (alerts)
== span-access
10.0.10.66   203.0.113.5  0    [10]  9006001
10.0.10.23   10.0.99.2    22   [10]  9006004
172.31.0.2   172.31.0.1   80   []    9006003
10.0.10.23   10.0.99.2    22   [99]  9006004
10.0.10.67   203.0.113.6  0    [10]  9006002
== edge
192.0.2.66   203.0.113.5  0    []    9006001
192.0.2.67   203.0.113.6  0    []    9006002
172.31.0.2   172.31.0.1   80   []    9006003
$ jq -r 'select(.event_type=="http")|.http.url' ids-span-lossy/eve.json
/
/
/panel.php?cmd=whoami

$ nfdump -R flows -o "fmt:%ts %pr %sap -> %dap %pkt %byt" -O tstart   (abridged)
2027-01-26 10:59:59.920 TCP          192.0.2.1:1024  ->    198.51.100.80:80           6      395
2027-01-26 11:00:02.992 TCP          192.0.2.1:1025  ->    198.51.100.80:80           6      395
2027-01-26 11:00:56.170 GRE         192.0.2.66:0     ->      203.0.113.5:0            6      518
2027-01-26 11:01:26.242 IPv6        192.0.2.67:0     ->      203.0.113.6:0            6      650
2027-01-26 11:02:26.314 TCP          192.0.2.1:1026  ->    198.51.100.81:443          6      273
```

Representative IOS output (Part B):

```text
SW1# show monitor session 1
Session 1
---------
Type                     : Local Session
Source VLANs             :
    Both                 : 10,99
Destination Ports        : Gi1/0
    Encapsulation        : Replicate
          Ingress        : Disabled

R1# show flow monitor MON-EDGE cache format table
IPV4 SRC ADDR    IPV4 DST ADDR    TRNS SRC PORT  TRNS DST PORT  INTF INPUT  IP PROT  tcp flags  bytes long  pkts long
192.0.2.66       203.0.113.5                  0              0  Gi0/1             47  0x00             518          6
```

## 11. Troubleshooting Scenarios

**Fault 1 — "The sensor is missing a third of the traffic."**

- *Break it:* analyse `span-lossy.pcap` (generated) — or in the live lab add `monitor session 1 source interface
  Gi0/0 both` so a 1 Gb/s routed uplink plus two VLANs feed one 1 Gb/s SPAN port, then load it with `iperf3`.
- *Symptoms (measured offline):* 62 of 78 frames; Expert Info `Previous segment(s) not captured` ×4; Suricata's HTTP
  log loses the `/sync?host=pc67` transaction (the alerts survived only because each was in a single packet).
- *Diagnose:* `show interfaces Gi1/0` output drops on the SPAN destination; compare `-z conv,tcp` packet counts in
  each direction.
- *Fix:* monitor fewer sources, use a TAP or a packet broker, or a faster destination port; document loss as a
  visibility gap.

**Fault 2 — "Our edge IDS says 192.0.2.1 attacked the Internet — which PC was it?"**

- *Root cause:* PAT; the edge sees one address for all users (ports 1024, 1025, 1026 …).
- *Fix:* correlate with R1's NAT records (`ip nat log translations syslog`) or keep an inside sensor/flow exporter;
  never close an edge alert as "unknown internal host".

**Fault 3 — "The ACL permits the tunnels, so they must be safe."**

- *Reproduce:* `show access-lists EDGE-IN` shows hits on `permit gre any host 192.0.2.66`.
- *Root cause:* a stateless packet filter decides on outer headers only (4.3). Anything can ride inside GRE/6in4 —
  here a command injection, invisible to the ACL and to NetFlow.
- *Fix:* remove the tunnel permits or terminate tunnels on a device that inspects the inner traffic; keep DPI rules
  that decapsulate (Suricata does GRE, IP-in-IP, 6in4, VXLAN, Teredo by default).

**Fault 4 — "Every SSH alert is doubled."** Two monitored VLANs plus routing on SW1 = two copies. Keep VLAN-aware
flow tracking (Suricata's default `vlan.use-for-tracking: true`) and deduplicate by five-tuple + time in reports, or
SPAN only the access VLAN.

## 12. Final Solution

Recommendation with evidence: keep the access-layer SPAN for **internal** visibility (east-west SSH to management,
real user addresses, VLAN context) and add the edge **TAP** for complete, lossless Internet traffic with NAT-applied
addresses; export Flexible NetFlow from R1 for long-term volume history; remove the GRE/6in4 permits from
`EDGE-IN` (or move tunnels behind an inspecting firewall). Final device configs:
[R1.cfg](configs/final/R1.cfg), [SW1.cfg](configs/final/SW1.cfg); sensor rules:
[visibility.rules](configs/visibility.rules).

| Finding | Access SPAN | Edge TAP | NetFlow (R1) |
|---|---|---|---|
| User → management SSH | Yes (×2) | No | No (internal) |
| Which user browsed | Yes (10.0.10.21/.22) | No (192.0.2.1) | No |
| GRE / 6in4 exists | Yes | Yes | Yes |
| Command inside GRE | Yes (DPI) | Yes (DPI) | No |
| Complete under load | No (SPAN drops) | Yes | Yes (sampled/aggregated) |

## 13. Lessons Learned

- Sensor position decides which addresses you see; NAT and proxies move identity out of edge data.
- SPAN of several VLANs duplicates routed traffic; tags (`encapsulation replicate`) tell the copies apart.
- Tunnels defeat header-based controls and flow data; only decapsulating DPI sees inside.
- A SPAN can drop silently under load; a TAP cannot be oversubscribed by design.
- Write the visibility matrix before buying sensors — and repeat it after every network change.

## 14. Cleanup and Reset

```bash
# analysis VM
pkill -F nfcapd.pid 2>/dev/null || true; rm -rf out ids-* flows
# DEV66 / OUT1
sudo ip tunnel del gre1; sudo ip tunnel del sit1; sudo ip addr del 10.0.10.67/24 dev eth0
```

```text
SW1(config)# no monitor session 1
R1(config)#  interface GigabitEthernet0/0
R1(config-if)# no ip flow monitor MON-EDGE input
R1(config-if)# no ip flow monitor MON-EDGE output
```

Or stop the project and revert all nodes to their initial state / delete the GNS3, EVE-NG or CML lab.
