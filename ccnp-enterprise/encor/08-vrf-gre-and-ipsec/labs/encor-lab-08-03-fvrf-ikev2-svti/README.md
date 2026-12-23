# Lab 08-03 — Front-Door VRF with an IKEv2 Static VTI and OSPF inside the Customer VRF

**Scope:** Exam — ENCOR 350-401 v1.2 (2.2.a VRF; 2.2.b GRE and IPsec tunnelling)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-03-fvrf-ikev2-svti` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | CML, GNS3, EVE-NG |
| Requirements | Catalyst 8000V 17.9+ (CML reference image or own licensed copy; CSR1000v 16.12/17.3 also works); IOSv 15.9 for INET; Alpine Linux or VPCS hosts (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.2.a, 2.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Design a router with three routing contexts: a **front-door VRF** (INTERNET) for transport, an **inside VRF** (CORP) for users, and the global table for management.
- Configure IKEv2 (proposal, policy, keyring, profile) that is matched by FVRF.
- Build a native IPsec static VTI (`tunnel mode ipsec ipv4`) with `tunnel vrf INTERNET` and run OSPF inside CORP over it.
- Operate the VPN: read `show crypto session fvrf ... ivrf ...`, check DPD, force a rekey, and compare GCM vs CBC transform output.
- Troubleshoot an FVRF mismatch from symptoms.

## 2. Scenario

After Lab 08-02 the security team raises another concern: the routers still hold
the Internet default route in the global table, which is also where management
lives. A misconfigured static route could send management or user traffic to the
Internet unencrypted. The new design places the Internet link in its own VRF
(front-door VRF). Only the IPsec tunnel may "reach through" that VRF, and the users
in VRF CORP see nothing but OSPF routes learned over the tunnel. The team also
moves from IKEv1 to IKEv2 and from GRE over IPsec to a lighter static VTI.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| HQ-R1 | HQ router (FVRF INTERNET, IVRF CORP) | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| BR1-R1 | Branch router (FVRF INTERNET, IVRF CORP) | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| INET | Simulated Internet | IOSv 15.9(3)M | CML-Free reference image | 1 |
| PC1, PC2 | Hosts | Alpine Linux / VPCS | Yes | 2 |

Catalyst 8000V needs about 4 GB RAM per instance; with two instances plus IOSv the
lab fits the 5-node CML-Free limit.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 10.0.10.10/24"] -- "eth0 — Gi2<br/>10.0.10.0/24 (CORP)" --- HQ["HQ-R1"]
    HQ -- "Gi1 — Gi0/0<br/>203.0.113.0/30 (INTERNET)" --- INET["INET"]
    INET -- "Gi0/1 — Gi1<br/>203.0.113.4/30 (INTERNET)" --- BR["BR1-R1"]
    BR -- "Gi2 — eth0<br/>10.1.10.0/24 (CORP)" --- PC2["PC2 10.1.10.10/24"]
    HQ -. "Tunnel1 IKEv2 sVTI<br/>overlay CORP 172.16.1.0/30<br/>transport VRF INTERNET" .- BR
```

