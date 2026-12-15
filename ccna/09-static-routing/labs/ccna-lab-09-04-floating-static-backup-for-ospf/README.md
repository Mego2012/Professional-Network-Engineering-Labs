# Lab 09-04 — Floating Static Routes as Backup for an OSPF Primary Path

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-09-04-floating-static-backup-for-ospf` |
| Track / Module | CCNA — [09 Static Routing](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (5 nodes: fits CML-Free) |
| Requirements | 3 x Cisco IOSv 15.9 (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 3.1.e, 3.3.d |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Configure IPv4 and IPv6 floating static routes that back up routes learned from OSPFv2 and OSPFv3.
- Choose the administrative distance (AD) correctly and prove that the floating route is absent from the routing table while the dynamic route exists.
- Measure failover for two kinds of failure: an interface that goes down and a "silent" failure where the link stays up but OSPF hellos are lost.
- Reduce the silent-failure outage by tuning OSPF timers and record the improvement.
- Recognise three floating-route mistakes: AD too low, mismatched prefix length, and a backup that is missing on the return path.

## 2. Scenario

The branch reaches HQ over a primary link that runs OSPF. A second carrier provides a cheap backup network, but it
does not run OSPF with the customer — it only forwards traffic using static routes it was given. The branch
manager wants the backup to take over automatically when the primary fails and to give the traffic back as soon as
OSPF recovers, for both IPv4 and IPv6. You also need to tell the manager how long users would be cut off.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| BR1-R1 | Branch router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| HQ-R1 | HQ router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R3 | Carrier B backup network (static routes) | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC1, PC2 | Branch and HQ hosts | VPCS | PC-PT | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x3 — licensed Cisco images included with CML; CML-Free substitutes IOL. 5 nodes fit CML-Free.
- VPCS (free) or Packet Tracer PC-PT; CML uses an Alpine Linux node.
- Packet Tracer 8.x (free) supports OSPFv2/OSPFv3 and floating statics. ISR 4331 interfaces are `Gi0/0/0`–`Gi0/0/2`; rename accordingly.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11/24<br/>2001:db8:1:10::11"] -- "eth0 — Gi0/0" --- BR1["BR1-R1<br/>Lo0 10.1.0.1"]
    BR1 -- "Gi0/1 .1 — .2 Gi0/1<br/>PRIMARY 10.255.1.0/30<br/>2001:db8:ffff:1::/64<br/>OSPFv2 + OSPFv3" --- HQ["HQ-R1<br/>Lo0 10.0.0.1"]
    BR1 -- "Gi0/2 .1 — .2 Gi0/1<br/>BACKUP 10.255.2.0/30<br/>2001:db8:ffff:2::/64" --- R3["R3<br/>carrier B<br/>static only"]
    R3 -- "Gi0/2 .1 — .2 Gi0/2<br/>BACKUP 10.255.3.0/30<br/>2001:db8:ffff:3::/64" --- HQ
    HQ -- "Gi0/0 — eth0" --- PC2["PC2<br/>10.0.10.12/24<br/>2001:db8:0:10::12"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| BR1-R1 | Gi0/0 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | Branch LAN (OSPF passive) |
| BR1-R1 | Gi0/1 | 10.255.1.1/30 | 2001:db8:ffff:1::1/64 | Primary (OSPF) |
| BR1-R1 | Gi0/2 | 10.255.2.1/30 | 2001:db8:ffff:2::1/64 | Backup to carrier B |
| BR1-R1 | Lo0 | 10.1.0.1/32 | — | OSPF router ID |
| HQ-R1 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | HQ LAN (OSPF passive) |
| HQ-R1 | Gi0/1 | 10.255.1.2/30 | 2001:db8:ffff:1::2/64 | Primary (OSPF) |
| HQ-R1 | Gi0/2 | 10.255.3.2/30 | 2001:db8:ffff:3::2/64 | Backup to carrier B |
| HQ-R1 | Lo0 | 10.0.0.1/32 | — | OSPF router ID |
| R3 | Gi0/1 | 10.255.2.2/30 | 2001:db8:ffff:2::2/64 | To branch |
| R3 | Gi0/2 | 10.255.3.1/30 | 2001:db8:ffff:3::1/64 | To HQ |
| PC1 | eth0 | 10.1.10.11/24 gw .1 | 2001:db8:1:10::11/64 gw ::1 | Branch host |
| PC2 | eth0 | 10.0.10.12/24 gw .1 | 2001:db8:0:10::12/64 gw ::1 | HQ host |

## 6. VLAN Table

Not applicable — all links are routed point-to-point or single-host segments; this lab has no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| BR1-R1 | [configs/initial/BR1-R1.cfg](configs/initial/BR1-R1.cfg) | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| HQ-R1 | [configs/initial/HQ-R1.cfg](configs/initial/HQ-R1.cfg) | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |

The initial state has working OSPF over the primary link and no backup routes. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline**

Load the initial configs and address the PCs (VPCS: `ip 10.1.10.11/24 10.1.10.1`, `ip 2001:db8:1:10::11/64`).

```text
BR1-R1# show ip ospf neighbor
BR1-R1# show ip route 10.0.10.0
BR1-R1# show ipv6 route 2001:db8:0:10::/64
```

Record the AD/metric pair of the OSPF routes (`[110/2]`). PC1 → PC2 works for IPv4 and IPv6. Now shut the
primary on BR1-R1 (`interface Gi0/1` → `shutdown`): the branch loses HQ completely, although carrier B can carry
the traffic. Bring it back (`no shutdown`).

**Task 2 — Choose the AD and add the floating routes**

The backup must lose to OSPF (AD 110) while OSPF has the route, and win when OSPF has nothing. Any AD between 111
and 254 works; use **130** and match the OSPF prefix exactly:

```text
BR1-R1(config)# ip route 10.0.10.0 255.255.255.0 10.255.2.2 130 name HQ-LAN-BACKUP
BR1-R1(config)# ipv6 route 2001:db8:0:10::/64 2001:db8:ffff:2::2 130
HQ-R1(config)# ip route 10.1.10.0 255.255.255.0 10.255.3.1 130 name BRANCH-LAN-BACKUP
HQ-R1(config)# ipv6 route 2001:db8:1:10::/64 2001:db8:ffff:3::1 130
```

Both ends need a backup route; otherwise traffic leaves through carrier B and the replies have no way back.

**Task 3 — Prove that the routes float**

```text
BR1-R1# show ip route static
BR1-R1# show ip route 10.0.10.0
BR1-R1# show running-config | include ip route
```

`show ip route static` shows nothing for 10.0.10.0/24: the static route is configured but not installed, because
the OSPF route with the same prefix has a lower AD. Record this as evidence. (On IOS 15, `show ip static route`
lists every configured static route with its state, if your image supports it.)

**Task 4 — Failover 1: interface down**

On PC1 start a continuous ping to PC2 (`ping 10.0.10.12 -t`). On BR1-R1 `interface Gi0/1` → `shutdown`, wait, then
`no shutdown`. Record:

- the number of lost replies on failover and on failback;
- `show ip route 10.0.10.0` during the failure — `S 10.0.10.0/24 [130/0] via 10.255.2.2`;
- `traceroute 10.0.10.12` from PC1 during the failure (second hop 10.255.2.2);
- the same for IPv6: `show ipv6 route 2001:db8:0:10::/64`, `ping 2001:db8:0:10::12 -t`.

Failover is almost immediate because the connected route and the OSPF neighbor disappear the moment the
interface goes down.

**Task 5 — Failover 2: silent failure, then tune the timers**

Simulate a failure where the link stays up but OSPF packets are lost (a provider fault or a misapplied filter).
On HQ-R1:

```text
HQ-R1(config)# ip access-list extended DROP-OSPF
HQ-R1(config-ext-nacl)# deny ospf any any
HQ-R1(config-ext-nacl)# permit ip any any
HQ-R1(config)# interface GigabitEthernet0/1
HQ-R1(config-if)# ip access-group DROP-OSPF in
```

With the continuous ping running, measure how long it takes until BR1-R1 and HQ-R1 drop the neighbor and install
the floating routes (`show ip ospf neighbor`, `show ip route 10.0.10.0`, log message `%OSPF-5-ADJCHG ... Dead timer
expired`). With default timers the outage is up to the 40-second dead interval. Remove the ACL
(`no ip access-group DROP-OSPF in`), then tune OSPFv2 on both ends of the primary:

```text
BR1-R1(config)# interface GigabitEthernet0/1
BR1-R1(config-if)# ip ospf hello-interval 1
BR1-R1(config-if)# ip ospf dead-interval 3
```

(Same on HQ-R1 Gi0/1 — hello and dead intervals must match or the adjacency will not form.) Repeat the silent
failure and record the new outage (about 3 seconds). Write one sentence on the trade-off (more hellos, faster
detection; BFD is the production answer).

**Task 6 — Failback**

Remove the ACL again and confirm that OSPF reforms and the floating routes leave the table (`show ip route static`
empty again). Traceroute returns to the primary path.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show ip route 10.0.10.0` | BR1-R1 | Normal: `O [110/2]` via 10.255.1.2; failure: `S [130/0]` via 10.255.2.2 |
| `show ipv6 route 2001:db8:0:10::/64` | BR1-R1 | Same behaviour for IPv6 (`O` versus `S` with distance 130) |
| `show ip route static` | BR1-R1, HQ-R1 | Empty while OSPF is healthy: the floating routes are not installed |
| `show running-config \| include route` | BR1-R1, HQ-R1 | The floating routes are configured on **both** sites with AD 130 |
| `show ip ospf interface Gi0/1 \| include Timer` | BR1-R1 | Hello 1, Dead 3 after tuning |
| PC1 `ping 10.0.10.12 -t` | PC1 | Number of lost replies per failure type |
| PC1 `trace 10.0.10.12` | PC1 | Second hop 10.255.1.2 normally, 10.255.2.2 during the failure |

