# Lab 02-04 — TCP versus UDP under Loss, Delay and Reordering

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-02-04-tcp-udp-impairment-analysis` |
| Track / Module | CCNA — [02 OSI and TCP/IP Models](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (4 nodes: fits CML-Free); not Packet Tracer |
| Requirements | 2 x Cisco IOSv 15.9 (CML licence or own images; CML-Free uses IOL); free Debian/Ubuntu Linux nodes with iperf3 and tc netem; Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.5 (and 5.6 for the ACL task) |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Measure, rather than recite, the differences between TCP and UDP: reliability, ordering, flow and congestion control, header overhead and connection state.
- Inject controlled loss, delay and reordering with Linux `tc netem` and record how each transport reacts (throughput, retransmissions, lost and out-of-order datagrams, jitter).
- Compare the measured TCP throughput with a simple loss/RTT model and explain the difference.
- Find and fix a stateful-filter fault: an ACL that relies on the TCP `established` keyword silently drops UDP replies.
- Deliver a transport-selection decision for five applications, each backed by a measurement or a capture.

## 2. Scenario

The company is moving its client site behind a satellite-backed backup WAN that adds about 40 ms of delay
and up to 1–2 % loss during bad weather. Three complaints have already arrived from a pilot:

1. "File transfers crawl on the backup link but the voice test tool says the link is fine."
2. "Our UDP telemetry collector misses samples, but nothing retransmits them."
3. "Since R1's new inbound filter went in, the UDP echo test fails while TCP tests pass."

You must reproduce each effect in the lab, explain it at the transport layer, and hand the architects a
one-page transport decision with evidence.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| CLI1 | Client (iperf3 client, nc, curl) | Debian/Ubuntu container or VM | not suitable | 1 |
| R1 | Client gateway, inbound ACL `FROM-SERVERS` | Cisco IOSv 15.9 | — | 1 |
| R2 | Server gateway | Cisco IOSv 15.9 | — | 1 |
| SRV1 | Server (iperf3, TCP/UDP echo, tc netem) | Debian/Ubuntu container or VM | not suitable | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x2 — licensed Cisco images included with CML; CML-Free substitutes IOL. Any IOS router image with extended ACLs works.
- Linux nodes (free): `apt install iperf3 iproute2 tcpdump socat netcat-openbsd curl python3`. `tc qdisc ... netem` needs the `sch_netem` kernel module and the NET_ADMIN capability. If `tc` answers *Operation not permitted* in a container, run SRV1 as a VM node (CML Ubuntu image or an EVE-NG/GNS3 QEMU VM).
- Wireshark (free) on the emulator host for link captures.
- 4 nodes — fits CML-Free.
- **Packet Tracer** cannot shape traffic or run iperf3, so it is not suitable for this lab. Lab [02-02](../ccna-lab-02-02-transport-ports-mtu/README.md) covers port behaviour in a lighter form.

## 4. Topology

```mermaid
flowchart LR
    CLI1["CLI1<br/>192.168.10.11/24<br/>iperf3 client"] -- "eth0 — Gi0/1<br/>192.168.10.0/24" --- R1["R1<br/>ACL FROM-SERVERS in Gi0/0"]
    R1 -- "Gi0/0 .1 — .2 Gi0/0<br/>10.255.0.0/30" --- R2["R2"]
    R2 -- "Gi0/1 .1 — eth0<br/>192.168.20.0/24" --- SRV1["SRV1 192.168.20.10<br/>iperf3 5201 · UDP echo 5005 · TCP echo 5006<br/>tc netem on eth0 egress"]
