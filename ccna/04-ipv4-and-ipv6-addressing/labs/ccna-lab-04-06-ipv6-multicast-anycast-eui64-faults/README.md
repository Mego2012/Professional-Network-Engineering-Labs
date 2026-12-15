# Lab 04-06 — IPv6 Address-Type Forensics: Multicast, Anycast and EUI-64 Faults

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-04-06-ipv6-multicast-anycast-eui64-faults` |
| Track / Module | CCNA — [04 IPv4 and IPv6 Addressing](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes: fits CML-Free); not Packet Tracer |
| Requirements | 2 x Cisco IOSv 15.9 + 1 x IOSvL2 15.2 (CML licence or own images; CML-Free uses IOL); free Debian/Ubuntu containers with python3; Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.8, 1.9.b, 1.9.c, 1.9.d |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Predict every IPv6 multicast group an interface must join (all-nodes, all-routers, solicited-node for each unicast and anycast address, MLD and PIM groups) and the Ethernet MAC each group maps to.
- Prove the prediction on IOS and Linux, and in captures of Duplicate Address Detection and Neighbor Solicitation.
- Enable IPv6 multicast routing, identify the MLD querier and read which groups the hosts listen to.
- Use multicast scope correctly and explain why two groups with different scopes can share one Ethernet MAC.
- Isolate and fix four planted faults involving anycast, multicast and modified EUI-64 addresses.

## 2. Scenario

A lab LAN was set up by a contractor who has left. Four tickets are open:

1. "R2 logs duplicate-address messages on the LAN since the shared resolver address was added."
2. "R1 cannot reach R2's management loopback over the back-to-back link."
3. "The telemetry receiver on PC2 never gets the multicast samples PC1 sends, although tcpdump on PC2 shows the frames arriving."
4. "After fixing the link, R1 still cannot manage R2, but the LAN can."

Before touching the tickets you must document what a healthy IPv6 interface looks like at the multicast level,
because every one of these faults shows up there first.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | LAN router, MLD querier, anycast instance | Cisco IOSv 15.9 | not suitable | 1 |
| R2 | LAN router, anycast instance, management ACL | Cisco IOSv 15.9 | not suitable | 1 |
| SW1 | LAN switch (VLAN 10) | Cisco IOSvL2 15.2 | not suitable | 1 |
| PC1 | Host and multicast sender | Debian/Ubuntu container | not suitable | 1 |
| PC2 | Host and multicast receiver | Debian/Ubuntu container | not suitable | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x2 and IOSvL2 15.2 — licensed Cisco images included with CML; CML-Free substitutes IOL/IOL-L2. 5 nodes fit CML-Free.
- Linux containers (free): `apt install python3 iproute2 tcpdump iputils-ping`. Copy [scripts/mcast_rx.py](scripts/mcast_rx.py) and [scripts/mcast_tx.py](scripts/mcast_tx.py) to PC2 and PC1.
- Wireshark (free) on the emulator host.
- Packet Tracer cannot show MLD state or run the Linux tests, so it is not suitable for this lab.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>SLAAC EUI-64<br/>MAC 52:54:00:00:10:11"] -- "eth0 — Gi0/2" --- SW1["SW1<br/>VLAN 10"]
    PC2["PC2<br/>SLAAC EUI-64<br/>MAC 52:54:00:00:10:12"] -- "eth0 — Gi0/3" --- SW1
    SW1 -- "Gi0/0 — Gi0/0<br/>2001:db8:0:10::/64" --- R1["R1<br/>::1, fe80::1, ::53 anycast<br/>Lo0 2001:db8::1"]
    SW1 -- "Gi0/1 — Gi0/0<br/>2001:db8:0:10::/64" --- R2["R2<br/>::2, fe80::2, ::53 anycast<br/>Lo0 2001:db8::2"]
    R1 -- "Gi0/1 — Gi0/1<br/>2001:db8:ffff:12::/64 EUI-64<br/>MAC 5254.00ab.2101 / .2102" --- R2
```

## 5. IP Addressing Table

