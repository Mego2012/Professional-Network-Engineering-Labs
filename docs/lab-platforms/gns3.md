# Building Labs in GNS3

## Requirements

- GNS3 GUI + GNS3 VM (VMware Workstation, VirtualBox or Hyper-V), matching versions (2.2.x).
- Cisco images obtained legally, e.g. from a Cisco Modeling Labs subscription:
  IOSv (`vios-adventerprisek9-m`), IOSvL2 (`vios_l2-adventerprisek9-m`),
  CSR1000v / Catalyst 8000v. Install them with the official GNS3 appliance files
  (`File → Import appliance`).
- VPCS (built-in) for simple hosts; Windows VMs through the GNS3 VM or a cloud node.

## Build a lab from `lab.yaml`

1. Open the lab's `lab.yaml`. Every entry in `nodes` is a device; `image` names the template to use.
2. `File → New blank project`, named after the lab `id`.
3. Drag one template per node and rename it to the node `name` (hostnames must match the config files).
4. Create every link listed in `links` (`a` ↔ `b`), using the exact interface names.
   GNS3 shows IOSv interfaces as `Gi0/0`, `Gi0/1`, … in the link dialog.
5. Start all nodes, open the consoles and paste the configs (see [README.md](README.md#loading-configs)).
6. Use `File → Export portable project` to save your own `.gns3project` for reuse. These exports
   contain your local image references, so they are not committed to this repository.

## Tips

- IOSvL2 needs about 768 MB of RAM; IOSv needs 512 MB; CSR1000v needs 3–4 GB.
- Set `idle-pc` values only for Dynamips images; IOSv/IOSvL2 run on QEMU and do not need them.
- Packet captures: right-click a link → *Start capture* (Wireshark) to watch OSPF hellos, STP BPDUs and more.
- To give a lab Internet access, use a *NAT* node (GNS3 VM provides DHCP on `192.168.122.0/24`).

## Known differences

| Feature | IOSvL2 behaviour |
|---|---|
| `switchport trunk encapsulation dot1q` | Required before `switchport mode trunk` |
| Some hardware QoS (`mls qos`) | Partially implemented; QoS labs note limitations |
| Port-security violation counters | Work, but timers can differ from hardware |
