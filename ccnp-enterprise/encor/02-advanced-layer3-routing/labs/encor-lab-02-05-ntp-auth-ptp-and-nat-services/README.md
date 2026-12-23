# Lab 02-05 — Authenticated NTP, PTP Configuration Interpretation and NAT Pools with Port Forwarding

**Scope:** Exam — ENCOR 350-401 v1.2 (3.3.a interpret NTP and PTP configurations, 3.3.b configure NAT/PAT).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-05-ntp-auth-ptp-and-nat-services` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) (IP services theory: Key Concepts → Time synchronization, NAT and PAT) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), Ubuntu 22.04/24.04 with chrony (free), VPCS (free). PTP part uses representative outputs — no emulator implements PTP. 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.3.a, 3.3.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure and interpret NTP authentication (`ntp authenticate`, keys, `trusted-key`, `key` on the server line) and prove a client rejects an unauthenticated source.
- Configure a symmetric NTP peer and NTP access groups (`peer`, `serve-only`) and explain which packets each one controls.
- Interoperate IOS with a Linux chrony client using a symmetric MD5 key.
- Interpret a PTP design from configuration and `show ptp` outputs: device types, BMCA result, grandmaster, port states, steps removed.
- Configure dynamic NAT from a routed pool, observe pool exhaustion, then add `overload`; add interface PAT for a second subnet and static port forwarding for two services on one public address.

## 2. Scenario

The company from Lab 02-04 grew. The auditor now requires that devices accept time **only** from authenticated sources and serve time
only to internal addresses. The ISP has routed a /28 (203.0.113.16/28) for user NAT and published services. The HTTPS portal on SRV1 must
be reachable as 203.0.113.30:443, and administrators want SSH to SRV1 on 203.0.113.30:2222. Separately, the media team has sent the
PTP configuration and outputs of its studio network and wants a network engineer to confirm what the design actually does.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ISP | Upstream, authenticated NTP (`ntp master 2` lab substitute), route to 203.0.113.16/28 | IOSv 15.9(3)M | 1 |
| R1 | Edge: NAT, NTP client/peer/server | IOSv 15.9(3)M | 1 |
| R2 | Inside router, NTP peer | IOSv 15.9(3)M | 1 |
| PC1 | User | VPCS | 1 |
| SRV1 | chrony client, HTTPS and SSH server | Ubuntu 22.04/24.04 (free) | 1 |
| — | PTP studio network (interpretation only) | [ptp/ptp-representative-outputs.txt](ptp/ptp-representative-outputs.txt) | — |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11"] -- "Gi0/0 10.1.10.0/24" --- R2["R2<br/>Lo0 10.0.0.2"]
    SRV1["SRV1 (Ubuntu)<br/>10.0.100.10<br/>→ 203.0.113.30:443/2222"] -- "Gi0/2 10.0.100.0/24" --- R2
    R2 -- "Gi0/1 — Gi0/0<br/>10.255.1.0/30 (inside)" --- R1["R1<br/>Lo0 10.0.0.1"]
    R1 -- "Gi0/1 — Gi0/0<br/>203.0.113.0/29 (outside)" --- ISP["ISP<br/>Lo0 198.51.100.1<br/>route 203.0.113.16/28 → R1"]
    R1 <-. "NTP peer, key 2" .-> R2
    ISP -. "NTP server, key 1" .-> R1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ISP | Gi0/0 / Lo0 | 203.0.113.1/29, 198.51.100.1/24 | Customer link, Internet host |
| R1 | Gi0/1 | 203.0.113.2/29 | Outside; PAT address for servers |
| R1 | Gi0/0 / Lo0 | 10.255.1.1/30, 10.0.0.1/32 | Inside, NTP peer/server address |
| R1 | POOL-USERS | 203.0.113.17–203.0.113.18 | Dynamic NAT/PAT pool (routed /28) |
| R1 | static PAT | 203.0.113.30 tcp/443 → 10.0.100.10:443, tcp/2222 → 10.0.100.10:22 | Published services |
| R2 | Gi0/1 / Gi0/0 / Gi0/2 / Lo0 | 10.255.1.2/30, 10.1.10.1/24, 10.0.100.1/24, 10.0.0.2/32 | |
| PC1 | eth0 | 10.1.10.11/24, gw 10.1.10.1 | |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | |

## 6. VLAN Table

Not applicable — routed interfaces only. (The PTP pack describes a switched studio network for interpretation only.)

## 7. Configuration Files

| Device | Final solution |
|---|---|
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SRV1 | [configs/linux/SRV1-setup.sh](configs/linux/SRV1-setup.sh) (run as root) |
| PTP pack | [ptp/ptp-representative-outputs.txt](ptp/ptp-representative-outputs.txt) |

All keys are the placeholder `CHANGE_ME_LAB_ONLY`; in a real network each key is unique and stored outside version control.

## 8. Implementation Steps

**Task 1 — Base build**

Configure addressing, R1's default route, OSPF between R1 and R2 (R1 originates the default), and on the ISP the static route
`ip route 203.0.113.16 255.255.255.240 GigabitEthernet0/0 203.0.113.2`. Run [SRV1-setup.sh](configs/linux/SRV1-setup.sh) on SRV1 last (Task 4).

**Task 2 — Authenticated NTP from the ISP (ISP, R1)**

ISP: `ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY`, `ntp trusted-key 1`, `ntp master 2`.
R1, first **without** the key on the server line:

```text
ntp authentication-key 1 md5 CHANGE_ME_LAB_ONLY
ntp authenticate
ntp trusted-key 1
ntp server 203.0.113.1
```

Wait three minutes: `show ntp associations detail` shows the server as `unauthenticated` and R1 stays unsynchronized — `ntp authenticate`
makes R1 refuse any source not proven by a trusted key. Now change the line to `ntp server 203.0.113.1 key 1 prefer` and confirm
`authenticated` and `sys.peer` in the detail output.

**Task 3 — Peer and access groups (R1, R2)**

```text
! R1
ntp authentication-key 2 md5 CHANGE_ME_LAB_ONLY
ntp trusted-key 1 - 2
ntp peer 10.0.0.2 key 2 source Loopback0
access-list 10 permit 203.0.113.1
access-list 10 permit 10.0.0.2
access-list 20 permit 10.0.0.0 0.255.255.255
ntp access-group peer 10
ntp access-group serve-only 20
! R2: key 2, ntp authenticate, ntp trusted-key 2, ntp peer 10.0.0.1 key 2 source Loopback0,
!     access-list 10 permit 10.0.0.1, access-list 20 permit 10.0.0.0 0.255.255.255, same access groups
```

Interpretation exercise — write the answer before testing: with these access groups, (a) may the ISP synchronise R1? (b) may R2 synchronise R1?
(c) may SRV1 get time from R1? (d) may SRV1 *control* R1's clock? (Answers: yes — `peer`; yes — `peer`; yes — `serve-only`; no —
`serve-only` never lets a client adjust the server.) Test (c) in Task 4 and test the deny case by removing `access-list 20` temporarily:
SRV1's chrony then shows R1 as unreachable while R2 still answers.

**Task 4 — Linux chrony client (SRV1)**

Run the setup script. It writes the key file (`2 MD5 CHANGE_ME_LAB_ONLY`), adds `server 10.0.0.1 iburst key 2` and `server 10.0.0.2 iburst key 2`,
and disables the distribution pools. Verify with `chronyc sources -v` (`^*` selected source, stratum, reach) and `chronyc authdata`
(mode `SK` = symmetric key, key ID 2). Explain why SRV1 shows stratum 4 for its source R1 at stratum 3.

**Task 5 — Interpret the PTP studio network (deliverable)**

Open [ptp/ptp-representative-outputs.txt](ptp/ptp-representative-outputs.txt), sections A–C. Answer in writing; your answers must meet every criterion:

| # | Question | Acceptance criterion |
|---|---|---|
| 1 | Which device is the grandmaster and why did BMCA choose it? | Names GM-A; cites priority1 100 < 110 (compared before clock class) |
| 2 | What is DIST1's PTP role and how far is it from the GM? | Boundary clock, slave on Te1/1/1, steps removed 1 |
| 3 | Why is DIST1's own clock class 248? | Default class of a clock that is not GM-capable / not locked to a reference |
| 4 | Through which port does DIST2 receive time, and from whom? | Te1/1/3 from DIST1 (parent identity = DIST1), not directly from GM-B |
| 5 | Why is DIST2 Te1/1/1 PASSIVE? | GM-B's announce is worse than the path via DIST1, so the port neither masters nor slaves (avoids a timing loop) |
| 6 | What does ACC1 do with PTP messages? | End-to-end transparent clock: forwards them and adds residence time to the correction field; takes no BMCA role |
| 7 | What transport and delay mechanism are used? | Layer 2 (EtherType 0x88F7), end-to-end delay request/response (`delay-req`) |
| 8 | What happens if GM-A fails? | BMCA re-runs; GM-B (priority1 110) becomes GM; DIST2 Te1/1/1 becomes SLAVE, DIST1 slaves via Te1/1/3 |

**Task 6 — Dynamic NAT from a pool, then exhaustion (R1)**

```text
ip nat inside source list ACL-NAT-USERS pool POOL-USERS
ip access-list standard ACL-NAT-USERS
 permit 10.1.10.0 0.0.0.255
