# Lab 03-04 — Frame Forwarding Prediction and Unknown-Unicast Flooding Investigation

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-03-04-unknown-unicast-flooding-analysis` |
| Track / Module | CCNA — [03 Ethernet and Switching](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (6 nodes: needs a paid CML licence); Packet Tracer for Tasks 1–2 only |
| Requirements | 2 x Cisco IOSvL2 15.2 + 1 x IOSv 15.9 (CML licence or own images; CML-Free uses IOL but allows only 5 nodes); free Debian/Ubuntu containers; Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.13 (a, b, c, d) |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Predict, for four kinds of frames, exactly which ports each switch forwards them out of, and prove the prediction with MAC-table lookups, interface counters and captures.
- Reproduce a real unknown-unicast flooding incident caused by a mismatch between the router's ARP timeout (4 hours) and the switches' MAC aging time (5 minutes).
- Measure the flood: which hosts receive frames that are not addressed to them, at what rate, and from when.
- Compare three remedies (ARP timeout, static MAC entries, a chatty host) and justify one.
- Handle two related frame-switching faults: a static MAC entry that blackholes a moved host, and storm control that drops legitimate unicast.

## 2. Scenario

The security team complains that a laptop on floor 1 (SNIF1) "can see the telemetry stream" that a sender in
VLAN 10 sends through R1 to a collector in the server room (LOG1). Nobody configured a SPAN session and the
laptop is not in the collector's path. You must prove *why* a switch delivers someone else's unicast frames to
the laptop, how often it happens, and fix it without breaking the collector.

LOG1 is a typical receive-only device: it listens on UDP 5514 and never sends anything after answering the
router's first ARP request.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| SW1 | Access switch, floor 1 | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| SW2 | Access switch, server room | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| R1 | Gateway for VLAN 10 and VLAN 30 | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SRC1 | Telemetry sender (VLAN 10) | Debian/Ubuntu container | PC-PT | 1 |
| SNIF1 | Bystander host, capture point (VLAN 30) | Debian/Ubuntu container | PC-PT | 1 |
| LOG1 | Silent UDP collector (VLAN 30) | Debian/Ubuntu container | Server-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 (2) and IOSv 15.9 (1) — licensed Cisco images included with CML; CML-Free substitutes IOL-L2/IOL but runs only 5 nodes, so this 6-node lab needs a paid CML licence, GNS3 or EVE-NG.
- Linux containers (free): `apt install tcpdump netcat-openbsd iproute2`.
- Wireshark (free) on the emulator host.
- **Packet Tracer** (free): Tasks 1 and 2 (prediction and verification with Simulation mode) work with 2960 switches and PCs; the flooding measurement needs Linux tools and real aging behaviour, so do Tasks 3–6 in an emulator.
- **Packet Tracer interface mapping:** use `Gi0/1` as the trunk and `Fa0/1`–`Fa0/5` for the other ports.

## 4. Topology

```mermaid
flowchart LR
    SRC1["SRC1<br/>192.168.10.11<br/>VLAN 10"] -- "eth0 — Gi0/3" --- SW1
    R1["R1<br/>Gi0/1 192.168.10.1 · MAC 5254.0000.1001<br/>Gi0/0 192.168.30.1 · MAC 5254.0000.3001"] -- "Gi0/1 — Gi0/2 (VLAN 10)" --- SW1
    R1 -- "Gi0/0 — Gi0/1 (VLAN 30)" --- SW1["SW1"]
    SNIF1["SNIF1<br/>192.168.30.21<br/>VLAN 30"] -- "eth0 — Gi1/0" --- SW1
    SW1 == "Gi0/0 — 802.1Q trunk, native 999, allowed 10,30,99 — Gi0/0" === SW2["SW2"]
    SW2 -- "Gi0/1 — eth0 (VLAN 30)" --- LOG1["LOG1<br/>192.168.30.50<br/>MAC 5254.0000.3050<br/>UDP 5514, silent"]
    SW2 -. "Gi0/2 spare (Task 6)" .- LOG1
