# Building Labs in EVE-NG

## Requirements

- EVE-NG Community (free) or Professional, installed bare-metal or as a VM with nested virtualization enabled.
- Images in `/opt/unetlab/addons/qemu/` using EVE-NG's naming convention, e.g.
  `vios-adventerprisek9-m.SPA.159-3.M6/virtioa.qcow2` and `viosl2-adventerprisek9-m.SSA.high_iron_20200929/virtioa.qcow2`.
  Run `/opt/unetlab/wrappers/unl_wrapper -a fixpermissions` after copying images.

## Build a lab from `lab.yaml`

1. *Add new lab*, named after the lab `id`.
2. *Add an object → Node* for every entry in `nodes`; choose the template matching `image`, set the node name.
3. Connect the links in `links` with the exact interface names.
4. Start the nodes, then paste configs from `configs/final/` (or `configs/initial/`).
5. Optionally use *More actions → Export CFG* after you finish, so the lab starts pre-configured next time.

EVE-NG `.unl` lab files embed local image names and node IDs, so they are not
committed here. Build from `lab.yaml` once, then keep your own export.

## Tips

- Large projects (15+ nodes): give the EVE-NG VM 24–32 GB RAM and enable UKSM/KSM.
- Windows Server nodes: EVE-NG supports `winserver-*` QEMU images. Alternatively,
  bridge a *Cloud* (pnet) interface to Hyper-V/VMware VMs on the host.
- Use the integrated Wireshark capture (Pro) or the client-side capture pack (Community).
