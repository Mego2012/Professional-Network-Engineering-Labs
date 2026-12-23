# Lab 07-02 — DMVPN Phase 2 with OSPF and IPsec: Six Fault Tickets

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-07-02-dmvpn-phase2-ospf-troubleshooting` |
| Track / Module | CCNP ENARSI — [07 VPN Technologies](../../README.md) |
| Level | Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M with crypto support) |
| Requirements | 4 × IOSv with crypto (free option: CML-Free with IOL) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.3.a, 2.3.b, 2.3.c, 2.3.d, 2.3.e; ENCOR 350-401 v1.2 — 2.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.3 Configure and verify DMVPN, single hub)

## 1. Objective

- Troubleshoot a DMVPN cloud in layers: underlay → GRE/mGRE → IPsec → NHRP → routing adjacency → spoke-to-spoke.
- Read the classic spoke NHRP configuration (`ip nhrp map`, `ip nhrp map multicast`, `ip nhrp nhs`) and know what
  each line contributes, compared with the one-line `nhs ... nbma ... multicast` form used in lab 07-01.
- Run OSPF over DMVPN phase 2 correctly: network type broadcast, hub as DR, spokes with priority 0.
- Explain why phase 2 needs the routing protocol to keep the *spoke* as next hop, and watch NHRP resolve it.
- Diagnose IKE phase 1 policy and pre-shared-key scope problems that only affect some tunnels.

## 2. Scenario

A logistics company runs a DMVPN phase 2 design: OSPF area 0 is extended over the tunnel and branch-to-branch
video calls must go directly between spokes. A contractor rebuilt SPOKE2 and "tidied up" the hub and SPOKE1.
Since then the service desk has logged:

| Ticket | Text |
|---|---|
| 1 | Branch 2 router shows its tunnel up, but the hub has never seen it register. |
| 2 | Branch 1 is completely cut off from HQ and Branch 2. |
| 3 | No branch learns any OSPF route, even when its tunnel is registered. |
| 4 | After the above are fixed, Branch 2 still has no OSPF adjacency with the hub. |
| 5 | Branch 1 ↔ Branch 2 calls start, then drop after a few seconds. |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HUB | DMVPN hub, NHRP server, OSPF DR | IOSv 15.9(3)M with crypto (CML-Free: IOL) | 1 |
| SPOKE1, SPOKE2 | Branch routers, OSPF priority 0 | IOSv 15.9(3)M with crypto | 2 |
| INET | Simulated Internet (connected routes only) | IOSv 15.9(3)M | 1 |

Optional: a VPCS or Linux host on each LAN for traceroutes from a real client.

## 4. Topology

```mermaid
flowchart TB
    INET["INET (simulated Internet)"]
    HUB["HUB<br/>Gi0/0 203.0.113.2<br/>Tu0 172.16.0.1 (DR)<br/>LAN 10.0.10.0/24"] -- "Gi0/0 203.0.113.0/30 Gi0/0" --- INET
    S1["SPOKE1<br/>Gi0/0 198.51.100.2<br/>Tu0 172.16.0.11<br/>LAN 10.1.10.0/24"] -- "Gi0/0 198.51.100.0/30 Gi0/1" --- INET
    S2["SPOKE2<br/>Gi0/0 192.0.2.2<br/>Tu0 172.16.0.12<br/>LAN 10.2.10.0/24"] -- "Gi0/0 192.0.2.0/30 Gi0/2" --- INET
    HUB -. "mGRE + IPsec, OSPF broadcast" .- S1
    HUB -. "mGRE + IPsec" .- S2
    S1 -. "phase 2 spoke-to-spoke (NHRP resolution)" .- S2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HUB | Gi0/0 | 203.0.113.2/30 | NBMA address, default via 203.0.113.1 |
| HUB | Gi0/1 | 10.0.10.1/24 | HQ LAN (OSPF passive) |
| HUB | Tunnel0 / Lo0 | 172.16.0.1/24 / 10.0.0.1/32 | Overlay / router ID |
| SPOKE1 | Gi0/0 / Gi0/1 | 198.51.100.2/30 / 10.1.10.1/24 | NBMA / Branch 1 LAN |
| SPOKE1 | Tunnel0 / Lo0 | 172.16.0.11/24 / 10.1.0.1/32 | |
| SPOKE2 | Gi0/0 / Gi0/1 | 192.0.2.2/30 / 10.2.10.1/24 | NBMA / Branch 2 LAN |
| SPOKE2 | Tunnel0 / Lo0 | 172.16.0.12/24 / 10.2.0.1/32 | |
| INET | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.1, 198.51.100.1, 192.0.2.1 (/30) | Provider side |

