# Lab 04-05 — Modified EUI-64 Derivation and a Routed IPv6 Anycast Service

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-04-05-eui64-derivation-anycast-ospfv3` |
| Track / Module | CCNA — [04 IPv4 and IPv6 Addressing](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes: fits CML-Free); Packet Tracer for the router tasks only |
| Requirements | 3 x Cisco IOSv 15.9 (CML licence or own images; CML-Free uses IOL); free Debian/Ubuntu containers; Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.8, 1.9.b, 1.9.d |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Derive modified EUI-64 interface IDs by hand from MAC addresses, including MACs whose universal/local (U/L) bit is already set, and check every result against the routers.
- Reverse the process: recognise an EUI-64 address (`ff:fe` in the middle) and recover the MAC and the device it belongs to.
- Compare Linux SLAAC address generation modes (EUI-64, stable-privacy, temporary) and choose a policy for servers and laptops.
- Advertise one IPv6 anycast address from two routers with OSPFv3 and prove that each client reaches its nearest instance.
- Measure automatic anycast failover and recognise the classic anycast pitfall: routing does not know whether the service is healthy.

## 2. Scenario

The infrastructure team numbers point-to-point links with EUI-64 to save typing, and the inventory team wants to
map any IPv6 address seen in a log back to a device. You must prove that the documentation can be produced
by calculation, without logging in to each router. In parallel, the internal resolver service is being moved
to an anycast address that two sites will serve; clients should always use the closest one.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | LAN 1 gateway (no anycast instance) | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | Anycast instance A | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R3 | LAN 3 gateway, anycast instance B | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC1, PC3 | SLAAC hosts | Debian/Ubuntu container | PC-PT (router tasks only) | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x3 — licensed Cisco images included with CML; CML-Free substitutes IOL. 5 nodes fit CML-Free.
- Linux containers (free): `apt install iproute2 procps iputils-ping traceroute`. Changing `addr_gen_mode` needs write access to `/proc/sys/net/ipv6` (privileged container or VM).
- Wireshark (free) on the emulator host.
- **Packet Tracer** (free) covers Tasks 1–3 and 5–6 if your release accepts the `mac-address` interface command and the `anycast` keyword; Task 4 needs Linux.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>SLAAC 2001:db8:0:10::/64<br/>MAC 52:54:00:00:10:11"] -- "eth0 — Gi0/0" --- R1["R1<br/>RID 10.0.0.1"]
    R1 -- "Gi0/1 — Gi0/1<br/>2001:db8:ffff:12::/64 EUI-64<br/>cost 1" --- R2["R2<br/>RID 10.0.0.2<br/>Lo53 2001:db8:53::53/128 anycast"]
    R1 -- "Gi0/2 — Gi0/1<br/>2001:db8:ffff:13::/64 EUI-64<br/>cost 50" --- R3["R3<br/>RID 10.0.0.3<br/>Lo53 2001:db8:53::53/128 anycast"]
    R2 -- "Gi0/2 — Gi0/2<br/>2001:db8:ffff:23::/64 EUI-64<br/>cost 1" --- R3
    R3 -- "Gi0/0 — eth0" --- PC3["PC3<br/>SLAAC 2001:db8:0:30::/64<br/>MAC 52:54:00:00:30:13"]
```

All routers run OSPFv3 process 1, area 0; LAN interfaces are passive.

## 5. IP Addressing Table

The **IPv6 address** column is what you must calculate in Task 1 — the answer key is in section 10.

