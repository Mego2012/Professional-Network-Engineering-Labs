# Lab 02-02 — TCP and UDP Behaviour, Ports, ARP and ICMP with Packet Captures

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-02-02-transport-ports-mtu` |
| Track / Module | CCNA — [02 OSI and TCP/IP Models](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes: fits CML-Free); Packet Tracer partially |
| Requirements | 2 x Cisco IOSv 15.9 + 1 x IOSvL2 15.2 (CML licence or own images; CML-Free uses IOL) ; free Debian/Ubuntu containers and Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.5, 1.6, 3.2, 4.2, 4.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Show, with captures, how TCP and UDP behave toward an **open**, a **closed** and a **filtered** port, and explain why a port scanner can tell them apart.
- Identify well-known and ephemeral ports in real sessions (HTTP, SSH, DNS, NTP) from both the client and the router side.
- Observe ARP in detail: cache aging, proxy ARP answering for a host with a wrong mask, and why proxy ARP is disabled in hardened designs.
- Classify ICMP messages by type and code (echo, time exceeded, port unreachable, administratively prohibited, fragmentation needed).
- Demonstrate path MTU discovery across a reduced-MTU link and fix a TCP-side problem with MSS clamping.

## 2. Scenario

Lab 02-01 followed one packet through the layers. The operations team now wants engineers who can
read a capture of a *failing* application and say which layer and which protocol mechanism is
responsible. The link between the two sites will soon become a VPN tunnel with a smaller MTU, and
the security team is about to filter some server ports. Before that happens you must document, with
evidence, what clients see in each case so that the help desk can recognise it.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Client gateway, SSH server, MSS clamping | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | Server gateway, DNS + NTP server, port filter | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | Client LAN switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1 | Client | Debian/Ubuntu container | PC-PT (partial) | 1 |
| SRV1 | Server | Debian/Ubuntu container with python3 | Server-PT (partial) | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (2) and IOSvL2 15.2 (1) — licensed Cisco images, included with CML; CML-Free substitutes IOL/IOL-L2.
- Linux containers (free) with: `tcpdump curl netcat-openbsd dnsutils traceroute openssh-client python3` and an NTP query tool (`ntpsec-ntpdate` provides `ntpdate`, or use `sntp`). Package names are for Debian/Ubuntu; adapt for Alpine.
- Wireshark (free) to capture on emulator links.
- 5 nodes — fits CML-Free.
- **Packet Tracer:** Simulation mode shows ARP, ICMP, DNS, TCP and UDP PDUs and supports `ip mtu`, but it has no Linux tools; Tasks 2 and 6 cannot be done there.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.10.11/24"] -- "eth0 — Gi0/1" --- SW1
    SW1 -- "Gi0/0 — Gi0/0<br/>192.168.10.0/24" --- R1["R1<br/>.1 / SSH<br/>MSS 1360"]
    R1 -- "Gi0/1 .1 — .2 Gi0/1<br/>10.255.0.0/30<br/>ip mtu 1400" --- R2["R2<br/>DNS, NTP<br/>ACL SRV1-PORTS in"]
    R2 -- "Gi0/0 .1 — eth0<br/>192.168.20.0/24" --- SRV1["SRV1<br/>192.168.20.10<br/>TCP 80, UDP 5005"]
```

Capture points: **C1** PC1–SW1, **C2** R1–R2, **C3** R2–SRV1.

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Services / notes |
|---|---|---|---|---|
| R1 | Gi0/0 | 192.168.10.1/24 | — | SSH (TCP 22), proxy ARP off, MSS 1360 |
| R1 | Gi0/1 | 10.255.0.1/30 | — | IP MTU 1400 |
| R2 | Gi0/1 | 10.255.0.2/30 | — | IP MTU 1400, ACL SRV1-PORTS inbound |
| R2 | Gi0/0 | 192.168.20.1/24 | — | DNS server (UDP 53), NTP server (UDP 123) |
| PC1 | eth0 | 192.168.10.11/24 | 192.168.10.1 | Client, DNS server 192.168.20.1 |
| SRV1 | eth0 | 192.168.20.10/24 | 192.168.20.1 | HTTP 80, UDP 5005 open; TCP 8080 / UDP 5006 filtered; TCP 81 / UDP 5007 closed |

### Port reference used in the lab

| Port | Protocol | Service | Expected state |
|---|---|---|---|
| 22 | TCP | SSH on R1 | open |
| 53 | UDP | DNS on R2 | open |
| 80 | TCP | HTTP on SRV1 | open |
| 81 | TCP | nothing listening | closed → RST |
| 8080 | TCP | filtered by R2 | filtered → ICMP 3/13, or silence |
| 123 | UDP | NTP on R2 | open |
| 5005 | UDP | `nc` listener on SRV1 | open (no reply unless the application answers) |
| 5006 | UDP | filtered by R2 | filtered |
| 5007 | UDP | nothing listening | closed → ICMP 3/3 port unreachable |
| 32768–60999 | TCP/UDP | Linux ephemeral (client) range | `cat /proc/sys/net/ipv4/ip_local_port_range` |

