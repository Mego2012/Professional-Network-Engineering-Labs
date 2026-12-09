# Lab 08-01 — Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-08-01-rapid-pvst-tuning` |
| Track / Module | CCNA — [08 STP and EtherChannel](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.5.a, 2.5.b, 2.5.c, 2.5.d |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Observe the default STP election in a switch triangle and predict root bridge, root ports, designated ports and alternate ports.
- Migrate from PVST+ to Rapid PVST+.
- Place the root bridge per VLAN (DSW1 for VLANs 10 and 99, DSW2 for VLAN 20) with primary/secondary priorities to load-share uplinks.
- Protect the edge with PortFast and BPDU Guard, and the root placement with Root Guard.
- Measure convergence after an uplink failure.

## 2. Scenario

A new building has two distribution switches and one access switch wired in a
triangle for redundancy. After power-up the access switch — the one with the
lowest MAC address — became root for every VLAN, so all traffic crosses it and
one distribution uplink sits idle. You must put the root where it belongs, use
both uplinks (VLAN 10 via DSW1, VLAN 20 via DSW2), stop users from causing loops
with home switches, and achieve sub-second failover.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| DSW1, DSW2 | Distribution switches | Cisco IOSvL2 15.2 | Catalyst 3650-24PS (or 2960) | 2 |
| ASW1 | Access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2 | Hosts | VPCS | PC-PT | 2 |
| ROGUE-SW (Fault A only) | Unauthorised switch | IOSvL2 | 2960 | 1 |

> **Packet Tracer mapping:** on 2960s use `Gi0/1`/`Gi0/2` for uplinks and `Fa0/1`,
> `Fa0/2` for PCs; remove `switchport trunk encapsulation dot1q`. On a 3650 use
> `Gi1/0/x`. Packet Tracer supports `rapid-pvst`, PortFast, BPDU Guard and
> Root Guard; `show spanning-tree` output is similar. Note that STP path cost on
> a 2960 FastEthernet port is 19 rather than 4.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>VLAN 10,99 priority 24576 (root)<br/>VLAN 20 priority 28672"] -- "Gi0/0 — Gi0/0<br/>trunk" --- DSW2["DSW2<br/>VLAN 20 priority 24576 (root)<br/>VLAN 10,99 priority 28672"]
    DSW1 -- "Gi0/2 (Root Guard) — Gi0/0<br/>trunk" --- ASW1["ASW1<br/>priority 32768<br/>PortFast + BPDU Guard default"]
    DSW2 -- "Gi0/2 (Root Guard) — Gi0/1<br/>trunk" --- ASW1
    ASW1 -- "Gi1/0 VLAN 10" --- PC1["PC1 10.0.10.11"]
    ASW1 -- "Gi1/1 VLAN 20" --- PC2["PC2 10.0.20.12"]
```

Expected roles after tuning (Gigabit cost 4):

| VLAN | Root | ASW1 Gi0/0 (to DSW1) | ASW1 Gi0/1 (to DSW2) | DSW2 Gi0/0 | DSW1 Gi0/0 |
|---|---|---|---|---|---|
| 10, 99 | DSW1 | Root FWD | Alternate BLK | Root FWD | Designated FWD |
| 20 | DSW2 | Alternate BLK | Root FWD | Designated FWD | Root FWD |

For VLAN 10, the DSW2–ASW1 segment has equal root path cost (4) from both ends;
DSW2's lower bridge ID (28682 < 32778) makes its Gi0/2 designated, so the block
lands on ASW1 Gi0/1.

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| DSW1 | Vlan10 / Vlan20 / Vlan99 | 10.0.10.2 / 10.0.20.2 / 10.0.99.2 (/24) | Test and management addresses (no routing) |
| DSW2 | Vlan10 / Vlan20 / Vlan99 | 10.0.10.3 / 10.0.20.3 / 10.0.99.3 (/24) | Test and management addresses |
| ASW1 | Vlan99 | 10.0.99.11/24 | Management |
| PC1 | eth0 | 10.0.10.11/24 | VLAN 10 |
| PC2 | eth0 | 10.0.20.12/24 | VLAN 20 |

10.0.<vlan>.1 is reserved for a future gateway (FHRP in a later module); this lab is Layer 2 only.

## 6. VLAN Table

| VLAN | Name | Subnet | Root (primary / secondary) | Access ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | DSW1 / DSW2 | ASW1 Gi1/0 |
| 20 | ENGINEERING | 10.0.20.0/24 | DSW2 / DSW1 | ASW1 Gi1/1 |
| 99 | MGMT | 10.0.99.0/24 | DSW1 / DSW2 | SVIs |
| 666 | BLACKHOLE | — | — | Unused ports (shut) |
| 999 | NATIVE-UNUSED | — | — | Trunk native VLAN |

## 7. Configuration Files

| Device | Initial (PVST+, no tuning) | Final solution |
|---|---|---|
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/initial/DSW2.cfg](configs/initial/DSW2.cfg) | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |

The final configs show the priority values that the `root primary` / `root secondary` macros write into the running configuration. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Observe the default election.** Load the initial configs and run on
each switch:

```text
show spanning-tree root
show spanning-tree vlan 10
```

Record the root bridge (lowest MAC wins because every priority is 32768 + VLAN),
each root port and the blocked port. Draw it.

**Task 2 — Enable Rapid PVST+ on all three switches.**

```text
spanning-tree mode rapid-pvst
```

`show spanning-tree summary` now reports "Switch is in rapid-pvst mode"; port
types show `P2p`.

**Task 3 — Root placement.**

```text
DSW1(config)# spanning-tree vlan 10,99 root primary
DSW1(config)# spanning-tree vlan 20 root secondary
DSW2(config)# spanning-tree vlan 20 root primary
DSW2(config)# spanning-tree vlan 10,99 root secondary
```

Check `show running-config | include priority`: the macros stored
`priority 24576` and `priority 28672`.

**Task 4 — Edge protection on ASW1.**

```text
spanning-tree portfast default
spanning-tree portfast bpduguard default
errdisable recovery cause bpduguard
errdisable recovery interval 300
```

`portfast default` applies only to access-mode ports; trunks to DSW1/DSW2 are
unaffected. IOS warns that PortFast should only be enabled on host ports.

**Task 5 — Root Guard on the distribution downlinks.**

```text
interface GigabitEthernet0/2
 spanning-tree guard root
```

**Task 6 — Convergence test.** Start `ping -t`-style continuous pings from PC1
to 10.0.10.3 (`ping 10.0.10.3 -t` in VPCS), then shut ASW1 Gi0/0. Count lost
replies: with Rapid PVST+ the alternate port Gi0/1 becomes root port almost
instantly (typically 0–1 lost pings). Repeat with `spanning-tree mode pvst` for
comparison (≈30 s of loss). Restore `no shutdown` and rapid-pvst.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show spanning-tree root` | All | Root for VLANs 10/99 = DSW1 (24586/24675), VLAN 20 = DSW2 (24596) |
| `show spanning-tree vlan 10` | DSW1 | "This bridge is the root"; all ports Desg FWD |
| `show spanning-tree vlan 10` | ASW1 | Gi0/0 Root FWD, Gi0/1 Altn BLK, Gi1/0 Desg FWD `P2p Edge` |
| `show spanning-tree vlan 20` | ASW1 | Gi0/1 Root FWD, Gi0/0 Altn BLK — uplinks are load-shared |
| `show spanning-tree summary` | ASW1 | `rapid-pvst`, "Portfast Default is enabled", "PortFast BPDU Guard Default is enabled" |
| `show spanning-tree interface Gi1/0 portfast` | ASW1 | `VLAN0010 enabled` |
| `show spanning-tree interface Gi0/2 detail` | DSW1 | "Root guard is enabled on the port" |
| `show errdisable recovery` | ASW1 | bpduguard recovery enabled, 300 s |

## 10. Expected Output

Representative output (MAC addresses differ):

```text
ASW1# show spanning-tree vlan 10

VLAN0010
  Spanning tree enabled protocol rstp
  Root ID    Priority    24586
             Address     5254.0011.1000
             Cost        4
             Port        1 (GigabitEthernet0/0)
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

  Bridge ID  Priority    32778  (priority 32768 sys-id-ext 10)
             Address     5254.0011.3000
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec
             Aging Time  300 sec

Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi0/0               Root FWD 4         128.1    P2p
Gi0/1               Altn BLK 4         128.2    P2p
Gi1/0               Desg FWD 4         128.5    P2p Edge
```

```text
DSW2# show spanning-tree root

                                        Root    Hello Max Fwd
Vlan                   Root ID          Cost    Time  Age Dly  Root Port
---------------- -------------------- --------- ----- --- ---  ------------
VLAN0010         24586 5254.0011.1000         4    2   20  15  Gi0/0
VLAN0020         24596 5254.0011.2000         0    2   20  15
VLAN0099         24675 5254.0011.1000         4    2   20  15  Gi0/0
```

```text
ASW1# show spanning-tree summary | include mode|Portfast|BPDU Guard
Switch is in rapid-pvst mode
Portfast Default                        is enabled
PortFast BPDU Guard Default             is enabled
```

## 11. Troubleshooting Scenarios

**Fault A — Rogue switch on a user port (BPDU Guard)**

- *Break it:* connect ROGUE-SW (default config) to ASW1 Gi1/0 instead of PC1.
- *Symptoms:* `%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi1/0 with BPDU Guard enabled. Disabling port.` and `%PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0, putting Gi1/0 in err-disable state`.
- *Diagnose:* `show interfaces status err-disabled` (reason `bpduguard`).
- *Root cause:* a device sending BPDUs on a PortFast edge port.
- *Fix:* remove the rogue switch; the port recovers after 300 s or immediately with `shutdown` / `no shutdown`.

**Fault B — Access switch tries to become root (Root Guard)**

- *Break it:* on ASW1 `spanning-tree vlan 10 priority 0`.
- *Symptoms:* `%SPANTREE-2-ROOTGUARD_BLOCK: Root guard blocking port GigabitEthernet0/2 on VLAN0010` on DSW1 and DSW2. VLAN 10 on ASW1 is isolated from the distribution (both uplinks blocked by the distribution side), PC1 can no longer reach 10.0.10.2/.3; VLAN 20 is unaffected.
- *Diagnose:* `show spanning-tree inconsistentports` on DSW1 → `Gi0/2 Root Inconsistent`.
- *Root cause:* superior BPDUs arriving on a Root Guard port.
- *Fix:* `no spanning-tree vlan 10 priority 0` on ASW1; ports recover automatically when superior BPDUs stop.

**Fault C — Root priority removed (wrong root)**

- *Break it:* on DSW1 `no spanning-tree vlan 10 priority 24576`.
- *Symptoms:* DSW2 (28672) becomes root for VLAN 10; PC1 traffic now uses ASW1 Gi0/1 and both VLANs share one uplink; load-sharing lost.
- *Diagnose:* `show spanning-tree root` on any switch.
- *Fix:* `spanning-tree vlan 10 root primary` on DSW1.

**Fault D — PortFast on an inter-switch link (what not to do)**

- *Break it:* ASW1 `interface Gi0/0` → `spanning-tree portfast trunk`.
- *Symptoms:* none immediately — RSTP still sends BPDUs and the port loses edge status when it receives one — but `show spanning-tree vlan 10` briefly shows `Edge` on Gi0/0 after a flap and a transient loop is possible on reconnect.
- *Fix:* `no spanning-tree portfast trunk`; use PortFast only towards hosts/servers.

## 12. Final Solution

All switches run Rapid PVST+. DSW1 is primary root for VLANs 10 and 99 and
secondary for VLAN 20; DSW2 is the reverse, so ASW1 forwards VLAN 10 on Gi0/0
and VLAN 20 on Gi0/1 with an alternate port ready for each. ASW1 enables
PortFast and BPDU Guard by default on access ports with 300 s automatic
recovery; DSW1/DSW2 run Root Guard on their downlinks. Configs:
[DSW1.cfg](configs/final/DSW1.cfg) · [DSW2.cfg](configs/final/DSW2.cfg) · [ASW1.cfg](configs/final/ASW1.cfg).

## 13. Lessons Learned

- Never leave root election to chance; the default winner is usually the oldest (lowest-MAC) switch.
- Per-VLAN root placement with Rapid PVST+ gives both load sharing and redundancy; align it with the FHRP active gateway later.
- `root primary` is a macro — the running config only shows the resulting priority.
- PortFast + BPDU Guard on every host port is the cheapest loop prevention you can deploy.
- Root Guard enforces design: an access switch can never take over the root role.
- RSTP's alternate port gives sub-second failover — legacy 802.1D needs 30–50 s.

> **ملاحظة:** الأمر `root primary` ماكرو يُحسب مرة واحدة؛ إذا ظهر لاحقاً Switch بأولوية أقل فسيصبح هو الجذر، لذا يفضل ضبط الأولوية صراحة.

## 14. Cleanup and Reset

1. Remove ROGUE-SW if you added it for Fault A, and recover any err-disabled port: `shutdown` / `no shutdown` on ASW1 Gi1/x (or `show interfaces status err-disabled` first).
2. To return to the PVST+ starting point, re-apply `configs/initial/` — or remove the tuning by hand: `spanning-tree mode pvst`, `no spanning-tree vlan 10,20,99 priority` on DSW1/DSW2, `no spanning-tree guard root` on the DSW downlinks, `no spanning-tree portfast default` and `no spanning-tree portfast bpduguard default` on ASW1.
3. Full reset: on each switch `write erase`, `delete flash:vlan.dat`, `reload` without saving; `clear ip` on the VPCS hosts.
4. GNS3: delete the project, or rebuild it from the initial state with `python3 tools/gns3_lab.py build ccna/08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning --replace --start --push-configs --configs initial`. CML: Stop → Wipe → Delete the lab.
