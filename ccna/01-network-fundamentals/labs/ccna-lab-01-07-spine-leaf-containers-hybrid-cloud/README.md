# Lab 01-07 — Spine-Leaf Pod with Containerized Workloads, a SOHO Teleworker and a Cloud VPC

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-07-spine-leaf-containers-hybrid-cloud` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | GNS3, EVE-NG, CML (12 nodes: above CML-Free) |
| Requirements | 6 x Cisco IOSv 15.9 + 2 x IOSvL2 15.2 (CML licence or own images); Ubuntu node with Docker and the `nginx:alpine` image; two Linux nodes with python3/curl; VPCS — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.1.g, 1.12, 1.2.c, 1.2.e, 1.2.f |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, scripts by ShellCheck; not executed on an emulator |

## 1. Objective

- Verify a **spine-leaf** fabric: every leaf connects to every spine, every leaf-to-leaf path has the same length, OSPF installs **equal-cost paths** through both spines, and losing a spine halves capacity without losing reachability. Calculate leaf **oversubscription**.
- Run **containers** on a virtualization host trunked to a leaf: containers placed directly on VLANs (macvlan) and a container behind the host's NAT bridge. Prove that containers share the host kernel and that the leaf sees each container as an endpoint.
- Compare **servers** on bare metal, in containers and in a cloud VM: where each runs, how it is reached, who operates it.
- Build a **SOHO** teleworker site whose router provides DHCP, PAT and a split-tunnel VPN, and prove which traffic uses the tunnel.
- Connect the on-premises pod to a **cloud VPC** (hybrid cloud): VPN tunnel, VPC route table, cloud NAT gateway, non-overlapping addressing; decide which workload belongs where.

## 2. Scenario

The firm's application team has containerised its web front end and wants a small data-center pod
on site, built like the large fabrics it read about: two spines, leaves for servers, and a border
leaf for everything outside. Some workloads may later move to a public cloud, so a VPC has already
been created and linked to the pod by a VPN. The managing partner works from home and needs the
internal applications through a VPN, but her video calls should go straight to the Internet. Your
job: build it, prove every claim the architects made, and produce the placement and addressing
sheets that the cloud migration will start from.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| SPINE1, SPINE2 | Spines | Cisco IOSv 15.9 | 2 |
| LEAF1, LEAF2 | Leaves (Layer 3 switches) | Cisco IOSvL2 15.2 | 2 |
| BL1 | Border leaf: Internet PAT, cloud VPN, teleworker VPN | Cisco IOSv 15.9 | 1 |
| ISP | Internet; Lo0 192.0.2.1 stands for a SaaS service | Cisco IOSv 15.9 | 1 |
| CLOUD-GW | Cloud VPC router (VPN gateway, route table, NAT gateway) | Cisco IOSv 15.9 | 1 |
| SOHO-R1 | Teleworker router | Cisco IOSv 15.9 | 1 |
| HV1 | Virtualization host with Docker | Ubuntu Server 22.04/24.04, 2 vCPU, 2 GB | 1 |
| SRV2 | Bare-metal server on LEAF2 | Linux with python3 and curl | 1 |
| CLOUD-VM | IaaS instance in the VPC | Linux with python3 and curl | 1 |
| SOHO-PC | Teleworker laptop | VPCS | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (6) and IOSvL2 15.2 (2): licensed images, included with CML; CML-Free substitutes IOL/IOL-L2 but cannot run 12 nodes.
- HV1: Ubuntu Server (free) with `docker.io` and the `nginx:alpine` image **before** the lab (the lab network does not reach Docker Hub): `docker pull nginx:alpine` while the VM has Internet access, or `docker save`/`docker load` an archive.
- SRV2 and CLOUD-VM: any Linux with `python3` and `curl`.
- Packet Tracer cannot run the Docker host; use GNS3, EVE-NG or CML. About 8 GB RAM in total.
- The scripts assume the Linux NIC is `eth0` (`eth1` on HV1). Override with `IFACE=ens3 ./SRV2.sh` or `TRUNK=ens4 ./HV1.sh`.

## 4. Topology

```mermaid
flowchart TB
    subgraph POD["On-premises pod (OSPF area 0)"]
        S1["SPINE1<br/>Lo 10.20.0.1"]
        S2["SPINE2<br/>Lo 10.20.0.2"]
        L1["LEAF1<br/>VLAN 99/110/120"]
        L2["LEAF2<br/>VLAN 130"]
        BL1["BL1 border leaf<br/>PAT, VPNs"]
        S1 -- "Gi0/0 — Gi0/0<br/>10.255.11.0/30" --- L1
        S1 -- "Gi0/1 — Gi0/0<br/>10.255.12.0/30" --- L2
        S1 -- "Gi0/2 — Gi0/0<br/>10.255.13.0/30" --- BL1
        S2 -- "Gi0/0 — Gi0/1<br/>10.255.21.0/30" --- L1
        S2 -- "Gi0/1 — Gi0/1<br/>10.255.22.0/30" --- L2
        S2 -- "Gi0/2 — Gi0/1<br/>10.255.23.0/30" --- BL1
        L1 -- "Gi0/2 — eth1<br/>trunk 99,110,120" --- HV1["HV1 (Docker)<br/>host 10.20.99.10<br/>web1 .110.11, web2 .110.12<br/>app1 .120.11, nat-web :8080"]
        L2 -- "Gi0/2 — eth0<br/>VLAN 130" --- SRV2["SRV2<br/>10.20.130.10"]
    end
    BL1 -- "Gi0/2 .2 — Gi0/0 .1<br/>203.0.113.0/30" --- ISP["ISP<br/>SaaS 192.0.2.1"]
    ISP -- "Gi0/1 .9 — Gi0/0 .10<br/>203.0.113.8/30" --- CGW["CLOUD-GW<br/>VPC router"]
    CGW -- "Gi0/1 .1 — eth0<br/>172.16.10.0/24" --- CVM["CLOUD-VM<br/>172.16.10.10"]
    ISP -- "Gi0/2 .5 — Gi0/1 .6<br/>203.0.113.4/30" --- SOHO["SOHO-R1<br/>DHCP, PAT"]
    SOHO -- "Gi0/0 — eth0<br/>192.168.1.0/24" --- SPC["SOHO-PC"]
    BL1 -. "Tunnel1 10.255.250.0/30" .- CGW
    BL1 -. "Tunnel2 10.255.251.0/30" .- SOHO
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SPINE*n* | Lo0 | 10.20.0.*n*/32 | Router ID |
| SPINE*n* | Gi0/0 / Gi0/1 / Gi0/2 | 10.255.*n*1.1 / 10.255.*n*2.1 / 10.255.*n*3.1 (/30) | To LEAF1 / LEAF2 / BL1 |
| LEAF1 | Lo0; Gi0/0; Gi0/1 | 10.20.0.11/32; 10.255.11.2/30; 10.255.21.2/30 | Fabric |
| LEAF1 | Vlan99 / Vlan110 / Vlan120 | 10.20.99.1 / 10.20.110.1 / 10.20.120.1 (/24) | Host mgmt / WEB / APP gateways |
| LEAF2 | Lo0; Gi0/0; Gi0/1; Vlan130 | 10.20.0.12/32; 10.255.12.2/30; 10.255.22.2/30; 10.20.130.1/24 | Fabric, DB gateway |
| BL1 | Lo0; Gi0/0; Gi0/1 | 10.20.0.13/32; 10.255.13.2/30; 10.255.23.2/30 | Fabric (NAT inside) |
| BL1 | Gi0/2 | 203.0.113.2/30 | Internet (NAT outside) |
| BL1 | Tunnel1 / Tunnel2 | 10.255.250.1/30 / 10.255.251.1/30 | To CLOUD-GW / to SOHO-R1 |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 / Lo0 | 203.0.113.1 / .9 / .5 (/30) / 192.0.2.1/32 | Provider |
| CLOUD-GW | Gi0/0 / Gi0/1 / Tunnel1 | 203.0.113.10/30 / 172.16.10.1/24 / 10.255.250.2/30 | VPC edge |
| SOHO-R1 | Gi0/0 / Gi0/1 / Tunnel2 | 192.168.1.1/24 / 203.0.113.6/30 / 10.255.251.2/30 | Teleworker |
| HV1 | eth1.99 | 10.20.99.10/24, gw .1 | Host management |
| web1 / web2 / app1 | macvlan on eth1.110 / eth1.110 / eth1.120 | 10.20.110.11 / .12 / 10.20.120.11 | Containers on VLANs |
| nat-web | docker0 | 172.17.0.x (host port 8080) | Container behind host NAT |
| SRV2 | eth0 | 10.20.130.10/24, gw .1 | Bare-metal server |
| CLOUD-VM | eth0 | 172.16.10.10/24, gw .1 | IaaS VM |
| SOHO-PC | eth0 | DHCP 192.168.1.10+ | Laptop |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Where |
|---|---|---|---|---|
| 99 | HV-MGMT | 10.20.99.0/24 | LEAF1 Vlan99 | HV1 host address (eth1.99) |
| 110 | WEB | 10.20.110.0/24 | LEAF1 Vlan110 | Containers web1, web2 |
| 120 | APP | 10.20.120.0/24 | LEAF1 Vlan120 | Container app1 |
| 130 | DB | 10.20.130.0/24 | LEAF2 Vlan130 | SRV2 |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on the HV1 trunk |