```mermaid
flowchart TB
    subgraph R["HQ-R1 routing contexts"]
        G["Global: Lo0 10.0.0.1 (management)"]
        F["VRF INTERNET: Gi1, default route to 203.0.113.2"]
        C["VRF CORP: Gi2, Tunnel1, OSPF 10"]
    end
    C -- "tunnel vrf INTERNET<br/>(encrypt, then look up in INTERNET)" --> F
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Description |
|---|---|---|---|---|
| HQ-R1 | Lo0 | global | 10.0.0.1/32 | Management |
| HQ-R1 | Gi1 | INTERNET | 203.0.113.1/30 | Tunnel source |
| HQ-R1 | Gi2 | CORP | 10.0.10.1/24 | HQ LAN |
| HQ-R1 | Tunnel1 | CORP | 172.16.1.1/30 | sVTI overlay |
| BR1-R1 | Lo0 | global | 10.1.0.1/32 | Management |
| BR1-R1 | Gi1 | INTERNET | 203.0.113.5/30 | Tunnel source |
| BR1-R1 | Gi2 | CORP | 10.1.10.1/24 | Branch LAN |
| BR1-R1 | Tunnel1 | CORP | 172.16.1.2/30 | sVTI overlay |
| INET | Gi0/0 / Gi0/1 | global | 203.0.113.2/30, 203.0.113.6/30 | Internet |
| PC1 / PC2 | eth0 | — | 10.0.10.10/24 gw .1 / 10.1.10.10/24 gw .1 | Hosts |

| VRF | RD | Purpose | Routing |
|---|---|---|---|
| INTERNET | 65001:1 | Transport (front door) | Static default to INET |
| CORP | 65001:100 | Users + tunnel overlay | OSPF 10, router ID 10.0.0.10 / 10.1.0.10 |

## 6. VLAN Table

Not applicable — no VLANs; each VRF owns routed interfaces.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| INET | [configs/final/INET.cfg](configs/final/INET.cfg) |

Start from routers that have only a hostname and the INET config. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Create the two VRFs and place the physical interfaces (both routers).**

```text
vrf definition INTERNET
 rd 65001:1
 address-family ipv4
 exit-address-family
vrf definition CORP
 rd 65001:100
 address-family ipv4
 exit-address-family
interface GigabitEthernet1
 vrf forwarding INTERNET
 ip address 203.0.113.1 255.255.255.252      ! .5 on BR1-R1
 no shutdown
interface GigabitEthernet2
 vrf forwarding CORP
 ip address 10.0.10.1 255.255.255.0          ! 10.1.10.1 on BR1-R1
 no shutdown
ip route vrf INTERNET 0.0.0.0 0.0.0.0 203.0.113.2   ! 203.0.113.6 on BR1-R1
```

Check: `show ip route` (global) contains **only** Lo0; `ping vrf INTERNET 203.0.113.5`
succeeds; `ping 203.0.113.5` (global) fails — the design goal.

**Task 2 — IKEv2 proposal and policy matched by FVRF.** IKE packets arrive in VRF
INTERNET, so the policy must say so; without `match fvrf` the default policy only
matches the global table.

```text
crypto ikev2 proposal PROP-AES256
 encryption aes-cbc-256
 integrity sha256
 group 19 14
crypto ikev2 policy POL-INTERNET
 match fvrf INTERNET
 proposal PROP-AES256
```

**Task 3 — Keyring and profile.**

```text
crypto ikev2 keyring KR-SITES
 peer BR1                                   ! peer HQ on BR1-R1
  address 203.0.113.5                       ! 203.0.113.1 on BR1-R1
  pre-shared-key CHANGE_ME_LAB_ONLY
crypto ikev2 profile IKEV2-SITES
 match fvrf INTERNET
 match identity remote address 203.0.113.5 255.255.255.255
 identity local address 203.0.113.1
 authentication remote pre-share
 authentication local pre-share
 keyring local KR-SITES
 dpd 10 3 periodic
```

**Task 4 — IPsec profile and the static VTI.**

```text
crypto ipsec transform-set TS-GCM256 esp-gcm 256
 mode tunnel
crypto ipsec profile IPSEC-SITES
 set transform-set TS-GCM256
 set ikev2-profile IKEV2-SITES
interface Tunnel1
 vrf forwarding CORP
 ip address 172.16.1.1 255.255.255.252       ! .2 on BR1-R1
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source GigabitEthernet1
 tunnel mode ipsec ipv4
 tunnel destination 203.0.113.5               ! 203.0.113.1 on BR1-R1
 tunnel vrf INTERNET
 tunnel protection ipsec profile IPSEC-SITES
