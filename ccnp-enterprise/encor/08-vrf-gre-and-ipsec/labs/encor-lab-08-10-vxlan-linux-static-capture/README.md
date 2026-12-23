# Lab 08-10 — VXLAN Fundamentals: Static Linux VTEPs over a Routed Underlay, Flood-and-Learn and Header Dissection

**Scope:** Exam — ENCOR 350-401 v1.2 (2.3.b VXLAN)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-10-vxlan-linux-static-capture` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | CML, GNS3, EVE-NG, containerlab |
| Requirements | 2 × Ubuntu 24.04 nodes with iproute2/tcpdump (free); Alpine/VPCS hosts (free); Catalyst 8000V for R1 (CML-Free reference image or own licensed copy) or a free Linux router; Wireshark (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.3.b |
| Validation status | Static review — commands written against iproute2 6.x and the Linux VXLAN driver documentation, not executed |

## 1. Objective

- Explain and build the VXLAN pieces: VTEP, VNI, underlay, overlay, UDP 4789.
- Stretch one Layer 2 subnet (10.0.100.0/24) across two routed underlay subnets with a static unicast VXLAN tunnel.
- Observe **flood-and-learn**: the all-zeros BUM entry, then MAC addresses learned against the remote VTEP IP.
- Dissect a VXLAN packet in Wireshark and calculate the 50-byte overhead.
- Show the effect of a too-small underlay MTU with the DF bit cleared (fragmentation) and set (drops).

## 2. Scenario

Two racks in a small data centre are connected by a routed link (R1). A legacy
application cluster needs its two nodes (H1 and H2) in the same subnet and
broadcast domain, but the network team refuses to stretch a VLAN across the
router. You will prototype VXLAN on two Linux servers acting as VTEPs to show that
Layer 2 can be carried over Layer 3, and document exactly what crosses the wire.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| R1 | Underlay router (MTU 1600) | Catalyst 8000V 17.9+ | CML-Free reference image; or Linux with `net.ipv4.ip_forward=1` | 1 |
| VTEP1, VTEP2 | Linux VTEPs | Ubuntu 24.04 (QEMU VM, or container with NET_ADMIN) | Yes | 2 |
| H1, H2 | Overlay hosts | Alpine Linux / VPCS | Yes | 2 |

Containers share the host kernel: the host must have the `vxlan` module (`modprobe vxlan`).

## 4. Topology

```mermaid
flowchart LR
    H1["H1 10.0.100.11/24"] -- "eth0 — eth2<br/>br100" --- V1["VTEP1<br/>eth1 10.255.1.10"]
    V1 -- "eth1 — Gi2<br/>10.255.1.0/24, MTU 1600" --- R1["R1 underlay"]
    R1 -- "Gi3 — eth1<br/>10.255.2.0/24, MTU 1600" --- V2["VTEP2<br/>eth1 10.255.2.10"]
    V2 -- "eth2 — eth0<br/>br100" --- H2["H2 10.0.100.12/24"]
    V1 -. "vxlan100 VNI 100, UDP 4789" .- V2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Layer | Description |
|---|---|---|---|---|
| R1 | Gi2 | 10.255.1.1/24 | Underlay | To VTEP1 |
| R1 | Gi3 | 10.255.2.1/24 | Underlay | To VTEP2 |
| VTEP1 | eth1 | 10.255.1.10/24, route 10.255.0.0/16 via 10.255.1.1 | Underlay | VTEP source |
| VTEP2 | eth1 | 10.255.2.10/24, route 10.255.0.0/16 via 10.255.2.1 | Underlay | VTEP source |
| VTEP1/2 | eth2, vxlan100, br100 | — | Overlay L2 | Bridge members, no IP |
| H1 | eth0 | 10.0.100.11/24 | Overlay | Host |
| H2 | eth0 | 10.0.100.12/24 | Overlay | Host |

## 6. VLAN Table

| Segment | VNI | Subnet | Gateway | Members |
|---|---|---|---|---|
| br100 on each VTEP | 100 | 10.0.100.0/24 | none (L2 only) | eth2 (host port) + vxlan100 |

There are no 802.1Q tags: each host port is untagged and mapped 1:1 to VNI 100.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | Underlay router |
| [scripts/vtep.sh](scripts/vtep.sh) | Underlay address, VXLAN interface and bridge on VTEP1 (`./vtep.sh 1`) or VTEP2 (`./vtep.sh 2`) |

## 8. Implementation Steps

**Task 1 — Underlay.** Paste R1.cfg on R1. On each VTEP set the underlay address and route
(the first three commands of `vtep.sh`), then:

```bash
ping -c3 10.255.2.10                          # from VTEP1
ping -c3 -M do -s 1572 10.255.2.10            # 1600-byte packet with DF set must pass
```

Configure H1 (`ip addr add 10.0.100.11/24 dev eth0`) and H2 (`10.0.100.12/24`). `ping 10.0.100.12`
from H1 fails: the hosts are in one subnet but on different routed segments, and R1 knows nothing
about 10.0.100.0/24.

**Task 2 — Build the VTEPs.**

```bash
sudo ./vtep.sh 1        # on VTEP1
sudo ./vtep.sh 2        # on VTEP2
```

Read the script before running it. The key commands are:

```bash
ip link add vxlan100 type vxlan id 100 local 10.255.1.10 remote 10.255.2.10 dstport 4789 dev eth1
ip link add br100 type bridge
ip link set vxlan100 master br100
ip link set eth2 master br100
```

`id` = VNI; `local`/`remote` = VTEP addresses; `dstport 4789` = IANA VXLAN port (the Linux default
without it is the legacy 8472); `remote` creates head-end (unicast) replication to one peer.

**Task 3 — Prove the overlay and watch learning.**

```bash
bridge fdb show dev vxlan100          # before traffic: 00:00:00:00:00:00 dst 10.255.2.10 self permanent
# H1: ping -c3 10.0.100.12
bridge fdb show dev vxlan100          # now H2's MAC appears with "dst 10.255.2.10"
bridge fdb show br br100              # H1's MAC on eth2, H2's MAC on vxlan100
ip -s link show vxlan100              # TX/RX counters
```

Explain in two sentences: (1) why the first ARP request reaches VTEP2 (the all-zeros entry floods BUM
traffic to the remote VTEP); (2) how VTEP1 learns which VTEP owns H2's MAC (data-plane learning from the
outer source IP of received packets).

**Task 4 — Capture and dissect.** On VTEP1 run
`sudo tcpdump -ni eth1 -w /tmp/vxlan100.pcap udp port 4789` while H1 pings H2 five times
with `ping -c5 -s 1000 10.0.100.12`. Copy the file to your workstation and open it in Wireshark
(UDP 4789 is decoded as VXLAN automatically). Fill in:

| Header | Field | Value from your capture |
|---|---|---|
| Outer Ethernet | Src / Dst MAC | |
| Outer IPv4 | Src / Dst, protocol, DF flag | |
| Outer UDP | Src port (hash-based), Dst port | |
| VXLAN | Flags, VNI | |
| Inner Ethernet | Src / Dst MAC | |
| Inner IPv4 | Src / Dst | |
| Total | Outer frame length − inner frame length | |

The difference must be 50 bytes (14 outer Ethernet + 20 IPv4 + 8 UDP + 8 VXLAN; on the
IP MTU budget the relevant figure is 50 = 20 + 8 + 8 + 14 inner Ethernet).

**Task 5 — MTU behaviour.** On R1 set `mtu 1500` on Gi2 and Gi3. From H1:

```bash
ping -c3 -M do -s 1472 10.0.100.12       # 1500-byte inner packet
```

Record the result and capture on VTEP2 eth1: the Linux VXLAN driver clears DF on the outer header
by default, so R1 fragments the outer packet and the ping still works (two fragments per packet in the
capture). Now set the outer DF bit on both VTEPs and repeat:

```bash
sudo ip link set vxlan100 type vxlan df set
```

The ping now fails silently (R1 drops the oversized packet; `show interfaces Gi2 | include drops`
or `debug ip icmp` on R1 shows "frag needed"). Restore `mtu 1600` on R1 and confirm the ping works with
DF set. Write a three-line conclusion on why VXLAN underlays should be sized for at least
1550 bytes instead of relying on fragmentation.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `ip -d link show vxlan100` | VTEP1 | `vxlan id 100 remote 10.255.2.10 local 10.255.1.10 dev eth1 ... dstport 4789` |
| `bridge link show` | VTEP1 | eth2 and vxlan100 are ports of br100 |
| `bridge fdb show dev vxlan100` | VTEP1 | BUM entry + H2's MAC with `dst 10.255.2.10` |
| `ping 10.0.100.12` | H1 | Same subnet reached across a routed underlay |
| `show ip route` | R1 | Only 10.255.1.0/24 and 10.255.2.0/24 — no overlay subnet |
| `tcpdump -ni eth1 udp port 4789` | VTEP1 | Encapsulated traffic, VNI 100 |
| `ping -M do -s 1472` (Task 5) | H1 | MTU budget behaves as predicted |