| Device | Interface | IPv6 address(es) | MAC | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 2001:db8:0:10::1/64, fe80::1, 2001:db8:0:10::53/64 anycast | image default | LAN |
| R1 | Gi0/1 | 2001:db8:ffff:12:5054:ff:feab:2101/64 (EUI-64) | 5254.00ab.2101 | To R2 |
| R1 | Lo0 | 2001:db8::1/128 | — | Management |
| R2 | Gi0/0 | 2001:db8:0:10::2/64, fe80::2, 2001:db8:0:10::53/64 anycast | image default | LAN |
| R2 | Gi0/1 | 2001:db8:ffff:12:5054:ff:feab:2102/64 (EUI-64) | 5254.00ab.2102 | To R1 |
| R2 | Lo0 | 2001:db8::2/128 | — | Management, protected by `MGMT-IN` |
| PC1 | eth0 | SLAAC 2001:db8:0:10:5054:ff:fe00:1011/64 | 52:54:00:00:10:11 | Multicast sender |
| PC2 | eth0 | SLAAC 2001:db8:0:10:5054:ff:fe00:1012/64 | 52:54:00:00:10:12 | Multicast receiver |

Application multicast group: **ff05::db8:10** (site-local scope), UDP port 5010.

## 6. VLAN Table

| VLAN | Name | Prefix | SW1 ports | Notes |
|---|---|---|---|---|
| 10 | LAN10 | 2001:db8:0:10::/64 | Gi0/0 (R1), Gi0/1 (R2), Gi0/2 (PC1), Gi0/3 (PC2) | MLD snooping off: multicast is flooded in the VLAN |
| 666 | BLACKHOLE | — | Gi1/0–3 | Unused, shutdown |

## 7. Configuration Files

| Device | Initial (with faults) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Host scripts: [scripts/mcast_rx.py](scripts/mcast_rx.py) (join a group and print datagrams) and
[scripts/mcast_tx.py](scripts/mcast_tx.py) (send numbered datagrams). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and prepare the hosts**

Load the initial configs (they contain the faults). On PC1 and PC2 set the fixed MAC and EUI-64 SLAAC:

```bash
sudo ip link set eth0 down
sudo ip link set eth0 address 52:54:00:00:10:11       # PC2: 52:54:00:00:10:12
sudo sysctl -w net.ipv6.conf.eth0.addr_gen_mode=0
sudo ip link set eth0 up
```

**Task 2 — Predict the multicast groups (worksheet)**

Without looking at any device, fill this table. For each solicited-node group take the **last 24 bits** of the
unicast or anycast address and append them to `ff02::1:ff00:0/104`. Map every group to a MAC by putting
`33:33` in front of the **last 32 bits** of the group address.

| Interface | Groups it must join | Ethernet MACs |
|---|---|---|
| R1 Gi0/0 | ff02::1, ff02::2, solicited-node for ::1/fe80::1, solicited-node for ::53 | ? |
| R1 Gi0/1 | ff02::1, ff02::2, solicited-node for the EUI-64 address | ? |
| PC1 eth0 | ff02::1, solicited-node for the SLAAC/link-local ID | ? |
| — | ff05::db8:10 (application) | ? |
| — | ff02::db8:10 | ? |

Questions to answer in writing: why do R1's `2001:db8:0:10::1` and `fe80::1` need only **one** solicited-node
group? Why does PC1 also need only one? Why does a host never join ff02::2?

**Task 3 — Verify the prediction**

```text
R1# show ipv6 interface GigabitEthernet0/0
R1# show ipv6 interface GigabitEthernet0/1
```

```bash
ip -6 maddr show dev eth0          # PC1: groups and their 33:33 link-layer addresses
```

Capture Duplicate Address Detection: on PC1 run `sudo tcpdump -n -e -i eth0 'icmp6 and ip6[40] == 135'`, then on
PC2 bounce the interface (`sudo ip link set eth0 down && sudo ip link set eth0 up`). The DAD Neighbor
Solicitation from PC2 has source `::`, destination `ff02::1:ff00:1012` and destination MAC `33:33:ff:00:10:12`
— check them against your worksheet. Note that PC1 still receives the frame because SW1 floods multicast
(MLD snooping is off) and tcpdump captures in promiscuous mode.

Compare your worksheet line by line. Any group that IOS lists and you did not predict must be explained
(after Task 4 you will see ff02::d and ff02::16 as well).

**Task 4 — Multicast routing, the MLD querier and listeners**

```text
R1(config)# ipv6 multicast-routing
R2(config)# ipv6 multicast-routing
```

On IOS this single command enables PIM and MLD on every IPv6 interface. Check:

```text
R1# show ipv6 mld interface GigabitEthernet0/0
R2# show ipv6 mld interface GigabitEthernet0/0
R1# show ipv6 mld groups GigabitEthernet0/0
R1# show ipv6 interface GigabitEthernet0/0 | section Joined
```

