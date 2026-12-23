# Lab 08-06 — Two-Host Virtualization Fabric: OVS VXLAN Tenant Overlay, VM Live Migration and Multi-Fault Troubleshooting

**Scope:** Exam — ENCOR 350-401 v1.2 (2.1.a hypervisor type 1 and 2; 2.1.b virtual machine; 2.1.c virtual switching; 2.3.b VXLAN)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-06-ovs-vxlan-live-migration` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | GNS3, EVE-NG (two Ubuntu QEMU nodes with nested virtualization), or two physical Linux hosts |
| Requirements | 2 × Ubuntu 24.04 with VT-x/AMD-V, 8 GB RAM each (free); KVM/libvirt/Open vSwitch (free); Ubuntu cloud image (free); Catalyst 8000V or IOSv for R1 (CML/own licence) or a free Linux router; Wireshark (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.1.a, 2.1.b, 2.1.c, 2.3.b |
| Validation status | Static review — commands written against Ubuntu 24.04, OVS 3.3 and libvirt 10.x documentation, not executed |

## 1. Objective

- Build two KVM hypervisors that act as VXLAN tunnel endpoints (VTEPs) over a routed underlay.
- Map tenant VLANs to VXLAN VNIs on Open vSwitch (VLAN 10 ↔ VNI 5010, VLAN 20 ↔ VNI 5020) and prove tenant isolation with overlapping subnets.
- Capture and decode VXLAN (UDP 4789, VNI field, inner Ethernet frame) and calculate the MTU budget.
- Live-migrate a running VM between hosts with no shared storage and measure the interruption.
- Write a hypervisor selection memo backed by commands, then resolve four simultaneous faults.

## 2. Scenario

The company is consolidating two small server rooms. Each room gets one KVM
host; the hosts sit in different IP subnets connected by a router, but tenant VMs
must keep their Layer 2 adjacency and IP addresses when they move between rooms
for maintenance. Two tenants (A = finance, B = test) deliberately reuse
10.0.10.0/24 and must never see each other. After the build, the operations team
hands you the fabric in a broken state — four independent problems — and asks for
a root-cause report.

## 3. Required Devices

| Device | Role | Image / software | Free option | Qty |
|---|---|---|---|---|
| HOST-A, HOST-B | Hypervisors / VTEPs | Ubuntu 24.04 + qemu-kvm, libvirt, virtinst, openvswitch-switch | Yes | 2 |
| R1 | Underlay router | Catalyst 8000V 17.9+ (or IOSv 15.9) | CML reference image / Linux router | 1 |
| VM1, VM2, VM3 | Tenant VMs | Ubuntu 24.04 cloud image (1 vCPU, 1 GB) via Lab 08-04 `create-vms.sh` | Yes | 3 |
| BRINT-A, BRINT-B | Virtual switches | Open vSwitch `br-int` | Yes | 2 |

In GNS3/EVE-NG give each Ubuntu host node 8 GB RAM, 4 vCPUs and the QEMU option
`-cpu host` (EVE-NG: *QEMU custom options*), and enable nested virtualization on the
server running the emulator. Each host needs a management NIC (eth0, e.g. via a NAT
cloud for package downloads) and an underlay NIC (eth1).

## 4. Topology

```mermaid
flowchart LR
    subgraph A["HOST-A (KVM) VTEP 10.255.1.10"]
        BA["BRINT-A br-int"]
        VM1["VM1 tenant A<br/>10.0.10.11"] -- "tag 10" --- BA
        VM3["VM3 tenant B<br/>10.0.10.13"] -- "tag 20" --- BA
    end
    subgraph B["HOST-B (KVM) VTEP 10.255.2.10"]
        BB["BRINT-B br-int"]
        VM2["VM2 tenant A<br/>10.0.10.12"] -- "tag 10" --- BB
    end
    BA -- "eth1 10.255.1.10 — Gi2 10.255.1.1<br/>MTU 1600" --- R1["R1 underlay"]
    R1 -- "Gi3 10.255.2.1 — eth1 10.255.2.10<br/>MTU 1600" --- BB
    BA -. "vxlan5010 (VNI 5010) / vxlan5020 (VNI 5020)<br/>UDP 4789" .- BB
    VM1 -. "live migration (Task 6)" .-> BB
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HOST-A | eth1 | 10.255.1.10/24, route 10.255.0.0/16 via 10.255.1.1 | Underlay / VTEP source |
| HOST-B | eth1 | 10.255.2.10/24, route 10.255.0.0/16 via 10.255.2.1 | Underlay / VTEP source |
| R1 | Gi2 | 10.255.1.1/24 | Underlay to HOST-A |
| R1 | Gi3 | 10.255.2.1/24 | Underlay to HOST-B |
| VM1 | enp7s0 | 10.0.10.11/24 | Tenant A (VNI 5010) |
| VM2 | enp7s0 | 10.0.10.12/24 | Tenant A (VNI 5010) |
| VM3 | enp7s0 | 10.0.10.13/24 | Tenant B (VNI 5020) — same subnet, different tenant |
| HOST-A/B | eth0 | DHCP | Management, SSH between hosts for migration |

