# Lab 02-07 — Segmented Campus with a DMZ, Zone ACLs and NAT

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-07-segmented-campus-dmz-acl-nat` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 2 Intermediate — a written zone policy turned into VLANs, NAT and ACLs, then tested |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | GNS3, EVE-NG, CML (6 nodes — CML-Free runs 5, so use GNS3/EVE-NG or drop the ISP router and use a Linux host as "Internet") |
| Requirements | Cisco IOSv 15.9 + IOSvL2 15.2 (licensed CML images) or IOL-XE + IOL-L2; three Ubuntu/Alpine hosts — free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.2, 2.3, 2.5 |
| Validation status | Static review — configs pass the repository linter; output representative |

## 1. Objective

- Turn a **zone policy matrix** (users, guests, servers, management, DMZ, Internet) into VLANs, subnets, a DMZ
  interface, **NAT** and **extended ACLs** — the core of a **network security architecture** (2.3).
- Use **segmentation** and right-sized **CIDR** blocks so every zone boundary is a filtering point (2.2).
- Publish a DMZ server with **static NAT** and give inside zones **PAT**; block spoofed private sources (2.2).
- Write stateless ACLs that still allow return traffic (`established`, echo-reply) and understand their limits
  compared with a stateful **firewall** (2.5).
- Repeat the key user→server rules for **IPv6** and verify there is no bypass.
- Test every cell of the matrix and troubleshoot four injected faults.

## 2. Scenario

*Corp Example* moves into a new office. Security has written a zone policy (in
[configs/zone-policy-matrix.csv](configs/zone-policy-matrix.csv)): staff reach file and web services, guests only the
Internet, servers only answer, the DMZ web server may talk to one database port and nothing else, and only the
management VLAN may log in to network devices. You implement it on a router-on-a-stick with an access switch, then
prove every rule.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Inter-VLAN router, DMZ, NAT, ACLs | IOSv 15.9 / IOL-XE | 1 |
| SW1 | Access switch with zone VLANs | IOSvL2 15.2 / IOL-L2 | 1 |
| ISP | Simulated provider, Internet host 198.51.100.100, DNS 198.51.100.53 | IOSv 15.9 / IOL-XE | 1 |
| PC1 | User (VLAN 10), later guest (VLAN 30) | Ubuntu 24.04 / Alpine (`curl`, `nc`, `openssh-client`) | 1 |
| SRV1 | File/web/database server (VLAN 120) | Ubuntu Server 24.04 (`nginx`, `samba` or `nc -l` listeners, `postgresql` or `nc -l 5432`) | 1 |
| WEB1 | DMZ web server | Ubuntu Server 24.04 / Alpine (`python3 -m http.server`) | 1 |

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>Gi0/0 203.0.113.2/29<br/>Lo0 198.51.100.100"] -- "Gi0/1 203.0.113.1/29<br/>NAT outside, OUTSIDE-IN" --- R1["R1"]
    R1 -- "Gi0/2 172.16.50.1/24<br/>DMZ-IN" --- WEB1["WEB1 DMZ<br/>172.16.50.10<br/>static NAT 203.0.113.10"]
    R1 -- "Gi0/0 trunk 10,30,99,120<br/>native 999" --- SW1["SW1<br/>SVI 99: 10.0.99.2"]
    SW1 -- "Gi0/1 VLAN 10 (or 30)" --- PC1["PC1<br/>10.0.10.21 / DHCP in 30"]
    SW1 -- "Gi0/2 VLAN 120" --- SRV1["SRV1<br/>10.0.120.20"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Zone |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | USERS |
| R1 | Gi0/0.30 | 10.0.30.1/24 | — | GUEST (DHCP .10–.254) |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | MGMT |
| R1 | Gi0/0.120 | 10.0.120.1/24 | 2001:db8:0:120::1/64 | SERVERS |
| R1 | Gi0/2 | 172.16.50.1/24 | — | DMZ |
| R1 | Gi0/1 | 203.0.113.1/29 | — | OUTSIDE |
| SW1 | Vlan99 | 10.0.99.2/24 | — | MGMT |
| PC1 | eth0 | 10.0.10.21/24 (VLAN 10) | 2001:db8:0:10::21/64 | USERS |
| SRV1 | eth0 | 10.0.120.20/24 | 2001:db8:0:120::20/64 | SERVERS |
| WEB1 | eth0 | 172.16.50.10/24 | — | DMZ |
| ISP | Gi0/0 / Lo0 / Lo53 | 203.0.113.2/29 / 198.51.100.100 / 198.51.100.53 | — | Internet |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | SW1 Gi0/1 |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | (PC1 moved here for tests) |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | SW1 SVI |
| 120 | SERVERS | 10.0.120.0/24 | 10.0.120.1 | SW1 Gi0/2 |
| 666 | BLACKHOLE | — | — | SW1 Gi0/3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on the trunk |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/zone-policy-matrix.csv](configs/zone-policy-matrix.csv) | The policy, the ACL that implements each cell, and the test command |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Subinterfaces, DHCP for guests, PAT, static NAT, zone ACLs, IPv6 ACL, VTY restriction |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | VLANs, trunk with unused native VLAN, parked unused port |
| [configs/final/ISP.cfg](configs/final/ISP.cfg) | Provider with Internet host and DNS stand-in |

## 8. Implementation Steps

### Task 1 — Read the policy and size the subnets

Open the matrix. For each zone note the number of hosts and confirm the /24 (or a smaller block) fits; explain why
the DMZ is **not** a VLAN on SW1 but a separate router interface (a misconfigured switch port can then never put a
user into the DMZ).

### Task 2 — Layer 2 and inter-VLAN routing without ACLs

Paste SW1 and the interface/subinterface parts of R1 (no ACLs, no NAT). Verify `show interfaces trunk`, `show vlan
brief`, and that PC1 can ping **everything**, including SW1's management SVI and SRV1's every port — the flat-network
baseline.

### Task 3 — NAT

Add `ip nat inside/outside`, the PAT and the two static NAT lines. From PC1 `ping 198.51.100.100`; from ISP
`telnet 203.0.113.10 80` reaches WEB1 (`sudo python3 -m http.server 80` on WEB1). `show ip nat translations`.

### Task 4 — Zone ACLs, one at a time

Apply in this order and test after each: `OUTSIDE-IN`, `DMZ-IN`, `SERVERS-IN`, `USERS-IN`, `GUEST-IN`, `MGMT-ONLY`.
For each, run the matrix rows that it implements (the `test` column) and record pass/fail. Use `show access-lists
<name>` counters to prove which line matched.

Note on stateless ACLs: `SERVERS-IN` lets servers *answer* users with `established` (TCP segments with ACK or RST set)
but blocks servers from *opening* connections to users. An attacker can craft packets with ACK set, so `established`
is weaker than a stateful firewall's connection table — record this as a residual risk.

### Task 5 — Guests

Move SW1 Gi0/1 to VLAN 30 and set PC1 to DHCP. PC1 gets 10.0.30.x, reaches 198.51.100.100 and the DNS stand-in, and
fails to reach 10.0.120.20, 172.16.50.10 and 10.0.99.2. Move it back to VLAN 10 with its static address.

### Task 6 — IPv6

Without `USERS-IN-V6` applied: `nc -zv 2001:db8:0:120::20 22` from PC1 succeeds (if SSH runs on SRV1) — the IPv4 ACL
does not filter IPv6. Apply `ipv6 traffic-filter USERS-IN-V6 in` and retest: 443/445 allowed, 22 denied.

### Task 7 — Management

From PC1 (VLAN 10) `ssh netadmin@10.0.10.1` fails (USERS-IN and MGMT-ONLY). Give SRV1 a second address in VLAN 99
or temporarily move PC1 to VLAN 99 (10.0.99.21): SSH to 10.0.99.1 works.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Trunk | `show interfaces trunk` (SW1) | Native 999; allowed 10,30,99,120 |
| Zones | `show ip interface brief` (R1) | All subinterfaces up/up |
| NAT | `show ip nat translations` | PAT for 10.0.x.x; static 203.0.113.10:80/443 ↔ 172.16.50.10 |
| ACL hits | `show access-lists` | Every permit and deny line used by your tests has matches |
| IPv6 | `show ipv6 access-list USERS-IN-V6` | Deny line counts the SSH test |
| Guest DHCP | `show ip dhcp binding` | PC1's MAC in 10.0.30.0/24 |

### Success criteria (measurable)

- [ ] 14/14 rows of the zone matrix tested, each with the expected result and an ACL counter as evidence.
- [ ] 0 internal destinations reachable from GUEST; Internet reachable from GUEST.
- [ ] WEB1 reaches only SRV1:5432 inside; every other internal attempt is denied and logged.
- [ ] IPv6 SSH from USERS to SERVERS is denied after task 6.
- [ ] All four faults in section 11 diagnosed.

## 10. Expected Output

Representative output:

```text
R1# show access-lists DMZ-IN
Extended IP access list DMZ-IN
    10 permit tcp host 172.16.50.10 eq www any established (58 matches)
    20 permit tcp host 172.16.50.10 eq 443 any established
    30 permit tcp host 172.16.50.10 host 10.0.120.20 eq 5432 (4 matches)
    40 deny ip 172.16.50.0 0.0.0.255 10.0.0.0 0.255.255.255 log (3 matches)
    50 permit tcp host 172.16.50.10 any eq 443
    60 deny ip any any log

