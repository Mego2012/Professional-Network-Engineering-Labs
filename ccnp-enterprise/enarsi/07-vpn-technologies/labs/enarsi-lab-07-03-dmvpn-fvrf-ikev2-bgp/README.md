# Lab 07-03 — Advanced DMVPN: Front-Door VRF, IKEv2, Phase 3 and iBGP Dynamic Neighbors

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-07-03-dmvpn-fvrf-ikev2-bgp` |
| Track / Module | CCNP ENARSI — [07 VPN Technologies](../../README.md) |
| Level | Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M with crypto support) |
| Requirements | 5 × IOSv with crypto (free option: CML-Free with IOL — exactly the 5-node limit) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.3.a–e, 1.7; ENCOR 350-401 v1.2 — 2.2.a, 2.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.3 DMVPN single hub). IKEv2 and front-door VRF are the production form of
the same blueprint items; the exam topics practised are GRE/mGRE, NHRP, IPsec, dynamic neighbors and spoke-to-spoke.

## 1. Objective

- Separate the Internet underlay from the enterprise routing table with a front-door VRF (`tunnel vrf`).
- Protect DMVPN with IKEv2: proposal, policy matched on the FVRF, wildcard keyring, profile, IPsec profile.
- Accept spokes as **dynamic BGP neighbors** with `bgp listen range` / `bgp listen limit` and send them only an aggregate.
- Prove that phase 3 spoke-to-spoke works with a summary-only hub (NHRP redirect + shortcut → `H` routes).
- Recover a cloud with six simultaneous faults in different layers and document the dependency order.
- Measure the effect of tunnel MTU and TCP MSS on encrypted traffic.

## 2. Scenario

A healthcare group replaces its EIGRP-based DMVPN (lab 07-01 design) with a scalable standard: the Internet
interface lives in VRF INET so that a default route learned from the ISP can never leak into the corporate table,
IKEv2 replaces IKEv1, and the hub runs iBGP with a listen range so that new clinics are added without touching the
hub. The pilot with three clinics failed: one clinic is offline, one has a tunnel but no routes, one cannot be
added at all, clinic-to-clinic imaging transfers hair-pin through the data centre, and large uploads stall.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HUB | DMVPN hub, NHS, iBGP listen range, aggregate 10.0.0.0/8 | IOSv 15.9(3)M with crypto (CML-Free: IOL) | 1 |
| SPOKE1–SPOKE3 | Clinic routers (iBGP to hub) | IOSv 15.9(3)M with crypto | 3 |
| INET | Simulated Internet | IOSv 15.9(3)M | 1 |

Five nodes is exactly the CML-Free limit. No licence is needed beyond the images; IKEv2 and VRFs are in the base
IOSv image.

## 4. Topology

```mermaid
flowchart TB
    INET["INET (simulated Internet)"]
    HUB["HUB<br/>Gi0/0 203.0.113.2 (VRF INET)<br/>Tu0 172.16.0.1<br/>LAN 10.0.10.0/24"] -- "Gi0/0 203.0.113.0/30 Gi0/0" --- INET
    S1["SPOKE1<br/>Gi0/0 198.51.100.2 (VRF INET)<br/>Tu0 172.16.0.11<br/>LAN 10.1.10.0/24"] -- "Gi0/0 198.51.100.0/30 Gi0/1" --- INET
    S2["SPOKE2<br/>Gi0/0 192.0.2.2 (VRF INET)<br/>Tu0 172.16.0.12<br/>LAN 10.2.10.0/24"] -- "Gi0/0 192.0.2.0/30 Gi0/2" --- INET
    S3["SPOKE3<br/>Gi0/0 198.51.100.6 (VRF INET)<br/>Tu0 172.16.0.13<br/>LAN 10.3.10.0/24"] -- "Gi0/0 198.51.100.4/30 Gi0/3" --- INET
    HUB -. "mGRE + IKEv2/IPsec, iBGP 65000 (listen range)" .- S1
    HUB -. "" .- S2
    HUB -. "" .- S3
    S1 -. "NHRP shortcut" .- S2
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Description |
|---|---|---|---|---|
| HUB | Gi0/0 | INET | 203.0.113.2/30 | NBMA; `ip route vrf INET 0.0.0.0 0.0.0.0 203.0.113.1` |
| HUB | Gi0/1 / Lo0 | global | 10.0.10.1/24 / 10.0.0.1/32 | HQ LAN / BGP router ID |
| HUB | Tunnel0 | global | 172.16.0.1/24 | Overlay, NHS |
| SPOKEn | Gi0/0 | INET | 198.51.100.2/30, 192.0.2.2/30, 198.51.100.6/30 | NBMA (n = 1, 2, 3) |
| SPOKEn | Gi0/1 / Lo0 | global | 10.n.10.1/24 / 10.n.0.1/32 | Clinic LAN / router ID |
| SPOKEn | Tunnel0 | global | 172.16.0.1n/24 | Overlay (.11, .12, .13) |
| INET | Gi0/0–Gi0/3 | global | 203.0.113.1, 198.51.100.1, 192.0.2.1, 198.51.100.5 (/30) | Provider side |

