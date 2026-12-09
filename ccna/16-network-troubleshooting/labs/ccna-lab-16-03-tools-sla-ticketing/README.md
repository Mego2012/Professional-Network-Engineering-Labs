# Lab 16-03 — Troubleshooting Toolkit: Ping, Traceroute, Debug, IP SLA and Tickets

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-16-03-tools-sla-ticketing` |
| Track / Module | CCNA — [16 Network Troubleshooting](../../README.md) |
| Level | 2 Intermediate — real tools, real tickets, documented evidence |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (Packet Tracer partially) |
| Requirements | IOSv 15.9 ×3, Alpine/Ubuntu hosts (free); 5 nodes, fits CML-Free (IOL substitution) — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 3.1, 3.2, 3.4, 4.5 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Use **extended ping** (source interface, size, DF bit, repeat) to test a specific path and the route back.
- Read **traceroute** in both directions to detect a wrong path and **asymmetric routing**.
- Use **debug** safely: log to the buffer only, narrow it with an ACL, time-box it and always `undebug all`.
- Monitor a path and a service with **IP SLA** (ICMP echo and TCP connect) and use its statistics as ticket evidence.
- Explain forwarding decisions from the routing table: longest match and administrative distance (static vs OSPF).
- Write a complete trouble ticket: symptom, scope, evidence, root cause, fix, verification, prevention.

## 2. Scenario

A branch (R1, users 10.0.10.0/24) reaches the data-centre server SRV1 over a primary link to R2; a backup path runs through R3
(OSPF cost 10 per backup link). The NOC opens three tickets in sequence — each one only becomes visible after the previous one is fixed:

| Ticket | Opened by | Text |
|---|---|---|
| T1 | Help desk | "PC1 cannot reach SRV1 at all. The NOC says R1 itself can ping the server." |
| T2 | NOC | "Branch latency to SRV1 doubled; the primary link R1–R2 is up/up but carries no traffic." |
| T3 | Security team | "The new stateful firewall on the R1–R2 link (planned) will drop sessions: return traffic from SRV1 does not come back the same way." |

Start from `configs/initial`. Close every ticket with the template in section 11.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Branch router, IP SLA probes | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| R2 | Server gateway | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| R3 | Backup transit | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| PC1 | User | Alpine Linux with `traceroute`, `curl` | 1 |
| SRV1 | Web server | Ubuntu or Alpine Linux with `nginx`, `traceroute` | 1 |

> **Requirements and licensing:** IOSv is a Cisco CML reference platform image (CML Personal/Enterprise; GNS3 and EVE-NG need a
> legally obtained copy). With 5 nodes the lab fits **CML-Free** (IOL-XE substitution). Linux hosts are free. **Packet Tracer**
> (free) supports extended ping, traceroute and OSPF; its IP SLA and debug support are limited, so do Tickets 1–2 there and
> Task 5/Ticket 3 evidence on an emulator.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.10"] -- "Gi0/1 10.0.10.1/24" --- R1["R1<br/>Lo0 10.0.0.1<br/>IP SLA 10/20"]
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>primary, cost 1" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi0/2 .1 — 10.255.13.0/30 — Gi0/0 .2<br/>backup, cost 10" --- R3["R3<br/>Lo0 10.0.0.3"]
    R3 -- "Gi0/1 .1 — 10.255.23.0/30 — Gi0/2 .2<br/>backup, cost 10" --- R2
    R2 -- "Gi0/1 10.0.100.1/24" --- SRV1["SRV1<br/>10.0.100.10<br/>nginx :80"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.255.12.1/30 | Primary to R2 |
| R1 | Gi0/1 | 10.0.10.1/24 | USERS |
| R1 | Gi0/2 | 10.255.13.1/30 | Backup to R3 |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | Primary to R1 |
| R2 | Gi0/1 | 10.0.100.1/24 | SERVERS |
| R2 | Gi0/2 | 10.255.23.2/30 | Backup to R3 |
| R3 | Loopback0 | 10.0.0.3/32 | Router ID |
| R3 | Gi0/0 | 10.255.13.2/30 | To R1 |
| R3 | Gi0/1 | 10.255.23.1/30 | To R2 |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | User |
| SRV1 | eth0 | 10.0.100.10/24, GW 10.0.100.1 | Server |

Design intent: all routing by OSPF area 0; primary path cost 1, backup path cost 20 (two links of cost 10); no static routes.

## 6. VLAN Table

Not applicable — all links are routed point-to-point or single-host LAN segments; there are no switches.

## 7. Configuration Files

| Device | Start here (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |

Build: `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs initial`.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Learn the tools on a known-good path.** Before opening tickets, practise on R1:

```text
R1# ping 10.0.0.3                                       ! standard ping: 5 x 100 bytes
R1# ping 10.0.100.10 source GigabitEthernet0/1 repeat 20 size 1400
R1# ping 10.0.100.10 source GigabitEthernet0/1 size 1500 df-bit
R1# traceroute 10.0.100.10 source GigabitEthernet0/1 numeric
```

| Ping character | Meaning |
|---|---|
| `!` | Echo reply received |
| `.` | Timed out — no reply (often a missing route **back**, or a filter) |
| `U` | Destination unreachable received from a router on the path |
| `M` | Could not fragment (DF set, packet larger than a link MTU) |
| `Q` / `?` / `&` | Source quench / unknown packet / TTL exceeded |

Typing `ping` alone starts the interactive **extended ping** dialog (sweep of sizes, data pattern, record route); all
options above are also available on one line.

**Task 2 — Enable monitoring (IP SLA).** The final config contains two probes on R1; enter them now:

```text
ip sla 10
 icmp-echo 10.0.100.10 source-interface GigabitEthernet0/1
 frequency 10
 threshold 50
 timeout 1000
