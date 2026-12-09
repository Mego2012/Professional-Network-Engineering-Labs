# Lab 13-01 — Standard, Extended, Named and IPv6 ACLs

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-13-01-standard-extended-ipv6-acls` |
| Track / Module | CCNA — [13 Access Control Lists](../../README.md) |
| Level | 1 Fundamentals — core ACL types, placement and verification |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9, IOSvL2 15.2, Linux/VPCS hosts (CML-Free substitutes IOL; 8 nodes exceed CML-Free) or free Packet Tracer 8.x — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.6, 4.8 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Restrict SSH to both routers with a **standard numbered** ACL (`access-class`) and its IPv6 equivalent.
- Enforce a user policy with an **extended numbered** ACL close to the source.
- Isolate guests with an **extended named** ACL and edit it with sequence numbers.
- Protect the management LAN with a **standard named** ACL close to the destination.
- Filter IPv6 guest traffic with an **IPv6 ACL** without breaking neighbor discovery.
- Prove each policy with targeted tests and hit counters.

## 2. Scenario

A company has three client segments on R1 — staff (USERS), visitors (GUEST) and the
network team (MGMT) — and a server LAN on R2 with a web server and a DNS server. The
security policy says:

| # | Rule |
|---|---|
| P1 | Routers accept SSH only from MGMT (IPv4 and IPv6) |
| P2 | Users may reach the web server on 80/443, DNS on 53 and ping servers; nothing else on the server LAN; anything else (Internet) is allowed |
| P3 | Guests may use DNS and ping their own gateway; no internal network is reachable |
| P4 | The MGMT LAN accepts traffic only from servers and network devices |
| P5 | The guest policy applies to IPv6 as well |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2 | Dual-stack routers | Cisco IOSv 15.9 | ISR4331 / 2911 | 2 |
| SW-SRV | Server LAN switch (default config) | IOSvL2 15.2 | 2960 | 1 |
| PC-USER, PC-GUEST, PC-ADMIN | Clients | VPCS / Linux | PC-PT | 3 |
| SRV-WEB, SRV-DNS | Servers | Linux container (nginx, dnsmasq) | Server-PT | 2 |

> **Packet Tracer:** PT supports numbered/named IPv4 ACLs, `ipv6 traffic-filter` and
> `ipv6 access-class`. The `log` keyword is accepted but PT's syslog output is limited.

> **Requirements and licensing:** IOSv and IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3 and EVE-NG need a legally obtained copy). CML-Free runs IOL-XE/IOL-L2 instead, but this lab has 8 nodes and exceeds its 5-node limit. Linux hosts and VPCS are free. Packet Tracer 8.x is free with a Networking Academy account.

## 4. Topology

```mermaid
flowchart LR
    PCU["PC-USER<br/>10.0.10.10"] -- "Gi0/1 10.0.10.1/24<br/>ACL 110 in" --- R1
    PCG["PC-GUEST<br/>10.0.30.10"] -- "Gi0/2 10.0.30.1/24<br/>GUEST-IN in, GUEST-V6-IN in" --- R1
    PCA["PC-ADMIN<br/>10.0.99.10"] -- "Gi0/3 10.0.99.1/24<br/>PROTECT-MGMT out" --- R1
    R1["R1<br/>VTY: ACL 10, VTY-V6"] -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2" --- R2["R2<br/>VTY: ACL 10, VTY-V6"]
    R2 -- "Gi0/1 10.0.100.1/24" --- SW["SW-SRV"]
    SW --- WEB["SRV-WEB 10.0.100.10"]
    SW --- DNS["SRV-DNS 10.0.100.11"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | To R2 |
| R1 | Gi0/1 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | USERS |
| R1 | Gi0/2 | 10.0.30.1/24 | 2001:db8:0:30::1/64 | GUEST |
| R1 | Gi0/3 | 10.0.99.1/24 | 2001:db8:0:99::1/64 | MGMT |
| R2 | Gi0/0 | 10.255.12.2/30 | 2001:db8:ffff:12::2/64 | To R1 |
| R2 | Gi0/1 | 10.0.100.1/24 | 2001:db8:0:100::1/64 | SERVERS |
| PC-USER | eth0 | 10.0.10.10/24, GW .1 | SLAAC | Staff |
| PC-GUEST | eth0 | 10.0.30.10/24, GW .1 | SLAAC | Visitor |
| PC-ADMIN | eth0 | 10.0.99.10/24, GW .1 | SLAAC | Network team |
| SRV-WEB | eth0 | 10.0.100.10/24, GW .1 | 2001:db8:0:100::10/64 | HTTP/HTTPS |
| SRV-DNS | eth0 | 10.0.100.11/24, GW .1 | 2001:db8:0:100::11/64 | DNS |

## 6. VLAN Table

Not applicable — each segment is a routed interface; SW-SRV uses its default VLAN 1 as a plain server LAN switch.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline.** Configure addressing, `ipv6 unicast-routing` and the static routes from the final
configs. Before any ACL, confirm every client can ping every server and SSH to both routers.
This baseline proves that later failures are caused by ACLs only.

**Task 2 — P1: VTY restriction (standard numbered + IPv6).** On both routers:

```text
access-list 10 permit 10.0.99.0 0.0.0.255
access-list 10 deny any log
ipv6 access-list VTY-V6
 permit ipv6 2001:db8:0:99::/64 any
line vty 0 15
 access-class 10 in
 ipv6 access-class VTY-V6 in
```

`access-class` filters only IPv4 sessions; without the IPv6 line, SSH over IPv6 would still be
open from anywhere. Apply to **all** VTY lines (0 15).

**Task 3 — P2: users (extended numbered, close to the source).** Enter ACL 110 from the final config
and apply it **inbound** on R1 Gi0/1 so denied traffic never crosses the R1–R2 link.

**Task 4 — P3: guests (extended named).** Create `GUEST-IN` with lines 10, 30 and 40 first, apply it
inbound on Gi0/2, then insert the ping rule **between** them:

```text
ip access-list extended GUEST-IN
 20 permit icmp 10.0.30.0 0.0.0.255 host 10.0.30.1 echo
```

Without line 20, a guest ping to 10.0.30.1 matches line 30 (deny 10.0.0.0/8).

**Task 5 — P4: management LAN (standard named, close to the destination).**

```text
ip access-list standard PROTECT-MGMT
 10 permit 10.0.100.0 0.0.0.255
 20 permit 10.255.12.0 0.0.0.3
 30 deny any log
interface GigabitEthernet0/3
 ip access-group PROTECT-MGMT out
```

Outbound on Gi0/3 is as close to the MGMT hosts as R1 can get. Traffic generated by R1 itself
(e.g. SSH replies from 10.0.99.1) is not filtered by an outbound ACL.

**Task 6 — P5: IPv6 guest filter.** Create `GUEST-V6-IN` and apply it with
`ipv6 traffic-filter GUEST-V6-IN in` on Gi0/2. The explicit `router-solicitation` permit lets hosts
using link-local sources request RAs; neighbor solicitations/advertisements are covered by the
implicit ND permits.

## 9. Verification

| Test | Expected result | Policy / ACL line |
|---|---|---|
| PC-ADMIN `ssh -l netadmin 10.0.99.1` and `10.255.12.2` | Succeeds | P1 / ACL 10 |
| PC-USER SSH to 10.0.10.1 | Connection refused | P1 / ACL 10 deny (log) |
| PC-USER browse `http://10.0.100.10` | Succeeds | P2 / ACL 110 line 1 |
| PC-USER `ping 10.0.100.11` | Succeeds | P2 / echo line |
| PC-USER SSH/Telnet to 10.0.100.10 | Fails | P2 / deny users → servers (log) |
| PC-GUEST `nslookup www 10.0.100.11` | Succeeds | P3 / GUEST-IN 10 |
| PC-GUEST `ping 10.0.30.1` | Succeeds | P3 / GUEST-IN 20 |
| PC-GUEST `ping 10.0.100.10` | Fails | P3 / GUEST-IN 30 |
| PC-USER `ping 10.0.99.10` | Fails (blocked inbound by ACL 110 and outbound by PROTECT-MGMT) | P4 |
| PC-ADMIN `ping 10.0.100.10` | Succeeds | P4 / PROTECT-MGMT 10 (replies) |
| PC-GUEST `ping 2001:db8:0:100::10` | Fails | P5 / GUEST-V6-IN deny |
| `show access-lists` | Counters match the tests above | all |
| `show ip interface Gi0/2 \| include access list` | Inbound GUEST-IN, outbound not set | placement |

## 10. Expected Output

Representative output after running the tests:

```text
R1# show access-lists
Standard IP access list 10
    10 permit 10.0.99.0, wildcard bits 0.0.0.255 (4 matches)
    20 deny   any log (2 matches)
Extended IP access list 110
    10 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq www (18 matches)
    20 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq 443
    30 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.11 eq domain (3 matches)
    40 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.11 eq domain
    50 permit icmp 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 echo (5 matches)
    60 deny   ip 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 log (4 matches)
    70 deny   ip 10.0.10.0 0.0.0.255 10.0.99.0 0.0.0.255 (5 matches)
    80 permit ip 10.0.10.0 0.0.0.255 any
Standard IP access list PROTECT-MGMT
    10 permit 10.0.100.0, wildcard bits 0.0.0.255 (5 matches)
    20 permit 10.255.12.0, wildcard bits 0.0.0.3 (12 matches)
    30 deny   any log
Extended IP access list GUEST-IN
    10 permit udp 10.0.30.0 0.0.0.255 host 10.0.100.11 eq domain (2 matches)
    20 permit icmp 10.0.30.0 0.0.0.255 host 10.0.30.1 echo (5 matches)
    30 deny ip 10.0.30.0 0.0.0.255 10.0.0.0 0.255.255.255 log (5 matches)
    40 permit ip 10.0.30.0 0.0.0.255 any
IPv6 access list GUEST-V6-IN
    permit icmp any any router-solicitation (1 match) sequence 10
    permit udp 2001:DB8:0:30::/64 host 2001:DB8:0:100::11 eq domain sequence 20
    deny ipv6 2001:DB8:0:30::/64 2001:DB8::/48 log (5 matches) sequence 30
    permit ipv6 2001:DB8:0:30::/64 any sequence 40
```

```text
R1# show logging | include IPACCESS
%SEC-6-IPACCESSLOGP: list 110 denied tcp 10.0.10.10(51544) -> 10.0.100.10(22), 1 packet
%SEC-6-IPACCESSLOGP: list GUEST-IN denied icmp 10.0.30.10 -> 10.0.100.10 (8/0), 1 packet
```

## 11. Troubleshooting Scenarios

**Fault A — ACL line order**

- *Break it:* delete and recreate GUEST-IN **without** sequence numbers in the order 10, 30, 40, then
  add `permit icmp 10.0.30.0 0.0.0.255 host 10.0.30.1 echo` (it is appended as line 50).
- *Symptoms:* guests cannot ping their own gateway although a permit line exists.
- *Diagnose:* `show access-lists GUEST-IN` — line 30 (deny 10.0.0.0/8) increments, line 50 stays at 0.
- *Root cause:* first match wins; the broader deny precedes the specific permit.
- *Fix:* `no 50`, then `20 permit icmp 10.0.30.0 0.0.0.255 host 10.0.30.1 echo`.

**Fault B — Source and destination ports swapped**

- *Break it:* replace ACL 110 line 10 with `permit tcp 10.0.10.0 0.0.0.255 eq www host 10.0.100.10`
  (use `ip access-list extended 110`, `no 10`, then `10 permit ...`).
- *Symptoms:* users can no longer open the web page; HTTPS still works.
- *Diagnose:* `show access-lists 110` — line 10 shows no matches, line 60 (deny log) increments;
  the log shows `denied tcp 10.0.10.10(5xxxx) -> 10.0.100.10(80)`.
- *Root cause:* `eq www` after the source matches **source** port 80; browsers use random high source ports.
- *Fix:* `10 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq www`.

**Fault C — Wrong direction**

- *Break it:* on Gi0/1 `no ip access-group 110 in` and `ip access-group 110 out`.
- *Symptoms:* users lose all IPv4 connectivity beyond their gateway. User packets now leave Gi0/1
  unfiltered, but every reply **toward** the users is checked by ACL 110; its source is never
  10.0.10.0/24, so all replies hit the implicit deny (only the router's own pings still work).
- *Diagnose:* `show ip interface Gi0/1` → "Outgoing access list is 110".
- *Fix:* reapply inbound.

**Fault D — IPv6 VTY left open**

- *Break it:* remove `ipv6 access-class VTY-V6 in` from R2's VTY lines.
- *Symptoms:* PC-USER cannot SSH to 10.0.100.1 but **can** SSH to 2001:db8:0:100::1.
- *Fix:* reapply the IPv6 access-class; remember IPv4 and IPv6 ACLs are independent.

## 12. Final Solution

R1 enforces all transit policies: ACL 110 inbound on USERS, GUEST-IN and GUEST-V6-IN inbound on
GUEST, and PROTECT-MGMT outbound toward MGMT. Both routers restrict VTY access with ACL 10 and
VTY-V6. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- Write the policy in plain language first, then translate each rule into ACL lines.
- Specific lines before general ones; finish with an explicit permit when the policy is "deny some, allow the rest".
- Extended ACLs near the source save bandwidth; standard ACLs near the destination avoid collateral blocking.
- Use named ACLs and sequence numbers so you can insert lines without rewriting the whole list.
- IPv4 and IPv6 filters are separate — every IPv4 control needs an IPv6 twin on dual-stack networks.
- `log` on deny lines plus `show access-lists` counters are the fastest way to prove which line acted.

> **ملاحظة:** أول سطر مطابق في الـ ACL هو الذي يُطبق، لذلك ضع الأسطر المحددة قبل الأسطر العامة.

## 14. Cleanup and Reset

1. **Remove the lab objects (keep the routers for another lab).** On R1 remove the filters first, then the lists,
   so no interface ever references a half-edited ACL:

   ```text
   interface GigabitEthernet0/1
    no ip access-group 110 in
   interface GigabitEthernet0/2
    no ip access-group GUEST-IN in
    no ipv6 traffic-filter GUEST-V6-IN in
   interface GigabitEthernet0/3
    no ip access-group PROTECT-MGMT out
   line vty 0 15
    no access-class 10 in
    no ipv6 access-class VTY-V6 in
   exit
   no access-list 10
   no access-list 110
   no ip access-list extended GUEST-IN
   no ip access-list standard PROTECT-MGMT
   no ipv6 access-list GUEST-V6-IN
   no ipv6 access-list VTY-V6
   ```

   On R2 remove the VTY `access-class` lines, `access-list 10` and `VTY-V6` the same way.
2. **Full reset of a router:** `write erase`, then `reload` (answer `no` to "save modified configuration").
   The router boots into the setup dialog with an empty startup configuration.
3. **Emulator project:** delete the project in the GNS3 GUI or with the **Delete** button of
   `python3 tools/gns3_launcher.py`; in CML stop the lab, **Wipe** it and delete it. To repeat the lab, rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs none` and start again
   from Task 1 (this lab has no `configs/initial`; the baseline is addressing and routing only).
4. **Packet Tracer:** close the file without saving, or keep a copy saved before Task 2 as your reset point.
5. **Lab hosts:** clear the browser cache and SSH `known_hosts` entries for 10.0.10.1, 10.255.12.2 and
   2001:db8:0:100::1 on the client VMs (`ssh-keygen -R <address>`) if the routers will be rebuilt with new keys.
