# Lab 16-02 — Structured Troubleshooting Basics: One Fault per Layer

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-16-02-layered-fault-isolation` |
| Track / Module | CCNA — [16 Network Troubleshooting](../../README.md) |
| Level | 1 Fundamentals — the method on a small network, one fault per layer |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 ×2, IOSvL2 15.2, Linux/VPCS hosts (free); 5 nodes, fits CML-Free (IOL substitution) or free Packet Tracer — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.4, 2.1, 3.3, 5.6 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Apply the structured troubleshooting process (define → gather → analyse → hypothesis → test → verify → document)
  to a single, clearly stated problem.
- Work **bottom-up** with a layer checklist and stop at the first layer that fails.
- Recognise the key evidence for each layer: interface status, VLAN membership, routing table **in both directions**,
  ACL counters.
- Change one thing at a time and re-test after each change.
- Write a one-line finding per layer: symptom → evidence → cause → fix.

## 2. Scenario

A new branch has one user VLAN and one web server behind a second router. The ticket reads:

> "PC1 (10.0.10.10) cannot open http://10.0.100.10. It worked during acceptance testing last week."

The design (sections 4–6) is correct; the configurations are not. There is **exactly one fault at each of Layers 1, 2, 3
and 4**. This is the guided warm-up for the multi-fault [Lab 16-01](../ccna-lab-16-01-multi-fault-troubleshooting/README.md)
and the tool-focused [Lab 16-03](../ccna-lab-16-03-tools-sla-ticketing/README.md).

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | VLAN 10 gateway | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| R2 | Server gateway | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| SW1 | Access switch | Cisco IOSvL2 15.2 | 2960-24TT | 1 |
| PC1 | User | Alpine Linux with `curl` (VPCS for ping-only) | PC-PT | 1 |
| SRV1 | Web server | Ubuntu or Alpine Linux with `nginx` | Server-PT (HTTP on) | 1 |

> **Requirements and licensing:** IOSv and IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3 and
> EVE-NG need a legally obtained copy). With 5 nodes the lab fits **CML-Free** (IOL-XE/IOL-L2 substitution). Linux and VPCS
> hosts are free. **Packet Tracer 8.x** (free with a Networking Academy account) runs the whole lab: use a 2960
> (`Fa0/1` for PC1, `Gi0/1` as the uplink to R1) and the PC's web browser for the HTTP test.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.10/24<br/>GW 10.0.10.1"] -- "eth0 — Gi0/1<br/>VLAN 10" --- SW1["SW1<br/>Vlan10 10.0.10.2"]
    SW1 -- "Gi0/0 VLAN 10 — Gi0/1<br/>10.0.10.0/24" --- R1["R1<br/>Gi0/1 10.0.10.1"]
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2" --- R2["R2<br/>Gi0/1 10.0.100.1<br/>TO-SERVER out"]
    R2 -- "Gi0/1 — eth0<br/>10.0.100.0/24" --- SRV1["SRV1<br/>10.0.100.10<br/>nginx :80"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/1 | 10.0.10.1/24 | — | USERS gateway |
| R1 | Gi0/0 | 10.255.12.1/30 | — | To R2 |
| R2 | Gi0/0 | 10.255.12.2/30 | — | To R1 |
| R2 | Gi0/1 | 10.0.100.1/24 | — | SERVERS gateway |
| SW1 | Vlan10 | 10.0.10.2/24 | 10.0.10.1 | Management |
| PC1 | eth0 | 10.0.10.10/24 | 10.0.10.1 | User |
| SRV1 | eth0 | 10.0.100.10/24 | 10.0.100.1 | Web server |

Routing: R1 `ip route 10.0.100.0 255.255.255.0 10.255.12.2`; R2 `ip route 10.0.10.0 255.255.255.0 10.255.12.1`.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (R1) | Gi0/0 (to R1), Gi0/1 (PC1), SVI |
| 20 | PRINTERS | — | — | Gi0/2 (not cabled) |
| 666 | BLACKHOLE | — | — | Gi0/3 (shutdown) |

## 7. Configuration Files

| Device | Start here (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Build: `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs initial`.
Hosts: PC1 `ip addr add 10.0.10.10/24 dev eth0; ip route add default via 10.0.10.1`; SRV1 the same with
10.0.100.10/24 via 10.0.100.1 and `nginx` running. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Define the problem.** Before touching a device, write the problem statement: *who* (PC1, VLAN 10), *what*
(HTTP to 10.0.100.10 fails), *since when* (after acceptance), *what still works* (find out: can PC1 ping its gateway?).
Run from PC1: `ping -c 2 10.0.10.1`, `ping -c 2 10.0.100.10`, `curl -m 5 -sI http://10.0.100.10`. All three fail.

