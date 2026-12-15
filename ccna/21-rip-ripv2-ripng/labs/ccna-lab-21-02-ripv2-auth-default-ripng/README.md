# Lab 21-02 — RIPv2 Authentication, Default Route, Summarization and Dual-Stack RIPng

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-21-02-ripv2-auth-default-ripng` |
| Track / Module | CCNA — [21 RIP, RIPv2 and RIPng](../../README.md) (supplementary) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 100 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE); or Packet Tracer 8.x (free). 4 nodes — fits CML-Free |
| Exam mapping | Supplementary — RIP/RIPng are not on CCNA 200-301 v1.1; practises 3.1.a and 3.1.g (`R*`, gateway of last resort) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Protect RIPv2 updates with MD5 authentication using a key chain, and prove that an unauthenticated router is ignored.
- Use `passive-interface default` with `no passive-interface` on transit links only.
- Originate a default route into RIP from the Internet edge and read `R*` and the gateway of last resort.
- Summarise two LANs to one prefix with `ip summary-address rip` and observe the suppressed component routes.
- Run RIPng for IPv6 on the same routers: per-interface enablement, FF02::9, link-local next hops, `::/0` origination and an IPv6 summary.
- Compare the RIPv2 and RIPng metrics for the same prefix and explain the difference.

## 2. Scenario

A logistics company runs three sites in a chain: head office (R1, Internet edge),
a branch (R2) and a depot (R3) with two LANs. The network already works with
unauthenticated RIPv2, but an audit found that any device plugged into a WAN switch
could inject routes, that RIP updates are sent onto every LAN, and that each site
has a static default route that someone forgets to update. The company is also
starting an IPv6 rollout and wants the same simple protocol for IPv6. Your change
must authenticate all routing updates, stop updates where no router listens,
distribute the default route dynamically, keep the depot's two LANs as one
summary, and add RIPng.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Edge router, default-route originator | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 | 1 |
| R2 | Transit router | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 | 1 |
| R3 | Stub site with two LANs | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 | 1 |
| ISP | Simulated provider (no RIP) | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 | 1 |

Licensing and images: IOSv is a CML reference-platform image; GNS3/EVE-NG need a
legally obtained image. CML-Free runs all 4 nodes with IOL-XE (`--profile free`).
LANs are simulated with loopbacks, so no host images are needed. Packet Tracer 8.x
(free) supports RIPv2 MD5 and RIPng; map `Gi0/N` → `Gi0/0/N` on an ISR4331.

> **IOS behaviour notes:** `ipv6 rip RIPNG enable` on an interface creates the
> `ipv6 router rip RIPNG` process automatically. IOS RIPng has no `network` command and
> no auto-summary. On IOS, RIPng adds the interface metric-offset (default 1) when it
> **receives** a route, so the metrics you see for IPv6 are usually one higher than for
> the same IPv4 prefix.

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>Lo0 198.51.100.1<br/>2001:db8:ffff:ffff::1"] -- "Gi0/0 .1 — 203.0.113.0/30 — Gi0/1 .2<br/>2001:db8:ffff:99::/64 (no RIP)" --- R1["R1 — edge<br/>Lo1 10.0.10.0/24<br/>default-information originate"]
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>2001:db8:ffff:12::/64<br/>MD5 key chain RIP-KEYS" --- R2["R2 — branch<br/>Lo1 10.2.10.0/24"]
    R2 -- "Gi0/1 .1 — 10.255.23.0/30 — Gi0/0 .2<br/>2001:db8:ffff:23::/64<br/>MD5 key chain RIP-KEYS" --- R3["R3 — depot<br/>Lo10 10.3.10.0/24, Lo11 10.3.11.0/24<br/>summary 10.3.10.0/23"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | Identity |
| R1 | Lo1 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | Simulated HQ LAN |
| R1 | Gi0/0 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64, FE80::1 | To R2, RIP MD5 |
| R1 | Gi0/1 | 203.0.113.2/30 | 2001:db8:ffff:99::2/64 | To ISP, not in RIP |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | Identity |
| R2 | Lo1 | 10.2.10.1/24 | 2001:db8:2:10::1/64 | Simulated branch LAN |
| R2 | Gi0/0 | 10.255.12.2/30 | 2001:db8:ffff:12::2/64, FE80::2 | To R1, RIP MD5 |
| R2 | Gi0/1 | 10.255.23.1/30 | 2001:db8:ffff:23::1/64, FE80::2 | To R3, RIP MD5 |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 | Identity |
| R3 | Lo10 | 10.3.10.1/24 | 2001:db8:3:10::1/64 | Simulated depot LAN 1 |
| R3 | Lo11 | 10.3.11.1/24 | 2001:db8:3:11::1/64 | Simulated depot LAN 2 |
| R3 | Gi0/0 | 10.255.23.2/30 | 2001:db8:ffff:23::2/64, FE80::3 | To R2, RIP MD5, summaries |
| ISP | Gi0/0 | 203.0.113.1/30 | 2001:db8:ffff:99::1/64 | Customer link |
| ISP | Lo0 | 198.51.100.1/32 | 2001:db8:ffff:ffff::1/128 | Simulated Internet host |

Summaries: IPv4 `10.3.10.0/23` (= 10.3.10.0/24 + 10.3.11.0/24); IPv6
`2001:db8:3:10::/63` (= `:10::/64` + `:11::/64`). The ISP routes 10.0.0.0/8 and
2001:db8::/45 back to R1.

## 6. VLAN Table

Not applicable — no switches; LANs are simulated with loopback interfaces.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline (unauthenticated RIPv2, the "before" state).** Apply the
addressing from the final configs (interfaces, loopbacks, the ISP config, R1's static
default `ip route 0.0.0.0 0.0.0.0 203.0.113.1`) but **no** key chains, summaries,
passive interfaces or RIPng. Then on R1, R2 and R3:

```text
router rip
 version 2
 no auto-summary
 network 10.0.0.0
