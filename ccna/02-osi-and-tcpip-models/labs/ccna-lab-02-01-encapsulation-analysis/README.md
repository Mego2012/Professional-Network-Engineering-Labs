# Lab 02-01 — Encapsulation and Packet Walk Analysis across a Routed Path

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-02-01-encapsulation-analysis` |
| Track / Module | CCNA — [02 OSI and TCP/IP Models](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 / IOSvL2 15.2 images (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS/Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.5, 1.13, 3.2 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build a two-router routed path between a client LAN and a server LAN.
- Observe ARP resolution and explain why the client ARPs for its gateway, not for the server.
- Prove that MAC addresses are rewritten and TTL is decremented at every router while IP addresses stay the same.
- Observe a TCP three-way handshake and a TCP reset, and contrast them with UDP-based traceroute.
- Record each observation in an OSI-layer worksheet.

## 2. Scenario

A junior engineer keeps confusing "the switch changed the MAC" with "the router
changed the MAC". Your team lead asks you to build a small reproducible path —
client → switch → router → router → switch → web server — and document, layer by
layer, what every device does to a packet. The worksheet you produce will be used
in onboarding.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2 | Routers | Cisco IOSv 15.9 | ISR 4331 | 2 |
| SW1, SW2 | Access switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC1 | Client | Linux container (tcpdump, curl, traceroute) | PC-PT | 1 |
| SRV1 | Web server | Linux container with `python3` | Server-PT (HTTP service on) | 1 |

> **Packet Tracer mapping:** ISR 4331 interfaces are `Gi0/0/0` (LAN) and `Gi0/0/1`
> (point-to-point); 2960 uplinks use `Gi0/1` and hosts `Fa0/1`. Packet Tracer
> **Simulation mode** is ideal for this lab: click each PDU to see the OSI-layer
> view "In Layers / Out Layers" at every device. In GNS3/EVE-NG/CML, right-click a
> link and start a Wireshark capture instead.

> **Requirements and licensing** (also in `lab.yaml`):
>
> - Cisco IOSv 15.9 (CML reference platform image; CML-Free substitutes IOL) or Packet Tracer ISR 4331 (free with a Cisco Networking Academy account)
> - Cisco IOSvL2 15.2 (CML reference platform image; CML-Free substitutes IOL-L2) or Packet Tracer Catalyst 2960
> - Linux container or VM (Alpine/Ubuntu, free) with tcpdump, curl, traceroute and python3
> - Wireshark (free) for link captures in GNS3/EVE-NG/CML
> - One emulator: GNS3 2.2 (free), EVE-NG Community (free), Cisco CML 2.x (CML-Free is limited to 5 running nodes) or Packet Tracer 8.x (free)
> - Cisco IOSv/IOSvL2 images are licensed Cisco software (included with a CML licence); Packet Tracer and VPCS are free, so the lab can be completed at no cost in Packet Tracer.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.10.11/24"] -- "eth0 — Gi0/1" --- SW1
    SW1 -- "Gi0/0 — Gi0/0<br/>192.168.10.0/24" --- R1["R1<br/>Gi0/0 .1"]
    R1 -- "Gi0/1 .1 — Gi0/1 .2<br/>10.255.0.0/30" --- R2["R2<br/>Gi0/0 .1"]
    R2 -- "Gi0/0 — Gi0/0<br/>192.168.20.0/24" --- SW2
    SW2 -- "Gi0/1 — eth0" --- SRV1["SRV1<br/>192.168.20.10/24<br/>HTTP :80"]
```

Capture points: **C1** on PC1–SW1, **C2** on R1–R2, **C3** on SW2–SRV1.

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 192.168.10.1/24 | — | Client LAN gateway |
| R1 | Gi0/1 | 10.255.0.1/30 | — | Link to R2 |
| R2 | Gi0/1 | 10.255.0.2/30 | — | Link to R1 |
| R2 | Gi0/0 | 192.168.20.1/24 | — | Server LAN gateway |
| PC1 | eth0 | 192.168.10.11/24 | 192.168.10.1 | Client |
| SRV1 | eth0 | 192.168.20.10/24 | 192.168.20.1 | Web server (TCP 80) |

Static routes: R1 `192.168.20.0/24 → 10.255.0.2`; R2 `192.168.10.0/24 → 10.255.0.1`.

## 6. VLAN Table

Not applicable — each switch uses only the default VLAN 1, because this lab
studies encapsulation across a routed path rather than segmentation. The switch
SVIs are shut down; the switches are pure Layer 2 transit devices.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Start from factory-default devices (no initial configs are needed). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and address the path.** Paste the final configs into R1, R2,
SW1 and SW2. Configure the hosts:

```text
# PC1 (Linux)
sudo ip address add 192.168.10.11/24 dev eth0
sudo ip route add default via 192.168.10.1
# SRV1 (Linux)
sudo ip address add 192.168.20.10/24 dev eth0
sudo ip route add default via 192.168.20.1
sudo python3 -m http.server 80
```