The router with the lowest link-local address (fe80::1, R1) becomes the MLD querier. `show ipv6 mld groups`
lists what the hosts reported: their solicited-node groups, and later ff05::db8:10. Routers now also join
ff02::d (all PIM routers) and ff02::16 (MLDv2 reports).

**Task 5 — Ticket 3: the multicast application (scope versus MAC)**

The contractor's run book starts the receiver like this on PC2 — run it exactly as written:

```bash
python3 mcast_rx.py ff02::db8:10 --iface eth0 --port 5010
```

and the sender on PC1:

```bash
python3 mcast_tx.py ff05::db8:10 --iface eth0 --port 5010 --count 10
```

The receiver prints nothing. Investigate on PC2:

```bash
sudo tcpdump -n -e -i eth0 udp port 5010        # frames arrive, dst MAC 33:33:0d:b8:00:10
ip -6 maddr show dev eth0                        # the joined group is ff02::db8:10, not ff05::db8:10
```

Explain: both groups end in `0db8:0010`, so both map to `33:33:0d:b8:00:10`. The NIC's MAC filter accepts the
frame, but the IPv6 layer discards it because the host is not a member of ff05::db8:10. Fix the receiver to join
ff05::db8:10 and repeat. Then check `show ipv6 mld groups` on R1 — the new group appears with PC2's link-local
as the last reporter. Finally, state which scope the application should use if receivers ever sit behind R2 on
another subnet (not ff02: link-local scope is never routed).

**Task 6 — Ticket 1: shared service address without the anycast flag**

```text
R2# show ipv6 interface GigabitEthernet0/0 | include 53|DUP
R1# show ipv6 interface GigabitEthernet0/0 | include 53|DUP
R2# show logging | include DUPLICATE
```

Both routers configured `2001:db8:0:10::53/64` as ordinary unicast, so DAD treats the second (or both) as a
duplicate and marks it `[DUP]`. Reconfigure on **both** routers:

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)# no ipv6 address 2001:db8:0:10::53/64
R1(config-if)# ipv6 address 2001:db8:0:10::53/64 anycast
```

Verify `[ANY]` on both, then from PC1 `ping -6 -c 3 2001:db8:0:10::53` and `ip -6 neigh show 2001:db8:0:10::53`:
the neighbor entry holds the MAC of whichever router answered first. Capture the Neighbor Advertisements with
`tcpdump -n -v -i eth0 'icmp6 and ip6[40] == 136'` — both routers answer; for an anycast target the advertisement
is expected to have the Override flag cleared, so the first answer is not overwritten by the second.

**Task 7 — Ticket 2: duplicate EUI-64 link-local on the back-to-back link**

```text
R1# ping 2001:db8::2
R2# show ipv6 interface GigabitEthernet0/1
R2# show interfaces GigabitEthernet0/1 | include address
R2# show logging | include DUPLICATE
```

R2 Gi0/1 carries `mac-address 5254.00ab.2101` — the same as R1 Gi0/1 (copied from R1's config). Both interfaces
derive `fe80::5054:ff:feab:2101` and the same global address, DAD fails, and when the **link-local** address is
a duplicate IOS stops processing IPv6 on that interface. Fix R2:

```text
R2(config)# interface GigabitEthernet0/1
R2(config-if)# mac-address 5254.00ab.2102
R2(config-if)# shutdown
R2(config-if)# no shutdown
```

Recalculate R2's addresses (`fe80::5054:ff:feab:2102`, `2001:db8:ffff:12:5054:ff:feab:2102`) and confirm that R1's
static route next hop `FE80::5054:FF:FEAB:2102` now resolves (`show ipv6 neighbors GigabitEthernet0/1`). If the
duplicate state persists on R1 as well, bounce R1 Gi0/1 too.

**Task 8 — Ticket 4: EUI-64 written without inverting the U/L bit**

`ping 2001:db8::2` from R1 still fails, while `ping -6 2001:db8::2` from PC1 works.

```text
R2# show ipv6 access-list MGMT-IN
R1# show ipv6 interface brief GigabitEthernet0/1
```

The ACL permits `2001:DB8:FFFF:12:5254:FF:FEAB:2101`, but R1's real address is `...:5054:ff:feab:2101`: whoever
wrote the ACL copied the MAC (`52`) instead of inverting bit 7 (`50`). Line 30 (`deny ... log`) counts R1's
packets. Fix line 10:

```text
R2(config)# ipv6 access-list MGMT-IN
R2(config-ipv6-acl)# no sequence 10
R2(config-ipv6-acl)# sequence 10 permit ipv6 host 2001:DB8:FFFF:12:5054:FF:FEAB:2101 host 2001:DB8::2
```

Retest from R1, then write the post-incident note: one sentence per ticket naming the address type involved
and the rule that was broken.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show ipv6 interface Gi0/0` | R1, R2 | Joined groups match the worksheet; `::53` flagged `[ANY]`, nothing `[DUP]` |
| `ip -6 maddr show dev eth0` | PC1, PC2 | Host groups and their `33:33` MACs; PC2 member of ff05::db8:10 |
| `tcpdump ... ip6[40] == 135` | PC1 | DAD NS sent from `::` to the solicited-node group and its `33:33:ff` MAC |
| `show ipv6 mld interface Gi0/0` | R1, R2 | R1 (fe80::1) is the MLD querier |
| `show ipv6 mld groups` | R1 | Hosts' solicited-node groups and ff05::db8:10 are reported |
| `python3 mcast_rx.py ff05::db8:10` | PC2 | Datagrams from PC1 are delivered to the application |
| `show ipv6 interface Gi0/1` | R1, R2 | Distinct EUI-64 link-local and global addresses, no `[DUP]` |
| `ping 2001:db8::2` | R1 | Back-to-back link and `MGMT-IN` both correct |
| `show ipv6 access-list MGMT-IN` | R2 | Line 10 matches R1's traffic; line 30 stops incrementing |

