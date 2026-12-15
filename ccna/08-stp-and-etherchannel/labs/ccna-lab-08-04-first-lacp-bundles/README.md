# Lab 08-04 — First LACP Bundles: Layer 2 Trunk and Layer 3 Routed EtherChannel from Scratch

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-08-04-first-lacp-bundles` |
| Track / Module | CCNA — [08 STP and EtherChannel](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (4 nodes: fits CML-Free) |
| Requirements | 2 x Cisco IOSvL2 15.2 (CML licence or own images; CML-Free uses IOL-L2) or free Packet Tracer 3560/3650; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 2.4 |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- See why parallel links without EtherChannel waste bandwidth: spanning tree blocks all but one.
- Bundle two links into a Layer 2 LACP EtherChannel trunk (active/passive) and verify it as one STP port.
- Bundle two links into a Layer 3 routed LACP EtherChannel with an IP address on the port channel.
- Read `show etherchannel summary` flags and `show lacp neighbor`, and predict which LACP mode combinations form a bundle.
- Check the load-balancing method and prove that the bundle survives the loss of a member link.

## 2. Scenario

Two floor switches each route their own user VLAN. They are joined by four cables, but only one of them is
actually carrying traffic. The network team wants two cables bundled for the management trunk and two bundled
as a routed link between the floors, using the standard negotiation protocol (LACP) so that a miscabled port
cannot join a bundle silently.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| SW1 | Multilayer switch, gateway VLAN 10 | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| SW2 | Multilayer switch, gateway VLAN 20 | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| PC1, PC2 | Hosts | VPCS | PC-PT | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 x2 — licensed Cisco images included with CML; CML-Free substitutes IOL-L2. 4 nodes fit CML-Free.
- VPCS (free) or Packet Tracer PC-PT; CML uses an Alpine Linux node.
- Packet Tracer 8.x (free): use 3560 or 3650 switches (a 2960 cannot do Layer 3 EtherChannel). Map `Gi0/0–3` to `Gi1/0/1–4` and `Gi1/0` to `Gi1/0/5` on a 3650.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.11/24"] -- "eth0 — Gi1/0<br/>VLAN 10" --- SW1["SW1<br/>Vlan10 10.0.10.1<br/>Vlan99 10.0.99.1"]
    SW1 == "Po1: Gi0/0 + Gi0/1<br/>L2 LACP trunk, VLAN 99, native 999<br/>SW1 active / SW2 passive" === SW2["SW2<br/>Vlan20 10.0.20.1<br/>Vlan99 10.0.99.2"]
    SW1 == "Po2: Gi0/2 + Gi0/3<br/>L3 LACP routed 10.255.12.0/30<br/>.1 active / .2 active" === SW2
    SW2 -- "Gi1/0 — eth0<br/>VLAN 20" --- PC2["PC2<br/>10.0.20.12/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| SW1 | Vlan10 | 10.0.10.1/24 | Gateway USERS-A |
| SW1 | Vlan99 | 10.0.99.1/24 | Management over Po1 |
| SW1 | Po2 | 10.255.12.1/30 | Routed bundle |
| SW2 | Vlan20 | 10.0.20.1/24 | Gateway USERS-B |
| SW2 | Vlan99 | 10.0.99.2/24 | Management over Po1 |
| SW2 | Po2 | 10.255.12.2/30 | Routed bundle |
| PC1 | eth0 | 10.0.10.11/24 gw 10.0.10.1 | VLAN 10 |
| PC2 | eth0 | 10.0.20.12/24 gw 10.0.20.1 | VLAN 20 |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 10 | USERS-A | 10.0.10.0/24 | SW1 Gi1/0 | Local to SW1, routed |
| 20 | USERS-B | 10.0.20.0/24 | SW2 Gi1/0 | Local to SW2, routed |
| 99 | MGMT | 10.0.99.0/24 | Po1 (trunk) | Only VLAN on the L2 bundle |
| 999 | NATIVE-UNUSED | — | Po1 native | No user traffic |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline: two parallel trunks without EtherChannel**

Load the initial configs (Gi0/0 and Gi0/1 are separate trunks; Gi0/2–3 are shut). Then:

```text
SW2# show spanning-tree vlan 99
SW1# show etherchannel summary
```

One of the two links is `Altn BLK` on the non-root switch: two cables, one link's worth of bandwidth. There is no
port channel yet.

**Task 2 — Layer 2 LACP bundle (Po1)**

Members must match in speed, duplex, switchport mode, allowed VLANs and native VLAN before they bundle. They already
do, so add them to channel group 1:

```text
SW1(config)# interface range GigabitEthernet0/0 - 1
SW1(config-if-range)# channel-group 1 mode active
SW2(config)# interface range GigabitEthernet0/0 - 1
SW2(config-if-range)# channel-group 1 mode passive
```

IOS creates `Port-channel1` and copies the trunk settings to it. From now on change trunk settings on
`interface Port-channel1`, not on the members. Check:

```text
SW1# show etherchannel summary
SW1# show lacp neighbor
SW2# show spanning-tree vlan 99
SW1# ping 10.0.99.2
```

Po1 must be `(SU)` with both members `(P)`, and spanning tree now lists a single port, Po1, forwarding.

**Task 3 — Which modes form a bundle? (prediction, then test)**

Predict *bundle / no bundle* for each combination, then test the first three on Po1 by changing SW2's members
(`channel-group 1 mode <mode>`), checking `show etherchannel summary` each time:

| SW1 | SW2 | Your prediction | Result |
|---|---|---|---|
| active | passive | | |
| active | active | | |
| passive | passive | | |
| active | on | | |

`passive`/`passive` never bundles: both sides wait for the other to start LACP. `on` does not speak LACP at all,
so it cannot bundle with `active` (the LACP side keeps its members in an individual or suspended state). Return
SW2 to `passive`.

**Task 4 — Layer 3 routed LACP bundle (Po2)**

```text
SW1(config)# ip routing
SW1(config)# interface range GigabitEthernet0/2 - 3
SW1(config-if-range)# no switchport
SW1(config-if-range)# no ip address
SW1(config-if-range)# channel-group 2 mode active
SW1(config-if-range)# no shutdown
SW1(config)# interface Port-channel2
SW1(config-if)# no switchport
SW1(config-if)# ip address 10.255.12.1 255.255.255.252
SW1(config)# interface Vlan10
SW1(config-if)# ip address 10.0.10.1 255.255.255.0
SW1(config)# ip route 10.0.20.0 255.255.255.0 10.255.12.2
```

Configure SW2 the mirror way (10.255.12.2, Vlan20 10.0.20.1, route to 10.0.10.0/24 via 10.255.12.1).
`no switchport` goes on the members **before** they join the group so that the port channel is created as a
routed interface. The IP address belongs on `Port-channel2`, never on a member.

**Task 5 — Load balancing**

```text
SW1# show etherchannel load-balance
SW1(config)# port-channel load-balance src-dst-ip
```

A flow is always hashed to one member, so one PC-to-PC ping uses a single link; the bundle shares load across many
flows. On Catalyst hardware `test etherchannel load-balance interface port-channel 2 ip 10.0.10.11 10.0.20.12`
shows the chosen member; virtual images may not implement this command — if yours rejects it, compare the
member counters (`show interfaces Gi0/2 | include packets output` and the same for Gi0/3) while pinging from
PC1 to PC2.

**Task 6 — Member failure**

Start a continuous ping from PC1 to PC2 (`ping 10.0.20.12 -t` in VPCS), then on SW1 `interface Gi0/2` →
`shutdown`. Check `show etherchannel 2 summary` (Gi0/2 `(D)`, Po2 still `(RU)`) and count lost pings. Restore with
`no shutdown`.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show etherchannel summary` | SW1, SW2 | Po1 `(SU)` Layer 2 in use, Po2 `(RU)` Layer 3 in use, members `(P)`, protocol LACP |
| `show lacp neighbor` | SW1 | Partner system ID and port flags for each member (SW1 sees SW2 as passive on Po1) |
| `show interfaces trunk` | SW1 | Po1 is the trunk (not Gi0/0 or Gi0/1), native 999, VLAN 99 |
| `show spanning-tree vlan 99` | SW2 | A single STP port, Po1, forwarding |
| `show ip interface brief \| include Port` | SW1 | Port-channel2 has 10.255.12.1 and is up/up |
| `show etherchannel load-balance` | SW1 | `src-dst-ip` method |
| PC1 `ping 10.0.20.12` | PC1 | Routing across the Layer 3 bundle works, also with one member down |

