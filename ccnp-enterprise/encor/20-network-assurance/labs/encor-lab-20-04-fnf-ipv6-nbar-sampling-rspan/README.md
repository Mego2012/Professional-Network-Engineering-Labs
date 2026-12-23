# Lab 20-04 — Flexible NetFlow at the WAN Edge (IPv4 + IPv6, NBAR, IPFIX, Sampling) and RSPAN

**Scope:** Exam — ENCOR 350-401 v1.2 (4.2 configure and verify Flexible NetFlow; 4.3 configure SPAN/RSPAN/ERSPAN — RSPAN)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-04-fnf-ipv6-nbar-sampling-rspan` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Cat8000v 17.9+ (NBAR), IOSv 15.9, IOSvL2 15.2 ×2 (Cat9kv/physical Catalyst is the RSPAN reference), Ubuntu collector/monitor, Linux containers — 9 nodes, see lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.2, 4.3 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Design custom Flexible NetFlow records for IPv4 (with the NBAR `application name` key) and IPv6.
- Monitor both directions on a single WAN interface so each packet is counted once.
- Export IPFIX (UDP 4739) with the application option table so the collector can name applications.
- Configure a random 1-in-10 sampler, attach it to a monitor and quantify the sampling error.
- Sort the cache to find top talkers on the router itself.
- Configure RSPAN: a `remote-span` VLAN, a source session on one switch and a destination session on another, with trunk pruning that keeps the RSPAN VLAN off the router link.

## 2. Scenario

The branch has added IPv6 and the security team wants **application-level** flow records for both
address families at the Internet edge, exported in a standards-based format (IPFIX) to their
collector. The capacity team wants a cheaper, sampled view of the user LAN. Separately, the
security analyst sits on the other access switch and needs a live copy of one user's traffic
without walking to the wiring closet.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Internet edge, FNF, NBAR | Cat8000v 17.9+ | 1 |
| ISP | Simulated provider | IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| ASW1, ASW2 | Access switches, RSPAN source/destination | IOSvL2 15.2 (Cat9kv/physical Catalyst for reliable RSPAN) | 2 |
| PC1, PC2 | Users (`iperf3`, `curl`, `dig`) | Alpine/Ubuntu container | 2 |
| INET | Internet services: `iperf3 -s`, HTTP, DNS | Alpine/Ubuntu container | 1 |
| COLLECTOR | `nfcapd -p 4739` | Ubuntu 22.04/24.04 | 1 |
| MON | `tshark` | Ubuntu 22.04/24.04 | 1 |

## 4. Topology

```mermaid
flowchart LR
    INET["INET<br/>192.0.2.10 · 2001:db8:c0:2::10"] -- "192.0.2.0/24" --- ISP["ISP IOSv<br/>Gi0/1 .1 · Gi0/0 203.0.113.2"]
    ISP -- "203.0.113.0/30 · 2001:db8:ffff:1::/64" --- R1["R1 Cat8000v<br/>Gi1 203.0.113.1 (FNF in+out)<br/>Gi2.10 10.0.10.1 (sampled) · Gi2.99 10.0.99.1"]
    R1 -- "Gi2 — trunk 10,99 — Gi0/0" --- ASW1["ASW1<br/>Vlan99 .3<br/>RSPAN source"]
    ASW1 -- "Gi0/1 — trunk 10,99,900 — Gi0/0" --- ASW2["ASW2<br/>Vlan99 .4<br/>RSPAN destination"]
    ASW1 -- "Gi0/2 VLAN 10" --- PC1["PC1 .11"]
    ASW1 -- "Gi0/3 VLAN 10" --- PC2["PC2 .12"]
    ASW2 -- "Gi0/1" --- MON["MON (no IP)"]
    ASW2 -- "Gi0/2 VLAN 99" --- COL["COLLECTOR 10.0.99.50<br/>IPFIX UDP 4739"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi1 | 203.0.113.1/30 | 2001:db8:ffff:1::1/64 | WAN |
| R1 | Gi2.10 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | Users (SLAAC) |
| R1 | Gi2.99 | 10.0.99.1/24 | — | Management, exporter source |
| ISP | Gi0/0 | 203.0.113.2/30 | 2001:db8:ffff:1::2/64 | to R1 |
| ISP | Gi0/1 | 192.0.2.1/24 | 2001:db8:c0:2::1/64 | INET segment |
| INET | eth0 | 192.0.2.10/24 | 2001:db8:c0:2::10/64 | Internet services |
| ASW1 / ASW2 | Vlan99 | 10.0.99.3 / 10.0.99.4 /24 | — | Management |
| PC1 / PC2 | eth0 | 10.0.10.11 / .12 /24 | SLAAC (or ::11 / ::12) | Users |
| COLLECTOR | eth0 | 10.0.99.50/24 | — | IPFIX collector |
| MON | eth0 | none | none | Capture only |

## 6. VLAN Table

| VLAN | Name | Subnet | ASW1 ports | ASW2 ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Gi0/2, Gi0/3, trunks | trunk |
| 99 | MGMT | 10.0.99.0/24 | trunks, SVI | Gi0/1, Gi0/2, trunk, SVI |
| 900 | RSPAN-PC1 (`remote-span`) | — (no hosts, no SVI) | trunk Gi0/1 only | trunk Gi0/0 |
| 999 | NATIVE-UNUSED | — | trunk native | trunk native |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

Start from addressing, trunks and routing. Host preparation:

```bash
# INET
iperf3 -s -D; python3 -m http.server 80 &        # add dnsmasq if you want DNS flows
# COLLECTOR
sudo apt install -y nfdump && mkdir -p ~/ipfix && nfcapd -w ~/ipfix -p 4739 -D
# MON
sudo apt install -y tshark && sudo ip link set eth0 up
```

## 8. Implementation Steps

**Task 1 — Design the records.** Before typing, fill in a table: for each record, which fields are
key (`match`) and which are non-key (`collect`), and why. Then configure `FNF-V4-APP-REC` (IPv4
5-tuple, `match interface input`, `match application name`; collect output interface, byte/packet
counters, first/last timestamps) and `FNF-V6-REC` (IPv6 5-tuple, input interface; collect output
interface and counters). Check both with `show flow record`.

**Task 2 — IPFIX exporter.** Configure `FNF-IPFIX-EXP`: destination 10.0.99.50, source Gi2.99,
`transport udp 4739`, `export-protocol ipfix`, `template data timeout 60`, and `option
application-table timeout 300` so the collector receives the NBAR ID-to-name table.

**Task 3 — WAN monitors in both directions.** Create `FNF-V4-MON` and `FNF-V6-MON` (active 60 s,
inactive 15 s) and apply them **input and output on Gi1 only**:

```text
interface GigabitEthernet1
 ip flow monitor FNF-V4-MON input
 ip flow monitor FNF-V4-MON output
 ipv6 flow monitor FNF-V6-MON input
 ipv6 flow monitor FNF-V6-MON output
```

Generate traffic from PC1: `iperf3 -c 192.0.2.10 -t 60`, `iperf3 -6 -c 2001:db8:c0:2::10 -t 60`,
`curl http://192.0.2.10/`, `curl -g http://[2001:db8:c0:2::10]/`.

**Task 4 — Verify on the router.**

```text
show flow interface GigabitEthernet1
show flow monitor FNF-V4-MON cache format table
show flow monitor FNF-V6-MON cache format table
show flow monitor FNF-V4-MON cache sort highest counter bytes long top 5 format table
show flow exporter FNF-IPFIX-EXP statistics
show flow exporter FNF-IPFIX-EXP templates
```

Confirm that the HTTP flows carry the application name `http`, that iperf3 shows as `unknown` or a
generic port-based name, and that the IPv6 cache has its own entries.

**Task 5 — Verify on the collector.**

```bash
nfdump -R ~/ipfix -s ip/bytes -n 5
nfdump -R ~/ipfix 'inet6' -o long | head
nfdump -R ~/ipfix 'proto tcp and port 80' -o long
```

Compare the bytes nfdump reports for the iperf3 flow with the total iperf3 printed on PC1 (within a
few percent: headers and timing).

**Task 6 — Sampling.** Create `sampler SMP-1-OF-10` (`mode random 1 out-of 10`) and the monitor
`FNF-V4-SAMPLED-MON`, then apply it on the LAN: `ip flow monitor FNF-V4-SAMPLED-MON sampler
SMP-1-OF-10 input` on Gi2.10. Run `iperf3 -c 192.0.2.10 -t 60` from PC2. Compare:

| Source | Bytes for PC2 → INET |
|---|---|
| iperf3 client report | ... |
| `FNF-V4-MON` on Gi1 (unsampled) | ... |
| `FNF-V4-SAMPLED-MON` on Gi2.10 × 10 | ... |

Write down the error percentage and one sentence on when sampling is acceptable (capacity trends)
and when it is not (security forensics, small flows). Check `show sampler SMP-1-OF-10`.

**Task 7 — RSPAN VLAN.** On ASW1 and ASW2 (VTP transparent): `vlan 900`, `name RSPAN-PC1`,
`remote-span`. Allow VLAN 900 on the inter-switch trunk only (`switchport trunk allowed vlan
10,99,900`); keep it off R1's trunk (`10,99`). Verify with `show vlan remote-span` and `show
interfaces trunk` on both switches.

**Task 8 — Source and destination sessions.**

```text
ASW1(config)# monitor session 2 source interface GigabitEthernet0/2 both
ASW1(config)# monitor session 2 destination remote vlan 900
ASW2(config)# monitor session 2 source remote vlan 900
ASW2(config)# monitor session 2 destination interface GigabitEthernet0/1
```

On MON: `sudo tshark -i eth0 -f "host 10.0.10.11" -c 30` while PC1 browses INET. PC2 traffic must
not appear.

**Task 9 — Prove the path.** Shut the ASW1–ASW2 trunk for 10 s: the capture stops while PC1 keeps
working (the users' path is via R1, not ASW2). Remove VLAN 900 from the trunk allowed list on ASW2
only and observe the same — the RSPAN VLAN must be allowed end to end. Restore both.

## 9. Verification

| Command | What it proves |
|---|---|
| `show flow record FNF-V4-APP-REC` | `application name` is a key field |
| `show flow interface GigabitEthernet1` | IPv4 and IPv6 monitors applied input and output |
| `show flow monitor FNF-V4-MON cache ...` | Flows with application names and output interface |
| `show flow monitor FNF-V6-MON cache format table` | IPv6 flows recorded separately |
| `show flow exporter FNF-IPFIX-EXP statistics` / `templates` | IPFIX packets and option templates sent |
| `nfdump -R ~/ipfix ...` | Collector decodes IPv4 and IPv6 IPFIX |
| `show sampler SMP-1-OF-10` | Sampler applied, packets sampled vs seen |
| `show vlan remote-span` (both switches) | VLAN 900 is an RSPAN VLAN |
| `show interfaces trunk` | VLAN 900 allowed and forwarding only on the inter-switch trunk |
| `show monitor session 2` (ASW1 and ASW2) | Remote source/destination sessions |

## 10. Expected Output

Representative output; values will differ.

```text
R1# show flow monitor FNF-V4-MON cache sort highest counter bytes long top 3 format table
Processed 9 flows
Aggregated to 9 flows
Showing the top 3 flows

IPV4 SRC ADDR  IPV4 DST ADDR  TRNS SRC PORT  TRNS DST PORT  INTF INPUT  IP PROT  APP NAME      intf output  bytes long  pkts long
=============  =============  =============  =============  ==========  =======  ============  ===========  ==========  =========
10.0.10.11     192.0.2.10             40112           5201  Gi2.10            6  port 5201     Gi1          412318720     272430
192.0.2.10     10.0.10.11              5201          40112  Gi1               6  port 5201     Gi2.10         5502160     104210
10.0.10.11     192.0.2.10             40130             80  Gi2.10            6  layer7 http   Gi1               842          8
```

```text
R1# show sampler SMP-1-OF-10
Sampler SMP-1-OF-10:
  ID:              1
  export ID:       1
  Description:     1-in-10 random packet sampling
  Type:            random
  Rate:            1 out of 10
  Samples:         27718
  Requests:        277004
  Users (1):
    flow monitor FNF-V4-SAMPLED-MON (ip,Gi2.10,Input) 27718 out of 277004
```

```text
ASW2# show monitor session 2
Session 2
---------
Type                     : Remote Destination Session
Source RSPAN VLAN        : 900
Destination Ports        : Gi0/1
    Encapsulation        : Native
          Ingress        : Disabled
```

## 11. Troubleshooting Scenarios

**Fault A — Doubled WAN byte counts**

- *Break it:* additionally apply `ip flow monitor FNF-V4-MON input` on Gi2.10.
- *Symptoms:* every user → Internet packet is now counted twice — at Gi2.10 input and again at Gi1 output — so upload flows appear twice in nfdump with different input interfaces.
- *Diagnose:* `show flow interface`; nfdump totals exceed the iperf3 report by about 2×.
- *Fix:* one monitoring point per packet path — keep the monitor on Gi1 in both directions only.

**Fault B — Application names missing at the collector**

- *Break it:* remove `option application-table timeout 300` from the exporter.
- *Symptoms:* the router cache shows `layer7 http`, but the collector has only numeric application IDs.
- *Diagnose:* `show flow exporter FNF-IPFIX-EXP templates` (no option template for the application table).
- *Fix:* re-add the option; the collector learns names at the next refresh.

**Fault C — RSPAN capture empty**

- *Break it:* on ASW2 configure VLAN 900 without `remote-span`, or prune 900 from ASW1 Gi0/1.
- *Symptoms:* `show monitor session 2` on ASW2 shows the session but MON receives nothing; `show vlan remote-span` lists 900 only on ASW1.
- *Diagnose:* `show vlan remote-span` and `show interfaces trunk` on both switches.
- *Fix:* `remote-span` on every switch in the path and the VLAN allowed on every trunk between source and destination.

**Fault D — Mirrored frames flood the router link**

- *Break it:* allow VLAN 900 on ASW1 Gi0/0 (toward R1).
- *Symptoms:* R1 Gi2 input rate rises with no matching user activity; the mirrored copies are flooded in VLAN 900 to R1.
- *Fix:* keep RSPAN VLANs off links that do not lead to the destination switch.

## 12. Final Solution

R1 records IPv4 (with NBAR application) and IPv6 flows in both directions on the WAN interface,
exports IPFIX with the application option table to 10.0.99.50:4739, and runs a 1-in-10 sampled
monitor on the user VLAN. ASW1 sends a copy of PC1's traffic into RSPAN VLAN 900, which is allowed
only on the inter-switch trunk; ASW2 delivers it to MON. Configs: [R1](configs/final/R1.cfg) ·
[ISP](configs/final/ISP.cfg) · [ASW1](configs/final/ASW1.cfg) · [ASW2](configs/final/ASW2.cfg).

## 13. Lessons Learned

- Choose key fields deliberately: every extra key multiplies the number of flows.
- At a single edge interface, input + output gives complete, non-duplicated visibility.
- IPFIX is template-based and extensible; option templates carry lookup tables such as application names.
- Sampling trades accuracy for CPU and export volume — measure the error before trusting it.
- RSPAN needs a dedicated `remote-span` VLAN on every switch and trunk in the path, and nowhere else.

## 14. Cleanup and Reset

1. R1: remove the interface `ip flow monitor` / `ipv6 flow monitor` lines, then `no flow monitor FNF-V4-MON`, `no flow monitor FNF-V4-SAMPLED-MON`, `no flow monitor FNF-V6-MON`, `no sampler SMP-1-OF-10`, `no flow exporter FNF-IPFIX-EXP`, `no flow record FNF-V4-APP-REC`, `no flow record FNF-V6-REC`.
2. ASW1/ASW2: `no monitor session 2`, `no vlan 900`, and reset the trunk allowed lists.
3. COLLECTOR: `pkill nfcapd`, `rm -rf ~/ipfix`. INET: stop `iperf3` and the web server.
4. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-04-fnf-ipv6-nbar-sampling-rspan --replace`. CML: Stop → Wipe → Delete.