```

Capture points: **C1** CLI1–R1 (what the client receives), **C2** R2–SRV1 (what the server sends).

The impairment is applied on **SRV1 eth0 egress only**, so every test that must be impaired sends its data
*from* the server: iperf3 runs in reverse mode (`-R`).

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| CLI1 | eth0 | 192.168.10.11/24 | 192.168.10.1 | Client |
| R1 | Gi0/1 | 192.168.10.1/24 | — | Client LAN gateway |
| R1 | Gi0/0 | 10.255.0.1/30 | — | WAN, ACL `FROM-SERVERS` inbound |
| R2 | Gi0/0 | 10.255.0.2/30 | — | WAN |
| R2 | Gi0/1 | 192.168.20.1/24 | — | Server LAN gateway |
| SRV1 | eth0 | 192.168.20.10/24 | 192.168.20.1 | Server |

## 6. VLAN Table

Not applicable — every link is a routed point-to-point Ethernet segment; this lab has no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |

The Linux nodes are configured with the commands in Task 1. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

Record every measurement in a results table with the columns *test, transport, impairment, result, evidence
(file name of the capture or the command output)*. You need it for Task 7.

**Task 1 — Build and baseline**

Load the initial configs on R1 and R2, then configure the Linux nodes:

```bash
# SRV1
sudo ip addr add 192.168.20.10/24 dev eth0 && sudo ip link set eth0 up
sudo ip route add default via 192.168.20.1
iperf3 -s -D                                        # iperf3 server on TCP/UDP 5201
socat -T5 UDP4-LISTEN:5005,fork,reuseaddr EXEC:cat &   # UDP echo
socat TCP4-LISTEN:5006,fork,reuseaddr EXEC:cat &       # TCP echo

