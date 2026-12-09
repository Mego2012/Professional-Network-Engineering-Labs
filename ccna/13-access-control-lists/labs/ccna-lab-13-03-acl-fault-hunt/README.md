# Lab 13-03 — ACL Fault Hunt: Ordering, Direction, Wildcards, Ports and Hit Counters

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-13-03-acl-fault-hunt` |
| Track / Module | CCNA — [13 Access Control Lists](../../README.md) |
| Level | 3 Advanced — multi-fault ACL troubleshooting |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML, Packet Tracer |
| Requirements | IOSv 15.9 ×2, Ubuntu + Alpine Linux hosts (free); 5 nodes, fits CML-Free (IOL substitution) — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.6, 3.4, 4.8 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Troubleshoot a network in which **six ACL faults** exist at the same time, using a written policy as the reference.
- Use a repeatable ACL diagnostic loop: identify the flow → list every ACL on the path and its direction →
  walk each ACL top-down → prove the matching line with `clear ip access-list counters` and hit counters / `log`.
- Recognise the classic ACL failure patterns: implicit deny of routing protocols, shadowed lines, swapped port
  position, wrong direction, wrong wildcard mask and a reference to an ACL that does not exist.
- Document each finding as a ticket: symptom, evidence, root cause, fix, verification.

## 2. Scenario

A colleague implemented the policy below on R1 and R2 on Friday evening and went on leave. On Monday the help
desk reports four problems: *"Users cannot reach the server at all", "The admin PC is dead", "I can SSH to R1 but
not to R2"* and — from the security team — *"the SSH restriction on the server LAN never shows any hits"*.
The configurations are loaded from `configs/initial`. Your job is to restore the intended policy **without
weakening it**.

| # | Intended policy |
|---|---|
| P1 | R1 and R2 exchange OSPF; R2 accepts from R1 only known internal sources (anti-spoofing on the transit link) |
| P2 | Users (10.0.10.0/24) may use SRV1 for HTTP, HTTPS, DNS (UDP 53) and ping; nothing else on the server LAN; MGMT is off-limits; any other destination is allowed |
| P3 | Only servers and network devices may send traffic into the MGMT LAN |
| P4 | SSH to both routers only from MGMT (10.0.99.0/24) |
| P5 | Defence in depth on R2: SSH into the server LAN only from MGMT, whoever the source is |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer | Qty |
|---|---|---|---|---|
| R1, R2 | Routers with OSPF and ACLs | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 / 2911 | 2 |
| SRV1 | Web (nginx 80/443), DNS (dnsmasq), SSH | Ubuntu 22.04/24.04 | Server-PT (HTTP, DNS) | 1 |
| PC1 | User | Alpine Linux with `curl`, `bind-tools`, `openssh-client` | PC-PT | 1 |
| PC-ADMIN | Administrator | Alpine Linux with `openssh-client` | PC-PT | 1 |

> **Requirements and licensing:** IOSv is a Cisco CML reference platform image (CML Personal/Enterprise; GNS3 and
> EVE-NG need a legally obtained copy). With 5 nodes the lab fits **CML-Free** (`tools/cml_lab.py --profile free`
> substitutes IOL-XE). Linux hosts are free. Packet Tracer 8.x (free with a Networking Academy account) supports
> every ACL feature used here; use the PT server's HTTP/DNS services and the PC command prompt `ssh -l` client.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.10"] -- "Gi0/1 10.0.10.1/24<br/>USERS-IN in" --- R1["R1<br/>Lo0 10.0.0.1<br/>VTY: ACL 10"]
    ADM["PC-ADMIN<br/>10.0.99.10"] -- "Gi0/2 10.0.99.1/24<br/>PROTECT-MGMT out" --- R1
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>OSPF area 0; TRANSIT-IN in on R2" --- R2["R2<br/>Lo0 10.0.0.2<br/>VTY: ACL 10"]
    R2 -- "Gi0/1 10.0.100.1/24<br/>SERVERS-OUT out" --- SRV1["SRV1<br/>10.0.100.10<br/>HTTP/HTTPS/DNS/SSH"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.255.12.1/30 | Transit to R2 |
| R1 | Gi0/1 | 10.0.10.1/24 | USERS |
| R1 | Gi0/2 | 10.0.99.1/24 | MGMT |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | Transit to R1 |
| R2 | Gi0/1 | 10.0.100.1/24 | SERVERS |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | User |
| PC-ADMIN | eth0 | 10.0.99.10/24, GW 10.0.99.1 | Administrator |
| SRV1 | eth0 | 10.0.100.10/24, GW 10.0.100.1 | nginx, dnsmasq, OpenSSH |

## 6. VLAN Table

Not applicable — all segments are routed interfaces; there are no switches in this lab.

## 7. Configuration Files

| Device | Start here (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |

Build with the faulty configs: `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs initial`.
Do **not** diff initial against final before you finish — that defeats the exercise. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and baseline.** Load `configs/initial`, generate RSA keys on both routers
(`crypto key generate rsa modulus 2048`) and configure the hosts. Start SRV1's services
(`sudo apt-get install -y nginx dnsmasq openssh-server`; create a self-signed certificate for HTTPS or test 443 with
`curl -k`).

**Task 2 — Run the acceptance test plan and record the failures.** Run every test in section 9 and fill in a
results table (pass / fail / evidence). Do not fix anything yet; the goal is a complete symptom list.

**Task 3 — Inventory the ACLs on every path.** For each failing flow, write down the path and each ACL with its
direction. One command per router gives the full picture:

```text
R1# show ip interface | include line protocol|access list
R1# show access-lists
R1# show running-config | section line vty
```

`show ip interface` prints the **name** applied to an interface, even if no ACL with that name exists — compare it
with the names in `show access-lists`.

**Task 4 — Work bottom-up.** Start with the control plane: if OSPF is down, every data-plane test is meaningless.
Use `show ip ospf neighbor` on both routers; a neighbour stuck in `INIT` on one side only means hellos travel in one
direction — ask which inbound ACL could drop them.

**Task 5 — For each remaining failure use the counter loop.**

```text
R1# clear ip access-list counters
        (repeat exactly one test from a host)
