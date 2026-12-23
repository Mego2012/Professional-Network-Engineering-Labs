# Lab 08-07 — LISP Fundamentals: Two xTRs, a Map-Server/Map-Resolver and the Map-Request Flow

**Scope:** Exam — ENCOR 350-401 v1.2 (2.3.a LISP)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-07-lisp-basics` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | CML, GNS3, EVE-NG |
| Requirements | Catalyst 8000V 17.9+ (CML-Free reference image or own licensed copy); Alpine Linux/VPCS hosts (free); Wireshark (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.3.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Separate **identity** (EID) from **location** (RLOC): build an underlay that routes only RLOCs.
- Configure a LISP map-server/map-resolver (MS/MR) and two xTRs (ITR + ETR) in instance-id 100.
- Verify registration (`show lisp site`), the local database and the on-demand map-cache.
- Trace the first-packet flow: map-request → map-reply → encapsulation, using `lig`, counters and a packet capture.
- Explain why the EID prefixes never appear in the OSPF database.

## 2. Scenario

A retailer wants to add branches without growing the routing table of its WAN
core. The architect proposes LISP: branch LANs become EIDs that are registered
with a central mapping system, and the core only needs to know branch router
loopbacks (RLOCs). Before the design is approved you must demonstrate the
mechanism on two branches and explain each step with evidence.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| MSMR | Underlay core router + map-server/map-resolver | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| XTR1, XTR2 | Branch routers (ITR + ETR) | Catalyst 8000V 17.9+ | CML-Free reference image | 2 |
| H1, H2 | Branch hosts | Alpine Linux / VPCS | Yes | 2 |

Five nodes: fits the CML-Free limit. Allow ~4 GB RAM per Catalyst 8000V.

## 4. Topology

```mermaid
flowchart LR
    H1["H1 10.100.1.10/24"] -- "eth0 — Gi2<br/>EID 10.100.1.0/24" --- X1["XTR1<br/>RLOC Lo0 10.0.0.11"]
    X1 -- "Gi1 — Gi1<br/>10.255.1.0/30" --- MS["MSMR<br/>Lo0 10.0.0.1<br/>map-server / map-resolver"]
    MS -- "Gi2 — Gi1<br/>10.255.2.0/30" --- X2["XTR2<br/>RLOC Lo0 10.0.0.12"]
    X2 -- "Gi2 — eth0<br/>EID 10.100.2.0/24" --- H2["H2 10.100.2.10/24"]
```

```mermaid
sequenceDiagram
    participant H1
    participant XTR1 as XTR1 (ITR)
    participant MSMR as MSMR (MR/MS)
    participant XTR2 as XTR2 (ETR)
    participant H2
    XTR2->>MSMR: Map-Register 10.100.2.0/24 → RLOC 10.0.0.12 (UDP 4342)
    H1->>XTR1: IP 10.100.1.10 → 10.100.2.10
    XTR1->>MSMR: Map-Request for 10.100.2.10 (to MR)
    MSMR->>XTR2: Map-Request forwarded (MS)
    XTR2->>XTR1: Map-Reply 10.100.2.0/24 → 10.0.0.12
    XTR1->>XTR2: LISP data packet (UDP 4341, outer 10.0.0.11 → 10.0.0.12)
    XTR2->>H2: Decapsulated IP packet
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Space | Description |
|---|---|---|---|---|
| MSMR | Lo0 | 10.0.0.1/32 | RLOC | Router ID, MS/MR address |
| MSMR | Gi1 | 10.255.1.2/30 | RLOC | To XTR1 |
| MSMR | Gi2 | 10.255.2.2/30 | RLOC | To XTR2 |
| XTR1 | Lo0 | 10.0.0.11/32 | RLOC | Locator |
| XTR1 | Gi1 | 10.255.1.1/30 | RLOC | Underlay |
| XTR1 | Gi2 | 10.100.1.1/24 | EID | Site 1 gateway |
| XTR2 | Lo0 | 10.0.0.12/32 | RLOC | Locator |
| XTR2 | Gi1 | 10.255.2.1/30 | RLOC | Underlay |
| XTR2 | Gi2 | 10.100.2.1/24 | EID | Site 2 gateway |
| H1 | eth0 | 10.100.1.10/24 gw 10.100.1.1 | EID | Host |
| H2 | eth0 | 10.100.2.10/24 gw 10.100.2.1 | EID | Host |

