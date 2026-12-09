# Lab 07-03 — Inter-VLAN Routing Fault Hunt: ROAS, SVIs and DHCP Relay

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-07-03-inter-vlan-fault-hunt` |
| Track / Module | CCNA — [07 Inter-VLAN Routing](../../README.md) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 8 nodes — exceeds CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.1.c, 2.2, 3.3, 4.3, 4.6 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Troubleshoot a site that uses **both** inter-VLAN designs: router-on-a-stick (Building A) and multilayer-switch SVIs (Building B).
- Follow a DHCP exchange end to end: client broadcast → gateway → relay (`ip helper-address`) → server → reply to the relay's `giaddr`.
- Separate Layer 2 causes (802.1Q tag, trunk allowed list) from Layer 3 causes (static route, relay target, wrong default gateway in a pool).
- Use a structured method — reproduce, isolate the layer, fix one thing, re-test — and record every fault in a short incident log.

## 2. Scenario

A company occupies two buildings on one campus. Building A is old: an access
switch (ASW1) trunks to R1, which routes VLANs 10 USERS and 40 PRINTERS with
subinterfaces. Building B was rebuilt with a multilayer switch (DSW1) that routes
its own VLANs with SVIs and reaches R1 over a routed port. R1 is also the only
DHCP server for the campus; DSW1 relays Building B requests to R1's loopback.

Over a weekend a contractor "tidied up" the configuration. On Monday the help
desk logs four tickets:

| Ticket | Report |
|---|---|
| T1 | Building A printers (VLAN 40) get no IP address. |
| T2 | Building A users get an address but "the Internet and the printers are down"; local file shares on the same subnet still work. |
| T3 | Building B users (VLAN 10) get no IP address. DSW1's VLAN 10 interface is up. |
| T4 | Building B printers (VLAN 40) get no IP address, "even after someone fixed the routing". |

Your job is to find and fix **every** fault without re-typing whole configurations.
There are five faults in total; one ticket hides two of them.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | ROAS for Building A, DHCP server, return route | Cisco IOSv 15.9 | ISR 4331 | 1 |
| DSW1 | Building B multilayer switch, DHCP relay | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| ASW1, ASW2 | Access switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC-A1, PC-A2, PC-B1, PC-B2 | DHCP clients | VPCS / Alpine (CML) | PC-PT | 4 |

Licensing and images: IOSv and IOSvL2 are CML reference-platform images (CML
Personal/Enterprise); for GNS3 or EVE-NG you must supply your own legally obtained
images. `python3 tools/cml_lab.py --profile free` maps them to IOL-XE / IOL-L2 for
CML-Free, but this lab has **8 nodes** and exceeds the CML-Free 5-node limit — use
CML Personal, GNS3 or EVE-NG, or reduce it to R1, DSW1, ASW2 and two PCs (Faults
3–5 only). VPCS is free. Packet Tracer 8.x is free with a Networking Academy account.

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0` → R1 `Gi0/0` (subinterfaces
> `Gi0/0/0.10` etc.), `Gi0/0/1` → R1 `Gi0/1`. On the 3650 map `Gi0/0` → `Gi1/0/1`
> (routed) and `Gi0/1` → `Gi1/0/2`; omit `switchport trunk encapsulation dot1q`.
> On 2960s use `Gi0/1` as trunk and `Fa0/1`, `Fa0/2` for PCs.

## 4. Topology

```mermaid
flowchart TB
    subgraph BA["Building A - router-on-a-stick"]
        ASW1["ASW1<br/>Vlan99 10.1.99.11"]
        PCA1["PC-A1 VLAN 10<br/>DHCP"]
        PCA2["PC-A2 VLAN 40<br/>DHCP"]
    end
    subgraph BB["Building B - SVIs + DHCP relay"]
        DSW1["DSW1 ip routing<br/>Vlan10 10.2.10.1<br/>Vlan40 10.2.40.1<br/>Vlan99 10.2.99.1<br/>helper 10.0.0.1"]
        ASW2["ASW2<br/>Vlan99 10.2.99.11"]
        PCB1["PC-B1 VLAN 10<br/>DHCP"]
        PCB2["PC-B2 VLAN 40<br/>DHCP"]
    end
    R1["R1 Lo0 10.0.0.1 (DHCP server)<br/>Gi0/0.10 10.1.10.1<br/>Gi0/0.40 10.1.40.1<br/>Gi0/0.99 10.1.99.1"]
    R1 == "Gi0/0 — Gi0/0<br/>802.1Q trunk, native 999" === ASW1
    ASW1 -- "Gi0/1" --- PCA1
    ASW1 -- "Gi0/2" --- PCA2
    R1 -- "Gi0/1 .1 — Gi0/0 .2 (routed)<br/>10.255.0.0/30" --- DSW1
    DSW1 == "Gi0/1 — Gi0/0<br/>802.1Q trunk, native 999" === ASW2
    ASW2 -- "Gi0/1" --- PCB1
    ASW2 -- "Gi0/2" --- PCB2
```

