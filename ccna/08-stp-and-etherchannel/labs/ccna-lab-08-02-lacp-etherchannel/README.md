# Lab 08-02 — LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-08-02-lacp-etherchannel` |
| Track / Module | CCNA — [08 STP and EtherChannel](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.4, 2.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Bundle parallel links into Layer 2 trunk EtherChannels with LACP (active/passive), PAgP (desirable/auto) and static mode `on`, and compare them.
- Build a routed Layer 3 EtherChannel between two multilayer switches.
- Verify bundle state, partner information, bandwidth and load-balancing method.
- Show that STP treats each bundle as one link (no member blocked) and that a member failure does not trigger STP reconvergence.
- Diagnose suspended members and mode mismatches.

## 2. Scenario

The building from Lab 08-01 doubles every uplink. Management wants the extra
capacity *used*, not blocked by STP. The distribution pair also needs a
dedicated routed transit link. Because ASW1 is an older model in the
original design documents, you are asked to show each of the three bundling
methods — then recommend LACP as the standard.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| DSW1 | Distribution, STP root, `ip routing` | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| DSW2 | Distribution, `ip routing` | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| ASW1 | Access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2 | Hosts | VPCS | PC-PT | 2 |

> **Packet Tracer mapping:** 3650 ports are `Gi1/0/1-24` (map Gi0/0–0/3 →
> Gi1/0/1–4, Gi1/0–1/1 → Gi1/0/5–6). On the 2960 use `Fa0/21-24` for the four
> uplinks and `Fa0/1-2` for PCs (a 2960 has only two Gigabit ports). Members of
> one bundle must have the same speed, so keep each bundle on one port type.
> Packet Tracer supports LACP, PAgP, `on` and Layer 3 EtherChannel on the 3650;
> omit `switchport trunk encapsulation dot1q` on 2960/3650.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>Lo0 10.0.0.1<br/>STP root (24576)"] == "Po1 LACP active/passive<br/>Gi0/0-1 — Gi0/0-1 (L2 trunk)" === DSW2["DSW2<br/>Lo0 10.0.0.2<br/>(28672)"]
    DSW1 == "Po10 LACP L3 routed<br/>Gi1/0-1 — Gi1/0-1<br/>10.255.10.0/30" === DSW2
    DSW1 == "Po2 PAgP desirable/auto<br/>Gi0/2-3 — Gi0/0-1" === ASW1["ASW1"]
    DSW2 == "Po3 static on/on<br/>Gi0/2-3 — Gi0/2-3" === ASW1
    ASW1 -- "Gi1/0 VLAN 10" --- PC1["PC1 10.0.10.11"]
    ASW1 -- "Gi1/1 VLAN 20" --- PC2["PC2 10.0.20.12"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| DSW1 | Po10 | 10.255.10.1/30 | L3 EtherChannel to DSW2 |
| DSW1 | Lo0 | 10.0.0.1/32 | Loopback |
| DSW1 | Vlan10 / Vlan99 | 10.0.10.2/24 / 10.0.99.2/24 | Test / management |
| DSW2 | Po10 | 10.255.10.2/30 | L3 EtherChannel to DSW1 |
| DSW2 | Lo0 | 10.0.0.2/32 | Loopback |
| DSW2 | Vlan10 / Vlan99 | 10.0.10.3/24 / 10.0.99.3/24 | Test / management |
| ASW1 | Vlan99 | 10.0.99.11/24 (gw 10.0.99.2) | Management |
| PC1 | eth0 | 10.0.10.11/24 | VLAN 10 |
| PC2 | eth0 | 10.0.20.12/24 | VLAN 20 |

Host routes: DSW1 `10.0.0.2/32 → 10.255.10.2`; DSW2 `10.0.0.1/32 → 10.255.10.1` (loopback traffic uses the L3 bundle).

## 6. VLAN Table

| VLAN | Name | Subnet | Carried on | Access ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Po1, Po2, Po3 | ASW1 Gi1/0 |
| 20 | ENGINEERING | 10.0.20.0/24 | Po1, Po2, Po3 | ASW1 Gi1/1 |
| 99 | MGMT | 10.0.99.0/24 | Po1, Po2, Po3 | SVIs |
| 666 | BLACKHOLE | — | — | Unused ports (shut) |
| 999 | NATIVE-UNUSED | — | Native on all trunks | — |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |

Start from factory defaults (or the Lab 08-01 configs with the extra cables).
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline.** Create the VLANs, Rapid PVST+ and DSW1 as root (priority
24576; DSW2 28672). Cable the doubled links but leave them **shut** until the
channel configuration is complete — this avoids temporary loops and suspended members.

**Task 2 — Po1: LACP between DSW1 (active) and DSW2 (passive).**

```text
DSW1(config)# interface range GigabitEthernet0/0 - 1
DSW1(config-if-range)# switchport trunk encapsulation dot1q
DSW1(config-if-range)# switchport mode trunk
DSW1(config-if-range)# channel-group 1 mode active
DSW1(config-if-range)# no shutdown
DSW1(config)# interface Port-channel1
DSW1(config-if)# switchport trunk native vlan 999
DSW1(config-if)# switchport trunk allowed vlan 10,20,99
DSW1(config-if)# switchport nonegotiate
```

Same on DSW2 with `channel-group 1 mode passive`. Settings applied to the
Port-channel are copied to its members, which keeps them consistent.

**Task 3 — Po2: PAgP between DSW1 (desirable) and ASW1 (auto).** Use
`channel-group 2 mode desirable` on DSW1 Gi0/2–3 and `channel-group 2 mode auto`
on ASW1 Gi0/0–1, with the same trunk settings on `interface Port-channel2`.

**Task 4 — Po3: static between DSW2 and ASW1.** `channel-group 3 mode on` on both
ends (DSW2 Gi0/2–3, ASW1 Gi0/2–3). Because nothing is negotiated, configure
**both** ends before `no shutdown`.

**Task 5 — Po10: Layer 3 LACP.**

```text
DSW1(config)# ip routing
DSW1(config)# interface range GigabitEthernet1/0 - 1
DSW1(config-if-range)# no switchport
DSW1(config-if-range)# channel-group 10 mode active
DSW1(config)# interface Port-channel10
DSW1(config-if)# no switchport
DSW1(config-if)# ip address 10.255.10.1 255.255.255.252
DSW1(config)# ip route 10.0.0.2 255.255.255.255 10.255.10.2
```

Mirror on DSW2 (10.255.10.2, route to 10.0.0.1). The members must be routed
ports *before* joining a Layer 3 channel.

**Task 6 — Load balancing and LACP priority.**

```text
port-channel load-balance src-dst-ip
lacp system-priority 100          ! DSW1 decides which links are active if more than 8
```

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show etherchannel summary` | DSW1 | Po1(SU) LACP Gi0/0(P) Gi0/1(P); Po2(SU) PAgP; Po10(RU) LACP Gi1/0(P) Gi1/1(P) |
| `show etherchannel summary` | ASW1 | Po2(SU) PAgP, Po3(SU) protocol `-` (static) |
| `show lacp neighbor` | DSW1 | DSW2's system ID on Gi0/0–1 and Gi1/0–1; partner flags `SP` (slow, passive) on Po1 |
| `show pagp neighbor` | ASW1 | DSW1 as partner on Gi0/0–1 |
| `show interfaces Port-channel1 \| include BW` | DSW1 | BW 2000000 Kbit/sec (2 × 1 Gb/s) |
| `show spanning-tree vlan 10` | ASW1 | Only `Po2` and `Po3` listed (no individual members); Po2 Root FWD, Po3 Altn BLK |
| `show ip route 10.0.0.2` | DSW1 | Via 10.255.10.2 on Port-channel10 |
| `ping 10.0.0.2 source Loopback0` | DSW1 | Traffic across the L3 bundle |
| `show etherchannel load-balance` | All | `src-dst-ip` |

## 10. Expected Output

Representative output:

```text
DSW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        H - Hot-standby (LACP only)
        R - Layer3      S - Layer2
        U - in use      N - not in use, no aggregation
        f - failed to allocate aggregator

Number of channel-groups in use: 3
Number of aggregators:           3

Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi0/0(P)    Gi0/1(P)
2      Po2(SU)         PAgP      Gi0/2(P)    Gi0/3(P)
10     Po10(RU)        LACP      Gi1/0(P)    Gi1/1(P)
```

```text
ASW1# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi1/0               Desg FWD 4         128.5    P2p Edge
Po2                 Root FWD 3         128.65   P2p
Po3                 Altn BLK 3         128.66   P2p
```

(Port-channel cost with two Gigabit members is 3 under the short method.)

```text
DSW2# show lacp neighbor
Flags:  S - Device is requesting Slow LACPDUs
        F - Device is requesting Fast LACPDUs
        A - Device is in Active mode       P - Device is in Passive mode

Channel group 1 neighbors
                  LACP port                        Admin  Oper   Port    Port
Port      Flags   Priority  Dev ID          Age    key    Key    Number  State
Gi0/0     SA      32768     5254.0012.1000   12s   0x0    0x1    0x1     0x3D
Gi0/1     SA      32768     5254.0012.1000   14s   0x0    0x1    0x2     0x3D
```

## 11. Troubleshooting Scenarios

**Fault A — LACP passive on both ends**

- *Break it:* DSW1 Gi0/0–1 `channel-group 1 mode passive`.
- *Symptoms:* Po1 shows `(SD)` and members `(I)` stand-alone or `(D)`; members act as individual links, so STP blocks one of them and inter-distribution capacity drops to 1 Gb/s.
- *Diagnose:* `show etherchannel summary`; `show lacp neighbor` empty for group 1.
- *Root cause:* passive ports only respond to LACPDUs; nobody initiates.
- *Fix:* `channel-group 1 mode active` on at least one side.

**Fault B — Member configuration mismatch (suspended member)**

- *Break it:* on DSW2 `interface Gi0/1` → `switchport trunk allowed vlan 10,99` (directly on the member).
- *Symptoms:* `%EC-5-CANNOT_BUNDLE2: Gi0/1 is not compatible with Po1 and will be suspended (vlan mask is different)`; Gi0/1 flagged `(s)`; bundle runs on one link.
- *Diagnose:* `show etherchannel summary`, `show interfaces Gi0/1 switchport` vs `show interfaces Po1 switchport`.
- *Fix:* `switchport trunk allowed vlan 10,20,99` on Gi0/1 (better: make changes only on the Port-channel interface).

**Fault C — Protocol mismatch (PAgP vs LACP)**

- *Break it:* ASW1 Gi0/0–1 `no channel-group 2`, then `channel-group 2 mode active` (LACP) while DSW1 stays PAgP `desirable`.
- *Symptoms:* Po2 does not form on either side; members `(I)`/`(D)`; STP blocks one physical link; traffic may shift to Po3.
- *Diagnose:* `show etherchannel summary` — protocol column differs between DSW1 (PAgP) and ASW1 (LACP).
- *Fix:* use the same protocol on both ends (recommended: migrate both to LACP active).

**Fault D — Static `on` facing a non-channel port**

- *Break it:* ASW1 Gi0/2–3 `no channel-group 3` (DSW2 stays `on`).
- *Symptoms:* DSW2 sends traffic on both links as one bundle while ASW1 treats them as separate links; EtherChannel misconfiguration guard on DSW2 err-disables the members (`%PM-4-ERR_DISABLE: channel-misconfig (STP) error detected on Po3`), or a transient loop/MAC flapping occurs on platforms without the guard.
- *Diagnose:* `show interfaces status err-disabled`, `show etherchannel summary`.
- *Fix:* restore `channel-group 3 mode on` on ASW1 (or move both ends to LACP), then `shutdown`/`no shutdown` Po3 on DSW2.

## 12. Final Solution

DSW1 and DSW2 are joined by a Layer 2 LACP trunk (Po1, active/passive) and a
Layer 3 LACP routed bundle (Po10, 10.255.10.0/30). ASW1 uplinks are Po2 (PAgP
desirable/auto) to DSW1 and Po3 (static `on`) to DSW2. STP sees three logical
links; Po3 is the alternate path for all VLANs because DSW1 is root. All
switches hash on source/destination IP. Configs: [DSW1.cfg](configs/final/DSW1.cfg) ·
[DSW2.cfg](configs/final/DSW2.cfg) · [ASW1.cfg](configs/final/ASW1.cfg).

## 13. Lessons Learned

- Standardise on LACP `active` on both ends: it is vendor-neutral and detects misconfigurations.
- PAgP is Cisco-only; static `on` gives no protection against wiring or configuration mistakes.
- Configure the Port-channel interface, not individual members, after the bundle exists — mismatched members are suspended.
- A member failure reduces bandwidth but does not cause an STP topology change; the logical link stays up.
- One flow never exceeds one member's bandwidth; choose a load-balance hash that suits the traffic.

> **ملاحظة:** في LACP يجب أن يكون أحد الطرفين على الأقل Active؛ إذا كان الطرفان Passive لن تتكون القناة أبداً.

## 14. Cleanup and Reset

1. Remove the bundles if the switches are reused: `no interface Port-channel1` (and Po2, Po3, Po10), then `default interface range GigabitEthernet0/0 - 3` / `GigabitEthernet1/0 - 1` on the members, which also removes their `channel-group` lines.
2. Remove the Layer 3 pieces on DSW1/DSW2: the loopback host routes, `no interface Loopback0` and, if the switch returns to Layer 2 only, `no ip routing`.
3. Full reset: on each switch `write erase`, `delete flash:vlan.dat`, `reload` without saving; `clear ip` on the VPCS hosts.
4. GNS3: delete the project or rebuild it clean with `python3 tools/gns3_lab.py build ccna/08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel --replace`. CML: Stop → Wipe → Delete the lab.
