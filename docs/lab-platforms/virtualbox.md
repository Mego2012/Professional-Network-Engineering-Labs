# Windows Server Labs on VirtualBox

## Requirements

- VirtualBox 7.x with the matching Extension Pack (optional).
- Windows Server 2022/2025 and Windows 11 evaluation ISOs (Microsoft Evaluation Center).

## Lab network

| VirtualBox network | Use | Notes |
|---|---|---|
| Internal network `academy-lan` | Lab LAN | No DHCP; the lab's Windows DHCP serves clients |
| NAT Network `academy-nat` | Optional Internet | Attach as a second adapter only to servers that need updates |

Create the NAT network with `VBoxManage natnetwork add --netname academy-nat --network 10.99.0.0/24 --enable --dhcp off`.

## Build steps

1. Create VMs per `lab.yaml` node: *Type* Microsoft Windows, *Version* Windows 2022 (64-bit), 4 GB RAM, 2 vCPU, EFI enabled, 60 GB VDI.
2. Install the OS, then the Guest Additions; set the hostname and static IP from the lab.
3. Snapshot `baseline` before running scripts.
4. Run the lab's `scripts/*.ps1` with `-WhatIf` first, then for real.

## Limitations

- Nested virtualization (Hyper-V inside VirtualBox) works only on recent VirtualBox versions with supported CPUs. The Hyper-V and failover clustering labs are easier on Hyper-V or VMware.
- For shared iSCSI storage, run the iSCSI Target role on a third VM ([iSCSI module](../../windows-server/04-infrastructure-services/03-iscsi-storage/README.md)).