```

Check `show ip route rip` on R3: you see both of R3's neighbours' LANs, but no default
route. `debug ip rip` on R3 shows updates being **sent** out of Lo10 and Lo11 — wasted
work, and on a real LAN an invitation for anyone to listen and inject routes.

**Task 2 — Passive by default.**

```text
R1(config)# router rip
R1(config-router)# passive-interface default
R1(config-router)# no passive-interface GigabitEthernet0/0
R2(config-router)# passive-interface default
R2(config-router)# no passive-interface GigabitEthernet0/0
R2(config-router)# no passive-interface GigabitEthernet0/1
R3(config-router)# passive-interface default
R3(config-router)# no passive-interface GigabitEthernet0/0
```

The loopback subnets are still advertised; only the sending of updates stops.

**Task 3 — MD5 authentication, one link at a time.** Configure the key chain on all
three routers:

```text
key chain RIP-KEYS
 key 1
  key-string CHANGE_ME_LAB_ONLY
```

Enable authentication on R1 Gi0/0 **only**, then wait 30 s and run `debug ip rip` on R2:

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)# ip rip authentication mode md5
R1(config-if)# ip rip authentication key-chain RIP-KEYS
```

R2 rejects R1's authenticated updates and R1 rejects R2's unauthenticated ones. Add the
same two commands on R2 Gi0/0, R2 Gi0/1 and R3 Gi0/0 and confirm with `show ip
protocols` (Key-chain column) that updates are accepted again. In production, use a
unique key string per organisation stored in your secrets vault, never the placeholder.

**Task 4 — Default route origination.** On R1:

```text
router rip
 default-information originate
```

R2 and R3 now show `R* 0.0.0.0/0` and "Gateway of last resort is ...". Test from R3:
`ping 198.51.100.1 source Loopback10`.

**Task 5 — Manual summarization at the depot.** On R3:

```text
interface GigabitEthernet0/0
 ip summary-address rip 10.3.10.0 255.255.254.0
```

After the next update (or `clear ip route *` on R2 in the lab), R2 and R1 show only
`10.3.10.0/23`; the two /24 routes age out (`possibly down`) and are flushed.

**Task 6 — RIPng.** On every router, enable RIPng per interface on the loopbacks and
the transit links (R1 Gi0/1 toward the ISP stays out of RIPng), using the commands in
the final configs, for example on R2:

```text
interface Loopback0
 ipv6 rip RIPNG enable
interface Loopback1
 ipv6 rip RIPNG enable
interface GigabitEthernet0/0
 ipv6 rip RIPNG enable
interface GigabitEthernet0/1
 ipv6 rip RIPNG enable
```

On R1 add the IPv6 static default `ipv6 route ::/0 2001:DB8:FFFF:99::1` and originate
it on the link toward R2:

```text
interface GigabitEthernet0/0
 ipv6 rip RIPNG default-information originate
```

On R3 summarise the two IPv6 LANs:

```text
interface GigabitEthernet0/0
 ipv6 rip RIPNG summary-address 2001:DB8:3:10::/63
```

