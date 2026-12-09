# Lab 02-03 — End-to-End Path Failure Isolation, Layer by Layer

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-02-03-layered-path-isolation` |
| Track / Module | CCNA — [02 OSI and TCP/IP Models](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (6 nodes: above CML-Free), Packet Tracer |
| Requirements | 2 x Cisco IOSv 15.9 + 2 x IOSvL2 15.2 (CML licence or own images) or free Packet Tracer; free Linux containers and Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.5, 1.13, 3.2, 4.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Apply a disciplined, bottom-up troubleshooting method (Layer 1 → 7) to a single symptom: "the intranet site does not open".
- Choose the right test for each layer and know what a pass proves about every layer below it.
- Isolate **five independent faults** pre-loaded in `configs/initial` — one each on Layers 1, 2, 3, 4 and 7 — using `show` commands, ping, traceroute, curl, dig and captures.
- Recognise how a lower-layer fault masks the faults above it, and re-test the full path after every fix.
- Write an incident report with symptom, evidence, layer, root cause and fix for each fault.

## 2. Scenario

The two-site network from Lab 02-01 has been rebuilt after a weekend maintenance. On Monday:

> **Ticket 4711:** "From PC1 I cannot open `http://www.lab.example.com`. It worked last week."

That is the whole ticket. The client (PC1) is at the client site behind SW1 and R1; the web
server (SRV1) is at the server site behind R2 and SW2. R1 is also the DNS server for the client
LAN. You have console access to all four network devices and shell access to PC1 and SRV1.

### Method

```mermaid
flowchart TD
    L1["L1 Physical: link up? counters?<br/>show interfaces status / show ip interface brief"] --> L2["L2 Data link: right VLAN? MAC learned? ARP resolved?<br/>show vlan brief / show mac address-table / show ip arp"]
    L2 --> L3["L3 Network: addresses, routes both directions<br/>ping, traceroute, show ip route"]
    L3 --> L4["L4 Transport: port reachable? filtered?<br/>curl / nc, show access-lists, capture"]
    L4 --> L7["L7 Application: name resolution, service response<br/>dig, curl -v, server logs"]
```

Divide and conquer is also valid (start with a ping across the middle), but a bottom-up pass is the
safest method when several faults may coexist.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Client gateway, DNS server | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | Server gateway with filter | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1, SW2 | LAN switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC1 | Client | Debian/Ubuntu container | PC-PT | 1 |
| SRV1 | Web server | Debian/Ubuntu container with python3 | Server-PT (HTTP on) | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (2) and IOSvL2 15.2 (2) — licensed Cisco images, included with CML; CML-Free substitutes IOL/IOL-L2. Free alternative: Packet Tracer 8.x.
- Linux containers (free) with `curl dnsutils traceroute tcpdump python3`; Wireshark (free).
- **6 nodes:** above the CML-Free limit of 5. On CML-Free replace SRV1's switch SW2 by a direct R2–SRV1 link and skip the Layer 1 fault, or use GNS3/EVE-NG.