| Device | Interface | MAC (fixed) | Prefix | IPv6 address | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | (image default) | 2001:db8:0:10::/64 | 2001:db8:0:10::1 (static) | LAN 1 gateway |
| R1 | Gi0/1 | 5254.00ab.1201 | 2001:db8:ffff:12::/64 | EUI-64 — calculate | To R2 |
| R1 | Gi0/2 | 5254.00ab.1301 | 2001:db8:ffff:13::/64 | EUI-64 — calculate | To R3 |
| R2 | Gi0/1 | 0011.2233.4402 | 2001:db8:ffff:12::/64 | EUI-64 — calculate | To R1 |
| R2 | Gi0/2 | 0011.2233.4412 | 2001:db8:ffff:23::/64 | EUI-64 — calculate | To R3 |
| R2 | Lo53 | — | — | 2001:db8:53::53/128 anycast | Service instance A |
| R3 | Gi0/0 | (image default) | 2001:db8:0:30::/64 | 2001:db8:0:30::1 (static) | LAN 3 gateway |
| R3 | Gi0/1 | 0211.2233.4403 | 2001:db8:ffff:13::/64 | EUI-64 — calculate | To R1 |
| R3 | Gi0/2 | 0211.2233.4413 | 2001:db8:ffff:23::/64 | EUI-64 — calculate | To R2 |
| R3 | Lo53 | — | — | 2001:db8:53::53/128 anycast | Service instance B |
| PC1 | eth0 | 52:54:00:00:10:11 | 2001:db8:0:10::/64 | SLAAC — calculate | LAN 1 host |
| PC3 | eth0 | 52:54:00:00:30:13 | 2001:db8:0:30::/64 | SLAAC — calculate | LAN 3 host |

OSPFv3 router IDs: R1 10.0.0.1, R2 10.0.0.2, R3 10.0.0.3 (set manually; the routers have no IPv4 addresses).

## 6. VLAN Table

Not applicable — all links are routed point-to-point or single-host segments; this lab has no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Worksheet: derive the EUI-64 addresses**

For each MAC in section 5:

1. Split the 48-bit MAC into its OUI half and device half: `5254.00ab.1201` → `52-54-00` | `ab-12-01`.
2. Insert `ff:fe` between them: `52-54-00-ff-fe-ab-12-01`.
3. Invert bit 7 of the first byte (the U/L bit, value 0x02): `0x52` = `0101 0010` → `0101 0000` = `0x50`.
4. Write the 64-bit interface ID in IPv6 groups and drop leading zeros: `5054:ff:feab:1201`.
5. Append it to the /64 prefix: `2001:db8:ffff:12:5054:ff:feab:1201`. The link-local address is `fe80::` + the same ID.

Do all eight (six router interfaces, PC1, PC3). Two MACs on R3 start with `02`: there the U/L bit is already 1,
so step 3 **clears** it (`0x02` → `0x00`) and the leading zeros disappear. Hand the worksheet in before Task 2;
the acceptance criterion is 8/8 matching addresses in Task 2 and Task 4.

**Task 2 — Configure EUI-64 on the routers and check the worksheet**

Example for R1 (repeat on R2 and R3 with their values from the final configs):

```text
R1(config)# ipv6 unicast-routing
R1(config)# interface GigabitEthernet0/1
R1(config-if)# mac-address 5254.00ab.1201
R1(config-if)# ipv6 address 2001:db8:ffff:12::/64 eui-64
R1(config-if)# no shutdown
```

Configure the static LAN addresses on R1 Gi0/0 and R3 Gi0/0 as well. Then compare with your worksheet:

```text
R1# show ipv6 interface brief
R1# show ipv6 interface GigabitEthernet0/1 | include link-local|subnet
```

Both the global address and the link-local address must use the same interface ID.

**Task 3 — Reverse lookup: from address to device**

From R1 `ping 2001:db8:ffff:12:211:22ff:fe33:4402`, then read `show ipv6 neighbors`. For each neighbor entry,
work backwards: remove `ff:fe`, re-invert the U/L bit, and confirm that the result equals the *Link-layer Addr*
column. Then answer: which router and interface owns `fe80::11:22ff:fe33:4413`? (Hint: `0x00` → `0x02`.)

**Task 4 — Linux hosts: EUI-64, stable-privacy and temporary addresses**

On PC1 set the fixed MAC and select EUI-64 address generation, then bounce the link so the kernel rebuilds the
addresses from the next Router Advertisement:

```bash
sudo ip link set eth0 down
sudo ip link set eth0 address 52:54:00:00:10:11
sudo sysctl -w net.ipv6.conf.eth0.addr_gen_mode=0      # 0 = EUI-64
sudo sysctl -w net.ipv6.conf.eth0.use_tempaddr=0
sudo ip link set eth0 up
ip -6 addr show dev eth0
```

Check the SLAAC address against your worksheet. Now repeat twice and record what changes:

| Setting | Command | Expected result |
|---|---|---|
| Stable-privacy | `sysctl -w net.ipv6.conf.eth0.addr_gen_mode=3` | Interface ID no longer contains the MAC; stable on this network |
| Temporary addresses | `sysctl -w net.ipv6.conf.eth0.use_tempaddr=2` | An extra `temporary` address appears and is preferred for outgoing connections |

Write a two-line policy: which mode for servers and network devices (predictable, easy to document) and which
for laptops (do not expose the MAC, avoid tracking across networks). Return PC1 to `addr_gen_mode=0` and
`use_tempaddr=0` before Task 6, and configure PC3 the same way.

**Task 5 — OSPFv3 and the anycast service**

On all routers enable OSPFv3 with a manual router ID (the routers have no IPv4 address to borrow one from):

```text
R1(config)# ipv6 router ospf 1
R1(config-rtr)# router-id 10.0.0.1
R1(config-rtr)# passive-interface GigabitEthernet0/0
R1(config)# interface range GigabitEthernet0/0 - 2
R1(config-if-range)# ipv6 ospf 1 area 0
R1(config)# interface range GigabitEthernet0/1 - 2
R1(config-if-range)# ipv6 ospf network point-to-point
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ipv6 ospf cost 50
```

On R2 and R3 (same commands on R3, with `ipv6 ospf cost 50` on its Gi0/1):

```text
R2(config)# interface Loopback53
R2(config-if)# ipv6 address 2001:db8:53::53/128 anycast
R2(config-if)# ipv6 ospf 1 area 0
```

Verify on R1: `show ipv6 ospf neighbor`, then `show ipv6 route 2001:db8:53::53`. The next hop is R2's
**link-local** address — the EUI-64 link-local you calculated in Task 1.

**Task 6 — Nearest instance and failover**

1. `clear ipv6 traffic` on R2 and R3. From PC1 run `ping -6 -c 10 2001:db8:53::53` and from PC3 the same.
   Compare `show ipv6 traffic | include echo` on R2 and R3: PC1's requests land on R2 (cost 2), PC3's on R3
   (local). Confirm with `traceroute -6 2001:db8:53::53` from both hosts.