ip nat pool POOL-USERS 203.0.113.17 203.0.113.17 netmask 255.255.255.240
```

PC1 `ping 198.51.100.1` works (one-to-one entry 203.0.113.17 ↔ 10.1.10.11). Then on R2 `ping 198.51.100.1 source GigabitEthernet0/0`
(10.1.10.1) fails: `show ip nat statistics` shows `misses` increasing and the pool `allocated 1 (100%)`.
Fix by widening the pool and adding `overload`: remove the mapping, then
`ip nat pool POOL-USERS 203.0.113.17 203.0.113.18 netmask 255.255.255.240` and `ip nat inside source list ACL-NAT-USERS pool POOL-USERS overload`.
The ISP reaches the pool addresses through its static route to the /28 — a pool outside the connected subnet must be routed to you.

**Task 7 — Interface PAT for servers and static port forwarding (R1)**

```text
ip access-list standard ACL-NAT-SERVERS
 permit 10.0.100.0 0.0.0.255
ip nat inside source list ACL-NAT-SERVERS interface GigabitEthernet0/1 overload
ip nat inside source static tcp 10.0.100.10 443 203.0.113.30 443 extendable
ip nat inside source static tcp 10.0.100.10 22 203.0.113.30 2222 extendable
ip nat translation timeout 3600
ip nat log translations syslog
```

From the ISP: `telnet 203.0.113.30 443` (connection opens, type Ctrl+Shift+6 x to leave) and `telnet 203.0.113.30 2222`
(SSH banner `SSH-2.0-OpenSSH…`). `extendable` is required when the same inside local address appears in more than one static entry.
From SRV1 `ping 198.51.100.1` and check in the translation table that SRV1's own outbound traffic leaves as 203.0.113.2 (interface PAT),
while inbound sessions to 203.0.113.30 use the static entries.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ntp associations detail \| include 203.0.113.1\|authenticated\|sys.peer` | R1 | Server is `authenticated, our_master, sane, valid` |
| `show ntp status` | R1 / R2 | Synchronized, stratum 3 / 4 |
| `show ntp associations` | R2 | Peer 10.0.0.1 marked `*` with stratum 3 |
| `chronyc sources -v` / `chronyc authdata` | SRV1 | Two sources, `^*` on R1 or R2; mode SK, key 2 |
| `show ip nat statistics` | R1 | Pool POOL-USERS size 2, overload; misses stop increasing after Task 6 |
| `show ip nat translations` | R1 | Pool PAT entries 203.0.113.17:port, interface PAT 203.0.113.2:port for SRV1, two static tcp entries for 203.0.113.30 |
| `show logging \| include NAT` | R1 | `%IOSXE-6-…`/`NAT-6-LOG_TRANSLATION` style create/delete messages (exact text varies by release) |
| ISP `telnet 203.0.113.30 2222` | ISP | Port forwarding reaches SRV1's SSH daemon |
| PTP answer sheet | — | Meets all eight acceptance criteria of Task 5 |