## 10. Expected Output

Representative output.

```text
BR1-R1# show ip route 10.0.10.0
Routing entry for 10.0.10.0/24
  Known via "ospf 1", distance 110, metric 2, type intra area
  Last update from 10.255.1.2 on GigabitEthernet0/1, 00:12:04 ago
  Routing Descriptor Blocks:
  * 10.255.1.2, from 10.0.0.1, 00:12:04 ago, via GigabitEthernet0/1
      Route metric is 2, traffic share count is 1

BR1-R1# show ip route static
Codes: L - local, C - connected, S - static, R - RIP, M - mobile, B - BGP
...
Gateway of last resort is not set

BR1-R1#
```

During the failure:

```text
BR1-R1# show ip route 10.0.10.0
Routing entry for 10.0.10.0/24
  Known via "static", distance 130, metric 0
  Routing Descriptor Blocks:
  * 10.255.2.2
      Route metric is 0, traffic share count is 1

BR1-R1# show ipv6 route 2001:db8:0:10::/64
Routing entry for 2001:DB8:0:10::/64
  Known via "static", distance 130, metric 0
  Route count is 1/1, share count 0
  Routing paths:
    2001:DB8:FFFF:2::2
```

Silent failure with default timers (VPCS):

```text
84 bytes from 10.0.10.12 icmp_seq=21 ttl=62 time=2.311 ms
10.0.10.12 icmp_seq=22 timeout
...
10.0.10.12 icmp_seq=58 timeout
84 bytes from 10.0.10.12 icmp_seq=59 ttl=61 time=3.902 ms
```

