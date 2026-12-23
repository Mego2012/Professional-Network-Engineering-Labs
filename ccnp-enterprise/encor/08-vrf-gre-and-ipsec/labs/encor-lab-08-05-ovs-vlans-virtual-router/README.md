# Lab 08-05 — Open vSwitch VLANs for VMs, a Virtual Router on a Trunk and Hypervisor Performance Measurements

**Scope:** Exam — ENCOR 350-401 v1.2 (2.1.a hypervisor type 1 and 2; 2.1.b virtual machine; 2.1.c virtual switching)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-05-ovs-vlans-virtual-router` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Physical Linux PC, or nested Ubuntu in VMware Workstation / VirtualBox |
| Requirements | KVM host from [Lab 08-04](../encor-lab-08-04-kvm-hypervisor-vms-linux-bridge/README.md); Open vSwitch (free); Ubuntu cloud image (free); Catalyst 8000V qcow2 you are licensed for, or a free Ubuntu VM as the router |
| Exam mapping | ENCOR 350-401 v1.2 — 2.1.a, 2.1.b, 2.1.c |
| Validation status | Static review — commands written against Ubuntu 24.04, OVS 3.3 and libvirt 10.x documentation, not executed |

## 1. Objective

- Build an Open vSwitch bridge and expose it to libvirt as a network with VLAN **port groups** (access VLAN 10, access VLAN 20, 802.1Q trunk).
- Attach VMs to access VLANs and a Catalyst 8000V virtual router to a trunk, and route between VLANs inside one hypervisor host.
- Read OVS state: ports and tags (`ovs-vsctl`), MAC table (`ovs-appctl fdb/show`), OpenFlow table (`ovs-ofctl dump-flows`).
- Create a virtual SPAN session with an OVS mirror and capture tagged traffic.
- Measure what hardware assistance, the vNIC model and vCPU pinning change, and turn the numbers into a type 1 / type 2 / emulation sizing recommendation.

## 2. Scenario

The branch "server in a box" from Lab 08-04 now needs real segmentation: the
point-of-sale VM must sit in VLAN 10, the CCTV recorder VM in VLAN 20, and a
Catalyst 8000V virtual router must route and later filter between them — all
inside one x86 host with a single physical NIC. Management also asks whether the
same design could run on staff laptops with a desktop (type 2) hypervisor or with
pure software emulation, so you must produce measured figures.

## 3. Required Devices

| Device | Role | Image / software | Free option | Qty |
|---|---|---|---|---|
| KVM-HOST | Hypervisor host | Ubuntu 24.04 + KVM/libvirt + `openvswitch-switch` | Yes | 1 |
| OVSBR0 | Virtual switch | Open vSwitch bridge `ovsbr0` | Yes | 1 |
| VM1, VM2 | Guest VMs | Ubuntu 24.04 cloud image (from Lab 08-04) | Yes | 2 |
| VR1 | Virtual router | Catalyst 8000V 17.9+ serial qcow2, 2 vCPU / 4 GB | Licensed image; free alternative below | 1 |
| VM3-TCG | Temporary comparison VM | Ubuntu 24.04 cloud image, `--virt-type qemu` | Yes | 1 |

**Free alternative for VR1:** create a third Ubuntu VM with `create-vms.sh` from Lab 08-04,
attach it to portgroup `trunk`, and configure inside it:
`sudo ip link add link enp7s0 name enp7s0.10 type vlan id 10`,
`sudo ip link add link enp7s0 name enp7s0.20 type vlan id 20`, the two gateway addresses,
`sudo ip link set enp7s0 up` (and each subinterface), and `sudo sysctl -w net.ipv4.ip_forward=1`.

## 4. Topology

```mermaid
flowchart TB
    subgraph HOST["KVM-HOST"]
        OVS["OVSBR0 (Open vSwitch)<br/>portgroups vlan10 / vlan20 / trunk"]
        VM1["VM1 10.0.10.11/24<br/>gw 10.0.10.1"] -- "vnetX access tag=10" --- OVS
        VM2["VM2 10.0.20.12/24<br/>gw 10.0.20.1"] -- "vnetY access tag=20" --- OVS
        VR1["VR1 Cat8000v<br/>Gi1.10 10.0.10.1<br/>Gi1.20 10.0.20.1"] -- "vnetZ trunk 10,20" --- OVS
        MON["mon0 (internal port)<br/>mirror output → tcpdump"] --- OVS
    end