## 6. VLAN Table

| Host VLAN (OVS tag) | VNI | Tenant | Subnet | libvirt portgroup | VMs |
|---|---|---|---|---|---|
| 10 | 5010 | A | 10.0.10.0/24 | `tenant-a` | VM1, VM2 |
| 20 | 5020 | B | 10.0.10.0/24 | `tenant-b` | VM3 |

The VLAN tag is only significant inside each host; the VNI is what identifies the tenant on the wire.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | Underlay router with MTU 1600 |
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | Fault-state R1 for Task 7 (MTU 1500) |
| [scripts/host-setup.sh](scripts/host-setup.sh) | Underlay address, MTU, `br-int`, VXLAN ports, libvirt network |
| [scripts/tenants.xml](scripts/tenants.xml) | libvirt network `tenants` with portgroups `tenant-a` / `tenant-b` |
| [scripts/break.sh](scripts/break.sh) | Fault injection for Task 7 (instructor or self-study) |

## 8. Implementation Steps

**Task 1 — Underlay.** Paste [configs/final/R1.cfg](configs/final/R1.cfg) on R1. On each
host install the packages and run the setup script (it sets eth1, the route and OVS):

```bash
sudo apt install -y qemu-kvm libvirt-daemon-system virtinst openvswitch-switch tcpdump
sudo UPLINK=eth1 ./host-setup.sh A        # on HOST-A ("B" on HOST-B)
ping -c3 -M do -s 1572 10.255.2.10        # from HOST-A: 1572 + 28 = 1600 bytes must pass
```

**Task 2 — Inspect the VTEPs.**

```bash
sudo ovs-vsctl show                                    # vxlan5010 tag 10, vxlan5020 tag 20, options key/remote_ip
sudo ovs-vsctl --columns=name,options list interface vxlan5010
ip -d link show vxlan_sys_4789                         # kernel VXLAN device OVS created, dstport 4789
sudo ovs-appctl ofproto/list-tunnels
```

**Task 3 — Tenant VMs.** Copy `create-vms.sh` and `cloud-init-user-data` from
[Lab 08-04](../encor-lab-08-04-kvm-hypervisor-vms-linux-bridge/README.md) to both hosts.
On HOST-A edit the loop to `for VM in vm1 vm3` and run it; on HOST-B use `for VM in vm2`.
Then attach the tenant NICs and address them:

```bash
virt-xml vm1 --add-device --network network=tenants,portgroup=tenant-a,model=virtio --update   # HOST-A
virt-xml vm3 --add-device --network network=tenants,portgroup=tenant-b,model=virtio --update   # HOST-A
virt-xml vm2 --add-device --network network=tenants,portgroup=tenant-a,model=virtio --update   # HOST-B
# in each guest (NIC name from ip -br link):
sudo ip link set enp7s0 mtu 1500 up && sudo ip addr add 10.0.10.11/24 dev enp7s0   # .12 VM2, .13 VM3
```

**Task 4 — Prove the overlay and the isolation.**

| Test | Expected |
|---|---|
| VM1 → `ping -c3 10.0.10.12` (VM2, other host) | Success over VNI 5010 |
| VM3 → `ping -c3 10.0.10.12` | Fails — tenant B (VNI 5020) cannot reach tenant A |
| VM1 → `ping -c3 10.0.10.13` (same host, same subnet) | Fails — different host VLAN, different VNI |
| VM1 → `ping -c3 -M do -s 1472 10.0.10.12` | Success — full 1500-byte inner packet |

On HOST-A capture the underlay while VM1 pings VM2:
`sudo tcpdump -ni eth1 -w /tmp/vxlan.pcap udp port 4789`. Open the file in Wireshark
and record: outer source/destination IP, UDP destination port, the VNI, the inner
source/destination MAC and IP, and the total frame length. Show the arithmetic
for the 50-byte overhead in your notes.

**Task 5 — Hypervisor selection memo (deliverable).** Collect evidence on both hosts:

```bash
virsh version                       # libvirt + QEMU versions, hypervisor "QEMU"/KVM
virsh capabilities | grep -E '<arch>|<model>|<domain type'
virt-host-validate qemu
virsh dumpxml vm1 | grep -A2 '<cpu'   # host-passthrough or host-model
virsh domcapabilities | grep -A3 "mode name='host-model'"
```

