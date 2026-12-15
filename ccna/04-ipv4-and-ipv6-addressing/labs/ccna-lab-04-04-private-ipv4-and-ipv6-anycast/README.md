# Lab 04-04 — Private IPv4 Address Planning and IPv6 Anycast Fundamentals

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-04-04-private-ipv4-and-ipv6-anycast` |
| Track / Module | CCNA — [04 IPv4 and IPv6 Addressing](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (5 nodes: fits CML-Free) |
| Requirements | 4 x Cisco IOSv 15.9 (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS/Linux host — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.7, 1.9.b |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Recognise the three RFC 1918 private blocks and tell them apart from look-alike ranges (172.32/16, 100.64/10 shared address space, 169.254/16 link-local, RFC 5737 documentation ranges).
- Number a small network from all three private blocks and verify the masks on the routers.
- Prove that private source addresses are neither routed nor accepted on the provider side, then make Internet access work with PAT.
- Configure one IPv6 **anycast** address on two routers, see how IOS flags it, and prove which instance answers a client.
- Show that an anycast service keeps working for the client when the preferred instance disappears.

## 2. Scenario

A new branch office is being set up. The network team wants internal links numbered from private space, a
public address only on the ISP link, and an internal name service that is reachable at **one** IPv6 address no
matter which of two servers is alive. The two "servers" are simulated by loopbacks on R2 and R3.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Office edge router, PAT, anycast route selection | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2, R3 | Anycast instances A and B | Cisco IOSv 15.9 | ISR 4331 | 2 |
| ISP | Simulated provider with a bogon filter | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC1 | Office host | Debian/Ubuntu container (python3) or VPCS | PC-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x4 — licensed Cisco images included with CML; CML-Free substitutes IOL. 5 nodes fit CML-Free.
- Host: a Linux container (free) gives you `python3` for Task 1; VPCS (free) is enough for every other task.
- Packet Tracer 8.x (free) supports RFC 1918 addressing, PAT and IPv6 static routes. Check that your PT release
  accepts `ipv6 address ... anycast`; if it does not, do Task 5 in an emulator.
- **Packet Tracer interface mapping:** an ISR 4331 has `Gi0/0/0`–`Gi0/0/2`; add an NIM or use a 2911 (`Gi0/0`–`Gi0/2`) and put the ISP link on a fourth port.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.11/24<br/>2001:db8:0:10::11/64"] -- "eth0 — Gi0/0<br/>10.0.10.0/24" --- R1["R1<br/>PAT inside→outside"]
    R1 -- "Gi0/1 .1 — .2 Gi0/1<br/>172.16.12.0/30<br/>2001:db8:ffff:12::/64" --- R2["R2<br/>Lo53 2001:db8:53::53/128 anycast"]
    R1 -- "Gi0/2 .1 — .2 Gi0/1<br/>192.168.13.0/30<br/>2001:db8:ffff:13::/64" --- R3["R3<br/>Lo53 2001:db8:53::53/128 anycast"]
    R1 -- "Gi0/3 .1 — .2 Gi0/0<br/>203.0.113.0/30 (public)" --- ISP["ISP<br/>Lo0 198.51.100.1<br/>ACL BOGONS-IN"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Address class | Description |
|---|---|---|---|---|---|
| PC1 | eth0 | 10.0.10.11/24 gw 10.0.10.1 | 2001:db8:0:10::11/64 gw 2001:db8:0:10::1 | RFC 1918 10/8 | Office host |
| R1 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64, fe80::1 | RFC 1918 10/8 | LAN gateway, NAT inside |
| R1 | Gi0/1 | 172.16.12.1/30 | 2001:db8:ffff:12::1/64 | RFC 1918 172.16/12 | To R2, NAT inside |
| R1 | Gi0/2 | 192.168.13.1/30 | 2001:db8:ffff:13::1/64 | RFC 1918 192.168/16 | To R3, NAT inside |
| R1 | Gi0/3 | 203.0.113.1/30 | — | Public (documentation) | To ISP, NAT outside |
| R2 | Gi0/1 | 172.16.12.2/30 | 2001:db8:ffff:12::2/64 | RFC 1918 | To R1 |
| R2 | Lo53 | — | 2001:db8:53::53/128 **anycast** | — | Service instance A |
| R3 | Gi0/1 | 192.168.13.2/30 | 2001:db8:ffff:13::2/64 | RFC 1918 | To R1 |
| R3 | Lo53 | — | 2001:db8:53::53/128 **anycast** | — | Service instance B |
| ISP | Gi0/0 | 203.0.113.2/30 | — | Public (documentation) | Customer link |
| ISP | Lo0 | 198.51.100.1/32 | — | Public (documentation) | Simulated Internet server |

## 6. VLAN Table

Not applicable — all links are routed point-to-point or single-host segments; this lab has no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Classify addresses (pen and paper, then prove it)**

Mark each address *RFC 1918 private*, *public*, or *special (name the range)*:

`10.255.255.254`, `11.0.0.1`, `172.15.255.254`, `172.16.0.1`, `172.31.255.254`, `172.32.0.1`,
`192.168.255.1`, `192.169.0.1`, `100.64.1.1`, `169.254.10.10`, `192.0.2.10`, `198.51.100.1`.

Check your answers on PC1 (Linux) with Python's `ipaddress` module. Note that the RFC 1918 test is a membership
test of the three blocks — Python's `is_private` is broader (it also returns *True* for documentation and some
other special ranges), so it is printed separately for comparison:

```bash
python3 - <<'PY'
import ipaddress
rfc1918 = [ipaddress.ip_network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")]
for a in ("10.255.255.254 11.0.0.1 172.15.255.254 172.16.0.1 172.31.255.254 172.32.0.1 "
          "192.168.255.1 192.169.0.1 100.64.1.1 169.254.10.10 192.0.2.10 198.51.100.1").split():
    ip = ipaddress.ip_address(a)
    print(f"{a:16} RFC1918={any(ip in n for n in rfc1918)!s:5}  is_private={ip.is_private}")
PY
```

The acceptance criterion is that your paper answers match the `RFC1918` column exactly, and you can name the
special range for each *False* row that is not public (100.64.0.0/10 shared address space, 169.254.0.0/16
link-local, 192.0.2.0/24 and 198.51.100.0/24 documentation).

**Task 2 — Address the routers and host**

Apply the IPv4 and IPv6 addresses from section 5. Example for R1:

```text
R1(config)# ipv6 unicast-routing
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ip address 172.16.12.1 255.255.255.252
R1(config-if)# ipv6 address 2001:db8:ffff:12::1/64
R1(config-if)# no shutdown
```

Configure the ISP router exactly as in [ISP.cfg](configs/final/ISP.cfg): it has no route to any RFC 1918 network
and drops private sources arriving from customers (`BOGONS-IN`). On R1 add `ip route 0.0.0.0 0.0.0.0 203.0.113.2`.
On R2 and R3 add the return routes from their final configs.

PC1 (Linux):

```bash
sudo ip addr add 10.0.10.11/24 dev eth0 && sudo ip route add default via 10.0.10.1
sudo ip -6 addr add 2001:db8:0:10::11/64 dev eth0 && sudo ip -6 route add default via 2001:db8:0:10::1
```

(VPCS: `ip 10.0.10.11/24 10.0.10.1` and `ip 2001:db8:0:10::11/64`.)

**Task 3 — Prove that private addresses stop at the provider edge**

From PC1 `ping 198.51.100.1` — it fails. Find out where:

```text
R1# show ip route 198.51.100.1          ! R1 forwards it with the default route
ISP# show access-lists BOGONS-IN         ! line 10 counts the packets from 10.0.10.11
ISP# show ip route 10.0.10.11            ! "% Network not in table" - even without the ACL no reply could return
```

Write down the two independent reasons the ping fails (inbound bogon filtering, and no return route on the
Internet for private space) and why both exist (thousands of organisations reuse the same private blocks).

**Task 4 — Translate private to public with PAT**

```text
R1(config)# ip access-list standard NAT-PRIVATE
R1(config-std-nacl)# permit 10.0.0.0 0.255.255.255
R1(config-std-nacl)# permit 172.16.0.0 0.15.255.255
R1(config-std-nacl)# permit 192.168.0.0 0.0.255.255
R1(config)# interface range GigabitEthernet0/0 - 2
R1(config-if-range)# ip nat inside
R1(config)# interface GigabitEthernet0/3
R1(config-if)# ip nat outside
R1(config)# ip nat inside source list NAT-PRIVATE interface GigabitEthernet0/3 overload
```

Repeat the ping from PC1 and from R2 (`ping 198.51.100.1 source 172.16.12.2` needs a default route on R2;
add `ip route 0.0.0.0 0.0.0.0 172.16.12.1` temporarily). Check `show ip nat translations` — every private source
appears as 203.0.113.1 on the outside. The wildcard `0.15.255.255` in line 2 is the exact 172.16.0.0/12 block;
compare it with Task 1.

**Task 5 — One IPv6 address, two routers: anycast**

On **both** R2 and R3:

```text
R2(config)# ipv6 unicast-routing
R2(config)# interface Loopback53
R2(config-if)# ipv6 address 2001:db8:53::53/128 anycast
```

Check `show ipv6 interface Loopback53` on each: the address carries the `[ANY]` flag. Anycast addresses use
ordinary unicast format — only the configuration tells the router not to run Duplicate Address Detection on it
and to treat it as shared.

On R1, make R2 the preferred instance and R3 a backup:

```text
R1(config)# ipv6 route 2001:db8:53::53/128 2001:db8:ffff:12::2
R1(config)# ipv6 route 2001:db8:53::53/128 2001:db8:ffff:13::2 5
```

**Task 6 — Which instance answered?**

Clear the counters on R2 and R3 (`clear ipv6 traffic`), ping the anycast address five times from PC1
(`ping -6 -c 5 2001:db8:53::53`), and compare `show ipv6 traffic | include echo` on R2 and R3. Only R2's
*echo request* counter grows; the reply source is still 2001:db8:53::53, so the client cannot tell which router
answered.

Now fail instance A: `R1(config)# interface GigabitEthernet0/1` → `shutdown`. Check `show ipv6 route
2001:db8:53::53` on R1 (next hop 2001:db8:ffff:13::2, distance 5), clear the counters again and repeat the pings:
the requests now arrive at R3 and the client still uses the same address. Bring Gi0/1 back with `no shutdown`.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| Python classification script | PC1 | Your RFC 1918 classification is correct; `is_private` is broader than RFC 1918 |
| `show ip interface brief` | R1 | Each internal link uses a different RFC 1918 block; only Gi0/3 is public |
| `show access-lists BOGONS-IN` | ISP | Private sources from the customer are dropped before NAT is configured |
| `show ip route 10.0.10.11` | ISP | The provider has no route back to private space |
| `show ip nat translations` | R1 | Private inside addresses map to 203.0.113.1 with unique ports |
| `show ipv6 interface Loopback53` | R2, R3 | The same address is configured on both, flagged `[ANY]` |
| `show ipv6 route 2001:db8:53::53` | R1 | Preferred next hop via R2; via R3 (AD 5) when R2's link is down |
| `show ipv6 traffic \| include echo` | R2, R3 | Which anycast instance actually received the client's requests |

## 10. Expected Output

Representative output (counters will differ).

```text
PC1$ python3 - <<'PY' ... PY        # the Task 1 script
10.255.255.254   RFC1918=True   is_private=True
11.0.0.1         RFC1918=False  is_private=False
172.15.255.254   RFC1918=False  is_private=False
172.16.0.1       RFC1918=True   is_private=True
172.31.255.254   RFC1918=True   is_private=True
172.32.0.1       RFC1918=False  is_private=False
192.168.255.1    RFC1918=True   is_private=True
192.169.0.1      RFC1918=False  is_private=False
100.64.1.1       RFC1918=False  is_private=False
169.254.10.10    RFC1918=False  is_private=True
192.0.2.10       RFC1918=False  is_private=True
198.51.100.1     RFC1918=False  is_private=True
```

```text
ISP# show access-lists BOGONS-IN
Extended IP access list BOGONS-IN
    10 deny ip 10.0.0.0 0.255.255.255 any (5 matches)
    20 deny ip 172.16.0.0 0.15.255.255 any
    30 deny ip 192.168.0.0 0.0.255.255 any
    100 permit ip any any (10 matches)

R1# show ip nat translations
Pro Inside global      Inside local       Outside local      Outside global
icmp 203.0.113.1:1     10.0.10.11:1       198.51.100.1:1     198.51.100.1:1
icmp 203.0.113.1:2     172.16.12.2:2      198.51.100.1:2     198.51.100.1:2
```

```text
R2# show ipv6 interface Loopback53
Loopback53 is up, line protocol is up
  IPv6 is enabled, link-local address is FE80::5200:FF:FE02:0
  No Virtual link-local address(es):
  Global unicast address(es):
    2001:DB8:53::53, subnet is 2001:DB8:53::53/128 [ANY]
  Joined group address(es):
    FF02::1
    FF02::2
    FF02::1:FF00:53
    FF02::1:FF02:0
```

```text
R1# show ipv6 route 2001:db8:53::53
Routing entry for 2001:DB8:53::53/128
  Known via "static", distance 1, metric 0
  Route count is 1/1, share count 0
  Routing paths:
    2001:DB8:FFFF:12::2
      Last updated 00:03:12 ago

R2# show ipv6 traffic | include echo
        5 echo request, 0 echo reply
R3# show ipv6 traffic | include echo
        0 echo request, 0 echo reply
```

## 11. Troubleshooting Scenarios

**Fault A — "172.32" is not private**

- *Break it:* re-address the R1–R3 link as 172.32.13.0/30 and add `permit 172.32.0.0 0.0.255.255` to NAT-PRIVATE "because it is a 172 address".
- *Symptoms:* everything inside works; an audit flags that the company is using someone else's public addresses, and traffic to real hosts in 172.32.0.0/16 would be routed internally instead of to the Internet.
- *Diagnose:* Task 1 script on 172.32.13.1 → `RFC1918=False`; `show ip interface brief` on R1.
- *Root cause:* the 172.16.0.0/12 block ends at 172.31.255.255.
- *Fix:* return to 192.168.13.0/30 and remove the NAT line.

**Fault B — Anycast keyword missing**

- *Break it:* on R3 configure `ipv6 address 2001:db8:53::53/128` without `anycast`.
- *Symptoms:* in this topology the service still works because the two loopbacks are on different routers and never on the same link, so DAD cannot see the duplicate; `show ipv6 interface Loopback53` on R3 no longer shows `[ANY]`.
- *Diagnose:* compare the flags on R2 and R3.
- *Root cause:* the router treats the address as an ordinary unicast address. On a shared link the second router would detect a duplicate during DAD and mark the address `[DUP]` (Lab 04-06 shows this).
- *Fix:* re-enter the address with the `anycast` keyword so the configuration documents the intent and is safe on shared links.

**Fault C — Backup instance never used**

- *Break it:* change the backup route on R1 to `ipv6 route 2001:db8:53::53/128 GigabitEthernet0/1 2001:db8:ffff:13::2 5`.
- *Symptoms:* the anycast address is unreachable when Gi0/1 is down, although R3 is healthy.
- *Diagnose:* `show ipv6 route 2001:db8:53::53` after the shutdown — no route; `show running-config | include ipv6 route`.
- *Root cause:* the backup route names the wrong exit interface, so it is withdrawn together with the primary.
- *Fix:* use the recursive next hop only (or `GigabitEthernet0/2 2001:db8:ffff:13::2`).

## 12. Final Solution

Internal links use one block each from RFC 1918, the ISP link uses a public (documentation) /30, and R1 translates
all three private blocks to 203.0.113.1 with PAT. The provider filters private sources and has no route to them.
The anycast service address 2001:db8:53::53 lives on R2 and R3 with the `anycast` flag; R1 prefers R2 and falls
back to R3 with a floating route. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- The private blocks are exactly 10.0.0.0/8, 172.16.0.0/12 (172.16–172.31) and 192.168.0.0/16. 100.64.0.0/10, 169.254.0.0/16 and the documentation ranges are special-purpose, not RFC 1918.
- Private addresses are only useful inside; reaching the Internet requires NAT/PAT, and providers both filter and never route them.
- An IPv6 anycast address looks like any unicast address; it is the configuration on several nodes plus routing that makes it anycast.
- Routing decides which anycast instance a client reaches; the client is unaware, which is exactly what makes anycast useful for DNS and similar services.

> **ملاحظة:** عناوين RFC 1918 لا تُوجَّه على الإنترنت، ولذلك نحتاج NAT/PAT للوصول إلى الخارج.

### References

- RFC 1918 — Address Allocation for Private Internets: <https://www.rfc-editor.org/rfc/rfc1918>
- RFC 6598 — Shared Address Space (100.64.0.0/10): <https://www.rfc-editor.org/rfc/rfc6598>
- RFC 4291 — IPv6 Addressing Architecture (anycast): <https://www.rfc-editor.org/rfc/rfc4291>

## 14. Cleanup and Reset

1. **Undo temporary changes:** remove the temporary default route on R2 (`no ip route 0.0.0.0 0.0.0.0 172.16.12.1`) and any fault from section 11; make sure R1 Gi0/1 is `no shutdown`.
2. **Clear state:** `clear ip nat translation *` on R1; `clear ipv6 traffic` on R2 and R3.
3. **Reset the routers:** `write erase` and `reload` (answer `no` to *Save?*), then paste [configs/initial](configs/initial/).
4. **Reset PC1:** `sudo ip addr flush dev eth0` (Linux) or `clear ip` / `clear ipv6` (VPCS).
5. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