```

VM1 and VM2 keep their first vNIC on the libvirt `default` network (virbr0) for SSH
management; only their second vNIC moves to OVS.

## 5. IP Addressing Table

| Device | Interface | VLAN | IPv4 | Description |
|---|---|---|---|---|
| VM1 | enp1s0 | — | DHCP 192.168.122.x | Management (virbr0) |
| VM1 | enp7s0 | 10 | 10.0.10.11/24, gw 10.0.10.1 | POS segment |
| VM2 | enp1s0 | — | DHCP 192.168.122.x | Management (virbr0) |
| VM2 | enp7s0 | 20 | 10.0.20.12/24, gw 10.0.20.1 | CCTV segment |
| VR1 | Gi1.10 | 10 | 10.0.10.1/24 | Gateway VLAN 10 |
| VR1 | Gi1.20 | 20 | 10.0.20.1/24 | Gateway VLAN 20 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Virtual switch ports |
|---|---|---|---|---|
| 10 | POS | 10.0.10.0/24 | 10.0.10.1 (VR1 Gi1.10) | VM1 vNIC (portgroup `vlan10`, `tag=10`) |
| 20 | CCTV | 10.0.20.0/24 | 10.0.20.1 (VR1 Gi1.20) | VM2 vNIC (portgroup `vlan20`, `tag=20`) |
| 10, 20 | — | trunk | — | VR1 vNIC (portgroup `trunk`, `trunks=[10,20]`) |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/ovs-lab.xml](scripts/ovs-lab.xml) | libvirt network on `ovsbr0` with three VLAN port groups |
| [configs/final/VR1.cfg](configs/final/VR1.cfg) | Catalyst 8000V router-on-a-stick |
| [scripts/measure.sh](scripts/measure.sh) | In-guest CPU and iperf3 measurement for Task 7 |
| [Lab 08-04 create-vms.sh](../encor-lab-08-04-kvm-hypervisor-vms-linux-bridge/scripts/create-vms.sh) | Builds VM1/VM2 if they no longer exist |

## 8. Implementation Steps

**Task 1 — Install Open vSwitch and create the bridge.**

```bash
sudo apt install -y openvswitch-switch iperf3
sudo ovs-vsctl add-br ovsbr0
sudo ovs-vsctl show
sudo ovs-ofctl dump-flows ovsbr0     # one flow: priority=0 actions=NORMAL (behave like a learning switch)
```

No physical NIC is added: this lab keeps all traffic inside the host (Lab 08-06 adds an uplink).

**Task 2 — Define the OVS network with VLAN port groups.**

```bash
cd ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-05-ovs-vlans-virtual-router/scripts
virsh net-define ovs-lab.xml && virsh net-start ovs-lab && virsh net-autostart ovs-lab
virsh net-dumpxml ovs-lab | grep -E 'portgroup|tag'
```

**Task 3 — Attach the VMs to access VLANs.** If VM1/VM2 still have the isolated NIC
from Lab 08-04, remove it first (`virsh detach-interface vm1 network --mac <mac> --live --config`).

```bash
virt-xml vm1 --add-device --network network=ovs-lab,portgroup=vlan10,model=virtio --update
virt-xml vm2 --add-device --network network=ovs-lab,portgroup=vlan20,model=virtio --update
sudo ovs-vsctl --columns=name,tag,trunks list port      # the new vnet ports show tag 10 and tag 20
```

Inside the guests: VM1 `sudo ip addr add 10.0.10.11/24 dev enp7s0; sudo ip link set enp7s0 up; sudo ip route add 10.0.20.0/24 via 10.0.10.1`;
VM2 `sudo ip addr add 10.0.20.12/24 dev enp7s0; sudo ip link set enp7s0 up; sudo ip route add 10.0.10.0/24 via 10.0.20.1`.
(Specific routes keep the default route on the management NIC.) Before VR1 exists, `ping 10.0.20.12` from VM1 fails — different VLANs.

**Task 4 — Add the virtual router on a trunk.**

```bash
sudo cp c8000v-universalk9_serial.<release>.qcow2 /var/lib/libvirt/images/vr1-ovs.qcow2
virt-install --name vr1-ovs --memory 4096 --vcpus 2 --import \
  --disk path=/var/lib/libvirt/images/vr1-ovs.qcow2,bus=virtio --os-variant generic \
  --network network=ovs-lab,portgroup=trunk,model=virtio \
  --graphics none --noautoconsole
