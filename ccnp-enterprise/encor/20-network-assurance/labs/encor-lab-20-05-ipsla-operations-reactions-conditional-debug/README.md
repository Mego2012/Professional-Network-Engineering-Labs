# Lab 20-05 — IP SLA Performance Operations, Reactions and Tracking with Conditional Debugs

**Scope:** Exam — ENCOR 350-401 v1.2 (4.4 configure and verify IP SLA; 4.1 diagnose with debugs, conditional debugs, SNMP and syslog)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-05-ipsla-operations-reactions-conditional-debug` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Cat8000v 17.9+ (R1), IOSv 15.9 (R2), Ubuntu NMS, Linux server container — 4 nodes, fits CML-Free; see lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.4, 4.1 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure an IP SLA responder and a udp-jitter operation with a voice codec and DSCP EF marking; read jitter, loss and MOS.
- Measure an application with tcp-connect, HTTP GET and DNS operations and run them with a group schedule.
- Configure reaction thresholds (consecutive and immediate) that send SNMPv3 traps and syslog messages.
- Combine operations in a Boolean track list and react to it with EEM.
- Diagnose probe failures with operation-limited IP SLA debugs and the conditional IOS XE data-plane packet trace.

## 2. Scenario

The branch uses VoIP and a web application hosted in the data centre (SRV1). Users report "choppy
calls in the afternoon" and "the app sometimes does not open". The NOC wants proactive alerts
**before** users call: voice quality thresholds, application reachability at the TCP, HTTP and DNS
layers, and a single "application path" state that the on-call engineer can see in syslog.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Branch router, IP SLA sender | Cat8000v 17.9+ | 1 |
| R2 | DC edge, IP SLA responder | IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SRV1 | sshd (22), HTTP (80), dnsmasq (53), `iperf3 -s` | Alpine/Ubuntu container | 1 |
| NMS | NTP, rsyslog, snmptrapd, `iperf3` client | Ubuntu 22.04/24.04 | 1 |

## 4. Topology

```mermaid
flowchart LR
    NMS["NMS<br/>10.0.99.50"] -- "10.0.99.0/24 — Gi2 .1" --- R1["R1 Cat8000v<br/>Lo0 10.0.0.1<br/>IP SLA 10-13"]
    R1 -- "Gi1 .1 — 10.255.12.0/30 — Gi0/0 .2" --- R2["R2 IOSv<br/>Lo0 10.0.0.2<br/>ip sla responder"]
    R2 -- "Gi0/1 .1 — 10.0.100.0/24" --- SRV1["SRV1 10.0.100.10<br/>ssh · http · dns · iperf3"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | IP SLA source |
| R1 | Gi1 | 10.255.12.1/30 | WAN |
| R1 | Gi2 | 10.0.99.1/24 | Branch LAN / NMS |
| R2 | Loopback0 | 10.0.0.2/32 | Responder address |
| R2 | Gi0/0 | 10.255.12.2/30 | WAN |
| R2 | Gi0/1 | 10.0.100.1/24 | DC LAN |
| SRV1 | eth0 | 10.0.100.10/24, gw .1 | Application server; `app.lab.example.com` A 10.0.100.10 in dnsmasq |
| NMS | eth0 | 10.0.99.50/24, gw .1 | NOC tools |

## 6. VLAN Table

Not applicable — routed links and single-subnet LANs only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

Start from addressing, OSPF, NTP and syslog. SRV1 preparation:

```bash
apk add openssh dnsmasq iperf3 python3 || sudo apt install -y openssh-server dnsmasq iperf3 python3
echo "address=/app.lab.example.com/10.0.100.10" > /etc/dnsmasq.d/app.conf && dnsmasq
mkdir -p /srv/www && echo ok > /srv/www/index.html && (cd /srv/www && python3 -m http.server 80 &)
iperf3 -s -D
```

## 8. Implementation Steps

**Task 1 — Responder and udp-jitter.** On R2 `ip sla responder`. On R1:

```text
ip sla 10
 udp-jitter 10.0.0.2 17000 source-ip 10.0.0.1 codec g729a
  tos 184
  frequency 60
ip sla schedule 10 life forever start-time now
```

After a minute, `show ip sla statistics 10 details` shows RTT, source→destination and
destination→source jitter, one-way loss and **MOS/ICPIF** for G.729a. On R2 `show ip sla responder`
lists the control messages received. Explain why the responder is needed (timestamps on both sides
remove the responder's processing time, and one-way metrics become possible).

**Task 2 — Application operations.** Configure operations 11 (`tcp-connect 10.0.100.10 22
source-ip 10.0.0.1 control disable` — SRV1 is not a Cisco responder), 12 (`http get
http://10.0.100.10/index.html source-ip 10.0.0.1`) and 13 (`dns app.lab.example.com name-server
10.0.100.10`) with the timeouts and thresholds from R1.cfg. Do **not** schedule them individually.

**Task 3 — Group schedule.** `ip sla group schedule 1 11-13 schedule-period 30 frequency 60
start-time now life forever` starts the three operations spread over 30 s, so they do not fire at
the same instant. Verify with `show ip sla group schedule` and `show ip sla summary`.

**Task 4 — Reactions and notifications.** Configure the four `ip sla reaction-configuration` lines
(rtt and jitterAvg with `consecutive 3` for operation 10; `timeout immediate` for 11 and 12),
`ip sla logging traps`, `snmp-server enable traps ipsla` and the SNMPv3 trap host (replace the
`CHANGE_ME_LAB_ONLY` keys with your own lab keys). Verify with `show ip sla reaction-configuration
10`. On the NMS run `snmptrapd -f -Lo` (with the `createUser` line for R1's engine ID, as in Lab
20-02) and `tail -f /var/log/syslog`.

**Task 5 — Track list and EEM.** Create tracks 11, 12, 13 (`ip sla N reachability`), the Boolean
list `track 20 list boolean and` (objects 11 and 12, `delay down 30 up 60`) and the two EEM applets.
`show track 20` must show state Up with both objects Up.

**Task 6 — Induce congestion (voice ticket).** Shape R1's WAN to 2 Mb/s for the test only:

```text
policy-map LAB-SHAPE-2M
 class class-default
  shape average 2000000
interface GigabitEthernet1
 service-policy output LAB-SHAPE-2M
```

From the NMS run `iperf3 -c 10.0.100.10 -t 300 -P 4`. Within three probe cycles the jitter/RTT
reaction fires: record the trap and the syslog line, and the values in `show ip sla statistics 10
details` (jitter up, MOS down). Stop iperf3 and remove the service policy; the reaction clears.

**Task 7 — Operation-limited debug (application ticket).** Simulate a DC firewall rule on R2:

```text
ip access-list extended DC-IN
 deny   tcp host 10.0.0.1 host 10.0.100.10 eq 22
 permit ip any any
interface GigabitEthernet0/1
 ip access-group DC-IN out
```

On R1, debug only the failing operation and send it to the buffer:

```text
R1# debug ip sla trace 11
R1# debug ip sla error 11
R1# show logging | include IPSLA|SLA
R1# undebug all
```

Correlate: `show ip sla statistics 11` (return code Timeout), the trap at the NMS, track 11 and
then track 20 down after 30 s, the EEM `APP-PATH` critical message, and `show ip access-lists
DC-IN` on R2 (deny counter). Do not fix it yet.

**Task 8 — Conditional data-plane trace for user traffic.** Prove the same drop is not on R1 by
tracing transit traffic from the NMS with a condition, which limits tracing to that host:

```text
R1# debug platform condition ipv4 10.0.99.50/32 both
R1# debug platform packet-trace packet 32
R1# debug platform condition start
NMS$ curl -m 3 http://10.0.100.10/ ; nc -vz -w 3 10.0.100.10 22
R1# debug platform condition stop
R1# show platform packet-trace summary
R1# show platform packet-trace packet 0
R1# clear platform condition all
R1# clear platform packet-trace configuration
```

All packets show `FWD` on R1 → R1 is not the culprit; the evidence points to R2's ACL. Remove the
`DC-IN` ACL; tracks 11 and 20 return to Up after 60 s and the APP-PATH-UP message appears.

**Task 9 — Summarise.** Write a short NOC note per ticket: symptom, probe evidence (with
timestamps), root cause, fix, and which reaction would have warned the NOC first.

## 9. Verification

| Command | What it proves |
|---|---|
| `show ip sla responder` (R2) | Responder enabled and receiving control messages |
| `show ip sla statistics 10 details` | Jitter, one-way loss, MOS/ICPIF for G.729a |
| `show ip sla statistics 11` / `12` / `13` | Return code OK, RTT per application layer |
| `show ip sla group schedule` | Group 1 schedules 11-13 over a 30 s period |
| `show ip sla reaction-configuration 10` | rtt and jitterAvg thresholds, consecutive 3, trapOnly |
| `show track 20` | Boolean AND of tracks 11 and 12 |
| `show event manager policy registered` | Both applets registered on track 20 |
| `snmptrapd` output / `/var/log/syslog` (NMS) | Threshold traps and EEM messages arrive |
| `show debugging` | Only IP SLA trace/error for operation 11 active |
| `show platform packet-trace summary` | Conditional data-plane trace of the NMS traffic: FWD on R1 |

## 10. Expected Output

Representative output; values will differ.

```text
R1# show ip sla statistics 10 details
IPSLAs Latest Operation Statistics

IPSLA operation id: 10
Type of operation: udp-jitter
        Latest RTT: 4 milliseconds
Latest operation start time: 14:02:11 UTC Tue Dec 22 2026
Latest operation return code: OK
RTT Values:
        Number Of RTT: 1000             RTT Min/Avg/Max: 2/4/19 milliseconds
Latency one-way time:
        Number of Latency one-way Samples: 1000
        Source to Destination Latency one way Min/Avg/Max: 1/2/10 milliseconds
        Destination to Source Latency one way Min/Avg/Max: 1/2/9 milliseconds
Jitter Time:
        Number of SD Jitter Samples: 999
        Number of DS Jitter Samples: 999
        Source to Destination Jitter Min/Avg/Max: 0/1/8 milliseconds
        Destination to Source Jitter Min/Avg/Max: 0/1/7 milliseconds
Packet Loss Values:
        Loss Source to Destination: 0
        Loss Destination to Source: 0
        Out Of Sequence: 0      Tail Drop: 0
Voice Score Values:
        Calculated Planning Impairment Factor (ICPIF): 11
        MOS score: 4.06
```

```text
R1# show track 20
Track 20
  List boolean and
  Boolean AND is Down
    3 changes, last change 00:00:41
    object 11 Down
    object 12 Up
  Delay up 60 secs, down 30 secs
  Tracked by:
    EEM applet APP-PATH-DOWN
    EEM applet APP-PATH-UP
```

```text
R1# show platform packet-trace summary
Pkt   Input             Output            State  Reason
0     Gi2               Gi1               FWD
1     Gi1               Gi2               FWD
2     Gi2               Gi1               FWD
```

## 11. Troubleshooting Scenarios

**Fault A — udp-jitter returns "No connection"**

- *Break it:* `no ip sla responder` on R2.
- *Symptoms:* `show ip sla statistics 10` → return code `No connection` (or `Timeout`); no jitter values.
- *Diagnose:* `show ip sla responder` on R2; `debug ip sla trace 10` on R1 shows the control phase failing.
- *Fix:* enable the responder (or use `control disable` only for operation types that do not need one; udp-jitter does).

**Fault B — Group schedule rejected**

- *Break it:* keep `ip sla schedule 11 life forever start-time now` and then configure the group schedule.
- *Symptoms:* the group schedule is refused or operation 11 is skipped: an operation can be scheduled individually **or** by a group, not both.
- *Fix:* `no ip sla schedule 11`, then re-enter the group schedule. Verify with `show ip sla group schedule`.

**Fault C — No traps at the NMS although the threshold is exceeded**

- *Break it:* remove `ip sla logging traps` and `snmp-server enable traps ipsla`.
- *Symptoms:* `show ip sla statistics 10` shows `Over threshold`, `show ip sla reaction-configuration` is correct, but nothing reaches snmptrapd or syslog.
- *Diagnose:* `show snmp host`, `show snmp | include Trap`, `tcpdump -ni eth0 udp port 162` on the NMS.
- *Fix:* re-enable both; `trapOnly` needs the IP SLA trap source turned on globally.

**Fault D — Track never goes down although HTTP fails**

- *Break it:* change track 12 to `track 12 ip sla 12 state` and stop only the web server on SRV1 while TCP 80 is still answered by another process, or set `threshold` above `timeout`.
- *Symptoms:* operators expect a down state; the track follows a different definition.
- *Diagnose:* `show ip sla statistics 12` return code (`HTTP error`, `Over threshold`, `Timeout`) versus `show track 12`.
- *Fix:* choose `reachability` or `state` deliberately (state is down also for over-threshold) and keep `threshold` ≤ `timeout`.

## 12. Final Solution

R1 measures voice quality to R2's responder every 60 s with EF-marked G.729a udp-jitter probes,
measures SSH, HTTP and DNS on SRV1 as a staggered group, sends SNMPv3 traps and syslog on rtt,
jitter and timeout thresholds, and summarises application health in track 20, which EEM reports as
a critical syslog message. Both tickets were explained with probe data and confirmed with an
operation-limited debug and a conditional data-plane trace. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg).

## 13. Lessons Learned

- udp-jitter needs a responder and gives one-way jitter, loss and MOS; tcp-connect/http/dns test the application itself.
- Group schedules spread probes; an operation belongs to one schedule only.
- Reactions turn measurements into alerts; `consecutive` avoids alerting on a single bad sample.
- Boolean track lists combine several probes into one service state that routing, FHRP or EEM can use.
- Debug the one failing operation, not all of IP SLA; use the conditional data-plane trace to prove where packets are dropped.

## 14. Cleanup and Reset

1. R1: `undebug all`, `clear platform condition all`, `clear platform packet-trace configuration`.
2. R1: `no interface`-level `service-policy output LAB-SHAPE-2M` and `no policy-map LAB-SHAPE-2M` if still present; `no event manager applet APP-PATH-DOWN`, `no event manager applet APP-PATH-UP`, `no track 20`, `no track 11`-`13`, `no ip sla group schedule 1`, `no ip sla 10`-`13`, `no ip sla reaction-configuration 10`.
3. R2: remove `ip access-group DC-IN out` and `no ip access-list extended DC-IN` if left; `no ip sla responder` if you reuse R2 elsewhere.
4. NMS: stop `snmptrapd`, remove the `createUser` line; SRV1: stop dnsmasq, the web server and iperf3.
5. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-05-ipsla-operations-reactions-conditional-debug --replace`. CML: Stop → Wipe → Delete.
