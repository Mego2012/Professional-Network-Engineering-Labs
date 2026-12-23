# Lab 08-11 — VXLAN with a BGP EVPN Control Plane: FRR Leaf VTEPs, Route Reflector Spine, ARP Suppression and MAC Mobility

**Scope:** Exam — ENCOR 350-401 v1.2 (2.3.b VXLAN)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-11-vxlan-bgp-evpn-frr` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | containerlab (all-FRR, free), CML, GNS3, EVE-NG |
| Requirements | FRRouting 9.x/10.x (free, container or Ubuntu package); Catalyst 8000V for SPINE (CML reference image or own licensed copy) or the free FRR spine; Alpine hosts (free); Wireshark (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.3.b |
| Validation status | Static review — FRR and IOS XE configs written against vendor documentation, not executed |

## 1. Objective

- Explain why a control plane replaces flood-and-learn in VXLAN fabrics, and which EVPN route types do what.
- Build an OSPF underlay with loopback VTEP addresses and an iBGP L2VPN EVPN overlay with a route-reflector spine.
- Read EVPN **type-3** (inclusive multicast Ethernet tag) routes that build the per-VNI flood list and **type-2** (MAC/IP advertisement) routes that program remote MACs.
- Turn on ARP suppression and prove that ARP requests no longer cross the fabric.
- Move a host between leaves and observe the **MAC mobility** sequence number.

## 2. Scenario

The static VXLAN prototype from [Lab 08-10](../encor-lab-08-10-vxlan-linux-static-capture/README.md)
worked, but the team found its limits: every VTEP must list every other VTEP, every
broadcast is replicated to all of them, and remote MACs are learned only after
traffic arrives. Before ordering a leaf-spine fabric, the architects want to see
the industry-standard alternative — BGP EVPN — on free software, and compare.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| SPINE | OSPF underlay + iBGP EVPN route reflector (not a VTEP) | Catalyst 8000V 17.9+ | FRR container ([spine.conf](configs/final/frr/spine.conf)) | 1 |
| LEAF1, LEAF2 | VTEPs, VNI 100 | FRR 9.x on Linux (container or Ubuntu VM) | Yes | 2 |
| H1, H2 | Hosts | Alpine Linux | Yes | 2 |

The all-FRR variant runs in containerlab on any Linux machine with Docker and the `vxlan` kernel module;
the topology file is [scripts/evpn.clab.yml](scripts/evpn.clab.yml). In CML/GNS3/EVE-NG use the
Catalyst 8000V spine with Ubuntu nodes running the `frr` package as leaves.

## 4. Topology

```mermaid
flowchart TB
    SP["SPINE (RR)<br/>Lo0 10.0.0.1<br/>OSPF + iBGP l2vpn evpn"]
    L1["LEAF1 VTEP<br/>lo 10.0.0.11<br/>br100 + vxlan100"] -- "eth1 — Gi2 (eth1)<br/>10.255.1.0/30" --- SP
    L2["LEAF2 VTEP<br/>lo 10.0.0.12<br/>br100 + vxlan100"] -- "eth1 — Gi3 (eth2)<br/>10.255.2.0/30" --- SP
    H1["H1 10.0.100.11/24"] -- "eth1 — eth2" --- L1
    H2["H2 10.0.100.12/24"] -- "eth1 — eth2" --- L2
    L1 -. "VXLAN VNI 100 (data plane)" .- L2
