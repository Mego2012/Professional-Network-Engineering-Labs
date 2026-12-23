# Lab 11-03 — SD-WAN Data Plane Limits and Control Plane Troubleshooting

**Scope:** Exam — ENCOR 350-401 v1.2 (1.2.a SD-WAN control and data plane elements; 1.2.b benefits and limitations; 2.2.b IPsec tunnelling)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-11-03-sdwan-data-plane-limits-and-troubleshooting` |
| Track / Module | CCNP ENCOR — [11 SD-WAN Architecture](../../README.md) |
| Level | 3 Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v autonomous mode + IOSv); optional DevNet SD-WAN sandbox |
| Requirements | Catalyst 8000V 17.9+ and IOSv 15.9 (CML reference platforms or your own licensed images) — 4 nodes, fits CML-Free; optional DevNet Catalyst SD-WAN sandbox |
| Exam mapping | ENCOR 350-401 v1.2 — 1.2.a, 1.2.b, 2.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

> **Honest scope statement.** Part A runs on free images: it reproduces the SD-WAN *data plane*
> (one IPsec tunnel per transport colour, BFD inside every tunnel) in autonomous mode, so you can
> measure its costs. Real SD-WAN edges get IPsec keys from the Controller over OMP instead of
> running IKEv2, and encapsulate ESP in UDP for NAT traversal. Part B uses representative output from
> a live fabric because the controllers have no free emulator; reproduce it on the DevNet sandbox
> if you have a reservation.

## 1. Objective

- Build per-colour IPsec overlay tunnels with BFD and verify them as SD-WAN data plane elements.
- Calculate and measure the IPsec encapsulation overhead and the effective MTU, and set `ip mtu` /
  `ip tcp adjust-mss` accordingly.
- Measure transport failover with BFD (300 ms × 3) and without it, and relate it to SD-WAN BFD defaults.
- Diagnose five fabric tickets from `show sdwan` output: Validator reachability, organization name,
  serial allow-list, unresolved TLOC and NAT-blocked BFD.
- Write a migration decision record that weighs measured benefits against limitations.

## 2. Scenario

A logistics company runs SD-WAN at 12 sites and wants to roll it out to 60 more. Operations has five
open fabric tickets, and the architecture board wants hard numbers on two limitations before
approving the rollout: "how much MTU do we lose?" and "how fast do we really fail over?". You build a
two-site data plane replica to measure, solve the tickets, and write the decision record.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| EDGE-A | HQ WAN edge (system IP 10.0.0.1) | Cat8000v 17.9+ autonomous | CML-Free reference platform | 1 |
| EDGE-B | Branch WAN edge (system IP 10.1.0.1) | Cat8000v 17.9+ autonomous | CML-Free reference platform | 1 |
| MPLS-PE | Simulated MPLS transport | IOSv 15.9 | CML-Free reference platform | 1 |
| INET | Simulated Internet transport | IOSv 15.9 | CML-Free reference platform | 1 |
| SD-WAN fabric | Ticket reproduction | DevNet Catalyst SD-WAN sandbox | Free reservation | optional |

## 4. Topology

```mermaid
flowchart LR
    A["EDGE-A<br/>Lo0 10.0.0.1<br/>Lo100 10.0.10.1/24"] -- "Gi1 100.64.1.1/30 — Gi0/0 .2" --- PE["MPLS-PE"]
    PE -- "Gi0/1 100.64.1.6 — Gi1 100.64.1.5/30" --- B["EDGE-B<br/>Lo0 10.1.0.1<br/>Lo100 10.1.10.1/24"]
    A -- "Gi2 203.0.113.1/30 — Gi0/0 .2" --- I["INET"]
    I -- "Gi0/1 198.51.100.2 — Gi2 198.51.100.1/30" --- B
    A == "Tunnel1 10.255.31.0/30 (mpls, cost 10, BFD)" === B
    A == "Tunnel2 10.255.32.0/30 (biz-internet, cost 20, BFD)" === B
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| EDGE-A | Loopback0 | 10.0.0.1/32 | System IP / router ID |
| EDGE-A | Loopback100 | 10.0.10.1/24 | Service LAN (VPN 10 stand-in) |
| EDGE-A | Gi1 | 100.64.1.1/30 | Transport mpls |
| EDGE-A | Gi2 | 203.0.113.1/30 | Transport biz-internet |
| EDGE-A | Tunnel1 / Tunnel2 | 10.255.31.1/30, 10.255.32.1/30 | Overlay per colour |
| EDGE-B | Loopback0 | 10.1.0.1/32 | System IP / router ID |
| EDGE-B | Loopback100 | 10.1.10.1/24 | Service LAN |
| EDGE-B | Gi1 | 100.64.1.5/30 | Transport mpls |
| EDGE-B | Gi2 | 198.51.100.1/30 | Transport biz-internet |
| EDGE-B | Tunnel1 / Tunnel2 | 10.255.31.2/30, 10.255.32.2/30 | Overlay per colour |
| MPLS-PE | Gi0/0 / Gi0/1 | 100.64.1.2/30, 100.64.1.6/30 | Provider |
| INET | Gi0/0 / Gi0/1 | 203.0.113.2/30, 198.51.100.2/30 | Provider |

