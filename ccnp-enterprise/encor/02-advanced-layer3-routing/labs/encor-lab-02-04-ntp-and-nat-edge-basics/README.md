# Lab 02-04 — NTP Hierarchy and NAT/PAT at a Small Internet Edge

**Scope:** Exam — ENCOR 350-401 v1.2 (3.3.a interpret NTP configurations, 3.3.b configure NAT/PAT); reinforces CCNA 4.1 and 4.2.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-04-ntp-and-nat-edge-basics` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) (IP services theory: Key Concepts → Time synchronization, NAT and PAT) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free). 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.3.a, 3.3.b; CCNA 200-301 v1.1 — 4.1, 4.2 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build an NTP hierarchy (ISP stratum 2 → R1 stratum 3 → R2 stratum 4) and explain each configuration line.
- Interpret `show ntp associations`, `show ntp status` and `show clock detail` field by field (stratum, reach, offset, `*`, `~`).
- Configure PAT (overload on the outside interface) for every inside subnet with one ACL.
- Configure static NAT for a server and prove it is reachable from outside.
- Read `show ip nat translations` and name the inside local, inside global, outside local and outside global addresses of every entry.

## 2. Scenario

A small company has one public /29 (203.0.113.0/29) from its ISP. Users and one web server sit behind
the edge router R1. The auditor found two problems: device logs carry uptime stamps instead of real time,
and the server is published by an undocumented firewall rule. You will (1) synchronise all routers to the
ISP's time service and make logs carry real timestamps, and (2) rebuild the address translation cleanly:
PAT on 203.0.113.2 for all users, a dedicated public address 203.0.113.3 for the server.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ISP | Upstream router, NTP source (`ntp master 2` as a lab substitute for a real stratum 1/2 server), Internet host Lo0 | IOSv 15.9(3)M | 1 |
| R1 | Internet edge: NAT/PAT, NTP client and server | IOSv 15.9(3)M | 1 |
| R2 | Inside router for the user and server LANs, NTP client | IOSv 15.9(3)M | 1 |
| PC1 | User | VPCS | 1 |
| SRV1 | Server | VPCS | 1 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11"] -- "Gi0/0 10.1.10.0/24" --- R2["R2<br/>Lo0 10.0.0.2<br/>NTP stratum 4"]
    SRV1["SRV1<br/>10.0.100.10<br/>(static NAT 203.0.113.3)"] -- "Gi0/2 10.0.100.0/24" --- R2
    R2 -- "Gi0/1 — Gi0/0<br/>10.255.1.0/30<br/>(nat inside)" --- R1["R1<br/>Lo0 10.0.0.1<br/>NTP stratum 3"]
    R1 -- "Gi0/1 — Gi0/0<br/>203.0.113.0/29<br/>(nat outside)" --- ISP["ISP<br/>Lo0 198.51.100.1<br/>NTP stratum 2"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ISP | Gi0/0 | 203.0.113.1/29 | Customer link |
| ISP | Lo0 | 198.51.100.1/24 | Simulated Internet host |
| R1 | Gi0/1 | 203.0.113.2/29 | Outside, PAT address |
| R1 | Gi0/0 | 10.255.1.1/30 | Inside |
| R1 | Lo0 | 10.0.0.1/32 | NTP server address for R2 |
| R1 | (static NAT) | 203.0.113.3 | Inside global of SRV1 |
| R2 | Gi0/1 | 10.255.1.2/30 | To R1 |
| R2 | Gi0/0 | 10.1.10.1/24 | Users |
| R2 | Gi0/2 | 10.0.100.1/24 | Servers |
| R2 | Lo0 | 10.0.0.2/32 | NTP source |
| PC1 | eth0 | 10.1.10.11/24, gw 10.1.10.1 | User |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | Server |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

## 8. Implementation Steps

**Task 1 — Addressing and routing**

Configure the addressing table. On R1 add `ip route 0.0.0.0 0.0.0.0 GigabitEthernet0/1 203.0.113.1` and OSPF area 0 towards R2 with
`default-information originate`. The ISP has **no** route to 10.0.0.0/8 — exactly like a real provider — so nothing inside works
towards 198.51.100.1 until NAT is configured. Prove it: from PC1 `ping 198.51.100.1` fails.

**Task 2 — Set a wrong clock, then start NTP**

1. On all three routers: `clock set 08:00:00 1 Jan 2020` (exec mode) and `show clock detail` → `Time source is user configuration`.
2. On ISP (lab substitute for a real time source): `ntp master 2`. On R1: `ntp server 203.0.113.1` and `ntp update-calendar`.
3. On R2: `ntp source Loopback0` and `ntp server 10.0.0.1`. R1 serves time automatically once it is synchronised itself.
4. Add the logging lines from the final configs (`service timestamps log datetime msec localtime show-timezone`, `clock timezone UTC 0 0`).

**Task 3 — Interpret NTP while it converges**

Run `show ntp associations` on R2 every 30 seconds for about 5 minutes and record the columns:

| Column | Meaning | What you should see change |
|---|---|---|
| `address` with `~` / `*` | `~` configured; `*` selected system peer | `*` appears once R2 has selected R1 |
| `ref clock` | Who the peer itself synchronises to | `.INIT.` → 203.0.113.1 |
| `st` | Peer stratum | 16 → 3 |
| `reach` | Octal shift register of the last 8 polls | 1 → 3 → 7 → 17 … → 377 |
| `poll` | Seconds between polls | 64, later higher |
| `offset` / `disp` | Clock difference (ms) and error estimate | Large → small |

Then answer, with `show ntp status` and `show clock detail` as evidence: what is R2's stratum and why? What is its reference?
What is the time source now? Why did R1 take longer than R2 would if R1 had been synchronised from the start?

**Task 4 — Interpret a configuration you did not write**

Predict the behaviour of this configuration (do not apply it), then check your answers against the module theory:

```text
ntp master 5
ntp server 10.0.0.1 prefer
ntp server 10.0.0.9
ntp source Loopback0
```

Expected answers: two servers are polled, 10.0.0.1 wins ties (`prefer`); if both are unusable the device serves its own clock at stratum 5;
packets are sourced from Lo0, so the servers must reach and allow that address.

**Task 5 — PAT for all inside users (R1)**

```text
interface GigabitEthernet0/0
 ip nat inside