**Task 2 — Record the MAC addresses of every interface.** Run `show interfaces
Gi0/0 | include address` and `show interfaces Gi0/1 | include address` on R1 and
R2, and `ip link show eth0` on the hosts. Fill in the worksheet below.

**Task 3 — Clear caches.** On R1 and R2 `clear arp-cache`; on SW1/SW2
`clear mac address-table dynamic`; on PC1 `sudo ip neigh flush all`.

**Task 4 — Start captures** on C1, C2 and C3 (Wireshark, or `sudo tcpdump -eni eth0` on the hosts; `-e` prints MAC addresses).

**Task 5 — Generate ICMP.** On PC1 `ping -c 3 192.168.20.10`. Optionally on R1:

```text
debug ip packet 100 detail
terminal monitor
! ... observe, then
undebug all
```

**Task 6 — Generate traceroute.** On PC1 `traceroute -n 192.168.20.10` (UDP
probes) and `traceroute -n -I 192.168.20.10` (ICMP probes). On R1 `traceroute 192.168.20.10 numeric`.

**Task 7 — Generate TCP.** On PC1 `curl -v http://192.168.20.10/`, then
`curl -v http://192.168.20.10:8080/` (no listener → RST).

**Task 8 — Complete the OSI worksheet.**

| Observation | Where seen | OSI layer | Explanation |
|---|---|---|---|
| ARP request from PC1 for 192.168.10.1, dst MAC `ff:ff:ff:ff:ff:ff` | C1 | 2 (ARP serves L3) | Destination is remote; host ARPs for its gateway |
| SW1 learns PC1 MAC on Gi0/1 | `show mac address-table` | 2 | Source-MAC learning |
| Frame src PC1-MAC → dst R1-Gi0/0-MAC, IP TTL 64 | C1 | 2 and 3 | First hop |
| Frame src R1-Gi0/1-MAC → dst R2-Gi0/1-MAC, TTL 63 | C2 | 2 and 3 | Router rewrote L2, decremented TTL |
| Frame src R2-Gi0/0-MAC → dst SRV1-MAC, TTL 62 | C3 | 2 and 3 | Second rewrite |
| IP src/dst 192.168.10.11 → 192.168.20.10 unchanged | C1, C2, C3 | 3 | No NAT in path |
| Traceroute hop 1 = 192.168.10.1, hop 2 = 10.255.0.2 | PC1 | 3 | ICMP Time Exceeded from each router |
| SYN, SYN-ACK, ACK to port 80, then HTTP GET | C1 | 4 then 7 | TCP connection before application data |
| SYN answered by RST,ACK on port 8080 | C1 | 4 | No process listening on the port |

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route` | R1, R2 | Connected and static routes to the remote LAN exist (`S 192.168.20.0/24 [1/0] via 10.255.0.2`) |
| `show ip arp` | R1 | Entries for PC1 (Gi0/0) and R2 (Gi0/1); R1 never has an ARP entry for SRV1 |
| `show mac address-table dynamic` | SW1 | Only PC1 MAC and R1 Gi0/0 MAC — SRV1's MAC never appears on SW1 |
| `show ip cef 192.168.20.10 detail` | R1 | Next hop 10.255.0.2 via Gi0/1 |
| `show adjacency GigabitEthernet0/1 detail` | R1 | The prepared Ethernet rewrite string containing R2's MAC |
| `ip neigh show` | PC1 | Only 192.168.10.1 is cached |
| `traceroute -n 192.168.20.10` | PC1 | Exactly two router hops then the destination |
| `curl -v` | PC1 | TCP connect and HTTP 200 response |

## 10. Expected Output

Representative output (MAC addresses will differ):

```text
R1# show ip arp
Protocol  Address          Age (min)  Hardware Addr   Type   Interface
Internet  10.255.0.1              -   5254.0012.0101  ARPA   GigabitEthernet0/1
Internet  10.255.0.2              2   5254.0012.0201  ARPA   GigabitEthernet0/1
Internet  192.168.10.1            -   5254.0012.0100  ARPA   GigabitEthernet0/0
Internet  192.168.10.11           2   5254.00ab.cd11  ARPA   GigabitEthernet0/0
```

```text
PC1$ sudo tcpdump -eni eth0 icmp
10:01:02.100 52:54:00:ab:cd:11 > 52:54:00:12:01:00, ethertype IPv4 (0x0800), length 98:
    192.168.10.11 > 192.168.20.10: ICMP echo request, id 7, seq 1, length 64
10:01:02.103 52:54:00:12:01:00 > 52:54:00:ab:cd:11, ethertype IPv4 (0x0800), length 98:
    192.168.20.10 > 192.168.10.11: ICMP echo reply, id 7, seq 1, length 64