**Task 2 — Layer 1: is every interface on the path up/up?**

```text
R1# show ip interface brief
SW1# show interfaces status
R2# show ip interface brief
```

Read the two status columns: `administratively down` = configured `shutdown`; `down/down` = no signal (cable, far end).
Fix the one interface that is not up/up, then re-run the PC1 tests. Something should change — but not everything.

**Task 3 — Layer 2: is PC1 in the right VLAN, and can frames reach the gateway?**

```text
SW1# show vlan brief
SW1# show interfaces GigabitEthernet0/1 switchport | include Access Mode VLAN
SW1# show mac address-table interface GigabitEthernet0/1
R1#  show ip arp 10.0.10.10
```

PC1's port and the uplink to R1 must be in the same VLAN. An empty ARP entry on R1 for 10.0.10.10 while both interfaces are
up is the classic Layer 2 signature. Fix it and confirm `ping 10.0.10.1` from PC1 works.

**Task 4 — Layer 3: is there a route to the destination *and back*?** PC1 can now ping its gateway, but not the server.

```text
PC1$ traceroute -n 10.0.100.10
R1#  show ip route 10.0.100.0
R1#  ping 10.0.100.10                               ! sourced from 10.255.12.1 - works
R1#  ping 10.0.100.10 source GigabitEthernet0/1     ! sourced from 10.0.10.1 - fails
R2#  show ip route 10.0.10.0
```

The difference between the two R1 pings is the key: the server's replies to 10.255.12.1 come back, replies to 10.0.10.0/24
do not. Check the return path on R2 and add the missing route.

**Task 5 — Layer 4: is the service reachable?** PC1 now pings SRV1, but `curl` still times out.

```text
R2# show ip interface GigabitEthernet0/1 | include access list
R2# clear ip access-list counters
PC1$ curl -m 5 -sI http://10.0.100.10
R2# show access-lists TO-SERVER
```

The deny line counts your HTTP attempt; the permit line does not match. Compare the port in the permit line with the port the
server listens on (`ss -ltn` on SRV1 shows `0.0.0.0:80`). Fix the line by sequence number.

**Task 6 — Verify and document.** Re-run all Task 1 tests, then fill in the findings table in section 12.

## 9. Verification

| Layer | Command | Expected (final) |
|---|---|---|
| 1 | `show ip interface brief` (R1, R2) | All cabled interfaces `up/up` |
| 2 | `show vlan brief` (SW1) | Gi0/0 and Gi0/1 in VLAN 10 |
| 2 | `show ip arp` (R1) | Entry for 10.0.10.10 on Gi0/1 |
| 3 | `show ip route static` (R1, R2) | Routes to 10.0.100.0/24 and 10.0.10.0/24 |
| 3 | PC1 `traceroute -n 10.0.100.10` | 10.0.10.1 → 10.255.12.2 → 10.0.100.10 |
| 4 | `show access-lists TO-SERVER` (R2) | Line 10 (`eq www`) increments for each HTTP request |
| 7 | PC1 `curl -sI http://10.0.100.10` | `HTTP/1.1 200 OK` |

## 10. Expected Output

Representative output from the **initial** state:

```text
R1# show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     10.255.12.1     YES manual up                    up
GigabitEthernet0/1     10.0.10.1       YES manual administratively down down

SW1# show vlan brief
VLAN Name                             Status    Ports
---- -------------------------------- --------- -------------------------------
1    default                          active
10   USERS                            active    Gi0/0
20   PRINTERS                         active    Gi0/1, Gi0/2
666  BLACKHOLE                        active    Gi0/3

R2# show ip route 10.0.10.0
% Network not in table

R2# show access-lists TO-SERVER
Extended IP access list TO-SERVER
    10 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq 8080
    20 permit icmp any 10.0.100.0 0.0.0.255 (6 matches)
    30 deny ip any any log (3 matches)
```