# CLI1
sudo ip addr add 192.168.10.11/24 dev eth0 && sudo ip link set eth0 up
sudo ip route add default via 192.168.10.1
ping -c 5 192.168.20.10
```

Record the baseline RTT (`rtt min/avg/max`) — you need it for the model in Task 4.

**Task 2 — Connection state on the wire (TCP handshake versus UDP)**

Start a capture on C1 in Wireshark, then on CLI1:

```bash
echo "tcp-test" | nc -N 192.168.20.10 5006      # TCP echo; -N closes the write side after EOF
iperf3 -c 192.168.20.10 -t 5                      # TCP, client sends
```

Apply the display filter `tcp.flags.syn == 1 || tcp.flags.fin == 1 || tcp.flags.reset == 1` and record for the
echo session: the three handshake segments, the client and server initial sequence numbers (use
*Edit → Preferences → Protocols → TCP → Relative sequence numbers* off), the MSS, window-scale and
SACK-permitted options, and the FIN/ACK exchange at the end. Count the segments that carried **no**
application data.

Now repeat with the UDP service. Note that the TCP echo above never touches R1's filter problem, because the
replies carry the ACK bit:

```bash
echo "udp-test" | nc -u -w2 192.168.20.10 5005
```

Filter `udp.port == 5005`. There is one datagram out and (once Task 6 is fixed) one back: no handshake, no
acknowledgement, no teardown. Record the header sizes from the packet details pane: TCP 20 bytes plus options
(typically 32 with timestamps), UDP always 8.

**Task 3 — Clean-path throughput, TCP versus UDP**

```bash
iperf3 -c 192.168.20.10 -R -t 20                         # TCP, server sends
iperf3 -c 192.168.20.10 -R -u -b 20M -l 1200 -t 20       # UDP at a fixed 20 Mb/s, 1200-byte payloads
```

TCP reports the throughput it *achieved*; UDP sends at the rate you *asked for* (`-b`) whatever the path does
and reports loss and jitter at the receiver. The UDP test will fail until Task 6 is done — if you reach this
point first, note the symptom ("iperf3 UDP shows 100 % loss or never finishes") and continue with Task 6, then
come back.

**Task 4 — Add delay and loss, and compare with a model**

On SRV1:

```bash
sudo tc qdisc add dev eth0 root netem delay 40ms loss 1%
tc qdisc show dev eth0
```

On CLI1 repeat both tests from Task 3, and while the TCP test runs, read the sender's view on SRV1:

```bash
ss -ti dst 192.168.10.11          # on SRV1: cwnd, rtt, retrans and the congestion-control algorithm
```

Record the TCP throughput, the `Retr` column of the iperf3 sender output, the UDP lost/total datagrams and the
jitter. Then calculate a rough TCP ceiling with the Mathis approximation for a Reno-style sender:

```text
throughput ≈ (MSS / RTT) × (1.22 / √p)
MSS = 1448 bytes (1460 minus 12 bytes of TCP timestamps), RTT ≈ 0.042 s (baseline + 40 ms), p = 0.01
throughput ≈ (1448 × 8 / 0.042) × (1.22 / 0.1) ≈ 275,800 b/s × 12.2 ≈ 3.4 Mb/s
```

Linux uses CUBIC with SACK, which recovers better than the model assumes, so a result between about 1× and 4×
the estimate is normal. What matters is the shape: double the RTT or quadruple the loss and TCP throughput
roughly halves; UDP throughput does not change at all, it simply loses 1 % of its datagrams.

Change one variable at a time and fill a 2 × 3 grid (RTT 40 / 80 ms × loss 0.5 / 1 / 2 %):

```bash
sudo tc qdisc change dev eth0 root netem delay 80ms loss 2%
```

**Task 5 — Reordering and duplicate ACKs**

```bash
sudo tc qdisc change dev eth0 root netem delay 20ms reorder 25% 50%
```

With this setting netem sends 25 % of packets (with 50 % correlation) immediately and delays the rest by 20 ms,
so segments arrive out of order without being lost. Capture on C1 during `iperf3 -c 192.168.20.10 -R -t 10`
and apply `tcp.analysis.duplicate_ack || tcp.analysis.fast_retransmission || tcp.analysis.out_of_order`.

- TCP: the receiver sends duplicate ACKs (with SACK blocks); after three, the sender may fast-retransmit a
  segment that was never lost. The application still receives the bytes in order.
- UDP: run `iperf3 -c 192.168.20.10 -R -u -b 10M -t 10`; the receiver report shows out-of-order datagrams.
  The application receives them in the order they arrived — reordering is the application's problem.

Remove the impairment before Task 6: `sudo tc qdisc del dev eth0 root`.

**Task 6 — Fault: the "established" filter and UDP**

From CLI1:

```bash
echo "udp-test" | nc -u -w2 192.168.20.10 5005     # no reply
echo "tcp-test" | nc -N 192.168.20.10 5006         # reply arrives
```

On R1 investigate:

```text
R1# show access-lists FROM-SERVERS
R1# show logging | include FROM-SERVERS
```

The `deny ip any any log` line counts the UDP replies from 192.168.20.10 port 5005. Explain why: the
`established` keyword matches TCP segments whose ACK or RST bit is set, which is true of every TCP reply.
A UDP header has no flags and no sequence numbers, so a packet filter that keeps no state cannot tell a UDP
reply from an unsolicited UDP packet. Fix it with explicit port-based lines:

```text
R1(config)# ip access-list extended FROM-SERVERS
R1(config-ext-nacl)# 20 permit udp host 192.168.20.10 eq 5005 192.168.10.0 0.0.0.255
R1(config-ext-nacl)# 30 permit udp host 192.168.20.10 eq 5201 192.168.10.0 0.0.0.255
```

Line 30 lets iperf3's UDP data (source port 5201 on the server in reverse mode) through. Return to Task 3
and finish the UDP measurements.

**Task 7 — Deliverable: transport decision**

Using only your own measurements, fill this table and add one sentence of evidence per row
(capture file name, iperf3 result or `ss` output):

| Application | Choose | Must-have property | Your evidence |
|---|---|---|---|
| Nightly config backup (SCP) | ? | every byte, in order | |
| VoIP media (RTP, 20 ms packets) | ? | low delay, tolerate small loss | |
| Telemetry samples every second | ? | newest value matters, old one useless | |
| DNS query/response | ? | one request, one answer, fast | |
| Web application (HTTPS) | ? | reliable stream, congestion friendly | |

The decision is accepted when: (a) each row names TCP or UDP, (b) each reliable choice cites a retransmission
or in-order observation, (c) each UDP choice cites the loss/jitter numbers from Task 4 or 5 and states who
must handle loss (the application, or nobody), and (d) the DNS row mentions when DNS falls back to TCP
(responses larger than the UDP limit, zone transfers).

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `ping -c 5 192.168.20.10` | CLI1 | End-to-end IP reachability; baseline RTT for the model |
| Wireshark `tcp.flags.syn == 1` on C1 | CLI1 link | TCP opens a connection with SYN, SYN-ACK, ACK and negotiates MSS/SACK/window scale; UDP sends data immediately |
| `iperf3 -c 192.168.20.10 -R -t 20` | CLI1 | TCP throughput adapts to the path; `Retr` counts retransmissions |
| `iperf3 -c 192.168.20.10 -R -u -b 20M -l 1200 -t 20` | CLI1 | UDP keeps the offered rate; loss and jitter are reported, nothing is recovered |
| `ss -ti dst 192.168.10.11` | SRV1 | Sender-side congestion window shrinks and `retrans` grows under loss |
| `tc qdisc show dev eth0` | SRV1 | The impairment in force for each measurement |
| Wireshark `tcp.analysis.duplicate_ack` on C1 | CLI1 link | Reordering produces duplicate ACKs and spurious fast retransmissions in TCP only |
| `show access-lists FROM-SERVERS` | R1 | Lines 20 and 30 match UDP replies; line 70 no longer increments during UDP tests |
| `echo udp-test \| nc -u -w2 192.168.20.10 5005` | CLI1 | UDP reply now arrives |

## 10. Expected Output

Representative output; throughput, jitter and counters will differ on your host.

```text
CLI1$ iperf3 -c 192.168.20.10 -R -t 20          # clean path
[ ID] Interval           Transfer     Bitrate         Retr
[  5]   0.00-20.00  sec   652 MBytes   273 Mbits/sec    0             sender
[  5]   0.00-20.00  sec   650 MBytes   273 Mbits/sec                  receiver