2. Start `ping -6 -i 0.2 2001:db8:53::53` on PC1 and shut instance A: `R2(config)# interface Loopback53` →
   `shutdown`. Count lost replies (OSPF withdraws the /128 and R1 recalculates). Look at the new path on R1 with
   `show ipv6 route 2001:db8:53::53`: it goes **through R2 to R3** (cost 1 + 1 + 1 = 3), not over the cost-50
   link. Restore with `no shutdown`.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show ipv6 interface brief` | R1, R2, R3 | EUI-64 global addresses match the worksheet |
| `show ipv6 interface Gi0/1 \| include link-local\|subnet` | R1 | Link-local and global use the same interface ID |
| `show ipv6 neighbors` | R1 | Neighbor addresses map back to the MACs (reverse calculation) |
| `ip -6 addr show dev eth0` | PC1, PC3 | SLAAC EUI-64 address matches; stable-privacy/temporary modes change it |
| `show ipv6 ospf neighbor` | all routers | Two FULL adjacencies per router |
| `show ipv6 interface Loopback53` | R2, R3 | Anycast address flagged `[ANY]` on both |
| `show ipv6 route 2001:db8:53::53` | R1 | OSPF next hop is R2's EUI-64 link-local; via R2→R3 after instance A fails |
| `show ipv6 traffic \| include echo` | R2, R3 | Each client reached its nearest instance |

## 10. Expected Output

Answer key for Task 1:

| Interface | MAC | First byte | Interface ID | IPv6 address |
|---|---|---|---|---|
| R1 Gi0/1 | 5254.00ab.1201 | 52 → 50 | 5054:ff:feab:1201 | 2001:db8:ffff:12:5054:ff:feab:1201 |
| R1 Gi0/2 | 5254.00ab.1301 | 52 → 50 | 5054:ff:feab:1301 | 2001:db8:ffff:13:5054:ff:feab:1301 |
| R2 Gi0/1 | 0011.2233.4402 | 00 → 02 | 211:22ff:fe33:4402 | 2001:db8:ffff:12:211:22ff:fe33:4402 |
| R2 Gi0/2 | 0011.2233.4412 | 00 → 02 | 211:22ff:fe33:4412 | 2001:db8:ffff:23:211:22ff:fe33:4412 |
| R3 Gi0/1 | 0211.2233.4403 | 02 → 00 | 11:22ff:fe33:4403 | 2001:db8:ffff:13:11:22ff:fe33:4403 |
| R3 Gi0/2 | 0211.2233.4413 | 02 → 00 | 11:22ff:fe33:4413 | 2001:db8:ffff:23:11:22ff:fe33:4413 |
| PC1 eth0 | 52:54:00:00:10:11 | 52 → 50 | 5054:ff:fe00:1011 | 2001:db8:0:10:5054:ff:fe00:1011 |
| PC3 eth0 | 52:54:00:00:30:13 | 52 → 50 | 5054:ff:fe00:3013 | 2001:db8:0:30:5054:ff:fe00:3013 |

Representative router output:

```text
R1# show ipv6 interface brief
GigabitEthernet0/0     [up/up]
    FE80::5200:FF:FE01:0
    2001:DB8:0:10::1
GigabitEthernet0/1     [up/up]
    FE80::5054:FF:FEAB:1201
    2001:DB8:FFFF:12:5054:FF:FEAB:1201
GigabitEthernet0/2     [up/up]
    FE80::5054:FF:FEAB:1301
    2001:DB8:FFFF:13:5054:FF:FEAB:1301
GigabitEthernet0/3     [administratively down/down]
    unassigned
```

```text
R1# show ipv6 route 2001:db8:53::53
Routing entry for 2001:DB8:53::53/128
  Known via "ospf 1", distance 110, metric 2, type intra area
  Route count is 1/1, share count 0
  Routing paths:
    FE80::211:22FF:FE33:4402, GigabitEthernet0/1
      Last updated 00:01:47 ago
```

After `shutdown` on R2 Loopback53 the metric becomes 3 and the next hop stays FE80::211:22FF:FE33:4402 —
traffic crosses R2 to reach R3.

```text
PC1$ ip -6 addr show dev eth0
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 state UP qlen 1000
    inet6 2001:db8:0:10:5054:ff:fe00:1011/64 scope global dynamic mngtmpaddr
       valid_lft 2591998sec preferred_lft 604798sec
    inet6 fe80::5054:ff:fe00:1011/64 scope link
       valid_lft forever preferred_lft forever