interface GigabitEthernet0/1
 ip nat outside
ip access-list standard ACL-NAT-INSIDE
 permit 10.0.0.0 0.255.255.255
ip nat inside source list ACL-NAT-INSIDE interface GigabitEthernet0/1 overload
```

From PC1 `ping 198.51.100.1` and `ping 198.51.100.1 -P 6 -p 80` (VPCS TCP SYN to port 80; the ISP answers with a reset, which is enough to create the entry).

**Task 6 — Static NAT for the server (R1)**

```text
ip nat inside source static 10.0.100.10 203.0.113.3
```

203.0.113.3 is in R1's connected /29, so R1 answers ARP for it (IOS adds an alias for static inside global addresses) and the ISP needs no extra route.
From ISP: `ping 203.0.113.3` reaches SRV1. From SRV1: `ping 198.51.100.1` — note that SRV1 now leaves as 203.0.113.3, not as the PAT address.

**Task 7 — Read the translation table**

Run `show ip nat translations` and `show ip nat translations verbose` on R1. For every line write the four addresses in a table
(inside global, inside local, outside local, outside global) and say whether it is static or dynamic. Then `clear ip nat translation *`
and show that only the static entry remains.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ntp associations` | R2 | `*~10.0.0.1  203.0.113.1  3 … 377` — R1 is sys.peer, stratum 3, fully reachable |
| `show ntp status` | R2 | `Clock is synchronized, stratum 4, reference is 10.0.0.1` |
| `show ntp status` | R1 | Stratum 3, reference 203.0.113.1 |
| `show clock detail` | R1, R2 | `Time source is NTP` |
| `show logging \| include %` | R2 | Messages now show a real date and time zone |
| `show ip nat statistics` | R1 | Inside Gi0/0, outside Gi0/1, hits increasing, one static entry |
| `show ip nat translations` | R1 | ICMP/TCP PAT entries 203.0.113.2:port ↔ 10.1.10.11:port and the static 203.0.113.3 ↔ 10.0.100.10 |
| ISP `ping 203.0.113.3` | ISP | Inbound reachability of the static NAT |
| PC1 `ping 198.51.100.1` | PC1 | Outbound connectivity through PAT |

## 10. Expected Output

Representative output (times and offsets vary):

```text
R2# show ntp associations
  address         ref clock       st   when   poll reach  delay  offset   disp
*~10.0.0.1        203.0.113.1      3     41     64   377  2.012  -0.418  1.902
 * sys.peer, # selected, + candidate, - outlyer, x falseticker, ~ configured
```

```text
R2# show ntp status
Clock is synchronized, stratum 4, reference is 10.0.0.1
nominal freq is 250.0000 Hz, actual freq is 249.9987 Hz, precision is 2**10
reference time is E9B1C3A2.5A1CAC08 (10:21:54.352 UTC Tue Dec 22 2026)
clock offset is -0.4180 msec, root delay is 4.02 msec
root dispersion is 9.13 msec, peer dispersion is 1.90 msec
```