## 6. VLAN Table

Not applicable — SW1 uses its default VLAN 1 for the single client LAN.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Start from the Lab 02-01 configuration or from blank devices; Tasks 4–7 add the features step by
step, so leave `ip mtu`, `ip tcp adjust-mss`, `no ip proxy-arp` and the ACL out at first.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and address.** Apply interface addresses and static routes. Hosts:

```bash
# PC1
sudo ip address add 192.168.10.11/24 dev eth0 && sudo ip route add default via 192.168.10.1
echo "nameserver 192.168.20.1" | sudo tee /etc/resolv.conf
# SRV1
sudo ip address add 192.168.20.10/24 dev eth0 && sudo ip route add default via 192.168.20.1
sudo python3 -m http.server 80 &          # TCP 80
nc -u -l -k -p 5005 &                     # UDP 5005 (netcat-openbsd syntax: nc -u -l 5005 also works)
```

On R2 add DNS and NTP: `ip dns server`, `ip host www.lab.example.com 192.168.20.10`, `ntp master 4`.
On R1 enable SSH (see the final config; run `crypto key generate rsa modulus 2048`).

**Task 2 — Open, closed, filtered (TCP).** Start `sudo tcpdump -ni eth0 'not arp'` on PC1, then:

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://192.168.20.10/      # open
curl -m 5 http://192.168.20.10:81/                                   # closed
```

Then configure the filter on R2 and test TCP 8080 twice:

```text
R2(config)# ip access-list extended SRV1-PORTS
R2(config-ext-nacl)#  deny tcp any host 192.168.20.10 eq 8080
R2(config-ext-nacl)#  deny udp any host 192.168.20.10 eq 5006
R2(config-ext-nacl)#  permit ip any any
R2(config)# interface GigabitEthernet0/1
R2(config-if)#  ip access-group SRV1-PORTS in
```

```bash
curl -m 5 http://192.168.20.10:8080/      # first: R2 returns ICMP type 3 code 13
```

```text
R2(config)# interface GigabitEthernet0/1
R2(config-if)#  no ip unreachables         ! now drop silently
```

```bash
curl -m 5 http://192.168.20.10:8080/      # second: no answer at all -> timeout
```

| Result | What the client sees | Capture |
|---|---|---|
| Open | Handshake completes | SYN → SYN-ACK → ACK, data, FIN/ACK exchange |
| Closed | `Connection refused` immediately | SYN → RST,ACK from SRV1 |
| Filtered (unreachables on) | `No route to host` / `administratively prohibited` | SYN → ICMP 3/13 from 10.255.0.2 |
| Filtered (silent) | Timeout after retries | SYN, SYN retransmissions, nothing back |

Re-enable `ip unreachables` on R2 Gi0/1 afterwards — disabling unreachables everywhere also hides
useful errors such as *fragmentation needed* (Task 6).

**Task 3 — Open, closed, filtered (UDP).**

```bash
echo hello | nc -u -w1 192.168.20.10 5005    # open: datagram delivered, no reply expected
echo hello | nc -u -w1 192.168.20.10 5007    # closed: SRV1 returns ICMP 3/3
echo hello | nc -u -w1 192.168.20.10 5006    # filtered: silence (or ICMP 3/13)
dig @192.168.20.1 www.lab.example.com        # UDP 53 request/response
sudo ntpdate -q 192.168.20.1                  # UDP 123 (or: sntp 192.168.20.1)
```

UDP has no handshake: "open" and "silently filtered" look identical to the sender unless the
application replies. This is why UDP scanning is slow and ambiguous.

**Task 4 — Ports from the router's view.** Open an SSH session from PC1 to R1
(`ssh netadmin@192.168.10.1`), then on R1:

```text
R1# show tcp brief
R1# show ip sockets
```

Match the local port 22 and PC1's ephemeral port with `ss -tn` on PC1.

**Task 5 — ARP and proxy ARP.**

```text
R1# show ip arp
R1# show interfaces GigabitEthernet0/0 | include ARP
```

Change PC1's mask to /16 (`sudo ip address flush dev eth0; sudo ip address add 192.168.10.11/16 dev eth0;
sudo ip route add default via 192.168.10.1`). PC1 now thinks 192.168.20.10 is local and ARPs for it.
With proxy ARP enabled (IOS default) R1 answers with **its own** MAC and the ping works. Then:

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)#  no ip proxy-arp
```