R1# show ip nat translations | include 203.0.113.10
tcp 203.0.113.10:80    172.16.50.10:80    ---                ---
tcp 203.0.113.10:443   172.16.50.10:443   ---                ---
tcp 203.0.113.10:80    172.16.50.10:80    203.0.113.2:30455  203.0.113.2:30455

%SEC-6-IPACCESSLOGP: list DMZ-IN denied tcp 172.16.50.10(51022) -> 10.0.10.21(22), 1 packet
```

## 11. Troubleshooting Scenarios

| # | Injected fault | Symptom |
|---|---|---|
| F1 | In `USERS-IN`, resequence so the `deny ip … 10.0.0.0 0.255.255.255 log` line comes first | Users lose file and web access to servers; Internet still works |
| F2 | In `USERS-IN` line 1, write the server network as `10.0.120.0 0.0.255.0` (subnet-mask thinking) | HTTPS from users to SRV1 fails; port 445 still works |
| F3 | Remove `ip nat inside` from Gi0/0.30 | Guests get DHCP addresses but no Internet |
| F4 | On SW1, `switchport trunk allowed vlan 10,30,99` | SRV1 unreachable from every zone; R1 shows Gi0/0.120 up |

<details><summary>Answer key</summary>

**F1** — `show access-lists USERS-IN`: the deny line has all the matches, permits none. First match wins. Fix:
specific permits before the broad deny.

**F2** — IOS accepts the non-contiguous wildcard. `0.0.255.0` makes the third octet "don't care" and the last
octet "must be 0", so the line matches only destinations `10.0.<any>.0` — never 10.0.120.20. HTTPS falls through to
the deny line (its counter rises), while 445 still matches line 2. A wrong wildcard can under-permit (as here) or
over-permit; both are silent. Use `cidr_practice.py check 10.0.120.0/24` (Lab 02-02) → wildcard `0.0.0.255`.
Lesson: test both what must work and what must fail.

**F3** — `show ip nat statistics` lists inside interfaces without Gi0/0.30; translations for 10.0.30.x are missing.
Packets leave with a private source and the ISP has no route back. Fix: `ip nat inside` on the subinterface.

**F4** — `show interfaces trunk` on SW1: VLAN 120 not allowed; R1's subinterface stays up because a router
subinterface does not track VLAN state. ARP from R1 for 10.0.120.20 fails (`show ip arp` incomplete). Fix: add 120 to
the allowed list. Lesson: segmentation faults can look like ACL faults — check Layer 2 first.

</details>

## 12. Final Solution

The office is split into USERS, GUEST, MGMT and SERVERS VLANs on SW1 (unused port parked, unused native VLAN) and a
DMZ on a dedicated R1 interface. R1 PATs inside zones to 203.0.113.1, publishes WEB1's ports 80/443 as 203.0.113.10,
filters spoofed private sources at the edge, and enforces the matrix with inbound zone ACLs (IPv4 and IPv6). Only the
management VLAN may log in to R1.

## 13. Lessons Learned

- Write the policy first (matrix), then the configuration; test every cell, both allow and deny.
- Inbound ACLs on each zone interface keep the rules short and readable: "what may leave this zone".
- Stateless ACLs need explicit return rules and are weaker than a stateful firewall; a real design would add one.
- A separate DMZ interface is more robust than a DMZ VLAN on the user switch.
- Every IPv4 rule needs an IPv6 twin where IPv6 is enabled.

## 14. Cleanup and Reset

1. R1, SW1, ISP: `write erase` + `reload`, or delete the emulator project.
2. Hosts: stop the listeners/web servers you started; restore PC1 to VLAN 10 / 10.0.10.21.
3. Keep the topology if you continue with Lab 02-11 (it uses a similar design with faults).