> **Packet Tracer:** use Server-PT with the HTTP service on and PC-PT's web browser and command
> prompt (`nslookup`, `ping`, `tracert`). ISR 4331 interfaces are `Gi0/0/0`/`Gi0/0/1`; 2960 uplinks
> `Gi0/1`, hosts `Fa0/1`.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.10.11/24<br/>DNS 192.168.10.1"] -- "eth0 — Gi0/1" --- SW1["SW1<br/>VLAN 10"]
    SW1 -- "Gi0/0 — Gi0/0<br/>192.168.10.0/24" --- R1["R1 .1<br/>DNS server"]
    R1 -- "Gi0/1 .1 — .2 Gi0/1<br/>10.255.0.0/30" --- R2["R2 .1<br/>ACL SRV1-IN"]
    R2 -- "Gi0/0 — Gi0/0<br/>192.168.20.0/24" --- SW2["SW2<br/>VLAN 20"]
    SW2 -- "Gi0/1 — eth0" --- SRV1["SRV1<br/>192.168.20.10<br/>HTTP :80"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 192.168.10.1/24 | — | Client gateway; DNS server |
| R1 | Gi0/1 | 10.255.0.1/30 | — | To R2 |
| R2 | Gi0/1 | 10.255.0.2/30 | — | To R1, ACL SRV1-IN inbound |
| R2 | Gi0/0 | 192.168.20.1/24 | — | Server gateway |
| PC1 | eth0 | 192.168.10.11/24 | 192.168.10.1 | Resolver 192.168.10.1 |
| SRV1 | eth0 | 192.168.20.10/24 | 192.168.20.1 | `www.lab.example.com`, HTTP 80 |

Host setup (correct — the faults are all in the network devices):

```bash
# PC1
sudo ip address add 192.168.10.11/24 dev eth0 && sudo ip route add default via 192.168.10.1
echo "nameserver 192.168.10.1" | sudo tee /etc/resolv.conf
# SRV1
sudo ip address add 192.168.20.10/24 dev eth0 && sudo ip route add default via 192.168.20.1
sudo python3 -m http.server 80
```

## 6. VLAN Table

| VLAN | Name | Switch | Ports | Subnet |
|---|---|---|---|---|
| 10 | CLIENTS | SW1 | Gi0/0 (uplink to R1), Gi0/1 (PC1) | 192.168.10.0/24 |
| 20 | SERVERS | SW2 | Gi0/0 (uplink to R2), Gi0/1 (SRV1) | 192.168.20.0/24 |

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Build with `--configs initial`. Diagnose from the devices and hosts before reading the configs.

## 8. Implementation Steps

**Task 1 — Reproduce and scope.** On PC1:

```bash
curl -v -m 5 http://www.lab.example.com/
```

Write down the exact error. Then decide the scope: one user or all? (here: one client, one service).

**Task 2 — Layer 1 along the path.** On every device `show ip interface brief` (routers) and
`show interfaces status` (switches); on hosts `ip link show eth0`. Every interface on the path must
be *up/up* or *connected*. Note the status of each port in a path table:

| Hop | Device / port | L1 | L2 | Notes |
|---|---|---|---|---|
| 1 | PC1 eth0 – SW1 Gi0/1 | | | |
| 2 | SW1 Gi0/0 – R1 Gi0/0 | | | |
| 3 | R1 Gi0/1 – R2 Gi0/1 | | | |
| 4 | R2 Gi0/0 – SW2 Gi0/0 | | | |
| 5 | SW2 Gi0/1 – SRV1 eth0 | | | |

**Task 3 — Layer 2.** `show vlan brief` and `show mac address-table` on SW1/SW2: are the host port
and the router uplink in the **same** VLAN? On PC1 `ip neigh` after `ping -c1 192.168.10.1`: is the
gateway's MAC resolved (REACHABLE) or FAILED? On R1/R2 `show ip arp`.

**Task 4 — Layer 3.** From PC1 ping the gateway, the far gateway (192.168.20.1) and SRV1, then
`traceroute -n 192.168.20.10`. On each router `show ip route` for **both** directions: R1 needs
192.168.20.0/24, R2 needs 192.168.10.0/24. A ping needs a working path *and* a working return path.

**Task 5 — Layer 4.** With ping working, test the service port:

```bash
curl -v -m 5 http://192.168.20.10/
sudo tcpdump -ni eth0 'host 192.168.20.10'
```

On R2 `show access-lists SRV1-IN` and check which line's counter increases during the test.

**Task 6 — Layer 7.** With the service working by IP, test the name:

```bash
dig www.lab.example.com
curl -v http://www.lab.example.com/
```

On R1 `show hosts` lists the static entries the DNS server answers from.

**Task 7 — Fix one fault at a time, re-run the full test (Tasks 1–6) after each fix**, and fill in the
incident report:

| # | Symptom | Evidence | Layer | Root cause | Fix |
|---|---|---|---|---|---|

## 9. Verification

| Command | What it proves |
|---|---|
| `show interfaces status` on SW2 | Gi0/1 *connected* in VLAN 20 (L1) |
| `show vlan brief` on SW1 | Gi0/0 and Gi0/1 both in VLAN 10 (L2) |
| PC1 `ip neigh` | Gateway 192.168.10.1 REACHABLE (L2/L3 boundary) |
| `show ip route 192.168.10.0` on R2 | Return route via 10.255.0.1 (L3) |
| PC1 `traceroute -n 192.168.20.10` | Two router hops then SRV1 (L3) |
| `show access-lists SRV1-IN` | Matches on `permit tcp any host 192.168.20.10 eq www` (L4) |
| PC1 `dig +short www.lab.example.com` | 192.168.20.10 (L7) |
| PC1 `curl -s -o /dev/null -w '%{http_code}' http://www.lab.example.com/` | 200 — ticket resolved end to end |

## 10. Expected Output

Representative output of the **initial** state, in the order a bottom-up pass finds it:

```text
SW2# show interfaces status
Port      Name               Status       Vlan       Duplex  Speed Type
Gi0/0     Uplink to R2 Gi0/0 connected    20           auto   auto RJ45
Gi0/1     SRV1 web server    disabled     20           auto   auto RJ45
```

```text
SW1# show vlan brief
VLAN Name                             Status    Ports
---- -------------------------------- --------- -------------------------------
1    default                          active    Gi0/0
10   CLIENTS                          active    Gi0/1
```

```text
PC1$ traceroute -n 192.168.20.10
 1  192.168.10.1  1.201 ms  1.044 ms  0.981 ms
 2  * * *
 3  * * *
```

```text
PC1$ curl -v -m 5 http://192.168.20.10/
*   Trying 192.168.20.10:80...
* connect to 192.168.20.10 port 80 failed: No route to host
```

(*No route to host* here is Linux's report of the ICMP *administratively prohibited* sent by R2.)

```text
PC1$ dig +short www.lab.example.com
192.168.20.100
```

Final state:

```text
PC1$ curl -s -o /dev/null -w '%{http_code}\n' http://www.lab.example.com/
200
```

## 11. Troubleshooting Scenarios

Five faults are pre-loaded. Each is listed with the layer it belongs to.

**F1 (Layer 1) — Server port administratively down on SW2**

- *Symptoms:* (visible after F2–F3 are fixed, or immediately if you test from R2) R2 cannot ping
  192.168.20.10; `show ip arp` on R2 shows *Incomplete* for SRV1.
- *Evidence:* `show interfaces status` → Gi0/1 *disabled*; `show running-config interface Gi0/1` → `shutdown`.
- *Root cause:* the port was shut during maintenance and never re-enabled. (In a physical network the
  same symptom comes from an unplugged or faulty cable: status *notconnect*.)
- *Fix:* `no shutdown` on SW2 Gi0/1.

**F2 (Layer 2) — Client port and router uplink in different VLANs on SW1**

- *Symptoms:* PC1 cannot ping its own gateway 192.168.10.1; `ip neigh` shows 192.168.10.1 FAILED. Every
  test above this layer fails too.
- *Evidence:* `show vlan brief` → Gi0/0 in VLAN 1, Gi0/1 in VLAN 10; `show mac address-table` on SW1
  learns PC1 in VLAN 10 and R1 in VLAN 1.
- *Root cause:* the uplink was left in the default VLAN when VLAN 10 was introduced.
- *Fix:* `switchport access vlan 10` on SW1 Gi0/0.

**F3 (Layer 3) — Missing return route on R2**

- *Symptoms:* PC1 pings R1 (both interfaces) but not 192.168.20.1 or SRV1; traceroute stops after hop 1.
- *Evidence:* `show ip route` on R2 has 192.168.1.0/24 (typo) and no 192.168.10.0/24. R2 *receives* the
  echo request (`debug ip icmp` / interface counters) but cannot send the reply.
- *Root cause:* typo in the static route (192.168.1.0 instead of 192.168.10.0).
- *Fix:* `no ip route 192.168.1.0 255.255.255.0 10.255.0.1`, `ip route 192.168.10.0 255.255.255.0 10.255.0.1`.

**F4 (Layer 4) — Filter permits the wrong port**

- *Symptoms:* ping to SRV1 works, `curl http://192.168.20.10/` fails immediately with *No route to host*
  (ICMP administratively prohibited from 10.255.0.2).
- *Evidence:* `show access-lists SRV1-IN` — the `deny ip any host 192.168.20.10 log` counter increases;
  the log shows `%SEC-6-IPACCESSLOGP: list SRV1-IN denied tcp 192.168.10.11(…) -> 192.168.20.10(80)`.
- *Root cause:* the permit line allows TCP 8080 instead of 80 (`www`).
- *Fix:* replace line 10 with `permit tcp any host 192.168.20.10 eq www`
  (`ip access-list extended SRV1-IN`, `no 10`, `10 permit tcp any host 192.168.20.10 eq www`).

**F5 (Layer 7) — Wrong DNS record**

- *Symptoms:* `curl http://192.168.20.10/` works, `curl http://www.lab.example.com/` hangs then fails.
- *Evidence:* `dig www.lab.example.com` → 192.168.20.100; `show hosts` on R1 shows the static entry;
  R2's ARP table shows *Incomplete* for 192.168.20.100.
- *Root cause:* typo in the DNS host entry.
- *Fix:* `no ip host www.lab.example.com 192.168.20.100`, `ip host www.lab.example.com 192.168.20.10`;
  on PC1 there is no DNS cache to flush unless a local resolver (systemd-resolved) is running
  (`resolvectl flush-caches`).

### Masking

```mermaid
flowchart LR
    F2["F2 L2 VLAN"] --> F3["F3 L3 return route"] --> F1["F1 L1 server port"] --> F4["F4 L4 filter"] --> F5["F5 L7 DNS"]
```

From PC1, each fault hides the next one in this chain. Testing from intermediate points (R1, R2)
reveals several faults at once — a reason to test from both ends and the middle.

## 12. Final Solution

SW1 Gi0/0 and Gi0/1 are both in VLAN 10; SW2 Gi0/1 is enabled; R2 has the return route to
192.168.10.0/24; SRV1-IN permits TCP 80 and ICMP to SRV1; R1's DNS entry for
`www.lab.example.com` points to 192.168.20.10. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg) · [SW2](configs/final/SW2.cfg).

| Fault | Layer | Device | Fix |
|---|---|---|---|
| F1 | 1 | SW2 Gi0/1 | `no shutdown` |
| F2 | 2 | SW1 Gi0/0 | `switchport access vlan 10` |
| F3 | 3 | R2 | `ip route 192.168.10.0 255.255.255.0 10.255.0.1` |
| F4 | 4 | R2 ACL SRV1-IN | permit `eq www` |
| F5 | 7 | R1 DNS | `ip host www.lab.example.com 192.168.20.10` |

## 13. Lessons Learned

- A test at one layer proves every layer below it on that path: a successful `curl` by IP proves Layers 1–4; a successful ping proves Layers 1–3 in both directions.
- Always test the return path — routers forward toward destinations, and the reply is a separate packet with its own lookup.
- Error messages carry layer information: *FAILED* neighbour (L2), *no reply* on traceroute (L3), *Connection refused* vs *No route to host* vs timeout (L4), wrong answer from `dig` (L7).
- Several faults can coexist; fix one, re-test everything, and record evidence before each change.
- An incident report organised by layer turns one bad Monday into a checklist for the next maintenance window.

### References

- RFC 1122 — Requirements for Internet Hosts, Communication Layers: <https://www.rfc-editor.org/rfc/rfc1122>

## 14. Cleanup and Reset

1. **Save your incident report** — it is the deliverable of this lab.
2. **Stop the web server** on SRV1 (Ctrl+C) and any captures; `undebug all` on the routers.
3. **Return to the faulty starting point:** on R1, R2, SW1 and SW2 run `write erase` and `reload` (answer `no`
   to *Save?*); on SW1/SW2 also `delete flash:vlan.dat`. Then paste [configs/initial](configs/initial/).
4. **Or rebuild in one step** in GNS3:
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --start --push-configs --configs initial`,
   or *Delete* the project in `python3 tools/gns3_launcher.py`. CML: stop, wipe and delete the lab.
   Packet Tracer: close without saving.
5. **Hosts:** restart the containers or flush addresses, routes and `/etc/resolv.conf` changes.
