# Lab 20-02 — Diagnostic Toolkit: Extended Ping/Traceroute, Syslog, SNMPv3, Conditional Debugs and a First IP SLA

**Scope:** Exam — ENCOR 350-401 v1.2 (4.1 diagnose problems with debugs, conditional debugs, traceroute, ping, SNMP and syslog; 4.4 IP SLA basics)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-02-diagnostic-toolkit-ping-debug-snmp` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Cat8000v 17.9+ (or IOSv) for R1, IOSv 15.9 for R2/R3, Ubuntu NMS and a Linux server container — see lab.yaml `requirements`; 5 nodes fit CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 4.1, 4.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build the baseline every diagnosis depends on: NTP, millisecond timestamps, buffered and remote syslog, SNMPv3 authPriv with traps.
- Read syslog severities and change what reaches the server with `logging trap`.
- Use extended ping (source, repeat, timeout, size sweep with the DF bit) to locate an MTU bottleneck.
- Use extended traceroute and explain why `* * *` does not always mean the path is broken.
- Limit debug output with an ACL (`debug ip packet <acl> detail`) and with a debug condition (`debug condition interface`).
- Configure a first IP SLA icmp-echo and path-echo operation, schedule it and read its statistics.

## 2. Scenario

The HQ team reaches an application server (SRV1, 10.0.30.10) across two transit routers. Two
tickets are open: **NET-2040** — "small web pages load, large file downloads hang" and
**NET-2041** — "the monitoring team's traceroute stops after the first hop, so they assume the
WAN is down, yet users can work". You are the on-call engineer. Before touching anything you
build a monitoring baseline, then you prove each root cause with evidence instead of guessing.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ edge, SNMPv3 agent, IP SLA source | Cat8000v 17.9+ (IOSv works for every task) | 1 |
| R2 | Transit router, owns the 1400-byte link | IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| R3 | Server-site router | IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SRV1 | Application server | Alpine or Ubuntu container | 1 |
| NMS | NTP, rsyslog, SNMP manager, snmptrapd | Ubuntu 22.04/24.04 | 1 |

All software is free except the Cisco images, which come with CML (Free or Personal) or your own licence.

## 4. Topology

```mermaid
flowchart LR
    NMS["NMS<br/>eth0 10.0.99.50/24"] -- "10.0.99.0/24<br/>Gi2 .1" --- R1["R1 Cat8000v<br/>Lo0 10.0.0.1"]
    R1 -- "Gi1 .1 — 10.255.12.0/30 — Gi0/0 .2" --- R2["R2 IOSv<br/>Lo0 10.0.0.2"]
    R2 -- "Gi0/1 .1 — 10.255.23.0/30 (ip mtu 1400) — Gi0/0 .2" --- R3["R3 IOSv<br/>Lo0 10.0.0.3"]
    R3 -- "Gi0/1 .1 — 10.0.30.0/24" --- SRV1["SRV1<br/>10.0.30.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID, ping/IP SLA source |
| R1 | Gi1 | 10.255.12.1/30 | to R2 |
| R1 | Gi2 | 10.0.99.1/24 | Management, syslog/SNMP source |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | to R1 |
| R2 | Gi0/1 | 10.255.23.1/30 | to R3, `ip mtu 1400` |
| R3 | Loopback0 | 10.0.0.3/32 | Router ID |
| R3 | Gi0/0 | 10.255.23.2/30 | to R2, `ip mtu 1400` |
| R3 | Gi0/1 | 10.0.30.1/24 | Server LAN gateway |
| SRV1 | eth0 | 10.0.30.10/24, gw 10.0.30.1 | Application server |
| NMS | eth0 | 10.0.99.50/24, gw 10.0.99.1 | NTP, syslog, SNMP |

## 6. VLAN Table

Not applicable — every link is a routed point-to-point or single-subnet segment; there is no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | Start from addressing and OSPF only (build the rest in the tasks) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | Same as final (the MTU is the provider's, not a fault you remove) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) — contains the NET-2041 fault | [configs/final/R3.cfg](configs/final/R3.cfg) |

NMS preparation (Ubuntu):

```bash
sudo apt install -y chrony rsyslog snmp snmptrapd tcpdump
echo "allow 10.0.0.0/8" | sudo tee -a /etc/chrony/chrony.conf && sudo systemctl restart chrony
# rsyslog: uncomment the imudp module and input lines (UDP 514) in /etc/rsyslog.conf
sudo sed -i 's/^#module(load="imudp")/module(load="imudp")/; s/^#input(type="imudp" port="514")/input(type="imudp" port="514")/' /etc/rsyslog.conf
sudo systemctl restart rsyslog
sudo ip route add 10.0.0.0/8 via 10.0.99.1
```

## 8. Implementation Steps

**Task 1 — Addressing, OSPF and time.** Apply addressing and OSPF from the final configs (R1 without
the SNMP, logging and IP SLA blocks; R3 from `configs/initial`). Configure `clock timezone UTC 0 0`,
`ntp server 10.0.99.50` and both `service timestamps ... datetime msec` lines on all routers.
Wait until `show ntp associations` shows `*` next to 10.0.99.50 — logs from three devices are
useless for correlation if their clocks disagree.

**Task 2 — Syslog baseline.** On R1:

```text
logging buffered 64000 debugging
logging console warnings
logging source-interface GigabitEthernet2
logging trap notifications
logging host 10.0.99.50
```

`shutdown` then `no shutdown` R1 Loopback0 and find `%LINK-5-CHANGED` and `%LINEPROTO-5-UPDOWN`
in `/var/log/syslog` on the NMS (`grep 10.0.99.1 /var/log/syslog`). Now set `logging trap warnings`
and repeat: the level-5 messages appear in `show logging` (buffer, level 7) but no longer reach the
server. Restore `logging trap notifications`. Write down which levels each destination receives.

**Task 3 — SNMPv3 authPriv and traps.** Apply the `SNMP-NMS` ACL, `NOC-VIEW`, `NOC-GRP` (with
`priv` and `access SNMP-NMS`), the user `nocuser` (replace both `CHANGE_ME_LAB_ONLY` values with
your own lab keys of at least 8 characters), `snmp-server trap-source`, `snmp-server enable traps
snmp linkdown linkup` and `snmp-server host 10.0.99.50 version 3 priv nocuser`. On the NMS:

```bash
read -rs AUTHKEY; read -rs PRIVKEY
snmpget  -v3 -l authPriv -u nocuser -a SHA -A "$AUTHKEY" -x AES -X "$PRIVKEY" 10.0.99.1 SNMPv2-MIB::sysUpTime.0
snmpwalk -v3 -l authPriv -u nocuser -a SHA -A "$AUTHKEY" -x AES -X "$PRIVKEY" 10.0.99.1 IF-MIB::ifOperStatus
```

To receive the v3 trap, find R1's engine ID with `show snmp engineID`, then add to
`/etc/snmp/snmptrapd.conf`: `createUser -e 0x<engineID> nocuser SHA <authkey> AES <privkey>` and
`authUser log nocuser`, run `sudo snmptrapd -f -Lo`, and shut/no shut R1 Loopback0. You should see
a `linkDown` then `linkUp` notification naming `ifIndex` of Loopback0.

**Task 4 — Ticket NET-2040: reproduce with extended ping.** From R1:

```text
ping 10.0.30.10 source Loopback0 repeat 20
ping 10.0.30.10 source Loopback0 size 1500 df-bit
ping 10.0.30.10 source Loopback0 size 1500
```

Small packets succeed; 1500 bytes with DF set returns `M` (could not fragment); without DF it
succeeds because R2 fragments. Run the interactive extended ping (`ping` with no arguments) with
**Sweep range of sizes** = yes, min 1380, max 1420, interval 4, **Set DF bit** = yes,
**Source** = Loopback0. Record the largest size that returns `!`. Expected: 1400.

**Task 5 — Locate the bottleneck with traceroute and show commands.** `traceroute 10.0.30.10 source
Loopback0 numeric` lists the hops; then on each hop run `show ip interface <egress> | include MTU`.
R2 Gi0/1 and R3 Gi0/0 report 1400. Conclusion for the ticket: the provider circuit carries only
1400-byte IP packets and hosts sending 1500 bytes with DF set (TCP with PMTUD) rely on ICMP
"fragmentation needed" messages reaching them. Remediation options for the report: allow ICMP
type 3 code 4 end to end, or clamp TCP MSS on the LAN interface of R3 (`ip tcp adjust-mss 1360`).
Apply `ip tcp adjust-mss 1360` on R3 Gi0/1 (the server LAN) and record the decision.

**Task 6 — Ticket NET-2041: traceroute stops after R2.** With R3 still on its initial config:

```text
R1# traceroute 10.0.30.10 source Loopback0 numeric timeout 2 probe 2
R1# ping 10.0.30.10 source Loopback0
```

Ping works, traceroute shows `10.255.12.2` then `* *` to the end. Compare with the NMS: `traceroute
-I 10.0.30.10` (ICMP echo probes) completes, `traceroute 10.0.30.10` (UDP probes) does not. The
difference between the two probe types is the clue: something drops UDP 33434+ beyond R2.

**Task 7 — Prove it with an ACL-limited debug.** On R3 enable buffered debugging only for the test
traffic so the router is not flooded:

```text
R3(config)# access-list 110 permit udp host 10.0.0.1 any range 33434 33534
R3(config)# access-list 110 permit icmp host 10.0.0.1 any
R3# terminal monitor
R3# debug ip packet 110 detail
R1# traceroute 10.0.0.3 source Loopback0 numeric probe 1
R3# show ip access-lists WAN-IN
R3# undebug all
```

Packets addressed to R3 itself are process-switched, so they appear in the debug; the `WAN-IN`
hit counter on `deny udp any any range 33434 33534` increases with every probe. Fix: remove the
legacy line (`ip access-list extended WAN-IN` / `no deny udp any any range 33434 33534`) or the
whole ACL as in the final config, and rerun the traceroute — it now reaches 10.0.30.10.

**Task 8 — Conditional debug on an interface.** On R2, OSPF hellos arrive on two interfaces. Show
only the R3-facing ones:

```text
R2# debug condition interface GigabitEthernet0/1
R2# debug ip ospf hello
R2# show debug condition
R2# show logging | include OSPF
R2# undebug all
R2# no debug condition all
```

Compare the number of hello lines with and without the condition (run `debug ip ospf hello` alone
for 30 s first). Write down: the condition ID, the interface it limits, and that removing the last
condition prints a warning that all debug output will be shown again.

**Task 9 — First IP SLA.** On R1 configure operation 1 (icmp-echo to 10.0.30.10 from Loopback0,
threshold 300 ms, timeout 1000 ms, every 30 s, 2 hours of statistics) and operation 2 (path-echo to
10.0.30.10 from 10.0.0.1, every 120 s), then schedule both `life forever start-time now`. Watch
`show ip sla statistics 1` for two cycles. Shut R2 Gi0/1 for one minute: the return code changes to
`Timeout`, the failure counter increases, and syslog shows the OSPF adjacency loss with the same
timestamp range. Restore the interface.

## 9. Verification

| Command | What it proves |
|---|---|
| `show ntp associations` / `show clock detail` | Clocks synchronised (`*`, time source NTP) |
| `show logging` (header) | Buffer at debugging, console at warnings, trap at notifications, host 10.0.99.50 with messages logged |
| `grep 10.0.99.1 /var/log/syslog` (NMS) | Level 5 messages arrive at the server |
| `show snmp user`, `show snmp group`, `show snmp host` | nocuser in NOC-GRP, security model v3 priv, trap host configured |
| `snmpwalk ... IF-MIB::ifOperStatus` (NMS) | SNMPv3 authPriv works from the permitted NMS |
| Extended ping sweep with DF | Largest successful size = 1400 → path MTU |
| `show ip interface GigabitEthernet0/1 \| include MTU` (R2) | Bottleneck is the R2–R3 circuit |
| `traceroute 10.0.30.10 source Loopback0 numeric` (after fix) | Three hops, all answering |
| `show ip access-lists WAN-IN` (before fix) | Deny counter equals the number of probes sent |
| `show debug condition` | Condition 1 limits output to Gi0/1 |
| `show ip sla statistics 1`, `show ip sla configuration 1` | Operation running, return code OK, RTT recorded |

## 10. Expected Output

Representative output; addresses come from this lab, timings will differ.

```text
R1# ping
Protocol [ip]:
Target IP address: 10.0.30.10
Repeat count [5]: 1
Datagram size [100]:
Timeout in seconds [2]:
Extended commands [n]: y
Source address or interface: Loopback0
Type of service [0]:
Set DF bit in IP header? [no]: yes
Validate reply data? [no]:
Data pattern [0x0000ABCD]:
Loose, Strict, Record, Timestamp, Verbose[none]:
Sweep range of sizes [n]: y
Sweep min size [36]: 1380
Sweep max size [18024]: 1420
Sweep interval [1]: 4
Type escape sequence to abort.
Sending 11, [1380..1420]-byte ICMP Echos to 10.0.30.10, timeout is 2 seconds:
Packet sent with a source address of 10.0.0.1
Packet sent with the DF bit set
!!!!!!MMMMM
Success rate is 54 percent (6/11), round-trip min/avg/max = 2/3/5 ms
```

```text
R1# traceroute 10.0.30.10 source Loopback0 numeric probe 2
Type escape sequence to abort.
Tracing the route to 10.0.30.10
VRF info: (vrf in name/id, vrf out name/id)
  1 10.255.12.2 2 msec 1 msec
  2 *  *
  3 *  *
```

```text
R3# show ip access-lists WAN-IN
Extended IP access list WAN-IN
    10 deny udp any any range 33434 33534 (12 matches)
    20 permit ip any any (418 matches)
```

```text
R2# show debug condition
Condition 1: interface Gi0/1 (1 flags triggered)
        Flags: Gi0/1
```

```text
R1# show ip sla statistics 1
IPSLAs Latest Operation Statistics

IPSLA operation id: 1
        Latest RTT: 3 milliseconds
Latest operation start time: 10:42:31 UTC Tue Dec 22 2026
Latest operation return code: OK
Number of successes: 24
Number of failures: 2
Operation time to live: Forever
```

## 11. Troubleshooting Scenarios

**Fault A — SNMPv3 walk times out from the NMS**

- *Break it:* `snmp-server group NOC-GRP v3 auth read NOC-VIEW access SNMP-NMS` (auth instead of priv) while the NMS keeps `-l authPriv`; or change the ACL to permit 10.0.99.51.
- *Symptoms:* `snmpwalk` → `Timeout: No Response from 10.0.99.1` (ACL) or an `authorizationError`/`unknownSecurityName` report (group/level mismatch).
- *Diagnose:* `show snmp group` (security level), `show snmp user` (auth SHA, priv AES128), `show snmp | include Unknown|Illegal|security`, `sudo tcpdump -ni eth0 udp port 161` on the NMS.
- *Fix:* group level `priv` to match the user and the NMS request; permit the real NMS address.

**Fault B — Syslog server receives nothing**

- *Break it:* `logging source-interface Loopback0` on R1 while the NMS has no route to 10.0.0.1 (remove the NMS static route), or set `logging trap errors`.
- *Symptoms:* `show logging` shows the host but no new messages in `/var/log/syslog`.
- *Diagnose:* `show logging | include Trap|10.0.99.50` (messages lines logged), `sudo tcpdump -ni eth0 udp port 514` on the NMS. No packets at all with a working route means the trap level filters the messages; packets from an unexpected source mean the source-interface changed (check rsyslog filters that match on the sender).
- *Fix:* restore `logging trap notifications`; source from an address the NMS can route back to only if it is needed for TCP/TLS syslog.

**Fault C — A debug floods the console**

- *Break it:* `logging console debugging` and `debug ip packet` without an ACL while a continuous ping runs.
- *Symptoms:* the console is unusable, CPU rises (`show processes cpu sorted | exclude 0.00`).
- *Fix:* from another session: `undebug all`; then `logging console warnings`, use ACL or interface conditions, read debugs from the buffer with `show logging`.

**Fault D — IP SLA never starts**

- *Break it:* configure `ip sla 1` but omit `ip sla schedule 1 ...`.
- *Symptoms:* `show ip sla statistics 1` → `Number of successes: Unknown`, `Operation time to live: 0`; `show ip sla summary` shows the operation in a pending state.
- *Fix:* add the schedule. To change an operation that is running you must `no ip sla 1` and re-enter it.

## 12. Final Solution

R1, R2 and R3 are synchronised to the NMS and log with millisecond timestamps; R1 sends level 0–5
messages to the NMS, answers SNMPv3 authPriv only from 10.0.99.50 and sends linkUp/linkDown traps.
NET-2040 is explained by the 1400-byte provider circuit (evidence: DF sweep and interface MTU) and
mitigated with TCP MSS clamping; NET-2041 was a legacy ACL line on R3 dropping UDP traceroute
probes (evidence: ACL-limited debug and hit counters). IP SLA operations 1 and 2 keep measuring the
path. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- Synchronise time first; every other tool relies on timestamps you can compare.
- `logging trap` filters only what goes to the server; the buffer and console have their own levels.
- A DF-bit size sweep finds path MTU in one command; `M` means a router could not fragment.
- `* * *` in traceroute proves only that probes or their replies were not answered — compare UDP and ICMP traceroute and ping before declaring an outage.
- Limit debugs with an ACL or a condition, send them to the buffer, and always finish with `undebug all` and `no debug condition all`.
- IP SLA turns a one-off ping into continuous evidence.

## 14. Cleanup and Reset

1. On every router: `undebug all`, `no debug condition all`, `terminal no monitor`.
2. R1: `no ip sla 1`, `no ip sla 2`, `no snmp-server host 10.0.99.50 version 3 priv nocuser`, `no snmp-server user nocuser NOC-GRP v3`, `no snmp-server group NOC-GRP v3 priv`, `no logging host 10.0.99.50`.
3. R3: `no access-list 110`; to repeat the lab, reload `configs/initial/R3.cfg` (`configure replace` from flash or re-paste).
4. NMS: remove the `createUser` line from `/etc/snmp/snmptrapd.conf`, stop `snmptrapd`, `sudo ip route del 10.0.0.0/8`.
5. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-02-diagnostic-toolkit-ping-debug-snmp --replace`. CML: Stop → Wipe → Delete.
