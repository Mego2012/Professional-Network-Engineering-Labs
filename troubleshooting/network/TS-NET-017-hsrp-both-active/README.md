# TS-NET-017 — Intermittent loss of the default gateway for VLAN 10 users

| Item | Value |
|---|---|
| Domain | Switching / first-hop redundancy |
| Difficulty | Advanced |
| Devices | DSW1, DSW2 (Layer 3 distribution), ASW1 (access) — IOSvL2 |
| Related module | [ENCOR 07 — First-Hop Redundancy](../../../ccnp-enterprise/encor/07-first-hop-redundancy/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart TB
    DSW1["DSW1<br/>Vlan10 10.0.10.2 HSRP 10 prio 110<br/>Vlan20 10.0.20.2 HSRP 20 prio 90"]
    DSW2["DSW2<br/>Vlan10 10.0.10.3 HSRP ?? prio 90<br/>Vlan20 10.0.20.3 HSRP 20 prio 110"]
    ASW1["ASW1<br/>desks: data VLAN 10, voice VLAN 20"]
    DSW1 == "Po1 (Gi0/0-1) trunk 10,20,99" === DSW2
    DSW1 -- "Gi0/2 ⇄ ASW1 Gi0/0" --- ASW1
    DSW2 -- "Gi0/2 ⇄ ASW1 Gi0/1" --- ASW1
```

Virtual gateways: 10.0.10.1 (VLAN 10, DSW1 active) and 10.0.20.1 (VLAN 20, DSW2
active). HSRP version 2, preempt enabled.

> **Ticket #6512:** "Several PCs lose access to everything for a minute at a time,
> several times an hour. Phones are fine. DSW2 was re-configured on Monday."

## Symptoms

| Works | Does not work |
|---|---|
| VLAN 20 (voice) — no complaints | VLAN 10 hosts intermittently lose off-subnet connectivity |
| Hosts always reach other hosts in VLAN 10 | `show standby brief` shows **Active** on both DSWs for VLAN 10 |
| | ASW1 MAC table shows two different gateway virtual MACs |

## Diagnostic Commands

**1. HSRP state on both distribution switches.**

```text
DSW1# show standby brief
                     P indicates configured to preempt.
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Vl10        10   110 P Active  local           unknown         10.0.10.1
Vl20        20   90  P Standby 10.0.20.3       local           10.0.20.1

DSW2# show standby brief
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Vl10        11   90  P Active  local           unknown         10.0.10.1
Vl20        20   110 P Active  local           10.0.20.2       10.0.20.1
```

VLAN 10: both are Active, standby `unknown`, and the **group numbers differ (10 vs 11)**.
VLAN 20 works as designed, which proves Layer 2 between the DSWs is fine.

**2. Virtual MAC addresses.**

```text
DSW1# show standby Vlan10 | include Virtual mac
  Virtual mac address is 0000.0c9f.f00a (MAC In Use)
DSW2# show standby Vlan10 | include Virtual mac
  Virtual mac address is 0000.0c9f.f00b (MAC In Use)
```

HSRPv2 virtual MAC = `0000.0c9f.fXXX`, where XXX is the group number in hex
(0x00a = 10, 0x00b = 11).

**3. What the hosts see.**

```text
C:\> arp -a 10.0.10.1
  Internet Address      Physical Address      Type
  10.0.10.1             00-00-0c-9f-f0-0b     dynamic
(minutes later)
  10.0.10.1             00-00-0c-9f-f0-0a     dynamic

ASW1# show mac address-table | include 0c9f
  10    0000.0c9f.f00a    DYNAMIC     Gi0/0
  10    0000.0c9f.f00b    DYNAMIC     Gi0/1
```

Both switches answer ARP for 10.0.10.1 (and send gratuitous ARPs when they become
active), so hosts' ARP entries flip between the two virtual MACs. Each flip, plus
ARP caching, asymmetric return paths and possible IP-conflict detection on hosts
(Windows logs *duplicate IP* for 10.0.10.1 via the gateway's ARP) produce the
intermittent outages.

**4. Configuration comparison.**

```text
DSW2# show running-config interface Vlan10 | include standby
 standby version 2
 standby 11 ip 10.0.10.1
 standby 11 priority 90
 standby 11 preempt
```

## Root Cause Analysis

HSRP peers form a redundancy group only if they share the **group number** (and
version, authentication, and VLAN/Layer 2 adjacency). DSW2 runs group 11 for the
same virtual IP: neither switch receives hellos for *its* group, so each elects
itself Active. Other causes that produce the same "both Active" picture:

| Cause | How to recognise |
|---|---|
| Group number mismatch (this ticket) | Different `Grp` in `show standby brief`, different virtual MACs |
| Authentication mismatch | `%HSRP-4-BADAUTH` logs; same group number |
| VLAN not carried between the peers (trunk allowed list, STP blocking, failed Po) | Same group, no hellos received; check `show interfaces trunk` |
| HSRP version mismatch | v1 and v2 use different multicast addresses (224.0.0.2 vs 224.0.0.102) |

**Root cause:** DSW2 Vlan10 configured with `standby 11` instead of `standby 10`.

## Correction

On DSW2 (see [`fixed/DSW2.cfg`](fixed/DSW2.cfg); broken in
[`broken/DSW2.cfg`](broken/DSW2.cfg)):

```diff
 interface Vlan10
  standby version 2
- standby 11 ip 10.0.10.1
- standby 11 priority 90
- standby 11 preempt
+ standby 10 ip 10.0.10.1
+ standby 10 priority 90
+ standby 10 preempt
```

```text
DSW2(config)# interface Vlan10
DSW2(config-if)# no standby 11
DSW2(config-if)# standby 10 ip 10.0.10.1
DSW2(config-if)# standby 10 priority 90
DSW2(config-if)# standby 10 preempt
```

## Verification

```text
DSW1# show standby brief | include Vl10
Vl10        10   110 P Active  local           10.0.10.3       10.0.10.1
DSW2# show standby brief | include Vl10
Vl10        10   90  P Standby 10.0.10.2       local           10.0.10.1

ASW1# show mac address-table | include 0c9f
  10    0000.0c9f.f00a    DYNAMIC     Gi0/0
  20    0000.0c9f.f014    DYNAMIC     Gi0/1
```

Failover test: `shutdown` DSW1 Vlan10 → DSW2 becomes Active within the hold time
(default 10 s); a continuous ping from a VLAN 10 PC to 10.0.100.10 loses only a
few packets. `no shutdown` → DSW1 preempts back.

## Lessons Learned

- Standardise the HSRP group number = VLAN ID; it makes mismatches obvious.
- Align STP root and HSRP active per VLAN (done here: DSW1 for VLAN 10/99, DSW2 for
  VLAN 20) to avoid sub-optimal paths.
- Configure HSRP MD5 authentication (`standby 10 authentication md5 key-string
  CHANGE_ME_LAB_ONLY` in lab configs) to stop rogue routers from taking over.
- Alert when a group has no standby router (`Standby router is unknown`).
