# Windows Server Labs on VMware Workstation

## Requirements

- VMware Workstation Pro 17.5+ (free for personal use since 2024).
- Windows Server 2022/2025 evaluation ISO from the Microsoft Evaluation Center (180 days).
- Windows 11 Enterprise evaluation ISO for client VMs.
- Host: 16 GB RAM minimum (32 GB recommended), SSD.

## Standard lab network

| VMware network | Type | Use | Addressing |
|---|---|---|---|
| VMnet10 | Host-only, DHCP **disabled** | Lab LAN (servers + clients) | `10.0.100.0/24` (servers), `10.0.10.0/24` (clients) |
| VMnet8 | NAT | Optional Internet access for updates | VMware DHCP |

Disable VMware's DHCP on VMnet10 (*Edit → Virtual Network Editor*) so that the
lab's Windows DHCP server is the only one answering.

## Build steps

1. Create a VM per node in the lab's `lab.yaml` (2 vCPU, 4 GB RAM, 60 GB thin disk for servers).
2. Install Windows Server (Desktop Experience or Server Core as the lab specifies).
3. Install VMware Tools, rename the VM to the node name, set the static IP from the lab's addressing table.
4. Take a snapshot named `baseline` **before** running lab scripts. Snapshots make fault injection safe.
5. Copy the lab's `scripts/` folder into the VM and run the scripts in the order of section 8 of the lab README, with `-WhatIf` first.

## Integrating Cisco emulation

Bridge the GNS3 VM or EVE-NG `pnet` interface to VMnet10 so that Cisco routers
and switches share the lab LAN with the Windows VMs (needed for DHCP relay, NPS
RADIUS and the integrated projects).
