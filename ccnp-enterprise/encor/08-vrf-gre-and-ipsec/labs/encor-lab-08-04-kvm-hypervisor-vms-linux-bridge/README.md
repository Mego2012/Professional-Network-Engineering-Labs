# Lab 08-04 — Hypervisor Types in Practice: KVM Host, First VMs and the Linux Bridge Virtual Switch

**Scope:** Exam — ENCOR 350-401 v1.2 (2.1.a hypervisor type 1 and 2; 2.1.b virtual machine; 2.1.c virtual switching)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-04-kvm-hypervisor-vms-linux-bridge` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Physical Linux PC, or Ubuntu as a VM in VMware Workstation / VirtualBox with nested virtualization |
| Requirements | Ubuntu 24.04 LTS host with VT-x/AMD-V, 8 GB RAM (free); KVM/QEMU/libvirt (free); Ubuntu cloud image (free); optional Catalyst 8000V qcow2 you are licensed for |
| Exam mapping | ENCOR 350-401 v1.2 — 2.1.a, 2.1.b, 2.1.c |
| Validation status | Static review — commands and files written against Ubuntu 24.04 / libvirt 10.x documentation, not executed |

## 1. Objective

- Prove that a CPU offers hardware-assisted virtualization and that the KVM hypervisor is loaded.
- Classify each layer of your own lab (laptop, desktop hypervisor, Ubuntu, KVM, guests) as type 1, type 2 or "not a hypervisor", with evidence.
- Create virtual machines from a cloud image with thin-provisioned qcow2 overlays, inspect their virtual hardware and change it.
- Use the VM lifecycle: start, shutdown, suspend/resume, snapshot and revert.
- Dissect the Linux bridge virtual switch: bridge, tap ports, MAC learning table, NAT vs isolated networks, and a packet capture on a virtual port.

## 2. Scenario

The network team will soon run Catalyst 8000V virtual routers and Linux tools on a
small x86 server at each branch. Before anyone buys hardware, the team lead wants
every engineer to build a hypervisor host, run VMs on it and be able to explain —
with command output, not slides — what kind of hypervisor it is, what a VM is made
of, and how VM traffic is switched inside the host.

## 3. Required Devices

| Device | Role | Image / software | Free option | Qty |
|---|---|---|---|---|
| KVM-HOST | Hypervisor host | Ubuntu 24.04 LTS + qemu-kvm, libvirt, virtinst | Yes | 1 |
| VM1, VM2 | Guest VMs | Ubuntu 24.04 cloud image (1 vCPU, 1 GB RAM, 10 GB thin disk) | Yes | 2 |
| VR1 | Optional virtual router | Catalyst 8000V 17.9+ serial-console qcow2 (2 vCPU, 4 GB RAM) | Only if you already hold the image (e.g. CML) | 0–1 |
| VIRBR0 / VIRBR10 | Virtual switches | Linux bridges created by libvirt | Built in | 2 |

The host can itself be a VM: VMware Workstation (*Virtualize Intel VT-x/EPT or AMD-V/RVI*)
and VirtualBox 7 (*Enable Nested VT-x/AMD-V*) both pass the CPU extensions through.
That nested setup is part of the classification exercise in Task 2.

## 4. Topology

```mermaid
flowchart TB
    subgraph HOST["KVM-HOST (Ubuntu 24.04 + KVM)"]
        direction TB
        V0["VIRBR0 Linux bridge<br/>virbr0 192.168.122.1/24 + NAT"]
        V10["VIRBR10 Linux bridge<br/>virbr10 10.0.100.254/24, isolated"]
        VM1["VM1<br/>enp1s0 DHCP / enp7s0 10.0.100.11"]
        VM2["VM2<br/>enp1s0 DHCP / enp7s0 10.0.100.12"]
        VR1["VR1 Cat8000v (optional)<br/>Gi1 10.0.100.1"]
        VM1 -- "vnet0" --- V0
        VM2 -- "vnet1" --- V0
        VM1 -- "vnet2" --- V10
        VM2 -- "vnet3" --- V10
        VR1 -- "vnet4" --- V10
    end
    V0 -- "NAT (iptables/nftables masquerade)" --- UP["Host uplink to your LAN/Internet"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| KVM-HOST | virbr0 | 192.168.122.1/24 | libvirt `default` network: DHCP (dnsmasq) + NAT |
| KVM-HOST | virbr10 | 10.0.100.254/24 | libvirt `lab-isolated` network: no forwarding |
| VM1 | enp1s0 | DHCP 192.168.122.x/24 | Management/SSH via virbr0 |
| VM1 | enp7s0 | 10.0.100.11/24 | Isolated segment |
| VM2 | enp1s0 | DHCP 192.168.122.x/24 | Management/SSH via virbr0 |
| VM2 | enp7s0 | 10.0.100.12/24 | Isolated segment |
| VR1 | Gi1 | 10.0.100.1/24 | Optional Catalyst 8000V |

Guest interface names depend on the virtual PCI slot; confirm with `ip -br link` in each VM.

## 6. VLAN Table

Not applicable — both virtual switches are untagged. VLANs on a virtual switch are the subject of Lab 08-05 (Open vSwitch).

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/create-vms.sh](scripts/create-vms.sh) | Creates VM1/VM2 with qcow2 overlays and cloud-init |
| [scripts/cloud-init-user-data](scripts/cloud-init-user-data) | Guest user with your SSH key, installs tcpdump/iperf3/virt-what |
| [scripts/lab-isolated.xml](scripts/lab-isolated.xml) | libvirt isolated network (bridge virbr10) |
| [configs/final/VR1.cfg](configs/final/VR1.cfg) | Optional Catalyst 8000V day-0 config |

