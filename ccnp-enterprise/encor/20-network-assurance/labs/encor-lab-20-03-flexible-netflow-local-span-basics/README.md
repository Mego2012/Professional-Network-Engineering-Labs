# Lab 20-03 — Flexible NetFlow and Local SPAN Basics

**Scope:** Exam — ENCOR 350-401 v1.2 (4.2 configure and verify Flexible NetFlow; 4.3 configure SPAN — local SPAN)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-03-flexible-netflow-local-span-basics` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 105 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Cat8000v 17.9+ (or IOSv), IOSvL2 15.2 (Cat9kv/physical Catalyst is the SPAN reference), Ubuntu collector and monitor, Linux containers — see lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.2, 4.3 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build Flexible NetFlow from its three objects: a **flow record** (match = key fields, collect = non-key fields), a **flow exporter** and a **flow monitor**, and attach the monitor to interfaces.
- Read the local flow cache and explain why one TCP session creates two flows.
- Export NetFlow v9 to nfcapd and query top talkers with nfdump.
- Measure the effect of the active and inactive cache timeouts.
- Configure a local SPAN session (source port, direction, destination port) and capture the mirrored frames with tshark.
- Explain what SPAN shows that NetFlow does not, and what happens to the SPAN destination port.

## 2. Scenario

Users in a small branch complain that "the Internet is slow every afternoon". The router has no
visibility configured. You first want to know **who talks to whom and how much** (NetFlow), and
then, for the top talker only, **what is really inside the packets** (SPAN to a capture host).

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Branch router, Flexible NetFlow | Cat8000v 17.9+ (IOSv 15.9 accepts the same FNF commands used here) | 1 |
| SW1 | Access switch, local SPAN | IOSvL2 15.2; Cat9kv or a physical Catalyst is the reference for SPAN | 1 |
| PC1, PC2 | Users with `iperf3`, `curl` | Alpine/Ubuntu container | 2 |
| SRV1 | `iperf3 -s` and `python3 -m http.server 80` | Alpine/Ubuntu container | 1 |
| COLLECTOR | `nfcapd`/`nfdump` | Ubuntu 22.04/24.04 | 1 |
| MON | `tshark` on a NIC without an IP address | Ubuntu 22.04/24.04 | 1 |

## 4. Topology

```mermaid
flowchart LR
    SRV1["SRV1 10.0.100.10"] -- "10.0.100.0/24 — Gi1 .1" --- R1["R1 Cat8000v<br/>Gi2.10 10.0.10.1 · Gi2.99 10.0.99.1"]
    R1 -- "Gi2 — trunk 10,99 (native 999) — Gi0/0" --- SW1["SW1 IOSvL2<br/>Vlan99 10.0.99.2"]
    SW1 -- "Gi0/1 VLAN 10 (SPAN source)" --- PC1["PC1 10.0.10.11"]
    SW1 -- "Gi0/2 VLAN 10" --- PC2["PC2 10.0.10.12"]
    SW1 -- "Gi0/3 VLAN 99" --- COL["COLLECTOR 10.0.99.50<br/>nfcapd UDP 2055"]
    SW1 -- "Gi1/0 SPAN destination" --- MON["MON (no IP)<br/>tshark"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi1 | 10.0.100.1/24 | Server LAN |
| R1 | Gi2.10 | 10.0.10.1/24 | Users gateway |
| R1 | Gi2.99 | 10.0.99.1/24 | Management, exporter source |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| SW1 | Vlan99 | 10.0.99.2/24 | Management |
| PC1 / PC2 | eth0 | 10.0.10.11 / 10.0.10.12 /24, gw .1 | Users |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | Server |
| COLLECTOR | eth0 | 10.0.99.50/24, gw 10.0.99.1 | NetFlow collector |
| MON | eth0 | none | Capture only |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports (SW1) |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Gi0/1, Gi0/2, trunk Gi0/0 |
| 99 | MGMT | 10.0.99.0/24 | Gi0/3, Gi1/0 (SPAN destination), trunk Gi0/0, SVI |
| 999 | NATIVE-UNUSED | — | trunk native |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Start from addressing, VLANs and the trunk only. Host preparation:

```bash
# SRV1
iperf3 -s -D && python3 -m http.server 80 &
# COLLECTOR
sudo apt install -y nfdump tcpdump && mkdir -p ~/flows && nfcapd -w ~/flows -p 2055 -D
# MON (no IP on eth0)
sudo apt install -y tshark && sudo ip link set eth0 up
```

## 8. Implementation Steps

**Task 1 — Flow record.** On R1 create `FNF-BASIC-REC` with the key fields `match ipv4 protocol`,
`match ipv4 source address`, `match ipv4 destination address`, `match transport source-port`,
`match transport destination-port`, `match interface input`, and the non-key fields `collect
counter bytes long`, `collect counter packets long`, `collect timestamp absolute first|last`.
Check it with `show flow record FNF-BASIC-REC`. (IOS XE also ships predefined records such as
`netflow ipv4 original-input`; `show flow record netflow ipv4 original-input` lists its fields.)

**Task 2 — Monitor with a local cache only.** Create `flow monitor FNF-BASIC-MON` with `record
FNF-BASIC-REC` and no exporter, and apply it with `ip flow monitor FNF-BASIC-MON input` on Gi2.10
and Gi1. Generate traffic: PC1 `iperf3 -c 10.0.100.10 -t 120`, PC2 `curl -s http://10.0.100.10/ >
/dev/null` a few times. Then:

```text
show flow interface
show flow monitor FNF-BASIC-MON cache format table
show flow monitor FNF-BASIC-MON statistics
```

Identify the two flows of the iperf3 session (PC1→SRV1 entering Gi2.10, SRV1→PC1 entering Gi1)
and explain why there are two: a flow is **unidirectional** and the monitor is applied **input**
on both interfaces.

**Task 3 — Exporter.** Create `flow exporter FNF-BASIC-EXP` (destination 10.0.99.50, source
Gi2.99, `transport udp 2055`, `export-protocol netflow-v9`, `template data timeout 60`) and add
`exporter FNF-BASIC-EXP` to the monitor. Verify:

```text
show flow exporter FNF-BASIC-EXP
show flow exporter FNF-BASIC-EXP statistics
show flow monitor FNF-BASIC-MON
```

On the COLLECTOR: `sudo tcpdump -ni eth0 udp port 2055 -c 5` shows packets from 10.0.99.1, then

```bash
nfdump -R ~/flows -s ip/bytes -n 5                  # top talkers by bytes
nfdump -R ~/flows -o 'fmt:%ts %sa %da %sp %dp %pr %byt %pkt' 'host 10.0.10.11'
```

**Task 4 — Cache timeouts.** Note the defaults in `show flow monitor FNF-BASIC-MON` (active 1800 s,
inactive 15 s). Start a 5-minute `iperf3` from PC2 and watch nfdump: with the default active
timeout nothing for that long flow appears until the flow ends. Set `cache timeout active 60` and
`cache timeout inactive 15` and repeat: records now arrive every minute. Write one sentence on why
60 s is a common production value.

**Task 5 — Answer the business question.** Using only NetFlow data, record in a table: top source
host, top destination, protocol/port, bytes. Expected: PC1 → 10.0.100.10 TCP/5201 (iperf3).

**Task 6 — Local SPAN.** On SW1 mirror the top talker's port:

```text
monitor session 1 source interface GigabitEthernet0/1 both
monitor session 1 destination interface GigabitEthernet1/0
```

Verify with `show monitor session 1 detail`. On MON run `sudo tshark -i eth0 -f "host 10.0.10.11"
-c 20` while PC1 runs iperf3 and `ping 10.0.100.10`. You now see TCP window sizes, retransmissions
and ICMP payloads — detail NetFlow never had.

**Task 7 — Direction and source type.** Change the source to `rx` only (`no monitor session 1
source interface GigabitEthernet0/1` then `monitor session 1 source interface GigabitEthernet0/1
rx`) and confirm in tshark that only frames sent *by* PC1 appear. Then replace it with a VLAN
source: `monitor session 1 source vlan 10 rx` — PC1 and PC2 traffic entering the VLAN is mirrored.

**Task 8 — The destination port is not a normal port.** Give MON a temporary address
(`sudo ip addr add 10.0.99.60/24 dev eth0`) and ping 10.0.99.1: it fails while the session is
active because a SPAN destination does not forward normal traffic (it accepts no ingress unless
`ingress` is configured on platforms that support it). Remove the address afterwards. Restore the
final session (`source interface GigabitEthernet0/1 both`).

## 9. Verification

| Command | What it proves |
|---|---|
| `show flow record FNF-BASIC-REC` | Key (match) and non-key (collect) fields as designed |
| `show flow interface` | Monitor applied input on Gi1 and Gi2.10 |
| `show flow monitor FNF-BASIC-MON cache format table` | Flows exist with per-flow byte/packet counters |
| `show flow monitor FNF-BASIC-MON` | Record, exporter and timeouts (active 60, inactive 15) |
| `show flow exporter FNF-BASIC-EXP statistics` | Records and templates sent to 10.0.99.50:2055 |
| `nfdump -R ~/flows -s ip/bytes` | Collector decodes v9 data; top talker identified |
| `show monitor session 1 detail` (SW1) | Source port/VLAN, direction and destination as configured |
| `tshark -i eth0` on MON | Mirrored frames from PC1 visible |

## 10. Expected Output

Representative output; counters will differ.

```text
R1# show flow monitor FNF-BASIC-MON cache format table
Cache type:                               Normal (Platform cache)
Cache size:                                 200000
Current entries:                                 4
High Watermark:                                  6

IPV4 SRC ADDR    IPV4 DST ADDR    TRNS SRC PORT  TRNS DST PORT  INTF INPUT  IP PROT  bytes long  pkts long
===============  ===============  =============  =============  ==========  =======  ==========  =========
10.0.10.11       10.0.100.10              43822           5201  Gi2.10            6   613402880     405120
10.0.100.10      10.0.10.11                5201          43822  Gi1               6     8642316     162344
10.0.10.12       10.0.100.10              51290             80  Gi2.10            6        1220         13
10.0.100.10      10.0.10.12                  80          51290  Gi1               6       11458         11
```

```text
R1# show flow exporter FNF-BASIC-EXP statistics
Flow Exporter FNF-BASIC-EXP:
  Packet send statistics (last cleared 00:09:12 ago):
    Successfully sent:         61                    (69820 bytes)

  Client send statistics:
    Client: Flow Monitor FNF-BASIC-MON
      Records added:           38
        - sent:                38
      Bytes added:             2128
        - sent:                2128
```

```text
SW1# show monitor session 1 detail
Session 1
---------
Type                     : Local Session
Description              : -
Source Ports             :
    RX Only              : None
    TX Only              : None
    Both                 : Gi0/1
Source VLANs             :
    RX Only              : None
Destination Ports        : Gi1/0
    Encapsulation        : Native
          Ingress        : Disabled
```

## 11. Troubleshooting Scenarios

**Fault A — Upload flows missing, download flows counted twice**

- *Break it:* on Gi2.10 replace `ip flow monitor FNF-BASIC-MON input` with `ip flow monitor FNF-BASIC-MON output`.
- *Symptoms:* PC → SRV1 flows disappear from the cache (they enter Gi2.10, which no longer monitors input, and leave Gi1, which monitors only input); SRV1 → PC traffic is recorded twice (input on Gi1 and output on Gi2.10), so nfdump totals for downloads double.
- *Diagnose:* `show flow interface` shows the direction per interface; compare with the expected traffic direction and the byte counts in iperf3's own report.
- *Fix:* apply the monitor `input` on both interfaces (or input and output on a single interface), so every packet is counted exactly once.

**Fault B — Exporter sends, collector shows nothing**

- *Break it:* change `transport udp 2055` to `transport udp 9996`.
- *Symptoms:* exporter statistics increase; `nfdump` finds no new files' records.
- *Diagnose:* `sudo tcpdump -ni eth0 udp` on the COLLECTOR shows packets to port 9996.
- *Fix:* match the exporter and collector ports. Also check the exporter source has a route to the collector.

**Fault C — Nothing in tshark**

- *Break it:* set the session destination to Gi0/2 (PC2) by mistake, or configure the source as Gi0/2 while the top talker is on Gi0/1.
- *Symptoms:* MON receives nothing, or PC2 loses connectivity (its port became a SPAN destination).
- *Diagnose:* `show monitor session 1 detail`, `show interfaces status` (destination ports show `monitoring`).
- *Fix:* `no monitor session 1`, re-create it with the right source and destination.

## 12. Final Solution

R1 records every IPv4 flow entering the user and server interfaces with the 5-tuple and input
interface, keeps per-flow byte/packet counters and timestamps, and exports NetFlow v9 to
10.0.99.50:2055 with a 60-second active timeout. SW1 mirrors PC1's port in both directions to
MON. Configs: [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Record = what makes a flow unique (match) + what you measure (collect); monitor = cache + record + exporters; exporter = where and how to send.
- Flows are unidirectional; apply monitors so each packet is counted once.
- Default active timeout (30 min) hides long flows; tune it.
- NetFlow answers who/what/how much; SPAN answers what exactly — use NetFlow to choose what to mirror.
- A SPAN destination port stops being a normal switch port.

## 14. Cleanup and Reset

1. R1: `no ip flow monitor FNF-BASIC-MON input` on Gi1 and Gi2.10, then `no flow monitor FNF-BASIC-MON`, `no flow exporter FNF-BASIC-EXP`, `no flow record FNF-BASIC-REC` (in that order — objects in use cannot be deleted).
2. SW1: `no monitor session 1`.
3. COLLECTOR: `pkill nfcapd`, `rm -rf ~/flows`. MON: `sudo ip addr flush dev eth0`. SRV1: stop `iperf3` and `http.server`.
4. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-03-flexible-netflow-local-span-basics --replace`. CML: Stop → Wipe → Delete.