```

Interface names in brackets are those of the FRR spine variant.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SPINE | Lo0 (lo) | 10.0.0.1/32 | Router ID, BGP RR |
| SPINE | Gi2 (eth1) | 10.255.1.1/30 | To LEAF1 |
| SPINE | Gi3 (eth2) | 10.255.2.1/30 | To LEAF2 |
| LEAF1 | lo | 10.0.0.11/32 | Router ID, BGP source, VTEP |
| LEAF1 | eth1 | 10.255.1.2/30 | Underlay |
| LEAF2 | lo | 10.0.0.12/32 | Router ID, BGP source, VTEP |
| LEAF2 | eth1 | 10.255.2.2/30 | Underlay |
| H1 | eth1 | 10.0.100.11/24 | VNI 100 |
| H2 | eth1 | 10.0.100.12/24 | VNI 100 |

| BGP | Value |
|---|---|
| AS | 65000 (iBGP) |
| Address family | L2VPN EVPN only (`no bgp default ipv4-unicast`) |
| RD / RT | Auto-derived by FRR: RD `<router-id>:<n>`, RT `65000:100` |

## 6. VLAN Table

| Segment | VNI | Subnet | Members |
|---|---|---|---|
| br100 on each leaf | 100 | 10.0.100.0/24 | eth2 (host, untagged) + vxlan100 |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/SPINE.cfg](configs/final/SPINE.cfg) | Catalyst 8000V spine: OSPF + EVPN route reflector |
| [configs/final/frr/spine.conf](configs/final/frr/spine.conf) | Free FRR alternative for the spine |
| [configs/final/frr/leaf1.conf](configs/final/frr/leaf1.conf), [leaf2.conf](configs/final/frr/leaf2.conf) | FRR leaf configs |
| [scripts/leaf-vxlan.sh](scripts/leaf-vxlan.sh) | Linux bridge + VXLAN data plane on a leaf |
| [scripts/daemons](scripts/daemons) | `/etc/frr/daemons` with bgpd and ospfd enabled |
| [scripts/evpn.clab.yml](scripts/evpn.clab.yml) | containerlab topology (all-FRR) |

## 8. Implementation Steps

**Task 1 — Deploy.** containerlab: `cd scripts && sudo containerlab deploy -t evpn.clab.yml`.
CML/GNS3/EVE-NG: paste SPINE.cfg on the Catalyst 8000V; on each Ubuntu leaf run
`sudo apt install -y frr`, copy `daemons` to `/etc/frr/daemons`, the leaf config to `/etc/frr/frr.conf`,
then `sudo systemctl restart frr`. In both cases enter a leaf shell with `docker exec -it clab-encor-08-11-evpn-leaf1 bash`
(containerlab) or SSH, and use `vtysh` for FRR commands.

**Task 2 — Underlay.** Before looking at EVPN, verify the transport:

```text
leaf1# show ip ospf neighbor              ! FULL with 10.0.0.1
leaf1# show ip route ospf                 ! 10.0.0.1/32 and 10.0.0.12/32
$ ping -c3 -I 10.0.0.11 10.0.0.12         ! VTEP-to-VTEP reachability
```

**Task 3 — Data plane on the leaves.** If you did not use containerlab (which runs it automatically),
run `sudo ./leaf-vxlan.sh 1` on LEAF1 and `2` on LEAF2. Compare with Lab 08-10: there is **no `remote`**
and learning is **off** — the VTEP depends on BGP for both flooding and MAC reachability.

```bash
ip -d link show vxlan100        # vxlan id 100 local 10.0.0.11 ... nolearning
bridge fdb show dev vxlan100    # empty until FRR programs entries in Task 4
```

**Task 4 — EVPN overlay.** The configs already contain the BGP section; check the sessions and VNI:

```text
spine# show bgp l2vpn evpn summary        ! (IOS XE: show bgp l2vpn evpn summary) two neighbors established
leaf1# show bgp l2vpn evpn summary
leaf1# show evpn vni                      ! VNI 100, type L2, VxLAN IF vxlan100, # Remote VTEPs 1
leaf1# show evpn vni 100                  ! Remote VTEPs: 10.0.0.12
leaf1# show bgp l2vpn evpn route type multicast
```

The type-3 route from 10.0.0.12 is what put LEAF2 into LEAF1's flood list. Confirm in Linux:
`bridge fdb show dev vxlan100 | grep 00:00:00:00:00:00` → `dst 10.0.0.12` (installed by zebra, not typed by you).

**Task 5 — MAC/IP routes.** From H1 `ping -c3 10.0.100.12`, then:

```text
leaf1# show evpn mac vni 100              ! H1 local on eth2, H2 remote via 10.0.0.12
leaf1# show bgp l2vpn evpn route type macip
leaf1# show evpn arp-cache vni 100        ! IP-to-MAC bindings learned from EVPN type-2
$ bridge fdb show dev vxlan100            ! H2 MAC "dst 10.0.0.12 ... extern_learn"
```

Fill in a table with, for one type-2 route: RD, ESI, Ethernet tag, MAC, IP, label/VNI, next hop,
route targets. Explain why LEAF1 knows H2's MAC even though data-plane learning is disabled on vxlan100
(LEAF2 learned it locally and advertised it in a type-2 route — control-plane learning).

**Task 6 — ARP suppression.** `leaf-vxlan.sh` set `neigh_suppress on`. On LEAF2 run
`tcpdump -ni eth2 arp` while H1 clears its ARP cache (`ip neigh flush all`) and pings H2 again.
Then capture on LEAF1 eth1 (`tcpdump -ni eth1 -w /tmp/fabric.pcap udp port 4789`) and open the file in
Wireshark with the display filter `vxlan && arp`. With suppression the ARP request is answered
locally by LEAF1 from the EVPN ARP cache and does **not** cross the fabric. Disable it
(`bridge link set dev vxlan100 neigh_suppress off`), repeat, and record the difference.

**Task 7 — MAC mobility.** Simulate a VM moving from LEAF1 to LEAF2:

```bash
# note H1's MAC (ip link show eth1 on H1), then disconnect H1:
ip link set eth1 down                                   # on H1
# on LEAF2 create a namespace that uses the same MAC and IP
ip netns add moved
ip link add veth-moved type veth peer name veth-br
ip link set veth-moved netns moved
ip netns exec moved ip link set veth-moved address <H1-MAC>
ip netns exec moved ip addr add 10.0.100.11/24 dev veth-moved
ip netns exec moved ip link set veth-moved up
ip link set veth-br master br100 && ip link set veth-br up
ip netns exec moved ping -c3 10.0.100.12                # announces the MAC on LEAF2
```

```text
leaf1# show evpn mac vni 100 mac <H1-MAC>     ! now remote via 10.0.0.12, "Sync/Mobility seq" incremented
leaf1# show bgp l2vpn evpn route type macip   ! the type-2 route carries the MAC Mobility extended community
```

**Task 8 — Compare (deliverable).** Write a comparison table "static VXLAN (Lab 08-10) vs BGP EVPN (this lab)"
with rows: how remote VTEPs are discovered, how BUM traffic is replicated, how remote MACs are learned,
ARP handling, behaviour when a host moves, configuration effort when adding a third leaf. Each row must cite
a command output you captured.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show ip ospf neighbor` | leaves / SPINE | Underlay adjacencies FULL |
| `show bgp l2vpn evpn summary` | SPINE | Both leaves established, prefixes received |
| `show evpn vni 100` | LEAF1 | L2 VNI 100, remote VTEP 10.0.0.12 |
| `show bgp l2vpn evpn route type multicast` | LEAF1 | Type-3 routes from 10.0.0.11 and 10.0.0.12 |
| `show evpn mac vni 100` | LEAF1 | Local and remote MACs |
| `bridge fdb show dev vxlan100` | LEAF1 | Flood entry and remote MAC programmed by zebra (`extern_learn`) |
| `ping 10.0.100.12` | H1 | Overlay reachability |
| Task 6 tcpdump | LEAF1/LEAF2 | ARP not carried across the fabric with suppression on |