```

## 11. Troubleshooting Scenarios

**Fault A — NIC replacement changes the documented address**

- *Break it:* on R2 Gi0/1 change `mac-address 0011.2233.4402` to `0011.2233.4499` (simulates a replaced interface card).
- *Symptoms:* the monitoring check `ping 2001:db8:ffff:12:211:22ff:fe33:4402` from R1 fails, yet the OSPF adjacency comes back after a brief flap and routing works.
- *Diagnose:* `show ipv6 interface brief` on R2 — the interface ID now ends in `fe33:4499`; `show ipv6 neighbors` on R1.
- *Root cause:* EUI-64 ties the address to hardware; anything that stores the address (monitoring, ACLs, DNS) breaks when the MAC changes.
- *Fix:* restore the MAC, or (better for infrastructure that is referenced elsewhere) use a manual interface ID such as `2001:db8:ffff:12::2/64`.

**Fault B — Anycast instance is advertised but the service is dead**

- *Break it:* on R2 create `ipv6 access-list BLOCK-ANYCAST` with `deny ipv6 any host 2001:db8:53::53` and `permit ipv6 any any`, apply it with `ipv6 traffic-filter BLOCK-ANYCAST in` on Gi0/1.
- *Symptoms:* PC1 cannot reach 2001:db8:53::53 while PC3 can; OSPF looks perfect.
- *Diagnose:* compare clients (the failure follows topology, not the address); `show ipv6 route 2001:db8:53::53` on R1 still points to R2; `show ipv6 access-list BLOCK-ANYCAST` counts the drops.
- *Root cause:* routing advertises the anycast prefix as long as the loopback is up, whether or not the service behind it answers.
- *Fix:* remove the filter. In production tie the advertisement to a health check (for example withdraw the route when an IP SLA probe of the service fails).

**Fault C — Clients reach the far instance**

- *Break it:* on R1 Gi0/1 set `ipv6 ospf cost 100`.
- *Symptoms:* PC1 still gets replies, but R3's echo counter grows instead of R2's and latency is higher on a real WAN.
- *Diagnose:* `show ipv6 route 2001:db8:53::53` (metric 51 via R3), `show ipv6 ospf interface brief`.
- *Root cause:* "nearest" means lowest routing metric, not geography.
- *Fix:* `no ipv6 ospf cost 100`.

## 12. Final Solution

Point-to-point links use EUI-64 addresses derived from fixed MACs, and the worksheet matches every router and
host address. OSPFv3 (manual router IDs 10.0.0.1–3) carries the anycast /128 from R2 and R3; R1 reaches R2's
instance at cost 2, PC3 uses R3's instance locally, and R1 falls back through R2 to R3 when instance A disappears.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- Modified EUI-64 = MAC split in half + `fffe` in the middle + bit 7 of the first byte inverted. "Inverted", not "set": a MAC that already has the U/L bit gives an ID that starts with `00`.
- `ff:fe` in the middle of an interface ID is a strong hint that the address is EUI-64 and reveals the MAC — useful for inventory, bad for privacy.
- Modern hosts default to stable-privacy and temporary addresses; routers and servers usually use static or EUI-64 IDs.
- OSPFv3 next hops are link-local addresses, so knowing how link-locals are formed helps you read the routing table.
- Anycast picks the instance with the best route; health checks must be tied to the advertisement or a dead instance becomes a black hole for part of the network.

> **ملاحظة:** في EUI-64 نعكس البت السابع من البايت الأول ولا نضبطه دائماً على 1؛ إذا كان مضبوطاً أصلاً يصبح صفراً.

### References

- RFC 4291 — IPv6 Addressing Architecture (Appendix A, modified EUI-64): <https://www.rfc-editor.org/rfc/rfc4291>
- RFC 7217 — Stable, semantically opaque interface identifiers: <https://www.rfc-editor.org/rfc/rfc7217>
- RFC 8981 — Temporary address extensions for SLAAC: <https://www.rfc-editor.org/rfc/rfc8981>
- Linux kernel ip-sysctl documentation (`addr_gen_mode`, `use_tempaddr`): <https://docs.kernel.org/networking/ip-sysctl.html>

## 14. Cleanup and Reset

1. **Undo faults** from section 11 (MAC, `BLOCK-ANYCAST`, OSPF cost) and make sure both Loopback53 interfaces are up.
2. **Reset the hosts:** `sudo sysctl -w net.ipv6.conf.eth0.addr_gen_mode=0` (or your distribution default), `sudo sysctl -w net.ipv6.conf.eth0.use_tempaddr=0`, `sudo ip -6 addr flush dev eth0 scope global`; restarting the container also restores the defaults.
3. **Reset the routers:** `write erase` and `reload` (answer `no` to *Save?*), then paste [configs/initial](configs/initial/).
4. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