Flush PC1's cache (`sudo ip neigh flush all`): the ARP request for 192.168.20.10 is no longer
answered and the ping fails. Proxy ARP hides addressing mistakes and enlarges the ARP cache of
every host; hardened designs disable it. Restore the /24 mask. Finally set `arp timeout 1800` on R1
and check the *ARP Timeout* line again (the IOS default is 4 hours).

**Task 6 — ICMP and path MTU discovery.**

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)#  ip mtu 1400
R2(config)# interface GigabitEthernet0/1
R2(config-if)#  ip mtu 1400
```

```bash
ping -c 2 -M do -s 1372 192.168.20.10    # 1372 + 8 ICMP + 20 IP = 1400 -> passes
ping -c 2 -M do -s 1472 192.168.20.10    # 1500 bytes, DF set -> R1 returns ICMP 3/4, mtu 1400
traceroute -n 192.168.20.10              # ICMP 11/0 Time Exceeded from each hop
```

On R1 `debug ip icmp` shows the *frag. needed and DF set unreachable sent* message. Linux caches the
learned MTU: `ip route get 192.168.20.10` shows `mtu 1400` afterwards.

**Task 7 — TCP MSS clamping.** Clear the cached MTU (`sudo ip route flush cache`), capture on C1 and
run `curl http://192.168.20.10/`. The SYN carries MSS 1460. Then:

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)#  ip tcp adjust-mss 1360
```

Repeat: in the capture on C2 the SYN's MSS option is 1360 (rewritten by R1). 1360 + 20 TCP + 20 IP =
1400, so TCP segments fit the link without relying on ICMP — which matters when a firewall drops
ICMP and PMTUD fails ("PMTUD black hole").

## 9. Verification

| Command | What it proves |
|---|---|
| PC1 `curl` to :80, :81, :8080 | Open / closed / filtered TCP behaviour |
| PC1 `nc -u` to 5005, 5007, 5006 | UDP behaviour; ICMP 3/3 only for the closed port |
| `show access-lists SRV1-PORTS` on R2 | Hit counters on the two deny entries |
| `dig @192.168.20.1 www.lab.example.com` | DNS answer 192.168.20.10 over UDP 53 |
| `show ntp status` on R2 / `ntpdate -q` on PC1 | NTP master answers on UDP 123 |
| `show tcp brief` on R1 | SSH session with local port 22 and PC1's ephemeral port |
| `show ip interface Gi0/0 \| include Proxy` on R1 | *Proxy ARP is disabled* |
| `show ip interface Gi0/1 \| include MTU` on R1/R2 | *MTU is 1400 bytes* |
| PC1 `ping -M do -s 1472` | ICMP fragmentation needed with mtu 1400 |
| Capture of a SYN through R1 | MSS option 1360 |

## 10. Expected Output

Representative output (ports, sequence numbers and timings will differ):

```text
PC1$ sudo tcpdump -ni eth0 'tcp port 81 or icmp'
10:02:11.120 IP 192.168.10.11.49822 > 192.168.20.10.81: Flags [S], seq 31415, win 64240, options [mss 1460,...]
10:02:11.123 IP 192.168.20.10.81 > 192.168.10.11.49822: Flags [R.], seq 0, ack 31416, win 0
10:02:20.410 IP 192.168.10.11.49830 > 192.168.20.10.8080: Flags [S], seq 9271, win 64240, options [mss 1460,...]
10:02:20.412 IP 10.255.0.2 > 192.168.10.11: ICMP host 192.168.20.10 unreachable - admin prohibited filter, length 68
10:02:31.002 IP 192.168.20.10 > 192.168.10.11: ICMP 192.168.20.10 udp port 5007 unreachable, length 34
```

```text
PC1$ ping -c 1 -M do -s 1472 192.168.20.10
PING 192.168.20.10 (192.168.20.10) 1472(1500) bytes of data.
From 192.168.10.1 icmp_seq=1 Frag needed and DF set (mtu = 1400)
```

```text
R1# show tcp brief
TCB       Local Address               Foreign Address             (state)
0F3A21C8  192.168.10.1.22             192.168.10.11.51544         ESTAB
```

```text
R2# show access-lists SRV1-PORTS
Extended IP access list SRV1-PORTS
    10 deny tcp any host 192.168.20.10 eq 8080 (4 matches)
    20 deny udp any host 192.168.20.10 eq 5006 (2 matches)
    30 permit ip any any (215 matches)
```

## 11. Troubleshooting Scenarios

**Fault A — "The website hangs, but ping works" (PMTUD black hole)**

- *Break it:* remove `ip tcp adjust-mss 1360` from R1 Gi0/0 and add `no ip unreachables` on R2 Gi0/0 and
  R1 Gi0/0 (simulating devices that drop ICMP). For the download direction it is R2 that must tell SRV1
  to shrink its packets, so the ICMP that matters leaves R2 Gi0/0. Make SRV1 serve a large file
  (`dd if=/dev/urandom of=big.bin bs=1M count=2` in its web directory).
- *Symptoms:* `curl http://192.168.20.10/big.bin` connects (small handshake packets pass) and then
  stalls; small pages load. Ping with default size works.