R1# show access-lists USERS-IN
R1# show logging | include IPACCESSLOG
```

The line whose counter moved is the line that decided the packet's fate. If a deny line moved, ask whether a more
specific permit **should** have matched first (ordering), or whether the permit is written wrongly (ports, wildcard).
If nothing moved, the ACL is not on the path in that direction, or the applied name is wrong.

**Task 6 — Fix with sequence numbers.** Edit named ACLs in place (`no 20`, `45 deny ...`) instead of deleting and
re-typing them, so the interface is never left with an empty (permit-all) or half-written list. For numbered ACL 10
use `ip access-list standard 10` and edit by sequence number.

**Task 7 — Re-run the full test plan** and write one ticket per fault (template in section 11).

## 9. Verification

Acceptance test plan (all must pass at the end):

| # | Test | Expected (final) | Policy |
|---|---|---|---|
| T1 | R1/R2 `show ip ospf neighbor` | FULL on Gi0/0 | P1 |
| T2 | R1 `show ip route ospf` | 10.0.100.0/24 and 10.0.0.2/32 present | P1 |
| T3 | PC1 `curl -sI http://10.0.100.10` | `200 OK` | P2 |
| T4 | PC1 `curl -skI https://10.0.100.10` | `200 OK` | P2 |
| T5 | PC1 `dig @10.0.100.10 srv1.lab.example.com +short` | An answer (dnsmasq reads `/etc/hosts`) | P2 |
| T6 | PC1 `ping -c 3 10.0.100.10` | 3 replies | P2 |
| T7 | PC1 `ssh 10.0.100.10` and `ping 10.0.99.10` | Both fail, logged by USERS-IN | P2 |
| T8 | PC-ADMIN `ping 10.0.100.10` | Replies | P3 |
| T9 | PC-ADMIN `ssh netadmin@10.0.99.1` and `ssh netadmin@10.0.0.2` | Both succeed | P4 |
| T10 | PC1 `ssh netadmin@10.0.10.1` | Refused, ACL 10 logs a deny | P4 |
| T11 | PC-ADMIN `ssh admin@10.0.100.10` | Login prompt; SERVERS-OUT line 10 increments | P5 |
| T12 | R1 `telnet 10.0.100.10 22 /source-interface Loopback0` | Times out; SERVERS-OUT line 20 increments | P5 |

T12 sources a TCP connection to port 22 from R1's loopback (10.0.0.1). TRANSIT-IN allows the source, so only
SERVERS-OUT can stop it — it proves the defence-in-depth control actually exists.

## 10. Expected Output

Representative output **before** the fixes (initial configs):