```text
R1# show ip nat translations
Pro Inside global      Inside local       Outside local      Outside global
icmp 203.0.113.2:1     10.1.10.11:1       198.51.100.1:1     198.51.100.1:1
tcp 203.0.113.2:21044  10.1.10.11:21044   198.51.100.1:80    198.51.100.1:80
--- 203.0.113.3        10.0.100.10        ---                ---
icmp 203.0.113.3:2     10.0.100.10:2      198.51.100.1:2     198.51.100.1:2
```

```text
R1# show ip nat statistics
Total active translations: 4 (1 static, 3 dynamic; 3 extended)
Outside interfaces:
  GigabitEthernet0/1
Inside interfaces:
  GigabitEthernet0/0
Hits: 46  Misses: 0
Dynamic mappings:
-- Inside Source
[Id: 1] access-list ACL-NAT-INSIDE interface GigabitEthernet0/1 refcount 2
```

## 11. Troubleshooting Scenarios

**Fault A — NTP source not reachable from the server**

- *Break it:* on R2 create `interface Loopback1` with `ip address 172.16.99.1 255.255.255.255` (not advertised in OSPF) and set `ntp source Loopback1`.
- *Symptoms:* R2 association to 10.0.0.1 shows reach 0 and `.INIT.`; `show ntp status` → `Clock is unsynchronized, stratum 16`.
- *Diagnose:* `ping 10.0.0.1 source Loopback1` fails — R1 has no route back to 172.16.99.1.
- *Fix:* `ntp source Loopback0` (advertised in OSPF) and delete Loopback1.

**Fault B — NAT inside/outside reversed**

- *Break it:* on R1 swap `ip nat inside` and `ip nat outside` between Gi0/0 and Gi0/1.
- *Symptoms:* users lose Internet access; the translation table stays empty for user traffic.
- *Diagnose:* `show ip nat statistics` lists Gi0/1 as inside; `debug ip nat` prints nothing for PC1 traffic because it enters an "outside" interface.
- *Fix:* restore inside on Gi0/0 and outside on Gi0/1.

**Fault C — ACL does not include the server LAN for PAT**

- *Break it:* change ACL-NAT-INSIDE to `permit 10.1.0.0 0.0.255.255` and remove the static NAT.
- *Symptoms:* SRV1 cannot reach 198.51.100.1; PC1 can.
- *Diagnose:* `show access-lists ACL-NAT-INSIDE` hits only from 10.1.x; `show ip nat translations` has no 10.0.100.10 entries; the ISP receives packets from 10.0.100.10 and has no route back.
- *Fix:* restore the ACL to `permit 10.0.0.0 0.255.255.255` and the static entry.

## 12. Final Solution

ISP serves time at stratum 2; R1 synchronises to it (stratum 3) and serves R2 (stratum 4, sourced from Loopback0). R1 translates every
10.0.0.0/8 source to 203.0.113.2 with PAT and SRV1 permanently to 203.0.113.3.
Configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- Stratum is a hop count from the reference clock, not a quality score; each NTP client is one stratum below its system peer.
- `reach 377` means the last eight polls succeeded; synchronisation can still take several poll intervals after that.
- `ntp master` is for labs or a last-resort fallback; production devices use real stratum 1/2 servers and authentication (Lab 02-05).
- With PAT on the interface, the outside needs no route to your inside addresses; static NAT in the connected subnet works through proxy ARP on the inside global.
- Read `show ip nat translations` left to right as inside global → inside local → outside local → outside global.

> **ملاحظة:** الرقم stratum يزيد بواحد عن الخادم الذي يتزامن معه الجهاز، والقيمة 16 تعني أن الجهاز غير متزامن ولا يجوز لأحد الاعتماد عليه.

## 14. Cleanup and Reset

1. On R1: `no ip nat inside source static 10.0.100.10 203.0.113.3`, `no ip nat inside source list ACL-NAT-INSIDE interface GigabitEthernet0/1 overload` (answer `yes` if asked to delete dynamic entries), `clear ip nat translation *`, then remove `ip nat inside/outside` from the interfaces.
2. Remove NTP: `no ntp server …`, `no ntp source`, `no ntp master` on the ISP; remove any Loopback1 left from Fault A.
3. Full reset: `write erase` and `reload` without saving on ISP, R1 and R2; `clear ip` on PC1 and SRV1.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-04-ntp-and-nat-edge-basics --replace`. CML: Stop → Wipe → Delete the lab.