ip sla schedule 10 life forever start-time now
ip sla 20
 tcp-connect 10.0.100.10 80 source-ip 10.0.10.1 control disable
 frequency 30
ip sla schedule 20 life forever start-time now
track 10 ip sla 10 reachability
```

`control disable` is required because SRV1 is not a Cisco IP SLA responder. Read results with `show ip sla statistics`
and `show track 10`. Sourcing the probe from the **LAN** interface makes it test the users' path, including the route back.

**Task 3 — Ticket T1.** Reproduce from PC1 (`ping`, `traceroute -n 10.0.100.10`). Then prove where it breaks:

```text
R1# ping 10.0.100.10                                    ! works: sourced from the exit interface
R1# ping 10.0.100.10 source GigabitEthernet0/1          ! fails: sourced from the LAN
R1# show ip sla statistics 10                           ! Latest operation return code: Timeout
SRV1$ traceroute -n 10.0.10.10                          ! where does the return path die?
R3# show ip route 10.0.10.0
R1# show ip ospf interface brief
R1# show ip protocols
```

The difference between the two R1 pings means the forward path works and the **return** path does not. Follow the reply from
SRV1 hop by hop until a router has no route to 10.0.10.0/24, then find out why OSPF does not advertise it.

**Task 4 — Ticket T2.** After T1 is fixed, users reach SRV1, but:

```text
PC1$ traceroute -n 10.0.100.10            ! 4 hops: 10.0.10.1, 10.255.13.2, 10.255.23.2, 10.0.100.10
R1# show ip route 10.0.100.0              ! via 10.255.13.2, metric 21
R1# show ip ospf neighbor                 ! only R3
R1# show ip ospf interface GigabitEthernet0/0
```

The primary link is up/up but has no neighbour. Explain from the OSPF interface output why no Hellos are exchanged. Use a
time-boxed debug on R2 to prove it from the other side (see Task 6 for safe debug rules): `debug ip ospf hello` shows Hellos
from R3 only.

**Task 5 — Ticket T3.** After T2 the forward path uses the primary link. Compare both directions:

```text
PC1$  traceroute -n 10.0.100.10           ! 3 hops via 10.255.12.2
SRV1$ traceroute -n 10.0.10.10            ! 4 hops via 10.255.23.1 - asymmetric
R2#   show ip route 10.0.10.0
```

R2 prefers a route with administrative distance 1 (static) over OSPF (110), whatever the OSPF cost. Prove that user traffic
really crosses R3 on the way back with a narrow debug on R3 (Task 6), then remove the cause.

**Task 6 — Debug safely.** On any production device:

```text
R3# show processes cpu sorted | exclude 0.00          ! check CPU headroom first
R3(config)# no logging console                         ! never debug to the console
R3(config)# logging buffered 64000 debugging
R3# debug ip packet DBG-SRV1                           ! filtered by an ACL that matches only PC1 <-> SRV1
R3# (run one ping from PC1, wait 5 seconds)
R3# undebug all
R3# show logging | include IP: s=
```

`debug ip packet` shows only process-switched packets. On platforms that CEF-switch transit traffic (most hardware) you may
see nothing even though traffic flows; there, use ACL counters or Embedded Packet Capture instead. Keep debugs short and
always end with `undebug all`.

**Task 7 — Verify with IP SLA and close the tickets.** `show ip sla statistics` must show `OK` for both probes with a lower
RTT than during T2; `show track 10` must be `Up`.

## 9. Verification

| # | Check | Expected (final) |
|---|---|---|
| 1 | R1 `show ip ospf neighbor` | R2 (via Gi0/0) and R3 (via Gi0/2) `FULL` |
| 2 | R1 `show ip route 10.0.100.0` | `O` via 10.255.12.2, metric 2 |
| 3 | R2 `show ip route 10.0.10.0` | `O` via 10.255.12.1 (no static) |
| 4 | PC1 / SRV1 `traceroute -n` | Both directions 3 hops through the primary link |
| 5 | R1 `ping 10.0.100.10 source Gi0/1 repeat 100` | 100 % success |
| 6 | R1 `show ip sla statistics` | Probe 10 and 20: `Latest operation return code: OK` |
| 7 | R1 `show track 10` | `Reachability is Up` |
| 8 | Shut R1 Gi0/0, wait, re-run 4 and 6, then `no shutdown` | Traffic fails over via R3 and returns to the primary path |

## 10. Expected Output

Representative output during **T1** (initial configs):

```text
R1# ping 10.0.100.10 source GigabitEthernet0/1
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 10.0.100.10, timeout is 2 seconds:
Packet sent with a source address of 10.0.10.1
.....
Success rate is 0 percent (0/5)

