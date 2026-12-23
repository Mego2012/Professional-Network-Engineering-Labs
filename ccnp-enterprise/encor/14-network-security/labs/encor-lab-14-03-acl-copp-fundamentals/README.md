# Lab 14-03 — ACL and CoPP Fundamentals: Standard, Extended, Time-Based ACLs and a Measured CoPP Policy

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-03-acl-copp-fundamentals` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x (CML reference image; IOL-XE on CML-Free), 3 × Ubuntu with hping3 (free), Wireshark/tcpdump (free). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.2.a ACLs, 5.2.b CoPP |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Write a standard ACL, apply it, and explain from observed behaviour why standard ACLs belong near the destination and why they are often too blunt.
- Replace it with an extended named ACL; insert, delete and resequence entries by sequence number.
- Use a `time-range` to allow a service only during working hours.
- Filter inbound Internet traffic with the `established` keyword and understand its limits.
- Restrict management access with a standard ACL used as a VTY `access-class`.
- Build a CoPP policy (class-map → policy-map → `control-plane`), generate load against the router and read the conform/exceed counters.
- Show that an interface ACL drops traffic before it is ever punted to the control plane.

## 2. Scenario

A small site router faces the Internet directly. Users on VLAN 10 must not open sessions to the
management LAN, plain HTTP is allowed only during office hours, and the Internet may only send
return traffic. Last month an ICMP flood from the Internet pushed the router CPU to 100 % and SSH
sessions dropped. You are asked to fix the filters and to protect the route processor, and to
prove both with measurements.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | Router under protection | Catalyst 8000V 17.x (CML reference platform); CML-Free: IOL-XE | 1 |
| ADMIN-PC | Administrator | Ubuntu 22.04/24.04 (free) | 1 |
| PC1 | User | Ubuntu 22.04/24.04 (free) with `curl` and `python3` | 1 |
| INET | Simulated Internet host and traffic generator | Ubuntu 22.04/24.04 (free) with `hping3` | 1 |

## 4. Topology

```mermaid
flowchart LR
    ADMIN["ADMIN-PC<br/>10.0.99.50"] -- "Gi1 — 10.0.99.0/24 (MGMT)" --- R1["R1 (Cat8000v)<br/>Gi1 10.0.99.1<br/>Gi2 10.0.10.1<br/>Gi3 203.0.113.1<br/>Lo0 10.0.0.1"]
    PC1["PC1<br/>10.0.10.10"] -- "Gi2 — 10.0.10.0/24 (USERS)<br/>USERS-IN in" --- R1
    R1 -- "Gi3 — 203.0.113.0/30<br/>OUTSIDE-IN in" --- INET["INET<br/>203.0.113.2<br/>hping3"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway / routes |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | — |
| R1 | Gi1 | 10.0.99.1/24 | — |
| R1 | Gi2 | 10.0.10.1/24 | — |
| R1 | Gi3 | 203.0.113.1/30 | default → 203.0.113.2 |
| ADMIN-PC | eth0 | 10.0.99.50/24 | default via 10.0.99.1 |
| PC1 | eth0 | 10.0.10.10/24 | default via 10.0.10.1 |
| INET | eth0 | 203.0.113.2/30 | `10.0.0.0/16 via 203.0.113.1` (no NAT in this lab) |

## 6. VLAN Table

Not applicable — the router interfaces are untagged; "VLAN 10" is just the user LAN behind Gi2.

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |

Linux nodes are configured with the commands in Task 1. On INET also run a small web server for
the HTTP tests: `sudo python3 -m http.server 80` and, for 443, any TLS listener, e.g.
`openssl s_server -accept 443 -www -cert ... -key ...` or simply `sudo nc -lk 443` (a TCP accept is enough to prove the ACL).

## 8. Implementation Steps

**Task 1 — Baseline.** Address R1 and the hosts; on INET add `sudo ip route add 10.0.0.0/16 via 203.0.113.1`.
Confirm full reachability before any ACL: from PC1 `ping -c3 10.0.99.50`, `ping -c3 203.0.113.2`;
from INET `ping -c3 10.0.10.10`. Record `show processes cpu sorted | include CPU` on R1.

**Task 2 — Standard ACL and its placement.** Requirement: users may not reach the MGMT LAN.

```text
access-list 10 deny   10.0.10.0 0.0.0.255
access-list 10 permit any
interface GigabitEthernet1
 ip access-group 10 out
```

1. From PC1 `ping -c3 10.0.99.50` → fails (correct).
2. From ADMIN-PC `ping -c3 10.0.10.10` → **also fails**: the echo-replies have source 10.0.10.10 and are dropped leaving Gi1.
3. `show access-lists 10` → the deny line counts the replies.

A standard ACL can only match the source, so it cannot tell "user starts a session" from "user
answers the admin". Remove it: `interface GigabitEthernet1` → `no ip access-group 10 out`, then `no access-list 10`.

**Task 3 — Extended named ACL inbound on the user LAN.** Place extended ACLs near the source:

```text
ip access-list extended USERS-IN
 10 permit icmp 10.0.10.0 0.0.0.255 10.0.99.0 0.0.0.255 echo-reply
 20 deny   ip 10.0.10.0 0.0.0.255 10.0.99.0 0.0.0.255 log
 30 permit udp 10.0.10.0 0.0.0.255 any eq domain
 40 permit tcp 10.0.10.0 0.0.0.255 any eq 443
 60 permit icmp 10.0.10.0 0.0.0.255 any echo
 70 deny   ip any any log
interface GigabitEthernet2
 ip access-group USERS-IN in
```

Test: ADMIN-PC → PC1 ping works; PC1 → ADMIN-PC ping and `ssh 10.0.99.50` fail; PC1 →
`curl -m3 http://203.0.113.2` fails (no HTTP line yet).

**Task 4 — Edit by sequence number and add a time-range.**

```text
clock timezone UTC 0 0
time-range WORK-HOURS
 periodic weekdays 8:00 to 18:00
ip access-list extended USERS-IN
 50 permit tcp 10.0.10.0 0.0.0.255 any eq www time-range WORK-HOURS
```

Line 50 lands between 40 and 60 without retyping the list. Check `show time-range` (active or
inactive) and test `curl -m3 http://203.0.113.2` from PC1. To test both states, temporarily set the
router clock (`clock set 10:00:00 15 Dec 2026` for a weekday, then a Saturday date). Finally try
`ip access-list resequence USERS-IN 100 10` and look at the new numbers, then resequence back with `10 10`.

**Task 5 — Inbound Internet filter.**

```text
ip access-list extended OUTSIDE-IN
 10 permit tcp any 10.0.10.0 0.0.0.255 established
 20 permit udp any eq domain 10.0.10.0 0.0.0.255
 30 permit icmp any 10.0.10.0 0.0.0.255 echo-reply
 40 permit icmp any host 203.0.113.1 echo
 50 permit icmp any host 203.0.113.1 echo-reply
 60 deny   ip any any log
interface GigabitEthernet3
 ip access-group OUTSIDE-IN in
```

From INET: `ping -c3 10.0.10.10` fails; `sudo hping3 -S -p 22 -c 3 10.0.10.10` fails (SYN has no
ACK bit); `sudo hping3 -A -p 22 -c 3 10.0.10.10` **passes the ACL** — `established` only checks the ACK
or RST flag, it does not track state. Note this for the stateful firewall in Lab 14-09.

**Task 6 — Standard ACL as a VTY access-class.**

```text
ip access-list standard VTY-MGMT
 10 permit 10.0.99.0 0.0.0.255
 20 deny   any log
line vty 0 4
 access-class VTY-MGMT in
 transport input ssh
```

`ssh netadmin@10.0.99.1` from ADMIN-PC works; from PC1 `ssh netadmin@10.0.10.1` is already dropped
by USERS-IN line 70, so temporarily allow it with `65 permit tcp any host 10.0.10.1 eq 22` and observe
the VTY-MGMT deny counter instead. Remove line 65 afterwards.

**Task 7 — Measure the unprotected control plane.** From INET, flood the router with ICMP while
ADMIN-PC runs a continuous ping to R1:

```bash
INET$ sudo hping3 -1 -i u500 203.0.113.1          # ~2000 echo requests per second
ADMIN-PC$ ping -i 0.2 10.0.99.1
```

On R1 note `show processes cpu sorted | include CPU|IP Input` and `show interfaces GigabitEthernet3 | include input rate`.

**Task 8 — Build and apply CoPP.**

```text
ip access-list extended COPP-ACL-SSH
 10 permit tcp 10.0.99.0 0.0.0.255 any eq 22
ip access-list extended COPP-ACL-ICMP
 10 permit icmp any any echo
 20 permit icmp any any echo-reply
class-map match-all COPP-SSH
 match access-group name COPP-ACL-SSH
class-map match-all COPP-ICMP
 match access-group name COPP-ACL-ICMP
policy-map COPP-BASIC
 class COPP-SSH
  police 512000 conform-action transmit exceed-action transmit
 class COPP-ICMP
  police 32000 conform-action transmit exceed-action drop
 class class-default
  police 256000 conform-action transmit exceed-action drop
control-plane
 service-policy input COPP-BASIC
```

In a CoPP class ACL, `permit` means "classify into this class", not "allow". SSH is only
monitored (`exceed-action transmit`) so that you never police your own management session.

**Task 9 — Measure again.** Repeat the flood. Read `show policy-map control-plane` twice, 10 s
apart, and compute the drop rate of COPP-ICMP. Expect a large share of ADMIN-PC pings to R1 to be lost too
— they share the ICMP class — while SSH to R1 stays responsive. Then from INET send
`sudo hping3 -S -p 179 -i u1000 203.0.113.1` and confirm that **no** class-default counters
increase: OUTSIDE-IN line 60 drops the packets on the interface before they reach the control plane.

## 9. Verification

| Command | What it proves |
|---|---|
| `show access-lists` | Per-line hit counts for USERS-IN, OUTSIDE-IN, VTY-MGMT |
| `show ip interface GigabitEthernet2 \| include access list` | USERS-IN inbound on the user interface |
| `show time-range` | WORK-HOURS active/inactive at the current router time |
| `show line vty 0 4 \| include Access` | VTY-MGMT applied as access class |
| `show policy-map control-plane` | Conformed/exceeded packets per class |
| `show policy-map control-plane input class COPP-ICMP` | Police rate and drops for ICMP only |
| `show processes cpu sorted` | CPU with and without CoPP under the same load |
| `curl -m3 http://203.0.113.2` (PC1) | HTTP permitted only inside WORK-HOURS |

## 10. Expected Output

Representative output (values differ per run):

```text
R1# show access-lists USERS-IN
Extended IP access list USERS-IN
    10 permit icmp 10.0.10.0 0.0.0.255 10.0.99.0 0.0.0.255 echo-reply (6 matches)
    20 deny ip 10.0.10.0 0.0.0.255 10.0.99.0 0.0.0.255 log (9 matches)
    30 permit udp 10.0.10.0 0.0.0.255 any eq domain
    40 permit tcp 10.0.10.0 0.0.0.255 any eq 443 (14 matches)
    50 permit tcp 10.0.10.0 0.0.0.255 any eq www time-range WORK-HOURS (active) (22 matches)
    60 permit icmp 10.0.10.0 0.0.0.255 any echo (3 matches)
    70 deny ip any any log (4 matches)
```

```text
R1# show policy-map control-plane input class COPP-ICMP
 Control Plane
  Service-policy input: COPP-BASIC
    Class-map: COPP-ICMP (match-all)
      48211 packets, 4050724 bytes
      5 minute offered rate 551000 bps, drop rate 518000 bps
      Match: access-group name COPP-ACL-ICMP
      police:
          cir 32000 bps, bc 1500 bytes
        conformed 2310 packets, 194040 bytes; actions:
          transmit
        exceeded 45901 packets, 3856684 bytes; actions:
          drop
        conformed 31000 bps, exceeded 518000 bps
```

```text
R1# show time-range
time-range entry: WORK-HOURS (active)
   periodic weekdays 8:00 to 18:00
   used in: IP ACL entry
```

## 11. Troubleshooting Scenarios

**Fault A — Admins lose ping to users after a "security fix"**

- *Break it:* re-apply Task 2 (`access-list 10` outbound on Gi1).
- *Symptoms:* ADMIN-PC → PC1 ping times out; PC1 → ADMIN-PC also fails.
- *Diagnose:* `show access-lists 10` — the deny line matches the echo-replies; `show ip interface Gi1 | include outgoing`.
- *Root cause:* a source-only ACL cannot distinguish replies from new sessions.
- *Fix:* remove it and rely on USERS-IN line 10/20.

**Fault B — HTTP works on Saturday**

- *Break it:* `no clock timezone` and set the clock to a time that is weekday-daytime in UTC but weekend locally, or remove `time-range WORK-HOURS` from line 50 (`no 50` then re-add it without the keyword).
- *Symptoms:* `curl` succeeds outside office hours.
- *Diagnose:* `show clock`, `show time-range`, `show access-lists USERS-IN` (line 50 without "(active)/(inactive)").
- *Fix:* correct the clock (use NTP in production) and keep the time-range on the line.

**Fault C — CoPP drops the admin's SSH**

- *Break it:* change COPP-ACL-SSH to `10 permit tcp 10.0.98.0 0.0.0.255 any eq 22` and set class-default to `police 8000 conform-action transmit exceed-action drop`.
- *Symptoms:* SSH from ADMIN-PC is slow, typing echoes in bursts, sessions time out.
- *Diagnose:* `show policy-map control-plane` — COPP-SSH counters stay at 0 while class-default exceeded packets climb.
- *Root cause:* SSH falls into a tiny class-default.
- *Fix:* correct the classification ACL; keep class-default generous enough for unclassified protocols.

**Fault D — CoPP class matches nothing because of an ACL `deny`**

- *Break it:* add `5 deny icmp any any echo` at the top of COPP-ACL-ICMP.
- *Symptoms:* the flood is no longer limited by COPP-ICMP; class-default counters rise instead.
- *Root cause:* in a class-map ACL, `deny` means "not in this class"; the packets fall to the next class.
- *Fix:* `no 5` in COPP-ACL-ICMP.

## 12. Final Solution

USERS-IN (inbound Gi2) lets users answer admins but not open sessions to MGMT, permits DNS, HTTPS,
HTTP during WORK-HOURS and ICMP echo; OUTSIDE-IN (inbound Gi3) admits only return traffic and ICMP
to the router; VTY-MGMT restricts SSH to 10.0.99.0/24. CoPP-BASIC monitors SSH, polices ICMP to 32 kbps
and everything else to 256 kbps. Config: [R1](configs/final/R1.cfg).

## 13. Lessons Learned

- Standard ACL near the destination, extended ACL near the source — and test the *return* path.
- Sequence numbers let you insert and remove lines without rewriting the list; `resequence` makes room.
- `established` is a flag check, not state tracking; use a stateful firewall when it matters.
- Interface ACLs act before the punt path; CoPP only sees what reached the route processor.
- In CoPP, `permit` = classify, `deny` = skip to the next class; police management traffic only in monitor mode.

> **ملاحظة:** في الـ CoPP كلمة permit في الـ ACL تعني "صنّف الحزمة في هذا الصف" وليس "اسمح بها"، والقرار الفعلي يأتي من الـ police.

## 14. Cleanup and Reset

1. `control-plane` → `no service-policy input COPP-BASIC`; remove the policy-map, class-maps and COPP ACLs.
2. `no ip access-group USERS-IN in` (Gi2), `no ip access-group OUTSIDE-IN in` (Gi3), `no access-class VTY-MGMT in` (VTYs), then delete the ACLs and `no time-range WORK-HOURS`.
3. Restore the clock if you changed it (`clock set ...` or configure NTP).
4. Stop `hping3` and the test web servers on INET; remove the route `sudo ip route del 10.0.0.0/16`.
5. Full reset: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-03-acl-copp-fundamentals --replace`. CML: Stop → Wipe → Delete.