## 10. Expected Output

Representative output:

```text
R1# show ntp associations detail
203.0.113.1 configured, ipv4, authenticated, our_master, sane, valid, stratum 2
ref ID 127.127.1.1    , time E9B1D0F1.1F3B6458 (11:18:41.121 UTC Tue Dec 22 2026)
our mode client, peer mode server, our poll intvl 64, peer poll intvl 64
root delay 0.00 msec, root disp 2.31, reach 377, sync dist 4.712
10.0.0.2 configured, ipv4, authenticated, insane, invalid, unsynced, stratum 4
our mode active, peer mode active, our poll intvl 64, peer poll intvl 64
```

```text
SRV1$ chronyc sources
MS Name/IP address         Stratum Poll Reach LastRx Last sample
===============================================================================
^* 10.0.0.1                      3   6   377    35   -112us[ -140us] +/- 2133us
^+ 10.0.0.2                      4   6   377    37   +203us[ +175us] +/- 3021us
```

```text
R1# show ip nat translations
Pro  Inside global         Inside local          Outside local         Outside global
icmp 203.0.113.17:3        10.1.10.11:3          198.51.100.1:3        198.51.100.1:3
icmp 203.0.113.17:1024     10.1.10.1:4           198.51.100.1:4        198.51.100.1:1024
icmp 203.0.113.2:1         10.0.100.10:1         198.51.100.1:1        198.51.100.1:1
tcp  203.0.113.30:443      10.0.100.10:443       ---                   ---
tcp  203.0.113.30:2222     10.0.100.10:22        ---                   ---
tcp  203.0.113.30:2222     10.0.100.10:22        203.0.113.1:38211     203.0.113.1:38211
```