```text
R1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2          0   INIT/  -        00:00:36    10.255.12.2     GigabitEthernet0/0

R2# show ip ospf neighbor
R2#
R2# show access-lists TRANSIT-IN
Extended IP access list TRANSIT-IN
    20 permit icmp host 10.255.12.1 any
    30 permit ip 10.0.0.0 0.0.0.255 any
    40 permit ip 10.0.10.0 0.0.0.255 any
    50 permit ip 10.0.99.0 0.0.0.255 any
    60 deny ip any any log (41 matches)
R2# show logging | include IPACCESSLOG
%SEC-6-IPACCESSLOGRP: list TRANSIT-IN denied ospf 10.255.12.1 -> 224.0.0.5, 9 packets

R2# show ip interface GigabitEthernet0/1 | include access list
  Outgoing access list is SERVER-OUT
  Inbound  access list is not set
R2# show access-lists SERVER-OUT
R2#
```

Representative output **after** the fixes and the full test plan:

```text
R1# show access-lists USERS-IN
Extended IP access list USERS-IN
    10 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq www (12 matches)
    20 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq 443 (14 matches)
    30 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq domain (1 match)
    40 permit icmp 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 echo (3 matches)
    50 deny ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log (2 matches)
    60 deny ip 10.0.10.0 0.0.0.255 10.0.99.0 0.0.0.255 log (1 match)
    70 permit ip 10.0.10.0 0.0.0.255 any (6 matches)

R2# show access-lists SERVERS-OUT
Extended IP access list SERVERS-OUT
    10 permit tcp 10.0.99.0 0.0.0.255 10.0.100.0 0.0.0.255 eq 22 (25 matches)
    20 deny tcp any 10.0.100.0 0.0.0.255 eq 22 log (2 matches)
    30 permit ip any any (64 matches)

R2# show access-lists 10
Standard IP access list 10
    10 permit 10.0.99.0, wildcard bits 0.0.0.255 (2 matches)
    20 deny   any log
```

## 11. Troubleshooting Scenarios

The six faults in `configs/initial`, in the order a bottom-up approach usually finds them. Try to find them yourself
before reading this section. Ticket template for each: *Symptom → Evidence (command + output) → Root cause → Fix → Verified by test #*.

**Fault 1 — OSPF dropped by the implicit deny (R2 TRANSIT-IN)**

- *Symptoms:* T1/T2 fail; R1 shows R2 in `INIT`, R2 shows no neighbour; no route between the sites.
- *Diagnose:* `show access-lists TRANSIT-IN` — line 60 increments every 10 s; the log shows `denied ospf 10.255.12.1 -> 224.0.0.5`.
- *Root cause:* the anti-spoofing ACL permits internal user/MGMT sources and ICMP from the link, but nothing permits
  OSPF hellos sourced from 10.255.12.1. Inbound ACLs also filter control-plane packets addressed to the router.
- *Fix:* `ip access-list extended TRANSIT-IN` → `10 permit ospf host 10.255.12.1 any`.

**Fault 2 — Shadowed lines (R1 USERS-IN ordering)**

- *Symptoms (after Fault 1 is fixed):* T3 passes but T4, T5 and T6 fail.
- *Diagnose:* clear counters, run T4: line 20 `deny ip 10.0.10.0 ... 10.0.100.0 ... log` increments, line 30 (443) stays 0.
- *Root cause:* the broad deny sits at sequence 20, above the specific permits for 443, DNS and ICMP.
- *Fix:* `no 20`, then re-add it after the permits: `55 deny ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log`
  (optionally `ip access-list resequence USERS-IN 10 10`).

**Fault 3 — Source and destination port swapped (R1 USERS-IN DNS line)**

- *Symptoms (after Fault 2):* T4 and T6 pass; T5 (DNS) still times out.
- *Diagnose:* the deny line increments for each `dig`; the log shows `denied udp 10.0.10.10(5xxxx) -> 10.0.100.10(53)`.
  The permit line reads `permit udp 10.0.10.0 0.0.0.255 eq domain host 10.0.100.10`.
- *Root cause:* `eq domain` follows the **source**, so it matches source port 53; clients use random source ports.
- *Fix:* `no 40`, `40 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq domain`.

**Fault 4 — ACL applied in the wrong direction (R1 PROTECT-MGMT)**

- *Symptoms:* PC-ADMIN cannot ping even its gateway 10.0.99.1 (T8, T9 fail).
- *Diagnose:* `show ip interface Gi0/2` → `Inbound access list is PROTECT-MGMT`; line 40 `deny any log` counts every
  admin packet; the log shows `%SEC-6-IPACCESSLOGS: list PROTECT-MGMT denied 10.0.99.10`.