Machine-readable topology: [lab.yaml](lab.yaml) (the bridges are modelled as switch nodes).

## 8. Implementation Steps

**Task 1 — Check the CPU and load KVM.**

```bash
lscpu | grep -Ei 'virtualization|hypervisor vendor'
grep -cE 'vmx|svm' /proc/cpuinfo           # >0 = VT-x (vmx) or AMD-V (svm) visible
systemd-detect-virt                         # "none" on bare metal; "vmware"/"oracle"/"kvm" if this host is itself a VM
sudo apt update
sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients virtinst cpu-checker bridge-utils
sudo usermod -aG libvirt,kvm "$USER"        # log out and back in
kvm-ok
lsmod | grep -E '^kvm'
virt-host-validate qemu
```

Record the output of every command; you need it in Task 2.

**Task 2 — Classify the hypervisor layers (deliverable).** Fill in this table for
your own setup, quoting one piece of evidence per row:

| Layer | What it is | Type 1, type 2 or neither | Evidence (command + output line) |
|---|---|---|---|
| Physical PC / laptop | | | |
| VMware Workstation / VirtualBox (if used) | | | |
| Ubuntu 24.04 with `kvm` module | | | |
| QEMU process per VM | | | |
| VM1 / VM2 | | | |

Acceptance criteria: (1) KVM is classified as type 1 with the argument that the
`kvm_intel`/`kvm_amd` kernel module turns the Linux kernel itself into the
hypervisor that runs guests on the CPU's VT-x/AMD-V; (2) Workstation/VirtualBox is
classified as type 2 because it is an application on a general-purpose host OS;
(3) QEMU is described as the user-space device emulator (one process per VM, visible with
`ps -C qemu-system-x86_64 -o pid,rss,args | cut -c1-120`), not a separate hypervisor;
(4) the nested case is identified when `systemd-detect-virt` on the host does not say `none`.

**Task 3 — Create two VMs from a cloud image.**

```bash
cd ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-04-kvm-hypervisor-vms-linux-bridge/scripts
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ''   # only if you have no key yet
PUBKEY=~/.ssh/id_ed25519.pub ./create-vms.sh
virsh list --all
qemu-img info /var/lib/libvirt/images/vm1.qcow2   # "backing file: .../noble-server-cloudimg-amd64.img"
sudo du -h /var/lib/libvirt/images/vm1.qcow2       # actual size far below the 10 GiB virtual size
virsh domifaddr vm1                                 # wait ~60 s for cloud-init and DHCP
ssh labuser@<vm1-address>
```

**Task 4 — Inspect the virtual hardware (host and guest view).**

```bash
virsh dominfo vm1
virsh vcpuinfo vm1                 # which physical CPU each vCPU last ran on
virsh domblklist vm1
virsh domiflist vm1                # vnetX tap name, bridge, model virtio, MAC 52:54:00:...
virsh dumpxml vm1 | grep -E '<memory|<vcpu|<disk|<source|<model|<mac'
# inside VM1:
systemd-detect-virt                # kvm
sudo virt-what                     # kvm
lscpu | grep -i 'hypervisor vendor'
nproc; free -m; lsblk; ip -br link
```

Write down how each virtual component (vCPU, RAM, virtio disk, virtio NIC, MAC
address) appears on the host and inside the guest.

**Task 5 — Change resources and use the lifecycle.**

```bash
virsh shutdown vm2 && sleep 20 && virsh domstate vm2
virsh setvcpus vm2 2 --config --maximum
virsh setvcpus vm2 2 --config
virsh setmaxmem vm2 2G --config && virsh setmem vm2 2G --config
virsh start vm2                    # confirm in the guest: nproc = 2, free -m ~ 2 GB
virsh suspend vm1 && virsh domstate vm1     # paused - a ping to VM1 now times out
virsh resume vm1
virsh snapshot-create-as vm1 clean --description "before Task 6"
ssh labuser@<vm1-address> 'sudo touch /etc/created-after-snapshot'
virsh snapshot-revert vm1 clean    # the file is gone after revert
virsh snapshot-list vm1
```