| Overlay parameter | Value |
|---|---|
| Tunnel key / NHRP network-id | 100 / 100 |
| IKE phase 1 | AES-256, SHA-256, pre-share, DH group 14, wildcard key (placeholder `CHANGE_ME_LAB_ONLY`) |
| IPsec | `esp-aes 256 esp-sha256-hmac`, transport mode, profile DMVPN-PROF |
| OSPF on Tunnel0 | network broadcast, hub priority 255, spokes priority 0, area 0 |
| IP MTU / TCP MSS | 1400 / 1360 |

## 6. VLAN Table

Not applicable — every LAN is one routed interface and the overlay is a tunnel interface.

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| HUB | [configs/initial/HUB.cfg](configs/initial/HUB.cfg) | [configs/final/HUB.cfg](configs/final/HUB.cfg) |
| SPOKE1 | [configs/initial/SPOKE1.cfg](configs/initial/SPOKE1.cfg) | [configs/final/SPOKE1.cfg](configs/final/SPOKE1.cfg) |
| SPOKE2 | [configs/initial/SPOKE2.cfg](configs/initial/SPOKE2.cfg) | [configs/final/SPOKE2.cfg](configs/final/SPOKE2.cfg) |
| INET | [configs/initial/INET.cfg](configs/initial/INET.cfg) | [configs/final/INET.cfg](configs/final/INET.cfg) |

Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key — read it only after closing the tickets.

## 8. Implementation Steps

Work bottom-up. After each fix, re-run the checks of the layer you fixed **and** the next layer up.

**Task 1 — Underlay.** Paste `configs/initial/`. From each spoke ping the hub NBMA address from the NBMA interface:
`ping 203.0.113.2 source GigabitEthernet0/0`. All three underlay paths must work; if one does not, the fault is
not DMVPN.

**Task 2 — GRE/mGRE (Ticket 1).** Compare the tunnel parameters on all three routers:

```text
show interfaces Tunnel0 | include source|destination|key|protocol
show dmvpn detail
HUB# show ip nhrp
```

On SPOKE2 the tunnel is up/up, yet the hub has no entry for 172.16.0.12. Check the tunnel source address that
SPOKE2 places in the outer GRE header and whether INET can route back to it. Correct it so the NBMA address is the
Internet-facing interface.

**Task 3 — IPsec (Ticket 2).** On SPOKE1 and HUB:

```text
show crypto isakmp sa
show crypto isakmp policy
show crypto session detail
debug crypto isakmp          ! on HUB, then clear crypto session on SPOKE1
```

An ISAKMP SA stuck in `MM_NO_STATE` with `atts are not acceptable` / `phase 1 SA policy not acceptable` points at
the phase 1 policy, not the key. Align SPOKE1's policy with the hub (AES-256, SHA-256, group 14). Turn off debugging
with `undebug all`.

**Task 4 — NHRP and multicast (Ticket 2, second layer).** SPOKE1 now registers (`show ip nhrp nhs detail` →
`RE`), but OSPF still has no neighbor on SPOKE1. Check:

```text
SPOKE1# show ip nhrp multicast
HUB# show ip nhrp multicast
SPOKE1# show ip ospf interface Tunnel0
SPOKE1# debug ip ospf hello
```

The spoke receives the hub's hellos (the hub replicates multicast to every registered spoke because of
`ip nhrp map multicast dynamic`) but cannot send its own: it has no multicast mapping to the hub. Add
`ip nhrp map multicast 203.0.113.2` on SPOKE1.

**Task 5 — OSPF DR election (Ticket 3).**

```text
HUB# show ip ospf interface Tunnel0
HUB# show ip ospf neighbor
```