## 10. Expected Output

Representative FRR output (RDs, ages and sequence numbers will differ):

```text
leaf1# show evpn vni
VNI        Type VxLAN IF              # MACs   # ARPs   # Remote VTEPs  Tenant VRF
100        L2   vxlan100              2        2        1               default
```

```text
leaf1# show bgp l2vpn evpn route type multicast
BGP table version is 6, local router ID is 10.0.0.11
Status codes: s suppressed, d damped, h history, * valid, > best, i - internal
EVPN type-1 prefix: [1]:[EthTag]:[ESI]:[IPlen]:[VTEP-IP]:[Frag-id]
EVPN type-2 prefix: [2]:[EthTag]:[MAClen]:[MAC]:[IPlen]:[IP]
EVPN type-3 prefix: [3]:[EthTag]:[IPlen]:[OrigIP]

   Network          Next Hop            Metric LocPrf Weight Path
Route Distinguisher: 10.0.0.11:2
*> [3]:[0]:[32]:[10.0.0.11]
                    10.0.0.11                          32768 i
                    ET:8 RT:65000:100
Route Distinguisher: 10.0.0.12:2
*>i[3]:[0]:[32]:[10.0.0.12]
                    10.0.0.12                     100      0 i
                    RT:65000:100 ET:8
```