DHCP path for Building B (the one most faults sit on):

```mermaid
sequenceDiagram
    participant C as PC-B1 (VLAN 10)
    participant D as DSW1 Vlan10 (relay)
    participant R as R1 Lo0 10.0.0.1 (server)
    C->>D: DISCOVER (broadcast, 0.0.0.0 -> 255.255.255.255)
    D->>R: DISCOVER unicast, giaddr 10.2.10.1, via default route
    R->>D: OFFER unicast to 10.2.10.1 (needs a route to 10.2.0.0/16)
    D->>C: OFFER
    C->>D: REQUEST (broadcast)
    D->>R: REQUEST relayed
    R->>D: ACK
    D->>C: ACK - lease 10.2.10.11, gateway 10.2.10.1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID, DHCP server address used by relays |
| R1 | Gi0/0 | — | Trunk parent, no IP |
| R1 | Gi0/0.10 | 10.1.10.1/24 | Building A USERS gateway |
| R1 | Gi0/0.40 | 10.1.40.1/24 | Building A PRINTERS gateway |
| R1 | Gi0/0.99 | 10.1.99.1/24 | Building A MGMT gateway |
| R1 | Gi0/0.999 | — | Native VLAN, no IP |
| R1 | Gi0/1 | 10.255.0.1/30 | Routed link to DSW1 |
| DSW1 | Gi0/0 (routed) | 10.255.0.2/30 | Routed link to R1 |
| DSW1 | Vlan10 | 10.2.10.1/24 | Building B USERS gateway, relay to 10.0.0.1 |
| DSW1 | Vlan40 | 10.2.40.1/24 | Building B PRINTERS gateway, relay to 10.0.0.1 |
| DSW1 | Vlan99 | 10.2.99.1/24 | Building B MGMT gateway |
| ASW1 | Vlan99 | 10.1.99.11/24 (gw 10.1.99.1) | Management |
| ASW2 | Vlan99 | 10.2.99.11/24 (gw 10.2.99.1) | Management |
| PC-A1 / PC-A2 | eth0 | DHCP (10.1.10.11+ / 10.1.40.11+) | Building A clients |
| PC-B1 / PC-B2 | eth0 | DHCP (10.2.10.11+ / 10.2.40.11+) | Building B clients |

DHCP pools on R1 exclude `.1`–`.10` in each subnet. Static routes: DSW1
`0.0.0.0/0 → 10.255.0.1`; R1 `10.2.0.0/16 → 10.255.0.2`.

## 6. VLAN Table

| VLAN | Name | Building A subnet / gateway | Building B subnet / gateway | Access ports |
|---|---|---|---|---|
| 10 | USERS | 10.1.10.0/24 / R1 Gi0/0.10 | 10.2.10.0/24 / DSW1 Vlan10 | ASWx Gi0/1 |
| 40 | PRINTERS | 10.1.40.0/24 / R1 Gi0/0.40 | 10.2.40.0/24 / DSW1 Vlan40 | ASWx Gi0/2 |
| 99 | MGMT | 10.1.99.0/24 / R1 Gi0/0.99 | 10.2.99.0/24 / DSW1 Vlan99 | SVIs |
| 666 | BLACKHOLE | — | — | Unused ports (shut) |
| 999 | NATIVE-UNUSED | Native on R1–ASW1 trunk | Native on DSW1–ASW2 trunk | — |

VLAN numbers are reused in both buildings, but they are separate broadcast
domains: the only link between the buildings is routed.

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/initial/ASW2.cfg](configs/initial/ASW2.cfg) | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

Load the **initial** configs; do not open the final configs or diff the two
directories until you have finished. Machine-readable topology: [lab.yaml](lab.yaml).

```bash
python3 tools/gns3_lab.py build ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt \
        --start --push-configs --configs initial