```

Traffic of interest: SRC1 → R1 (VLAN 10) → R1 routes → R1 Gi0/0 → SW1 → trunk → SW2 → LOG1 (VLAN 30).

## 5. IP Addressing Table

| Device | Interface | IPv4 address | MAC address | Default gateway | Description |
|---|---|---|---|---|---|
| R1 | Gi0/1 | 192.168.10.1/24 | 5254.0000.1001 | — | VLAN 10 gateway |
| R1 | Gi0/0 | 192.168.30.1/24 | 5254.0000.3001 | — | VLAN 30 gateway |
| SRC1 | eth0 | 192.168.10.11/24 | 52:54:00:00:10:11 | 192.168.10.1 | Telemetry sender |
| SNIF1 | eth0 | 192.168.30.21/24 | 52:54:00:00:30:21 | 192.168.30.1 | Bystander |
| LOG1 | eth0 | 192.168.30.50/24 | 52:54:00:00:30:50 | 192.168.30.1 | Silent collector |
| SW1 | Vlan99 | 192.168.99.11/24 | — | — | Management (not used in this lab) |
| SW2 | Vlan99 | 192.168.99.12/24 | — | — | Management (not used in this lab) |

Fixed MAC addresses make the expected output predictable. Cisco writes them as `5254.0000.3050`, Linux as `52:54:00:00:30:50`.

## 6. VLAN Table

| VLAN | Name | Subnet | SW1 ports | SW2 ports | Notes |
|---|---|---|---|---|---|
| 10 | USERS | 192.168.10.0/24 | Gi0/2 (R1), Gi0/3 (SRC1) | — | Allowed on trunk |
| 30 | COLLECTORS | 192.168.30.0/24 | Gi0/1 (R1), Gi1/0 (SNIF1) | Gi0/1 (LOG1), Gi0/2 (spare) | The flooding domain |
| 99 | MGMT | 192.168.99.0/24 | SVI | SVI | Allowed on trunk |
| 666 | BLACKHOLE | — | Gi1/1–3 | Gi0/3, Gi1/0–3 | Unused, shutdown |
| 999 | NATIVE-UNUSED | — | trunk native | trunk native | No user traffic |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |

The Linux hosts are configured with the commands in Task 1. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and fix the MAC addresses**

Load the initial configs. On each Linux host set the MAC and address before bringing the link up
(example for LOG1; change the values per the addressing table):

```bash
sudo ip link set eth0 down
sudo ip link set eth0 address 52:54:00:00:30:50
sudo ip link set eth0 up
sudo ip addr add 192.168.30.50/24 dev eth0
sudo ip route add default via 192.168.30.1
sudo sysctl -w net.ipv6.conf.eth0.disable_ipv6=1     # no IPv6 ND chatter from the silent host
```

On LOG1 start the listener so that arriving datagrams are accepted silently (no ICMP port unreachable):

```bash
nc -lku 5514 > /dev/null &
```

**Task 2 — Predict, then prove, frame forwarding**

Fill the prediction table **before** generating any traffic. For each frame write the egress ports on SW1 and on
SW2 (or "dropped"/"not sent"):

| # | Frame | Prediction SW1 | Prediction SW2 |
|---|---|---|---|
| F1 | ARP request (broadcast) from SNIF1 for 192.168.30.1 | ? | ? |
| F2 | ARP reply from R1 Gi0/0 to SNIF1 (known unicast) | ? | ? |
| F3 | Ping from SNIF1 to LOG1 after both are learned | ? | ? |
| F4 | A frame to LOG1's MAC when no switch has learned it | ? | ? |

Then prove each row:

```text
SW1# clear mac address-table dynamic
SW2# clear mac address-table dynamic
SW1# clear counters
SW2# clear counters
```

On SNIF1 run `ping -c 3 192.168.30.1` (F1, F2), then `ping -c 3 192.168.30.50` (F3), and check:

```text
SW1# show mac address-table vlan 30
SW1# show mac address-table address 5254.0000.3050
SW2# show mac address-table address 5254.0000.3050
SW1# show interfaces GigabitEthernet0/0 counters
SW2# show interfaces GigabitEthernet0/2 counters
```

Rules to confirm with the evidence:

- **Broadcast** (F1) leaves every port in the *same VLAN* except the one it came in on, including the trunk
  (tagged 30) — never a VLAN 10 port. On SW2 it reaches Gi0/1 and the spare port Gi0/2 (if it is up).
- **Known unicast** (F2, F3) leaves exactly one port: the one in the MAC table entry for that VLAN. A MAC learned
  on the trunk (`Gi0/0` on SW1 for LOG1) means "send it across the trunk"; the next switch makes its own lookup.
- **Unknown unicast** (F4) is flooded exactly like a broadcast. You will produce F4 in Task 3.
- The source MAC of every frame is learned on the ingress port **and VLAN**; the same MAC can appear in two VLANs as two entries.

The `OutUcastPkts` counter of SW2 Gi0/2 (an empty VLAN 30 port) must not increase during F3; `OutBcastPkts`
increases during F1.

**Task 3 — Reproduce the flooding incident**

To avoid waiting five minutes per test, shorten aging for VLAN 30 on both switches **for the lab only**:

```text
SW1(config)# mac address-table aging-time 60 vlan 30
SW2(config)# mac address-table aging-time 60 vlan 30
```

Start the telemetry stream on SRC1 (five datagrams per second toward LOG1):

```bash
while true; do echo "sample $(date +%s)" | nc -u -w0 192.168.30.50 5514; sleep 0.2; done
```

R1 resolves LOG1 with ARP once; LOG1 answers once and then stays silent. Watch the tables:

```text
R1# show ip arp 192.168.30.50
SW2# show mac address-table address 5254.0000.3050
SW2# show mac address-table aging-time
```

After the aging time, the MAC entry disappears on both switches while R1's ARP entry (age in minutes, timeout
4 hours) is still valid. R1 keeps sending unicast frames to 5254.0000.3050 — which is now an unknown destination.

**Task 4 — Measure the flood**

On SNIF1:

```bash
sudo tcpdump -n -e -i eth0 udp port 5514 -c 20
```

On the switches, sample the counters twice, 10 seconds apart:

```text
SW1# show interfaces GigabitEthernet1/0 counters
SW2# show interfaces GigabitEthernet0/2 counters
```

Record: the time between the last ARP exchange and the first flooded frame (should equal the MAC aging time),
the rate of flooded frames on SNIF1 (about 5 per second), and which ports carry them (SW1 Gi1/0, SW1 Gi0/0 trunk,
SW2 Gi0/1 and Gi0/2). Explain in one sentence why SNIF1's NIC passes the frames to tcpdump (promiscuous capture)
while a normal application on SNIF1 never sees them (the destination MAC is not SNIF1's).

**Task 5 — Compare three remedies, apply one**

Try each remedy separately, then remove it, and record whether flooding stops and what it costs:

| Remedy | Commands | Stops flooding? | Side effects to note |
|---|---|---|---|
| A. ARP timeout shorter than MAC aging | `R1(config)# interface Gi0/0` → `arp timeout 50` (lab aging 60 s) | ? | Extra ARP traffic on the VLAN, configured per gateway interface |
| B. Static MAC entries | `SW2(config)# mac address-table static 5254.0000.3050 vlan 30 interface Gi0/1` and on SW1 `... interface Gi0/0` | ? | Must be updated whenever the host moves (Task 6) |
| C. Make the host talk | on LOG1: `while true; do ping -c1 -W1 192.168.30.1 >/dev/null; sleep 30; done &` | ? | Depends on every silent device being changed |

