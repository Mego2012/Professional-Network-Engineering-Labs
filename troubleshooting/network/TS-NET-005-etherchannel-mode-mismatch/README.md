# TS-NET-005 — Uplink bandwidth halved: EtherChannel to the distribution switch never bundles

| Item | Value |
|---|---|
| Domain | Switching |
| Difficulty | Intermediate |
| Devices | DSW1 (distribution, STP root), ASW1 (access) — IOSvL2 |
| Related module | [CCNA 08 — STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    DSW1["DSW1<br/>Po1 LACP active<br/>Vlan99 10.0.99.2"]
    ASW1["ASW1<br/>Po1 ???<br/>Vlan99 10.0.99.11"]
    DSW1 -- "Gi0/0 ⇄ Gi0/0" --- ASW1
    DSW1 -- "Gi0/1 ⇄ Gi0/1" --- ASW1
```

Both links are meant to form `Port-channel1`, an 802.1Q trunk carrying VLANs
10, 20 and 99 (native 999).

> **Capacity report:** "ASW1 uplink peaks at 100 % of 1 Gbps every morning
> backup window. The uplink should be 2 × 1 Gbps. Monitoring shows Port-channel1
> as *down* on both switches."

## Symptoms

| Works | Does not work |
|---|---|
| Connectivity for all VLANs (via one physical link) | `Port-channel1` is down on DSW1 and ASW1 |
| No user outage | Only 1 Gbps usable; one member is STP alternate/blocking |
| | `show etherchannel summary` shows members flagged `(I)` stand-alone |

## Diagnostic Commands

**1. EtherChannel summary on both switches.**

```text
DSW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        S - Layer2      U - in use
Number of channel-groups in use: 1
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SD)         LACP      Gi0/0(I)    Gi0/1(I)

ASW1# show etherchannel summary
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SD)         PAgP      Gi0/0(I)    Gi0/1(I)
```

The **Protocol** column already differs: LACP on DSW1, PAgP on ASW1.

**2. Check the negotiation detail.**

```text
DSW1# show lacp neighbor
Flags:  S - Device is requesting Slow LACPDUs
Channel group 1 neighbors
                  LACP port                        Admin  Oper   Port    Port
Port      Flags   Priority  Dev ID          Age    key    Key    Number  State
(no neighbor information)

ASW1# show pagp neighbor
Channel group 1 neighbors
          Partner              Partner          Partner         Partner Group
Port      Name                 Device ID        Port       Age  Flags   Cap.
(no neighbor information)
```

Each side transmits its own protocol and hears nothing it understands.

**3. Confirm configuration.**

```text
ASW1# show running-config interface GigabitEthernet0/0 | include channel
 channel-protocol pagp
 channel-group 1 mode desirable

DSW1# show running-config interface GigabitEthernet0/0 | include channel
 channel-protocol lacp
 channel-group 1 mode active
```

**4. STP view — the members act as independent trunks.**

```text
ASW1# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- -----
Gi0/0               Root FWD 4         128.1    P2p
Gi0/1               Altn BLK 4         128.2    P2p
```

## Root Cause Analysis

LACP (IEEE 802.3ad/802.1AX) and PAgP (Cisco) are incompatible negotiation
protocols. `active` sends LACPDUs, `desirable` sends PAgP packets; no bundle can
form. Because the ports are individually configured as trunks, IOS keeps them up
as **stand-alone** (I) ports, STP blocks one, and the network works at half
capacity — a silent failure.

| DSW1 | ASW1 | Result |
|---|---|---|
| active | active / passive | LACP bundle |
| active | desirable / auto | No bundle, ports stand-alone (I) — **this ticket** |
| active | on | No negotiation partner; ports suspended (s) or stand-alone; risk of loop/misforwarding |

**Root cause:** ASW1 members were configured with `channel-protocol pagp` and
`channel-group 1 mode desirable` while DSW1 uses LACP `active`.

## Correction

On ASW1 (see [`fixed/ASW1.cfg`](fixed/ASW1.cfg); broken in
[`broken/ASW1.cfg`](broken/ASW1.cfg)). Remove and re-add the channel-group
(the protocol of an existing group cannot be changed in place):

```diff
 interface range GigabitEthernet0/0 - 1
- channel-protocol pagp
- channel-group 1 mode desirable
+ channel-protocol lacp
+ channel-group 1 mode active
```

```text
ASW1(config)# interface range GigabitEthernet0/0 - 1
ASW1(config-if-range)# no channel-group 1
ASW1(config-if-range)# channel-protocol lacp
ASW1(config-if-range)# channel-group 1 mode active
```

## Verification

```text
ASW1# show etherchannel summary | begin Group
1      Po1(SU)         LACP      Gi0/0(P)    Gi0/1(P)

DSW1# show lacp neighbor | include Gi0
Gi0/0     SA      32768     5254.0022.0100  12s    0x0    0x1    0x1     0x3D
Gi0/1     SA      32768     5254.0022.0100  12s    0x0    0x1    0x2     0x3D

ASW1# show interfaces Port-channel1 | include BW
  MTU 1500 bytes, BW 2000000 Kbit/sec, DLY 10 usec,

ASW1# show spanning-tree vlan 10 | include Po1
Po1                 Root FWD 3         128.65   P2p
```

## Lessons Learned

- Standardise on LACP `active` on both ends (or active/passive); avoid `on`, which
  has no misconfiguration detection.
- Configure EtherChannel members with identical speed, duplex, trunk and VLAN
  parameters; configure the port-channel interface first, then add members.
- Monitor `Po` interface state and bandwidth, not only member links.
- Enable `spanning-tree etherchannel guard misconfig` (default on Catalyst) to
  catch `on`-mode mismatches.
