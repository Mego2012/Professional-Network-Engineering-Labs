# Lab 02-02 — Addresses, CIDR, NAT and a First Segmentation

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-02-addresses-cidr-nat-segmentation` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 1 Fundamentals — how addresses decide what can reach what |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML, Packet Tracer (IPv4 parts) |
| Requirements | Cisco IOSv 15.9 (licensed CML image) or IOL-XE in CML-Free, or Packet Tracer ISR routers; two Linux end hosts (Ubuntu or Alpine, free); Python 3 for the CIDR tool |
| Exam mapping | CCST Cybersecurity 100-160 — 2.2 |
| Validation status | Static review — configs pass the repository linter; `cidr_practice.py` was executed here (Python 3.13); router output representative |

## 1. Objective

- Calculate network, broadcast, usable range, mask and wildcard for any **CIDR** prefix, and plan subnets of the
  right size (VLSM).
- Tell **public, private, documentation and special** IPv4 ranges apart and prove that **private addresses are not
  routed** on the "Internet".
- Configure **PAT** (NAT overload) for users and a **static NAT** that publishes one server port; read the NAT table.
- See why **NAT is not a firewall** and why **IPv6** (global addresses, usually no NAT) needs its own filtering.
- Build a first **segmentation** between a user subnet and a server subnet with matching IPv4 and IPv6 ACLs.
- Observe **MAC addresses** and OUIs, and change a MAC to show that a MAC identifies but does not authenticate.

## 2. Scenario

A small accounting office has one flat network where every PC can reach the file server on every port, and the
router forwards a whole server to the Internet. You redesign the addressing: a /24 for users, a right-sized /27 for
servers, PAT for outbound traffic, one published web port, an ACL between users and servers, and the same rules for
IPv6 because the provider has just enabled it.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Office edge router: NAT, ACLs, dual stack | IOSv 15.9 (CML/GNS3/EVE-NG) or IOL-XE (CML-Free); Packet Tracer ISR 4331 for the IPv4 tasks | 1 |
| ISP | Simulated provider + Internet host 198.51.100.100 (Loopback0) | IOSv 15.9 / IOL-XE | 1 |
| PC1 | User host | Ubuntu Desktop/Server 24.04 or Alpine Linux (CML `alpine` node) with `curl` | 1 |
| SRV1 | Web server | Ubuntu Server 24.04 or Alpine Linux with `python3` (`python3 -m http.server 80`) | 1 |

Four nodes fit CML-Free. IOSv is a licensed image (CML Personal/Enterprise); IOL-XE in CML-Free and Packet Tracer are
free alternatives.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.10.10.21/24<br/>2001:db8:10:10::21/64"] -- "Gi0/0 10.10.10.1/24<br/>2001:db8:10:10::1/64<br/>NAT inside, ACL in" --- R1["R1"]
    SRV1["SRV1<br/>10.10.20.10/27<br/>2001:db8:10:20::10/64"] -- "Gi0/2 10.10.20.1/27<br/>2001:db8:10:20::1/64<br/>NAT inside" --- R1
    R1 -- "Gi0/1 203.0.113.1/29<br/>2001:db8:ffff:1::1/64<br/>NAT outside, ACL in" --- ISP["ISP<br/>Gi0/0 203.0.113.2/29<br/>Lo0 198.51.100.100"]
```

Static NAT: `10.10.20.10:80` ↔ `203.0.113.5:80`. PAT: `10.10.10.0/24` and `10.10.20.0/27` → `203.0.113.1`.

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.10.10.1/24 | 2001:db8:10:10::1/64 | Users gateway |
| R1 | Gi0/2 | 10.10.20.1/27 | 2001:db8:10:20::1/64 | Servers gateway |
| R1 | Gi0/1 | 203.0.113.1/29 | 2001:db8:ffff:1::1/64 | To ISP (public side) |
| ISP | Gi0/0 | 203.0.113.2/29 | 2001:db8:ffff:1::2/64 | Provider |
| ISP | Lo0 | 198.51.100.100/32 | 2001:db8:5100::100/128 | "Internet host" |
| PC1 | eth0 | 10.10.10.21/24 | 2001:db8:10:10::21/64 | GW .1 / ::1 |
| SRV1 | eth0 | 10.10.20.10/27 | 2001:db8:10:20::10/64 | GW .1 / ::1 |

## 6. VLAN Table

Not applicable — segmentation in this lab uses two routed interfaces; VLAN-based segmentation (router-on-a-stick) is
Lab 02-07.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | Dual stack, PAT, static NAT, segmentation ACLs (IPv4 + IPv6), edge anti-spoofing ACL |
| [configs/final/ISP.cfg](configs/final/ISP.cfg) | Provider: no route to RFC 1918, IPv6 route to the customer /48 |
| [configs/pc1-netplan.yaml](configs/pc1-netplan.yaml) | PC1 static dual-stack addressing (adapt for SRV1) |
| [scripts/cidr_practice.py](scripts/cidr_practice.py) | `check`, `plan` (VLSM) and `quiz` for CIDR practice |