| Parameter | Value |
|---|---|
| IKEv2 proposal / policy | AES-CBC-256, SHA-256, DH 14 / `match fvrf INET` |
| Keyring | peer ANY, `address 0.0.0.0 0.0.0.0`, PSK placeholder `CHANGE_ME_LAB_ONLY` |
| IPsec | `esp-aes 256 esp-sha256-hmac`, transport mode, profile DMVPN-IKEV2 |
| NHRP | network-id 100, tunnel key 100, hub `redirect`, spokes `shortcut` |
| BGP | AS 65000, hub `bgp listen range 172.16.0.0/24 peer-group SPOKES`, `bgp listen limit 10`, timers 10/30 |
| MTU / MSS | `ip mtu 1400`, `ip tcp adjust-mss 1360` on every Tunnel0 |

## 6. VLAN Table

Not applicable — no Layer 2 segmentation. The only virtualization is the Layer 3 front-door VRF INET.

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| HUB | [configs/initial/HUB.cfg](configs/initial/HUB.cfg) | [configs/final/HUB.cfg](configs/final/HUB.cfg) |
| SPOKE1 | [configs/initial/SPOKE1.cfg](configs/initial/SPOKE1.cfg) | [configs/final/SPOKE1.cfg](configs/final/SPOKE1.cfg) |
| SPOKE2 | [configs/initial/SPOKE2.cfg](configs/initial/SPOKE2.cfg) | [configs/final/SPOKE2.cfg](configs/final/SPOKE2.cfg) |
| SPOKE3 | [configs/initial/SPOKE3.cfg](configs/initial/SPOKE3.cfg) | [configs/final/SPOKE3.cfg](configs/final/SPOKE3.cfg) |
| INET | [configs/initial/INET.cfg](configs/initial/INET.cfg) | [configs/final/INET.cfg](configs/final/INET.cfg) |

Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key.

## 8. Implementation Steps

**Task 1 — Design review before touching the CLI.** Read `configs/final/HUB.cfg` *only* for the design (not the
spokes) and answer in your notes: (a) which routing table holds the route to 203.0.113.1? (b) which table does the
tunnel use to reach NHRP peers (`tunnel vrf`) and which for the overlay (the tunnel interface itself)? (c) why can
the hub send only `10.0.0.0/8` and still allow spoke-to-spoke paths? (d) what limits how many spokes can peer?
Then paste `configs/initial/` on all five routers.

**Task 2 — Underlay inside the FVRF.** On every spoke:

```text
show ip vrf interfaces
show ip route vrf INET
ping vrf INET 203.0.113.2 source GigabitEthernet0/0
show ip route                      ! global table: no default route, no 203.0.113.0/30
```

All three spokes reach the hub NBMA address inside VRF INET. Confirm that the global table on the hub holds only
the LAN, loopback and tunnel prefixes.

**Task 3 — mGRE in the FVRF (SPOKE1).** SPOKE1 never registers:

```text
SPOKE1# show interfaces Tunnel0 | include source|vrf|key
SPOKE1# show ip nhrp nhs detail
SPOKE1# show crypto ikev2 sa
```

Compare with SPOKE2. A tunnel whose source interface is in VRF INET must also be told to look up its destinations
in VRF INET; otherwise the GRE/IKE packets are routed with the global table, which has no route to 203.0.113.2.
Fix SPOKE1 (`tunnel vrf INET`) and verify `Tunnel vrf "INET"` in `show interfaces Tunnel0`.

**Task 4 — IKEv2 (SPOKE2 and SPOKE3).** SPOKE1 now registers, the others do not:

```text
HUB# show crypto ikev2 sa
HUB# show crypto ikev2 profile IKEV2-DMVPN
HUB# show running-config | section crypto ikev2 keyring
HUB# debug crypto ikev2       ! then on SPOKE2: clear crypto session
```

The debug shows the hub cannot find a pre-shared key for 192.0.2.2 in the keyring (the peer block matches only
198.51.100.0/30). Fix the keyring peer address so every spoke NBMA matches, then check
`show crypto ikev2 sa` → `READY` for three peers. `undebug all`.

**Task 5 — Dynamic BGP neighbors (SPOKE2 and SPOKE3).**

```text
HUB# show ip bgp summary
HUB# show ip bgp peer-group SPOKES
HUB# show logging | include BGP
SPOKE2# show ip bgp neighbors 172.16.0.1 | include state|AS
```

Two separate problems: SPOKE2's session is refused with a notification for a wrong peer AS (the listen range
peer-group defines AS 65000, SPOKE2 configures 65001), and SPOKE3 is never accepted because the dynamic neighbor
limit is reached (`Total dynamically created neighbors: 2/(2 max)`). Fix SPOKE2's `remote-as` and raise the hub's
`bgp listen limit` to 10. Explain in your notes why the hub configuration did not need a line per spoke.

**Task 6 — Routing check.** Every spoke must have exactly one BGP route from the hub:

```text
SPOKE1# show ip route bgp
SPOKE1# show ip bgp
HUB# show ip bgp
```

SPOKE1 sees `B 10.0.0.0/8 [200/0] via 172.16.0.1`; the hub sees the three clinic /24s with `s` (suppressed) and the
aggregate.

**Task 7 — Phase 3 shortcuts (spoke-to-spoke).** Generate traffic in both directions and compare:

```text
SPOKE1# ping 10.2.10.1 source 10.1.10.1 repeat 20
SPOKE1# traceroute 10.2.10.1 source 10.1.10.1
SPOKE2# traceroute 10.1.10.1 source 10.2.10.1
SPOKE1# show ip route nhrp
SPOKE2# show ip route nhrp
HUB#    show ip nhrp traffic | include Redirect
SPOKE1# show running-config interface Tunnel0
```

SPOKE2 installs `H 10.1.10.0/24 via 172.16.0.11` and goes direct; SPOKE1 keeps sending through the hub although the
hub sends it redirects. A spoke that ignores redirects is missing `ip nhrp shortcut`. Add it on SPOKE1 and repeat
until both traceroutes show a single hop.

**Task 8 — MTU and MSS (SPOKE3).**

```text
SPOKE3# ping 10.0.10.1 source 10.3.10.1 size 1400 df-bit
SPOKE3# ping 10.0.10.1 source 10.3.10.1 size 1500 df-bit
SPOKE3# show interfaces Tunnel0 | include MTU
SPOKE3# show ip interface Tunnel0 | include MTU|MSS
```

With `ip mtu 1500` the router accepts a 1500-byte packet into the tunnel, adds GRE and ESP and exceeds the 1500-byte
underlay: DF packets are dropped and TCP stalls when PMTUD is blocked. Set `ip mtu 1400` and
`ip tcp adjust-mss 1360` like the other routers and repeat the test: 1400-byte DF pings succeed, larger ones are
rejected locally with `M` instead of silently disappearing.