## 10. Expected Output

Representative output (MACs, ports and counters will differ):

```text
$ ip -d link show vxlan100
7: vxlan100: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1550 qdisc noqueue master br100 state UNKNOWN mode DEFAULT group default qlen 1000
    link/ether 3a:5f:11:20:ab:01 brd ff:ff:ff:ff:ff:ff promiscuity 1 minmtu 68 maxmtu 65535
    vxlan id 100 remote 10.255.2.10 local 10.255.1.10 dev eth1 srcport 0 0 dstport 4789 ttl auto ageing 300 udpcsum noudp6zerocsumtx noudp6zerocsumrx
    bridge_slave state forwarding priority 32 cost 100 ...
```

```text
$ bridge fdb show dev vxlan100
00:00:00:00:00:00 dst 10.255.2.10 self permanent
aa:c1:ab:02:00:12 dst 10.255.2.10 self
aa:c1:ab:02:00:12 master br100
```

```text
$ sudo tcpdump -ni eth1 -c 2 udp port 4789
IP 10.255.1.10.48211 > 10.255.2.10.4789: VXLAN, flags [I] (0x08), vni 100
IP 10.0.100.11 > 10.0.100.12: ICMP echo request, id 3, seq 1, length 1008
IP 10.255.2.10.39554 > 10.255.1.10.4789: VXLAN, flags [I] (0x08), vni 100
IP 10.0.100.12 > 10.0.100.11: ICMP echo reply, id 3, seq 1, length 1008
```

With `dev eth1` the kernel derives the VXLAN interface MTU from the underlay device (lower MTU − 50, so 1550 for eth1 at 1600); br100 then uses the smallest member MTU (eth2, 1500). Check yours with `ip link show vxlan100`.

## 11. Troubleshooting Scenarios

**Fault A — Wrong destination port.**

- *Break it:* on VTEP2 delete and recreate vxlan100 without `dstport 4789`.
- *Symptoms:* H1 ↔ H2 fails; captures show VTEP1 sending to UDP 4789 and VTEP2 to UDP 8472.
- *Diagnose:* `ip -d link show vxlan100` on both (`dstport 8472` vs `4789`); `ss -lun | grep -E '4789|8472'`.
- *Fix:* recreate with `dstport 4789` on both sides.

**Fault B — VNI mismatch.**

- *Break it:* recreate vxlan100 on VTEP2 with `id 101`.
- *Symptoms:* packets arrive at VTEP2 (visible in tcpdump on eth1) but are not delivered to H2; no MAC learned.
- *Diagnose:* compare VNIs in the capture and in `ip -d link`.
- *Fix:* both VTEPs must use the same VNI for the segment.

**Fault C — Underlay route missing.**

- *Break it:* `ip route del 10.255.0.0/16` on VTEP1.
- *Symptoms:* `ip -s link show vxlan100` shows TX errors / carrier errors; H1 ↔ H2 fails.
- *Diagnose:* `ip route get 10.255.2.10` → `unreachable`.
- *Fix:* restore the route — the overlay depends entirely on underlay reachability between VTEPs.

## 12. Final Solution

R1 routes the two underlay subnets with MTU 1600. Each VTEP has a `vxlan100` interface
(VNI 100, UDP 4789, static remote = the other VTEP) bridged with its host port in `br100`;
H1 and H2 share 10.0.100.0/24 with no overlay route anywhere in the underlay.
Files: [R1.cfg](configs/final/R1.cfg), [vtep.sh](scripts/vtep.sh).

## 13. Lessons Learned

- VXLAN = MAC-in-UDP: a 24-bit VNI (16 million segments) carried over any IP network.
- Without a control plane, VTEPs use flood-and-learn: BUM traffic is replicated (here head-end to one peer) and remote MACs are learned from data packets.
- Budget 50 bytes of overhead; do not rely on fragmentation in the underlay.
- The underlay never learns overlay addresses — the same principle as LISP and SD-Access (which combines LISP control with VXLAN data plane).

> **ملاحظة:** VXLAN يغلّف إطار Ethernet كاملاً داخل UDP، لذلك يرى الموجّه في الطبقة السفلية عناوين الـ VTEP فقط.

## 14. Cleanup and Reset

```bash
# on each VTEP
sudo ip link del vxlan100
sudo ip link del br100
sudo ip addr flush dev eth1
```

On R1, `write erase` + `reload` or delete the node; delete the CML/GNS3/EVE-NG/containerlab lab when finished
(`sudo containerlab destroy -t <file>` if you built it with containerlab).