## 10. Expected Output

Answer key for Task 2:

| Interface / group | Groups | Ethernet MACs |
|---|---|---|
| R1 Gi0/0 | ff02::1, ff02::2, ff02::1:ff00:1, ff02::1:ff00:53 | 33:33:00:00:00:01, 33:33:00:00:00:02, 33:33:ff:00:00:01, 33:33:ff:00:00:53 |
| R1 Gi0/1 | ff02::1, ff02::2, ff02::1:ffab:2101 | …, 33:33:ff:ab:21:01 |
| PC1 eth0 | ff02::1, ff02::1:ff00:1011 | 33:33:00:00:00:01, 33:33:ff:00:10:11 |
| ff05::db8:10 | — | 33:33:0d:b8:00:10 |
| ff02::db8:10 | — | 33:33:0d:b8:00:10 (same MAC) |

Representative output after all fixes (addresses and timers will differ):

```text
R1# show ipv6 interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  IPv6 is enabled, link-local address is FE80::1
  No Virtual link-local address(es):
  Global unicast address(es):
    2001:DB8:0:10::1, subnet is 2001:DB8:0:10::/64
    2001:DB8:0:10::53, subnet is 2001:DB8:0:10::/64 [ANY]
  Joined group address(es):
    FF02::1
    FF02::2
    FF02::D
    FF02::16
    FF02::1:FF00:1
    FF02::1:FF00:53
  MTU is 1500 bytes
  ND DAD is enabled, number of DAD attempts: 1
```

```text
R1# show ipv6 mld groups GigabitEthernet0/0
MLD Connected Group Membership
Group Address                           Interface          Uptime    Expires
FF02::1:FF00:1011                       GigabitEthernet0/0 00:12:40  00:03:51
FF02::1:FF00:1012                       GigabitEthernet0/0 00:12:38  00:03:49
FF05::DB8:10                            GigabitEthernet0/0 00:00:41  00:03:38

R1# show ipv6 mld interface GigabitEthernet0/0 | include querying
  MLD querying router is FE80::1 (this system)
```

```text
PC2$ ip -6 maddr show dev eth0
2:	eth0
	link  33:33:00:00:00:01
	link  33:33:ff:00:10:12
	link  33:33:0d:b8:00:10
	inet6 ff05::db8:10
	inet6 ff02::1:ff00:1012
	inet6 ff02::1
```

Before the Task 7 fix (representative message):

```text
%IPV6_ND-4-DUPLICATE: Duplicate address FE80::5054:FF:FEAB:2101 on GigabitEthernet0/1
R2# show ipv6 interface GigabitEthernet0/1 | include link-local
  IPv6 is tentative, link-local address is FE80::5054:FF:FEAB:2101 [DUP]
```

## 11. Troubleshooting Scenarios

The four tickets in Tasks 5–8 are the primary troubleshooting scenarios. Use this summary to re-break the lab
for practice, plus one extra fault.