Note the TTL change from 62 to 61: the backup path has one more router (R3).

## 11. Troubleshooting Scenarios

**Fault A — AD lower than OSPF: the backup hijacks the traffic**

- *Break it:* on BR1-R1 replace the floating route with `ip route 10.0.10.0 255.255.255.0 10.255.2.2 100`.
- *Symptoms:* everything works, but `trace` from PC1 always goes through R3; the primary link is idle.
- *Diagnose:* `show ip route 10.0.10.0` → `Known via "static", distance 100`; `show ip ospf database` still has the HQ LAN.
- *Root cause:* 100 < 110, so the static route always wins.
- *Fix:* `no ip route 10.0.10.0 255.255.255.0 10.255.2.2 100`, then re-add it with AD 130.

**Fault B — Prefix mismatch: the "floating" route never floats**

- *Break it:* replace the IPv4 backup with `ip route 10.0.0.0 255.255.0.0 10.255.2.2 130`.
- *Symptoms:* `show ip route static` shows `S 10.0.0.0/16 [130/0]` permanently. Failover still works for 10.0.10.0/24 — but only by longest match; any other HQ prefix not in OSPF (for example 10.0.50.0/24) now always goes through carrier B.
- *Diagnose:* compare the prefix lengths in `show ip route 10.0.10.0` and `show ip route 10.0.50.1`.
- *Root cause:* AD only decides between routes for the **same** prefix and length; a different prefix is a different route.
- *Fix:* use exactly the prefixes the dynamic protocol advertises.