```

`vrf forwarding CORP` = where the tunnel's *payload* is routed. `tunnel vrf INTERNET`
= the table used to reach `tunnel destination`. Check `show interfaces Tunnel1 | include protocol|Tunnel vrf`
and `show crypto ikev2 sa` (status READY).

**Task 5 — OSPF inside VRF CORP.**

```text
router ospf 10 vrf CORP
 router-id 10.0.0.10                          ! 10.1.0.10 on BR1-R1
 passive-interface GigabitEthernet2
interface Tunnel1
 ip ospf network point-to-point
 ip ospf 10 area 0
interface GigabitEthernet2
 ip ospf 10 area 0
```

Verify `show ip ospf vrf CORP neighbor` (FULL over Tunnel1) and
`show ip route vrf CORP ospf`. From PC1, `ping 10.1.10.10` and `traceroute 10.1.10.10`
(two hops: 10.0.10.1, 172.16.1.2 — INET never appears because it is underneath the tunnel).

**Task 6 — Operate the VPN.**

1. `show crypto session fvrf INTERNET ivrf CORP detail` — note the session status, the IKEv2 SA and the IPsec flow `permit ip 0.0.0.0/0.0.0.0 0.0.0.0/0.0.0.0` (a VTI protects *any* traffic routed into it).
2. `show crypto ipsec sa interface Tunnel1 | include transform|mtu|current_peer|lifetime` — record the transform (`esp-gcm 256`), path MTU and remaining SA lifetime.
3. Force a rekey: `clear crypto ikev2 sa remote 203.0.113.5` on HQ-R1; ping continuously from PC1 and count lost packets.
4. Check DPD: on INET shut Gi0/1 for 60 seconds, watch `show crypto ikev2 sa` and the OSPF neighbor on HQ-R1, then restore it and time the recovery.
5. Deliverable: a short table of the four values (transform, IPsec MTU, packets lost on rekey, recovery time after the outage) with one sentence explaining each.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show vrf` | HQ-R1 | INTERNET: Gi1; CORP: Gi2, Tu1 |
| `show ip route` | HQ-R1 | Global table has no default route (management only) |
| `show ip route vrf INTERNET` | HQ-R1 | Only the default and the Gi1 /30 |
| `show ip route vrf CORP` | HQ-R1 | `O 10.1.10.0/24 via 172.16.1.2, Tunnel1` |
| `show interfaces Tunnel1` | HQ-R1 | `Tunnel protocol/transport IPSEC/IP`, `Tunnel transport VRF "INTERNET"`, protection profile IPSEC-SITES |
| `show crypto ikev2 sa detail` | HQ-R1 | fvrf INTERNET / ivrf CORP, status READY, AES-CBC-256, SHA256, DH group 19 |
| `show crypto session fvrf INTERNET ivrf CORP` | HQ-R1 | Session UP-ACTIVE to 203.0.113.5 |
| `show ip ospf vrf CORP neighbor` | HQ-R1 | 10.1.0.10 FULL on Tunnel1 |
| `ping 10.1.10.10` | PC1 | End-to-end CORP connectivity |

## 10. Expected Output

Representative output (SPIs, counters and timers will differ):

```text
HQ-R1# show crypto ikev2 sa
 IPv4 Crypto IKEv2  SA

Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         203.0.113.1/500       203.0.113.5/500       INTERNET/CORP        READY
      Encr: AES-CBC, keysize: 256, PRF: SHA256, Hash: SHA256, DH Grp:19, Auth sign: PSK, Auth verify: PSK
      Life/Active Time: 28800/412 sec
```

```text
HQ-R1# show interfaces Tunnel1 | include line protocol|Tunnel source|protocol/transport|Tunnel transport|protection
Tunnel1 is up, line protocol is up
  Tunnel source 203.0.113.1 (GigabitEthernet1), destination 203.0.113.5
  Tunnel protocol/transport IPSEC/IP
  Tunnel transport VRF "INTERNET"
  Tunnel protection via IPSec (profile "IPSEC-SITES")
```

```text
HQ-R1# show ip route vrf CORP ospf

Routing Table: CORP
      10.0.0.0/8 is variably subnetted, 3 subnets, 2 masks
O        10.1.10.0/24 [110/1001] via 172.16.1.2, 00:05:10, Tunnel1
```