| Fault | Break it | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| A Anycast flag missing | remove `anycast` from `::53` on both routers | `[DUP]` and DUPLICATE log on one or both routers; resolver address flaps | `show ipv6 interface Gi0/0 \| include 53` | shared address treated as unicast, DAD fails | reconfigure with `anycast` |
| B Cloned MAC | `mac-address 5254.00ab.2101` on R2 Gi0/1 | no IPv6 over the back-to-back link | `show ipv6 interface Gi0/1`, `show logging` | identical EUI-64 link-local → IPv6 disabled on the interface | unique MAC, bounce the interface |
| C Wrong multicast scope | receiver joins ff02::db8:10 | frames arrive (same `33:33:0d:b8:00:10` MAC) but the application sees nothing | `tcpdump -e`, `ip -6 maddr` | IPv6 membership is checked on the full 128-bit group, not the MAC | join ff05::db8:10 |
| D U/L bit not inverted | ACL line 10 uses `5254:ff:feab:2101` | R1 cannot reach R2 Lo0; the LAN can | `show ipv6 access-list MGMT-IN` (line 30 counts) | EUI-64 rule applied incorrectly when the ACL was written | `5054:ff:feab:2101` |

**Extra Fault E — Multicast hop limit**

- *Break it:* run the sender on PC1 with `--hops 0`.
- *Symptoms:* with `--hops 0` nothing leaves PC1 at all (the datagram is only looped back locally if loopback is enabled); with `--hops 1` it never crosses a router.
- *Diagnose:* `tcpdump -n -v -i eth0 udp port 5010` on PC1 shows the `hlim` value, or nothing.
- *Root cause:* the multicast hop limit, like the scope, limits how far a group's traffic can travel; routing it further also needs PIM and an RP, which is beyond CCNA.
- *Fix:* use the default `--hops 1` on this LAN.

## 12. Final Solution

Both routers serve `2001:db8:0:10::53` as an anycast address, have unique EUI-64 addresses on their
back-to-back link (MACs `5254.00ab.2101` and `5254.00ab.2102`), run IPv6 multicast routing with R1 as MLD querier,
and R2 protects its loopback with an ACL that names R1's correctly derived EUI-64 address. PC2's receiver joins
ff05::db8:10. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- Every IPv6 unicast **and anycast** address brings a solicited-node multicast group; addresses that share their last 24 bits share the group.
- IPv6 multicast maps to Ethernet as `33:33` + the last 32 bits of the group, so different groups (and scopes) can share a MAC; the IPv6 layer makes the final membership decision.
- Scope is part of the address: ff02 never leaves the link, ff05 can be routed inside a site.
- The `anycast` keyword is what stops DAD from rejecting an address that several nodes deliberately share.
- An EUI-64 link-local duplicate is worse than a global duplicate: IOS stops IPv6 on the interface. Cloned VMs and copied `mac-address` lines are the usual cause.
- When writing an EUI-64 address by hand, invert bit 7 of the first byte — `52` becomes `50`, `00` becomes `02`.

> **ملاحظة:** كل عنوان IPv6 أحادي أو Anycast يضيف مجموعة Solicited-Node، وعنوان MAC للبث المتعدد هو 33:33 متبوعاً بآخر 32 بت من عنوان المجموعة.

### References

- RFC 4291 — IPv6 Addressing Architecture (multicast, anycast, EUI-64): <https://www.rfc-editor.org/rfc/rfc4291>
- RFC 2464 — Transmission of IPv6 Packets over Ethernet (33:33 mapping): <https://www.rfc-editor.org/rfc/rfc2464>
- RFC 4861 — Neighbor Discovery for IPv6 (anycast advertisements): <https://www.rfc-editor.org/rfc/rfc4861>
- RFC 3810 — Multicast Listener Discovery Version 2: <https://www.rfc-editor.org/rfc/rfc3810>

## 14. Cleanup and Reset

1. **Stop the scripts** on PC1 and PC2 (Ctrl+C).
2. **Reset the hosts:** `sudo ip -6 addr flush dev eth0 scope global` and restore your distribution's `addr_gen_mode`, or restart the containers.
3. **Reset the routers and switch:** `write erase` and `reload` (answer `no` to *Save?*), then paste
   [configs/initial](configs/initial/) to repeat the tickets. To repeat only one ticket, re-break it with the
   table in section 11.
4. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab.