**Fault C — Backup only on one side**

- *Break it:* on HQ-R1 `no ip route 10.1.10.0 255.255.255.0 10.255.3.1 130`.
- *Symptoms:* during a primary failure PC1 → PC2 pings time out, but on PC2 a capture shows the requests arriving.
- *Diagnose:* `show ip route 10.1.10.11` on HQ-R1 during the failure → `% Subnet not in table`.
- *Root cause:* the forward path fails over; the return path has no backup.
- *Fix:* add the floating route on HQ-R1 (and the IPv6 one).

## 12. Final Solution

Both routers run OSPFv2 and OSPFv3 over the primary link with tuned OSPFv2 timers (hello 1 s, dead 3 s) and carry
IPv4 and IPv6 floating static routes with AD 130 for the remote LAN through carrier B. Carrier B routes both sites
statically. The floating routes appear only when OSPF loses the remote LAN and disappear when OSPF recovers.
Configs: [BR1-R1](configs/final/BR1-R1.cfg) · [HQ-R1](configs/final/HQ-R1.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- A floating static route is an ordinary static route with an AD higher than the route it backs up; it is configured all the time but installed only when the better route disappears.
- Pick the AD relative to the protocol you back up: above 110 for OSPF, above 90 for internal EIGRP, above 1 for another static route.
- AD compares routes for the same prefix only; longest match is always applied first.
- Failover speed depends on how fast the primary route is withdrawn: immediate for link-down, up to the dead interval for silent failures.
- Every backup needs a return path; test failover in both directions.

> **ملاحظة:** المسار الثابت العائم (Floating Static) يُكتب بمسافة إدارية أكبر من مسافة البروتوكول الديناميكي، فلا يظهر في جدول التوجيه إلا عند فقدان المسار الأساسي.

### References

- Cisco — IP Routing: Static Routing Configuration Guide (floating static routes): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_static/configuration/15-mt/irs-15-mt-book.html>
- RFC 2328 — OSPF Version 2 (HelloInterval, RouterDeadInterval): <https://www.rfc-editor.org/rfc/rfc2328>

## 14. Cleanup and Reset

1. **Remove test artefacts:** on HQ-R1 `interface Gi0/1` → `no ip access-group DROP-OSPF in`, then `no ip access-list extended DROP-OSPF`; make sure all interfaces are `no shutdown`.
2. **Undo faults** from section 11.
3. **Reset the routers:** `write erase` and `reload` (answer `no` to *Save?*), then paste [configs/initial](configs/initial/).
4. **Reset the hosts:** VPCS `clear ip` / `clear ipv6`, or restart the nodes.
5. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