```text
HQ-R1# show ip route
Gateway of last resort is not set

      10.0.0.0/32 is subnetted, 1 subnets
C        10.0.0.1 is directly connected, Loopback0
```

## 11. Troubleshooting Scenarios

**Fault A — `tunnel vrf` missing.**

- *Break it:* on BR1-R1 `interface Tunnel1` → `no tunnel vrf INTERNET`.
- *Symptoms:* Tunnel1 on BR1-R1 goes line protocol down; OSPF neighbor lost; `show crypto ikev2 sa` empty.
- *Diagnose:* `show interfaces Tunnel1` (no "Tunnel transport VRF" line); `show ip route 203.0.113.1` in the global table returns `% Network not in table` — the destination is unreachable from the table the tunnel now uses.
- *Fix:* `tunnel vrf INTERNET`.

**Fault B — IKEv2 profile does not match the FVRF.**

- *Break it:* on HQ-R1 `crypto ikev2 profile IKEV2-SITES` → `no match fvrf INTERNET` (the profile then matches only the global table).
- *Symptoms:* the tunnel stays down; with `debug crypto ikev2` (lab only) the responder logs that no profile matches the peer identity / negotiation fails in AUTH.
- *Diagnose:* `show crypto ikev2 profile IKEV2-SITES` — compare "Match criteria" with the FVRF of Gi1.
- *Fix:* `match fvrf INTERNET` (or `match fvrf any`).

**Fault C — OSPF on the wrong process.**

- *Break it:* configure `router ospf 1` in the global table and put Tunnel1 into `ip ospf 1 area 0`.
- *Symptoms:* IOS rejects or the interface never forms a neighbor; `show ip ospf vrf CORP interface brief` no longer lists Tu1.
- *Root cause / fix:* an interface in VRF CORP can only run an OSPF process bound to CORP; revert to `ip ospf 10 area 0`.

## 12. Final Solution

Gi1 is in FVRF INTERNET with a static default route; Gi2 and Tunnel1 are in IVRF
CORP; the global table holds only Lo0. Tunnel1 is an IKEv2 static VTI (AES-CBC-256,
SHA-256, DH 19/14, PSK; ESP AES-GCM-256 tunnel mode, DPD 10/3 periodic) with
`tunnel vrf INTERNET`. OSPF process 10 in CORP runs point-to-point over the tunnel.
Configs: [HQ-R1](configs/final/HQ-R1.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) · [INET](configs/final/INET.cfg).

## 13. Lessons Learned

- A front-door VRF removes Internet routes from every table except the transport VRF — a strong safety design for branch routers.
- `vrf forwarding` on a tunnel = inside VRF (payload); `tunnel vrf` = front-door VRF (transport). Both IKE policy and profile must `match fvrf`.
- A static VTI protects `any/any`; routing (here OSPF) decides what enters the tunnel — no crypto ACLs.
- IKEv2 separates proposal (algorithms), policy (which proposal for which FVRF/local address), keyring (credentials) and profile (identity + authentication).

> **ملاحظة:** الـ Front-door VRF يحمل حركة النقل فقط، بينما يبقى المستخدمون في الـ VRF الداخلي ولا يرون أي مسار إلى الإنترنت.

## 14. Cleanup and Reset

- Remove the VPN objects in reverse order: `no interface Tunnel1`, `no crypto ipsec profile IPSEC-SITES`, `no crypto ipsec transform-set TS-GCM256`, `no crypto ikev2 profile IKEV2-SITES`, `no crypto ikev2 keyring KR-SITES`, `no crypto ikev2 policy POL-INTERNET`, `no crypto ikev2 proposal PROP-AES256`.
- Remove `router ospf 10 vrf CORP`, then `no vrf definition CORP` and `no vrf definition INTERNET` (this also strips the interface addresses).
- Or simply `write erase` + `reload` on each router, or delete the CML/GNS3/EVE-NG lab to free host memory.
