# Lab 07-01 — Single-Hub DMVPN Phase 3 with IPsec and EIGRP

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-07-01-dmvpn-phase3` |
| Track / Module | CCNP ENARSI — [07 VPN Technologies](../../README.md) |
| Level | Fundamentals (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M with crypto support) |
| Requirements | 4 × IOSv with crypto (free option: CML-Free with IOL) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.3.a–e |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.3 DMVPN)

## 1. Objective

- Build an mGRE DMVPN cloud with one hub (NHS) and two dynamically registering spokes.
- Protect all tunnels with IKEv1/IPsec in transport mode using a wildcard pre-shared key placeholder.
- Run EIGRP over the tunnel with a hub summary and stub spokes.
- Enable phase 3 (`ip nhrp redirect` / `ip nhrp shortcut`) and watch a spoke-to-spoke tunnel form on demand.
- Apply a layered troubleshooting method to six DMVPN faults.
- (Optional) Replace EIGRP with OSPF point-to-multipoint over the same tunnel.

## 2. Scenario

A retailer replaces its MPLS circuits with Internet links. The HQ router (HUB) has
a static public address; branches may receive any address from their ISP. The
security policy requires encryption of all inter-site traffic, and the voice team
needs branch-to-branch calls to take the direct path rather than hair-pinning
through HQ. New branches must be added without touching the hub configuration.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HUB | DMVPN hub, NHRP server | IOSv 15.9(3)M | 1 |
| SPOKE1, SPOKE2 | Branch routers | IOSv 15.9(3)M | 2 |
| INET | Simulated Internet (only connected routes) | IOSv 15.9(3)M | 1 |

Optional: a VPCS host on each LAN for traceroutes.

## 4. Topology

```mermaid
flowchart TB
    INET["INET (simulated Internet)"]
    HUB["HUB<br/>Gi0/0 203.0.113.2<br/>Tu0 172.16.0.1<br/>LAN 10.0.10.0/24"] -- "Gi0/0 203.0.113.0/30 Gi0/0" --- INET
    S1["SPOKE1<br/>Gi0/0 198.51.100.2<br/>Tu0 172.16.0.11<br/>LAN 10.1.10.0/24"] -- "Gi0/0 198.51.100.0/30 Gi0/1" --- INET
    S2["SPOKE2<br/>Gi0/0 192.0.2.2<br/>Tu0 172.16.0.12<br/>LAN 10.2.10.0/24"] -- "Gi0/0 192.0.2.0/30 Gi0/2" --- INET
    HUB -. "mGRE + IPsec, NHRP, EIGRP 100" .- S1
    HUB -. "mGRE + IPsec" .- S2
    S1 -. "on-demand shortcut" .- S2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HUB | Gi0/0 | 203.0.113.2/30 | Underlay (NBMA), default via 203.0.113.1 |
| HUB | Gi0/1 | 10.0.10.1/24 | HQ LAN |
| HUB | Tunnel0 | 172.16.0.1/24 | Overlay, NHS |
| SPOKE1 | Gi0/0 | 198.51.100.2/30 | Underlay, default via 198.51.100.1 |
| SPOKE1 | Gi0/1 | 10.1.10.1/24 | Branch 1 LAN |
| SPOKE1 | Tunnel0 | 172.16.0.11/24 | Overlay |
| SPOKE2 | Gi0/0 | 192.0.2.2/30 | Underlay, default via 192.0.2.1 |
| SPOKE2 | Gi0/1 | 10.2.10.1/24 | Branch 2 LAN |
| SPOKE2 | Tunnel0 | 172.16.0.12/24 | Overlay |
| INET | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.1, 198.51.100.1, 192.0.2.1 (/30) | Provider side |

| Overlay parameter | Value |
|---|---|
| Tunnel key | 100 |
| NHRP network-id | 100 (locally significant) |
| IKE phase 1 | AES-256, SHA-256, pre-share, DH group 14 |
| IPsec phase 2 | `esp-aes 256 esp-sha256-hmac`, transport mode |
| IP MTU / TCP MSS | 1400 / 1360 |

## 6. VLAN Table

Not applicable — each LAN is a single routed interface; the overlay is a tunnel.

## 7. Configuration Files

| Device | Final |
|---|---|
| HUB | [configs/final/HUB.cfg](configs/final/HUB.cfg) |
| SPOKE1 | [configs/final/SPOKE1.cfg](configs/final/SPOKE1.cfg) |
| SPOKE2 | [configs/final/SPOKE2.cfg](configs/final/SPOKE2.cfg) |
| INET | [configs/final/INET.cfg](configs/final/INET.cfg) |

Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Underlay.** Address the Internet links and add a static default on
HUB and the spokes. Verify `ping 203.0.113.2 source Gi0/0` from each spoke.