**Task 6 — Dissect the default virtual switch.**

```bash
virsh net-list --all
virsh net-dumpxml default          # <forward mode='nat'/>, bridge virbr0, DHCP range
ip -br addr show virbr0
bridge link show                   # vnet0 and vnet1 are ports of virbr0
ip -d link show vnet0              # "tun type tap ... bridge_slave"
bridge fdb show br virbr0 | grep -v permanent   # learned guest MACs (52:54:00:...)
sudo nft list ruleset | grep -A3 -i masquerade   # libvirt NAT for 192.168.122.0/24 (iptables -t nat -S on older hosts)
```

Ping VM2 from VM1, then match each MAC in the forwarding database to the MAC shown by
`virsh domiflist` — this is the virtual switch's CAM table.

**Task 7 — Add an isolated virtual switch and a second vNIC.**

```bash
virsh net-define lab-isolated.xml
virsh net-start lab-isolated && virsh net-autostart lab-isolated
virsh attach-interface vm1 network lab-isolated --model virtio --live --config
virsh attach-interface vm2 network lab-isolated --model virtio --live --config
# inside each VM (name of the new NIC from ip -br link):
sudo ip addr add 10.0.100.11/24 dev enp7s0 && sudo ip link set enp7s0 up   # .12 on VM2
```

