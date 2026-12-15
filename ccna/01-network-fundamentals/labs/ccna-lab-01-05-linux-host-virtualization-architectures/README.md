# Lab 01-05 — Virtualization and Architecture Sandbox on a Linux Host

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-05-linux-host-virtualization-architectures` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (2 nodes: fits CML-Free); Parts B–D also run on any Linux VM in VMware Workstation, VirtualBox or Hyper-V |
| Requirements | One Ubuntu Server 22.04/24.04 VM (free) with iproute2, traceroute, tcpdump; Cisco IOSv 15.9 for R1 (CML licence or own image; CML-Free uses IOL); optional Docker — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.12, 1.2.b, 1.2.c, 1.2.d, 1.2.f |
| Validation status | Static review — scripts checked with `bash -n` and ShellCheck, R1 config checked by `tools/lint_configs.py`; not executed on an emulator |

## 1. Objective

- Identify the hypervisor a server runs on, and explain the difference between a virtual machine, a container and a network namespace by observing them.
- Build **virtual switches** (Linux bridges) with workloads attached, uplink them to a physical router, and separate two tenants that use the **same** subnet with **VRFs** on IOS.
- Use network namespaces as routers and switches to build a miniature **three-tier** campus and prove the access → distribution → core path.
- Build a **2-spine / 3-leaf** fabric, verify that every leaf-to-leaf path has the same hop count, and watch **ECMP** spread flows over both spines.
- Build a **hub-and-spoke WAN** with an on-premises server and a **cloud** VPC, predict and then measure round-trip times, and compare backhauled with local Internet breakout.

## 2. Scenario

Before the accountancy firm from Lab 01-04 buys switches for its new head office and decides what
to move to a public cloud, its IT contractor wants the team to *see* each architecture rather than
read about it. Hardware is not available yet, so you get one Ubuntu virtual machine. Everything —
tenants, switches, routers, branches, the Internet and the cloud — is built from Linux network
namespaces, bridges and virtual cables, the same kernel features that hypervisors and container
platforms use. One real Cisco router, R1, hosts two customers whose networks overlap, so you can see
why a VRF is called "a router inside the router".

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HOST1 | Virtualization host and architecture sandbox | Ubuntu Server 22.04/24.04 (cloud image in GNS3/CML/EVE-NG, or any Ubuntu VM), 2 vCPU, 2 GB RAM | 1 |
| R1 | Tenant gateway with two VRFs | Cisco IOSv 15.9 (CML-Free: IOL) | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Ubuntu Server: free. Install the tools once while HOST1 has Internet access (for example through its first NIC, `eth0`, connected to a GNS3 NAT cloud): `sudo apt install -y iproute2 iputils-ping traceroute tcpdump`. Docker (`sudo apt install -y docker.io`) is optional and used only in Task 3, step 6.
- Cisco IOSv 15.9: licensed Cisco image, included with CML; CML-Free substitutes IOL. **2 nodes** fit CML-Free.
- Parts B, C and D do not use R1. If no emulator is available, run them on any Ubuntu VM in VMware Workstation, VirtualBox or Hyper-V and skip Task 2 and the R1 checks of Task 3.
- All commands run as root on HOST1 (`sudo -i`). Interface names: the scripts assume `eth1` and `eth2` for the NICs cabled to R1; if your image uses `ens4`/`ens5`, run `UPLINK_A=ens4 UPLINK_B=ens5 ./part-a-virtual-switch.sh`.

## 4. Topology

Physical lab (the only real cables):

```mermaid
flowchart LR
    subgraph HOST1["HOST1 (Ubuntu VM = server virtualization guest)"]
        A1["wl-a1<br/>192.168.50.10"] --- BRA["br-a<br/>vSwitch"]
        A2["wl-a2<br/>192.168.50.11"] --- BRA
        B1["wl-b1<br/>192.168.50.10"] --- BRB["br-b<br/>vSwitch"]
    end
    BRA -- "eth1 — Gi0/0<br/>VRF TENANT-A 192.168.50.1/24" --- R1["R1<br/>Lo10 10.10.10.1 (A)<br/>Lo20 10.20.20.1 (B)"]
    BRB -- "eth2 — Gi0/1<br/>VRF TENANT-B 192.168.50.1/24" --- R1