**Task 9 — Prove the FVRF isolation.** On INET add a test route that a careless ISP could send:
`ip route 10.0.10.0 255.255.255.0 Null0`. It has no effect on the overlay, because the spokes never install
anything from the Internet in the global table. On SPOKE1 confirm `show ip route 0.0.0.0` → `% Network not in table`
in the global table while `show ip route vrf INET 0.0.0.0` has the underlay default. Remove the test route.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `show ip route vrf INET` | each spoke | Connected /30 and `S* 0.0.0.0/0` in VRF INET only |
| `show interfaces Tunnel0 \| include vrf` | all | `Tunnel vrf "INET"` |
| `show crypto ikev2 sa` | HUB | Three SAs, status `READY`, local 203.0.113.2/500, fvrf INET |
| `show dmvpn` | HUB | Three dynamic peers UP |
| `show ip bgp summary` | HUB | Three neighbors marked `*` (dynamic), `Total dynamically created neighbors: 3/(10 max)` |
| `show ip route bgp` | SPOKE1 | Only `B 10.0.0.0/8 via 172.16.0.1` |
| `show ip bgp \| include 10.[123].10.0` | HUB | Three suppressed (`s`) clinic routes |
| `traceroute 10.2.10.1 source 10.1.10.1` (second run) | SPOKE1 | One hop: 172.16.0.12 |
| `show ip route nhrp` | SPOKE1 and SPOKE2 | `H` route to the other clinic LAN |
| `ping 10.0.10.1 source 10.3.10.1 size 1400 df-bit` | SPOKE3 | `!!!!!` |

## 10. Expected Output

Representative output after the repair.

```text
HUB# show ip bgp summary
BGP router identifier 10.0.0.1, local AS number 65000
...
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
*172.16.0.11    4        65000      40      42       12    0    0 00:05:31        1
*172.16.0.12    4        65000      18      19       12    0    0 00:02:10        1
*172.16.0.13    4        65000      12      13       12    0    0 00:01:02        1
* Dynamically created based on a listen range command
Dynamically created neighbors: 3, Subnet ranges: 1

BGP peergroup SPOKES listen range group members:
  172.16.0.0/24

Total dynamically created neighbors: 3/(10 max), Subnet ranges: 1
```

```text
HUB# show crypto ikev2 sa
 IPv4 Crypto IKEv2  SA

Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         203.0.113.2/500       198.51.100.2/500      INET/none            READY
      Encr: AES-CBC, keysize: 256, PRF: SHA256, Hash: SHA256, DH Grp:14, Auth sign: PSK, Auth verify: PSK
      Life/Active Time: 86400/612 sec
```

```text
SPOKE1# show ip route nhrp
H        10.2.10.0/24 [250/1] via 172.16.0.12, 00:00:22, Tunnel0
```

Evidence before the fixes:

```text
HUB# show logging | include NOTIFICATION
%BGP-3-NOTIFICATION: sent to neighbor *172.16.0.12 passive 2/2 (peer in wrong AS) 2 bytes FDE9

HUB# show ip bgp summary | include dynamically
Total dynamically created neighbors: 2/(2 max), Subnet ranges: 1
```

(`FDE9` is 65001 in hexadecimal — the AS that SPOKE2 announced.)

## 11. Troubleshooting Scenarios

Answer key — the six faults and the order in which they mask each other.

| # | Device | Fault | Layer / topic | Evidence | Fix |
|---|---|---|---|---|---|
| 1 | SPOKE1 | `tunnel vrf INET` missing | GRE/mGRE, FVRF (2.3.a, 1.7) | NHS `req-sent` only; no IKEv2 SA; global table has no route to 203.0.113.2 | `tunnel vrf INET` |
| 2 | HUB | Keyring `peer ANY` → `address 198.51.100.0 255.255.255.252` | IPsec/IKEv2 (2.3.c) | IKEv2 debug: no pre-shared key for 192.0.2.2 / 198.51.100.6; only SPOKE1 `READY` | `address 0.0.0.0 0.0.0.0` |
| 3 | SPOKE2 | `neighbor 172.16.0.1 remote-as 65001` | Dynamic neighbor (2.3.d) | Hub sends NOTIFICATION 2/2 *peer in wrong AS* to `*172.16.0.12` | `remote-as 65000` |
| 4 | HUB | `bgp listen limit 2` | Dynamic neighbor (2.3.d) | `Total dynamically created neighbors: 2/(2 max)`; SPOKE3 stays `Active` | `bgp listen limit 10` |
| 5 | SPOKE1 | `ip nhrp shortcut` missing | Spoke-to-spoke (2.3.e, 2.3.b) | Asymmetric path: SPOKE2 → SPOKE1 direct (`H` route), SPOKE1 → SPOKE2 via hub; hub redirects increase | `ip nhrp shortcut` |
| 6 | SPOKE3 | `ip mtu 1500`, no `ip tcp adjust-mss` | GRE/IPsec overhead (2.3.a) | 1500-byte DF ping fails silently; 1400 works | `ip mtu 1400`, `ip tcp adjust-mss 1360` |