## 8. Implementation Steps

### Task 1 — CIDR on paper, then with the tool

1. By hand: for `10.10.20.0/27`, `192.168.1.77/22` and `203.0.113.5/29` write network, broadcast, usable range,
   hosts, mask, wildcard, and "private/public/documentation".
2. Check: `python3 cidr_practice.py check 10.10.20.0/27 192.168.1.77/22 203.0.113.5/29 10.10.10.255/24`.
3. Plan: the office needs 200 users, 25 servers, 10 management devices, 5 DMZ hosts inside `10.10.0.0/22`:
   `python3 cidr_practice.py plan 10.10.0.0/22 USERS=200 SERVERS=25 MGMT=10 DMZ=5`. Why is a /24 for 25 servers a
   security problem as well as a waste? (More addresses where an attacker can hide; a broader ACL scope.)
4. `python3 cidr_practice.py quiz --count 5` until you score 10/10.

### Task 2 — Build without NAT and prove private addresses are not routed

Configure only interfaces and routes (the first parts of the final configs, no NAT/ACL lines). From PC1:
`ping 198.51.100.100` fails. On ISP: `debug ip icmp` / `show ip route 10.10.10.0` — the echo **arrives** with source
10.10.10.21, but ISP has no route back to 10.0.0.0/8. That is exactly what happens on the real Internet.

### Task 3 — PAT for outbound traffic

Add `ip nat inside`/`outside`, `NAT-INSIDE` and the `overload` line. From PC1 `ping 198.51.100.100` and
`curl -m 3 http://198.51.100.100/` (it fails at TCP level — ISP runs no web server — but creates translations).
On R1: `show ip nat translations` — many inside local addresses share **one** inside global, separated by port.

### Task 4 — Publish one server port with static NAT

Start a web server on SRV1 (`sudo python3 -m http.server 80`). Add the static NAT line. From ISP:
`telnet 203.0.113.5 80` (type `GET / HTTP/1.0` and Enter twice) — the page arrives. `telnet 203.0.113.5 22` fails:
only TCP 80 is mapped. Compare with a full static NAT (`ip nat inside source static 10.10.20.10 203.0.113.5`): every
port of SRV1 would be exposed — NAT publishes, it does not protect.

### Task 5 — Edge filtering (anti-spoofing)

Apply `INTERNET-IN`. Simulate a spoofed private source arriving from the Internet: on ISP add
`interface Loopback99` / `ip address 10.99.99.99 255.255.255.255`, then `ping 203.0.113.1 source Loopback99`.
On R1, `show access-lists INTERNET-IN` shows the first line's counter increase.

### Task 6 — Segmentation between users and servers (IPv4 and IPv6)

1. Before the ACL: from PC1 `nc -zv 10.10.20.10 22` succeeds if SSH runs on SRV1 — users can reach admin ports.
2. Apply `USERS-TO-SERVERS` inbound on Gi0/0. Retest: web and ping work, SSH is denied and logged.
3. Now test IPv6 **without** the IPv6 ACL: `nc -zv 2001:db8:10:20::10 22` — still open. That is the **IPv6 bypass**.
4. Apply `USERS-TO-SERVERS-V6` and retest. From ISP, `ping 2001:db8:10:20::10` works — IPv6 has no NAT here, the
   server's global address is directly reachable; write the inbound IPv6 rule you would add on Gi0/1.

### Task 7 — MAC addresses

On PC1 `ip link show eth0`; on R1 `show arp` and `show ipv6 neighbors`. Look up the first three bytes (OUI) — in a
VM they belong to the hypervisor vendor. Change the MAC on PC1:
`sudo ip link set eth0 down && sudo ip link set eth0 address 02:00:00:aa:bb:cc && sudo ip link set eth0 up`, ping R1,
and `show arp` again: R1 simply accepts the new MAC for the same IP. Restore the MAC afterwards.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| PAT | `show ip nat translations` | Inside local 10.10.10.21:port ↔ inside global 203.0.113.1:port |
| Static NAT | `show ip nat translations \| include 203.0.113.5` | `tcp 203.0.113.5:80 10.10.20.10:80` |
| NAT counters | `show ip nat statistics` | Hits increase; inside/outside interfaces listed correctly |
| Segmentation v4 | `show access-lists USERS-TO-SERVERS` | Counters on permit www and on deny line after an SSH attempt |
| Segmentation v6 | `show ipv6 access-list USERS-TO-SERVERS-V6` | Same pattern for IPv6 |
| Anti-spoofing | `show access-lists INTERNET-IN` | First line counter after the spoofed ping |
| No private routing | ISP `show ip route 10.10.10.0` | `% Network not in table` |