```

Logical sandboxes inside HOST1 (every box is a network namespace, every line a veth pair):

```mermaid
flowchart TB
    subgraph B["Part B — three-tier"]
        TH1["tt-h1 10.1.10.10"] --- ACC1["acc1 (bridge)"] --- D1["dist1 .1"] -- "10.255.1.0/30" --- C1["core1"]
        C1 -- "10.255.2.0/30" --- D2["dist2 .1"] --- ACC2["acc2 (bridge)"] --- TH2["tt-h2 10.2.20.10"]
    end
    subgraph C["Part C — spine-leaf (10.255.SL.0/30 = spine S to leaf L)"]
        S1["spine1"] --- L1["leaf1"]
        S1 --- L2["leaf2"]
        S1 --- L3["leaf3"]
        S2["spine2"] --- L1
        S2 --- L2
        S2 --- L3
        L1 --- H1["sl-h1 10.100.1.10"]
        L2 --- H2["sl-h2 10.100.2.10"]
        L3 --- H3["sl-h3 10.100.3.10"]
    end
    subgraph D["Part D — WAN and cloud (one-way delays)"]
        BR1["br1 LAN 10.1.0.1"] -- "WAN 10.255.101.0/30<br/>10 ms" --- HQ["hq (hub)"]
        BR2["br2 LAN 10.2.0.1"] -- "WAN 10.255.102.0/30<br/>10 ms" --- HQ
        HQ --- SRV["hq-srv 10.0.100.10<br/>on-premises"]
        HQ -- "203.0.113.0/30<br/>5 ms" --- INET["inet"]
        BR1 -. "203.0.113.4/30 5 ms<br/>(breakout, Task 6)" .- INET
        INET -- "203.0.113.8/30<br/>5 ms" --- CLOUD["cloud VPC<br/>172.16.10.10"]
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0 (VRF TENANT-A) | 192.168.50.1/24 | — | Tenant A gateway |
| R1 | Gi0/1 (VRF TENANT-B) | 192.168.50.1/24 | — | Tenant B gateway (overlaps on purpose) |
| R1 | Lo10 (VRF TENANT-A) / Lo20 (VRF TENANT-B) | 10.10.10.1/32 / 10.20.20.1/32 | — | Tenant services |
| wl-a1 / wl-a2 | eth0 | 192.168.50.10/24 / .11/24 | 192.168.50.1 | Tenant A workloads |
| wl-b1 | eth0 | 192.168.50.10/24 | 192.168.50.1 | Tenant B workload |
| core1 | to-dist1 / to-dist2 | 10.255.1.1/30 / 10.255.2.1/30 | — | Part B core |
| dist1 / dist2 | to-core; to-acc1 / to-acc2 | 10.255.1.2/30, 10.1.10.1/24 / 10.255.2.2/30, 10.2.20.1/24 | core1 | Part B distribution (users' gateway) |
| tt-h1 / tt-h2 | eth0 | 10.1.10.10/24 / 10.2.20.10/24 | .1 | Part B hosts |
| spineS | to-leafL | 10.255.SL.1/30 | — | Part C, S = 1–2, L = 1–3 |
| leafL | to-spineS; to-host | 10.255.SL.2/30; 10.100.L.1/24 | ECMP to both spines | Part C leaves |
| sl-hL | eth0 | 10.100.L.10/24 | 10.100.L.1 | Part C hosts |
| hq | to-br1 / to-br2 / to-inet / to-srv | 10.255.101.1/30 / 10.255.102.1/30 / 203.0.113.2/30 / 10.0.100.1/24 | 203.0.113.1 | Part D hub |
| br1 / br2 | to-hq; lan0 | 10.255.101.2/30, 10.1.0.1/24 / 10.255.102.2/30, 10.2.0.1/24 | hq | Part D spokes |
| br1 | to-inet | 203.0.113.6/30 | — | Branch 1 broadband (used in Task 6) |
| inet | to-hq / to-br1 / to-cloud | 203.0.113.1/30 / .5/30 / .9/30 | — | "Internet" |
| cloud | to-inet; vpc0 | 203.0.113.10/30; 172.16.10.10/24 | 203.0.113.9 | Cloud VPC gateway and workload |
| hq-srv | eth0 | 10.0.100.10/24 | 10.0.100.1 | On-premises server |

## 6. VLAN Table

Not applicable — there are no 802.1Q VLANs in this lab. Tenants are separated at Layer 2 by two
different virtual switches (`br-a`, `br-b`) and at Layer 3 by two VRFs on R1. VLAN trunks to a
virtualization host follow in Lab 01-07.

## 7. Configuration Files

| Item | File |
|---|---|
| R1 (IOSv) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| Shared helper functions | [scripts/lib.sh](scripts/lib.sh) |
| Part A — vSwitches, workloads, tenant uplinks | [scripts/part-a-virtual-switch.sh](scripts/part-a-virtual-switch.sh) |
| Part B — three-tier | [scripts/part-b-three-tier.sh](scripts/part-b-three-tier.sh) |
| Part C — spine-leaf with ECMP | [scripts/part-c-spine-leaf.sh](scripts/part-c-spine-leaf.sh) |
| Part D — WAN, on-premises and cloud | [scripts/part-d-wan-cloud.sh](scripts/part-d-wan-cloud.sh) |
| Remove everything | [scripts/cleanup.sh](scripts/cleanup.sh) |

Copy the `scripts/` folder to HOST1 (for example with `scp -r`), then `chmod +x *.sh`. Read each
script before running it: every line is one of the commands this lab teaches. Machine-readable
topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Identify the virtualization layer.** On HOST1:

```text
root@HOST1:~# systemd-detect-virt                   # kvm / qemu / vmware / microsoft / oracle / none
root@HOST1:~# lscpu | grep -i -E 'hypervisor|virtualization'
root@HOST1:~# cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name
root@HOST1:~# nproc; free -h; ip -br link
root@HOST1:~# uname -r
```

Write down: the hypervisor vendor, whether it is Type 1 (bare-metal: ESXi, Hyper-V, KVM) or Type 2
(hosted: VMware Workstation, VirtualBox), how many vCPUs and how much RAM the hypervisor gave this
guest, and the guest kernel version. HOST1 is a **virtual machine**: it has its own kernel and
virtual NICs that the hypervisor connects to a virtual switch.

**Task 2 — Two tenants with the same subnet on R1 (VRF).** Configure R1 from the final config. The
key lines:

```text
R1(config)# vrf definition TENANT-A
R1(config-vrf)#  rd 65001:10
R1(config-vrf)#  address-family ipv4
R1(config-vrf-af)#  exit-address-family
R1(config)# interface GigabitEthernet0/0
R1(config-if)#  vrf forwarding TENANT-A
R1(config-if)#  ip address 192.168.50.1 255.255.255.0
R1(config-if)#  no shutdown
... same for TENANT-B on Gi0/1, and Lo10 / Lo20
R1# show vrf
R1# show ip route vrf TENANT-A
R1# show ip route vrf TENANT-B
R1# show ip route                    # the global table is empty: no interface is in it
```

`vrf forwarding` removes any IP address already on the interface, so always configure it **before**
`ip address`. IOS accepts 192.168.50.1/24 twice only because the two interfaces are in different VRFs.

**Task 3 — Virtual switches and workloads (Part A).**

1. Run `./part-a-virtual-switch.sh`.
2. Inspect the virtual switch: `bridge link show` (eth1 and two veth ports in `br-a`, eth2 and one in `br-b`), `ip netns list`.
3. Look inside a workload: `ip -n wl-a1 -br address` shows only `lo` and `eth0` — a namespace has its own interfaces, addresses, ARP and routing table. Compare `ip netns exec wl-a1 uname -r` with `uname -r`: the **same kernel**. A namespace (and a container, which combines several namespaces with cgroups and an image) shares the host kernel; a VM brings its own.
4. East-west inside the host: `ip netns exec wl-a1 ping -c 3 192.168.50.11`, then `bridge fdb show br br-a | grep -v permanent` — the bridge learned both workload MACs; this traffic never left HOST1 (R1's ARP table has no entry for .11 until wl-a2 talks to it).
5. Tenant separation:

   ```text
   root@HOST1:~# ip netns exec wl-a1 ping -c 2 10.10.10.1     # success: TENANT-A service
   root@HOST1:~# ip netns exec wl-a1 ping -c 2 10.20.20.1     # fails: not in TENANT-A's table
   root@HOST1:~# ip netns exec wl-b1 ping -c 2 10.20.20.1     # success: TENANT-B service
   R1# show ip arp vrf TENANT-A
   R1# show ip arp vrf TENANT-B                                # 192.168.50.10 twice, two different MACs
   R1# ping vrf TENANT-B 192.168.50.10
   ```

6. Optional, with Docker installed: `docker run --rm alpine ip -br address` and `ip -br link show type veth` on the host — Docker plugs each container into the `docker0` bridge with a veth pair, exactly what the script did by hand. `docker run --rm alpine uname -r` prints the host kernel again.

**Task 4 — Three-tier campus (Part B).** Run `./part-b-three-tier.sh`, then:

```text
root@HOST1:~# ip netns exec tt-h1 traceroute -n 10.2.20.10
root@HOST1:~# ip -n core1 route
root@HOST1:~# ip -n dist1 route
root@HOST1:~# ip netns exec acc1 bridge fdb show br br0 | grep -v permanent
```

Fill in the tier sheet: for access, distribution and core write which namespace plays it, which
function it performs here (switching / users' gateway and summarised route towards the core /
transport between blocks) and what a real campus adds at that tier (PoE and port security; FHRP,
ACLs and inter-VLAN routing; high-speed redundant links). Then answer with numbers: how many links
does adding a third distribution block need **with** the core (1 per block = 1 more link) and
**without** a core, if every block must reach every other directly (full mesh: n(n-1)/2 = 3 links for 3 blocks, 6 for 4)?

**Task 5 — Spine-leaf fabric and ECMP (Part C).** Run `./part-c-spine-leaf.sh`, then:

1. Equal paths: `ip -n leaf1 route show 10.100.0.0/16` shows **two next hops**, one per spine.
2. Same hop count everywhere: `ip netns exec sl-h1 traceroute -n 10.100.2.10` and `... 10.100.3.10` — both are leaf → spine → leaf → host (4 lines), whichever leaf you pick.
3. Per-flow load sharing: run the query below and record which spine each flow uses.

   ```text
   root@HOST1:~# for p in $(seq 40000 40007); do
   >   ip -n leaf1 route get 10.100.3.10 ipproto tcp sport $p dport 80 | head -1
   > done
   ```

   Different source ports hash to different next hops; packets of **one** flow always take the same spine, so they are never reordered.
4. `ip netns exec sl-h1 traceroute -n -q 3 10.100.3.10` — each UDP probe uses a new destination port, so hop 2 often shows **both** spines on the same line.
5. Spine link failure: `ip -n spine1 link set to-leaf1 down`. `ip -n leaf1 route show 10.100.0.0/16` now marks the spine1 next hop `dead linkdown`; leaf1's own traffic uses spine2. Now test the other direction several times: `ip netns exec sl-h3 ping -c 4 10.100.1.10` and the loop of step 3 run on **leaf3** — flows that leaf3 hashes to spine1 fail, because spine1 lost its route to 10.100.1.0/24 and leaf3's static routes cannot know. Write down why real fabrics run a routing protocol (BGP or OSPF) between leaves and spines. Restore with `ip -n spine1 link set to-leaf1 up`.
6. Oversubscription: a real leaf has 48 x 25 Gb/s server ports and 4 x 100 Gb/s uplinks. Compute the ratio (1200 : 400 = 3 : 1) and the number of uplinks needed for 1.5 : 1.

**Task 6 — WAN, on-premises and cloud (Part D).** Run `./part-d-wan-cloud.sh`. First **predict** the RTT
of each test from the delays in the diagram (each direction of each link adds its one-way delay;
processing time is negligible), then measure:

```text
root@HOST1:~# ip netns exec br1 ping -c 5 -I 10.1.0.1 10.0.100.10    # branch -> on-prem server
root@HOST1:~# ip netns exec br1 ping -c 5 -I 10.1.0.1 10.2.0.1       # spoke -> spoke
root@HOST1:~# ip netns exec br1 traceroute -n -s 10.1.0.1 10.2.0.1   # hairpins through the hub
root@HOST1:~# ip netns exec br1 ping -c 5 -I 10.1.0.1 172.16.10.10   # branch -> cloud, backhauled via HQ
root@HOST1:~# ip netns exec hq-srv ping -c 5 172.16.10.10            # on-prem server -> cloud
root@HOST1:~# ip -n hq qdisc show; ip -n br1 qdisc show              # the netem delays
```

Then give branch 1 **local Internet breakout** for the cloud and measure again:

```text
root@HOST1:~# ip -n br1 route add 172.16.10.0/24 via 203.0.113.5
root@HOST1:~# ip -n inet route add 10.1.0.0/24 via 203.0.113.6
root@HOST1:~# ip netns exec br1 ping -c 5 -I 10.1.0.1 172.16.10.10
root@HOST1:~# ip netns exec br1 traceroute -n -s 10.1.0.1 172.16.10.10
```

Complete the comparison sheet:

| Test | Predicted RTT | Measured RTT | Path (from traceroute) |
|---|---|---|---|
| br1 → on-prem server | 20 ms | | |
| br1 → br2 (spoke to spoke) | 40 ms | | |
| br1 → cloud, backhauled | 40 ms | | |
| br1 → cloud, local breakout | 20 ms | | |
| hq-srv → cloud | 20 ms | | |

| Question (on-premises vs cloud) | Your answer |
|---|---|
| Who buys, powers and patches the hardware of hq-srv? Of the cloud VM (IaaS)? | |
| Which costs are CapEx and which OpEx in each case? | |
| Which path does branch 1 depend on to reach each one, and what fails if the HQ WAN hub fails? | |
| What does the breakout save, and what does it cost in security (the branch now needs its own firewall)? | |

## 9. Verification

| Check | What it proves | Acceptance criterion |
|---|---|---|
| Task 1 sheet | Server virtualization | Hypervisor named, Type 1/2 stated, vCPU/RAM recorded |
| `ip netns exec wl-a1 uname -r` vs `uname -r` | Namespaces/containers share the kernel | Identical output |
| `bridge link show`, `bridge fdb show br br-a` | Linux bridge = virtual switch | eth1 + 2 veth ports in br-a; wl-a1 and wl-a2 MACs learned |
| `R1# show vrf` | VRFs exist and own interfaces | TENANT-A: Gi0/0, Lo10; TENANT-B: Gi0/1, Lo20 |
| `R1# show ip route vrf TENANT-A` / `TENANT-B` | Separate routing tables | Each has its own 192.168.50.0/24 and only its own loopback |
| wl-a1 → 10.20.20.1, wl-b1 → 10.20.20.1 | VRF isolation | First fails, second succeeds |
| `R1# show ip arp vrf TENANT-A` / `TENANT-B` | Overlapping addresses | 192.168.50.10 in both, different MACs |
| `traceroute` tt-h1 → tt-h2 | Three-tier path | 10.1.10.1 (dist1) → 10.255.1.1 (core1) → 10.255.2.2 (dist2) → 10.2.20.10 |
| `ip -n leaf1 route show 10.100.0.0/16` | ECMP | Two `nexthop via` lines (10.255.11.1, 10.255.21.1) |
| traceroutes sl-h1 → sl-h2 and → sl-h3 | Predictable spine-leaf path | Both have exactly 4 hops |
| `ip route get` loop | Per-flow hashing | Both spines appear across the 8 flows |
| After `ip -n spine1 link set to-leaf1 down` | Static ECMP limits | leaf1 shows `dead linkdown`; some leaf3→leaf1 flows fail; explanation written |
| Task 6 table | WAN and cloud paths | Measured RTTs within a few ms of the predictions; spoke-to-spoke traceroute shows 10.255.101.1 then 10.255.102.2 |
| Breakout traceroute | Local Internet breakout | First hop 203.0.113.5, no 10.255.101.1 |
| Comparison sheet | On-premises vs cloud | Ownership, cost model, dependency and security answer per row |

## 10. Expected Output

Representative output:

```text
R1# show vrf
  Name                             Default RD            Protocols   Interfaces
  TENANT-A                         65001:10              ipv4        Lo10
                                                                     Gi0/0
  TENANT-B                         65001:20              ipv4        Lo20
                                                                     Gi0/1
```

```text
R1# show ip route vrf TENANT-B

Routing Table: TENANT-B
Codes: L - local, C - connected, S - static, R - RIP, M - mobile, B - BGP
...
Gateway of last resort is not set

      10.0.0.0/32 is subnetted, 1 subnets
C        10.20.20.1 is directly connected, Loopback20
      192.168.50.0/24 is variably subnetted, 2 subnets, 2 masks
C        192.168.50.0/24 is directly connected, GigabitEthernet0/1
L        192.168.50.1/32 is directly connected, GigabitEthernet0/1
```

```text
root@HOST1:~# ip netns exec wl-a1 ping -c 2 10.20.20.1
PING 10.20.20.1 (10.20.20.1) 56(84) bytes of data.
From 192.168.50.1 icmp_seq=1 Destination Net Unreachable
From 192.168.50.1 icmp_seq=2 Destination Net Unreachable
--- 10.20.20.1 ping statistics ---
2 packets transmitted, 0 received, +2 errors, 100% packet loss
```

(IOS may also simply not answer; either way TENANT-A has no route to 10.20.20.1.)

```text
root@HOST1:~# ip -n leaf1 route show 10.100.0.0/16
10.100.0.0/16
        nexthop via 10.255.11.1 dev to-spine1 weight 1
        nexthop via 10.255.21.1 dev to-spine2 weight 1

root@HOST1:~# for p in $(seq 40000 40003); do ip -n leaf1 route get 10.100.3.10 ipproto tcp sport $p dport 80 | head -1; done
10.100.3.10 via 10.255.21.1 dev to-spine2 src 10.255.21.2 uid 0
10.100.3.10 via 10.255.11.1 dev to-spine1 src 10.255.11.2 uid 0
10.100.3.10 via 10.255.11.1 dev to-spine1 src 10.255.11.2 uid 0
10.100.3.10 via 10.255.21.1 dev to-spine2 src 10.255.21.2 uid 0
```

```text
root@HOST1:~# ip netns exec sl-h1 traceroute -n -q 3 10.100.3.10
traceroute to 10.100.3.10 (10.100.3.10), 30 hops max, 60 byte packets
 1  10.100.1.1  0.061 ms  0.018 ms  0.015 ms
 2  10.255.21.1  0.044 ms 10.255.11.1  0.031 ms  0.027 ms
 3  10.255.23.2  0.052 ms 10.255.13.2  0.040 ms  0.038 ms
 4  10.100.3.10  0.060 ms  0.047 ms  0.045 ms
```

```text
root@HOST1:~# ip -n leaf1 route show 10.100.0.0/16        # after spine1 to-leaf1 down
10.100.0.0/16
        nexthop via 10.255.11.1 dev to-spine1 weight 1 dead linkdown
        nexthop via 10.255.21.1 dev to-spine2 weight 1
```

```text
root@HOST1:~# ip netns exec br1 traceroute -n -s 10.1.0.1 10.2.0.1
traceroute to 10.2.0.1 (10.2.0.1), 30 hops max, 60 byte packets
 1  10.255.101.1  20.412 ms  20.377 ms  20.351 ms
 2  10.2.0.1  40.733 ms  40.701 ms  40.690 ms

root@HOST1:~# ip netns exec br1 ping -c 3 -I 10.1.0.1 172.16.10.10      # backhauled
64 bytes from 172.16.10.10: icmp_seq=1 ttl=62 time=40.6 ms
64 bytes from 172.16.10.10: icmp_seq=2 ttl=62 time=40.4 ms
64 bytes from 172.16.10.10: icmp_seq=3 ttl=62 time=40.5 ms
```

## 11. Troubleshooting Scenarios

**Fault A — Workload cannot reach its gateway but reaches its neighbour**

- *Break it:* `ip link set eth1 nomaster`.
- *Symptoms:* `ip netns exec wl-a1 ping 192.168.50.11` works, `ping 192.168.50.1` fails; R1 `show ip arp vrf TENANT-A` ages out the workloads.
- *Diagnose:* `bridge link show` — eth1 is no longer a port of br-a. The virtual switch has lost its physical uplink (in a hypervisor: a vSwitch without an uplink NIC, or a VM on an "internal only" network).
- *Fix:* `ip link set eth1 master br-a up`.

**Fault B — Tenant B lands in the wrong routing table**

- *Break it:* on R1 `interface GigabitEthernet0/1` → `no vrf forwarding TENANT-B` (IOS removes the address), then `ip address 192.168.50.1 255.255.255.0` again.
- *Symptoms:* wl-b1 reaches 192.168.50.1 but no longer 10.20.20.1. `show ip route` (global) now contains 192.168.50.0/24.
- *Diagnose:* `show vrf` — Gi0/1 missing from TENANT-B; `show ip interface brief` still shows the address, so the fault is invisible without the VRF view.
- *Fix:* `vrf forwarding TENANT-B` **then** `ip address 192.168.50.1 255.255.255.0`.

**Fault C — One spine idle, the other carries everything**

- *Break it:* `ip -n leaf3 route replace 10.100.0.0/16 via 10.255.13.1`.
- *Symptoms:* every flow from leaf3 uses spine1 (the `ip route get` loop run on leaf3 always answers `via 10.255.13.1`); the fabric still works, but at half capacity and with no redundancy from leaf3.
- *Diagnose:* `ip -n leaf3 route show 10.100.0.0/16` has a single `via` instead of two `nexthop` lines.
- *Fix:* `ip -n leaf3 route replace 10.100.0.0/16 nexthop via 10.255.13.1 nexthop via 10.255.23.1`.

**Fault D — Branch users complain that everything is slow**

- *Break it:* `ip -n br1 qdisc replace dev to-hq root netem delay 150ms 30ms`.
- *Symptoms:* br1 → on-prem RTT jumps from about 20 ms to 160 ms or more, with jitter; the cloud test after breakout is unaffected.
- *Diagnose:* compare the measured RTT with the prediction, then `ip -n br1 qdisc show` — a WAN circuit, not the server, adds the delay. In real networks the same comparison (per-hop RTT from traceroute) points at the congested or long-haul link.
- *Fix:* `ip -n br1 qdisc replace dev to-hq root netem delay 10ms`.

## 12. Final Solution

HOST1 is a KVM (or other hypervisor) guest that itself hosts workloads in network namespaces on two
Linux bridges; the bridges uplink to R1, whose VRFs TENANT-A and TENANT-B keep two identical
192.168.50.0/24 networks apart. The namespace sandboxes show a three-tier path
(access → distribution → core → distribution → access), a spine-leaf fabric where every leaf-to-leaf
path is four hops and flows are hashed over two spines, and a hub-and-spoke WAN where spoke-to-spoke
and backhauled cloud traffic pay the WAN delay twice while local breakout halves the cloud RTT.
Files: [R1](configs/final/R1.cfg) · [scripts](scripts/part-a-virtual-switch.sh).

## 13. Lessons Learned

- A VM virtualizes hardware and runs its own kernel; a container (built from namespaces and cgroups) virtualizes the OS and shares the host kernel. Both reach the network through a virtual switch.
- A VRF is a separate routing table (and ARP table) inside one router; interfaces belong to exactly one VRF, so overlapping customer subnets can coexist.
- Three-tier adds a core so that distribution blocks are added with one or two links each instead of a full mesh.
- In spine-leaf every leaf is one spine away from every other leaf, so latency is predictable and capacity grows by adding spines; ECMP hashes **flows**, not packets.
- Static ECMP cannot see a failure beyond its own link; fabrics need a routing protocol.
- Hub-and-spoke WANs are simple and centrally secured but make spoke-to-spoke and backhauled cloud traffic cross the WAN twice; direct Internet access improves cloud latency at the cost of a security edge per site.

### References

- `ip-netns(8)`, `ip-route(8)`, `bridge(8)` and `tc-netem(8)` manual pages: <https://man7.org/linux/man-pages/man8/ip-netns.8.html>
- Linux kernel documentation — IP sysctl (`fib_multipath_hash_policy`, `ignore_routes_with_linkdown`): <https://docs.kernel.org/networking/ip-sysctl.html>
- Cisco — IP Routing: VRF-lite / Multi-VRF configuration (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/mp_l3_vpns/configuration/15-mt/mp-l3-vpns-15-mt-book.html>
- NIST SP 800-145 — The NIST Definition of Cloud Computing: <https://csrc.nist.gov/pubs/sp/800/145/final>

## 14. Cleanup and Reset

1. **Keep your sheets** (Task 1, tier sheet, comparison sheet): Lab 01-07 reuses the virtualization notes and Lab 01-08 the architecture ones.
2. **Remove the sandbox:** `./cleanup.sh` on HOST1 deletes every namespace (and with it every veth pair and netem queue) and both bridges; eth1/eth2 return to normal NICs. `ip netns list` must print nothing.
3. **Docker (optional step):** `docker container prune -f` and `docker image rm alpine` if you pulled it.
4. **R1:** `write erase` and `reload` without saving, or remove the VRFs with `no vrf definition TENANT-A` and `no vrf definition TENANT-B` (this also strips the addresses from their interfaces).
5. **Emulator project:** GNS3 — delete the project or rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab. A standalone Ubuntu VM: revert to the snapshot you took before Task 3.