On a broadcast network type at least one router must be DR-eligible, and on DMVPN it must be the hub (spokes
cannot reach each other's multicast). Every router shows priority 0 and the neighbors stay in `2WAY/DROTHER`.
Set `ip ospf priority 255` on the hub Tunnel0 and `clear ip ospf process` on the hub.

**Task 6 — OSPF network type (Ticket 4).** On SPOKE2 and HUB:

```text
show ip ospf interface Tunnel0 | include Network Type|Timer
debug ip ospf hello
```

The debug shows `Mismatched hello parameters from 172.16.0.12` with `Dead R 40 C 120, Hello R 10 C 30`. Make
SPOKE2 use `ip ospf network broadcast` like the rest of the cloud.

**Task 7 — Dynamic neighbors and routing.** With the adjacency issues fixed, check that both spokes formed their
OSPF neighborship dynamically when they registered — there is no static `neighbor` command anywhere:

```text
HUB# show ip ospf neighbor
SPOKE1# show ip route ospf
```

SPOKE1 must see `O 10.2.10.0/24 [110/...] via 172.16.0.12` — the next hop is SPOKE2's tunnel address, not the hub.
That preserved next hop is what makes phase 2 work.

**Task 8 — Spoke-to-spoke (Ticket 5).**

```text
SPOKE1# ping 10.2.10.1 source 10.1.10.1 repeat 50
SPOKE1# show ip nhrp
SPOKE1# show dmvpn
SPOKE1# show crypto isakmp sa
SPOKE2# show running-config | include isakmp key
```

The first packets go through the hub while NHRP resolves 172.16.0.12; once SPOKE1 has a dynamic NHRP entry it
sends directly to 192.0.2.2 and IKE to SPOKE2 must succeed. SPOKE2 only has a key for the hub's address, so the
spoke-to-spoke IKE fails (`MM_NO_STATE`, and on SPOKE2 `No pre-shared key with 198.51.100.2!`) and the call drops.
Replace the hub-only key with the wildcard key on SPOKE2. Repeat the ping and a traceroute twice.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `show dmvpn` | HUB | Two dynamic peers (`D`) UP: 198.51.100.2 / 172.16.0.11 and 192.0.2.2 / 172.16.0.12 |
| `show interfaces Tunnel0 \| include source` | SPOKE2 | `Tunnel source 192.0.2.2 (GigabitEthernet0/0)` |
| `show crypto isakmp sa` | HUB | `QM_IDLE` for both spokes |
| `show ip nhrp multicast` | SPOKE1 | `203.0.113.2  Flags: static` |
| `show ip ospf neighbor` | HUB | Two neighbors `FULL/DROTHER` on Tunnel0 |
| `show ip ospf neighbor` | SPOKE1 | `10.0.0.1  255  FULL/DR` |
| `show ip route ospf` | SPOKE1 | `10.2.10.0/24 via 172.16.0.12` and `10.0.10.0/24 via 172.16.0.1` |
| `traceroute 10.2.10.1 source 10.1.10.1` (second run) | SPOKE1 | One hop: 172.16.0.12 |
| `show dmvpn` | SPOKE1 | Static entry for the hub plus a dynamic entry for 192.0.2.2 |
| `show crypto ipsec sa peer 192.0.2.2 \| include pkts` | SPOKE1 | encaps and decaps increasing |

## 10. Expected Output

Representative output after all fixes.

```text
SPOKE1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1        255   FULL/DR         00:00:36    172.16.0.1      Tunnel0
```

```text
SPOKE1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 7 subnets, 3 masks
O        10.0.10.0/24 [110/1001] via 172.16.0.1, 00:06:10, Tunnel0
O        10.2.10.0/24 [110/1001] via 172.16.0.12, 00:06:10, Tunnel0
```

```text
SPOKE1# show dmvpn
Interface: Tunnel0, IPv4 NHRP Details
Type:Spoke, NHRP Peers:2,

 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 203.0.113.2          172.16.0.1    UP 00:12:02     S
     1 192.0.2.2           172.16.0.12    UP 00:00:41     D
```

Ticket 4 evidence before the fix:

```text
HUB# debug ip ospf hello
OSPF-1 HELLO Tu0: Rcv hello from 10.2.0.1 area 0 172.16.0.12
OSPF-1 HELLO Tu0: Mismatched hello parameters from 172.16.0.12
OSPF-1 HELLO Tu0: Dead R 40 C 120, Hello R 10 C 30 Mask R 255.255.255.0 C 255.255.255.0
```

Ticket 3 evidence before the fix:

```text
HUB# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.1.0.1          0   2WAY/DROTHER    00:00:33    172.16.0.11     Tunnel0
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial`.

| # | Device | Fault | Layer | Symptom / evidence | Fix |
|---|---|---|---|---|---|
| 1 | SPOKE2 | `tunnel source GigabitEthernet0/1` | GRE/mGRE (2.3.a) | Tunnel up/up locally; `show interfaces Tunnel0` source 10.2.10.1; hub has no NHRP entry; NHS `req-sent` grows | `tunnel source GigabitEthernet0/0` |
| 2 | SPOKE1 | ISAKMP policy `hash sha` | IPsec (2.3.c) | `MM_NO_STATE`; debug: phase 1 SA policy not acceptable | `hash sha256` |
| 3 | SPOKE1 | `ip nhrp map multicast 203.0.113.2` missing | NHRP (2.3.b) | NHRP registered, no OSPF neighbor on the spoke; hub sees the spoke as neighbor only intermittently or not at all | Add the multicast mapping |
| 4 | HUB | `ip ospf priority 0` | Dynamic neighbor (2.3.d) | All neighbors `2WAY/DROTHER`, no DR, no routes | `ip ospf priority 255` on the hub |
| 5 | SPOKE2 | `ip ospf network point-to-multipoint` | Dynamic neighbor (2.3.d) | Hello/dead 30/120 vs 10/40 mismatch | `ip ospf network broadcast` |
| 6 | SPOKE2 | `crypto isakmp key ... address 203.0.113.2` | Spoke-to-spoke (2.3.e, 2.3.c) | Hub tunnel fine; spoke-to-spoke IKE fails; calls drop after NHRP resolution | Wildcard key `address 0.0.0.0 0.0.0.0` (or certificates in production) |

**Extra drills on the repaired lab.**

1. Change the hub Tunnel0 to `ip ospf network point-to-multipoint` (and the spokes too). Routing works, but
   `show ip route ospf` on SPOKE1 now shows 10.2.10.0/24 via 172.16.0.1: the hub rewrote the next hop, so phase 2
   spoke-to-spoke never triggers. That is why phase 2 + OSPF uses the broadcast type.
2. Set `ip nhrp network-id 200` on SPOKE1 only. Nothing breaks: the network-id is locally significant. Then set
   `tunnel key 200` on SPOKE1: registration fails — the key is carried in the GRE header and must match.

## 12. Final Solution

All three routers source Tunnel0 from the Internet interface, share tunnel key 100, AES-256/SHA-256/group 14
ISAKMP policy and a wildcard pre-shared key; spokes map the NHS statically, including a multicast mapping, and the
hub maps multicast dynamically. OSPF runs as network type broadcast with the hub as DR (priority 255) and spokes at
priority 0, so spoke routes keep the spoke as next hop and NHRP builds direct IPsec-protected spoke-to-spoke
tunnels. Final configs: [HUB](configs/final/HUB.cfg) · [SPOKE1](configs/final/SPOKE1.cfg) ·
[SPOKE2](configs/final/SPOKE2.cfg) · [INET](configs/final/INET.cfg).

## 13. Lessons Learned

- An mGRE tunnel is "up/up" as soon as it has a source; that says nothing about registration.
- Phase 1 policy mismatch and key mismatch look alike in `show crypto isakmp sa`; the debug tells them apart.
- Spokes need `ip nhrp map multicast <hub NBMA>` (or the `multicast` keyword on `nhs`) for routing hellos.
- OSPF broadcast over DMVPN: hub must be DR, spokes priority 0; all tunnel interfaces need the same network type.
- Phase 2 spoke-to-spoke depends on the routing protocol preserving the spoke next hop.
- Spoke-to-spoke tunnels need IKE between spokes: wildcard PSK or a PKI, not a key bound to the hub address.

> **ملاحظة:** في DMVPN Phase 2 يجب أن يبقى الـ next hop هو عنوان الـ spoke البعيد، وإلا فلن يُبنى نفق مباشر بين الفروع.

## 14. Cleanup and Reset

Turn off any debug (`undebug all`) and clear dynamic state (`clear crypto session`, `clear ip nhrp`,
`clear ip ospf process`). To repeat the tickets, `write erase` + `reload` each router and paste `configs/initial/`;
to keep a working cloud, paste `configs/final/`. If you replaced the `CHANGE_ME_LAB_ONLY` placeholder with your own
key, do not export those configs. Stop, wipe and delete the CML lab (or delete the GNS3/EVE-NG project).