```

## 8. Implementation Steps

**Task 1 — Build and baseline.** Build the topology, load the initial configs and
set every PC to DHCP (`ip dhcp` in VPCS; `udhcpc -i eth0` on Alpine). Record which
clients obtain a lease and which do not. Ping between all pairs that have an address.

**Task 2 — Establish what "good" looks like.** Before touching anything, write the
expected state from sections 5 and 6: which subinterface/SVI is each client's
gateway, which relay forwards its request, which route carries the reply.

**Task 3 — Work Building A (ROAS) first, bottom-up.**

```text
ASW1# show interfaces trunk
ASW1# show vlan brief
R1# show vlans
R1# show ip interface brief | include 0/0
R1# show ip dhcp binding
R1# show ip dhcp pool A-USERS
```

Compare the VLAN ID on each subinterface (`show vlans`) with the VLANs the switch
sends on the trunk. Compare the option values in each pool with the gateway addresses.

**Task 4 — Work Building B (SVIs + relay), bottom-up.**

```text
ASW2# show interfaces trunk
DSW1# show interfaces trunk
DSW1# show ip interface brief | include Vlan
DSW1# show ip interface Vlan10 | include Helper
DSW1# show ip interface Vlan40 | include Helper
DSW1# show ip route
R1# show ip route 10.2.10.0
R1# show ip route static
```

A trunk can be "up" on both ends and still not carry a VLAN: compare the **allowed**
and **active** lists on both sides. An SVI stays up/up as long as *its own switch*
has a forwarding port in the VLAN, even if the neighbour drops that VLAN.

**Task 5 — Watch DHCP from the server side.** On R1:

```text
R1# show ip dhcp server statistics
R1# debug ip dhcp server packet
```

Renew a client (`ip dhcp -r` in VPCS) and read the debug: a DISCOVER from a relay
shows the relay agent address (`giaddr`) the server uses to choose the pool and to
send the OFFER back. No DISCOVER at all means the request never reached R1; a
DISCOVER followed by no REQUEST usually means the OFFER could not be delivered back.
Stop debugging with `undebug all`.

**Task 6 — Fix one fault at a time** with the smallest change, re-test the affected
ticket, and log: ticket, symptom, command that proved the cause, root cause, fix.

**Task 7 — Final acceptance.** Every client has a lease with the correct gateway;
PC-A1 can ping PC-A2, PC-B1 and PC-B2; R1 can ping 10.1.99.11 and 10.2.99.11.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `ip dhcp` / `show ip` | PCs | Lease received; gateway is `.1` of the client subnet |
| `show ip dhcp binding` | R1 | One binding per client, in the right pool subnet |
| `show ip dhcp server statistics` | R1 | DISCOVER/OFFER/REQUEST/ACK counters increase together |
| `show vlans` | R1 | Gi0/0.10, .40, .99 map to VLANs 10, 40, 99; .999 is native |
| `show interfaces trunk` | ASW1, DSW1, ASW2 | VLANs 10, 40, 99 allowed and forwarding on every trunk, native 999 |
| `show ip interface Vlan10 \| include Helper` | DSW1 | `Helper address is 10.0.0.1` on Vlan10 and Vlan40 |
| `show ip route static` | R1 | `S 10.2.0.0/16 [1/0] via 10.255.0.2` installed |
| `ping 10.0.0.1 source vlan 40` | DSW1 | Relay target reachable from the SVI address the server replies to |
| `trace 10.2.40.11` | PC-A1 | 10.1.10.1 → 10.255.0.2 → destination |

## 10. Expected Output

Representative output after all faults are fixed:

```text
PC-B1> ip dhcp
DDORA IP 10.2.10.11/24 GW 10.2.10.1
```

```text
R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address      Client-ID/              Lease expiration        Type       State      Interface
                Hardware address/
                User name
10.1.10.11      0100.5079.6668.00       Dec 10 2026 09:12 AM    Automatic  Active     GigabitEthernet0/0.10
10.1.40.11      0100.5079.6668.01       Dec 16 2026 09:12 AM    Automatic  Active     GigabitEthernet0/0.40
10.2.10.11      0100.5079.6668.02       Dec 10 2026 09:13 AM    Automatic  Active     GigabitEthernet0/1
10.2.40.11      0100.5079.6668.03       Dec 16 2026 09:13 AM    Automatic  Active     GigabitEthernet0/1
```

```text
R1# show vlans
Virtual LAN ID:  10 (IEEE 802.1Q Encapsulation)
   vLAN Trunk Interface:   GigabitEthernet0/0.10
   Protocols Configured:   Address:              Received:        Transmitted:
           IP              10.1.10.1                  412               390