virsh console vr1-ovs                # paste configs/final/VR1.cfg
sudo ovs-vsctl --columns=name,tag,trunks,vlan_mode list port   # VR1 port: trunks [10, 20]
```

On VR1: `show ip interface brief`, `ping 10.0.10.11`, `ping 10.0.20.12`. From VM1:
`ping -c3 10.0.20.12` and `traceroute -n 10.0.20.12` — first hop 10.0.10.1, proving the traffic
leaves the host's virtual switch tagged, is routed by a *VM*, and comes back on VLAN 20.

**Task 5 — Read the virtual switch's tables.**

```bash
sudo ovs-appctl fdb/show ovsbr0           # port, VLAN, MAC, age - each MAC learned per VLAN
sudo ovs-ofctl show ovsbr0                # OpenFlow port numbers ↔ vnet names
sudo ovs-vsctl get interface <vm1-vnet> external_ids   # attached-mac / vm-uuid ties the port to VM1
sudo ovs-appctl ofproto/trace ovsbr0 in_port=<vm1-ofport>,dl_src=<vm1-mac>,dl_dst=<vr1-mac>,dl_type=0x0800
```

The `ofproto/trace` output shows the frame entering untagged on the VM1 port, being
assigned VLAN 10 and leaving the VR1 trunk port with a `push_vlan`/`mod_vlan_vid:10` action.

**Task 6 — Virtual SPAN with an OVS mirror.**

```bash
sudo ovs-vsctl add-port ovsbr0 mon0 -- set interface mon0 type=internal
sudo ip link set mon0 up
sudo ovs-vsctl -- set bridge ovsbr0 mirrors=@m \
  -- --id=@src get port <vr1-vnet> \
  -- --id=@out get port mon0 \
  -- --id=@m create mirror name=span-vr1 select-src-port=@src select-dst-port=@src output-port=@out
sudo tcpdump -eni mon0 -c 10 icmp     # run a ping VM1 -> VM2: frames show "vlan 10" and "vlan 20" tags
```

**Task 7 — Measure (deliverable).** Copy `measure.sh` into VM1 and VM2 (`scp`), start
`iperf3 -s` on VM2 and run `./measure.sh 10.0.20.12` on VM1 for each row. Fill in:

| # | Change | SHA-256 (openssl) | iperf3 VM1→VM2 | Notes |
|---|---|---|---|---|
| 1 | Baseline: KVM, virtio NICs | | | |
| 2 | vCPU pinning: `virsh vcpupin vm1 0 2` and `virsh vcpupin vm2 0 3` | | | |
| 3 | VM1's OVS vNIC changed to e1000e (`virt-xml vm1 --edit mac=<mac> --network model=e1000e`, then restart VM1) | | | |
| 4 | VM3-TCG: a copy of VM1 built with `virt-install ... --virt-type qemu` (software emulation, no KVM) — CPU test only | | | |

Use `virsh dumpxml vm3-tcg | grep "domain type"` (`type='qemu'`) and `systemd-detect-virt`
in that guest (`qemu`) to prove the mode. Then write a five-sentence recommendation
that answers: which hypervisor type suits the branch box and why; whether a type 2
desktop hypervisor on a laptop is acceptable for the training copy; what row 4 shows
about running without hardware assistance; which vNIC model to use; whether pinning
is worth it. **Acceptance criteria:** every claim cites a row number; row 4 is
clearly slower on CPU; virtio beats e1000e on throughput; the recommendation does not
call QEMU-TCG a hypervisor type but "full software emulation".

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `ovs-vsctl show` | Host | `ovsbr0` with vnet ports, `tag: 10`, `tag: 20`, VR1 `trunks: [10, 20]`, `mon0` internal |
| `virsh net-dumpxml ovs-lab` | Host | Three port groups, virtualport openvswitch |
| `ovs-appctl fdb/show ovsbr0` | Host | VR1's MAC learned in **both** VLAN 10 and VLAN 20 on its trunk port |
| `ovs-vsctl list mirror` | Host | Mirror `span-vr1` with select ports and output `mon0` |
| `show ip interface brief` | VR1 | Gi1.10 and Gi1.20 up/up |
| `traceroute -n 10.0.20.12` | VM1 | First hop 10.0.10.1 |
| `tcpdump -eni mon0` | Host | 802.1Q tags 10 and 20 on the mirrored trunk |
| `virsh vcpupin vm1` | Host | vCPU 0 → physical CPU 2 |

## 10. Expected Output

Representative output (UUIDs, MACs and port numbers will differ):

```text
$ sudo ovs-vsctl show
    Bridge ovsbr0
        Port vnet4
            tag: 10
            Interface vnet4
        Port vnet5
            tag: 20
            Interface vnet5
        Port vnet6
            trunks: [10, 20]
            Interface vnet6
        Port mon0
            Interface mon0
                type: internal
        Port ovsbr0
            Interface ovsbr0
                type: internal
    ovs_version: "3.3.0"
```

```text
$ sudo ovs-appctl fdb/show ovsbr0
 port  VLAN  MAC                Age
    1    10  52:54:00:c4:17:5e    3
    3    10  52:54:00:5d:aa:10    3
    3    20  52:54:00:5d:aa:10    2
    2    20  52:54:00:9b:02:71    2