**Task 2 — mGRE + NHRP without crypto.** Configure Tunnel0 on all three routers
(see configs) but omit `tunnel protection`. On the hub: `ip nhrp map multicast dynamic`.
On spokes: `ip nhrp nhs 172.16.0.1 nbma 203.0.113.2 multicast`. Verify
`show dmvpn` on HUB lists both spokes as `UP` with attribute `D`.

**Task 3 — Routing.** EIGRP 100 on Tunnel0 and the LANs, passive elsewhere. Spokes:
`eigrp stub connected`. Hub: `ip summary-address eigrp 100 10.0.0.0 255.0.0.0` on
Tunnel0. Spokes now see only `D 10.0.0.0/8 via 172.16.0.1`.

**Task 4 — Phase 3.** Hub: `ip nhrp redirect`. Spokes: `ip nhrp shortcut`. From
SPOKE1 `ping 10.2.10.1 source 10.1.10.1 repeat 20` — the first packets go via the
hub, then a shortcut forms.

**Task 5 — IPsec.** Configure the ISAKMP policy, wildcard key placeholder
(`crypto isakmp key CHANGE_ME_LAB_ONLY address 0.0.0.0 0.0.0.0` — replace with your
own lab value on every router), transform set in transport mode, IPsec profile and
`tunnel protection ipsec profile DMVPN-PROF`. Tunnels re-establish encrypted.

**Task 6 (optional) — OSPF instead of EIGRP.** Remove EIGRP and configure on every tunnel:

```text
interface Tunnel0
 ip ospf network point-to-multipoint
 ip ospf 1 area 0
interface GigabitEthernet0/1
 ip ospf 1 area 0
router ospf 1
 passive-interface GigabitEthernet0/1
```

Spokes then learn every /24 (no summary inside an area) with the hub as next hop;
phase 3 still redirects and builds shortcuts.

## 9. Verification

| Command | Device | Proves |
|---|---|---|
| `show dmvpn` | HUB | Two dynamic peers UP |
| `show ip nhrp nhs detail` | SPOKE1 | NHS 172.16.0.1 responding (`RE`) |
| `show crypto isakmp sa` | HUB | `QM_IDLE` with both spoke NBMA addresses |
| `show crypto ipsec sa \| i peer\|encaps\|decaps` | SPOKE1 | Counters increasing in both directions |
| `show ip eigrp neighbors` | HUB | Two neighbors on Tu0 |
| `show ip route eigrp` | SPOKE1 | `D 10.0.0.0/8 [90/...] via 172.16.0.1` only |
| `traceroute 10.2.10.1 source 10.1.10.1` (twice) | SPOKE1 | First: via 172.16.0.1; second: direct 172.16.0.12 |
| `show ip route nhrp` | SPOKE1 | `H 10.2.10.0/24 [250/1] via 172.16.0.12` |
| `show dmvpn` | SPOKE1 | Dynamic entry for 192.0.2.2 / 172.16.0.12 |
| `show ip nhrp traffic` | HUB | Redirect indications sent > 0 |

## 10. Expected Output

```text
HUB# show dmvpn
Legend: Attrb --> S - Static, D - Dynamic, I - Incomplete
        N - NATed, L - Local, X - No Socket
        T1 - Route Installed, T2 - Nexthop-override
        C - CTS Capable, I2 - Temporary
==========================================================================
Interface: Tunnel0, IPv4 NHRP Details
Type:Hub, NHRP Peers:2,

 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 198.51.100.2        172.16.0.11    UP 00:21:40     D
     1 192.0.2.2           172.16.0.12    UP 00:21:12     D
```

```text
SPOKE1# traceroute 10.2.10.1 source 10.1.10.1
  1 172.16.0.1 4 msec 3 msec 4 msec
  2 172.16.0.12 6 msec 5 msec 5 msec
SPOKE1# traceroute 10.2.10.1 source 10.1.10.1
  1 172.16.0.12 3 msec 3 msec 3 msec
```

```text
SPOKE1# show ip route nhrp
      10.0.0.0/8 is variably subnetted, 4 subnets, 3 masks
H        10.2.10.0/24 [250/1] via 172.16.0.12, 00:00:41, Tunnel0
```

```text
SPOKE1# show crypto ipsec sa peer 192.0.2.2 | include peer|pkts
   current_peer 192.0.2.2 port 500
    #pkts encaps: 18, #pkts encrypt: 18, #pkts digest: 18
    #pkts decaps: 18, #pkts decrypt: 18, #pkts verify: 18
```

## 11. Troubleshooting Scenarios

Introduce each fault on the working lab, identify it with the layered method, then revert.

