# Lab 20-01 — Network Assurance: IP SLA Failover, Flexible NetFlow, SPAN/ERSPAN, SNMPv3 and Telemetry

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-01-assurance-netflow-sla-telemetry` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v, IOSv, IOSvL2, Ubuntu) |
| Requirements | Cat8000v 17.9+, IOSv 15.9, IOSvL2 15.2, Ubuntu collector, Linux container — 6 nodes, see lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — Network Assurance: debugs, SNMP, syslog, Flexible NetFlow, SPAN/RSPAN/ERSPAN, IP SLA, telemetry |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build time-synchronised logging (NTP, timestamps, buffered and remote syslog).
- Configure SNMPv3 authPriv with a view, an ACL and traps.
- Use IP SLA (icmp-echo to a far-end target, udp-jitter to a responder) with object tracking for ISP failover.
- Export Flexible NetFlow v9 to a collector and find top talkers.
- Mirror traffic with local SPAN (switch) and ERSPAN (router) to Wireshark.
- Stream CPU and interface statistics with dial-out model-driven telemetry to Telegraf.
- Practise a structured troubleshooting workflow with conditional debugs and the IOS-XE packet tracer.

## 2. Scenario

A retail branch runs on two Internet connections. Last month ISP1 had a 40-minute upstream
outage while its access link stayed up, so the branch stayed on the dead path and nobody
noticed until the stores called. Management wants automatic failover based on real
reachability, visibility of who uses the bandwidth, packet capture on demand, and
minute-level CPU/interface graphs instead of five-minute SNMP polls.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Branch edge router | Cat8000v 17.9+ (required for ERSPAN and telemetry) | 1 |
| ISP1, ISP2 | Providers (ISP1 is IP SLA responder) | IOSv 15.9 | 2 |
| SW1 | Access switch, local SPAN | IOSvL2 15.2 (SPAN support varies by release; a physical Catalyst also works) | 1 |
| PC1 | Traffic generator (`iperf3`, `curl`, `ping`) | Linux container | 1 |
| COLLECTOR | NTP, syslog, NetFlow, SNMP manager, Telegraf, Wireshark | Ubuntu 22.04/24.04 with two NICs | 1 |

## 4. Topology

```mermaid
flowchart LR
    ISP1["ISP1<br/>Gi0/0 203.0.113.2<br/>Lo0 192.0.2.1<br/>SLA responder"] -- "203.0.113.0/30" --- R1
    ISP2["ISP2<br/>Gi0/0 198.51.100.2<br/>Lo0 192.0.2.2"] -- "198.51.100.0/30" --- R1
    R1["R1 Cat8000v<br/>Gi1 203.0.113.1 · Gi2 198.51.100.1<br/>Gi3.10 10.0.10.1 · Gi3.99 10.0.99.1<br/>Lo0 10.0.0.1"] -- "Gi3 — trunk 10,99 — Gi0/0" --- SW1["SW1<br/>Vlan99 10.0.99.2"]
    SW1 -- "Gi0/1 VLAN 10 (SPAN source)" --- PC1["PC1 10.0.10.10"]
    SW1 -- "Gi0/2 VLAN 99" --- COL["COLLECTOR eth0 10.0.99.50<br/>syslog 514 · NetFlow 2055 · SNMP 162<br/>Telegraf gRPC 57000 · ERSPAN"]
    SW1 -- "Gi0/3 SPAN destination" --- COL2["COLLECTOR eth1<br/>(sniffer, no IP)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | NetFlow/syslog/SNMP source, ERSPAN origin |
| R1 | Gi1 | 203.0.113.1/30 | ISP1 (primary) |
| R1 | Gi2 | 198.51.100.1/30 | ISP2 (backup) |
| R1 | Gi3.10 | 10.0.10.1/24 | Users gateway |
| R1 | Gi3.99 | 10.0.99.1/24 | Management gateway, telemetry source |
| ISP1 | Gi0/0 / Lo0 | 203.0.113.2/30 / 192.0.2.1/32 | Provider / far-end SLA target |
| ISP2 | Gi0/0 / Lo0 | 198.51.100.2/30 / 192.0.2.2/32 | Provider / Internet host |
| SW1 | Vlan99 | 10.0.99.2/24 | Management |
| PC1 | eth0 | 10.0.10.10/24, gw 10.0.10.1 | User |
| COLLECTOR | eth0 | 10.0.99.50/24, gw 10.0.99.1 | Collector services |
| COLLECTOR | eth1 | none | SPAN capture interface |

The ISPs route 10.0.0.0/16 back to R1 statically (in production you would NAT to
provider addresses; NAT is omitted to keep flows readable).

## 6. VLAN Table

| VLAN | Name | Subnet | Ports (SW1) |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Gi0/1, trunk Gi0/0 |
| 99 | MGMT | 10.0.99.0/24 | Gi0/2, Gi0/3 (SPAN destination), trunk Gi0/0, SVI |
| 999 | NATIVE-UNUSED | — | trunk native |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP1 | [configs/final/ISP1.cfg](configs/final/ISP1.cfg) |
| ISP2 | [configs/final/ISP2.cfg](configs/final/ISP2.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

COLLECTOR setup (Ubuntu), summarised:

```bash
sudo apt install -y chrony rsyslog nfdump snmp snmptrapd tshark
# chrony: allow 10.0.0.0/16; rsyslog: enable UDP 514 input (imudp)
mkdir -p ~/flows && nfcapd -w ~/flows -p 2055 -D           # NetFlow v9 collector
# Telegraf with the cisco_telemetry_mdt input:
#   [[inputs.cisco_telemetry_mdt]]
#     transport = "grpc"
#     service_address = ":57000"
#   [[outputs.file]]
#     files = ["stdout", "/tmp/telemetry.out"]
```

## 8. Implementation Steps

**Task 1 — Baseline and time.** Apply addressing, trunk and routing. Configure `ntp server
10.0.99.50` and the `service timestamps` lines; verify `show ntp associations` shows `*`
(synchronised) before anything else — every later step depends on correlated timestamps.

**Task 2 — Syslog.** `logging buffered 128000 debugging`, `logging console warnings`,
`logging trap informational`, `logging source-interface Loopback0`, `logging host
10.0.99.50`. Shut/no shut Gi2 and find `%LINK-3-UPDOWN` and `%LINEPROTO-5-UPDOWN` in
`/var/log/syslog` on the collector.

**Task 3 — SNMPv3.** Apply the view, group (with `access SNMP-NMS`) and user. From the collector:

```bash
read -rs AUTHKEY; read -rs PRIVKEY
snmpwalk -v3 -l authPriv -u nmsuser -a SHA -A "$AUTHKEY" -x AES -X "$PRIVKEY" 10.0.0.1 IF-MIB::ifDescr
```

**Task 4 — IP SLA and failover.**

```text
ip sla 10
 icmp-echo 192.0.2.1 source-interface GigabitEthernet1
  threshold 500
  timeout 1000
  frequency 10
ip sla schedule 10 life forever start-time now
track 10 ip sla 10 reachability
 delay down 10 up 30
ip route 0.0.0.0 0.0.0.0 203.0.113.2 track 10
ip route 0.0.0.0 0.0.0.0 198.51.100.2 250
ip route 192.0.2.1 255.255.255.255 203.0.113.2
```

The probe targets ISP1's far-end loopback, not the directly connected address, so an
upstream failure is detected. The host route **pins** the probe to ISP1: without it,
after failover the probe would succeed via ISP2 and the track would flap. Add the
udp-jitter probe (operation 20, codec G.711, ToS 184) against `ip sla responder` on ISP1
for voice-quality metrics (jitter, MOS, ICPIF).

**Task 5 — Flexible NetFlow.** Configure FNF-REC, FNF-EXP and FNF-MON (see R1.cfg) and
apply the monitor inbound on Gi1, Gi2 and Gi3.10. Generate traffic from PC1 (`iperf3 -c
192.0.2.2` if ISP2 runs iperf3 server, or repeated `curl`/`ping`), then:

```bash
nfdump -R ~/flows -s ip/bytes -n 10          # top talkers by bytes
nfdump -R ~/flows 'dst port 443' -o long
```

**Task 6 — Local SPAN and ERSPAN.** On SW1, session 1 mirrors PC1's port to Gi0/3:
run `tshark -i eth1` on the collector. On R1, session 3 type `erspan-source` mirrors Gi1
to 10.0.99.50: `tshark -i eth0 -f "proto gre"` shows GRE/ERSPAN-encapsulated copies with
erspan-id 10. Do **not** use Gi3 as the ERSPAN source: the mirrored copies themselves
leave through Gi3 and would be mirrored again.

**Task 7 — Telemetry dial-out.** Enable `netconf-yang` (it starts the data-model
infrastructure telemetry relies on), configure subscriptions 101 (CPU, 30 s) and 102
(interface statistics, 60 s) with `source-address 10.0.99.1` and receiver
`10.0.99.50 57000 protocol grpc-tcp`. Start Telegraf and watch `/tmp/telemetry.out`.

**Task 8 — Troubleshooting workflow.** A user reports that `192.0.2.2` is unreachable.
Follow the methodology: define (one host or all? since when?), gather (`show track`,
`show ip route 0.0.0.0`, `nfdump` for the flow), hypothesise, test. Use a conditional,
low-impact data-plane trace instead of `debug ip packet`:

```text
debug platform condition ipv4 10.0.10.10/32 both
debug platform packet-trace packet 64
debug platform condition start
! generate traffic from PC1
debug platform condition stop
show platform packet-trace summary
show platform packet-trace packet 0
clear platform condition all
```

## 9. Verification

| Command | What it proves |
|---|---|
| `show ntp associations` | `*` next to 10.0.99.50 — clock synchronised |
| `show logging \| include Trap logging\|Logging to` | Remote syslog active, messages sent |
| `show snmp user`, `show snmp group` | nmsuser in ASSURANCE-GRP with priv security |
| `show ip sla statistics 10` / `20` | Return code OK; RTT, jitter, MOS for op 20 |
| `show track 10` | State Up; changes counted during failover tests |
| `show ip route 0.0.0.0` | Default via 203.0.113.2 normally, via 198.51.100.2 after failure |
| `show flow monitor FNF-MON cache format table` | Live flows with 5-tuple and counters |
| `show flow exporter FNF-EXP statistics` | Packets/flows exported to 10.0.99.50:2055 |
| `show monitor session 3` (R1), `show monitor session 1` (SW1) | Mirroring sessions up |
| `show telemetry ietf subscription all` | Subscriptions 101 and 102 Valid |
| `show telemetry receiver all` | Receiver 10.0.99.50:57000 Connected |

## 10. Expected Output

Representative output:

```text
R1# show track 10
Track 10
  IP SLA 10 reachability
  Reachability is Up
    2 changes, last change 00:12:44
  Delay up 30 secs, down 10 secs
  Latest operation return code: OK
  Latest RTT (millisecs) 2
  Tracked by:
    Static IP Routing 0
```

```text
R1# show flow monitor FNF-MON cache format table
Cache type:                               Normal (Platform cache)
Cache size:                                 200000
Current entries:                                 6

IPV4 SRC ADDR    IPV4 DST ADDR    TRNS SRC PORT  TRNS DST PORT  INTF INPUT   IP TOS  IP PROT  bytes long  pkts long
===============  ===============  =============  =============  ===========  ======  =======  ==========  =========
10.0.10.10       192.0.2.2                51544           5201  Gi3.10       0x00         6    48212344      33102
192.0.2.2        10.0.10.10                5201          51544  Gi1          0x00         6      912340      17220
```

```text
R1# show telemetry ietf subscription all
  Telemetry subscription brief
  ID               Type        State       Filter type
  --------------------------------------------------------
  101              Configured  Valid       xpath
  102              Configured  Valid       xpath

R1# show telemetry receiver all
Telemetry receivers
-------------------
Name        Address      Port   Protocol  Profile  State      Explanation
------------------------------------------------------------------------------
grpc-tcp://10.0.99.50:57000  10.0.99.50  57000  grpc-tcp            Connected
```

```text
$ nfdump -R ~/flows -s ip/bytes -n 3
Top 3 IP Addr ordered by bytes:
Date first seen          Duration Proto  IP Addr     Flows(%)   Packets(%)    Bytes(%)
2026-11-28 10:41:02.311  120.402  any    10.0.10.10  12(50.0)   50322(50.0)   49.1 M(50.0)
2026-11-28 10:41:02.311  120.402  any    192.0.2.2    6(25.0)   33102(32.9)   48.2 M(49.1)
```

## 11. Troubleshooting Scenarios

**Fault A — Track flaps every 40 seconds after failover**

- *Break it:* (1) on R1 remove `ip route 192.0.2.1 255.255.255.255 203.0.113.2`; (2) simulate that the target is also reachable through the Internet via ISP2: on ISP2 add `interface Loopback1` with `ip address 192.0.2.1 255.255.255.255` and `ip route 203.0.113.0 255.255.255.252 198.51.100.1`; (3) simulate an ISP1 upstream failure with `shutdown` on ISP1 Loopback0.
- *Symptoms:* `%TRACK-6-STATE: 10 ip sla 10 reachability Up -> Down`, then `Down -> Up`, repeatedly; the default route oscillates between ISP1 and ISP2.
- *Diagnose:* `show track 10` (change counter climbing), `show ip route 192.0.2.1` (now resolved through the default route), `show ip sla statistics 10`.
- *Root cause:* after failover the probe follows the new default route via ISP2 and succeeds, so the track recovers and the route moves back to the broken ISP1 — a feedback loop. `source-interface` sets only the source address; it does not pin the egress path.
- *Fix:* restore the host route that pins the probe to ISP1 (optionally add `ip route 192.0.2.1 255.255.255.255 Null0 254` so it can never leak to ISP2). Remove the ISP2 test changes afterwards.

**Fault B — No flows on the collector**

- *Break it:* change `transport udp 2055` to `transport udp 9995` in FNF-EXP.
- *Symptoms:* `show flow monitor ... cache` has entries, `show flow exporter FNF-EXP statistics` shows packets sent, but `nfdump` finds nothing.
- *Diagnose:* `tcpdump -ni eth0 udp port 9995` on the collector shows the packets arriving on the wrong port.
- *Fix:* align exporter and collector ports. Checklist for FNF: monitor attached in the right direction, exporter source reachable, port, template timeout.

**Fault C — Telemetry receiver stuck in "Connecting"**

- *Break it:* set `source-address 10.0.0.1` without the collector having a route back to 10.0.0.1, or stop Telegraf.
- *Symptoms:* `show telemetry receiver all` → *Connecting* / *Disconnected*; subscriptions remain *Valid*.
- *Diagnose:* `ping 10.0.99.50 source 10.0.0.1`; `ss -ltn | grep 57000` on the collector; `show telemetry connection all`.
- *Fix:* use a source address the collector can reach (10.0.99.1 here) and make sure the receiver is listening.

**Fault D — Subscription Invalid**

- *Break it:* change the filter to `/process-cpu-ios-xe-oper:cpu-usage/cpu-utilization/five-second` (missing "s").
- *Symptoms:* `show telemetry ietf subscription 101 detail` → State *Invalid*.
- *Root cause:* the XPath does not exist in the YANG model.
- *Fix:* copy paths from the model tree (`pyang -f tree Cisco-IOS-XE-process-cpu-oper.yang`, Module 19).

**Fault E — SNMPv3 walk times out**

- *Break it:* change the ACL `SNMP-NMS` to permit 10.0.99.51.
- *Symptoms:* `snmpwalk` → `Timeout: No Response from 10.0.0.1`; `show snmp` shows *Unknown community/user* or ACL drops.
- *Fix:* permit the NMS address. Also check the auth (`SHA`) and priv (`AES` 128) algorithms match.

## 12. Final Solution

R1 synchronises to the collector, logs locally and remotely with millisecond timestamps,
answers SNMPv3 authPriv only from 10.0.99.50 and sends traps, fails over its default route
when the far-end target 192.0.2.1 (pinned to ISP1) stops answering, measures voice
quality with udp-jitter, exports Flexible NetFlow v9 from WAN and LAN ingress, mirrors
ISP1 traffic with ERSPAN and streams CPU/interface telemetry over gRPC. SW1 mirrors PC1's
port with local SPAN. Configs: [R1](configs/final/R1.cfg) · [ISP1](configs/final/ISP1.cfg) ·
[ISP2](configs/final/ISP2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Time first: without NTP, logs, flows and telemetry cannot be correlated.
- Probe what you depend on (a far-end target) and pin the probe to the path it tests.
- NetFlow answers "who and what", SPAN/ERSPAN answers "show me the packets", telemetry answers "how is it trending" — use them together.
- Never mirror the interface your ERSPAN copies leave through.
- Prefer conditional and data-plane traces to broad debugs on production devices.

> **ملاحظة:** يجب تثبيت مجس الـ IP SLA على مسار المزوّد الذي يختبره بمسار host route، وإلا سينجح عبر المزوّد الاحتياطي بعد التحويل ويتأرجح المسار الافتراضي.

## 14. Cleanup and Reset

1. R1: `undebug all`, `clear platform condition all`; `no telemetry ietf subscription 101` and `102`; `no monitor session 3`; remove the interface `ip flow monitor FNF-MON input` lines, then `no flow monitor FNF-MON`, `no flow exporter FNF-EXP`, `no flow record FNF-REC`; `no track 10`, `no ip sla 10`, `no ip sla 20`; remove the SNMPv3 host, user and group.
2. ISP1/ISP2: remove any Loopback1 or static routes added for Fault A; `no ip sla responder` if ISP1 is reused.
3. SW1: `no monitor session 1`.
4. COLLECTOR: stop `nfcapd`, `snmptrapd` and Telegraf; delete `~/flows` and `/tmp/telemetry.out`.
5. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry --replace`. CML: Stop → Wipe → Delete.