Adopt remedy A for production: remove the lab aging values (`no mac address-table aging-time 60 vlan 30`), so
the switches age at the default 300 s, and set R1 Gi0/0 to `arp timeout 240`. The final configs show this
state. When R1 refreshes the entry, LOG1 answers the ARP request and both switches relearn its MAC before
it can age out.

**Task 6 — MAC move**

Move LOG1's cable from SW2 Gi0/1 to Gi0/2 (in GNS3/EVE-NG delete the link and reconnect; in CML change the link).
LOG1 is silent, so the switches still point to Gi0/1 until the entry ages or LOG1 sends. Force one frame from
LOG1 (`ping -c1 192.168.30.1`) and check:

```text
SW2# show mac address-table address 5254.0000.3050
SW2# show mac address-table notification change history
```

The entry moves to Gi0/2 immediately because the switch relearns the source MAC on the new port. Then repeat with
remedy B still configured and observe that a **static** entry does not move (Fault B).

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show mac address-table vlan 30` | SW1, SW2 | Which MACs are learned on which port in VLAN 30; trunk-learned entries point at Gi0/0 |
| `show mac address-table address 5254.0000.3050` | SW1, SW2 | Whether LOG1 is a known destination (empty output = unknown, will be flooded) |
| `show mac address-table aging-time` | SW1, SW2 | Global 300 s and any per-VLAN value |
| `show ip arp 192.168.30.50` | R1 | The router still has a valid ARP entry while the switches do not |
| `show interfaces Gi0/0 \| include ARP` | R1 | `ARP Timeout 04:00:00` initially, `00:04:00` after the fix |
| `show interfaces GigabitEthernet1/0 counters` | SW1 | `OutUcastPkts` on the bystander port grows only while flooding |
| `tcpdump -n -e -i eth0 udp port 5514` | SNIF1 | Frames to `52:54:00:00:30:50` reach a port that is not LOG1's |
| `show mac address-table notification change history` | SW2 | The MAC move from Gi0/1 to Gi0/2 |

## 10. Expected Output

Representative output (counters, ages and timings will differ).

During the incident — R1 still knows LOG1, the switch does not:

```text
R1# show ip arp 192.168.30.50
Protocol  Address          Age (min)  Hardware Addr   Type   Interface
Internet  192.168.30.50           3   5254.0000.3050  ARPA   GigabitEthernet0/0