| # | Break it | Symptom | Command → evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | SPOKE2: `tunnel key 200` | SPOKE2 never appears on HUB; IKE may still be up | SPOKE2 `show ip nhrp nhs detail` → `req-sent` grows, `repl-recv 0`; HUB `show dmvpn` lists only SPOKE1 | GRE key mismatch — hub silently drops the GRE packets | `tunnel key 100` |
| B | SPOKE1: `ip nhrp nhs 172.16.0.1 nbma 203.0.113.2` (drop `multicast`) | DMVPN `UP`, but no EIGRP neighbor on SPOKE1; HUB shows neighbor flapping with `retry limit exceeded` | `show ip eigrp neighbors` (both); `show ip nhrp multicast` on SPOKE1 → empty | Spoke cannot send multicast hellos to the hub | Restore `multicast` keyword |
| C | HUB: `crypto isakmp key` changed to a different placeholder string | Both spokes down after SA expiry/clear | `show crypto isakmp sa` → `MM_NO_STATE`; `debug crypto isakmp` → `%CRYPTO-4-IKMP_BAD_MESSAGE: IKE message from 198.51.100.2 failed its sanity check or is malformed` | PSK mismatch | Same key on all routers |
| D | SPOKE2: transform set `esp-aes esp-sha-hmac` | IKE `QM_IDLE` but tunnel to SPOKE2 has no traffic | `debug crypto ipsec` → `IPSEC(validate_proposal_request): proposal part #1 ... no acceptable proposals`; `show crypto ipsec sa` no SA for peer | Phase 2 proposal mismatch | Use `esp-aes 256 esp-sha256-hmac` |
| E | HUB: `no ip nhrp redirect` | Everything reachable, but branch-to-branch traffic always via hub; voice jitter | `traceroute` stays two hops; HUB `show ip nhrp traffic` → `Redirect: 0`; SPOKE1 `show ip route nhrp` empty | Phase 3 trigger missing | `ip nhrp redirect` on hub |
| F | SPOKE1: `router eigrp 100` → `network 198.51.100.0 0.0.0.3` and hub learns it | Tunnel to SPOKE1 flaps every minute | `%TUN-5-RECURDOWN: Tunnel0 temporarily disabled due to recursive routing` | NBMA prefix advertised into the overlay, so the route to the tunnel destination points into the tunnel | Remove the network statement; keep underlay out of overlay routing |
| G | Remove `ip tcp adjust-mss 1360` everywhere and copy a large file over HTTP between LANs | Small pings work; TCP sessions stall | `ping 10.2.10.1 source 10.1.10.1 size 1400 df-bit` → `M.M.M.` | Encapsulation overhead exceeds path MTU, PMTUD blocked | Restore `ip mtu 1400` and `ip tcp adjust-mss 1360` |

**Layered method in practice (fault A).** Underlay: spoke-to-hub NBMA ping works.
IPsec: `show crypto isakmp sa` shows `QM_IDLE` — so not crypto. NHRP: registrations
are sent but never answered → the hub never accepts the GRE packets → compare
`show interfaces tunnel0 | include key` on both ends.

## 12. Final Solution

HUB runs mGRE Tunnel0 with `ip nhrp map multicast dynamic`, `ip nhrp redirect`, an
EIGRP summary 10.0.0.0/8 and IPsec profile DMVPN-PROF; each spoke registers with
`ip nhrp nhs 172.16.0.1 nbma 203.0.113.2 multicast`, enables `ip nhrp shortcut`, runs
EIGRP as a connected stub and uses the same tunnel key, MTU/MSS and crypto
parameters. Configs: [HUB](configs/final/HUB.cfg) · [SPOKE1](configs/final/SPOKE1.cfg) ·
[SPOKE2](configs/final/SPOKE2.cfg) · [INET](configs/final/INET.cfg).

## 13. Lessons Learned

- Troubleshoot DMVPN in layers: underlay, IPsec, NHRP, routing, shortcuts.
- The tunnel key must match; the NHRP network-id need not.
- Spokes need a multicast mapping to the hub for routing hellos.
- Phase 3 lets the hub summarize — scalability and direct spoke paths at the same time.
- Never advertise underlay addresses into the overlay (recursive routing).
- Set `ip mtu` and `ip tcp adjust-mss` on every tunnel; most "random" application failures over VPNs are MTU.

> **ملاحظة:** نجاح IKE (QM_IDLE) لا يعني نجاح النفق؛ تحقق دائماً من عدّادات encaps وdecaps في الاتجاهين.

## 14. Cleanup and Reset

Clear the crypto and NHRP state first if you want to keep the nodes (`clear crypto session`,
`clear ip nhrp`, `clear dmvpn session`), then restore the routers: re-paste `configs/final/` to undo a
troubleshooting fault, or `write erase` and `reload` to start Task 1 from an empty router. When you are finished,
stop and wipe the CML lab (or delete the GNS3/EVE-NG project). The pre-shared key in the configs is the
placeholder `CHANGE_ME_LAB_ONLY`; if you replaced it with your own value, do not save that config outside the lab.