## 6. VLAN Table

Not applicable — all links are routed point-to-point; service-side segments are loopbacks standing
in for SD-WAN service VPNs.

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| EDGE-A | [configs/final/EDGE-A.cfg](configs/final/EDGE-A.cfg) |
| EDGE-B | [configs/final/EDGE-B.cfg](configs/final/EDGE-B.cfg) |
| MPLS-PE | [configs/final/MPLS-PE.cfg](configs/final/MPLS-PE.cfg) |
| INET | [configs/final/INET.cfg](configs/final/INET.cfg) |

## 8. Implementation Steps

### Part A — Data plane replica and measurements

**Task 1 — Underlay per colour.** Configure the transport interfaces and the two underlay static
routes on each edge (MPLS peer subnet via MPLS-PE, default via INET). Verify the TLOC addresses are
reachable *per transport*: `ping 100.64.1.5 source GigabitEthernet1` and
`ping 198.51.100.1 source GigabitEthernet2` from EDGE-A.

**Task 2 — IPsec overlay tunnels.** Configure the IKEv2 proposal, policy, keyring (one peer per
remote TLOC), profile, transform set and IPsec profile from the final config, then Tunnel1 (source
Gi1, destination EDGE-B's mpls address) and Tunnel2 (source Gi2, destination EDGE-B's Internet
address) with `tunnel mode ipsec ipv4`. One tunnel per colour pair mirrors an SD-WAN TLOC-to-TLOC tunnel.

**Task 3 — BFD and the OMP stand-in.** Add `bfd interval 300 min_rx 300 multiplier 3` and
`ip ospf bfd` on both tunnels, OSPF on the tunnels and loopbacks, cost 10 on mpls and 20 on Internet.
Verify: `show bfd neighbors` (two sessions `Up`), `show ip route 10.1.10.0` (via Tunnel1).

**Task 4 — Calculate the overhead.** For ESP tunnel mode with `esp-aes 256 esp-sha256-hmac` compute
the largest inner packet that fits in a 1500-byte underlay MTU:
outer IP 20 + ESP header 8 + IV 16 + ICV 16 = 60 bytes fixed; the encrypted part (inner packet +
2-byte trailer + padding) must be a multiple of 16. Write your answer, then continue.

**Task 5 — Measure the effective MTU.**

```text
EDGE-A(config)# interface Tunnel1
EDGE-A(config-if)# no ip mtu 1400
EDGE-A# show ip interface Tunnel1 | include MTU
EDGE-A# ping 10.1.10.1 source Loopback100 df-bit size 1438
EDGE-A# ping 10.1.10.1 source Loopback100 df-bit size 1439
```

The first ping must succeed, the second must fail. Compare with `show crypto ipsec sa | include mtu`.
Restore `ip mtu 1400` (a round number that also leaves room for an extra 8-byte UDP header as SD-WAN
uses) and keep `ip tcp adjust-mss 1360` (1400 − 40) so TCP never needs fragmentation.

**Task 6 — Measure failover with BFD.** From EDGE-A start
`ping 10.1.10.1 source Loopback100 repeat 3000 timeout 1`. On MPLS-PE shut `GigabitEthernet0/1`
(the far side of EDGE-A's path — EDGE-A's own interface stays up). Count the `.` characters
(≈ seconds of outage). Check `show ip route 10.1.10.0` now points to Tunnel2. Re-enable the interface.

**Task 7 — Measure failover without BFD.** Remove `ip ospf bfd` from both tunnels on both edges and
repeat Task 6. Record the outage again, then restore BFD.

**Task 8 — Quantify the limitations.** Fill the table (answers in section 10):

| Metric | Value measured | Implication for the rollout |
|---|---|---|
| Max inner packet on a 1500-byte transport | | |
| Outage with BFD 300 ms × 3 | | |
| Outage with routing-protocol timers only | | |
| BFD packets per second per tunnel at SD-WAN default (hello 1 s) and at 300 ms | | |

### Part B — Fabric tickets (representative output; reproducible on the DevNet sandbox)

For each ticket write: plane affected (orchestration / management / control / data), root cause,
fix, and the command that proves the fix.

**Ticket T1 — new branch never appears in the Manager.**