```text
R1# show ip nat statistics | include pool|Hits|allocated
Hits: 112  Misses: 3
 pool POOL-USERS: id 1, netmask 255.255.255.240
        start 203.0.113.17 end 203.0.113.18
        type generic, total addresses 2, allocated 1 (50%), misses 0
```

## 11. Troubleshooting Scenarios

**Fault A — Key mismatch**

- *Break it:* on R2 `ntp authentication-key 2 md5 WRONG_LAB_VALUE` (lab only).
- *Symptoms:* the R1–R2 association reaches 377 but R2 never selects R1; `show ntp associations detail` → `authentication failed` / `unauthenticated`.
- *Diagnose:* reachability is fine, so the problem is above UDP 123: compare key numbers and `trusted-key` on both sides.
- *Fix:* restore the key with the placeholder value used everywhere in the lab.

**Fault B — Access group too strict**

- *Break it:* on R1 `no access-list 20` then `access-list 20 permit 10.0.0.2`.
- *Symptoms:* SRV1's chrony marks 10.0.0.1 as unreachable (`^?`) but still synchronises to 10.0.0.2.
- *Diagnose:* `show access-lists 20` — no hits for 10.0.100.10; the serve-only group silently drops the request.
- *Fix:* restore `access-list 20 permit 10.0.0.0 0.255.255.255`.

**Fault C — Pool not routed by the ISP**

- *Break it:* on ISP `no ip route 203.0.113.16 255.255.255.240 GigabitEthernet0/0 203.0.113.2`.
- *Symptoms:* PC1 pings fail although `show ip nat translations` shows new 203.0.113.17 entries; SRV1 (interface PAT) still works.
- *Diagnose:* ISP `show ip route 203.0.113.17` → no route; replies are dropped at the ISP.
- *Fix:* restore the route (or use addresses from the connected /29 for the pool).

**Fault D — Second static entry rejected**

- *Break it:* remove both static entries and re-add them without `extendable`.
- *Symptoms:* the second command fails with an error such as `% 10.0.100.10 already mapped (10.0.100.10:443 -> 203.0.113.30:443)`.
- *Fix:* add `extendable` to both static entries.

## 12. Final Solution

ISP → R1 NTP is authenticated with key 1; R1 and R2 are authenticated symmetric peers with key 2 and serve only 10.0.0.0/8; SRV1 uses chrony with
key 2 to both. User traffic is translated to the 203.0.113.17–18 pool with overload, server traffic to the outside interface with PAT, and
203.0.113.30 publishes HTTPS (443) and SSH (2222 → 22) on SRV1. The PTP pack shows a boundary-clock distribution layer with an end-to-end
transparent access switch and GM-A elected by priority1.
Configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SRV1](configs/linux/SRV1-setup.sh).

## 13. Lessons Learned

- NTP authentication needs three things on the client: the key, `trusted-key`, and `key N` on the `server`/`peer` line; `ntp authenticate` then rejects everything else.
- NTP access groups are evaluated in the order peer → serve → serve-only → query-only; once any group exists, unmatched sources are denied for that type.
- IOS and chrony interoperate with symmetric keys; newer IOS XE releases also offer SHA-based NTP keys (check your release), which chrony supports too.
- PTP accuracy depends on every switch in the path: boundary clocks regenerate time, transparent clocks correct for residence time, and BMCA compares priority1 before clock quality.
- Dynamic NAT without overload is one-to-one and fails silently when the pool is exhausted; a routed pool also needs a route at the provider.
- `extendable` lets one inside host be published several times on different ports.

> **ملاحظة:** أمر `ntp authenticate` لا يفعّل المصادقة فقط، بل يجعل الجهاز يرفض أي خادم لا يستخدم مفتاحاً موثوقاً، لذلك يجب إضافة `key` على سطر `ntp server` قبل تفعيله في الشبكات الحقيقية.

## 14. Cleanup and Reset

1. On R1 remove NAT: the two static entries, both `ip nat inside source list` mappings, the pool, `ip nat translation timeout`, `ip nat log translations syslog`, then `clear ip nat translation *`.
2. Remove NTP on R1/R2/ISP: `no ntp peer …`, `no ntp server …`, `no ntp access-group …`, `no ntp authenticate`, `no ntp trusted-key …`, `no ntp authentication-key …`, `no ntp master`; delete access lists 10 and 20.
3. On SRV1: `pkill -f /srv/www/serve.py`, `rm -r /srv/www /etc/chrony/conf.d/lab.conf /etc/chrony/chrony.keys`, uncomment the `pool` lines and `systemctl restart chrony`, or revert the VM snapshot.
4. Full reset: `write erase` and `reload` without saving on ISP, R1 and R2. GNS3: delete the project or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-05-ntp-auth-ptp-and-nat-services --replace`. CML: Stop → Wipe → Delete the lab.