- *Diagnose:* capture on C1: full-size segments from SRV1 never arrive; capture on C3: SRV1 keeps
  retransmitting 1500-byte segments and never receives ICMP 3/4; from PC1, `ping -M do -s 1472` gets no
  error message either.
- *Root cause:* packets larger than 1400 bytes with DF set are dropped at the tunnel-like link, and the
  ICMP that would have told the sender to shrink them is suppressed.
- *Fix:* re-enable `ip unreachables`, and clamp the MSS (`ip tcp adjust-mss 1360`) on the edge so TCP
  never depends on ICMP.

**Fault B — A typo in the filter blocks DNS**

- *Break it:* on R2 change line 20 to `deny udp any any eq 53` (meant to be 5006).
- *Symptoms:* web by IP works; `curl http://www.lab.example.com` fails with *Could not resolve host*; `dig`
  times out.
- *Diagnose:* `show access-lists SRV1-PORTS` — the DNS deny line increments; capture on C2 shows
  queries to UDP 53 and no responses.
- *Fix:* correct the entry. Lesson: test name resolution separately from connectivity.

**Fault C — Wrong mask hidden by proxy ARP**

- *Break it:* re-enable `ip proxy-arp` on R1 and give PC1 a /16 mask (Task 5).
- *Symptoms:* everything works — until proxy ARP is disabled during a hardening change and PC1 loses
  access to 192.168.20.0/24 only.
- *Diagnose:* `ip -4 address` on PC1 (/16); `ip neigh` shows 192.168.20.10 with R1's MAC address.
- *Fix:* correct the host mask; keep proxy ARP disabled.

## 12. Final Solution

R1: SSH-only VTY, proxy ARP off, MSS clamped to 1360 on the client LAN, IP MTU 1400 toward R2,
ARP timeout 30 minutes. R2: DNS server with host entries for SRV1, NTP master (stratum 4), IP MTU
1400 toward R1, and the SRV1-PORTS ACL inbound on the WAN interface filtering TCP 8080 and UDP 5006.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- TCP answers a closed port with RST; UDP answers with ICMP port unreachable (from the host); a filter answers with ICMP administratively prohibited (from the router) or not at all.
- UDP "open" and "silently filtered" look the same to the sender — application-level tests are needed.
- ICMP is not optional: blocking unreachables breaks path MTU discovery and turns MTU problems into hanging sessions. Clamp the TCP MSS on links with reduced MTU.
- Proxy ARP masks host misconfiguration; disable it and fix masks instead.
- Every observation in a capture maps to a layer: MAC/ARP (2), IP/ICMP/MTU (3), ports/flags/MSS (4), DNS/HTTP/NTP (7).

### References

- RFC 9293 — Transmission Control Protocol: <https://www.rfc-editor.org/rfc/rfc9293>
- RFC 768 — User Datagram Protocol: <https://www.rfc-editor.org/rfc/rfc768>
- RFC 792 — Internet Control Message Protocol: <https://www.rfc-editor.org/rfc/rfc792>
- RFC 1191 — Path MTU Discovery: <https://www.rfc-editor.org/rfc/rfc1191>
- Cisco — Resolve IPv4 fragmentation, MTU, MSS and PMTUD issues: <https://www.cisco.com/c/en/us/support/docs/ip/generic-routing-encapsulation-gre/25885-pmtud-ipfrag.html>

## 14. Cleanup and Reset

1. **Stop processes and captures:** stop `python3 -m http.server` and `nc` on SRV1 (`kill %1 %2` or
   Ctrl+C), stop tcpdump/Wireshark, delete `big.bin` and temporary `.pcap` files, and run `undebug all`
   on R1/R2.
2. **Remove the lab objects** if the routers are reused: on R2 `no ip access-list extended SRV1-PORTS`,
   `no ip dns server`, `no ip host www.lab.example.com`, `no ip host files.lab.example.com`, `no ntp master`;
   on both routers `no ip mtu` on Gi0/1; on R1 `no ip tcp adjust-mss` and `ip proxy-arp` (default) on Gi0/0.
3. **Or reset completely:** `write erase` and `reload` (answer `no` to *Save?*) on R1, R2 and SW1; remove
   the SSH keys with `crypto key zeroize rsa`.
4. **Hosts:** restart the containers, or `sudo ip address flush dev eth0`, `sudo ip route flush default`,
   `sudo ip neigh flush all` and restore `/etc/resolv.conf`.
5. **Emulator project.** GNS3: delete the project (GUI or *Delete* in `python3 tools/gns3_launcher.py`) or
   rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop,
   wipe and delete the lab.