Virtual LAN ID:  40 (IEEE 802.1Q Encapsulation)
   vLAN Trunk Interface:   GigabitEthernet0/0.40
   Protocols Configured:   Address:              Received:        Transmitted:
           IP              10.1.40.1                  118               101
```

```text
DSW1# show ip interface Vlan40 | include Helper
  Helper address is 10.0.0.1
```

```text
R1# show ip route static | begin Gateway
Gateway of last resort is not set

      10.0.0.0/8 is variably subnetted, 10 subnets, 4 masks
S        10.2.0.0/16 [1/0] via 10.255.0.2
```

## 11. Troubleshooting Scenarios

All five faults are already present in `configs/initial/`. Try to find them from the
tickets before reading this section.

**Fault 1 — Wrong 802.1Q VLAN ID on a ROAS subinterface (T1)**

- *Symptoms:* PC-A2 (VLAN 40) gets no lease; `ip dhcp` times out. Building A VLAN 10 works.
- *Diagnose:* R1 `show vlans` lists `Virtual LAN ID: 41` on Gi0/0.40; ASW1 `show interfaces trunk` shows VLAN 40 forwarding — the switch tags frames 40, the router expects 41. `show ip dhcp server statistics` does not count PC-A2's DISCOVERs.
- *Root cause:* `encapsulation dot1Q 41` on Gi0/0.40. The subinterface number is only a label.
- *Fix:* `interface Gi0/0.40` → `encapsulation dot1Q 40`. Renew PC-A2.

**Fault 2 — DHCP pool hands out the wrong default gateway (T2)**

- *Symptoms:* PC-A1 receives `10.1.10.11/24 GW 10.1.10.254`; it reaches hosts in 10.1.10.0/24 but nothing else. `ping 10.1.10.1` from PC-A1 works, so the subinterface is fine.
- *Diagnose:* `show ip` on PC-A1 shows the gateway; R1 `show running-config | section pool A-USERS` shows `default-router 10.1.10.254`. No device owns that address (`show ip arp 10.1.10.254` is incomplete).
- *Root cause:* wrong `default-router` option. DHCP delivered a lease, so the problem looks like routing, but the router is never asked to route.
- *Fix:* `ip dhcp pool A-USERS` → `no default-router 10.1.10.254`, `default-router 10.1.10.1`; then `ip dhcp -r` on the client (existing leases keep the old option until renewed).

**Fault 3 — VLAN missing from the access-switch trunk (T3, part 1)**

- *Symptoms:* PC-B1 (VLAN 10) gets no lease. DSW1 `show interfaces Vlan10` is up/up — misleading.
- *Diagnose:* DSW1 `show interfaces trunk` allows 10,40,99; ASW2 `show interfaces trunk` shows **allowed 40,99**. DSW1 keeps Vlan10 up because its own Gi0/1 forwards VLAN 10 (autostate only looks at local ports).
- *Root cause:* `switchport trunk allowed vlan 40,99` on ASW2 Gi0/0 drops VLAN 10 frames from PC-B1.
- *Fix:* ASW2 `interface Gi0/0` → `switchport trunk allowed vlan add 10`.

**Fault 4 — Return route with an unreachable next hop (T3 part 2 and T4)**

- *Symptoms:* after Fault 3 is fixed, PC-B1 still gets no lease. R1 `debug ip dhcp server packet` shows DISCOVERs relayed by 10.2.10.1 but the client never sends a REQUEST. DSW1 can ping 10.255.0.1 but `ping 10.0.0.1 source vlan 10` fails.
- *Diagnose:* R1 `show ip route 10.2.10.0` → `% Subnet not in table`; `show running-config | include ip route` shows `ip route 10.2.0.0 255.255.0.0 10.255.0.6`. 10.255.0.6 is not on any connected subnet, so the recursive lookup fails and the route is never installed.
- *Root cause:* typo in the next hop. The DHCP server sends the OFFER to the relay's `giaddr`, so a missing return route breaks DHCP for the whole building.
- *Fix:* `no ip route 10.2.0.0 255.255.0.0 10.255.0.6`, `ip route 10.2.0.0 255.255.0.0 10.255.0.2`.

**Fault 5 — Relay points at the wrong server (T4)**

- *Symptoms:* PC-B1 now works; PC-B2 (VLAN 40) still gets no lease. R1 server statistics do not increase when PC-B2 renews.
- *Diagnose:* DSW1 `show ip interface Vlan40 | include Helper` → `Helper address is 10.0.0.10`; compare with Vlan10 (`10.0.0.1`).
- *Root cause:* wrong `ip helper-address`; DSW1 unicasts the DISCOVER to an address nobody owns (R1 has no route for it either and discards it).
- *Fix:* `interface Vlan40` → `no ip helper-address 10.0.0.10`, `ip helper-address 10.0.0.1`.

**Optional extra breaks (for a partner to introduce):** `no ip routing` on DSW1
(the default route and routing both disappear); `shutdown` on R1 Gi0/0 (every
Building A gateway fails at once); native VLAN 1 on ASW2's trunk (CDP
native-VLAN-mismatch messages).

## 12. Final Solution

Building A is routed by R1 subinterfaces Gi0/0.10/.40/.99 tagged 10/40/99 with a
native VLAN 999 subinterface; Building B is routed by DSW1 SVIs with `ip routing`
and a routed uplink. Both buildings' clients lease addresses from R1: directly on
the subinterfaces in Building A, through `ip helper-address 10.0.0.1` on DSW1 in
Building B. R1 returns traffic (including DHCP replies to the relay `giaddr`) with
`ip route 10.2.0.0 255.255.0.0 10.255.0.2`; DSW1 uses a default route to R1.
Configs: [R1.cfg](configs/final/R1.cfg) · [DSW1.cfg](configs/final/DSW1.cfg) ·
[ASW1.cfg](configs/final/ASW1.cfg) · [ASW2.cfg](configs/final/ASW2.cfg).

| Fault | Device | Wrong | Right |
|---|---|---|---|
| 1 | R1 Gi0/0.40 | `encapsulation dot1Q 41` | `encapsulation dot1Q 40` |
| 2 | R1 pool A-USERS | `default-router 10.1.10.254` | `default-router 10.1.10.1` |
| 3 | ASW2 Gi0/0 | `allowed vlan 40,99` | `allowed vlan 10,40,99` |
| 4 | R1 | `ip route 10.2.0.0 255.255.0.0 10.255.0.6` | `... 10.255.0.2` |
| 5 | DSW1 Vlan40 | `ip helper-address 10.0.0.10` | `ip helper-address 10.0.0.1` |

## 13. Lessons Learned

- "No DHCP lease" is a symptom of Layers 2 and 3 as often as of DHCP itself: the request must reach the gateway (VLAN, trunk, tag), the relay must reach the server, and the server must route the reply back to `giaddr`.
- An SVI being up/up proves only that the **local** switch forwards the VLAN; always compare both ends of a trunk (`show interfaces trunk` allowed **and** forwarding lists).
- `show vlans` on a router is the quickest way to catch a subinterface tagged with the wrong VLAN.
- A static route whose next hop is not reachable is accepted by the parser but silently not installed — check `show ip route`, not just the running configuration.
- One ticket can hide two faults (T3). Re-test after every fix; do not assume the first fix was the whole answer.
- A lease with a wrong option (gateway, DNS) looks like a routing problem; check the client's received parameters early.

> **ملاحظة:** خادم الـ DHCP يرسل الرد إلى عنوان الـ Relay (giaddr)، لذلك يجب أن يملك مساراً عائداً إلى شبكات المبنى البعيد، وإلا فشل توزيع العناوين بالكامل.

## 14. Cleanup and Reset

1. Stop debugging on R1 if still active: `undebug all`.
2. To repeat the exercise, reload the faulty state: rebuild with
   `python3 tools/gns3_lab.py build ccna/07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt --replace --start --push-configs --configs initial`
   (GNS3), or re-import the topology exported with `python3 tools/cml_lab.py export <lab-dir> --configs initial` (CML).
3. To clear devices manually instead: on R1, DSW1, ASW1 and ASW2 run `write erase`, then on the
   switches `delete flash:vlan.dat` (answer the prompts), then `reload` without saving.
4. Clear client leases: `clear ip dhcp binding *` on R1 and `clear ip` on each VPCS.
5. When finished, stop all nodes and delete the project in the GNS3 GUI or the lab in the CML dashboard
   (Stop → Wipe → Delete) to free disk space and node licences.
