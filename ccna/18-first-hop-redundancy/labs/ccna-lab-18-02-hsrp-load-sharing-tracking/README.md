# Lab 18-02 — HSRP Per-VLAN Load Sharing with Preemption, Authentication and Object Tracking

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-18-02-hsrp-load-sharing-tracking` |
| Track / Module | CCNA — [18 First Hop Redundancy Protocols](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free). 6 nodes — one more than CML-Free (drop PC20, see section 3) |
| Exam mapping | CCNA 200-301 v1.1 — 3.5; CCNA 200-301 v2.0 — 3.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Run two HSRPv2 groups on router-on-a-stick subinterfaces so that each router is active for one VLAN.
- Use `preempt delay minimum` so a recovering router does not attract traffic before its routing table is ready.
- Protect the group with HSRP MD5 authentication.
- Align the return path with the active gateway using OSPF interface costs.
- Track the local uplink (interface tracking) and an upstream prefix (route tracking), and prove with a test which failure each one detects.
- Calculate a decrement that really moves the active role, and explain why the peer's preemption is required.

## 2. Scenario

A branch has a user VLAN (10) and a voice VLAN (20). Two routers with separate WAN
uplinks act as gateways. The previous design left R2 idle: all traffic used R1 and R2
only woke up when R1 died. The network team wants to:

1. Use both routers: R1 forwards VLAN 10, R2 forwards VLAN 20, and each backs up the other.
2. Move a VLAN to the other router when its gateway **loses the path to the head-office
   servers (10.0.100.0/24)** — not only when the router itself dies.
3. Avoid traffic loss when a repaired router boots: it may take the active role back,
   but only after 30 s.
4. Prevent a rogue device on the VLAN from becoming the gateway (HSRP authentication).
5. Keep return traffic symmetric with outbound traffic where possible.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1, R2 | Router-on-a-stick HSRP gateways | Cisco IOSv 15.9 | 2 |
| CORE | Head-office router, server LAN 10.0.100.0/24 | Cisco IOSv 15.9 | 1 |
| SW1 | Access switch with two trunks | Cisco IOSvL2 15.2 | 1 |
| PC10, PC20 | Test hosts | VPCS or Alpine Linux | 2 |

Licensing and images: IOSv and IOSvL2 are CML reference-platform images; GNS3/EVE-NG
need legally obtained images; VPCS is free. **CML-Free** (5 nodes, IOL-XE/IOL-L2 via
`--profile free`) is one node short: remove PC20 and use SW1 as the VLAN 20 host
(`interface Vlan20`, `ip address 10.0.20.11 255.255.255.0`, `ip default-gateway 10.0.20.1`).
Packet Tracer is not recommended here because `track … ip route` is not fully supported.

## 4. Topology

```mermaid
flowchart TB
    CORE["CORE — RID 10.0.0.3<br/>Lo100 10.0.100.1/24 (servers)"]
    CORE -- "Gi0/0 .2 — 10.255.13.0/30 — Gi0/1 .1<br/>track 1 (line-protocol)" --- R1
    CORE -- "Gi0/1 .2 — 10.255.23.0/30 — Gi0/1 .1<br/>track 1 (line-protocol)" --- R2
    R1["R1 — RID 10.0.0.1<br/>VLAN 10: prio 110 Active<br/>VLAN 20: prio 100 Standby"] -- "Gi0/0 trunk 10,20 — Gi0/0" --- SW1
    R2["R2 — RID 10.0.0.2<br/>VLAN 10: prio 100 Standby<br/>VLAN 20: prio 110 Active"] -- "Gi0/0 trunk 10,20 — Gi0/1" --- SW1
    SW1["SW1<br/>VLAN 10 VIP 10.0.10.1<br/>VLAN 20 VIP 10.0.20.1"] -- "Gi0/2 (VLAN 10)" --- PC10["PC10 10.0.10.10"]
    SW1 -- "Gi0/3 (VLAN 20)" --- PC20["PC20 10.0.20.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | HSRP | Description |
|---|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | — | Router ID |
| R1 | Gi0/0.10 | 10.0.10.2/24 | grp 10, prio 110, OSPF cost 10 | VLAN 10 |
| R1 | Gi0/0.20 | 10.0.20.2/24 | grp 20, prio 100, OSPF cost 100 | VLAN 20 |
| R1 | Gi0/1 | 10.255.13.1/30 | tracked (track 1) | Uplink to CORE Gi0/0 |
| R2 | Loopback0 | 10.0.0.2/32 | — | Router ID |
| R2 | Gi0/0.10 | 10.0.10.3/24 | grp 10, prio 100, OSPF cost 100 | VLAN 10 |
| R2 | Gi0/0.20 | 10.0.20.3/24 | grp 20, prio 110, OSPF cost 10 | VLAN 20 |
| R2 | Gi0/1 | 10.255.23.1/30 | tracked (track 1) | Uplink to CORE Gi0/1 |
| CORE | Loopback0 / Loopback100 | 10.0.0.3/32 / 10.0.100.1/24 | — | Router ID / server LAN (tracked as track 2 on R1 and R2) |
| CORE | Gi0/0 / Gi0/1 | 10.255.13.2/30 / 10.255.23.2/30 | — | To R1 / to R2 |
| PC10 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | — | VLAN 10 host |
| PC20 | eth0 | 10.0.20.10/24, GW 10.0.20.1 | — | VLAN 20 host |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway (VIP) | Active / Standby | Ports (SW1) |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (HSRP grp 10) | R1 / R2 | Gi0/2 access; Gi0/0, Gi0/1 trunk |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 (HSRP grp 20) | R2 / R1 | Gi0/3 access; Gi0/0, Gi0/1 trunk |
| 999 | NATIVE-UNUSED | — | — | — | Native VLAN of both trunks |
| 666 | BLACKHOLE | — | — | — | Gi1/0–Gi1/3 (shutdown) |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| CORE | [configs/final/CORE.cfg](configs/final/CORE.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Load CORE and SW1 from their final
configs; build R1 and R2 step by step.

## 8. Implementation Steps

**Task 1 — Subinterfaces and OSPF.** On R1 and R2 create Gi0/0.10 and Gi0/0.20
(`encapsulation dot1Q <vlan>`, addresses from section 5), the uplink Gi0/1 and the
`router ospf 1` block from the final configs. Verify `show ip ospf neighbor` on CORE
(two `FULL/  -` neighbors) and that both PCs can ping their routers' real addresses.

**Task 2 — Two groups, inverted priorities.** R1 shown; on R2 put `priority 110` under
group 20 instead of group 10:

```text
interface GigabitEthernet0/0.10
 standby version 2
 standby 10 ip 10.0.10.1
 standby 10 priority 110
 standby 10 preempt delay minimum 30
 standby 10 timers 1 3
 standby 10 name GW-VLAN10
interface GigabitEthernet0/0.20
 standby version 2
 standby 20 ip 10.0.20.1
 standby 20 preempt delay minimum 30
 standby 20 timers 1 3
 standby 20 name GW-VLAN20
```

Both routers preempt in both groups: the group's priorities decide, not the boot order.
`show standby brief` on R1 must show `Active` for group 10 and `Standby` for group 20.

**Task 3 — Authentication.** Add on every group of both routers:

```text
 standby 10 authentication md5 key-string CHANGE_ME_LAB_ONLY
```

While only one router has the key, the groups split into two actives — configure both
routers back to back (or in a maintenance window). This is the same "dual active"
symptom you will diagnose in Lab 18-03.

**Task 4 — Align the return path.** CORE learns both VLANs from both routers with equal
cost, so return traffic for VLAN 10 may come back through R2. Set `ip ospf cost 10`
on the subinterface where the router is active and `ip ospf cost 100` where it is
standby. On CORE, `show ip route 10.0.10.0` must now show only `via 10.255.13.1` (R1).

**Task 5 — Interface tracking.** On both routers:

```text
track 1 interface GigabitEthernet0/1 line-protocol
interface GigabitEthernet0/0.10
 standby 10 track 1 decrement 20
interface GigabitEthernet0/0.20
 standby 20 track 1 decrement 20
```

Test: on **R1** `interface Gi0/1` → `shutdown`. Track 1 goes Down, R1's group 10
priority falls to 90, R2 (100, preempt) becomes active for VLAN 10. `no shutdown`:
after the 30 s preempt delay R1 is active again.

**Task 6 — Show the blind spot.** Now shut the **far end** instead: on CORE
`interface Gi0/0` → `shutdown`. In GNS3/CML the virtual link usually keeps R1 Gi0/1
up/up (on real hardware with a switch or media converter in the path the result is the
same), so track 1 stays Up and R1 stays active for VLAN 10 — while it has no path to
the servers. PC10's traffic now crosses R1 and is dropped once OSPF removes the routes
(after the 40 s dead interval). Restore CORE Gi0/0.

**Task 7 — Route tracking.** On both routers:

```text
track 2 ip route 10.0.100.0 255.255.255.0 reachability
interface GigabitEthernet0/0.10
 standby 10 track 2 decrement 20
interface GigabitEthernet0/0.20
 standby 20 track 2 decrement 20
```

Repeat Task 6. When the OSPF adjacency to CORE dies, 10.0.100.0/24 leaves R1's routing
table, track 2 goes Down, priority 110 − 20 = 90 and R2 takes over VLAN 10. With both
objects down (local uplink failure) the priority is 70 — still below 100.

**Task 8 — Check the arithmetic.** Temporarily change R1 to `standby 10 track 2 decrement 10`
and repeat Task 6: priority 100 ties with R2, and the tie is won by the higher interface
address (R2, 10.0.10.3) — failover now depends on addressing, not on design. Restore
`decrement 20`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show standby brief` | R1, R2 | R1: grp 10 `110 P Active`, grp 20 `100 P Standby`; R2 the mirror image |
| `show standby GigabitEthernet0/0.10 10` | R1 | Version 2, vMAC `0000.0c9f.f00a`, `Preemption enabled, delay min 30 secs`, MD5 authentication, two tracked objects |
| `show track brief` | R1, R2 | Track 1 (interface line-protocol) and track 2 (IP route reachability) both `Up` |
| `show track 2` | R1 | `Reachability is Up (ospf)`, tracked by HSRP groups 10 and 20 |
| `show ip route 10.0.10.0` / `10.0.20.0` | CORE | Single best path via the active router for each VLAN (cost 20 vs 110) |
| `ping 10.0.100.1 -t` during Task 5/7 failures | PC10 | Short loss (hold 3 s + preempt), then recovery through R2 |
| `trace 10.0.100.1` (VPCS) | PC10, PC20 | PC10 via 10.0.10.2 (R1), PC20 via 10.0.20.3 (R2) in normal operation |

## 10. Expected Output

Representative output (timers and counters will differ):

```text
R1# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Gi0/0.10    10   110 P Active  local           10.0.10.3       10.0.10.1
Gi0/0.20    20   100 P Standby 10.0.20.3       local           10.0.20.1
```

```text
R1# show track brief
Track Type        Instance                   Parameter        State Last Change
1     interface   GigabitEthernet0/1         line-protocol    Up    00:12:04
2     ip route    10.0.100.0/24              reachability     Up    00:11:58
```

After shutting CORE Gi0/0 (Task 7), on R1:

```text
%TRACK-6-STATE: 2 ip route 10.0.100.0/24 reachability Up -> Down
%HSRP-5-STATECHANGE: GigabitEthernet0/0.10 Grp 10 state Active -> Speak
%HSRP-5-STATECHANGE: GigabitEthernet0/0.10 Grp 10 state Speak -> Standby

R1# show standby GigabitEthernet0/0.10 10 | include Priority|Track|Active router
  Active router is 10.0.10.3, priority 100 (expires in 2.416 sec)
  Priority 90 (configured 110)
    Track object 1 state Up decrement 20
    Track object 2 state Down decrement 20
```

```text
CORE# show ip route 10.0.10.0
Routing entry for 10.0.10.0/24
  Known via "ospf 1", distance 110, metric 20, type intra area
  * 10.255.13.1, from 10.0.0.1, via GigabitEthernet0/0
```

## 11. Troubleshooting Scenarios

**Fault A — Authentication mismatch**

- *Break it:* on R2 group 10 `standby 10 authentication md5 key-string WRONG_KEY_LAB` (then restore `CHANGE_ME_LAB_ONLY`).
- *Symptoms:* both routers `Active` for group 10; `Standby router is unknown`; PC10's gateway MAC flaps on SW1.
- *Diagnose:* `show standby Gi0/0.10 10` on both — each shows itself as active; `debug standby errors` reports authentication failures from the peer.
- *Fix:* identical key on every member.

**Fault B — Tracking without preemption on the peer**

- *Break it:* on R2 `no standby 10 preempt`.
- *Symptoms:* R1's uplink fails, R1's priority drops to 90 in `show standby`, but R1 **stays active** and VLAN 10 loses the servers.
- *Diagnose:* `show standby brief` on R2 — no `P` for group 10.
- *Root cause:* tracking only lowers R1's priority. A lower priority on the active router never hands over the role by itself; the standby needs preemption to claim it.
- *Fix:* `standby 10 preempt delay minimum 30` on R2.

**Fault C — VLAN missing from one trunk**

- *Break it:* on SW1 `interface Gi0/1` → `switchport trunk allowed vlan 10`.
- *Symptoms:* R1 and R2 are both active for group 20 (each believes it is alone). PC20's outbound traffic reaches R1, which answers ARP for the VIP, but CORE still returns VLAN 20 traffic through R2 (OSPF cost 10): R2's subinterface is up, it ARPs for PC20 on a VLAN the trunk drops, and the replies are lost. "Outbound works, return fails" is the clue.
- *Diagnose:* `show interfaces trunk` on SW1 — VLAN 20 not allowed/forwarding on Gi0/1; `show standby brief` shows `Standby router is unknown` on both routers; `show ip arp 10.0.20.10` on R2 is `Incomplete`.
- *Fix:* `switchport trunk allowed vlan 10,20`.

**Fault D — Recovering router causes an outage**

- *Break it:* on R1 change to `standby 10 preempt` (no delay) and `reload` R1.
- *Symptoms:* PC10 sees a second burst of loss a few seconds after R1 boots: R1 becomes active before OSPF to CORE is Full.
- *Diagnose:* compare the time of `%HSRP-5-STATECHANGE … -> Active` with `%OSPF-5-ADJCHG … to FULL` in `show logging`.
- *Fix:* `standby 10 preempt delay minimum 30`.

## 12. Final Solution

Each router runs HSRPv2 on both subinterfaces with hello 1 s / hold 3 s, preemption
with a 30 s minimum delay and MD5 authentication. R1 is active for VLAN 10 (priority
110) and R2 for VLAN 20. Both routers track their uplink (track 1) and the head-office
prefix 10.0.100.0/24 (track 2) with decrement 20 per object, so any loss of upstream
reachability moves the VLAN to the other router. OSPF costs make CORE return traffic
through the active gateway. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[CORE](configs/final/CORE.cfg) · [SW1](configs/final/SW1.cfg).

| Group | R1 | R2 | Tracking (both routers) |
|---|---|---|---|
| 10 (VLAN 10) | 110, preempt 30 s, Active | 100, preempt 30 s | track 1 −20, track 2 −20 |
| 20 (VLAN 20) | 100, preempt 30 s | 110, preempt 30 s, Active | track 1 −20, track 2 −20 |

## 13. Lessons Learned

- Load sharing with HSRP means **one group per VLAN with inverted priorities**; one group never forwards through two routers.
- Tracking works only when the decrement crosses the peer's priority **and** the peer preempts.
- Interface tracking sees only local failures. Route tracking catches upstream failures but is only as fast as the routing protocol — and it only works if the tracked prefix disappears when *this* router's uplink fails (if R1 and R2 had an OSPF adjacency across the LAN, R1 would still learn 10.0.100.0/24 via R2 and track 2 would stay Up; then track a more specific object or use IP SLA).
- `preempt delay minimum` prevents a freshly booted router from black-holing traffic before its routing protocol has converged.
- FHRP decides the outbound path; OSPF costs decide the return path — design both.

> **ملاحظة:** تتبّع الواجهة (Interface tracking) لا يكتشف إلا سقوط الواجهة المحلية؛ لاكتشاف سقوط المسار البعيد نتتبّع وجود المسار في جدول التوجيه (`track ip route`).

## 14. Cleanup and Reset

1. Restore any fault (trunk allowed list on SW1, authentication keys, preempt, decrement values) or reload the final configs.
2. To reuse R1/R2 without HSRP: under each subinterface `no standby 10` / `no standby 20`, then `no track 1`, `no track 2`; remove the subinterfaces with `no interface GigabitEthernet0/0.10` and `.20`; `no router ospf 1`.
3. Full reset: `write erase` and `reload` without saving on R1, R2, CORE and SW1 (SW1 also `delete flash:vlan.dat`); `clear ip` on the PCs.
4. GNS3: delete the project or rebuild it with `python3 tools/gns3_lab.py build ccna/18-first-hop-redundancy/labs/ccna-lab-18-02-hsrp-load-sharing-tracking --replace`. CML: Stop → Wipe → Delete.