```text
BR7-EDGE1# show sdwan control connection-history
PEER    PEER   PEER            SITE  DOMAIN PEER          PEER PUB                      LOCAL  REMOTE
TYPE    PROT   SYSTEM IP       ID    ID     PUBLIC IP     PORT     LOCAL COLOR  STATE   ERROR  ERROR  REPEAT COUNT
vbond   dtls   0.0.0.0         0     0      192.0.2.10    12346    biz-internet connect DCONFAIL NOERR 57
BR7-EDGE1# show ip route 0.0.0.0
% Network not in table
```

**Ticket T2 — replacement router refused after RMA.**

```text
BR3-EDGE1# show sdwan control connection-history
vbond   dtls   0.0.0.0         0     0      192.0.2.10    12346    biz-internet tear_down SERNTPRES NOERR 12
```

**Ticket T3 — branch built by a contractor.**

```text
BR9-EDGE1# show sdwan control local-properties | include organization
organization-name            Academy-Lab
BR9-EDGE1# show sdwan control connection-history
vbond   dtls   0.0.0.0         0     0      192.0.2.10    12346    mpls         tear_down CTORGNMMIS NOERR 9
```

**Ticket T4 — BR2 cannot reach a data-centre prefix although OMP knows it.**

```text
BR2-EDGE1# show sdwan omp routes vpn 10 10.200.0.0/16
                                          PATH                      ATTRIBUTE
VPN    PREFIX              FROM PEER      ID   LABEL   STATUS     TYPE    TLOC IP          COLOR          ENCAP
10     10.200.0.0/16       10.255.255.101 1    1003    Inv,U      installed 10.255.255.50  mpls           ipsec
10     10.200.0.0/16       10.255.255.102 1    1003    Inv,U      installed 10.255.255.50  mpls           ipsec
BR2-EDGE1# show sdwan bfd sessions system-ip 10.255.255.50
% No entries found.
```

(BR2-EDGE1 has only `biz-internet` and `lte` TLOCs; the data centre advertises the prefix only via
its `mpls` TLOC, which is `restrict`.)

**Ticket T5 — BR4 and BR5 cannot reach each other directly; both reach HQ.**

```text
BR4-EDGE1# show sdwan control local-properties wan-interface-list
INTERFACE  PUBLIC IP      PORT   PRIVATE IP    PORT   VS/VM  COLOR         STATE  NAT TYPE
GigabitEthernet2 198.51.100.40 5062  192.168.1.2  12346  2/1    biz-internet  up     D
BR4-EDGE1# show sdwan bfd sessions | include 10.255.255.15
10.255.255.15   5     down    biz-internet  biz-internet  192.168.1.2  198.51.100.50  4997  ipsec  7  1000
```

