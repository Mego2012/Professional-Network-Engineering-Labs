# Lab 14-05 — Internet Edge Protection: Object-Group iACL, IPv6 Traffic Filter and a Tuned Dual-Stack CoPP Policy

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-05-edge-iacl-ipv6-copp-tuning` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | 3 × Catalyst 8000V 17.x (CML reference image; IOL-XE on CML-Free), Ubuntu with hping3/nmap (free). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.2.a ACLs, 5.2.b CoPP |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Model the router's own addresses, bogons, peers and services as object-groups and build an infrastructure ACL from them.
- Write an IPv6 traffic filter that protects the router but keeps neighbor discovery and PMTUD working, and explain the IPv6 implicit rules.
- Inventory what really reaches the control plane before writing CoPP, then build a dual-stack CoPP policy with undesirable, routing, management, ND, ICMP and default classes.
- Generate floods with hping3, read per-class counters, and tune police rates from measurements instead of guesses.
- Use GTSM and a `ttl eq 255` classification so that spoofed BGP packets cannot use the routing class.

## 2. Scenario

The company's Internet edge R1 runs eBGP over IPv4 and IPv6 with its provider and OSPF inside. A
scanner on the Internet repeatedly hits the router's own address, and a recent SYN flood to TCP 179
with the provider's address spoofed as the source made the BGP session flap. You must harden the
edge so that only the intended protocols can reach R1, transit to 192.0.2.0/24 and 2001:db8::/48 keeps
working, and the control plane survives floods.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | Internet edge, AS 65001 | Catalyst 8000V 17.x (CML reference); CML-Free: IOL-XE | 1 |
| ISP | Provider, AS 64500 | Catalyst 8000V 17.x; CML-Free: IOL-XE | 1 |
| R2 | Internal router, NTP master, public LAN | Catalyst 8000V 17.x; CML-Free: IOL-XE | 1 |
| INET | Internet host and traffic generator | Ubuntu 22.04/24.04 with `hping3`, `nmap`, `tcpdump` (free) | 1 |

> CPU readings on virtual routers depend on the host. Compare counters and relative changes, not absolute CPU numbers.

## 4. Topology

```mermaid
flowchart LR
    INET["INET<br/>198.51.100.10<br/>2001:db8:ffff:2::10"] -- "198.51.100.0/24<br/>2001:db8:ffff:2::/64" --- ISP["ISP AS 64500<br/>Gi2 198.51.100.1<br/>Gi1 203.0.113.2"]
    ISP -- "Gi1 — 203.0.113.0/30, 2001:db8:ffff:1::/64 — Gi1<br/>eBGP v4+v6, MD5, GTSM" --- R1["R1 AS 65001<br/>Gi1 203.0.113.1 (OUTSIDE-IN, OUTSIDE6-IN)<br/>Lo0 10.0.0.1"]
    R1 -- "Gi2 — 10.255.0.0/30, 2001:db8:ffff:3::/64 — Gi1<br/>OSPF area 0" --- R2["R2<br/>Lo0 10.0.0.2 (NTP)<br/>Lo2 192.0.2.1/24, 2001:db8:0:2::1/64"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 |
| R1 | Gi1 | 203.0.113.1/30 | 2001:db8:ffff:1::1/64 |
| R1 | Gi2 | 10.255.0.1/30 | 2001:db8:ffff:3::1/64 |
| ISP | Lo0 | 203.0.113.254/32 | — |
| ISP | Gi1 | 203.0.113.2/30 | 2001:db8:ffff:1::2/64 |
| ISP | Gi2 | 198.51.100.1/24 | 2001:db8:ffff:2::1/64 |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 |
| R2 | Lo2 | 192.0.2.1/24 | 2001:db8:0:2::1/64 |
| R2 | Gi1 | 10.255.0.2/30 | 2001:db8:ffff:3::2/64 |
| INET | eth0 | 198.51.100.10/24 gw .1 | 2001:db8:ffff:2::10/64 gw ::1 |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

## 8. Implementation Steps

**Task 1 — Build the routing baseline.** Apply the addressing, OSPF, static IPv6 routes and BGP from the
configs **without** OUTSIDE-IN, OUTSIDE6-IN and CoPP. Verify `show bgp ipv4 unicast summary`,
`show bgp ipv6 unicast summary`, `show ip ospf neighbor`, and from INET `ping 192.0.2.1` and
`ping 2001:db8:0:2::1`. Include `neighbor ... ttl-security hops 1` and the MD5 `password` on both sides.

**Task 2 — Inventory punted traffic.** Before writing filters, find out what reaches R1 itself:

```text
R1# show ip traffic | include Rcvd|bad|ttl
R1# show ipv6 traffic
R1# show platform software infrastructure punt    ! Cat8000v; output layout differs per release
```

From INET run `sudo nmap -sS -p 1-1024 203.0.113.1` and `sudo nmap -6 -sS -p 1-1024 2001:db8:ffff:1::1`.
List every open port and every protocol R1 must legitimately receive (BGP from 203.0.113.2/2001:db8:ffff:1::2,
OSPF from 10.255.0.2, SSH and NTP from inside, ICMP and ND). This list is the design input for Tasks 3–5.

**Task 3 — Object-groups and the IPv4 iACL.** Create `R1-INFRA`, `ISP-PEER`, `BOGONS-V4` and
`BGP-SESSION` (see R1.cfg), then:

```text
ip access-list extended OUTSIDE-IN
 10 deny   ip object-group BOGONS-V4 any log
 20 permit object-group BGP-SESSION object-group ISP-PEER object-group R1-INFRA
 30 permit icmp any object-group R1-INFRA echo
 40 permit icmp any object-group R1-INFRA echo-reply
 50 permit icmp any object-group R1-INFRA ttl-exceeded
 60 permit icmp any object-group R1-INFRA unreachable
 70 deny   ip any object-group R1-INFRA log
 80 permit ip any 192.0.2.0 0.0.0.255
 90 deny   ip any any log
interface GigabitEthernet1
 ip access-group OUTSIDE-IN in
```

Re-run the nmap scan: only ICMP should answer; BGP stays up. Add a new infrastructure address later by
editing only the object-group (`object-group network R1-INFRA` → `host 10.0.0.11`) and observe that the ACL
text does not change (`show object-group R1-INFRA`).

**Task 4 — IPv6 traffic filter.**

```text
ipv6 access-list OUTSIDE6-IN
 sequence 10 deny ipv6 2001:DB8::/48 any log
 sequence 20 permit tcp host 2001:DB8:FFFF:1::2 host 2001:DB8:FFFF:1::1 eq bgp
 sequence 30 permit tcp host 2001:DB8:FFFF:1::2 eq bgp host 2001:DB8:FFFF:1::1
 sequence 40 permit icmp any any nd-ns
 sequence 50 permit icmp any any nd-na
 sequence 60 permit icmp any any packet-too-big
 sequence 70 permit icmp any host 2001:DB8:FFFF:1::1 echo-request
 sequence 80 permit icmp any host 2001:DB8:FFFF:1::1 echo-reply
 sequence 90 deny ipv6 any host 2001:DB8:FFFF:1::1 log
 sequence 100 permit ipv6 any 2001:DB8::/48
 sequence 110 deny ipv6 any any log
interface GigabitEthernet1
 ipv6 traffic-filter OUTSIDE6-IN in
```

Every IPv6 ACL ends with implicit `permit icmp any any nd-na`, `permit icmp any any nd-ns` and `deny ipv6 any any`.
An explicit final `deny ipv6 any any log` overrides the implicit ND permits, which is why lines 40/50 are explicit.
Test: `clear ipv6 neighbors` on R1, wait, and confirm the IPv6 BGP session stays up; from INET `ping 2001:db8:0:2::1` works.

**Task 5 — Dual-stack CoPP.** Create the classification ACLs (COPP4-*, COPP6-*), the class-maps (match-any so one
class can hold an IPv4 and an IPv6 ACL) and the policy:

```text
policy-map COPP-EDGE
 class COPP-UNDESIRABLE
  drop
 class COPP-ROUTING
  police 1000000 conform-action transmit exceed-action transmit
 class COPP-MGMT
  police 500000 conform-action transmit exceed-action transmit
 class COPP-IPV6-ND
  police 64000 conform-action transmit exceed-action drop
 class COPP-ICMP
  police 64000 conform-action transmit exceed-action drop
 class class-default
  police 128000 conform-action transmit exceed-action drop
control-plane
 service-policy input COPP-EDGE
```

Class order matters: COPP-IPV6-ND is evaluated before COPP-ICMP, otherwise ND would share the ICMP budget.
Routing and management start in monitor mode (exceed → transmit).

**Task 6 — Baseline the counters.** `clear control-plane *` is not available everywhere; instead record
`show policy-map control-plane` twice, 60 s apart, with no attack running. Fill a table: class, packets/60 s,
peak bps. These are your normal rates.

**Task 7 — Spoofed BGP flood, before and after TTL classification.**

1. Temporarily remove `ttl eq 255` from lines 10/20 of COPP4-ROUTING.
2. From INET: `sudo hping3 -S -p 179 -a 203.0.113.2 -i u200 203.0.113.1` (spoofed peer source, ~5000 pps).
   The packets pass OUTSIDE-IN line 20 (the source is the peer) and fill COPP-ROUTING. Watch `show policy-map control-plane input class COPP-ROUTING`, `show processes cpu sorted` and `show bgp ipv4 unicast summary`.
3. Restore `ttl eq 255`. The flood arrives with TTL ≤ 63 (INET is two hops away), no longer matches the routing class and is policed in class-default, while the real session (GTSM sends TTL 255) keeps its class. Confirm with `show ip bgp neighbors 203.0.113.2 | include TTL|hops`.

**Task 8 — ICMP and ND floods and tuning.**

- `sudo hping3 -1 -i u500 203.0.113.1` → COPP-ICMP exceeded counter rises; the rest of the classes are unaffected.
- `sudo ping -6 -f 2001:db8:ffff:1::1` → COPP-ICMP (IPv6 ACL) drops.
- Compare the drop rate with your baseline from Task 6. If normal ICMP (e.g. traceroute from the NOC) exceeds 64 kbps in your baseline, raise the rate; if routing never exceeds 50 kbps, plan to set its exceed action to drop at 10 × baseline. Write the tuned values into your change record.

**Task 9 — Undesirable and fragments.** From INET, `sudo hping3 -f -d 2000 -1 -c 5 203.0.113.1` (fragmented ICMP)
and `telnet 203.0.113.1`. Note that the iACL may drop the telnet before CoPP sees it; fragments that pass the
iACL land in COPP-UNDESIRABLE and are dropped.

## 9. Verification

| Command | What it proves |
|---|---|
| `show object-group` | Group contents used by the ACL |
| `show ip access-lists OUTSIDE-IN` | Hits on bogons, BGP permit, infra deny, transit permit |
| `show ipv6 access-list OUTSIDE6-IN` | ND and BGP permits counting, infra deny counting |
| `show ipv6 neighbors GigabitEthernet1` | ND still resolves the ISP (REACH/STALE) |
| `show bgp ipv4 unicast summary` / `show bgp ipv6 unicast summary` | Sessions stay Established during floods |
| `show ip bgp neighbors 203.0.113.2 \| include TTL\|hops` | GTSM active, min TTL 254 |
| `show policy-map control-plane` | Per-class conformed/exceeded/drop counters |
| `show processes cpu sorted` | CPU under flood with and without classification |

## 10. Expected Output

Representative output:

```text
R1# show ip access-lists OUTSIDE-IN
Extended IP access list OUTSIDE-IN
    10 deny ip object-group BOGONS-V4 any log (31 matches)
    20 permit object-group BGP-SESSION object-group ISP-PEER object-group R1-INFRA (912 matches)
    30 permit icmp any object-group R1-INFRA echo (2044 matches)
    ...
    70 deny ip any object-group R1-INFRA log (1987 matches)
    80 permit ip any 192.0.2.0 0.0.0.255 (64 matches)
    90 deny ip any any log
```

```text
R1# show policy-map control-plane input class class-default
 Control Plane
  Service-policy input: COPP-EDGE
    Class-map: class-default (match-any)
      412977 packets, 24778620 bytes
      5 minute offered rate 2390000 bps, drop rate 2260000 bps
      Match: any
      police:
          cir 128000 bps, bc 4000 bytes
        conformed 21330 packets, 1279800 bytes; actions:
          transmit
        exceeded 391647 packets, 23498820 bytes; actions:
          drop
```

```text
R1# show bgp ipv4 unicast summary | begin Neighbor
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
203.0.113.2     4        64500     214     209       12    0    0 03:11:42        2
```

## 11. Troubleshooting Scenarios

**Fault A — IPv6 BGP drops a few minutes after the filter**

- *Break it:* remove sequences 40 and 50 from OUTSIDE6-IN (keep the explicit final deny).
- *Symptoms:* IPv6 BGP goes Idle/Active after the neighbor cache entry expires; IPv4 is fine.
- *Diagnose:* `show ipv6 neighbors` → INCMP for 2001:db8:ffff:1::2; deny counters on sequence 110 rise.
- *Root cause:* the explicit `deny ipv6 any any log` replaces the implicit ND permits.
- *Fix:* explicit `nd-ns` / `nd-na` permits above the final deny.

**Fault B — BGP flaps during a scan although the iACL "permits only the peer"**

- *Break it:* remove `ttl eq 255` from COPP4-ROUTING and set its exceed action to `drop` at 32 kbps.
- *Symptoms:* during the spoofed SYN flood, keepalives are dropped and the session resets with hold-timer expiry.
- *Diagnose:* `show policy-map control-plane input class COPP-ROUTING` exceeded counter; `show ip bgp neighbors | include Last reset`.
- *Root cause:* the flood shares the routing class with the real peer.
- *Fix:* classify on TTL 255 (GTSM), keep routing in monitor mode until measured.

**Fault C — Transit to 192.0.2.0/24 blocked**

- *Break it:* a colleague "tightens" the list with `65 deny ip any 192.0.0.0 0.0.255.255 log`.
- *Symptoms:* INET can no longer reach 192.0.2.1; BGP and ICMP to R1 still work.
- *Diagnose:* `show ip access-lists OUTSIDE-IN` — line 65 counts, line 80 stays at zero; first match wins.
- *Fix:* `no 65`; keep the order bogons → infra permits → infra deny → transit → deny all.

**Fault D — Object-group change has no effect**

- *Break it:* add the new loopback 10.0.0.11 to `BOGONS-V4` instead of `R1-INFRA`.
- *Symptoms:* traffic to 10.0.0.11 from the Internet is not caught by the infra deny line (it falls to the final deny instead, so the infra counter misleads you during an audit).
- *Diagnose:* `show object-group R1-INFRA`; `show ip access-lists OUTSIDE-IN | include 70`.
- *Fix:* put addresses in the group that matches their role.

## 12. Final Solution

R1 filters inbound IPv4 with OUTSIDE-IN (object-groups: bogons denied, BGP only from the peer, limited ICMP to
infrastructure, everything else to R1 denied, transit to 192.0.2.0/24 permitted) and IPv6 with OUTSIDE6-IN (own
prefix spoofing denied, BGP from the peer, ND/PMTUD permitted, transit to 2001:db8::/48). COPP-EDGE drops telnet,
TFTP and fragments, monitors routing (TTL 255 only) and management, polices ND, ICMP and class-default. GTSM and MD5
protect both BGP sessions. Configs: [R1](configs/final/R1.cfg) · [ISP](configs/final/ISP.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- Inventory punted traffic before writing CoPP; unknown protocols end up in class-default.
- Object-groups separate *what the policy is* (ACL) from *which addresses it applies to* (groups).
- IPv6 filters must permit ND explicitly when they end with an explicit deny.
- An ACL that trusts a source address can be fooled by spoofing; TTL security (GTSM) cannot be spoofed from afar.
- Tune police rates from measured baselines and keep critical classes in monitor mode until you have data.

> **ملاحظة:** قائمة IPv6 التي تنتهي بـ deny صريح تلغي سماح ND الضمني، لذلك يجب السماح بـ nd-ns و nd-na صراحة.

## 14. Cleanup and Reset

1. `control-plane` → `no service-policy input COPP-EDGE`; remove the policy-map, class-maps and COPP ACLs.
2. `interface GigabitEthernet1` → `no ip access-group OUTSIDE-IN in`, `no ipv6 traffic-filter OUTSIDE6-IN in`; delete the ACLs and object-groups.
3. Stop all hping3/nmap processes on INET.
4. Full reset: `write erase` + `reload` without saving on R1, ISP and R2. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-05-edge-iacl-ipv6-copp-tuning --replace`. CML: Stop → Wipe → Delete.