Test: `ping 2001:db8:ffff:ffff::1 source Loopback10` on R3.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip protocols` | R2 | Version 2, Key-chain `RIP-KEYS` on Gi0/0 and Gi0/1, passive Lo0/Lo1/Gi0/2/Gi0/3, sources 10.255.12.1 and 10.255.23.2 |
| `show key chain` | all | Key 1 valid, no lifetime limits |
| `show ip route rip` | R2 | `R* 0.0.0.0/0 [120/1] via 10.255.12.1`, `R 10.3.10.0/23 [120/1] via 10.255.23.2`, no 10.3.10.0/24 or 10.3.11.0/24 |
| `show ip route \| include Gateway` | R3 | Gateway of last resort 10.255.23.1 |
| `show ip rip database` | R3 | `10.3.10.0/23 int-summary` with its two components |
| `debug ip rip` | R2 | Updates received with no `invalid authentication` messages |
| `show ipv6 rip RIPNG` | R2 | UDP port 521, multicast group FF02::9, timers, interfaces |
| `show ipv6 route rip` | R3 | `R ::/0 [120/3] via FE80::2`, `R 2001:DB8:0:10::/64 [120/3] via FE80::2` |
| `show ipv6 route rip` | R2 | `R 2001:DB8:3:10::/63` only, not the two /64s |
| `ping 198.51.100.1 source Loopback10` / `ping 2001:db8:ffff:ffff::1 source Loopback10` | R3 | End-to-end IPv4 and IPv6 to the "Internet" |

## 10. Expected Output

Representative output (timers, ages and exact metrics may differ by release):

```text
R2# show ip protocols | begin Default version
  Default version control: send version 2, receive version 2
    Interface             Send  Recv  Triggered RIP  Key-chain
    GigabitEthernet0/0    2     2          No        RIP-KEYS
    GigabitEthernet0/1    2     2          No        RIP-KEYS
  Automatic network summarization is not in effect
  Maximum path: 4
  Routing for Networks:
    10.0.0.0
  Passive Interface(s):
    GigabitEthernet0/2
    GigabitEthernet0/3
    Loopback0
    Loopback1
  Routing Information Sources:
    Gateway         Distance      Last Update
    10.255.12.1          120      00:00:12
    10.255.23.2          120      00:00:20
  Distance: (default is 120)
```

```text
R3# show ip route rip
Gateway of last resort is 10.255.23.1 to network 0.0.0.0

R*    0.0.0.0/0 [120/2] via 10.255.23.1, 00:00:05, GigabitEthernet0/0
      10.0.0.0/8 is variably subnetted, 12 subnets, 3 masks
R        10.0.0.1/32 [120/2] via 10.255.23.1, 00:00:05, GigabitEthernet0/0
R        10.0.0.2/32 [120/1] via 10.255.23.1, 00:00:05, GigabitEthernet0/0
R        10.0.10.0/24 [120/2] via 10.255.23.1, 00:00:05, GigabitEthernet0/0
R        10.2.10.0/24 [120/1] via 10.255.23.1, 00:00:05, GigabitEthernet0/0
R        10.255.12.0/30 [120/1] via 10.255.23.1, 00:00:05, GigabitEthernet0/0
```

```text
R2# show ip route 10.3.10.0 255.255.254.0
Routing entry for 10.3.10.0/23
  Known via "rip", distance 120, metric 1
  Redistributing via rip
  Last update from 10.255.23.2 on GigabitEthernet0/1, 00:00:14 ago
```

```text
R3# show ip rip database 10.3.10.0 255.255.254.0
10.3.10.0/23    int-summary
10.3.10.0/24    directly connected, Loopback10
10.3.11.0/24    directly connected, Loopback11
```

During Task 3, before R2 has the key chain on Gi0/0:

```text
R2# debug ip rip
RIP: ignored v2 packet from 10.255.12.1 (invalid authentication)
```

```text
R2# show ipv6 rip RIPNG
RIP process "RIPNG", port 521, multicast-group FF02::9, pid 312
     Administrative distance is 120. Maximum paths is 16
     Updates every 30 seconds, expire after 180
     Holddown lasts 0 seconds, garbage collect after 120
     Split horizon is on; poison reverse is off
     Default routes are not generated
     Periodic updates 42, trigger updates 3
  Interfaces:
    Loopback1
    GigabitEthernet0/1
    GigabitEthernet0/0
    Loopback0
  Redistribution:
    None
```

```text
R3# show ipv6 route rip
R   ::/0 [120/3]
     via FE80::2, GigabitEthernet0/0