(BR5's local properties also show NAT type `D` — symmetric NAT on both consumer routers.)

### Part C — Decision record

Write a one-page record titled "SD-WAN rollout to 60 sites" with exactly these headings and check
it against the criteria in section 9: *Benefits observed*, *Limitations measured*, *Mitigations*,
*Decision*. It must cite at least three numbers from Task 8 and at least two tickets.

## 9. Verification

| Check | Pass criterion |
|---|---|
| `show crypto ikev2 sa` (EDGE-A) | Two SAs `READY`, one per remote TLOC address |
| `show crypto ipsec sa | include pkts encaps` | Counters increase on Tunnel1 while Tunnel2 stays near idle (cost 20) |
| `show bfd neighbors` | Two sessions `Up`, 300 ms intervals |
| `show ip ospf neighbor` | Two FULL neighbours over Tunnel1 and Tunnel2 |
| `show ip route 10.1.10.0` | Via Tunnel1; via Tunnel2 during Task 6 |
| Task 5 pings | 1438 succeeds, 1439 fails with DF set (no `ip mtu`) |
| Task 6 vs Task 7 | Outage with BFD ≈ 1–2 s; without BFD tens of seconds |
| Tickets | Root causes match section 10 |
| Decision record | Four headings present; ≥ 3 measured numbers; ≥ 2 tickets referenced; a clear go/no-go with conditions |

## 10. Expected Output

Representative EDGE-A output (values vary):

```text
EDGE-A# show bfd neighbors
IPv4 Sessions
NeighAddr          LD/RD         RH/RS     State     Int
10.255.31.2        4097/4097     Up        Up        Tu1
10.255.32.2        4098/4098     Up        Up        Tu2

EDGE-A# show ip interface Tunnel1 | include MTU
  MTU is 1438 bytes

EDGE-A# ping 10.1.10.1 source Loopback100 df-bit size 1439
Type escape sequence to abort.
Sending 5, 1439-byte ICMP Echos to 10.1.10.1, timeout is 2 seconds:
Packet sent with a source address of 10.0.10.1
Packet sent with the DF bit set
M.M.M
Success rate is 0 percent (0/5)

EDGE-A# ping 10.1.10.1 source Loopback100 repeat 3000 timeout 1
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!.!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
```

**Task 4/8 key.** Fixed overhead 60 bytes leaves 1440 for inner packet + 2-byte trailer + padding;
1440 is a multiple of 16, so the inner packet maximum is 1438 bytes (62 bytes overhead). With BFD
300 ms × 3 detection is ≤ 0.9 s, observed outage about 1–2 s including SPF and the first lost ping;
OSPF alone waits up to the 40 s dead interval (DPD may shorten it). BFD costs ~1 packet/s per
direction per tunnel at SD-WAN defaults (1 s × 7 → up to 7 s detection) and ~3.3 packets/s at 300 ms —
multiplied by every tunnel in a full mesh, which is why faster BFD and full mesh do not scale together.

**Ticket key.**

| Ticket | Plane | Root cause | Fix and proof |
|---|---|---|---|
| T1 | Orchestration | No underlay default route: the edge cannot reach the Validator (DTLS connection failure) | Add the VPN 0 default route / fix the transport; `show sdwan control connections` shows vbond then vmanage/vsmart `up` |
| T2 | Orchestration | New chassis serial not in the authorised list (serial not present) | Add the device to the Manager's device list (PnP/serial file), sync to Validators; history clears |
| T3 | Orchestration/control | Organization name differs in case and spelling from the certificate | Set `organization-name "ACADEMY-LAB"` exactly; connections come up |
| T4 | Control → data | OMP route is invalid/unresolved: the only next-hop TLOC (DC mpls, restricted) has no BFD session from BR2 | Advertise the prefix with the DC `biz-internet` TLOC too, or add a TLOC/route policy; status becomes `C,I,R` |
| T5 | Data | Both edges are behind symmetric NAT (type D); hole punching fails, so the BFD session stays down | Static NAT / port forwarding on one side or a non-symmetric NAT; until then traffic hairpins via HQ (hub-and-spoke for these sites) |

## 11. Troubleshooting Scenarios

**Scenario A — MTU black hole.** Remove `ip tcp adjust-mss 1360` and `ip mtu 1400` on Tunnel1 of
both edges and block ICMP unreachable on INET/MPLS-PE (`no ip unreachables` on their interfaces).
Symptom: small pings succeed, large DF packets silently disappear. Diagnose with the Task 5 sweep.
Fix: restore MSS adjustment and the tunnel MTU.

**Scenario B — asymmetric BFD timers.** On EDGE-B set `bfd interval 1000 min_rx 1000 multiplier 3`
on Tunnel1. Symptom: `show bfd neighbors details` shows the session negotiates to the slower value;
failover in Task 6 takes ~3 s. Root cause: BFD uses the larger of local TX and remote RX. Fix: match timers.

**Scenario C — wrong TLOC peer.** On EDGE-A change the keyring `PEER-INET` address to
198.51.100.2 (the provider, not the edge). Symptom: `show crypto ikev2 sa` lacks the Internet SA,
Tunnel2 BFD down, only one path left. Fix: point the peer at the remote TLOC address.

## 12. Final Solution

Each edge has one IKEv2/IPsec VTI per transport colour (Tunnel1 mpls, Tunnel2 biz-internet), BFD
300 ms × 3 inside each tunnel, OSPF over the tunnels with cost preferring MPLS, `ip mtu 1400` and
`ip tcp adjust-mss 1360`. Configs: [EDGE-A](configs/final/EDGE-A.cfg), [EDGE-B](configs/final/EDGE-B.cfg),
[MPLS-PE](configs/final/MPLS-PE.cfg), [INET](configs/final/INET.cfg).

## 13. Lessons Learned

- Every SD-WAN tunnel costs ~60–80 bytes of MTU; set tunnel MTU and TCP MSS deliberately.
- BFD inside the tunnel is what makes sub-second transport failover possible — and what loads small
  routers when multiplied by a full mesh.
- Most "SD-WAN is down" tickets are orchestration problems: underlay reachability to the Validator,
  serial allow-list and organization name.
- An OMP route is only usable if its TLOC is reachable over a BFD-up tunnel.
- NAT type matters: two symmetric NATs cannot build a direct tunnel.

> **ملاحظة:** رسائل مثل DCONFAIL و SERNTPRES و CTORGNMMIS تظهر في `show sdwan control connection-history` وتشير غالباً إلى مشكلة في مرحلة التعريف مع الـ Validator وليست في التوجيه.

## 14. Cleanup and Reset

1. Restore BFD, `ip mtu 1400` and `ip tcp adjust-mss 1360` if you removed them, or reload `configs/final`.
2. To reuse the edges: `no interface Tunnel1`, `no interface Tunnel2`, `no router ospf 1`, then remove the crypto IPsec profile, transform set, IKEv2 profile, keyring, policy and proposal.
3. `no shutdown` any provider interface you disabled in Task 6/7.
4. Release the DevNet sandbox reservation if used, or delete the CML/GNS3 project.