VLANs are local to their leaf: the fabric between leaves and spines is routed, so VLAN 110 exists only on LEAF1.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| SPINE1 / SPINE2 | [SPINE1.cfg](configs/final/SPINE1.cfg) / [SPINE2.cfg](configs/final/SPINE2.cfg) |
| LEAF1 / LEAF2 | [LEAF1.cfg](configs/final/LEAF1.cfg) / [LEAF2.cfg](configs/final/LEAF2.cfg) |
| BL1 | [configs/final/BL1.cfg](configs/final/BL1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| CLOUD-GW | [configs/final/CLOUD-GW.cfg](configs/final/CLOUD-GW.cfg) |
| SOHO-R1 | [configs/final/SOHO-R1.cfg](configs/final/SOHO-R1.cfg) |
| HV1 / SRV2 / CLOUD-VM | [scripts/HV1.sh](scripts/HV1.sh) / [scripts/SRV2.sh](scripts/SRV2.sh) / [scripts/CLOUD-VM.sh](scripts/CLOUD-VM.sh) |

OSPF is used only to build the fabric's routing tables (it is taught in Module 10); every task here
reads its results. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build.** Load the eight Cisco configs. Run `SRV2.sh` on SRV2, `CLOUD-VM.sh` on CLOUD-VM and
`HV1.sh` on HV1 (as root). On SOHO-PC: `ip dhcp`. Wait one minute for OSPF to converge
(`show ip ospf neighbor` on each spine lists three FULL neighbours).

**Task 2 — Spine-leaf fabric and ECMP.**

1. Physical rule: `show cdp neighbors` on SPINE1 and SPINE2 lists LEAF1, LEAF2 and BL1 only; on LEAF1 it lists SPINE1 and SPINE2 only. No spine-to-spine and no leaf-to-leaf links.
2. Equal paths: on LEAF1

   ```text
   LEAF1# show ip route 10.20.130.0           # two descriptor blocks, via 10.255.11.1 and 10.255.21.1, metric 3
   LEAF1# show ip cef 10.20.130.0/24          # CEF holds both next hops
   LEAF1# show ip route ospf                   # also the O*E2 default and the cloud/teleworker routes, each with two next hops
   ```

3. Equal length: from SRV2 `traceroute -n 10.20.110.11` and from HV1 `traceroute -n 10.20.130.10` — leaf, spine, leaf, host every time.
4. Spine failure: on SPINE1 `interface range GigabitEthernet0/0 - 2` → `shutdown`. After OSPF reconverges (`show ip ospf neighbor` on LEAF1 shows only SPINE2), `show ip route 10.20.130.0` lists one next hop and SRV2 still reaches web1. Restore with `no shutdown` and confirm both paths return. Unlike the static ECMP of Lab 01-05, the routing protocol removes the failed spine everywhere.
5. Oversubscription worksheet for the production leaves:

   | Leaf model (example) | Server ports | Uplinks | Downlink capacity | Uplink capacity | Ratio |
   |---|---|---|---|---|---|
   | A | 48 x 10 Gb/s | 4 x 40 Gb/s | | | |
   | B | 48 x 25 Gb/s | 6 x 100 Gb/s | | | |
   | C | 48 x 25 Gb/s | 2 x 100 Gb/s | | | |

   Mark which leaves meet a 3 : 1 target, how many uplinks C needs to reach it, and how many spines that implies (one uplink per spine). Then state the maximum number of leaves if each spine has 32 ports.

**Task 3 — Virtualization host and containers.** On HV1:

```text
root@HV1:~# systemd-detect-virt                              # HV1 itself is a VM (server virtualization)
root@HV1:~# uname -r; grep PRETTY_NAME /etc/os-release
root@HV1:~# docker exec web1 uname -r                         # same kernel as the host
root@HV1:~# docker exec web1 grep PRETTY_NAME /etc/os-release # different user space (Alpine)
root@HV1:~# docker network ls
root@HV1:~# docker network inspect vlan110-web --format '{{json .Containers}}'
root@HV1:~# ip -d link show eth1.110                          # "vlan protocol 802.1Q id 110"
root@HV1:~# docker inspect -f '{{.Name}} {{range .NetworkSettings.Networks}}{{.IPAddress}} {{.MacAddress}}{{end}}' web1 web2 app1 nat-web
root@HV1:~# iptables -t nat -S DOCKER                          # DNAT host port 8080 -> nat-web:80
```

On LEAF1, the host port is a trunk with many endpoints behind it:

```text
LEAF1# show interfaces trunk
LEAF1# show mac address-table interface GigabitEthernet0/2    # HV1 MAC in VLAN 99 + one MAC per container in 110/120
LEAF1# show ip arp Vlan110                                    # web1 and web2 with their own MACs
```

From SRV2 (another leaf):

```text
root@SRV2:~# curl -s http://10.20.110.11/        # web1 - reached directly on its VLAN
root@SRV2:~# curl -s http://10.20.120.11/        # app1
root@SRV2:~# curl -s http://10.20.99.10:8080/    # nat-web - only through the host's address and published port
root@SRV2:~# curl -s -m 3 http://172.17.0.2/     # fails: docker0 is private to HV1 and not routed
```

Complete the comparison sheet: for a VM (HV1), a macvlan container (web1) and a bridge/NAT container
(nat-web) record its kernel, its own MAC/IP on the leaf (yes/no), how clients reach it, and how many
seconds it takes to start (`time docker run --rm nginx:alpine true`).

**Task 4 — Where the servers live.** For SRV2, web1, app1, nat-web and CLOUD-VM record: the service and
port (`ss -tlnp` on SRV2/CLOUD-VM, `docker port nat-web` on HV1), the leaf/VLAN or VPC subnet, the
gateway, who operates the hardware and OS (you / you / the cloud provider for the hardware), and the
single points of failure (HV1 is one host carrying three servers).

**Task 5 — SOHO teleworker with a split tunnel.**

```text
SOHO-PC> show ip                                  # DHCP from SOHO-R1
SOHO-R1# show ip dhcp binding
SOHO-PC> trace 192.0.2.1 -P 1                    # SaaS: 192.168.1.1 then 192.0.2.1 - straight to the Internet
SOHO-PC> trace 10.20.110.11 -P 1                 # company: 192.168.1.1 -> 10.255.251.1 (BL1) -> spine -> leaf -> web1
SOHO-R1# show ip nat translations                 # only the Internet/SaaS flow is translated
SOHO-R1# show ip route static
SOHO-R1# show interfaces Tunnel2 | include line protocol|source|destination
```

List the SOHO-R1 functions you proved (routing, DHCP, PAT, VPN endpoint) and justify the split
tunnel: what would a full tunnel (default route into Tunnel2) change for the SaaS trace, for the
pod's Internet link and for security visibility?

**Task 6 — Hybrid cloud.**

```text
CLOUD-GW# show ip route static                    # the "VPC route table": local, on-prem via VPN, 0/0 via Internet gateway
LEAF1# show ip route 172.16.0.0                   # O E2 via both spines (BL1 redistributes the VPN route)
root@SRV2:~# curl -s http://172.16.10.10/        # on-prem -> cloud over the tunnel
root@CLOUD-VM:~# curl -s http://10.20.110.11/    # cloud -> on-prem container
root@CLOUD-VM:~# ping -c 2 192.0.2.1             # cloud -> Internet through the cloud NAT gateway
CLOUD-GW# show ip nat translations                # 172.16.10.10 translated to 203.0.113.10 for the Internet flow only
SOHO-PC> trace 172.16.10.10 -P 1                 # teleworker -> cloud hairpins through BL1 (hub-and-spoke)
```

Then complete two deliverables:

1. **Addressing check.** A second VPC is planned. Which of 10.20.0.0/16, 172.17.0.0/16, 172.16.20.0/24, 192.168.1.0/24 and 10.30.0.0/16 can it use? (Reject anything that overlaps the pod, the existing VPC, a teleworker LAN or Docker's default bridge.)
2. **Placement sheet.** For web1 (public web front end), app1 (business logic), SRV2 (database with customer records) decide: stay on-premises, move to IaaS, or replace with SaaS. Give one technical reason (latency, path, dependency on the VPN) and one business reason (CapEx/OpEx, elasticity, data location, operations effort) for each.

## 9. Verification

| Check | What it proves | Acceptance criterion |
|---|---|---|
| `show cdp neighbors` on spines and leaves | Spine-leaf cabling rule | Spines see only leaves/BL1; leaves see only spines (plus hosts) |
| `LEAF1# show ip route 10.20.130.0` | ECMP | Two next hops (10.255.11.1, 10.255.21.1), equal metric 3 |
| traceroutes SRV2 ↔ HV1 | Equal path length | Leaf → spine → leaf → host in both directions |
| SPINE1 shut / restored | Fabric resilience | One next hop while down, reachability kept, two again after restore |
| Oversubscription sheet | Capacity design | A 480:160 = 3:1; B 1200:600 = 2:1; C 1200:200 = 6:1, needs 4 uplinks → 4 spines; 32 leaves maximum |
| `docker exec web1 uname -r` vs host | Containers share the kernel | Same kernel; os-release Alpine vs Ubuntu |
| `LEAF1# show mac address-table interface Gi0/2` | Virtualized host = many endpoints on one port | ≥ 4 MACs across VLAN 99, 110, 120 |
| `curl` from SRV2 | Container reachability models | web1/app1 by own IP; nat-web only via 10.20.99.10:8080; 172.17.0.x fails |
| Comparison and server sheets | VM vs container, server roles | Every row completed with command evidence |
| SOHO traces and NAT table | SOHO split tunnel | SaaS direct (2 hops, translated); company via 10.255.251.1 (not translated) |
| `LEAF1# show ip route 172.16.0.0` | Cloud prefix in the fabric | O E2 with two next hops |
| `curl` SRV2 → CLOUD-VM and CLOUD-VM → web1 | Hybrid connectivity | Both pages returned |
| `CLOUD-GW# show ip nat translations` | Cloud NAT gateway | Only the 192.0.2.1 flow translated |
| Addressing check | Non-overlap | Only 172.16.20.0/24 and 10.30.0.0/16 accepted |
| Placement sheet | On-premises vs cloud | Decision plus one technical and one business reason per workload |

## 10. Expected Output

Representative output (timers and MACs will differ):

```text
LEAF1# show ip route 10.20.130.0
Routing entry for 10.20.130.0/24
  Known via "ospf 1", distance 110, metric 3, type intra area
  Last update from 10.255.21.1 on GigabitEthernet0/1, 00:14:02 ago
  Routing Descriptor Blocks:
    10.255.21.1, from 10.20.0.12, 00:14:02 ago, via GigabitEthernet0/1
      Route metric is 3, traffic share count is 1
  * 10.255.11.1, from 10.20.0.12, 00:14:02 ago, via GigabitEthernet0/0
      Route metric is 3, traffic share count is 1
```

```text
LEAF1# show ip route ospf | begin Gateway
Gateway of last resort is 10.255.21.1 to network 0.0.0.0

O*E2  0.0.0.0/0 [110/1] via 10.255.21.1, 00:13:55, GigabitEthernet0/1
                [110/1] via 10.255.11.1, 00:13:55, GigabitEthernet0/0
O E2  172.16.0.0/16 [110/20] via 10.255.21.1, 00:13:55, GigabitEthernet0/1
                    [110/20] via 10.255.11.1, 00:13:55, GigabitEthernet0/0
O E2  192.168.1.0/24 [110/20] via 10.255.21.1, 00:13:55, GigabitEthernet0/1
                     [110/20] via 10.255.11.1, 00:13:55, GigabitEthernet0/0
...
```

```text
LEAF1# show mac address-table interface GigabitEthernet0/2
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  99    5254.0007.1e01    DYNAMIC     Gi0/2
 110    0242.0a14.6e0b    DYNAMIC     Gi0/2
 110    0242.0a14.6e0c    DYNAMIC     Gi0/2
 120    0242.0a14.780b    DYNAMIC     Gi0/2
Total Mac Addresses for this criterion: 4
```

(Docker has traditionally derived macvlan MACs from the IP address — 02:42 followed by 10.20.110.11 in
hex; recent Docker releases may generate random MACs instead.)

```text
root@HV1:~# uname -r; docker exec web1 uname -r
5.15.0-125-generic
5.15.0-125-generic
root@HV1:~# docker exec web1 grep PRETTY_NAME /etc/os-release
PRETTY_NAME="Alpine Linux v3.20"
```

```text
SOHO-PC> trace 10.20.110.11 -P 1
trace to 10.20.110.11, 8 hops max (ICMP), press Ctrl+C to stop
 1   192.168.1.1    1.410 ms  1.122 ms  1.097 ms
 2   10.255.251.1   3.902 ms  3.511 ms  3.478 ms
 3   10.255.13.1    5.233 ms  4.874 ms  4.850 ms
 4   10.255.11.2    6.640 ms  6.302 ms  6.288 ms
 5   10.20.110.11   8.011 ms  7.662 ms  7.640 ms

SOHO-R1# show ip nat translations
Pro Inside global        Inside local          Outside local         Outside global
icmp 203.0.113.6:31512   192.168.1.10:31512    192.0.2.1:31512       192.0.2.1:31512
```

```text
CLOUD-GW# show ip route static | begin Gateway
Gateway of last resort is 203.0.113.9 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 203.0.113.9
      10.0.0.0/16 is subnetted, 1 subnets
S        10.20.0.0 [1/0] via 10.255.250.1
S     192.168.1.0/24 [1/0] via 10.255.250.1
```

## 11. Troubleshooting Scenarios

**Fault A — The APP container is unreachable, the WEB containers are fine**

- *Break it:* `LEAF1(config)# interface GigabitEthernet0/2` → `switchport trunk allowed vlan remove 120`.
- *Symptoms:* `curl http://10.20.120.11/` from SRV2 times out; web1 and web2 work; `docker ps` shows app1 running.
- *Diagnose:* `LEAF1# show interfaces trunk` — VLAN 120 not allowed; `show mac address-table vlan 120` is empty; on HV1 `ip -d link show eth1.120` is fine. The host and container are healthy; the virtual-to-physical boundary (the trunk) is wrong.
- *Fix:* `switchport trunk allowed vlan add 120`. Every VLAN used by a virtual switch or container network must be allowed on the physical trunk to the host.

**Fault B — Teleworker reaches the pod but not the cloud**

- *Break it:* `SOHO-R1(config)# no ip route 172.16.0.0 255.255.0.0 10.255.251.1`.
- *Symptoms:* `SOHO-PC> ping 172.16.10.10` fails; pings to 10.20.110.11 and 192.0.2.1 work.
- *Diagnose:* `SOHO-PC> trace 172.16.10.10 -P 1` stops after 203.0.113.5 (ISP); `SOHO-R1# show ip route 172.16.10.10` matches the default route; `show ip nat translations` shows the cloud flow being translated. The Internet does not route private VPC addresses.
- *Fix:* restore the split-tunnel route. Every private prefix the teleworker needs must be in the split-tunnel list.

**Fault C — Half the fabric capacity is idle**

- *Break it:* `SPINE2(config)# interface GigabitEthernet0/0` → `ip ospf cost 50`.
- *Symptoms:* traffic from SRV2 to the containers still works; `LEAF1# show ip route 10.20.130.0` shows a single next hop (SPINE1).
- *Diagnose:* `show ip ospf interface brief` on SPINE2 — cost 50 on Gi0/0 while every other fabric link has cost 1. In a spine-leaf design all uplinks must cost the same or ECMP collapses.
- *Fix:* `no ip ospf cost` on SPINE2 Gi0/0.

**Fault D — Cloud VM cannot reach on-premises, on-premises reaches the cloud**

- *Break it:* `CLOUD-GW(config)# no ip route 10.20.0.0 255.255.0.0 10.255.250.1`.
- *Symptoms:* `curl http://172.16.10.10/` from SRV2 hangs (requests arrive, replies leave towards the Internet gateway and are translated); CLOUD-VM cannot reach 10.20.110.11.
- *Diagnose:* `CLOUD-GW# show ip route 10.20.130.10` → default route; `show ip nat translations` shows on-prem destinations being translated. Each side of a hybrid link has its own route table, and both need the other side's prefixes.
- *Fix:* restore the route (in a real VPC: add the on-premises CIDR to the subnet's route table or enable route propagation from the VPN gateway).

## 12. Final Solution

Two spines connect to LEAF1, LEAF2 and BL1 with routed /30 links; OSPF gives every leaf two equal
next hops for every remote prefix, the default route and the redistributed cloud and teleworker
prefixes. HV1, itself a VM, hangs off LEAF1 on an 802.1Q trunk: its own address is on VLAN 99,
containers web1/web2 (VLAN 110) and app1 (VLAN 120) appear on the leaf as individual endpoints via
macvlan, and nat-web is reachable only through the host's published port. BL1 translates pod traffic
to the Internet and terminates the cloud and teleworker tunnels. CLOUD-GW is the VPC's VPN gateway,
route table and NAT gateway; SOHO-R1 is a DHCP/PAT router with a split tunnel. Configs and scripts:
section 7.

## 13. Lessons Learned

- Spine-leaf is defined by its wiring rule (every leaf to every spine, nothing else) and delivers equal-cost, equal-length paths; one spine's loss costs capacity, not reachability, when a routing protocol runs.
- Oversubscription is downlink capacity divided by uplink capacity; adding spines (uplinks) is how a fabric scales.
- A VM brings its own kernel; containers share the host kernel and differ only in user space. Both need the physical trunk to carry every VLAN their virtual networks use.
- macvlan containers are first-class endpoints on the leaf; containers on the default bridge hide behind the host's address and published ports.
- A SOHO router is the teleworker's whole network: DHCP, NAT, firewall/VPN. Split tunnelling decides which flows the company sees.
- Hybrid cloud is two routing domains joined by a VPN: both route tables, non-overlapping address plans, and a decision per workload about where it runs.

### References

- Docker documentation — Macvlan network driver: <https://docs.docker.com/engine/network/drivers/macvlan/>
- Cisco — Massively Scalable Data Center (spine-leaf) design and Nexus 9000 VXLAN BGP EVPN guide: <https://www.cisco.com/c/en/us/products/collateral/switches/nexus-9000-series-switches/guide-c07-734107.html>
- Cisco — Generic Routing Encapsulation (GRE) tunnel configuration (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/interface/configuration/15-mt/ir-15-mt-book.html>
- NIST SP 800-145 — The NIST Definition of Cloud Computing: <https://csrc.nist.gov/pubs/sp/800/145/final>

## 14. Cleanup and Reset

1. **Restore anything you broke:** trunk VLANs on LEAF1, split-tunnel route on SOHO-R1, OSPF cost on SPINE2, VPC route on CLOUD-GW, SPINE1 interfaces.
2. **HV1:** `docker rm -f web1 web2 app1 nat-web`, `docker network rm vlan110-web vlan120-app`, `ip link del eth1.99` (Docker removes eth1.110/eth1.120 with their networks; delete them with `ip link del` if they remain). Keep the `nginx:alpine` image for Lab 01-08 or remove it with `docker image rm nginx:alpine`.
3. **SRV2 / CLOUD-VM:** `pkill -f "http.server 80"`, `ip address flush dev eth0`, `rm -rf /srv/www`.
4. **Cisco devices:** `write erase`, `delete flash:vlan.dat` (leaves), `reload` without saving.
5. **SOHO-PC:** `clear ip`.
6. **Emulator project:** GNS3 — delete the project or rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab.