### Success criteria (measurable)

- [ ] 10/10 in the quiz; VLSM plan produced for the four segments.
- [ ] PC1 reaches 198.51.100.100 only after PAT; translation table shows the shared global address.
- [ ] From ISP: TCP 80 to 203.0.113.5 works, every other port fails.
- [ ] SSH from PC1 to SRV1 is blocked over **both** IPv4 and IPv6; web works over both.
- [ ] The MAC change is visible in R1's ARP table within one ping.

## 10. Expected Output

`cidr_practice.py` (executed here):

```text
10.10.20.0/27
  network      10.10.20.0/27   (private (RFC 1918))
  mask         255.255.255.224   wildcard 0.0.0.31
  broadcast    10.10.20.31
  usable       10.10.20.1 - 10.10.20.30   (30 hosts)
VLSM plan inside 10.10.0.0/22
  USERS      needs  200 -> 10.10.0.0/24  (usable 254)
  SERVERS    needs   25 -> 10.10.1.0/27  (usable 30)
  MGMT       needs   10 -> 10.10.1.32/28  (usable 14)
  DMZ        needs    5 -> 10.10.1.48/29  (usable 6)
```

Representative router output:

```text
R1# show ip nat translations
Pro Inside global       Inside local        Outside local        Outside global
icmp 203.0.113.1:3      10.10.10.21:3       198.51.100.100:3     198.51.100.100:3
tcp 203.0.113.5:80      10.10.20.10:80      ---                  ---
tcp 203.0.113.5:80      10.10.20.10:80      203.0.113.2:52011    203.0.113.2:52011

R1# show access-lists USERS-TO-SERVERS
Extended IP access list USERS-TO-SERVERS
    10 permit tcp 10.10.10.0 0.0.0.255 host 10.10.20.10 eq www (14 matches)
    20 permit tcp 10.10.10.0 0.0.0.255 host 10.10.20.10 eq 443
    30 permit icmp 10.10.10.0 0.0.0.255 10.10.20.0 0.0.0.31 echo (5 matches)
    40 deny ip 10.10.10.0 0.0.0.255 10.10.20.0 0.0.0.31 log (2 matches)
    50 permit ip 10.10.10.0 0.0.0.255 any (9 matches)
```

## 11. Troubleshooting Scenarios

**Fault 1 — "PAT is configured but nothing is translated".** Break it: swap `ip nat inside` and `ip nat outside`.
Symptom: `show ip nat statistics` shows the wrong interfaces and no hits. Fix: inside on Gi0/0/Gi0/2, outside on Gi0/1.

**Fault 2 — servers cannot reach the Internet.** Break it: in `NAT-INSIDE` replace the server line with
`permit 10.10.20.0 0.0.0.224` (the last octet of the subnet mask typed as a wildcard). Symptom: SRV1 has no translations. Fix: wildcard
`0.0.0.31`. Use `cidr_practice.py check 10.10.20.0/27` to get the wildcard.

**Fault 3 — users lose the Internet after the segmentation ACL.** Break it: remove the last line
`permit ip 10.10.10.0 0.0.0.255 any`. Root cause: implicit `deny any` at the end of every ACL. Fix: restore it.

**Fault 4 — the published server is unreachable after `INTERNET-IN`.** Break it: put `deny ip any any log` above the
`permit tcp any host 203.0.113.5 eq www` line (with sequence numbers). Root cause: first match wins. Fix: order.

## 12. Final Solution

R1 ([configs/final/R1.cfg](configs/final/R1.cfg)) uses a /24 for users and a /27 for servers, PATs both to
203.0.113.1, publishes only TCP 80 of SRV1 as 203.0.113.5, drops spoofed private sources at the edge and limits users
to web and ping towards servers with identical IPv4 and IPv6 ACLs. ISP ([configs/final/ISP.cfg](configs/final/ISP.cfg))
has no route to private space and routes the customer's IPv6 /48 directly.

## 13. Lessons Learned

- Prefix length is a security decision: right-sized subnets make tighter ACLs.
- Private addresses need NAT to reach the Internet; a private *source* arriving from the Internet is spoofed.
- NAT hides and publishes; it does not inspect. Static NAT of a whole host exposes every port.
- Every IPv4 control needs an IPv6 twin on a dual-stack network.
- MAC addresses are easily changed — never use them alone as proof of identity.

## 14. Cleanup and Reset

1. R1 and ISP: `write erase` and `reload`, or delete the nodes/project in the emulator.
2. PC1: restore the original MAC (`ip link set eth0 address <original>`) and remove `/etc/netplan/60-lab.yaml`.
3. SRV1: stop the Python web server (Ctrl+C).