CLI1$ iperf3 -c 192.168.20.10 -R -t 20          # netem delay 40ms loss 1%
[ ID] Interval           Transfer     Bitrate         Retr
[  5]   0.00-20.00  sec  14.6 MBytes  6.12 Mbits/sec  171             sender
[  5]   0.00-20.04  sec  14.4 MBytes  6.03 Mbits/sec                  receiver

CLI1$ iperf3 -c 192.168.20.10 -R -u -b 20M -l 1200 -t 20   # same impairment
[ ID] Interval           Transfer     Bitrate         Jitter    Lost/Total Datagrams
[  5]   0.00-20.04  sec  47.4 MBytes  19.8 Mbits/sec  0.081 ms  412/41667 (0.99%)  receiver
```

```text
SRV1$ ss -ti dst 192.168.10.11
ESTAB 0 1340752 192.168.20.10:5201 192.168.10.11:51846
	 cubic wscale:7,7 rto:248 rtt:42.6/1.2 mss:1448 cwnd:31 ssthresh:28 bytes_retrans:247608 retrans:0/171
```

```text
R1# show access-lists FROM-SERVERS
Extended IP access list FROM-SERVERS
    10 permit tcp 192.168.20.0 0.0.0.255 192.168.10.0 0.0.0.255 established (48211 matches)
    20 permit udp host 192.168.20.10 eq 5005 192.168.10.0 0.0.0.255 (3 matches)
    30 permit udp host 192.168.20.10 eq 5201 192.168.10.0 0.0.0.255 (41667 matches)
    40 permit icmp 192.168.20.0 0.0.0.255 192.168.10.0 0.0.0.255 echo-reply (10 matches)
    50 permit icmp any 192.168.10.0 0.0.0.255 time-exceeded
    60 permit icmp any 192.168.10.0 0.0.0.255 unreachable
    70 deny ip any any log (6 matches)