| LISP item | Value |
|---|---|
| Instance-ID | 100 (mapped to the global table with `eid-table default`) |
| Locator set | `RLOC` = Loopback0, priority 1, weight 100 |
| Authentication key | `CHANGE_ME_LAB_ONLY` (placeholder) |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| MSMR | [configs/final/MSMR.cfg](configs/final/MSMR.cfg) |
| XTR1 | [configs/final/XTR1.cfg](configs/final/XTR1.cfg) |
| XTR2 | [configs/final/XTR2.cfg](configs/final/XTR2.cfg) |

Start from routers with only interface addresses. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Underlay with RLOCs only.** On all three routers configure the interfaces
and OSPF exactly as in the final configs, but **do not** put Gi2 (the EID LANs) into OSPF.

```text
XTR1# show ip route ospf          ! 10.0.0.1, 10.0.0.12, 10.255.2.0/30 - no 10.100.2.0/24
XTR1# ping 10.0.0.12 source Loopback0
H1$ ping -c2 10.100.2.10          ! fails: XTR1 has no route to the remote EID
```

Record this failure — LISP will fix it without adding a route.

**Task 2 — Map-server and map-resolver (MSMR).**

```text
router lisp
 site SITE1
  authentication-key CHANGE_ME_LAB_ONLY
  eid-record instance-id 100 10.100.1.0/24
 site SITE2
  authentication-key CHANGE_ME_LAB_ONLY
  eid-record instance-id 100 10.100.2.0/24
 service ipv4
  map-server
  map-resolver
```

`show lisp site` now lists both sites with *Up = no*: the MS knows which prefixes it
accepts, but nobody has registered yet.

**Task 3 — xTRs (both).**

```text
router lisp
 locator-set RLOC
  IPv4-interface Loopback0 priority 1 weight 100
 service ipv4
  itr map-resolver 10.0.0.1
  itr
  etr map-server 10.0.0.1 key CHANGE_ME_LAB_ONLY
  etr
 instance-id 100
  service ipv4
   eid-table default
   database-mapping 10.100.1.0/24 locator-set RLOC     ! 10.100.2.0/24 on XTR2
```

Check on each xTR: `show lisp instance-id 100 ipv4 database` (local EID bound to its
RLOC) and `show lisp session` (session to 10.0.0.1 Up). On MSMR: `show lisp site` → both *Up = yes*.

**Task 4 — Watch the first packet.** On XTR1 clear the cache and look at it before and after traffic:

```text
XTR1# clear lisp instance-id 100 map-cache
XTR1# show lisp instance-id 100 ipv4 map-cache
H1$ ping -c5 10.100.2.10            ! first packet may be lost while the mapping resolves
XTR1# show lisp instance-id 100 ipv4 map-cache
XTR1# show lisp instance-id 100 ipv4 map-cache 10.100.2.10
XTR1# show ip route 10.100.2.10     ! still "% Network not in table" (or only LISP-installed entry, depending on release)
XTR1# show lisp instance-id 100 ipv4 statistics
```

Then query the mapping system directly with the LISP Internet Groper:

```text
XTR1# lig instance-id 100 10.100.2.10
```

**Task 5 — Capture LISP on the wire.** Start a capture on the XTR1–MSMR link
(CML: link → *Packet capture*; GNS3: right-click link → *Start capture*). Run
`clear lisp instance-id 100 map-cache` on XTR1 and ping H2 from H1 again. In Wireshark:

| Filter | What to record |
|---|---|
| `udp.port == 4342` | Map-Request (source XTR1 RLOC → MR 10.0.0.1), EID record 10.100.2.10, nonce; Map-Register messages every 60 s |
| `udp.port == 4341` | Outer IP 10.0.0.11 → 10.0.0.12, LISP header with instance-id 100, inner IP 10.100.1.10 → 10.100.2.10 |

Deliverable: a five-row table (message, source, destination, UDP port, purpose)
that reproduces the sequence diagram from your own capture, plus the outer + inner
header sizes you measured (LISP data encapsulation adds 36 bytes for IPv4).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route ospf` | XTR1 | Only RLOC and link prefixes; no EID prefixes |
| `show lisp site` | MSMR | SITE1 and SITE2 Up, last register from 10.0.0.11 / 10.0.0.12 |
| `show lisp session` | XTR1 | Reliable registration session to 10.0.0.1 Up |
| `show lisp instance-id 100 ipv4 database` | XTR1 | 10.100.1.0/24 → locator 10.0.0.11, priority 1/weight 100 |
| `show lisp instance-id 100 ipv4 map-cache` | XTR1 | 10.100.2.0/24 → RLOC 10.0.0.12 (after traffic) |
| `lig instance-id 100 10.100.2.10` | XTR1 | Map-reply from the mapping system |
| `ping 10.100.2.10` | H1 | End-to-end EID reachability |

## 10. Expected Output

Representative output (timers, uptimes and counters will differ; column layout varies between releases):

```text
MSMR# show lisp site
LISP Site Registration Information
* = Some locators are down or unreachable
# = Some registrations are sourced by reliable transport