```

```text
$ sudo tcpdump -eni mon0 -c 4 icmp
12:20:01.1 52:54:00:c4:17:5e > 52:54:00:5d:aa:10, ethertype 802.1Q (0x8100), length 102: vlan 10, p 0, ethertype IPv4, 10.0.10.11 > 10.0.20.12: ICMP echo request
12:20:01.1 52:54:00:5d:aa:10 > 52:54:00:9b:02:71, ethertype 802.1Q (0x8100), length 102: vlan 20, p 0, ethertype IPv4, 10.0.10.11 > 10.0.20.12: ICMP echo request
```

```text
VR1# show ip interface brief | include Gigabit
GigabitEthernet1       unassigned      YES unset  up                    up
GigabitEthernet1.10    10.0.10.1       YES manual up                    up
GigabitEthernet1.20    10.0.20.1       YES manual up                    up
```

## 11. Troubleshooting Scenarios

**Fault A — VR1 attached as an access port.**

- *Break it:* `virt-xml vr1-ovs --edit --network portgroup=vlan10` and restart VR1.
- *Symptoms:* VM1 cannot reach 10.0.10.1; VM2 cannot reach 10.0.20.1; VR1 subinterfaces stay up/up (a virtual NIC never reports a VLAN problem).
- *Diagnose:* `ovs-vsctl --columns=name,tag,trunks list port` — VR1's port has `tag: 10` and empty trunks; OVS strips the tag, so dot1Q subinterfaces receive untagged frames.
- *Fix:* back to `portgroup=trunk`; restart VR1 so libvirt rebuilds the port.

**Fault B — Missing VLAN on the trunk.**

- *Break it:* `sudo ovs-vsctl set port <vr1-vnet> trunks=10`.
- *Symptoms:* VLAN 10 works, VLAN 20 cannot reach its gateway; `fdb/show` no longer lists VR1's MAC in VLAN 20.
- *Fix:* `sudo ovs-vsctl set port <vr1-vnet> trunks=10,20` (a libvirt restart of the VM also restores the portgroup setting).

**Fault C — Mirror loops back into the capture.**

- *Break it:* create the mirror with `select-all=true` and `output-port` set to VM2's port instead of `mon0`.
- *Symptoms:* VM2 receives duplicate frames; iperf3 numbers in Task 7 drop.
- *Diagnose:* `ovs-vsctl list mirror`; `ovs-ofctl dump-ports ovsbr0` shows extra tx on VM2's port.
- *Fix:* `sudo ovs-vsctl clear bridge ovsbr0 mirrors` and recreate the mirror towards `mon0` only.

## 12. Final Solution

`ovsbr0` is an Open vSwitch bridge exposed as libvirt network `ovs-lab` with port
groups `vlan10`, `vlan20` and `trunk`. VM1 and VM2 are access ports in VLAN 10 and
20; VR1 (Catalyst 8000V, [VR1.cfg](configs/final/VR1.cfg)) is a trunk port and routes
with dot1Q subinterfaces. Mirror `span-vr1` copies VR1's traffic to internal port
`mon0`. The measurement table and recommendation from Task 7 are the written deliverable.

## 13. Lessons Learned

- A virtual switch does the same jobs as a physical access switch: VLAN tagging per port, trunks, MAC learning per VLAN and SPAN — and it lives in the hypervisor.
- libvirt port groups keep VLAN policy in the network definition instead of in each VM.
- Hardware-assisted virtualization (KVM) runs guest code natively; without it QEMU falls back to binary translation (TCG), which is far slower — that is emulation, not a "type" of hypervisor.
- Paravirtual devices (virtio) outperform emulated hardware (e1000e); always choose them when the guest has drivers.

> **ملاحظة:** المحوّل الافتراضي Open vSwitch يدعم الـ VLAN والـ Trunk والـ Mirror تماماً مثل المحوّل الفعلي، لكنه يعمل داخل الـ Hypervisor.

## 14. Cleanup and Reset

```bash
sudo ovs-vsctl clear bridge ovsbr0 mirrors
sudo ovs-vsctl del-port ovsbr0 mon0
virsh destroy vr1-ovs; virsh undefine vr1-ovs --remove-all-storage
virsh destroy vm3-tcg; virsh undefine vm3-tcg --remove-all-storage
virt-xml vm1 --remove-device --network network=ovs-lab
virt-xml vm2 --remove-device --network network=ovs-lab
virsh net-destroy ovs-lab; virsh net-undefine ovs-lab
sudo ovs-vsctl del-br ovsbr0
virsh vcpupin vm1 0 0-$(( $(nproc) - 1 )); virsh vcpupin vm2 0 0-$(( $(nproc) - 1 ))
```

Keep VM1/VM2 and the OVS package if you continue with Lab 08-06.