```

Before the fix, the log shows the dropped UDP replies:

```text
%SEC-6-IPACCESSLOGP: list FROM-SERVERS denied udp 192.168.20.10(5005) -> 192.168.10.11(41522), 1 packet
```

## 11. Troubleshooting Scenarios

**Fault A — UDP sender overruns the path**

- *Break it:* on SRV1 `sudo tc qdisc add dev eth0 root netem rate 10mbit delay 20ms`, then run the UDP test at `-b 50M`.
- *Symptoms:* iperf3 UDP reports about 80 % loss and rising jitter; the same path gives TCP a steady ~9 Mb/s with few retransmissions.
- *Diagnose:* compare `iperf3 ... -u -b 50M` with `-b 8M`; `tc -s qdisc show dev eth0` shows drops at the netem queue.
- *Root cause:* UDP has no congestion control. The application chose a rate above the bottleneck and nothing slows it down; TCP discovers the bottleneck through loss and reduces its window.
- *Fix:* the application must pace itself (codec rate, sampling interval) or the network must reserve capacity (QoS); remove the netem rule.

**Fault B — Forgotten impairment**

- *Break it:* leave `netem delay 80ms loss 2%` on SRV1 and hand the lab to a colleague.
- *Symptoms:* "the server is slow": SSH and HTTP feel sluggish, iperf3 TCP gives a few Mb/s, ping shows about 82 ms and occasional loss.
- *Diagnose:* `ping -c 50` (RTT and loss), `ss -ti` on SRV1 (`retrans`, small `cwnd`), `tc qdisc show dev eth0`.
- *Root cause:* a per-interface qdisc on the server, not the network. Interface counters on R1/R2 are clean (`show interfaces | include drops|errors`), which points away from the routers.
- *Fix:* `sudo tc qdisc del dev eth0 root`.

**Fault C — The "established" filter (Task 6)**

- *Break it:* remove lines 20 and 30 from `FROM-SERVERS` on R1.
- *Symptoms:* every UDP-based test from CLI1 fails; every TCP-based test passes; ping still works.
- *Diagnose:* `show access-lists FROM-SERVERS` (line 70 increments), `show logging` (`denied udp ... (5005)`), capture on C2 shows the reply leaving SRV1 while C1 shows nothing.
- *Root cause:* `established` is a TCP-only test of the ACK/RST bits; UDP replies have no such marker.
- *Fix:* permit the UDP replies explicitly by source port, or use a stateful feature (reflexive ACLs or a zone-based firewall) that records outbound UDP flows.

## 12. Final Solution

R1 filters traffic arriving from the server site with `FROM-SERVERS`: TCP replies pass through the
`established` line, UDP replies from SRV1 ports 5005 and 5201 are permitted explicitly, and everything else
is logged and dropped. The measurements show TCP trading throughput for reliability and order as RTT and loss
grow, while UDP keeps its rate and exposes loss, jitter and reordering to the application.
Configs: [R1.cfg](configs/final/R1.cfg) · [R2.cfg](configs/final/R2.cfg).

## 13. Lessons Learned

- TCP's throughput on a lossy path is limited by RTT and loss rate, not by link speed: a 1 Gb/s link with 40 ms RTT and 1 % loss carries only a few Mb/s per TCP flow.
- UDP does not "lose more" than TCP — the network drops the same packets. TCP hides the loss by retransmitting (and pays in throughput and delay); UDP passes it to the application.
- Reordering alone, without loss, can trigger TCP fast retransmits and slow a flow down.
- `established` in an ACL is a TCP header test, not connection tracking. UDP replies need explicit entries or a stateful firewall.
- Always record the impairment in force next to each measurement; an undocumented `tc` rule looks exactly like a bad network.

> **ملاحظة:** بروتوكول TCP يعيد إرسال المقاطع المفقودة ويخفّض سرعته عند الفقد، أما UDP فيحافظ على معدل الإرسال ويترك معالجة الفقد للتطبيق.

### References

- RFC 9293 — Transmission Control Protocol: <https://www.rfc-editor.org/rfc/rfc9293>
- RFC 768 — User Datagram Protocol: <https://www.rfc-editor.org/rfc/rfc768>
- tc-netem(8) manual: <https://man7.org/linux/man-pages/man8/tc-netem.8.html>

## 14. Cleanup and Reset

1. **Remove impairments** on SRV1: `sudo tc qdisc del dev eth0 root` (ignore *No such file* if none is set).
2. **Stop services** on SRV1: `pkill iperf3; pkill socat`.
3. **Delete captures** that you do not need for your report from the emulator host.
4. **Reset the routers.** Paste [configs/initial](configs/initial/) after `write erase` and `reload`, or simply
   remove ACL lines 20 and 30 on R1 to repeat Task 6.
5. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Linux addresses configured with `ip addr` disappear when the node restarts.