Site Name      Last      Up     Who Last             Inst     EID Prefix
               Register         Registered           ID
SITE1          00:00:31  yes#   10.0.0.11:4342       100      10.100.1.0/24
SITE2          00:00:28  yes#   10.0.0.12:4342       100      10.100.2.0/24
```

```text
XTR1# show lisp instance-id 100 ipv4 map-cache
LISP IPv4 Mapping Cache for LISP 0 EID-table default (IID 100), 2 entries

0.0.0.0/0, uptime: 00:10:12, expires: never, via static-send-map-request
  Negative cache entry, action: send-map-request
10.100.2.0/24, uptime: 00:00:09, expires: 23:59:50, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.12  00:00:09  up       1/100       -
```

```text
XTR1# lig instance-id 100 10.100.2.10
Mapping information for EID 10.100.2.10 from 10.0.0.12 with RTT 3 msecs
10.100.2.0/24, uptime: 00:00:00, expires: 23:59:59, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.12  00:00:00  up       1/100       -
```

## 11. Troubleshooting Scenarios

**Fault A — EID leaked into the underlay.**

- *Break it:* on XTR2 `interface GigabitEthernet2` → `ip ospf 1 area 0`.
- *Symptoms:* H1 → H2 still works, but `show lisp instance-id 100 ipv4 statistics` on XTR1 stops increasing encapsulation counters and `show ip route 10.100.2.0` shows an OSPF route — traffic now bypasses LISP (and the core learns every site prefix again, which is what LISP was meant to avoid).
- *Fix:* `no ip ospf 1 area 0` on the EID interface; `clear lisp instance-id 100 map-cache`.

**Fault B — Authentication key mismatch.**

- *Break it:* on XTR2 re-enter `etr map-server 10.0.0.1 key` with a different lab value.
- *Symptoms:* SITE2 shows *Up = no* on MSMR; XTR1 receives a negative map-reply for 10.100.2.10 (`show lisp instance-id 100 ipv4 map-cache` shows `Negative cache entry, action: forward-native` or similar).
- *Diagnose:* `show lisp site detail` (registration errors / authentication failures counters), `debug lisp control-plane map-server-registration` on MSMR (lab only).
- *Fix:* same key on site and ETR.

**Fault C — Map-resolver unreachable.**

- *Break it:* on XTR1 change `itr map-resolver` to 10.0.0.99.
- *Symptoms:* registration still works (ETR side), but H1 → H2 fails; the map-cache never fills; statistics show map-requests sent but no map-replies.
- *Fix:* point the ITR at 10.0.0.1.

## 12. Final Solution

OSPF area 0 carries only 10.0.0.x RLOC loopbacks and 10.255.x links. MSMR is the
map-server/map-resolver for instance 100 with sites SITE1 (10.100.1.0/24) and SITE2
(10.100.2.0/24). XTR1/XTR2 act as ITR and ETR with locator set RLOC (Lo0). Configs:
[MSMR](configs/final/MSMR.cfg) · [XTR1](configs/final/XTR1.cfg) · [XTR2](configs/final/XTR2.cfg).

## 13. Lessons Learned

- LISP splits the address into "who" (EID) and "where" (RLOC); the core routes only RLOCs.
- ETRs register with the map-server; ITRs ask the map-resolver on demand, so the map-cache holds only what is in use.
- Control plane = UDP 4342 (register/request/reply); data plane = UDP 4341 encapsulation (+36 bytes for IPv4).
- The same control plane is used by SD-Access fabric (with VXLAN as data plane) — see [Module 12](../../../12-sd-access/README.md).

> **ملاحظة:** في LISP يبقى عنوان المضيف (EID) ثابتاً، ويتغيّر فقط عنوان الموقع (RLOC) الذي يعرفه قلب الشبكة.

## 14. Cleanup and Reset

- On each router: `no router lisp`, then `no router ospf 1` if you rebuild the lab from scratch.
- `clear lisp instance-id 100 map-cache` resets only the cache when you repeat Task 4.
- Stop/wipe the nodes in CML (or delete the GNS3/EVE-NG project) to free memory; keep the lab file if you continue with Lab 08-08.