```

```text
R1# debug ip packet 100 detail
IP: s=192.168.10.11 (GigabitEthernet0/0), d=192.168.20.10 (GigabitEthernet0/1), g=10.255.0.2, len 84, forward
    ICMP type=8, code=0
IP: s=192.168.20.10 (GigabitEthernet0/1), d=192.168.10.11 (GigabitEthernet0/0), g=192.168.10.11, len 84, forward
    ICMP type=0, code=0
```

```text
PC1$ traceroute -n 192.168.20.10
traceroute to 192.168.20.10 (192.168.20.10), 30 hops max, 60 byte packets
 1  192.168.10.1   0.912 ms  0.801 ms  0.790 ms
 2  10.255.0.2     1.634 ms  1.522 ms  1.498 ms
 3  192.168.20.10  2.101 ms  2.010 ms  1.987 ms
```

```text
PC1$ curl -v http://192.168.20.10:8080/
*   Trying 192.168.20.10:8080...
* connect to 192.168.20.10 port 8080 failed: Connection refused
```

## 11. Troubleshooting Scenarios

**Fault A — Missing return route**

- *Break it:* on R2 `no ip route 192.168.10.0 255.255.255.0 10.255.0.1`.
- *Symptoms:* PC1 pings to SRV1 time out; `debug ip packet` on R1 shows requests forwarded but no replies. `traceroute` from PC1 shows hop 1, then stars.
- *Diagnose:* `show ip route 192.168.10.11` on R2 → "% Network not in table".
- *Root cause:* routing is per direction — R2 can receive the request but cannot route the reply.
- *Fix:* restore the static route on R2.

**Fault B — Wrong subnet mask on the client**

- *Break it:* on PC1 use `192.168.10.11/16` (`sudo ip address flush dev eth0; sudo ip address add 192.168.10.11/16 dev eth0`, gateway unchanged).
- *Symptoms:* PC1 believes 192.168.20.10 is local, sends ARP requests for 192.168.20.10 on its own segment and gets no reply; `ip neigh` shows `192.168.20.10 FAILED`.
- *Diagnose:* compare host mask with R1 Gi0/0 (/24); capture C1 shows ARP "who-has 192.168.20.10".
- *Root cause:* the AND of address and mask decides local versus remote (Layer 3 decision causing a Layer 2 symptom).
- *Fix:* set the /24 mask.

**Fault C — Service not listening**

- *Break it:* stop the Python web server on SRV1.
- *Symptoms:* ping works, `curl` reports "Connection refused".
- *Diagnose:* capture shows SYN followed by RST,ACK from SRV1 — Layers 1–3 are healthy.
- *Fix:* restart `python3 -m http.server 80`.

## 12. Final Solution

R1 and R2 connect the two LANs over 10.255.0.0/30 with one static route each
towards the remote LAN; switches are factory-default Layer 2 devices with unused
ports shut. The completed worksheet in Task 8 shows that switches forward
without modifying frames, routers rebuild the Layer 2 header and decrement TTL,
IP addresses stay constant end to end, and TCP establishes a session before
HTTP data flows. Configs: [R1.cfg](configs/final/R1.cfg) · [R2.cfg](configs/final/R2.cfg) ·
[SW1.cfg](configs/final/SW1.cfg) · [SW2.cfg](configs/final/SW2.cfg).

## 13. Lessons Learned

- A host ARPs for its gateway when the destination is remote — the subnet mask makes that decision.
- MAC addresses are significant only on one link; IP addresses identify the endpoints end to end.
- Every router hop decrements TTL — the mechanism traceroute exploits.
- "Ping works" proves Layers 1–3 only; test Layer 4 separately (`curl`, `telnet <ip> <port>`, `Test-NetConnection`).
- Routing must work in both directions; always check the return path.

> **ملاحظة:** الـ Switch لا يغيّر عناوين MAC في الإطار؛ الـ Router هو من يبني ترويسة Ethernet جديدة في كل قفزة.

## 14. Cleanup and Reset

1. **Stop what the lab started.** Stop Wireshark captures (delete the temporary `.pcapng` files if you do
   not need them), stop the `python3 -m http.server` process on SRV1 (Ctrl+C) and make sure no debug is
   left running on R1/R2: `undebug all`.
2. **Remove lab-only objects.** Access-list 100 exists only to scope `debug ip packet`; remove it with
   `no access-list 100` if you keep the routers for other labs.
3. **Reset the devices.** This lab has no `configs/initial`: the starting point is a blank device. On R1,
   R2, SW1 and SW2 run `write erase` and `reload` (answer `no` to *Save?*).
4. **Reset the hosts.** On PC1 and SRV1 `sudo ip address flush dev eth0`, `sudo ip route flush default`
   and `sudo ip neigh flush all` (or restart the containers).
5. **Emulator project.** GNS3: delete the project in the GUI or with the launcher
   (`python3 tools/gns3_launcher.py`), or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and
   delete the lab. Packet Tracer: close without saving.