R   2001:DB8::1/128 [120/3]
     via FE80::2, GigabitEthernet0/0
R   2001:DB8::2/128 [120/2]
     via FE80::2, GigabitEthernet0/0
R   2001:DB8:0:10::/64 [120/3]
     via FE80::2, GigabitEthernet0/0
R   2001:DB8:2:10::/64 [120/2]
     via FE80::2, GigabitEthernet0/0
R   2001:DB8:FFFF:12::/64 [120/2]
     via FE80::2, GigabitEthernet0/0
```

Compare: R3 reaches R2's LAN with IPv4 metric 1 but IPv6 metric 2 — the RIPng
metric-offset on receipt, not an extra hop.

## 11. Troubleshooting Scenarios

**Fault A — Key ID mismatch**

- *Break it:* on R3 `key chain RIP-KEYS`, `no key 1`, `key 2`, `key-string CHANGE_ME_LAB_ONLY`.
- *Symptoms:* R2 and R3 lose each other's routes after the timers expire, although the key string is identical.
- *Diagnose:* `debug ip rip` → `invalid authentication`; `show key chain` on both — key 1 versus key 2.
- *Root cause:* with MD5 the key ID travels in the packet and must exist on the receiver with the same string.
- *Fix:* use the same key ID on both routers.

**Fault B — Plain text on one side**

- *Break it:* on R2 Gi0/1 `no ip rip authentication mode md5` (falls back to text mode).
- *Symptoms:* same as Fault A; a packet capture on the link shows the key string in clear text.
- *Fix:* `ip rip authentication mode md5` on both sides.

**Fault C — Summary on the wrong interface**

- *Break it:* move R3's `ip summary-address rip 10.3.10.0 255.255.254.0` to Loopback10.
- *Symptoms:* R2 receives the two /24s, not the /23.
- *Diagnose:* `show running-config interface GigabitEthernet0/0` on R3; `show ip rip database` on R3 has no `int-summary` toward Gi0/0.
- *Root cause:* RIP summaries are per outgoing interface.
- *Fix:* configure the summary on the interface that faces the rest of the network.

**Fault D — No IPv6 default on R3**

- *Break it:* on R1 `no ipv6 rip RIPNG default-information originate` on Gi0/0.
- *Symptoms:* IPv4 Internet pings work; IPv6 pings to 2001:db8:ffff:ffff::1 from R3 fail (`% No valid route for destination`).
- *Diagnose:* `show ipv6 route ::/0` on R3 is empty; `show ipv6 rip RIPNG` on R1 — "Default routes are not generated".
- *Root cause:* RIPv2 and RIPng are independent processes; each needs its own default origination.
- *Fix:* restore the command on R1 Gi0/0.

## 12. Final Solution

All transit links authenticate RIPv2 updates with MD5 (key chain `RIP-KEYS`, key 1);
every interface is passive except the transit links; R1 originates a default route
into RIPv2 (`R*` on R2/R3) and `::/0` into RIPng; R3 advertises 10.3.10.0/23 and
2001:db8:3:10::/63 instead of its four LAN routes. IPv4 and IPv6 reach the simulated
Internet from every site.
Complete configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- Authenticate routing updates on every link where a non-router could be connected; MD5 needs matching key IDs and strings.
- `passive-interface default` is safer than listing LAN interfaces; in RIP it stops sending, not receiving.
- IOS RIP's `default-information originate` does not check for a local default — keep the static default (or a route-map condition) on the edge router.
- RIP summaries are configured per interface and advertised with the lowest component metric.
- RIPng is a separate process: separate enablement, default origination and summaries; no authentication of its own.
- Do not compare RIPv2 and RIPng metrics one-to-one on IOS.

> **ملاحظة:** في RIPng لا يوجد أمر `network`؛ يجب تفعيل البروتوكول على كل واجهة بالأمر `ipv6 rip <name> enable`.

## 14. Cleanup and Reset

1. Undo any fault (key IDs, authentication mode, summary placement, IPv6 default origination).
2. To remove the features but keep addressing: `no router rip`, `no ipv6 router rip RIPNG`, `no key chain RIP-KEYS`, and on each interface `no ip rip authentication ...`, `no ip summary-address rip ...`, `no ipv6 rip RIPNG ...`.
3. Full reset: `write erase` and `reload` without saving on R1, R2, R3 and ISP.
4. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/21-rip-ripv2-ripng/labs/ccna-lab-21-02-ripv2-auth-default-ripng --replace`. CML: Stop → Wipe → Delete the lab.