SW2# show mac address-table address 5254.0000.3050
          Mac Address Table
-------------------------------------------

Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
SW2#
```

```text
SNIF1$ sudo tcpdump -n -e -i eth0 udp port 5514 -c 3
10:41:07.101 52:54:00:00:30:01 > 52:54:00:00:30:50, ethertype IPv4 (0x0800), length 59: 192.168.10.11.51122 > 192.168.30.50.5514: UDP, length 17
10:41:07.302 52:54:00:00:30:01 > 52:54:00:00:30:50, ethertype IPv4 (0x0800), length 59: 192.168.10.11.40381 > 192.168.30.50.5514: UDP, length 17
10:41:07.503 52:54:00:00:30:01 > 52:54:00:00:30:50, ethertype IPv4 (0x0800), length 59: 192.168.10.11.58007 > 192.168.30.50.5514: UDP, length 17
```

The source MAC is R1 Gi0/0 (the frame was routed) and the destination is LOG1 — yet SNIF1 receives it.

After the fix — both tables agree:

```text
R1# show interfaces GigabitEthernet0/0 | include ARP
  Encapsulation ARPA, loopback not set
  ARP type: ARPA, ARP Timeout 00:04:00

SW2# show mac address-table address 5254.0000.3050
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  30    5254.0000.3050    DYNAMIC     Gi0/1
Total Mac Addresses for this criterion: 1
```

```text
SW1# show mac address-table vlan 30
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  30    5254.0000.3001    DYNAMIC     Gi0/1
  30    5254.0000.3021    DYNAMIC     Gi1/0
  30    5254.0000.3050    DYNAMIC     Gi0/0