- *Root cause:* a standard ACL listing allowed **sources toward MGMT** was applied inbound, where the source is always the
  admin PC itself. Inbound ACLs also filter traffic destined to the router.
- *Fix:* `no ip access-group PROTECT-MGMT in`, `ip access-group PROTECT-MGMT out`.

**Fault 5 — Host-only wildcard (R2 ACL 10)**

- *Symptoms:* T9 — SSH to R1 works but SSH to R2 is refused from PC-ADMIN.
- *Diagnose:* `show access-lists 10` on R2 shows `10 permit 10.0.99.0` (no wildcard bits printed) and the deny line
  increments; on R1 the same line shows `wildcard bits 0.0.0.255`.
- *Root cause:* wildcard `0.0.0.0` matches only the single address 10.0.99.0, not the subnet.
- *Fix:* `ip access-list standard 10`, `no 10`, `10 permit 10.0.99.0 0.0.0.255`.
  Apply the VTY fix from the console or with `reload in 10` as a safety net.

**Fault 6 — Applied name does not exist (R2 Gi0/1)**

- *Symptoms:* nothing breaks — which is the problem: T11 shows no hits on SERVERS-OUT and T12 **succeeds** (SSH banner
  from SRV1 is returned to R1's loopback), violating P5.
- *Diagnose:* `show ip interface Gi0/1` → `Outgoing access list is SERVER-OUT`; `show access-lists SERVER-OUT` is empty.
- *Root cause:* IOS accepts `ip access-group` with a name that has not been defined; a reference to a non-existent ACL
  permits all traffic.
- *Fix:* `interface Gi0/1`, `no ip access-group SERVER-OUT out`, `ip access-group SERVERS-OUT out`. Add "every applied
  ACL exists and has hits" to your change-review checklist.

## 12. Final Solution

| Router | Fixes |
|---|---|
| R1 | USERS-IN reordered (deny after the permits) and DNS line written with the destination port; PROTECT-MGMT applied outbound |
| R2 | TRANSIT-IN line 10 permits OSPF from 10.255.12.1; ACL 10 uses wildcard 0.0.0.255; SERVERS-OUT applied with the correct name |

Final configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg). After the fixes all twelve acceptance tests pass.

## 13. Lessons Learned

- Fix the control plane first: an ACL that drops OSPF makes every later data-plane test misleading.
- Inbound ACLs filter packets **to the router** as well as through it — routing protocols, pings to the gateway and SSH.
- Counters tell you which line acted; `clear ip access-list counters` + one test + `show access-lists` is the fastest proof.
- "Nothing is blocked" can be a fault: check that every applied ACL exists (`show ip interface` vs `show access-lists`)
  and that security controls have hits in an acceptance test.
- Read wildcard masks in the output: a missing `wildcard bits` field means a host match.
- Port keywords belong after the address they describe; destination ports follow the destination.
- Edit with sequence numbers and keep a rollback (`reload in`, archive) when changing ACLs that protect your own access.

### References

- Cisco IOS Security Configuration Guide — IP Access List Entry Sequence Numbering: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_data_acl/configuration/xe-16/sec-data-acl-xe-16-book/sec-acl-seq-num.html>
- Cisco — Configure Commonly Used IP ACLs: <https://www.cisco.com/c/en/us/support/docs/ip/access-lists/26448-ACLsamples.html>

## 14. Cleanup and Reset

1. **Repeat the exercise:** reload the faulty starting point with
   `python3 tools/gns3_lab.py push <lab-dir> --server <url> --configs initial` (or load the starting configs from the dashboard of
   `python3 tools/gns3_launcher.py`) after erasing the routers. On CML, re-import the lab exported by
   `python3 tools/cml_lab.py` with the initial configs, or paste `configs/initial/*.cfg` from the console.
2. **Erase the routers:** `write erase` then `reload` on R1 and R2 (do not save when prompted). RSA keys are kept in
   NVRAM on some platforms; remove them with `crypto key zeroize rsa` if you want a completely clean device.
3. **Hosts:** stop the services on SRV1 (`sudo systemctl disable --now nginx dnsmasq`) if the VM is reused, flush the
   addresses on the Alpine hosts (`ip addr flush dev eth0`) and delete stale SSH host keys (`ssh-keygen -R <address>`).
4. **Emulator project:** delete the GNS3 project (GUI or the launcher's **Delete** button) or stop, wipe and delete the
   CML lab when you are finished.
