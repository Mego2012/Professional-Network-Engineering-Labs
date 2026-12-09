# Lab 16-01 — Structured Multi-Fault Troubleshooting (Layers 1–4)

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-16-01-multi-fault-troubleshooting` |
| Track / Module | CCNA — [16 Network Troubleshooting](../../README.md) |
| Level | 3 Advanced — seven simultaneous faults across Layers 1 to 4 |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9, IOSvL2 15.2, VPCS/Linux (free); 7 nodes exceed CML-Free (IOL substitution) — use CML Personal, GNS3, EVE-NG or free Packet Tracer 8.x — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.4, 2.1, 2.2, 3.1, 3.2, 3.4, 5.6 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Apply the structured troubleshooting process to a network that has **several simultaneous faults**.
- Practise bottom-up, divide-and-conquer and follow-the-path approaches and decide when to switch.
- Isolate faults at Layer 1 (interface state), Layer 2 (VLAN, trunk), Layer 3 (addressing, OSPF) and Layer 4 (ACL).
- Fix each fault with a minimal change, verify it, and record it in a ticket log.

## 2. Scenario

Monday morning, the help desk receives this ticket:

> "Nobody on the second floor can reach the file server SRV1 (10.0.100.10). Floor users on
> VLAN 10 (PC1) and VLAN 20 (PC2) are both affected. A contractor did 'some tidying' on the
> network on Friday evening and left no notes."

You have console access to every device. The **intended design** is documented below
(sections 4–6). Load `configs/initial/*` on every device and restore full connectivity
**PC1 ↔ SRV1** and **PC2 ↔ SRV1** without reading `configs/final/` until you are done.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Router-on-a-stick, OSPF | Cisco IOSv 15.9 | ISR4331 / 2911 | 1 |
| R2, R3 | OSPF routers | Cisco IOSv 15.9 | ISR4331 / 2911 | 2 |
| SW1 | Access switch | Cisco IOSvL2 15.2 | 2960-24TT | 1 |
| PC1, PC2 | Clients | VPCS | PC-PT | 2 |
| SRV1 | Server | VPCS / Linux | Server-PT | 1 |

> **Packet Tracer mapping:** 2960 → trunk `Gi0/1`, PC1 `Fa0/1`, PC2 `Fa0/2`; remove
> `switchport trunk encapsulation dot1q`. ISR4331 → `Gi0/0/0`–`Gi0/0/2`.

> **Requirements and licensing:** IOSv and IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3 and EVE-NG need a legally obtained copy). CML-Free runs IOL-XE/IOL-L2 instead, but this lab has 7 nodes and exceeds its 5-node limit. VPCS and Linux hosts are free. Packet Tracer 8.x is free with a Networking Academy account.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.10/24<br/>GW 10.0.10.1"] -- "Gi0/1 VLAN 10" --- SW1
    PC2["PC2<br/>10.0.20.10/24<br/>GW 10.0.20.1"] -- "Gi0/2 VLAN 20" --- SW1
    SW1["SW1<br/>Vlan99 10.0.99.2"] == "Gi0/0 — trunk 10,20,99 native 999 — Gi0/0" === R1["R1<br/>RID 10.0.0.1<br/>.10 .20 .99 subinterfaces"]
    R1 -- "Gi0/1 .1 — 10.255.12.0/30 — Gi0/0 .2" --- R2["R2<br/>RID 10.0.0.2"]
    R2 -- "Gi0/1 .1 — 10.255.23.0/30 — Gi0/0 .2" --- R3["R3<br/>RID 10.0.0.3"]
    R3 -- "Gi0/1 10.0.100.1/24" --- SRV1["SRV1<br/>10.0.100.10"]
```

All routers: OSPF process 1, **area 0** everywhere, `passive-interface default` with transit links
non-passive, network type point-to-point on router links, reference bandwidth 10 Gbps. Security
policy: **no** filtering is required between users and SRV1.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0.10 | 10.0.10.1/24 | VLAN 10 gateway |
| R1 | Gi0/0.20 | 10.0.20.1/24 | VLAN 20 gateway |
| R1 | Gi0/0.99 | 10.0.99.1/24 | MGMT gateway |
| R1 | Gi0/1 | 10.255.12.1/30 | To R2 |
| R2 | Lo0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | To R1 |
| R2 | Gi0/1 | 10.255.23.1/30 | To R3 |
| R3 | Lo0 | 10.0.0.3/32 | Router ID |
| R3 | Gi0/0 | 10.255.23.2/30 | To R2 |
| R3 | Gi0/1 | 10.0.100.1/24 | Server LAN |
| SW1 | Vlan99 | 10.0.99.2/24 | Management |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | VLAN 10 |
| PC2 | eth0 | 10.0.20.10/24, GW 10.0.20.1 | VLAN 20 |
| SRV1 | eth0 | 10.0.100.10/24, GW 10.0.100.1 | File server |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports |
|---|---|---|---|---|
| 10 | USERS-A | 10.0.10.0/24 | 10.0.10.1 | Gi0/1 |
| 20 | USERS-B | 10.0.20.0/24 | 10.0.20.1 | Gi0/2 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | SVI |
| 666 | BLACKHOLE | — | — | Gi0/3, Gi1/0–Gi1/3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Trunk native |

## 7. Configuration Files

| Device | Initial (broken) | Final (fixed) |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

Work the ticket with the process from the module. Keep a log table like this as you go:

| # | Time | Device | Evidence | Hypothesis | Change | Result |
|---|---|---|---|---|---|---|

**Task 1 — Define and scope.** From PC1 and PC2: `ping 10.0.100.10`, `ping <own gateway>`. Write down
exactly which tests fail. (Expected: both PCs fail even to their gateways — a strong hint that
something local is broken in addition to anything further away.)

**Task 2 — Divide and conquer from the middle.** On R1, run `show ip interface brief`,
`show ip route` and `show ip ospf neighbor`. Is R1 learning 10.0.100.0/24? Does it have any OSPF
neighbor? This splits the problem into an *access side* (PCs → R1) and a *routed side* (R1 → R3).

**Task 3 — Access side, bottom-up.** On SW1: `show interfaces status`, `show vlan brief`,
`show interfaces trunk`, `show mac address-table`. On R1: `show running-config | section interface GigabitEthernet0/0`.
Compare every value with sections 5 and 6.

**Task 4 — Routed side, follow the path.** Hop by hop R1 → R2 → R3: interface status, OSPF interface
state (`show ip ospf interface brief`), passive interfaces (`show ip protocols`), neighbor state, area IDs.

**Task 5 — Above Layer 3.** When `show ip route 10.0.100.0` on R1 is correct but a PC still fails,
`traceroute` from the PC and check ACLs on every interface along the path
(`show ip interface | include line protocol|access list`).

**Task 6 — Verify end to end, then compare.** When everything works, diff your running configs against
`configs/final/` (`diff` on the exported files) to confirm you found every fault and introduced nothing new.

## 9. Verification

| Command | Device | Fixed-state result |
|---|---|---|
| `show interfaces trunk` | SW1 | Gi0/0 trunking, native 999, allowed and forwarding 10,20,99,999 |
| `show vlan brief` | SW1 | Gi0/1 in VLAN 10, Gi0/2 in VLAN 20 |
| `show ip interface brief` | R1, R2, R3 | All used interfaces up/up with documented addresses |
| `show ip ospf neighbor` | R2 | Two neighbors (10.0.0.1, 10.0.0.3) `FULL/  -` |
| `show ip ospf interface brief` | R3 | Gi0/0 and Gi0/1 in area 0 |
| `show ip route ospf` | R1 | `O 10.0.100.0/24 [110/30] via 10.255.12.2` |
| `show ip interface Gi0/1 \| include access list` | R3 | "Outgoing access list is not set" |
| `ping 10.0.100.10`, `trace 10.0.100.10` | PC1, PC2 | Replies; path 10.0.x.1 → 10.255.12.2 → 10.255.23.2 → 10.0.100.10 |

## 10. Expected Output

Representative output in the **broken** state (useful evidence):

```text
SW1# show interfaces trunk
Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,99,999
```

```text
R1# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Lo0          1     0               10.0.0.1/32        1     LOOP  0/0
Gi0/1        1     0               10.255.12.1/30     10    P2P   0/0
Gi0/0.99     1     0               10.0.99.1/24       10    DR    0/0
Gi0/0.20     1     0               10.0.20.1/24       10    DR    0/0
R1# show ip protocols | section Passive
  Passive Interface(s):
    GigabitEthernet0/0.10
    GigabitEthernet0/0.20
    GigabitEthernet0/0.99
    GigabitEthernet0/1
    ...
```

(Gi0/0.10 is missing from OSPF entirely because its address 10.0.11.1 does not match
`network 10.0.10.0 0.0.0.255`.)

```text
R2# show ip interface brief | include 0/1
GigabitEthernet0/1     10.255.23.1     YES manual administratively down down
```

```text
R3# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Gi0/0        1     1               10.255.23.2/30     10    P2P   0/0
Gi0/1        1     0               10.0.100.1/24      10    DR    0/0
```

Representative output in the **fixed** state:

```text
R1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 13 subnets, 3 masks
O        10.0.0.2/32 [110/11] via 10.255.12.2, 00:02:11, GigabitEthernet0/1
O        10.0.0.3/32 [110/21] via 10.255.12.2, 00:01:40, GigabitEthernet0/1
O        10.0.100.0/24 [110/30] via 10.255.12.2, 00:01:40, GigabitEthernet0/1
O        10.255.23.0/30 [110/20] via 10.255.12.2, 00:02:11, GigabitEthernet0/1

PC2> trace 10.0.100.10
trace to 10.0.100.10, 8 hops max, press Ctrl+C to stop
 1   10.0.20.1      1.120 ms
 2   10.255.12.2    2.004 ms
 3   10.255.23.2    2.911 ms
 4   *10.0.100.10   3.507 ms
```

## 11. Troubleshooting Scenarios

The initial configs contain **seven** faults. Try to find them yourself first; the answers follow.

<details><summary>Fault 1 — Layer 1: R2 Gi0/1 administratively down</summary>

- *Symptoms:* R3 has no OSPF neighbor; R2 shows only R1 as neighbor; 10.255.23.0/30 not in R1's table.
- *Diagnostics:* `show ip interface brief` on R2 → "administratively down down".
- *Root cause:* `shutdown` on R2 Gi0/1.
- *Fix:* `interface Gi0/1` → `no shutdown`.

</details>

<details><summary>Fault 2 — Layer 2: PC1 access port in the wrong VLAN</summary>

- *Symptoms:* PC1 cannot ping its gateway 10.0.10.1 even after the trunk is fixed.
- *Diagnostics:* `show vlan brief` / `show interfaces Gi0/1 switchport` → access VLAN 20.
- *Root cause:* SW1 Gi0/1 configured with `switchport access vlan 20`.
- *Fix:* `switchport access vlan 10`.

</details>

<details><summary>Fault 3 — Layer 2: VLAN 20 not allowed on the trunk</summary>

- *Symptoms:* PC2 cannot ping 10.0.20.1; `show mac address-table vlan 20` shows only PC2, never R1's MAC.
- *Diagnostics:* `show interfaces trunk` → allowed 10,99,999.
- *Root cause:* VLAN 20 missing from the allowed list.
- *Fix:* `switchport trunk allowed vlan add 20`.

</details>

<details><summary>Fault 4 — Layer 3: wrong gateway address on R1 Gi0/0.10</summary>

- *Symptoms:* PC1 (now in the right VLAN) still cannot ping 10.0.10.1; R1 `show ip interface brief`
  shows Gi0/0.10 as 10.0.11.1. VLAN 10 is also absent from OSPF.
- *Diagnostics:* `show ip interface brief`, `show running-config interface Gi0/0.10`, PC1 `arp` shows no entry.
- *Root cause:* typo in the subinterface address.
- *Fix:* `ip address 10.0.10.1 255.255.255.0` on Gi0/0.10.

</details>

<details><summary>Fault 5 — Layer 3 routing: R1 transit interface passive</summary>

- *Symptoms:* R1 and R2 have no OSPF adjacency even though the link pings.
- *Diagnostics:* `show ip protocols` lists Gi0/1 as passive; `show ip ospf interface Gi0/1` →
  "No Hellos (Passive interface)".
- *Root cause:* `no passive-interface GigabitEthernet0/1` is missing under `passive-interface default`.
- *Fix:* `router ospf 1` → `no passive-interface GigabitEthernet0/1`.

</details>

<details><summary>Fault 6 — Layer 3 routing: OSPF area mismatch R2–R3</summary>

- *Symptoms:* after Fault 1 is fixed, R2 and R3 still do not become neighbors; with
  `debug ip ospf adj` R2 logs a message similar to "Rcv pkt from 10.255.23.2, GigabitEthernet0/1,
  area 0.0.0.0 mismatched area 0.0.0.1 in the header".
- *Diagnostics:* `show ip ospf interface brief` on R3 → Gi0/0 in area 1.
- *Root cause:* `network 10.255.23.0 0.0.0.3 area 1` on R3.
- *Fix:* `no network 10.255.23.0 0.0.0.3 area 1`, `network 10.255.23.0 0.0.0.3 area 0`.

</details>

<details><summary>Fault 7 — Layer 4 policy: ACL on R3 blocks VLAN 20</summary>

- *Symptoms:* PC1 reaches SRV1; PC2 does not. `traceroute` from PC2 reaches 10.255.23.2 and then stops
  (`* * *`); R1 has the route.
- *Diagnostics:* `show ip interface Gi0/1` on R3 → "Outgoing access list is 101"; `show access-lists 101`
  → deny line matches increasing.
- *Root cause:* ACL 101 (`deny ip 10.0.20.0 0.0.0.255 any`) applied outbound toward the servers — not part
  of the documented policy.
- *Fix:* `interface Gi0/1` → `no ip access-group 101 out`, then `no access-list 101`.

</details>

## 12. Final Solution

After the seven fixes the network matches the design: SW1 carries VLANs 10/20/99 on the trunk with
correct access ports; R1's subinterfaces use the documented gateways; R1–R2–R3 form OSPF point-to-point
adjacencies in area 0 with only LANs passive; and no ACL filters user traffic to SRV1. Fixed configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [SW1](configs/final/SW1.cfg).

Summary ticket entry:

| # | Layer | Device | Root cause | Fix |
|---|---|---|---|---|
| 1 | L1 | R2 | Gi0/1 shutdown | `no shutdown` |
| 2 | L2 | SW1 | Gi0/1 access VLAN 20 | `switchport access vlan 10` |
| 3 | L2 | SW1 | VLAN 20 not allowed on trunk | `switchport trunk allowed vlan add 20` |
| 4 | L3 | R1 | Gi0/0.10 address 10.0.11.1 | `ip address 10.0.10.1 255.255.255.0` |
| 5 | L3 | R1 | Transit Gi0/1 passive | `no passive-interface Gi0/1` |
| 6 | L3 | R3 | OSPF area 1 on Gi0/0 | network statement in area 0 |
| 7 | L4 | R3 | Unauthorized ACL 101 | remove ACL |

## 13. Lessons Learned

- Multiple faults mask each other: fixing one may not change the symptom. Re-test after every change and keep going.
- Starting in the middle (R1's routing table and neighbors) split the problem into two halves quickly.
- Compare against documentation, not memory — every fault here is visible as a difference from the design tables.
- "Interface is up and pings" does not mean a routing protocol uses it: check passive state and areas.
- When L3 is correct but traffic fails for one subnet only, suspect a policy (ACL) on the path.
- Enable configuration change logging (`archive` / `log config`) so the next "contractor" leaves a trail.

> **ملاحظة:** عند وجود أكثر من عطل في نفس الوقت، قد لا يتغير العَرَض بعد إصلاح عطل واحد؛ أعد الاختبار بعد كل تغيير واستمر بنفس المنهجية.

## 14. Cleanup and Reset

1. **Repeat the fault hunt:** erase the devices (`write erase`, plus `delete flash:vlan.dat` on SW1, then `reload` without
   saving) and push the faulty configs again with
   `python3 tools/gns3_lab.py push <lab-dir> --server <url> --configs initial`, or rebuild the project with
   `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs initial`.
   In CML, re-import the topology exported by `python3 tools/cml_lab.py` with the initial configs or paste
   `configs/initial/*.cfg` from each console.
2. **Hosts:** reset the VPCS addresses (`clear ip` / `ip 10.0.10.10/24 10.0.10.1` etc.) or reboot the Linux server.
3. **Debugs:** if you used any `debug` command, run `undebug all` and `terminal no monitor` before leaving a session.
4. **Emulator project:** delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`) or stop,
   wipe and delete the CML lab.
5. **Packet Tracer:** close without saving or reopen your copy of the initial build.