R1# show ip sla statistics 10
IPSLAs Latest Operation Statistics
IPSLA operation id: 10
        Latest RTT: NoConnection/Busy/Timeout
Latest operation start time: 09:12:40 UTC Wed Dec 9 2026
Latest operation return code: Timeout
Number of successes: 0
Number of failures: 18
```

Representative output during **T3**:

```text
R2# show ip route 10.0.10.0
Routing entry for 10.0.10.0/24
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.255.23.1
      Route metric is 0, traffic share count is 1

R3# show logging | include IP: s=
IP: s=10.0.100.10 (GigabitEthernet0/1), d=10.0.10.10 (GigabitEthernet0/0), len 84, forward
```

Representative output after all fixes:

```text
R1# show ip sla statistics 10
IPSLA operation id: 10
        Latest RTT: 2 milliseconds
Latest operation return code: OK
Number of successes: 61
Number of failures: 18
```

## 11. Troubleshooting Scenarios

Ticket template (use one per fault):

| Field | Content |
|---|---|
| ID / title | e.g. T1 — Branch users cannot reach SRV1 |
| Symptom and scope | Who is affected, what fails, what still works, since when |
| Evidence | Commands with the relevant output lines (ping/traceroute/SLA/debug) |
| Root cause | One sentence, technical |
| Fix | Exact commands, device, time |
| Verification | Tests repeated after the fix |
| Prevention | What would have stopped it (review, template, monitoring) |

**Fault 1 (T1) — USERS subnet not advertised into OSPF (R1)**

- *Symptoms:* PC1 → SRV1 fails; R1 → SRV1 works from its transit address; IP SLA 10 times out.
- *Evidence:* SRV1 `traceroute -n 10.0.10.10` stops after R3 (`!H` or `*`); R3 and R2 have no OSPF route to 10.0.10.0/24;
  R1 `show ip protocols` lists no network statement covering 10.0.10.0/24. R2's leftover static (Fault 3) sends replies to R3,
  which has nowhere to send them.
- *Fix:* `router ospf 1`, `network 10.0.10.0 0.0.0.255 area 0`. The interface stays passive (default) — passive means
  "advertise, but no Hellos", which is right for a user LAN.

**Fault 2 (T2) — Primary link left passive (R1)**

- *Symptoms:* everything works but over the backup path (4 hops, higher RTT).
- *Evidence:* `show ip ospf neighbor` on R1 lists only R3; `show ip ospf interface Gi0/0` says `No Hellos (Passive interface)`.
- *Root cause:* `passive-interface default` was added for security, but only Gi0/2 was re-enabled.
- *Fix:* `router ospf 1`, `no passive-interface GigabitEthernet0/0`. Verify the adjacency reaches `FULL` and the route changes.

**Fault 3 (T3) — Static route overrides OSPF and causes asymmetric routing (R2)**

- *Symptoms:* forward path primary, return path via R3; RTT slightly higher; stateful devices on the primary link would drop sessions.
- *Evidence:* traceroute in both directions differs; R2 `show ip route 10.0.10.0` → `Known via "static", distance 1`;
  conditional debug on R3 shows return packets transiting it.
- *Root cause:* a static route from a past migration (AD 1) wins over OSPF (AD 110) regardless of cost.
- *Fix:* `no ip route 10.0.10.0 255.255.255.0 10.255.23.1`. If a backup static is ever needed, make it a **floating static**
  with an AD above 110 (e.g. `... 10.255.23.1 250`).

**Fault 4 (tooling) — Debug floods the console**

- *Break it:* `logging console debugging`, then `debug ip packet` without an ACL during a ping sweep.
- *Symptoms:* the console becomes unusable; CPU rises.
- *Fix:* from a second session `undebug all`; then `no logging console`, buffered logging and an ACL-filtered debug (Task 6).

## 12. Final Solution

| Ticket | Device | Change |
|---|---|---|
| T1 | R1 | `network 10.0.10.0 0.0.0.255 area 0` |
| T2 | R1 | `no passive-interface GigabitEthernet0/0` |
| T3 | R2 | `no ip route 10.0.10.0 255.255.255.0 10.255.23.1` |
| Monitoring | R1 | IP SLA 10 (ICMP) and 20 (TCP 80), track 10 |

Final configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- A ping that works from the router but not from the LAN is almost always a **return-route** problem — source your pings.
- Traceroute in **both** directions; asymmetric paths are invisible from one side.
- Administrative distance decides between sources (static 1, OSPF 110); metric only decides within one source.
- `passive-interface` stops Hellos but still advertises the subnet; `network` statements decide what is advertised.
- IP SLA turns "users say it is slow" into numbers with timestamps — ideal ticket evidence and a trigger for tracking.
- Debug narrowly, to the buffer, for seconds, and always `undebug all`.
- A ticket is closed only when cause, fix, verification and prevention are written down.

### References

- Cisco — Understanding the Ping and Traceroute Commands: <https://www.cisco.com/c/en/us/support/docs/ios-nx-os-software/ios-software-releases-121-mainline/12778-ping-traceroute.html>
- Cisco IP SLAs Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipsla/configuration/15-mt/sla-15-mt-book.html>
- Cisco — Important Information on Debug Commands: <https://www.cisco.com/c/en/us/support/docs/dial-access/integrated-services-digital-networks-isdn-channel-associated-signaling-cas/10374-debug.html>

## 14. Cleanup and Reset

1. **Stop debugs and probes:** `undebug all` on every router; on R1 `no ip sla schedule 10`, `no ip sla schedule 20`,
   `no track 10`, `no ip sla 10`, `no ip sla 20` if the router is reused for another lab.
2. **Restore console logging** if you changed it: `logging console informational`.
3. **Repeat the lab:** `write erase` and `reload` without saving, then push the faulty state with
   `python3 tools/gns3_lab.py push <lab-dir> --server <url> --configs initial`.
4. **Hosts:** flush the addresses on PC1/SRV1 (`ip addr flush dev eth0`) and stop nginx if the VMs are reused.
5. **Emulator project:** delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`) or stop,
   wipe and delete the CML lab.