**Masking order.** Fault 2 hides fault 3 and fault 4 (no IKE → no tunnel → no BGP); fault 3 hides fault 4 from
SPOKE2's point of view (the limit is only reached once two sessions are up); fault 1 hides fault 5. Fix in the
order underlay → GRE/VRF → IKE → NHRP → BGP → shortcuts → MTU and re-verify the lower layer after every change.

**Optional drills.**

1. Remove `match fvrf INET` from the hub's IKEv2 policy only and clear the sessions. Which `show crypto ikev2 policy`
   field tells you that the policy no longer applies to the INET VRF?
2. Change the hub to advertise the clinic /24s instead of the aggregate (`neighbor SPOKES route-reflector-client`
   and no `summary-only`). Spoke-to-spoke still works — but how many routes does each spoke carry with 500 clinics?

## 12. Final Solution

The underlay of every router is in VRF INET with its own default route, and every Tunnel0 uses `tunnel vrf INET`.
IKEv2 uses one proposal, a policy matched on the FVRF, a wildcard keyring and profile IKEV2-DMVPN referenced by the
IPsec profile. NHRP phase 3 runs with `redirect` on the hub and `shortcut` on all spokes. The hub accepts any spoke in
172.16.0.0/24 as an iBGP dynamic neighbor (limit 10) and advertises only the 10.0.0.0/8 aggregate; spokes advertise
their clinic LAN. All tunnels use IP MTU 1400 and TCP MSS 1360. Final configs: [HUB](configs/final/HUB.cfg) ·
[SPOKE1](configs/final/SPOKE1.cfg) · [SPOKE2](configs/final/SPOKE2.cfg) · [SPOKE3](configs/final/SPOKE3.cfg) ·
[INET](configs/final/INET.cfg).

## 13. Lessons Learned

- A front-door VRF removes recursive-routing problems and Internet route leaks, but every tunnel needs `tunnel vrf`.
- IKEv2 separates *what to negotiate* (proposal/policy) from *who and how to authenticate* (keyring/profile); scope
  mistakes in the keyring hit only some peers.
- `bgp listen range` makes the hub configuration independent of the number of spokes; protect it with `bgp listen limit`.
- In phase 3 the hub may summarize; spokes need `ip nhrp shortcut` and the hub `ip nhrp redirect`.
- Asymmetric spoke-to-spoke paths are a classic sign of a missing shortcut on one side.
- Always configure tunnel MTU and MSS; encrypted GRE adds 60–80 bytes.

> **ملاحظة:** الـ Front-door VRF يفصل جدول توجيه الإنترنت عن جدول الشبكة الداخلية؛ لا تنسَ `tunnel vrf` على كل نفق.

## 14. Cleanup and Reset

Turn off debugging (`undebug all`), remove the INET test route from Task 9 if it is still there, and clear dynamic
state (`clear crypto session`, `clear ip nhrp`, `clear ip bgp *`). To repeat the lab, `write erase` + `reload` all
five routers and paste `configs/initial/`; to keep a working cloud, paste `configs/final/`. If you replaced the
`CHANGE_ME_LAB_ONLY` key with your own value, do not export those configs. Stop, wipe and delete the CML lab (or
delete the GNS3/EVE-NG project).