```text
leaf1# show evpn mac vni 100
Number of MACs (local and remote) known for this VNI: 2
Flags: N=sync-neighs, I=local-inactive, P=peer-active, X=peer-proxy
MAC               Type   Flags Intf/Remote ES/VTEP            VLAN  Seq #'s
aa:c1:ab:11:00:11 local        eth2                                 0/0
aa:c1:ab:12:00:12 remote       10.0.0.12                            0/0
```

```text
$ bridge fdb show dev vxlan100
00:00:00:00:00:00 dst 10.0.0.12 self permanent
aa:c1:ab:12:00:12 dst 10.0.0.12 self extern_learn
```

## 11. Troubleshooting Scenarios

**Fault A — Route reflector not configured.**

- *Break it:* on the spine remove `route-reflector-client` for the leaves.
- *Symptoms:* BGP sessions stay up, but each leaf sees only its own type-3 route; `show evpn vni 100` shows 0 remote VTEPs; H1 ↔ H2 fails.
- *Diagnose:* `show bgp l2vpn evpn route` on a leaf; the spine has both leaves' routes but does not reflect them (iBGP split horizon).
- *Fix:* restore `neighbor LEAFS route-reflector-client` under `address-family l2vpn evpn`.

**Fault B — VNI not advertised.**

- *Break it:* on LEAF2 `router bgp 65000` → `address-family l2vpn evpn` → `no advertise-all-vni`.
- *Symptoms:* LEAF1 has no type-3/type-2 routes from 10.0.0.12; `show evpn vni` on LEAF2 shows nothing or no remote VTEPs.
- *Fix:* `advertise-all-vni` makes zebra-known VNIs into EVPN routes.

**Fault C — VXLAN device not in the bridge.**

- *Break it:* on LEAF1 `ip link set vxlan100 nomaster`.
- *Symptoms:* `show evpn vni` no longer lists VNI 100 (zebra needs the VXLAN device to be a bridge member to map it to a broadcast domain); H1 isolated.
- *Fix:* `ip link set vxlan100 master br100` and verify `show evpn vni` again.

## 12. Final Solution

OSPF area 0 connects the loopbacks; SPINE ([SPINE.cfg](configs/final/SPINE.cfg) or
[spine.conf](configs/final/frr/spine.conf)) reflects L2VPN EVPN routes between LEAF1 and LEAF2
([leaf1.conf](configs/final/frr/leaf1.conf), [leaf2.conf](configs/final/frr/leaf2.conf)). Each leaf has
`vxlan100` (VNI 100, local = loopback, no static remote, learning off, ARP suppression on) bridged with
its host port. Type-3 routes build the flood list, type-2 routes program MAC/IP bindings, and the MAC
mobility sequence handles moves. The comparison table from Task 8 is the written deliverable.

## 13. Lessons Learned

- BGP EVPN is the control plane; VXLAN remains the data plane — the encapsulation is identical to Lab 08-10.
- Type-3 routes = "I am a VTEP for this VNI" (flood list); type-2 routes = "this MAC/IP is behind me".
- Control-plane learning removes most flooding and enables ARP suppression and fast, sequence-numbered host mobility.
- SD-Access uses VXLAN with a LISP control plane instead of BGP EVPN; the principle — a mapping database instead of flooding — is the same.

> **ملاحظة:** في BGP EVPN تُعلَن عناوين MAC عبر BGP قبل وصول أي حركة بيانات، لذلك يقلّ الإغراق (Flooding) في الشبكة.

## 14. Cleanup and Reset

- containerlab: `cd scripts && sudo containerlab destroy -t evpn.clab.yml --cleanup`.
- Ubuntu leaves: `sudo ip link del vxlan100; sudo ip link del br100; sudo ip netns del moved`, restore the default `/etc/frr/frr.conf` and `sudo systemctl restart frr`.
- SPINE: `no router bgp 65000`, `no router ospf 1`, or `write erase` + `reload`; delete the CML/GNS3/EVE-NG lab when done.