Total Mac Addresses for this criterion: 3
```

## 11. Troubleshooting Scenarios

**Fault A — ARP timeout longer than MAC aging (the incident)**

- *Break it:* the initial state; or remove `arp timeout 240` from R1 Gi0/0.
- *Symptoms:* bystanders in VLAN 30 capture frames for LOG1 starting one aging interval after the last frame from LOG1; output unicast counters grow on every VLAN 30 port and on the trunk.
- *Diagnose:* `show ip arp 192.168.30.50` (valid) versus `show mac address-table address 5254.0000.3050` (missing) on the switches in the path.
- *Root cause:* asymmetric traffic toward a receive-only host: the router has no reason to re-ARP for 4 hours, the switches forget the MAC after 5 minutes, and an unknown unicast is flooded.
- *Fix:* `arp timeout` on the gateway interface below the MAC aging time (or the alternatives of Task 5).

**Fault B — Static MAC entry left after a host move**

- *Break it:* configure remedy B on SW2 (`... interface Gi0/1`), then move LOG1 to Gi0/2.
- *Symptoms:* LOG1 receives nothing at all; no flooding either; `ping` from LOG1 to R1 works (outgoing frames are fine).
- *Diagnose:* `show mac address-table static address 5254.0000.3050` still lists Gi0/1; `show mac address-table notification change history` shows no move.
- *Root cause:* static entries are not relearned; frames are forwarded out the old, now empty port.
- *Fix:* `no mac address-table static 5254.0000.3050 vlan 30 interface Gi0/1` (and update or remove the SW1 entry).

**Fault C — Storm control "to stop the flooding" drops legitimate unicast**

- *Break it:* on SW1 Gi0/0 `storm-control unicast level 1.00`.
- *Symptoms:* bursts of normal unicast across the trunk (for example a file copy between VLAN 10 hosts on different switches) are dropped; `show storm-control Gi0/0 unicast` shows the port in the *Blocking* state during bursts.
- *Diagnose:* `show storm-control`, `show interfaces Gi0/0 counters errors`, `show logging | include STORM`.
- *Root cause:* storm control measures **all** unicast, known or unknown; it cannot tell flooded frames from normal ones.
- *Fix:* `no storm-control unicast level`; fix the cause of the flooding instead. Some Catalyst platforms offer `switchport block unicast` to stop unknown-unicast flooding out a specific port; check that your image supports it before relying on it.

## 12. Final Solution

Both switches keep the default 300-second MAC aging and log MAC table changes. R1 uses `arp timeout 240` on its
VLAN 30 interface, so it re-resolves LOG1 before either switch can age the MAC out, and frames to the collector
are always known unicast. Configs: [SW1.cfg](configs/final/SW1.cfg) · [SW2.cfg](configs/final/SW2.cfg) ·
[R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- A switch forwards a known unicast out one port, floods broadcasts **and** unknown unicasts within the VLAN, and never forwards a frame back out its ingress port.
- Every switch in a path decides on its own table; a MAC learned on a trunk only says "somewhere behind that link".
- Silent receivers (syslog/NetFlow collectors, backup targets, some printers) plus a gateway ARP timeout longer than MAC aging is the classic cause of unexplained unicast flooding.
- Flooding is a confidentiality problem as well as a bandwidth one: any host in the VLAN can capture the traffic.
- Static MAC entries trade flooding for a maintenance burden; they silently blackhole a host that moves.

> **ملاحظة:** عندما ينتهي عمر عنوان MAC في جدول المحوّل بينما يبقى إدخال ARP صالحاً في الموجّه، تُغرَق الإطارات الأحادية (unknown unicast) إلى كل منافذ الـ VLAN.

### References

- Cisco — Unicast flooding in switched campus networks: <https://www.cisco.com/c/en/us/support/docs/switches/catalyst-6000-series-switches/23563-143.html>
- IEEE 802.1Q bridging (learning and filtering database): <https://standards.ieee.org/ieee/802.1Q/10323/>

## 14. Cleanup and Reset

1. **Stop the traffic** on SRC1 (Ctrl+C) and the listener on LOG1 (`pkill nc`).
2. **Remove lab-only settings** if you stop before the end: `no mac address-table aging-time 60 vlan 30`,
   `no mac address-table static 5254.0000.3050 vlan 30 interface <port>` and `no storm-control unicast level`
   on the switches, and `no arp timeout` on R1 Gi0/0 to return to the initial incident.
3. **Move LOG1 back** to SW2 Gi0/1 so the topology matches lab.yaml.
4. **Reset the devices:** `write erase` and `reload` (answer `no` to *Save?*), `delete flash:vlan.dat` on the
   switches, then paste [configs/initial](configs/initial/).
5. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