Write a one-page memo choosing the hypervisor platform for the two server rooms.
**Acceptance criteria:** (1) states that KVM is a type 1 hypervisor and cites the evidence;
(2) explains why a type 2 desktop hypervisor (VMware Workstation, VirtualBox) is unsuitable
for this role — host-OS dependency, no supported live migration between hosts, no
production virtual switching with VXLAN; (3) states which CPU mode VM1 uses and why
migration needs compatible CPU features on both hosts (run
`virsh dumpxml vm1 > vm1.xml` and `virsh hypervisor-cpu-compare vm1.xml` on HOST-B);
(4) names the VXLAN MTU requirement for the underlay.

**Task 6 — Live migration under load.** Copy the cloud base image to the same path on
HOST-B (`/var/lib/libvirt/images/noble-server-cloudimg-amd64.img`), make sure root SSH or a
user in the libvirt group can log in from HOST-A to HOST-B, and allow TCP 49152–49215
between the hosts. Then, with `ping 10.0.10.11` running continuously on VM2:

```bash
# on HOST-A
virsh migrate --live --persistent --undefinesource --copy-storage-inc --verbose \
  vm1 qemu+ssh://10.255.2.10/system
virsh list --all                     # vm1 gone from HOST-A
# on HOST-B
virsh list                           # vm1 running
sudo ovs-vsctl --columns=name,tag list port | grep -B1 'tag *: 10'
```

`--copy-storage-inc` copies only VM1's qcow2 overlay because the base image already exists
on HOST-B. Record the number of lost pings on VM2 (typically zero to a few). Explain why
the IP address and MAC did not change, and how the migration announces the VM's new
location (QEMU sends gratuitous RARP/ARP so `br-int` on HOST-B and the remote VTEP relearn it).
Finally `ovs-appctl fdb/show br-int` on HOST-B shows VM1's MAC on a local vnet port in VLAN 10.

**Task 7 — Four-fault troubleshooting.** Migrate VM1 back to HOST-A, then load
[configs/initial/R1.cfg](configs/initial/R1.cfg) on R1 and run `sudo ./break.sh A` on
HOST-A and `sudo ./break.sh B` on HOST-B (or ask a colleague to do it without telling you).
Symptoms reported by the operations team:

1. "Finance VMs on different hosts cannot ping each other at all."
2. "Small pings work after you fix #1, but SCP of a large file between VM1 and VM2 stalls."
3. "Maintenance failed: VM1 cannot be migrated to HOST-B."
4. "The test VM (VM3) can suddenly reach the finance VMs."

For each, write: diagnostic commands with the decisive output, root cause, fix, and
verification. Use the fault table in section 11 only to check your answers.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `ping -M do -s 1572 10.255.2.10` | HOST-A | Underlay carries 1600-byte packets |
| `ovs-vsctl show` | Both | `vxlan5010` tag 10 key 5010, `vxlan5020` tag 20 key 5020, remote_ip = other host |
| `ovs-appctl fdb/show br-int` | HOST-A | VM2's MAC learned on the vxlan5010 port in VLAN 10 |
| `tcpdump -ni eth1 udp port 4789` | HOST-A | Encapsulated tenant traffic between 10.255.1.10 and 10.255.2.10 |
| `ping 10.0.10.12` from VM3 | VM3 | Fails — tenants isolated |
| `virsh migrate ... --verbose` | HOST-A | `Migration: [100 %]` |
| `virsh list` | HOST-B | vm1 running after migration |
| `show interfaces Gi2 \| include MTU` | R1 | `MTU 1600 bytes` |

## 10. Expected Output

Representative output (UUIDs, MACs, ports and timings will differ):

```text
HOST-A$ sudo ovs-vsctl show
    Bridge br-int
        Port vxlan5010
            tag: 10
            Interface vxlan5010
                type: vxlan
                options: {key="5010", local_ip="10.255.1.10", remote_ip="10.255.2.10"}
        Port vxlan5020
            tag: 20
            Interface vxlan5020
                type: vxlan
                options: {key="5020", local_ip="10.255.1.10", remote_ip="10.255.2.10"}
        Port vnet3
            tag: 10
            Interface vnet3
        Port vnet5
            tag: 20
            Interface vnet5
```

```text
HOST-A$ sudo ovs-appctl fdb/show br-int
 port  VLAN  MAC                Age
    3    10  52:54:00:c4:17:5e    1
    1    10  52:54:00:9b:02:71    1
```

Port 1 (vxlan5010) is where VM2's MAC was learned — the remote VM looks like it is behind a local switch port.