## 10. Expected Output

Representative output (flags legend shortened).

```text
SW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        R - Layer3      S - Layer2
        U - in use      f - failed to allocate aggregator
Number of channel-groups in use: 2
Number of aggregators:           2

Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi0/0(P)    Gi0/1(P)
2      Po2(RU)         LACP      Gi0/2(P)    Gi0/3(P)
```

```text
SW1# show lacp neighbor
Flags:  S - Device is requesting Slow LACPDUs
        F - Device is requesting Fast LACPDUs
        A - Device is in Active mode       P - Device is in Passive mode

Channel group 1 neighbors

Partner's information:

                  LACP port                        Admin  Oper   Port    Port
Port      Flags   Priority  Dev ID          Age    key    Key    Number  State
Gi0/0     SP      32768     5000.0002.0000  12s    0x0    0x1    0x1     0x3C
Gi0/1     SP      32768     5000.0002.0000  12s    0x0    0x1    0x2     0x3C
```

With `passive` on both ends (Task 3):

```text
1      Po1(SD)         LACP      Gi0/0(I)    Gi0/1(I)
```

After shutting Gi0/2 (Task 6):

```text
2      Po2(RU)         LACP      Gi0/2(D)    Gi0/3(P)
```

## 11. Troubleshooting Scenarios