On the host start `sudo tcpdump -eni vnet2 icmp or arp` (the tap of VM1's new NIC), then
from VM1 `ping -c3 10.0.100.12`. You see ARP and ICMP with both MAC addresses.
Then from VM1 try `ping -c2 192.168.122.1` via the isolated NIC only
(`ping -I enp7s0 -c2 192.168.122.1`) — it fails: there is no `<forward>` on this network.

**Task 8 (optional) — A virtual router as a VM.** If you hold a Catalyst 8000V
serial-console qcow2 image:

```bash
sudo cp c8000v-universalk9_serial.<release>.qcow2 /var/lib/libvirt/images/vr1.qcow2
virt-install --name vr1 --memory 4096 --vcpus 2 --import \
  --disk path=/var/lib/libvirt/images/vr1.qcow2,bus=virtio \
  --os-variant generic --network network=lab-isolated,model=virtio \
  --graphics none --noautoconsole
virsh console vr1                  # wait for the IOS XE prompt, paste configs/final/VR1.cfg
```

On VR1: `show version | include C8000V|uptime` and `show inventory` (PID `C8000V`) prove it
is the virtual form of the router; `ping 10.0.100.11` reaches VM1 across virbr10.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `kvm-ok` / `virt-host-validate qemu` | Host | Hardware virtualization usable, `/dev/kvm` present |
| `lsmod \| grep kvm` | Host | `kvm` + `kvm_intel` or `kvm_amd` loaded — the type 1 hypervisor |
| `systemd-detect-virt` | Host / guest | Host: `none` (bare metal) or the outer hypervisor; guest: `kvm` |
| `qemu-img info vm1.qcow2` | Host | Thin overlay with backing file |
| `virsh dominfo vm2` | Host | 2 vCPUs, 2 GiB after Task 5 |
| `virsh snapshot-list vm1` | Host | Snapshot `clean` exists |
| `bridge link show` | Host | vnet0..vnet3 attached to virbr0/virbr10 |
| `bridge fdb show br virbr10` | Host | Guest MACs learned on the right tap ports |
| `ping 10.0.100.12` | VM1 | Isolated virtual switch forwards between VMs |
| `ping -I enp7s0 192.168.122.1` | VM1 | Fails — isolated network has no routing/NAT |

## 10. Expected Output

Representative output (values will differ):

```text
$ kvm-ok
INFO: /dev/kvm exists
KVM acceleration can be used

$ lsmod | grep -E '^kvm'
kvm_intel             487424  4
kvm                  1404928  3 kvm_intel
```

```text
$ virsh domiflist vm1
 Interface   Type      Source         Model    MAC
---------------------------------------------------------------
 vnet0       network   default        virtio   52:54:00:3a:91:0c
 vnet2       network   lab-isolated   virtio   52:54:00:c4:17:5e
```

```text
$ bridge link show
5: vnet0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master virbr0 state forwarding priority 32 cost 2
6: vnet1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master virbr0 state forwarding priority 32 cost 2
8: vnet2: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master virbr10 state forwarding priority 32 cost 2
9: vnet3: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 master virbr10 state forwarding priority 32 cost 2
```

```text
$ sudo tcpdump -eni vnet2 icmp or arp
12:01:10.101 52:54:00:c4:17:5e > ff:ff:ff:ff:ff:ff, ethertype ARP (0x0806), length 42: Request who-has 10.0.100.12 tell 10.0.100.11
12:01:10.102 52:54:00:9b:02:71 > 52:54:00:c4:17:5e, ethertype ARP (0x0806), length 42: Reply 10.0.100.12 is-at 52:54:00:9b:02:71
12:01:10.102 52:54:00:c4:17:5e > 52:54:00:9b:02:71, ethertype IPv4 (0x0800), length 98: 10.0.100.11 > 10.0.100.12: ICMP echo request
```

```text
labuser@vm1:~$ systemd-detect-virt
kvm
```

## 11. Troubleshooting Scenarios

**Fault A — No hardware virtualization exposed.**

- *Break it:* on a nested setup, power off the Ubuntu VM and untick *Virtualize Intel VT-x/EPT* (Workstation) or *Nested VT-x/AMD-V* (VirtualBox); on bare metal disable VT-x in firmware.
- *Symptoms:* `kvm-ok` reports `KVM acceleration can NOT be used`; `virt-install` warns that KVM is not available and falls back to slow TCG emulation, or refuses to start.
- *Diagnose:* `grep -cE 'vmx|svm' /proc/cpuinfo` returns 0; `ls /dev/kvm` missing.
- *Fix:* re-enable the CPU extension, boot, re-run Task 1.

**Fault B — VM attached to a stopped network.**

- *Break it:* `virsh net-destroy lab-isolated`, then `virsh start` a VM that is defined with a NIC on it (shut it down first).
- *Symptoms:* `error: Failed to start domain ... network 'lab-isolated' is not active`.
- *Diagnose:* `virsh net-list --all` shows `inactive`.
- *Fix:* `virsh net-start lab-isolated` (and `net-autostart` so it survives reboots).

**Fault C — Guest has no address on the default network.**

- *Break it:* `virsh net-edit default` and shrink the DHCP range to one address, then restart both VMs' networking.
- *Symptoms:* the second VM never appears in `virsh domifaddr`; the guest `ip -br addr` has no IPv4 on enp1s0.
- *Diagnose:* `virsh net-dhcp-leases default`; `journalctl -u libvirtd | grep -i dnsmasq` (DHCP pool exhausted).
- *Fix:* restore the range (`192.168.122.2`–`192.168.122.254`), `virsh net-destroy default && virsh net-start default`, restart guest networking.

## 12. Final Solution

KVM-HOST runs the KVM type 1 hypervisor (kernel module) with QEMU as the per-VM
device model and libvirt as the management layer. VM1 and VM2 run from thin qcow2
overlays on a shared cloud image, each with a virtio NIC on the NAT network
`default` (bridge virbr0) and a second virtio NIC on the isolated network
`lab-isolated` (bridge virbr10). Snapshot `clean` exists on VM1; VM2 has 2 vCPUs/2 GiB.
Files: [create-vms.sh](scripts/create-vms.sh), [cloud-init-user-data](scripts/cloud-init-user-data),
[lab-isolated.xml](scripts/lab-isolated.xml), optional [VR1.cfg](configs/final/VR1.cfg).

## 13. Lessons Learned

- "Type 1 vs type 2" is about what the hypervisor runs on: KVM, ESXi and Hyper-V control the hardware directly; Workstation and VirtualBox run as applications on a host OS. Nested labs stack both.
- A VM is a set of files (XML definition + disk image) plus a process; every virtual device is visible from the host.
- A Linux bridge is a real learning switch: tap interfaces are its ports, `bridge fdb` is its MAC table, and tcpdump on a tap port is a free SPAN port.
- libvirt "NAT" and "isolated" networks are the same bridge; only the forwarding/NAT rules differ.

> **ملاحظة:** KVM يُعدّ من النوع الأول لأن نواة لينكس نفسها تصبح الـ Hypervisor، أما VirtualBox فهو تطبيق يعمل فوق نظام تشغيل مضيف (النوع الثاني).

## 14. Cleanup and Reset

```bash
for VM in vm1 vm2 vr1; do
  virsh destroy "$VM" 2>/dev/null
  virsh snapshot-delete "$VM" clean 2>/dev/null
  virsh undefine "$VM" --remove-all-storage 2>/dev/null
done
virsh net-destroy lab-isolated; virsh net-undefine lab-isolated
# keep /var/lib/libvirt/images/noble-server-cloudimg-amd64.img for Labs 08-05 and 08-06, or delete it:
# sudo rm /var/lib/libvirt/images/noble-server-cloudimg-amd64.img
```

If the host is a nested VM, you can instead revert it to a snapshot taken before Task 1.
