# TS-NET-004 — Whole floor network freezes; switch CPU at 99 percent and MAC flapping logs

| Item | Value |
|---|---|
| Domain | Switching |
| Difficulty | Intermediate |
| Devices | SW1 (distribution/root), SW2 (access) — IOSvL2 |
| Related module | [CCNA 08 — STP and EtherChannel](../../../ccna/08-stp-and-etherchannel/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart TB
    CORE["Upstream gateway (R1, not in this ticket)<br/>MAC 5254.0012.3401"]
    SW1["SW1 — STP root VLAN 10/99<br/>priority 4096"]
    SW2["SW2 — access"]
    W17["Wall port 2F-17"]
    W18["Wall port 2F-18"]
    PC3["PC-2F-03"]
    CORE -- "SW1 Gi0/1 trunk" --- SW1
    SW1 -- "Gi0/0 ⇄ Gi0/0 trunk 10,99" --- SW2
    SW2 -- Gi0/1 --- W17
    SW2 -- Gi0/2 --- W18
    SW2 -- Gi0/3 --- PC3
    W17 -. "patch cable plugged into both wall jacks<br/>(the loop)" .- W18
```

> **Major incident INC-2219, 10:42:** "Entire 2nd floor and parts of the 1st floor
> lost network. Phones reboot, Wi-Fi is down, the switch console is barely
> responsive." Facilities had a meeting room re-cabled at 10:35.

## Symptoms

| Works | Does not work |
|---|---|
| Devices in VLANs other than 10 behind SW1 (partly, with high latency) | All VLAN 10 hosts lose connectivity or see >1 s latency |
| Link lights are on, nothing is err-disabled | SW1/SW2 console response delayed; CPU 95–99 % |
| | Activity LEDs on SW2 Gi0/1, Gi0/2 and Gi0/0 blink solid |
| | SW1 logs MAC flapping for the gateway MAC |

## Diagnostic Commands

Work quickly: a broadcast storm is an outage. Identify the ports, break the loop, then analyse.

**1. Logs on the distribution switch.**

```text
SW1# show logging | include MACFLAP
%SW_MATM-4-MACFLAP_NOTIF: Host 5254.0012.3401 in vlan 10 is flapping between port Gi0/1 and port Gi0/0
%SW_MATM-4-MACFLAP_NOTIF: Host 0050.7966.6803 in vlan 10 is flapping between port Gi0/0 and port Gi0/0
```

The gateway MAC is being learned *from SW2's direction* — frames from the
gateway are returning from the access layer.

**2. Find the storm on SW2.**

```text
SW2# show interfaces counters | include Port|Gi0/
Port            InOctets    InUcastPkts    InMcastPkts    InBcastPkts
Gi0/0         2899123441       1288331       9932811      48812001
Gi0/1         2734119812          1201        913311      47110224
Gi0/2         2733987711          1188        913280      47109877
Gi0/3             812331           912            31            44

SW2# show processes cpu sorted | include CPU|Hulc|ARP
CPU utilization for five seconds: 98%/71%; one minute: 97%; five minutes: 81%
```

Gi0/1 and Gi0/2 — two *access* ports — receive tens of millions of broadcasts with
almost identical counters: they are connected to each other.

**3. Why didn't STP block one of them?**

```text
SW2# show spanning-tree interface GigabitEthernet0/1 detail
 Port 2 (GigabitEthernet0/1) of VLAN0010 is designated forwarding
   Port path cost 4, Port priority 128, Port Identifier 128.2.
   Designated root has priority 4106, address 5254.0011.1100
   The port is in the portfast mode
   Link type is point-to-point by default
   Bpdu filter is enabled
   BPDU: sent 0, received 0
```

Both ports are **designated forwarding**, have sent **0 BPDUs** and received 0.
`spanning-tree bpdufilter enable` on an interface stops sending *and* processing
BPDUs, so STP can never detect the loop. No BPDU guard, no storm-control.

**4. Check the global/edge protection.**

```text
SW2# show spanning-tree summary | include Guard|Filter|Portfast
Portfast Default                     is disabled
PortFast BPDU Guard Default          is disabled
Portfast BPDU Filter Default         is disabled
Loopguard Default                    is disabled
```

**Containment (do this first):** `interface GigabitEthernet0/2` → `shutdown`.
Counters stop increasing within seconds and CPU drops.

## Root Cause Analysis

- A patch cable connected wall jacks 2F-17 and 2F-18, i.e. SW2 Gi0/1 to SW2 Gi0/2,
  both in VLAN 10.
- Normally the first BPDU sent out Gi0/1 would arrive on Gi0/2; STP would make one
  port alternate/blocking (or BPDU guard would err-disable it).
- Interface-level **BPDU filter** suppressed all BPDUs, so both ports forwarded.
  Broadcasts circulated indefinitely (Ethernet has no TTL), MAC tables flapped and
  CPUs saturated processing broadcasts/ARP.
- SW1 had no **root guard** and SW2 no **storm-control**, so nothing limited the
  blast radius.

**Root cause:** SW2 Gi0/1 and Gi0/2 were configured with
`spanning-tree portfast` + `spanning-tree bpdufilter enable` (a "make the port come
up fast and quiet" workaround), and edge protection (BPDU guard, storm-control,
root guard) was missing.

## Correction

Full configs: [`fixed/SW2.cfg`](fixed/SW2.cfg), [`fixed/SW1.cfg`](fixed/SW1.cfg)
(broken: [`broken/`](broken/)).

```diff
 ! SW2 global
+spanning-tree portfast bpduguard default
+errdisable recovery cause bpduguard
+errdisable recovery interval 300
 ! SW2 Gi0/1 and Gi0/2
  spanning-tree portfast
- spanning-tree bpdufilter enable
+ spanning-tree bpduguard enable
+ storm-control broadcast level 5.00
+ storm-control action trap
 ! SW1 Gi0/0 (downlink to access)
+ spanning-tree guard root
```

Remove the offending patch cable, then `no shutdown` Gi0/2.

## Verification

Re-create the loop deliberately in a maintenance window (or in the lab):

```text
%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi0/2 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi0/2, putting Gi0/2 in err-disable state

SW2# show interfaces status err-disabled
Port      Name               Status       Reason               Err-disabled Vlans
Gi0/2     WALLPORT 2F-18     err-disabled bpduguard

SW2# show storm-control broadcast
Interface  Filter State   Upper        Lower        Current
---------  -------------  -----------  -----------  ----------
Gi0/1      Forwarding         5.00%        5.00%        0.00%

SW1# show spanning-tree interface GigabitEthernet0/0 detail | include Root guard
   Root guard is enabled on the port
```

CPU returns below 10 %, no further MACFLAP messages, and VLAN 10 users regain access.

## Lessons Learned

- Never use interface `bpdufilter` on user-facing ports. If filtering is truly
  required, use the *global* `spanning-tree portfast bpdufilter default`, which
  reverts to normal STP as soon as a BPDU is received.
- Standard edge-port template: portfast + BPDU guard + storm-control; distribution
  downlinks: root guard; consider loop guard on uplinks.
- Alert on `MACFLAP_NOTIF`, err-disable events and high broadcast rates.
- Have an outage runbook: find the ports with abnormal broadcast counters, shut one,
  investigate afterwards.

> **ملاحظة:** الأمر `spanning-tree bpdufilter enable` على المنفذ يُلغي STP فعليًا على هذا المنفذ.