```text
Wireshark summary of one captured frame (148 bytes on the wire for a 98-byte inner frame):
Ethernet II, Src: <HOST-A eth1>, Dst: <R1 Gi2>
Internet Protocol Version 4, Src: 10.255.1.10, Dst: 10.255.2.10
User Datagram Protocol, Src Port: 51034, Dst Port: 4789
Virtual eXtensible Local Area Network
    Flags: 0x0800, VXLAN Network Identifier (VNI)
    VXLAN Network Identifier (VNI): 5010
Ethernet II, Src: 52:54:00:c4:17:5e, Dst: 52:54:00:9b:02:71
Internet Protocol Version 4, Src: 10.0.10.11, Dst: 10.0.10.12
Internet Control Message Protocol
```

```text
HOST-A$ virsh migrate --live --persistent --undefinesource --copy-storage-inc --verbose vm1 qemu+ssh://10.255.2.10/system
Migration: [100 %]
```

## 11. Troubleshooting Scenarios

| # | Symptom | Decisive diagnostic | Root cause | Fix |
|---|---|---|---|---|
| 1 | Tenant A VMs on different hosts cannot ping | `tcpdump -ni eth1 udp port 4789` on HOST-B shows packets arriving with VNI 5010; `ovs-vsctl --columns=name,options list interface vxlan5010` on HOST-B shows `key="5011"`; `fdb/show` on HOST-B never learns VM1's MAC | VNI mismatch — the receiving VTEP has no port for VNI 5010 and drops the frame | `sudo ovs-vsctl set interface vxlan5010 options:key=5010` on HOST-B |
| 2 | Small pings work, large transfers stall | VM1 `ping -M do -s 1472 10.0.10.12` fails while `-s 1400` works; HOST-A `ping -M do -s 1572 10.255.2.10` fails; R1 `show interfaces Gi2 \| include MTU` = 1500 | Underlay MTU 1500 cannot carry 1500 + 50 bytes; OVS sets DF on the outer header so oversize packets are dropped, not fragmented | `mtu 1600` on R1 Gi2/Gi3 (final config) |
| 3 | `virsh migrate` fails | Error similar to `Network not found: no network with matching name 'tenants'`; on HOST-B `virsh net-list --all` shows `tenants` inactive | The migration target must offer every resource the VM uses — same network name, storage, compatible CPU | `virsh net-start tenants && virsh net-autostart tenants` on HOST-B, then migrate again |
| 4 | VM3 (tenant B) reaches tenant A | `ovs-vsctl --columns=name,tag list port` on HOST-A shows VM3's vnet with `tag: 10`; `fdb/show` lists VM3's MAC in VLAN 10 | Wrong access VLAN on the virtual switch port maps VM3 into VNI 5010 | `ovs-vsctl set port <vm3-vnet> tag=20`, or restart VM3 so libvirt re-applies portgroup `tenant-b` |

## 12. Final Solution

R1 routes 10.255.1.0/24 and 10.255.2.0/24 with MTU 1600 ([R1.cfg](configs/final/R1.cfg)).
Each host runs `br-int` with `vxlan5010` (tag 10, key 5010) and `vxlan5020` (tag 20, key 5020)
towards the other host, and the libvirt network `tenants` maps portgroups to the tags
([host-setup.sh](scripts/host-setup.sh), [tenants.xml](scripts/tenants.xml)). VM1/VM2
share VNI 5010 across hosts, VM3 is isolated in VNI 5020 with an overlapping subnet,
and VM1 migrates live between hosts without address changes. The memo (Task 5) and the
four-fault report (Task 7) are the written deliverables.

## 13. Lessons Learned

- A hypervisor's virtual switch can be a VXLAN VTEP: the VLAN tag is local to the host, the VNI is the tenant identity on the wire.
- VXLAN needs only IP reachability between VTEPs plus 50 extra bytes of MTU; plan the underlay MTU first.
- Live migration moves memory, device state and (optionally) disks; it succeeds only when the target provides the same network names, compatible CPU features and reachable storage.
- Type 1 hypervisors with libvirt/OVS provide fabric features (migration, overlays) that desktop type 2 hypervisors are not built for.

> **ملاحظة:** رقم الـ VLAN داخل كل مضيف محلي فقط، أما الـ VNI فهو الذي يميّز المستأجر على الشبكة الفعلية.

## 14. Cleanup and Reset

```bash
# on each host
for VM in vm1 vm2 vm3; do virsh destroy "$VM" 2>/dev/null; virsh undefine "$VM" --remove-all-storage 2>/dev/null; done
virsh net-destroy tenants; virsh net-undefine tenants
sudo ovs-vsctl del-br br-int
sudo ip addr flush dev eth1; sudo ip link set eth1 mtu 1500
```

On R1 paste the original interface state or `write erase` + `reload`. In GNS3/EVE-NG,
stop and delete the project; on physical hosts reboot to clear the runtime addresses.