**Fault A — Member settings do not match**

- *Break it:* on SW2 `interface Gi0/1` → `switchport trunk allowed vlan 99,999`.
- *Symptoms:* Gi0/1 shows `(s)` suspended or `(I)` stand-alone; Po1 runs on one member.
- *Diagnose:* `show etherchannel summary`, `show logging | include EC`, `show interfaces Gi0/1 switchport` versus `show interfaces Po1 switchport`.
- *Root cause:* a member's trunk settings differ from the port channel's, so it cannot be bundled.
- *Fix:* configure trunk settings on `Port-channel1` (they propagate to members) or make the member identical.

**Fault B — IP address on a member instead of the port channel**

- *Break it:* on SW2 remove `channel-group 2` from Gi0/3 and give Gi0/3 `ip address 10.255.12.2 255.255.255.252`.
- *Symptoms:* overlapping-address error or Po2 losing its address; routing between PCs works on only one path or not at all.
- *Diagnose:* `show ip interface brief`, `show etherchannel 2 detail`.
- *Root cause:* in a Layer 3 bundle the members carry no addressing; the IP lives on the logical interface.
- *Fix:* `no ip address` on Gi0/3, `channel-group 2 mode active`.

**Fault C — LACP versus static mode**

- *Break it:* on SW2 Po2 members `channel-group 2 mode on`.
- *Symptoms:* SW1's members stay `(I)` or `(s)`; SW2 shows Po2 `(RU)` with `(P)` members — the two ends disagree.
- *Diagnose:* `show etherchannel summary` on **both** switches; `show lacp neighbor` on SW1 is empty for group 2.
- *Root cause:* `on` sends no LACPDUs, so the LACP side never finds a partner.
- *Fix:* `channel-group 2 mode active` on SW2.

## 12. Final Solution

Po1 bundles Gi0/0–1 with LACP (SW1 active, SW2 passive) as an 802.1Q trunk for management VLAN 99 with native
VLAN 999; spanning tree sees it as a single port. Po2 bundles Gi0/2–3 with LACP active on both sides as a routed
link 10.255.12.0/30 that carries traffic between VLAN 10 and VLAN 20 using static routes. Load balancing is
`src-dst-ip`. Configs: [SW1.cfg](configs/final/SW1.cfg) · [SW2.cfg](configs/final/SW2.cfg).

## 13. Lessons Learned

- EtherChannel turns parallel links into one logical link, so STP no longer blocks them and their capacity adds up across flows.
- LACP needs at least one `active` side; `passive`/`passive` and `active`/`on` never bundle.
- Configure a Layer 2 bundle's trunk settings on the port channel; configure a Layer 3 bundle's IP address on the port channel and `no switchport` on the members first.
- A single flow uses a single member: EtherChannel adds capacity and resilience, not per-flow speed.

> **ملاحظة:** في LACP يجب أن يكون أحد الطرفين على الأقل في وضع active، وعنوان IP في الـ EtherChannel من الطبقة الثالثة يوضع على واجهة Port-channel وليس على المنافذ الأعضاء.

### References

- IEEE 802.1AX — Link Aggregation: <https://standards.ieee.org/ieee/802.1AX/6768/>
- Cisco — Configuring EtherChannels (Catalyst configuration guides): <https://www.cisco.com/c/en/us/support/switches/catalyst-3650-series-switches/products-installation-and-configuration-guides-list.html>

## 14. Cleanup and Reset

1. **Undo faults** from section 11 and Task 3 mode changes.
2. **Reset the switches:** `write erase`, `delete flash:vlan.dat`, `reload` (answer `no` to *Save?*), then paste
   [configs/initial](configs/initial/). Port-channel interfaces disappear with the configuration.
3. **Reset the hosts:** VPCS `clear ip`, or restart the nodes.
4. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