Representative output after the fixes:

```text
PC1$ traceroute -n 10.0.100.10
traceroute to 10.0.100.10, 30 hops max, 46 byte packets
 1  10.0.10.1  1.211 ms
 2  10.255.12.2  2.034 ms
 3  10.0.100.10  2.876 ms
PC1$ curl -sI http://10.0.100.10 | head -1
HTTP/1.1 200 OK
```

## 11. Troubleshooting Scenarios

The four faults in `configs/initial`, one per layer (try first, then read):

**Fault 1 (Layer 1) — Gateway interface shut down**

- *Symptoms:* PC1 cannot ping anything, not even its gateway.
- *Evidence:* R1 `show ip interface brief` → Gi0/1 `administratively down down`.
- *Cause / fix:* `shutdown` on R1 Gi0/1 → `interface Gi0/1`, `no shutdown`.

**Fault 2 (Layer 2) — PC1 in the wrong VLAN**

- *Symptoms:* after Fault 1, PC1 still cannot ping 10.0.10.1; R1 has no ARP entry for 10.0.10.10.
- *Evidence:* SW1 `show vlan brief` → Gi0/1 in VLAN 20 (PRINTERS) while the uplink Gi0/0 is in VLAN 10.
- *Cause / fix:* wrong access VLAN → `interface Gi0/1`, `switchport access vlan 10`.

**Fault 3 (Layer 3) — Missing return route**

- *Symptoms:* PC1 pings its gateway; `traceroute` stops after 10.255.12.2 or times out at the last hop; R1 pings the server
  from Gi0/0 but not when sourced from Gi0/1.
- *Evidence:* R2 `show ip route 10.0.10.0` → `% Network not in table`.
- *Cause / fix:* R2 can forward requests to SRV1 but cannot route replies to 10.0.10.0/24 →
  `ip route 10.0.10.0 255.255.255.0 10.255.12.1`.

**Fault 4 (Layer 4) — ACL permits the wrong port**

- *Symptoms:* ping to SRV1 works, HTTP does not.
- *Evidence:* `show access-lists TO-SERVER` → line 10 `eq 8080` with no matches; line 30 counts the attempts; the log shows
  `denied tcp 10.0.10.10(xxxxx) -> 10.0.100.10(80)`.
- *Cause / fix:* `ip access-list extended TO-SERVER`, `no 10`, `10 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq www`.

## 12. Final Solution

Findings table (fill in during the lab — model answer):

| Layer | Symptom | Evidence | Cause | Fix |
|---|---|---|---|---|
| 1 | No ping to gateway | R1 Gi0/1 admin down | `shutdown` | `no shutdown` |
| 2 | Still no ping to gateway | Gi0/1 in VLAN 20 | Wrong access VLAN | `switchport access vlan 10` |
| 3 | Gateway OK, server not | R2 has no route to 10.0.10.0/24 | Missing return route | Static route on R2 |
| 4 | Ping OK, HTTP fails | TO-SERVER line 10 = 0 hits | Port 8080 instead of 80 | Correct the ACL line |

Final configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Start with a precise problem statement and a quick "what still works" test; it tells you where to look.
- Bottom-up is slow but certain on a new or unknown network: each layer you prove removes a whole class of causes.
- Fixing one fault often only **changes** the symptom — re-test after every single change.
- Always check the route **back**; a ping sourced from a different interface is the quickest proof.
- Ping success says nothing about Layer 4: test the actual application and read the ACL counters.

## 14. Cleanup and Reset

1. **Repeat the lab:** `write erase` (plus `delete flash:vlan.dat` on SW1) and `reload` without saving, then push the faulty state
   again with `python3 tools/gns3_lab.py push <lab-dir> --server <url> --configs initial`.
2. **Hosts:** `ip addr flush dev eth0` on PC1 and SRV1 if the VMs are reused; stop nginx on SRV1 (`systemctl stop nginx` or
   `rc-service nginx stop`).
3. **Emulator project:** delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`) or stop,
   wipe and delete the CML lab.
4. **Packet Tracer:** close without saving or reopen your copy of the initial build.
